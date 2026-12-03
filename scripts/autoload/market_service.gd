extends Node

# Manages Server Login/Registration, Cloud Save + P2P Marketplace across Web/Desktop via Supabase Edge Function
# (https://lamzmuqetigcjecikhpd.supabase.co/functions/v1/cody-api) with seamless offline fallback (user://market_shared_db.json).
const LOCAL_DB_PATH := "user://market_shared_db.json"
const SUPABASE_URL := "https://lamzmuqetigcjecikhpd.supabase.co"
const DEFAULT_API_BASE := "https://lamzmuqetigcjecikhpd.supabase.co/functions/v1/cody-api"
const MARKET_FEE_RATE := 0.05

static func calc_fee_breakdown(price: int) -> Dictionary:
	var p := maxi(0, price)
	var fee := int(floor(float(p) * MARKET_FEE_RATE)) if p >= 20 else 0
	return {"price": p, "fee": fee, "net": maxi(1, p - fee) if p > 0 else 0}

signal auth_changed(logged_in: bool)
signal market_updated(status_msg: String)
signal _http_job_done(job_id: int)

const HTTP_POOL_SIZE := 4
const HTTP_TIMEOUT_SEC := 8.0
const LISTINGS_CACHE_TTL_MS := 18000
const PROFILE_CACHE_TTL_MS := 20000
const ACTION_DEBOUNCE_MS := 450

var api_base: String = DEFAULT_API_BASE
var supabase_anon_key: String = ""
var server_mode: String = "checking" # "online_http", "local_node"
var auth_token: String = ""
var current_user: Dictionary = {} # {username, display_name, coins, sales_count, sales_volume, purchases_count, purchases_volume}
var cached_listings: Array[Dictionary] = []
var cached_profile: Dictionary = {}
var cached_transactions: Array[Dictionary] = []
var cached_my_listings: Array[Dictionary] = []

var _http_busy: bool = false
var _last_action_msec: int = 0
var _last_action_key: String = ""
var _last_server_coins: int = -1
var allow_headless_http: bool = false

var _http_pool: Array[HTTPRequest] = []
var _http_slot_busy: Array[bool] = []
var _http_queue: Array[Dictionary] = []
var _http_results: Dictionary = {}
var _next_job_id: int = 1

var _listings_cached_at_ms: int = 0
var _profile_cached_at_ms: int = 0
var _profile_cached_user: String = ""

func is_supabase_backend() -> bool:
	return api_base.contains(".supabase.co")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_http_pool()
	var env_key := OS.get_environment("SUPABASE_ANON_KEY")
	if env_key != "":
		supabase_anon_key = env_key
	elif str(GameData.save_data.get("supabase_anon_key", "")) != "":
		supabase_anon_key = str(GameData.save_data.get("supabase_anon_key", ""))
	# Restore previous session token if user checked "Manter conectado"
	var acc: Dictionary = GameData.save_data.get("account", {})
	if typeof(acc) == TYPE_DICTIONARY and str(acc.get("token", "")) != "":
		auth_token = str(acc["token"])
		current_user = acc.get("user", {}).duplicate(true)
		if current_user.has("coins"):
			_last_server_coins = int(current_user["coins"])

func is_logged_in() -> bool:
	return auth_token != "" and not current_user.is_empty()

func get_username() -> String:
	return str(current_user.get("username", ""))

func get_display_name() -> String:
	return str(current_user.get("display_name", get_username()))

func _headers_with_auth() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	if supabase_anon_key != "":
		h.append("apikey: " + supabase_anon_key)
	if auth_token != "":
		h.append("Authorization: Bearer " + auth_token)
	return h

func _ensure_http_pool() -> void:
	if not _http_pool.is_empty():
		return
	for i in HTTP_POOL_SIZE:
		var req := HTTPRequest.new()
		req.name = "PoolReq_%d" % i
		req.timeout = HTTP_TIMEOUT_SEC
		add_child(req)
		_http_pool.append(req)
		_http_slot_busy.append(false)

func invalidate_market_cache() -> void:
	_listings_cached_at_ms = 0
	_profile_cached_at_ms = 0
	_profile_cached_user = ""

func _is_action_debounced(action_key: String = "") -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var now := Time.get_ticks_msec()
	if action_key != "" and action_key == _last_action_key and (now - _last_action_msec) < ACTION_DEBOUNCE_MS:
		return true
	_last_action_key = action_key
	_last_action_msec = now
	return false

