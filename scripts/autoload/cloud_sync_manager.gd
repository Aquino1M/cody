extends Node

## CloudSyncManager — Dirty-State + Batch Sync for CODY ZOMBIES.
## Accumulates combat/progression mutations in RAM during active matches
## and flushes 1 consolidated batch request only on safe boundaries:
## round transition, match end / menu return, explicit shop/pass claims, or app close.

signal sync_completed(ok: bool)

var is_dirty: bool = false
var _sync_in_flight: bool = false
var _queued_flush: bool = false
var _last_sync_msec: int = 0
var _dirty_reasons: PackedStringArray = []
var _pending_combat: Dictionary = {
	"kills": 0,
	"headshots": 0,
	"rounds_cleared": 0,
	"xp_delta": 0,
	"bp_xp_delta": 0,
	"coins_delta": 0,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		_hook_web_beforeunload()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_dirty and MarketService.is_logged_in():
			flush_sync("app_close", true)

func _hook_web_beforeunload() -> void:
	JavaScriptBridge.eval("""
	(function(){
	  if (window.__codyCloudUnloadHook) return;
	  window.__codyCloudUnloadHook = true;
	  window.addEventListener('pagehide', function(){
	    var p = window.__codyPendingCloudSync;
	    if (!p || !p.url || !p.token || !p.body) return;
	    try {
	      fetch(p.url, {
	        method: 'POST',
	        keepalive: true,
	        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + p.token},
	        body: JSON.stringify(p.body)
	      });
	      window.__codyPendingCloudSync = null;
	    } catch(e){}
	  });
	})();
	""", true)

func _update_web_keepalive_snapshot() -> void:
	if not OS.has_feature("web"):
		return
	if not is_dirty or not MarketService.is_logged_in() or MarketService.server_mode == "local_node":
		JavaScriptBridge.eval("window.__codyPendingCloudSync = null;", true)
		return
	var snap := JSON.stringify({
		"url": MarketService.api_base + "/api/wallet/sync",
		"token": MarketService.auth_token,
		"body": _build_batch_payload(),
	})
	JavaScriptBridge.eval("window.__codyPendingCloudSync = " + snap + ";", true)

## Accumulate combat progress in RAM without touching disk or network mid-combat.
func record_combat_delta(kills: int = 0, headshots: int = 0, rounds_cleared: int = 0, xp_delta: int = 0, bp_xp_delta: int = 0, coins_delta: int = 0) -> void:
	_pending_combat["kills"] = int(_pending_combat["kills"]) + kills
	_pending_combat["headshots"] = int(_pending_combat["headshots"]) + headshots
	_pending_combat["rounds_cleared"] = int(_pending_combat["rounds_cleared"]) + rounds_cleared
	_pending_combat["xp_delta"] = int(_pending_combat["xp_delta"]) + xp_delta
	_pending_combat["bp_xp_delta"] = int(_pending_combat["bp_xp_delta"]) + bp_xp_delta
	_pending_combat["coins_delta"] = int(_pending_combat["coins_delta"]) + coins_delta
	mark_dirty("combat")

func mark_dirty(reason: String = "progress") -> void:
	is_dirty = true
	if reason != "" and not _dirty_reasons.has(reason):
		_dirty_reasons.append(reason)
	_update_web_keepalive_snapshot()

func _build_batch_payload() -> Dictionary:
	var p: Dictionary = GameData.save_data.get("progression", {})
	return {
		"coins": int(GameData.save_data.get("coins", 0)),
		"best_round": int(GameData.save_data.get("best_round", 0)),
		"delta": _pending_combat.duplicate(true),
		"save_json": {
			"level": int(GameData.save_data.get("level", 1)),
			"xp": int(GameData.save_data.get("xp", 0)),
			"equipped_weapon": str(GameData.save_data.get("equipped_weapon", "ak47")),
			"best_round": int(GameData.save_data.get("best_round", 0)),
			"bp_xp": int(p.get("bp_xp", 0)),
			"bp_claimed": p.get("bp_claimed", []),
			"inventory_count": (GameData.save_data.get("inventory", []) as Array).size(),
		},
	}

func _reset_pending_deltas() -> void:
	is_dirty = false
	_dirty_reasons.clear()
	_pending_combat = {
		"kills": 0,
		"headshots": 0,
		"rounds_cleared": 0,
		"xp_delta": 0,
		"bp_xp_delta": 0,
		"coins_delta": 0,
	}
	_update_web_keepalive_snapshot()

## Flush 1 consolidated batch request at safe boundaries (round end, game over, menu claim, close).
func flush_sync(reason: String = "manual", force: bool = false) -> Dictionary:
	if not MarketService.is_logged_in():
		return {"ok": false, "skipped": true}
	if not is_dirty and not force:
		return {"ok": true, "skipped": true}
	var now := Time.get_ticks_msec()
	if not force and (now - _last_sync_msec) < 1200 and reason == "round_end":
		return {"ok": true, "debounced": true}
	if _sync_in_flight:
		_queued_flush = true
		return {"ok": true, "queued": true}
	_sync_in_flight = true
	var payload := _build_batch_payload()
	_reset_pending_deltas()
	var resp: Dictionary = await MarketService.sync_wallet_batch(payload)
	_last_sync_msec = Time.get_ticks_msec()
	_sync_in_flight = false
	if not bool(resp.get("ok", false)) and not bool(resp.get("_offline", false)):
		# Restore dirty flag if network failed so data is never lost
		is_dirty = true
		_update_web_keepalive_snapshot()
	emit_signal("sync_completed", bool(resp.get("ok", false)))
	if _queued_flush:
		_queued_flush = false
		call_deferred("flush_sync", "queued_retry", false)
	return resp
