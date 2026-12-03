extends RefCounted
class_name CrateStoreUI

# Loja de Caixas & Skins AAA (Estilo Call of Duty: Black Ops / CS2)
# - APENAS 2 ABAS: CAIXAS e SKINS & RARIDADES (aba MINHAS SKINS removida definitivamente)
# - Palco 3D com iluminação temática + ACES + Reflection Sky (UPDATE_ONCE parado / UPDATE_ALWAYS no hover)
# - Roleta cinematográfica ~4.5s + Drop Reveal 3D + Catálogo Blueprint com Inspeção 3D Fullscreen

const COL_BG_DARK := Color("#0B0E14")
const COL_PANEL := Color("#12161F")
const COL_PANEL_DEEP := Color("#0D1118")
const COL_BORDER := Color("#232A3B")
const COL_COD_ORANGE := Color("#FF6A00")
const COL_COD_ORANGE_HOT := Color("#FF8524")
const COL_GOLD := Color("#F59E0B")
const COL_EMERALD := Color("#22C55E")
const COL_TEXT := Color("#F8FAFC")
const COL_MUTED := Color("#94A3B8")

const RARITY_ORDER := {"COMUM": 0, "INCOMUM": 1, "RARA": 2, "ÉPICA": 3, "LENDÁRIA": 4, "MÍTICA": 5}
const RARITY_KEYS := ["TODAS", "COMUM", "INCOMUM", "RARA", "ÉPICA", "LENDÁRIA", "MÍTICA"]
const RARITY_BASE_RATES := {
	"COMUM": "Padrão",
	"INCOMUM": "~58%",
	"RARA": "~24%",
	"ÉPICA": "~12%",
	"LENDÁRIA": "~4.0%",
	"MÍTICA": "~1.3%",
}

const WEAR_TIERS := [
	{"code": "FN", "name": "Nova de Fábrica", "min": 0.00, "max": 0.07, "color": Color("#22C55E")},
	{"code": "MW", "name": "Pouco Usada", "min": 0.07, "max": 0.15, "color": Color("#84CC16")},
	{"code": "FT", "name": "Testada em Campo", "min": 0.15, "max": 0.38, "color": Color("#EAB308")},
	{"code": "WW", "name": "Bem Desgastada", "min": 0.38, "max": 0.45, "color": Color("#F97316")},
	{"code": "BS", "name": "Veterana de Guerra", "min": 0.45, "max": 1.00, "color": Color("#EF4444")},
]

const TactIcon := preload("res://scripts/ui/tactical_icon.gd")

static var _icon_tex_cache: Dictionary = {}
static var _bg_tex_cache: Dictionary = {}

static func clear_static_caches() -> void:
	_icon_tex_cache.clear()
	_bg_tex_cache.clear()

# Preserved for Inventory/Market/Equipment compact bars
static func get_weapon_icon(wep_id: String) -> Texture2D:
	if _icon_tex_cache.has(wep_id):
		return _icon_tex_cache[wep_id]
	var w: Dictionary = GameData.WEAPONS.get(wep_id, GameData.WEAPONS["pistol"])
	var p := str(w["icon"])
	if ResourceLoader.exists(p):
		var t := ResourceLoader.load(p) as Texture2D
		if t:
			_icon_tex_cache[wep_id] = t
			return t
	return null

# ==============================================================================
# SHARED 3D STUDIO ENVIRONMENT & STAGES (UPDATE_ONCE idle / UPDATE_ALWAYS hover)
# ==============================================================================
static func _make_studio_env(amb_col: Color, amb_energy: float, exposure: float = 0.92) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var psky := ProceduralSkyMaterial.new()
	psky.sky_top_color = Color("#475569")
	psky.sky_horizon_color = Color("#1e293b")
	psky.ground_bottom_color = Color("#0b0f17")
	psky.ground_horizon_color = Color("#1e293b")
	sky.sky_material = psky
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_col
	env.ambient_light_energy = amb_energy
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = exposure
	return env

