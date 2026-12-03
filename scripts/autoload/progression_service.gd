extends Node

# Manages Estrelas Diarias, Missões (Por Hora/Diária/Semanal/Mensal), Passe de Batalha,
# Recompensas de Login Diário e Recompensas de Tempo de Jogo com persistência em GameData.

signal progression_changed(notice_msg: String, is_err: bool)
signal tick_1s

const STAR_REWARDS := [10, 18, 28, 42, 55, 70, 95]
const LOGIN_REWARDS := [15, 25, 35, 50, 65, 85, 130]
const BP_XP_PER_TIER := 400

const PERIOD_DURATIONS := {
	"hourly": 3600,
	"daily": 86400,
	"weekly": 604800,
	"monthly": 2592000,
}

const MISSION_DEFS := {
	"hourly": [
		{"id": "h_dmg", "icon": "damage", "title": "Cause 1.000 de Dano em Zumbis", "stat": "damage", "target": 1000, "coins": 5, "bp_xp": 45},
		{"id": "h_hs", "icon": "headshot", "title": "Obtenha 8 Headshots Letais", "stat": "headshots", "target": 8, "coins": 6, "bp_xp": 50},
		{"id": "h_kills", "icon": "skull", "title": "Elimine 15 Zumbis", "stat": "kills", "target": 15, "coins": 4, "bp_xp": 40},
		{"id": "h_rnd", "icon": "trophy", "title": "Sobreviva a 3 Rounds", "stat": "rounds_cleared", "target": 3, "coins": 5, "bp_xp": 55},
	],
	"daily": [
		{"id": "d_util", "icon": "grenade", "title": "Cause 400 de Dano Explosivo (Granadas/Barris)", "stat": "utility_damage", "target": 400, "coins": 21, "bp_xp": 95},
		{"id": "d_dmg", "icon": "damage", "title": "Cause 6.000 de Dano Total", "stat": "damage", "target": 6000, "coins": 18, "bp_xp": 85},
		{"id": "d_auto", "icon": "gun", "title": "Obtenha 40 Eliminações com Fuzil / SMG", "stat": "auto_kills", "target": 40, "coins": 19, "bp_xp": 90},
		{"id": "d_rnd", "icon": "trophy", "title": "Conclua 10 Rounds de Zumbis", "stat": "rounds_cleared", "target": 10, "coins": 21, "bp_xp": 105},
	],
	"weekly": [
		{"id": "w_dmg", "icon": "damage", "title": "Cause 25.000 de Dano Combinado", "stat": "damage", "target": 25000, "coins": 77, "bp_xp": 190},
		{"id": "w_pist", "icon": "gun", "title": "Obtenha 40 Eliminações com Pistola", "stat": "pistol_kills", "target": 40, "coins": 64, "bp_xp": 170},
		{"id": "w_hs", "icon": "headshot", "title": "Acerte 70 Headshots", "stat": "headshots", "target": 70, "coins": 68, "bp_xp": 180},
		{"id": "w_kills", "icon": "skull", "title": "Obtenha 150 Eliminações", "stat": "kills", "target": 150, "coins": 68, "bp_xp": 180},
	],
	"monthly": [
		{"id": "m_util", "icon": "grenade", "title": "Cause 4.000 de Dano Explosivo / Utilitário", "stat": "utility_damage", "target": 4000, "coins": 220, "bp_xp": 340},
		{"id": "m_kills", "icon": "skull", "title": "Obtenha 1.200 Eliminações", "stat": "kills", "target": 1200, "coins": 200, "bp_xp": 310},
		{"id": "m_hs", "icon": "headshot", "title": "Obtenha 250 Headshots", "stat": "headshots", "target": 250, "coins": 200, "bp_xp": 310},
		{"id": "m_rnd", "icon": "trophy", "title": "Conclua 150 Rounds Sobrevividos", "stat": "rounds_cleared", "target": 150, "coins": 220, "bp_xp": 340},
	],
}

