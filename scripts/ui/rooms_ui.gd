extends RefCounted
class_name RoomsUI

const TacticalIconScript := preload("res://scripts/ui/tactical_icon.gd")

const MAP_IDS := ["hospital", "escola", "tacos", "metro"]
const MAP_META := {
	"hospital": {"short": "HOSPITAL ABANDONADO", "sector": "SETOR 01 // ALA 935", "accent": Color("#22d3ee")},
	"escola": {"short": "ESCOLA ABANDONADA", "sector": "SETOR 02 // CAMPUS", "accent": Color("#f59e0b")},
	"tacos": {"short": "TAQUERIA EL MUERTO", "sector": "SETOR 03 // DISTRITO", "accent": Color("#fb7185")},
	"metro": {"short": "ESTAÇÃO METRÔ PSX", "sector": "SETOR 04 // SUBSOLO", "accent": Color("#38bdf8")},
}

class RadarSweepGraphic:
	extends Control
	var _ang: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(78, 78)
	func _process(delta: float) -> void:
		if not is_visible_in_tree() or DisplayServer.get_name() == "headless":
			return
		_ang = fmod(_ang + delta * 1.9, TAU)
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		for k in [0.35, 0.68, 1.0]:
			draw_arc(c, r * float(k), 0.0, TAU, 28, Color(1.0, 0.416, 0.0, 0.25), 1.2, true)
		draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(1, 1, 1, 0.09), 1.0)
		draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(1, 1, 1, 0.09), 1.0)
		var pts := PackedVector2Array([c])
		for i in 9:
			var a := _ang - float(i) * 0.075
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(1.0, 0.416, 0.0, 0.18))
		draw_line(c, c + Vector2(cos(_ang), sin(_ang)) * r, Color("#FF6A00"), 1.8, true)
		draw_circle(c, 3.0, Color("#FF6A00"))

static func _sb(bg: Color, border: Color, left_w: int = 1, bw: int = 1, rad: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_left = left_w
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb

static func _style_tac_btn(btn: Button, bg: Color, border: Color, txt_col: Color = Color("#F4F6F9"), left_w: int = 2, pad_x: int = 12) -> void:
	btn.add_theme_stylebox_override("normal", _sb(bg, border, left_w, 1, 2, pad_x, 7))
	var hov := _sb(bg.lightened(0.09), border.lightened(0.25), left_w, 1, 2, pad_x, 7)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.12), Color("#FF6A00"), left_w, 1, 2, pad_x, 7))
	btn.add_theme_stylebox_override("disabled", _sb(Color(0.05, 0.06, 0.08, 0.55), Color(1, 1, 1, 0.08), 1, 1, 2, pad_x, 7))
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color("#475569"))

static func _bind_hover_anim(btn: Button, play_confirm: bool = false) -> void:
	btn.mouse_entered.connect(func():
		AudioSynth.play_ui_hover()
		if DisplayServer.get_name() == "headless":
			return
		var tw := btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.12, 1.09, 1.05, 1.0), 0.12)
	)
	btn.mouse_exited.connect(func():
		if DisplayServer.get_name() == "headless":
			return
		var tw := btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color.WHITE, 0.14)
	)
	btn.pressed.connect(func():
		if play_confirm:
			AudioSynth.play_ui_confirm()
		else:
			AudioSynth.play_ui_tab()
	)

static func _attach_ico(btn: Button, kind: String, col: Color, acc: Color = Color("#FF6A00"), sz: Vector2 = Vector2(14, 14)) -> TacticalIconScript:
	var ico := TacticalIconScript.new()
	ico.setup(kind, col, acc, sz, 1.7)
	ico.anchor_left = 0.0
	ico.anchor_top = 0.5
	ico.anchor_bottom = 0.5
	ico.offset_left = 9.0
	ico.offset_top = -sz.y * 0.5
	ico.offset_right = 9.0 + sz.x
	ico.offset_bottom = sz.y * 0.5
	btn.add_child(ico)
	var sb := btn.get_theme_stylebox("normal") as StyleBoxFlat
	if sb:
		sb.content_margin_left = maxf(sb.content_margin_left, 16.0 + sz.x)
	var sbh := btn.get_theme_stylebox("hover") as StyleBoxFlat
	if sbh:
		sbh.content_margin_left = maxf(sbh.content_margin_left, 16.0 + sz.x)
	return ico

static func _style_input(le: LineEdit) -> void:
	le.add_theme_stylebox_override("normal", _sb(Color(0.03, 0.04, 0.055, 0.96), Color(1, 1, 1, 0.16), 2, 1, 2, 10, 7))
	le.add_theme_stylebox_override("focus", _sb(Color(0.045, 0.058, 0.08, 1.0), Color("#FF6A00"), 2, 1, 2, 10, 7))
	le.add_theme_color_override("font_color", Color("#F4F6F9"))
	le.add_theme_color_override("font_placeholder_color", Color("#64748B"))