class CrateStage3D extends SubViewportContainer:
	var _vp: SubViewport = null
	var _pivot: Node3D = null
	var _hovered: bool = false
	var _dragging: bool = false
	var _drag_dist: float = 0.0
	var _always_active: bool = false
	var _on_click: Callable = Callable()

	func setup(crate_cfg: Dictionary, stage_h: float, click_cb: Callable = Callable(), interactive: bool = false) -> void:
		custom_minimum_size = Vector2(0, stage_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (click_cb.is_valid() or interactive) else Control.CURSOR_ARROW
		_on_click = click_cb
		_always_active = interactive

		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name() == "headless" else (SubViewport.UPDATE_ALWAYS if interactive else SubViewport.UPDATE_ONCE)
		add_child(_vp)

		var acc: Color = crate_cfg.get("accent_color", COL_COD_ORANGE)
		var stage := Node3D.new()
		_vp.add_child(stage)

		var we := WorldEnvironment.new()
		we.environment = CrateStoreUI._make_studio_env(Color("#cbd5e1"), 0.84, 0.94)
		stage.add_child(we)

		var key_l := DirectionalLight3D.new()
		key_l.rotation_degrees = Vector3(-34.0, 36.0, 0.0)
		key_l.light_color = Color("#fff5e6")
		key_l.light_energy = 1.38
		stage.add_child(key_l)

		var rim_l := DirectionalLight3D.new()
		rim_l.rotation_degrees = Vector3(24.0, -140.0, 0.0)
		rim_l.light_color = acc.lightened(0.28)
		rim_l.light_energy = 2.05
		stage.add_child(rim_l)

		var fill_l := DirectionalLight3D.new()
		fill_l.rotation_degrees = Vector3(12.0, 14.0, 0.0)
		fill_l.light_color = Color("#dbe4f0")
		fill_l.light_energy = 0.78
		stage.add_child(fill_l)

		var cam := Camera3D.new()
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.fov = 34.0
		cam.near = 0.04
		cam.position = Vector3(0.0, 0.46, 1.72)
		cam.rotation_degrees = Vector3(-15.5, 0.0, 0.0)
		stage.add_child(cam)

		# Subtle reflective pedestal & full uncropped thematic base halo
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.41
		cyl.bottom_radius = 0.45
		cyl.height = 0.022
		disc.mesh = cyl
		disc.position = Vector3(0.0, -0.23, 0.0)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color("#0d121c")
		dmat.metallic = 0.85
		dmat.roughness = 0.22
		disc.material_override = dmat
		stage.add_child(disc)

		var halo := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.405
		tm.outer_radius = 0.44
		halo.mesh = tm
		halo.position = Vector3(0.0, -0.22, 0.0)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = acc
		hmat.emission_enabled = true
		hmat.emission = acc
		hmat.emission_energy_multiplier = 1.25
		halo.material_override = hmat
		stage.add_child(halo)

		_pivot = Node3D.new()
		_pivot.position = Vector3(0.0, 0.02, 0.0)
		_pivot.rotation = Vector3(0.0, deg_to_rad(-34.0), 0.0)
		stage.add_child(_pivot)

		var model := Node3D.new()
		Preview3DService.populate_crate_node(model, crate_cfg)
		_pivot.add_child(model)

		set_process(interactive and DisplayServer.get_name() != "headless")
		mouse_entered.connect(func():
			_hovered = true
			_sync_mode()
		)
		mouse_exited.connect(func():
			_hovered = false
			if not _dragging:
				_sync_mode()
		)

	func _sync_mode() -> void:
		if not is_instance_valid(_vp):
			return
		if DisplayServer.get_name() == "headless":
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			set_process(false)
			return
		var live := _always_active or _hovered or _dragging
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE
		set_process(live)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_dragging = true
				_drag_dist = 0.0
				_sync_mode()
			else:
				var was_click := _dragging and _drag_dist < 6.0
				_dragging = false
				_sync_mode()
				if was_click and _on_click.is_valid():
					_on_click.call()
		elif ev is InputEventMouseMotion and _dragging and is_instance_valid(_pivot):
			var mm := ev as InputEventMouseMotion
			_drag_dist += mm.relative.length()
			_pivot.rotate_y(mm.relative.x * 0.013)

	func _process(delta: float) -> void:
		if not _dragging and is_instance_valid(_pivot):
			_pivot.rotate_y(delta * 0.65)

class WeaponStage3D extends SubViewportContainer:
	var _vp: SubViewport = null
	var _cam: Camera3D = null
	var _pivot: Node3D = null
	var _env: Environment = null
	var _key_l: DirectionalLight3D = null
	var _rim_l: DirectionalLight3D = null
	var _fill_l: DirectionalLight3D = null
	var _studio_bg: TextureRect = null

	var _yaw: float = -0.78
	var _pitch: float = 0.11
	var _zoom: float = 1.46
	var _target_zoom: float = 1.46
	var _vel_yaw: float = 0.0
	var _vel_pitch: float = 0.0
	var _hovered: bool = false
	var _dragging: bool = false
	var _drag_dist: float = 0.0
	var _inspect_mode: bool = false
	var _dark_mode: bool = false
	var _rcol: Color = COL_COD_ORANGE
	var _on_click: Callable = Callable()

	func setup(wid: String, sid: String, rcol: Color, stage_h: float, click_cb: Callable = Callable(), inspect_mode: bool = false, backdrop_rect: TextureRect = null) -> void:
		_rcol = rcol
		_inspect_mode = inspect_mode
		_studio_bg = backdrop_rect
		_on_click = click_cb
		if inspect_mode:
			set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_zoom = 1.38
			_target_zoom = 1.38
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		else:
			custom_minimum_size = Vector2(0, stage_h)
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_zoom = 1.54
			_target_zoom = 1.54
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_STOP

		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_2X if (inspect_mode and not OS.has_feature("web")) else Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name() == "headless" else (SubViewport.UPDATE_ALWAYS if inspect_mode else SubViewport.UPDATE_ONCE)
		add_child(_vp)

		var stage := Node3D.new()
		_vp.add_child(stage)

		_env = CrateStoreUI._make_studio_env(Color("#cbd5e1"), 0.74, 0.90)
		_env.glow_enabled = inspect_mode
		_env.glow_intensity = 0.30
		_env.glow_bloom = 0.08
		var we := WorldEnvironment.new()
		we.environment = _env
		stage.add_child(we)

		_key_l = DirectionalLight3D.new()
		_key_l.rotation_degrees = Vector3(-30.0, 36.0, 0.0)
		stage.add_child(_key_l)

		_rim_l = DirectionalLight3D.new()
		_rim_l.rotation_degrees = Vector3(26.0, -138.0, 0.0)
		stage.add_child(_rim_l)

		var kicker_l := DirectionalLight3D.new()
		kicker_l.rotation_degrees = Vector3(-62.0, -150.0, 0.0)
		kicker_l.light_color = Color("#e2e8f0")
		kicker_l.light_energy = 0.85
		stage.add_child(kicker_l)

		_fill_l = DirectionalLight3D.new()
		_fill_l.rotation_degrees = Vector3(14.0, 16.0, 0.0)
		stage.add_child(_fill_l)

		_cam = Camera3D.new()
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_cam.fov = 38.0 if inspect_mode else 34.0
		_cam.near = 0.03
		_cam.position = Vector3(0.0, 0.02, _zoom)
		stage.add_child(_cam)

		_pivot = Node3D.new()
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
		stage.add_child(_pivot)

		var model := Node3D.new()
		Preview3DService.populate_weapon_node(model, wid, sid, 1.10 if inspect_mode else 1.04)
		_pivot.add_child(model)
		apply_lighting_mode(false)

		set_process(inspect_mode and DisplayServer.get_name() != "headless")
		mouse_entered.connect(func():
			_hovered = true
			_sync_mode()
		)
		mouse_exited.connect(func():
			_hovered = false
			if not _dragging:
				_sync_mode()
		)

	func apply_lighting_mode(in_game_dark: bool) -> void:
		_dark_mode = in_game_dark
		if in_game_dark:
			_env.ambient_light_color = Color("#0f172a")
			_env.ambient_light_energy = 0.28
			_env.tonemap_exposure = 0.86
			_key_l.light_color = Color("#f59e0b")
			_key_l.light_energy = 1.25
			_rim_l.light_color = Color("#38bdf8")
			_rim_l.light_energy = 2.25
			_fill_l.light_color = Color("#1e293b")
			_fill_l.light_energy = 0.24
			if is_instance_valid(_studio_bg):
				_studio_bg.modulate = Color(0.28, 0.34, 0.45, 1.0)
		else:
			_env.ambient_light_color = Color("#dbe4f0")
			_env.ambient_light_energy = 0.84
			_env.tonemap_exposure = 0.92
			_key_l.light_color = Color("#fff5e6")
			_key_l.light_energy = 1.28
			_rim_l.light_color = _rcol.lerp(Color("#bae6fd"), 0.50)
			_rim_l.light_energy = 1.85
			_fill_l.light_color = Color("#dbe4f0")
			_fill_l.light_energy = 0.78
			if is_instance_valid(_studio_bg):
				_studio_bg.modulate = Color.WHITE

	func reset_view() -> void:
		_yaw = -0.78
		_pitch = 0.11
		_vel_yaw = 0.0
		_vel_pitch = 0.0
		_target_zoom = 1.38 if _inspect_mode else 1.54

	func _sync_mode() -> void:
		if not is_instance_valid(_vp):
			return
		if DisplayServer.get_name() == "headless":
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			set_process(false)
			return
		var live := _inspect_mode or _hovered or _dragging
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE
		set_process(live)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_drag_dist = 0.0
					_sync_mode()
				else:
					var was_click := _dragging and _drag_dist < 6.0
					_dragging = false
					_sync_mode()
					if was_click and _on_click.is_valid():
						_on_click.call()
			elif _inspect_mode and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_zoom = clampf(_target_zoom - 0.11, 0.76, 2.55)
			elif _inspect_mode and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_zoom = clampf(_target_zoom + 0.11, 0.76, 2.55)
		elif ev is InputEventMouseMotion and _dragging and is_instance_valid(_pivot):
			var mm := ev as InputEventMouseMotion
			_drag_dist += mm.relative.length()
			var vy := mm.relative.x * 0.011
			var vp_d := mm.relative.y * 0.0085
			_yaw += vy
			_pitch = clampf(_pitch + vp_d, -1.15, 1.15)
			_vel_yaw = vy * 0.55
			_vel_pitch = vp_d * 0.55

	func _process(delta: float) -> void:
		if not _dragging:
			if _inspect_mode and (absf(_vel_yaw) > 0.0004 or absf(_vel_pitch) > 0.0004):
				_yaw += _vel_yaw
				_pitch = clampf(_pitch + _vel_pitch, -1.15, 1.15)
				_vel_yaw = lerpf(_vel_yaw, 0.0, minf(1.0, delta * 7.5))
				_vel_pitch = lerpf(_vel_pitch, 0.0, minf(1.0, delta * 7.5))
			elif _hovered or _inspect_mode:
				_yaw += delta * (0.42 if _inspect_mode else 0.75)
		_zoom = lerpf(_zoom, _target_zoom, minf(1.0, delta * 10.0))
		if is_instance_valid(_cam):
			_cam.position.z = _zoom
		if is_instance_valid(_pivot):
			_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

# ==============================================================================
# UI STYLE & GRAPHICS HELPERS (ZERO EMOJIS)
# ==============================================================================
static func _panel_style(bg: Color, border: Color, bw_top: int = 1, bw_bottom: int = 1, corner: int = 3, margin: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_top = bw_top
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(corner)
	sb.set_content_margin_all(margin)
	return sb

static func _btn_style(bg: Color, border: Color, bw_bottom: int = 2, corner: int = 3, pad_h: int = 10, pad_v: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(corner)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func style_btn(btn: Control, bg: Color, border: Color, fg: Color = Color.WHITE, pad_h: int = 10, pad_v: int = 5) -> void:
	btn.add_theme_stylebox_override("normal", _btn_style(bg, border, 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", _btn_style(bg.lightened(0.09), border.lightened(0.14), 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.10), border, 1, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("focus", _btn_style(bg, border, 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", _btn_style(Color("#151924"), Color("#262E40"), 1, 3, pad_h, pad_v))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#64748B"))

static func _style_input(le: LineEdit) -> void:
	le.add_theme_stylebox_override("normal", _panel_style(Color("#090C12"), Color("#242C3D"), 1, 1, 3, 7))
	le.add_theme_stylebox_override("focus", _panel_style(Color("#0C121D"), COL_COD_ORANGE, 1, 2, 3, 7))
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_color_override("font_placeholder_color", Color("#64748B"))

static func icon_ctrl(kind: String, col: Color, acc: Color, sz: Vector2 = Vector2(15, 15)) -> Control:
	var ic := TactIcon.new()
	ic.setup(kind, col, acc, sz, 1.7)
	return ic

static func icon_btn_row(parent: Button, kind: String, col: Color, acc: Color, txt: String, font_sz: int = 12, sz: Vector2 = Vector2(14, 14), gap: int = 6) -> Label:
	parent.text = ""
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", gap)
	parent.add_child(hb)
	if kind != "":
		hb.add_child(icon_ctrl(kind, col, acc, sz))
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	hb.add_child(lbl)
	return lbl

static func _get_radial_bg_tex(rcol: Color, intensity: float = 0.24) -> ImageTexture:
	var key := "%s|%.2f" % [rcol.to_html(false), intensity]
	if _bg_tex_cache.has(key):
		return _bg_tex_cache[key]
	var w := 64
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color("#0B0F17")
	for y in h:
		var ny := (float(y) / float(h - 1) - 0.5) * 2.0
		for x in w:
			var nx := (float(x) / float(w - 1) - 0.5) * 2.0
			var dist := clampf(sqrt(nx * nx * 0.72 + ny * ny * 1.15), 0.0, 1.35)
			var glow := pow(clampf(1.0 - dist * 0.84, 0.0, 1.0), 1.65)
			var vig := clampf(1.0 - dist * 0.28, 0.62, 1.0)
			var grid_tint := 0.024 if (x % 8 == 0 or y % 8 == 0) else 0.0
			var c := base.lerp(rcol, glow * intensity) * vig
			c = Color(clampf(c.r + grid_tint, 0.0, 1.0), clampf(c.g + grid_tint, 0.0, 1.0), clampf(c.b + grid_tint * 1.25, 0.0, 1.0), 1.0)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_bg_tex_cache[key] = tex
	return tex

static func _get_particle_dot_tex() -> ImageTexture:
	if _bg_tex_cache.has("__spark_dot__"):
		return _bg_tex_cache["__spark_dot__"]
	var sz := 16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		var ny := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in sz:
			var nx := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var d := clampf(sqrt(nx * nx + ny * ny), 0.0, 1.0)
			var a := pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	_bg_tex_cache["__spark_dot__"] = tex
	return tex

static func _wear_from_code(qc: String) -> Dictionary:
	for wt: Dictionary in WEAR_TIERS:
		if str(wt["code"]) == qc:
			return wt
	return WEAR_TIERS[2]

static func _make_wear_strip(flt: float, bar_h: float = 5.0) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, bar_h + 6.0)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar_box := HBoxContainer.new()
	bar_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar_box.offset_top = 3.0
	bar_box.offset_bottom = 3.0 + bar_h
	bar_box.add_theme_constant_override("separation", 0)
	wrap.add_child(bar_box)
	for wt: Dictionary in WEAR_TIERS:
		var seg := ColorRect.new()
		seg.color = wt["color"]
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_stretch_ratio = float(wt["max"]) - float(wt["min"])
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_box.add_child(seg)
	var t := clampf(flt, 0.0, 1.0)
	var pin := ColorRect.new()
	pin.color = Color.WHITE
	pin.anchor_left = t
	pin.anchor_right = t
	pin.offset_left = -1.5
	pin.offset_right = 1.5
	pin.offset_top = 0.0
	pin.offset_bottom = bar_h + 6.0
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(pin)
	return wrap

static func _make_crate_stage(crate_cfg: Dictionary, stage_h: float, click_cb: Callable = Callable(), interactive: bool = false, intensity: float = 0.28) -> Control:
	var acc: Color = crate_cfg.get("accent_color", COL_COD_ORANGE)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, stage_h)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, acc.lerp(COL_BORDER, 0.65), 1, 1, 3, 0))
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = _get_radial_bg_tex(acc, intensity)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(bg)
	var st := CrateStage3D.new()
	st.setup(crate_cfg, stage_h, click_cb, interactive)
	frame.add_child(st)
	return frame

static func _make_weapon_stage(wid: String, sid: String, rcol: Color, stage_h: float, click_cb: Callable = Callable(), interactive: bool = false) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, stage_h)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, rcol.lerp(COL_BORDER, 0.72), 1, 1, 3, 0))
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = _get_radial_bg_tex(rcol, 0.24)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(bg)
	var st := WeaponStage3D.new()
	st.setup(wid, sid, rcol, stage_h, click_cb, interactive, bg)
	frame.add_child(st)
	return frame

