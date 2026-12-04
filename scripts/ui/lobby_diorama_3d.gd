class_name LobbyDiorama3D
extends SubViewportContainer

const ZOMBIE_MODEL_PATH := "res://assets/models/zombies/zombie_realistic.glb"
const HERO_MODEL_PATH := "res://assets/models/characters/UAL1_Standard.glb"
const TEX_METAL := "res://assets/textures/pbr/metal_grate.png"
const TEX_CONCRETE := "res://assets/textures/pbr/concrete_wall.png"

const MAP_THEMES := {
	"hospital": {
		"accent": Color("#06b6d4"),
		"beacon": Color("#ef4444"),
		"ambient": Color("#1b3a46"),
		"fog": Color("#0b242c"),
		"key": Color("#c8f3ff"),
		"cam_offset": Vector3(-0.24, 0.28, 2.34),
		"look_offset": Vector3(0.42, -0.02, -1.65),
	},
	"escola": {
		"accent": Color("#f59e0b"),
		"beacon": Color("#dc2626"),
		"ambient": Color("#382b18"),
		"fog": Color("#1c150c"),
		"key": Color("#ffe2b2"),
		"cam_offset": Vector3(-0.18, 0.32, 2.40),
		"look_offset": Vector3(0.38, -0.04, -1.55),
	},
	"tacos": {
		"accent": Color("#f59e0b"),
		"beacon": Color("#ef4444"),
		"ambient": Color("#3b2618"),
		"fog": Color("#1d130d"),
		"key": Color("#ffc278"),
		"cam_offset": Vector3(-0.28, 0.26, 2.30),
		"look_offset": Vector3(0.44, -0.01, -1.75),
	},
	"metro": {
		"accent": Color("#3b82f6"),
		"beacon": Color("#f59e0b"),
		"ambient": Color("#1b2b4a"),
		"fog": Color("#0d1730"),
		"key": Color("#ffda9e"),
		"cam_offset": Vector3(-0.20, 0.25, 2.38),
		"look_offset": Vector3(0.40, -0.03, -1.80),
	},
}

var _vp: SubViewport = null
var _world: Node3D = null
var _cam: Camera3D = null
var _env: Environment = null
var _key_spot: SpotLight3D = null
var _accent_omni: OmniLight3D = null
var _bench_fill_omni: OmniLight3D = null
var _beacon_omni: OmniLight3D = null
var _blueprint_mat: StandardMaterial3D = null
var _visor_mat: StandardMaterial3D = null
var _hero_root: Node3D = null
var _hero_anim: AnimationPlayer = null
var _hero_ual_skel: Skeleton3D = null
var _hero_dusk_skel: Skeleton3D = null
var _hero_weapon_mount: Node3D = null
var _embers_mm: MultiMeshInstance3D = null
var _ember_data: Array[Dictionary] = []
var _zombies: Array[Node3D] = []

var _hero_wep_type: String = "pistol"
var _time: float = 0.0
var _base_cam_pos: Vector3 = Vector3(-0.24, 0.30, 2.38)
var _base_look_pos: Vector3 = Vector3(0.42, -0.02, -1.65)
var _parallax_cur: Vector2 = Vector2.ZERO
var _last_weapon_sig: String = ""
var _theme_tween: Tween = null
var _active: bool = true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Always stretch SubViewport edge-to-edge (zero black bars in browser); use stretch_shrink=2 on Web for 4x faster GPU fillrate
	stretch = true
	stretch_shrink = 2 if OS.has_feature("web") else 1
	_build_viewport()
	set_map_theme(GameData.selected_map_id, true)
	refresh_equipped_weapon()

func _sync_vp_size() -> void:
	# Handled automatically by SubViewportContainer.stretch = true + stretch_shrink
	pass

func set_active(on: bool) -> void:
	_active = on
	visible = on
	set_process(on)
	if is_instance_valid(_vp):
		if DisplayServer.get_name() == "headless" or not on:
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(_hero_anim):
		_hero_anim.active = on and DisplayServer.get_name() != "headless"