const BATTLE_PASS_TIERS := [
	{"tier": 1, "label": "+20 Moedas", "type": "coins", "coins": 20},
	{"tier": 2, "label": "+25 Moedas", "type": "coins", "coins": 25},
	{"tier": 3, "label": "+30 Moedas", "type": "coins", "coins": 30},
	{"tier": 4, "label": "+35 Moedas", "type": "coins", "coins": 35},
	{"tier": 5, "label": "+50 Moedas", "type": "coins", "coins": 50},
	{"tier": 6, "label": "+30 Moedas", "type": "coins", "coins": 30},
	{"tier": 7, "label": "+35 Moedas", "type": "coins", "coins": 35},
	{"tier": 8, "label": "+40 Moedas", "type": "coins", "coins": 40},
	{"tier": 9, "label": "+45 Moedas", "type": "coins", "coins": 45},
	{"tier": 10, "label": "Deserto + 50", "type": "skin", "skin_id": "desert", "weapon_id": "pistol", "coins": 50},
	{"tier": 11, "label": "+40 Moedas", "type": "coins", "coins": 40},
	{"tier": 12, "label": "+45 Moedas", "type": "coins", "coins": 45},
	{"tier": 13, "label": "+50 Moedas", "type": "coins", "coins": 50},
	{"tier": 14, "label": "+55 Moedas", "type": "coins", "coins": 55},
	{"tier": 15, "label": "+75 Moedas", "type": "coins", "coins": 75},
	{"tier": 16, "label": "+50 Moedas", "type": "coins", "coins": 50},
	{"tier": 17, "label": "+55 Moedas", "type": "coins", "coins": 55},
	{"tier": 18, "label": "+60 Moedas", "type": "coins", "coins": 60},
	{"tier": 19, "label": "+65 Moedas", "type": "coins", "coins": 65},
	{"tier": 20, "label": "Urbano + 75", "type": "skin", "skin_id": "urban", "weapon_id": "mp5", "coins": 75},
	{"tier": 21, "label": "+60 Moedas", "type": "coins", "coins": 60},
	{"tier": 22, "label": "+65 Moedas", "type": "coins", "coins": 65},
	{"tier": 23, "label": "+70 Moedas", "type": "coins", "coins": 70},
	{"tier": 24, "label": "+75 Moedas", "type": "coins", "coins": 75},
	{"tier": 25, "label": "+100 Moedas", "type": "coins", "coins": 100},
	{"tier": 26, "label": "+80 Moedas", "type": "coins", "coins": 80},
	{"tier": 27, "label": "+90 Moedas", "type": "coins", "coins": 90},
	{"tier": 28, "label": "+100 Moedas", "type": "coins", "coins": 100},
	{"tier": 29, "label": "+120 Moedas", "type": "coins", "coins": 120},
	{"tier": 30, "label": "+180 Moedas", "type": "coins", "coins": 180},
]

const PLAYTIME_MILESTONES := [
	{"id": "pt_2m", "sec": 120, "label": "2 min", "coins": 10, "bp_xp": 40, "skin_id": ""},
	{"id": "pt_5m", "sec": 300, "label": "5 min", "coins": 20, "bp_xp": 75, "skin_id": ""},
	{"id": "pt_15m", "sec": 900, "label": "15 min", "coins": 40, "bp_xp": 140, "skin_id": ""},
	{"id": "pt_30m", "sec": 1800, "label": "30 min", "coins": 75, "bp_xp": 220, "skin_id": ""},
	{"id": "pt_60m", "sec": 3600, "label": "60 min", "coins": 140, "bp_xp": 350, "skin_id": ""},
]

var _sec_accum: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_initialized()

func _process(delta: float) -> void:
	_sec_accum += delta
	if _sec_accum >= 1.0:
		var whole := int(floor(_sec_accum))
		_sec_accum -= float(whole)
		var p := ensure_initialized()
		p["playtime_sec"] = int(p["playtime_sec"]) + whole
		_check_period_resets(p)
		GameData._save_dirty = true
		if int(p["playtime_sec"]) % 10 == 0:
			GameData.flush_save()
		emit_signal("tick_1s")

