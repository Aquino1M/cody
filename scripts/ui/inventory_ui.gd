class_name InventoryUI
extends RefCounted

const GunsmithStageScript := preload("res://scripts/ui/gunsmith_stage_3d.gd")
const TacticalIconScript := preload("res://scripts/ui/tactical_icon.gd")

const WEP_CATEGORIES := [
	["all", "TODAS"],
	["pistol", "PISTOLAS"],
	["smg", "SMGs"],
	["rifle", "FUZIS"],
	["shotgun", "ESCOPETAS"],
	["lmg", "LMGs"],
	["sniper", "SNIPERS"],
	["special", "ESPECIAIS"],
]

const WEP_TYPE_PT := {
	"pistol": "PISTOLA",
	"smg": "SUBMETRALHADORA",
	"rifle": "FUZIL DE ASSALTO",
	"shotgun": "ESCOPETA",
	"lmg": "METRALHADORA PESADA",
	"sniper": "RIFLE DE PRECISÃO",
	"special": "ARMA ESPECIAL",
}

const RARITY_ORDER := {"COMUM": 0, "INCOMUM": 1, "RARA": 2, "ÉPICA": 3, "LENDÁRIA": 4, "MÍTICA": 5}

static func _panel(bg: Color, bd: Color, bw_top: int = 1, bw_left: int = 1, rad: int = 4, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(1)
	sb.border_width_top = bw_top
	sb.border_width_left = bw_left
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	return sb

static func _btn(bg: Color, bd: Color, rad: int = 3, pad_h: int = 10, bw_top: int = 1, bw_left: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(1)
	sb.border_width_top = bw_top
	sb.border_width_left = bw_left
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb

static func _apply_btn_states(btn: Button, bg: Color, bd: Color, txt: Color, hover_bg: Color = Color.TRANSPARENT, rad: int = 3, pad_h: int = 10) -> void:
	var h_bg := hover_bg if hover_bg != Color.TRANSPARENT else bg.lightened(0.14)
	btn.add_theme_stylebox_override("normal", _btn(bg, bd, rad, pad_h))
	btn.add_theme_stylebox_override("hover", _btn(h_bg, bd.lightened(0.18), rad, pad_h))
	btn.add_theme_stylebox_override("pressed", _btn(bg.darkened(0.12), bd, rad, pad_h))
	btn.add_theme_stylebox_override("focus", _btn(bg, Color("#FF6A00"), rad, pad_h))
	btn.add_theme_stylebox_override("disabled", _btn(Color(bg.r, bg.g, bg.b, 0.72), Color(bd.r, bd.g, bd.b, 0.55), rad, pad_h))
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_color_override("font_disabled_color", txt)

static func _icon(kind: String, col: Color, acc: Color, sz: Vector2 = Vector2(16, 16)) -> Control:
	var ic := TacticalIconScript.new()
	ic.setup(kind, col, acc, sz, 1.8)
	return ic

static func _find_best_serialized(inv_items: Array, wid: String, sid: String) -> Dictionary:
	var best: Dictionary = {}
	for raw_it in inv_items:
		if typeof(raw_it) != TYPE_DICTIONARY:
			continue
		var it: Dictionary = raw_it
		if str(it.get("skin_id", "")) != sid:
			continue
		if best.is_empty():
			best = it
		elif str(it.get("weapon_id", "")) == wid and str(best.get("weapon_id", "")) != wid:
			best = it
		elif str(it.get("weapon_id", "")) == str(best.get("weapon_id", "")) and float(it.get("float_val", 1.0)) < float(best.get("float_val", 1.0)):
			best = it
	return best

static func _count_skin_copies(inv_items: Array, sid: String) -> int:
	var n := 0
	for raw_it in inv_items:
		if typeof(raw_it) == TYPE_DICTIONARY and str(raw_it.get("skin_id", "")) == sid:
			n += 1
	return n

static func _is_skin_owned(sid: String) -> bool:
	if sid == "standard":
		return true
	var owned: Dictionary = GameData.save_data.get("owned_skins", {})
	return bool(owned.get(sid, false))

static func _restore_scroll(sc: ScrollContainer, val: int) -> void:
	if val <= 0 or not is_instance_valid(sc):
		return
	var sb := sc.get_v_scroll_bar()
	if sb != null:
		sb.changed.connect(func():
			if is_instance_valid(sc):
				sc.scroll_vertical = val
		, CONNECT_ONE_SHOT)
	sc.set_deferred("scroll_vertical", val)

static func build_view(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> void:
	# Preserve persistent 3D Gunsmith stage before clearing UI containers so orbit/zoom never resets
	var stage: SubViewportContainer = state.get("_stage_ctrl", null) as SubViewportContainer
	if stage != null and is_instance_valid(stage) and stage.get_parent() != null:
		stage.get_parent().remove_child(stage)
	elif stage == null or not is_instance_valid(stage):
		stage = GunsmithStageScript.new()
		state["_stage_ctrl"] = stage

	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

	root.add_theme_constant_override("separation", 8)

	var eq_wid: String = GameData.get_equipped_weapon()
	var sel_wid: String = str(state.get("weapon_id", eq_wid))
	if not GameData.WEAPONS.has(sel_wid):
		sel_wid = eq_wid
		state["weapon_id"] = sel_wid

	var eq_sid_for_sel: String = GameData.get_weapon_skin_id(sel_wid)
	var preview_sid: String = str(state.get("preview_skin_id", eq_sid_for_sel))
	if not GameData.WEAPON_SKINS.has(preview_sid):
		preview_sid = eq_sid_for_sel
		state["preview_skin_id"] = preview_sid

	var inv_items: Array = GameData.save_data.get("inventory_items", [])
	var w_cfg: Dictionary = GameData.WEAPONS[sel_wid]
	var preview_sk: Dictionary = GameData.get_skin_bonuses(preview_sid)
	var preview_rcol: Color = Color("#FF6A00") if preview_sid == "standard" else Color(GameData.RARITY_COLORS.get(str(preview_sk.get("rarity", "COMUM")), Color("#94a3b8")))
	var is_preview_owned: bool = _is_skin_owned(preview_sid)
	var is_loadout_exact: bool = (sel_wid == eq_wid and preview_sid == eq_sid_for_sel and is_preview_owned)
	var is_previewing_unequipped_skin: bool = (preview_sid != eq_sid_for_sel)

	# ==================== 1. TOP HEADER BAR ====================
	var hdr_panel := PanelContainer.new()
	hdr_panel.add_theme_stylebox_override("panel", _panel(Color(0.043, 0.051, 0.071, 0.94), Color("#252d3d"), 2, 1, 3, 8))
	root.add_child(hdr_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	hdr_panel.add_child(top)

	var title_ic := _icon("inventory", Color("#F4F6F9"), Color("#FF6A00"), Vector2(20, 20))
	top.add_child(title_ic)

	var title_col := VBoxContainer.new()
	title_col.add_theme_constant_override("separation", 0)
	top.add_child(title_col)

	var title := Label.new()
	title.text = "INVENTÁRIO 3D // ARSENAL TÁTICO"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#F4F6F9"))
	title_col.add_child(title)

	var eq_w_name := str(GameData.WEAPONS[eq_wid]["name"]).to_upper()
	var eq_s_id := GameData.get_weapon_skin_id(eq_wid)
	var eq_s_name := "Padrão" if eq_s_id == "standard" else str(GameData.get_skin_bonuses(eq_s_id)["name"])
	var sub_loadout := Label.new()
	sub_loadout.text = "LOADOUT ATIVO: %s  |  SKIN: %s" % [eq_w_name, eq_s_name.to_upper()]
	sub_loadout.add_theme_font_size_override("font_size", 10)
	sub_loadout.add_theme_color_override("font_color", Color("#FF9A3C"))
	title_col.add_child(sub_loadout)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var notice := str(state.get("notice", ""))
	if notice != "":
		var n_err := bool(state.get("notice_err", false))
		var toast := PanelContainer.new()
		toast.add_theme_stylebox_override("panel", _panel(
			Color(0.24, 0.07, 0.08, 0.92) if n_err else Color(0.06, 0.19, 0.11, 0.92),
			Color("#EF4444") if n_err else Color("#22C55E"), 1, 3, 3, 6
		))
		top.add_child(toast)
		var thb := HBoxContainer.new()
		thb.add_theme_constant_override("separation", 6)
		toast.add_child(thb)
		thb.add_child(_icon("lock" if n_err else "check", Color.WHITE, Color("#F87171") if n_err else Color("#4ADE80"), Vector2(14, 14)))
		var nl := Label.new()
		nl.text = notice
		nl.add_theme_font_size_override("font_size", 11)
		nl.add_theme_color_override("font_color", Color("#FCA5A5") if n_err else Color("#BBF7D0"))
		thb.add_child(nl)

	# Wallet Chip
	var wal_p := PanelContainer.new()
	wal_p.add_theme_stylebox_override("panel", _panel(Color("#0D121B"), Color("#334155"), 1, 2, 3, 6))
	top.add_child(wal_p)
	var whb := HBoxContainer.new()
	whb.add_theme_constant_override("separation", 6)
	wal_p.add_child(whb)
	whb.add_child(_icon("coin", Color("#FACC15"), Color("#FF8800"), Vector2(15, 15)))
	var wallet := Label.new()
	wallet.text = "%d MOEDAS" % int(GameData.save_data.get("coins", 0))
	wallet.add_theme_font_size_override("font_size", 12)
	wallet.add_theme_color_override("font_color", Color("#FACC15"))
	whb.add_child(wallet)

	var close_btn := Button.new()
	close_btn.text = "[ESC] VOLTAR"
	close_btn.custom_minimum_size = Vector2(114, 34)
	close_btn.add_theme_font_size_override("font_size", 11)
	_apply_btn_states(close_btn, Color("#1E2430"), Color("#475569"), Color("#F1F5F9"), Color("#7F1D1D"))
	close_btn.pressed.connect(func():
		AudioSynth.play_ui_tab()
		callbacks["on_close"].call()
	)
	top.add_child(close_btn)

	# ==================== 2. 3-PANEL GUNSMITH BODY ====================
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)

	_build_left_weapon_panel(body, state, callbacks, sel_wid, eq_wid)
	_build_center_stage_panel(body, state, callbacks, stage, sel_wid, preview_sid, eq_sid_for_sel, eq_wid, w_cfg, preview_sk, preview_rcol, is_preview_owned, is_loadout_exact, is_previewing_unequipped_skin, inv_items)
	_build_right_skin_panel(body, state, callbacks, sel_wid, preview_sid, eq_sid_for_sel, eq_wid, w_cfg, inv_items, is_preview_owned, is_loadout_exact)

static func _build_left_weapon_panel(body: HBoxContainer, state: Dictionary, callbacks: Dictionary, sel_wid: String, eq_wid: String) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(288, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.27
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel(Color(0.051, 0.059, 0.082, 0.90), Color("#232C3D"), 2, 1, 4, 8))
	body.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	hdr.add_child(_icon("gun", Color("#CBD5E1"), Color("#FF6A00"), Vector2(16, 16)))
	var hl := Label.new()
	hl.text = "ARSENAL DE ARMAS"
	hl.add_theme_font_size_override("font_size", 12)
	hl.add_theme_color_override("font_color", Color("#F1F5F9"))
	hdr.add_child(hl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)
	var cnt_l := Label.new()
	cnt_l.text = "%d MODELOS" % GameData.WEAPONS.size()
	cnt_l.add_theme_font_size_override("font_size", 10)
	cnt_l.add_theme_color_override("font_color", Color("#64748B"))
	hdr.add_child(cnt_l)

	# Category filter grid (3x2 so zero wrapping/clipping at 1280x720)
	var active_cat := str(state.get("wep_cat", "all"))
	var cat_grid := GridContainer.new()
	cat_grid.columns = 3
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(cat_grid)

	for c_def in WEP_CATEGORIES:
		var cid := str(c_def[0])
		var cname := str(c_def[1])
		var active := (cid == active_cat)
		var cb := Button.new()
		cb.text = cname
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 26)
		cb.add_theme_font_size_override("font_size", 10)
		_apply_btn_states(
			cb,
			Color("#FF6A00") if active else Color("#121722"),
			Color("#FFB36B") if active else Color("#2A3447"),
			Color("#0B0E14") if active else Color("#CBD5E1"),
			Color("#FF8533") if active else Color("#1D2638"),
			2, 4
		)
		cb.pressed.connect(func():
			AudioSynth.play_ui_tab()
			callbacks["on_filter"].call({"wep_cat": cid, "_wep_scroll": 0})
		)
		cat_grid.add_child(cb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var vsb := scroll.get_v_scroll_bar()
	if vsb != null:
		vsb.value_changed.connect(func(v: float): state["_wep_scroll"] = int(v))

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)

	var w_list_idx := 0
	var sel_list_idx := -1
	for wid_raw in GameData.WEAPONS.keys():
		var wid := str(wid_raw)
		var w: Dictionary = GameData.WEAPONS[wid]
		if active_cat != "all" and str(w.get("type", "rifle")) != active_cat:
			continue
		var w_sid := GameData.get_weapon_skin_id(wid)
		var w_sk := GameData.get_skin_bonuses(w_sid)
		var w_rcol: Color = Color("#FF6A00") if w_sid == "standard" else Color(GameData.RARITY_COLORS.get(str(w_sk.get("rarity", "COMUM")), Color("#94A3B8")))
		var is_sel := (wid == sel_wid)
		var is_eq := (wid == eq_wid)
		if is_sel:
			sel_list_idx = w_list_idx
		w_list_idx += 1

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 58)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_bg := Color("#182336") if is_sel else (Color("#131823") if is_eq else Color("#0D111A"))
		var card_bd := Color("#FF6A00") if is_eq else (Color("#38BDF8") if is_sel else Color("#222A3B"))
		card.add_theme_stylebox_override("panel", _panel(card_bg, card_bd, 1, 3 if (is_eq or is_sel) else 1, 3, 4))
		list.add_child(card)

		var hit_btn := Button.new()
		hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hit_btn.custom_minimum_size = Vector2(0, 50)
		_apply_btn_states(hit_btn, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color.WHITE, Color(1, 1, 1, 0.06), 2, 2)
		hit_btn.pressed.connect(func():
			AudioSynth.play_ui_tab()
			callbacks["on_select_weapon"].call(wid)
		)
		card.add_child(hit_btn)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit_btn.add_child(row)

		# Cached 3D Render Card Thumbnail (UPDATE_ONCE via Preview3DService)
		var th_p := PanelContainer.new()
		th_p.custom_minimum_size = Vector2(90, 46)
		th_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th_p.add_theme_stylebox_override("panel", _panel(Color("#131B29"), w_rcol.lerp(Color("#334155"), 0.55), 1, 1, 2, 2))
		row.add_child(th_p)

		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = CrateStoreUI.get_weapon_icon(wid)
		th_p.add_child(tr)
		Preview3DService.bind_weapon_3d(tr, wid, w_sid)

		var txt_col := VBoxContainer.new()
		txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_col.alignment = BoxContainer.ALIGNMENT_CENTER
		txt_col.add_theme_constant_override("separation", 1)
		row.add_child(txt_col)

		var n_lbl := Label.new()
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n_lbl.text = str(w["name"]).to_upper()
		n_lbl.clip_text = true
		n_lbl.add_theme_font_size_override("font_size", 12)
		n_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		txt_col.add_child(n_lbl)

		var s_lbl := Label.new()
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cat_short := str(WEP_TYPE_PT.get(str(w.get("type", "rifle")), "ARMA")).split(" ")[0]
		var sk_disp := "Padrão" if w_sid == "standard" else str(w_sk["name"])
		s_lbl.text = "%s • %s" % [cat_short, sk_disp]
		s_lbl.clip_text = true
		s_lbl.add_theme_font_size_override("font_size", 10)
		s_lbl.add_theme_color_override("font_color", w_rcol if w_sid != "standard" else Color("#94A3B8"))
		txt_col.add_child(s_lbl)

		if is_eq:
			var eq_tag := PanelContainer.new()
			eq_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			eq_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			eq_tag.add_theme_stylebox_override("panel", _panel(Color("#FF6A00"), Color("#FFB36B"), 1, 1, 2, 4))
			row.add_child(eq_tag)
			var el := Label.new()
			el.mouse_filter = Control.MOUSE_FILTER_IGNORE
			el.text = "EQUIPADA"
			el.add_theme_font_size_override("font_size", 9)
			el.add_theme_color_override("font_color", Color("#0B0E14"))
			eq_tag.add_child(el)

	if bool(state.get("_scroll_wep_to_sel", false)) and sel_list_idx >= 0:
		state["_wep_scroll"] = maxi(0, (sel_list_idx - 2) * 63)
		state["_scroll_wep_to_sel"] = false
	elif sel_list_idx >= 5 and int(state.get("_wep_scroll", 0)) == 0:
		state["_wep_scroll"] = maxi(0, (sel_list_idx - 2) * 63)
	_restore_scroll(scroll, int(state.get("_wep_scroll", 0)))

static func _build_center_stage_panel(
	body: HBoxContainer,
	state: Dictionary,
	callbacks: Dictionary,
	stage: SubViewportContainer,
	sel_wid: String,
	preview_sid: String,
	eq_sid_for_sel: String,
	eq_wid: String,
	w_cfg: Dictionary,
	preview_sk: Dictionary,
	preview_rcol: Color,
	is_preview_owned: bool,
	is_loadout_exact: bool,
	is_previewing_unequipped_skin: bool,
	inv_items: Array
) -> void:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(440, 0)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 0.46
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	var flash_eq := bool(state.get("_equip_flash", false))
	var flash_prev := bool(state.get("_preview_flash", false))
	state["_equip_flash"] = false
	state["_preview_flash"] = false

	var base_bd := Color("#22C55E") if is_loadout_exact else (preview_rcol.lerp(Color("#334155"), 0.35))
	var frame_sb := _panel(Color("#080B10"), Color("#FF6A00") if flash_eq else base_bd, 2, 1, 4, 0)
	frame.add_theme_stylebox_override("panel", frame_sb)
	body.add_child(frame)

	if flash_eq and DisplayServer.get_name() != "headless":
		var btw := frame.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		btw.tween_property(frame_sb, "border_color", base_bd, 0.45)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(root_ctrl)

	# Layer 0: Interactive Live 3D Studio Viewport (add_child first so _ready initializes _vp/_cam/_accent)
	root_ctrl.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.set_weapon_skin(sel_wid, preview_sid, flash_eq or flash_prev, flash_eq)
	stage.set_active(true)

	# Layer 1 & 2: Top HUD Info (Left) + Discrete Camera Controls (Right)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root_ctrl.add_child(margin)

	var overlay_vb := VBoxContainer.new()
	overlay_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(overlay_vb)

	var top_overlay := HBoxContainer.new()
	top_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_overlay.add_theme_constant_override("separation", 18)
	overlay_vb.add_child(top_overlay)

	# Top-Left Floating Weapon Identity Card (dark frosted backing guarantees legibility over any bright skin)
	var info_card := PanelContainer.new()
	info_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_card.custom_minimum_size = Vector2(240, 0)
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_card.size_flags_stretch_ratio = 0.58
	info_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info_card.add_theme_stylebox_override("panel", _panel(Color(0.032, 0.042, 0.064, 0.78), Color("#243044"), 1, 2, 3, 8))
	top_overlay.add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 3)
	info_card.add_child(info_vb)

	var badges_hb := HFlowContainer.new()
	badges_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges_hb.add_theme_constant_override("h_separation", 6)
	badges_hb.add_theme_constant_override("v_separation", 3)
	info_vb.add_child(badges_hb)

	var type_lbl := Label.new()
	type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	type_lbl.text = str(WEP_TYPE_PT.get(str(w_cfg.get("type", "rifle")), "ARMA TÁTICA"))
	type_lbl.add_theme_font_size_override("font_size", 10)
	type_lbl.add_theme_color_override("font_color", Color("#FF6A00"))
	badges_hb.add_child(type_lbl)

	if is_loadout_exact:
		var eq_b := PanelContainer.new()
		eq_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eq_b.add_theme_stylebox_override("panel", _panel(Color(0.06, 0.25, 0.13, 0.90), Color("#22C55E"), 1, 1, 2, 3))
		badges_hb.add_child(eq_b)
		var eql := Label.new()
		eql.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eql.text = "EQUIPADA NO LOADOUT"
		eql.add_theme_font_size_override("font_size", 9)
		eql.add_theme_color_override("font_color", Color("#4ADE80"))
		eq_b.add_child(eql)
	elif sel_wid == eq_wid:
		var eqw_b := PanelContainer.new()
		eqw_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eqw_b.add_theme_stylebox_override("panel", _panel(Color(0.24, 0.12, 0.04, 0.86), Color("#FF6A00"), 1, 1, 2, 3))
		badges_hb.add_child(eqw_b)
		var eqwl := Label.new()
		eqwl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eqwl.text = "ARMA ATIVA"
		eqwl.add_theme_font_size_override("font_size", 9)
		eqwl.add_theme_color_override("font_color", Color("#FFB36B"))
		eqw_b.add_child(eqwl)

	if is_previewing_unequipped_skin:
		var pv_b := PanelContainer.new()
		pv_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv_b.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.16, 0.26, 0.90), Color("#38BDF8"), 1, 1, 2, 3))
		badges_hb.add_child(pv_b)
		var pvl := Label.new()
		pvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pvl.text = "PRÉ-VISUALIZAÇÃO"
		pvl.add_theme_font_size_override("font_size", 9)
		pvl.add_theme_color_override("font_color", Color("#7DD3FC"))
		pv_b.add_child(pvl)

	if not is_preview_owned:
		var lk_b := PanelContainer.new()
		lk_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lk_b.add_theme_stylebox_override("panel", _panel(Color(0.24, 0.07, 0.09, 0.90), Color("#EF4444"), 1, 1, 2, 3))
		badges_hb.add_child(lk_b)
		var lkhb := HBoxContainer.new()
		lkhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lkhb.add_theme_constant_override("separation", 4)
		lk_b.add_child(lkhb)
		lkhb.add_child(_icon("lock", Color("#FCA5A5"), Color("#EF4444"), Vector2(11, 11)))
		var lkl := Label.new()
		lkl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lkl.text = "BLOQUEADA"
		lkl.add_theme_font_size_override("font_size", 9)
		lkl.add_theme_color_override("font_color", Color("#FCA5A5"))
		lkhb.add_child(lkl)

	var wep_title := Label.new()
	wep_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_title.text = str(w_cfg["name"]).to_upper()
	wep_title.add_theme_font_size_override("font_size", 24)
	wep_title.add_theme_color_override("font_color", Color("#F8FAFC"))
	wep_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	wep_title.add_theme_constant_override("shadow_offset_x", 1)
	wep_title.add_theme_constant_override("shadow_offset_y", 2)
	info_vb.add_child(wep_title)

	var sk_row := HBoxContainer.new()
	sk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sk_row.add_theme_constant_override("separation", 6)
	info_vb.add_child(sk_row)

	var sk_lbl := Label.new()
	sk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sk_name_txt := "Padrão de Fábrica" if preview_sid == "standard" else str(preview_sk["name"])
	sk_lbl.text = sk_name_txt.to_upper()
	sk_lbl.add_theme_font_size_override("font_size", 13)
	sk_lbl.add_theme_color_override("font_color", preview_rcol)
	sk_row.add_child(sk_lbl)

	var rar_p := PanelContainer.new()
	rar_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rar_p.add_theme_stylebox_override("panel", _panel(Color(preview_rcol.r, preview_rcol.g, preview_rcol.b, 0.18), preview_rcol, 1, 1, 2, 3))
	sk_row.add_child(rar_p)
	var rar_txt := str(preview_sk.get("rarity", "COMUM")).to_upper()
	var cat_txt := str(w_cfg.get("category", w_cfg.get("type", "ARMA"))).to_upper()
	var rar_l := Label.new()
	rar_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rar_l.text = "%s  |  %s" % [rar_txt, cat_txt]
	rar_l.add_theme_font_size_override("font_size", 9)
	rar_l.add_theme_color_override("font_color", preview_rcol.lightened(0.25))
	rar_p.add_child(rar_l)

	var dot_tier := 1
	if "INCOMUM" in rar_txt:
		dot_tier = 2
	elif "RARA" in rar_txt:
		dot_tier = 3
	elif "ÉPICA" in rar_txt or "EPICA" in rar_txt:
		dot_tier = 4
	elif "LENDÁR" in rar_txt or "LENDAR" in rar_txt or "SECRET" in rar_txt:
		dot_tier = 5
	var dots_hb := HBoxContainer.new()
	dots_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots_hb.add_theme_constant_override("separation", 3)
	dots_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sk_row.add_child(dots_hb)
	for di in 5:
		var dot := ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(7, 7)
		dot.color = Color("#FF6A00") if di < dot_tier else Color("#243044")
		dots_hb.add_child(dot)

	var best_it := _find_best_serialized(inv_items, sel_wid, preview_sid)
	if not best_it.is_empty():
		var ser_l := Label.new()
		ser_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ser_l.text = "SERIAL #%d  •  FLOAT %.4f (%s)" % [int(best_it.get("serial", 0)), float(best_it.get("float_val", 0.0)), str(best_it.get("qcode", "TE"))]
		ser_l.add_theme_font_size_override("font_size", 10)
		ser_l.add_theme_color_override("font_color", Color("#94A3B8"))
		info_vb.add_child(ser_l)

	var bdg_row := HBoxContainer.new()
	bdg_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bdg_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bdg_row.add_theme_constant_override("separation", 5)
	info_vb.add_child(bdg_row)
	bdg_row.add_child(_icon("bolt", preview_rcol, preview_rcol, Vector2(13, 13)))
	var pw_lbl := Label.new()
	pw_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	pw_lbl.text = GameData.get_skin_bonus_badges(preview_sid).replace("/", "\u2060/\u2060").replace(" HP", "\u00A0HP")
	pw_lbl.add_theme_font_size_override("font_size", 10)
	pw_lbl.add_theme_color_override("font_color", Color("#4ADE80") if preview_sid != "standard" else Color("#CBD5E1"))
	bdg_row.add_child(pw_lbl)

	# Top-Right Discrete Stage Controls
	var cam_ctrls := VBoxContainer.new()
	cam_ctrls.alignment = BoxContainer.ALIGNMENT_BEGIN
	cam_ctrls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cam_ctrls.size_flags_stretch_ratio = 0.42
	cam_ctrls.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cam_ctrls.add_theme_constant_override("separation", 4)
	top_overlay.add_child(cam_ctrls)

	var cam_row := HBoxContainer.new()
	cam_row.alignment = BoxContainer.ALIGNMENT_END
	cam_row.add_theme_constant_override("separation", 4)
	cam_ctrls.add_child(cam_row)

	var reset_btn := Button.new()
	reset_btn.text = "[R] RESETAR"
	reset_btn.tooltip_text = "Resetar ângulo e zoom da câmera [R]"
	reset_btn.custom_minimum_size = Vector2(78, 26)
	reset_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(reset_btn, Color(0.08, 0.11, 0.16, 0.88), Color("#334155"), Color("#E2E8F0"), Color.TRANSPARENT, 3, 6)
	reset_btn.pressed.connect(func():
		AudioSynth.play_ui_tab()
		stage.reset_camera()
	)
	cam_row.add_child(reset_btn)

	var is_vm: bool = (str(stage.get("view_mode")) == "viewmodel")
	var arma_btn := Button.new()
	arma_btn.text = "ARMA 3D"
	arma_btn.tooltip_text = "Vitrine 3D limpa (somente arma, sem braços, arraste 360° e zoom)"
	arma_btn.custom_minimum_size = Vector2(74, 26)
	arma_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(
		arma_btn,
		Color("#FF6A00") if not is_vm else Color(0.08, 0.11, 0.16, 0.88),
		Color("#FFB36B") if not is_vm else Color("#334155"),
		Color("#0B0E14") if not is_vm else Color("#E2E8F0"),
		Color.TRANSPARENT, 3, 6
	)
	arma_btn.pressed.connect(func():
		AudioSynth.play_ui_tab()
		stage.set_view_mode("weapon")
		callbacks["on_refresh"].call()
	)
	cam_row.add_child(arma_btn)

	var insp_btn := Button.new()
	insp_btn.text = "INSPEÇÃO"
	insp_btn.tooltip_text = "Inspeção em 1ª pessoa com mãos táticas IK (clique novamente para repetir)"
	insp_btn.custom_minimum_size = Vector2(74, 26)
	insp_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(
		insp_btn,
		Color("#FF6A00") if is_vm else Color(0.08, 0.11, 0.16, 0.88),
		Color("#FFB36B") if is_vm else Color("#38BDF8"),
		Color("#0B0E14") if is_vm else Color("#BAE6FD"),
		Color.TRANSPARENT, 3, 6
	)
	insp_btn.pressed.connect(func():
		AudioSynth.play_inspect()
		stage.set_view_mode("viewmodel")
		if stage.has_method("play_inspect_animation"):
			stage.play_inspect_animation()
		callbacks["on_refresh"].call()
	)
	cam_row.add_child(insp_btn)

	# Push bottom stats bar cleanly to bottom without blocking central gun drag area
	var mid_sp := Control.new()
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_vb.add_child(mid_sp)

	# Layer 3: Bottom Animated Weapon Stats + Drag Hint
	var bot_p := PanelContainer.new()
	bot_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_p.add_theme_stylebox_override("panel", _panel(Color(0.043, 0.055, 0.082, 0.86), Color("#243044"), 1, 1, 3, 8))
	overlay_vb.add_child(bot_p)

	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.add_theme_constant_override("separation", 5)
	bot_p.add_child(bvb)

	var stats_grid := GridContainer.new()
	stats_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 10)
	stats_grid.add_theme_constant_override("v_separation", 4)
	bvb.add_child(stats_grid)

	var new_stats: Array = EquipmentUI._weapon_stat_bars(sel_wid, preview_sid)
	var base_stats: Array = EquipmentUI._weapon_stat_bars(sel_wid, "standard")
	var prev_vals: Array = state.get("_prev_stat_vals", [50, 50, 50, 50, 50])
	var next_vals: Array = []

	for i in new_stats.size():
		var st_row: Array = new_stats[i]
		var s_name := str(st_row[0])
		var target_v := int(st_row[1])
		var base_v := int(base_stats[i][1]) if i < base_stats.size() else target_v
		var old_v := int(prev_vals[i]) if i < prev_vals.size() else target_v
		next_vals.append(target_v)

		var s_cell := HBoxContainer.new()
		s_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_cell.add_theme_constant_override("separation", 5)
		stats_grid.add_child(s_cell)

		var kl := Label.new()
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.text = s_name
		kl.custom_minimum_size = Vector2(72, 0)
		kl.add_theme_font_size_override("font_size", 9)
		kl.add_theme_color_override("font_color", Color("#94A3B8"))
		s_cell.add_child(kl)

		var pb := ProgressBar.new()
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(38, 8)
		pb.min_value = 0.0
		pb.max_value = 100.0
		pb.value = float(old_v)
		pb.show_percentage = false
		var trk := StyleBoxFlat.new()
		trk.bg_color = Color("#161E2E")
		trk.set_corner_radius_all(2)
		var fl := StyleBoxFlat.new()
		fl.bg_color = preview_rcol.lerp(Color("#38BDF8"), 0.35)
		fl.set_corner_radius_all(2)
		pb.add_theme_stylebox_override("background", trk)
		pb.add_theme_stylebox_override("fill", fl)
		s_cell.add_child(pb)

		if DisplayServer.get_name() == "headless":
			pb.value = float(target_v)
		else:
			var tw := pb.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(pb, "value", float(target_v), 0.28)

		var vl := Label.new()
		vl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var delta_v := target_v - base_v
		if delta_v > 0:
			vl.text = "%d (+%d)" % [target_v, delta_v]
			vl.add_theme_color_override("font_color", Color("#4ADE80"))
		elif delta_v < 0:
			vl.text = "%d (%d)" % [target_v, delta_v]
			vl.add_theme_color_override("font_color", Color("#F87171"))
		else:
			vl.text = "%d" % target_v
			vl.add_theme_color_override("font_color", Color("#E2E8F0"))
		vl.custom_minimum_size = Vector2(44, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 9)
		s_cell.add_child(vl)

	state["_prev_stat_vals"] = next_vals

	var hint_row := HBoxContainer.new()
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bvb.add_child(hint_row)
	var cap_lbl := Label.new()
	cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_lbl.text = "MUNIÇÃO: %d/%d  •  $%d" % [int(w_cfg["mag"]), int(w_cfg["reserve"]), int(w_cfg["unlock"])]
	cap_lbl.add_theme_font_size_override("font_size", 9)
	cap_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	hint_row.add_child(cap_lbl)

	var hsp := Control.new()
	hsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_row.add_child(hsp)

	var orbit_lbl := Label.new()
	orbit_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orbit_lbl.text = "Arraste: 360° • Scroll: Zoom • [R] Reset • [E] Equipar" if is_preview_owned else "Arraste: 360° • Scroll: Zoom • [R] Reset"
	orbit_lbl.add_theme_font_size_override("font_size", 9)
	orbit_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	hint_row.add_child(orbit_lbl)

