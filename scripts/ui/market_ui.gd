extends RefCounted
class_name MarketUI

## CS2 / CSFloat AAA P2P Market UI (MERCADO, VENDER, PERFIL, Fullscreen 3D Inspect & Buy Confirmation).
## Zero emojis, 60+ FPS SubViewport UPDATE_ONCE->hover UPDATE_ALWAYS, reactive in-place filtering.

const TactIcon := preload("res://scripts/ui/tactical_icon.gd")

const COL_BG_DARK := Color("#0B0E14")
const COL_PANEL := Color("#12161F")
const COL_PANEL_DEEP := Color("#0D1119")
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.08)
const COL_AMBER := Color("#FF6A00")
const COL_GOLD := Color("#F59E0B")
const COL_EMERALD := Color("#22C55E")

const WEAR_TIERS := [
	{"code": "FN", "name": "Nova de Fábrica", "min": 0.00, "max": 0.07, "color": Color("#22C55E")},
	{"code": "MW", "name": "Pouco Usada", "min": 0.07, "max": 0.15, "color": Color("#84CC16")},
	{"code": "FT", "name": "Testada em Campo", "min": 0.15, "max": 0.38, "color": Color("#EAB308")},
	{"code": "WW", "name": "Bem Desgastada", "min": 0.38, "max": 0.45, "color": Color("#F97316")},
	{"code": "BS", "name": "Veterana de Guerra", "min": 0.45, "max": 1.00, "color": Color("#EF4444")},
]

static var _bg_tex_cache: Dictionary = {}

## Shared studio WorldEnvironment with ProceduralSkyMaterial reflections (keeps clear bg) + ACES tonemap
static func _make_studio_env(amb_col: Color, amb_energy: float, exposure: float = 0.90) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var psky := ProceduralSkyMaterial.new()
	psky.sky_top_color = Color("#475569")
	psky.sky_horizon_color = Color("#1e293b")
	psky.ground_bottom_color = Color("#0f172a")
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

## CS2 studio radial gradient + edge vignette + tactical micro-grid per rarity color
class MarketStage3D extends SubViewportContainer:
	var _vp: SubViewport = null
	var _pivot: Node3D = null
	var _hovered: bool = false
	var _dragging: bool = false
	var _drag_dist: float = 0.0
	var _on_inspect: Callable = Callable()

	func setup(wid: String, sid: String, rcol: Color, stage_h: float, inspect_cb: Callable = Callable()) -> void:
		custom_minimum_size = Vector2(0, stage_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_on_inspect = inspect_cb

		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name() == "headless" else SubViewport.UPDATE_ONCE
		add_child(_vp)

		var stage := Node3D.new()
		_vp.add_child(stage)

		var we := WorldEnvironment.new()
		we.environment = MarketUI._make_studio_env(Color("#cbd5e1"), 0.72, 0.90)
		stage.add_child(we)

		var key_l := DirectionalLight3D.new()
		key_l.rotation_degrees = Vector3(-30.0, 36.0, 0.0)
		key_l.light_color = Color("#fff5e4")
		key_l.light_energy = 1.18
		stage.add_child(key_l)

		var rim_l := DirectionalLight3D.new()
		rim_l.rotation_degrees = Vector3(26.0, -138.0, 0.0)
		rim_l.light_color = rcol.lerp(Color("#bae6fd"), 0.50)
		rim_l.light_energy = 1.75
		stage.add_child(rim_l)

		var kicker_l := DirectionalLight3D.new()
		kicker_l.rotation_degrees = Vector3(-62.0, -150.0, 0.0)
		kicker_l.light_color = Color("#e2e8f0")
		kicker_l.light_energy = 0.88
		stage.add_child(kicker_l)

		var fill_l := DirectionalLight3D.new()
		fill_l.rotation_degrees = Vector3(14.0, 16.0, 0.0)
		fill_l.light_color = Color("#cbd5e1")
		fill_l.light_energy = 0.58
		stage.add_child(fill_l)

		var cam := Camera3D.new()
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.fov = 34.0
		cam.near = 0.04
		cam.position = Vector3(0.0, 0.02, 1.54)
		stage.add_child(cam)

		_pivot = Node3D.new()
		_pivot.rotation = Vector3(deg_to_rad(7.0), deg_to_rad(-44.0), deg_to_rad(3.0))
		stage.add_child(_pivot)

		var model := Node3D.new()
		Preview3DService.populate_weapon_node(model, wid, sid, 1.04)
		_pivot.add_child(model)

		set_process(false)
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
		var live := (_hovered or _dragging)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE
		set_process(live)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				_dragging = true
				_drag_dist = 0.0
				_sync_mode()
			else:
				var was_click := _dragging and _drag_dist < 6.0
				_dragging = false
				_sync_mode()
				if was_click and _on_inspect.is_valid():
					_on_inspect.call()
		elif event is InputEventMouseMotion and _dragging and is_instance_valid(_pivot):
			var mm := event as InputEventMouseMotion
			_drag_dist += mm.relative.length()
			_pivot.rotate_y(mm.relative.x * 0.015)
			_pivot.rotation.x = clampf(_pivot.rotation.x + mm.relative.y * 0.010, -0.55, 0.65)

	func _process(delta: float) -> void:
		if not is_instance_valid(_pivot):
			return
		if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_dragging = false
			_sync_mode()
			return
		if _hovered and not _dragging:
			_pivot.rotate_y(minf(delta, 0.05) * 0.50)

## Fullscreen CS2 Inspection 3D Stage (70% screen) with inertia orbit, scroll zoom, and Studio <-> Dark In-Game toggle
class InspectStage3D extends SubViewportContainer:
	var _vp: SubViewport = null
	var _cam: Camera3D = null
	var _pivot: Node3D = null
	var _env: Environment = null
	var _key_l: DirectionalLight3D = null
	var _rim_l: DirectionalLight3D = null
	var _fill_l: DirectionalLight3D = null
	var _studio_bg: TextureRect = null

	var _yaw: float = -0.78
	var _pitch: float = 0.10
	var _zoom: float = 1.38
	var _target_zoom: float = 1.38
	var _vel_yaw: float = 0.0
	var _vel_pitch: float = 0.0
	var _dragging: bool = false
	var _dark_mode: bool = false
	var _rcol: Color = Color("#F59E0B")

	func setup(wid: String, sid: String, rcol: Color, backdrop_rect: TextureRect) -> void:
		_rcol = rcol
		_studio_bg = backdrop_rect
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG

		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_2X if not OS.has_feature("web") else Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if DisplayServer.get_name() == "headless" else SubViewport.UPDATE_ALWAYS
		add_child(_vp)

		var stage := Node3D.new()
		_vp.add_child(stage)

		_env = MarketUI._make_studio_env(Color("#dbe4f0"), 0.75, 0.90)
		_env.glow_enabled = true
		_env.glow_intensity = 0.32
		_env.glow_bloom = 0.08
		var we := WorldEnvironment.new()
		we.environment = _env
		stage.add_child(we)

		_key_l = DirectionalLight3D.new()
		_key_l.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
		stage.add_child(_key_l)

		_rim_l = DirectionalLight3D.new()
		_rim_l.rotation_degrees = Vector3(24.0, -140.0, 0.0)
		stage.add_child(_rim_l)

		_fill_l = DirectionalLight3D.new()
		_fill_l.rotation_degrees = Vector3(12.0, 14.0, 0.0)
		stage.add_child(_fill_l)

		_cam = Camera3D.new()
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_cam.fov = 38.0
		_cam.near = 0.03
		_cam.position = Vector3(0.0, 0.03, _zoom)
		stage.add_child(_cam)

		_pivot = Node3D.new()
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
		stage.add_child(_pivot)

		var model := Node3D.new()
		Preview3DService.populate_weapon_node(model, wid, sid, 1.12)
		_pivot.add_child(model)
		apply_lighting_mode(false)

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
			_env.ambient_light_energy = 0.75
			_env.tonemap_exposure = 0.90
			_key_l.light_color = Color("#fff6e8")
			_key_l.light_energy = 1.25
			_rim_l.light_color = _rcol.lerp(Color("#bae6fd"), 0.50)
			_rim_l.light_energy = 1.75
			_fill_l.light_color = Color("#cbd5e1")
			_fill_l.light_energy = 0.62
			if is_instance_valid(_studio_bg):
				_studio_bg.modulate = Color.WHITE

	func reset_view() -> void:
		_yaw = -0.78
		_pitch = 0.10
		_target_zoom = 1.38
		_vel_yaw = 0.0
		_vel_pitch = 0.0

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_target_zoom = clampf(_target_zoom - 0.14, 0.78, 2.25)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_target_zoom = clampf(_target_zoom + 0.14, 0.78, 2.25)
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			_vel_yaw = mm.relative.x * 0.25
			_vel_pitch = mm.relative.y * 0.18
			_yaw += mm.relative.x * 0.012
			_pitch = clampf(_pitch + mm.relative.y * 0.009, -0.62, 0.62)

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_dragging = false
		_zoom = lerpf(_zoom, _target_zoom, clampf(dt * 12.0, 0.0, 1.0))
		if is_instance_valid(_cam):
			_cam.position = Vector3(0.0, 0.05, _zoom)
			_cam.look_at(Vector3.ZERO, Vector3.UP)
		if not _dragging:
			_yaw += _vel_yaw * dt + dt * 0.22
			_pitch = clampf(_pitch + _vel_pitch * dt, -0.62, 0.62)
			var damp := exp(-dt * 8.0)
			_vel_yaw *= damp
			_vel_pitch *= damp
		if is_instance_valid(_pivot):
			_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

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

static func _btn_style(bg: Color, border: Color, bw_bottom: int = 2, corner: int = 3, pad_h: int = 8, pad_v: int = 5) -> StyleBoxFlat:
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

static func _style_btn(btn: Control, bg: Color, border: Color, fg: Color = Color.WHITE, pad_h: int = 8, pad_v: int = 5) -> void:
	btn.add_theme_stylebox_override("normal", _btn_style(bg, border, 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", _btn_style(bg.lightened(0.10), border.lightened(0.14), 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.10), border, 1, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("focus", _btn_style(bg, border, 2, 3, pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", _btn_style(Color("#161B26"), Color("#293244"), 1, 3, pad_h, pad_v))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#64748B"))

static func _style_input(le: LineEdit) -> void:
	le.add_theme_stylebox_override("normal", _panel_style(Color("#090C13"), Color("#242C3D"), 1, 1, 3, 7))
	le.add_theme_stylebox_override("focus", _panel_style(Color("#0C121D"), COL_GOLD, 1, 2, 3, 7))
	le.add_theme_color_override("font_color", Color("#F8FAFC"))
	le.add_theme_color_override("font_placeholder_color", Color("#64748B"))

static func _icon(kind: String, col: Color, acc: Color, sz: Vector2 = Vector2(15, 15)) -> Control:
	var ic := TactIcon.new()
	ic.setup(kind, col, acc, sz, 1.7)
	return ic

static func _icon_btn_row(parent: Button, kind: String, col: Color, acc: Color, txt: String, font_sz: int = 12, sz: Vector2 = Vector2(14, 14), gap: int = 6) -> Label:
	parent.text = ""
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", gap)
	parent.add_child(hb)
	hb.add_child(_icon(kind, col, acc, sz))
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = txt
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	hb.add_child(l)
	return l

static func _wear_from_code(qcode: String) -> Dictionary:
	for wt in WEAR_TIERS:
		if str(wt["code"]) == qcode:
			return wt
	return WEAR_TIERS[2]

static func _qcolor(qcode: String) -> Color:
	return _wear_from_code(qcode)["color"] as Color

static func _split_title(wep_name: String, sk_name: String) -> Array[String]:
	var wn := wep_name.to_upper()
	var sn := sk_name.to_upper()
	if wn == sn or sn.is_empty():
		for pref in ["T12 ", "X50 ", "M338 "]:
			if wn.begins_with(pref):
				return [pref.strip_edges(), wn.substr(pref.length())]
		return [wn, "PADRÃO"]
	return [wn, sn]

static func _format_item_title(wep_name: String, sk_name: String) -> String:
	var parts := _split_title(wep_name, sk_name)
	return "%s | %s" % [parts[0], parts[1]]

static func _format_tx_date(raw: String) -> String:
	var s := raw.strip_edges()
	if s.length() >= 16 and s.substr(10, 1) == "T":
		var md := s.substr(5, 5).split("-")
		if md.size() == 2:
			return "%s/%s %s" % [md[1], md[0], s.substr(11, 5)]
	if s.length() == 11 and s.substr(5, 1) == "T":
		var md2 := s.substr(0, 5).split("-")
		if md2.size() == 2:
			return "%s/%s %s" % [md2[1], md2[0], s.substr(6, 5)]
	return s.replace("T", " ")

static func _get_studio_bg_tex(rcol: Color) -> ImageTexture:
	var key := rcol.to_html(false)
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
			var r := sqrt(nx * nx * 0.72 + ny * ny * 1.15)
			var glow := clampf(pow(maxf(0.0, 1.0 - r * 0.85), 1.8) * 0.34, 0.0, 0.34)
			var vig := clampf(1.0 - pow(minf(1.0, r * 0.82), 2.2) * 0.55, 0.40, 1.0)
			var grid_hit := ((x % 8 == 0) or (y % 8 == 0))
			var col := base.lerp(rcol, glow)
			col = Color(col.r * vig, col.g * vig, col.b * vig, 1.0)
			if grid_hit:
				col = col.lightened(0.05)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_bg_tex_cache[key] = tex
	return tex

static func _make_wear_strip(flt: float, h_px: float = 6.0) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(0, h_px + 4.0)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var track := HBoxContainer.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.offset_top = 2.0
	track.offset_bottom = -2.0
	track.add_theme_constant_override("separation", 0)
	holder.add_child(track)

	# Exact CS2 float intervals: FN 0.07, MW 0.08, FT 0.23, WW 0.07, BS 0.55
	for seg in [
		[0.07, Color("#22C55E")],
		[0.08, Color("#84CC16")],
		[0.23, Color("#EAB308")],
		[0.07, Color("#F97316")],
		[0.55, Color("#EF4444")],
	]:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.size_flags_stretch_ratio = float(seg[0])
		r.color = seg[1]
		track.add_child(r)

	var marker_wrap := HBoxContainer.new()
	marker_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	marker_wrap.add_theme_constant_override("separation", 0)
	var ratio := clampf(flt, 0.008, 0.992)
	var left_sp := Control.new()
	left_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sp.size_flags_stretch_ratio = ratio
	var pin := ColorRect.new()
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.custom_minimum_size = Vector2(2, h_px + 4.0)
	pin.color = Color("#FFFFFF")
	var right_sp := Control.new()
	right_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.size_flags_stretch_ratio = 1.0 - ratio
	marker_wrap.add_child(left_sp)
	marker_wrap.add_child(pin)
	marker_wrap.add_child(right_sp)
	holder.add_child(marker_wrap)
	return holder

static func _make_3d_stage(wid: String, sid: String, rcol: Color, stage_h: float, on_inspect: Callable = Callable()) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(0, stage_h)
	wrap.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, Color(1, 1, 1, 0.06), 1, 1, 3, 0))
	wrap.clip_contents = true

	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(layer)

	var bg := TextureRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = _get_studio_bg_tex(rcol)
	layer.add_child(bg)

	var st3d := MarketStage3D.new()
	st3d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st3d.setup(wid, sid, rcol, stage_h, on_inspect)
	layer.add_child(st3d)

	var orb_row := HBoxContainer.new()
	orb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	orb_row.offset_left = -56.0
	orb_row.offset_top = -20.0
	orb_row.offset_right = -6.0
	orb_row.offset_bottom = -4.0
	orb_row.alignment = BoxContainer.ALIGNMENT_END
	orb_row.add_theme_constant_override("separation", 3)
	layer.add_child(orb_row)
	orb_row.add_child(_icon("orbit", Color("#94A3B8"), rcol, Vector2(12, 12)))
	var ol := Label.new()
	ol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ol.text = "360"
	ol.add_theme_font_size_override("font_size", 9)
	ol.add_theme_color_override("font_color", Color("#94A3B8"))
	orb_row.add_child(ol)
	return wrap

