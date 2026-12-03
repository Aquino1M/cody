extends Node

# Pre-synthesized AudioStreamWAV cache + fixed AudioStreamPlayer pool for zero-stutter WebGL/desktop playback.
var _players: Array[AudioStreamPlayer] = []
var _players_3d: Array[AudioStreamPlayer3D] = []
var _ambient_player: AudioStreamPlayer = null
var _reload_player: AudioStreamPlayer = null
var _idx: int = 0
var _idx_3d: int = 0
var _sfx_cache: Dictionary = {}
var _sfx_groups: Dictionary = {}
var _last_play_msec: Dictionary = {}
var _master_vol: float = 0.85

const POOL_SIZE := 16
const POOL_3D_SIZE := 8
const MIX_RATE := 22050

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var is_web := OS.has_feature("web")
	if not is_web and AudioServer.get_bus_index("SFX3D") < 0:
		AudioServer.add_bus()
		var bi := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(bi, "SFX3D")
		AudioServer.set_bus_send(bi, "Master")
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.42
		rev.damping = 0.55
		rev.wet = 0.16
		AudioServer.add_bus_effect(bi, rev)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		if is_web:
			p.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(p)
		_players.append(p)
	for i in POOL_3D_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Master" if is_web else "SFX3D"
		if is_web:
			p3.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		p3.unit_size = 5.0
		p3.max_distance = 30.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_players_3d.append(p3)
	_ambient_player = AudioStreamPlayer.new()
	if is_web:
		_ambient_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	add_child(_ambient_player)
	_reload_player = AudioStreamPlayer.new()
	if is_web:
		_reload_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	add_child(_reload_player)
	set_master_volume(float(GameData.save_data.get("master_volume", 0.85)))
	_prebuild_sfx_cache()
	_load_real_gun_sfx()
	_load_duskline_aaa_audio()

func _load_duskline_aaa_audio() -> void:
	const DL := "res://assets/audio/duskline/"
	var single_overrides := {
		"shot_rifle": "fire-1.ogg",
		"shot_ak47": "mod_heavy-1.ogg",
		"shot_smg": "smg_fire-1.ogg",
		"shot_p90": "smg_fire-2.ogg",
		"shot_shotgun": "shotgun_fire-1.ogg",
		"shot_deagle": "mod_magnum-1.ogg",
		"shot_revolver": "mod_magnum-1.ogg",
		"empty": "dry_click-1.ogg",
		"low_ammo": "low_ammo-1.ogg",
		"explosion": "explosion-1.ogg",
		"nuke_boom": "explosion_far-1.ogg",
		"tinnitus": "tinnitus-1.ogg",
		"barrel_fire": "barrel_fire-1.ogg",
		"ads_in": "ads_in-1.ogg",
		"ads_out": "ads_out-1.ogg",
		"sight_swap": "sight_swap-1.ogg",
		"holo_on": "holo_on-1.ogg",
		"hit": "confirm_hit-1.ogg",
		"headshot": "confirm_head-1.ogg",
		"kill_confirm": "confirm_kill-1.ogg",
		"ricochet_metal": "ricochet-1.ogg",
		"ricochet_stone": "hit_concrete-1.ogg",
		"buy_ok": "shop_buy-1.ogg",
		"buy_fail": "shop_deny-1.ogg",
		"jump": "jump-1.ogg",
		"land": "land-1.ogg",
		"land_heavy": "body_fall-1.ogg",
		"slide": "slide-1.ogg",
		"step_walk": "step_concrete-1.ogg",
		"step_sprint": "step_concrete-2.ogg",
		"step_crouch": "cloth-1.ogg",
		"heartbeat": "heart_low-1.ogg",
		"breath_recover": "breath_recover-1.ogg",
		"round_start_sting": "herald-1.ogg",
		"round_end_sting": "wave_clear-1.ogg",
		"ui_hover": "ui_hover-1.ogg",
		"ui_tab": "ui_click-1.ogg",
		"ui_confirm": "ui_deploy-1.ogg",
		"ui_back": "ui_back-1.ogg",
		"weapon_equip": "weapon_raise-1.ogg",
		"crate_reveal_rare": "crate_rare-1.ogg",
		"crate_reveal_legendary": "crate_prize-1.ogg",
		"reload_0": "mag_out-1.ogg",
		"reload_1": "mag_in-1.ogg",
		"reload_2": "bolt_release-1.ogg",
		"reload_3": "charge_release-1.ogg",
		"grenade_pin": "grenade_pin-1.ogg",
		"grenade_throw": "grenade_throw-1.ogg",
		"grenade_bounce": "grenade_bounce-1.ogg",
		"mach_wake": "mach_wake-1.ogg",
		"mach_lock": "mach_lock-1.ogg",
		"mach_ping": "mach_ping-1.ogg",
		"mach_die": "mach_die-1.ogg",
		"turret_empty": "turret_empty-1.ogg",
		"amb_wind": "amb_wind-1.ogg",
		"amb_room": "amb_room-1.ogg",
		"amb_boiler": "amb_boiler-1.ogg",
		"amb_hum": "amb_hum-1.ogg",
	}
	for k in single_overrides.keys():
		var p: String = DL + str(single_overrides[k])
		if ResourceLoader.exists(p):
			var st := ResourceLoader.load(p)
			if st is AudioStream:
				_sfx_cache[k] = st
	var groups := {
		"fire_rifle": ["fire-1.ogg", "fire-2.ogg", "fire-3.ogg"],
		"fire_smg": ["smg_fire-1.ogg", "smg_fire-2.ogg", "smg_fire-3.ogg"],
		"fire_shotgun": ["shotgun_fire-1.ogg", "shotgun_fire-2.ogg"],
		"confirm_hit": ["confirm_hit-1.ogg", "confirm_hit-2.ogg"],
		"confirm_head": ["confirm_head-1.ogg", "confirm_head-2.ogg"],
		"confirm_kill": ["confirm_kill-1.ogg", "confirm_kill-2.ogg"],
		"player_hit": ["player_hit-1.ogg", "player_hit-2.ogg", "hurt-1.ogg", "hurt-2.ogg"],
		"breath_low": ["breath_low-1.ogg", "breath_low-2.ogg"],
		"body_fall": ["body_fall-1.ogg", "body_fall-2.ogg"],
		"explosion": ["explosion-1.ogg", "explosion-2.ogg"],
		"ricochet": ["ricochet-1.ogg", "ricochet-2.ogg"],
		"turret_fire": ["turret_fire-1.ogg", "turret_fire-2.ogg"],
		"step_concrete": ["step_concrete-1.ogg", "step_concrete-2.ogg", "step_concrete-3.ogg"],
		"step_metal": ["step_metal-1.ogg", "step_metal-2.ogg"],
		"step_wood": ["step_wood-1.ogg", "step_wood-2.ogg"],
		"step_sand": ["step_sand-1.ogg", "step_sand-2.ogg"],
		"step_water": ["step_water-1.ogg", "step_water-2.ogg"],
		"hit_flesh": ["hit_flesh-1.ogg", "hit_flesh-2.ogg"],
		"hit_concrete": ["hit_concrete-1.ogg", "hit_concrete-2.ogg"],
		"hit_metal": ["hit_metal-1.ogg", "hit_metal-2.ogg"],
		"hit_wood": ["hit_wood-1.ogg"],
		"hit_glass": ["hit_glass-1.ogg"],
		"hit_sand": ["hit_sand-1.ogg"],
		"hit_water": ["hit_water-1.ogg"],
		"shell_concrete": ["shell_concrete-1.ogg", "shell_concrete-2.ogg"],
		"shell_metal": ["shell_metal-1.ogg", "shell_metal-2.ogg"],
	}
	for gk in groups.keys():
		var arr: Array[AudioStream] = []
		for fn in groups[gk]:
			var p: String = DL + str(fn)
			if ResourceLoader.exists(p):
				var st := ResourceLoader.load(p)
				if st is AudioStream:
					arr.append(st)
		if not arr.is_empty():
			_sfx_groups[gk] = arr

