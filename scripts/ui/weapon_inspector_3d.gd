extends Control
class_name WeaponInspector3D

const FPS_SCRIPT := preload("res://scripts/fps_player.gd")
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"

# Interactive 3D Weapon & Skin Studio (VER ARMA 360° & VER MODELO FPS em mãos)
# with live owned-skin switcher and active gameplay Bonus/Powers sheet.

signal closed
signal skin_equipped(weapon_id: String, skin_id: String, global_mode: bool)

var weapon_id: String = "ak47"
var skin_id: String = "standard"
var serial_num: int = 0
var float_val: float = 0.0
var view_mode: String = "weapon" # "weapon" (VER ARMA) | "viewmodel" (VER MODELO)

var _viewport_ctr: SubViewportContainer
var _viewport: SubViewport
var _cam: Camera3D
var _stage_root: Node3D
var _weapon_pivot: Node3D
var _vm_pivot: Node3D
var _fp_preview: Node = null
var _studio_sun: DirectionalLight3D

var _yaw: float = 0.35
var _pitch: float = -0.10
var _zoom: float = 1.48
var _dragging: bool = false
var _inspect_anim_t: float = 0.0
var _spin_paused: bool = false

var _title_lbl: Label
var _sub_lbl: Label
var _power_box: VBoxContainer
var _skins_strip: HBoxContainer
var _btn_ver_arma: Button
var _btn_ver_modelo: Button
var _btn_equip: Button
var _status_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui_and_3d()