static func _market_price_stats(skin_id: String) -> Dictionary:
	var prices: Array[int] = []
	for lst in MarketService.cached_listings:
		if str(lst.get("skin_id", "")) == skin_id:
			prices.append(int(lst.get("price", 0)))
	if prices.is_empty():
		return {"count": 0, "min": 0, "avg": 0}
	var sum := 0
	var mn := prices[0]
	for p in prices:
		sum += p
		mn = mini(mn, p)
	return {"count": prices.size(), "min": mn, "avg": int(round(float(sum) / float(prices.size())))}

static func build_auth_modal(root: VBoxContainer, status_msg: String, is_error: bool, on_login: Callable, on_register: Callable, on_close: Callable, auth_mode: String = "login", on_mode_change: Callable = Callable()) -> void:
	for c in root.get_children():
		c.queue_free()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	var auth_parent := root.get_parent()
	if auth_parent is PanelContainer:
		(auth_parent as PanelContainer).add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, COL_GOLD, 3, 2, 5, 22))

	var is_register := (auth_mode == "register")

	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_hb.add_theme_constant_override("separation", 8)
	root.add_child(hdr_hb)
	hdr_hb.add_child(_icon("lock", Color("#F8FAFC"), COL_GOLD, Vector2(20, 20)))
	var hdr := Label.new()
	hdr.text = "CONTA ONLINE — CODY ZOMBIES"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color("#F8FAFC"))
	hdr_hb.add_child(hdr)

	var sub := Label.new()
	sub.text = "Entre ou crie sua conta para acessar Multiplayer Online (Co-op), Mercado P2P e Passe de Batalha."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.add_theme_color_override("font_color", Color("#94A3B8"))
	sub.add_theme_font_size_override("font_size", 12)
	root.add_child(sub)

	# Mode tabs: ENTRAR NA CONTA (2 fields) vs CRIAR CONTA (3 fields)
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	root.add_child(mode_row)

	var tab_login := Button.new()
	tab_login.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_login.custom_minimum_size = Vector2(0, 36)
	_style_btn(tab_login, Color("#15803D") if not is_register else Color("#111724"), Color("#4ADE80") if not is_register else Color("#334155"), Color.WHITE if not is_register else Color("#94A3B8"))
	_icon_btn_row(tab_login, "check", Color.WHITE if not is_register else Color("#94A3B8"), Color("#86EFAC"), "ENTRAR NA CONTA", 12)
	tab_login.pressed.connect(func():
		if on_mode_change.is_valid():
			on_mode_change.call("login")
	)
	mode_row.add_child(tab_login)

	var tab_reg := Button.new()
	tab_reg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_reg.custom_minimum_size = Vector2(0, 36)
	_style_btn(tab_reg, Color("#1E3A5F") if is_register else Color("#111724"), Color("#3B82F6") if is_register else Color("#334155"), Color.WHITE if is_register else Color("#94A3B8"))
	_icon_btn_row(tab_reg, "operator", Color.WHITE if is_register else Color("#94A3B8"), Color("#93C5FD"), "CRIAR CONTA", 12, Vector2(15, 15), 6)
	tab_reg.pressed.connect(func():
		if on_mode_change.is_valid():
			on_mode_change.call("register")
	)
	mode_row.add_child(tab_reg)

	var user_lbl := Label.new()
	user_lbl.text = "Nickname (mín. 3 caracteres):" if is_register else "Nickname:"
	user_lbl.add_theme_font_size_override("font_size", 12)
	user_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	root.add_child(user_lbl)
	var user_edit := LineEdit.new()
	user_edit.name = "AuthUserInput"
	user_edit.placeholder_text = "Usuário"
	user_edit.custom_minimum_size = Vector2(0, 36)
	_style_input(user_edit)
	root.add_child(user_edit)

	var pw_lbl := Label.new()
	pw_lbl.text = "Senha (mín. 4 caracteres):" if is_register else "Senha:"
	pw_lbl.add_theme_font_size_override("font_size", 12)
	pw_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	root.add_child(pw_lbl)
	var pw_edit := LineEdit.new()
	pw_edit.name = "AuthPassInput"
	pw_edit.placeholder_text = "Digite sua senha..."
	pw_edit.secret = true
	pw_edit.custom_minimum_size = Vector2(0, 36)
	_style_input(pw_edit)
	root.add_child(pw_edit)

	var cpw_edit: LineEdit = null
	if is_register:
		var cpw_lbl := Label.new()
		cpw_lbl.text = "Confirmar Senha:"
		cpw_lbl.add_theme_font_size_override("font_size", 12)
		cpw_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
		root.add_child(cpw_lbl)
		cpw_edit = LineEdit.new()
		cpw_edit.name = "AuthConfirmPassInput"
		cpw_edit.placeholder_text = "Confirme sua senha..."
		cpw_edit.secret = true
		cpw_edit.custom_minimum_size = Vector2(0, 36)
		_style_input(cpw_edit)
		root.add_child(cpw_edit)

	if status_msg != "":
		var st := Label.new()
		st.text = status_msg
		st.autowrap_mode = TextServer.AUTOWRAP_WORD
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.add_theme_color_override("font_color", Color("#F87171") if is_error else Color("#4ADE80"))
		root.add_child(st)

	var submit_btn := Button.new()
	submit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	submit_btn.custom_minimum_size = Vector2(0, 42)
	if is_register:
		_style_btn(submit_btn, Color("#1E3A5F"), Color("#3B82F6"), Color.WHITE)
		_icon_btn_row(submit_btn, "operator", Color.WHITE, Color("#93C5FD"), "CRIAR CONTA", 13, Vector2(16, 16), 6)
		submit_btn.pressed.connect(func(): on_register.call(user_edit.text, pw_edit.text, cpw_edit.text))
		user_edit.text_submitted.connect(func(_t: String): pw_edit.grab_focus())
		pw_edit.text_submitted.connect(func(_t: String): cpw_edit.grab_focus())
		cpw_edit.text_submitted.connect(func(_t: String): on_register.call(user_edit.text, pw_edit.text, cpw_edit.text))
	else:
		_style_btn(submit_btn, Color("#15803D"), Color("#4ADE80"), Color.WHITE)
		_icon_btn_row(submit_btn, "check", Color.WHITE, Color("#86EFAC"), "ENTRAR NA CONTA", 13)
		submit_btn.pressed.connect(func(): on_login.call(user_edit.text, pw_edit.text))
		user_edit.text_submitted.connect(func(_t: String): pw_edit.grab_focus())
		pw_edit.text_submitted.connect(func(_t: String): on_login.call(user_edit.text, pw_edit.text))
	root.add_child(submit_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "VOLTAR AO MENU"
	cancel_btn.custom_minimum_size = Vector2(0, 34)
	_style_btn(cancel_btn, Color("#171C28"), Color("#334155"), Color("#CBD5E1"))
	cancel_btn.pressed.connect(on_close)
	root.add_child(cancel_btn)

static func build_market_view(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

	var overlay_parent := root.get_parent()
	if is_instance_valid(overlay_parent):
		for layer_nm: String in ["MarketModalLayer", "MarketToastLayer"]:
			var old_l := overlay_parent.get_node_or_null(layer_nm)
			if is_instance_valid(old_l):
				overlay_parent.remove_child(old_l)
				old_l.queue_free()

	root.add_theme_constant_override("separation", 7)
	var tab := str(state.get("tab", "buy"))

	# ==================== UNIFIED AAA HEADER ====================
	var hdr_panel := PanelContainer.new()
	hdr_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 1, 1, 4, 8))
	root.add_child(hdr_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	hdr_panel.add_child(top)

	var tabs_meta := [
		["buy", "MERCADO", "market", COL_AMBER],
		["sell", "VENDER", "tag", COL_GOLD],
		["profile", "PERFIL", "operator", COL_EMERALD],
	]
	for tm in tabs_meta:
		var tid := str(tm[0])
		var active := (tid == tab)
		var tcol: Color = tm[3]
		var tab_vb := VBoxContainer.new()
		tab_vb.add_theme_constant_override("separation", 2)
		top.add_child(tab_vb)

		var b := Button.new()
		b.custom_minimum_size = Vector2(124, 34)
		_style_btn(b, Color("#1A2232") if active else Color("#0F131C"), tcol if active else COL_BORDER, Color.WHITE if active else Color("#94A3B8"), 10, 4)
		_icon_btn_row(b, str(tm[2]), Color.WHITE if active else Color("#94A3B8"), tcol, str(tm[1]), 13, Vector2(14, 14), 6)
		b.pressed.connect(func(): callbacks["on_tab"].call(tid))
		tab_vb.add_child(b)

		var line := ColorRect.new()
		line.custom_minimum_size = Vector2(0, 2)
		line.color = tcol if active else Color.TRANSPARENT
		tab_vb.add_child(line)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	# Online / P2P compact account pill
	var acc_p := PanelContainer.new()
	acc_p.add_theme_stylebox_override("panel", _panel_style(Color("#0D121B"), Color(0.13, 0.77, 0.37, 0.35), 1, 1, 3, 6))
	top.add_child(acc_p)
	var acc_hb := HBoxContainer.new()
	acc_hb.add_theme_constant_override("separation", 6)
	acc_p.add_child(acc_hb)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = COL_EMERALD
	acc_hb.add_child(dot)
	var srv_lbl := Label.new()
	var mode_str := "LOBBY 01"
	srv_lbl.text = "%s • @%s" % [mode_str, MarketService.get_display_name()]
	srv_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	srv_lbl.add_theme_font_size_override("font_size", 11)
	acc_hb.add_child(srv_lbl)

	# Metallic gold wallet pill
	var wal_p := PanelContainer.new()
	wal_p.add_theme_stylebox_override("panel", _panel_style(Color("#1A140A"), Color("#D97706"), 1, 2, 3, 6))
	top.add_child(wal_p)
	var wal_hb := HBoxContainer.new()
	wal_hb.add_theme_constant_override("separation", 5)
	wal_p.add_child(wal_hb)
	wal_hb.add_child(_icon("coin", Color("#FEF08A"), COL_GOLD, Vector2(15, 15)))
	var wallet_lbl := Label.new()
	wallet_lbl.text = "%d MOEDAS" % int(GameData.save_data["coins"])
	wallet_lbl.add_theme_color_override("font_color", Color("#FCD34D"))
	wallet_lbl.add_theme_font_size_override("font_size", 13)
	wal_hb.add_child(wallet_lbl)

	var logout_btn := Button.new()
	logout_btn.text = "TROCAR CONTA"
	logout_btn.custom_minimum_size = Vector2(114, 34)
	logout_btn.add_theme_font_size_override("font_size", 11)
	_style_btn(logout_btn, Color("#151A25"), Color("#334155"), Color("#CBD5E1"), 8, 4)
	logout_btn.pressed.connect(callbacks["on_logout"])
	top.add_child(logout_btn)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(110, 34)
	_style_btn(close_btn, Color("#1A1418"), Color("#475569"), Color("#F8FAFC"), 8, 4)
	_icon_btn_row(close_btn, "close", Color("#F8FAFC"), Color("#94A3B8"), "VOLTAR [ESC]", 11, Vector2(12, 12), 5)
	close_btn.pressed.connect(callbacks["on_close"])
	top.add_child(close_btn)

	if tab == "buy":
		_build_buy_tab(root, state, callbacks)
	elif tab == "sell":
		_build_sell_tab(root, state, callbacks)
	else:
		_build_profile_tab(root, state, callbacks)

	# Render Fullscreen Edge-to-Edge Modals & Zero-Shift Floating Purchase Toast
	if is_instance_valid(overlay_parent):
		var vp := overlay_parent.get_viewport()
		var vp_rect := vp.get_visible_rect() if vp != null else Rect2(0, 0, 1280, 720)
		if not overlay_parent.has_meta("_mkt_layers_wired"):
			overlay_parent.set_meta("_mkt_layers_wired", true)
			overlay_parent.visibility_changed.connect(func():
				if not is_instance_valid(overlay_parent):
					return
				for lnm: String in ["MarketModalLayer", "MarketToastLayer"]:
					var lnode := overlay_parent.get_node_or_null(lnm)
					if lnode is Control:
						(lnode as Control).visible = overlay_parent.visible
			)
			if vp != null:
				vp.size_changed.connect(func():
					if not is_instance_valid(overlay_parent) or overlay_parent.get_viewport() == null:
						return
					var sz := overlay_parent.get_viewport().get_visible_rect().size
					var ml := overlay_parent.get_node_or_null("MarketModalLayer")
					if ml is Control:
						(ml as Control).size = sz
					var tl := overlay_parent.get_node_or_null("MarketToastLayer")
					if tl is Control:
						(tl as Control).size = Vector2(sz.x, 56.0)
				)
			overlay_parent.tree_exiting.connect(func(): _bg_tex_cache.clear())
		var insp_d: Dictionary = state.get("inspect_item", {})
		var buy_d: Dictionary = state.get("confirm_buy_listing", {})
		if not insp_d.is_empty() or not buy_d.is_empty():
			var mod_layer := Control.new()
			mod_layer.name = "MarketModalLayer"
			mod_layer.top_level = true
			mod_layer.z_index = 40
			mod_layer.position = Vector2.ZERO
			mod_layer.size = vp_rect.size
			mod_layer.visible = overlay_parent.visible
			mod_layer.mouse_filter = Control.MOUSE_FILTER_STOP
			overlay_parent.add_child(mod_layer)
			if not insp_d.is_empty():
				_build_inspect_modal(mod_layer, insp_d, callbacks)
			if not buy_d.is_empty():
				_build_buy_confirm_modal(mod_layer, buy_d, callbacks)

		var notice_txt := str(state.get("notice", ""))
		if notice_txt != "":
			var n_err := bool(state.get("notice_err", false))
			var toast_wrap := Control.new()
			toast_wrap.name = "MarketToastLayer"
			toast_wrap.top_level = true
			toast_wrap.z_index = 45
			toast_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			toast_wrap.position = Vector2.ZERO
			toast_wrap.size = Vector2(vp_rect.size.x, 56.0)
			toast_wrap.visible = overlay_parent.visible
			overlay_parent.add_child(toast_wrap)
			var toast_c := CenterContainer.new()
			toast_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			toast_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			toast_wrap.add_child(toast_c)
			var toast := PanelContainer.new()
			toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
			toast.add_theme_stylebox_override("panel", _panel_style(
				Color(0.22, 0.08, 0.09, 0.96) if n_err else Color(0.06, 0.21, 0.13, 0.96),
				Color("#F87171") if n_err else Color("#4ADE80"), 2, 2, 5, 8
			))
			toast_c.add_child(toast)
			var thb := HBoxContainer.new()
			thb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thb.add_theme_constant_override("separation", 8)
			toast.add_child(thb)
			thb.add_child(_icon("lock" if n_err else "check", Color.WHITE, Color("#FCA5A5") if n_err else Color("#4ADE80"), Vector2(15, 15)))
			var n_lbl := Label.new()
			n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			n_lbl.text = notice_txt
			n_lbl.add_theme_color_override("font_color", Color("#FECACA") if n_err else Color("#DCFCE7"))
			n_lbl.add_theme_font_size_override("font_size", 12)
			thb.add_child(n_lbl)
			if DisplayServer.get_name() != "headless":
				var tw := toast_wrap.create_tween()
				tw.tween_interval(3.0)
				tw.tween_property(toast_wrap, "modulate:a", 0.0, 0.35)
				tw.tween_callback(func():
					if is_instance_valid(toast_wrap):
						toast_wrap.queue_free()
				)

static func _calc_grid_cols(view_root: Control) -> int:
	var max_w := float(DisplayServer.window_get_size().x)
	if is_instance_valid(view_root) and view_root.get_viewport() != null:
		max_w = maxf(max_w, view_root.get_viewport().get_visible_rect().size.x)
	return 4 if max_w >= 1600.0 else 3

static func _compute_category_counts(listings: Array) -> Dictionary:
	var counts := {"all": listings.size(), "rifle": 0, "pistol": 0, "smg": 0, "shotgun": 0, "sniper": 0}
	for lst in listings:
		var wid := str(lst.get("weapon_id", "rifle"))
		var wt := str(GameData.WEAPONS.get(wid, {}).get("type", "rifle"))
		counts[wt] = int(counts.get(wt, 0)) + 1
	return counts

static func _active_filter_check(state: Dictionary) -> bool:
	return (
		str(state.get("search", "")).strip_edges() != ""
		or str(state.get("min_price", "")).strip_edges() != ""
		or str(state.get("max_price", "")).strip_edges() != ""
		or str(state.get("float_min", "")).strip_edges() != ""
		or str(state.get("float_max", "")).strip_edges() != ""
		or not (state.get("qcodes", []) as Array).is_empty()
		or str(state.get("qcode", "")) != ""
		or not (state.get("rarities", []) as Array).is_empty()
		or str(state.get("cat", "all")) != "all"
	)

static func _filter_and_sort_listings(state: Dictionary) -> Array[Dictionary]:
	var cur_cat := str(state.get("cat", "all"))
	var q_term := str(state.get("search", "")).strip_edges().to_lower()
	var pmin := maxi(0, int(str(state.get("min_price", "")))) if str(state.get("min_price", "")).is_valid_int() else 0
	var pmax := maxi(0, int(str(state.get("max_price", "")))) if str(state.get("max_price", "")).is_valid_int() else 999999999
	var fmin_str := str(state.get("float_min", "")).replace(",", ".")
	var fmax_str := str(state.get("float_max", "")).replace(",", ".")
	var fmin := clampf(float(fmin_str), 0.0, 1.0) if fmin_str.is_valid_float() else 0.0
	var fmax := clampf(float(fmax_str), 0.0, 1.0) if fmax_str.is_valid_float() else 1.0
	var qcodes: Array = state.get("qcodes", [])
	var legacy_qc := str(state.get("qcode", ""))
	if qcodes.is_empty() and legacy_qc != "":
		qcodes = [legacy_qc]
	var rar_filt: Array = state.get("rarities", [])

	var matching: Array[Dictionary] = []
	for lst in MarketService.cached_listings:
		var sid := str(lst.get("skin_id", ""))
		var wid := str(lst.get("weapon_id", "rifle"))
		var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
		var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
		var wtype := str(wep.get("type", "rifle"))
		if cur_cat != "all" and wtype != cur_cat:
			continue
		var l_qc := str(lst.get("qcode", "FT"))
		if not qcodes.is_empty() and not qcodes.has(l_qc):
			continue
		var rarity := str(sk["rarity"])
		if not rar_filt.is_empty() and not rar_filt.has(rarity):
			continue
		var price := int(lst.get("price", 0))
		if price < pmin or price > pmax:
			continue
		var flt := float(lst.get("float_val", 0.25))
		if flt < fmin - 0.000001 or flt > fmax + 0.000001:
			continue
		var hay := (str(sk["name"]) + " " + str(wep["name"]) + " " + str(lst.get("seller_display", ""))).to_lower()
		if q_term != "" and not (q_term in hay):
			continue
		matching.append(lst)

	var cur_msort := str(state.get("sort", "recent"))
	var r_rank := {"COMUM": 0, "INCOMUM": 1, "RARA": 2, "ÉPICA": 3, "LENDÁRIA": 4, "MÍTICA": 5}
	if cur_msort == "price_asc":
		matching.sort_custom(func(a, b): return int(a.get("price", 0)) < int(b.get("price", 0)))
	elif cur_msort == "price_desc":
		matching.sort_custom(func(a, b): return int(a.get("price", 0)) > int(b.get("price", 0)))
	elif cur_msort == "float":
		matching.sort_custom(func(a, b): return float(a.get("float_val", 0.5)) < float(b.get("float_val", 0.5)))
	elif cur_msort == "rarity":
		matching.sort_custom(func(a, b):
			var ra := int(r_rank.get(str(GameData.WEAPON_SKINS.get(str(a.get("skin_id", "")), {}).get("rarity", "COMUM")), 0))
			var rb := int(r_rank.get(str(GameData.WEAPON_SKINS.get(str(b.get("skin_id", "")), {}).get("rarity", "COMUM")), 0))
			return ra > rb
		)
	return matching

static func _populate_buy_grid(refs: Dictionary, state: Dictionary, callbacks: Dictionary) -> void:
	var grid: GridContainer = refs.get("grid")
	var count_lbl: Label = refs.get("count_lbl")
	var clr_btn: Button = refs.get("clr_btn")
	if not is_instance_valid(grid):
		return
	for ch in grid.get_children():
		grid.remove_child(ch)
		ch.queue_free()

	grid.columns = _calc_grid_cols(grid)
	var matching := _filter_and_sort_listings(state)
	if is_instance_valid(count_lbl):
		count_lbl.text = "%d %s listados no Mercado P2P — passe o mouse ou arraste em 3D" % [matching.size(), "item" if matching.size() == 1 else "itens"]
	if is_instance_valid(clr_btn):
		clr_btn.visible = _active_filter_check(state)

	var my_uname := MarketService.get_username()
	var my_coins := int(GameData.save_data["coins"])

	for lst in matching:
		var sid := str(lst.get("skin_id", ""))
		var wid := str(lst.get("weapon_id", "rifle"))
		var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
		var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
		var price := int(lst.get("price", 0))
		var qc := str(lst.get("qcode", "FT"))
		var wt := _wear_from_code(qc)
		var qcol: Color = wt["color"]
		var rarity := str(sk["rarity"])
		var rcol: Color = GameData.RARITY_COLORS.get(rarity, Color("#94A3B8"))
		var l_ser := int(lst.get("serial", 1))
		var l_flt := float(lst.get("float_val", 0.15))

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(215, 254)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idle_sb := _panel_style(COL_PANEL, COL_BORDER, 0, 2, 3, 0)
		var hov_sb := _panel_style(Color("#161B27"), rcol.lerp(Color("#FFFFFF"), 0.12), 0, 2, 3, 0)
		card.add_theme_stylebox_override("panel", idle_sb)
		card.mouse_entered.connect(func():
			card.add_theme_stylebox_override("panel", hov_sb)
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color(1.03, 1.03, 1.04, 1.0), 0.12)
		)
		card.mouse_exited.connect(func():
			card.add_theme_stylebox_override("panel", idle_sb)
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color.WHITE, 0.12)
		)

		var outer_vb := VBoxContainer.new()
		outer_vb.add_theme_constant_override("separation", 0)
		card.add_child(outer_vb)

		# CS2 Top 4px Rarity Stripe
		var top_stripe := ColorRect.new()
		top_stripe.custom_minimum_size = Vector2(0, 4)
		top_stripe.color = rcol
		outer_vb.add_child(top_stripe)

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_bottom", 7)
		outer_vb.add_child(pad)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		pad.add_child(vb)

		# Topo: Arma (branco) + Skin (cor raridade) + Badge Raridade discreta
		var parts := _split_title(str(wep["name"]), str(sk["name"]))
		var hdr_row := HBoxContainer.new()
		hdr_row.add_theme_constant_override("separation", 6)
		vb.add_child(hdr_row)

		var titles_vb := VBoxContainer.new()
		titles_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		titles_vb.add_theme_constant_override("separation", 0)
		hdr_row.add_child(titles_vb)

		var w_lbl := Label.new()
		w_lbl.text = parts[0]
		w_lbl.add_theme_font_size_override("font_size", 13)
		w_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		w_lbl.clip_text = true
		titles_vb.add_child(w_lbl)

		var s_lbl := Label.new()
		s_lbl.text = parts[1]
		s_lbl.add_theme_font_size_override("font_size", 11)
		s_lbl.add_theme_color_override("font_color", rcol.lightened(0.18))
		s_lbl.clip_text = true
		titles_vb.add_child(s_lbl)

		var r_tag := PanelContainer.new()
		r_tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		r_tag.add_theme_stylebox_override("panel", _panel_style(Color(rcol.r, rcol.g, rcol.b, 0.14), Color(rcol.r, rcol.g, rcol.b, 0.55), 1, 1, 2, 3))
		hdr_row.add_child(r_tag)
		var r_lbl := Label.new()
		r_lbl.text = rarity
		r_lbl.add_theme_font_size_override("font_size", 9)
		r_lbl.add_theme_color_override("font_color", rcol.lightened(0.28))
		r_tag.add_child(r_lbl)

		# Centro: Vitrine 3D Studio com fundo radial da raridade
		var inspect_cb := Callable()
		if callbacks.has("on_inspect"):
			inspect_cb = func(): callbacks["on_inspect"].call(wid, sid, l_ser, l_flt, lst)
		vb.add_child(_make_3d_stage(wid, sid, rcol, 90.0, inspect_cb))

		# Bloco Tecnico Linha 1: Wear Chip + Pattern + Preco em destaque
		var tech1 := HBoxContainer.new()
		tech1.add_theme_constant_override("separation", 6)
		vb.add_child(tech1)

		var q_badge := Label.new()
		q_badge.text = " %s " % qc
		var qsb := StyleBoxFlat.new()
		qsb.bg_color = qcol
		qsb.set_corner_radius_all(2)
		qsb.content_margin_left = 4.0
		qsb.content_margin_right = 4.0
		q_badge.add_theme_stylebox_override("normal", qsb)
		q_badge.add_theme_color_override("font_color", Color("#070A0F"))
		q_badge.add_theme_font_size_override("font_size", 11)
		tech1.add_child(q_badge)

		var pat_lbl := Label.new()
		pat_lbl.text = "Pattern #%d" % l_ser
		pat_lbl.add_theme_font_size_override("font_size", 11)
		pat_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
		pat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pat_lbl.clip_text = true
		tech1.add_child(pat_lbl)

		var pr_hb := HBoxContainer.new()
		pr_hb.add_theme_constant_override("separation", 4)
		tech1.add_child(pr_hb)
		pr_hb.add_child(_icon("coin", Color("#FEF08A"), COL_GOLD, Vector2(13, 13)))
		var pr_val := Label.new()
		pr_val.text = "%d" % price
		pr_val.add_theme_font_size_override("font_size", 15)
		pr_val.add_theme_color_override("font_color", Color("#FCD34D"))
		pr_hb.add_child(pr_val)

		# Bloco Tecnico Linha 2: Barra de espectro do Float + pino branco
		vb.add_child(_make_wear_strip(l_flt, 5.0))

		# Bloco Tecnico Linha 3: Float exato + Vendedor discreto
		var tech3 := HBoxContainer.new()
		tech3.add_theme_constant_override("separation", 4)
		vb.add_child(tech3)
		var flt_lbl := Label.new()
		flt_lbl.text = "%.6f" % l_flt
		flt_lbl.add_theme_font_size_override("font_size", 10)
		flt_lbl.add_theme_color_override("font_color", qcol.lightened(0.15))
		tech3.add_child(flt_lbl)
		var sell_lbl := Label.new()
		sell_lbl.text = "@%s" % str(lst.get("seller_display", lst.get("seller", "")))
		sell_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sell_lbl.add_theme_font_size_override("font_size", 10)
		sell_lbl.add_theme_color_override("font_color", Color("#64748B"))
		sell_lbl.clip_text = true
		tech3.add_child(sell_lbl)

		# Rodape de acao
		var lid := str(lst["id"])
		var is_mine := str(lst.get("seller", "")) == my_uname
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		vb.add_child(act_row)

		var b_btn := Button.new()
		b_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_btn.custom_minimum_size = Vector2(0, 32)
		if is_mine:
			_style_btn(b_btn, Color("#241B14"), Color("#B45309"), Color("#FDE68A"), 6, 4)
			_icon_btn_row(b_btn, "trash", Color("#FDE68A"), Color("#F59E0B"), "CANCELAR", 11, Vector2(12, 12), 5)
			b_btn.pressed.connect(func(): callbacks["on_cancel"].call(lid))
		else:
			var can_buy := my_coins >= price
			if can_buy:
				_style_btn(b_btn, Color("#15803D"), Color("#4ADE80"), Color.WHITE, 6, 4)
				_icon_btn_row(b_btn, "check", Color.WHITE, Color("#86EFAC"), "COMPRAR • %d" % price, 12, Vector2(12, 12), 5)
				b_btn.pressed.connect(func():
					if callbacks.has("on_request_buy"):
						callbacks["on_request_buy"].call(lst)
					else:
						callbacks["on_buy"].call(lid)
				)
			else:
				b_btn.disabled = true
				b_btn.tooltip_text = "Saldo insuficiente: você possui %d moedas (faltam %d moedas)" % [my_coins, price - my_coins]
				_style_btn(b_btn, Color("#161B26"), Color("#293244"), Color("#64748B"), 6, 4)
				_icon_btn_row(b_btn, "lock", Color("#64748B"), Color("#475569"), "SALDO INSUF. • %d" % price, 10, Vector2(11, 11), 4)
		act_row.add_child(b_btn)

		if inspect_cb.is_valid():
			var v3d_b := Button.new()
			v3d_b.tooltip_text = "Inspecionar 3D em tela cheia"
			v3d_b.custom_minimum_size = Vector2(36, 32)
			_style_btn(v3d_b, Color("#171E2B"), Color("#334155"), Color("#CBD5E1"), 4, 4)
			var eye_c := Control.new()
			eye_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			eye_c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			v3d_b.add_child(eye_c)
			var ey := _icon("eye", Color("#E2E8F0"), Color("#38BDF8"), Vector2(16, 16))
			ey.position = Vector2(-8, -8)
			eye_c.add_child(ey)
			v3d_b.pressed.connect(inspect_cb)
			act_row.add_child(v3d_b)

		grid.add_child(card)

	if matching.is_empty():
		var emp_box := PanelContainer.new()
		emp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		emp_box.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 1, 1, 4, 18))
		var emp := Label.new()
		emp.text = "Nenhum item corresponde aos filtros selecionados."
		emp.add_theme_font_size_override("font_size", 13)
		emp.add_theme_color_override("font_color", Color("#94A3B8"))
		emp_box.add_child(emp)
		grid.add_child(emp_box)