func _play_group(group_key: String, min_interval_ms: int = 0, pitch_jitter: float = 0.05, base_pitch: float = 1.0) -> bool:
	if _players.is_empty() or not _sfx_groups.has(group_key):
		return false
	var arr: Array = _sfx_groups[group_key]
	if arr.is_empty():
		return false
	if min_interval_ms > 0:
		var now := Time.get_ticks_msec()
		var last := int(_last_play_msec.get("g_" + group_key, -999999))
		if now - last < min_interval_ms:
			return true
		_last_play_msec["g_" + group_key] = now
	var wav: AudioStream = arr[randi() % arr.size()]
	var p: AudioStreamPlayer = null
	for off in POOL_SIZE:
		var cand := _players[(_idx + off) % POOL_SIZE]
		if not cand.playing:
			p = cand
			_idx = (_idx + off + 1) % POOL_SIZE
			break
	if p == null:
		p = _players[_idx]
		_idx = (_idx + 1) % POOL_SIZE
	p.stream = wav
	p.pitch_scale = base_pitch * (randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0)
	p.play()
	return true

func _play_group_3d(group_key: String, world_pos: Vector3, max_dist: float = 28.0, pitch_jitter: float = 0.06, min_interval_ms: int = 60) -> bool:
	if _players_3d.is_empty() or DisplayServer.get_name() == "headless" or not _sfx_groups.has(group_key):
		return false
	var arr: Array = _sfx_groups[group_key]
	if arr.is_empty():
		return false
	if min_interval_ms > 0:
		var now := Time.get_ticks_msec()
		var ck := "g3d_" + group_key
		var last := int(_last_play_msec.get(ck, -999999))
		if now - last < min_interval_ms:
			return true
		_last_play_msec[ck] = now
	var p3: AudioStreamPlayer3D = _players_3d[_idx_3d]
	_idx_3d = (_idx_3d + 1) % POOL_3D_SIZE
	if not is_instance_valid(p3):
		return false
	p3.stream = arr[randi() % arr.size()]
	p3.max_distance = max_dist
	p3.global_position = world_pos
	p3.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p3.play()
	return true

func _load_real_gun_sfx() -> void:
	var gun_files := {
		"shot_pistol": "res://assets/audio/guns/carbine.ogg",
		"shot_deagle": "res://assets/audio/guns/carbine.ogg",
		"shot_revolver": "res://assets/audio/guns/carbine.ogg",
		"shot_smg": "res://assets/audio/guns/sub.ogg",
		"shot_p90": "res://assets/audio/guns/sub.ogg",
		"shot_rifle": "res://assets/audio/guns/auto.ogg",
		"shot_ak47": "res://assets/audio/guns/auto.ogg",
		"shot_shotgun": "res://assets/audio/guns/shotgun.ogg",
		"shot_sniper": "res://assets/audio/guns/sniper.ogg",
		"explosion": "res://assets/audio/guns/grenade_exp.ogg",
		"empty": "res://assets/audio/guns/clip_empty.ogg",
		"melee": "res://assets/audio/guns/knife.ogg",
		"ricochet_metal": "res://assets/audio/guns/ric1.ogg",
		"reload_pistol_full": "res://assets/audio/guns/pistol_reload.ogg",
		"reload_auto_full": "res://assets/audio/guns/auto_reload.ogg",
	}
	for k in gun_files.keys():
		var p := str(gun_files[k])
		if ResourceLoader.exists(p):
			var st := ResourceLoader.load(p)
			if st is AudioStream:
				_sfx_cache[k] = st