func _empty_stats() -> Dictionary:
	return {
		"damage": 0,
		"utility_damage": 0,
		"kills": 0,
		"headshots": 0,
		"pistol_kills": 0,
		"auto_kills": 0,
		"rounds_cleared": 0,
	}

func ensure_initialized() -> Dictionary:
	var p: Dictionary = GameData.save_data.get("progression", {})
	if typeof(p) != TYPE_DICTIONARY:
		p = {}
		GameData.save_data["progression"] = p
	var now := int(Time.get_unix_time_from_system())
	if not p.has("star_streak"):
		p["star_streak"] = 0
	if not p.has("daily_stars"):
		p["daily_stars"] = 0
	if typeof(p.get("star_claimed")) != TYPE_ARRAY:
		p["star_claimed"] = []
	if not p.has("star_date"):
		p["star_date"] = Time.get_date_string_from_system()
	if not p.has("bp_xp"):
		p["bp_xp"] = 0
	if typeof(p.get("bp_claimed")) != TYPE_ARRAY:
		p["bp_claimed"] = []
	if not p.has("bp_season_end") or int(p["bp_season_end"]) <= 0:
		p["bp_season_end"] = now + 2592000
	if not p.has("login_streak"):
		p["login_streak"] = 0
	if not p.has("login_last_date"):
		p["login_last_date"] = ""
	if not p.has("playtime_sec"):
		p["playtime_sec"] = 0
	if typeof(p.get("playtime_claimed")) != TYPE_ARRAY:
		p["playtime_claimed"] = []
	if typeof(p.get("periods")) != TYPE_DICTIONARY:
		p["periods"] = {}

	var periods: Dictionary = p["periods"]
	for pk in PERIOD_DURATIONS.keys():
		if typeof(periods.get(pk)) != TYPE_DICTIONARY:
			periods[pk] = {
				"reset_at": now + int(PERIOD_DURATIONS[pk]),
				"stats": _empty_stats(),
				"claimed": {},
			}
		else:
			var pb: Dictionary = periods[pk]
			if typeof(pb.get("stats")) != TYPE_DICTIONARY:
				pb["stats"] = _empty_stats()
			if typeof(pb.get("claimed")) != TYPE_DICTIONARY:
				pb["claimed"] = {}
	_check_period_resets(p)
	return p

func _check_period_resets(p: Dictionary) -> void:
	var now := int(Time.get_unix_time_from_system())
	var today := Time.get_date_string_from_system()
	var day_idx := int(Time.get_unix_time_from_datetime_string(today + "T00:00:00") / 86400)
	if str(p.get("star_date", "")) != today:
		var prev_day_idx := int(p.get("star_streak_day_idx", -1))
		if prev_day_idx >= 0 and (day_idx - prev_day_idx) > 1:
			p["star_streak"] = 0
		p["star_date"] = today
		p["daily_stars"] = 0
		p["star_claimed"] = []
	var periods: Dictionary = p["periods"]
	for pk in PERIOD_DURATIONS.keys():
		var pb: Dictionary = periods[pk]
		if now >= int(pb.get("reset_at", 0)):
			pb["reset_at"] = now + int(PERIOD_DURATIONS[pk])
			pb["stats"] = _empty_stats()
			pb["claimed"] = {}
	if now >= int(p.get("bp_season_end", 0)):
		p["bp_season_end"] = now + 2592000
		p["bp_xp"] = 0
		p["bp_claimed"] = []

func get_time_left_str(period_key: String) -> String:
	var p := ensure_initialized()
	var pb: Dictionary = p["periods"].get(period_key, {})
	var rem := maxi(0, int(pb.get("reset_at", 0)) - int(Time.get_unix_time_from_system()))
	return format_duration(rem, period_key == "weekly" or period_key == "monthly")

func get_season_time_left_str() -> String:
	var p := ensure_initialized()
	var rem := maxi(0, int(p.get("bp_season_end", 0)) - int(Time.get_unix_time_from_system()))
	return format_duration(rem, true)