static func _build_buy_tab(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	# Barra de Categorias com contagem + Controles compactos (Contagem, Atualizar, Ordenar)
	var counts := _compute_category_counts(MarketService.cached_listings)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	root.add_child(top_bar)

	var cur_cat := str(state.get("cat", "all"))
	var cats := [
		["all", "TODOS"],
		["rifle", "FUZIS"],
		["pistol", "PISTOLAS"],
		["smg", "METRALHADORAS"],
		["shotgun", "ESCOPETAS"],
		["sniper", "SNIPERS"],
	]
	for c_pair in cats:
		var cid := str(c_pair[0])
		var cb := Button.new()
		cb.text = "%s (%d)" % [str(c_pair[1]), int(counts.get(cid, 0))]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 30)
		cb.add_theme_font_size_override("font_size", 11)
		var sel := (cid == cur_cat)
		_style_btn(cb, Color("#1E293B") if sel else COL_PANEL_DEEP, COL_GOLD if sel else COL_BORDER, Color.WHITE if sel else Color("#94A3B8"), 6, 4)
		cb.pressed.connect(func(): callbacks["on_filter"].call({"cat": cid}))
		top_bar.add_child(cb)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	# ==================== SIDEBAR ENXUTA ESTILO CSFLOAT ====================
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(226, 0)
	side.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 1, 1, 4, 10))
	split.add_child(side)

	var s_scroll := ScrollContainer.new()
	s_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(s_scroll)

	var svb := VBoxContainer.new()
	svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svb.add_theme_constant_override("separation", 9)
	s_scroll.add_child(svb)

	var fh_row := HBoxContainer.new()
	fh_row.add_theme_constant_override("separation", 6)
	svb.add_child(fh_row)
	fh_row.add_child(_icon("filter", COL_GOLD, COL_AMBER, Vector2(13, 13)))
	var filter_hdr := Label.new()
	filter_hdr.text = "FILTROS CSFLOAT"
	filter_hdr.add_theme_font_size_override("font_size", 12)
	filter_hdr.add_theme_color_override("font_color", COL_GOLD)
	fh_row.add_child(filter_hdr)

	var search_in := LineEdit.new()
	search_in.placeholder_text = "Buscar skin ou @user"
	search_in.text = str(state.get("search", ""))
	search_in.custom_minimum_size = Vector2(0, 32)
	search_in.add_theme_font_size_override("font_size", 11)
	_style_input(search_in)
	svb.add_child(search_in)

	var pr_lbl := Label.new()
	pr_lbl.text = "PREÇO (MOEDAS)"
	pr_lbl.add_theme_font_size_override("font_size", 10)
	pr_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	svb.add_child(pr_lbl)

	var pr_row := HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 6)
	svb.add_child(pr_row)
	var min_in := LineEdit.new()
	min_in.placeholder_text = "MÍN"
	min_in.text = str(state.get("min_price", ""))
	min_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(min_in)
	var max_in := LineEdit.new()
	max_in.placeholder_text = "MÁX"
	max_in.text = str(state.get("max_price", ""))
	max_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(max_in)
	pr_row.add_child(min_in)
	pr_row.add_child(max_in)

	# Wear Quick Chips (FN, MW, FT, WW, BS)
	var q_lbl := Label.new()
	q_lbl.text = "DESGASTE (WEAR)"
	q_lbl.add_theme_font_size_override("font_size", 10)
	q_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	svb.add_child(q_lbl)
	svb.add_child(_make_wear_strip(0.14, 5.0))

	var wear_row := HBoxContainer.new()
	wear_row.add_theme_constant_override("separation", 4)
	svb.add_child(wear_row)
	var active_qcodes: Array = (state.get("qcodes", []) as Array).duplicate()
	if active_qcodes.is_empty() and str(state.get("qcode", "")) != "":
		active_qcodes = [str(state.get("qcode", ""))]
	for wt in WEAR_TIERS:
		var wc := str(wt["code"])
		var wcol: Color = wt["color"]
		var is_on := active_qcodes.has(wc)
		var cb := Button.new()
		cb.text = wc
		cb.tooltip_text = "%s (%.2f - %.2f)" % [str(wt["name"]), float(wt["min"]), float(wt["max"])]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 28)
		cb.add_theme_font_size_override("font_size", 11)
		_style_btn(cb, Color(wcol.r, wcol.g, wcol.b, 0.28) if is_on else COL_PANEL_DEEP, wcol if is_on else COL_BORDER, Color.WHITE if is_on else Color("#CBD5E1"), 2, 3)
		cb.pressed.connect(func():
			var next_q: Array = (state.get("qcodes", []) as Array).duplicate()
			if next_q.has(wc):
				next_q.erase(wc)
			else:
				next_q.append(wc)
			callbacks["on_filter"].call({"qcodes": next_q, "qcode": next_q[0] if next_q.size() == 1 else ""})
		)
		wear_row.add_child(cb)

	# Float Min / Max (0.00 - 1.00)
	var flt_hdr := Label.new()
	flt_hdr.text = "FAIXA DE FLOAT (0.00 - 1.00)"
	flt_hdr.add_theme_font_size_override("font_size", 10)
	flt_hdr.add_theme_color_override("font_color", Color("#94A3B8"))
	svb.add_child(flt_hdr)
	var flt_row := HBoxContainer.new()
	flt_row.add_theme_constant_override("separation", 6)
	svb.add_child(flt_row)
	var fmin_in := LineEdit.new()
	fmin_in.placeholder_text = "0.00"
	fmin_in.text = str(state.get("float_min", ""))
	fmin_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(fmin_in)
	var fmax_in := LineEdit.new()
	fmax_in.placeholder_text = "1.00"
	fmax_in.text = str(state.get("float_max", ""))
	fmax_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(fmax_in)
	flt_row.add_child(fmin_in)
	flt_row.add_child(fmax_in)

	# Rarity Chips (RARA, ÉPICA, LENDÁRIA, MÍTICA)
	var r_hdr := Label.new()
	r_hdr.text = "RARIDADE"
	r_hdr.add_theme_font_size_override("font_size", 10)
	r_hdr.add_theme_color_override("font_color", Color("#94A3B8"))
	svb.add_child(r_hdr)
	var rar_grid := GridContainer.new()
	rar_grid.columns = 2
	rar_grid.add_theme_constant_override("h_separation", 5)
	rar_grid.add_theme_constant_override("v_separation", 5)
	svb.add_child(rar_grid)
	var active_rars: Array = (state.get("rarities", []) as Array).duplicate()
	for rk: String in ["RARA", "ÉPICA", "LENDÁRIA", "MÍTICA"]:
		var rcol: Color = GameData.RARITY_COLORS.get(rk, Color.WHITE)
		var is_ron := active_rars.has(rk)
		var rb := Button.new()
		rb.text = rk
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 26)
		rb.add_theme_font_size_override("font_size", 10)
		_style_btn(rb, Color(rcol.r, rcol.g, rcol.b, 0.25) if is_ron else COL_PANEL_DEEP, rcol if is_ron else COL_BORDER, Color.WHITE if is_ron else rcol.lightened(0.25), 4, 3)
		var rk_cap: String = rk
		rb.pressed.connect(func():
			var next_r: Array = (state.get("rarities", []) as Array).duplicate()
			if next_r.has(rk_cap):
				next_r.erase(rk_cap)
			else:
				next_r.append(rk_cap)
			callbacks["on_filter"].call({"rarities": next_r})
		)
		rar_grid.add_child(rb)

	var side_sp := Control.new()
	side_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svb.add_child(side_sp)

	var clr_btn := Button.new()
	clr_btn.visible = _active_filter_check(state)
	clr_btn.custom_minimum_size = Vector2(0, 30)
	_style_btn(clr_btn, Color("#171C28"), Color("#475569"), Color("#CBD5E1"), 6, 4)
	_icon_btn_row(clr_btn, "close", Color("#CBD5E1"), Color("#94A3B8"), "LIMPAR FILTROS", 11, Vector2(11, 11), 5)
	clr_btn.pressed.connect(func():
		callbacks["on_filter"].call({
			"cat": "all", "search": "", "min_price": "", "max_price": "",
			"float_min": "", "float_max": "", "qcode": "", "qcodes": [], "rarities": [], "sort": "recent"
		})
	)
	svb.add_child(clr_btn)

	# ==================== RIGHT AREA: CONTROLS STRIP + GRID ====================
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	split.add_child(right_col)

	var ctrl_bar := HBoxContainer.new()
	ctrl_bar.add_theme_constant_override("separation", 8)
	right_col.add_child(ctrl_bar)

	var count_lbl := Label.new()
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_lbl.add_theme_font_size_override("font_size", 11)
	count_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	ctrl_bar.add_child(count_lbl)

	var ref_btn := Button.new()
	ref_btn.custom_minimum_size = Vector2(106, 28)
	_style_btn(ref_btn, COL_PANEL, Color("#334155"), Color("#CBD5E1"), 8, 3)
	var ref_icon_wrap := HBoxContainer.new()
	ref_icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ref_icon_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ref_icon_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	ref_icon_wrap.add_theme_constant_override("separation", 5)
	ref_btn.add_child(ref_icon_wrap)
	var ref_ic := _icon("refresh", Color("#94A3B8"), Color("#38BDF8"), Vector2(13, 13))
	ref_ic.pivot_offset = Vector2(6.5, 6.5)
	ref_icon_wrap.add_child(ref_ic)
	var ref_l := Label.new()
	ref_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ref_l.text = "ATUALIZAR"
	ref_l.add_theme_font_size_override("font_size", 11)
	ref_l.add_theme_color_override("font_color", Color("#CBD5E1"))
	ref_icon_wrap.add_child(ref_l)
	ref_btn.pressed.connect(func():
		if DisplayServer.get_name() != "headless":
			var tw := ref_ic.create_tween()
			tw.tween_property(ref_ic, "rotation", TAU, 0.35)
		callbacks["on_refresh"].call()
	)
	ctrl_bar.add_child(ref_btn)

	var sort_lbl := Label.new()
	sort_lbl.text = "ORDENAR:"
	sort_lbl.add_theme_font_size_override("font_size", 10)
	sort_lbl.add_theme_color_override("font_color", Color("#64748B"))
	ctrl_bar.add_child(sort_lbl)

	var m_sort_opt := OptionButton.new()
	m_sort_opt.custom_minimum_size = Vector2(150, 28)
	m_sort_opt.fit_to_longest_item = false
	m_sort_opt.add_theme_font_size_override("font_size", 11)
	_style_btn(m_sort_opt, COL_PANEL, Color("#334155"), Color("#E2E8F0"), 8, 3)
	var ms_modes := [["recent", "Mais Recentes"], ["price_asc", "Menor Preço"], ["price_desc", "Maior Preço"], ["float", "Menor Float"], ["rarity", "Maior Raridade"]]
	var cur_msort := str(state.get("sort", "recent"))
	for i in ms_modes.size():
		m_sort_opt.add_item(str(ms_modes[i][1]))
		if str(ms_modes[i][0]) == cur_msort:
			m_sort_opt.selected = i
	ctrl_bar.add_child(m_sort_opt)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = _calc_grid_cols(root)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	var live_refs := {"grid": grid, "count_lbl": count_lbl, "clr_btn": clr_btn}
	_populate_buy_grid(live_refs, state, callbacks)

	# Responsive column update on window resize
	scroll.resized.connect(func():
		if is_instance_valid(grid):
			var want := _calc_grid_cols(grid)
			if grid.columns != want:
				grid.columns = want
	)

	# 0.20s Debounce reactive typing (never destroys LineEdit focus!)
	var debounce := Timer.new()
	debounce.one_shot = true
	debounce.wait_time = 0.20
	svb.add_child(debounce)
	var apply_in_place := func():
		callbacks["on_filter"].call({
			"search": search_in.text,
			"min_price": min_in.text,
			"max_price": max_in.text,
			"float_min": fmin_in.text,
			"float_max": fmax_in.text,
		}, false)
		_populate_buy_grid(live_refs, state, callbacks)
	debounce.timeout.connect(apply_in_place)
	for inp in [search_in, min_in, max_in, fmin_in, fmax_in]:
		(inp as LineEdit).text_changed.connect(func(_t: String): debounce.start())
		(inp as LineEdit).text_submitted.connect(func(_t: String):
			debounce.stop()
			apply_in_place.call()
		)
	m_sort_opt.item_selected.connect(func(idx: int):
		callbacks["on_filter"].call({"sort": str(ms_modes[idx][0])}, false)
		_populate_buy_grid(live_refs, state, callbacks)
	)