func set_master_volume(vol_0_to_1: float) -> void:
	_master_vol = clampf(vol_0_to_1, 0.0, 1.0)
	var gain_scale := 0.78 if OS.has_feature("web") else 0.52
	var db := -80.0 if _master_vol <= 0.005 else clampf(linear_to_db(_master_vol * gain_scale), -45.0, 0.0)
	for p in _players:
		if is_instance_valid(p):
			p.volume_db = db
	for p3 in _players_3d:
		if is_instance_valid(p3):
			p3.volume_db = db
	if is_instance_valid(_ambient_player):
		_ambient_player.volume_db = -80.0 if _master_vol <= 0.005 else clampf(linear_to_db(_master_vol * 0.18), -50.0, -8.0)
	if is_instance_valid(_reload_player):
		_reload_player.volume_db = db

func _prebuild_sfx_cache() -> void:
	_sfx_cache["shot_pistol_snap"] = _bake_layers([
		{"freq": 155.0, "dur": 0.065, "wave": "sine", "gain": 0.48, "slide": 52.0},
		{"freq": 1650.0, "dur": 0.022, "wave": "noise", "gain": 0.42, "slide": 420.0},
		{"freq": 640.0, "dur": 0.045, "wave": "triangle", "gain": 0.24, "slide": 210.0},
	])
	_sfx_cache["shot_pistol"] = _bake_layers([
		{"freq": 420.0, "dur": 0.055, "wave": "noise", "gain": 0.40, "slide": 120.0},
		{"freq": 215.0, "dur": 0.075, "wave": "square", "gain": 0.24, "slide": 78.0},
		{"freq": 92.0, "dur": 0.05, "wave": "sine", "gain": 0.28, "slide": 42.0},
	])
	_sfx_cache["shot_deagle"] = _bake_layers([
		{"freq": 680.0, "dur": 0.11, "wave": "noise", "gain": 0.48, "slide": 135.0},
		{"freq": 130.0, "dur": 0.13, "wave": "saw", "gain": 0.36, "slide": 48.0},
		{"freq": 88.0, "dur": 0.10, "wave": "sine", "gain": 0.42, "slide": 34.0},
	])
	_sfx_cache["shot_revolver"] = _bake_layers([
		{"freq": 540.0, "dur": 0.12, "wave": "noise", "gain": 0.46, "slide": 115.0},
		{"freq": 152.0, "dur": 0.11, "wave": "square", "gain": 0.30, "slide": 56.0},
		{"freq": 98.0, "dur": 0.09, "wave": "sine", "gain": 0.38, "slide": 38.0},
	])
	_sfx_cache["shot_smg"] = _bake_layers([
		{"freq": 310.0, "dur": 0.055, "wave": "noise", "gain": 0.36, "slide": 95.0},
		{"freq": 175.0, "dur": 0.05, "wave": "saw", "gain": 0.22, "slide": 74.0},
		{"freq": 1150.0, "dur": 0.018, "wave": "triangle", "gain": 0.12, "slide": 620.0},
	])
	_sfx_cache["shot_p90"] = _bake_layers([
		{"freq": 460.0, "dur": 0.05, "wave": "noise", "gain": 0.34, "slide": 140.0},
		{"freq": 205.0, "dur": 0.048, "wave": "square", "gain": 0.18, "slide": 92.0},
	])
	_sfx_cache["shot_rifle"] = _bake_layers([
		{"freq": 340.0, "dur": 0.095, "wave": "noise", "gain": 0.44, "slide": 95.0},
		{"freq": 152.0, "dur": 0.085, "wave": "saw", "gain": 0.26, "slide": 62.0},
		{"freq": 90.0, "dur": 0.065, "wave": "sine", "gain": 0.28, "slide": 38.0},
	])
	_sfx_cache["shot_ak47"] = _bake_layers([
		{"freq": 290.0, "dur": 0.105, "wave": "noise", "gain": 0.48, "slide": 82.0},
		{"freq": 134.0, "dur": 0.095, "wave": "square", "gain": 0.30, "slide": 52.0},
		{"freq": 78.0, "dur": 0.08, "wave": "sine", "gain": 0.34, "slide": 34.0},
	])
	_sfx_cache["shot_shotgun"] = _bake_layers([
		{"freq": 180.0, "dur": 0.18, "wave": "noise", "gain": 0.56, "slide": 42.0},
		{"freq": 86.0, "dur": 0.16, "wave": "saw", "gain": 0.38, "slide": 30.0},
		{"freq": 64.0, "dur": 0.14, "wave": "sine", "gain": 0.48, "slide": 26.0},
	])
	_sfx_cache["shot_sniper"] = _bake_layers([
		{"freq": 520.0, "dur": 0.22, "wave": "noise", "gain": 0.58, "slide": 55.0},
		{"freq": 108.0, "dur": 0.20, "wave": "square", "gain": 0.38, "slide": 36.0},
		{"freq": 70.0, "dur": 0.18, "wave": "sine", "gain": 0.44, "slide": 28.0},
	])
	_sfx_cache["shot_energy"] = _bake_layers([
		{"freq": 680.0, "dur": 0.12, "wave": "sine", "gain": 0.36, "slide": 220.0},
		{"freq": 380.0, "dur": 0.10, "wave": "saw", "gain": 0.20, "slide": 140.0},
		{"freq": 1420.0, "dur": 0.06, "wave": "triangle", "gain": 0.14, "slide": 620.0},
	])
	_sfx_cache["shot_pap"] = _bake_layers([
		{"freq": 960.0, "dur": 0.11, "wave": "sine", "gain": 0.26, "slide": 320.0},
		{"freq": 1480.0, "dur": 0.075, "wave": "triangle", "gain": 0.16, "slide": 640.0},
	])
	_sfx_cache["explosion"] = _bake_layers([
		{"freq": 92.0, "dur": 0.34, "wave": "noise", "gain": 0.62, "slide": 28.0},
		{"freq": 68.0, "dur": 0.28, "wave": "sine", "gain": 0.45, "slide": 24.0},
	])
	_sfx_cache["powerup"] = _bake_layers([
		{"freq": 520.0, "dur": 0.18, "wave": "sine", "gain": 0.26, "slide": 1040.0},
		{"freq": 780.0, "dur": 0.20, "wave": "triangle", "gain": 0.18, "slide": 1560.0},
	])
	_sfx_cache["medkit"] = _bake_layers([
		{"freq": 440.0, "dur": 0.14, "wave": "sine", "gain": 0.22, "slide": 660.0},
		{"freq": 900.0, "dur": 0.10, "wave": "noise", "gain": 0.12, "slide": 420.0},
	])
	_sfx_cache["zombie_hurt"] = _bake_layers([
		{"freq": 135.0, "dur": 0.075, "wave": "saw", "gain": 0.20, "slide": 78.0},
	])
	_sfx_cache["zombie_scream"] = _bake_layers([
		{"freq": 420.0, "dur": 0.52, "wave": "saw", "gain": 0.34, "slide": 760.0},
		{"freq": 210.0, "dur": 0.56, "wave": "square", "gain": 0.26, "slide": 145.0},
		{"freq": 880.0, "dur": 0.44, "wave": "noise", "gain": 0.30, "slide": 340.0},
	])
	_sfx_cache["reload_0"] = _bake_layers([{"freq": 340.0, "dur": 0.05, "wave": "square", "gain": 0.18, "slide": 220.0}])
	_sfx_cache["reload_1"] = _bake_layers([{"freq": 540.0, "dur": 0.045, "wave": "square", "gain": 0.22, "slide": 680.0}])
	_sfx_cache["reload_2"] = _bake_layers([{"freq": 880.0, "dur": 0.055, "wave": "saw", "gain": 0.24, "slide": 1120.0}])
	_sfx_cache["reload_3"] = _bake_layers([{"freq": 780.0, "dur": 0.06, "wave": "sine", "gain": 0.22, "slide": 1040.0}])
	_sfx_cache["ricochet_metal"] = _bake_layers([{"freq": 1680.0, "dur": 0.07, "wave": "sine", "gain": 0.16, "slide": 720.0}])
	_sfx_cache["ricochet_stone"] = _bake_layers([{"freq": 680.0, "dur": 0.045, "wave": "noise", "gain": 0.14, "slide": 240.0}])
	_sfx_cache["hit"] = _bake_layers([{"freq": 720.0, "dur": 0.04, "wave": "sine", "gain": 0.20, "slide": 520.0}])
	_sfx_cache["headshot"] = _bake_layers([{"freq": 1320.0, "dur": 0.055, "wave": "sine", "gain": 0.26, "slide": 1680.0}])
	_sfx_cache["buy_ok"] = _bake_layers([{"freq": 620.0, "dur": 0.07, "wave": "sine", "gain": 0.24, "slide": 880.0}])
	_sfx_cache["buy_fail"] = _bake_layers([{"freq": 170.0, "dur": 0.11, "wave": "saw", "gain": 0.24, "slide": 110.0}])
	_sfx_cache["round_bell"] = _bake_layers([{"freq": 196.0, "dur": 0.36, "wave": "saw", "gain": 0.22, "slide": 146.0}])
	_sfx_cache["empty"] = _bake_layers([{"freq": 120.0, "dur": 0.06, "wave": "square", "gain": 0.20, "slide": 80.0}])
	_sfx_cache["jump"] = _bake_layers([{"freq": 145.0, "dur": 0.06, "wave": "sine", "gain": 0.18, "slide": 220.0}])
	_sfx_cache["land"] = _bake_layers([{"freq": 78.0, "dur": 0.055, "wave": "sine", "gain": 0.22, "slide": 42.0}])
	_sfx_cache["step_walk"] = _bake_layers([{"freq": 98.0, "dur": 0.032, "wave": "noise", "gain": 0.14, "slide": 55.0}])
	_sfx_cache["step_sprint"] = _bake_layers([{"freq": 125.0, "dur": 0.032, "wave": "noise", "gain": 0.14, "slide": 55.0}])
	_sfx_cache["step_crouch"] = _bake_layers([{"freq": 72.0, "dur": 0.028, "wave": "noise", "gain": 0.075, "slide": 42.0}])
	_sfx_cache["land_heavy"] = _bake_layers([
		{"freq": 64.0, "dur": 0.09, "wave": "sine", "gain": 0.34, "slide": 30.0},
		{"freq": 140.0, "dur": 0.055, "wave": "noise", "gain": 0.22, "slide": 50.0},
	])
	_sfx_cache["hit_armor"] = _bake_layers([
		{"freq": 1420.0, "dur": 0.045, "wave": "square", "gain": 0.18, "slide": 920.0},
		{"freq": 460.0, "dur": 0.04, "wave": "noise", "gain": 0.14, "slide": 210.0},
	])
	_sfx_cache["inspect"] = _bake_layers([
		{"freq": 680.0, "dur": 0.04, "wave": "triangle", "gain": 0.16, "slide": 1020.0},
	])
	_sfx_cache["nuke_boom"] = _bake_layers([
		{"freq": 62.0, "dur": 0.55, "wave": "sine", "gain": 0.62, "slide": 22.0},
		{"freq": 115.0, "dur": 0.45, "wave": "noise", "gain": 0.46, "slide": 28.0},
	])
	_sfx_cache["board_break"] = _bake_layers([
		{"freq": 210.0, "dur": 0.08, "wave": "noise", "gain": 0.28, "slide": 75.0},
		{"freq": 145.0, "dur": 0.06, "wave": "square", "gain": 0.18, "slide": 62.0},
	])
	_sfx_cache["melee"] = _bake_layers([
		{"freq": 310.0, "dur": 0.13, "wave": "noise", "gain": 0.36, "slide": 72.0},
		{"freq": 132.0, "dur": 0.11, "wave": "triangle", "gain": 0.28, "slide": 58.0},
		{"freq": 68.0, "dur": 0.09, "wave": "sine", "gain": 0.24, "slide": 42.0},
	])
	_sfx_cache["melee_hit"] = _bake_layers([
		{"freq": 96.0, "dur": 0.12, "wave": "sine", "gain": 0.44, "slide": 36.0},
		{"freq": 360.0, "dur": 0.07, "wave": "noise", "gain": 0.32, "slide": 110.0},
		{"freq": 195.0, "dur": 0.06, "wave": "square", "gain": 0.16, "slide": 78.0},
	])
	_sfx_cache["slide"] = _bake_layers([{"freq": 180.0, "dur": 0.16, "wave": "noise", "gain": 0.20, "slide": 75.0}])
	_sfx_cache["zombie_groan"] = _bake_layers([{"freq": 92.0, "dur": 0.24, "wave": "saw", "gain": 0.24, "slide": 68.0}])
	_sfx_cache["revive"] = _bake_layers([
		{"freq": 440.0, "dur": 0.16, "wave": "sine", "gain": 0.26, "slide": 880.0},
		{"freq": 660.0, "dur": 0.22, "wave": "triangle", "gain": 0.20, "slide": 1320.0},
	])
	_sfx_cache["heartbeat"] = _bake_layers([{"freq": 58.0, "dur": 0.12, "wave": "sine", "gain": 0.30, "slide": 42.0}])
	_sfx_cache["board_repair"] = _bake_layers([
		{"freq": 240.0, "dur": 0.055, "wave": "triangle", "gain": 0.30, "slide": 140.0},
		{"freq": 1420.0, "dur": 0.038, "wave": "sine", "gain": 0.22, "slide": 980.0},
	])
	_sfx_cache["perk_jingle"] = _bake_sequence([523.25, 659.25, 783.99, 1046.5], 0.095, "triangle", 0.24)
	_sfx_cache["box_jingle"] = _bake_sequence([783.99, 622.25, 932.33, 523.25, 1046.5], 0.11, "sine", 0.22)
	_sfx_cache["round_start_sting"] = _bake_layers([
		{"freq": 110.0, "dur": 0.72, "wave": "saw", "gain": 0.28, "slide": 82.5},
		{"freq": 130.81, "dur": 0.65, "wave": "triangle", "gain": 0.22, "slide": 110.0},
		{"freq": 164.81, "dur": 0.55, "wave": "sine", "gain": 0.18, "slide": 146.8},
	])
	_sfx_cache["round_end_sting"] = _bake_layers([
		{"freq": 146.83, "dur": 0.52, "wave": "triangle", "gain": 0.24, "slide": 220.0},
		{"freq": 220.0, "dur": 0.48, "wave": "sine", "gain": 0.20, "slide": 293.66},
	])
	_sfx_cache["ui_hover"] = _bake_layers([
		{"freq": 1640.0, "dur": 0.028, "wave": "triangle", "gain": 0.11, "slide": 1080.0},
	])
	_sfx_cache["ui_tab"] = _bake_layers([
		{"freq": 980.0, "dur": 0.048, "wave": "triangle", "gain": 0.15, "slide": 620.0},
		{"freq": 320.0, "dur": 0.04, "wave": "sine", "gain": 0.14, "slide": 220.0},
	])
	_sfx_cache["ui_confirm"] = _bake_layers([
		{"freq": 210.0, "dur": 0.095, "wave": "sine", "gain": 0.26, "slide": 88.0},
		{"freq": 1280.0, "dur": 0.045, "wave": "triangle", "gain": 0.18, "slide": 760.0},
	])
	_sfx_cache["weapon_equip"] = _bake_layers([
		{"freq": 1540.0, "dur": 0.032, "wave": "triangle", "gain": 0.22, "slide": 940.0},
		{"freq": 420.0, "dur": 0.068, "wave": "noise", "gain": 0.26, "slide": 185.0},
		{"freq": 152.0, "dur": 0.090, "wave": "sine", "gain": 0.32, "slide": 72.0},
	])
	_sfx_cache["crate_tick"] = _bake_layers([
		{"freq": 1950.0, "dur": 0.018, "wave": "triangle", "gain": 0.16, "slide": 1120.0},
		{"freq": 520.0, "dur": 0.022, "wave": "sine", "gain": 0.14, "slide": 310.0},
	])
	_sfx_cache["crate_reveal_rare"] = _bake_sequence([523.25, 659.25, 783.99, 1046.5], 0.075, "triangle", 0.24)
	_sfx_cache["crate_reveal_legendary"] = _bake_layers([
		{"freq": 110.0, "dur": 0.48, "wave": "sine", "gain": 0.42, "slide": 55.0},
		{"freq": 523.25, "dur": 0.36, "wave": "triangle", "gain": 0.26, "slide": 1046.5},
		{"freq": 783.99, "dur": 0.42, "wave": "sine", "gain": 0.22, "slide": 1567.98},
	])
	_sfx_cache["menu_ambient"] = _bake_menu_ambient()

