extends Node

## Public Championship & Creator SDK for COD Zombies (`Voxel_Zombie_Godot`).
## Allows third-party developers and tournament organizers to register custom weapons,
## skins, zombies, maps, mutators, resource packs (.pck), and export signed run telemetry.

const SDK_VERSION := "1.0.0"
const API_LEVEL := 1
const MOD_SCAN_DIRS: Array[String] = ["res://mods", "user://mods"]
const RUNS_DIR := "user://sdk_runs"

signal sdk_ready()
signal mod_loaded(mod_id: String, manifest: Dictionary)
signal mutator_changed(mutator_id: String)
signal weapon_registered(id: String)
signal skin_registered(id: String)
signal zombie_registered(id: String)
signal map_registered(id: String)
signal match_started(map_id: String, match_seed: int, mutator_id: String)
signal round_started(round_num: int)
signal zombie_killed(z_type: String, weapon_id: String, is_headshot: bool, dmg: int)
signal match_ended(summary: Dictionary)
signal server_run_verified(result: Dictionary)

var mutators: Dictionary = {
	"standard": {
		"id": "standard",
		"name": "Padrão Oficial",
		"desc": "Regras oficiais balanceadas para ranqueamento de campeonato.",
		"player_dmg_mult": 1.0,
		"head_mult": 1.0,
		"body_mult": 1.0,
		"zombie_hp_mult": 1.0,
		"zombie_speed_mult": 1.0,
		"spawn_rate_mult": 1.0,
		"gravity_mult": 1.0,
		"jump_mult": 1.0,
		"reward_mult": 1.0,
	},
	"pro_headshot": {
		"id": "pro_headshot",
		"name": "Campeonato Precisão",
		"desc": "Headshots causam 2.5x de dano; tiros no corpo causam apenas 0.45x.",
		"player_dmg_mult": 1.0,
		"head_mult": 2.5,
		"body_mult": 0.45,
		"zombie_hp_mult": 1.0,
		"zombie_speed_mult": 1.08,
		"spawn_rate_mult": 1.0,
		"gravity_mult": 1.0,
		"jump_mult": 1.0,
		"reward_mult": 1.25,
	},
	"turbo_horde": {
		"id": "turbo_horde",
		"name": "Campeonato Horda Turbo",
		"desc": "Zumbis +25% velozes e spawns 30% mais rápidos; +25% XP/Moedas e +20% Dano.",
		"player_dmg_mult": 1.20,
		"head_mult": 1.15,
		"body_mult": 1.0,
		"zombie_hp_mult": 0.95,
		"zombie_speed_mult": 1.25,
		"spawn_rate_mult": 1.30,
		"gravity_mult": 1.0,
		"jump_mult": 1.0,
		"reward_mult": 1.25,
	},
	"low_grav": {
		"id": "low_grav",
		"name": "Arena Gravidade Lunar",
		"desc": "Gravidade reduzida (0.58x) e super-pulo (+25%) para manobras aéreas.",
		"player_dmg_mult": 1.0,
		"head_mult": 1.0,
		"body_mult": 1.0,
		"zombie_hp_mult": 1.05,
		"zombie_speed_mult": 1.05,
		"spawn_rate_mult": 1.0,
		"gravity_mult": 0.58,
		"jump_mult": 1.25,
		"reward_mult": 1.10,
	},
}

var discovered_mods: Dictionary = {}   # mod_id -> manifest + {"path", "enabled", "source"}
var active_mod_ids: Array[String] = []
var sdk_weapon_ids: Array[String] = []
var sdk_skin_ids: Array[String] = []
var sdk_zombie_ids: Array[String] = []
var sdk_map_ids: Array[String] = []
var custom_map_scenes: Dictionary = {} # map_id -> scene_path
var _mod_instances: Array[RefCounted] = []

var _base_weapons: Dictionary = {}
var _base_skins: Dictionary = {}
var _base_zombies: Dictionary = {}
var _base_maps: Dictionary = {}
var _base_rot_y: Dictionary = {}
var _base_mutators: Dictionary = {}