static func _build_inspect_modal(layer: Control, insp: Dictionary, callbacks: Dictionary) -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.90)
	layer.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	layer.add_child(margin)

	var wid := str(insp.get("weapon_id", "rifle"))
	var sid := str(insp.get("skin_id", "standard"))
	var ser := int(insp.get("serial", 1))
	var flt := float(insp.get("float_val", 0.15))
	var lst: Dictionary = insp.get("listing", {})
	var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
	var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
	var rarity := str(sk["rarity"])
	var rcol: Color = GameData.RARITY_COLORS.get(rarity, Color("#94A3B8"))
	var qi := GameData.quality_from_float(flt)
	var qname := str(qi[0])
	var qcode := str(qi[1])
	var qcol: Color = qi[2]

	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, rcol.lerp(COL_BORDER, 0.45), 2, 2, 4, 0))
	margin.add_child(shell)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	shell.add_child(hbox)

	# ==================== LEFT 70%: LIVE INTERACTIVE 3D STUDIO ====================
	var left_stage := Control.new()
	left_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_stage.size_flags_stretch_ratio = 0.70
	left_stage.clip_contents = true
	hbox.add_child(left_stage)

	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bg_tex.texture = _get_studio_bg_tex(rcol)
	left_stage.add_child(bg_tex)

	var stage3d := InspectStage3D.new()
	stage3d.setup(wid, sid, rcol, bg_tex)
	left_stage.add_child(stage3d)

	# Stage Top Overlay Controls (Orbit hints + Studio/In-Game Lighting toggle + Reset)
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
	hint_p.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.07, 0.11, 0.78), COL_BORDER, 1, 1, 3, 6))
	st_hb.add_child(hint_p)
	var h_lbl := Label.new()
	h_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_lbl.text = "INSPEÇÃO 3D CS2 • Arraste: Girar 360° • Scroll: Zoom"
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	hint_p.add_child(h_lbl)

	var st_sp := Control.new()
	st_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_hb.add_child(st_sp)

	var light_state := {"dark": false}
	var light_btn := Button.new()
	light_btn.name = "InspectLightToggleBtn"
	light_btn.custom_minimum_size = Vector2(188, 30)
	_style_btn(light_btn, Color(0.07, 0.09, 0.14, 0.88), Color("#334155"), Color("#F8FAFC"), 8, 4)
	var l_txt := _icon_btn_row(light_btn, "light", Color("#F8FAFC"), COL_GOLD, "LUZ: ESTÚDIO", 11, Vector2(13, 13), 6)
	light_btn.pressed.connect(func():
		light_state["dark"] = not bool(light_state["dark"])
		var d_on := bool(light_state["dark"])
		stage3d.apply_lighting_mode(d_on)
		l_txt.text = "LUZ: IN-GAME SOMBRIO" if d_on else "LUZ: ESTÚDIO"
	)
	st_hb.add_child(light_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESETAR CÂMERA"
	rst_btn.custom_minimum_size = Vector2(124, 30)
	rst_btn.add_theme_font_size_override("font_size", 11)
	_style_btn(rst_btn, Color(0.07, 0.09, 0.14, 0.88), Color("#334155"), Color("#CBD5E1"), 8, 4)
	rst_btn.pressed.connect(stage3d.reset_view)
	st_hb.add_child(rst_btn)

	# ==================== RIGHT 30%: TECHNICAL CS2 SPEC SHEET ====================
	var right_p := PanelContainer.new()
	right_p.custom_minimum_size = Vector2(320, 0)
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 0.30
	right_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 1, 1, 0, 14))
	hbox.add_child(right_p)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	right_p.add_child(rvb)

	var parts := _split_title(str(wep["name"]), str(sk["name"]))
	var head_row := HBoxContainer.new()
	rvb.add_child(head_row)
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	head_row.add_child(title_vb)

	var w_t := Label.new()
	w_t.text = parts[0]
	w_t.add_theme_font_size_override("font_size", 18)
	w_t.add_theme_color_override("font_color", Color("#F8FAFC"))
	title_vb.add_child(w_t)
	var s_t := Label.new()
	s_t.text = parts[1]
	s_t.add_theme_font_size_override("font_size", 14)
	s_t.add_theme_color_override("font_color", rcol.lightened(0.20))
	title_vb.add_child(s_t)

	var r_pill := PanelContainer.new()
	r_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r_pill.add_theme_stylebox_override("panel", _panel_style(Color(rcol.r, rcol.g, rcol.b, 0.18), rcol, 1, 1, 3, 5))
	head_row.add_child(r_pill)
	var r_tl := Label.new()
	r_tl.text = rarity
	r_tl.add_theme_font_size_override("font_size", 10)
	r_tl.add_theme_color_override("font_color", Color.WHITE)
	r_pill.add_child(r_tl)

	# Enlarged Float & Wear Box
	var flt_box := PanelContainer.new()
	flt_box.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	rvb.add_child(flt_box)
	var fvb := VBoxContainer.new()
	fvb.add_theme_constant_override("separation", 6)
	flt_box.add_child(fvb)

	var w_line := HBoxContainer.new()
	fvb.add_child(w_line)
	var wl_name := Label.new()
	wl_name.text = "%s [%s]" % [qname, qcode]
	wl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl_name.add_theme_font_size_override("font_size", 13)
	wl_name.add_theme_color_override("font_color", qcol)
	w_line.add_child(wl_name)
	var wl_pat := Label.new()
	wl_pat.text = "Pattern #%d" % ser
	wl_pat.add_theme_font_size_override("font_size", 12)
	wl_pat.add_theme_color_override("font_color", Color("#E2E8F0"))
	w_line.add_child(wl_pat)

	fvb.add_child(_make_wear_strip(flt, 9.0))

	var fv_line := HBoxContainer.new()
	fvb.add_child(fv_line)
	var fvl1 := Label.new()
	fvl1.text = "Float Exato: %.6f" % flt
	fvl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fvl1.add_theme_font_size_override("font_size", 12)
	fvl1.add_theme_color_override("font_color", Color("#F8FAFC"))
	fv_line.add_child(fvl1)
	if not lst.is_empty():
		var fvs := Label.new()
		fvs.text = "@%s" % str(lst.get("seller_display", lst.get("seller", "")))
		fvs.add_theme_font_size_override("font_size", 11)
		fvs.add_theme_color_override("font_color", Color("#94A3B8"))
		fv_line.add_child(fvs)

	# Market Price Comparison Box
	var stats := _market_price_stats(sid)
	var comp_p := PanelContainer.new()
	comp_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	rvb.add_child(comp_p)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	comp_p.add_child(cvb)
	var chdr := Label.new()
	chdr.text = "COMPARAÇÃO DE MERCADO (%s)" % parts[1]
	chdr.add_theme_font_size_override("font_size", 10)
	chdr.add_theme_color_override("font_color", COL_GOLD)
	cvb.add_child(chdr)
	var clbl := Label.new()
	clbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	clbl.add_theme_font_size_override("font_size", 12)
	if int(stats["count"]) == 0:
		clbl.text = "Sem outros anúncios ativos para esta skin no momento."
		clbl.add_theme_color_override("font_color", Color("#94A3B8"))
	elif not lst.is_empty():
		var lp := int(lst.get("price", 0))
		var mp := int(stats["min"])
		if lp <= mp:
			clbl.text = "Melhor oferta ativa do mercado! (Média ativa: %d moedas)" % int(stats["avg"])
			clbl.add_theme_color_override("font_color", COL_EMERALD)
		else:
			var diff_p := int(round(float(lp - mp) / maxf(1.0, float(mp)) * 100.0))
			clbl.text = "Menor preço ativo desta skin: %d moedas (+%d%% nesta listagem)" % [mp, diff_p]
			clbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	else:
		clbl.text = "Menor ativo: %d moedas  •  Média: %d moedas (%d anúncios)" % [int(stats["min"]), int(stats["avg"]), int(stats["count"])]
		clbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	cvb.add_child(clbl)

	# In-Game Bonuses Summary
	var bon_p := PanelContainer.new()
	bon_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	rvb.add_child(bon_p)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bon_p.add_child(bvb)
	var bh := Label.new()
	bh.text = "ATRIBUTOS EM JOGO"
	bh.add_theme_font_size_override("font_size", 10)
	bh.add_theme_color_override("font_color", Color("#94A3B8"))
	bvb.add_child(bh)
	var p_name := str(sk.get("power_name", "")).strip_edges()
	var p_desc := str(sk.get("power_desc", "")).strip_edges()
	var extra_chips: Array[String] = []
	if int(sk.get("mag_bonus", 0)) > 0:
		extra_chips.append("+%d Pente" % int(sk["mag_bonus"]))
	if float(sk.get("speed_bonus", 0.0)) > 0.001:
		extra_chips.append("+%d%% Vel." % int(round(float(sk["speed_bonus"]) * 100.0)))
	if float(sk.get("armor_mult", 1.0)) > 1.001:
		extra_chips.append("+%d%% Armadura" % int(round((float(sk["armor_mult"]) - 1.0) * 100.0)))
	if float(sk.get("head_mult", 1.0)) > 1.001:
		extra_chips.append("+%d%% Crítico" % int(round((float(sk["head_mult"]) - 1.0) * 100.0)))
	var lines: Array[String] = []
	if p_name != "":
		lines.append(p_name)
	if p_desc != "":
		lines.append(p_desc)
	elif GameData.get_skin_bonus_badges(sid) != "":
		lines.append(GameData.get_skin_bonus_badges(sid).replace("/", " / "))
	if not extra_chips.is_empty():
		lines.append(" • ".join(extra_chips))
	var btxt := Label.new()
	btxt.text = "\n".join(lines) if not lines.is_empty() else "Sem bônus adicionais (Skin Cosmética Padrão)."
	btxt.autowrap_mode = TextServer.AUTOWRAP_WORD
	btxt.add_theme_font_size_override("font_size", 11)
	btxt.add_theme_color_override("font_color", Color("#E2E8F0"))
	bvb.add_child(btxt)

	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(push)

	# Direct Purchase or Close Actions
	if not lst.is_empty():
		var price := int(lst.get("price", 0))
		var is_mine := str(lst.get("seller", "")) == MarketService.get_username()
		if is_mine:
			var c_btn := Button.new()
			c_btn.custom_minimum_size = Vector2(0, 40)
			_style_btn(c_btn, Color("#241B14"), Color("#B45309"), Color("#FDE68A"))
			_icon_btn_row(c_btn, "trash", Color("#FDE68A"), Color("#F59E0B"), "CANCELAR MEU ANÚNCIO", 12)
			var lid := str(lst.get("id", ""))
			c_btn.pressed.connect(func(): callbacks["on_cancel"].call(lid))
			rvb.add_child(c_btn)
		else:
			var my_coins := int(GameData.save_data["coins"])
			var can_buy := my_coins >= price
			var buy_btn := Button.new()
			buy_btn.custom_minimum_size = Vector2(0, 42)
			if can_buy:
				_style_btn(buy_btn, Color("#15803D"), Color("#4ADE80"), Color.WHITE)
				_icon_btn_row(buy_btn, "check", Color.WHITE, Color("#86EFAC"), "COMPRAR AGORA • %d MOEDAS" % price, 13)
				buy_btn.pressed.connect(func():
					if callbacks.has("on_request_buy"):
						callbacks["on_request_buy"].call(lst)
					else:
						callbacks["on_buy"].call(str(lst.get("id", "")))
				)
			else:
				buy_btn.disabled = true
				buy_btn.tooltip_text = "Saldo insuficiente: faltam %d moedas" % (price - my_coins)
				_style_btn(buy_btn, Color("#161B26"), Color("#293244"), Color("#64748B"))
				_icon_btn_row(buy_btn, "lock", Color("#64748B"), Color("#475569"), "SALDO INSUF. • PRECISA DE %d" % price, 11)
			rvb.add_child(buy_btn)

	var close_b := Button.new()
	close_b.custom_minimum_size = Vector2(0, 36)
	_style_btn(close_b, Color("#181E2B"), Color("#475569"), Color("#E2E8F0"))
	_icon_btn_row(close_b, "close", Color("#E2E8F0"), Color("#94A3B8"), "FECHAR INSPEÇÃO [ESC]", 12)
	close_b.pressed.connect(func():
		if callbacks.has("on_close_inspect"):
			callbacks["on_close_inspect"].call()
	)
	rvb.add_child(close_b)