func _style_box(bg: Color, bd: Color, bw_bot: int = 2, rad: int = 4, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(1)
	sb.border_width_bottom = bw_bot
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui_and_3d() -> void:
	var bg_dim := ColorRect.new()
	bg_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color("#0b0f17")
	add_child(bg_dim)

	# 3D Studio Viewport
	_viewport_ctr = SubViewportContainer.new()
	_viewport_ctr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport_ctr.stretch = true
	_viewport_ctr.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_ctr.gui_input.connect(_on_viewport_input)
	add_child(_viewport_ctr)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(1280, 720)
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport_ctr.add_child(_viewport)

	_stage_root = Node3D.new()
	_viewport.add_child(_stage_root)
	_build_military_vitrine_stage()

	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 52.0
	_cam.near = 0.03
	_stage_root.add_child(_cam)

	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.0, 1.52, 0.0)
	_stage_root.add_child(_weapon_pivot)

	_vm_pivot = Node3D.new()
	_cam.add_child(_vm_pivot)

	var p_scn := ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	if p_scn != null:
		_fp_preview = p_scn.instantiate()
		_fp_preview.inspector_mode = true
		_fp_preview.visible = false
		_stage_root.add_child(_fp_preview)

	# Overlay HUD: Top Title Pill + Right Powers Box + Bottom Skins Strip
	var top_pill := PanelContainer.new()
	top_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_pill.offset_left = -295.0
	top_pill.offset_top = 10.0
	top_pill.offset_right = 295.0
	top_pill.offset_bottom = 78.0
	top_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pill.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.07, 0.12, 0.78), Color("#334155"), 2, 6, 8))
	add_child(top_pill)

	var top_vbox := VBoxContainer.new()
	top_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pill.add_child(top_vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	top_vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	top_vbox.add_child(_sub_lbl)

	# Right Floating Panel: Bônus & Poderes em Jogo (scrollable below top_pill so zero overlap)
	var power_panel := PanelContainer.new()
	power_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	power_panel.offset_left = -335.0
	power_panel.offset_top = 86.0
	power_panel.offset_right = -20.0
	power_panel.offset_bottom = 395.0
	power_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.08, 0.13, 0.90), Color("#f59e0b"), 2, 6, 10))
	add_child(power_panel)

	var pw_scroll := ScrollContainer.new()
	pw_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	power_panel.add_child(pw_scroll)

	_power_box = VBoxContainer.new()
	_power_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_power_box.add_theme_constant_override("separation", 6)
	pw_scroll.add_child(_power_box)

	# Bottom Controls Area (Owned Skins Strip + VER ARMA / VER MODELO / INSPECT / FECHAR)
	var bot_panel := PanelContainer.new()
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_left = 24.0
	bot_panel.offset_top = -152.0
	bot_panel.offset_right = -24.0
	bot_panel.offset_bottom = -14.0
	bot_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.08, 0.13, 0.88), Color("#2d3748"), 2, 6, 8))
	add_child(bot_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 6)
	bot_panel.add_child(bvb)

	var strip_hdr := HBoxContainer.new()
	bvb.add_child(strip_hdr)
	var sh_lbl := Label.new()
	sh_lbl.text = "🎨 SUAS SKINS DESBLOQUEADAS — CLIQUE PARA VER EM 3D E OS PODERES:"
	sh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_lbl.add_theme_font_size_override("font_size", 12)
	sh_lbl.add_theme_color_override("font_color", Color("#fbbf24"))
	strip_hdr.add_child(sh_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "Arraste com o mouse para girar 360° • Scroll para Zoom"
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	strip_hdr.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 58)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bvb.add_child(scroll)

	_skins_strip = HBoxContainer.new()
	_skins_strip.add_theme_constant_override("separation", 8)
	scroll.add_child(_skins_strip)

	# Bottom Row: VER ARMA | VER MODELO | GIRAR [F] | EQUIPAR | FECHAR
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	bvb.add_child(mode_row)

	_btn_ver_arma = Button.new()
	_btn_ver_arma.text = "🔫 VER ARMA (360°)"
	_btn_ver_arma.custom_minimum_size = Vector2(170, 38)
	_btn_ver_arma.pressed.connect(func(): set_view_mode("weapon"))
	mode_row.add_child(_btn_ver_arma)

	_btn_ver_modelo = Button.new()
	_btn_ver_modelo.text = "🧤 VER MODELO (MÃOS FPS)"
	_btn_ver_modelo.custom_minimum_size = Vector2(205, 38)
	_btn_ver_modelo.pressed.connect(func(): set_view_mode("viewmodel"))
	mode_row.add_child(_btn_ver_modelo)

	var anim_btn := Button.new()
	anim_btn.text = "🔍 INSPECIONAR [F]"
	anim_btn.custom_minimum_size = Vector2(155, 38)
	anim_btn.add_theme_stylebox_override("normal", _style_box(Color("#1f2937"), Color("#38bdf8"), 2, 4, 8))
	anim_btn.pressed.connect(_trigger_inspect_flourish)
	mode_row.add_child(anim_btn)

	var spin_btn := Button.new()
	spin_btn.text = "⟲ RESETAR CÂMERA"
	spin_btn.custom_minimum_size = Vector2(145, 38)
	spin_btn.add_theme_stylebox_override("normal", _style_box(Color("#172030"), Color("#475569"), 2, 4, 8))
	spin_btn.pressed.connect(func():
		_yaw = 0.35
		_pitch = -0.06
		_zoom = 1.42
		_spin_paused = false
	)
	mode_row.add_child(spin_btn)

	var mid_sp := Control.new()
	mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mid_sp)

	_btn_equip = Button.new()
	_btn_equip.text = "✔ EQUIPAR ESTA SKIN"
	_btn_equip.custom_minimum_size = Vector2(195, 38)
	_btn_equip.pressed.connect(_on_equip_pressed)
	mode_row.add_child(_btn_equip)

	var eq_all_btn := Button.new()
	eq_all_btn.text = "🌐 EM TODAS"
	eq_all_btn.custom_minimum_size = Vector2(115, 38)
	eq_all_btn.tooltip_text = "Equipar esta skin em todas as 19 armas"
	eq_all_btn.pressed.connect(func():
		if not bool(GameData.save_data["owned_skins"].get(skin_id, false)):
			return
		GameData.save_data["equipped_skin"] = skin_id
		for wk in GameData.WEAPONS.keys():
			GameData.save_data["skin_by_weapon"][wk] = skin_id
		GameData.write_save()
		AudioSynth.play_purchase(true)
		emit_signal("skin_equipped", weapon_id, skin_id, true)
		_refresh_hud()
	)
	mode_row.add_child(eq_all_btn)

	var close_btn := Button.new()
	close_btn.text = "FECHAR"
	close_btn.custom_minimum_size = Vector2(115, 38)
	close_btn.add_theme_stylebox_override("normal", _style_box(Color("#991b1b"), Color("#f87171"), 3, 4, 8))
	close_btn.add_theme_color_override("font_color", Color.WHITE)
	close_btn.pressed.connect(func(): emit_signal("closed"))
	mode_row.add_child(close_btn)