static func _calc_catalog_cols(ctrl: Control) -> int:
	var max_w := float(DisplayServer.window_get_size().x)
	if is_instance_valid(ctrl) and ctrl.get_viewport() != null:
		max_w = maxf(max_w, ctrl.get_viewport().get_visible_rect().size.x)
	return 4 if max_w >= 1600.0 else 3

static func _crate_drop_summary_text(crate_id: String) -> String:
	var entries := GameData.get_crate_item_chances(crate_id)
	var max_r := "INCOMUM"
	var max_v := -1
	for e: Dictionary in entries:
		var r := str(e.get("rarity", "COMUM"))
		var rk := int(RARITY_ORDER.get(r, 0))
		if rk > max_v:
			max_v = rk
			max_r = r
	return "CONTÉM %d SKINS • ATÉ %s" % [entries.size(), max_r]

static func _find_crates_for_skin(skin_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in GameData.SKIN_CRATES:
		for it: Dictionary in c.get("items", []):
			if str(it.get("skin", "")) == skin_id:
				out.append(c)
				break
	return out

static func _skin_matches_weapon_type(skin_id: String, wtype: String) -> bool:
	if wtype == "all":
		return true
	var def_w := GameData._default_weapon_for_skin(skin_id)
	if str(GameData.WEAPONS.get(def_w, {}).get("type", "")) == wtype:
		return true
	for c: Dictionary in GameData.SKIN_CRATES:
		for it: Dictionary in c.get("items", []):
			if str(it.get("skin", "")) == skin_id:
				var wid := str(it.get("weapon", ""))
				if str(GameData.WEAPONS.get(wid, {}).get("type", "")) == wtype:
					return true
	return false

static func _showcase_weapon_for_skin(skin_id: String, crate_filter: String, wtype_filter: String) -> String:
	if crate_filter != "all":
		var c := GameData.get_crate_by_id(crate_filter)
		for it: Dictionary in c.get("items", []):
			if str(it.get("skin", "")) == skin_id:
				var wid := str(it.get("weapon", ""))
				if wtype_filter == "all" or str(GameData.WEAPONS.get(wid, {}).get("type", "")) == wtype_filter:
					return wid
	if wtype_filter != "all":
		var def_w := GameData._default_weapon_for_skin(skin_id)
		if str(GameData.WEAPONS.get(def_w, {}).get("type", "")) == wtype_filter:
			return def_w
		for c2: Dictionary in GameData.SKIN_CRATES:
			for it2: Dictionary in c2.get("items", []):
				if str(it2.get("skin", "")) == skin_id:
					var wid2 := str(it2.get("weapon", ""))
					if str(GameData.WEAPONS.get(wid2, {}).get("type", "")) == wtype_filter:
						return wid2
	return GameData._default_weapon_for_skin(skin_id)

# ==============================================================================
# TAB 1: VITRINE DAS 6 CAIXAS AAA
# ==============================================================================
static func build_crates_grid(grid: GridContainer, on_view_crate: Callable) -> void:
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)

	for c: Dictionary in GameData.SKIN_CRATES:
		var cid := str(c["id"])
		var acc: Color = c["accent_color"]
		var is_new := bool(c.get("is_new", false))
		var is_feat := (cid == "lionheart" or cid == "nebula")
		var tag_txt := "NOVO" if is_new else ("DESTAQUE" if is_feat else "COLEÇÃO")
		var tag_col := Color("#DC2626") if is_new else (COL_COD_ORANGE if is_feat else Color("#334155"))

		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(280, 242)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_constant_override("separation", 0)

		var top_stripe := ColorRect.new()
		top_stripe.custom_minimum_size = Vector2(0, 3)
		top_stripe.color = acc
		card.add_child(top_stripe)

		var shell := PanelContainer.new()
		shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var idle_sb := _panel_style(COL_PANEL, COL_BORDER, 0, 2, 3, 10)
		var hov_sb := _panel_style(Color("#171C28"), acc.lerp(COL_COD_ORANGE, 0.35), 0, 2, 3, 10)
		shell.add_theme_stylebox_override("panel", idle_sb)
		card.add_child(shell)

		card.mouse_entered.connect(func():
			shell.add_theme_stylebox_override("panel", hov_sb)
			AudioSynth.play_ui_hover()
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color(1.04, 1.04, 1.05, 1.0), 0.14)
		)
		card.mouse_exited.connect(func():
			shell.add_theme_stylebox_override("panel", idle_sb)
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color.WHITE, 0.14)
		)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 7)
		shell.add_child(vb)

		# Top Bar: Discrete tag + Golden price badge (vector coin icon)
		var top_bar := HBoxContainer.new()
		top_bar.add_theme_constant_override("separation", 6)
		vb.add_child(top_bar)

		var tag_p := PanelContainer.new()
		tag_p.add_theme_stylebox_override("panel", _panel_style(Color(tag_col.r, tag_col.g, tag_col.b, 0.24), tag_col, 1, 1, 2, 3))
		top_bar.add_child(tag_p)
		var tag_l := Label.new()
		tag_l.text = " %s " % tag_txt
		tag_l.add_theme_font_size_override("font_size", 10)
		tag_l.add_theme_color_override("font_color", Color("#FFFFFF") if (is_new or is_feat) else Color("#CBD5E1"))
		tag_p.add_child(tag_l)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar.add_child(sp)

		var price_p := PanelContainer.new()
		price_p.add_theme_stylebox_override("panel", _panel_style(Color("#1A140A"), Color("#B45309"), 1, 1, 3, 4))
		top_bar.add_child(price_p)
		var pr_hb := HBoxContainer.new()
		pr_hb.add_theme_constant_override("separation", 4)
		price_p.add_child(pr_hb)
		pr_hb.add_child(icon_ctrl("coin", Color("#FEF08A"), COL_GOLD, Vector2(13, 13)))
		var pr_lbl := Label.new()
		pr_lbl.text = "%d" % int(c["cost"])
		pr_lbl.add_theme_font_size_override("font_size", 13)
		pr_lbl.add_theme_color_override("font_color", Color("#FCD34D"))
		pr_hb.add_child(pr_lbl)

		# Center: 3D Thematic Supply Crate Stage + Base Luminance Strip
		var stage_wrap := VBoxContainer.new()
		stage_wrap.add_theme_constant_override("separation", 0)
		vb.add_child(stage_wrap)
		stage_wrap.add_child(_make_crate_stage(c, 114.0, func(): on_view_crate.call(cid), false, 0.28))
		var base_glow := ColorRect.new()
		base_glow.custom_minimum_size = Vector2(0, 3)
		base_glow.color = acc
		stage_wrap.add_child(base_glow)

		# Base: Stylized Uppercase Crate Name + Drop summary + Tactical CoD Button
		var title := Label.new()
		title.text = str(c["name"]).to_upper()
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", COL_TEXT)
		vb.add_child(title)

		var sub := Label.new()
		sub.text = _crate_drop_summary_text(cid)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 10)
		sub.add_theme_color_override("font_color", COL_MUTED)
		vb.add_child(sub)

		var tip_lines: PackedStringArray = ["%s — %s" % [str(c["name"]).to_upper(), str(c.get("subtitle", "Coleção Tática"))], "Contém um dos seguintes itens:"]
		var drop_list := GameData.get_crate_item_chances(cid)
		drop_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(RARITY_ORDER.get(str(a["rarity"]), 0)) > int(RARITY_ORDER.get(str(b["rarity"]), 0))
		)
		for di in mini(8, drop_list.size()):
			var dr: Dictionary = drop_list[di]
			var w_dict: Dictionary = dr.get("weapon", {})
			var s_dict: Dictionary = dr.get("skin", {})
			tip_lines.append("• [%s] %s | %s (%.1f%%)" % [str(dr.get("rarity", "")), str(w_dict.get("name", "")), str(s_dict.get("name", "")), float(dr.get("pct", 0.0))])
		if drop_list.size() > 8:
			tip_lines.append("... e mais %d itens na coleção" % (drop_list.size() - 8))
		var tip_txt := "\n".join(tip_lines)
		card.tooltip_text = tip_txt

		var open_btn := Button.new()
		open_btn.tooltip_text = tip_txt
		open_btn.custom_minimum_size = Vector2(0, 34)
		style_btn(open_btn, Color("#171E2C"), COL_COD_ORANGE.lerp(Color("#475569"), 0.35), COL_TEXT, 8, 4)
		var btn_txt := icon_btn_row(open_btn, "crate", COL_TEXT, COL_COD_ORANGE, "INSPECIONAR & ABRIR", 12, Vector2(14, 14), 6)
		open_btn.mouse_entered.connect(func():
			style_btn(open_btn, COL_COD_ORANGE, Color("#FDBA74"), Color("#0B0E14"), 8, 4)
			btn_txt.add_theme_color_override("font_color", Color("#0B0E14"))
		)
		open_btn.mouse_exited.connect(func():
			style_btn(open_btn, Color("#171E2C"), COL_COD_ORANGE.lerp(Color("#475569"), 0.35), COL_TEXT, 8, 4)
			btn_txt.add_theme_color_override("font_color", COL_TEXT)
		)
		open_btn.pressed.connect(func():
			AudioSynth.play_ui_confirm()
			on_view_crate.call(cid)
		)
		vb.add_child(open_btn)

		grid.add_child(card)