static func _build_buy_confirm_modal(layer: Control, lst: Dictionary, callbacks: Dictionary) -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var sid := str(lst.get("skin_id", ""))
	var wid := str(lst.get("weapon_id", "rifle"))
	var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
	var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
	var rarity := str(sk["rarity"])
	var rcol: Color = GameData.RARITY_COLORS.get(rarity, Color("#94A3B8"))
	var price := int(lst.get("price", 0))
	var flt := float(lst.get("float_val", 0.15))
	var ser := int(lst.get("serial", 1))
	var qc := str(lst.get("qcode", "FT"))
	var wt := _wear_from_code(qc)
	var cur_coins := int(GameData.save_data["coins"])
	var after_coins := cur_coins - price
	var can_buy := after_coins >= 0

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(510, 0)
	card.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, rcol.lerp(Color("#475569"), 0.35), 2, 2, 4, 0))
	center.add_child(card)

	var wrap_vb := VBoxContainer.new()
	wrap_vb.add_theme_constant_override("separation", 0)
	card.add_child(wrap_vb)
	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 3)
	top_bar.color = rcol
	wrap_vb.add_child(top_bar)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	wrap_vb.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pad.add_child(vb)

	var hdr := Label.new()
	hdr.text = "CONFIRMAR COMPRA P2P"
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color("#F8FAFC"))
	vb.add_child(hdr)

	var item_row := HBoxContainer.new()
	item_row.add_theme_constant_override("separation", 12)
	vb.add_child(item_row)

	var thumb_p := PanelContainer.new()
	thumb_p.custom_minimum_size = Vector2(126, 74)
	thumb_p.add_theme_stylebox_override("panel", _panel_style(COL_BG_DARK, COL_BORDER, 1, 1, 3, 2))
	item_row.add_child(thumb_p)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_p.add_child(tr)
	Preview3DService.bind_weapon_3d(tr, wid, sid)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.alignment = BoxContainer.ALIGNMENT_CENTER
	ivb.add_theme_constant_override("separation", 3)
	item_row.add_child(ivb)

	var it_t := Label.new()
	it_t.text = _format_item_title(str(wep["name"]), str(sk["name"]))
	it_t.add_theme_font_size_override("font_size", 15)
	it_t.add_theme_color_override("font_color", Color("#F8FAFC"))
	ivb.add_child(it_t)

	var it_w := Label.new()
	it_w.text = "%s [%s] • Pattern #%d • Float %.6f" % [str(wt["name"]), qc, ser, flt]
	it_w.add_theme_font_size_override("font_size", 11)
	it_w.add_theme_color_override("font_color", wt["color"])
	ivb.add_child(it_w)

	var it_s := Label.new()
	it_s.text = "Vendedor: @%s" % str(lst.get("seller_display", lst.get("seller", "")))
	it_s.add_theme_font_size_override("font_size", 11)
	it_s.add_theme_color_override("font_color", Color("#94A3B8"))
	ivb.add_child(it_s)

	var bal_p := PanelContainer.new()
	bal_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 10))
	vb.add_child(bal_p)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	bal_p.add_child(bvb)

	for r in [
		["Saldo Atual:", "%d moedas" % cur_coins, Color("#FCD34D")],
		["Valor do Item:", "- %d moedas" % price, Color("#E2E8F0")],
		["Saldo Após Compra:", "%d moedas" % after_coins, COL_EMERALD if can_buy else Color("#EF4444")],
	]:
		var rhb := HBoxContainer.new()
		bvb.add_child(rhb)
		var l1 := Label.new()
		l1.text = str(r[0])
		l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l1.add_theme_font_size_override("font_size", 12)
		l1.add_theme_color_override("font_color", Color("#94A3B8"))
		rhb.add_child(l1)
		var l2 := Label.new()
		l2.text = str(r[1])
		l2.add_theme_font_size_override("font_size", 13)
		l2.add_theme_color_override("font_color", r[2])
		rhb.add_child(l2)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var can_b := Button.new()
	can_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	can_b.custom_minimum_size = Vector2(0, 38)
	_style_btn(can_b, Color("#171C28"), Color("#475569"), Color("#CBD5E1"))
	_icon_btn_row(can_b, "close", Color("#CBD5E1"), Color("#94A3B8"), "CANCELAR", 12)
	can_b.pressed.connect(func():
		if callbacks.has("on_cancel_buy"):
			callbacks["on_cancel_buy"].call()
	)
	btns.add_child(can_b)

	var ok_b := Button.new()
	ok_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_b.custom_minimum_size = Vector2(0, 38)
	ok_b.disabled = not can_buy
	_style_btn(ok_b, Color("#15803D") if can_buy else Color("#161B26"), Color("#4ADE80") if can_buy else Color("#334155"), Color.WHITE)
	_icon_btn_row(ok_b, "check" if can_buy else "lock", Color.WHITE if can_buy else Color("#64748B"), Color("#86EFAC"), "CONFIRMAR COMPRA", 12)
	var lid := str(lst.get("id", ""))
	ok_b.pressed.connect(func(): callbacks["on_buy"].call(lid))
	btns.add_child(ok_b)