func _build_military_vitrine_stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070A0F")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#1B2838")
	env.ambient_light_energy = 0.82
	env.fog_enabled = true
	env.fog_light_color = Color("#090E16")
	env.fog_density = 0.045
	we.environment = env
	_stage_root.add_child(we)

	_studio_sun = DirectionalLight3D.new()
	_studio_sun.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
	_studio_sun.light_energy = 1.55
	_studio_sun.light_color = Color("#F8FAFC")
	_stage_root.add_child(_studio_sun)

	var front_fill := DirectionalLight3D.new()
	front_fill.rotation_degrees = Vector3(-12.0, 12.0, 0.0)
	front_fill.light_energy = 0.88
	front_fill.light_color = Color("#E2E8F0")
	_stage_root.add_child(front_fill)

	var rim_l := DirectionalLight3D.new()
	rim_l.rotation_degrees = Vector3(16.0, -148.0, 0.0)
	rim_l.light_energy = 0.40
	rim_l.light_color = Color("#DCE6F2")
	_stage_root.add_child(rim_l)

	var warm_rim := DirectionalLight3D.new()
	warm_rim.rotation_degrees = Vector3(-14.0, 145.0, 0.0)
	warm_rim.light_energy = 0.28
	warm_rim.light_color = Color("#F5D0A9")
	_stage_root.add_child(warm_rim)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#0C1118")
	floor_mat.metallic = 0.20
	floor_mat.roughness = 0.78

	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color("#121822")
	armor_mat.metallic = 0.35
	armor_mat.roughness = 0.62

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color("#243144")
	steel_mat.metallic = 0.72
	steel_mat.roughness = 0.32

	var plinth_top_mat := StandardMaterial3D.new()
	plinth_top_mat.albedo_color = Color("#334155")
	plinth_top_mat.metallic = 0.82
	plinth_top_mat.roughness = 0.24

	var cyan_led := StandardMaterial3D.new()
	cyan_led.albedo_color = Color("#38BDF8")
	cyan_led.emission_enabled = true
	cyan_led.emission = Color("#0EA5E9")
	cyan_led.emission_energy_multiplier = 0.72

	var amber_led := StandardMaterial3D.new()
	amber_led.albedo_color = Color("#F59E0B")
	amber_led.emission_enabled = true
	amber_led.emission = Color("#D97706")
	amber_led.emission_energy_multiplier = 0.85

	# Enclosed Dark Military Armory Showcase & Raised Brushed Inspection Pedestal (clean silhouette backdrop)
	var blocks := [
		[Vector3(16.0, 0.4, 16.0), Vector3(0.0, -0.2, -1.5), floor_mat],
		[Vector3(16.0, 0.4, 16.0), Vector3(0.0, 4.9, -1.5), armor_mat],
		[Vector3(14.0, 5.2, 0.5), Vector3(0.0, 2.4, -5.8), armor_mat],
		[Vector3(0.5, 5.2, 14.0), Vector3(-5.8, 2.4, -1.5), armor_mat],
		[Vector3(0.5, 5.2, 14.0), Vector3(5.8, 2.4, -1.5), armor_mat],
		# Raised Brushed Military Pedestal cleanly visible right under floating weapon (top y = 1.15m)
		[Vector3(1.55, 1.06, 0.72), Vector3(0.0, 0.53, -0.10), armor_mat],
		[Vector3(1.36, 0.08, 0.56), Vector3(0.0, 1.10, -0.10), plinth_top_mat],
		[Vector3(1.38, 0.025, 0.58), Vector3(0.0, 1.06, -0.10), cyan_led],
		# Flanking Armory Pillars & High Header Beam (leave y=1.15..2.35 center completely clear for clean weapon silhouette!)
		[Vector3(0.50, 4.8, 0.65), Vector3(-3.3, 2.4, -5.2), steel_mat],
		[Vector3(0.50, 4.8, 0.65), Vector3(3.3, 2.4, -5.2), steel_mat],
		[Vector3(0.45, 4.8, 0.65), Vector3(-5.0, 2.4, -3.2), steel_mat],
		[Vector3(0.45, 4.8, 0.65), Vector3(5.0, 2.4, -3.2), steel_mat],
		[Vector3(6.8, 0.16, 0.18), Vector3(0.0, 3.35, -5.40), steel_mat],
		[Vector3(6.4, 0.04, 0.05), Vector3(0.0, 3.24, -5.36), amber_led],
		[Vector3(0.05, 3.0, 0.05), Vector3(-3.02, 2.1, -5.0), cyan_led],
		[Vector3(0.05, 3.0, 0.05), Vector3(3.02, 2.1, -5.0), cyan_led],
	]
	for blk in blocks:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = blk[0]
		mi.mesh = bm
		mi.material_override = blk[2]
		mi.position = blk[1]
		_stage_root.add_child(mi)