# ==============================================================================
# TAB 1 DETAIL VIEW: CAIXA 3D, PROBABILIDADES, ROLETA AAA & REVELAÇÃO 3D
# ==============================================================================
static func build_crate_inspector(root: VBoxContainer, crate_id: String, spin_state: Dictionary, on_open: Callable, on_skip: Callable, on_equip_drop: Callable, on_back: Callable, on_preview_item: Callable = Callable()) -> void:
	for ch in root.get_children():
		root.remove_child(ch)
		ch.queue_free()

	var crate := GameData.get_crate_by_id(crate_id)
	var acc: Color = crate.get("accent_color", COL_COD_ORANGE)
	var entries := GameData.get_crate_item_chances(crate_id)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := int(RARITY_ORDER.get(str(a["rarity"]), 0))
		var rb := int(RARITY_ORDER.get(str(b["rarity"]), 0))
		return ra > rb if ra != rb else float(a["pct"]) < float(b["pct"])
	)
	var summary := GameData.get_crate_rarity_summary(crate_id)
	var owned_map: Dictionary = GameData.save_data["owned_skins"]
	var unit_cost := int(crate["cost"])
	var cost3 := int(round(float(unit_cost * 3) * 0.90))
	var my_coins := int(GameData.save_data["coins"])

	# ==================== TOP 3-COLUMN SHOWCASE / ROULETTE / DROP REVEAL ====================
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_hbox.custom_minimum_size = Vector2(0, 268)
	root.add_child(top_hbox)

	# 1. Left Panel: Transparent Probabilities from GameData
	var prob_panel := PanelContainer.new()
	prob_panel.custom_minimum_size = Vector2(236, 0)
	prob_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 2, 2, 3, 12))
	top_hbox.add_child(prob_panel)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 7)
	prob_panel.add_child(p_vb)

	var p_hdr_hb := HBoxContainer.new()
	p_hdr_hb.add_theme_constant_override("separation", 6)
	p_vb.add_child(p_hdr_hb)
	p_hdr_hb.add_child(icon_ctrl("filter", COL_COD_ORANGE, COL_GOLD, Vector2(13, 13)))
	var p_hdr := Label.new()
	p_hdr.text = "PROBABILIDADES"
	p_hdr.add_theme_font_size_override("font_size", 12)
	p_hdr.add_theme_color_override("font_color", COL_TEXT)
	p_hdr_hb.add_child(p_hdr)

	var sub_n := Label.new()
	sub_n.text = str(crate["name"]).to_upper()
	sub_n.add_theme_font_size_override("font_size", 11)
	sub_n.add_theme_color_override("font_color", acc.lightened(0.2))
	p_vb.add_child(sub_n)

	for s_tier: Dictionary in summary:
		var tcol: Color = s_tier["color"]
		var pct := float(s_tier["pct"])
		var row_vb := VBoxContainer.new()
		row_vb.add_theme_constant_override("separation", 2)
		p_vb.add_child(row_vb)

		var row := HBoxContainer.new()
		row_vb.add_child(row)
		var lbl_n := Label.new()
		lbl_n.text = str(s_tier["rarity"])
		lbl_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_n.add_theme_color_override("font_color", tcol)
		lbl_n.add_theme_font_size_override("font_size", 11)
		row.add_child(lbl_n)
		var lbl_p := Label.new()
		lbl_p.text = "%.1f%%" % pct
		lbl_p.add_theme_color_override("font_color", COL_TEXT)
		lbl_p.add_theme_font_size_override("font_size", 11)
		row.add_child(lbl_p)

		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(0, 4)
		bar_bg.color = Color("#181E2B")
		row_vb.add_child(bar_bg)
		var bar_fg := ColorRect.new()
		bar_fg.color = tcol
		bar_fg.anchor_right = clampf(pct / 100.0, 0.03, 1.0)
		bar_fg.anchor_bottom = 1.0
		bar_bg.add_child(bar_fg)

	var p_sp := Control.new()
	p_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_vb.add_child(p_sp)
	var fair_l := Label.new()
	fair_l.text = "Float (0.00-1.00) e Pattern # gerados no ato do sorteio."
	fair_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	fair_l.add_theme_font_size_override("font_size", 10)
	fair_l.add_theme_color_override("font_color", Color("#64748B"))
	p_vb.add_child(fair_l)

	# 2. Center Panel: Live 3D Showcase OR Roulette OR Cinematic Drop Reveal
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.clip_contents = true
	center_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, acc, 2, 2, 4, 12))
	top_hbox.add_child(center_panel)

	var is_spinning := bool(spin_state.get("active", false))
	var hide_sids: Array = spin_state.get("hide_owned_sids", []) if is_spinning else []

	if is_spinning:
		# ---- ROULETTE SUSPENSE ANIMATION ----
		var r_vb := VBoxContainer.new()
		r_vb.add_theme_constant_override("separation", 8)
		center_panel.add_child(r_vb)

		var rt_hb := HBoxContainer.new()
		rt_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		rt_hb.add_theme_constant_override("separation", 8)
		r_vb.add_child(rt_hb)
		rt_hb.add_child(icon_ctrl("orbit", COL_COD_ORANGE, COL_GOLD, Vector2(15, 15)))
		var r_title := Label.new()
		r_title.text = "SORTEIO TÁTICO // %s" % str(crate["name"]).to_upper()
		r_title.add_theme_font_size_override("font_size", 14)
		r_title.add_theme_color_override("font_color", COL_GOLD)
		rt_hb.add_child(r_title)

		var clip_box := Control.new()
		clip_box.custom_minimum_size = Vector2(0, 152)
		clip_box.clip_contents = true
		clip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r_vb.add_child(clip_box)

		var lane_bg := ColorRect.new()
		lane_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lane_bg.color = Color("#070A10")
		clip_box.add_child(lane_bg)

		var strip := HBoxContainer.new()
		strip.name = "RouletteStrip"
		strip.add_theme_constant_override("separation", 6)
		strip.position = Vector2(float(spin_state.get("offset_x", 0.0)), 8.0)
		clip_box.add_child(strip)

		for card_item: Dictionary in spin_state["strip_items"]:
			strip.add_child(_build_skin_mini_card(card_item, 124, 134, owned_map, false, [], Callable()))

		# Center Vertical Orange/White Laser Needle
		var needle_glow := ColorRect.new()
		needle_glow.color = Color(1.0, 0.42, 0.0, 0.35)
		needle_glow.anchor_left = 0.5
		needle_glow.anchor_right = 0.5
		needle_glow.anchor_bottom = 1.0
		needle_glow.offset_left = -5.0
		needle_glow.offset_right = 5.0
		clip_box.add_child(needle_glow)

		var needle := ColorRect.new()
		needle.color = Color("#FFFFFF")
		needle.anchor_left = 0.5
		needle.anchor_right = 0.5
		needle.anchor_bottom = 1.0
		needle.offset_left = -1.5
		needle.offset_right = 1.5
		clip_box.add_child(needle)

		var pip_top := ColorRect.new()
		pip_top.color = COL_COD_ORANGE
		pip_top.anchor_left = 0.5
		pip_top.anchor_right = 0.5
		pip_top.offset_left = -8.0
		pip_top.offset_right = 8.0
		pip_top.offset_top = 0.0
		pip_top.offset_bottom = 6.0
		clip_box.add_child(pip_top)

		var pip_bot := ColorRect.new()
		pip_bot.color = COL_COD_ORANGE
		pip_bot.anchor_left = 0.5
		pip_bot.anchor_right = 0.5
		pip_bot.anchor_top = 1.0
		pip_bot.anchor_bottom = 1.0
		pip_bot.offset_left = -8.0
		pip_bot.offset_right = 8.0
		pip_bot.offset_top = -6.0
		pip_bot.offset_bottom = 0.0
		clip_box.add_child(pip_bot)

		spin_state["clip_ref"] = clip_box
		spin_state["strip_ref"] = strip

		var skip_btn := Button.new()
		skip_btn.custom_minimum_size = Vector2(240, 32)
		skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		style_btn(skip_btn, Color("#171E2C"), Color("#475569"), COL_TEXT, 14, 4)
		icon_btn_row(skip_btn, "forward", COL_TEXT, COL_COD_ORANGE, "[ESPAÇO] PULAR ANIMAÇÃO", 12, Vector2(13, 13), 6)
		skip_btn.pressed.connect(on_skip)
		r_vb.add_child(skip_btn)

	elif spin_state.has("last_result"):
		# ---- CINEMATIC 3D DROP REVEAL ----
		var res_dict: Dictionary = spin_state["last_result"]
		var winner: Dictionary = res_dict["winner"]
		var rar := str(winner["rarity"])
		var r_col: Color = GameData.RARITY_COLORS.get(rar, Color.WHITE)
		var w_wid := str(winner["weapon_id"])
		var w_sid := str(winner["skin_id"])
		var ser := int(winner.get("serial", 1))
		var flt := float(winner.get("float_val", 0.15))
		var qi := GameData.quality_from_float(flt)
		var qc := str(qi[1])
		var qname := str(qi[0])
		var qcol: Color = qi[2]

		center_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, r_col, 3, 2, 4, 12))

		var reveal_wrap := Control.new()
		reveal_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reveal_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		center_panel.add_child(reveal_wrap)

		# Radiant Backdrop + Light Beams + Floating Particles in Rarity Color
		var rev_bg := TextureRect.new()
		rev_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rev_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rev_bg.stretch_mode = TextureRect.STRETCH_SCALE
		rev_bg.texture = _get_radial_bg_tex(r_col, 0.44)
		rev_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reveal_wrap.add_child(rev_bg)

		if DisplayServer.get_name() != "headless":
			var parts := CPUParticles2D.new()
			parts.position = Vector2(180, 125)
			parts.texture = _get_particle_dot_tex()
			parts.amount = 28 if (rar == "LENDÁRIA" or rar == "MÍTICA") else 14
			parts.lifetime = 1.6
			parts.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			parts.emission_rect_extents = Vector2(170, 90)
			parts.gravity = Vector2(0, -18)
			parts.initial_velocity_min = 10.0
			parts.initial_velocity_max = 28.0
			parts.scale_amount_min = 0.45
			parts.scale_amount_max = 1.15
			parts.color = Color(r_col.lightened(0.3).r, r_col.lightened(0.3).g, r_col.lightened(0.3).b, 0.85)
			reveal_wrap.add_child(parts)

		var main_hb := HBoxContainer.new()
		main_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		main_hb.add_theme_constant_override("separation", 12)
		reveal_wrap.add_child(main_hb)

		# Left Half: Large Rotating 360° 3D Weapon
		var stage_holder := Control.new()
		stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_holder.size_flags_stretch_ratio = 0.50
		main_hb.add_child(stage_holder)
		var win_stage := WeaponStage3D.new()
		win_stage.setup(w_wid, w_sid, r_col, 0.0, Callable(), true, rev_bg)
		stage_holder.add_child(win_stage)

		# Right Half: CS2 Spec Sheet + 3 Spacious Drop Action Buttons (2 rows)
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.size_flags_stretch_ratio = 0.50
		info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		info_vb.add_theme_constant_override("separation", 5)
		main_hb.add_child(info_vb)

		var tag_hb := HBoxContainer.new()
		tag_hb.add_theme_constant_override("separation", 6)
		info_vb.add_child(tag_hb)
		var r_pill := PanelContainer.new()
		r_pill.add_theme_stylebox_override("panel", _panel_style(Color(r_col.r, r_col.g, r_col.b, 0.25), r_col, 1, 1, 2, 4))
		tag_hb.add_child(r_pill)
		var rp_l := Label.new()
		rp_l.text = " %s " % rar
		rp_l.add_theme_font_size_override("font_size", 10)
		rp_l.add_theme_color_override("font_color", r_col.lightened(0.25))
		r_pill.add_child(rp_l)

		var q_pill := Label.new()
		q_pill.text = " %s " % qc
		var qsb := StyleBoxFlat.new()
		qsb.bg_color = qcol
		qsb.set_corner_radius_all(2)
		qsb.content_margin_left = 5.0
		qsb.content_margin_right = 5.0
		q_pill.add_theme_stylebox_override("normal", qsb)
		q_pill.add_theme_color_override("font_color", COL_BG_DARK)
		q_pill.add_theme_font_size_override("font_size", 10)
		tag_hb.add_child(q_pill)

		var saved_l := Label.new()
		saved_l.text = "ENVIADA AO INVENTÁRIO 3D"
		saved_l.add_theme_font_size_override("font_size", 9)
		saved_l.add_theme_color_override("font_color", COL_EMERALD)
		tag_hb.add_child(saved_l)

		var title_l := Label.new()
		title_l.text = "%s | %s" % [str(winner["weapon"]["name"]), str(winner["skin"]["name"])]
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD
		title_l.add_theme_font_size_override("font_size", 16)
		title_l.add_theme_color_override("font_color", COL_TEXT)
		info_vb.add_child(title_l)

		var spec_l := Label.new()
		spec_l.text = "%s [%s]  •  Pattern #%d  •  Float %.6f" % [qname, qc, ser, flt]
		spec_l.autowrap_mode = TextServer.AUTOWRAP_WORD
		spec_l.add_theme_font_size_override("font_size", 11)
		spec_l.add_theme_color_override("font_color", qcol)
		info_vb.add_child(spec_l)
		info_vb.add_child(_make_wear_strip(flt, 5.0))

		var results_arr: Array = res_dict["results"]
		if results_arr.size() > 1:
			var multi_hb := HBoxContainer.new()
			multi_hb.add_theme_constant_override("separation", 4)
			info_vb.add_child(multi_hb)
			for r_idx in results_arr.size():
				var r_it: Dictionary = results_arr[r_idx]
				var r_sid2 := str(r_it["skin_id"])
				var r_wid2 := str(r_it["weapon_id"])
				var rc2: Color = GameData.RARITY_COLORS.get(str(r_it["rarity"]), Color.WHITE)
				var ch_b := Button.new()
				ch_b.text = "#%d %s" % [r_idx + 1, str(r_it["skin"]["name"])]
				ch_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ch_b.clip_text = true
				ch_b.add_theme_font_size_override("font_size", 10)
				var active_d := (r_sid2 == w_sid and r_wid2 == w_wid)
				style_btn(ch_b, Color(rc2.r, rc2.g, rc2.b, 0.25) if active_d else COL_PANEL, rc2 if active_d else COL_BORDER, Color.WHITE if active_d else rc2.lightened(0.2), 4, 3)
				ch_b.pressed.connect(func():
					res_dict["winner"] = r_it
					on_preview_item.call("", "__refresh_reveal__")
				)
				multi_hb.add_child(ch_b)

		# 3 Clear Bottom Reveal Buttons in spacious 2 rows:
		# Row 1: Wide [E] EQUIPAR AGORA | Row 2: ABRIR OUTRA + CONCLUIR
		var is_cur_equipped := (GameData.get_equipped_weapon() == w_wid and GameData.get_weapon_skin_id(w_wid) == w_sid)
		var eq_btn := Button.new()
		eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq_btn.custom_minimum_size = Vector2(0, 34)
		if is_cur_equipped:
			eq_btn.disabled = true
			style_btn(eq_btn, Color("#0E291C"), COL_EMERALD, Color("#86EFAC"), 8, 4)
			icon_btn_row(eq_btn, "check", Color("#86EFAC"), COL_EMERALD, "EQUIPADA NO LOADOUT", 12, Vector2(13, 13), 6)
		else:
			style_btn(eq_btn, Color("#15803D"), Color("#4ADE80"), Color.WHITE, 8, 4)
			icon_btn_row(eq_btn, "bolt", Color.WHITE, Color("#FEF08A"), "[E] EQUIPAR AGORA", 12, Vector2(13, 13), 6)
			eq_btn.pressed.connect(func(): on_equip_drop.call(w_wid, w_sid))
		info_vb.add_child(eq_btn)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		info_vb.add_child(btn_row)

		var ag_btn := Button.new()
		ag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ag_btn.custom_minimum_size = Vector2(0, 30)
		if my_coins >= unit_cost:
			style_btn(ag_btn, COL_COD_ORANGE, Color("#FDBA74"), Color("#0B0E14"), 8, 3)
			icon_btn_row(ag_btn, "crate", Color("#0B0E14"), Color.WHITE, "ABRIR OUTRA • %d" % unit_cost, 11, Vector2(12, 12), 5)
			ag_btn.pressed.connect(func(): on_open.call(crate_id, 1))
		else:
			ag_btn.disabled = true
			style_btn(ag_btn, Color("#151924"), Color("#262E40"), Color("#64748B"), 8, 3)
			icon_btn_row(ag_btn, "lock", Color("#64748B"), Color("#475569"), "FALTA %d MOEDAS" % (unit_cost - my_coins), 10, Vector2(11, 11), 4)
		btn_row.add_child(ag_btn)

		var done_b := Button.new()
		done_b.text = "CONCLUIR"
		done_b.custom_minimum_size = Vector2(96, 30)
		style_btn(done_b, Color("#181E2C"), Color("#334155"), COL_TEXT, 8, 3)
		done_b.add_theme_font_size_override("font_size", 11)
		done_b.pressed.connect(on_back)
		btn_row.add_child(done_b)

		# Brief Cinematographic Flash Overlay on First Reveal
		if bool(spin_state.get("just_finished", false)) and DisplayServer.get_name() != "headless":
			spin_state["just_finished"] = false
			var flash := ColorRect.new()
			flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			flash.color = Color(r_col.r, r_col.g, r_col.b, 0.72)
			flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			reveal_wrap.add_child(flash)
			var tw := flash.create_tween()
			tw.tween_property(flash, "modulate:a", 0.0, 0.55)
			tw.tween_callback(func():
				if is_instance_valid(flash):
					flash.queue_free()
			)
	else:
		# ---- PREVIEW SHOWCASE (CRATE 3D OR CLICKED ITEM 3D) ----
		var pv_wid := str(spin_state.get("preview_weapon_id", ""))
		var pv_sid := str(spin_state.get("preview_skin_id", ""))
		var show_wep := (pv_wid != "" and pv_sid != "")
		var c_vb := VBoxContainer.new()
		c_vb.add_theme_constant_override("separation", 6)
		center_panel.add_child(c_vb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		c_vb.add_child(top_r)

		top_r.add_child(icon_ctrl("orbit", acc, COL_COD_ORANGE, Vector2(14, 14)))
		var c_name := Label.new()
		if show_wep:
			var sk_d := GameData.get_skin_bonuses(pv_sid)
			var wp_d: Dictionary = GameData.WEAPONS.get(pv_wid, GameData.WEAPONS["ak47"])
			var wrcol: Color = GameData.RARITY_COLORS.get(str(sk_d["rarity"]), COL_GOLD)
			c_name.text = "PRÉVIA 3D: %s | %s [%s]" % [str(wp_d["name"]), str(sk_d["name"]), str(sk_d["rarity"])]
			c_name.add_theme_color_override("font_color", wrcol.lightened(0.2))
		else:
			c_name.text = "%s — ARRASTE PARA GIRAR • CLIQUE NOS ITENS ABAIXO PARA VER EM 3D" % str(crate["name"]).to_upper()
			c_name.add_theme_color_override("font_color", COL_TEXT)
		c_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_name.clip_text = true
		c_name.add_theme_font_size_override("font_size", 11)
		top_r.add_child(c_name)

		if show_wep and on_preview_item.is_valid():
			var rst_b := Button.new()
			rst_b.custom_minimum_size = Vector2(124, 26)
			style_btn(rst_b, Color("#171E2C"), acc, COL_TEXT, 6, 3)
			icon_btn_row(rst_b, "crate", COL_TEXT, acc, "VER CAIXA 3D", 10, Vector2(12, 12), 4)
			rst_b.pressed.connect(func(): on_preview_item.call("", ""))
			top_r.add_child(rst_b)

		var stage_ctrl := _make_weapon_stage(pv_wid, pv_sid, acc, 200.0, Callable(), true) if show_wep else _make_crate_stage(crate, 200.0, Callable(), true, 0.34)
		stage_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c_vb.add_child(stage_ctrl)

	# 3. Right Action Buttons: Atomic Buy CTA / Locked State / Back
	var act_panel := PanelContainer.new()
	act_panel.custom_minimum_size = Vector2(246, 0)
	act_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 2, 2, 3, 12))
	top_hbox.add_child(act_panel)

	var avb := VBoxContainer.new()
	avb.alignment = BoxContainer.ALIGNMENT_CENTER
	avb.add_theme_constant_override("separation", 10)
	act_panel.add_child(avb)

	var bal_info := Label.new()
	bal_info.text = "SEU SALDO ATUAL: %d MOEDAS" % my_coins
	bal_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bal_info.add_theme_font_size_override("font_size", 11)
	bal_info.add_theme_color_override("font_color", Color("#FCD34D"))
	avb.add_child(bal_info)

	var buy1_btn := Button.new()
	buy1_btn.custom_minimum_size = Vector2(0, 52)
	if is_spinning:
		buy1_btn.disabled = true
		style_btn(buy1_btn, Color("#151924"), Color("#262E40"), Color("#64748B"))
		icon_btn_row(buy1_btn, "orbit", Color("#64748B"), COL_COD_ORANGE, "SORTEANDO...", 12)
	elif my_coins >= unit_cost:
		style_btn(buy1_btn, COL_COD_ORANGE, Color("#FDBA74"), Color("#0B0E14"))
		icon_btn_row(buy1_btn, "crate", Color("#0B0E14"), Color.WHITE, "COMPRAR E ABRIR\n%d MOEDAS" % unit_cost, 12, Vector2(16, 16), 7)
		buy1_btn.pressed.connect(func(): on_open.call(crate_id, 1))
	else:
		buy1_btn.disabled = true
		style_btn(buy1_btn, Color("#161B26"), Color("#2A3244"), Color("#64748B"), 10, 5)
		icon_btn_row(buy1_btn, "lock", Color("#94A3B8"), Color("#64748B"), "MOEDAS INSUFICIENTES\n(FALTAM %d MOEDAS)" % (unit_cost - my_coins), 10, Vector2(13, 13), 6)
	avb.add_child(buy1_btn)

	var buy3_btn := Button.new()
	buy3_btn.custom_minimum_size = Vector2(0, 40)
	if is_spinning:
		buy3_btn.disabled = true
		style_btn(buy3_btn, Color("#151924"), Color("#262E40"), Color("#64748B"))
		icon_btn_row(buy3_btn, "crate", Color("#64748B"), Color("#475569"), "ABRIR ×3 • %d (-10%%)" % cost3, 11)
	elif my_coins >= cost3:
		style_btn(buy3_btn, Color("#1E293B"), COL_GOLD, Color("#FDE68A"))
		icon_btn_row(buy3_btn, "coin", Color("#FDE68A"), COL_GOLD, "ABRIR ×3 • %d (-10%%)" % cost3, 12, Vector2(14, 14), 6)
		buy3_btn.pressed.connect(func(): on_open.call(crate_id, 3))
	else:
		buy3_btn.disabled = true
		style_btn(buy3_btn, Color("#151924"), Color("#262E40"), Color("#64748B"))
		icon_btn_row(buy3_btn, "lock", Color("#64748B"), Color("#475569"), "×3 • FALTA %d MOEDAS" % (cost3 - my_coins), 11, Vector2(13, 13), 5)
	avb.add_child(buy3_btn)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(0, 34)
	style_btn(back_btn, Color("#161B26"), Color("#334155"), COL_TEXT)
	icon_btn_row(back_btn, "close", COL_TEXT, COL_MUTED, "VOLTAR ÀS CAIXAS", 11, Vector2(12, 12), 5)
	back_btn.pressed.connect(on_back)
	avb.add_child(back_btn)

	# ==================== BOTTOM: CONTEÚDO DA CAIXA (ORDENADO POR RARIDADE) ====================
	var cont_hb := HBoxContainer.new()
	cont_hb.add_theme_constant_override("separation", 8)
	root.add_child(cont_hb)
	cont_hb.add_child(icon_ctrl("eye", COL_COD_ORANGE, COL_GOLD, Vector2(14, 14)))
	var cont_lbl := Label.new()
	cont_lbl.text = "CONTEÚDO DA CAIXA (%d SKINS — ORDENADAS POR RARIDADE • CLIQUE PARA PRÉVIA 3D):" % entries.size()
	cont_lbl.add_theme_font_size_override("font_size", 12)
	cont_lbl.add_theme_color_override("font_color", COL_GOLD)
	cont_hb.add_child(cont_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	var items_grid := GridContainer.new()
	items_grid.columns = 5 if _calc_catalog_cols(root) >= 4 else 4
	items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_grid.add_theme_constant_override("h_separation", 8)
	items_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(items_grid)

	for e: Dictionary in entries:
		items_grid.add_child(_build_skin_mini_card(e, 180, 148, owned_map, true, hide_sids, on_preview_item))

static func _build_skin_mini_card(e: Dictionary, w_px: int, h_px: int, owned_map: Dictionary, show_owned: bool, hide_sids: Array, on_preview_item: Callable) -> VBoxContainer:
	var rarity := str(e["rarity"])
	var rcol: Color = GameData.RARITY_COLORS.get(rarity, Color.WHITE)
	var sk: Dictionary = e["skin"]
	var wep: Dictionary = e["weapon"]
	var sid := str(e["skin_id"])
	var wid := str(e["weapon_id"])
	var is_owned := show_owned and bool(owned_map.get(sid, false)) and not hide_sids.has(sid)

	var outer := VBoxContainer.new()
	outer.custom_minimum_size = Vector2(w_px, h_px)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 0)

	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 3)
	top_bar.color = rcol
	outer.add_child(top_bar)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 0, 2, 2, 7))
	outer.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 4)
	vb.add_child(top)

	var r_l := Label.new()
	r_l.text = rarity
	r_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_l.clip_text = true
	r_l.add_theme_font_size_override("font_size", 9)
	r_l.add_theme_color_override("font_color", rcol.lightened(0.2))
	top.add_child(r_l)

	if is_owned:
		var o_hb := HBoxContainer.new()
		o_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		o_hb.add_theme_constant_override("separation", 2)
		top.add_child(o_hb)
		o_hb.add_child(icon_ctrl("check", COL_EMERALD, Color("#86EFAC"), Vector2(9, 9)))
		var ol := Label.new()
		ol.text = "OBTIDA"
		ol.add_theme_font_size_override("font_size", 8)
		ol.add_theme_color_override("font_color", COL_EMERALD)
		o_hb.add_child(ol)

	if e.has("pct"):
		var pct_lbl := Label.new()
		pct_lbl.text = "%.1f%%" % float(e["pct"])
		pct_lbl.add_theme_color_override("font_color", COL_MUTED)
		pct_lbl.add_theme_font_size_override("font_size", 9)
		top.add_child(pct_lbl)

	# Cached 3D Render on Radial Glow Backdrop (0 SubViewports inside 42-card Roulette!)
	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_panel.clip_contents = true
	preview_panel.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, Color("#1D2536"), 1, 1, 2, 0))
	vb.add_child(preview_panel)

	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = _get_radial_bg_tex(rcol, 0.25)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_panel.add_child(bg)

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_panel.add_child(tr)
	Preview3DService.bind_weapon_3d(tr, wid, sid)

	var wep_lbl := Label.new()
	wep_lbl.text = str(wep["name"])
	wep_lbl.add_theme_font_size_override("font_size", 11)
	wep_lbl.add_theme_color_override("font_color", COL_TEXT)
	wep_lbl.clip_text = true
	wep_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(wep_lbl)

	var sk_lbl := Label.new()
	sk_lbl.text = str(sk["name"])
	sk_lbl.add_theme_font_size_override("font_size", 10)
	sk_lbl.add_theme_color_override("font_color", rcol.lightened(0.2))
	sk_lbl.clip_text = true
	sk_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(sk_lbl)

	if on_preview_item.is_valid():
		var hit_btn := Button.new()
		hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit_btn.tooltip_text = "Pré-visualizar %s | %s em 3D" % [str(wep["name"]), str(sk["name"])]
		hit_btn.pressed.connect(func():
			AudioSynth.play_ui_confirm()
			on_preview_item.call(wid, sid)
		)
		card.add_child(hit_btn)

	return outer

