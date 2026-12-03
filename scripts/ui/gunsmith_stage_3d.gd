class_name GunsmithStage3D
extends SubViewportContainer

const FPS_SCRIPT := preload("res://scripts/fps_player.gd")
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"

const DEFAULT_YAW := -0.78
const DEFAULT_PITCH := 0.12
const DEFAULT_ZOOM := 1.72

var _vp: SubViewport = null
var _world: Node3D = null
var _cam: Camera3D = null
var _env: Environment = null
var _key_spot: SpotLight3D = null
var _rim_light: DirectionalLight3D = null
var _accent_omni: OmniLight3D = null
var _ring_mat: StandardMaterial3D = null
var _weapon_pivot: Node3D = null
var _fp_preview: Node = null
var _dust_mm: MultiMeshInstance3D = null
var _dust_data: Array[Dictionary] = []

var weapon_id: String = "ak47"
var skin_id: String = "standard"
var view_mode: String = "weapon" # "weapon" | "viewmodel"

var _yaw: float = DEFAULT_YAW
var _pitch: float = DEFAULT_PITCH
var _zoom: float = DEFAULT_ZOOM
var _target_zoom: float = DEFAULT_ZOOM
var _vel_yaw: float = 0.0
var _vel_pitch: float = 0.0
var _dragging: bool = false
var _idle_after_drag: float = 99.0
var _time: float = 0.0
var _flash_t: float = 0.0
var _flash_col: Color = Color("#FF6A00")
var _inspect_anim_t: float = 99.0
var _active: bool = false
var _last_sig: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	stretch = true
	stretch_shrink = 2 if OS.has_feature("web") else 1
	custom_minimum_size = Vector2(340, 260)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	gui_input.connect(_on_viewport_gui_input)
	_build_stage()

func _sync_vp_size() -> void:
	if not is_instance_valid(_vp) or stretch:
		return
	var w := clampi(int(size.x), 360, 1920)
	var h := clampi(int(size.y), 240, 1080)
	if _vp.size != Vector2i(w, h):
		_vp.size = Vector2i(w, h)

func set_active(on: bool) -> void:
	_active = on
	set_process(on)
	if is_instance_valid(_vp):
		if not on or DisplayServer.get_name() == "headless":
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			_sync_vp_size()