static func _is_skin_equipped_anywhere(sid: String) -> bool:
	if sid == "standard":
		return false
	if str(GameData.save_data.get("equipped_skin", "")) == sid:
		return true
	var by_w: Dictionary = GameData.save_data.get("skin_by_weapon", {})
	for wk in by_w.keys():
		if str(by_w[wk]) == sid:
			return true
	return false

static func _build_sell_tab(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	split.add_child(left_vb)

	var inv: Array = GameData.save_data.get("inventory_items", [])
	var hdr_l := Label.new()
	hdr_l.text = "SEU INVENTÁRIO NEGOCIÁVEL (%d SKINS 3D) — SELECIONE PARA ANUNCIAR:" % inv.size()
	hdr_l.add_theme_font_size_override("font_size", 12)
	hdr_l.add_theme_color_override("font_color", COL_GOLD)
	left_vb.add_child(hdr_l)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(scroll)

	var grid_pad := MarginContainer.new()
	grid_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_pad.add_theme_constant_override("margin_top", 3)
	grid_pad.add_theme_constant_override("margin_right", 4)
	scroll.add_child(grid_pad)

	var grid := GridContainer.new()
	grid.columns = 3 if _calc_grid_cols(root) >= 4 else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid_pad.add_child(grid)
	scroll.resized.connect(func():
		if is_instance_valid(grid):
			grid.columns = 3 if _calc_grid_cols(grid) >= 4 else 2
	)
	scroll.set_deferred("scroll_vertical", 0)

	var sel_uid := str(state.get("sell_uid", ""))
	if (sel_uid == "" or GameData.find_inventory_item(sel_uid).is_empty()) and not inv.is_empty():
		sel_uid = str(inv[0]["uid"])
		state["sell_uid"] = sel_uid

	for it in inv:
		var uid := str(it["uid"])
		var sid := str(it["skin_id"])
		var wid := str(it["weapon_id"])
		var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
		var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
		var rarity := str(sk["rarity"])
		var rcol: Color = GameData.RARITY_COLORS.get(rarity, Color.WHITE)
		var is_sel := (uid == sel_uid)
		var i_ser := int(it.get("serial", 1))
		var i_flt := float(it.get("float_val", 0.15))
		var qi := GameData.quality_from_float(i_flt)
		var qc := str(qi[1])
		var qcol: Color = qi[2]
		var eq_warn := _is_skin_equipped_anywhere(sid)

		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(210, 244)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_constant_override("separation", 0)

		var st := ColorRect.new()
		st.custom_minimum_size = Vector2(0, 4)
		st.color = rcol
		card.add_child(st)

		var body_p := PanelContainer.new()
		body_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_p.add_theme_stylebox_override("panel", _panel_style(Color("#182030") if is_sel else COL_PANEL, Color("#38BDF8") if is_sel else COL_BORDER, 0, 3 if is_sel else 2, 2, 0))
		card.add_child(body_p)

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 7)
		pad.add_theme_constant_override("margin_bottom", 8)
		body_p.add_child(pad)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		pad.add_child(vb)

		var top_r := HBoxContainer.new()
		vb.add_child(top_r)
		var lbl := Label.new()
		lbl.text = _format_item_title(str(wep["name"]), str(sk["name"]))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		lbl.clip_text = true
		top_r.add_child(lbl)
		if eq_warn:
			var eq_tag := PanelContainer.new()
			eq_tag.add_theme_stylebox_override("panel", _panel_style(Color("#24190A"), COL_GOLD, 1, 1, 2, 2))
			top_r.add_child(eq_tag)
			var eql := Label.new()
			eql.text = "EQUIPADA"
			eql.add_theme_font_size_override("font_size", 8)
			eql.add_theme_color_override("font_color", Color("#FCD34D"))
			eq_tag.add_child(eql)

		vb.add_child(_make_3d_stage(wid, sid, rcol, 102.0, func(): callbacks["on_select_sell"].call(uid)))

		var w_row := HBoxContainer.new()
		w_row.add_theme_constant_override("separation", 6)
		vb.add_child(w_row)
		var qb := Label.new()
		qb.text = " %s " % qc
		var qsb := StyleBoxFlat.new()
		qsb.bg_color = qcol
		qsb.set_corner_radius_all(2)
		qsb.content_margin_left = 4.0
		qsb.content_margin_right = 4.0
		qb.add_theme_stylebox_override("normal", qsb)
		qb.add_theme_color_override("font_color", COL_BG_DARK)
		qb.add_theme_font_size_override("font_size", 10)
		w_row.add_child(qb)
		var q_lbl := Label.new()
		q_lbl.text = "Pattern #%d • %.4f" % [i_ser, i_flt]
		q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_lbl.add_theme_font_size_override("font_size", 11)
		q_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
		q_lbl.clip_text = true
		w_row.add_child(q_lbl)

		vb.add_child(_make_wear_strip(i_flt, 4.0))

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		vb.add_child(act_row)

		var sel_btn := Button.new()
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.custom_minimum_size = Vector2(0, 30)
		_style_btn(sel_btn, Color("#0284C7") if is_sel else Color("#171C28"), Color("#7DD3FC") if is_sel else Color("#334155"), Color.WHITE if is_sel else Color("#CBD5E1"), 6, 4)
		_icon_btn_row(sel_btn, "check" if is_sel else "tag", Color.WHITE if is_sel else Color("#CBD5E1"), COL_GOLD, "SELECIONADA" if is_sel else "ANUNCIAR", 11, Vector2(12, 12), 5)
		sel_btn.pressed.connect(func(): callbacks["on_select_sell"].call(uid))
		act_row.add_child(sel_btn)

		if callbacks.has("on_inspect"):
			var insp_b := Button.new()
			insp_b.tooltip_text = "Inspecionar em 3D"
			insp_b.custom_minimum_size = Vector2(34, 30)
			_style_btn(insp_b, Color("#171E2B"), Color("#334155"), Color("#CBD5E1"), 4, 4)
			var ec := Control.new()
			ec.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ec.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			insp_b.add_child(ec)
			var ey := _icon("eye", Color("#E2E8F0"), Color("#38BDF8"), Vector2(15, 15))
			ey.position = Vector2(-7.5, -7.5)
			ec.add_child(ey)
			insp_b.pressed.connect(func(): callbacks["on_inspect"].call(wid, sid, i_ser, i_flt, {}))
			act_row.add_child(insp_b)

		grid.add_child(card)

	if inv.is_empty():
		var emp := Label.new()
		emp.text = "Você ainda não possui skins negociáveis. Abra Caixas na Loja ou compre no Mercado."
		emp.add_theme_color_override("font_color", Color("#94A3B8"))
		left_vb.add_child(emp)

	# ==================== RIGHT SELL SIDEBAR WITH FEE & MARKET REFERENCE ====================
	var right_p := PanelContainer.new()
	right_p.custom_minimum_size = Vector2(326, 0)
	right_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 2, 2, 4, 14))
	split.add_child(right_p)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 8)
	right_p.add_child(rvb)

	var rhdr := Label.new()
	rhdr.text = "ANUNCIAR SKIN NO MERCADO P2P"
	rhdr.add_theme_font_size_override("font_size", 14)
	rhdr.add_theme_color_override("font_color", Color("#F8FAFC"))
	rvb.add_child(rhdr)

	var sel_item := GameData.find_inventory_item(sel_uid)
	if sel_item.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "Selecione um item à esquerda para visualizar em 3D e definir o preço de venda."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		none_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
		rvb.add_child(none_lbl)
	else:
		var s_wid := str(sel_item["weapon_id"])
		var s_sid := str(sel_item["skin_id"])
		var s_sk: Dictionary = GameData.WEAPON_SKINS[s_sid]
		var s_wep: Dictionary = GameData.WEAPONS[s_wid]
		var s_rcol: Color = GameData.RARITY_COLORS.get(str(s_sk["rarity"]), Color.WHITE)
		var s_ser := int(sel_item["serial"])
		var s_flt := float(sel_item["float_val"])
		var sqi := GameData.quality_from_float(s_flt)

		rvb.add_child(_make_3d_stage(s_wid, s_sid, s_rcol, 134.0, func():
			if callbacks.has("on_inspect"):
				callbacks["on_inspect"].call(s_wid, s_sid, s_ser, s_flt, {})
		))

		if _is_skin_equipped_anywhere(s_sid):
			var eq_warn_p := PanelContainer.new()
			eq_warn_p.add_theme_stylebox_override("panel", _panel_style(Color("#24190A"), COL_GOLD, 1, 1, 3, 6))
			rvb.add_child(eq_warn_p)
			var wl := Label.new()
			wl.text = "ATENÇÃO: Skin equipada no loadout atual (será desequipada ao anunciar)."
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD
			wl.add_theme_font_size_override("font_size", 10)
			wl.add_theme_color_override("font_color", Color("#FCD34D"))
			eq_warn_p.add_child(wl)

		var det := Label.new()
		det.text = "%s\n%s [%s]  •  Pattern #%d\nFloat %.6f" % [
			_format_item_title(str(s_wep["name"]), str(s_sk["name"])),
			str(sqi[0]), str(sqi[1]), s_ser, s_flt
		]
		det.autowrap_mode = TextServer.AUTOWRAP_WORD
		det.add_theme_font_size_override("font_size", 11)
		det.add_theme_color_override("font_color", Color("#E2E8F0"))
		rvb.add_child(det)
		rvb.add_child(_make_wear_strip(s_flt, 5.0))

		# Market price reference
		var mstats := _market_price_stats(s_sid)
		var suggested := int(mstats["min"]) if int(mstats["count"]) > 0 else maxi(50, int(round(float(s_sk.get("cost", 200)) * 0.28)))
		var ref_p := PanelContainer.new()
		ref_p.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 8))
		rvb.add_child(ref_p)
		var ref_vb := VBoxContainer.new()
		ref_vb.add_theme_constant_override("separation", 3)
		ref_p.add_child(ref_vb)
		var rf_hdr := Label.new()
		rf_hdr.text = "REFERÊNCIA DO MERCADO"
		rf_hdr.add_theme_font_size_override("font_size", 10)
		rf_hdr.add_theme_color_override("font_color", COL_GOLD)
		ref_vb.add_child(rf_hdr)
		var rf_val := Label.new()
		if int(mstats["count"]) > 0:
			rf_val.text = "Menor ativo: %d moedas  •  Média: %d moedas" % [int(mstats["min"]), int(mstats["avg"])]
		else:
			rf_val.text = "Preço sugerido de mercado: %d moedas" % suggested
		rf_val.add_theme_font_size_override("font_size", 11)
		rf_val.add_theme_color_override("font_color", Color("#CBD5E1"))
		ref_vb.add_child(rf_val)

		var plbl := Label.new()
		plbl.text = "PREÇO DO ANÚNCIO (MOEDAS):"
		plbl.add_theme_font_size_override("font_size", 11)
		plbl.add_theme_color_override("font_color", Color("#FCD34D"))
		rvb.add_child(plbl)

		var p_in := LineEdit.new()
		p_in.name = "SellPriceInput"
		p_in.text = str(suggested)
		p_in.custom_minimum_size = Vector2(0, 36)
		_style_input(p_in)
		rvb.add_child(p_in)

		# Transparent Market Fee (5%) Calculation Box
		var fee_box := PanelContainer.new()
		fee_box.add_theme_stylebox_override("panel", _panel_style(COL_PANEL_DEEP, COL_BORDER, 1, 1, 3, 8))
		rvb.add_child(fee_box)
		var fvb := VBoxContainer.new()
		fvb.add_theme_constant_override("separation", 3)
		fee_box.add_child(fvb)
		var fee_row := HBoxContainer.new()
		fvb.add_child(fee_row)
		var fl1 := Label.new()
		fl1.text = "Taxa do Mercado (5%):"
		fl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fl1.add_theme_font_size_override("font_size", 11)
		fl1.add_theme_color_override("font_color", Color("#94A3B8"))
		fee_row.add_child(fl1)
		var fee_val_lbl := Label.new()
		fee_val_lbl.add_theme_font_size_override("font_size", 11)
		fee_val_lbl.add_theme_color_override("font_color", Color("#F97316"))
		fee_row.add_child(fee_val_lbl)

		var net_row := HBoxContainer.new()
		fvb.add_child(net_row)
		var nl1 := Label.new()
		nl1.text = "Você Recebe Líquido:"
		nl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl1.add_theme_font_size_override("font_size", 12)
		nl1.add_theme_color_override("font_color", Color("#E2E8F0"))
		net_row.add_child(nl1)
		var net_val_lbl := Label.new()
		net_val_lbl.add_theme_font_size_override("font_size", 13)
		net_val_lbl.add_theme_color_override("font_color", COL_EMERALD)
		net_row.add_child(net_val_lbl)

		var sync_fee := func(txt: String):
			var raw_p := int(txt) if txt.is_valid_int() else 0
			var br := MarketService.calc_fee_breakdown(raw_p)
			fee_val_lbl.text = "- %d moedas" % int(br["fee"])
			net_val_lbl.text = "%d moedas" % int(br["net"])
		sync_fee.call(p_in.text)
		p_in.text_changed.connect(sync_fee)
		p_in.text_submitted.connect(func(txt: String):
			var val := int(txt) if txt.is_valid_int() else 0
			callbacks["on_publish_sell"].call(sel_uid, val)
		)

		var push := Control.new()
		push.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(push)

		var sell_btn := Button.new()
		sell_btn.custom_minimum_size = Vector2(0, 42)
		_style_btn(sell_btn, Color("#15803D"), Color("#4ADE80"), Color.WHITE)
		_icon_btn_row(sell_btn, "tag", Color.WHITE, Color("#86EFAC"), "PUBLICAR NO MERCADO", 13)
		sell_btn.pressed.connect(func():
			var val := int(p_in.text) if p_in.text.is_valid_int() else 0
			callbacks["on_publish_sell"].call(sel_uid, val)
		)
		rvb.add_child(sell_btn)