static func build_rooms_view(
	container: VBoxContainer,
	state: Dictionary,
	on_refresh: Callable,
	on_create: Callable,
	on_join: Callable,
	on_leave: Callable,
	on_start: Callable,
	on_logout: Callable,
	on_close: Callable,
	on_ready_toggle: Callable = Callable(),
	on_update_room: Callable = Callable()
) -> void:
	for ch in container.get_children():
		container.remove_child(ch)
		ch.queue_free()
	state.erase("_list_vb")
	state.erase("_toast_panel")
	state.erase("_toast_lbl")
	state.erase("_refresh_btn")

	container.add_theme_constant_override("separation", 10)

	# 1. Tactical Header Bar (Zero Emojis)
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _sb(Color(0.035, 0.045, 0.062, 0.92), Color(1, 1, 1, 0.12), 3, 1, 2, 14, 9))
	container.add_child(top_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top_panel.add_child(top)

	var h_ico := TacticalIconScript.new()
	h_ico.setup("coop", Color("#F4F6F9"), Color("#FF6A00"), Vector2(22, 22), 1.9)
	top.add_child(h_ico)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 0)
	top.add_child(title_vb)

	var title := Label.new()
	title.text = "OPERAÇÕES CO-OP // MULTIPLAYER"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#F4F6F9"))
	title_vb.add_child(title)

	var sub_t := Label.new()
	var ping_ms := int(NetService.lobby_ping_ms)
	var route_tag := "P2P DIRETO" if NetService.p2p_active else "LOBBY 01 SERVIDOR SP"
	var ping_tag := (" • PING %d ms" % ping_ms) if ping_ms > 0 else " • PING -- ms"
	sub_t.text = "REDE TÁTICA DO ESQUADRÃO • GRUPO 935 • %s%s" % [route_tag, ping_tag]
	sub_t.add_theme_font_size_override("font_size", 11)
	sub_t.add_theme_color_override("font_color", Color("#FF6A00"))
	title_vb.add_child(sub_t)

	# Server Ping + Operator Compact Pill
	var op_pill := PanelContainer.new()
	op_pill.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.11, 0.90), Color(1, 1, 1, 0.16), 2, 1, 2, 10, 5))
	top.add_child(op_pill)
	var op_hb := HBoxContainer.new()
	op_hb.add_theme_constant_override("separation", 6)
	op_pill.add_child(op_hb)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = Color("#22C55E") if (ping_ms <= 0 or ping_ms < 75) else (Color("#FACC15") if ping_ms < 150 else Color("#F87171"))
	op_hb.add_child(dot)
	var user_lbl := Label.new()
	var ping_pill_txt := ("%d ms" % ping_ms) if ping_ms > 0 else "-- ms"
	user_lbl.text = "LOBBY 01 SERVIDOR • %s • @%s" % [ping_pill_txt, MarketService.get_display_name()]
	user_lbl.add_theme_font_size_override("font_size", 12)
	user_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	op_hb.add_child(user_lbl)

	var logout_btn := Button.new()
	logout_btn.text = "TROCAR CONTA"
	logout_btn.custom_minimum_size = Vector2(126, 34)
	logout_btn.add_theme_font_size_override("font_size", 11)
	_style_tac_btn(logout_btn, Color(0.08, 0.10, 0.14, 0.9), Color(1, 1, 1, 0.18), Color("#CBD5E1"), 2, 10)
	_bind_hover_anim(logout_btn)
	logout_btn.pressed.connect(on_logout)
	top.add_child(logout_btn)

	var close_btn := Button.new()
	close_btn.text = "VOLTAR [ESC]"
	close_btn.custom_minimum_size = Vector2(122, 34)
	close_btn.add_theme_font_size_override("font_size", 11)
	_style_tac_btn(close_btn, Color(0.32, 0.06, 0.08, 0.92), Color("#C81E1E"), Color.WHITE, 2, 10)
	_bind_hover_anim(close_btn)
	close_btn.pressed.connect(on_close)
	top.add_child(close_btn)

	# 2. Dedicated Animated Toast Banner
	var toast_panel := PanelContainer.new()
	var is_err := bool(state.get("notice_err", false))
	var notice := str(state.get("notice", ""))
	toast_panel.visible = notice != ""
	var t_accent := Color("#EF4444") if is_err else Color("#22C55E")
	toast_panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.075, 0.098, 0.96), t_accent, 4, 1, 2, 12, 7))
	container.add_child(toast_panel)
	var t_hb := HBoxContainer.new()
	t_hb.add_theme_constant_override("separation", 8)
	toast_panel.add_child(t_hb)
	var t_ico := TacticalIconScript.new()
	t_ico.setup("quit" if is_err else "check", Color.WHITE, t_accent, Vector2(14, 14), 1.9)
	t_hb.add_child(t_ico)
	var t_lbl := Label.new()
	t_lbl.text = notice
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color("#FCA5A5") if is_err else Color("#BBF7D0"))
	t_hb.add_child(t_lbl)
	state["_toast_panel"] = toast_panel
	state["_toast_lbl"] = t_lbl
	if notice != "" and DisplayServer.get_name() != "headless":
		toast_panel.modulate.a = 0.0
		var tw := toast_panel.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(toast_panel, "modulate:a", 1.0, 0.22)

	if NetService.is_in_room():
		_build_lobby_panel(container, state, on_refresh, on_leave, on_start, on_ready_toggle, on_update_room)
	else:
		_build_browser_panel(container, state, on_refresh, on_create, on_join)

static func show_toast(state: Dictionary, msg: String, is_err: bool = false) -> void:
	state["notice"] = msg
	state["notice_err"] = is_err
	var tp = state.get("_toast_panel", null)
	var tl = state.get("_toast_lbl", null)
	if is_instance_valid(tp) and is_instance_valid(tl):
		var col := Color("#EF4444") if is_err else Color("#22C55E")
		(tp as PanelContainer).add_theme_stylebox_override("panel", _sb(Color(0.06, 0.075, 0.098, 0.96), col, 4, 1, 2, 12, 7))
		(tl as Label).text = msg
		(tl as Label).add_theme_color_override("font_color", Color("#FCA5A5") if is_err else Color("#BBF7D0"))
		(tp as Control).visible = msg != ""
		if msg != "" and DisplayServer.get_name() != "headless":
			(tp as Control).modulate.a = 0.0
			var tw := (tp as Control).create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(tp, "modulate:a", 1.0, 0.2)