func _build_viewport() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.size = Vector2i(854, 480) if OS.has_feature("web") else Vector2i(1280, 720)
	var gq := clampi(int(GameData.save_data.get("graphics_quality", 1)), 0, 2)
	_vp.msaa_3d = Viewport.MSAA_2X if (gq >= 2 and not OS.has_feature("web")) else Viewport.MSAA_DISABLED
	_vp.scaling_3d_scale = 0.85 if OS.has_feature("web") else 1.0
	_vp.positional_shadow_atlas_size = 0 if OS.has_feature("web") else 1024
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name() == "headless" else SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	_world = Node3D.new()
	_vp.add_child(_world)

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.032, 0.042, 0.060, 1.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.28, 0.34, 0.44, 1.0)
	_env.ambient_light_energy = 0.52
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.10
	_env.glow_enabled = not OS.has_feature("web")
	_env.glow_intensity = 0.68
	_env.glow_bloom = 0.18
	_env.glow_hdr_threshold = 0.85
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 1.10
	_env.fog_enabled = true
	_env.fog_light_color = Color("#122430")
	_env.fog_light_energy = 1.0
	_env.fog_density = 0.042
	var we := WorldEnvironment.new()
	we.environment = _env
	_world.add_child(we)

	var dir_l := DirectionalLight3D.new()
	dir_l.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
	dir_l.light_color = Color("#d8e6f5")
	dir_l.light_energy = 0.85
	_world.add_child(dir_l)

	_key_spot = SpotLight3D.new()
	_key_spot.position = Vector3(1.58, 2.02, 0.15)
	_key_spot.rotation_degrees = Vector3(-62.0, -12.0, 0.0)
	_key_spot.light_color = Color("#c8f3ff")
	_key_spot.light_energy = 5.0
	_key_spot.spot_range = 7.0
	_key_spot.spot_angle = 48.0
	_key_spot.spot_attenuation = 1.10
	_world.add_child(_key_spot)

	_bench_fill_omni = OmniLight3D.new()
	_bench_fill_omni.position = Vector3(1.05, 0.55, 0.65)
	_bench_fill_omni.light_color = Color("#e8f4ff")
	_bench_fill_omni.light_energy = 1.35
	_bench_fill_omni.omni_range = 4.8
	_world.add_child(_bench_fill_omni)

	_accent_omni = OmniLight3D.new()
	_accent_omni.position = Vector3(1.35, 1.35, -2.35)
	_accent_omni.light_color = Color("#06b6d4")
	_accent_omni.light_energy = 8.2
	_accent_omni.omni_range = 10.5
	_world.add_child(_accent_omni)

	_beacon_omni = OmniLight3D.new()
	_beacon_omni.position = Vector3(1.15, 1.05, -5.8)
	_beacon_omni.light_color = Color("#ef4444")
	_beacon_omni.light_energy = 4.6
	_beacon_omni.omni_range = 8.5
	_world.add_child(_beacon_omni)

	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 44.0
	_cam.near = 0.06
	_cam.position = _base_cam_pos
	_world.add_child(_cam)
	_cam.look_at(_base_look_pos, Vector3.UP)

	_build_bunker_architecture()
	_build_workbench()
	_build_embers_field()
	if DisplayServer.get_name() == "headless":
		_build_hero_operator()
		_build_zombie_silhouettes()
	else:
		# Defer heavy 3D character/zombie GLB loading across frames so Main Menu opens INSTANTLY on Web
		call_deferred("_build_diorama_models_async")

func _build_diorama_models_async() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(_world):
		return
	_build_hero_operator()
	refresh_equipped_weapon()
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(_world):
		return
	_build_zombie_silhouettes()