func _build_stage() -> void:
	var is_web := OS.has_feature("web")
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.size = Vector2i(480, 300) if is_web else Vector2i(720, 480)
	var gq := clampi(int(GameData.save_data.get("graphics_quality", 1)), 0, 2)
	_vp.msaa_3d = Viewport.MSAA_2X if (gq >= 2 and not is_web) else Viewport.MSAA_DISABLED
	_vp.scaling_3d_scale = 0.65 if is_web else 1.0
	_vp.positional_shadow_atlas_size = 0 if is_web else 1024
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	_world = Node3D.new()
	_vp.add_child(_world)

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#080b10")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#1e293b")
	_env.ambient_light_energy = 0.85
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.26
	_env.glow_enabled = not is_web
	_env.glow_intensity = 0.52
	_env.glow_bloom = 0.14
	_env.glow_hdr_threshold = 0.88
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = _env
	_world.add_child(we)

	# 3-Point Gunsmith Lighting: Balanced Warm Key, Cool Rim, Soft Front Fill, Subtle Rarity Glow
	_key_spot = SpotLight3D.new()
	_key_spot.position = Vector3(-0.85, 1.55, 1.45)
	_key_spot.look_at_from_position(_key_spot.position, Vector3(0.0, 0.02, 0.0), Vector3.UP)
	_key_spot.light_color = Color("#fff2df")
	_key_spot.light_energy = 2.85
	_key_spot.spot_range = 6.5
	_key_spot.spot_angle = 48.0
	_world.add_child(_key_spot)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(24.0, -142.0, 0.0)
	_rim_light.light_color = Color("#7dd3fc")
	_rim_light.light_energy = 1.25
	_world.add_child(_rim_light)

	if not is_web:
		var fill_l := DirectionalLight3D.new()
		fill_l.rotation_degrees = Vector3(-14.0, 18.0, 0.0)
		fill_l.light_color = Color("#dbeafe")
		fill_l.light_energy = 0.62
		_world.add_child(fill_l)

		_accent_omni = OmniLight3D.new()
		_accent_omni.position = Vector3(0.35, 0.45, -1.05)
		_accent_omni.light_color = Color("#FF6A00")
		_accent_omni.light_energy = 0.85
		_accent_omni.omni_range = 3.2
		_world.add_child(_accent_omni)

	# Sleek Gunmetal/Obsidian Turntable Pedestal + Luminous Rarity Rim (positioned cleanly above stats bar)
	var plinth_mat := StandardMaterial3D.new()
	plinth_mat.albedo_color = Color("#0c1119")
	plinth_mat.metallic = 0.25
	plinth_mat.roughness = 0.72
	var plinth := MeshInstance3D.new()
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 0.60
	plinth_mesh.bottom_radius = 0.66
	plinth_mesh.height = 0.036
	plinth_mesh.radial_segments = 48
	plinth.mesh = plinth_mesh
	plinth.position = Vector3(0.0, -0.378, -0.06)
	plinth.material_override = plinth_mat
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(plinth)

	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color("#182130")
	ped_mat.metallic = 0.36
	ped_mat.roughness = 0.56
	var ped := MeshInstance3D.new()
	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 0.53
	ped_mesh.bottom_radius = 0.57
	ped_mesh.height = 0.048
	ped_mesh.radial_segments = 48
	ped.mesh = ped_mesh
	ped.position = Vector3(0.0, -0.340, -0.06)
	ped.material_override = ped_mat
	ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(ped)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color("#7c3500")
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color("#FF6A00")
	_ring_mat.emission_energy_multiplier = 0.85
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.outer_radius = 0.556
	ring_mesh.inner_radius = 0.520
	ring_mesh.rings = 48
	ring_mesh.ring_segments = 12
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, -0.316, -0.06)
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(ring)

	# Subtle Backdrop Plate so metallic highlights pop
	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = Color("#0b0f16")
	back_mat.roughness = 0.78
	back_mat.metallic = 0.15
	var back := MeshInstance3D.new()
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(8.5, 5.2, 0.2)
	back.mesh = back_mesh
	back.position = Vector3(0.0, 0.4, -2.6)
	back.material_override = back_mat
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(back)

	# Subtle Floating Studio Dust MultiMesh (Desktop only — zero overhead on WebGL2)
	if not is_web:
		_dust_mm = MultiMeshInstance3D.new()
		_dust_mm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var d_mm := MultiMesh.new()
		d_mm.transform_format = MultiMesh.TRANSFORM_3D
		d_mm.instance_count = 20
		var d_box := BoxMesh.new()
		d_box.size = Vector3(0.009, 0.009, 0.009)
		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_color = Color(1.0, 0.72, 0.35, 0.65)
		d_mat.emission_enabled = true
		d_mat.emission = Color("#ff8822")
		d_mat.emission_energy_multiplier = 1.8
		d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		d_mm.mesh = d_box
		_dust_mm.material_override = d_mat
		_dust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dust_mm.multimesh = d_mm
		_world.add_child(_dust_mm)
		for i in 20:
			_dust_data.append({
				"pos": Vector3(randf_range(-1.1, 1.1), randf_range(-0.35, 0.65), randf_range(-0.9, 0.6)),
				"spd": randf_range(0.06, 0.18),
				"ph": randf_range(0.0, TAU),
			})

	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 40.0
	_cam.near = 0.03
	_cam.position = Vector3(0.0, 0.22, DEFAULT_ZOOM)
	_world.add_child(_cam)
	_cam.look_at(Vector3(0.0, -0.05, 0.0), Vector3.UP)

	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.0, 0.07, 0.0)
	_world.add_child(_weapon_pivot)