func _bake_sequence(notes: Array, step_dur: float, wave: String, gain: float) -> AudioStreamWAV:
	var step_samples := maxi(1, int(step_dur * float(MIX_RATE)))
	var total_samples := step_samples * notes.size()
	var buf := PackedFloat32Array()
	buf.resize(total_samples)
	buf.fill(0.0)
	for ni in notes.size():
		var freq := float(notes[ni])
		var phase := 0.0
		var base_idx := ni * step_samples
		for j in step_samples:
			var t := float(j) / float(step_samples)
			var env := minf(1.0, float(j) / 36.0) * pow(1.0 - t, 1.35) * gain
			phase += freq / float(MIX_RATE)
			var v := (1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)) if wave == "triangle" else sin(phase * TAU)
			buf[base_idx + j] += v * env
	return _encode_pcm_wav(buf, total_samples, false)

func _bake_menu_ambient() -> AudioStreamWAV:
	var dur := 4.0
	var total_samples := int(dur * float(MIX_RATE))
	var buf := PackedFloat32Array()
	buf.resize(total_samples)
	var lp := 0.0
	for i in total_samples:
		var sec := float(i) / float(MIX_RATE)
		# Integer cycles over 4.0s guarantee zero click at loop wrap
		var lfo_slow := 0.5 + 0.5 * sin(sec * TAU * 0.25)
		var lfo_mid := 0.5 + 0.5 * sin(sec * TAU * 0.50 + 1.1)
		var sub := sin(sec * TAU * 55.0) * 0.26 + sin(sec * TAU * 82.5) * 0.14
		var eerie := sin(sec * TAU * 110.0) * (0.08 + 0.06 * lfo_slow) + sin(sec * TAU * 116.5) * (0.04 + 0.05 * lfo_mid)
		var high_shimmer := sin(sec * TAU * 329.75) * (0.015 + 0.025 * lfo_slow)
		lp = lerpf(lp, randf_range(-0.12, 0.12), 0.025)
		buf[i] = sub + eerie + high_shimmer + lp
	return _encode_pcm_wav(buf, total_samples, true)