func _make_pbr_mat(col: Color, tex_path: String = "", rough: float = 0.65, metal: float = 0.25, uv_scale: float = 1.0, em_col: Color = Color.BLACK, em_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var tx := ResourceLoader.load(tex_path) as Texture2D
		if tx != null:
			m.albedo_texture = tx
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * uv_scale
	if em_energy > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_energy
	return m

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_bunker_architecture() -> void:
	var conc_mat := _make_pbr_mat(Color("#2a313b"), TEX_CONCRETE, 0.84, 0.06, 0.45)
	var steel_mat := _make_pbr_mat(Color("#2d3542"), TEX_METAL, 0.50, 0.26, 0.9)

	# Bunker Floor, Ceiling & Corridor Walls
	_add_box(_world, Vector3(14.0, 0.2, 16.0), Vector3(0.5, -1.15, -3.5), Vector3.ZERO, steel_mat)
	_add_box(_world, Vector3(14.0, 0.25, 16.0), Vector3(0.5, 2.55, -3.5), Vector3.ZERO, conc_mat)
	_add_box(_world, Vector3(0.4, 3.8, 16.0), Vector3(-2.6, 0.7, -3.5), Vector3.ZERO, conc_mat)
	_add_box(_world, Vector3(0.4, 3.8, 16.0), Vector3(3.6, 0.7, -3.5), Vector3.ZERO, conc_mat)
	_add_box(_world, Vector3(6.6, 3.8, 0.5), Vector3(0.5, 0.7, -8.5), Vector3.ZERO, conc_mat)

	# Structural Steel Ribs & Conduit Pipes
	for z_rib: float in [-1.2, -3.4, -5.6]:
		_add_box(_world, Vector3(0.26, 3.7, 0.26), Vector3(-2.25, 0.7, z_rib), Vector3.ZERO, steel_mat)
		_add_box(_world, Vector3(0.26, 3.7, 0.26), Vector3(3.25, 0.7, z_rib), Vector3.ZERO, steel_mat)
		_add_box(_world, Vector3(5.8, 0.24, 0.26), Vector3(0.5, 2.38, z_rib), Vector3.ZERO, steel_mat)

	# Security Gate Bars separating foreground bunker from zombie corridor
	for x_bar: float in [-0.75, -0.25, 0.25, 0.75, 1.25, 1.75, 2.25, 2.75]:
		_add_box(_world, Vector3(0.04, 3.4, 0.04), Vector3(x_bar, 0.65, -2.95), Vector3.ZERO, steel_mat)
	_add_box(_world, Vector3(4.2, 0.08, 0.08), Vector3(1.0, -1.04, -2.95), Vector3.ZERO, steel_mat)

	# Overhead Industrial Spotlight Housing & Soft Volumetric Beam Cone
	_add_box(_world, Vector3(0.42, 0.14, 0.18), Vector3(1.16, 2.02, 0.28), Vector3(0.0, -8.0, 0.0), steel_mat)
	var cone_mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 1.32
	cone.height = 2.45
	cone_mi.mesh = cone
	cone_mi.position = Vector3(1.18, 0.80, 0.02)
	cone_mi.rotation_degrees = Vector3(-14.0, 0.0, -2.0)
	var cone_mat := StandardMaterial3D.new()
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.albedo_color = Color(1.0, 0.78, 0.48, 0.04)
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_mi.material_override = cone_mat
	cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(cone_mi)

func _build_workbench() -> void:
	var bench := Node3D.new()
	bench.position = Vector3(0.18, -0.36, -1.16)
	bench.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	_world.add_child(bench)

	var desk_mat := _make_pbr_mat(Color("#323a46"), TEX_METAL, 0.44, 0.24, 1.4)
	var pad_mat := _make_pbr_mat(Color("#181d25"), "", 0.85, 0.06)
	var orange_mat := _make_pbr_mat(Color("#ff5500"), "", 0.35, 0.25, 1.0, Color("#ff5500"), 1.0)
	var ammo_mat := _make_pbr_mat(Color("#27382b"), "", 0.62, 0.22)
	_blueprint_mat = _make_pbr_mat(Color("#0e2b45"), "", 0.35, 0.15, 1.0, Color("#22d3ee"), 0.85)

	# Compact tactical workbench beside the Hero Operator with glowing tablet & ammo case
	_add_box(bench, Vector3(1.38, 0.08, 0.74), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, desk_mat)
	_add_box(bench, Vector3(1.38, 0.018, 0.02), Vector3(0.0, 0.025, 0.375), Vector3.ZERO, orange_mat)
	_add_box(bench, Vector3(0.86, 0.016, 0.48), Vector3(-0.16, 0.048, 0.02), Vector3.ZERO, pad_mat)
	_add_box(bench, Vector3(0.09, 0.76, 0.09), Vector3(-0.58, -0.40, 0.26), Vector3.ZERO, desk_mat)
	_add_box(bench, Vector3(0.09, 0.76, 0.09), Vector3(0.58, -0.40, 0.26), Vector3.ZERO, desk_mat)
	_add_box(bench, Vector3(0.09, 0.76, 0.09), Vector3(-0.58, -0.40, -0.26), Vector3.ZERO, desk_mat)
	_add_box(bench, Vector3(0.09, 0.76, 0.09), Vector3(0.58, -0.40, -0.26), Vector3.ZERO, desk_mat)

	# Ammo Crate & Glowing Tactical Blueprint Tablet
	_add_box(bench, Vector3(0.32, 0.16, 0.20), Vector3(-0.34, 0.125, -0.02), Vector3(0.0, -14.0, 0.0), ammo_mat)
	_add_box(bench, Vector3(0.32, 0.025, 0.20), Vector3(-0.34, 0.215, -0.02), Vector3(0.0, -14.0, 0.0), orange_mat)
	_add_box(bench, Vector3(0.38, 0.02, 0.26), Vector3(0.28, 0.055, 0.08), Vector3(-8.0, -18.0, 0.0), _blueprint_mat)

func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes(c, out)

func _attach_bone_part(sk: Skeleton3D, bone_name: String, sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, shape_kind: String = "box", scale_vec: Vector3 = Vector3.ONE) -> void:
	if sk.find_bone(bone_name) < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone_name
	sk.add_child(ba)
	var mi := MeshInstance3D.new()
	if shape_kind == "cyl":
		var cm := CylinderMesh.new()
		cm.top_radius = sz.x * 0.92
		cm.bottom_radius = sz.x
		cm.height = sz.y
		cm.radial_segments = 12
		mi.mesh = cm
	elif shape_kind == "sphere":
		var sm := SphereMesh.new()
		sm.radius = sz.x
		sm.height = sz.y
		sm.radial_segments = 16
		sm.rings = 10
		mi.mesh = sm
	else:
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ba.add_child(mi)

func _build_hero_operator() -> void:
	if not ResourceLoader.exists(HERO_MODEL_PATH):
		return
	var hero_res := ResourceLoader.load(HERO_MODEL_PATH) as PackedScene
	if hero_res == null:
		return
	var inst := hero_res.instantiate() as Node3D
	if inst == null:
		return
	_hero_root = inst
	# Stand Hero Operator cleanly on bunker floor in crisp 3/4 tactical silhouette toward camera
	_hero_root.position = Vector3(1.38, -1.05, -0.68)
	_hero_root.rotation_degrees = Vector3(0.0, -56.0, 0.0)
	_world.add_child(_hero_root)

	var suit_mat := _make_pbr_mat(Color("#1e2621"), "", 0.78, 0.12)
	var gear_mat := _make_pbr_mat(Color("#121720"), "", 0.38, 0.42)
	var armor_mat := _make_pbr_mat(Color("#161d26"), TEX_METAL, 0.46, 0.38, 1.8)
	_visor_mat = _make_pbr_mat(Color("#0a2e38"), "", 0.18, 0.65, 1.0, Color("#22d3ee"), 1.15)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_hero_root, meshes)
	var dusk_op_path := "res://assets/models/characters/duskline_operator.glb"
	var has_dusk_op := ResourceLoader.exists(dusk_op_path)
	for m in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if has_dusk_op:
			m.visible = false
			continue
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, gear_mat if s > 0 else suit_mat)
	if has_dusk_op:
		var dop_sc := ResourceLoader.load(dusk_op_path) as PackedScene
		if dop_sc != null:
			var dop := dop_sc.instantiate() as Node3D
			dop.name = "DusklineHeroOperator"
			dop.rotation.y = PI
			var dmat := StandardMaterial3D.new()
			var da := ResourceLoader.load("res://assets/models/characters/duskline_soldier_albedo.webp")
			if da is Texture2D:
				dmat.albedo_texture = da
			var dn := ResourceLoader.load("res://assets/models/characters/duskline_soldier_normal.webp")
			if dn is Texture2D:
				dmat.normal_enabled = true
				dmat.normal_texture = dn
			var do_t := ResourceLoader.load("res://assets/models/characters/duskline_soldier_orm.webp")
			if do_t is Texture2D:
				dmat.ao_enabled = true
				dmat.ao_texture = do_t
				dmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				dmat.roughness_texture = do_t
				dmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				dmat.metallic_texture = do_t
				dmat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			dmat.albedo_color = Color.WHITE
			dmat.ao_light_affect = 0.85
			dmat.roughness = 0.78
			dmat.metallic = 0.08
			var dms: Array[MeshInstance3D] = []
			_collect_meshes(dop, dms)
			for dm in dms:
				dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				dm.material_override = dmat
			_hero_root.add_child(dop)
			_hero_dusk_skel = _find_skeleton(dop)

	_hero_anim = _find_anim_player(_hero_root)
	if _hero_anim != null:
		for aname: String in ["Idle", "Pistol_Idle"]:
			if _hero_anim.has_animation(aname):
				_hero_anim.get_animation(aname).loop_mode = Animation.LOOP_LINEAR
		_hero_anim.speed_scale = 0.78
		_hero_anim.active = DisplayServer.get_name() != "headless"
		for pref: String in ["Pistol_Idle", "Idle"]:
			if _hero_anim.has_animation(pref):
				_hero_anim.play(pref)
				_hero_anim.advance(0.05)
				break

	_hero_ual_skel = _find_skeleton(_hero_root)
	var sk := _hero_ual_skel
	if sk != null:
		if not has_dusk_op:
			# Form-fitting Tactical Domed Helmet + Sleek NVG Visor + Plate Carrier & Rounded Pauldrons
			_attach_bone_part(sk, "Head", Vector3(0.126, 0.23, 0.126), Vector3(0.0, 0.150, -0.008), Vector3(-8.0, 0.0, 0.0), armor_mat, "sphere", Vector3(1.0, 0.98, 1.12))
			_attach_bone_part(sk, "Head", Vector3(0.115, 0.028, 0.036), Vector3(0.0, 0.095, 0.092), Vector3(4.0, 0.0, 0.0), _visor_mat)
			_attach_bone_part(sk, "spine_03", Vector3(0.255, 0.22, 0.215), Vector3(0.0, 0.045, 0.014), Vector3.ZERO, armor_mat)
			_attach_bone_part(sk, "spine_03", Vector3(0.19, 0.075, 0.042), Vector3(0.0, -0.025, 0.120), Vector3.ZERO, gear_mat)
			_attach_bone_part(sk, "upperarm_r", Vector3(0.066, 0.095, 0.066), Vector3(0.0, 0.055, 0.0), Vector3.ZERO, armor_mat, "cyl")
			_attach_bone_part(sk, "upperarm_l", Vector3(0.066, 0.095, 0.066), Vector3(0.0, 0.055, 0.0), Vector3.ZERO, armor_mat, "cyl")
		var wep_sk := _hero_dusk_skel if is_instance_valid(_hero_dusk_skel) else sk
		if wep_sk.find_bone("hand_r") >= 0:
			var att := BoneAttachment3D.new()
			att.name = "HeroRightHand"
			att.bone_name = "hand_r"
			wep_sk.add_child(att)
			_hero_weapon_mount = Node3D.new()
			# Exact basis mapping: Weapon(+X_right, +Y_up, -Z_barrel) -> Hand(-X, -Z_up, +Y_fingers)
			_hero_weapon_mount.position = Vector3(0.0, 0.040, 0.005)
			_hero_weapon_mount.transform.basis = Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, -1.0, 0.0))
			att.add_child(_hero_weapon_mount)
		if is_instance_valid(_hero_dusk_skel):
			Preview3DService.FPS_SCRIPT.sync_duskline_from_ual(sk, _hero_dusk_skel, true, 0.0, 0.0, 0.0, _hero_wep_type, true, 0.0)