func open_inspection(wep_id: String, sk_id: String, ser: int = 0, flt: float = 0.0) -> void:
	weapon_id = wep_id if GameData.WEAPONS.has(wep_id) else "ak47"
	skin_id = sk_id if GameData.WEAPON_SKINS.has(sk_id) else GameData.get_weapon_skin_id(weapon_id)
	serial_num = ser
	float_val = flt
	if serial_num <= 0 and skin_id != "standard":
		_sync_item_metadata_from_inventory()
	view_mode = "weapon"
	_yaw = 1.42
	_pitch = -0.04
	_zoom = 1.46
	_dragging = false
	_spin_paused = false
	_inspect_anim_t = 0.0
	visible = true
	_rebuild_stage_models()
	_refresh_hud()

func _sync_item_metadata_from_inventory() -> void:
	serial_num = 0
	float_val = 0.0
	if skin_id == "standard":
		return
	for it in GameData.save_data.get("inventory_items", []):
		if str(it.get("skin_id", "")) == skin_id:
			serial_num = int(it.get("serial", 0))
			float_val = float(it.get("float_val", 0.0))
			if str(it.get("weapon_id", "")) == weapon_id:
				break

func set_view_mode(mode: String) -> void:
	view_mode = mode
	_inspect_anim_t = 0.0
	_dragging = false
	_rebuild_stage_models()
	_refresh_hud()

func _trigger_inspect_flourish() -> void:
	_inspect_anim_t = 1.6
	AudioSynth.play_reload_stage(1)