func set_weapon_skin(wep_id: String, sk_id: String, flash: bool = false, is_equip: bool = false) -> void:
	weapon_id = wep_id if GameData.WEAPONS.has(wep_id) else "pistol"
	skin_id = sk_id if GameData.WEAPON_SKINS.has(sk_id) else "standard"
	var sk := GameData.get_skin_bonuses(skin_id)
	var rcol := Color("#FF6A00") if skin_id == "standard" else Color(GameData.RARITY_COLORS.get(str(sk.get("rarity", "COMUM")), Color("#FF6A00")))
	if is_instance_valid(_accent_omni):
		_accent_omni.light_color = rcol
	if is_instance_valid(_ring_mat):
		_ring_mat.albedo_color = rcol.darkened(0.30)
		_ring_mat.emission = rcol.darkened(0.20)

	var sig := "%s|%s|%s" % [weapon_id, skin_id, view_mode]
	if sig != _last_sig:
		_last_sig = sig
		_rebuild_models()

	if flash:
		_flash_col = rcol
		_flash_t = 0.55 if is_equip else 0.30
		if is_equip:
			# Snap near 3/4 hero silhouette and ease gently through angle instead of spinning end-on
			_yaw = DEFAULT_YAW - 0.14
			_pitch = DEFAULT_PITCH
			_vel_yaw = 0.65
			_idle_after_drag = 0.0

func set_coin_vault(amount: int, flash: bool = false) -> void:
	var rcol := Color("#F59E0B")
	if is_instance_valid(_accent_omni):
		_accent_omni.light_color = rcol
	if is_instance_valid(_ring_mat):
		_ring_mat.albedo_color = rcol.darkened(0.25)
		_ring_mat.emission = rcol
	var sig := "coin_vault|%d" % amount
	if sig != _last_sig:
		_last_sig = sig
		view_mode = "weapon"
		if is_instance_valid(_fp_preview):
			_fp_preview.visible = false
			_fp_preview.camera.current = false
		if is_instance_valid(_cam):
			_cam.current = true
		if is_instance_valid(_weapon_pivot):
			_weapon_pivot.visible = true
			for c in _weapon_pivot.get_children():
				if c is Node3D:
					(c as Node3D).visible = false
				c.queue_free()
			var holder := Node3D.new()
			_weapon_pivot.add_child(holder)
			_build_coin_vault_mesh(holder, amount)
	if flash:
		_flash_col = rcol
		_flash_t = 0.45

func _build_coin_vault_mesh(holder: Node3D, amount: int) -> void:
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#F59E0B")
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.18
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#D97706")
	gold_mat.emission_energy_multiplier = 0.32

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#181E29")
	trim_mat.metallic = 0.78
	trim_mat.roughness = 0.28

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color("#FBBF24")
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#FF6A00")
	glow_mat.emission_energy_multiplier = 1.45

	# Tactical armored bullion case base
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.14, 0.42)
	base.mesh = bm
	base.position = Vector3(0.0, -0.18, 0.0)
	base.material_override = trim_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(base)

	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.56, 0.025, 0.435)
	strip.mesh = sm
	strip.position = Vector3(0.0, -0.16, 0.0)
	strip.material_override = glow_mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(strip)

	# Hero standing octagonal gold medallion
	var hero := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.22
	hm.bottom_radius = 0.22
	hm.height = 0.045
	hm.radial_segments = 8
	hero.mesh = hm
	hero.position = Vector3(0.0, 0.11, 0.0)
	hero.rotation_degrees = Vector3(90.0, 0.0, 22.5)
	hero.material_override = gold_mat
	hero.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(hero)

	var core := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.06, 0.22, 0.06)
	core.mesh = cm
	core.position = Vector3(0.0, 0.11, 0.0)
	core.material_override = glow_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)

	# Flanking gold coin stacks scaled by coin package size
	var stacks := clampi(2 + int(amount / 45), 2, 4)
	var offsets := [Vector3(-0.22, -0.09, 0.06), Vector3(0.22, -0.09, -0.05), Vector3(-0.18, -0.09, -0.11), Vector3(0.19, -0.09, 0.11)]
	for i in stacks:
		var h_st := 0.06 + float((i + 1) * 0.03)
		var st_m := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.072
		cy.bottom_radius = 0.072
		cy.height = h_st
		cy.radial_segments = 8
		st_m.mesh = cy
		var pos: Vector3 = offsets[i]
		st_m.position = Vector3(pos.x, pos.y + h_st * 0.5, pos.z)
		st_m.material_override = gold_mat
		st_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(st_m)

func set_view_mode(mode: String) -> void:
	if view_mode == mode:
		if mode == "viewmodel":
			play_inspect_animation()
		return
	view_mode = mode
	_last_sig = ""
	if mode == "viewmodel":
		_inspect_anim_t = 0.0
		_yaw = DEFAULT_YAW
		_pitch = DEFAULT_PITCH
		_target_zoom = DEFAULT_ZOOM
	_rebuild_models()