static func _build_lobby_panel(
	container: VBoxContainer,
	state: Dictionary,
	on_refresh: Callable,
	on_leave: Callable,
	on_start: Callable,
	on_ready_toggle: Callable,
	on_update_room: Callable
) -> void:
	var room: Dictionary = NetService.current_room
	var map_id := str(room.get("map_id", "hospital"))
	var mmeta: Dictionary = MAP_META.get(map_id, MAP_META["hospital"])
	var map_cfg: Dictionary = GameData.MAPS.get(map_id, {})
	var is_h := NetService.is_host()
	var is_priv := bool(room.get("is_private", false))
	var max_p := clampi(int(room.get("max_players", 4)), 2, 4)
	var players: Array = room.get("players", [])
	var rcode := str(room.get("code", "------"))

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	container.add_child(split)

	# LEFT 62%: Highlighted Room Code Card + 4 Squad Operator Slots + Lobby Actions
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_stretch_ratio = 1.62
	left_vb.add_theme_constant_override("separation", 10)
	split.add_child(left_vb)

	# Hero Room Code Card
	var code_card := PanelContainer.new()
	code_card.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.085, 0.90), Color("#FF6A00"), 4, 1, 2, 16, 12))
	left_vb.add_child(code_card)

	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 12)
	code_card.add_child(chb)

	var cinfo := VBoxContainer.new()
	cinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cinfo.add_theme_constant_override("separation", 2)
	chb.add_child(cinfo)

	var rname := Label.new()
	rname.text = "SALA: %s" % str(room.get("name", "Esquadrão")).to_upper()
	rname.add_theme_font_size_override("font_size", 15)
	rname.add_theme_color_override("font_color", Color("#CBD5E1"))
	cinfo.add_child(rname)

	var code_big := Label.new()
	code_big.text = "CÓDIGO: %s" % rcode
	code_big.add_theme_font_size_override("font_size", 28)
	code_big.add_theme_color_override("font_color", Color("#FF6A00"))
	cinfo.add_child(code_big)

	var vis_btn := Button.new()
	vis_btn.text = "PRIVADA" if is_priv else "PÚBLICA"
	vis_btn.custom_minimum_size = Vector2(96, 36)
	vis_btn.add_theme_font_size_override("font_size", 11)
	vis_btn.disabled = not is_h or not on_update_room.is_valid()
	_style_tac_btn(vis_btn, Color(0.18, 0.08, 0.08, 0.9) if is_priv else Color(0.06, 0.16, 0.10, 0.9), Color("#C81E1E") if is_priv else Color("#22C55E"), Color.WHITE, 2, 10)
	_attach_ico(vis_btn, "lock" if is_priv else "coop", Color.WHITE, Color("#FF6A00") if is_priv else Color("#22C55E"), Vector2(13, 13))
	if is_h and on_update_room.is_valid():
		_bind_hover_anim(vis_btn)
		vis_btn.pressed.connect(func(): on_update_room.call("", 0 if is_priv else 1))
	chb.add_child(vis_btn)

	var copy_btn := Button.new()
	copy_btn.text = "COPIAR CÓDIGO"
	copy_btn.custom_minimum_size = Vector2(158, 36)
	copy_btn.add_theme_font_size_override("font_size", 12)
	_style_tac_btn(copy_btn, Color(0.11, 0.14, 0.20, 0.95), Color("#FF6A00"), Color.WHITE, 2, 10)
	_attach_ico(copy_btn, "copy", Color("#F4F6F9"), Color("#FF6A00"), Vector2(14, 14))
	_bind_hover_anim(copy_btn, true)
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(rcode)
		copy_btn.text = "COPIADO!"
		show_toast(state, "CÓDIGO %s COPIADO PARA A ÁREA DE TRANSFERÊNCIA!" % rcode, false)
	)
	chb.add_child(copy_btn)

	# 4 Squad Operator Slots
	var sq_hdr := HBoxContainer.new()
	left_vb.add_child(sq_hdr)
	var sq_title := Label.new()
	sq_title.text = "ESQUADRÃO CONECTADO (%d/%d)" % [players.size(), max_p]
	sq_title.add_theme_font_size_override("font_size", 12)
	sq_title.add_theme_color_override("font_color", Color("#94A3B8"))
	sq_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sq_hdr.add_child(sq_title)

	for slot_i in 4:
		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(0, 60)
		left_vb.add_child(slot_panel)

		if slot_i < players.size():
			var p: Dictionary = players[slot_i]
			var uname := str(p.get("username", ""))
			var dname := str(p.get("display_name", uname))
			var plvl := int(p.get("level", 1))
			var p_is_host := (uname == str(room.get("host", "")))
			var p_is_me := (uname == MarketService.get_username())
			var p_ready := p_is_host or bool(p.get("ready", false))

			slot_panel.add_theme_stylebox_override("panel", _sb(
				Color(0.075, 0.085, 0.11, 0.92) if p_is_me else Color(0.05, 0.06, 0.08, 0.88),
				Color("#FF6A00") if p_is_me else Color(1, 1, 1, 0.14),
				4 if p_is_me else 2, 1, 2, 14, 8
			))
			var shb := HBoxContainer.new()
			shb.add_theme_constant_override("separation", 10)
			slot_panel.add_child(shb)

			var o_ico := TacticalIconScript.new()
			o_ico.setup("crown" if p_is_host else "operator", Color.WHITE, Color("#FF6A00") if p_is_host else Color("#38BDF8"), Vector2(20, 20), 1.8)
			shb.add_child(o_ico)

			var p_vb := VBoxContainer.new()
			p_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_vb.add_theme_constant_override("separation", 1)
			shb.add_child(p_vb)

			var p_name := Label.new()
			p_name.text = "@%s%s" % [dname, "  (VOCÊ)" if p_is_me else ""]
			p_name.add_theme_font_size_override("font_size", 15)
			p_name.add_theme_color_override("font_color", Color("#F8FAFC"))
			p_vb.add_child(p_name)

			var p_sub := Label.new()
			p_sub.text = "OPERADOR NÍVEL %d%s" % [plvl, "  •  LÍDER DO ESQUADRÃO" if p_is_host else ""]
			p_sub.add_theme_font_size_override("font_size", 11)
			p_sub.add_theme_color_override("font_color", Color("#F59E0B") if p_is_host else Color("#94A3B8"))
			p_vb.add_child(p_sub)

			if p_is_host:
				var hbadge := Label.new()
				hbadge.text = "[ HOST ]"
				hbadge.add_theme_font_size_override("font_size", 11)
				hbadge.add_theme_color_override("font_color", Color("#FF6A00"))
				shb.add_child(hbadge)

			var st_pill := PanelContainer.new()
			var st_col := Color("#22C55E") if p_ready else Color("#F59E0B")
			st_pill.add_theme_stylebox_override("panel", _sb(Color(st_col.r, st_col.g, st_col.b, 0.14), st_col, 2, 1, 2, 10, 4))
			shb.add_child(st_pill)
			var st_lbl := Label.new()
			st_lbl.text = "PRONTO" if p_ready else "AGUARDANDO"
			st_lbl.add_theme_font_size_override("font_size", 11)
			st_lbl.add_theme_color_override("font_color", st_col)
			st_pill.add_child(st_lbl)
		else:
			var is_locked_slot := (slot_i >= max_p)
			slot_panel.add_theme_stylebox_override("panel", _sb(Color(0.035, 0.042, 0.058, 0.65), Color(1, 1, 1, 0.08 if is_locked_slot else 0.12), 1, 1, 2, 14, 8))
			var ehb := HBoxContainer.new()
			ehb.add_theme_constant_override("separation", 10)
			slot_panel.add_child(ehb)
			var e_ico := TacticalIconScript.new()
			e_ico.setup("lock" if is_locked_slot else "coop", Color("#475569"), Color("#334155"), Vector2(16, 16), 1.5)
			ehb.add_child(e_ico)
			var elbl := Label.new()
			elbl.text = ("SLOT 0%d DESATIVADO (LIMITE %d JOGADORES)" % [slot_i + 1, max_p]) if is_locked_slot else ("SLOT 0%d ABERTO — COMPARTILHE O CÓDIGO %s PARA CONVIDAR" % [slot_i + 1, rcode])
			elbl.add_theme_font_size_override("font_size", 12)
			elbl.add_theme_color_override("font_color", Color("#475569") if is_locked_slot else Color("#64748B"))
			ehb.add_child(elbl)

	var l_sp := Control.new()
	l_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(l_sp)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	left_vb.add_child(actions)

	if is_h:
		var start_btn := Button.new()
		start_btn.text = "INICIAR OPERAÇÃO"
		start_btn.custom_minimum_size = Vector2(230, 48)
		start_btn.add_theme_font_size_override("font_size", 15)
		_style_tac_btn(start_btn, Color("#EA580C"), Color("#FF9A3C"), Color.WHITE, 4, 16)
		_attach_ico(start_btn, "play", Color.WHITE, Color("#FFE0B2"), Vector2(15, 15))
		_bind_hover_anim(start_btn, true)
		start_btn.pressed.connect(on_start)
		actions.add_child(start_btn)
	else:
		var am_ready := NetService.is_local_ready()
		var rdy_btn := Button.new()
		rdy_btn.text = "CANCELAR PRONTO" if am_ready else "ESTOU PRONTO"
		rdy_btn.custom_minimum_size = Vector2(210, 48)
		rdy_btn.add_theme_font_size_override("font_size", 14)
		_style_tac_btn(rdy_btn, Color("#15803D") if not am_ready else Color("#1E293B"), Color("#22C55E") if not am_ready else Color("#F59E0B"), Color.WHITE, 3, 14)
		_attach_ico(rdy_btn, "check", Color.WHITE, Color("#4ADE80") if not am_ready else Color("#F59E0B"), Vector2(15, 15))
		if on_ready_toggle.is_valid():
			_bind_hover_anim(rdy_btn, true)
			rdy_btn.pressed.connect(func(): on_ready_toggle.call(not am_ready))
		actions.add_child(rdy_btn)

	var ref_btn := Button.new()
	ref_btn.text = "ATUALIZAR LOBBY"
	ref_btn.custom_minimum_size = Vector2(158, 48)
	ref_btn.add_theme_font_size_override("font_size", 12)
	_style_tac_btn(ref_btn, Color(0.07, 0.09, 0.13, 0.92), Color(1, 1, 1, 0.18), Color("#E2E8F0"), 2, 12)
	_attach_ico(ref_btn, "refresh", Color("#E2E8F0"), Color("#FF6A00"), Vector2(14, 14))
	_bind_hover_anim(ref_btn)
	ref_btn.pressed.connect(on_refresh)
	actions.add_child(ref_btn)

	var leave_btn := Button.new()
	leave_btn.text = "SAIR / ENCERRAR" if is_h else "SAIR DA SALA"
	leave_btn.custom_minimum_size = Vector2(154, 48)
	leave_btn.add_theme_font_size_override("font_size", 12)
	_style_tac_btn(leave_btn, Color(0.28, 0.06, 0.07, 0.92), Color("#C81E1E"), Color("#FCA5A5"), 2, 12)
	_attach_ico(leave_btn, "quit", Color("#FCA5A5"), Color("#EF4444"), Vector2(14, 14))
	_bind_hover_anim(leave_btn)
	leave_btn.pressed.connect(on_leave)
	actions.add_child(leave_btn)

	# RIGHT 38%: Mission Dossier Panel (+ Host Live Map Switcher)
	var right_p := PanelContainer.new()
	right_p.custom_minimum_size = Vector2(340, 0)
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 1.0
	right_p.add_theme_stylebox_override("panel", _sb(Color(0.045, 0.055, 0.075, 0.92), mmeta["accent"], 3, 1, 2, 16, 14))
	split.add_child(right_p)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 9)
	right_p.add_child(rvb)

	var sec_lbl := Label.new()
	sec_lbl.text = "BRIEFING DA MISSÃO • " + str(mmeta["sector"])
	sec_lbl.add_theme_font_size_override("font_size", 11)
	sec_lbl.add_theme_color_override("font_color", mmeta["accent"])
	rvb.add_child(sec_lbl)

	var mname_lbl := Label.new()
	mname_lbl.text = str(map_cfg.get("name", mmeta["short"])).to_upper()
	mname_lbl.add_theme_font_size_override("font_size", 20)
	mname_lbl.add_theme_color_override("font_color", Color("#F4F6F9"))
	mname_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rvb.add_child(mname_lbl)

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 2)
	div.color = Color("#FF6A00")
	rvb.add_child(div)

	var mdesc := Label.new()
	mdesc.text = str(map_cfg.get("subtitle", ""))
	mdesc.add_theme_font_size_override("font_size", 13)
	mdesc.add_theme_color_override("font_color", Color("#94A3B8"))
	mdesc.autowrap_mode = TextServer.AUTOWRAP_WORD
	rvb.add_child(mdesc)

	var net_box := PanelContainer.new()
	net_box.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.038, 0.052, 0.90), Color(1, 1, 1, 0.10), 2, 1, 2, 10, 8))
	rvb.add_child(net_box)
	var nl := Label.new()
	nl.text = "ANFITRIÃO: @%s\nVISIBILIDADE: %s\nINÍCIO SINCRONIZADO: ATIVO" % [
		str(room.get("host_display", room.get("host", ""))),
		"PRIVADA (CÓDIGO)" if is_priv else "PÚBLICA (NA LISTA)",
	]
	nl.add_theme_font_size_override("font_size", 12)
	nl.add_theme_color_override("font_color", Color("#CBD5E1"))
	net_box.add_child(nl)

	if is_h and on_update_room.is_valid():
		var sw_lbl := Label.new()
		sw_lbl.text = "ALTERAR MAPA DA OPERAÇÃO (SINCRONIZA COM TODOS):"
		sw_lbl.add_theme_font_size_override("font_size", 11)
		sw_lbl.add_theme_color_override("font_color", Color("#FF6A00"))
		rvb.add_child(sw_lbl)

		var mgrid := GridContainer.new()
		mgrid.columns = 2
		mgrid.add_theme_constant_override("h_separation", 6)
		mgrid.add_theme_constant_override("v_separation", 6)
		rvb.add_child(mgrid)
		for mid_c: String in MAP_IDS:
			var mm: Dictionary = MAP_META[mid_c]
			var mb := Button.new()
			var act: bool = (mid_c == map_id)
			mb.text = str(mm["short"])
			mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mb.custom_minimum_size = Vector2(0, 34)
			mb.add_theme_font_size_override("font_size", 10)
			_style_tac_btn(mb, Color(0.14, 0.09, 0.05, 0.95) if act else Color(0.06, 0.075, 0.10, 0.9), Color("#FF6A00") if act else Color(1, 1, 1, 0.14), Color.WHITE if act else Color("#94A3B8"), 3 if act else 1, 8)
			_bind_hover_anim(mb)
			mb.pressed.connect(func(): on_update_room.call(mid_c, -1))
			mgrid.add_child(mb)