static func _build_right_skin_panel(
	body: HBoxContainer,
	state: Dictionary,
	callbacks: Dictionary,
	sel_wid: String,
	preview_sid: String,
	eq_sid_for_sel: String,
	eq_wid: String,
	w_cfg: Dictionary,
	inv_items: Array,
	is_preview_owned: bool,
	is_loadout_exact: bool
) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.27
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel(Color(0.051, 0.059, 0.082, 0.90), Color("#232C3D"), 2, 1, 4, 8))
	body.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	# Header + Owned/All Filter Toggle
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var hl := Label.new()
	hl.text = "SKINS E CAMUFLAGENS"
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.add_theme_font_size_override("font_size", 12)
	hl.add_theme_color_override("font_color", Color("#F1F5F9"))
	hdr.add_child(hl)

	var only_owned := bool(state.get("skin_owned_only", false))
	var filt_btn := Button.new()
	filt_btn.text = "MINHAS" if only_owned else "TODAS"
	filt_btn.custom_minimum_size = Vector2(74, 24)
	filt_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(
		filt_btn,
		Color("#FF6A00") if only_owned else Color("#121722"),
		Color("#FFB36B") if only_owned else Color("#2A3447"),
		Color("#0B0E14") if only_owned else Color("#CBD5E1"),
		Color.TRANSPARENT, 2, 6
	)
	filt_btn.pressed.connect(func():
		AudioSynth.play_ui_tab()
		callbacks["on_filter"].call({"skin_owned_only": not only_owned, "_skin_scroll": 0})
	)
	hdr.add_child(filt_btn)

	# Search Row (zero emoji, vector search icon)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 4)
	vb.add_child(srow)

	var sbox := PanelContainer.new()
	sbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sbox.add_theme_stylebox_override("panel", _panel(Color("#090C12"), Color("#242E42"), 1, 1, 3, 2))
	srow.add_child(sbox)

	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 4)
	sbox.add_child(shb)
	shb.add_child(_icon("search", Color("#94A3B8"), Color("#FF6A00"), Vector2(14, 14)))

	var s_in := LineEdit.new()
	s_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_in.custom_minimum_size = Vector2(0, 26)
	s_in.placeholder_text = "Buscar skin ou poder..."
	s_in.text = str(state.get("search", ""))
	s_in.add_theme_font_size_override("font_size", 11)
	s_in.add_theme_stylebox_override("normal", _btn(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2))
	s_in.add_theme_stylebox_override("focus", _btn(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2))
	s_in.text_submitted.connect(func(t: String): callbacks["on_filter"].call({"search": t, "_skin_scroll": 0}))
	shb.add_child(s_in)

	var clr_b := Button.new()
	clr_b.text = "X"
	clr_b.custom_minimum_size = Vector2(28, 28)
	clr_b.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(clr_b, Color("#1A202E"), Color("#334155"), Color("#CBD5E1"), Color("#7F1D1D"), 2, 4)
	clr_b.pressed.connect(func(): callbacks["on_filter"].call({"search": "", "_skin_scroll": 0}))
	srow.add_child(clr_b)

	# Scrollable Skin List (Unlocked + Locked, all clickable for instant 3D preview!)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var vsb := scroll.get_v_scroll_bar()
	if vsb != null:
		vsb.value_changed.connect(func(v: float): state["_skin_scroll"] = int(v))

	var slist := VBoxContainer.new()
	slist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slist.add_theme_constant_override("separation", 5)
	scroll.add_child(slist)

	var w_fam := str(w_cfg.get("skin_family", ""))
	var q_str := str(state.get("search", "")).strip_edges().to_lower()
	var skin_ids: Array = GameData.WEAPON_SKINS.keys()
	skin_ids.sort_custom(func(a, b):
		var sa := str(a)
		var sb := str(b)
		if sa == eq_sid_for_sel and sb != eq_sid_for_sel:
			return true
		if sb == eq_sid_for_sel and sa != eq_sid_for_sel:
			return false
		if sa == "standard":
			return true
		if sb == "standard":
			return false
		var oa := _is_skin_owned(sa)
		var ob := _is_skin_owned(sb)
		if oa != ob:
			return oa
		var fa := (w_fam != "" and str(GameData.WEAPON_SKINS[sa].get("family", "")) == w_fam)
		var fb := (w_fam != "" and str(GameData.WEAPON_SKINS[sb].get("family", "")) == w_fam)
		if fa != fb:
			return fa
		return int(RARITY_ORDER.get(str(GameData.WEAPON_SKINS[sa]["rarity"]), 0)) > int(RARITY_ORDER.get(str(GameData.WEAPON_SKINS[sb]["rarity"]), 0))
	)

	var shown_count := 0
	var pv_skin_idx := -1
	for sid_raw in skin_ids:
		var sid := str(sid_raw)
		var owned := _is_skin_owned(sid)
		if only_owned and not owned:
			continue
		var sk := GameData.get_skin_bonuses(sid)
		if q_str != "":
			var hay := "%s %s %s %s" % [str(sk["name"]), str(sk.get("power_name", "")), str(sk["rarity"]), GameData.get_skin_bonus_badges(sid)]
			if not (q_str in hay.to_lower()):
				continue

		var is_eq := (sid == eq_sid_for_sel)
		var is_pv := (sid == preview_sid)
		if is_pv:
			pv_skin_idx = shown_count
		shown_count += 1
		var rcol: Color = Color("#64748B") if sid == "standard" else Color(GameData.RARITY_COLORS.get(str(sk["rarity"]), Color("#94A3B8")))
		var copies := _count_skin_copies(inv_items, sid)
		var has_custom_glb := (w_fam != "" and str(sk.get("family", "")) == w_fam)

		var scard := PanelContainer.new()
		scard.custom_minimum_size = Vector2(0, 52)
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sbg := Color("#162338") if is_pv else (Color("#0E1D15") if is_eq else (Color("#0F141F") if owned else Color("#0A0D13")))
		var sbd := Color("#38BDF8") if is_pv else (Color("#22C55E") if is_eq else (rcol.lerp(Color("#1E293B"), 0.35) if owned else Color("#1D2330")))
		scard.add_theme_stylebox_override("panel", _panel(sbg, sbd, 1, 4, 3, 4))
		slist.add_child(scard)

		var sbtn := Button.new()
		sbtn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sbtn.custom_minimum_size = Vector2(0, 44)
		_apply_btn_states(sbtn, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color.WHITE, Color(1, 1, 1, 0.06), 2, 2)
		sbtn.pressed.connect(func():
			AudioSynth.play_ui_tab()
			callbacks["on_preview_skin"].call(sid)
		)
		scard.add_child(sbtn)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation", 7)
		sbtn.add_child(row)

		var th_p := PanelContainer.new()
		th_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th_p.custom_minimum_size = Vector2(72, 40)
		th_p.add_theme_stylebox_override("panel", _panel(Color("#131B29"), rcol.lerp(Color("#334155"), 0.55), 1, 1, 2, 2))
		row.add_child(th_p)

		var str_tr := TextureRect.new()
		str_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		str_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		str_tr.modulate = Color.WHITE if owned else Color(0.75, 0.78, 0.85, 0.78)
		str_tr.texture = CrateStoreUI.get_weapon_icon(sel_wid)
		th_p.add_child(str_tr)
		Preview3DService.bind_weapon_3d(str_tr, sel_wid, sid)

		var info := VBoxContainer.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		var sname_row := HBoxContainer.new()
		sname_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sname_row.add_theme_constant_override("separation", 4)
		info.add_child(sname_row)

		var sn := Label.new()
		sn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sn.text = "Padrão" if sid == "standard" else str(sk["name"])
		sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sn.clip_text = true
		sn.add_theme_font_size_override("font_size", 11)
		sn.add_theme_color_override("font_color", Color("#F8FAFC") if owned else Color("#94A3B8"))
		sname_row.add_child(sn)

		if copies > 1:
			var cp_l := Label.new()
			cp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cp_l.text = "x%d" % copies
			cp_l.add_theme_font_size_override("font_size", 10)
			cp_l.add_theme_color_override("font_color", Color("#FACC15"))
			sname_row.add_child(cp_l)

		var sub_l := Label.new()
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glb_txt := " • MODELO 3D" if has_custom_glb else ""
		sub_l.text = "%s%s • %s" % [str(sk["rarity"]), glb_txt, GameData.get_skin_bonus_badges(sid).split(" • ")[0]]
		sub_l.clip_text = true
		sub_l.add_theme_font_size_override("font_size", 9)
		sub_l.add_theme_color_override("font_color", rcol if owned else Color("#64748B"))
		info.add_child(sub_l)

		# Right Status Pill (EQUIPADA | PRÉVIA) + persistent lock glyph for unowned skins
		if not owned:
			var lk_ic := _icon("lock", Color("#64748B"), Color("#94A3B8"), Vector2(14, 14))
			lk_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(lk_ic)
		if is_eq:
			var b_eq := PanelContainer.new()
			b_eq.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_eq.add_theme_stylebox_override("panel", _panel(Color("#14532D"), Color("#22C55E"), 1, 1, 2, 3))
			row.add_child(b_eq)
			var bl := Label.new()
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bl.text = "EQUIPADA"
			bl.add_theme_font_size_override("font_size", 8)
			bl.add_theme_color_override("font_color", Color("#4ADE80"))
			b_eq.add_child(bl)
		elif is_pv:
			var b_pv := PanelContainer.new()
			b_pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_pv.add_theme_stylebox_override("panel", _panel(Color("#0C4A6E"), Color("#38BDF8"), 1, 1, 2, 3))
			row.add_child(b_pv)
			var bpl := Label.new()
			bpl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bpl.text = "PRÉVIA"
			bpl.add_theme_font_size_override("font_size", 8)
			bpl.add_theme_color_override("font_color", Color("#7DD3FC"))
			b_pv.add_child(bpl)

	if shown_count == 0:
		var emp := Label.new()
		emp.text = "Nenhuma skin encontrada para este filtro."
		emp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD
		emp.add_theme_font_size_override("font_size", 11)
		emp.add_theme_color_override("font_color", Color("#64748B"))
		slist.add_child(emp)

	if pv_skin_idx == 0:
		state["_skin_scroll"] = 0
	elif pv_skin_idx >= 5 and int(state.get("_skin_scroll", 0)) == 0:
		state["_skin_scroll"] = maxi(0, (pv_skin_idx - 2) * 56)
	_restore_scroll(scroll, int(state.get("_skin_scroll", 0)))

	# ==================== SECONDARY ACTIONS: GLOBAL EQUIP, MARKET P2P SELL, TRADE-UP ====================
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 5)
	vb.add_child(util_row)

	var best_item := _find_best_serialized(inv_items, sel_wid, preview_sid)
	var can_sell := (preview_sid != "standard" and not best_item.is_empty())
	var sell_btn := Button.new()
	sell_btn.text = "VENDER P2P"
	sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_btn.custom_minimum_size = Vector2(0, 28)
	sell_btn.disabled = not can_sell
	sell_btn.tooltip_text = "Anunciar esta skin no Mercado P2P" if can_sell else "Selecione uma skin desbloqueada para vender"
	sell_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(sell_btn, Color("#172030") if can_sell else Color("#0F131C"), Color("#38BDF8") if can_sell else Color("#222938"), Color("#BAE6FD") if can_sell else Color("#475569"), Color.TRANSPARENT, 2, 4)
	sell_btn.pressed.connect(func():
		if can_sell:
			callbacks["on_sell_market"].call(str(best_item["uid"]))
	)
	util_row.add_child(sell_btn)

	var can_global := (is_preview_owned and preview_sid != "standard")
	var glob_btn := Button.new()
	glob_btn.text = "TODAS ARMAS"
	glob_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glob_btn.custom_minimum_size = Vector2(0, 28)
	glob_btn.disabled = not can_global
	glob_btn.tooltip_text = "Aplicar esta skin em todas as 19 armas" if can_global else "Selecione uma skin desbloqueada"
	glob_btn.add_theme_font_size_override("font_size", 10)
	_apply_btn_states(glob_btn, Color("#172030") if can_global else Color("#0F131C"), Color("#A855F7") if can_global else Color("#222938"), Color("#E9D5FF") if can_global else Color("#475569"), Color.TRANSPARENT, 2, 4)
	glob_btn.pressed.connect(func():
		if can_global:
			callbacks["on_equip_global"].call(preview_sid)
	)
	util_row.add_child(glob_btn)

	var tu_prev: Dictionary = GameData.get_trade_up_preview()
	var can_tu := bool(tu_prev.get("ok", false))
	var confirm_tu := bool(state.get("confirm_trade_up", false)) and can_tu
	var tu_btn := Button.new()
	tu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tu_btn.custom_minimum_size = Vector2(0, 28)
	tu_btn.add_theme_font_size_override("font_size", 10)
	if confirm_tu:
		tu_btn.text = "CONFIRMAR 3→1"
		_apply_btn_states(tu_btn, Color("#EA580C"), Color("#FDBA74"), Color("#FFF7ED"), Color.TRANSPARENT, 2, 4)
		tu_btn.pressed.connect(func(): callbacks["on_trade_up"].call())
	else:
		tu_btn.text = ("TROCA 3→1" if can_tu else "TROCA (3x)")
		tu_btn.disabled = not can_tu
		tu_btn.tooltip_text = ("Fundir 3x %s -> 1x %s" % [str(tu_prev.get("source_rarity", "")), str(tu_prev.get("target_rarity", ""))]) if can_tu else str(tu_prev.get("error", ""))
		_apply_btn_states(tu_btn, Color("#2E1D0E") if can_tu else Color("#0F131C"), Color("#F59E0B") if can_tu else Color("#222938"), Color("#FDE68A") if can_tu else Color("#475569"), Color.TRANSPARENT, 2, 4)
		tu_btn.pressed.connect(func(): callbacks["on_filter"].call({"confirm_trade_up": true}))
	util_row.add_child(tu_btn)

	# ==================== BOTTOM PRIMARY CTA ([E] EQUIPAR / EQUIPADO / BLOQUEADA) ====================
	var cta := Button.new()
	cta.custom_minimum_size = Vector2(0, 44)
	cta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cta.add_theme_font_size_override("font_size", 13)
	if not is_preview_owned:
		cta.text = "BLOQUEADA — OBTER NA LOJA DE CAIXAS"
		_apply_btn_states(cta, Color("#261914"), Color("#F59E0B"), Color("#FCD34D"), Color("#3B2418"), 3, 10)
		cta.pressed.connect(func():
			AudioSynth.play_ui_tab()
			if callbacks.has("on_open_shop"):
				callbacks["on_open_shop"].call(preview_sid)
		)
	elif is_loadout_exact:
		cta.text = "EQUIPADO NO LOADOUT"
		cta.disabled = true
		_apply_btn_states(cta, Color("#0E2918"), Color("#22C55E"), Color("#4ADE80"), Color("#0E2918"), 3, 10)
	else:
		var eq_label := "[E] EQUIPAR SKIN" if (sel_wid == eq_wid) else "[E] EQUIPAR ARMA & SKIN"
		cta.text = eq_label
		_apply_btn_states(cta, Color("#FF6A00"), Color("#FFB36B"), Color("#0B0E14"), Color("#FF8533"), 3, 10)
		cta.pressed.connect(func(): callbacks["on_equip_current"].call())
	vb.add_child(cta)