# ==============================================================================
# TAB 2: CATÁLOGO "SKINS & RARIDADES" (CALLING CARDS AAA + FILTROS + INSPEÇÃO 3D)
# ==============================================================================
static func build_catalog_toolbar(bar: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	for c in bar.get_children():
		bar.remove_child(c)
		c.queue_free()

	var total_skins := GameData.WEAPON_SKINS.size()
	var owned_map: Dictionary = GameData.save_data["owned_skins"]
	var unlocked_cnt := 0
	for sid: String in GameData.WEAPON_SKINS.keys():
		if bool(owned_map.get(sid, false)):
			unlocked_cnt += 1

	# Row 1: Collection Progress Bar + Rarity Drop Legend
	var top_p := PanelContainer.new()
	top_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 1, 1, 3, 10))
	bar.add_child(top_p)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 14)
	top_p.add_child(r1)

	var prog_vb := VBoxContainer.new()
	prog_vb.custom_minimum_size = Vector2(340, 0)
	prog_vb.add_theme_constant_override("separation", 4)
	r1.add_child(prog_vb)

	var p_lbl := Label.new()
	p_lbl.text = "CATÁLOGO DO ARSENAL • %d / %d SKINS DESBLOQUEADAS" % [unlocked_cnt, total_skins]
	p_lbl.add_theme_font_size_override("font_size", 11)
	p_lbl.add_theme_color_override("font_color", COL_GOLD)
	prog_vb.add_child(p_lbl)

	var pbar_bg := ColorRect.new()
	pbar_bg.custom_minimum_size = Vector2(0, 6)
	pbar_bg.color = Color("#181E2B")
	prog_vb.add_child(pbar_bg)
	var pbar_fg := ColorRect.new()
	pbar_fg.color = COL_COD_ORANGE
	pbar_fg.anchor_right = clampf(float(unlocked_cnt) / maxf(1.0, float(total_skins)), 0.02, 1.0)
	pbar_fg.anchor_bottom = 1.0
	pbar_bg.add_child(pbar_fg)

	var leg_sp := Control.new()
	leg_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(leg_sp)

	var leg_hb := HBoxContainer.new()
	leg_hb.add_theme_constant_override("separation", 8)
	r1.add_child(leg_hb)
	for rk: String in ["COMUM", "INCOMUM", "RARA", "ÉPICA", "LENDÁRIA", "MÍTICA"]:
		var rcol: Color = GameData.RARITY_COLORS.get(rk, Color.WHITE)
		var l_item := HBoxContainer.new()
		l_item.add_theme_constant_override("separation", 4)
		leg_hb.add_child(l_item)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(7, 7)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = rcol
		l_item.add_child(dot)
		var ll := Label.new()
		ll.text = "%s (%s)" % [rk, str(RARITY_BASE_RATES.get(rk, ""))]
		ll.add_theme_font_size_override("font_size", 9)
		ll.add_theme_color_override("font_color", rcol.lightened(0.2))
		l_item.add_child(ll)

	# Row 2: Search + Rarity Chips + Weapon Type + Origin Crate Dropdowns
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	bar.add_child(r2)

	var search_in := LineEdit.new()
	search_in.name = "CatalogSearchInput"
	search_in.placeholder_text = "Buscar skin, arma ou caixa..."
	search_in.text = str(state.get("search", ""))
	search_in.custom_minimum_size = Vector2(215, 32)
	search_in.add_theme_font_size_override("font_size", 11)
	_style_input(search_in)
	r2.add_child(search_in)

	var active_rar := str(state.get("rarity", "TODAS"))
	var chips_hb := HBoxContainer.new()
	chips_hb.add_theme_constant_override("separation", 4)
	r2.add_child(chips_hb)
	for rk: String in RARITY_KEYS:
		var is_on := (rk == active_rar)
		var rc: Color = COL_COD_ORANGE if rk == "TODAS" else GameData.RARITY_COLORS.get(rk, Color.WHITE)
		var b := Button.new()
		b.text = rk
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_font_size_override("font_size", 10)
		style_btn(b, Color(rc.r, rc.g, rc.b, 0.25) if is_on else COL_PANEL_DEEP, rc if is_on else COL_BORDER, Color.WHITE if is_on else rc.lightened(0.25), 7, 4)
		var rk_cap: String = rk
		b.pressed.connect(func():
			AudioSynth.play_ui_tab()
			callbacks["on_filter"].call({"rarity": rk_cap})
		)
		chips_hb.add_child(b)

	var wt_opt := OptionButton.new()
	wt_opt.custom_minimum_size = Vector2(146, 32)
	wt_opt.add_theme_font_size_override("font_size", 11)
	style_btn(wt_opt, COL_PANEL_DEEP, COL_BORDER, COL_TEXT, 8, 4)
	var wt_modes := [
		["all", "Todas as Armas"],
		["rifle", "Fuzis"],
		["pistol", "Pistolas"],
		["smg", "SMGs"],
		["shotgun", "Escopetas"],
		["sniper", "Snipers"],
	]
	var cur_wt := str(state.get("weapon_type", "all"))
	var wt_sel := 0
	for i in wt_modes.size():
		wt_opt.add_item(str(wt_modes[i][1]), i)
		if str(wt_modes[i][0]) == cur_wt:
			wt_sel = i
	wt_opt.selected = wt_sel
	wt_opt.item_selected.connect(func(idx: int):
		callbacks["on_filter"].call({"weapon_type": str(wt_modes[idx][0])})
	)
	r2.add_child(wt_opt)

	var cr_opt := OptionButton.new()
	cr_opt.custom_minimum_size = Vector2(182, 32)
	cr_opt.clip_text = true
	cr_opt.add_theme_font_size_override("font_size", 11)
	style_btn(cr_opt, COL_PANEL_DEEP, COL_BORDER, COL_TEXT, 8, 4)
	var cr_modes: Array = [["all", "Todas as Caixas"]]
	for c: Dictionary in GameData.SKIN_CRATES:
		cr_modes.append([str(c["id"]), str(c["name"])])
	cr_modes.append(["__default__", "Arsenal Padrão"])
	var cur_cr := str(state.get("crate_id", "all"))
	var cr_sel := 0
	for j in cr_modes.size():
		cr_opt.add_item(str(cr_modes[j][1]), j)
		if str(cr_modes[j][0]) == cur_cr:
			cr_sel = j
	cr_opt.selected = cr_sel
	cr_opt.item_selected.connect(func(idx: int):
		callbacks["on_filter"].call({"crate_id": str(cr_modes[idx][0])})
	)
	r2.add_child(cr_opt)

	var f_sp := Control.new()
	f_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(f_sp)

	var has_f := (active_rar != "TODAS" or cur_wt != "all" or cur_cr != "all" or str(state.get("search", "")).strip_edges() != "")
	if has_f:
		var clr_b := Button.new()
		clr_b.custom_minimum_size = Vector2(82, 32)
		style_btn(clr_b, Color("#1A1F2B"), Color("#475569"), COL_TEXT, 8, 4)
		icon_btn_row(clr_b, "close", COL_TEXT, COL_MUTED, "LIMPAR", 10, Vector2(11, 11), 4)
		clr_b.pressed.connect(func():
			callbacks["on_filter"].call({"rarity": "TODAS", "weapon_type": "all", "crate_id": "all", "search": ""})
		)
		r2.add_child(clr_b)

	# Debounced search input preserving LineEdit focus
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.16
	bar.add_child(timer)
	timer.timeout.connect(func():
		callbacks["on_filter"].call({"search": search_in.text}, false)
	)
	search_in.text_changed.connect(func(_txt: String):
		timer.start()
	)
	search_in.text_submitted.connect(func(txt: String):
		timer.stop()
		callbacks["on_filter"].call({"search": txt}, false)
	)