static func format_duration(total_sec: int, include_days: bool = false) -> String:
	var s := maxi(0, total_sec)
	var d := s / 86400
	var h := (s % 86400) / 3600
	var m := (s % 3600) / 60
	var sec := s % 60
	if include_days:
		return "%02d:%02d:%02d:%02d" % [d, h, m, sec]
	return "%02d:%02d:%02d" % [h + d * 24, m, sec]

# ---------------- Combat & Gameplay Stat Tracking ----------------
func record_combat_hit(dmg: int, killed: bool, is_head: bool, weapon_type: String, is_utility: bool = false) -> void:
	var p := ensure_initialized()
	var periods: Dictionary = p["periods"]
	for pk in PERIOD_DURATIONS.keys():
		var st: Dictionary = periods[pk]["stats"]
		st["damage"] = int(st.get("damage", 0)) + maxi(0, dmg)
		if is_utility:
			st["utility_damage"] = int(st.get("utility_damage", 0)) + maxi(0, dmg)
		if killed:
			st["kills"] = int(st.get("kills", 0)) + 1
			if is_head:
				st["headshots"] = int(st.get("headshots", 0)) + 1
			if weapon_type == "pistol":
				st["pistol_kills"] = int(st.get("pistol_kills", 0)) + 1
			elif weapon_type == "rifle" or weapon_type == "smg":
				st["auto_kills"] = int(st.get("auto_kills", 0)) + 1
	if killed:
		p["bp_xp"] = int(p["bp_xp"]) + (9 if is_head else 6)
	GameData._save_dirty = true
	if Engine.has_singleton("CloudSyncManager") or get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.record_combat_delta(1 if killed else 0, 1 if (killed and is_head) else 0, 0, 0, (9 if is_head else 6) if killed else 0, 0)

func record_round_cleared() -> void:
	var p := ensure_initialized()
	var periods: Dictionary = p["periods"]
	for pk in PERIOD_DURATIONS.keys():
		var st: Dictionary = periods[pk]["stats"]
		st["rounds_cleared"] = int(st.get("rounds_cleared", 0)) + 1
	p["bp_xp"] = int(p["bp_xp"]) + 35
	GameData._save_dirty = true
	if get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.record_combat_delta(0, 0, 1, 0, 35, 0)
		CloudSyncManager.flush_sync("round_end")

## Balanced end-of-match reward scaled by round reached + combat performance (anti-exploit on Round 1).
func award_match_completion(final_round: int, kills: int, headshots: int) -> Dictionary:
	var p := ensure_initialized()
	var r := maxi(1, final_round)
	if r <= 1 and kills < 5:
		return {"xp": 0, "round_xp": 0, "kills_xp": 0, "hs_xp": 0, "combat_xp": 0, "bp_xp": 0, "coins": 0, "leveled_up": false}
	var round_xp := r * 35 + maxi(0, r - 5) * 20
	var kills_xp := mini(kills, 200) * 3
	var hs_xp := mini(headshots, 100) * 2
	var combat_xp := kills_xp + hs_xp
	var total_xp := round_xp + combat_xp
	var bp_xp_gain := int(round(float(total_xp) * 0.75))
	var coins_gain := mini(120, r * 4 + int(kills / 12))
	var prev_lvl := int(GameData.save_data.get("level", 1))
	GameData.add_xp_and_coins(total_xp, coins_gain)
	p["bp_xp"] = int(p.get("bp_xp", 0)) + bp_xp_gain
	GameData.write_save()
	if get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.record_combat_delta(0, 0, 0, total_xp, bp_xp_gain, coins_gain)
		CloudSyncManager.flush_sync("match_end", true)
	var new_lvl := int(GameData.save_data.get("level", 1))
	return {
		"xp": total_xp,
		"round_xp": round_xp,
		"kills_xp": kills_xp,
		"hs_xp": hs_xp,
		"combat_xp": combat_xp,
		"bp_xp": bp_xp_gain,
		"coins": coins_gain,
		"leveled_up": new_lvl > prev_lvl,
		"level": new_lvl,
		"bp_level": get_bp_level(),
	}