func _acquire_pool_slot() -> int:
	_ensure_http_pool()
	for i in _http_pool.size():
		if not _http_slot_busy[i]:
			return i
	return -1

func _pump_http_queue() -> void:
	while not _http_queue.is_empty():
		var slot := _acquire_pool_slot()
		if slot < 0:
			return
		var job: Dictionary = _http_queue.pop_front()
		_run_pooled_job(slot, job)

func _run_pooled_job(slot: int, job: Dictionary) -> void:
	_http_slot_busy[slot] = true
	var req := _http_pool[slot]
	req.timeout = float(job.get("timeout", HTTP_TIMEOUT_SEC))
	var url := str(job["url"])
	var method := int(job["method"])
	var payload := str(job["payload"])
	var job_id := int(job["id"])
	var out: Dictionary = {"_offline": true}

	for attempt in 2:
		var t0_ms := Time.get_ticks_msec()
		var err := req.request(url, _headers_with_auth(), method, payload)
		if err != OK:
			out = {"_offline": true}
			break
		var result: Array = await req.request_completed
		if int(result[0]) == HTTPRequest.RESULT_TIMEOUT and (Time.get_ticks_msec() - t0_ms) < 1200 and attempt == 0:
			await get_tree().process_frame
			continue
		var req_res := int(result[0])
		var code := int(result[1])
		var raw_body: PackedByteArray = result[3]
		if req_res != HTTPRequest.RESULT_SUCCESS or code == 0:
			out = {"_offline": true}
			break
		if code == 401 and auth_token != "":
			logout()
			out = {"ok": false, "error": "Sessão expirada. Entre novamente."}
			break
		server_mode = "online_http"
		var text := raw_body.get_string_from_utf8()
		var parsed = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			if code == 404 and str(parsed.get("code", "")) == "NOT_FOUND":
				out = {"_offline": true}
				break
			var srv_anon := str(parsed.get("supabase_anon_key", ""))
			if srv_anon != "" and supabase_anon_key != srv_anon:
				supabase_anon_key = srv_anon
				GameData.save_data["supabase_anon_key"] = srv_anon
				GameData._save_dirty = true
			out = parsed
		else:
			out = {"ok": false, "error": "Resposta inválida (%d)" % code}
		break

	_http_slot_busy[slot] = false
	_http_results[job_id] = out
	emit_signal("_http_job_done", job_id)
	_pump_http_queue()

func _http_request(method: int, path: String, body: Dictionary = {}, allow_probe: bool = false, priority: int = 1, timeout_sec: float = HTTP_TIMEOUT_SEC) -> Dictionary:
	# Skip external HTTP wait during headless verify or once offline local_node is confirmed
	if DisplayServer.get_name() == "headless" and not allow_headless_http:
		return {"_offline": true}
	if server_mode == "local_node" and not allow_probe:
		return {"_offline": true}
	var url := api_base + path
	var payload := JSON.stringify(body) if not body.is_empty() or method == HTTPClient.METHOD_POST else ""
	var job_id := _next_job_id
	_next_job_id += 1
	var job := {
		"id": job_id,
		"url": url,
		"method": method,
		"payload": payload,
		"priority": priority,
		"timeout": timeout_sec,
	}
	# Insert sorted by priority (0 = highest, 2 = background)
	var inserted := false
	for idx in _http_queue.size():
		if int(_http_queue[idx]["priority"]) > priority:
			_http_queue.insert(idx, job)
			inserted = true
			break
	if not inserted:
		_http_queue.append(job)
	_pump_http_queue()
	while not _http_results.has(job_id):
		var done_id: int = await _http_job_done
		if done_id == job_id:
			break
	var res: Dictionary = _http_results.get(job_id, {"_offline": true})
	_http_results.erase(job_id)
	return res

# ---------------- Local Fallback DB (exact parity with market_server.py) ----------------
func _normalize_db_wear(db: Dictionary) -> bool:
	var changed := false
	for raw_lst in db.get("listings", []):
		if typeof(raw_lst) == TYPE_DICTIONARY:
			var qi := GameData.quality_from_float(float(raw_lst.get("float_val", 0.25)))
			if str(raw_lst.get("quality", "")) != str(qi[0]) or str(raw_lst.get("qcode", "")) != str(qi[1]):
				raw_lst["quality"] = str(qi[0])
				raw_lst["qcode"] = str(qi[1])
				changed = true
	return changed