static func build_catalog_grid(grid: GridContainer, state: Dictionary, callbacks: Dictionary) -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()

	grid.columns = _calc_catalog_cols(grid)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)

	var owned_map: Dictionary = GameData.save_data["owned_skins"]
	var rarity_f := str(state.get("rarity", "TODAS"))
	var wt_f := str(state.get("weapon_type", "all"))
	var cr_f := str(state.get("crate_id", "all"))
	var q_txt := str(state.get("search", "")).strip_edges().to_lower()

	var matching: Array[String] = []
	for sid: String in GameData.WEAPON_SKINS.keys():
		var sk: Dictionary = GameData.WEAPON_SKINS[sid]
		var rar := str(sk["rarity"])
		if rarity_f != "TODAS" and rar != rarity_f:
			continue
		if not _skin_matches_weapon_type(sid, wt_f):
			continue
		var origin_crates := _find_crates_for_skin(sid)
		if cr_f == "__default__":
			if not origin_crates.is_empty():
				continue
		elif cr_f != "all":
			var in_c := false
			for oc: Dictionary in origin_crates:
				if str(oc["id"]) == cr_f:
					in_c = true
					break
			if not in_c:
				continue
		var show_wid := _showcase_weapon_for_skin(sid, cr_f, wt_f)
		var wep_name := str(GameData.WEAPONS.get(show_wid, GameData.WEAPONS["rifle"])["name"])
		var origin_str := str(origin_crates[0]["name"]) if not origin_crates.is_empty() else "Arsenal Padrão"
		if q_txt != "":
			var hay := ("%s %s %s %s %s" % [wep_name, str(sk["name"]), origin_str, rar, str(sk.get("power_name", ""))]).to_lower()
			if not hay.contains(q_txt):
				continue
		matching.append(sid)

	matching.sort_custom(func(a: String, b: String) -> bool:
		var ra := int(RARITY_ORDER.get(str(GameData.WEAPON_SKINS[a]["rarity"]), 0))
		var rb := int(RARITY_ORDER.get(str(GameData.WEAPON_SKINS[b]["rarity"]), 0))
		if ra != rb:
			return ra > rb
		return str(GameData.WEAPON_SKINS[a]["name"]) < str(GameData.WEAPON_SKINS[b]["name"])
	)

	if matching.is_empty():
		var emp := Label.new()
		emp.text = "Nenhuma skin encontrada para os filtros selecionados."
		emp.add_theme_font_size_override("font_size", 14)
		emp.add_theme_color_override("font_color", COL_MUTED)
		grid.add_child(emp)
		return

	for sid: String in matching:
		var sk: Dictionary = GameData.WEAPON_SKINS[sid]
		var rar := str(sk["rarity"])
		var rcol: Color = GameData.RARITY_COLORS.get(rar, COL_MUTED)
		var owned := bool(owned_map.get(sid, false))
		var origin_crates := _find_crates_for_skin(sid)
		var first_crate_id := str(origin_crates[0]["id"]) if not origin_crates.is_empty() else ""
		var origin_label := str(origin_crates[0]["name"]).to_upper() if not origin_crates.is_empty() else "ARSENAL PADRÃO"
		var wid := _showcase_weapon_for_skin(sid, cr_f, wt_f)
		var wep_name := str(GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])["name"])

		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(220, 224)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_constant_override("separation", 0)

		var top_stripe := ColorRect.new()
		top_stripe.custom_minimum_size = Vector2(0, 3)
		top_stripe.color = rcol
		card.add_child(top_stripe)

		var body_p := PanelContainer.new()
		body_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var idle_sb := _panel_style(COL_PANEL, COL_BORDER, 0, 2, 2, 9)
		var hov_sb := _panel_style(Color("#171C28"), rcol.lerp(Color.WHITE, 0.14), 0, 2, 2, 9)
		body_p.add_theme_stylebox_override("panel", idle_sb)
		card.add_child(body_p)

		card.mouse_entered.connect(func():
			body_p.add_theme_stylebox_override("panel", hov_sb)
			AudioSynth.play_ui_hover()
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color(1.03, 1.03, 1.04, 1.0), 0.13)
		)
		card.mouse_exited.connect(func():
			body_p.add_theme_stylebox_override("panel", idle_sb)
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color.WHITE, 0.13)
		)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		body_p.add_child(vb)

		# Top Header: Compact Rarity Pill + Discrete OBTIDA Badge (never darkens preview!)
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		vb.add_child(top_r)

		var r_pill := PanelContainer.new()
		r_pill.add_theme_stylebox_override("panel", _panel_style(Color(rcol.r, rcol.g, rcol.b, 0.18), rcol.lerp(COL_BORDER, 0.4), 1, 1, 2, 3))
		top_r.add_child(r_pill)
		var r_l := Label.new()
		r_l.text = " %s " % rar
		r_l.add_theme_font_size_override("font_size", 9)
		r_l.add_theme_color_override("font_color", rcol.lightened(0.25))
		r_pill.add_child(r_l)

		var hdr_sp := Control.new()
		hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(hdr_sp)

		if owned:
			var o_pill := PanelContainer.new()
			o_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.24, 0.15, 0.85), COL_EMERALD, 1, 1, 2, 3))
			top_r.add_child(o_pill)
			var ohb := HBoxContainer.new()
			ohb.add_theme_constant_override("separation", 3)
			o_pill.add_child(ohb)
			ohb.add_child(icon_ctrl("check", Color("#86EFAC"), COL_EMERALD, Vector2(10, 10)))
			var ol := Label.new()
			ol.text = "OBTIDA"
			ol.add_theme_font_size_override("font_size", 9)
			ol.add_theme_color_override("font_color", Color("#DCFCE7"))
			ohb.add_child(ol)

		# Center 3D Weapon Showcase (UPDATE_ONCE idle / UPDATE_ALWAYS hover + radial rarity glow)
		var on_insp: Callable = func():
			AudioSynth.play_ui_confirm()
			callbacks["on_inspect_catalog"].call(wid, sid, first_crate_id)
		vb.add_child(_make_weapon_stage(wid, sid, rcol, 108.0, on_insp, false))

		# Footer: Strong White Weapon Name + Skin Name in Rarity Color + Discrete Origin
		var w_lbl := Label.new()
		w_lbl.text = wep_name.to_upper()
		w_lbl.clip_text = true
		w_lbl.add_theme_font_size_override("font_size", 13)
		w_lbl.add_theme_color_override("font_color", COL_TEXT)
		vb.add_child(w_lbl)

		var s_lbl := Label.new()
		s_lbl.text = str(sk["name"]).to_upper()
		s_lbl.clip_text = true
		s_lbl.add_theme_font_size_override("font_size", 11)
		s_lbl.add_theme_color_override("font_color", rcol.lightened(0.22))
		vb.add_child(s_lbl)

		var o_lbl := Label.new()
		o_lbl.text = origin_label
		o_lbl.clip_text = true
		o_lbl.add_theme_font_size_override("font_size", 9)
		o_lbl.add_theme_color_override("font_color", Color("#64748B"))
		vb.add_child(o_lbl)

		grid.add_child(card)