# ---------------- Missions & Daily Stars ----------------
func get_missions_for_period(period_key: String) -> Array[Dictionary]:
	var p := ensure_initialized()
	var pb: Dictionary = p["periods"][period_key]
	var st: Dictionary = pb["stats"]
	var cl: Dictionary = pb["claimed"]
	var defs: Array = MISSION_DEFS.get(period_key, [])
	var out: Array[Dictionary] = []
	for d in defs:
		var mid := str(d["id"])
		var cur := mini(int(d["target"]), int(st.get(str(d["stat"]), 0)))
		var is_cl := bool(cl.get(mid, false))
		out.append({
			"id": mid,
			"icon": str(d["icon"]),
			"title": str(d["title"]),
			"cur": cur,
			"target": int(d["target"]),
			"coins": int(d["coins"]),
			"bp_xp": int(d["bp_xp"]),
			"completed": cur >= int(d["target"]),
			"claimed": is_cl,
		})
	return out

func claim_mission(period_key: String, mission_id: String) -> Dictionary:
	var p := ensure_initialized()
	var pb: Dictionary = p["periods"].get(period_key, {})
	if pb.is_empty():
		return {"ok": false, "error": "Período inválido."}
	if bool(pb["claimed"].get(mission_id, false)):
		return {"ok": false, "error": "Missão já resgatada."}
	for d in MISSION_DEFS.get(period_key, []):
		if str(d["id"]) == mission_id:
			var cur := int(pb["stats"].get(str(d["stat"]), 0))
			if cur < int(d["target"]):
				return {"ok": false, "error": "Missão ainda não concluída."}
			pb["claimed"][mission_id] = true
			var coins := int(d["coins"])
			var xp_gain := int(d["bp_xp"])
			GameData.save_data["coins"] = int(GameData.save_data["coins"]) + coins
			p["bp_xp"] = int(p["bp_xp"]) + xp_gain
			if int(p["daily_stars"]) < 7:
				p["daily_stars"] = int(p["daily_stars"]) + 1
				var today := Time.get_date_string_from_system()
				var day_idx := int(Time.get_unix_time_from_datetime_string(today + "T00:00:00") / 86400)
				if int(p.get("star_streak_day_idx", -1)) != day_idx:
					p["star_streak_day_idx"] = day_idx
					p["star_streak"] = int(p.get("star_streak", 0)) + 1
			GameData.write_save()
			if get_node_or_null("/root/CloudSyncManager") != null:
				CloudSyncManager.mark_dirty("mission_claim")
				CloudSyncManager.flush_sync("menu_claim")
			var msg := "Missão resgatada: +%d Moedas • +%d XP Passe • +1 Estrela" % [coins, xp_gain]
			emit_signal("progression_changed", msg, false)
			return {"ok": true, "coins": coins, "bp_xp": xp_gain, "msg": msg}
	return {"ok": false, "error": "Missão não encontrada."}

func claim_star_tier(tier_1_to_7: int) -> Dictionary:
	var p := ensure_initialized()
	if tier_1_to_7 < 1 or tier_1_to_7 > 7:
		return {"ok": false, "error": "Estrela inválida."}
	if int(p["daily_stars"]) < tier_1_to_7:
		return {"ok": false, "error": "Conclua %d missões para liberar a Estrela %d." % [tier_1_to_7, tier_1_to_7]}
	var claimed: Array = p["star_claimed"]
	if claimed.has(tier_1_to_7):
		return {"ok": false, "error": "Estrela já resgatada hoje."}
	claimed.append(tier_1_to_7)
	var reward := int(STAR_REWARDS[tier_1_to_7 - 1])
	GameData.save_data["coins"] = int(GameData.save_data["coins"]) + reward
	GameData.write_save()
	if get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.mark_dirty("star_claim")
		CloudSyncManager.flush_sync("menu_claim")
	var msg := "Estrela %d resgatada: +%d Moedas" % [tier_1_to_7, reward]
	emit_signal("progression_changed", msg, false)
	return {"ok": true, "coins": reward, "msg": msg}

