class_name ZombieMapBase
extends Node3D

signal round_changed(round_num: int, remaining: int, total: int)
signal wave_intermission(cleared_round: int, seconds_left: float)
signal defense_wheel_requested()
signal powerup_changed(active_map: Dictionary)
signal game_over_triggered(final_round: int, total_kills: int)
signal nuke_triggered

const ZOMBIE_SCENE := preload("res://scenes/zombie.tscn")
const POWERUP_PACK_SCENE := preload("res://assets/models/drops/power_up_meshes.glb")

@onready var map_geometry: Node3D = $MapGeometry
@onready var interactables_root: Node3D = $Interactables
@onready var zombies_root: Node3D = $Zombies
@onready var pickups_root: Node3D = $Pickups
@onready var player: CharacterBody3D = $FPSPlayer

var map_id: String = "der_riese"
var map_cfg: Dictionary = {}

var doors: Array[Dictionary] = []
var perks: Array[Dictionary] = []
var wall_buys: Array[Dictionary] = []
var unlocked_zones: Dictionary = {"start": true, "courtyard": true}
var mystery_box_node: Node3D = null
var _box_state: String = "idle" # "idle", "spinning", "ready"
var _last_zombie_enraged: bool = false
var _box_lid_pivot: Node3D = null
var _box_weapon_pivot: Node3D = null
var _box_glow_beam: MeshInstance3D = null
var _box_sky_beam: MeshInstance3D = null
var _box_sky_mat: StandardMaterial3D = null
var _box_glow_mat: StandardMaterial3D = null
var _box_label: Label3D = null
var _box_spin_time: float = 0.0
var _box_next_tick: float = 0.0
var _box_shown_wid: String = ""
var _box_won_wid: String = ""
var _box_claim_timer: float = 0.0
var _box_last_sec: int = -1
var _box_model_cache: Dictionary = {} # wid -> Node3D pre-instantiated child of _box_weapon_pivot
var windows: Array[Dictionary] = []
var pap_node: Node3D = null
var armory_node: Node3D = null

var spawn_queue: Array[String] = []
var spawn_timer: float = 0.8
var next_round_timer: float = 0.0
var round_kills: int = 0
var round_total: int = 0

var active_powerups := {"insta_kill": 0.0, "double_points": 0.0}
var world_powerups: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _last_pu_key: String = ""
var _net_send_timer: float = 0.0
var _net_world_timer: float = 0.0
var _next_net_zid: int = 1
var _remote_players: Dictionary = {}
const MAX_ACTIVE_ZOMBIES: int = 24
var _zombie_pool: Array[CharacterBody3D] = []
var _remote_zombies: Dictionary = {}
var _remote_tracers: Array[Dictionary] = []
var _remote_tracer_pool: Array[MeshInstance3D] = []
var _remote_tracer_idx: int = 0
var _revive_target: String = ""
var _revive_progress: float = 0.0
var _nav_region: NavigationRegion3D = null
var _nav_mesh: NavigationMesh = null
var _world_env: WorldEnvironment = null
var net_ping_ms: int = 0
var _last_rx_tick_ms: int = 0
var _flicker_lights: Array[Dictionary] = []
var _explosive_barrels: Array[Dictionary] = []
var _water_puddles: Array[Dictionary] = []
var _puddle_nodes: Array[MeshInstance3D] = []
var _sentry_turret: Dictionary = {}
var _deployed_defenses: Array[Dictionary] = []
var _place_kind: String = ""
var _place_ghost: Node3D = null
var _place_valid: bool = false
var _place_yaw_off: float = 0.0
var _place_holo_mat: StandardMaterial3D = null
var _place_cone_mat: StandardMaterial3D = null
var _dust_mm: MultiMeshInstance3D = null
var _dust_data: Array[Dictionary] = []
var _story_beacons: Array[MeshInstance3D] = []
var _atmo_time: float = 0.0
var _win_repair_timer: float = 0.0
var _floor_aabb: AABB = AABB(Vector3(-80.0, -1.0, -80.0), Vector3(160.0, 9.0, 160.0))
var _registered_walls: Array[Dictionary] = []
var _floor_overlay_rects: Array[Rect2] = []
var _geometry_validation_errors: Array[String] = []
const UAL1_AVATAR_SCENE := preload("res://assets/models/characters/UAL1_Standard.glb")
const Operator3PRigScript := preload("res://scripts/player/operator_3p_rig.gd")
const MapBatchOptimizerScript := preload("res://scripts/maps/map_batch_optimizer.gd")

static var _normal_tex_cache: Dictionary = {}
static var _shared_tac_mats: Dictionary = {}
static var _shared_brick_mat: StandardMaterial3D = null
static var _shared_cobble_mat: StandardMaterial3D = null
static var _shared_hazard_mat: StandardMaterial3D = null
static var _shared_chalk_mat: ShaderMaterial = null
static var _shared_chalk_border_mat: StandardMaterial3D = null
static var _shared_chalk_bp_mat: StandardMaterial3D = null
static var _shared_chalk_halo_mat: StandardMaterial3D = null
static var _shared_pu_aura_mat: StandardMaterial3D = null
static var _shared_perk_neon: Dictionary = {}

static func clear_static_caches() -> void:
	_normal_tex_cache.clear()
	_shared_tac_mats.clear()
	_shared_brick_mat = null
	_shared_cobble_mat = null
	_shared_hazard_mat = null
	_shared_chalk_mat = null
	_shared_chalk_border_mat = null
	_shared_chalk_bp_mat = null
	_shared_chalk_halo_mat = null
	_shared_pu_aura_mat = null
	_shared_perk_neon.clear()

var _mat_cobble: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_hazard: StandardMaterial3D

func _ready() -> void:
	map_id = _get_map_id()
	GameData.reset_match()
	_init_materials()
	_build_map_environment()
	_setup_aaa_horror_details()
	_build_map_occluders()
	apply_graphics_quality()
	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var batch_res := MapBatchOptimizerScript.optimize_static_map(map_geometry, true)
		_vis_optimizer.reset(int(batch_res.get("chunks", 0)))
		print("[WEB_BATCH %s] merged=%d batches=%d chunks=%d" % [map_id, int(batch_res.get("merged", 0)), int(batch_res.get("batches", 0)), int(batch_res.get("chunks", 0))])
	else:
		_vis_optimizer.reset(0)
	_setup_zombies_systems(map_id)
	player.world_ref = self
	if OS.has_feature("web") and is_instance_valid(player.camera):
		player.camera.far = 65.0
	_prewarm_combat_shaders()
	if map_cfg.has("spawn_pos"):
		var sp_pos: Vector3 = map_cfg["spawn_pos"]
		if NetService.is_multiplayer_match():
			var my_slot := 0
			var me_u := MarketService.get_username()
			var plist: Array = NetService.current_room.get("players", [])
			for idx in plist.size():
				if str(plist[idx].get("username", "")) == me_u:
					my_slot = idx
					break
			var slot_offsets := [Vector3(-1.4, 0.0, 0.0), Vector3(1.4, 0.0, 0.0), Vector3(-1.4, 0.0, 1.4), Vector3(1.4, 0.0, 1.4)]
			sp_pos += slot_offsets[my_slot % slot_offsets.size()]
		player.global_position = sp_pos
		player.reset_physics_interpolation()
	if map_cfg.has("spawn_yaw"):
		player.yaw = float(map_cfg["spawn_yaw"])
	player.player_died.connect(_on_player_died)
	if NetService.is_multiplayer_match():
		NetService.connect_ws()
		NetService.peer_state_received.connect(_on_net_peer_state)
		NetService.peer_shot_received.connect(_on_net_peer_shot)
		NetService.world_state_received.connect(_on_net_world_state)
		NetService.door_buy_requested.connect(_on_net_door_buy)
		NetService.zombie_hit_requested.connect(_on_net_zombie_hit)
		NetService.zombie_died_received.connect(_on_net_zombie_died)
		NetService.player_damage_received.connect(_on_net_player_damage)
		NetService.powerup_received.connect(_on_net_powerup)
		NetService.revive_received.connect(_on_net_revive)
	if not NetService.is_multiplayer_match() or NetService.is_host():
		_start_round(1)
	AudioSynth.play_map_ambient(map_id)
	ZombieSDK.record_match_start(map_id)

## Subclasses override to return their GameData.MAPS key
func _get_map_id() -> String:
	return "der_riese"

## Subclasses override to build unique 3D map geometry & lighting
func _build_map_environment() -> void:
	pass

func _init_materials() -> void:
	_mat_cobble = _make_procedural_cobble_mat()
	_mat_brick = _make_procedural_brick_mat()
	_mat_plaster = _make_tac_mat("res://assets/textures/tactical/plaster.png", Color("#6c7785"), Vector3(0.45, 0.45, 0.45), 0.64, 0.14)
	_mat_wood = _make_tac_mat("res://assets/textures/tactical/wood.png", Color("#875d3b"), Vector3(0.65, 0.65, 0.65), 0.78, 0.02)
	_mat_metal = _make_tac_mat("res://assets/textures/tactical/metal.png", Color("#64748b"), Vector3(0.55, 0.55, 0.55), 0.45, 0.22)
	_mat_hazard = _make_hazard_mat()

func _make_procedural_cobble_mat() -> StandardMaterial3D:
	if _shared_cobble_mat != null:
		return _shared_cobble_mat
	var is_web := OS.has_feature("web")
	var dim := 64 if is_web else 128
	var cell := 8 if is_web else 16
	var half_c := 4 if is_web else 8
	var n := FastNoiseLite.new()
	n.seed = 9351
	n.frequency = 0.08
	var n_img := n.get_seamless_image(dim, dim)
	var alb := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	var bump: Image = null if is_web else Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	for y in dim:
		var row := int(y / cell)
		var ly := y % cell
		var x_off := (row % 2) * half_c
		for x in dim:
			var lx := (x + x_off) % cell
			var g := n_img.get_pixel(x, y).r
			var seam := (ly < 1) or (lx < 1)
			if seam:
				var sc := 0.14 + g * 0.05
				alb.set_pixel(x, y, Color(sc, sc * 0.98, sc * 0.94, 1.0))
				if bump:
					bump.set_pixel(x, y, Color(0.16, 0.16, 0.16, 1.0))
			else:
				var sid := hash(Vector2i(int((x + x_off) / cell), row)) % 4
				var shade := 0.28 + float(sid) * 0.028 + (g - 0.5) * 0.11
				alb.set_pixel(x, y, Color(shade * 1.02, shade * 0.99, shade * 0.94, 1.0))
				if bump:
					var bh := clampf(0.56 + g * 0.36, 0.35, 1.0)
					bump.set_pixel(x, y, Color(bh, bh, bh, 1.0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(alb)
	if bump:
		bump.bump_map_to_normal_map(4.5)
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(bump)
		m.normal_scale = 0.90
	m.roughness = 0.86
	m.metallic = 0.04
	m.uv1_triplanar = not OS.has_feature("web")
	m.uv1_world_triplanar = not OS.has_feature("web")
	m.uv1_scale = Vector3(1.5, 1.5, 1.5) if OS.has_feature("web") else Vector3(0.45, 0.45, 0.45)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shared_cobble_mat = m
	return m

func _make_hazard_mat() -> StandardMaterial3D:
	if _shared_hazard_mat != null:
		return _shared_hazard_mat
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var band := ((x + y) % 32) < 16
			img.set_pixel(x, y, Color("#eab308") if band else Color("#18181b"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.55
	m.metallic = 0.25
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.2, 1.2, 1.2)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shared_hazard_mat = m
	return m

func _make_procedural_brick_mat() -> StandardMaterial3D:
	if _shared_brick_mat != null:
		return _shared_brick_mat
	var is_web := OS.has_feature("web")
	var dim := 64 if is_web else 128
	var rh := 8 if is_web else 16
	var bw := 16 if is_web else 32
	var n := FastNoiseLite.new()
	n.seed = 4209
	n.frequency = 0.09
	var n_img := n.get_seamless_image(dim, dim)
	var alb := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	var bump: Image = null if is_web else Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	for y in dim:
		var row := int(y / rh)
		var ly := y % rh
		var x_off := (row % 2) * rh
		for x in dim:
			var lx := (x + x_off) % bw
			var is_mortar := (ly < (1 if is_web else 2)) or (lx < (1 if is_web else 2))
			var g := n_img.get_pixel(x, y).r
			if is_mortar:
				var mc := 0.24 + g * 0.08
				alb.set_pixel(x, y, Color(mc, mc * 0.96, mc * 0.90, 1.0))
				if bump:
					bump.set_pixel(x, y, Color(0.18, 0.18, 0.18, 1.0))
			else:
				var bid := hash(Vector2i(int((x + x_off) / bw), row)) % 5
				var tone := 0.85 + float(bid) * 0.04 + (g - 0.5) * 0.18
				alb.set_pixel(x, y, Color(0.38 * tone, 0.20 * tone, 0.14 * tone, 1.0))
				if bump:
					var bh := clampf(0.62 + g * 0.35, 0.4, 1.0)
					bump.set_pixel(x, y, Color(bh, bh, bh, 1.0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(alb)
	if bump:
		bump.bump_map_to_normal_map(5.0)
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(bump)
		m.normal_scale = 1.05
	m.roughness = 0.88
	m.metallic = 0.03
	m.uv1_triplanar = not OS.has_feature("web")
	m.uv1_world_triplanar = not OS.has_feature("web")
	m.uv1_scale = Vector3(1.5, 1.5, 1.5) if OS.has_feature("web") else Vector3(0.45, 0.45, 0.45)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if OS.has_feature("web"):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	_shared_brick_mat = m
	return m

func _make_tac_mat(tex_path: String, tint: Color, tri_scale: Vector3, rough: float = 0.82, met: float = 0.05) -> StandardMaterial3D:
	var cache_key := "%s|%s|%s|%.2f|%.2f" % [tex_path, tint.to_html(false), str(tri_scale), rough, met]
	if _shared_tac_mats.has(cache_key):
		return _shared_tac_mats[cache_key]
	var is_web := OS.has_feature("web")
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_triplanar = not is_web
	m.uv1_world_triplanar = not is_web
	m.uv1_scale = Vector3(2.0, 2.0, 2.0) if is_web else tri_scale
	m.roughness = rough
	m.metallic = met
	if is_web:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	if ResourceLoader.exists(tex_path):
		var t := ResourceLoader.load(tex_path) as Texture2D
		if t:
			m.albedo_texture = t
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if not is_web:
				if not _normal_tex_cache.has(tex_path):
					var img := t.get_image()
					if img and not img.is_empty():
						var bump := img.duplicate()
						if bump.is_compressed():
							bump.decompress()
						if bump.has_mipmaps():
							bump.clear_mipmaps()
						bump.bump_map_to_normal_map(3.2)
						_normal_tex_cache[tex_path] = ImageTexture.create_from_image(bump)
				if _normal_tex_cache.has(tex_path):
					m.normal_enabled = true
					m.normal_texture = _normal_tex_cache[tex_path]
					m.normal_scale = 0.70
	_shared_tac_mats[cache_key] = m
	return m

func _make_pbr_mat(pbr_id: String, tint: Color, tri_scale: Vector3, rough_mult: float = 0.85, met: float = 0.06, norm_scale: float = 0.90) -> StandardMaterial3D:
	var cache_key := "pbr|%s|%s|%s|%.2f|%.2f|%.2f" % [pbr_id, tint.to_html(false), str(tri_scale), rough_mult, met, norm_scale]
	if _shared_tac_mats.has(cache_key):
		return _shared_tac_mats[cache_key]
	var base := "res://assets/maps/shared_pbr/" + pbr_id
	var alb_p := base + "_albedo.jpg"
	var nor_p := base + "_normal.jpg"
	var rgh_p := base + "_rough.jpg"
	if not ResourceLoader.exists(alb_p):
		return _make_tac_mat("res://assets/textures/tactical/concrete.png", tint, tri_scale, rough_mult, met)
	var is_web := OS.has_feature("web")
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = ResourceLoader.load(alb_p) as Texture2D
	# On WebGL2/browsers, use per-vertex Lambert shading and skip normal/roughness maps for locked 60 FPS
	if is_web:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	else:
		if ResourceLoader.exists(nor_p):
			m.normal_enabled = true
			m.normal_texture = ResourceLoader.load(nor_p) as Texture2D
			m.normal_scale = norm_scale
		if ResourceLoader.exists(rgh_p):
			m.roughness_texture = ResourceLoader.load(rgh_p) as Texture2D
	m.roughness = rough_mult
	m.metallic = met
	m.uv1_triplanar = not is_web
	m.uv1_world_triplanar = not is_web
	m.uv1_scale = Vector3(2.0, 2.0, 2.0) if is_web else tri_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shared_tac_mats[cache_key] = m
	return m

func _make_sign_mat(tex_path: String, emissive_energy: float = 0.45, rough: float = 0.72) -> StandardMaterial3D:
	var cache_key := "sign|%s|%.2f|%.2f" % [tex_path, emissive_energy, rough]
	if _shared_tac_mats.has(cache_key):
		return _shared_tac_mats[cache_key]
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.metallic = 0.0
	if ResourceLoader.exists(tex_path):
		var t := ResourceLoader.load(tex_path) as Texture2D
		if t:
			m.albedo_texture = t
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if emissive_energy > 0.25:
				# Crisp backlit/neon sign: unshaded below HDR bloom threshold so Portuguese text never blows out white
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				var lum := clampf(0.70 + emissive_energy * 0.16, 0.74, 0.88)
				m.albedo_color = Color(lum, lum, lum, 1.0)
			else:
				m.albedo_color = Color(0.86, 0.86, 0.86, 1.0)
	_shared_tac_mats[cache_key] = m
	return m

func _add_framed_sign(sign_name: String, pos: Vector3, rot_y: float, sz: Vector2, tex_path: String, frame_mat: Material, emissive_energy: float = 0.50, double_sided: bool = false, hang_to_ceil_y: float = -1.0) -> Node3D:
	var root := Node3D.new()
	root.name = sign_name
	root.position = pos
	root.rotation.y = rot_y
	map_geometry.add_child(root)

	var frame := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(sz.x + 0.10, sz.y + 0.10, 0.12)
	frame.mesh = fbm
	frame.material_override = frame_mat
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(frame)

	var smat := _make_sign_mat(tex_path, emissive_energy, 0.30)
	var qm := QuadMesh.new()
	qm.size = sz
	var front := MeshInstance3D.new()
	front.mesh = qm
	front.material_override = smat
	front.position = Vector3(0.0, 0.0, 0.066)
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(front)

	if double_sided:
		var back := MeshInstance3D.new()
		back.mesh = qm
		back.material_override = smat
		back.position = Vector3(0.0, 0.0, -0.066)
		back.rotation.y = PI
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(back)

	if hang_to_ceil_y > pos.y + sz.y * 0.5 + 0.05:
		var rod_h := hang_to_ceil_y - (pos.y + sz.y * 0.5)
		var rod_m := CylinderMesh.new()
		rod_m.top_radius = 0.025
		rod_m.bottom_radius = 0.025
		rod_m.height = rod_h
		rod_m.radial_segments = 8
		for rx in [-sz.x * 0.38, sz.x * 0.38]:
			var rmi := MeshInstance3D.new()
			rmi.mesh = rod_m
			rmi.material_override = frame_mat
			rmi.position = Vector3(rx, sz.y * 0.5 + rod_h * 0.5, 0.0)
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rmi)
	return root

func _add_floor_decal(tex_path: String, pos: Vector3, sz: Vector2, rot_y: float = 0.0, alpha: float = 0.85) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var cache_key := "decal|%s|%.2f" % [tex_path, alpha]
	var mat: StandardMaterial3D
	if _shared_tac_mats.has(cache_key):
		mat = _shared_tac_mats[cache_key]
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
		mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.62
		mat.metallic = 0.05
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_shared_tac_mats[cache_key] = mat
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.material_override = mat
	mi.position = Vector3(pos.x, pos.y, pos.z)
	mi.rotation = Vector3(-PI * 0.5, rot_y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(mi)

func _add_wall_decal(tex_path: String, pos: Vector3, sz: Vector2, rot_y: float = 0.0, alpha: float = 0.88) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var cache_key := "wdecal|%s|%.2f" % [tex_path, alpha]
	var mat: StandardMaterial3D
	if _shared_tac_mats.has(cache_key):
		mat = _shared_tac_mats[cache_key]
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
		mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.78
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_shared_tac_mats[cache_key] = mat
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(mi)

func _add_ceiling_infrastructure(x0: float, x1: float, z0: float, z1: float, ceil_y: float, beam_mat: Material, duct_mat: Material, step_z: float = 12.0, duct_xs: Array = []) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var d := z1 - z0
	# Transverse concrete/steel ceiling ribs
	var beam_zs: Array[float] = []
	var cur_z := z0 + step_z * 0.5
	while cur_z < z1 - 2.0:
		beam_zs.append(cur_z)
		cur_z += step_z
	if not beam_zs.is_empty():
		var b_mm := MultiMeshInstance3D.new()
		var b_res := MultiMesh.new()
		b_res.transform_format = MultiMesh.TRANSFORM_3D
		var b_box := BoxMesh.new()
		b_box.size = Vector3(w, 0.28, 0.52)
		b_res.mesh = b_box
		b_res.instance_count = beam_zs.size()
		for i in beam_zs.size():
			b_res.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cx, ceil_y - 0.14, beam_zs[i])))
		b_mm.multimesh = b_res
		b_mm.material_override = beam_mat
		b_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(b_mm)
	# Longitudinal metallic HVAC ducts & conduit pipes
	for dx in duct_xs:
		var dmi := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = Vector3(0.58, 0.34, d)
		dmi.mesh = dbm
		dmi.material_override = duct_mat
		dmi.position = Vector3(float(dx), ceil_y - 0.26, cz)
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(dmi)
		# Parallel conduit pipe
		var pmi := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.11, 0.11, d)
		pmi.mesh = pbm
		pmi.material_override = duct_mat
		pmi.position = Vector3(float(dx) + 0.48, ceil_y - 0.18, cz)
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(pmi)

func _add_emergency_beacon(pos: Vector3, col: Color = Color("#ef4444")) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.16
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(mi)

func _add_fire_extinguisher(pos: Vector3, rot_y: float = 0.0) -> void:
	# Pure visual wall prop (no collider -> never snags player/zombies)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	map_geometry.add_child(root)
	var red_m := StandardMaterial3D.new()
	red_m.albedo_color = Color("#b91c1c")
	red_m.metallic = 0.45
	red_m.roughness = 0.28
	var blk_m := StandardMaterial3D.new()
	blk_m.albedo_color = Color("#18181b")
	blk_m.roughness = 0.65
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.085
	cm.height = 0.48
	cm.radial_segments = 10
	cyl.mesh = cm
	cyl.material_override = red_m
	cyl.position = Vector3(0.0, 0.0, 0.11)
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cyl)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.08, 0.10, 0.12)
	top.mesh = tm
	top.material_override = blk_m
	top.position = Vector3(0.0, 0.28, 0.11)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(top)

func _add_safety_cone(pos: Vector3) -> void:
	# Decorative orange traffic cone (no collider -> clean kiting)
	var org_m := StandardMaterial3D.new()
	org_m.albedo_color = Color("#ea580c")
	org_m.roughness = 0.48
	var wht_m := StandardMaterial3D.new()
	wht_m.albedo_color = Color("#f8fafc")
	wht_m.emission_enabled = true
	wht_m.emission = Color("#f8fafc")
	wht_m.emission_energy_multiplier = 0.25
	var root := Node3D.new()
	root.position = pos
	map_geometry.add_child(root)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.04, 0.36)
	base.mesh = bm
	base.material_override = org_m
	base.position = Vector3(0.0, 0.02, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(base)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.14
	cm.height = 0.56
	cm.radial_segments = 10
	cone.mesh = cm
	cone.material_override = org_m
	cone.position = Vector3(0.0, 0.30, 0.0)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cone)
	var band := MeshInstance3D.new()
	var rcm := CylinderMesh.new()
	rcm.top_radius = 0.075
	rcm.bottom_radius = 0.095
	rcm.height = 0.10
	rcm.radial_segments = 10
	band.mesh = rcm
	band.material_override = wht_m
	band.position = Vector3(0.0, 0.38, 0.0)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(band)