func _encode_pcm_wav(buf: PackedFloat32Array, total_samples: int, loop_fwd: bool) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	for i in total_samples:
		var s16 := clampi(int(round(clampf(buf[i], -0.95, 0.95) * 32767.0)), -32768, 32767)
		pcm.encode_s16(i * 2, s16)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = pcm
	if loop_fwd:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = total_samples
	return wav

func _bake_layers(layers: Array) -> AudioStreamWAV:
	var max_dur := 0.0
	for l in layers:
		max_dur = maxf(max_dur, float(l["dur"]))
	var total_samples := maxi(1, int(max_dur * float(MIX_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(total_samples)
	buf.fill(0.0)
	var atk_samples := maxi(1, int(0.002 * float(MIX_RATE)))
	for l in layers:
		var freq := float(l["freq"])
		var slide := float(l["slide"])
		var dur := float(l["dur"])
		var gain := float(l["gain"])
		var wave := str(l["wave"])
		var target_freq := slide if slide > 0.0 else freq * 0.72
		var samples := maxi(1, int(dur * float(MIX_RATE)))
		var phase := 0.0
		var lp := 0.0
		var lp_alpha := clampf(freq / 700.0, 0.12, 0.92)
		for i in samples:
			var t := float(i) / float(samples)
			var f := lerpf(freq, target_freq, t)
			var atk := clampf(float(i) / float(atk_samples), 0.0, 1.0)
			var dec := pow(1.0 - t, 1.45 if wave == "noise" else 1.15)
			var env := atk * dec * gain
			phase += f / float(MIX_RATE)
			var v := 0.0
			match wave:
				"square":
					v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				"saw":
					v = 2.0 * fmod(phase, 1.0) - 1.0
				"triangle":
					v = 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
				"noise":
					lp = lerpf(lp, randf_range(-1.0, 1.0), lp_alpha)
					v = lp
				_:
					v = sin(phase * TAU)
			buf[i] += v * env
	return _encode_pcm_wav(buf, total_samples, false)

func _play_cached(key: String, min_interval_ms: int = 0, pitch_jitter: float = 0.0, base_pitch: float = 1.0) -> void:
	if _players.is_empty():
		return
	if min_interval_ms > 0:
		var now := Time.get_ticks_msec()
		var last := int(_last_play_msec.get(key, -999999))
		if now - last < min_interval_ms:
			return
		_last_play_msec[key] = now
	var wav: AudioStream = _sfx_cache.get(key, null)
	if wav == null:
		return
	var p: AudioStreamPlayer = null
	for off in POOL_SIZE:
		var cand := _players[(_idx + off) % POOL_SIZE]
		if not cand.playing:
			p = cand
			_idx = (_idx + off + 1) % POOL_SIZE
			break
	if p == null:
		p = _players[_idx]
		_idx = (_idx + 1) % POOL_SIZE
	p.stream = wav
	p.pitch_scale = base_pitch * (randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0)
	p.play()

func play_tone(freq: float, dur: float = 0.08, wave_type: String = "sine", gain: float = 0.28, slide_to: float = 0.0) -> void:
	if is_equal_approx(freq, 78.0) and is_equal_approx(dur, 0.055) and wave_type == "sine":
		_play_cached("land", 60, 0.04)
		return
	if is_equal_approx(freq, 145.0) and is_equal_approx(dur, 0.06) and wave_type == "sine":
		_play_cached("jump", 60, 0.04)
		return
	if is_equal_approx(freq, 98.0) and is_equal_approx(dur, 0.032) and wave_type == "noise":
		_play_cached("step_walk", 120, 0.08)
		return
	if is_equal_approx(freq, 125.0) and is_equal_approx(dur, 0.032) and wave_type == "noise":
		_play_cached("step_sprint", 120, 0.08)
		return
	if is_equal_approx(freq, 120.0) and is_equal_approx(dur, 0.06) and wave_type == "square":
		_play_cached("empty", 150)
		return
	var dyn_key := "%d_%d_%s_%d_%d" % [int(freq), int(dur * 1000.0), wave_type, int(gain * 100.0), int(slide_to)]
	if not _sfx_cache.has(dyn_key):
		_sfx_cache[dyn_key] = _bake_layers([{"freq": freq, "dur": dur, "wave": wave_type, "gain": gain, "slide": slide_to}])
	_play_cached(dyn_key, 40)

func play_gunshot(weapon_type: String, is_pap: bool = false, weapon_id: String = "") -> void:
	if is_pap:
		_play_cached("shot_pap", 35, 0.06)
	if weapon_id == "deagle":
		_play_cached("shot_deagle", 40, 0.04)
		return
	if weapon_id == "revolver":
		_play_cached("shot_revolver", 40, 0.04)
		return
	if weapon_id == "ak47" or weapon_id == "lmg":
		_play_cached("shot_ak47", 30, 0.04)
		return
	if weapon_id == "p90" or weapon_id == "vector":
		_play_cached("shot_p90", 28, 0.05)
		return
	match weapon_type:
		"shotgun":
			if not _play_group("fire_shotgun", 35, 0.04):
				_play_cached("shot_shotgun", 35, 0.04)
		"sniper":
			_play_cached("shot_sniper", 45, 0.03)
		"pistol":
			_play_cached("shot_pistol", 30, 0.04, 1.24)
			_play_cached("shot_pistol_snap", 30, 0.06, 1.0)
		"smg":
			if not _play_group("fire_smg", 28, 0.05):
				_play_cached("shot_smg", 30, 0.05)
		"energy":
			_play_cached("shot_energy", 35, 0.04)
		_:
			if not _play_group("fire_rifle", 30, 0.04):
				_play_cached("shot_rifle", 30, 0.04)

func play_board_repair() -> void:
	_play_cached("board_repair", 90, 0.08)

func play_perk_jingle() -> void:
	_play_cached("perk_jingle", 250)

func play_box_jingle() -> void:
	_play_cached("box_jingle", 250)

func play_round_bell(is_start: bool = true) -> void:
	_play_cached("round_start_sting" if is_start else "round_end_sting", 250)

func play_ui_hover() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("ui_hover", 42, 0.03)

func play_ui_tab() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("ui_tab", 60, 0.02)

func play_ui_confirm() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("ui_confirm", 70, 0.02)

func play_menu_ambient(active: bool) -> void:
	if not is_instance_valid(_ambient_player):
		return
	if DisplayServer.get_name() == "headless":
		if _ambient_player.playing:
			_ambient_player.stop()
		return
	if active:
		var amb: AudioStreamWAV = _sfx_cache.get("menu_ambient", null)
		if amb != null and _ambient_player.stream != amb:
			_ambient_player.stream = amb
		if not _ambient_player.playing:
			_ambient_player.play()
	else:
		if _ambient_player.playing:
			_ambient_player.stop()

func play_explosion() -> void:
	if not _play_group("explosion", 70, 0.06):
		_play_cached("explosion", 70, 0.05)

func play_barrel_ignite(world_pos: Vector3) -> void:
	play_3d("barrel_fire", world_pos, 32.0, 0.05, 80)

func play_tinnitus() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("tinnitus", 1800, 0.0)

func play_ads(entering: bool) -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("ads_in" if entering else "ads_out", 90, 0.04)

func play_sight_swap() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("sight_swap", 120, 0.03)

func play_low_ammo() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("low_ammo", 55, 0.04)

func play_kill_confirm(is_headshot: bool) -> void:
	if is_headshot:
		if not _play_group("confirm_head", 35, 0.05):
			_play_cached("headshot", 35, 0.05)
	if not _play_group("confirm_kill", 45, 0.05):
		_play_cached("kill_confirm", 45, 0.05)

func play_surface_step(surface: String, sprinting: bool, crouching: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if crouching:
		_play_cached("step_crouch", 140, 0.06)
		return
	var g := "step_concrete"
	match surface:
		"metal":
			g = "step_metal"
		"wood":
			g = "step_wood"
		"sand", "dirt":
			g = "step_sand"
		"water":
			g = "step_water"
	var bp := 1.12 if sprinting else 0.96
	if not _play_group(g, 110, 0.07, bp):
		_play_cached("step_sprint" if sprinting else "step_walk", 120, 0.08)

func play_surface_impact(surface: String, world_pos: Vector3) -> void:
	var g := "hit_concrete"
	match surface:
		"metal":
			g = "hit_metal"
		"wood":
			g = "hit_wood"
		"glass":
			g = "hit_glass"
		"sand", "dirt":
			g = "hit_sand"
		"water":
			g = "hit_water"
		"flesh":
			g = "hit_flesh"
	_play_group_3d(g, world_pos, 26.0, 0.08, 45)

func play_body_fall(world_pos: Vector3) -> void:
	_play_group_3d("body_fall", world_pos, 24.0, 0.08, 120)

func play_player_hurt() -> void:
	if DisplayServer.get_name() != "headless":
		_play_group("player_hit", 160, 0.06)

func play_breath_recover() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("breath_recover", 2000, 0.03)

func play_turret_fire(world_pos: Vector3) -> void:
	_play_group_3d("turret_fire", world_pos, 38.0, 0.05, 55)

func play_turret_event(kind: String, world_pos: Vector3) -> void:
	play_3d(kind, world_pos, 32.0, 0.04, 100)

func play_grenade_action(kind: String) -> void:
	_play_cached(kind, 90, 0.04)

func play_map_ambient(mid: String) -> void:
	if not is_instance_valid(_ambient_player) or DisplayServer.get_name() == "headless":
		return
	var k := "amb_wind" if mid == "tacos" else ("amb_boiler" if mid == "metro" else "amb_room")
	var st: AudioStream = _sfx_cache.get(k, null)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	if _ambient_player.stream != st:
		_ambient_player.stream = st
	if not _ambient_player.playing:
		_ambient_player.play()

func play_powerup() -> void:
	_play_cached("powerup", 80, 0.03)

func play_medkit() -> void:
	_play_cached("medkit", 100)

func play_zombie_hurt() -> void:
	_play_cached("zombie_hurt", 95, 0.14)

func play_zombie_scream() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("zombie_scream", 900, 0.12)

func play_reload_for_duration(wep_type: String, duration: float) -> void:
	if _master_vol <= 0.005 or not is_instance_valid(_reload_player):
		return
	var key := "reload_pistol_full" if (wep_type == "pistol" or wep_type == "smg") else "reload_auto_full"
	if not _sfx_cache.has(key):
		key = "reload_0"
	if not _sfx_cache.has(key):
		return
	var st: AudioStream = _sfx_cache[key]
	var slen := st.get_length()
	var dur := maxf(0.25, duration)
	_reload_player.stop()
	_reload_player.stream = st
	_reload_player.pitch_scale = clampf(slen / dur, 0.85, 2.2) if slen > 0.1 else 1.0
	_reload_player.play()

func stop_reload() -> void:
	if is_instance_valid(_reload_player):
		_reload_player.stop()

func play_reload_stage(stage: int) -> void:
	if _master_vol <= 0.005 or not is_instance_valid(_reload_player):
		return
	var key := "reload_" + str(clampi(stage, 0, 3))
	if not _sfx_cache.has(key):
		return
	_reload_player.stop()
	_reload_player.stream = _sfx_cache[key]
	_reload_player.pitch_scale = 1.0
	_reload_player.play()

func play_ricochet(is_metal: bool = true) -> void:
	_play_cached("ricochet_metal" if is_metal else "ricochet_stone", 48, 0.14)

func play_hitmarker(is_headshot: bool) -> void:
	if is_headshot:
		if not _play_group("confirm_head", 35, 0.05):
			_play_cached("headshot", 35, 0.05)
	else:
		if not _play_group("confirm_hit", 35, 0.05):
			_play_cached("hit", 35, 0.05)

func play_purchase(ok: bool = true) -> void:
	_play_cached("buy_ok" if ok else "buy_fail", 60)

func play_melee() -> void:
	_play_cached("melee", 220, 0.08)

func play_melee_hit() -> void:
	_play_cached("melee_hit", 160, 0.05)

func play_slide() -> void:
	_play_cached("slide", 250, 0.06)

func play_revive() -> void:
	_play_cached("revive", 200)

func play_heartbeat() -> void:
	_play_cached("heartbeat", 650)
	_play_group("breath_low", 1400, 0.05)

func play_armor_hit() -> void:
	_play_cached("hit_armor", 42, 0.08)

func play_step_crouch() -> void:
	_play_cached("step_crouch", 140, 0.06)

func play_land_heavy() -> void:
	_play_cached("land_heavy", 90, 0.05)

func play_inspect() -> void:
	_play_cached("inspect", 250, 0.04)

func play_weapon_equip() -> void:
	_play_cached("weapon_equip", 65, 0.03)

func play_nuke() -> void:
	_play_cached("nuke_boom", 350)

func play_crate_tick() -> void:
	if DisplayServer.get_name() != "headless":
		_play_cached("crate_tick", 24, 0.05)

func play_crate_reveal(rarity: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if rarity == "LENDÁRIA" or rarity == "MÍTICA":
		_play_cached("crate_reveal_legendary", 220, 0.0)
	else:
		_play_cached("crate_reveal_rare", 160, 0.02)

func _exit_tree() -> void:
	_sfx_cache.clear()
	_sfx_groups.clear()
	_last_play_msec.clear()

func play_3d(key: String, world_pos: Vector3, max_dist: float = 28.0, pitch_jitter: float = 0.08, min_interval_ms: int = 80) -> void:
	if _players_3d.is_empty() or DisplayServer.get_name() == "headless":
		return
	if min_interval_ms > 0:
		var now := Time.get_ticks_msec()
		var ck := "3d_" + key
		var last := int(_last_play_msec.get(ck, -999999))
		if now - last < min_interval_ms:
			return
		_last_play_msec[ck] = now
	var wav: AudioStream = _sfx_cache.get(key, null)
	if wav == null:
		return
	var p3: AudioStreamPlayer3D = _players_3d[_idx_3d]
	_idx_3d = (_idx_3d + 1) % POOL_3D_SIZE
	if not is_instance_valid(p3):
		return
	p3.stream = wav
	p3.max_distance = max_dist
	p3.global_position = world_pos
	p3.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p3.play()