# ==============================================================================
# FULLSCREEN 3D INSPECT MODAL FOR CATALOG ("ShopModalLayer")
# ==============================================================================
static func build_catalog_inspect_modal(overlay_parent: Control, item: Dictionary, callbacks: Dictionary) -> void:
	if not is_instance_valid(overlay_parent):
		return
	var old_l := overlay_parent.get_node_or_null("ShopModalLayer")
	if is_instance_valid(old_l):
		overlay_parent.remove_child(old_l)
		old_l.queue_free()
	if item.is_empty():
		return

	var vp := overlay_parent.get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280, 720)
	if not overlay_parent.has_meta("_shop_modal_wired"):
		overlay_parent.set_meta("_shop_modal_wired", true)
		overlay_parent.visibility_changed.connect(func():
			if not is_instance_valid(overlay_parent):
				return
			var ml := overlay_parent.get_node_or_null("ShopModalLayer")
			if ml is Control:
				(ml as Control).visible = overlay_parent.visible
		)
		if vp != null:
			vp.size_changed.connect(func():
				if is_instance_valid(overlay_parent) and overlay_parent.get_viewport() != null:
					var ml := overlay_parent.get_node_or_null("ShopModalLayer")
					if ml is Control:
						(ml as Control).size = overlay_parent.get_viewport().get_visible_rect().size
			)

	var layer := Control.new()
	layer.name = "ShopModalLayer"
	layer.top_level = true
	layer.z_index = 42
	layer.position = Vector2.ZERO
	layer.size = vp_size
	layer.visible = overlay_parent.visible
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_parent.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.92)
	layer.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	layer.add_child(margin)

	var wid := str(item.get("weapon_id", "rifle"))
	var sid := str(item.get("skin_id", "standard"))
	var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
	var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
	var rar := str(sk["rarity"])
	var rcol: Color = GameData.RARITY_COLORS.get(rar, COL_MUTED)
	var owned := bool(GameData.save_data["owned_skins"].get(sid, false))
	var crates := _find_crates_for_skin(sid)
	var target_crate_id := str(item.get("crate_id", ""))
	if target_crate_id == "" and not crates.is_empty():
		target_crate_id = str(crates[0]["id"])
	var target_crate_name := str(GameData.get_crate_by_id(target_crate_id)["name"]) if target_crate_id != "" else ""

	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, rcol.lerp(COL_BORDER, 0.35), 2, 2, 4, 0))
	margin.add_child(shell)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	shell.add_child(hbox)

	# Left 70%: Full Interactive 3D Viewport
	var left_stage := Control.new()
	left_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_stage.size_flags_stretch_ratio = 0.70
	left_stage.clip_contents = true
	hbox.add_child(left_stage)

	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bg_tex.texture = _get_radial_bg_tex(rcol, 0.32)
	left_stage.add_child(bg_tex)

	var stage3d := WeaponStage3D.new()
	stage3d.setup(wid, sid, rcol, 0.0, Callable(), true, bg_tex)
	left_stage.add_child(stage3d)

	var st_top := MarginContainer.new()
	st_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	st_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_top.add_theme_constant_override("margin_left", 14)
	st_top.add_theme_constant_override("margin_right", 14)
	st_top.add_theme_constant_override("margin_top", 12)
	left_stage.add_child(st_top)

	var st_hb := HBoxContainer.new()
	st_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hb.add_theme_constant_override("separation", 8)
	st_top.add_child(st_hb)

	var hint_p := PanelContainer.new()
	hint_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_p.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.07, 0.11, 0.80), COL_BORDER, 1, 1, 3, 6))
	st_hb.add_child(hint_p)
	var h_lbl := Label.new()
	h_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_lbl.text = "INSPEÇÃO 3D // ARRASTE PARA GIRAR 360° • SCROLL: ZOOM"
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	hint_p.add_child(h_lbl)

	var st_sp := Control.new()
	st_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_hb.add_child(st_sp)

	var light_state := {"dark": false}
	var light_btn := Button.new()
	light_btn.name = "CatalogLightToggleBtn"
	light_btn.custom_minimum_size = Vector2(188, 30)
	style_btn(light_btn, Color(0.07, 0.09, 0.14, 0.88), Color("#334155"), COL_TEXT, 8, 4)
	var l_txt := icon_btn_row(light_btn, "light", COL_TEXT, COL_GOLD, "LUZ: ESTÚDIO", 11, Vector2(13, 13), 6)
	light_btn.pressed.connect(func():
		light_state["dark"] = not bool(light_state["dark"])
		var d_on := bool(light_state["dark"])
		stage3d.apply_lighting_mode(d_on)
		l_txt.text = "LUZ: IN-GAME SOMBRIO" if d_on else "LUZ: ESTÚDIO"
	)
	st_hb.add_child(light_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESETAR CÂMERA"
	rst_btn.custom_minimum_size = Vector2(128, 30)
	rst_btn.add_theme_font_size_override("font_size", 11)
	style_btn(rst_btn, Color(0.07, 0.09, 0.14, 0.88), Color("#334155"), Color("#CBD5E1"), 8, 4)
	rst_btn.pressed.connect(func(): stage3d.reset_view())
	st_hb.add_child(rst_btn)

	# Right 30%: Tactical Blueprint Spec Sheet + Origin Crate Jump / Equip CTA
	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 0.30
	right_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 0, 0, 0, 16))
	hbox.add_child(right_p)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	right_p.add_child(rvb)

	var r_badge := PanelContainer.new()
	r_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r_badge.add_theme_stylebox_override("panel", _panel_style(Color(rcol.r, rcol.g, rcol.b, 0.20), rcol, 1, 1, 2, 4))
	rvb.add_child(r_badge)
	var rb_l := Label.new()
	rb_l.text = " %s " % rar
	rb_l.add_theme_font_size_override("font_size", 10)
	rb_l.add_theme_color_override("font_color", rcol.lightened(0.25))
	r_badge.add_child(rb_l)

	var wt_lbl := Label.new()
	wt_lbl.text = str(wep["name"]).to_upper()
	wt_lbl.add_theme_font_size_override("font_size", 20)
	wt_lbl.add_theme_color_override("font_color", COL_TEXT)
	wt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rvb.add_child(wt_lbl)

	var st_lbl := Label.new()
	st_lbl.text = str(sk["name"]).to_upper()
	st_lbl.add_theme_font_size_override("font_size", 14)
	st_lbl.add_theme_color_override("font_color", rcol.lightened(0.22))
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rvb.add_child(st_lbl)

	# Status Box: Owned vs Available in Origin Crate
	var st_box := PanelContainer.new()
	var st_col := COL_EMERALD if owned else COL_COD_ORANGE
	st_box.add_theme_stylebox_override("panel", _panel_style(Color(st_col.r, st_col.g, st_col.b, 0.14), st_col, 1, 1, 3, 9))
	rvb.add_child(st_box)
	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 6)
	st_box.add_child(shb)
	shb.add_child(icon_ctrl("check" if owned else "crate", Color.WHITE, st_col, Vector2(14, 14)))
	var stl := Label.new()
	stl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stl.autowrap_mode = TextServer.AUTOWRAP_WORD
	stl.add_theme_font_size_override("font_size", 11)
	if owned:
		stl.text = "VOCÊ POSSUI ESTA SKIN NO INVENTÁRIO 3D"
		stl.add_theme_color_override("font_color", Color("#DCFCE7"))
	elif target_crate_name != "":
		stl.text = "DISPONÍVEL NA CAIXA: %s" % target_crate_name.to_upper()
		stl.add_theme_color_override("font_color", Color("#FFEDD5"))
	else:
		stl.text = "ITEM PADRÃO DISPONÍVEL NO ARSENAL"
		stl.add_theme_color_override("font_color", COL_TEXT)
	shb.add_child(stl)

	# Combat Power & Attributes
	var attr_p := PanelContainer.new()
	attr_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	rvb.add_child(attr_p)
	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 4)
	attr_p.add_child(avb)
	var ah := Label.new()
	ah.text = "ESPECIFICAÇÕES & BÔNUS EM JOGO"
	ah.add_theme_font_size_override("font_size", 10)
	ah.add_theme_color_override("font_color", COL_GOLD)
	avb.add_child(ah)
	var p_name := str(sk.get("power_name", "")).strip_edges()
	var p_desc := str(sk.get("power_desc", "")).strip_edges()
	var albl := Label.new()
	albl.text = ("%s\n%s" % [p_name, p_desc]).strip_edges()
	albl.autowrap_mode = TextServer.AUTOWRAP_WORD
	albl.add_theme_font_size_override("font_size", 11)
	albl.add_theme_color_override("font_color", Color("#CBD5E1"))
	avb.add_child(albl)

	# Origin Crates List
	var orig_p := PanelContainer.new()
	orig_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	rvb.add_child(orig_p)
	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 4)
	orig_p.add_child(ovb)
	var oh := Label.new()
	oh.text = "ORIGEM NO ARSENAL"
	oh.add_theme_font_size_override("font_size", 10)
	oh.add_theme_color_override("font_color", COL_MUTED)
	ovb.add_child(oh)
	var cnames: Array[String] = []
	for oc: Dictionary in crates:
		cnames.append("%s (%d moedas)" % [str(oc["name"]), int(oc["cost"])])
	var olbl := Label.new()
	olbl.text = " • ".join(cnames) if not cnames.is_empty() else "Equipamento Padrão do Operador"
	olbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	olbl.add_theme_font_size_override("font_size", 11)
	olbl.add_theme_color_override("font_color", COL_TEXT)
	ovb.add_child(olbl)

	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(push)

	# Smart CTA
	if owned:
		var eq_b := Button.new()
		eq_b.custom_minimum_size = Vector2(0, 42)
		style_btn(eq_b, Color("#15803D"), Color("#4ADE80"), Color.WHITE)
		icon_btn_row(eq_b, "bolt", Color.WHITE, Color("#FEF08A"), "[E] EQUIPAR NO INVENTÁRIO", 12)
		eq_b.pressed.connect(func(): callbacks["on_equip_catalog"].call(wid, sid))
		rvb.add_child(eq_b)
	elif target_crate_id != "":
		var go_b := Button.new()
		go_b.custom_minimum_size = Vector2(0, 42)
		style_btn(go_b, COL_COD_ORANGE, Color("#FDBA74"), Color("#0B0E14"))
		icon_btn_row(go_b, "crate", Color("#0B0E14"), Color.WHITE, "IR PARA %s" % target_crate_name.to_upper(), 12)
		go_b.pressed.connect(func(): callbacks["on_go_crate"].call(target_crate_id))
		rvb.add_child(go_b)

	var close_b := Button.new()
	close_b.custom_minimum_size = Vector2(0, 36)
	style_btn(close_b, Color("#171E2C"), Color("#334155"), COL_TEXT)
	icon_btn_row(close_b, "close", COL_TEXT, COL_MUTED, "FECHAR [ESC]", 12)
	close_b.pressed.connect(func(): callbacks["on_close_inspect"].call())
	rvb.add_child(close_b)