# ---------------- Battle Pass ----------------
func get_bp_level() -> int:
	var p := ensure_initialized()
	return clampi(int(p["bp_xp"]) / BP_XP_PER_TIER, 0, BATTLE_PASS_TIERS.size())

func get_bp_tier_progress() -> int:
	var p := ensure_initialized()
	if get_bp_level() >= BATTLE_PASS_TIERS.size():
		return BP_XP_PER_TIER
	return int(p["bp_xp"]) % BP_XP_PER_TIER

func claim_bp_tier(tier_num: int) -> Dictionary:
	var p := ensure_initialized()
	if tier_num < 1 or tier_num > BATTLE_PASS_TIERS.size():
		return {"ok": false, "error": "Nível inválido."}
	if get_bp_level() < tier_num:
		return {"ok": false, "error": "Alcance o Nível %d do Passe primeiro." % tier_num}
	var claimed: Array = p["bp_claimed"]
	if claimed.has(tier_num):
		return {"ok": false, "error": "Recompensa já resgatada."}
	claimed.append(tier_num)
	var cfg: Dictionary = BATTLE_PASS_TIERS[tier_num - 1]
	var coins := int(cfg.get("coins", 0))
	if coins > 0:
		GameData.save_data["coins"] = int(GameData.save_data["coins"]) + coins
	var skin_txt := ""
	var granted_skin_id := ""
	var granted_weapon_id := ""
	if str(cfg.get("type", "coins")) == "skin":
		var sid := str(cfg["skin_id"])
		var wid := str(cfg["weapon_id"])
		var it := GameData.add_inventory_item(sid, wid, 0, -1.0, false)
		skin_txt = "Skin %s (#%d)" % [str(GameData.WEAPON_SKINS[sid]["name"]), int(it.get("serial", 0))]
		granted_skin_id = sid
		granted_weapon_id = wid
	GameData.write_save()
	if get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.mark_dirty("bp_claim")
		CloudSyncManager.flush_sync("menu_claim")
	var parts: Array[String] = []
	if skin_txt != "":
		parts.append(skin_txt)
	if coins > 0:
		parts.append("+%d Moedas" % coins)
	var msg := "Passe Nível %d resgatado: %s" % [tier_num, " • ".join(parts)]
	emit_signal("progression_changed", msg, false)
	var res := {"ok": true, "coins": coins, "msg": msg}
	if granted_skin_id != "":
		res["skin_id"] = granted_skin_id
		res["weapon_id"] = granted_weapon_id
	return res

func get_claimable_bp_tiers() -> Array[int]:
	var p := ensure_initialized()
	var lvl := get_bp_level()
	var claimed: Array = p.get("bp_claimed", [])
	var out: Array[int] = []
	for tcfg in BATTLE_PASS_TIERS:
		var tnum := int(tcfg["tier"])
		if lvl >= tnum and not claimed.has(tnum):
			out.append(tnum)
	return out

func claim_all_bp_tiers() -> Dictionary:
	var tiers := get_claimable_bp_tiers()
	if tiers.is_empty():
		return {"ok": false, "error": "Nenhum nível do Passe disponível para resgate."}
	var total_coins := 0
	var granted_skins: Array[Dictionary] = []
	var p := ensure_initialized()
	var claimed: Array = p["bp_claimed"]
	for tnum in tiers:
		if claimed.has(tnum):
			continue
		claimed.append(tnum)
		var cfg: Dictionary = BATTLE_PASS_TIERS[tnum - 1]
		var c := int(cfg.get("coins", 0))
		total_coins += c
		if c > 0:
			GameData.save_data["coins"] = int(GameData.save_data["coins"]) + c
		if str(cfg.get("type", "coins")) == "skin":
			var sid := str(cfg["skin_id"])
			var wid := str(cfg["weapon_id"])
			GameData.add_inventory_item(sid, wid, 0, -1.0, false)
			granted_skins.append({"skin_id": sid, "weapon_id": wid, "tier": tnum})
	GameData.write_save()
	var summary := "%d níveis do Passe resgatados" % tiers.size()
	if total_coins > 0:
		summary += " • +%d Moedas" % total_coins
	if not granted_skins.is_empty():
		summary += " • +%d Skins" % granted_skins.size()
	emit_signal("progression_changed", summary, false)
	var res := {"ok": true, "count": tiers.size(), "coins": total_coins, "skins": granted_skins, "msg": summary}
	if not granted_skins.is_empty():
		var top_sk: Dictionary = granted_skins[granted_skins.size() - 1]
		res["skin_id"] = str(top_sk["skin_id"])
		res["weapon_id"] = str(top_sk["weapon_id"])
	return res