func _build_zombie_silhouettes() -> void:
	if not ResourceLoader.exists(ZOMBIE_MODEL_PATH):
		return
	var z_res := ResourceLoader.load(ZOMBIE_MODEL_PATH) as PackedScene
	if z_res == null:
		return
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#ff8800")
	eye_mat.emission_enabled = true
	eye_mat.emission = Color("#ff6a00")
	eye_mat.emission_energy_multiplier = 6.2
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var specs := [
		{"pos": Vector3(0.42, -1.04, -4.55), "yaw": 14.0, "scale": 1.04, "seek": 0.45, "anim": "Walk_InPlace"},
		{"pos": Vector3(1.82, -1.04, -5.85), "yaw": -18.0, "scale": 1.12, "seek": 0.40, "anim": "Attack"},
	]
	for sp: Dictionary in specs:
		var inst := z_res.instantiate() as Node3D
		if inst == null:
			continue
		inst.position = sp["pos"]
		inst.rotation_degrees = Vector3(0.0, float(sp["yaw"]), 0.0)
		inst.scale = Vector3.ONE * float(sp["scale"])
		_world.add_child(inst)
		_zombies.append(inst)

		# Play shambling outstretched-arm pose cleanly
		var ap := _find_anim_player(inst)
		if ap != null:
			var pref := str(sp.get("anim", "Walk_InPlace"))
			var anim_name := pref if ap.has_animation(pref) else ""
			if anim_name == "":
				for an: StringName in ap.get_animation_list():
					var low := String(an).to_lower()
					if "walk" in low and "inplace" in low and not ("walk1" in low):
						anim_name = String(an)
						break
			if anim_name != "":
				var anim := ap.get_animation(anim_name)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
				ap.active = true
				ap.speed_scale = 0.42
				ap.play(anim_name)
				if anim and anim.length > 0.1:
					ap.seek(fmod(float(sp["seek"]), anim.length), true)

		# Attach glowing orange-amber zombie eyes directly on REye/LEye bones compensating full ancestor scale
		var skel := _find_skeleton(inst)
		if skel != null:
			var anc_s := 1.0
			var cur_p: Node = skel
			while cur_p != null and cur_p != inst:
				if cur_p is Node3D:
					anc_s *= maxf(0.001, absf((cur_p as Node3D).scale.x))
				cur_p = cur_p.get_parent()
			var inv_s := 1.0 / maxf(0.001, anc_s)
			var eye_bones: Array[String] = []
			for bi in skel.get_bone_count():
				var bname := skel.get_bone_name(bi)
				var low := bname.to_lower()
				if "eye" in low and not "lid" in low:
					eye_bones.append(bname)
			for eb_name in eye_bones.slice(0, 2):
				var ba := BoneAttachment3D.new()
				ba.bone_name = eb_name
				skel.add_child(ba)
				var em_mount := Node3D.new()
				em_mount.scale = Vector3.ONE * inv_s
				em_mount.position = Vector3(0.0, 5.1, 0.0)
				ba.add_child(em_mount)
				var em := MeshInstance3D.new()
				var sph := SphereMesh.new()
				sph.radius = 0.025
				sph.height = 0.050
				sph.radial_segments = 8
				sph.rings = 4
				em.mesh = sph
				em.material_override = eye_mat
				em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				em_mount.add_child(em)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _build_embers_field() -> void:
	_embers_mm = MultiMeshInstance3D.new()
	_embers_mm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 36
	var box := BoxMesh.new()
	box.size = Vector3(0.018, 0.024, 0.018)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color("#ff7b1a")
	emat.emission_enabled = true
	emat.emission = Color("#ff5500")
	emat.emission_energy_multiplier = 3.6
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = emat
	mm.mesh = box
	_embers_mm.material_override = emat
	_embers_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_embers_mm.multimesh = mm
	_world.add_child(_embers_mm)

	for i in 36:
		_ember_data.append({
			"pos": Vector3(randf_range(-1.6, 2.8), randf_range(-1.0, 2.0), randf_range(-6.2, 1.2)),
			"spd": randf_range(0.22, 0.58),
			"phase": randf_range(0.0, TAU),
			"sc": randf_range(0.65, 1.45),
		})