static func _build_profile_tab(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 8)
	root.add_child(search_row)
	var u_in := LineEdit.new()
	u_in.placeholder_text = "Pesquisar perfil de negociador (@usuario)..."
	u_in.text = str(state.get("profile_query", ""))
	u_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(u_in)
	u_in.text_submitted.connect(func(txt: String): callbacks["on_search_profile"].call(txt))
	search_row.add_child(u_in)

	var u_btn := Button.new()
	u_btn.custom_minimum_size = Vector2(130, 34)
	_style_btn(u_btn, Color("#1E3A5F"), Color("#3B82F6"), Color.WHITE, 8, 4)
	_icon_btn_row(u_btn, "search", Color.WHITE, Color("#93C5FD"), "BUSCAR PERFIL", 11)
	u_btn.pressed.connect(func(): callbacks["on_search_profile"].call(u_in.text))
	search_row.add_child(u_btn)

	var me_btn := Button.new()
	me_btn.custom_minimum_size = Vector2(118, 34)
	_style_btn(me_btn, COL_PANEL, Color("#334155"), Color("#E2E8F0"), 8, 4)
	_icon_btn_row(me_btn, "operator", Color("#E2E8F0"), COL_EMERALD, "MEU PERFIL", 11)
	me_btn.pressed.connect(func(): callbacks["on_search_profile"].call(""))
	search_row.add_child(me_btn)

	var prof: Dictionary = MarketService.cached_profile if not MarketService.cached_profile.is_empty() else MarketService.current_user
	var sv := int(prof.get("sales_volume", 0))
	var pv := int(prof.get("purchases_volume", 0))
	var sc := int(prof.get("sales_count", 0))
	var pc := int(prof.get("purchases_count", 0))
	var act_cnt := MarketService.cached_my_listings.size()
	var net_v := sv - pv

	# Top Trader Identity + 4 KPI Summary Cards
	var top_cards := HBoxContainer.new()
	top_cards.add_theme_constant_override("separation", 10)
	root.add_child(top_cards)

	var id_panel := PanelContainer.new()
	id_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_panel.size_flags_stretch_ratio = 1.5
	id_panel.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 2, 2, 4, 12))
	top_cards.add_child(id_panel)
	var id_vb := VBoxContainer.new()
	id_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	id_panel.add_child(id_vb)
	var dn_lbl := Label.new()
	dn_lbl.text = str(prof.get("display_name", MarketService.get_display_name()))
	dn_lbl.add_theme_font_size_override("font_size", 19)
	dn_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	id_vb.add_child(dn_lbl)
	var h_lbl := Label.new()
	h_lbl.text = "@%s  •  NEGOCIADOR VERIFICADO" % str(prof.get("username", MarketService.get_username()))
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", COL_EMERALD)
	id_vb.add_child(h_lbl)

	var is_own_prof := (str(prof.get("username", "")) == MarketService.get_username())
	var bal_coins := int(GameData.save_data["coins"]) if is_own_prof else int(prof.get("coins", 0))
	for kpi in [
		["ANÚNCIOS ATIVOS", "%d" % act_cnt, COL_GOLD],
		["VENDAS REALIZADAS", "%d (%d moedas)" % [sc, sv], COL_EMERALD],
		["COMPRAS REALIZADAS", "%d (%d moedas)" % [pc, pv], Color("#3B82F6")],
		["SALDO ATUAL", "%d moedas" % bal_coins, COL_GOLD],
	]:
		var kp := PanelContainer.new()
		kp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kp.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, COL_BORDER, 2, 1, 4, 10))
		top_cards.add_child(kp)
		var kvb := VBoxContainer.new()
		kvb.alignment = BoxContainer.ALIGNMENT_CENTER
		kvb.add_theme_constant_override("separation", 2)
		kp.add_child(kvb)
		var kl := Label.new()
		kl.text = str(kpi[0])
		kl.add_theme_font_size_override("font_size", 9)
		kl.add_theme_color_override("font_color", Color("#94A3B8"))
		kvb.add_child(kl)
		var kv := Label.new()
		kv.text = str(kpi[1])
		kv.add_theme_font_size_override("font_size", 15)
		kv.add_theme_color_override("font_color", kpi[2])
		kvb.add_child(kv)

	var is_self_prof := str(prof.get("username", "")) == MarketService.get_username()
	var ptab := str(state.get("ptab", "all"))
	var sub_tabs := HBoxContainer.new()
	sub_tabs.add_theme_constant_override("separation", 8)
	root.add_child(sub_tabs)
	for st_id in [
		["all", "VISÃO GERAL"],
		["listings", "ANÚNCIOS ATIVOS (%d)" % act_cnt],
		["tx", "HISTÓRICO DE TRANSAÇÕES (%d)" % MarketService.cached_transactions.size()],
	]:
		var key := str(st_id[0])
		var active := (ptab == key)
		var b := Button.new()
		b.text = str(st_id[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 32)
		b.add_theme_font_size_override("font_size", 11)
		_style_btn(b, Color("#1A2232") if active else COL_PANEL_DEEP, COL_EMERALD if active else COL_BORDER, Color.WHITE if active else Color("#94A3B8"), 6, 4)
		b.pressed.connect(func(): callbacks["on_ptab"].call(key))
		sub_tabs.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 7)
	scroll.add_child(list_vb)

	# Section 1: Active Listings (with inline price update & cancel)
	if ptab == "all" or ptab == "listings":
		var sec_a := Label.new()
		sec_a.text = "SEUS ANÚNCIOS ATIVOS (%d)" % act_cnt if is_self_prof else "ANÚNCIOS DE @%s (%d)" % [str(prof.get("username", "")), act_cnt]
		sec_a.add_theme_font_size_override("font_size", 12)
		sec_a.add_theme_color_override("font_color", COL_GOLD)
		list_vb.add_child(sec_a)

		for lst in MarketService.cached_my_listings:
			var wid := str(lst.get("weapon_id", "rifle"))
			var sid := str(lst.get("skin_id", "standard"))
			var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
			var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
			var l_flt := float(lst.get("float_val", 0.15))
			var qi := GameData.quality_from_float(l_flt)
			var cur_p := int(lst.get("price", 0))
			var rcol: Color = GameData.RARITY_COLORS.get(str(sk["rarity"]), Color.WHITE)

			var row := PanelContainer.new()
			row.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, rcol.lerp(COL_BORDER, 0.55), 1, 1, 4, 8))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			row.add_child(hb)

			var thumb_box := PanelContainer.new()
			thumb_box.custom_minimum_size = Vector2(76, 44)
			thumb_box.add_theme_stylebox_override("panel", _panel_style(Color("#151D2C"), Color("#29344B"), 1, 1, 3, 2))
			hb.add_child(thumb_box)
			var thumb := TextureRect.new()
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb_box.add_child(thumb)
			Preview3DService.bind_weapon_3d(thumb, wid, sid)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.alignment = BoxContainer.ALIGNMENT_CENTER
			hb.add_child(info)
			var l1 := Label.new()
			l1.text = _format_item_title(str(wep["name"]), str(sk["name"]))
			l1.add_theme_font_size_override("font_size", 13)
			l1.add_theme_color_override("font_color", Color("#F8FAFC"))
			info.add_child(l1)
			var l2 := Label.new()
			l2.text = "%s [%s] • Pattern #%d • Float %.6f" % [str(qi[0]), str(qi[1]), int(lst.get("serial", 0)), l_flt]
			l2.add_theme_font_size_override("font_size", 11)
			l2.add_theme_color_override("font_color", qi[2])
			info.add_child(l2)

			var lid := str(lst["id"])
			if is_self_prof and callbacks.has("on_update_price"):
				var edit_in := LineEdit.new()
				edit_in.text = str(cur_p)
				edit_in.custom_minimum_size = Vector2(82, 32)
				_style_input(edit_in)
				hb.add_child(edit_in)
				var save_p_btn := Button.new()
				save_p_btn.custom_minimum_size = Vector2(118, 32)
				_style_btn(save_p_btn, Color("#172030"), Color("#3B82F6"), Color.WHITE, 6, 4)
				_icon_btn_row(save_p_btn, "edit", Color.WHITE, Color("#93C5FD"), "ATUALIZAR PREÇO", 10, Vector2(12, 12), 4)
				save_p_btn.pressed.connect(func():
					var np := int(edit_in.text) if edit_in.text.is_valid_int() else 0
					callbacks["on_update_price"].call(lid, np)
				)
				hb.add_child(save_p_btn)
			else:
				var pl := Label.new()
				pl.text = "%d moedas" % cur_p
				pl.add_theme_font_size_override("font_size", 13)
				pl.add_theme_color_override("font_color", Color("#FCD34D"))
				hb.add_child(pl)

			if is_self_prof:
				var cbtn := Button.new()
				cbtn.custom_minimum_size = Vector2(138, 32)
				_style_btn(cbtn, Color("#241B14"), Color("#B45309"), Color("#FDE68A"), 6, 4)
				_icon_btn_row(cbtn, "trash", Color("#FDE68A"), Color("#F59E0B"), "CANCELAR ANÚNCIO", 10, Vector2(12, 12), 4)
				cbtn.pressed.connect(func(): callbacks["on_cancel"].call(lid))
				hb.add_child(cbtn)
			list_vb.add_child(row)

		if MarketService.cached_my_listings.is_empty():
			var emp_a := Label.new()
			emp_a.text = "Nenhum anúncio ativo no momento."
			emp_a.add_theme_font_size_override("font_size", 12)
			emp_a.add_theme_color_override("font_color", Color("#64748B"))
			list_vb.add_child(emp_a)

	# Section 2: Transactions History
	if ptab == "all" or ptab == "tx":
		var sec_t := Label.new()
		sec_t.text = "HISTÓRICO DE TRANSAÇÕES (%d)" % MarketService.cached_transactions.size()
		sec_t.add_theme_font_size_override("font_size", 12)
		sec_t.add_theme_color_override("font_color", Color("#38BDF8"))
		list_vb.add_child(sec_t)

		var prof_u := str(prof.get("username", ""))
		for tx in MarketService.cached_transactions:
			var is_sell := str(tx.get("seller", "")) == prof_u
			var wid := str(tx.get("weapon_id", "rifle"))
			var sid := str(tx.get("skin_id", "standard"))
			var sk: Dictionary = GameData.WEAPON_SKINS.get(sid, GameData.WEAPON_SKINS["standard"])
			var wep: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["rifle"])
			var t_col := COL_EMERALD if is_sell else Color("#3B82F6")

			var row := PanelContainer.new()
			row.add_theme_stylebox_override("panel", _panel_style(COL_PANEL, t_col.lerp(COL_BORDER, 0.55), 1, 1, 4, 8))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			row.add_child(hb)

			var tag := PanelContainer.new()
			tag.custom_minimum_size = Vector2(78, 0)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tag.add_theme_stylebox_override("panel", _panel_style(Color(t_col.r, t_col.g, t_col.b, 0.16), t_col, 1, 1, 2, 4))
			hb.add_child(tag)
			var tl := Label.new()
			tl.text = "VENDA" if is_sell else "COMPRA"
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.add_theme_font_size_override("font_size", 10)
			tl.add_theme_color_override("font_color", t_col.lightened(0.25))
			tag.add_child(tl)

			var thumb_box := PanelContainer.new()
			thumb_box.custom_minimum_size = Vector2(68, 38)
			thumb_box.add_theme_stylebox_override("panel", _panel_style(Color("#151D2C"), Color("#29344B"), 1, 1, 3, 2))
			hb.add_child(thumb_box)
			var thumb := TextureRect.new()
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb_box.add_child(thumb)
			Preview3DService.bind_weapon_3d(thumb, wid, sid)

			var l := Label.new()
			l.text = "%s  •  Pattern #%d (Float %.4f)  •  %s  •  %s" % [
				_format_item_title(str(wep["name"]), str(sk["name"])),
				int(tx.get("serial", 0)),
				float(tx.get("float_val", 0.0)),
				("para @" + str(tx.get("buyer", ""))) if is_sell else ("de @" + str(tx.get("seller", ""))),
				_format_tx_date(str(tx.get("date", "")))
			]
			l.clip_text = true
			l.tooltip_text = l.text
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_font_size_override("font_size", 12)
			l.add_theme_color_override("font_color", Color("#E2E8F0"))
			hb.add_child(l)

			var val_hb := HBoxContainer.new()
			val_hb.add_theme_constant_override("separation", 4)
			hb.add_child(val_hb)
			val_hb.add_child(_icon("coin", Color("#FEF08A"), COL_GOLD, Vector2(13, 13)))
			var vl := Label.new()
			var shown_amt := int(tx.get("seller_net", tx.get("price", 0))) if is_sell else int(tx.get("price", 0))
			vl.text = ("%+d" % shown_amt) if is_sell else ("-%d" % shown_amt)
			vl.add_theme_font_size_override("font_size", 13)
			vl.add_theme_color_override("font_color", COL_EMERALD if is_sell else Color("#F87171"))
			val_hb.add_child(vl)

			list_vb.add_child(row)

		if MarketService.cached_transactions.is_empty():
			var emp_t := Label.new()
			emp_t.text = "Nenhuma transação registrada ainda."
			emp_t.add_theme_font_size_override("font_size", 12)
			emp_t.add_theme_color_override("font_color", Color("#64748B"))
			list_vb.add_child(emp_t)