func _load_local_db() -> Dictionary:
	if FileAccess.file_exists(LOCAL_DB_PATH):
		var f := FileAccess.open(LOCAL_DB_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("users") and parsed.has("listings"):
				if _normalize_db_wear(parsed):
					_save_local_db(parsed)
				return parsed
	var db := {
		"next_listing_id": 100,
		"next_serial": 4000,
		"users": {
			"polaceek": {"username": "polaceek", "display_name": "Polaceek", "pw_hash": "locked", "coins": 1200, "sales_count": 3, "sales_volume": 1250, "purchases_count": 2, "purchases_volume": 410},
			"dargjf08": {"username": "dargjf08", "display_name": "Dargjf08", "pw_hash": "locked", "coins": 900, "sales_count": 1, "sales_volume": 165, "purchases_count": 0, "purchases_volume": 0},
			"zrubyxx": {"username": "zrubyxx", "display_name": "ZrubyXx", "pw_hash": "locked", "coins": 1500, "sales_count": 2, "sales_volume": 1230, "purchases_count": 1, "purchases_volume": 200},
			"misteriyad": {"username": "misteriyad", "display_name": "Misteriyad_Real", "pw_hash": "locked", "coins": 2100, "sales_count": 4, "sales_volume": 1400, "purchases_count": 1, "purchases_volume": 350},
		},
		"sessions": {},
		"listings": [
			{"id": "lst_1", "skin_id": "angel", "weapon_id": "awp", "serial": 730, "float_val": 0.063292, "quality": "Nova de Fábrica", "qcode": "FN", "price": 620, "seller": "misteriyad", "seller_display": "Misteriyad_Real"},
			{"id": "lst_2", "skin_id": "magma", "weapon_id": "tacticalShotgun", "serial": 913, "float_val": 0.039217, "quality": "Nova de Fábrica", "qcode": "FN", "price": 540, "seller": "zrubyxx", "seller_display": "ZrubyXx"},
			{"id": "lst_3", "skin_id": "black_hole", "weapon_id": "energy", "serial": 112, "float_val": 0.048110, "quality": "Nova de Fábrica", "qcode": "FN", "price": 1250, "seller": "misteriyad", "seller_display": "Misteriyad_Real"},
			{"id": "lst_4", "skin_id": "butterfly", "weapon_id": "aug", "serial": 744, "float_val": 0.240264, "quality": "Testada em Campo", "qcode": "FT", "price": 260, "seller": "polaceek", "seller_display": "Polaceek"},
			{"id": "lst_5", "skin_id": "ocean", "weapon_id": "autoShotgun", "serial": 2041, "float_val": 0.134777, "quality": "Pouco Usada", "qcode": "MW", "price": 165, "seller": "dargjf08", "seller_display": "Dargjf08"},
			{"id": "lst_6", "skin_id": "inferno", "weapon_id": "ak47", "serial": 3250, "float_val": 0.312500, "quality": "Testada em Campo", "qcode": "FT", "price": 135, "seller": "polaceek", "seller_display": "Polaceek"},
			{"id": "lst_7", "skin_id": "gold", "weapon_id": "revolver", "serial": 418, "float_val": 0.052140, "quality": "Nova de Fábrica", "qcode": "FN", "price": 780, "seller": "misteriyad", "seller_display": "Misteriyad_Real"},
			{"id": "lst_8", "skin_id": "sandsea", "weapon_id": "scar", "serial": 509, "float_val": 0.418200, "quality": "Bem Desgastada", "qcode": "WW", "price": 210, "seller": "zrubyxx", "seller_display": "ZrubyXx"},
			{"id": "lst_9", "skin_id": "dragon", "weapon_id": "awp", "serial": 612, "float_val": 0.625772, "quality": "Veterana de Guerra", "qcode": "BS", "price": 420, "seller": "dargjf08", "seller_display": "Dargjf08"},
		],
		"transactions": [],
	}
	_save_local_db(db)
	return db

func _save_local_db(db: Dictionary) -> void:
	var f := FileAccess.open(LOCAL_DB_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(db, "\t"))

func _save_session() -> void:
	GameData.save_data["account"] = {"token": auth_token, "user": current_user}
	GameData.write_save()

func _apply_server_wallet(srv_user: Dictionary) -> void:
	if srv_user.is_empty():
		return
	current_user = srv_user.duplicate(true)
	var srv_coins := int(current_user.get("coins", GameData.save_data["coins"]))
	if _last_server_coins < 0:
		_last_server_coins = srv_coins
		GameData.save_data["coins"] = srv_coins
		_save_session()
		return
	var local_coins := int(GameData.save_data["coins"])
	var local_delta := local_coins - _last_server_coins
	var merged := maxi(0, srv_coins + local_delta)
	GameData.save_data["coins"] = merged
	_last_server_coins = srv_coins
	_save_session()
	if local_delta != 0:
		await sync_wallet_to_server()

func register(raw_user: String, password: String, confirm_password: String = "") -> Dictionary:
	if _http_busy:
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	var uname := raw_user.strip_edges().to_lower()
	if uname.length() < 3:
		return {"ok": false, "error": "Nickname precisa ter pelo menos 3 caracteres."}
	if password.length() < 4:
		return {"ok": false, "error": "Senha precisa ter pelo menos 4 caracteres."}
	if confirm_password != "" and confirm_password != password:
		return {"ok": false, "error": "As senhas não conferem."}
	_http_busy = true
	var payload := {
		"username": raw_user,
		"display_name": raw_user.strip_edges(),
		"password": password,
		"confirm_password": confirm_password if confirm_password != "" else password,
		"coins": int(GameData.save_data["coins"]),
		"local_coins": int(GameData.save_data["coins"]),
	}
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/auth/register", payload)
	if resp.has("_offline"):
		server_mode = "local_node"
		if uname.length() < 3 or password.length() < 4:
			_http_busy = false
			return {"ok": false, "error": "Nickname (mín. 3) e senha (mín. 4) inválidos."}
		var db := _load_local_db()
		var users: Dictionary = db["users"]
		if users.has(uname):
			_http_busy = false
			return {"ok": false, "error": "Usuário já cadastrado. Clique em ENTRAR!"}
		users[uname] = {
			"username": uname,
			"display_name": raw_user.strip_edges(),
			"pw_hash": password.sha256_text(),
			"coins": int(GameData.save_data["coins"]),
			"sales_count": 0, "sales_volume": 0,
			"purchases_count": 0, "purchases_volume": 0,
		}
		var tok := "loc_" + str(Time.get_unix_time_from_system()) + "_" + uname
		db["sessions"][tok] = uname
		_save_local_db(db)
		resp = {"ok": true, "token": tok, "user": users[uname]}
	if bool(resp.get("ok", false)):
		auth_token = str(resp["token"])
		current_user = (resp["user"] as Dictionary).duplicate(true)
		_last_server_coins = int(current_user.get("coins", GameData.save_data["coins"]))
		GameData.save_data["coins"] = _last_server_coins
		_save_session()
		emit_signal("auth_changed", true)
	_http_busy = false
	return resp

func login(raw_user: String, password: String) -> Dictionary:
	if _http_busy:
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	_http_busy = true
	var uname := raw_user.strip_edges().to_lower()
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/auth/login", {"username": raw_user, "password": password})
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var users: Dictionary = db["users"]
		if not users.has(uname):
			_http_busy = false
			return {"ok": false, "error": "Usuário não encontrado. Crie sua conta primeiro!"}
		var u: Dictionary = users[uname]
		if str(u["pw_hash"]) != password.sha256_text():
			_http_busy = false
			return {"ok": false, "error": "Senha incorreta."}
		var tok := "loc_" + str(Time.get_unix_time_from_system()) + "_" + uname
		db["sessions"][tok] = uname
		_save_local_db(db)
		resp = {"ok": true, "token": tok, "user": u}
	if bool(resp.get("ok", false)):
		auth_token = str(resp["token"])
		current_user = (resp["user"] as Dictionary).duplicate(true)
		_last_server_coins = int(current_user.get("coins", GameData.save_data["coins"]))
		GameData.save_data["coins"] = _last_server_coins
		_save_session()
		emit_signal("auth_changed", true)
	_http_busy = false
	return resp

func logout() -> void:
	if auth_token != "" and server_mode == "online_http":
		_http_request(HTTPClient.METHOD_POST, "/api/auth/logout", {})
	auth_token = ""
	_last_server_coins = -1
	current_user.clear()
	cached_listings.clear()
	cached_profile.clear()
	cached_transactions.clear()
	cached_my_listings.clear()
	invalidate_market_cache()
	GameData.save_data["account"] = {"token": "", "user": {}}
	GameData.write_save()
	emit_signal("auth_changed", false)

func sync_wallet_to_server() -> void:
	if not is_logged_in():
		return
	var coins := int(GameData.save_data["coins"])
	var p: Dictionary = GameData.save_data.get("progression", {})
	var sync_payload := {
		"coins": coins,
		"best_round": int(GameData.save_data.get("best_round", 0)),
		"save_json": {
			"level": int(GameData.save_data.get("level", 1)),
			"xp": int(GameData.save_data.get("xp", 0)),
			"equipped_weapon": str(GameData.save_data.get("equipped_weapon", "ak47")),
			"best_round": int(GameData.save_data.get("best_round", 0)),
			"bp_xp": int(p.get("bp_xp", 0)),
			"bp_claimed": p.get("bp_claimed", []),
		},
	}
	await sync_wallet_batch(sync_payload)

func sync_wallet_batch(sync_payload: Dictionary) -> Dictionary:
	if not is_logged_in():
		return {"ok": false}
	var coins := int(sync_payload.get("coins", GameData.save_data.get("coins", 0)))
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/wallet/sync", sync_payload, false, 0)
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var uname := get_username()
		if db["users"].has(uname):
			db["users"][uname]["coins"] = coins
			_save_local_db(db)
			current_user = db["users"][uname].duplicate(true)
			_last_server_coins = coins
	elif bool(resp.get("ok", false)) and resp.has("user"):
		current_user = (resp["user"] as Dictionary).duplicate(true)
		_last_server_coins = int(current_user.get("coins", coins))
	return resp

func fetch_listings(allow_probe: bool = false, force_refresh: bool = false) -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "error": "Login necessário."}
	var now_ms := Time.get_ticks_msec()
	if not force_refresh and not allow_probe and _listings_cached_at_ms > 0 and (now_ms - _listings_cached_at_ms) < LISTINGS_CACHE_TTL_MS and not cached_listings.is_empty():
		return {"ok": true, "listings": cached_listings, "user": current_user, "_cached": true}
	var resp := await _http_request(HTTPClient.METHOD_GET, "/api/market/listings?limit=24", {}, allow_probe, 2)
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		resp = {"ok": true, "listings": db["listings"], "user": db["users"].get(get_username(), current_user)}
	if bool(resp.get("ok", false)):
		cached_listings.clear()
		for it in resp["listings"]:
			if it is Dictionary:
				cached_listings.append(it)
		_listings_cached_at_ms = Time.get_ticks_msec()
		if resp.has("user"):
			await _apply_server_wallet(resp["user"] as Dictionary)
	return resp