static func _build_browser_panel(
	container: VBoxContainer,
	state: Dictionary,
	on_refresh: Callable,
	on_create: Callable,
	on_join: Callable
) -> void:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	container.add_child(split)

	# LEFT 64%: Code Entry + Filters + Fixed Table Header + Live Public Rooms List
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_stretch_ratio = 1.65
	left_vb.add_theme_constant_override("separation", 8)
	split.add_child(left_vb)

	# Bar 1: Wide Code Join + Refresh
	var code_bar := HBoxContainer.new()
	code_bar.add_theme_constant_override("separation", 8)
	left_vb.add_child(code_bar)

	var code_edit := LineEdit.new()
	code_edit.placeholder_text = "DIGITE O CÓDIGO (EX: A7K9X2)"
	code_edit.max_length = 8
	code_edit.text = str(state.get("draft_code", ""))
	code_edit.custom_minimum_size = Vector2(260, 38)
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(code_edit)
	code_edit.text_changed.connect(func(txt: String):
		var up := txt.strip_edges().to_upper()
		if up != txt:
			var cp := code_edit.caret_column
			code_edit.text = up
			code_edit.caret_column = mini(cp, up.length())
		state["draft_code"] = up
	)
	code_edit.text_submitted.connect(func(txt: String):
		var norm := txt.strip_edges().to_upper()
		if norm != "":
			show_toast(state, "CONECTANDO À SALA %s..." % norm, false)
			on_join.call("", norm)
	)
	code_bar.add_child(code_edit)

	var join_code_btn := Button.new()
	join_code_btn.text = "ENTRAR POR CÓDIGO"
	join_code_btn.custom_minimum_size = Vector2(174, 38)
	join_code_btn.add_theme_font_size_override("font_size", 12)
	_style_tac_btn(join_code_btn, Color(0.11, 0.18, 0.30, 0.96), Color("#38BDF8"), Color.WHITE, 2, 12)
	_attach_ico(join_code_btn, "play", Color("#E0F2FE"), Color("#38BDF8"), Vector2(12, 12))
	_bind_hover_anim(join_code_btn, true)
	join_code_btn.pressed.connect(func():
		var norm := code_edit.text.strip_edges().to_upper()
		if norm == "":
			show_toast(state, "INFORME O CÓDIGO DA SALA DO AMIGO.", true)
			return
		show_toast(state, "CONECTANDO À SALA %s..." % norm, false)
		on_join.call("", norm)
	)
	code_bar.add_child(join_code_btn)

	var ref_btn := Button.new()
	ref_btn.text = "ATUALIZAR (5s)"
	ref_btn.custom_minimum_size = Vector2(150, 38)
	ref_btn.add_theme_font_size_override("font_size", 11)
	_style_tac_btn(ref_btn, Color(0.07, 0.09, 0.13, 0.94), Color("#FF6A00"), Color("#F4F6F9"), 2, 10)
	var ref_ico := _attach_ico(ref_btn, "refresh", Color.WHITE, Color("#FF6A00"), Vector2(14, 14))
	_bind_hover_anim(ref_btn)
	ref_btn.pressed.connect(func():
		if ref_btn.disabled:
			return
		ref_btn.disabled = true
		ref_btn.text = "VARRENDO..."
		if DisplayServer.get_name() != "headless":
			ref_ico.pivot_offset = ref_ico.size * 0.5
			var tw := ref_ico.create_tween()
			tw.tween_property(ref_ico, "rotation", TAU, 0.45)
		on_refresh.call()
	)
	code_bar.add_child(ref_btn)
	state["_refresh_btn"] = ref_btn

	# Bar 2: Search + Map Filter + Hide Full
	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 8)
	left_vb.add_child(filter_bar)

	var search_edit := LineEdit.new()
	search_edit.placeholder_text = "Filtrar por nome da sala ou @host..."
	search_edit.text = str(state.get("search", ""))
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.custom_minimum_size = Vector2(200, 34)
	_style_input(search_edit)
	filter_bar.add_child(search_edit)

	var map_filter := OptionButton.new()
	map_filter.custom_minimum_size = Vector2(185, 34)
	map_filter.add_item("MAPA: TODOS", 0)
	for mi in MAP_IDS.size():
		map_filter.add_item(str(MAP_META[MAP_IDS[mi]]["short"]), mi + 1)
	var cur_mf := str(state.get("map_filter", "all"))
	map_filter.selected = 0 if cur_mf == "all" else (MAP_IDS.find(cur_mf) + 1)
	filter_bar.add_child(map_filter)

	var hide_btn := Button.new()
	var hiding := bool(state.get("hide_unavailable", false))
	hide_btn.text = "SÓ DISPONÍVEIS" if hiding else "MOSTRAR TODAS"
	hide_btn.custom_minimum_size = Vector2(138, 34)
	hide_btn.add_theme_font_size_override("font_size", 11)
	_style_tac_btn(hide_btn, Color(0.08, 0.14, 0.10, 0.9) if hiding else Color(0.06, 0.075, 0.10, 0.9), Color("#22C55E") if hiding else Color(1, 1, 1, 0.16), Color.WHITE if hiding else Color("#94A3B8"), 2, 10)
	filter_bar.add_child(hide_btn)

	# Fixed Table Header
	var tbl_hdr := PanelContainer.new()
	tbl_hdr.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.05, 0.068, 0.95), Color(1, 1, 1, 0.10), 2, 1, 2, 12, 5))
	left_vb.add_child(tbl_hdr)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	tbl_hdr.add_child(thb)
	for col_spec in [["SALA / ANFITRIÃO", 2.0, 0], ["SETOR / MAPA", 1.2, 0], ["ESQUADRÃO", 0.95, 1], ["STATUS", 0.9, 1], ["AÇÃO", 0.0, 2]]:
		var hl := Label.new()
		hl.text = str(col_spec[0])
		hl.add_theme_font_size_override("font_size", 10)
		hl.add_theme_color_override("font_color", Color("#94A3B8"))
		if float(col_spec[1]) > 0.0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hl.size_flags_stretch_ratio = float(col_spec[1])
		else:
			hl.custom_minimum_size = Vector2(96, 0)
		hl.horizontal_alignment = int(col_spec[2])
		thb.add_child(hl)

	# Public Rooms Scroll List
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(list_scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	list_scroll.add_child(list_vb)
	state["_list_vb"] = list_vb

	# RIGHT 36%: Create New Operation Panel
	var create_panel := PanelContainer.new()
	create_panel.custom_minimum_size = Vector2(345, 0)
	create_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_panel.size_flags_stretch_ratio = 1.0
	create_panel.add_theme_stylebox_override("panel", _sb(Color(0.045, 0.055, 0.075, 0.92), Color("#FF6A00"), 3, 1, 2, 16, 14))
	split.add_child(create_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 9)
	create_panel.add_child(cvb)

	var c_hdr := HBoxContainer.new()
	c_hdr.add_theme_constant_override("separation", 8)
	cvb.add_child(c_hdr)
	var c_ico := TacticalIconScript.new()
	c_ico.setup("play", Color("#FF6A00"), Color("#FF6A00"), Vector2(15, 15), 1.8)
	c_hdr.add_child(c_ico)
	var ct := Label.new()
	ct.text = "CRIAR NOVA OPERAÇÃO"
	ct.add_theme_font_size_override("font_size", 16)
	ct.add_theme_color_override("font_color", Color("#FF6A00"))
	c_hdr.add_child(ct)

	var draft_map := str(state.get("draft_map", GameData.selected_map_id))
	if not MAP_META.has(draft_map):
		draft_map = "hospital"
	state["draft_map"] = draft_map

	# Live Map Preview Card inside Create Panel
	var prev_card := PanelContainer.new()
	cvb.add_child(prev_card)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 3)
	prev_card.add_child(pvb)
	var prev_sec := Label.new()
	prev_sec.add_theme_font_size_override("font_size", 10)
	pvb.add_child(prev_sec)
	var prev_name := Label.new()
	prev_name.add_theme_font_size_override("font_size", 14)
	prev_name.add_theme_color_override("font_color", Color("#F4F6F9"))
	pvb.add_child(prev_name)
	var prev_desc := Label.new()
	prev_desc.add_theme_font_size_override("font_size", 11)
	prev_desc.add_theme_color_override("font_color", Color("#94A3B8"))
	prev_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	pvb.add_child(prev_desc)

	var update_preview := func(mid_p: String) -> void:
		var mm: Dictionary = MAP_META.get(mid_p, MAP_META["hospital"])
		var mcfg: Dictionary = GameData.MAPS.get(mid_p, {})
		var acc: Color = mm["accent"]
		prev_card.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.038, 0.052, 0.92), acc, 3, 1, 2, 10, 8))
		prev_sec.text = str(mm["sector"])
		prev_sec.add_theme_color_override("font_color", acc)
		prev_name.text = str(mm["short"])
		prev_desc.text = str(mcfg.get("subtitle", ""))
	update_preview.call(draft_map)

	var name_lbl := Label.new()
	name_lbl.text = "NOME DA SALA:"
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	cvb.add_child(name_lbl)

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "ESQUADRÃO DE @%s" % MarketService.get_display_name()
	name_edit.text = str(state.get("draft_name", ""))
	name_edit.max_length = 36
	name_edit.custom_minimum_size = Vector2(0, 36)
	_style_input(name_edit)
	name_edit.text_changed.connect(func(t: String): state["draft_name"] = t)
	cvb.add_child(name_edit)

	var map_lbl := Label.new()
	map_lbl.text = "MAPA DA OPERAÇÃO:"
	map_lbl.add_theme_font_size_override("font_size", 11)
	map_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	cvb.add_child(map_lbl)

	var map_opt := OptionButton.new()
	map_opt.custom_minimum_size = Vector2(0, 36)
	for i in MAP_IDS.size():
		var mid: String = str(MAP_IDS[i])
		map_opt.add_item(str(MAP_META[mid]["short"]), i)
	map_opt.selected = maxi(0, MAP_IDS.find(draft_map))
	map_opt.item_selected.connect(func(idx: int):
		var picked: String = str(MAP_IDS[clampi(idx, 0, MAP_IDS.size() - 1)])
		state["draft_map"] = picked
		update_preview.call(picked)
	)
	cvb.add_child(map_opt)

	# Segmented Visibility Selector (Replaces dark CheckBox)
	var vis_lbl := Label.new()
	vis_lbl.text = "VISIBILIDADE DA SALA:"
	vis_lbl.add_theme_font_size_override("font_size", 11)
	vis_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	cvb.add_child(vis_lbl)

	var vis_row := HBoxContainer.new()
	vis_row.add_theme_constant_override("separation", 6)
	cvb.add_child(vis_row)
	var btn_pub := Button.new()
	btn_pub.text = "PÚBLICA (NA LISTA)"
	btn_pub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_pub.custom_minimum_size = Vector2(0, 36)
	btn_pub.add_theme_font_size_override("font_size", 11)
	var btn_priv := Button.new()
	btn_priv.text = "PRIVADA (CÓDIGO)"
	btn_priv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_priv.custom_minimum_size = Vector2(0, 36)
	btn_priv.add_theme_font_size_override("font_size", 11)
	vis_row.add_child(btn_pub)
	vis_row.add_child(btn_priv)

	var sync_vis_btns := func() -> void:
		var priv := bool(state.get("draft_private", false))
		_style_tac_btn(btn_pub, Color(0.06, 0.18, 0.10, 0.96) if not priv else Color(0.05, 0.06, 0.08, 0.8), Color("#22C55E") if not priv else Color(1, 1, 1, 0.14), Color.WHITE if not priv else Color("#94A3B8"), 3 if not priv else 1, 8)
		_style_tac_btn(btn_priv, Color(0.24, 0.08, 0.08, 0.96) if priv else Color(0.05, 0.06, 0.08, 0.8), Color("#FF6A00") if priv else Color(1, 1, 1, 0.14), Color.WHITE if priv else Color("#94A3B8"), 3 if priv else 1, 8)
	btn_pub.pressed.connect(func():
		AudioSynth.play_ui_tab()
		state["draft_private"] = false
		sync_vis_btns.call()
	)
	btn_priv.pressed.connect(func():
		AudioSynth.play_ui_tab()
		state["draft_private"] = true
		sync_vis_btns.call()
	)
	sync_vis_btns.call()

	# Max Players Segmented Selector (2 / 3 / 4)
	var max_lbl := Label.new()
	max_lbl.text = "TAMANHO MÁXIMO DO ESQUADRÃO:"
	max_lbl.add_theme_font_size_override("font_size", 11)
	max_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	cvb.add_child(max_lbl)

	var max_row := HBoxContainer.new()
	max_row.add_theme_constant_override("separation", 6)
	cvb.add_child(max_row)
	var max_btns: Dictionary = {}
	for mp_cnt in [2, 3, 4]:
		var mb := Button.new()
		mb.text = "%d JOGADORES" % mp_cnt
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 32)
		mb.add_theme_font_size_override("font_size", 11)
		max_row.add_child(mb)
		max_btns[mp_cnt] = mb
	var sync_max_btns := func() -> void:
		var cur_m := clampi(int(state.get("draft_max_players", 4)), 2, 4)
		for k: int in [2, 3, 4]:
			var act: bool = (k == cur_m)
			_style_tac_btn(max_btns[k], Color(0.14, 0.09, 0.05, 0.95) if act else Color(0.05, 0.06, 0.08, 0.8), Color("#FF6A00") if act else Color(1, 1, 1, 0.14), Color.WHITE if act else Color("#94A3B8"), 2 if act else 1, 6)
	for mp_cnt in [2, 3, 4]:
		(max_btns[mp_cnt] as Button).pressed.connect(func():
			AudioSynth.play_ui_tab()
			state["draft_max_players"] = mp_cnt
			sync_max_btns.call()
		)
	sync_max_btns.call()

	var sp_r := Control.new()
	sp_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cvb.add_child(sp_r)

	var create_btn := Button.new()
	create_btn.text = "CRIAR SALA"
	create_btn.custom_minimum_size = Vector2(0, 48)
	create_btn.add_theme_font_size_override("font_size", 15)
	_style_tac_btn(create_btn, Color("#EA580C"), Color("#FF9A3C"), Color.WHITE, 4, 14)
	_attach_ico(create_btn, "play", Color.WHITE, Color("#FFE0B2"), Vector2(14, 14))
	_bind_hover_anim(create_btn, true)
	var trigger_create := func(force_public: bool = false) -> void:
		if bool(state.get("_creating", false)):
			return
		state["_creating"] = true
		create_btn.disabled = true
		create_btn.text = "CRIANDO SALA..."
		var chosen_map: String = str(MAP_IDS[clampi(map_opt.selected, 0, MAP_IDS.size() - 1)])
		var priv_flag := false if force_public else bool(state.get("draft_private", false))
		var max_p := clampi(int(state.get("draft_max_players", 4)), 2, 4)
		if force_public:
			state["draft_private"] = false
			sync_vis_btns.call()
		on_create.call(name_edit.text, chosen_map, priv_flag, max_p)
	create_btn.pressed.connect(func(): trigger_create.call(false))
	cvb.add_child(create_btn)

	# Wire filter changes -> incremental row rebuild (zero focus loss!)
	var quick_pub_create := func() -> void: trigger_create.call(true)
	search_edit.text_changed.connect(func(txt: String):
		state["search"] = txt
		rebuild_room_rows(state, on_join, quick_pub_create, on_refresh)
	)
	map_filter.item_selected.connect(func(idx: int):
		state["map_filter"] = "all" if idx == 0 else str(MAP_IDS[clampi(idx - 1, 0, MAP_IDS.size() - 1)])
		rebuild_room_rows(state, on_join, quick_pub_create, on_refresh)
	)
	hide_btn.pressed.connect(func():
		AudioSynth.play_ui_tab()
		var nxt := not bool(state.get("hide_unavailable", false))
		state["hide_unavailable"] = nxt
		hide_btn.text = "SÓ DISPONÍVEIS" if nxt else "MOSTRAR TODAS"
		_style_tac_btn(hide_btn, Color(0.08, 0.14, 0.10, 0.9) if nxt else Color(0.06, 0.075, 0.10, 0.9), Color("#22C55E") if nxt else Color(1, 1, 1, 0.16), Color.WHITE if nxt else Color("#94A3B8"), 2, 10)
		rebuild_room_rows(state, on_join, quick_pub_create, on_refresh)
	)

	state["_join_cb"] = on_join
	state["_quick_create_cb"] = quick_pub_create
	state["_refresh_cb"] = on_refresh
	rebuild_room_rows(state, on_join, quick_pub_create, on_refresh)