func _scatter_window_decals(map_key: String) -> void:
	var cfg: Dictionary = GameData.MAPS.get(map_key, {})
	var wins: Array = cfg.get("windows", [])
	for i in wins.size():
		var w: Dictionary = wins[i]
		var wp: Vector3 = w.get("pos", Vector3.ZERO)
		var ry: float = float(w.get("rot_y", 0.0))
		var fwd := Vector3(sin(ry), 0.0, cos(ry))
		_add_floor_decal("res://assets/maps/shared_decals/decal_blood.png", Vector3(wp.x, 0.024, wp.z) + fwd * 1.45, Vector2(2.3, 2.3), ry + float(i) * 0.7, 0.80)
		_add_floor_decal("res://assets/maps/shared_decals/decal_grime.png", Vector3(wp.x, 0.022, wp.z) + fwd * 2.2, Vector2(3.6, 3.2), float(i) * 1.1, 0.65)

func _add_solid_box(box_name: String, pos: Vector3, sz: Vector3, mat: Material, parent: Node = map_geometry) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = 1
	body.collision_mask = 0
	var bn := box_name.to_lower()
	if "metal" in bn or "rail" in bn or "catraca" in bn or "psd" in bn or "train" in bn or "steel" in bn or "beam" in bn or "duct" in bn:
		body.set_meta("surface", "metal")
	elif "wood" in bn or "crate" in bn or "desk" in bn or "shelf" in bn or "board" in bn:
		body.set_meta("surface", "wood")
	else:
		body.set_meta("surface", "concrete")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(col)
	body.add_child(mi)
	if parent == map_geometry and sz.y >= 2.2 and (sz.x >= 4.0 or sz.z >= 4.0):
		var occ := OccluderInstance3D.new()
		var bocc := BoxOccluder3D.new()
		bocc.size = sz
		occ.occluder = bocc
		body.add_child(occ)
	parent.add_child(body)
	body.position = pos
	return body

## Adds an invisible solid BoxShape3D blocker for modular 3D props/walls without z-fighting
func _add_collider_box(col_name: String, pos: Vector3, sz: Vector3, parent: Node = map_geometry) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	body.position = pos
	return body

## Continuous solid floor slab covering [x0..x1, z0..z1] + exterior margin so zero sky gaps or floor holes can ever occur
func build_continuous_base_slab(x0: float, x1: float, z0: float, z1: float, margin: float, mat: Material) -> StaticBody3D:
	var min_x := minf(x0, x1) - margin
	var max_x := maxf(x0, x1) + margin
	var min_z := minf(z0, z1) - margin
	var max_z := maxf(z0, z1) + margin
	var w := max_x - min_x
	var d := max_z - min_z
	var cx := (min_x + max_x) * 0.5
	var cz := (min_z + max_z) * 0.5
	_floor_aabb = AABB(Vector3(min_x, -1.0, min_z), Vector3(w, 9.0, d))
	var slab := _add_solid_box("BaseFloorSlab", Vector3(cx, -0.25, cz), Vector3(w, 0.50, d), mat, map_geometry)
	for ch in slab.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return slab

## Visual-only non-overlapping floor finish above BaseFloorSlab (prevents Z-fighting & player trip collisions)
func add_floor_zone_overlay(zone_name: String, x0: float, x1: float, z0: float, z1: float, mat: Material, top_y: float = 0.014) -> MeshInstance3D:
	var rx0 := minf(x0, x1)
	var rx1 := maxf(x0, x1)
	var rz0 := minf(z0, z1)
	var rz1 := maxf(z0, z1)
	var r := Rect2(rx0 + 0.02, rz0 + 0.02, maxf(0.01, (rx1 - rx0) - 0.04), maxf(0.01, (rz1 - rz0) - 0.04))
	for prev in _floor_overlay_rects:
		if r.intersects(prev):
			top_y += 0.008
			break
	_floor_overlay_rects.append(r)
	var mi := MeshInstance3D.new()
	mi.name = zone_name
	var bm := BoxMesh.new()
	bm.size = Vector3(rx1 - rx0, 0.016, rz1 - rz0)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3((rx0 + rx1) * 0.5, top_y - 0.008, (rz0 + rz1) * 0.5)
	map_geometry.add_child(mi)
	return mi

## Solid sealed roof slab embedded cleanly onto top of walls (zero ceiling sky slits)
func add_sealed_ceiling_slab(ceil_name: String, x0: float, x1: float, z0: float, z1: float, wall_h: float, mat: Material, thick: float = 0.40) -> StaticBody3D:
	var w := absf(x1 - x0)
	var d := absf(z1 - z0)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var cl := _add_solid_box(ceil_name, Vector3(cx, wall_h + thick * 0.5 - 0.02, cz), Vector3(w, thick, d), mat, map_geometry)
	for ch in cl.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cl

## Builds & registers a solid wall segment with exact 4-block cutouts for doors (sill=0) and barricade windows (sill=0.90..2.60)
func build_wall_segment_with_openings(
	wall_id: String,
	span_start: float,
	span_end: float,
	fixed_coord: float,
	wall_thick: float,
	wall_h: float,
	along_x: bool,
	inward_sign: float,
	openings: Array,
	mat_main: Material,
	_mat_sill: Material = null,
	parent: Node = map_geometry
) -> Dictionary:
	var sorted := openings.duplicate(true)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["center"]) < float(b["center"]))
	var cur := span_start
	var idx := 0
	var base_embed := -0.05
	var full_h := wall_h - base_embed
	var full_cy := base_embed + full_h * 0.5
	for op in sorted:
		var oc := float(op["center"])
		var kind := str(op.get("kind", "window"))
		var default_sill := 0.90 if kind == "window" else 0.0
		var default_h := 1.70 if kind == "window" else 3.60
		var ow := float(op.get("width", 2.20 if kind == "window" else 4.50))
		var osill := maxf(0.0, float(op.get("sill", default_sill)))
		var oh := float(op.get("height", default_h))
		var op_a := clampf(oc - ow * 0.5, cur, span_end)
		var op_b := clampf(oc + ow * 0.5, op_a, span_end)
		var seg_len := op_a - cur
		if seg_len > 0.04:
			var sc := (cur + op_a) * 0.5
			var pos := Vector3(sc, full_cy, fixed_coord) if along_x else Vector3(fixed_coord, full_cy, sc)
			var sz := Vector3(seg_len, full_h, wall_thick) if along_x else Vector3(wall_thick, full_h, seg_len)
			_add_solid_box("%s_Seg%d" % [wall_id, idx], pos, sz, mat_main, parent)
		var open_len := op_b - op_a
		if open_len > 0.04 and osill > 0.04:
			var sill_c := (op_a + op_b) * 0.5
			var sill_h_tot := osill - base_embed
			var sill_cy := base_embed + sill_h_tot * 0.5
			var spos := Vector3(sill_c, sill_cy, fixed_coord) if along_x else Vector3(fixed_coord, sill_cy, sill_c)
			var ssz := Vector3(open_len, sill_h_tot, wall_thick) if along_x else Vector3(wall_thick, sill_h_tot, open_len)
			_add_solid_box("%s_Sill%d" % [wall_id, idx], spos, ssz, mat_main, parent)
		var hdr_base := osill + oh
		var hdr_h := wall_h - hdr_base
		if open_len > 0.04 and hdr_h > 0.04:
			var hc := (op_a + op_b) * 0.5
			var hpos := Vector3(hc, hdr_base + hdr_h * 0.5, fixed_coord) if along_x else Vector3(fixed_coord, hdr_base + hdr_h * 0.5, hc)
			var hsz := Vector3(open_len, hdr_h, wall_thick) if along_x else Vector3(wall_thick, hdr_h, open_len)
			_add_solid_box("%s_Hdr%d" % [wall_id, idx], hpos, hsz, mat_main, parent)
		cur = op_b
		idx += 1
	var tail_len := span_end - cur
	if tail_len > 0.04:
		var tc := (cur + span_end) * 0.5
		var tpos := Vector3(tc, full_cy, fixed_coord) if along_x else Vector3(fixed_coord, full_cy, tc)
		var tsz := Vector3(tail_len, full_h, wall_thick) if along_x else Vector3(wall_thick, full_h, tail_len)
		_add_solid_box("%s_Tail" % wall_id, tpos, tsz, mat_main, parent)
	var wall_rec := {
		"id": wall_id,
		"along_x": along_x,
		"fixed": fixed_coord,
		"span_start": span_start,
		"span_end": span_end,
		"thickness": wall_thick,
		"height": wall_h,
		"inward_sign": inward_sign,
		"openings": sorted,
	}
	_registered_walls.append(wall_rec)
	return wall_rec

## Legacy wrapper kept compatible for subclasses/mods
func _add_wall_with_openings(prefix: String, span_start: float, span_end: float, fixed_coord: float, wall_thick: float, wall_h: float, along_x: bool, openings: Array, mat: Material, parent: Node = map_geometry) -> void:
	build_wall_segment_with_openings(prefix, span_start, span_end, fixed_coord, wall_thick, wall_h, along_x, 1.0, openings, mat, null, parent)

## Pulls matching doors and windows from GameData.MAPS for an orthogonal wall segment so openings never drift from config
static func wall_openings_from_map(map_id_key: String, along_x: bool, fixed_coord: float, span_start: float, span_end: float, extra_archways: Array = []) -> Array:
	var ops: Array = []
	var cfg: Dictionary = GameData.MAPS.get(map_id_key, {})
	for wc in cfg.get("windows", []):
		var wp: Vector3 = wc["pos"]
		var fv := wp.z if along_x else wp.x
		var av := wp.x if along_x else wp.z
		if absf(fv - fixed_coord) <= 0.15 and av >= span_start + 0.4 and av <= span_end - 0.4:
			ops.append({
				"kind": "window",
				"center": av,
				"width": float(wc.get("width", 2.20)),
				"sill": float(wc.get("sill", 0.90)),
				"height": float(wc.get("open_h", 1.70)),
			})
	for dc in cfg.get("doors", []):
		var dp: Vector3 = dc["pos"]
		var ds: Vector3 = dc["size"]
		var fv := dp.z if along_x else dp.x
		var av := dp.x if along_x else dp.z
		var dw := ds.x if along_x else ds.z
		if absf(fv - fixed_coord) <= 0.15 and av >= span_start + 0.4 and av <= span_end - 0.4:
			ops.append({
				"kind": "door",
				"center": av,
				"width": dw,
				"sill": 0.0,
				"height": ds.y,
			})
	for arch in extra_archways:
		ops.append(arch)
	return ops

## Computes exact surface-flush wallbuy coordinates locked to a wall segment's inner plane
static func compute_wallbuy_pose(fixed_coord: float, along_val: float, wall_thick: float, along_x: bool, inward_sign: float, height_y: float = 1.55) -> Dictionary:
	var inner_face := fixed_coord + inward_sign * (wall_thick * 0.5)
	var surf := inner_face + inward_sign * 0.025
	var pos := Vector3(along_val, height_y, surf) if along_x else Vector3(surf, height_y, along_val)
	var rot_y := (0.0 if inward_sign > 0.0 else PI) if along_x else (PI * 0.5 if inward_sign > 0.0 else -PI * 0.5)
	return {"pos": pos, "rot_y": rot_y}

## Encloses exterior spawn space behind an indoor barricade window with a deep, lit maintenance corridor, overhead lamp & back door
func _add_window_alcove(prefix: String, win_pos: Vector3, rot_y: float, wall_thick: float, wall_h: float, alc_mats: Dictionary, depth: float = 5.0, inner_w: float = 3.4) -> void:
	var aroot := Node3D.new()
	aroot.name = prefix
	aroot.position = Vector3(win_pos.x, 0.0, win_pos.z)
	aroot.rotation.y = rot_y
	map_geometry.add_child(aroot)

	var alc_h := clampf(wall_h, 3.25, 3.55)
	var start_out := -wall_thick * 0.5
	var center_z := start_out - depth * 0.5
	var side_x := inner_w * 0.5 + 0.15
	var wt := 0.30
	var mat_wall: Material = alc_mats["wall"]
	var mat_floor: Material = alc_mats["floor"]
	var mat_trim: Material = alc_mats["trim"]
	var mat_bulb: Material = alc_mats["bulb"]
	var mat_cone: Material = alc_mats["cone"]
	var light_col: Color = alc_mats["light_col"]
	var fill_col: Color = alc_mats["fill_col"]

	# Corridor shell (floor, ceiling, side walls, back wall & dark baseboard trims)
	_add_solid_box("AlcFloor", Vector3(0.0, -0.155, center_z), Vector3(inner_w + 0.8, 0.30, depth + 0.4), mat_floor, aroot)
	_add_solid_box("AlcBack", Vector3(0.0, alc_h * 0.5, start_out - depth - wt * 0.5), Vector3(inner_w + wt * 2.0, alc_h, wt), mat_wall, aroot)
	_add_solid_box("AlcSideL", Vector3(-side_x, alc_h * 0.5, center_z), Vector3(wt, alc_h, depth), mat_wall, aroot)
	_add_solid_box("AlcSideR", Vector3(side_x, alc_h * 0.5, center_z), Vector3(wt, alc_h, depth), mat_wall, aroot)
	_add_solid_box("AlcCeil", Vector3(0.0, alc_h - 0.15, center_z), Vector3(inner_w + wt * 2.0, 0.30, depth + wt), mat_wall, aroot)

	# Architectural relief: baseboard trim + sunken rear maintenance door & glowing header beacon above head height
	_add_solid_box("AlcTrimL", Vector3(-inner_w * 0.5 + 0.03, 0.22, center_z), Vector3(0.06, 0.44, depth), mat_trim, aroot)
	_add_solid_box("AlcTrimR", Vector3(inner_w * 0.5 - 0.03, 0.22, center_z), Vector3(0.06, 0.44, depth), mat_trim, aroot)
	_add_solid_box("AlcBackDoorFrame", Vector3(0.0, 1.15, start_out - depth + 0.05), Vector3(2.16, 2.30, 0.12), mat_trim, aroot)
	var door_panel := MeshInstance3D.new()
	var dp_bm := BoxMesh.new()
	dp_bm.size = Vector3(1.82, 2.14, 0.06)
	door_panel.mesh = dp_bm
	door_panel.material_override = alc_mats["door"]
	door_panel.position = Vector3(0.0, 1.10, start_out - depth + 0.10)
	door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(door_panel)

	var rear_beacon := MeshInstance3D.new()
	var rb_bm := BoxMesh.new()
	rb_bm.size = Vector3(1.96, 0.13, 0.07)
	rear_beacon.mesh = rb_bm
	rear_beacon.material_override = alc_mats["beacon"]
	rear_beacon.position = Vector3(0.0, 2.40, start_out - depth + 0.10)
	rear_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(rear_beacon)

	# Suspended mid-corridor pendant cage lamp + vertical downward volumetric beam cone
	var lamp_z := start_out - 2.15
	var bulb_y := 2.78
	var stem_h := maxf(0.18, alc_h - 0.30 - bulb_y)
	var stem_mi := MeshInstance3D.new()
	var st_bm := BoxMesh.new()
	st_bm.size = Vector3(0.08, stem_h, 0.08)
	stem_mi.mesh = st_bm
	stem_mi.material_override = mat_trim
	stem_mi.position = Vector3(0.0, bulb_y + 0.06 + stem_h * 0.5, lamp_z)
	stem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(stem_mi)

	var lamp_hous := MeshInstance3D.new()
	var lh_bm := BoxMesh.new()
	lh_bm.size = Vector3(1.08, 0.09, 0.36)
	lamp_hous.mesh = lh_bm
	lamp_hous.material_override = mat_trim
	lamp_hous.position = Vector3(0.0, bulb_y + 0.06, lamp_z)
	lamp_hous.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(lamp_hous)

	var bulb_mi := MeshInstance3D.new()
	var b_bm := BoxMesh.new()
	b_bm.size = Vector3(0.96, 0.06, 0.24)
	bulb_mi.mesh = b_bm
	bulb_mi.material_override = mat_bulb
	bulb_mi.position = Vector3(0.0, bulb_y, lamp_z)
	bulb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(bulb_mi)

	var cone_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.44
	cm.bottom_radius = 1.40
	cm.height = bulb_y - 0.02
	cm.radial_segments = 14
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	cone_mi.mesh = cm
	cone_mi.material_override = mat_cone
	cone_mi.position = Vector3(0.0, (bulb_y - 0.02) * 0.5, lamp_z)
	cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aroot.add_child(cone_mi)

	# On WebGL2, skip the 3 per-window SpotLight3Ds (9 windows x 3 = 27 dynamic lights!) to lock 60 FPS
	if not OS.has_feature("web"):
		# 1. Overhead corridor key spot (mid-corridor looking down & slightly back into rear door)
		var spot := SpotLight3D.new()
		spot.name = "AlcSpotLight"
		spot.position = Vector3(0.0, bulb_y - 0.06, lamp_z)
		spot.basis = Basis.looking_at(Vector3(0.0, -1.0, -0.32).normalized(), Vector3.UP)
		spot.light_color = light_col
		spot.light_energy = 4.6
		spot.spot_range = 7.6
		spot.spot_angle = 72.0
		spot.spot_attenuation = 0.72
		spot.shadow_enabled = false
		aroot.add_child(spot)

		# 2. Window-side front-fill spot (illuminates approaching zombie's face, eyes, chest & alcove corners)
		var spot_fill := SpotLight3D.new()
		spot_fill.name = "AlcFrontFill"
		spot_fill.position = Vector3(0.0, 1.82, start_out - 0.14)
		spot_fill.basis = Basis.looking_at(Vector3(0.0, -0.18, -1.0).normalized(), Vector3.UP)
		spot_fill.light_color = fill_col
		spot_fill.light_energy = 2.9
		spot_fill.spot_range = 6.2
		spot_fill.spot_angle = 66.0
		spot_fill.spot_attenuation = 0.66
		spot_fill.shadow_enabled = false
		aroot.add_child(spot_fill)

		# 3. Gentle inward corridor spill onto barricade planks, window trim frame & nearby floor
		var spot_spill := SpotLight3D.new()
		spot_spill.name = "AlcWindowSpill"
		spot_spill.position = Vector3(0.0, 2.12, start_out - 0.45)
		spot_spill.basis = Basis.looking_at(Vector3(0.0, -0.38, 1.0).normalized(), Vector3.UP)
		spot_spill.light_color = light_col
		spot_spill.light_energy = 1.85
		spot_spill.spot_range = 4.0
		spot_spill.spot_angle = 72.0
		spot_spill.spot_attenuation = 0.85
		spot_spill.shadow_enabled = false
		aroot.add_child(spot_spill)