func sell_inventory_item(item_uid: String, price: int) -> Dictionary:
	if _http_busy or _is_action_debounced("sell:" + item_uid):
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	if not is_logged_in():
		return {"ok": false, "error": "Faça login para vender itens."}
	var inv_item := GameData.find_inventory_item(item_uid)
	if inv_item.is_empty():
		return {"ok": false, "error": "Item não encontrado no inventário."}
	if price < 10 or price > 100_000_000:
		return {"ok": false, "error": "Preço deve ficar entre 10 e 100.000.000 moedas."}

	_http_busy = true
	var payload := inv_item.duplicate()
	payload["price"] = price
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/market/sell", payload)
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var lid := "lst_%d" % int(db["next_listing_id"])
		db["next_listing_id"] = int(db["next_listing_id"]) + 1
		var qi := GameData.quality_from_float(float(inv_item.get("float_val", 0.15)))
		var listing := {
			"id": lid,
			"item_uid": item_uid,
			"skin_id": str(inv_item["skin_id"]),
			"weapon_id": str(inv_item["weapon_id"]),
			"serial": int(inv_item["serial"]),
			"float_val": float(inv_item["float_val"]),
			"quality": str(qi[0]),
			"qcode": str(qi[1]),
			"price": price,
			"seller": get_username(),
			"seller_display": get_display_name(),
		}
		(db["listings"] as Array).insert(0, listing)
		_save_local_db(db)
		resp = {"ok": true, "listing": listing, "user": db["users"].get(get_username(), current_user)}

	if bool(resp.get("ok", false)):
		invalidate_market_cache()
		GameData.remove_inventory_item(item_uid)
		emit_signal("market_updated", "Anúncio publicado por %d moedas!" % price)
	_http_busy = false
	return resp