var _current_run: Dictionary = {}
var last_run_report: Dictionary = {}
var last_server_proof: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base_weapons = GameData.WEAPONS.duplicate(true)
	_base_skins = GameData.WEAPON_SKINS.duplicate(true)
	_base_zombies = GameData.ZOMBIES.duplicate(true)
	_base_maps = GameData.MAPS.duplicate(true)
	_base_rot_y = GameData.WEAPON_ROT_Y.duplicate(true)
	_base_mutators = mutators.duplicate(true)
	_ensure_user_dirs()
	reload_mods()
	emit_signal("sdk_ready")

func _ensure_user_dirs() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://mods"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RUNS_DIR))

func _is_safe_id(s: String) -> bool:
	if s.length() < 2 or s.length() > 36:
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		var ok := (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or c == 95
		if not ok:
			return false
	return true

func _is_safe_res_path(p: String) -> bool:
	if p == "" or ".." in p:
		return false
	return p.begins_with("res://") or p.begins_with("user://")

func _to_vec3(v: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and (v as Array).size() >= 3:
		var a := v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

func _to_color(v: Variant, fallback: Color = Color.WHITE) -> Color:
	if v is Color:
		return v
	if v is String and Color.html_is_valid(str(v)):
		return Color(str(v))
	return fallback

func get_active_mutator_id() -> String:
	var mid := str(GameData.save_data.get("sdk_mutator", "standard"))
	return mid if mutators.has(mid) else "standard"

func get_active_mutator() -> Dictionary:
	return mutators.get(get_active_mutator_id(), mutators["standard"])

func set_active_mutator(mutator_id: String) -> Dictionary:
	if not mutators.has(mutator_id):
		return {"ok": false, "error": "Mutador não registrado: " + mutator_id}
	GameData.save_data["sdk_mutator"] = mutator_id
	GameData.write_save()
	emit_signal("mutator_changed", mutator_id)
	return {"ok": true, "mutator": mutators[mutator_id]}

func reload_mods() -> void:
	GameData.WEAPONS = _base_weapons.duplicate(true)
	GameData.WEAPON_SKINS = _base_skins.duplicate(true)
	GameData.ZOMBIES = _base_zombies.duplicate(true)
	GameData.MAPS = _base_maps.duplicate(true)
	GameData.WEAPON_ROT_Y = _base_rot_y.duplicate(true)
	mutators = _base_mutators.duplicate(true)
	discovered_mods.clear()
	active_mod_ids.clear()
	sdk_weapon_ids.clear()
	sdk_skin_ids.clear()
	sdk_zombie_ids.clear()
	sdk_map_ids.clear()
	custom_map_scenes.clear()
	_mod_instances.clear()

	var overrides: Dictionary = GameData.save_data.get("sdk_enabled_mods", {})
	for root_dir in MOD_SCAN_DIRS:
		var dir := DirAccess.open(root_dir)
		if dir == null:
			continue
		dir.list_dir_begin()
		var sub := dir.get_next()
		while sub != "":
			if dir.current_is_dir() and not sub.begins_with("."):
				var mod_dir: String = root_dir.path_join(sub)
				var manifest_path: String = mod_dir.path_join("mod.json")
				if FileAccess.file_exists(manifest_path):
					_load_single_mod(mod_dir, manifest_path, overrides, root_dir)
			sub = dir.get_next()
		dir.list_dir_end()

	if not mutators.has(str(GameData.save_data.get("sdk_mutator", "standard"))):
		GameData.save_data["sdk_mutator"] = "standard"

func _load_single_mod(mod_dir: String, manifest_path: String, overrides: Dictionary, source_root: String) -> void:
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var man: Dictionary = parsed
	var mid := str(man.get("id", mod_dir.get_file())).strip_edges()
	if not _is_safe_id(mid):
		return
	var default_en := bool(man.get("enabled", false))
	var enabled := bool(overrides.get(mid, default_en))
	var entry := {
		"id": mid,
		"name": str(man.get("name", mid)),
		"version": str(man.get("version", "1.0.0")),
		"author": str(man.get("author", "Dev")),
		"description": str(man.get("description", "")),
		"enabled": enabled,
		"path": mod_dir,
		"source": source_root,
		"manifest": man,
	}
	discovered_mods[mid] = entry
	if not enabled:
		return

	var pck_rel := str(man.get("pck", "")).strip_edges()
	if pck_rel != "" and not ".." in pck_rel and not pck_rel.begins_with("/") and not ":" in pck_rel:
		var pck_path := mod_dir.path_join(pck_rel)
		if FileAccess.file_exists(pck_path):
			ProjectSettings.load_resource_pack(pck_path, true)

	for m_id in (man.get("mutators", {}) as Dictionary).keys():
		register_mutator(str(m_id), (man["mutators"] as Dictionary)[m_id])
	for s_id in (man.get("skins", {}) as Dictionary).keys():
		register_skin(str(s_id), (man["skins"] as Dictionary)[s_id])
	for w_id in (man.get("weapons", {}) as Dictionary).keys():
		register_weapon(str(w_id), (man["weapons"] as Dictionary)[w_id])
	for z_id in (man.get("zombies", {}) as Dictionary).keys():
		register_zombie_type(str(z_id), (man["zombies"] as Dictionary)[z_id])
	if typeof(man.get("map")) == TYPE_DICTIONARY and not (man["map"] as Dictionary).is_empty():
		register_map(man["map"] as Dictionary)

	var scr_rel := str(man.get("entry_script", "")).strip_edges()
	if scr_rel != "" and not ".." in scr_rel:
		var scr_path := scr_rel if scr_rel.begins_with("res://") else mod_dir.path_join(scr_rel)
		if _is_safe_res_path(scr_path) and ResourceLoader.exists(scr_path):
			var loaded = ResourceLoader.load(scr_path)
			if loaded is GDScript:
				var inst = (loaded as GDScript).new()
				if inst != null and inst.has_method("_sdk_init"):
					inst._sdk_init(self)
					_mod_instances.append(inst)

	active_mod_ids.append(mid)
	emit_signal("mod_loaded", mid, man)

func set_mod_enabled(mod_id: String, enabled: bool) -> Dictionary:
	if not discovered_mods.has(mod_id):
		return {"ok": false, "error": "Mod não encontrado: " + mod_id}
	if typeof(GameData.save_data.get("sdk_enabled_mods")) != TYPE_DICTIONARY:
		GameData.save_data["sdk_enabled_mods"] = {}
	GameData.save_data["sdk_enabled_mods"][mod_id] = enabled
	GameData.write_save()
	reload_mods()
	return {"ok": true, "enabled": enabled}

func register_weapon(id: String, spec: Dictionary) -> Dictionary:
	if not _is_safe_id(id):
		return {"ok": false, "error": "ID de arma inválido: " + id}
	var wtype := str(spec.get("type", "rifle"))
	if not wtype in ["pistol", "smg", "rifle", "shotgun", "sniper", "energy"]:
		wtype = "rifle"
	var model_path := str(spec.get("model", ""))
	if not _is_safe_res_path(model_path) or not ResourceLoader.exists(model_path):
		model_path = "res://assets/models/weapons-pack/AssaultRifle_02.obj"
	var icon_path := str(spec.get("icon", ""))
	if not _is_safe_res_path(icon_path) or not ResourceLoader.exists(icon_path):
		icon_path = "res://assets/ui/rifle.png"
	var entry := {
		"name": str(spec.get("name", id.to_upper())).substr(0, 32),
		"damage": clampf(float(spec.get("damage", 26.0)), 1.0, 2500.0),
		"rate": clampf(float(spec.get("rate", 8.0)), 0.2, 30.0),
		"mag": clampi(int(spec.get("mag", 30)), 1, 200),
		"mag_step": clampi(int(spec.get("mag_step", 5)), 0, 25),
		"reserve": clampi(int(spec.get("reserve", 210)), 10, 999),
		"unlock": clampi(int(spec.get("unlock", 1500)), 0, 50000),
		"pellets": clampi(int(spec.get("pellets", 1)), 1, 16),
		"spread": clampf(float(spec.get("spread", 0.008)), 0.0005, 0.25),
		"range": clampf(float(spec.get("range", 85.0)), 5.0, 220.0),
		"falloff": clampf(float(spec.get("falloff", 30.0)), 2.0, 150.0),
		"recoil": clampf(float(spec.get("recoil", 0.008)), 0.001, 0.12),
		"reload": clampf(float(spec.get("reload", 0.95)), 0.25, 4.0),
		"rarity": str(spec.get("rarity", "ÉPICA")).to_upper(),
		"type": wtype,
		"icon": icon_path,
		"model": model_path,
		"length": clampf(float(spec.get("length", 0.76)), 0.25, 1.4),
		"ads_fov": clampf(float(spec.get("ads_fov", 54.0)), 25.0, 80.0),
		"skin_family": str(spec.get("skin_family", "rifle")),
		"pap_name": str(spec.get("pap_name", id.to_upper() + " MK-II")).substr(0, 36),
	}
	GameData.WEAPONS[id] = entry
	GameData.WEAPON_ROT_Y[id] = float(spec.get("rot_y", 0.0))
	if not sdk_weapon_ids.has(id) and not _base_weapons.has(id):
		sdk_weapon_ids.append(id)
	emit_signal("weapon_registered", id)
	return {"ok": true, "id": id}

func register_skin(id: String, spec: Dictionary) -> Dictionary:
	if not _is_safe_id(id):
		return {"ok": false, "error": "ID de skin inválido: " + id}
	var eff := str(spec.get("effect", "normal"))
	if not eff in ["normal", "fire", "electric", "freeze", "poison", "vampire", "piercing", "burn_boom", "black_hole"]:
		eff = "normal"
	var entry := {
		"name": str(spec.get("name", id.to_upper())).substr(0, 32),
		"rarity": str(spec.get("rarity", "ÉPICA")).to_upper(),
		"cost": clampi(int(spec.get("cost", 1000)), 0, 50000),
		"effect": eff,
		"color": str(spec.get("color", "#facc15")),
		"emissive": str(spec.get("emissive", "")),
		"tex": str(spec.get("tex", "")) if _is_safe_res_path(str(spec.get("tex", ""))) else "",
		"glb": str(spec.get("glb", "")) if _is_safe_res_path(str(spec.get("glb", ""))) else "",
		"family": str(spec.get("family", "")),
		"dmg_mult": clampf(float(spec.get("dmg_mult", 1.12)), 0.5, 2.5),
		"rate_mult": clampf(float(spec.get("rate_mult", 1.05)), 0.5, 2.0),
		"reload_mult": clampf(float(spec.get("reload_mult", 0.92)), 0.4, 2.0),
		"mag_bonus": clampi(int(spec.get("mag_bonus", 2)), 0, 30),
		"speed_bonus": clampf(float(spec.get("speed_bonus", 0.04)), -0.2, 0.4),
		"lifesteal": clampi(int(spec.get("lifesteal", 0)), 0, 25),
		"points_bonus": clampi(int(spec.get("points_bonus", 5)), 0, 100),
		"armor_mult": clampf(float(spec.get("armor_mult", 1.0)), 0.5, 2.5),
		"head_mult": clampf(float(spec.get("head_mult", 1.05)), 0.5, 2.5),
		"power_name": str(spec.get("power_name", "SDK Custom")).substr(0, 32),
		"power_desc": str(spec.get("power_desc", "Skin registrada via Campeonato SDK.")).substr(0, 140),
	}
	GameData.WEAPON_SKINS[id] = entry
	if not sdk_skin_ids.has(id) and not _base_skins.has(id):
		sdk_skin_ids.append(id)
	emit_signal("skin_registered", id)
	return {"ok": true, "id": id}

func register_zombie_type(id: String, spec: Dictionary) -> Dictionary:
	if not _is_safe_id(id):
		return {"ok": false, "error": "ID de zumbi inválido: " + id}
	var anim_s := str(spec.get("anim", "walk"))
	if not anim_s in ["walk", "run"]:
		anim_s = "walk"
	var entry := {
		"name": str(spec.get("name", id)).substr(0, 32),
		"hp": clampf(float(spec.get("hp", 120.0)), 15.0, 10000.0),
		"speed": clampf(float(spec.get("speed", 3.0)), 0.8, 12.0),
		"damage": clampf(float(spec.get("damage", 16.0)), 2.0, 150.0),
		"scale": clampf(float(spec.get("scale", 1.05)), 0.5, 3.0),
		"anim": anim_s,
		"tint": _to_color(spec.get("tint", "#a7f3d0")),
		"boss": bool(spec.get("boss", false)),
	}
	GameData.ZOMBIES[id] = entry
	if not sdk_zombie_ids.has(id) and not _base_zombies.has(id):
		sdk_zombie_ids.append(id)
	emit_signal("zombie_registered", id)
	return {"ok": true, "id": id}

func register_mutator(id: String, cfg: Dictionary) -> Dictionary:
	if not _is_safe_id(id):
		return {"ok": false, "error": "ID de mutador inválido: " + id}
	var entry := {
		"id": id,
		"name": str(cfg.get("name", id)).substr(0, 36),
		"desc": str(cfg.get("desc", "Mutador personalizado SDK")).substr(0, 140),
		"player_dmg_mult": clampf(float(cfg.get("player_dmg_mult", 1.0)), 0.25, 5.0),
		"head_mult": clampf(float(cfg.get("head_mult", 1.0)), 0.25, 6.0),
		"body_mult": clampf(float(cfg.get("body_mult", 1.0)), 0.1, 4.0),
		"zombie_hp_mult": clampf(float(cfg.get("zombie_hp_mult", 1.0)), 0.25, 5.0),
		"zombie_speed_mult": clampf(float(cfg.get("zombie_speed_mult", 1.0)), 0.4, 2.5),
		"spawn_rate_mult": clampf(float(cfg.get("spawn_rate_mult", 1.0)), 0.4, 3.0),
		"gravity_mult": clampf(float(cfg.get("gravity_mult", 1.0)), 0.25, 2.5),
		"jump_mult": clampf(float(cfg.get("jump_mult", 1.0)), 0.5, 2.5),
		"reward_mult": clampf(float(cfg.get("reward_mult", 1.0)), 0.5, 3.0),
	}
	mutators[id] = entry
	return {"ok": true, "id": id}

func register_map(raw_cfg: Dictionary) -> Dictionary:
	var id := str(raw_cfg.get("id", "")).strip_edges()
	if not _is_safe_id(id):
		return {"ok": false, "error": "ID de mapa inválido"}
	var scene_path := str(raw_cfg.get("scene", "")).strip_edges()
	if not _is_safe_res_path(scene_path) or not ResourceLoader.exists(scene_path):
		return {"ok": false, "error": "Cena .tscn do mapa não encontrada: " + scene_path}
	var doors_in: Array = raw_cfg.get("doors", [])
	var wb_in: Array = raw_cfg.get("wall_buys", [])
	var perks_in: Dictionary = raw_cfg.get("perks", {})
	var spawns_in: Dictionary = raw_cfg.get("zombie_spawns", {})
	var is_open := bool(raw_cfg.get("open_map", false))
	if wb_in.size() < 3 or (not is_open and doors_in.size() < 2) or not spawns_in.has("start"):
		return {"ok": false, "error": "Mapa viola regra mínima (wall_buys>=3, doors>=2 ou open_map=true, zombie_spawns.start)"}
	for rk in ["juggernog", "speedCola", "doubleTap", "staminUp"]:
		if not perks_in.has(rk):
			return {"ok": false, "error": "Mapa sem perk obrigatório: " + rk}

	var doors_out: Array = []
	for d in doors_in:
		var dc: Dictionary = (d as Dictionary).duplicate(true)
		dc["pos"] = _to_vec3(dc.get("pos"))
		dc["size"] = _to_vec3(dc.get("size"), Vector3(1.2, 4.0, 8.0))
		doors_out.append(dc)
	var wb_out: Array = []
	for w in wb_in:
		var wc: Dictionary = (w as Dictionary).duplicate(true)
		wc["pos"] = _to_vec3(wc.get("pos"))
		wb_out.append(wc)
	var perks_out: Dictionary = {}
	for pk in perks_in.keys():
		var pc: Dictionary = (perks_in[pk] as Dictionary).duplicate(true)
		pc["pos"] = _to_vec3(pc.get("pos"))
		pc["color"] = _to_color(pc.get("color"), Color.WHITE)
		perks_out[pk] = pc
	var sp_out: Dictionary = {}
	for sk in spawns_in.keys():
		var pts: Array = []
		for p in spawns_in[sk]:
			pts.append(_to_vec3(p))
		sp_out[sk] = pts

	var clean_cfg := {
		"id": id,
		"name": str(raw_cfg.get("name", id.to_upper())).substr(0, 48),
		"subtitle": str(raw_cfg.get("subtitle", "Mapa customizado via SDK.")).substr(0, 140),
		"scene": scene_path,
		"spawn_pos": _to_vec3(raw_cfg.get("spawn_pos"), Vector3(0.0, 0.2, 4.0)),
		"spawn_yaw": float(raw_cfg.get("spawn_yaw", 0.0)),
		"doors": doors_out,
		"open_map": is_open,
		"wall_buys": wb_out,
		"perks": perks_out,
		"mystery_box_pos": _to_vec3(raw_cfg.get("mystery_box_pos"), Vector3(-6.0, 0.5, 0.0)),
		"pap_pos": _to_vec3(raw_cfg.get("pap_pos"), Vector3(0.0, 1.1, -6.0)),
		"armory_pos": _to_vec3(raw_cfg.get("armory_pos"), Vector3(6.0, 0.55, 0.0)),
		"zombie_spawns": sp_out,
	}
	GameData.MAPS[id] = clean_cfg
	custom_map_scenes[id] = scene_path
	if not sdk_map_ids.has(id) and not _base_maps.has(id):
		sdk_map_ids.append(id)
	emit_signal("map_registered", id)
	return {"ok": true, "id": id}

# ---------------- Tournament Telemetry & Signed Run Submission ----------------
func record_match_start(map_id: String, match_seed: int = 0) -> void:
	var s := match_seed if match_seed != 0 else int(Time.get_unix_time_from_system())
	var mut_id := get_active_mutator_id()
	_current_run = {
		"sdk_version": SDK_VERSION,
		"api_level": API_LEVEL,
		"map_id": map_id,
		"seed": s,
		"mutator_id": mut_id,
		"mods": active_mod_ids.duplicate(),
		"player": MarketService.get_username() if MarketService.is_logged_in() else "local_dev",
		"start_msec": Time.get_ticks_msec(),
		"started_unix": int(Time.get_unix_time_from_system()),
		"round_reached": 1,
		"kills": 0,
		"headshots": 0,
		"total_damage": 0,
		"rounds": [],
	}
	emit_signal("match_started", map_id, s, mut_id)

func record_round(round_num: int) -> void:
	if not _current_run.is_empty():
		_current_run["round_reached"] = maxi(int(_current_run.get("round_reached", 1)), round_num)
		var rs: Array = _current_run["rounds"]
		if rs.size() < 200:
			rs.append({"round": round_num, "t_ms": Time.get_ticks_msec() - int(_current_run["start_msec"])})
	emit_signal("round_started", round_num)

func record_kill(z_type: String, weapon_id: String, is_headshot: bool, dmg: int) -> void:
	if not _current_run.is_empty():
		_current_run["kills"] = int(_current_run["kills"]) + 1
		if is_headshot:
			_current_run["headshots"] = int(_current_run["headshots"]) + 1
		_current_run["total_damage"] = int(_current_run["total_damage"]) + maxi(0, dmg)
	emit_signal("zombie_killed", z_type, weapon_id, is_headshot, dmg)

func record_match_end(final_round: int, total_kills: int, total_points: int) -> Dictionary:
	if _current_run.is_empty():
		record_match_start(GameData.selected_map_id)
	var dur_ms := maxi(0, Time.get_ticks_msec() - int(_current_run.get("start_msec", Time.get_ticks_msec())))
	var summary := {
		"sdk_version": SDK_VERSION,
		"api_level": API_LEVEL,
		"map_id": str(_current_run.get("map_id", GameData.selected_map_id)),
		"seed": int(_current_run.get("seed", 0)),
		"mutator_id": str(_current_run.get("mutator_id", get_active_mutator_id())),
		"mods": _current_run.get("mods", []),
		"player": str(_current_run.get("player", "local_dev")),
		"started_unix": int(_current_run.get("started_unix", int(Time.get_unix_time_from_system()))),
		"duration_ms": dur_ms,
		"round_reached": maxi(int(_current_run.get("round_reached", 1)), final_round),
		"kills": maxi(int(_current_run.get("kills", 0)), total_kills),
		"headshots": int(_current_run.get("headshots", 0)),
		"total_damage": int(_current_run.get("total_damage", 0)),
		"points": total_points,
		"avg_fps": int(Engine.get_frames_per_second()),
	}
	summary["run_hash"] = _compute_run_hash(summary)
	last_run_report = summary.duplicate(true)
	emit_signal("match_ended", last_run_report)
	if DisplayServer.get_name() != "headless" and MarketService.server_mode == "online_http":
		call_deferred("_auto_submit_last_run")
	return last_run_report

func _auto_submit_last_run() -> void:
	await submit_last_run_to_server()

func submit_last_run_to_server() -> Dictionary:
	if last_run_report.is_empty():
		return {"ok": false, "error": "Nenhuma partida finalizada para enviar."}
	var res: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/sdk/submit_run", {"run": last_run_report}, true)
	if bool(res.get("ok", false)) and bool(res.get("verified", false)):
		last_server_proof = res.duplicate(true)
		last_run_report["server_run_id"] = str(res.get("run_id", ""))
		last_run_report["server_hmac"] = str(res.get("server_hmac", ""))
		last_run_report["verified_player"] = str(res.get("player", last_run_report.get("player", "local_dev")))
		emit_signal("server_run_verified", res)
	return res

func _compute_run_hash(run_dict: Dictionary) -> String:
	var canonical := "%s|%d|%s|%d|%s|%s|%d|%d|%d|%d|%d" % [
		str(run_dict.get("sdk_version", SDK_VERSION)),
		int(run_dict.get("api_level", API_LEVEL)),
		str(run_dict.get("map_id", "")),
		int(run_dict.get("seed", 0)),
		str(run_dict.get("mutator_id", "standard")),
		str(run_dict.get("player", "")),
		int(run_dict.get("duration_ms", 0)),
		int(run_dict.get("round_reached", 1)),
		int(run_dict.get("kills", 0)),
		int(run_dict.get("headshots", 0)),
		int(run_dict.get("points", 0)),
	]
	return ("vz_champ_sdk_v1|" + canonical).sha256_text()

func verify_run_signature(run_dict: Dictionary) -> bool:
	var got := str(run_dict.get("run_hash", ""))
	if got.length() != 64:
		return false
	return got == _compute_run_hash(run_dict)

func export_last_run(custom_path: String = "") -> Dictionary:
	var rep := last_run_report if not last_run_report.is_empty() else record_match_end(GameData.match_round, GameData.match_kills, GameData.match_points)
	_ensure_user_dirs()
	var out_path := custom_path if (custom_path != "" and custom_path.begins_with("user://") and not ".." in custom_path) else RUNS_DIR.path_join("champ_run_%d.json" % int(Time.get_unix_time_from_system()))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Não foi possível gravar em " + out_path}
	f.store_string(JSON.stringify(rep, "\t"))
	f.close()
	return {"ok": true, "path": ProjectSettings.globalize_path(out_path), "res_path": out_path, "report": rep}