func get_claimable_missions_count(period_key: String = "") -> int:
	var count := 0
	var keys: Array = [period_key] if period_key != "" else PERIOD_DURATIONS.keys()
	for pk in keys:
		for m in get_missions_for_period(str(pk)):
			if bool(m["completed"]) and not bool(m["claimed"]):
				count += 1
	return count

func claim_all_missions_in_period(period_key: String) -> Dictionary:
	var list := get_missions_for_period(period_key)
	var claimed_n := 0
	var total_coins := 0
	var total_xp := 0
	for m in list:
		if bool(m["completed"]) and not bool(m["claimed"]):
			var r := claim_mission(period_key, str(m["id"]))
			if bool(r.get("ok", false)):
				claimed_n += 1
				total_coins += int(r.get("coins", 0))
				total_xp += int(r.get("bp_xp", 0))
	if claimed_n == 0:
		return {"ok": false, "error": "Nenhuma missão concluída neste período."}
	var msg := "%d missões resgatadas: +%d Moedas • +%d XP Passe" % [claimed_n, total_coins, total_xp]
	emit_signal("progression_changed", msg, false)
	return {"ok": true, "count": claimed_n, "coins": total_coins, "bp_xp": total_xp, "msg": msg}

func get_claimable_stars_count() -> int:
	var p := ensure_initialized()
	var daily_stars := int(p.get("daily_stars", 0))
	var star_claimed: Array = p.get("star_claimed", [])
	var n := 0
	for idx in range(1, 8):
		if daily_stars >= idx and not star_claimed.has(idx):
			n += 1
	return n

func get_claimable_playtime_milestones() -> Array[Dictionary]:
	var p := ensure_initialized()
	var pt_sec := int(p.get("playtime_sec", 0))
	var cl: Array = p.get("playtime_claimed", [])
	var out: Array[Dictionary] = []
	for m in PLAYTIME_MILESTONES:
		if pt_sec >= int(m["sec"]) and not cl.has(str(m["id"])):
			out.append(m)
	return out

func claim_all_playtime_milestones() -> Dictionary:
	var avail := get_claimable_playtime_milestones()
	if avail.is_empty():
		return {"ok": false, "error": "Nenhum marco de tempo disponível para resgate."}
	var total_coins := 0
	var last_skin := ""
	var last_wep := ""
	for m in avail:
		var r := claim_playtime_milestone(str(m["id"]))
		if bool(r.get("ok", false)):
			total_coins += int(r.get("coins", 0))
			if str(r.get("skin_id", "")) != "":
				last_skin = str(r["skin_id"])
				last_wep = str(r["weapon_id"])
	var msg := "%d marcos de tempo resgatados: +%d Moedas" % [avail.size(), total_coins]
	emit_signal("progression_changed", msg, false)
	var res := {"ok": true, "count": avail.size(), "coins": total_coins, "msg": msg}
	if last_skin != "":
		res["skin_id"] = last_skin
		res["weapon_id"] = last_wep
	return res

func get_tab_badge_counts() -> Dictionary:
	var pass_n := get_claimable_bp_tiers().size()
	var miss_n := get_claimable_missions_count("") + get_claimable_stars_count()
	var daily_n := (1 if can_claim_login() else 0) + get_claimable_playtime_milestones().size()
	return {"pass": pass_n, "missions": miss_n, "daily": daily_n}