func update_listing_price(listing_id: String, new_price: int) -> Dictionary:
	if _http_busy or _is_action_debounced("price:" + listing_id):
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	if not is_logged_in():
		return {"ok": false, "error": "Login necessário."}
	if new_price < 10 or new_price > 100_000_000:
		return {"ok": false, "error": "Preço deve ficar entre 10 e 100.000.000 moedas."}
	_http_busy = true
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/market/price", {"listing_id": listing_id, "price": new_price})
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var updated := {}
		for lst in db["listings"]:
			if str(lst.get("id", "")) == listing_id and str(lst.get("seller", "")) == get_username():
				lst["price"] = new_price
				updated = lst
				break
		if updated.is_empty():
			_http_busy = false
			return {"ok": false, "error": "Anúncio não encontrado ou sem permissão."}
		_save_local_db(db)
		resp = {"ok": true, "listing": updated, "user": db["users"].get(get_username(), current_user)}
	if bool(resp.get("ok", false)):
		invalidate_market_cache()
		emit_signal("market_updated", "Preço atualizado para %d moedas." % new_price)
	_http_busy = false
	return resp

func buy_listing(listing_id: String) -> Dictionary:
	if _http_busy or _is_action_debounced("buy:" + listing_id):
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	if not is_logged_in():
		return {"ok": false, "error": "Faça login para comprar itens."}
	_http_busy = true
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/market/buy", {"listing_id": listing_id, "client_coins": int(GameData.save_data.get("coins", 0))}, false, 0)
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var listings: Array = db["listings"]
		var found_idx := -1
		for i in listings.size():
			if str(listings[i]["id"]) == listing_id:
				found_idx = i
				break
		if found_idx < 0:
			_http_busy = false
			return {"ok": false, "error": "Este item já foi comprado."}
		var item: Dictionary = listings[found_idx]
		if str(item["seller"]) == get_username():
			_http_busy = false
			return {"ok": false, "error": "Você não pode comprar seu próprio item (use Cancelar)."}
		var price := int(item["price"])
		var uname := get_username()
		if not db["users"].has(uname):
			db["users"][uname] = {
				"username": uname, "display_name": get_display_name(), "pw_hash": "",
				"coins": int(GameData.save_data["coins"]), "sales_count": 0, "sales_volume": 0,
				"purchases_count": 0, "purchases_volume": 0,
			}
		var buyer_u: Dictionary = db["users"][uname]
		buyer_u["coins"] = int(GameData.save_data.get("coins", buyer_u.get("coins", 0)))
		if int(buyer_u["coins"]) < price:
			_http_busy = false
			return {"ok": false, "error": "Moedas insuficientes (precisa de %d moedas)." % price}
		var fee_info := calc_fee_breakdown(price)
		var seller_net := int(fee_info["net"])
		listings.remove_at(found_idx)
		buyer_u["coins"] = int(buyer_u["coins"]) - price
		buyer_u["purchases_count"] = int(buyer_u.get("purchases_count", 0)) + 1
		buyer_u["purchases_volume"] = int(buyer_u.get("purchases_volume", 0)) + price
		if db["users"].has(str(item["seller"])):
			var su: Dictionary = db["users"][str(item["seller"])]
			su["coins"] = int(su.get("coins", 0)) + seller_net
			su["sales_count"] = int(su.get("sales_count", 0)) + 1
			su["sales_volume"] = int(su.get("sales_volume", 0)) + seller_net
		var tx := {
			"id": "tx_%d" % (db["transactions"].size() + 1),
			"skin_id": item["skin_id"],
			"weapon_id": item["weapon_id"],
			"serial": item["serial"],
			"float_val": item["float_val"],
			"quality": item["quality"],
			"qcode": str(item.get("qcode", "FT")),
			"price": price,
			"fee": int(fee_info["fee"]),
			"seller_net": seller_net,
			"seller": item["seller"],
			"buyer": uname,
			"date": Time.get_datetime_string_from_system().substr(5, 11),
		}
		db["transactions"].append(tx)
		_save_local_db(db)
		resp = {"ok": true, "bought": item, "tx": tx, "user": buyer_u}

	if bool(resp.get("ok", false)):
		invalidate_market_cache()
		var b: Dictionary = resp.get("bought", resp.get("listing", {}))
		var sid := str(b.get("skin_id", "standard"))
		GameData.add_inventory_item(sid, str(b.get("weapon_id", "rifle")), int(b.get("serial", 0)), float(b.get("float_val", 0.15)))
		current_user = (resp["user"] as Dictionary).duplicate(true)
		_last_server_coins = int(current_user.get("coins", GameData.save_data["coins"]))
		GameData.save_data["coins"] = _last_server_coins
		_save_session()
		var sname := str(GameData.WEAPON_SKINS.get(sid, {"name": sid})["name"])
		emit_signal("market_updated", "Comprado %s!" % sname)
	_http_busy = false
	return resp