func play_inspect_animation() -> void:
	_inspect_anim_t = 0.0
	_yaw = DEFAULT_YAW
	_pitch = DEFAULT_PITCH
	_vel_yaw = 0.0
	_vel_pitch = 0.0

func reset_camera() -> void:
	_dragging = false
	_vel_yaw = 0.0
	_vel_pitch = 0.0
	_idle_after_drag = 99.0
	if view_mode == "viewmodel":
		play_inspect_animation()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_yaw", DEFAULT_YAW, 0.32)
	tw.tween_property(self, "_pitch", DEFAULT_PITCH, 0.32)
	tw.tween_property(self, "_target_zoom", DEFAULT_ZOOM, 0.32)
	if is_instance_valid(_weapon_pivot):
		_weapon_pivot.scale = Vector3.ONE

func _ensure_fp_preview() -> void:
	if is_instance_valid(_fp_preview) or not is_instance_valid(_world):
		return
	var p_scn := ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	if p_scn == null:
		return
	_fp_preview = p_scn.instantiate()
	_fp_preview.inspector_mode = true
	_fp_preview.visible = false
	_world.add_child(_fp_preview)

func _rebuild_models() -> void:
	if not is_instance_valid(_weapon_pivot):
		return
	_weapon_pivot.visible = (view_mode == "weapon")
	if view_mode == "viewmodel":
		_ensure_fp_preview()
		if is_instance_valid(_fp_preview):
			_fp_preview.apply_inspector_preview(weapon_id, skin_id)
			_fp_preview.visible = true
			_cam.current = false
			_fp_preview.camera.current = true
			_fp_preview.camera.fov = clampf(float(GameData.save_data.get("fov", 78.0)), 68.0, 82.0)
			_fp_preview.camera.rotation = Vector3(-0.04, 0.0, 0.0)
			if _fp_preview.hands_anim and _fp_preview.hands_anim.has_animation("Idle"):
				_fp_preview.hands_anim.play("Idle")
				_fp_preview.hands_anim.seek(0.05, true)
			var spec: Dictionary = FPS_SCRIPT.WEAPON_SPECS.get(weapon_id, FPS_SCRIPT.WEAPON_SPECS["rifle"])
			_fp_preview.weapon_pivot.position = (spec["hip"] as Vector3) + Vector3(-0.025, 0.025, -0.025)
			_fp_preview.weapon_pivot.rotation = (spec["rot"] as Vector3) * (PI / 180.0)
			_fp_preview._apply_weapon_arm_pose()
		return

	if is_instance_valid(_fp_preview):
		_fp_preview.visible = false
		_fp_preview.camera.current = false
	if is_instance_valid(_cam):
		_cam.current = true
	for c in _weapon_pivot.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.queue_free()
	var w_holder := Node3D.new()
	_weapon_pivot.add_child(w_holder)
	Preview3DService.populate_weapon_node(w_holder, weapon_id, skin_id, 0.98)

func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if _dragging:
				_idle_after_drag = 0.0
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom - 0.14, 0.85, 2.30)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom + 0.14, 0.85, 2.30)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_vel_yaw = -mm.relative.x * 0.28
		_vel_pitch = -mm.relative.y * 0.20
		_yaw += -mm.relative.x * 0.011
		_pitch = clampf(_pitch - mm.relative.y * 0.0085, -0.58, 0.58)
		_idle_after_drag = 0.0