func _on_viewport_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom = clampf(_zoom - 0.12, 0.75, 2.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom = clampf(_zoom + 0.12, 0.75, 2.5)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.012
		_pitch = clampf(_pitch - mm.relative.y * 0.009, -0.65, 0.65)
		_spin_paused = true

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			_trigger_inspect_flourish()
		elif event.keycode == KEY_ESCAPE:
			emit_signal("closed")

func _process(delta: float) -> void:
	if not visible:
		return
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false
	var dt := minf(delta, 0.05)
	if _inspect_anim_t > 0.0:
		_inspect_anim_t = maxf(0.0, _inspect_anim_t - dt)
	if view_mode == "weapon":
		_cam.fov = 52.0
		_cam.current = true
		if is_instance_valid(_fp_preview):
			_fp_preview.camera.current = false
		_cam.position = Vector3(0.0, 1.42, _zoom)
		_cam.rotation = Vector3.ZERO
		if not _dragging and not _spin_paused:
			_yaw += dt * 0.45
		var flourish := sin((1.6 - _inspect_anim_t) * 4.0) * 0.25 if _inspect_anim_t > 0.0 else 0.0
		_weapon_pivot.rotation = Vector3(_pitch + flourish * 0.4, _yaw + flourish * 1.8, 0.0)
	else:
		if is_instance_valid(_fp_preview):
			_fp_preview.camera.current = true
			var base_fov := float(GameData.save_data.get("fov", 78.0))
			_fp_preview.camera.fov = clampf(base_fov + (_zoom - 1.46) * 14.0, 52.0, 102.0)
			_fp_preview.camera.rotation = Vector3(-0.08, 0.0, 0.0)
			_cam.current = false
			var t := (1.6 - _inspect_anim_t) / 1.6 if _inspect_anim_t > 0.0 else 0.0
			var tilt := sin(t * PI) if _inspect_anim_t > 0.0 else 0.0
			var idle_sway := sin(Time.get_ticks_msec() * 0.0022) * 0.005
			var spec: Dictionary = FPS_SCRIPT.WEAPON_SPECS.get(weapon_id, FPS_SCRIPT.WEAPON_SPECS["rifle"])
			var hip: Vector3 = spec["hip"]
			var hrot: Vector3 = (spec["rot"] as Vector3) * (PI / 180.0)
			_fp_preview.weapon_pivot.position = hip + Vector3(-0.04 - tilt * 0.14, 0.08 + idle_sway + tilt * 0.03, 0.02 + tilt * 0.05)
			_fp_preview.weapon_pivot.rotation = Vector3(hrot.x + tilt * 0.24 + clampf(_pitch - (-0.04), -0.4, 0.4) * 0.6, hrot.y + tilt * 0.72 + clampf((_yaw - 1.42), -0.8, 0.8) * 0.5, hrot.z - tilt * 0.42)
			if _fp_preview.hands_anim and _fp_preview.hands_anim.has_animation("Idle"):
				_fp_preview.hands_anim.play("Idle")
				_fp_preview.hands_anim.seek(0.05, true)
				_fp_preview.hands_anim.advance(0.0)
			_fp_preview.weapon_pivot.force_update_transform()
			_fp_preview._apply_weapon_arm_pose()

func _rebuild_stage_models() -> void:
	_weapon_pivot.visible = (view_mode == "weapon")
	_vm_pivot.visible = false
	if is_instance_valid(_fp_preview):
		if view_mode == "viewmodel":
			_fp_preview.visible = false
			_fp_preview.apply_inspector_preview(weapon_id, skin_id)
			_cam.current = false
			_fp_preview.camera.current = true
			_fp_preview.camera.fov = float(GameData.save_data.get("fov", 78.0))
			_fp_preview.camera.rotation = Vector3(-0.08, 0.0, 0.0)
			if _fp_preview.hands_anim and _fp_preview.hands_anim.has_animation("Idle"):
				_fp_preview.hands_anim.play("Idle")
				_fp_preview.hands_anim.seek(0.05, true)
				_fp_preview.hands_anim.advance(0.0)
			var spec: Dictionary = FPS_SCRIPT.WEAPON_SPECS.get(weapon_id, FPS_SCRIPT.WEAPON_SPECS["rifle"])
			_fp_preview.weapon_pivot.position = (spec["hip"] as Vector3) + Vector3(-0.04, 0.08, 0.02)
			_fp_preview.weapon_pivot.rotation = (spec["rot"] as Vector3) * (PI / 180.0)
			_fp_preview.weapon_pivot.force_update_transform()
			_fp_preview._apply_weapon_arm_pose()
			_fp_preview.visible = true
			return
		_fp_preview.visible = false
		_fp_preview.camera.current = false
	_cam.current = true

	for c in _weapon_pivot.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.queue_free()
	for c in _vm_pivot.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.queue_free()
	var holder := Node3D.new()
	Preview3DService.populate_weapon_node(holder, weapon_id, skin_id, 1.15)
	_weapon_pivot.add_child(holder)

func _refresh_hud() -> void:
	var w: Dictionary = GameData.WEAPONS[weapon_id]
	var sk := GameData.get_skin_bonuses(skin_id)
	var rcol: Color = GameData.RARITY_COLORS.get(str(sk["rarity"]), Color.WHITE)
	_title_lbl.text = "%s | %s" % [str(w["name"]), str(sk["name"])]
	if serial_num > 0:
		var qi := GameData.quality_from_float(float_val)
		_sub_lbl.text = "Raridade: %s  •  Série #%d  •  %s (Float: %.5f)" % [str(sk["rarity"]), serial_num, str(qi[0]), float_val]
	else:
		_sub_lbl.text = "Raridade: %s  •  Equipamento Base / Visualização" % str(sk["rarity"])

	_status_lbl.text = "Arraste para girar 360° • Scroll Zoom • [F] Inspecionar" if view_mode == "weapon" else "Visão FPS com mãos e FOV salvos • Arraste para inclinar • [F] Inspecionar"

	_btn_ver_arma.add_theme_stylebox_override("normal", _style_box(Color("#1f2937") if view_mode == "weapon" else Color("#11161f"), Color("#fbbf24") if view_mode == "weapon" else Color("#334155")))
	_btn_ver_modelo.add_theme_stylebox_override("normal", _style_box(Color("#1f2937") if view_mode == "viewmodel" else Color("#11161f"), Color("#fbbf24") if view_mode == "viewmodel" else Color("#334155")))

	var is_owned := bool(GameData.save_data["owned_skins"].get(skin_id, false))
	var active_sid := GameData.get_weapon_skin_id(weapon_id)
	if active_sid == skin_id:
		_btn_equip.text = "✔ EQUIPADA NESTA ARMA"
		_btn_equip.disabled = true
		_btn_equip.add_theme_stylebox_override("normal", _style_box(Color("#14532d"), Color("#22c55e")))
		_btn_equip.add_theme_stylebox_override("disabled", _style_box(Color("#14532d"), Color("#22c55e")))
		_btn_equip.add_theme_color_override("font_color", Color("#dcfce7"))
		_btn_equip.add_theme_color_override("font_disabled_color", Color("#bbf7d0"))
	elif is_owned:
		_btn_equip.text = "⚡ EQUIPAR NA %s" % str(w["name"])
		_btn_equip.disabled = false
		_btn_equip.add_theme_stylebox_override("normal", _style_box(Color("#16a34a"), Color("#86efac")))
		_btn_equip.add_theme_color_override("font_color", Color("#052e16"))
	else:
		_btn_equip.text = "🔒 NÃO DESBLOQUEADA"
		_btn_equip.disabled = true
		_btn_equip.add_theme_stylebox_override("normal", _style_box(Color("#1f2937"), Color("#475569")))
		_btn_equip.add_theme_stylebox_override("disabled", _style_box(Color("#1f2937"), Color("#475569")))
		_btn_equip.add_theme_color_override("font_color", Color("#cbd5e1"))
		_btn_equip.add_theme_color_override("font_disabled_color", Color("#94a3b8"))

	# Bonus & Powers Right Panel
	for c in _power_box.get_children():
		c.queue_free()
	var ph := Label.new()
	ph.text = "⚡ BÔNUS & PODERES EM JOGO"
	ph.add_theme_font_size_override("font_size", 15)
	ph.add_theme_color_override("font_color", Color("#fbbf24"))
	_power_box.add_child(ph)

	var p_name := Label.new()
	p_name.text = "%s (%s)" % [str(sk.get("power_name", "Padrão")), str(sk["rarity"])]
	p_name.add_theme_font_size_override("font_size", 14)
	p_name.add_theme_color_override("font_color", rcol)
	_power_box.add_child(p_name)

	var p_desc := Label.new()
	p_desc.text = str(sk.get("power_desc", ""))
	p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	p_desc.add_theme_font_size_override("font_size", 12)
	p_desc.add_theme_color_override("font_color", Color("#e2e8f0"))
	_power_box.add_child(p_desc)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 10)
	stat_grid.add_theme_constant_override("v_separation", 4)
	_power_box.add_child(stat_grid)
	var rel_pct := int(round((1.0 - float(sk.get("reload_mult", 1.0))) * 100.0))
	var rel_str := "0%" if rel_pct == 0 else ("-%d%%" % rel_pct if rel_pct > 0 else "+%d%%" % absi(rel_pct))
	var rows := [
		["Dano Base:", "+%d%%" % int(round((float(sk.get("dmg_mult", 1.0)) - 1.0) * 100.0))],
		["Cadência:", "+%d%%" % int(round((float(sk.get("rate_mult", 1.0)) - 1.0) * 100.0))],
		["Recarga:", rel_str],
		["Pente Extra:", "+%d balas" % int(sk.get("mag_bonus", 0))],
		["Velocidade:", "+%d%%" % int(round(float(sk.get("speed_bonus", 0.0)) * 100.0))],
		["Cura / Bônus $:", "+%d HP | +$%d" % [int(sk.get("lifesteal", 0)), int(sk.get("points_bonus", 0))]],
	]
	for rr in rows:
		var kl := Label.new()
		kl.text = str(rr[0])
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", Color("#94a3b8"))
		var vl := Label.new()
		vl.text = str(rr[1])
		vl.add_theme_font_size_override("font_size", 12)
		vl.add_theme_color_override("font_color", Color("#4ade80"))
		stat_grid.add_child(kl)
		stat_grid.add_child(vl)

	# Bottom Owned Skins Switcher Strip
	for c in _skins_strip.get_children():
		c.queue_free()
	var owned_dict: Dictionary = GameData.save_data["owned_skins"]
	var inv_items: Array = GameData.save_data.get("inventory_items", [])
	var seen := {}
	var ordered_sids: Array[String] = ["standard"]
	seen["standard"] = true
	for it in inv_items:
		var s_id := str(it.get("skin_id", ""))
		if GameData.WEAPON_SKINS.has(s_id) and not seen.has(s_id):
			seen[s_id] = true
			ordered_sids.append(s_id)
	for s_id in owned_dict.keys():
		if bool(owned_dict[s_id]) and GameData.WEAPON_SKINS.has(s_id) and not seen.has(s_id):
			seen[s_id] = true
			ordered_sids.append(s_id)

	for sid in ordered_sids:
		var sdata := GameData.get_skin_bonuses(sid)
		var sel := (sid == skin_id)
		var scol: Color = GameData.RARITY_COLORS.get(str(sdata["rarity"]), Color.WHITE)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 56)
		b.text = "%s\n%s" % [str(sdata["name"]), GameData.get_skin_bonus_badges(sid).split(" • ")[0]]
		b.add_theme_stylebox_override("normal", _style_box(Color("#1f2937") if sel else Color("#11161f"), Color("#fbbf24") if sel else scol, 3, 4, 6))
		b.add_theme_color_override("font_color", Color.WHITE if sel else scol)
		b.add_theme_font_size_override("font_size", 11)
		var target_sid := sid
		b.pressed.connect(func():
			skin_id = target_sid
			_sync_item_metadata_from_inventory()
			_rebuild_stage_models()
			_refresh_hud()
		)
		_skins_strip.add_child(b)

func _on_equip_pressed() -> void:
	if not bool(GameData.save_data["owned_skins"].get(skin_id, false)):
		return
	GameData.save_data["skin_by_weapon"][weapon_id] = skin_id
	GameData.write_save()
	emit_signal("skin_equipped", weapon_id, skin_id, false)
	_refresh_hud()