func cancel_listing(listing_id: String) -> Dictionary:
	if _http_busy or _is_action_debounced("cancel:" + listing_id):
		return {"ok": false, "error": "Operação em andamento, aguarde."}
	if not is_logged_in():
		return {"ok": false, "error": "Login necessário."}
	_http_busy = true
	var resp := await _http_request(HTTPClient.METHOD_POST, "/api/market/cancel", {"listing_id": listing_id})
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var listings: Array = db["listings"]
		var removed: Dictionary = {}
		for i in listings.size():
			if str(listings[i]["id"]) == listing_id and str(listings[i]["seller"]) == get_username():
				removed = listings[i]
				listings.remove_at(i)
				break
		if removed.is_empty():
			_http_busy = false
			return {"ok": false, "error": "Anúncio não encontrado."}
		_save_local_db(db)
		resp = {"ok": true, "returned": removed, "user": db["users"].get(get_username(), current_user)}

	if bool(resp.get("ok", false)):
		invalidate_market_cache()
		var ret: Dictionary = resp.get("returned", resp.get("listing", {}))
		GameData.add_inventory_item(str(ret.get("skin_id", "standard")), str(ret.get("weapon_id", "rifle")), int(ret.get("serial", 0)), float(ret.get("float_val", 0.15)))
		emit_signal("market_updated", "Anúncio cancelado e devolvido ao inventário.")
	_http_busy = false
	return resp