static func rebuild_room_rows(state: Dictionary, on_join: Callable, on_quick_create: Callable, on_refresh: Callable) -> void:
	var list_vb = state.get("_list_vb", null)
	if not is_instance_valid(list_vb):
		return
	for c in (list_vb as Control).get_children():
		list_vb.remove_child(c)
		c.queue_free()

	var q := str(state.get("search", "")).strip_edges().to_lower()
	var mf := str(state.get("map_filter", "all"))
	var hide_unavail := bool(state.get("hide_unavailable", false))

	var filtered: Array[Dictionary] = []
	for r in NetService.cached_rooms:
		var rname_l := str(r.get("name", "")).to_lower()
		var host_l := str(r.get("host_display", r.get("host", ""))).to_lower()
		var mid := str(r.get("map_id", "hospital"))
		var p_cnt := (r.get("players", []) as Array).size()
		var max_p := clampi(int(r.get("max_players", 4)), 2, 4)
		var is_play := str(r.get("status", "waiting")) == "playing"
		if q != "" and not (q in rname_l or q in host_l):
			continue
		if mf != "all" and mid != mf:
			continue
		if hide_unavail and (is_play or p_cnt >= max_p):
			continue
		filtered.append(r)

	if filtered.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_card.add_theme_stylebox_override("panel", _sb(Color(0.038, 0.046, 0.062, 0.84), Color(1, 1, 1, 0.10), 2, 1, 2, 24, 24))
		list_vb.add_child(empty_card)

		var evb := VBoxContainer.new()
		evb.alignment = BoxContainer.ALIGNMENT_CENTER
		evb.add_theme_constant_override("separation", 10)
		empty_card.add_child(evb)

		var radar := RadarSweepGraphic.new()
		radar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		evb.add_child(radar)

		var et := Label.new()
		et.text = "NENHUMA OPERAÇÃO PÚBLICA ATIVA NO SETOR" if NetService.cached_rooms.is_empty() else "NENHUMA SALA CORRESPONDE AO FILTRO ATUAL"
		et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		et.add_theme_font_size_override("font_size", 16)
		et.add_theme_color_override("font_color", Color("#F4F6F9"))
		evb.add_child(et)

		var es := Label.new()
		es.text = "Crie sua sala pública ao lado ou entre instantaneamente com o código de 6 dígitos do seu amigo."
		es.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		es.autowrap_mode = TextServer.AUTOWRAP_WORD
		es.add_theme_font_size_override("font_size", 12)
		es.add_theme_color_override("font_color", Color("#94A3B8"))
		evb.add_child(es)

		var ehb := HBoxContainer.new()
		ehb.alignment = BoxContainer.ALIGNMENT_CENTER
		ehb.add_theme_constant_override("separation", 10)
		evb.add_child(ehb)

		var q_create := Button.new()
		q_create.text = "CRIAR SALA PÚBLICA"
		q_create.custom_minimum_size = Vector2(184, 38)
		q_create.add_theme_font_size_override("font_size", 12)
		_style_tac_btn(q_create, Color("#EA580C"), Color("#FF9A3C"), Color.WHITE, 3, 12)
		_attach_ico(q_create, "play", Color.WHITE, Color("#FFE0B2"), Vector2(13, 13))
		_bind_hover_anim(q_create, true)
		q_create.pressed.connect(on_quick_create)
		ehb.add_child(q_create)

		var q_ref := Button.new()
		q_ref.text = "ATUALIZAR VARREDURA"
		q_ref.custom_minimum_size = Vector2(186, 38)
		q_ref.add_theme_font_size_override("font_size", 12)
		_style_tac_btn(q_ref, Color(0.07, 0.09, 0.13, 0.92), Color(1, 1, 1, 0.18), Color("#E2E8F0"), 2, 12)
		_attach_ico(q_ref, "refresh", Color("#E2E8F0"), Color("#FF6A00"), Vector2(13, 13))
		_bind_hover_anim(q_ref)
		q_ref.pressed.connect(on_refresh)
		ehb.add_child(q_ref)
		return

	for r in filtered:
		var mid := str(r.get("map_id", "hospital"))
		var mm: Dictionary = MAP_META.get(mid, MAP_META["hospital"])
		var m_acc: Color = mm["accent"]
		var p_cnt := (r.get("players", []) as Array).size()
		var max_p := clampi(int(r.get("max_players", 4)), 2, 4)
		var is_play := str(r.get("status", "waiting")) == "playing"
		var is_full := p_cnt >= max_p
		var can_join := not is_play and not is_full

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _sb(Color(0.052, 0.064, 0.086, 0.90), Color(1, 1, 1, 0.14), 3, 1, 2, 12, 9))
		list_vb.add_child(card)
		card.mouse_entered.connect(func():
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color(1.08, 1.06, 1.04, 1.0), 0.12)
		)
		card.mouse_exited.connect(func():
			if DisplayServer.get_name() != "headless":
				var tw := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(card, "modulate", Color.WHITE, 0.14)
		)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		# Col 1: Room + Host
		var col1 := VBoxContainer.new()
		col1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col1.size_flags_stretch_ratio = 2.0
		col1.add_theme_constant_override("separation", 1)
		row.add_child(col1)
		var rt := Label.new()
		rt.text = str(r.get("name", "Esquadrão"))
		rt.add_theme_font_size_override("font_size", 14)
		rt.add_theme_color_override("font_color", Color("#F8FAFC"))
		col1.add_child(rt)
		var rhost := Label.new()
		rhost.text = "HOST @%s  •  CÓD %s" % [str(r.get("host_display", r.get("host", ""))), str(r.get("code", "----"))]
		rhost.add_theme_font_size_override("font_size", 11)
		rhost.add_theme_color_override("font_color", Color("#94A3B8"))
		col1.add_child(rhost)

		# Col 2: Map Badge
		var m_wrap := CenterContainer.new()
		m_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_wrap.size_flags_stretch_ratio = 1.2
		row.add_child(m_wrap)
		var mbadge := PanelContainer.new()
		mbadge.add_theme_stylebox_override("panel", _sb(Color(m_acc.r, m_acc.g, m_acc.b, 0.12), m_acc, 2, 1, 2, 8, 4))
		m_wrap.add_child(mbadge)
		var ml := Label.new()
		ml.text = str(mm["short"]).replace(" ABANDONADO", "").replace(" ABANDONADA", "")
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", m_acc)
		mbadge.add_child(ml)

		# Col 3: Squad Slots Pips (X/Y)
		var sq_col := VBoxContainer.new()
		sq_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq_col.size_flags_stretch_ratio = 0.95
		sq_col.alignment = BoxContainer.ALIGNMENT_CENTER
		sq_col.add_theme_constant_override("separation", 3)
		row.add_child(sq_col)
		var sq_lbl := Label.new()
		sq_lbl.text = "%d / %d" % [p_cnt, max_p]
		sq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sq_lbl.add_theme_font_size_override("font_size", 12)
		sq_lbl.add_theme_color_override("font_color", Color("#F4F6F9"))
		sq_col.add_child(sq_lbl)
		var pips := HBoxContainer.new()
		pips.alignment = BoxContainer.ALIGNMENT_CENTER
		pips.add_theme_constant_override("separation", 3)
		sq_col.add_child(pips)
		for pi in max_p:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(14, 4)
			pip.color = Color("#FF6A00") if pi < p_cnt else Color(1, 1, 1, 0.16)
			pips.add_child(pip)

		# Col 4: Status Badge + Ping
		var st_col_v := VBoxContainer.new()
		st_col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st_col_v.size_flags_stretch_ratio = 0.9
		st_col_v.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(st_col_v)
		var st_txt := "EM PARTIDA" if is_play else ("CHEIA" if is_full else "NO LOBBY")
		var st_c := Color("#EF4444") if is_play else (Color("#F59E0B") if is_full else Color("#22C55E"))
		var st_l := Label.new()
		st_l.text = st_txt
		st_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_l.add_theme_font_size_override("font_size", 11)
		st_l.add_theme_color_override("font_color", st_c)
		st_col_v.add_child(st_l)
		if NetService.lobby_ping_ms > 0:
			var ping_l := Label.new()
			ping_l.text = "%dms" % NetService.lobby_ping_ms
			ping_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ping_l.add_theme_font_size_override("font_size", 10)
			ping_l.add_theme_color_override("font_color", Color("#64748B"))
			st_col_v.add_child(ping_l)

		# Col 5: Join Action Button
		var rid := str(r.get("id", ""))
		var jbtn := Button.new()
		jbtn.text = "ENTRAR" if can_join else ("JOGANDO" if is_play else "CHEIA")
		jbtn.custom_minimum_size = Vector2(96, 36)
		jbtn.add_theme_font_size_override("font_size", 12)
		jbtn.disabled = not can_join
		_style_tac_btn(jbtn, Color(0.08, 0.24, 0.12, 0.95), Color("#22C55E"), Color.WHITE, 2, 10)
		if can_join:
			_bind_hover_anim(jbtn, true)
			jbtn.pressed.connect(func():
				show_toast(state, "CONECTANDO À SALA...", false)
				on_join.call(rid, "")
			)
		row.add_child(jbtn)