func refresh_equipped_weapon(preferred_weapon: String = "") -> void:
	if not is_instance_valid(_hero_weapon_mount):
		return
	var wid := preferred_weapon
	if wid == "" or not GameData.WEAPONS.has(wid):
		wid = GameData.get_equipped_weapon()
	if not GameData.WEAPONS.has(wid):
		wid = "pistol"
	var sid := GameData.get_weapon_skin_id(wid)
	var sig := "%s|%s" % [wid, sid]
	if sig == _last_weapon_sig:
		return
	_last_weapon_sig = sig
	for c in _hero_weapon_mount.get_children():
		_hero_weapon_mount.remove_child(c)
		c.queue_free()
	var mount_offset := Node3D.new()
	var w_type := str(GameData.WEAPONS.get(wid, {}).get("type", "rifle"))
	_hero_wep_type = w_type
	var len_m := float(GameData.WEAPONS.get(wid, {}).get("length", 0.72))
	if w_type == "pistol":
		mount_offset.position = Vector3(0.0, 0.042, -0.035)
		mount_offset.rotation_degrees = Vector3.ZERO
	else:
		# Grip aligned inside hand_r while barrel points straight forward in combat stance
		mount_offset.position = Vector3(0.0, 0.042, -len_m * 0.14)
		mount_offset.rotation_degrees = Vector3.ZERO
	_hero_weapon_mount.add_child(mount_offset)
	var w_holder := Node3D.new()
	mount_offset.add_child(w_holder)
	Preview3DService.populate_weapon_node(w_holder, wid, sid, len_m)