func fetch_profile(query_user: String = "", force_refresh: bool = false) -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "error": "Login necessário."}
	var target := query_user.strip_edges().to_lower()
	if target == "":
		target = get_username()
	var now_ms := Time.get_ticks_msec()
	if not force_refresh and _profile_cached_user == target and _profile_cached_at_ms > 0 and (now_ms - _profile_cached_at_ms) < PROFILE_CACHE_TTL_MS and not cached_profile.is_empty():
		return {"ok": true, "profile": cached_profile, "transactions": cached_transactions, "listings": cached_my_listings, "_cached": true}
	var resp := await _http_request(HTTPClient.METHOD_GET, "/api/profile?username=" + target.uri_encode() + "&limit=24", {}, false, 2)
	if resp.has("_offline"):
		server_mode = "local_node"
		var db := _load_local_db()
		var users: Dictionary = db["users"]
		var matched_key := ""
		if users.has(target):
			matched_key = target
		else:
			for uk in users.keys():
				if target in uk.to_lower() or target in str(users[uk]["display_name"]).to_lower():
					matched_key = uk
					break
		if matched_key == "":
			return {"ok": false, "error": "Usuário não encontrado."}
		var txs: Array = []
		for t in db["transactions"]:
			if str(t["seller"]) == matched_key or str(t["buyer"]) == matched_key:
				txs.append(t)
		txs.reverse()
		var my_lsts: Array = []
		for l in db["listings"]:
			if str(l["seller"]) == matched_key:
				my_lsts.append(l)
		resp = {"ok": true, "profile": users[matched_key], "transactions": txs, "listings": my_lsts}

	if bool(resp.get("ok", false)):
		cached_profile = (resp["profile"] as Dictionary).duplicate(true)
		cached_transactions.clear()
		for t in resp["transactions"]:
			cached_transactions.append(t)
		cached_my_listings.clear()
		for l in resp["listings"]:
			cached_my_listings.append(l)
		_profile_cached_user = target
		_profile_cached_at_ms = Time.get_ticks_msec()
	return resp