## Enforces the standard COD Zombies Map Rule: every map automatically receives
## Buyable Doors, all 4 Perk-a-Colas, Glowing Chalk Wall-Buys, Mystery Box, Pack-a-Punch & Armory
func _setup_zombies_systems(target_map_id: String) -> void:
	assert(GameData.MAPS.has(target_map_id), "Map '%s' not registered in GameData.MAPS!" % target_map_id)
	map_cfg = GameData.MAPS[target_map_id]
	var doors_cfg: Array = map_cfg["doors"]
	var wall_cfg: Array = map_cfg["wall_buys"]
	var perks_cfg: Dictionary = map_cfg["perks"]
	var spawns_cfg: Dictionary = map_cfg["zombie_spawns"]
	var is_open_map := bool(map_cfg.get("open_map", false)) or target_map_id == "metro"
	assert(wall_cfg.size() >= 3, "Regra de Mapa: '%s' precisa de pelo menos 3 armas na parede!" % target_map_id)
	assert(is_open_map or doors_cfg.size() >= 2, "Regra de Mapa: '%s' precisa de pelo menos 2 portas compráveis!" % target_map_id)
	assert(perks_cfg.size() >= 4, "Regra de Mapa: '%s' precisa dos 4 Perks!" % target_map_id)
	assert(spawns_cfg.has("start"), "Regra de Mapa: '%s' precisa de spawns iniciais em 'start'!" % target_map_id)
	if is_open_map or doors_cfg.is_empty():
		for zk in spawns_cfg.keys():
			unlocked_zones[str(zk)] = true
		for wb_c in wall_cfg:
			unlocked_zones[str((wb_c as Dictionary).get("zone", "start"))] = true
		for pk in perks_cfg.keys():
			unlocked_zones[str((perks_cfg[pk] as Dictionary).get("zone", "start"))] = true

	# 1. Buyable Doors (armored quarantine gate fitted cleanly inside carved doorway + hazard lintel stripe)
	for cfg in doors_cfg:
		var dpos: Vector3 = cfg["pos"]
		var dsz: Vector3 = cfg["size"]
		var door_body := _add_solid_box("Door_" + str(cfg["id"]), dpos, dsz, _mat_metal, interactables_root)
		var stripe_sz := Vector3(dsz.x + 0.06, 0.22, dsz.z + 0.06)
		var dstripe := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = stripe_sz
		dstripe.mesh = sbm
		dstripe.material_override = _mat_hazard
		dstripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door_body.add_child(dstripe)
		var lbl := _make_world_label("PORTA: " + str(cfg["name"]) + "\n[E] ABRIR • $ " + str(cfg["cost"]), Vector3(0, 0.42, 0), Color("#f59e0b"))
		door_body.add_child(lbl)
		doors.append({"cfg": cfg, "node": door_body, "opened": false})

	# 2. Perk-a-Cola Machines (Juggernog, Speed Cola, Double Tap II, Stamin-Up)
	for id in perks_cfg.keys():
		var pk: Dictionary = perks_cfg[id]
		var pk_node := Node3D.new()
		pk_node.position = pk["pos"]
		var pk_col: Color = pk["color"]
		var neon_key: String = pk_col.to_html(false)
		var bkey := "body_" + neon_key
		if not _shared_perk_neon.has(bkey):
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color("#1e2630").lerp(pk_col, 0.52)
			var p_alb := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/albedo.webp")
			if p_alb is Texture2D:
				bmat.albedo_texture = p_alb
				bmat.uv1_triplanar = true
				bmat.uv1_world_triplanar = true
				bmat.uv1_scale = Vector3(0.75, 0.75, 0.75)
			var p_nrm := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/normal.webp")
			if p_nrm is Texture2D:
				bmat.normal_enabled = true
				bmat.normal_texture = p_nrm
				bmat.normal_scale = 0.85
			var p_arm := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/arm.webp")
			if p_arm is Texture2D:
				bmat.ao_enabled = true
				bmat.ao_texture = p_arm
				bmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				bmat.roughness_texture = p_arm
				bmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				bmat.metallic_texture = p_arm
				bmat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			bmat.metallic = 0.48
			bmat.roughness = 0.62
			_shared_perk_neon[bkey] = bmat
		var pk_body := _add_solid_box("Perk_" + id, Vector3(0, 1.25, 0), Vector3(1.3, 2.5, 1.1), _shared_perk_neon[bkey], pk_node)
		for ch in pk_body.get_children():
			if ch is MeshInstance3D: ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pk_trim_mat := _make_dusk_machine_mat(Color("#1f2733"), 0.72, 0.44)
		for trim_spec in [[Vector3(0.0, 0.10, 0.0), Vector3(1.42, 0.20, 1.22)], [Vector3(0.0, 2.54, 0.0), Vector3(1.38, 0.14, 1.18)]]:
			var tmi := MeshInstance3D.new()
			var tbm := BoxMesh.new()
			tbm.size = trim_spec[1]
			tmi.mesh = tbm
			tmi.material_override = pk_trim_mat
			tmi.position = trim_spec[0]
			tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pk_node.add_child(tmi)
		if not _shared_perk_neon.has(neon_key):
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = pk["color"]
			nmat.emission_enabled = true
			nmat.emission = pk["color"]
			nmat.emission_energy_multiplier = 1.8
			_shared_perk_neon[neon_key] = nmat
		var sign_mi := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(1.0, 0.55, 1.16)
		sign_mi.mesh = sm
		sign_mi.material_override = _shared_perk_neon[neon_key]
		sign_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sign_mi.position = Vector3(0, 2.0, 0)
		pk_node.add_child(sign_mi)
		pk_node.add_child(_make_world_label(str(pk["name"]) + "\n[E] $ " + str(pk["cost"]), Vector3(0, 3.1, 0), pk["color"]))
		interactables_root.add_child(pk_node)
		perks.append({"id": id, "cfg": pk, "node": pk_node})

	# 3. COD Black Ops Chalk Wall-Buys (transparent radial chalk halo + surface-flush glowing chalk gun silhouette)
	if _shared_chalk_mat == null:
		var chalk_shader := Shader.new()
		chalk_shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float pulse_glow = 0.25;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.45);
	vec3 core_col = vec3(0.45, 0.88, 1.0);
	vec3 rim_col = vec3(0.95, 1.0, 1.0);
	ALBEDO = mix(core_col, rim_col, fres) * (1.0 + pulse_glow * 0.55);
	ALPHA = clamp(0.42 + fres * 0.58 + pulse_glow * 0.14, 0.0, 1.0);
}
"""
		_shared_chalk_mat = ShaderMaterial.new()
		_shared_chalk_mat.shader = chalk_shader
	if _shared_chalk_halo_mat == null:
		var him := Image.create(64, 32, false, Image.FORMAT_RGBA8)
		for hy in 32:
			var ny := (float(hy) / 31.0 - 0.5) * 2.0
			for hx in 64:
				var nx := (float(hx) / 63.0 - 0.5) * 2.0
				var r := sqrt(nx * nx * 0.9 + ny * ny * 1.1)
				var a := clampf(pow(maxf(0.0, 1.0 - r), 2.1) * 0.34, 0.0, 0.34)
				him.set_pixel(hx, hy, Color(0.55, 0.90, 1.0, a))
		var hmat := StandardMaterial3D.new()
		hmat.albedo_texture = ImageTexture.create_from_image(him)
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_chalk_halo_mat = hmat

	for wb in wall_cfg:
		var wep_id := str(wb["weapon"])
		var w: Dictionary = GameData.WEAPONS[wep_id]
		var wb_node := Node3D.new()
		wb_node.position = wb["pos"]
		wb_node.rotation.y = float(wb["rot_y"])

		var chalk_halo := MeshInstance3D.new()
		var ch_qm := QuadMesh.new()
		ch_qm.size = Vector2(1.75, 0.78)
		chalk_halo.mesh = ch_qm
		chalk_halo.material_override = _shared_chalk_halo_mat
		chalk_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chalk_halo.position = Vector3(0.0, 0.0, 0.004)
		wb_node.add_child(chalk_halo)

		var res = ResourceLoader.load(str(w["model"])) if ResourceLoader.exists(str(w["model"])) else null
		if res != null:
			var pivot_gun := Node3D.new()
			pivot_gun.position = Vector3(0, 0.0, 0.018)
			pivot_gun.scale = Vector3(1.0, 1.0, 0.22)
			wb_node.add_child(pivot_gun)
			var norm_holder := Node3D.new()
			pivot_gun.add_child(norm_holder)
			if res is PackedScene:
				norm_holder.add_child(res.instantiate())
			elif res is Mesh:
				var gmi := MeshInstance3D.new()
				gmi.mesh = res
				norm_holder.add_child(gmi)
			var mis: Array = []
			_collect_meshes_recursive(norm_holder, mis)
			var vmin := Vector3(INF, INF, INF)
			var vmax := Vector3(-INF, -INF, -INF)
			for m_raw in mis:
				var m := m_raw as MeshInstance3D
				if m == null: continue
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if Preview3DService.FPS_SCRIPT.is_decor_mesh_name(m.name):
					m.visible = false
					continue
				if m.mesh == null: continue
				var rel_xf := Preview3DService._rel_transform_to(m, norm_holder)
				var bb: AABB = m.mesh.get_aabb()
				for ci in 8:
					var pt: Vector3 = rel_xf * bb.get_endpoint(ci)
					vmin = vmin.min(pt)
					vmax = vmax.max(pt)
			var sz := vmax - vmin
			var maj := maxf(sz.x, maxf(sz.z, 0.05))
			var center := (vmin + vmax) * 0.5
			var off := Node3D.new()
			norm_holder.add_child(off)
			for ch in norm_holder.get_children():
				if ch != off:
					ch.reparent(off, false)
			off.position = -center
			norm_holder.rotation.y = GameData.skin_rot_y(wep_id, "standard") + PI * 0.5
			norm_holder.scale = Vector3.ONE * (1.22 / maj)
			for m_raw in mis:
				var mr := m_raw as MeshInstance3D
				if mr and mr.visible:
					mr.material_override = _shared_chalk_mat

		var wlbl := _make_world_label(str(w["name"]) + "\n[E] $ " + str(wb["cost"]), Vector3(0.0, 0.54, 0.03), Color("#d8f3ff"), BaseMaterial3D.BILLBOARD_DISABLED)
		wlbl.font_size = 30
		wb_node.add_child(wlbl)
		interactables_root.add_child(wb_node)
		wall_buys.append({"cfg": wb, "node": wb_node})

	# 4. Mystery Box (3D Animated Lid + Roulette Spin), Pack-a-Punch & Armory Bench
	mystery_box_node = Node3D.new()
	mystery_box_node.position = map_cfg["mystery_box_pos"]
	_build_mystery_box_visuals(mystery_box_node)
	interactables_root.add_child(mystery_box_node)
	_precache_mystery_box_weapons()
	_build_barricade_windows()
	_init_zombie_pool()
	if OS.has_feature("web"):
		call_deferred("_setup_navigation")
	else:
		_setup_navigation()

	pap_node = Node3D.new()
	pap_node.position = map_cfg["pap_pos"]
	_build_pack_a_punch_visuals(pap_node)
	interactables_root.add_child(pap_node)

	# Ensure every map gets Duskline's Shootable Explosive Red Barrels + Tactical Sentry Turret Pad
	if _explosive_barrels.is_empty():
		var sp_c: Vector3 = map_cfg.get("spawn_pos", Vector3.ZERO)
		var fallback_b: Array[Vector3] = [
			sp_c + Vector3(5.5, 0.0, -5.5),
			sp_c + Vector3(-5.5, 0.0, -5.5),
			sp_c + Vector3(6.0, 0.0, 4.5),
			sp_c + Vector3(-6.0, 0.0, 4.5),
		]
		var safe_b: Array[Vector3] = []
		for bp in fallback_b:
			if _is_point_in_floor_xz(bp, 1.8):
				safe_b.append(bp)
		if not safe_b.is_empty():
			_spawn_explosive_barrels(safe_b)
	if _sentry_turret.is_empty():
		var sp_t: Vector3 = map_cfg.get("spawn_pos", Vector3.ZERO) + Vector3(3.8, 0.0, -2.6)
		if _is_point_in_floor_xz(sp_t, 1.5):
			_setup_sentry_turret_pad(sp_t, 0.0)

	_validate_map_geometry()
	_verify_map_machines_present()

func _verify_map_machines_present() -> void:
	if not is_instance_valid(mystery_box_node):
		push_error("[MAP_MACHINES %s] FALHA: Caixa Misteriosa ausente no mapa!" % map_id)
	if not is_instance_valid(pap_node):
		push_error("[MAP_MACHINES %s] FALHA: Máquina Pack-a-Punch ausente no mapa!" % map_id)
	if is_instance_valid(mystery_box_node) and is_instance_valid(pap_node):
		print("[MAP_MACHINES %s] OK | CaixaMisteriosa=%s | PackAPunch=%s" % [map_id, str(mystery_box_node.global_position), str(pap_node.global_position)])

func _build_pack_a_punch_visuals(pap_root: Node3D) -> void:
	var body_mat := _make_dusk_machine_mat(Color("#252d3a"), 0.72, 0.48)
	var trim_mat := _make_dusk_machine_mat(Color("#3a4658"), 0.82, 0.36)
	var slot_mat := StandardMaterial3D.new()
	slot_mat.albedo_color = Color("#0b0f19")
	slot_mat.roughness = 0.75
	var neon_purple := StandardMaterial3D.new()
	neon_purple.albedo_color = Color("#e879f9")
	neon_purple.emission_enabled = true
	neon_purple.emission = Color("#a855f7")
	neon_purple.emission_energy_multiplier = 2.6
	var neon_cyan := StandardMaterial3D.new()
	neon_cyan.albedo_color = Color("#67e8f9")
	neon_cyan.emission_enabled = true
	neon_cyan.emission = Color("#22d3ee")
	neon_cyan.emission_energy_multiplier = 2.4
	var neon_amber := StandardMaterial3D.new()
	neon_amber.albedo_color = Color("#fde68a")
	neon_amber.emission_enabled = true
	neon_amber.emission = Color("#f59e0b")
	neon_amber.emission_energy_multiplier = 2.2

	# Grounded heavy plinth & main industrial cabinet (pap_pos.y = 1.1 -> bottom sits strictly at y = 0.0)
	_add_solid_box("PackAPunchMesh", Vector3(0.0, -0.05, 0.0), Vector3(1.85, 2.10, 1.38), body_mat, pap_root)
	_add_solid_box("PaPBasePlinth", Vector3(0.0, -1.00, 0.0), Vector3(2.04, 0.20, 1.56), trim_mat, pap_root)
	_add_solid_box("PaPMarqueeTop", Vector3(0.0, 1.16, 0.0), Vector3(1.98, 0.34, 1.44), trim_mat, pap_root)

	# Glowing plasma intake slot + rollers on both front & back faces so it reads clearly from any angle
	for sz_sign in [1.0, -1.0]:
		var slot := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(1.12, 0.36, 0.08)
		slot.mesh = sbm
		slot.material_override = slot_mat
		slot.position = Vector3(0.0, 0.14, 0.68 * sz_sign)
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pap_root.add_child(slot)

		var roller := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(1.02, 0.10, 0.06)
		roller.mesh = rbm
		roller.material_override = neon_cyan
		roller.position = Vector3(0.0, 0.14, 0.72 * sz_sign)
		roller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pap_root.add_child(roller)

		var header_bar := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(1.72, 0.12, 0.06)
		header_bar.mesh = hbm
		header_bar.material_override = neon_amber
		header_bar.position = Vector3(0.0, 1.16, 0.73 * sz_sign)
		header_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pap_root.add_child(header_bar)

	# Vertical pulsing neon plasma tubes on all 4 corners
	for sx in [-0.94, 0.94]:
		for sz in [-0.66, 0.66]:
			var tube := MeshInstance3D.new()
			var tcm := CylinderMesh.new()
			tcm.top_radius = 0.045
			tcm.bottom_radius = 0.045
			tcm.height = 1.95
			tcm.radial_segments = 8
			tube.mesh = tcm
			tube.material_override = neon_purple
			tube.position = Vector3(sx, 0.02, sz)
			tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pap_root.add_child(tube)

	var lbl := _make_world_label("PACK-A-PUNCH\n[E] APRIMORAR ARMA • $ 5000", Vector3(0, 1.95, 0), Color("#e879f9"))
	lbl.font_size = 38
	pap_root.add_child(lbl)

func _make_world_label(txt: String, offset: Vector3, col: Color, bb_mode: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_ENABLED) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = offset
	lbl.billboard = bb_mode
	lbl.font_size = 34
	lbl.outline_size = 8
	lbl.modulate = col
	return lbl

func _collect_meshes_recursive(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes_recursive(c, out)

func _build_mystery_box_visuals(box_root: Node3D) -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("#4a2e19")
	wood_mat.roughness = 0.86
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#eab308")
	gold_mat.metallic = 0.72
	gold_mat.roughness = 0.30

	_add_solid_box("MysteryBoxBase", Vector3(0.0, -0.1, 0.0), Vector3(2.2, 0.8, 1.2), wood_mat, box_root)
	var front_lock := MeshInstance3D.new()
	var lock_bm := BoxMesh.new()
	lock_bm.size = Vector3(0.28, 0.24, 0.08)
	front_lock.mesh = lock_bm
	front_lock.material_override = gold_mat
	front_lock.position = Vector3(0.0, 0.16, 0.62)
	box_root.add_child(front_lock)

	_box_lid_pivot = Node3D.new()
	_box_lid_pivot.position = Vector3(0.0, 0.30, -0.58)
	box_root.add_child(_box_lid_pivot)

	var lid_mesh := MeshInstance3D.new()
	var lid_bm := BoxMesh.new()
	lid_bm.size = Vector3(2.24, 0.24, 1.22)
	lid_mesh.mesh = lid_bm
	lid_mesh.material_override = wood_mat
	lid_mesh.position = Vector3(0.0, 0.12, 0.58)
	_box_lid_pivot.add_child(lid_mesh)

	var lid_trim := MeshInstance3D.new()
	var trim_bm := BoxMesh.new()
	trim_bm.size = Vector3(2.28, 0.06, 1.26)
	lid_trim.mesh = trim_bm
	lid_trim.material_override = gold_mat
	lid_trim.position = Vector3(0.0, 0.03, 0.58)
	_box_lid_pivot.add_child(lid_trim)

	_box_glow_mat = StandardMaterial3D.new()
	_box_glow_mat.albedo_color = Color(1.0, 0.78, 0.22, 0.75)
	_box_glow_mat.albedo_texture = _make_box_aura_tex()
	_box_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_box_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_box_glow_beam = MeshInstance3D.new()
	var beam_qm := QuadMesh.new()
	beam_qm.size = Vector2(2.3, 1.9)
	_box_glow_beam.mesh = beam_qm
	_box_glow_beam.material_override = _box_glow_mat
	_box_glow_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box_glow_beam.position = Vector3(0.0, 1.15, -0.22)
	_box_glow_beam.visible = false
	box_root.add_child(_box_glow_beam)

	_box_weapon_pivot = Node3D.new()
	_box_weapon_pivot.position = Vector3(0.0, 0.55, 0.0)
	_box_weapon_pivot.visible = false
	box_root.add_child(_box_weapon_pivot)

	_box_sky_mat = StandardMaterial3D.new()
	_box_sky_mat.albedo_color = Color(0.28, 0.86, 1.0, 0.18)
	_box_sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box_sky_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box_sky_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_box_sky_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box_sky_beam = MeshInstance3D.new()
	var sky_cm := CylinderMesh.new()
	sky_cm.top_radius = 0.14
	sky_cm.bottom_radius = 0.36
	sky_cm.height = 4.6
	sky_cm.cap_top = false
	sky_cm.cap_bottom = false
	sky_cm.radial_segments = 10
	sky_cm.rings = 1
	_box_sky_beam.mesh = sky_cm
	_box_sky_beam.material_override = _box_sky_mat
	_box_sky_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box_sky_beam.position = Vector3(0.0, 2.75, -0.10)
	_box_sky_beam.visible = true
	box_root.add_child(_box_sky_beam)

	_box_label = _make_world_label("CAIXA MISTERIOSA\n[E] $ 950", Vector3(0.0, 2.25, 0.45), Color("#facc15"))
	box_root.add_child(_box_label)

func _make_box_aura_tex() -> ImageTexture:
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var v := float(y) / 31.0 # 0=top, 1=bottom
		var vert_fade := sin(PI * clampf(v, 0.0, 1.0)) * clampf(v * 1.35, 0.0, 1.0)
		for x in 32:
			var dx := (float(x) / 31.0 - 0.5) * 2.0
			var horiz_fade := maxf(0.0, 1.0 - dx * dx)
			var a := pow(horiz_fade, 1.8) * vert_fade * 0.58
			im.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(im)

func _get_mystery_box_pool(p: CharacterBody3D = null) -> Array[String]:
	# Exclusive Mystery Box pool: ONLY acquisition_source == "MYSTERY_BOX", never starter/wallbuy, never already in player loadout
	var all_exclusive: Array[String] = []
	var unowned: Array[String] = []
	for wid in GameData.WEAPONS.keys():
		var swid := str(wid)
		var w: Dictionary = GameData.WEAPONS[swid]
		if str(w.get("acquisition_source", "MYSTERY_BOX")) != "MYSTERY_BOX":
			continue
		all_exclusive.append(swid)
		if p == null or not p.loadout.has(swid):
			unowned.append(swid)
	return unowned if not unowned.is_empty() else all_exclusive

func _precache_mystery_box_weapons() -> void:
	if _box_weapon_pivot == null or OS.has_feature("web"):
		return
	for wid in GameData.WEAPONS.keys():
		if wid == "pistol" or _box_model_cache.has(wid):
			continue
		var holder := Node3D.new()
		holder.visible = false
		Preview3DService.populate_weapon_node(holder, str(wid), GameData.get_weapon_skin_id(str(wid)), 1.05)
		_box_weapon_pivot.add_child(holder)
		_box_model_cache[str(wid)] = holder

func _set_box_weapon_visual(wid: String) -> void:
	if _box_weapon_pivot == null:
		return
	for k in _box_model_cache.keys():
		var n: Node3D = _box_model_cache[k]
		if is_instance_valid(n):
			n.visible = false
	if wid == "" or not GameData.WEAPONS.has(wid):
		_box_weapon_pivot.visible = false
		return
	if not _box_model_cache.has(wid):
		var holder := Node3D.new()
		holder.visible = false
		Preview3DService.populate_weapon_node(holder, wid, GameData.get_weapon_skin_id(wid), 1.05)
		_box_weapon_pivot.add_child(holder)
		_box_model_cache[wid] = holder
	var target: Node3D = _box_model_cache[wid]
	if is_instance_valid(target):
		target.visible = true
	_box_weapon_pivot.visible = true

func _close_mystery_box() -> void:
	_box_state = "idle"
	_box_won_wid = ""
	_box_shown_wid = ""
	_box_claim_timer = 0.0
	_box_last_sec = -1
	_set_box_weapon_visual("")
	if _box_glow_beam:
		_box_glow_beam.visible = false
	if _box_label:
		_box_label.text = "CAIXA MISTERIOSA\n[E] $ 950"
		_box_label.modulate = Color("#facc15")

func _update_mystery_box(dt: float) -> void:
	if _box_lid_pivot:
		var target_lid_x := deg_to_rad(-82.0) if _box_state != "idle" else 0.0
		_box_lid_pivot.rotation.x = lerpf(_box_lid_pivot.rotation.x, target_lid_x, clampf(dt * 8.5, 0.0, 1.0))
	if is_instance_valid(_box_sky_mat) and is_instance_valid(_box_sky_beam):
		_box_sky_beam.visible = true
		_box_sky_mat.albedo_color = Color(1.0, 0.85, 0.25, 0.28) if _box_state != "idle" else Color(0.28, 0.86, 1.0, 0.16)
	if _box_state == "idle" or _box_weapon_pivot == null:
		return

	if _box_state == "spinning":
		const BOX_SPIN_DUR := 2.65
		_box_spin_time += dt
		var t := clampf(_box_spin_time / BOX_SPIN_DUR, 0.0, 1.0)
		_box_next_tick -= dt
		if _box_next_tick <= 0.0:
			_box_next_tick = lerpf(0.12, 0.34, t * t)
			var pool := _get_mystery_box_pool(player)
			if not pool.is_empty():
				var next_wid := pool[randi() % pool.size()]
				if pool.size() > 1 and next_wid == _box_shown_wid:
					next_wid = pool[(pool.find(next_wid) + 1) % pool.size()]
				_box_shown_wid = next_wid
				_set_box_weapon_visual(next_wid)
				if _box_label:
					_box_label.text = "SORTEANDO...\n" + str(GameData.WEAPONS[next_wid]["name"])
					_box_label.modulate = Color("#fde047")
				AudioSynth.play_tone(lerpf(500.0, 920.0, t), 0.045, "triangle", 0.14)
		_box_weapon_pivot.position.y = lerpf(0.45, 1.25, ease(t, 0.45)) + sin(_box_spin_time * 10.0) * 0.025
		_box_weapon_pivot.rotate_y(dt * lerpf(4.2, 1.4, t))
		if _box_spin_time >= BOX_SPIN_DUR:
			var final_pool := _get_mystery_box_pool(player)
			_box_won_wid = _box_shown_wid if (_box_shown_wid != "" and final_pool.has(_box_shown_wid)) else (final_pool[randi() % final_pool.size()] if not final_pool.is_empty() else "deagle")
			_set_box_weapon_visual(_box_won_wid)
			_box_weapon_pivot.position.y = 1.25
			_box_state = "ready"
			_box_claim_timer = 9.0
			_box_last_sec = 9
			var w: Dictionary = GameData.WEAPONS[_box_won_wid]
			var rcol: Color = GameData.RARITY_COLORS.get(str(w.get("rarity", "Rara")), Color("#38bdf8"))
			if _box_glow_mat:
				_box_glow_mat.albedo_color = Color(rcol.r, rcol.g, rcol.b, 0.80)
			if _box_label:
				_box_label.text = "%s\n[E] PEGAR (%ds)" % [str(w["name"]), 9]
				_box_label.modulate = rcol
			AudioSynth.play_powerup()
			if player:
				player.emit_signal("game_message", "CAIXA SORTEOU: %s — APERTE [E] PARA PEGAR!" % str(w["name"]), rcol)
		return

	if _box_state == "ready":
		_box_weapon_pivot.position.y = 1.25 + sin(Time.get_ticks_msec() * 0.004) * 0.055
		_box_weapon_pivot.rotate_y(dt * 1.15)
		_box_claim_timer -= dt
		var sec := maxi(0, int(ceil(_box_claim_timer)))
		if sec != _box_last_sec:
			_box_last_sec = sec
			if _box_label and GameData.WEAPONS.has(_box_won_wid):
				_box_label.text = "%s\n[E] PEGAR (%ds)" % [str(GameData.WEAPONS[_box_won_wid]["name"]), sec]
		if _box_claim_timer <= 0.0:
			if player:
				player.emit_signal("game_message", "TEMPO ESGOTADO! A CAIXA MISTERIOSA FECHOU.", Color("#94a3b8"))
			_close_mystery_box()

func _interact_mystery_box(p: CharacterBody3D) -> void:
	if _box_state == "spinning":
		p.emit_signal("game_message", "AGUARDE A ROLETA TERMINAR...", Color("#facc15"))
		return
	if _box_state == "ready":
		var wid := _box_won_wid
		if wid != "" and GameData.WEAPONS.has(wid):
			var wname := str(GameData.WEAPONS[wid]["name"])
			var replaced: bool = (p.loadout as Array).size() >= 2 and not (p.loadout as Array).has(wid)
			var old_name := str(GameData.WEAPONS[p.current_weapon]["name"])
			p.give_or_equip_weapon(wid)
			AudioSynth.play_purchase(true)
			if replaced:
				p.emit_signal("game_message", "CAIXA: %s EQUIPADA (TROCOU %s)!" % [wname, old_name], Color("#facc15"))
			else:
				p.emit_signal("game_message", "CAIXA: %s EQUIPADA!" % wname, Color("#facc15"))
			p.emit_signal("stats_changed")
		_close_mystery_box()
		return
	if GameData.match_points < GameData.BOX_COST:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ 950)", Color("#f87171"))
		return
	var pool := _get_mystery_box_pool(p)
	if pool.is_empty():
		return
	GameData.match_points -= GameData.BOX_COST
	_box_state = "spinning"
	_box_spin_time = 0.0
	_box_next_tick = 0.0
	_box_shown_wid = ""
	_box_won_wid = ""
	if _box_glow_mat:
		_box_glow_mat.albedo_color = Color(1.0, 0.78, 0.22, 0.75)
	if _box_glow_beam:
		_box_glow_beam.visible = true
	AudioSynth.play_box_jingle()
	p.emit_signal("game_message", "CAIXA MISTERIOSA GIRANDO...", Color("#facc15"))
	p.emit_signal("stats_changed")

func _get_active_player_count() -> int:
	if NetService.is_multiplayer_match():
		return clampi(1 + _remote_players.size(), 1, 4)
	return 1

var _zombie_pool_building: bool = false

func _init_zombie_pool() -> void:
	if _zombie_pool_building:
		return
	_zombie_pool.clear()
	if DisplayServer.get_name() == "headless":
		for i in MAX_ACTIVE_ZOMBIES:
			var z := ZOMBIE_SCENE.instantiate() as CharacterBody3D
			z.name = "ZombiePool_%02d" % i
			zombies_root.add_child(z)
			z.zombie_died.connect(_on_zombie_died)
			z.deactivate_to_pool()
			_zombie_pool.append(z)
		return
	_zombie_pool_building = true
	call_deferred("_init_zombie_pool_staggered")

func _init_zombie_pool_staggered() -> void:
	# On WebGL2, pre-warm only 6 zombies (1 per frame) and grow on demand so map entry NEVER freezes the browser
	var is_web := OS.has_feature("web")
	var target_count := 6 if is_web else MAX_ACTIVE_ZOMBIES
	var batch := 1 if is_web else 4
	var i := 0
	while i < target_count and is_inside_tree() and is_instance_valid(zombies_root):
		var end_i := mini(i + batch, target_count)
		while i < end_i:
			var z := ZOMBIE_SCENE.instantiate() as CharacterBody3D
			z.name = "ZombiePool_%02d" % i
			zombies_root.add_child(z)
			z.zombie_died.connect(_on_zombie_died)
			z.deactivate_to_pool()
			_zombie_pool.append(z)
			i += 1
		if i < target_count and is_inside_tree():
			await get_tree().process_frame
	_zombie_pool_building = false

func _start_round(num: int) -> void:
	GameData.match_round = num
	if num > int(GameData.save_data["best_round"]):
		GameData.save_data["best_round"] = num
		GameData.write_save()
	else:
		GameData.flush_save()
	round_kills = 0
	_last_zombie_enraged = false
	var active_players := _get_active_player_count()
	var count := GameData.get_zombies_for_round(num, active_players)
	round_total = count
	spawn_queue.clear()
	for i in count:
		spawn_queue.append("normal")
	spawn_timer = 0.25
	AudioSynth.play_round_bell()
	ZombieSDK.record_round(num)
	emit_signal("round_changed", num, count, count)

const FPSVisibilityOptimizerScript := preload("res://scripts/maps/fps_visibility_optimizer.gd")
var _zone_cull_timer: float = 0.0
var _cullable_lights: Array[OmniLight3D] = []
var _vis_optimizer := FPSVisibilityOptimizerScript.new()

func _build_map_occluders() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.use_occlusion_culling = true
	if _registered_walls.is_empty():
		return
	var occ_root := Node3D.new()
	occ_root.name = "MapOccluders"
	map_geometry.add_child(occ_root)
	for w_raw in _registered_walls:
		if typeof(w_raw) != TYPE_DICTIONARY:
			continue
		var w: Dictionary = w_raw
		var ops: Array = w.get("openings", [])
		if not ops.is_empty():
			continue # skip walls with windows/doors so visibility stays clean
		var along_x := bool(w.get("along_x", true))
		var fixed := float(w.get("fixed", 0.0))
		var thick := maxf(0.25, float(w.get("thickness", 0.4)))
		var s0 := float(w.get("span_start", -10.0))
		var s1 := float(w.get("span_end", 10.0))
		var span := absf(s1 - s0)
		if span < 3.0:
			continue
		var mid := (s0 + s1) * 0.5
		var occ := OccluderInstance3D.new()
		var box := BoxOccluder3D.new()
		box.size = Vector3(span, 3.8, thick) if along_x else Vector3(thick, 3.8, span)
		occ.occluder = box
		occ.position = Vector3(mid, 1.9, fixed) if along_x else Vector3(fixed, 1.9, mid)
		occ_root.add_child(occ)

func _prewarm_combat_shaders() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var warm := Node3D.new()
	warm.name = "ShaderWarmupRig"
	warm.position = Vector3(0.0, -45.0, 0.0)
	add_child(warm)
	for m in [_shared_cobble_mat, _shared_brick_mat, _shared_hazard_mat]:
		if m != null:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.2, 0.2, 0.2)
			mi.mesh = bm
			mi.material_override = m
			warm.add_child(mi)
	get_tree().create_timer(0.35).timeout.connect(func():
		if is_instance_valid(warm):
			warm.queue_free()
	)

func _tick_room_zone_culling(dt: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.camera):
		return
	var extra_fx: Array[Node3D] = []
	if is_instance_valid(_dust_mm):
		extra_fx.append(_dust_mm)
	_vis_optimizer.tick(dt, player.camera, map_geometry, zombies_root, extra_fx)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var dt := minf(delta, 0.05)
	_tick_room_zone_culling(dt)

	for key in ["insta_kill", "double_points"]:
		if active_powerups[key] > 0.0:
			active_powerups[key] = maxf(0.0, active_powerups[key] - dt)
	var pu_key := "%d_%d" % [int(ceil(float(active_powerups["insta_kill"]))), int(ceil(float(active_powerups["double_points"])))]
	if pu_key != _last_pu_key:
		_last_pu_key = pu_key
		emit_signal("powerup_changed", active_powerups)
	_update_mystery_box(dt)
	_update_aaa_horror_details(dt)
	_update_explosive_barrels(dt)
	_update_sentry_turret(dt)

	for i in range(world_powerups.size() - 1, -1, -1):
		var pw: Dictionary = world_powerups[i]
		pw["life"] -= dt
		var n: Node3D = pw["node"]
		if is_instance_valid(n):
			n.rotate_y(dt * 2.4)
			if n.global_position.distance_to(player.global_position) < 2.2:
				_activate_powerup(str(pw["id"]))
				n.queue_free()
				world_powerups.remove_at(i)
				continue
		if pw["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			world_powerups.remove_at(i)

	for i in range(_explosions.size() - 1, -1, -1):
		var ex: Dictionary = _explosions[i]
		ex["life"] -= dt
		var n: Node3D = ex["node"]
		if is_instance_valid(n):
			n.scale += Vector3.ONE * dt * 22.0
		if ex["life"] <= 0.0:
			if is_instance_valid(n):
				n.visible = false
			_explosions.remove_at(i)

	_sync_multiplayer(dt)
	if not NetService.is_multiplayer_match() or NetService.is_host():
		var alive_count := _living_zombies_count()
		if not spawn_queue.is_empty():
			spawn_timer -= dt
			var max_active := 14 if OS.has_feature("web") else MAX_ACTIVE_ZOMBIES
			if spawn_timer <= 0.0 and alive_count < max_active:
				_spawn_zombie(spawn_queue.pop_front())
				var sr_mult := maxf(0.4, float(ZombieSDK.get_active_mutator().get("spawn_rate_mult", 1.0)))
				# Natural BO2 spawn cadence: 1.80s on R1 scaling smoothly down to 0.25s on R20+
				var r_t := clampf(float(GameData.match_round - 1) / 19.0, 0.0, 1.0)
				spawn_timer = maxf(0.25, lerpf(1.80, 0.25, r_t) / sr_mult)
		elif alive_count == 0:
			if next_round_timer <= 0.0:
				next_round_timer = 5.5
				AudioSynth.play_round_bell(false)
				emit_signal("wave_intermission", GameData.match_round, next_round_timer)
			else:
				next_round_timer -= dt
				emit_signal("wave_intermission", GameData.match_round, maxf(0.0, next_round_timer))
				if next_round_timer <= 0.0:
					ProgressionService.record_round_cleared()
					if player._is_dead:
						player._is_dead = false
						player.downed = false
						player.hp = player.max_hp * 0.50
						player.spectating_name = ""
						if is_instance_valid(player.camera):
							player.camera.position = Vector3.ZERO
						if is_instance_valid(player.weapon_pivot):
							player.weapon_pivot.visible = true
					else:
						player.hp = minf(player.max_hp, player.hp + 20.0)
					player.emit_signal("stats_changed")
					_start_round(GameData.match_round + 1)
					if GameData.match_round % 2 == 1:
						_respawn_explosive_barrels()

func _living_zombies_count() -> int:
	var n := 0
	for z in zombies_root.get_children():
		if is_instance_valid(z) and not (z.has_method("is_dead") and z.is_dead()):
			n += 1
	return n

func _acquire_pooled_zombie() -> CharacterBody3D:
	# 1. Prefer an idle pooled zombie (already finished death animation & sank underground)
	var valid_count := 0
	for z in _zombie_pool:
		if is_instance_valid(z):
			valid_count += 1
			if z.has_method("is_pooled") and z.is_pooled():
				return z
	if valid_count == 0:
		_init_zombie_pool()
		return _zombie_pool[0] if not _zombie_pool.is_empty() else null
	# 2. Grow pool on demand (up to 20 on Web / 28 on Desktop) so dying corpses ALWAYS finish falling on the floor
	var max_pool := 20 if OS.has_feature("web") else 28
	if valid_count < max_pool and is_instance_valid(zombies_root):
		var nz := ZOMBIE_SCENE.instantiate() as CharacterBody3D
		nz.name = "ZombiePool_%02d" % valid_count
		zombies_root.add_child(nz)
		nz.zombie_died.connect(_on_zombie_died)
		nz.deactivate_to_pool()
		_zombie_pool.append(nz)
		return nz
	# 3. Last resort only: recycle a corpse that has already been lying dead (< 1.0s left)
	var oldest: CharacterBody3D = null
	var lowest_t := 1.0
	for z in _zombie_pool:
		if is_instance_valid(z) and z.has_method("is_dead") and z.is_dead() and float(z.get("_death_timer")) < lowest_t:
			lowest_t = float(z.get("_death_timer"))
			oldest = z
	if oldest != null:
		oldest.deactivate_to_pool()
		return oldest
	return null

func _spawn_zombie(_z_type: String = "normal") -> void:
	if _zombie_pool.is_empty():
		_init_zombie_pool()
	var z := _acquire_pooled_zombie()
	if z == null:
		return
	z.set_meta("net_id", _next_net_zid)
	_next_net_zid += 1
	zombies_root.move_child(z, zombies_root.get_child_count() - 1)
	var pool_wins: Array[Dictionary] = []
	var near_wins: Array[Dictionary] = []
	for w in windows:
		var wz := str(w["zone"])
		if wz == "start" or bool(unlocked_zones.get(wz, false)):
			pool_wins.append(w)
			if is_instance_valid(player) and (w["pos"] as Vector3).distance_to(player.global_position) <= 44.0:
				near_wins.append(w)
	var chosen_wins := near_wins if not near_wins.is_empty() else pool_wins
	if not chosen_wins.is_empty():
		var win: Dictionary = chosen_wins[randi() % chosen_wins.size()]
		z.global_position = win.get("approach_pos", win["out_pos"])
		z.setup("normal", GameData.match_round, player)
		z.set_window_entry(win, self)
		z.reset_physics_interpolation()
	else:
		z.global_position = Vector3(0.0, 0.2, 24.0)
		z.setup("normal", GameData.match_round, player)
		z.reset_physics_interpolation()

func _build_barricade_windows() -> void:
	windows.clear()
	var win_list: Array = map_cfg.get("windows", [])
	var entries: Array = []
	if not win_list.is_empty():
		entries = win_list
	else:
		var spawns_cfg: Dictionary = map_cfg.get("zombie_spawns", {})
		var look_center: Vector3 = map_cfg.get("spawn_pos", Vector3.ZERO)
		for zname in spawns_cfg.keys():
			for pt_raw in spawns_cfg[zname]:
				var pt: Vector3 = pt_raw
				var to_in := Vector3(look_center.x - pt.x, 0.0, look_center.z - pt.z)
				if to_in.length_squared() < 0.01:
					to_in = Vector3.BACK
				entries.append({
					"zone": str(zname),
					"pos": Vector3(pt.x, 0.0, pt.z),
					"rot_y": atan2(to_in.x, to_in.z),
					"depth": 0.24,
					"alcove": false,
				})
	var alc_mats: Dictionary = {}
	for wi in range(entries.size()):
		var wc: Dictionary = entries[wi]
		var zname := str(wc.get("zone", "start"))
		var pt: Vector3 = wc["pos"]
		var yaw := float(wc.get("rot_y", 0.0))
		var wall_d := maxf(0.30, float(wc.get("depth", 0.50)))
		var frame_d := clampf(wall_d + 0.04, 0.30, 1.50)
		var to_in := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
		var wroot := Node3D.new()
		wroot.name = "BarricadeWin_%d" % wi
		wroot.position = Vector3(pt.x, pt.y, pt.z)
		wroot.rotation.y = yaw
		var has_alc := bool(wc.get("alcove", true))
		# Window frame flush to wall opening (sill y=0.90 .. lintel y=2.60)
		# On pre-baked GLB maps without wall cutouts (has_alc=false), mount frame + dark breach + boards cleanly on the inner wall face
		var f_z := 0.0 if has_alc else (wall_d * 0.5 + 0.08)
		var f_thick := frame_d if has_alc else 0.18
		_add_solid_box("WinSill", Vector3(0.0, 0.87, f_z), Vector3(2.24, 0.10, f_thick), _mat_plaster, wroot)
		_add_solid_box("WinPostL", Vector3(-1.02, 1.75, f_z), Vector3(0.16, 1.70, f_thick), _mat_plaster, wroot)
		_add_solid_box("WinPostR", Vector3(1.02, 1.75, f_z), Vector3(0.16, 1.70, f_thick), _mat_plaster, wroot)
		_add_solid_box("WinTop", Vector3(0.0, 2.55, f_z), Vector3(2.24, 0.12, f_thick), _mat_plaster, wroot)
		if not has_alc:
			# Lit 3D recessed industrial bay (matching Hospital/Escola/Metro alcove depth & glow without cutting GLB walls)
			var back_z := wall_d * 0.5 + 0.022
			var bay_mat := _make_tac_mat("res://assets/textures/tactical/concrete.png", Color("#2a2f38"), Vector3(0.45, 0.45, 0.45), 0.88, 0.08)
			_add_solid_box("WinBayBack", Vector3(0.0, 1.72, back_z), Vector3(1.94, 1.62, 0.03), bay_mat, wroot)
			var slat_mat := _make_tac_mat("res://assets/textures/tactical/metal.png", Color("#3a424d"), Vector3(0.4, 0.4, 0.4), 0.58, 0.25)
			for si in 4:
				_add_solid_box("WinSlat_%d" % si, Vector3(0.0, 1.12 + float(si) * 0.36, back_z + 0.025), Vector3(1.88, 0.14, 0.025), slat_mat, wroot)
			var strip := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(1.42, 0.055, 0.055)
			strip.mesh = sbm
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color("#ffcf87")
			smat.emission_enabled = true
			smat.emission = Color("#ff9d3b")
			smat.emission_energy_multiplier = 1.65
			strip.material_override = smat
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strip.position = Vector3(0.0, 2.43, back_z + 0.045)
			wroot.add_child(strip)
		var bmeshes: Array[MeshInstance3D] = []
		var y_offsets := [1.14, 1.46, 1.78, 2.12]
		var tilts := [0.05, -0.04, 0.04, -0.06]
		var bz := clampf(frame_d * 0.5 - 0.16, 0.0, 0.56) if has_alc else (wall_d * 0.5 + 0.10)
		for bi in 4:
			var bmi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.94, 0.16, 0.06)
			bmi.mesh = bm
			bmi.material_override = _mat_wood
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bmi.position = Vector3(0.0, y_offsets[bi], bz + (0.03 if bi % 2 == 0 else -0.03))
			bmi.rotation.z = tilts[bi]
			wroot.add_child(bmi)
			bmeshes.append(bmi)
		# Invisible Layer 5 (Barricade) blocker prevents Player (mask 1|4|16) from exiting map through window
		var win_barricade := _add_collider_box("WinBarricadeMask", Vector3(0.0, 1.72, f_z), Vector3(2.00, 1.65, 0.25), wroot)
		win_barricade.collision_layer = 16
		interactables_root.add_child(wroot)
		if has_alc:
			if alc_mats.is_empty():
				var is_cool := (map_id == "hospital" or map_id == "metro")
				var lcol := Color("#bfe4ff") if is_cool else Color("#ffcf8a")
				var fill_col := Color("#cdeeff") if is_cool else Color("#ffe0b5")
				var w_tint := Color("#7e92a6") if is_cool else Color("#968b7d")
				var w_mat := _make_tac_mat("res://assets/textures/tactical/concrete.png", w_tint, Vector3(0.42, 0.42, 0.42), 0.86, 0.04)
				var f_mat := _make_tac_mat("res://assets/textures/tactical/cobble.png", Color("#5e6a7a"), Vector3(0.45, 0.45, 0.45), 0.84, 0.04)
				var t_mat := _make_tac_mat("res://assets/textures/tactical/concrete.png", Color("#55606f"), Vector3(0.45, 0.45, 0.45), 0.72, 0.14)
				var d_mat := _make_tac_mat("res://assets/textures/tactical/metal.png", Color("#5c697a"), Vector3(0.4, 0.4, 0.4), 0.56, 0.28)
				var b_mat := StandardMaterial3D.new()
				b_mat.albedo_color = Color("#9be8ff") if is_cool else Color("#ffcf87")
				b_mat.emission_enabled = true
				b_mat.emission = Color("#45d0ff") if is_cool else Color("#ffaa38")
				b_mat.emission_energy_multiplier = 1.45
				var be_mat := StandardMaterial3D.new()
				be_mat.albedo_color = Color("#67e8f9") if is_cool else Color("#ff944d")
				be_mat.emission_enabled = true
				be_mat.emission = Color("#22d3ee") if is_cool else Color("#ff5a1f")
				be_mat.emission_energy_multiplier = 2.0
				var c_mat := StandardMaterial3D.new()
				c_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				c_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				c_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				c_mat.albedo_color = Color(lcol.r, lcol.g, lcol.b, 0.075)
				c_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				alc_mats = {
					"wall": w_mat,
					"floor": f_mat,
					"trim": t_mat,
					"door": d_mat,
					"bulb": b_mat,
					"beacon": be_mat,
					"cone": c_mat,
					"light_col": lcol,
					"fill_col": fill_col,
				}
			_add_window_alcove("WinAlcove_%d" % wi, pt, yaw, wall_d, float(wc.get("wall_h", 5.0)), alc_mats)
		var half_clear := maxf(wall_d * 0.5, 0.20)
		var offset_io := half_clear + 0.90
		var app_offset := half_clear + (3.35 if has_alc else 0.90)
		windows.append({
			"zone": zname,
			"pos": Vector3(pt.x, pt.y, pt.z),
			"out_pos": Vector3(pt.x, pt.y, pt.z) - to_in * offset_io,
			"approach_pos": Vector3(pt.x, pt.y, pt.z) - to_in * app_offset,
			"in_pos": Vector3(pt.x, pt.y, pt.z) + to_in * offset_io,
			"boards": 4,
			"board_meshes": bmeshes,
			"node": wroot,
		})

func damage_window_board(win: Dictionary) -> bool:
	var b := int(win.get("boards", 0))
	if b <= 0:
		return false
	b -= 1
	win["boards"] = b
	var bmeshes: Array = win.get("board_meshes", [])
	if b < bmeshes.size() and is_instance_valid(bmeshes[b]):
		(bmeshes[b] as Node3D).visible = false
	AudioSynth._play_cached("board_break", 140, 0.10)
	return true

func _on_zombie_died(z_node: Node, pos: Vector3, is_boss: bool) -> void:
	round_kills += 1
	var alive_now := _living_zombies_count()
	var rem := alive_now + spawn_queue.size()
	emit_signal("round_changed", GameData.match_round, maxi(0, rem), round_total)
	if NetService.is_multiplayer_match() and NetService.is_host() and is_instance_valid(z_node):
		var dz_id := int(z_node.get_meta("net_id", 0))
		if dz_id > 0:
			NetService.send_ws({
				"op": "zombie_die",
				"user": MarketService.get_username(),
				"id": dz_id,
				"x": snappedf(pos.x, 0.02), "y": snappedf(pos.y, 0.02), "z": snappedf(pos.z, 0.02),
			})
	# Immediate BO2 replacement trigger when a zombie dies and queue still has pending spawns
	var max_active_r := 14 if OS.has_feature("web") else MAX_ACTIVE_ZOMBIES
	if (not NetService.is_multiplayer_match() or NetService.is_host()) and not spawn_queue.is_empty() and alive_now < max_active_r:
		spawn_timer = 0.0
	# COD BO2 Zombies: last living zombie of the round enrages (blood-red eyes, fast sprint, feral screams)
	if spawn_queue.is_empty() and alive_now == 1:
		for z in zombies_root.get_children():
			if is_instance_valid(z) and z.has_method("is_dead") and not z.is_dead() and z.has_method("trigger_last_zombie_enrage"):
				z.trigger_last_zombie_enrage()
				break
	var in_alcove := is_instance_valid(z_node) and str(z_node.get("_win_state")) != ""
	if not in_alcove and (is_boss or randf() < 0.14):
		_spawn_powerup(pos + Vector3(0, 0.9, 0))

func _spawn_powerup(pos: Vector3, forced_id: String = "") -> void:
	var ids := ["max_ammo", "insta_kill", "double_points", "nuke"]
	var pid: String = forced_id if ids.has(forced_id) else ids[randi() % ids.size()]
	var col := Color("#ffd84a")
	var label_txt := "MAX AMMO"
	if pid == "insta_kill":
		col = Color("#ef4444")
		label_txt = "INSTA-KILL"
	elif pid == "double_points":
		col = Color("#38bdf8")
		label_txt = "2X PONTOS"
	elif pid == "nuke":
		col = Color("#22c55e")
		label_txt = "NUKE"

	var root_drop := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.15)
	mat.metallic = 0.78
	mat.roughness = 0.24
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.42

	var built := _build_powerup_visual(pid, mat)
	root_drop.add_child(built)
	if _shared_pu_aura_mat == null:
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color(0.16, 0.96, 0.42, 0.62)
		amat.albedo_texture = _make_box_aura_tex()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		amat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		amat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_pu_aura_mat = amat
	var aura_mi := MeshInstance3D.new()
	var aqm := QuadMesh.new()
	aqm.size = Vector2(1.55, 1.55)
	aura_mi.mesh = aqm
	aura_mi.material_override = _shared_pu_aura_mat
	aura_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_drop.add_child(aura_mi)
	root_drop.add_child(_make_world_label(label_txt, Vector3(0.0, 0.72, 0.0), col.lightened(0.25)))
	pickups_root.add_child(root_drop)
	root_drop.global_position = pos
	world_powerups.append({"id": pid, "node": root_drop, "life": 22.0})

func _build_powerup_visual(pid: String, mat: StandardMaterial3D) -> Node3D:
	var holder := Node3D.new()
	if (pid == "max_ammo" or pid == "double_points") and POWERUP_PACK_SCENE != null:
		var pack := POWERUP_PACK_SCENE.instantiate()
		var target := pack.get_node_or_null(pid)
		if target is MeshInstance3D and (target as MeshInstance3D).mesh != null:
			var mi := MeshInstance3D.new()
			mi.mesh = (target as MeshInstance3D).mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var bb := mi.mesh.get_aabb()
			var max_dim := maxf(bb.size.x, maxf(bb.size.y, maxf(bb.size.z, 0.05)))
			var sf := 0.72 / max_dim
			mi.scale = Vector3.ONE * sf
			mi.position = -bb.get_center() * sf
			holder.add_child(mi)
			pack.queue_free()
			return holder
		pack.queue_free()

	if pid == "insta_kill":
		# 3D Stylized Skull (cranium, jaw, cheekbones, dark eye sockets)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color("#111827")
		eye_mat.emission_enabled = true
		eye_mat.emission = Color("#ffffff")
		eye_mat.emission_energy_multiplier = 0.9
		var parts := [
			[SphereMesh.new(), Vector3(0.46, 0.44, 0.48), Vector3(0.0, 0.08, 0.0), mat],
			[BoxMesh.new(), Vector3(0.28, 0.18, 0.30), Vector3(0.0, -0.14, 0.06), mat],
			[SphereMesh.new(), Vector3(0.11, 0.11, 0.10), Vector3(-0.10, 0.04, 0.21), eye_mat],
			[SphereMesh.new(), Vector3(0.11, 0.11, 0.10), Vector3(0.10, 0.04, 0.21), eye_mat],
		]
		for p in parts:
			var mi := MeshInstance3D.new()
			if p[0] is SphereMesh:
				(p[0] as SphereMesh).radius = 0.5
				(p[0] as SphereMesh).height = 1.0
				(p[0] as SphereMesh).radial_segments = 12
				(p[0] as SphereMesh).rings = 6
				mi.scale = p[1]
			else:
				(p[0] as BoxMesh).size = p[1]
			mi.mesh = p[0]
			mi.material_override = p[3]
			mi.position = p[2]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
		return holder

	if pid == "nuke":
		# 3D Atomic Warhead (nose, body, tail cone, 4 tail fins)
		var band_mat := StandardMaterial3D.new()
		band_mat.albedo_color = Color("#facc15")
		band_mat.emission_enabled = true
		band_mat.emission = Color("#facc15")
		band_mat.emission_energy_multiplier = 1.8
		var body := MeshInstance3D.new()
		var bm := CapsuleMesh.new()
		bm.radius = 0.20
		bm.height = 0.68
		bm.radial_segments = 12
		body.mesh = bm
		body.material_override = mat
		body.rotation_degrees = Vector3(25.0, 0.0, 0.0)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(body)
		for fi in 2:
			var fin := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.46, 0.14, 0.04) if fi == 0 else Vector3(0.04, 0.14, 0.46)
			fin.mesh = fm
			fin.material_override = band_mat
			fin.position = Vector3(0.0, 0.24, 0.0)
			fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(fin)
		return holder

	var fb := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.65, 0.65, 0.65)
	fb.mesh = pm
	fb.material_override = mat
	holder.add_child(fb)
	return holder

func _activate_powerup(pid: String, from_net: bool = false) -> void:
	if not from_net and NetService.is_multiplayer_match():
		NetService.send_ws({"op": "powerup", "user": MarketService.get_username(), "pid": pid})
	AudioSynth.play_powerup()
	match pid:
		"max_ammo":
			player.max_ammo_all()
			player.emit_signal("game_message", "MAX AMMO!", Color("#ffd84a"))
		"insta_kill":
			active_powerups["insta_kill"] = 25.0
			player.emit_signal("game_message", "INSTA-KILL (25s)!", Color("#ef4444"))
		"double_points":
			active_powerups["double_points"] = 25.0
			player.emit_signal("game_message", "DOUBLE POINTS (25s)!", Color("#38bdf8"))
		"nuke":
			AudioSynth.play_nuke()
			emit_signal("nuke_triggered")
			var bonus := 800 if float(active_powerups.get("double_points", 0.0)) > 0.0 else 400
			GameData.match_points += bonus
			for z in zombies_root.get_children():
				if is_instance_valid(z) and not (z.has_method("is_dead") and z.is_dead()) and z.has_method("apply_damage"):
					var killed: bool = z.apply_damage(999999.0, false, "fire", player, player.current_weapon)
					if killed and player.has_method("award_combat_event"):
						player.award_combat_event(0, true, false, player.current_weapon, (z as Node3D).global_position + Vector3.UP, true)
			player.emit_signal("game_message", "KABOOM! +%d PTS" % bonus, Color("#22c55e"))
	_last_pu_key = ""
	emit_signal("powerup_changed", active_powerups)
	player.emit_signal("stats_changed")

var _shared_exp_mesh: SphereMesh = null
var _shared_exp_mat: StandardMaterial3D = null
var _exp_pool: Array[MeshInstance3D] = []
var _exp_pool_idx: int = 0

func trigger_explosion(pos: Vector3, radius: float, dmg: float, attacker: Node = null) -> void:
	AudioSynth.play_explosion()
	if is_instance_valid(player):
		var p_dist := player.global_position.distance_to(pos)
		if p_dist < 11.0:
			var shake_amt := clampf(1.0 - p_dist / 11.0, 0.15, 0.85)
			if player.has_method("add_screen_shake"):
				player.add_screen_shake(shake_amt * 0.45)
			if p_dist < 6.5:
				AudioSynth.play_tinnitus()
	if _shared_exp_mesh == null:
		_shared_exp_mesh = SphereMesh.new()
		_shared_exp_mesh.radius = 0.5
		_shared_exp_mesh.height = 1.0
		_shared_exp_mesh.radial_segments = 12
		_shared_exp_mesh.rings = 6
	if _shared_exp_mat == null:
		_shared_exp_mat = StandardMaterial3D.new()
		_shared_exp_mat.albedo_color = Color(0.98, 0.45, 0.09, 0.65)
		_shared_exp_mat.emission_enabled = true
		_shared_exp_mat.emission = Color("#fb923c")
		_shared_exp_mat.emission_energy_multiplier = 2.5
		_shared_exp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_exp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _exp_pool.is_empty():
		for _ei in 6:
			var emi := MeshInstance3D.new()
			emi.mesh = _shared_exp_mesh
			emi.material_override = _shared_exp_mat
			emi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			emi.visible = false
			pickups_root.add_child(emi)
			_exp_pool.append(emi)
	var mi: MeshInstance3D = _exp_pool[_exp_pool_idx]
	_exp_pool_idx = (_exp_pool_idx + 1) % _exp_pool.size()
	mi.scale = Vector3.ONE
	mi.global_position = pos
	mi.visible = true
	_explosions.append({"node": mi, "life": 0.25})
	var inst_kill := float(active_powerups.get("insta_kill", 0.0)) > 0.0
	var credit_node := attacker if attacker != null else player
	for z in zombies_root.get_children():
		if is_instance_valid(z) and not (z.has_method("is_dead") and z.is_dead()) and z.has_method("apply_damage"):
			var z_dist: float = (z as Node3D).global_position.distance_to(pos)
			if z_dist <= radius:
				var dealt: float = 999999.0 if inst_kill else dmg * lerpf(1.0, 0.45, clampf(z_dist / maxf(0.5, radius), 0.0, 1.0))
				var wep_used: String = str(credit_node.current_weapon) if "current_weapon" in credit_node else "pistol"
				var killed: bool = z.apply_damage(dealt, false, "fire", credit_node, wep_used)
				if NetService.is_multiplayer_match() and not NetService.is_host():
					NetService.send_ws({
						"op": "hit_zombie",
						"user": MarketService.get_username(),
						"z_idx": int(z.get_meta("net_id", -1)),
						"dmg": dealt,
						"is_head": false,
						"effect": "fire",
						"wep_id": wep_used,
					})
				if credit_node and credit_node.has_method("award_combat_event"):
					credit_node.award_combat_event(int(round(dealt)), killed, false, wep_used, z.global_position + Vector3.UP, true)
	player.emit_signal("stats_changed")

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _find_best_interactable(p_pos: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for d in doors:
		if not bool(d["opened"]) and is_instance_valid(d["node"]):
			var dist := _dist_xz(p_pos, (d["node"] as Node3D).global_position)
			if dist < 4.5 and dist < best_d:
				best_d = dist
				best = {"kind": "door", "ref": d}
	for pk in perks:
		if not bool(player.active_perks.get(pk["id"], false)):
			var dist := _dist_xz(p_pos, (pk["node"] as Node3D).global_position)
			if dist < 3.6 and dist < best_d:
				best_d = dist
				best = {"kind": "perk", "ref": pk}
	for wb in wall_buys:
		var dist := _dist_xz(p_pos, (wb["node"] as Node3D).global_position)
		if dist < 3.5 and dist < best_d:
			best_d = dist
			best = {"kind": "wall", "ref": wb}
	if mystery_box_node:
		var dist := _dist_xz(p_pos, mystery_box_node.global_position)
		if dist < 3.6 and dist < best_d:
			best_d = dist
			best = {"kind": "box"}
	if pap_node:
		var dist := _dist_xz(p_pos, pap_node.global_position)
		if dist < 3.6 and dist < best_d:
			best_d = dist
			best = {"kind": "pap"}
	if not _sentry_turret.is_empty() and not bool(_sentry_turret.get("active", false)):
		var sn: Node3D = _sentry_turret.get("node", null)
		if is_instance_valid(sn):
			var dist := _dist_xz(p_pos, sn.global_position)
			if dist < 3.6 and dist < best_d:
				best_d = dist
				best = {"kind": "sentry"}
	for w in windows:
		var wz := str(w["zone"])
		if wz != "start" and not bool(unlocked_zones.get(wz, false)):
			continue
		if int(w.get("boards", 0)) < 4:
			var dist := _dist_xz(p_pos, w["pos"])
			if dist < 3.1 and dist < best_d:
				best_d = dist
				best = {"kind": "window", "ref": w}
	for uname in _remote_players.keys():
		var rp: Dictionary = _remote_players[uname]
		if bool(rp.get("downed", false)):
			var dist := _dist_xz(p_pos, (rp["node"] as Node3D).global_position)
			if dist < 3.2:
				best = {"kind": "revive", "ref": str(uname)}
				break
	return best

func get_nearest_interactable_prompt(p_pos: Vector3) -> String:
	var best := _find_best_interactable(p_pos)
	if best.is_empty():
		return ""
	match str(best["kind"]):
		"door":
			var d: Dictionary = best["ref"]
			return "[E] ABRIR %s • $ %d" % [str(d["cfg"]["name"]), int(d["cfg"]["cost"])]
		"perk":
			var pk: Dictionary = best["ref"]
			return "[E] COMPRAR %s • $ %d" % [str(pk["cfg"]["name"]), int(pk["cfg"]["cost"])]
		"wall":
			var wb: Dictionary = best["ref"]
			var wid := str(wb["cfg"]["weapon"])
			var w: Dictionary = GameData.WEAPONS[wid]
			var w_price := int(wb["cfg"].get("cost", w.get("wall_price", 1000)))
			if player.loadout.has(wid):
				var is_pap_w: bool = bool(player.pack_a_punched.get(wid, false))
				var st_w: Dictionary = player.get_weapon_stats(wid)
				var a_w: Dictionary = player.ammo.get(wid, {"mag": 0, "reserve": 0})
				var pap_res_m := 2.0 if is_pap_w else 1.0
				var max_res_w := int(round(float(w["reserve"]) * pap_res_m))
				var disp_n := str(w["pap_name"]) if is_pap_w else str(w["name"])
				if int(a_w.get("mag", 0)) >= int(st_w["mag"]) and int(a_w.get("reserve", 0)) >= max_res_w:
					return "MUNIÇÃO CHEIA (%s)" % disp_n
				if is_pap_w:
					var pap_cost := int(w.get("pap_ammo_price", 4500))
					return "[E] MUNIÇÃO PACK-A-PUNCH (%s) • $ %d" % [disp_n, pap_cost]
				var ammo_c := int(wb["cfg"].get("ammo_cost", int(w_price * 0.5)))
				return "[E] COMPRAR MUNIÇÃO (%s) • $ %d" % [disp_n, ammo_c]
			if (player.loadout as Array).size() >= 2:
				var cur_n := str(GameData.WEAPONS[player.current_weapon]["name"])
				return "[E] COMPRAR %s • $ %d (TROCA POR %s)" % [str(w["name"]), w_price, cur_n]
			return "[E] COMPRAR %s • $ %d" % [str(w["name"]), w_price]
		"box":
			if _box_state == "spinning":
				return "SORTEANDO ARMA NA CAIXA MISTERIOSA..."
			if _box_state == "ready" and GameData.WEAPONS.has(_box_won_wid):
				var wname := str(GameData.WEAPONS[_box_won_wid]["name"])
				var rem_s := int(ceil(_box_claim_timer))
				if (player.loadout as Array).size() >= 2 and not player.loadout.has(_box_won_wid):
					var cur_n := str(GameData.WEAPONS[player.current_weapon]["name"])
					return "[E] PEGAR %s (TROCA POR %s) • %ds" % [wname, cur_n, rem_s]
				return "[E] PEGAR %s • %ds" % [wname, rem_s]
			return "[E] CAIXA MISTERIOSA • $ 950"
		"pap":
			var cur_plvl := int(player.get_pap_level(player.current_weapon)) if (is_instance_valid(player) and player.has_method("get_pap_level")) else (1 if (is_instance_valid(player) and bool(player.pack_a_punched.get(player.current_weapon, false))) else 0)
			var next_plvl := cur_plvl + 1
			return "[E] PACK-A-PUNCH NV %d • $ %d" % [next_plvl, GameData.PAP_COST * next_plvl]
		"sentry":
			return "[E] ESTAÇÃO DE DEFESAS (SENTINELA $1400 • LANÇADOR $3000)"
		"window":
			var w: Dictionary = best["ref"]
			return "[SEGURE E] REPARAR JANELA (%d/4) • +10 PTS" % int(w.get("boards", 0))
		"revive":
			return "[SEGURE E] REVIVER @%s (%.1f / 5.0s)" % [str(best["ref"]), _revive_progress]
	return ""

func get_hold_interact_progress() -> float:
	if _revive_progress > 0.01:
		return clampf(_revive_progress / 5.0, 0.0, 1.0)
	if _win_repair_timer > 0.01:
		return clampf(_win_repair_timer / 0.52, 0.0, 1.0)
	return 0.0

func get_compass_objective() -> Dictionary:
	var p_pos := (player as Node3D).global_position if is_instance_valid(player) else Vector3.ZERO
	var best_rev_d := INF
	var best_rev_pos := Vector3.ZERO
	var best_rev_name := ""
	for uname in _remote_players.keys():
		var rp: Dictionary = _remote_players[uname]
		if bool(rp.get("downed", false)) and is_instance_valid(rp.get("node")):
			var rp_pos := (rp["node"] as Node3D).global_position
			var da := p_pos.distance_to(rp_pos)
			if da < best_rev_d:
				best_rev_d = da
				best_rev_pos = rp_pos
				best_rev_name = str(uname)
	if best_rev_name != "":
		return {"pos": best_rev_pos, "kind": "revive", "label": "REVIVER", "color": Color("#EF4444")}
	if is_instance_valid(pap_node) and is_instance_valid(player):
		var cur_plvl_c := int(player.get_pap_level(player.current_weapon)) if player.has_method("get_pap_level") else (1 if bool(player.pack_a_punched.get(player.current_weapon, false)) else 0)
		if GameData.match_points >= GameData.PAP_COST * (cur_plvl_c + 1):
			return {"pos": pap_node.global_position, "kind": "pap", "label": "PAP NV %d" % (cur_plvl_c + 1), "color": Color("#A855F7")}
	if is_instance_valid(mystery_box_node):
		return {"pos": mystery_box_node.global_position, "kind": "box", "label": "CAIXA", "color": Color("#F59E0B")}
	if is_instance_valid(pap_node):
		return {"pos": pap_node.global_position, "kind": "pap", "label": "PAP", "color": Color("#F59E0B")}
	return {}

func try_interact(p: CharacterBody3D) -> void:
	var best := _find_best_interactable(p.global_position)
	if best.is_empty():
		return
	match str(best["kind"]):
		"door":
			var d: Dictionary = best["ref"]
			var c := int(d["cfg"]["cost"])
			if GameData.match_points < c:
				AudioSynth.play_purchase(false)
				p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ %d)" % c, Color("#f87171"))
				return
			GameData.match_points -= c
			d["opened"] = true
			var dzone := str(d["cfg"]["zone"])
			unlocked_zones[dzone] = true
			d["node"].queue_free()
			if NetService.is_multiplayer_match() and not NetService.is_host():
				NetService.send_ws({"op": "buy_door", "user": MarketService.get_username(), "zone": dzone})
			AudioSynth.play_purchase(true)
			p.emit_signal("game_message", "%s ABERTA!" % str(d["cfg"]["name"]), Color("#22c55e"))
			p.emit_signal("stats_changed")
		"perk":
			var pk: Dictionary = best["ref"]
			var c := int(pk["cfg"]["cost"])
			if GameData.match_points < c:
				AudioSynth.play_purchase(false)
				p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ %d)" % c, Color("#f87171"))
				return
			GameData.match_points -= c
			p.active_perks[pk["id"]] = true
			if pk["id"] == "juggernog":
				p.max_hp += 150.0
				p.hp = p.max_hp
			AudioSynth.play_perk_jingle()
			p.emit_signal("game_message", "PERK ATIVADO: %s!" % str(pk["cfg"]["name"]), pk["cfg"]["color"])
			p.emit_signal("stats_changed")
		"wall":
			var wb: Dictionary = best["ref"]
			var wid := str(wb["cfg"]["weapon"])
			var w_cfg: Dictionary = GameData.WEAPONS[wid]
			var is_owned: bool = p.loadout.has(wid)
			var is_pap_owned: bool = is_owned and bool(p.pack_a_punched.get(wid, false))
			var disp_name := str(w_cfg["pap_name"]) if is_pap_owned else str(w_cfg["name"])
			if is_owned:
				var st: Dictionary = p.get_weapon_stats(wid)
				var a: Dictionary = p.ammo.get(wid, {"mag": 0, "reserve": 0})
				var pap := 2.0 if is_pap_owned else 1.0
				var max_res := int(round(float(w_cfg["reserve"]) * pap))
				if int(a["mag"]) >= int(st["mag"]) and int(a["reserve"]) >= max_res:
					AudioSynth.play_purchase(false)
					p.emit_signal("game_message", "MUNIÇÃO CHEIA (%s)!" % disp_name, Color("#22c55e"))
					return
			var w_cost := int(wb["cfg"].get("cost", w_cfg.get("wall_price", 1000)))
			var ammo_cost := int(w_cfg.get("pap_ammo_price", 4500)) if is_pap_owned else int(wb["cfg"].get("ammo_cost", int(w_cost * 0.5)))
			var c := ammo_cost if is_owned else w_cost
			if GameData.match_points < c:
				AudioSynth.play_purchase(false)
				p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ %d)" % c, Color("#f87171"))
				return
			GameData.match_points -= c
			if is_owned:
				p.refill_ammo(wid)
				if is_pap_owned:
					p.emit_signal("game_message", "MUNIÇÃO PACK-A-PUNCH: %s (-$ %d)" % [disp_name, c], Color("#e879f9"))
				else:
					p.emit_signal("game_message", "MUNIÇÃO CHEIA: %s (-$ %d)" % [disp_name, c], Color("#38bdf8"))
			else:
				p.give_or_equip_weapon(wid)
				p.emit_signal("game_message", "NOVA ARMA: %s (-$ %d)!" % [disp_name, c], Color("#fbbf24"))
			AudioSynth.play_purchase(true)
			p.emit_signal("stats_changed")
		"box":
			_interact_mystery_box(p)
		"pap":
			var cur_lvl := int(p.get_pap_level(p.current_weapon)) if p.has_method("get_pap_level") else (1 if bool(p.pack_a_punched.get(p.current_weapon, false)) else 0)
			var next_lvl := cur_lvl + 1
			var pap_price := GameData.PAP_COST * next_lvl
			if GameData.match_points < pap_price:
				AudioSynth.play_purchase(false)
				p.emit_signal("game_message", "PRECISA DE $ %d PARA PACK-A-PUNCH NV %d" % [pap_price, next_lvl], Color("#f87171"))
				return
			GameData.match_points -= pap_price
			p.pack_a_punched[p.current_weapon] = next_lvl
			p.refill_ammo(p.current_weapon)
			p._rebuild_weapon_model()
			AudioSynth.play_purchase(true)
			p.emit_signal("game_message", "PACK-A-PUNCH NV %d: %s (-$ %d)!" % [next_lvl, str(GameData.WEAPONS[p.current_weapon]["pap_name"]), pap_price], Color("#e879f9"))
			p.emit_signal("stats_changed")
		"sentry":
			_activate_sentry_turret(p)
		"window":
			var w: Dictionary = best["ref"]
			_repair_one_board(w, p)

func tick_hold_interact(p: CharacterBody3D, dt: float) -> void:
	if not is_instance_valid(p) or p.downed or p._is_dead:
		_win_repair_timer = 0.0
		return
	var best := _find_best_interactable(p.global_position)
	if str(best.get("kind", "")) != "window":
		_win_repair_timer = 0.0
		return
	_win_repair_timer += dt
	if _win_repair_timer >= 0.52:
		_win_repair_timer = 0.0
		_repair_one_board(best["ref"], p)

func _repair_one_board(w: Dictionary, p: CharacterBody3D) -> void:
	var b := int(w.get("boards", 0))
	if b >= 4:
		return
	var bmeshes: Array = w.get("board_meshes", [])
	if b < bmeshes.size() and is_instance_valid(bmeshes[b]):
		(bmeshes[b] as Node3D).visible = true
	w["boards"] = b + 1
	var reward := 20 if float(active_powerups.get("double_points", 0.0)) > 0.0 else 10
	GameData.match_points += reward
	AudioSynth.play_board_repair()
	p.emit_signal("hit_feedback", false, false, 0, Vector3.ZERO, reward)
	p.emit_signal("game_message", "TÁBUA PREGADA (%d/4)  +%d PTS" % [b + 1, reward], Color("#facc15"))
	p.emit_signal("stats_changed")

func _setup_navigation() -> void:
	var is_web := OS.has_feature("web")
	if _nav_region == null:
		_nav_region = NavigationRegion3D.new()
		_nav_region.name = "ZombieNavRegion"
		add_child(_nav_region)
	if _nav_mesh == null:
		_nav_mesh = NavigationMesh.new()
		_nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		_nav_mesh.geometry_collision_mask = 1
		_nav_mesh.cell_size = 1.00 if is_web else 0.50
		_nav_mesh.cell_height = 0.40 if is_web else 0.25
		_nav_mesh.agent_radius = 0.50
		_nav_mesh.agent_height = 1.75
		_nav_mesh.agent_max_climb = 0.50
		_nav_mesh.filter_baking_aabb = AABB(
			Vector3(_floor_aabb.position.x, -1.0, _floor_aabb.position.z),
			Vector3(_floor_aabb.size.x, 10.0, _floor_aabb.size.z)
		)
	var src_data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_nav_mesh, src_data, map_geometry)
	NavigationServer3D.bake_from_source_geometry_data(_nav_mesh, src_data)
	_nav_region.navigation_mesh = _nav_mesh

func _is_point_in_floor_xz(pt: Vector3, pad: float = 0.25) -> bool:
	return (
		pt.x >= _floor_aabb.position.x + pad
		and pt.x <= _floor_aabb.end.x - pad
		and pt.z >= _floor_aabb.position.z + pad
		and pt.z <= _floor_aabb.end.z - pad
	)

## Runtime Anti-Bug Map Sanity Validator: verifies every window, door, wallbuy & spawn aligns strictly with walls and floor AABB
func _validate_map_geometry() -> void:
	_geometry_validation_errors.clear()
	if _registered_walls.is_empty():
		return
	var max_win_err := 0.0
	for wi in windows.size():
		var w: Dictionary = windows[wi]
		var wpos: Vector3 = w["pos"]
		var wnode: Node3D = w.get("node", null)
		var wyaw := wnode.rotation.y if is_instance_valid(wnode) else 0.0
		var best_dist := INF
		var matched_op := false
		for wr in _registered_walls:
			var along_x: bool = bool(wr["along_x"])
			var fixed_c := float(wr["fixed"])
			var s0 := float(wr["span_start"])
			var s1 := float(wr["span_end"])
			var along_v := wpos.x if along_x else wpos.z
			var fixed_v := wpos.z if along_x else wpos.x
			if along_v < s0 - 0.15 or along_v > s1 + 0.15:
				continue
			var pdist := absf(fixed_v - fixed_c)
			if pdist < best_dist:
				best_dist = pdist
			if pdist <= 0.15:
				for op in wr.get("openings", []):
					if str(op.get("kind", "window")) == "window" and absf(along_v - float(op["center"])) <= 0.20:
						matched_op = true
						break
		var w_ortho := absf(sin(wyaw * 2.0)) <= 0.05
		if best_dist > 0.15 or not matched_op or not w_ortho:
			var err := "Map '%s' Window #%d at %s off-wall/unaligned (dist=%.3fm matched_op=%s ortho=%s)" % [map_id, wi, str(wpos), best_dist, str(matched_op), str(w_ortho)]
			_geometry_validation_errors.append(err)
			push_error(err)
		else:
			max_win_err = maxf(max_win_err, best_dist)
		if not _is_point_in_floor_xz(w.get("out_pos", wpos), 0.1) or not _is_point_in_floor_xz(w.get("approach_pos", wpos), 0.1):
			var ferr := "Map '%s' Window #%d out/approach outside floor AABB %s" % [map_id, wi, str(_floor_aabb)]
			_geometry_validation_errors.append(ferr)
			push_error(ferr)

	var max_wb_err := 0.0
	for wbi in wall_buys.size():
		var wb_cfg: Dictionary = wall_buys[wbi]["cfg"]
		var wbp: Vector3 = wb_cfg["pos"]
		var wby := float(wb_cfg["rot_y"])
		var best_gap := INF
		var overlap_open := false
		for wr in _registered_walls:
			var along_x: bool = bool(wr["along_x"])
			var fixed_c := float(wr["fixed"])
			var thick := float(wr["thickness"])
			var s0 := float(wr["span_start"])
			var s1 := float(wr["span_end"])
			var along_v := wbp.x if along_x else wbp.z
			var fixed_v := wbp.z if along_x else wbp.x
			if along_v < s0 + 0.35 or along_v > s1 - 0.35:
				continue
			var side_sign := 1.0 if fixed_v >= fixed_c else -1.0
			var face_v := fixed_c + side_sign * (thick * 0.5)
			var gap := absf(fixed_v - face_v)
			if gap < best_gap:
				best_gap = gap
			if gap <= 0.12:
				var exp_yaw := (0.0 if side_sign > 0.0 else PI) if along_x else (PI * 0.5 if side_sign > 0.0 else -PI * 0.5)
				if absf(cos(wby - exp_yaw) - 1.0) > 0.05:
					overlap_open = true
				for op in wr.get("openings", []):
					var half_ow := float(op.get("width", 2.2)) * 0.5 + 0.72
					if absf(along_v - float(op["center"])) < half_ow:
						overlap_open = true
						break
		if best_gap > 0.10 or overlap_open:
			var werr := "Map '%s' WallBuy '%s' at %s floating/over-opening (gap=%.3fm overlap=%s)" % [map_id, str(wb_cfg.get("id", wbi)), str(wbp), best_gap, str(overlap_open)]
			_geometry_validation_errors.append(werr)
			push_error(werr)
		else:
			max_wb_err = maxf(max_wb_err, best_gap)

	var chk_pts: Array = [
		["player_spawn", map_cfg.get("spawn_pos", Vector3.ZERO)],
		["mystery_box", map_cfg.get("mystery_box_pos", Vector3.ZERO)],
		["pap", map_cfg.get("pap_pos", Vector3.ZERO)],
		["armory", map_cfg.get("armory_pos", Vector3.ZERO)],
	]
	for pk_id in map_cfg.get("perks", {}).keys():
		chk_pts.append(["perk_" + str(pk_id), map_cfg["perks"][pk_id]["pos"]])
	for d_cfg in map_cfg.get("doors", []):
		var dp: Vector3 = d_cfg["pos"]
		var d_matched := false
		for wr in _registered_walls:
			var along_x: bool = bool(wr["along_x"])
			var fixed_v := dp.z if along_x else dp.x
			var along_v := dp.x if along_x else dp.z
			if absf(fixed_v - float(wr["fixed"])) <= 0.15 and along_v >= float(wr["span_start"]) and along_v <= float(wr["span_end"]):
				for op in wr.get("openings", []):
					if str(op.get("kind", "")) == "door" and absf(along_v - float(op["center"])) <= 0.20:
						d_matched = true
						break
		if not d_matched:
			var derr := "Map '%s' Door '%s' at %s not inside any carved wall doorway" % [map_id, str(d_cfg.get("id", "")), str(dp)]
			_geometry_validation_errors.append(derr)
			push_error(derr)
		chk_pts.append(["door_" + str(d_cfg.get("id", "")), dp])
	for cp in chk_pts:
		if not _is_point_in_floor_xz(cp[1], 0.5):
			var perr := "Map '%s' point '%s' %s outside floor bounds" % [map_id, str(cp[0]), str(cp[1])]
			_geometry_validation_errors.append(perr)
			push_error(perr)

	if _geometry_validation_errors.is_empty():
		print("[MAP_QA %s] PASS | walls=%d | wins=%d (max_err=%.3fm) | wallbuys=%d (max_err=%.3fm) | doors=%d | floor=%s" % [
			map_id, _registered_walls.size(), windows.size(), max_win_err, wall_buys.size(), max_wb_err, doors.size(), str(_floor_aabb)
		])

func _on_player_died() -> void:
	if NetService.is_multiplayer_match() and has_alive_teammate():
		if is_instance_valid(player):
			player.emit_signal("game_message", "MODO ESPECTADOR — VOCÊ VOLTARÁ NO PRÓXIMO ROUND!", Color("#38bdf8"))
		return
	ZombieSDK.record_match_end(GameData.match_round, GameData.match_kills, GameData.match_points)
	emit_signal("game_over_triggered", GameData.match_round, GameData.match_kills)

func _exit_tree() -> void:
	_remote_players.clear()
	_remote_zombies.clear()
	_remote_tracers.clear()
	_remote_tracer_pool.clear()
	_explosions.clear()
	_exp_pool.clear()
	_flicker_lights.clear()
	_explosive_barrels.clear()
	_water_puddles.clear()
	_puddle_nodes.clear()
	_sentry_turret.clear()
	_story_beacons.clear()
	_dust_data.clear()
	world_powerups.clear()

func _apply_world_atmosphere() -> void:
	_world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	if _world_env == null or _world_env.environment == null:
		return
	var env := _world_env.environment
	var is_web := OS.has_feature("web")
	var gq := clampi(int(GameData.save_data.get("graphics_quality", 0 if is_web else 1)), 0, 2)
	if is_web:
		# Disable dynamic directional shadows on WebGL2 for maximum FPS and zero shadow-pass stalls
		var dir_l := find_child("DirectionalLight3D", true, false) as DirectionalLight3D
		if dir_l != null:
			dir_l.shadow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if is_web else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18 if is_web else 1.24
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var amb_colors := {
		"hospital": Color("#4c6a76"),
		"escola": Color("#5a5750"),
		"tacos": Color("#7c624e"),
		"metro": Color("#52667c"),
	}
	env.ambient_light_color = amb_colors.get(map_id, Color("#4e5e70"))
	env.ambient_light_energy = 1.32 if is_web else (1.08 if map_id == "metro" else 1.02)
	env.ssao_enabled = (gq >= 2) and not is_web
	if env.ssao_enabled:
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.6
	env.adjustment_enabled = not is_web
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.12
	env.adjustment_brightness = 1.03
	var fx_glow := bool(GameData.save_data.get("fx_glow", true))
	env.glow_enabled = fx_glow and (gq >= 1) and not is_web
	env.fog_enabled = fx_glow
	if env.glow_enabled:
		env.glow_intensity = 0.56 if gq == 1 else 0.70
		env.glow_bloom = 0.16
		env.glow_hdr_threshold = 0.90
	var fog_colors := {
		"hospital": Color("#11212c"),
		"escola": Color("#211a14"),
		"tacos": Color("#2a1c14"),
		"metro": Color("#182434"),
	}
	var fog_dens := {
		"hospital": 0.0125,
		"escola": 0.0115,
		"tacos": 0.0068,
		"metro": 0.0082,
	}
	env.fog_enabled = fx_glow and (gq >= 1)
	if env.fog_enabled:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = fog_colors.get(map_id, Color("#151d2a"))
		env.fog_light_energy = 1.05
		env.fog_density = float(fog_dens.get(map_id, 0.012))
		env.fog_aerial_perspective = 0.0 if map_id == "metro" else 0.28

func _setup_aaa_horror_details() -> void:
	_story_beacons.clear()
	_dust_data.clear()
	if is_instance_valid(_dust_mm):
		_dust_mm.queue_free()
		_dust_mm = null
	# Pick up to 2 indoor OmniLights for subtle horror fluorescent flicker + volumetric beam cone
	if OS.has_feature("web"):
		# WebGL2 60 FPS optimization: disable specular/shadows on map point lights and skip decorative cones/blood/dust
		for child in map_geometry.get_children():
			if child is Light3D:
				(child as Light3D).shadow_enabled = false
				(child as Light3D).light_specular = 0.0
		return
	var cone_mat := StandardMaterial3D.new()
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.albedo_color = Color(0.85, 0.92, 1.0, 0.045)
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var light_idx := 0
	for child in map_geometry.get_children():
		if child is OmniLight3D:
			var ol := child as OmniLight3D
			if light_idx == 1 or light_idx == 3:
				_flicker_lights.append({
					"node": ol,
					"base_energy": ol.light_energy,
					"phase": float(light_idx) * 2.1,
				})
				if map_id != "tacos":
					var beam := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.16
					cm.bottom_radius = 2.1
					cm.height = maxf(1.8, ol.position.y - 0.1)
					cm.radial_segments = 10
					beam.mesh = cm
					beam.material_override = cone_mat
					beam.position = Vector3(ol.position.x, ol.position.y * 0.5, ol.position.z)
					beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					map_geometry.add_child(beam)
			light_idx += 1

	# Environmental Bloodstains / Grime & Emergency Warning Strobe Fixtures near spawn & Perk zones
	var blood_mat := StandardMaterial3D.new()
	blood_mat.albedo_color = Color("#2e0608")
	blood_mat.roughness = 0.25
	blood_mat.metallic = 0.05
	var b_quad := BoxMesh.new()
	b_quad.size = Vector3(1.15, 0.01, 0.85)
	var sp: Vector3 = map_cfg.get("spawn_pos", Vector3.ZERO)
	for ofs in [Vector3(2.2, 0.015, -2.5), Vector3(-2.6, 0.015, 3.0), Vector3(0.4, 0.015, -5.2)]:
		var dec := MeshInstance3D.new()
		dec.mesh = b_quad
		dec.material_override = blood_mat
		dec.position = Vector3(sp.x + ofs.x, 0.014, sp.z + ofs.z)
		dec.rotation.y = randf_range(0.0, TAU)
		dec.scale = Vector3(randf_range(0.7, 1.4), 1.0, randf_range(0.7, 1.4))
		dec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(dec)

	var strobe_mat := StandardMaterial3D.new()
	strobe_mat.albedo_color = Color("#dc2626")
	strobe_mat.emission_enabled = true
	strobe_mat.emission = Color("#ef4444")
	strobe_mat.emission_energy_multiplier = 3.2
	strobe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st_mesh := BoxMesh.new()
	st_mesh.size = Vector3(0.18, 0.09, 0.09)
	for b_idx in mini(2, doors.size()):
		var dp: Vector3 = doors[b_idx]["cfg"]["pos"]
		var smi := MeshInstance3D.new()
		smi.mesh = st_mesh
		smi.material_override = strobe_mat.duplicate()
		smi.position = Vector3(dp.x, dp.y + 2.0, dp.z)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(smi)
		_story_beacons.append(smi)

	# Pooled single-draw-call floating dust motes centered around player
	var gq := int(GameData.save_data.get("graphics_quality", 1))
	_dust_mm = MultiMeshInstance3D.new()
	_dust_mm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 44
	var d_box := BoxMesh.new()
	d_box.size = Vector3(0.022, 0.022, 0.022)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.85, 0.90, 0.96, 0.34)
	d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_box.material = d_mat
	mm.mesh = d_box
	_dust_mm.material_override = d_mat
	_dust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mm.multimesh = mm
	_dust_mm.visible = gq >= 1
	map_geometry.add_child(_dust_mm)
	for i in 44:
		_dust_data.append({
			"off": Vector3(randf_range(-8.0, 8.0), randf_range(0.3, 3.4), randf_range(-8.0, 8.0)),
			"spd": randf_range(0.15, 0.42),
			"phase": randf_range(0.0, TAU),
		})

func _update_aaa_horror_details(dt: float) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	_atmo_time += dt
	for fl in _flicker_lights:
		var ol: OmniLight3D = fl.get("node", null)
		if is_instance_valid(ol):
			var ph := float(fl["phase"])
			var buzz := sin(_atmo_time * 27.0 + ph) * sin(_atmo_time * 9.3 + ph)
			var mult := 0.25 if buzz > 0.88 else (0.72 if buzz > 0.72 else 1.0)
			ol.light_energy = float(fl["base_energy"]) * mult
	if _shared_chalk_mat != null:
		var prox := 0.0
		if is_instance_valid(player):
			var min_d := INF
			var ppos := player.global_position
			for wb in wall_buys:
				var wn: Node3D = wb.get("node", null)
				if is_instance_valid(wn):
					min_d = minf(min_d, ppos.distance_to(wn.global_position))
			prox = clampf(1.0 - (min_d - 2.0) / 5.5, 0.0, 1.0)
		var pulse_val := 0.18 + (0.28 + 0.62 * prox) * (0.5 + 0.5 * sin(_atmo_time * 3.4))
		_shared_chalk_mat.set_shader_parameter("pulse_glow", pulse_val)
	for bi in _story_beacons.size():
		var bm := _story_beacons[bi]
		if is_instance_valid(bm) and bm.material_override is StandardMaterial3D:
			var pulse := 0.6 + 2.8 * maxf(0.0, sin(_atmo_time * 4.5 + float(bi) * 1.6))
			(bm.material_override as StandardMaterial3D).emission_energy_multiplier = pulse
	if is_instance_valid(_dust_mm) and _dust_mm.visible and is_instance_valid(player):
		var pc := player.global_position
		var mm := _dust_mm.multimesh
		for i in _dust_data.size():
			var d: Dictionary = _dust_data[i]
			var off: Vector3 = d["off"]
			off.y += float(d["spd"]) * dt
			off.x += sin(_atmo_time * 0.9 + float(d["phase"])) * 0.12 * dt
			if off.y > 3.6:
				off.y = 0.25
			d["off"] = off
			var wp := Vector3(pc.x + off.x, off.y, pc.z + off.z)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, wp))

func apply_graphics_quality() -> void:
	_apply_world_atmosphere()
	var is_web := OS.has_feature("web")
	var gq := clampi(int(GameData.save_data.get("graphics_quality", 0 if is_web else 1)), 0, 2)
	var perf_mode := (gq == 0)
	if is_instance_valid(_box_sky_beam):
		_box_sky_beam.visible = gq >= 1
	if is_instance_valid(_dust_mm):
		_dust_mm.visible = gq >= 1 and bool(GameData.save_data.get("fx_particles", true))
	# Toggle water puddle circles (off in Performance Mode, optional in Equilibrado/Qualidade)
	for pmi in _puddle_nodes:
		if is_instance_valid(pmi):
			pmi.visible = not perf_mode
	# Toggle dynamic shadows & specular/reflection glare on map lights & materials
	var seen_mats: Dictionary = {}
	for n in find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("_orig_shadow"):
			l.set_meta("_orig_shadow", l.shadow_enabled)
		l.shadow_enabled = false if perf_mode else bool(l.get_meta("_orig_shadow"))
	if is_instance_valid(map_geometry):
		for n in map_geometry.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var mats_to_tune: Array[Material] = []
			if mi.material_override != null:
				mats_to_tune.append(mi.material_override)
			if mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					var sm := mi.get_surface_override_material(si)
					if sm == null:
						sm = mi.mesh.surface_get_material(si)
					if sm != null:
						mats_to_tune.append(sm)
			for m in mats_to_tune:
				if m is StandardMaterial3D:
					var mid := m.get_instance_id()
					if seen_mats.has(mid):
						continue
					seen_mats[mid] = true
					var sm := m as StandardMaterial3D
					if sm.emission_enabled and sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
						continue
					if not sm.has_meta("_orig_spec"):
						sm.set_meta("_orig_spec", sm.specular_mode)
						sm.set_meta("_orig_rough", sm.roughness)
						sm.set_meta("_orig_metal", sm.metallic)
					if perf_mode:
						sm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
						sm.roughness = 1.0
						sm.metallic = 0.0
					else:
						sm.specular_mode = int(sm.get_meta("_orig_spec"))
						sm.roughness = float(sm.get_meta("_orig_rough"))
						sm.metallic = float(sm.get_meta("_orig_metal"))

func get_alive_teammate_node() -> Node3D:
	for rp in _remote_players.values():
		if not bool(rp.get("downed", false)) and is_instance_valid(rp.get("node")):
			return rp["node"] as Node3D
	return null

func get_nearest_alive_player_node(from_pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d2 := INF
	if is_instance_valid(player) and not bool(player.get("_is_dead")) and not bool(player.get("downed")):
		best = player
		best_d2 = from_pos.distance_squared_to(player.global_position)
	for rp in _remote_players.values():
		if not bool(rp.get("downed", false)):
			var rn: Node3D = rp.get("node") as Node3D
			if is_instance_valid(rn):
				var d2 := from_pos.distance_squared_to(rn.global_position)
				if d2 < best_d2:
					best_d2 = d2
					best = rn
	return best if best != null else player

func get_effective_ping_ms() -> int:
	if NetService.p2p_active and NetService.p2p_ping_ms > 0:
		return NetService.p2p_ping_ms
	if NetService.ws_ping_ms > 0:
		return NetService.ws_ping_ms
	if net_ping_ms > 0:
		return net_ping_ms
	return int(NetService.lobby_ping_ms)

func get_scoreboard_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var me := MarketService.get_display_name() if MarketService.is_logged_in() else "Você"
	var me_user := MarketService.get_username() if MarketService.is_logged_in() else ""
	var my_wep := str(player.current_weapon) if is_instance_valid(player) else "pistol"
	var my_pap := bool(player.pack_a_punched.get(my_wep, false)) if is_instance_valid(player) else false
	var my_ping := get_effective_ping_ms()
	var my_lvl := int(GameData.save_data.get("level", 1))
	rows.append({
		"name": "[NV %d] %s" % [my_lvl, me],
		"pts": GameData.match_points,
		"kills": GameData.match_kills,
		"downs": int(player.match_downs) if is_instance_valid(player) and "match_downs" in player else 0,
		"hs": int(player.match_headshots) if is_instance_valid(player) and "match_headshots" in player else 0,
		"revives": int(player.match_revives) if is_instance_valid(player) and "match_revives" in player else 0,
		"downed": bool(player.get("downed")) if is_instance_valid(player) else false,
		"wep": str(GameData.WEAPONS.get(my_wep, {"name": my_wep})["name"]),
		"pap": my_pap,
		"ping": my_ping,
		"self": true,
	})
	var seen := {}
	if me_user != "":
		seen[me_user] = true
	for uname in _remote_players.keys():
		var rp: Dictionary = _remote_players[uname]
		var rw := str(rp.get("wep", "pistol"))
		seen[str(uname)] = true
		var r_lvl := int(rp.get("lvl", 1))
		var r_disp := str(rp.get("display_name", uname))
		rows.append({
			"name": "[NV %d] %s" % [r_lvl, r_disp],
			"pts": int(rp.get("pts", 0)),
			"kills": int(rp.get("kills", 0)),
			"downs": int(rp.get("downs", 0)),
			"hs": int(rp.get("hs", 0)),
			"revives": int(rp.get("revives", 0)),
			"downed": bool(rp.get("downed", false)),
			"wep": str(GameData.WEAPONS.get(rw, {"name": rw})["name"]),
			"pap": false,
			"ping": int(rp.get("ping", 0)),
			"self": false,
		})
	# Include room members who have not sent a live state packet yet
	if NetService.is_multiplayer_match() and typeof(NetService.current_room.get("players")) == TYPE_ARRAY:
		for rpl in NetService.current_room["players"]:
			if typeof(rpl) != TYPE_DICTIONARY:
				continue
			var ru := str(rpl.get("username", ""))
			if ru == "" or seen.has(ru):
				continue
			seen[ru] = true
			rows.append({
				"name": str(rpl.get("display_name", ru)),
				"pts": GameData.START_POINTS,
				"kills": 0,
				"downs": 0,
				"hs": 0,
				"revives": 0,
				"downed": false,
				"wep": "1911 Pistol",
				"pap": false,
				"ping": 0,
				"self": false,
			})
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return int(a["pts"]) > int(b["pts"]))
	return rows

func has_alive_teammate() -> bool:
	for rp in _remote_players.values():
		if not bool(rp.get("downed", false)):
			return true
	return false

func _sync_multiplayer(dt: float) -> void:
	for i in range(_remote_tracers.size() - 1, -1, -1):
		var rt: Dictionary = _remote_tracers[i]
		rt["life"] -= dt
		if rt["life"] <= 0.0:
			var rmi: Node3D = rt["node"]
			if is_instance_valid(rmi):
				rmi.visible = false
			_remote_tracers.remove_at(i)

	var p_downed := bool(player.get("downed")) if is_instance_valid(player) else false
	var any_down_near := ""
	for uname in _remote_players.keys():
		var rp: Dictionary = _remote_players[uname]
		var n: Node3D = rp.get("node")
		if is_instance_valid(n):
			n.global_position = n.global_position.lerp(rp.get("target_pos", n.global_position), clampf(dt * 12.0, 0.0, 1.0))
			n.rotation.y = lerp_angle(n.rotation.y, float(rp.get("target_yaw", 0.0)), clampf(dt * 12.0, 0.0, 1.0))
			var is_d := bool(rp.get("downed", false))
			var rp_hp := int(rp.get("hp", 100))
			var rp_mhp := maxi(1, int(rp.get("max_hp", 100)))
			var rp_lvl := int(rp.get("lvl", 1))
			var rp_disp := str(rp.get("display_name", "@" + str(uname)))
			var rig := rp.get("rig", null) as Operator3PRigScript
			if is_instance_valid(rig):
				var r_vel: Vector3 = rp.get("vel", Vector3.ZERO)
				var r_pitch: float = float(rp.get("pitch", 0.0))
				var r_flags: int = int(rp.get("flags", 8))
				rig.update_pose(dt, r_vel, r_pitch, r_flags)
				var cam_dist := player.global_position.distance_to(n.global_position) if is_instance_valid(player) else 10.0
				rig.update_nametag(rp_disp, rp_lvl, rp_hp, rp_mhp, is_d, cam_dist)
			if is_d and not p_downed and is_instance_valid(player) and _dist_xz(player.global_position, n.global_position) < 3.2:
				any_down_near = str(uname)

	# Handle holding [E] for 5.0 seconds to revive a downed friend
	if any_down_near != "" and Input.is_action_pressed("interact"):
		if _revive_target != any_down_near:
			_revive_target = any_down_near
			_revive_progress = 0.0
		_revive_progress += dt
		if _revive_progress >= 5.0:
			var rev_name := _revive_target
			_revive_progress = 0.0
			_revive_target = ""
			if _remote_players.has(rev_name):
				_remote_players[rev_name]["downed"] = false
			GameData.match_points += 250
			if is_instance_valid(player) and "match_revives" in player:
				player.match_revives += 1
			AudioSynth.play_revive()
			if is_instance_valid(player):
				player.emit_signal("game_message", "VOCÊ REVIVEU @%s! (+$ 250)" % rev_name, Color("#4ade80"))
				player.emit_signal("stats_changed")
			NetService.send_ws({"op": "revive", "user": MarketService.get_username(), "target": rev_name})
	else:
		_revive_progress = maxf(0.0, _revive_progress - dt * 2.0)
		if _revive_progress <= 0.0:
			_revive_target = ""

	# Smooth 60 FPS interpolation + animations for remote zombies on Guest clients
	if not NetService.is_host():
		for zid in _remote_zombies.keys():
			var rz: CharacterBody3D = _remote_zombies[zid]
			if is_instance_valid(rz) and rz.has_meta("net_target_pos"):
				var tpos: Vector3 = rz.get_meta("net_target_pos")
				var tyaw: float = float(rz.get_meta("net_target_yaw", rz.rotation.y))
				var nst: int = int(rz.get_meta("net_state", 0))
				if rz.has_method("tick_remote_visuals"):
					rz.tick_remote_visuals(dt, tpos, tyaw, nst)
				else:
					rz.global_position = rz.global_position.lerp(tpos, clampf(dt * 16.0, 0.0, 1.0))
					rz.rotation.y = lerp_angle(rz.rotation.y, tyaw, clampf(dt * 16.0, 0.0, 1.0))

	if p_downed and NetService.is_multiplayer_match() and not has_alive_teammate() and not _remote_players.is_empty():
		player._finish_downed_death()

	if not NetService.is_multiplayer_match():
		return
	_net_send_timer -= dt
	if _net_send_timer <= 0.0 and is_instance_valid(player):
		_net_send_timer = 0.040
		var ppos := player.global_position
		var sflags := (1 if Input.is_action_pressed("sprint") else 0) \
			| (2 if float(player.get("_crouch_blend")) > 0.35 else 0) \
			| (4 if float(player.get("_ads_blend")) > 0.35 else 0) \
			| (8 if player.is_on_floor() else 0) \
			| (16 if bool(player.downed) else 0) \
			| (32 if bool(player.get("_is_dead")) else 0)
		NetService.send_ws({
			"op": "player_state",
			"user": MarketService.get_username(),
			"x": snappedf(ppos.x, 0.01), "y": snappedf(ppos.y, 0.01), "z": snappedf(ppos.z, 0.01),
			"yaw": snappedf(player.yaw, 0.01),
			"pitch": snappedf(player.pitch, 0.02),
			"vx": snappedf(player.velocity.x, 0.1),
			"vz": snappedf(player.velocity.z, 0.1),
			"flags": sflags,
			"spd": snappedf(Vector2(player.velocity.x, player.velocity.z).length(), 0.1),
			"on_floor": player.is_on_floor(),
			"wep": str(player.current_weapon),
			"skin": GameData.get_weapon_skin_id(str(player.current_weapon)),
			"downed": bool(player.downed),
			"hp": int(round(player.hp)),
			"max_hp": int(round(player.max_hp)),
			"pts": GameData.match_points,
			"kills": GameData.match_kills,
			"downs": int(player.match_downs) if "match_downs" in player else 0,
			"hs": int(player.match_headshots) if "match_headshots" in player else 0,
			"revives": int(player.match_revives) if "match_revives" in player else 0,
			"ping": get_effective_ping_ms(),
			"lvl": int(GameData.save_data.get("level", 1)),
			"display_name": MarketService.get_display_name(),
		})
	if NetService.is_host():
		_net_world_timer -= dt
		if _net_world_timer <= 0.0:
			_net_world_timer = 0.050
			var zarr: Array = []
			for z in zombies_root.get_children():
				if is_instance_valid(z) and not (z.has_method("is_dead") and z.is_dead()):
					var zp := (z as Node3D).global_position
					var zst := 1 if int(z.get("state")) == 6 else (2 if int(z.get("state")) == 4 else 0)
					zarr.append({
						"id": int(z.get_meta("net_id", 0)),
						"t": str(z.zombie_type),
						"x": snappedf(zp.x, 0.02), "y": snappedf(zp.y, 0.02), "z": snappedf(zp.z, 0.02),
						"ry": snappedf((z as Node3D).rotation.y, 0.02),
						"hp": snappedf(z.hp, 1.0),
						"st": zst,
					})
			NetService.send_ws({
				"op": "world_state",
				"user": MarketService.get_username(),
				"round": GameData.match_round,
				"rem": maxi(0, zarr.size() + spawn_queue.size()),
				"total": maxi(1, round_total),
				"zones": unlocked_zones,
				"zombies": zarr,
			})

func _on_net_peer_state(uname: String, st: Dictionary) -> void:
	if uname == "" or uname == MarketService.get_username():
		return
	var now_rx := Time.get_ticks_msec()
	if _last_rx_tick_ms > 0:
		net_ping_ms = clampi(now_rx - _last_rx_tick_ms, 1, 999)
	_last_rx_tick_ms = now_rx
	var pos := Vector3(float(st.get("x", 0.0)), float(st.get("y", 0.0)), float(st.get("z", 0.0)))
	var yaw := float(st.get("yaw", 0.0))
	if not _remote_players.has(uname):
		var rp_node := Node3D.new()
		rp_node.name = "Remote_" + uname
		rp_node.set_meta("remote_username", uname)
		rp_node.position = pos
		var sq_idx := (_remote_players.size() + 1) % 4
		var rig := Operator3PRigScript.new()
		rig.name = "Operator3PRig"
		rig.setup(sq_idx, 1, true)
		rp_node.add_child(rig)
		var init_lvl := int(st.get("lvl", 1))
		var init_name := str(st.get("display_name", "@" + uname))
		add_child(rp_node)
		rp_node.reset_physics_interpolation()
		_remote_players[uname] = {
			"node": rp_node, "rig": rig, "wep_sig": "",
			"target_pos": pos, "target_yaw": yaw, "pitch": 0.0, "vel": Vector3.ZERO, "flags": 8,
			"spd": 0.0, "on_floor": true, "downed": false, "hp": 100, "max_hp": 100, "wep": "pistol", "skin": "standard", "lvl": init_lvl, "display_name": init_name,
		}
	var rp: Dictionary = _remote_players[uname]
	rp["target_pos"] = pos
	rp["target_yaw"] = yaw
	rp["pitch"] = float(st.get("pitch", 0.0))
	rp["vel"] = Vector3(float(st.get("vx", 0.0)), 0.0, float(st.get("vz", 0.0)))
	var on_flr_v := bool(st.get("on_floor", true))
	var downed_v := bool(st.get("downed", false))
	rp["flags"] = int(st.get("flags", (8 if on_flr_v else 0) | (16 if downed_v else 0)))
	rp["spd"] = float(st.get("spd", 0.0))
	rp["on_floor"] = on_flr_v
	rp["downed"] = downed_v
	rp["hp"] = int(st.get("hp", rp.get("hp", 100)))
	rp["max_hp"] = maxi(1, int(st.get("max_hp", rp.get("max_hp", 100))))
	var new_wep := str(st.get("wep", "pistol"))
	var new_skin := str(st.get("skin", "standard"))
	rp["wep"] = new_wep
	rp["skin"] = new_skin
	var wsig := "%s|%s" % [new_wep, new_skin]
	if str(rp.get("wep_sig", "")) != wsig:
		rp["wep_sig"] = wsig
		var rig_r := rp.get("rig", null) as Operator3PRigScript
		if is_instance_valid(rig_r):
			rig_r.set_weapon(new_wep, new_skin, 1)
	rp["pts"] = int(st.get("pts", rp.get("pts", 0)))
	rp["kills"] = int(st.get("kills", rp.get("kills", 0)))
	rp["downs"] = int(st.get("downs", rp.get("downs", 0)))
	rp["hs"] = int(st.get("hs", rp.get("hs", 0)))
	rp["revives"] = int(st.get("revives", rp.get("revives", 0)))
	rp["ping"] = int(st.get("ping", rp.get("ping", 0)))
	rp["lvl"] = int(st.get("lvl", rp.get("lvl", 1)))
	if str(st.get("display_name", "")) != "":
		rp["display_name"] = str(st.get("display_name"))

func _style_remote_avatar(root: Node) -> void:
	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color("#344038")
	suit_mat.roughness = 0.72
	suit_mat.metallic = 0.12
	var gear_mat := StandardMaterial3D.new()
	gear_mat.albedo_color = Color("#1b222c")
	gear_mat.roughness = 0.45
	gear_mat.metallic = 0.35
	_apply_remote_suit_recursive(root, suit_mat, gear_mat)

func _apply_remote_suit_recursive(n: Node, suit_mat: StandardMaterial3D, gear_mat: StandardMaterial3D) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, gear_mat if s > 0 else suit_mat)
	for c in n.get_children():
		_apply_remote_suit_recursive(c, suit_mat, gear_mat)

func _find_skeleton_recursive(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var sk := _find_skeleton_recursive(c)
		if sk != null:
			return sk
	return null

func _rebuild_remote_weapon(rp: Dictionary, wep_id: String, skin_id: String) -> void:
	var mount: Node3D = rp.get("wep_mount", null)
	if not is_instance_valid(mount):
		return
	for c in mount.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.queue_free()
	var len_m := float(GameData.WEAPONS.get(wep_id, {}).get("length", 0.72))
	var holder := Node3D.new()
	Preview3DService.populate_weapon_node(holder, wep_id, skin_id, len_m)
	holder.position = Vector3(0.0, -0.02, -len_m * 0.24)
	mount.add_child(holder)

func _disable_node_shadows(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_node_shadows(c)

func _on_net_peer_shot(uname: String, data: Dictionary) -> void:
	if uname == MarketService.get_username():
		return
	if _remote_players.has(uname):
		var rp_s: Dictionary = _remote_players[uname]
		var rig_s := rp_s.get("rig", null) as Operator3PRigScript
		if is_instance_valid(rig_s):
			rig_s.trigger_fire()
	var f_arr: Array = data.get("from", [0, 1.4, 0])
	var t_arr: Array = data.get("to", f_arr)
	var fpos := Vector3(float(f_arr[0]), float(f_arr[1]), float(f_arr[2]))
	var tpos := Vector3(float(t_arr[0]), float(t_arr[1]), float(t_arr[2]))
	var wep_id := str(data.get("wep", "rifle"))
	var wtype := str(GameData.WEAPONS.get(wep_id, {}).get("type", "rifle"))
	var sfx_id := "shot_pistol" if wtype == "pistol" else ("shot_shotgun" if wtype == "shotgun" else ("shot_sniper" if wtype == "sniper" else "shot_rifle"))
	AudioSynth.play_3d(sfx_id, fpos, 34.0, 0.06, 40)
	var span := tpos - fpos
	var dist := span.length()
	if dist > 0.25:
		if _remote_tracer_pool.is_empty():
			var bm := BoxMesh.new()
			bm.size = Vector3(0.025, 0.025, 1.0)
			for _ti in 10:
				var tm := MeshInstance3D.new()
				tm.mesh = bm
				var tmat := StandardMaterial3D.new()
				tmat.albedo_color = Color("#fb923c")
				tmat.emission_enabled = true
				tmat.emission = Color("#fb923c")
				tmat.emission_energy_multiplier = 3.2
				tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				tm.material_override = tmat
				tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tm.visible = false
				add_child(tm)
				_remote_tracer_pool.append(tm)
		var tr_mi: MeshInstance3D = _remote_tracer_pool[_remote_tracer_idx]
		_remote_tracer_idx = (_remote_tracer_idx + 1) % _remote_tracer_pool.size()
		var tcol := Color(str(data.get("col", "#fb923c")))
		if tr_mi.material_override is StandardMaterial3D:
			var sm := tr_mi.material_override as StandardMaterial3D
			sm.albedo_color = tcol
			sm.emission = tcol
		var mid := (fpos + tpos) * 0.5
		tr_mi.global_position = mid
		tr_mi.look_at(tpos, Vector3.UP if absf(span.normalized().y) < 0.96 else Vector3.RIGHT)
		tr_mi.scale = Vector3(1.0, 1.0, minf(dist, 55.0))
		tr_mi.visible = true
		_remote_tracers.append({"node": tr_mi, "life": 0.065})

func _on_net_revive(target_user: String, reviver: String) -> void:
	if target_user == MarketService.get_username() and is_instance_valid(player) and player.has_method("revive_from_downed"):
		player.revive_from_downed()
		player.emit_signal("game_message", "@%s TE REVIVEU!" % reviver, Color("#4ade80"))
	elif _remote_players.has(target_user):
		_remote_players[target_user]["downed"] = false

func _on_net_zombie_died(z_id: int, _pos: Vector3) -> void:
	if NetService.is_host():
		return
	var zn: CharacterBody3D = _remote_zombies.get(z_id, null)
	if is_instance_valid(zn):
		if zn.has_method("trigger_remote_death"):
			zn.trigger_remote_death()
		else:
			zn.queue_free()
	_remote_zombies.erase(z_id)

func _on_net_player_damage(target_user: String, dmg: float, from_pos: Vector3) -> void:
	if target_user == MarketService.get_username() and is_instance_valid(player) and player.has_method("take_player_damage"):
		player.take_player_damage(clampf(dmg, 1.0, 150.0), from_pos)

func _on_net_powerup(pid: String, _by_user: String) -> void:
	if pid != "":
		_activate_powerup(pid, true)

var _last_net_rem: int = -1

func _on_net_world_state(st: Dictionary) -> void:
	if NetService.is_host():
		return
	var rnum := int(st.get("round", GameData.match_round))
	var zlist: Array = st.get("zombies", [])
	var rem_n := int(st.get("rem", zlist.size()))
	var tot_n := maxi(1, int(st.get("total", maxi(rem_n, 1))))
	if rnum != GameData.match_round or rem_n != _last_net_rem:
		GameData.match_round = rnum
		_last_net_rem = rem_n
		round_total = tot_n
		emit_signal("round_changed", rnum, rem_n, tot_n)
		if is_instance_valid(player):
			player.emit_signal("stats_changed")
	var zones: Dictionary = st.get("zones", {})
	for zk in zones.keys():
		if bool(zones[zk]) and not bool(unlocked_zones.get(zk, false)):
			_unlock_zone_local(str(zk))
	var seen_ids := {}
	for zd in zlist:
		var zid := int(zd.get("id", 0))
		if zid <= 0:
			continue
		seen_ids[zid] = true
		var zpos := Vector3(float(zd.get("x", 0.0)), float(zd.get("y", 0.0)), float(zd.get("z", 0.0)))
		var zry := float(zd.get("ry", 0.0))
		var zst := int(zd.get("st", 0))
		var znode: CharacterBody3D = _remote_zombies.get(zid, null)
		if not is_instance_valid(znode):
			znode = ZOMBIE_SCENE.instantiate()
			znode.set_meta("net_id", zid)
			znode.set_meta("is_remote_zombie", true)
			zombies_root.add_child(znode)
			znode.setup(str(zd.get("t", "normal")), GameData.match_round, player)
			znode.set_physics_process(false)
			znode.global_position = zpos
			znode.rotation.y = zry
			znode.reset_physics_interpolation()
			_remote_zombies[zid] = znode
		if znode.has_method("is_dead") and znode.is_dead():
			continue
		znode.set_meta("net_target_pos", zpos)
		znode.set_meta("net_target_yaw", zry)
		znode.set_meta("net_state", zst)
		znode.hp = minf(znode.hp, float(zd.get("hp", znode.hp)))
	for old_id in _remote_zombies.keys():
		if not seen_ids.has(old_id):
			var oz: Node = _remote_zombies[old_id]
			if is_instance_valid(oz):
				if oz.has_method("trigger_remote_death"):
					oz.trigger_remote_death()
				else:
					oz.queue_free()
			_remote_zombies.erase(old_id)

func _unlock_zone_local(zone_name: String) -> void:
	unlocked_zones[zone_name] = true
	for d in doors:
		if str(d["cfg"]["zone"]) == zone_name and not bool(d["opened"]):
			d["opened"] = true
			if is_instance_valid(d["node"]):
				d["node"].queue_free()

func _on_net_door_buy(zone_name: String) -> void:
	if not bool(unlocked_zones.get(zone_name, false)):
		_unlock_zone_local(zone_name)

func _on_net_zombie_hit(z_idx: int, dmg: float, is_head: bool, effect: String, wep_id: String, _attacker_name: String) -> void:
	var max_d := 999999.0 if float(active_powerups.get("insta_kill", 0.0)) > 0.0 else 25000.0
	var safe_dmg := clampf(dmg, 0.0, max_d)
	for z in zombies_root.get_children():
		if is_instance_valid(z) and int(z.get_meta("net_id", -1)) == z_idx and z.has_method("apply_damage"):
			z.apply_damage(safe_dmg, is_head, effect, null, wep_id)
			break

# ─── DUSKLINE AAA SYSTEMS: EXPLOSIVE BARRELS, WATER PUDDLES & AUTOMATED SENTRY TURRET ───

func is_in_water_puddle(pos: Vector3) -> bool:
	if int(GameData.save_data.get("graphics_quality", 0 if OS.has_feature("web") else 1)) == 0:
		return false
	if pos.y > 0.45:
		return false
	for p in _water_puddles:
		var dx := (pos.x - float(p["x"])) / maxf(0.2, float(p["rx"]))
		var dz := (pos.z - float(p["z"])) / maxf(0.2, float(p["rz"]))
		if dx * dx + dz * dz <= 1.0:
			return true
	return false

var _shared_barrel_mat: StandardMaterial3D = null

func _spawn_explosive_barrels(positions: Array[Vector3]) -> void:
	var b_sc: PackedScene = ResourceLoader.load("res://assets/models/maps/depot9/depot9_barrel.glb") as PackedScene if ResourceLoader.exists("res://assets/models/maps/depot9/depot9_barrel.glb") else null
	if _shared_barrel_mat == null:
		_shared_barrel_mat = StandardMaterial3D.new()
		var bt := ResourceLoader.load("res://assets/maps/depot9/tex/p/Barrel_01/Barrel_01_explosive_diff_1k.webp") if ResourceLoader.exists("res://assets/maps/depot9/tex/p/Barrel_01/Barrel_01_explosive_diff_1k.webp") else null
		if bt is Texture2D:
			_shared_barrel_mat.albedo_texture = bt
			_shared_barrel_mat.albedo_color = Color.WHITE
		else:
			_shared_barrel_mat.albedo_color = Color("#dc2626")
		_shared_barrel_mat.metallic = 0.45
		_shared_barrel_mat.roughness = 0.48
		if OS.has_feature("web"):
			_shared_barrel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			_shared_barrel_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for idx in positions.size():
		var bp := positions[idx]
		var root := Node3D.new()
		root.name = "ExplosiveBarrel_%d" % idx
		root.position = bp
		if b_sc != null:
			var inst := b_sc.instantiate()
			_apply_barrel_mat(inst, _shared_barrel_mat)
			root.add_child(inst)
		else:
			var bmi := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.28
			cy.bottom_radius = 0.28
			cy.height = 0.88
			bmi.mesh = cy
			bmi.material_override = _shared_barrel_mat
			bmi.position.y = 0.44
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(bmi)
		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.34
		sh.height = 0.94
		cs.shape = sh
		cs.position.y = 0.47
		area.add_child(cs)
		root.add_child(area)
		interactables_root.add_child(root)
		var entry := {"node": root, "area": area, "pos": bp, "alive": true, "ignited": false, "fuse": 0.0, "attacker": null}
		area.set_meta("explosive_barrel", entry)
		_explosive_barrels.append(entry)

func _apply_barrel_mat(n: Node, mat: StandardMaterial3D) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat
	for ch in n.get_children():
		_apply_barrel_mat(ch, mat)

func hit_explosive_barrel(entry: Dictionary, attacker: Node = null) -> void:
	if not bool(entry.get("alive", false)) or bool(entry.get("ignited", false)):
		return
	entry["ignited"] = true
	entry["fuse"] = 0.16
	entry["attacker"] = attacker if attacker != null else player
	var bn: Node3D = entry.get("node", null)
	if is_instance_valid(bn):
		AudioSynth.play_barrel_ignite(bn.global_position)

func _update_explosive_barrels(dt: float) -> void:
	for entry in _explosive_barrels:
		if bool(entry.get("alive", false)) and bool(entry.get("ignited", false)):
			entry["fuse"] = float(entry["fuse"]) - dt
			if float(entry["fuse"]) <= 0.0:
				entry["alive"] = false
				entry["ignited"] = false
				var bn: Node3D = entry.get("node", null)
				var ar: Area3D = entry.get("area", null)
				if is_instance_valid(bn):
					bn.visible = false
				if is_instance_valid(ar):
					ar.collision_layer = 0
				var bpos: Vector3 = entry["pos"]
				trigger_explosion(bpos + Vector3(0.0, 0.5, 0.0), 7.8, 680.0, entry.get("attacker", player))
				# Chain-ignite any nearby explosive barrels within 6.5m!
				for other in _explosive_barrels:
					if other != entry and bool(other.get("alive", false)) and not bool(other.get("ignited", false)):
						if (other["pos"] as Vector3).distance_to(bpos) <= 6.5:
							hit_explosive_barrel(other, entry.get("attacker", player))

func _respawn_explosive_barrels() -> void:
	for entry in _explosive_barrels:
		if not bool(entry.get("alive", false)):
			entry["alive"] = true
			entry["ignited"] = false
			entry["fuse"] = 0.0
			var bn: Node3D = entry.get("node", null)
			var ar: Area3D = entry.get("area", null)
			if is_instance_valid(bn):
				bn.visible = true
			if is_instance_valid(ar):
				ar.collision_layer = 8

func _make_dusk_machine_mat(tint: Color, metal: float = 0.74, rough: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough
	var alb := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/albedo.webp")
	if alb is Texture2D:
		m.albedo_texture = alb
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(1.15, 1.15, 1.15)
	var nrm := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/normal.webp")
	if nrm is Texture2D:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.90
	var arm := ResourceLoader.load("res://assets/maps/depot9/tex/rusty_painted_metal/arm.webp")
	if arm is Texture2D:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return m

func _setup_sentry_turret_pad(pos: Vector3, yaw: float) -> void:
	if is_instance_valid(interactables_root) and interactables_root.get_node_or_null("SentryTurretPad") != null:
		return
	var root := Node3D.new()
	root.name = "SentryTurretPad"
	root.position = pos
	root.rotation.y = yaw
	var base_mat := _make_dusk_machine_mat(Color("#222a34"), 0.78, 0.38)
	var trim_mat := _make_dusk_machine_mat(Color("#364150"), 0.85, 0.32)
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color("#7ef4ff")
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color("#22d3ee")
	cyan_mat.emission_energy_multiplier = 3.2
	cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Duskline 3-Leg Splayed Tactical Tripod + Rubber Footpads + Clamps
	for li in 3:
		var ang := float(li) * (TAU / 3.0) + PI / 6.0
		var leg_piv := Node3D.new()
		leg_piv.rotation.y = ang
		root.add_child(leg_piv)
		var leg := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.085, 0.085, 0.72)
		leg.mesh = lbm
		leg.material_override = base_mat
		leg.position = Vector3(0.0, 0.19, 0.34)
		leg.rotation_degrees.x = 28.0
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leg_piv.add_child(leg)
		var clamp_m := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.115, 0.11, 0.10)
		clamp_m.mesh = cbm
		clamp_m.material_override = trim_mat
		clamp_m.position = Vector3(0.0, 0.16, 0.42)
		clamp_m.rotation_degrees.x = 28.0
		clamp_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leg_piv.add_child(clamp_m)
		var pad := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = 0.09
		pcm.bottom_radius = 0.115
		pcm.height = 0.045
		pcm.radial_segments = 10
		pad.mesh = pcm
		pad.material_override = trim_mat
		pad.position = Vector3(0.0, 0.022, 0.62)
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leg_piv.add_child(pad)

	# Central Armored Pedestal + Telescoping Column + 3 Glowing Cyan LED Rings
	var hub := MeshInstance3D.new()
	var hcm := CylinderMesh.new()
	hcm.top_radius = 0.16
	hcm.bottom_radius = 0.22
	hcm.height = 0.38
	hcm.radial_segments = 12
	hub.mesh = hcm
	hub.material_override = base_mat
	hub.position.y = 0.40
	hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hub)
	var col := MeshInstance3D.new()
	var ccm := CylinderMesh.new()
	ccm.top_radius = 0.105
	ccm.bottom_radius = 0.125
	ccm.height = 0.44
	ccm.radial_segments = 12
	col.mesh = ccm
	col.material_override = trim_mat
	col.position.y = 0.76
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(col)
	for ring_spec in [[0.32, 0.215], [0.58, 0.165], [0.96, 0.235]]:
		var rmi := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = float(ring_spec[1]) - 0.022
		rtm.outer_radius = float(ring_spec[1])
		rtm.rings = 16
		rtm.ring_segments = 8
		rmi.mesh = rtm
		rmi.material_override = cyan_mat
		rmi.position.y = float(ring_spec[0])
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rmi)

	# Armored Duskline Swivel Turret Head + 3 Glowing Cyan Rear Cells + Whip Antenna + Twin Barrels
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.14, 0.0)
	var body_mi := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.46, 0.30, 0.56)
	body_mi.mesh = bbm
	body_mi.material_override = base_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(body_mi)
	var top_plate := MeshInstance3D.new()
	var tpbm := BoxMesh.new()
	tpbm.size = Vector3(0.40, 0.08, 0.48)
	top_plate.mesh = tpbm
	top_plate.material_override = trim_mat
	top_plate.position = Vector3(0.0, 0.18, -0.02)
	top_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(top_plate)
	# 3 Glowing Cyan Power Cells mounted on rear rack
	for ci in [-1, 0, 1]:
		var cell_case := MeshInstance3D.new()
		var ccbm := BoxMesh.new()
		ccbm.size = Vector3(0.085, 0.22, 0.11)
		cell_case.mesh = ccbm
		cell_case.material_override = trim_mat
		cell_case.position = Vector3(float(ci) * 0.115, 0.02, 0.32)
		cell_case.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(cell_case)
		var cell_glow := MeshInstance3D.new()
		var cgbm := BoxMesh.new()
		cgbm.size = Vector3(0.055, 0.15, 0.03)
		cell_glow.mesh = cgbm
		cell_glow.material_override = cyan_mat
		cell_glow.position = Vector3(float(ci) * 0.115, 0.00, 0.37)
		cell_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(cell_glow)
	# Angled Whip Antenna with Glowing Cyan Beacon Tip
	var ant := MeshInstance3D.new()
	var acm := CylinderMesh.new()
	acm.top_radius = 0.010
	acm.bottom_radius = 0.018
	acm.height = 0.62
	acm.radial_segments = 6
	ant.mesh = acm
	ant.material_override = trim_mat
	ant.position = Vector3(0.22, 0.38, 0.22)
	ant.rotation_degrees = Vector3(-12.0, 0.0, -14.0)
	ant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(ant)
	var ant_tip := MeshInstance3D.new()
	var asm := SphereMesh.new()
	asm.radius = 0.028
	asm.height = 0.056
	ant_tip.mesh = asm
	ant_tip.material_override = cyan_mat
	ant_tip.position = Vector3(0.30, 0.68, 0.28)
	ant_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(ant_tip)
	# Twin Barrels + Muzzle Shroud
	for bx in [-0.095, 0.095]:
		var bar := MeshInstance3D.new()
		var bcy := CylinderMesh.new()
		bcy.top_radius = 0.028
		bcy.bottom_radius = 0.034
		bcy.height = 0.72
		bcy.radial_segments = 10
		bar.mesh = bcy
		bar.material_override = trim_mat
		bar.rotation_degrees.x = 90.0
		bar.position = Vector3(bx, -0.02, -0.52)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(bar)
	var eye := MeshInstance3D.new()
	var esm := BoxMesh.new()
	esm.size = Vector3(0.14, 0.07, 0.06)
	eye.mesh = esm
	eye.material_override = cyan_mat
	eye.position = Vector3(0.0, 0.08, -0.29)
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(eye)
	var laser := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.022, 0.022, 1.0)
	laser.mesh = lbm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color("#22d3ee")
	lmat.emission_enabled = true
	lmat.emission = Color("#22d3ee")
	lmat.emission_energy_multiplier = 3.8
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laser.material_override = lmat
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser.visible = false
	head.add_child(laser)
	root.add_child(head)
	var lbl := _make_world_label("ESTAÇÃO DE DEFESAS\n[E] SENTINELA $1400 • LANÇADOR $3000", Vector3(0.0, 1.88, 0.0), Color("#38e8ff"))
	lbl.font_size = 26
	root.add_child(lbl)
	interactables_root.add_child(root)
	_sentry_turret = {
		"node": root, "head": head, "laser": laser, "label": lbl, "eye_mat": cyan_mat,
		"active": false, "timer": 0.0, "fire_cd": 0.0, "owner": null,
	}

func is_placing_defense() -> bool:
	return _place_kind != "" and is_instance_valid(_place_ghost)

func rotate_defense_placement() -> void:
	_place_yaw_off = wrapf(_place_yaw_off + PI * 0.25, -PI, PI)

func cancel_defense_placement() -> void:
	_place_kind = ""
	if is_instance_valid(_place_ghost):
		_place_ghost.queue_free()
	_place_ghost = null
	_place_valid = false

func get_defense_cost(kind: String) -> int:
	return 3000 if kind == "launcher" else 1400

func start_defense_placement(kind: String, p: CharacterBody3D) -> void:
	cancel_defense_placement()
	if _deployed_defenses.size() >= 3:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "LIMITE MÁXIMO DE 3 DEFESAS ATIVAS NO MAPA!", Color("#f87171"))
		return
	var cost := get_defense_cost(kind)
	if GameData.match_points < cost:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ %d)" % cost, Color("#f87171"))
		return
	_place_kind = kind
	_place_yaw_off = 0.0
	_place_ghost = _build_defense_unit(kind, true)["node"]
	add_child(_place_ghost)
	AudioSynth.play_turret_event("mach_unfold", p.global_position)
	p.emit_signal("game_message", "POSICIONE NO CHÃO: [CLIQUE ESQ] COLOCAR • [R] GIRAR • [CLIQUE DIR] CANCELAR", Color("#38e8ff"))

func confirm_defense_placement(p: CharacterBody3D) -> void:
	if not is_placing_defense():
		return
	if not _place_valid:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "LOCAL INVÁLIDO — APONTE PARA O CHÃO LIVRE", Color("#f87171"))
		return
	var cost := get_defense_cost(_place_kind)
	if GameData.match_points < cost:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "DINHEIRO INSUFICIENTE ($ %d)" % cost, Color("#f87171"))
		cancel_defense_placement()
		return
	GameData.match_points -= cost
	var d_pos := _place_ghost.global_position
	var d_yaw := _place_ghost.rotation.y
	var kind := _place_kind
	cancel_defense_placement()
	var unit := _build_defense_unit(kind, false)
	var unode: Node3D = unit["node"]
	unode.position = d_pos
	unode.rotation.y = d_yaw
	interactables_root.add_child(unode)
	unit["owner"] = p
	unit["timer"] = 90.0
	unit["fire_cd"] = 0.35
	_deployed_defenses.append(unit)
	AudioSynth.play_purchase(true)
	AudioSynth.play_turret_event("mach_drop", d_pos)
	AudioSynth.play_turret_event("mach_wake", d_pos)
	var dname := "LANÇADOR MK I" if kind == "launcher" else "TORRETA SENTINELA MK I"
	p.emit_signal("game_message", "%s POSICIONADA (90s)!" % dname, Color("#38e8ff") if kind == "sentry" else Color("#fb923c"))
	p.emit_signal("stats_changed")

func repair_all_defenses(p: CharacterBody3D) -> void:
	if _deployed_defenses.is_empty():
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "NENHUMA DEFESA POSICIONADA PARA REPARAR", Color("#fbbf24"))
		return
	var cost := 500
	if GameData.match_points < cost:
		AudioSynth.play_purchase(false)
		p.emit_signal("game_message", "PRECISA DE $ 500 PARA REPARAR DEFESAS", Color("#f87171"))
		return
	GameData.match_points -= cost
	for d in _deployed_defenses:
		d["timer"] = minf(120.0, float(d.get("timer", 0.0)) + 60.0)
	AudioSynth.play_purchase(true)
	AudioSynth.play_turret_event("mach_lock", p.global_position)
	p.emit_signal("game_message", "TODAS AS DEFESAS REPARADAS (+60s)!", Color("#22c55e"))
	p.emit_signal("stats_changed")

func _build_defense_unit(kind: String, is_holo: bool) -> Dictionary:
	var root := Node3D.new()
	root.name = ("Holo_" if is_holo else "Def_") + kind
	var is_launcher := (kind == "launcher")
	var accent_col := Color("#fb923c") if is_launcher else Color("#38e8ff")
	var base_mat: StandardMaterial3D
	var trim_mat: StandardMaterial3D
	var led_mat: StandardMaterial3D
	if is_holo:
		_place_holo_mat = StandardMaterial3D.new()
		_place_holo_mat.albedo_color = Color(0.22, 0.90, 1.0, 0.42)
		_place_holo_mat.emission_enabled = true
		_place_holo_mat.emission = Color("#38e8ff")
		_place_holo_mat.emission_energy_multiplier = 1.8
		_place_holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_place_holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		base_mat = _place_holo_mat
		trim_mat = _place_holo_mat
		led_mat = _place_holo_mat
	else:
		base_mat = _make_dusk_machine_mat(Color("#222a34"), 0.78, 0.38)
		trim_mat = _make_dusk_machine_mat(Color("#364150"), 0.85, 0.32)
		led_mat = StandardMaterial3D.new()
		led_mat.albedo_color = accent_col
		led_mat.emission_enabled = true
		led_mat.emission = accent_col
		led_mat.emission_energy_multiplier = 3.2
		led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for li in 3:
		var ang := float(li) * (TAU / 3.0) + PI / 6.0
		var lp := Node3D.new()
		lp.rotation.y = ang
		root.add_child(lp)
		var leg := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.08, 0.08, 0.68)
		leg.mesh = lbm
		leg.material_override = base_mat
		leg.position = Vector3(0.0, 0.18, 0.32)
		leg.rotation_degrees.x = 28.0
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lp.add_child(leg)
		var pad := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = 0.085
		pcm.bottom_radius = 0.11
		pcm.height = 0.04
		pcm.radial_segments = 10
		pad.mesh = pcm
		pad.material_override = trim_mat
		pad.position = Vector3(0.0, 0.02, 0.58)
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lp.add_child(pad)

	var col := MeshInstance3D.new()
	var ccm := CylinderMesh.new()
	ccm.top_radius = 0.11
	ccm.bottom_radius = 0.19
	ccm.height = 0.74
	ccm.radial_segments = 12
	col.mesh = ccm
	col.material_override = base_mat
	col.position.y = 0.56
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(col)
	for ring_spec in [[0.30, 0.205], [0.58, 0.16], [0.94, 0.225]]:
		var rmi := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = float(ring_spec[1]) - 0.020
		rtm.outer_radius = float(ring_spec[1])
		rtm.rings = 14
		rtm.ring_segments = 8
		rmi.mesh = rtm
		rmi.material_override = led_mat
		rmi.position.y = float(ring_spec[0])
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rmi)

	var head := Node3D.new()
	head.position = Vector3(0.0, 1.12, 0.0)
	var body_mi := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.46, 0.30, 0.54)
	body_mi.mesh = bbm
	body_mi.material_override = base_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(body_mi)
	if is_launcher:
		for px in [-0.30, 0.30]:
			var pod := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.20, 0.24, 0.52)
			pod.mesh = pbm
			pod.material_override = trim_mat
			pod.position = Vector3(px, 0.04, -0.06)
			pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(pod)
			var face := MeshInstance3D.new()
			var fbm := BoxMesh.new()
			fbm.size = Vector3(0.14, 0.16, 0.04)
			face.mesh = fbm
			face.material_override = led_mat
			face.position = Vector3(px, 0.04, -0.33)
			face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(face)
	else:
		for bx in [-0.09, 0.09]:
			var bar := MeshInstance3D.new()
			var bcy := CylinderMesh.new()
			bcy.top_radius = 0.026
			bcy.bottom_radius = 0.032
			bcy.height = 0.70
			bcy.radial_segments = 10
			bar.mesh = bcy
			bar.material_override = trim_mat
			bar.rotation_degrees.x = 90.0
			bar.position = Vector3(bx, -0.02, -0.50)
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(bar)
	var laser := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.024, 0.024, 1.0)
	laser.mesh = lbm
	laser.material_override = led_mat
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser.visible = false
	head.add_child(laser)
	root.add_child(head)

	if is_holo:
		# Duskline base ring + 100-degree cyan firing-arc floor fan
		var ring_mi := MeshInstance3D.new()
		var ring_tm := TorusMesh.new()
		ring_tm.inner_radius = 0.64
		ring_tm.outer_radius = 0.69
		ring_tm.rings = 24
		ring_tm.ring_segments = 6
		ring_mi.mesh = ring_tm
		ring_mi.material_override = _place_holo_mat
		ring_mi.position.y = 0.04
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring_mi)
		_place_cone_mat = StandardMaterial3D.new()
		_place_cone_mat.albedo_color = Color(0.18, 0.85, 1.0, 0.22)
		_place_cone_mat.emission_enabled = true
		_place_cone_mat.emission = Color("#38e8ff")
		_place_cone_mat.emission_energy_multiplier = 1.1
		_place_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_place_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_place_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var arc_r := 7.5
		var segs := 14
		var half_a := deg_to_rad(52.0)
		for si in segs:
			var a0 := lerpf(-half_a, half_a, float(si) / float(segs))
			var a1 := lerpf(-half_a, half_a, float(si + 1) / float(segs))
			st.add_vertex(Vector3(0.0, 0.04, 0.0))
			st.add_vertex(Vector3(sin(a0) * arc_r, 0.04, -cos(a0) * arc_r))
			st.add_vertex(Vector3(sin(a1) * arc_r, 0.04, -cos(a1) * arc_r))
		var fan_mi := MeshInstance3D.new()
		fan_mi.mesh = st.commit()
		fan_mi.material_override = _place_cone_mat
		fan_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fan_mi)
		return {"node": root, "kind": kind}

	var lbl := _make_world_label("%s\n90s" % ("LANÇADOR MK I" if is_launcher else "SENTINELA MK I"), Vector3(0.0, 1.85, 0.0), accent_col)
	lbl.font_size = 24
	root.add_child(lbl)
	return {"node": root, "head": head, "laser": laser, "label": lbl, "kind": kind, "timer": 90.0, "fire_cd": 0.35, "owner": null}

func _update_defense_placement() -> void:
	if not is_placing_defense() or not is_instance_valid(player) or not is_instance_valid(player.camera):
		return
	var cam: Camera3D = player.camera as Camera3D
	if cam == null:
		return
	var orig: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var hit_pos := player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 3.5
	hit_pos.y = player.global_position.y
	var ok := false
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(orig, orig + fwd * 10.0, 1, [player.get_rid()])
		var h := space.intersect_ray(q)
		if not h.is_empty():
			var hp: Vector3 = h["position"]
			var hn: Vector3 = h["normal"]
			if hn.y > 0.72 and hp.distance_to(player.global_position) >= 1.6 and hp.distance_to(player.global_position) <= 9.5:
				hit_pos = hp
				ok = true
	_place_valid = ok
	_place_ghost.global_position = hit_pos
	_place_ghost.rotation.y = float(player.yaw) + _place_yaw_off
	if _place_holo_mat != null:
		var hc := Color("#38e8ff") if ok else Color("#ef4444")
		_place_holo_mat.albedo_color = Color(hc.r, hc.g, hc.b, 0.42)
		_place_holo_mat.emission = hc
	if _place_cone_mat != null:
		var cc := Color("#38e8ff") if ok else Color("#ef4444")
		_place_cone_mat.albedo_color = Color(cc.r, cc.g, cc.b, 0.22)
		_place_cone_mat.emission = cc

func _activate_sentry_turret(_p: CharacterBody3D) -> void:
	emit_signal("defense_wheel_requested")

func _update_sentry_turret(dt: float) -> void:
	_update_defense_placement()
	var di := _deployed_defenses.size() - 1
	while di >= 0:
		var d: Dictionary = _deployed_defenses[di]
		var sn: Node3D = d.get("node", null)
		var head: Node3D = d.get("head", null)
		var laser: MeshInstance3D = d.get("laser", null)
		var lbl: Label3D = d.get("label", null)
		if not is_instance_valid(sn) or not is_instance_valid(head):
			_deployed_defenses.remove_at(di)
			di -= 1
			continue
		d["timer"] = float(d["timer"]) - dt
		if float(d["timer"]) <= 0.0:
			AudioSynth.play_turret_event("mach_die", sn.global_position)
			sn.queue_free()
			_deployed_defenses.remove_at(di)
			di -= 1
			continue
		var is_l := str(d.get("kind", "sentry")) == "launcher"
		if is_instance_valid(lbl):
			lbl.text = "%s\n%ds" % ["LANÇADOR MK I" if is_l else "SENTINELA MK I", int(ceil(float(d["timer"])))]
		var best_z: CharacterBody3D = null
		var best_d := 30.0 if is_l else 26.0
		var hpos := head.global_position
		for z in zombies_root.get_children():
			if is_instance_valid(z) and z is CharacterBody3D and not (z.has_method("is_dead") and z.is_dead()):
				var zd := hpos.distance_to((z as Node3D).global_position + Vector3(0.0, 1.1, 0.0))
				if zd < best_d:
					best_d = zd
					best_z = z as CharacterBody3D
		if best_z != null:
			var tpos := best_z.global_position + Vector3(0.0, 1.15, 0.0)
			var to_t := tpos - hpos
			var target_yaw := atan2(-to_t.x, -to_t.z) - sn.rotation.y
			head.rotation.y = lerp_angle(head.rotation.y, target_yaw, clampf(dt * 12.0, 0.0, 1.0))
			if is_instance_valid(laser):
				laser.visible = true
				laser.position = Vector3(0.0, 0.0, -best_d * 0.5)
				laser.scale = Vector3(1.0, 1.0, best_d)
			d["fire_cd"] = float(d["fire_cd"]) - dt
			if float(d["fire_cd"]) <= 0.0:
				var owner_n: Node = d.get("owner", player)
				if is_l:
					d["fire_cd"] = 1.35
					AudioSynth.play_explosion()
					trigger_explosion(tpos, 4.2, 185.0, owner_n)
				else:
					d["fire_cd"] = 0.125
					AudioSynth.play_turret_fire(hpos)
					var dmg := 999999.0 if float(active_powerups.get("insta_kill", 0.0)) > 0.0 else 52.0
					var killed: bool = best_z.apply_damage(dmg, false, "normal", owner_n, "rifle")
					if NetService.is_multiplayer_match() and not NetService.is_host():
						NetService.send_ws({
							"op": "hit_zombie",
							"user": MarketService.get_username(),
							"z_idx": int(best_z.get_meta("net_id", -1)),
							"dmg": dmg,
							"is_head": false,
							"effect": "normal",
							"wep_id": "rifle",
						})
					if is_instance_valid(owner_n) and owner_n.has_method("award_combat_event"):
						owner_n.award_combat_event(int(round(dmg)), killed, false, "rifle", tpos, true)
		else:
			head.rotation.y += dt * 0.85
			if is_instance_valid(laser):
				laser.visible = false
		di -= 1
	if _sentry_turret.is_empty() or not bool(_sentry_turret.get("active", false)):
		return
	var sn: Node3D = _sentry_turret.get("node", null)
	var head: Node3D = _sentry_turret.get("head", null)
	var laser: MeshInstance3D = _sentry_turret.get("laser", null)
	var lbl: Label3D = _sentry_turret.get("label", null)
	if not is_instance_valid(sn) or not is_instance_valid(head):
		return
	_sentry_turret["timer"] = float(_sentry_turret["timer"]) - dt
	if float(_sentry_turret["timer"]) <= 0.0:
		_sentry_turret["active"] = false
		if is_instance_valid(laser):
			laser.visible = false
		if is_instance_valid(lbl):
			lbl.text = "TORRETA SENTINELA\n[E] ATIVAR • $ 2500"
			lbl.modulate = Color("#f59e0b")
		AudioSynth.play_turret_event("mach_die", sn.global_position)
		return
	if is_instance_valid(lbl):
		lbl.text = "TORRETA ATIVA • %ds" % int(ceil(float(_sentry_turret["timer"])))
		lbl.modulate = Color("#22c55e")
	var best_z: CharacterBody3D = null
	var best_d := 28.0
	var hpos := head.global_position
	for z in zombies_root.get_children():
		if is_instance_valid(z) and z is CharacterBody3D and not (z.has_method("is_dead") and z.is_dead()):
			var d := hpos.distance_to((z as Node3D).global_position + Vector3(0.0, 1.1, 0.0))
			if d < best_d:
				best_d = d
				best_z = z as CharacterBody3D
	if best_z != null:
		var tpos := best_z.global_position + Vector3(0.0, 1.15, 0.0)
		var to_t := tpos - hpos
		var target_yaw := atan2(-to_t.x, -to_t.z) - sn.rotation.y
		head.rotation.y = lerp_angle(head.rotation.y, target_yaw, clampf(dt * 12.0, 0.0, 1.0))
		if is_instance_valid(laser):
			laser.visible = true
			laser.position = Vector3(0.0, 0.0, -best_d * 0.5)
			laser.scale = Vector3(1.0, 1.0, best_d)
		_sentry_turret["fire_cd"] = float(_sentry_turret["fire_cd"]) - dt
		if float(_sentry_turret["fire_cd"]) <= 0.0:
			_sentry_turret["fire_cd"] = 0.125
			AudioSynth.play_turret_fire(hpos)
			var dmg := 999999.0 if float(active_powerups.get("insta_kill", 0.0)) > 0.0 else 52.0
			var owner_n: Node = _sentry_turret.get("owner", player)
			var killed: bool = best_z.apply_damage(dmg, false, "normal", owner_n, "rifle")
			if NetService.is_multiplayer_match() and not NetService.is_host():
				NetService.send_ws({
					"op": "hit_zombie",
					"user": MarketService.get_username(),
					"z_idx": int(best_z.get_meta("net_id", -1)),
					"dmg": dmg,
					"is_head": false,
					"effect": "normal",
					"wep_id": "rifle",
				})
			if is_instance_valid(owner_n) and owner_n.has_method("award_combat_event"):
				owner_n.award_combat_event(int(round(dmg)), killed, false, "rifle", tpos, true)
	else:
		head.rotation.y += dt * 0.85
		if is_instance_valid(laser):
			laser.visible = false

func _spawn_water_puddles(puddles: Array) -> void:
	_water_puddles.clear()
	_puddle_nodes.clear()
	if puddles.is_empty():
		return
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.10, 0.13, 0.17, 0.56)
	puddle_mat.metallic = 0.65
	puddle_mat.roughness = 0.06
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pud_cyl := CylinderMesh.new()
	pud_cyl.top_radius = 1.0
	pud_cyl.bottom_radius = 1.0
	pud_cyl.height = 0.012
	pud_cyl.radial_segments = 18
	for p_raw in puddles:
		var pa: Array = p_raw
		if pa.size() >= 5:
			var px := float(pa[0])
			var pz := float(pa[1])
			var rx := float(pa[2])
			var rz := float(pa[3])
			var ry := float(pa[4])
			_water_puddles.append({"x": px, "z": pz, "rx": rx, "rz": rz})
			var pmi := MeshInstance3D.new()
			pmi.mesh = pud_cyl
			pmi.material_override = puddle_mat
			pmi.position = Vector3(px, 0.014, pz)
			pmi.rotation.y = ry
			pmi.scale = Vector3(rx, 1.0, rz)
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pmi.set_meta("_is_puddle", true)
			pmi.visible = int(GameData.save_data.get("graphics_quality", 0 if OS.has_feature("web") else 1)) >= 1
			map_geometry.add_child(pmi)
			_puddle_nodes.append(pmi)

func _spawn_duskline_workbench(pos: Vector3, rot_y: float) -> void:
	var glb_path := "res://assets/models/maps/depot9/depot9_station.glb"
	if not ResourceLoader.exists(glb_path):
		return
	var st_sc := ResourceLoader.load(glb_path)
	if not (st_sc is PackedScene):
		return
	var st_inst := (st_sc as PackedScene).instantiate() as Node3D
	st_inst.name = "DusklineWorkbench"
	st_inst.position = pos
	st_inst.rotation.y = rot_y
	var s_mat := StandardMaterial3D.new()
	var sa := ResourceLoader.load("res://assets/models/maps/depot9/shop_albedo.webp")
	if sa is Texture2D:
		s_mat.albedo_texture = sa
	if not OS.has_feature("web"):
		var sn := ResourceLoader.load("res://assets/models/maps/depot9/shop_normal.webp")
		if sn is Texture2D:
			s_mat.normal_enabled = true
			s_mat.normal_texture = sn
		var sarm := ResourceLoader.load("res://assets/models/maps/depot9/shop_arm.webp")
		if sarm is Texture2D:
			s_mat.roughness_texture = sarm
			s_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			s_mat.metallic_texture = sarm
			s_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	s_mat.roughness = 0.72
	s_mat.metallic = 0.35
	_apply_mat_recursive_wb(st_inst, s_mat)
	map_geometry.add_child(st_inst)

func _apply_mat_recursive_wb(n: Node, mat: StandardMaterial3D) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, mat)
	for ch in n.get_children():
		_apply_mat_recursive_wb(ch, mat)