func set_map_theme(map_id: String, instant: bool = false) -> void:
	var th: Dictionary = MAP_THEMES.get(map_id, MAP_THEMES["hospital"])
	var accent: Color = th["accent"]
	var beacon: Color = th["beacon"]
	var amb_col: Color = th["ambient"]
	var fog_col: Color = th["fog"]
	var key_col: Color = th["key"]
	var cam_t: Vector3 = th["cam_offset"]
	var look_t: Vector3 = th["look_offset"]
	if is_instance_valid(_blueprint_mat):
		_blueprint_mat.emission = accent
	if is_instance_valid(_visor_mat):
		_visor_mat.emission = accent.lightened(0.20)
	if instant or DisplayServer.get_name() == "headless":
		if is_instance_valid(_accent_omni):
			_accent_omni.light_color = accent
		if is_instance_valid(_beacon_omni):
			_beacon_omni.light_color = beacon
		if is_instance_valid(_key_spot):
			_key_spot.light_color = key_col
		if _env != null:
			_env.fog_light_color = fog_col
			_env.ambient_light_color = amb_col
			_env.background_color = fog_col
		_base_cam_pos = cam_t
		_base_look_pos = look_t
		return
	if _theme_tween != null and _theme_tween.is_running():
		_theme_tween.kill()
	_theme_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_theme_tween.tween_property(_accent_omni, "light_color", accent, 0.45)
	_theme_tween.tween_property(_beacon_omni, "light_color", beacon, 0.45)
	_theme_tween.tween_property(_key_spot, "light_color", key_col, 0.45)
	_theme_tween.tween_property(_env, "fog_light_color", fog_col, 0.45)
	_theme_tween.tween_property(_env, "ambient_light_color", amb_col, 0.45)
	_theme_tween.tween_property(_env, "background_color", fog_col, 0.45)
	_theme_tween.tween_property(self, "_base_cam_pos", cam_t, 0.45)
	_theme_tween.tween_property(self, "_base_look_pos", look_t, 0.45)