func _process(delta: float) -> void:
	if not _active or DisplayServer.get_name() == "headless":
		return
	var dt := minf(delta, 0.05)
	_time += dt
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false

	_zoom = lerpf(_zoom, _target_zoom, clampf(dt * 12.0, 0.0, 1.0))

	if not _dragging:
		_yaw += _vel_yaw * dt
		_pitch = clampf(_pitch + _vel_pitch * dt, -0.58, 0.58)
		var damp := exp(-dt * 8.5)
		_vel_yaw *= damp
		_vel_pitch *= damp
		_idle_after_drag += dt
		if _idle_after_drag >= 2.1:
			var auto_w := clampf((_idle_after_drag - 2.1) * 0.8, 0.0, 1.0)
			_yaw += dt * 0.34 * auto_w

	# Dynamic flash feedback when equipping or changing skin
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - dt)
		var ft := clampf(_flash_t / 0.55, 0.0, 1.0)
		if is_instance_valid(_accent_omni):
			_accent_omni.light_energy = 0.85 + ft * 1.95
		if is_instance_valid(_rim_light):
			_rim_light.light_energy = 1.25 + ft * 0.90
		if is_instance_valid(_weapon_pivot):
			_weapon_pivot.scale = Vector3.ONE * (1.0 + sin(ft * PI) * 0.045)
	else:
		if is_instance_valid(_accent_omni):
			_accent_omni.light_energy = 0.85 + 0.14 * sin(_time * 2.2)
		if is_instance_valid(_rim_light):
			_rim_light.light_energy = 1.25
		if is_instance_valid(_weapon_pivot):
			_weapon_pivot.scale = Vector3.ONE

	if view_mode == "weapon":
		if is_instance_valid(_cam):
			_cam.current = true
			_cam.position = Vector3(0.0, 0.22, _zoom)
			_cam.look_at(Vector3(0.0, -0.05, 0.0), Vector3.UP)
		if is_instance_valid(_weapon_pivot):
			_weapon_pivot.position.y = 0.07 + sin(_time * 1.4) * 0.008
			_weapon_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	else:
		if is_instance_valid(_fp_preview):
			_fp_preview.camera.current = true
			_fp_preview.camera.fov = clampf(float(GameData.save_data.get("fov", 78.0)) + (_zoom - DEFAULT_ZOOM) * 14.0, 56.0, 92.0)
			_fp_preview.camera.rotation = Vector3(-0.04, 0.0, 0.0)
			var idle_sway_x := cos(_time * 1.1) * 0.0028
			var idle_sway_y := sin(_time * 2.2) * 0.0036
			var spec: Dictionary = FPS_SCRIPT.WEAPON_SPECS.get(weapon_id, FPS_SCRIPT.WEAPON_SPECS["rifle"])
			var hip: Vector3 = spec["hip"]
			var hrot: Vector3 = (spec["rot"] as Vector3) * (PI / 180.0)
			# Smooth Call of Duty cinematic weapon inspection sequence (4.2s)
			var insp_pos := Vector3.ZERO
			var insp_rot := Vector3.ZERO
			if _inspect_anim_t < 4.2:
				_inspect_anim_t += dt
				var t := clampf(_inspect_anim_t / 4.2, 0.0, 1.0)
				var lift := sin(t * PI)
				var side_roll := sin(t * TAU)
				insp_pos = Vector3(-0.032 * lift, 0.018 * lift, -0.015 * lift)
				insp_rot = Vector3(0.09 * lift, -0.24 * lift + 0.14 * side_roll, 0.18 * lift - 0.10 * side_roll)
			_fp_preview.weapon_pivot.position = hip + Vector3(-0.020 + idle_sway_x, 0.020 + idle_sway_y, -0.020) + insp_pos
			_fp_preview.weapon_pivot.rotation = Vector3(
				hrot.x + insp_rot.x + clampf(_pitch - DEFAULT_PITCH, -0.24, 0.24) * 0.40,
				hrot.y + insp_rot.y + clampf(_yaw - DEFAULT_YAW, -0.50, 0.50) * 0.35,
				hrot.z + insp_rot.z
			)
			_fp_preview.weapon_pivot.force_update_transform()
			if _fp_preview.hands_anim and _fp_preview.hands_anim.has_animation("Idle"):
				_fp_preview.hands_anim.seek(0.05, true)
			_fp_preview._apply_weapon_arm_pose()

	if is_instance_valid(_dust_mm) and _dust_mm.multimesh != null:
		var mm := _dust_mm.multimesh
		for i in _dust_data.size():
			var d: Dictionary = _dust_data[i]
			var p: Vector3 = d["pos"]
			p.y += float(d["spd"]) * dt
			p.x += sin(_time * 1.2 + float(d["ph"])) * 0.03 * dt
			if p.y > 0.72:
				p.y = -0.38
				p.x = randf_range(-1.1, 1.1)
			d["pos"] = p
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