# ---------------- Daily Login & Playtime Rewards ----------------
func can_claim_login() -> bool:
	var p := ensure_initialized()
	return str(p.get("login_last_date", "")) != Time.get_date_string_from_system()

func claim_login_reward() -> Dictionary:
	var p := ensure_initialized()
	var today := Time.get_date_string_from_system()
	if str(p.get("login_last_date", "")) == today:
		return {"ok": false, "error": "Login de hoje já foi resgatado! Volte amanhã."}
	var streak := (int(p.get("login_streak", 0)) % 7) + 1
	p["login_streak"] = streak
	p["login_last_date"] = today
	var reward := int(LOGIN_REWARDS[streak - 1])
	GameData.save_data["coins"] = int(GameData.save_data["coins"]) + reward
	var bonus_txt := ""
	var granted_skin := ""
	var granted_wep := ""
	if streak == 7:
		p["bp_xp"] = int(p.get("bp_xp", 0)) + 250
		bonus_txt = " + 250 XP Passe"
	GameData.write_save()
	if get_node_or_null("/root/CloudSyncManager") != null:
		CloudSyncManager.mark_dirty("login_claim")
		CloudSyncManager.flush_sync("menu_claim")
	var msg := "Login Dia %d resgatado: +%d Moedas%s" % [streak, reward, bonus_txt]
	emit_signal("progression_changed", msg, false)
	var res := {"ok": true, "streak": streak, "coins": reward, "msg": msg}
	if granted_skin != "":
		res["skin_id"] = granted_skin
		res["weapon_id"] = granted_wep
	return res

func get_next_playtime_milestone() -> Dictionary:
	var p := ensure_initialized()
	var cl: Array = p["playtime_claimed"]
	for m in PLAYTIME_MILESTONES:
		if not cl.has(str(m["id"])):
			return m
	return {}

func claim_playtime_milestone(mid: String) -> Dictionary:
	var p := ensure_initialized()
	var cl: Array = p["playtime_claimed"]
	if cl.has(mid):
		return {"ok": false, "error": "Recompensa de tempo já resgatada."}
	for m in PLAYTIME_MILESTONES:
		if str(m["id"]) == mid:
			if int(p["playtime_sec"]) < int(m["sec"]):
				return {"ok": false, "error": "Jogue mais %d min para desbloquear." % (int(m["sec"]) / 60)}
			cl.append(mid)
			var coins := int(m["coins"])
			var xp_bonus := int(m.get("bp_xp", 0))
			GameData.save_data["coins"] = int(GameData.save_data["coins"]) + coins
			if xp_bonus > 0:
				p["bp_xp"] = int(p.get("bp_xp", 0)) + xp_bonus
			var extra := (" + %d XP Passe" % xp_bonus) if xp_bonus > 0 else ""
			var granted_skin := ""
			var granted_wep := ""
			if str(m.get("skin_id", "")) != "":
				var sid := str(m["skin_id"])
				var wid := str(m["weapon_id"])
				var it := GameData.add_inventory_item(sid, wid, 0, -1.0, false)
				var sname := str(GameData.WEAPON_SKINS.get(sid, {}).get("name", sid))
				extra = " + Skin %s (#%d)" % [sname, int(it.get("serial", 0))]
				granted_skin = sid
				granted_wep = wid
			GameData.write_save()
			if get_node_or_null("/root/CloudSyncManager") != null:
				CloudSyncManager.mark_dirty("playtime_claim")
				CloudSyncManager.flush_sync("menu_claim")
			var msg := "Tempo de Jogo (%s) resgatado: +%d Moedas%s" % [str(m["label"]), coins, extra]
			emit_signal("progression_changed", msg, false)
			var res := {"ok": true, "coins": coins, "msg": msg}
			if granted_skin != "":
				res["skin_id"] = granted_skin
				res["weapon_id"] = granted_wep
			return res
	return {"ok": false, "error": "Marco inválido."}