func _process(delta: float) -> void:
	if not _active or DisplayServer.get_name() == "headless":
		return
	_time += delta
	# Subtle overhead lamp flicker + emergency beacon pulse
	if is_instance_valid(_key_spot):
		var flick := 1.0 - (0.14 if sin(_time * 23.0) * sin(_time * 7.3) > 0.86 else 0.0)
		_key_spot.light_energy = 5.0 * flick
	if is_instance_valid(_beacon_omni):
		_beacon_omni.light_energy = 3.2 + 1.4 * sin(_time * 2.2)

	# Subtle hero operator idle stance sway beside the tactical workbench
	if is_instance_valid(_hero_root):
		_hero_root.rotation_degrees.y = -56.0 + sin(_time * 0.55) * 4.5
	if is_instance_valid(_hero_ual_skel) and is_instance_valid(_hero_dusk_skel):
		Preview3DService.FPS_SCRIPT.sync_duskline_from_ual(_hero_ual_skel, _hero_dusk_skel, true, 0.0, _time, 0.0, _hero_wep_type, true, 0.0)

	# Camera breathing + smooth mouse parallax
	var vp := get_viewport()
	if vp != null and is_instance_valid(_cam):
		var vs := vp.get_visible_rect().size
		if vs.x > 1.0 and vs.y > 1.0:
			var mp := vp.get_mouse_position() / vs - Vector2(0.5, 0.5)
			var clamped := Vector2(clampf(mp.x, -0.5, 0.5), clampf(mp.y, -0.5, 0.5))
			_parallax_cur = _parallax_cur.lerp(clamped, clampf(delta * 4.5, 0.0, 1.0))
		var breath := Vector3(sin(_time * 0.72) * 0.018, cos(_time * 0.94) * 0.014, 0.0)
		var para := Vector3(_parallax_cur.x * 0.14, -_parallax_cur.y * 0.09, 0.0)
		_cam.position = _base_cam_pos + breath + para
		_cam.look_at(_base_look_pos + Vector3(_parallax_cur.x * 0.06, -_parallax_cur.y * 0.04, 0.0), Vector3.UP)

	# Single-draw-call rising ember particles
	if is_instance_valid(_embers_mm) and _embers_mm.multimesh != null:
		var mm := _embers_mm.multimesh
		for i in _ember_data.size():
			var d: Dictionary = _ember_data[i]
			var p: Vector3 = d["pos"]
			p.y += float(d["spd"]) * delta
			p.x += sin(_time * 1.4 + float(d["phase"])) * 0.08 * delta
			if p.y > 2.25:
				p.y = -1.05
				p.x = randf_range(-1.5, 2.8)
			d["pos"] = p
			var s_mul: float = float(d["sc"]) * (0.75 + 0.25 * sin(_time * 5.0 + float(d["phase"])))
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s_mul), p)
			mm.set_instance_transform(i, xf)
