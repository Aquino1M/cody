extends RefCounted
class_name ProgressionUI

# AAA Call of Duty: Black Ops Progression Hub:
# 3 Clean Tactical Sub-Tabs:
#   1. PASSE DE BATALHA (Interactive 3D Stage + 10-Tier Horizontal Track + Claim All)
#   2. MISSÕES & DESAFIOS (7 Daily Stars + Unified Hourly/Daily/Weekly/Monthly Tabs)
#   3. RECOMPENSAS DIÁRIAS (D1-D7 Login Calendar w/ 3D Magma Showcase + Playtime Track)

const GunsmithStageScript := preload("res://scripts/ui/gunsmith_stage_3d.gd")
const TacticalIconScript := preload("res://scripts/ui/tactical_icon.gd")

const COL_BG := Color("#0B0E14")
const COL_PANEL := Color("#12161F")
const COL_CARD := Color("#161B26")
const COL_CARD_DIM := Color("#0F131B")
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.08)
const COL_BORDER_HI := Color(1.0, 1.0, 1.0, 0.18)
const COL_ACCENT := Color("#FF6A00")
const COL_GOLD := Color("#F59E0B")
const COL_GOLD_HI := Color("#FBBF24")
const COL_SUCCESS := Color("#16A34A")
const COL_SUCCESS_HI := Color("#4ADE80")
const COL_TEXT := Color("#F4F6F9")
const COL_MUTED := Color("#94A3B8")
const COL_DIM := Color("#64748B")

static func _panel(bg: Color, bd: Color = COL_BORDER, bw_top: int = 1, bw_left: int = 1, bw_bottom: int = 1, corner: int = 3, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(1)
	sb.border_width_top = bw_top
	sb.border_width_left = bw_left
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(corner)
	sb.set_content_margin_all(pad)
	return sb

static func _btn_style(bg: Color, bd: Color, corner: int = 3, pad_h: int = 12, pad_v: int = 6, bw_bottom: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(1)
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(corner)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func _style_btn(btn: Button, bg: Color, bd: Color, txt: Color, hover_bg: Color = Color.TRANSPARENT, pad_h: int = 12, pad_v: int = 6, bw_bottom: int = 1) -> void:
	var hbg := hover_bg if hover_bg != Color.TRANSPARENT else bg.lightened(0.14)
	btn.add_theme_stylebox_override("normal", _btn_style(bg, bd, 3, pad_h, pad_v, bw_bottom))
	btn.add_theme_stylebox_override("hover", _btn_style(hbg, bd.lightened(0.18), 3, pad_h, pad_v, bw_bottom))
	btn.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.10), bd, 3, pad_h, pad_v, bw_bottom))
	btn.add_theme_stylebox_override("focus", _btn_style(bg, COL_ACCENT, 3, pad_h, pad_v, bw_bottom))
	btn.add_theme_stylebox_override("disabled", _btn_style(Color(bg.r, bg.g, bg.b, 0.55), Color(bd.r, bd.g, bd.b, 0.40), 3, pad_h, pad_v, bw_bottom))
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_color_override("font_disabled_color", Color(txt.r, txt.g, txt.b, 0.55))

static func _bar_styles(bg_col: Color, fill_col: Color, corner: int = 2) -> Array[StyleBoxFlat]:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = Color(1.0, 1.0, 1.0, 0.08)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(corner)
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill_col
	fl.set_corner_radius_all(corner)
	return [bg, fl]

static func _icon(kind: String, col: Color, acc: Color, sz: Vector2 = Vector2(16, 16), stroke: float = 1.8) -> Control:
	var ic := TacticalIconScript.new()
	ic.setup(kind, col, acc, sz, stroke)
	return ic

static func _format_season_compact(total_sec: int) -> String:
	var s := maxi(0, total_sec)
	var d := s / 86400
	var h := (s % 86400) / 3600
	var m := (s % 3600) / 60
	return "%02dD %02dH %02dM" % [d, h, m]

static func _default_selected_tier(p: Dictionary) -> int:
	var claimable := ProgressionService.get_claimable_bp_tiers()
	if not claimable.is_empty():
		return claimable[0]
	var lvl := ProgressionService.get_bp_level()
	return clampi(lvl if lvl > 0 else 3, 1, ProgressionService.BATTLE_PASS_TIERS.size())

static func build_view(root: VBoxContainer, state: Dictionary, callbacks: Dictionary) -> Dictionary:
	# Preserve interactive 3D stage across rebuilds to prevent GPU flicker/leaks
	var cached_stage: Control = state.get("_bp_stage", null)
	if is_instance_valid(cached_stage) and cached_stage.get_parent() != null:
		cached_stage.get_parent().remove_child(cached_stage)
	for c in root.get_children():
		c.queue_free()

	var p := ProgressionService.ensure_initialized()
	var active_tab := str(state.get("tab", "pass"))
	if active_tab != "pass" and active_tab != "missions" and active_tab != "daily":
		active_tab = "pass"
	state["tab"] = active_tab

	var period := str(state.get("period", "hourly"))
	var badges := ProgressionService.get_tab_badge_counts()
	var live_refs: Dictionary = {"tab": active_tab, "period": period}

	root.add_theme_constant_override("separation", 10)

	# ==================== UNIFIED TOP HEADER ====================
	var hdr_panel := PanelContainer.new()
	hdr_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 1, 1, 2, 3, 8))
	root.add_child(hdr_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	hdr_panel.add_child(top)

	# Left: Season Brand Strip
	var brand_hb := HBoxContainer.new()
	brand_hb.add_theme_constant_override("separation", 8)
	top.add_child(brand_hb)

	var accent_bar := ColorRect.new()
	accent_bar.color = COL_ACCENT
	accent_bar.custom_minimum_size = Vector2(4, 28)
	brand_hb.add_child(accent_bar)

	var title_vb := VBoxContainer.new()
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 0)
	brand_hb.add_child(title_vb)

	var season_lbl := Label.new()
	season_lbl.text = "TEMPORADA 1 // FÚRIA ZUMBI"
	season_lbl.add_theme_font_size_override("font_size", 15)
	season_lbl.add_theme_color_override("font_color", COL_TEXT)
	title_vb.add_child(season_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "CENTRAL DE PROGRESSÃO E RECOMPENSAS"
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	title_vb.add_child(sub_lbl)

	# 3 Clean Tactical Sub-Tabs
	var tabs_hb := HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 6)
	top.add_child(tabs_hb)

	var tab_defs := [
		["pass", "PASSE DE BATALHA", int(badges.get("pass", 0))],
		["missions", "MISSÕES & DESAFIOS", int(badges.get("missions", 0))],
		["daily", "RECOMPENSAS DIÁRIAS", int(badges.get("daily", 0))],
	]
	for td in tab_defs:
		var tid := str(td[0])
		var tlabel := str(td[1])
		var tcount := int(td[2])
		var is_act := (tid == active_tab)

		var tab_wrap := PanelContainer.new()
		tab_wrap.add_theme_stylebox_override("panel", _panel(
			Color("#1B2230") if is_act else Color("#0F131B"),
			COL_ACCENT if is_act else COL_BORDER,
			1, 1, 3 if is_act else 1, 2, 0
		))
		tabs_hb.add_child(tab_wrap)

		var tb := Button.new()
		tb.flat = true
		tb.custom_minimum_size = Vector2(182 if tid == "daily" else 164, 34)
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tab_id_ref := tid
		tb.pressed.connect(func(): callbacks["on_tab"].call(tab_id_ref))
		tab_wrap.add_child(tb)

		var inner := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 6)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tb.add_child(inner)

		var tl := Label.new()
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.text = tlabel
		tl.add_theme_font_size_override("font_size", 12)
		tl.add_theme_color_override("font_color", COL_TEXT if is_act else COL_MUTED)
		inner.add_child(tl)

		if tcount > 0:
			var bdg := PanelContainer.new()
			bdg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bdg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = COL_ACCENT if is_act else COL_GOLD
			bsb.set_corner_radius_all(8)
			bsb.content_margin_left = 5.0
			bsb.content_margin_right = 5.0
			bsb.content_margin_top = 1.0
			bsb.content_margin_bottom = 1.0
			bdg.add_theme_stylebox_override("panel", bsb)
			var bl := Label.new()
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bl.text = str(tcount)
			bl.add_theme_font_size_override("font_size", 10)
			bl.add_theme_color_override("font_color", Color("#0B0E14"))
			bdg.add_child(bl)
			inner.add_child(bdg)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	# Metallic Gold Coin Badge with Smooth Count-Up Tween
	var wallet_pill := PanelContainer.new()
	wallet_pill.add_theme_stylebox_override("panel", _panel(Color("#1A1710"), Color(0.96, 0.62, 0.04, 0.55), 1, 1, 2, 3, 6))
	top.add_child(wallet_pill)

	var whb := HBoxContainer.new()
	whb.add_theme_constant_override("separation", 6)
	wallet_pill.add_child(whb)
	whb.add_child(_icon("coin", COL_GOLD_HI, COL_GOLD, Vector2(18, 18), 1.9))

	var cur_coins := int(GameData.save_data.get("coins", 0))
	var prev_coins := int(state.get("prev_coins", cur_coins))
	var wallet_lbl := Label.new()
	wallet_lbl.text = "%d MOEDAS" % prev_coins
	wallet_lbl.add_theme_font_size_override("font_size", 14)
	wallet_lbl.add_theme_color_override("font_color", COL_GOLD_HI)
	whb.add_child(wallet_lbl)
	state["prev_coins"] = cur_coins
	if prev_coins != cur_coins and DisplayServer.get_name() != "headless":
		var tw := wallet_lbl.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float):
			if is_instance_valid(wallet_lbl):
				wallet_lbl.text = "%d MOEDAS" % int(round(v))
		, float(prev_coins), float(cur_coins), 0.45)
	else:
		wallet_lbl.text = "%d MOEDAS" % cur_coins

	# Clean Tactical Back Button (No loud red button)
	var close_btn := Button.new()
	close_btn.text = "VOLTAR [ESC]"
	close_btn.custom_minimum_size = Vector2(116, 34)
	close_btn.add_theme_font_size_override("font_size", 12)
	_style_btn(close_btn, Color("#181E29"), COL_BORDER_HI, COL_TEXT, Color("#242C3D"), 12, 6, 2)
	close_btn.pressed.connect(callbacks["on_close"])
	top.add_child(close_btn)

	# Non-blocking Toast Banner (if notice present)
	var notice := str(state.get("notice", ""))
	if notice != "":
		var is_err := bool(state.get("notice_err", false))
		var toast := PanelContainer.new()
		toast.add_theme_stylebox_override("panel", _panel(
			Color("#221216") if is_err else Color("#102019"),
			Color("#EF4444") if is_err else COL_SUCCESS,
			1, 3, 1, 3, 6
		))
		root.add_child(toast)
		var thb := HBoxContainer.new()
		thb.add_theme_constant_override("separation", 8)
		toast.add_child(thb)
		thb.add_child(_icon("close" if is_err else "check", COL_TEXT, Color("#F87171") if is_err else COL_SUCCESS_HI, Vector2(14, 14)))
		var tl_n := Label.new()
		tl_n.text = notice
		tl_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl_n.add_theme_font_size_override("font_size", 12)
		tl_n.add_theme_color_override("font_color", Color("#FCA5A5") if is_err else Color("#86EFAC"))
		thb.add_child(tl_n)

	# ==================== MAIN CONTENT LAYER (TAB BODY + OPTIONAL SKIN REVEAL OVERLAY) ====================
	var body_stack := Control.new()
	body_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body_stack)

	var content_vb := VBoxContainer.new()
	content_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_vb.add_theme_constant_override("separation", 10)
	body_stack.add_child(content_vb)

	if active_tab == "pass":
		_build_battle_pass_tab(content_vb, p, state, callbacks, live_refs, cached_stage)
	elif active_tab == "missions":
		if is_instance_valid(cached_stage):
			cached_stage.set_active(false)
		_build_missions_tab(content_vb, p, state, callbacks, live_refs)
	else:
		if is_instance_valid(cached_stage):
			cached_stage.set_active(false)
		_build_daily_tab(content_vb, p, state, callbacks, live_refs)

	# Optional Skin Unlock Reveal Mini-Overlay
	var reveal: Dictionary = state.get("reveal_skin", {})
	if not reveal.is_empty():
		_build_skin_reveal_overlay(body_stack, reveal, callbacks)

	return live_refs

# ==============================================================================
# TAB 1: PASSE DE BATALHA AAA (3D STAGE ~55% + HORIZONTAL TRACK ~45%)
# ==============================================================================
static func _build_battle_pass_tab(parent: VBoxContainer, p: Dictionary, state: Dictionary, callbacks: Dictionary, live_refs: Dictionary, cached_stage: Control) -> void:
	var bp_lvl := ProgressionService.get_bp_level()
	var bp_sub_xp := ProgressionService.get_bp_tier_progress()
	var bp_claimed: Array = p.get("bp_claimed", [])
	var max_tiers := ProgressionService.BATTLE_PASS_TIERS.size()
	var claimable_tiers := ProgressionService.get_claimable_bp_tiers()

	var sel_tier := int(state.get("selected_tier", 0))
	if sel_tier < 1 or sel_tier > max_tiers:
		sel_tier = _default_selected_tier(p)
		state["selected_tier"] = sel_tier
	var tcfg: Dictionary = ProgressionService.BATTLE_PASS_TIERS[sel_tier - 1]
	var is_skin := str(tcfg.get("type", "coins")) == "skin"
	var is_unlocked := bp_lvl >= sel_tier
	var is_claimed := bp_claimed.has(sel_tier)

	var rarity_name := "MOEDAS"
	var rarity_col := COL_GOLD
	var title_txt := "PACOTE DE MOEDAS // +%d" % int(tcfg.get("coins", 0))
	var desc_txt := "Créditos táticos creditados imediatamente no seu saldo para uso na Loja de Caixas e Mercado P2P."
	var sid := str(tcfg.get("skin_id", ""))
	var wid := str(tcfg.get("weapon_id", "ak47"))
	if is_skin and GameData.WEAPON_SKINS.has(sid):
		var sk: Dictionary = GameData.WEAPON_SKINS[sid]
		var wname := str(GameData.WEAPONS.get(wid, {}).get("name", wid.to_upper()))
		rarity_name = str(sk.get("rarity", "RARA"))
		rarity_col = Color(GameData.RARITY_COLORS.get(rarity_name, COL_GOLD))
		title_txt = "%s // %s" % [wname, str(sk.get("name", sid.to_upper()))]
		desc_txt = str(sk.get("power_desc", "Acabamento tático exclusivo do Passe de Batalha."))
		if int(tcfg.get("coins", 0)) > 0:
			desc_txt += " Inclui bônus de +%d MOEDAS." % int(tcfg["coins"])

	# ---- UPPER 55%: INTERACTIVE 3D SHOWCASE STAGE ----
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_stretch_ratio = 1.28
	stage_panel.add_theme_stylebox_override("panel", _panel(Color("#090C12"), COL_BORDER, 2, 1, 1, 4, 0))
	parent.add_child(stage_panel)

	var stage_hb := HBoxContainer.new()
	stage_hb.add_theme_constant_override("separation", 0)
	stage_panel.add_child(stage_hb)

	# Left Details Column
	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(365, 0)
	info_panel.add_theme_stylebox_override("panel", _panel(Color("#0E121B"), rarity_col, 1, 3, 1, 2, 16))
	stage_hb.add_child(info_panel)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 10)
	info_panel.add_child(ivb)

	var sector_hb := HBoxContainer.new()
	sector_hb.add_theme_constant_override("separation", 8)
	ivb.add_child(sector_hb)

	var sec_lbl := Label.new()
	sec_lbl.text = "SETOR %02d  •  NÍVEL %d" % [sel_tier, sel_tier]
	sec_lbl.add_theme_font_size_override("font_size", 11)
	sec_lbl.add_theme_color_override("font_color", COL_MUTED)
	sector_hb.add_child(sec_lbl)

	var rar_pill := PanelContainer.new()
	var rpsb := StyleBoxFlat.new()
	rpsb.bg_color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.18)
	rpsb.border_color = rarity_col
	rpsb.set_border_width_all(1)
	rpsb.set_corner_radius_all(2)
	rpsb.content_margin_left = 7.0
	rpsb.content_margin_right = 7.0
	rpsb.content_margin_top = 2.0
	rpsb.content_margin_bottom = 2.0
	rar_pill.add_theme_stylebox_override("panel", rpsb)
	var rpl := Label.new()
	rpl.text = rarity_name
	rpl.add_theme_font_size_override("font_size", 10)
	rpl.add_theme_color_override("font_color", rarity_col.lightened(0.18))
	rar_pill.add_child(rpl)
	sector_hb.add_child(rar_pill)

	if sel_tier == max_tiers:
		var fin_pill := PanelContainer.new()
		var fpsb := StyleBoxFlat.new()
		fpsb.bg_color = Color(0.96, 0.62, 0.04, 0.22)
		fpsb.border_color = COL_GOLD
		fpsb.set_border_width_all(1)
		fpsb.set_corner_radius_all(2)
		fpsb.content_margin_left = 6.0
		fpsb.content_margin_right = 6.0
		fpsb.content_margin_top = 2.0
		fpsb.content_margin_bottom = 2.0
		fin_pill.add_theme_stylebox_override("panel", fpsb)
		var fpl := Label.new()
		fpl.text = "RECOMPENSA FINAL"
		fpl.add_theme_font_size_override("font_size", 9)
		fpl.add_theme_color_override("font_color", COL_GOLD_HI)
		fin_pill.add_child(fpl)
		sector_hb.add_child(fin_pill)

	var name_lbl := Label.new()
	name_lbl.text = title_txt.to_upper()
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.add_theme_color_override("font_color", COL_TEXT)
	ivb.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc_txt
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", COL_MUTED)
	ivb.add_child(desc_lbl)

	# Action Area
	var act_vb := VBoxContainer.new()
	act_vb.add_theme_constant_override("separation", 6)
	ivb.add_child(act_vb)

	if is_claimed:
		var st_box := PanelContainer.new()
		st_box.add_theme_stylebox_override("panel", _panel(Color("#0E2219"), COL_SUCCESS, 1, 2, 1, 3, 8))
		act_vb.add_child(st_box)
		var st_hb := HBoxContainer.new()
		st_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		st_hb.add_theme_constant_override("separation", 6)
		st_box.add_child(st_hb)
		st_hb.add_child(_icon("check", COL_SUCCESS_HI, COL_SUCCESS_HI, Vector2(15, 15)))
		var st_l := Label.new()
		st_l.text = "RECOMPENSA RESGATADA"
		st_l.add_theme_font_size_override("font_size", 12)
		st_l.add_theme_color_override("font_color", COL_SUCCESS_HI)
		st_hb.add_child(st_l)

		if is_skin and callbacks.has("on_open_inventory"):
			var eq_btn := Button.new()
			eq_btn.text = "EQUIPAR NO INVENTÁRIO"
			eq_btn.custom_minimum_size = Vector2(0, 34)
			eq_btn.add_theme_font_size_override("font_size", 12)
			_style_btn(eq_btn, Color("#181E29"), COL_ACCENT, COL_TEXT, Color("#242D3E"), 12, 6, 2)
			var w_ref := wid
			var s_ref := sid
			eq_btn.pressed.connect(func(): callbacks["on_open_inventory"].call(w_ref, s_ref))
			act_vb.add_child(eq_btn)
	elif is_unlocked:
		var cl_btn := Button.new()
		cl_btn.text = "[E] RESGATAR NÍVEL %d" % sel_tier
		cl_btn.custom_minimum_size = Vector2(0, 40)
		cl_btn.add_theme_font_size_override("font_size", 13)
		_style_btn(cl_btn, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 14, 8, 2)
		var t_ref := sel_tier
		cl_btn.pressed.connect(func(): callbacks["on_claim_bp"].call(t_ref))
		act_vb.add_child(cl_btn)
	else:
		var lk_box := PanelContainer.new()
		lk_box.add_theme_stylebox_override("panel", _panel(Color("#131722"), COL_BORDER_HI, 1, 1, 1, 3, 9))
		act_vb.add_child(lk_box)
		var lk_hb := HBoxContainer.new()
		lk_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		lk_hb.add_theme_constant_override("separation", 6)
		lk_box.add_child(lk_hb)
		lk_hb.add_child(_icon("lock", COL_MUTED, COL_DIM, Vector2(14, 14)))
		var lk_l := Label.new()
		lk_l.text = "DESBLOQUEIA NO NÍVEL %d" % sel_tier
		lk_l.add_theme_font_size_override("font_size", 12)
		lk_l.add_theme_color_override("font_color", COL_MUTED)
		lk_hb.add_child(lk_l)

	# Right 3D Interactive Stage
	var vp_wrap := Control.new()
	vp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_hb.add_child(vp_wrap)

	var stage: Control = cached_stage
	if not is_instance_valid(stage):
		stage = GunsmithStageScript.new()
		state["_bp_stage"] = stage
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp_wrap.add_child(stage)
	stage.set_active(true)
	if is_skin:
		stage.set_weapon_skin(wid, sid, bool(state.get("_bp_flash", false)), false)
	else:
		stage.set_coin_vault(int(tcfg.get("coins", 30)), bool(state.get("_bp_flash", false)))
	state["_bp_flash"] = false

	# Subtle 360° Interaction Hint Pill
	var hint_pill := PanelContainer.new()
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint_pill.offset_left = -210.0
	hint_pill.offset_top = -32.0
	hint_pill.offset_right = -10.0
	hint_pill.offset_bottom = -8.0
	hint_pill.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.07, 0.10, 0.78), COL_BORDER, 1, 1, 1, 2, 4))
	vp_wrap.add_child(hint_pill)
	var hhb := HBoxContainer.new()
	hhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hhb.alignment = BoxContainer.ALIGNMENT_CENTER
	hhb.add_theme_constant_override("separation", 5)
	hint_pill.add_child(hhb)
	hhb.add_child(_icon("orbit", COL_MUTED, COL_ACCENT, Vector2(12, 12)))
	var hl := Label.new()
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.text = "ARRASTE 360°  •  SCROLL ZOOM"
	hl.add_theme_font_size_override("font_size", 10)
	hl.add_theme_color_override("font_color", COL_MUTED)
	hhb.add_child(hl)

	# ---- MIDDLE PROGRESS & CLAIM ALL BAR ----
	var bar_panel := PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 1, 1, 1, 3, 8))
	parent.add_child(bar_panel)

	var b_hb := HBoxContainer.new()
	b_hb.add_theme_constant_override("separation", 12)
	bar_panel.add_child(b_hb)

	var lv_lbl := Label.new()
	lv_lbl.text = "NÍVEL %d / %d" % [bp_lvl, max_tiers]
	lv_lbl.add_theme_font_size_override("font_size", 13)
	lv_lbl.add_theme_color_override("font_color", COL_GOLD_HI)
	b_hb.add_child(lv_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.min_value = 0.0
	xp_bar.max_value = float(ProgressionService.BP_XP_PER_TIER)
	xp_bar.value = float(ProgressionService.BP_XP_PER_TIER) if bp_lvl >= max_tiers else float(bp_sub_xp)
	xp_bar.show_percentage = false
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.custom_minimum_size = Vector2(0, 8)
	var xbst := _bar_styles(Color("#090C12"), COL_ACCENT, 2)
	xp_bar.add_theme_stylebox_override("background", xbst[0])
	xp_bar.add_theme_stylebox_override("fill", xbst[1])
	b_hb.add_child(xp_bar)

	var xp_lbl := Label.new()
	xp_lbl.text = "PASSE COMPLETO" if bp_lvl >= max_tiers else "%d / %d XP" % [bp_sub_xp, ProgressionService.BP_XP_PER_TIER]
	xp_lbl.add_theme_font_size_override("font_size", 11)
	xp_lbl.add_theme_color_override("font_color", COL_SUCCESS_HI if bp_lvl >= max_tiers else COL_MUTED)
	b_hb.add_child(xp_lbl)

	var timer_hb := HBoxContainer.new()
	timer_hb.add_theme_constant_override("separation", 5)
	b_hb.add_child(timer_hb)
	timer_hb.add_child(_icon("clock", COL_MUTED, COL_ACCENT, Vector2(14, 14)))
	var rem_s := maxi(0, int(p.get("bp_season_end", 0)) - int(Time.get_unix_time_from_system()))
	var bp_timer := Label.new()
	bp_timer.text = "TERMINA EM " + _format_season_compact(rem_s)
	bp_timer.add_theme_font_size_override("font_size", 11)
	bp_timer.add_theme_color_override("font_color", COL_MUTED)
	timer_hb.add_child(bp_timer)
	live_refs["season_timer"] = bp_timer

	if claimable_tiers.size() >= 2:
		var all_btn := Button.new()
		all_btn.text = "RESGATAR TUDO (%d)" % claimable_tiers.size()
		all_btn.custom_minimum_size = Vector2(168, 30)
		all_btn.add_theme_font_size_override("font_size", 12)
		_style_btn(all_btn, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 12, 4, 2)
		all_btn.pressed.connect(callbacks["on_claim_all_bp"])
		b_hb.add_child(all_btn)

	# ---- LOWER 45%: HORIZONTAL 10-TIER TRACK (UPDATE_ONCE 3D THUMBNAILS) ----
	var track_scroll := ScrollContainer.new()
	track_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	track_scroll.size_flags_stretch_ratio = 0.92
	track_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	track_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	parent.add_child(track_scroll)

	var track_hb := HBoxContainer.new()
	track_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	track_hb.add_theme_constant_override("separation", 8)
	track_scroll.add_child(track_hb)

	for cfg in ProgressionService.BATTLE_PASS_TIERS:
		var tnum := int(cfg["tier"])
		var unlocked := bp_lvl >= tnum
		var claimed := bp_claimed.has(tnum)
		var skin_t := str(cfg.get("type", "coins")) == "skin"
		var selected := (tnum == sel_tier)
		var is_final := (tnum == max_tiers)

		var rcol := COL_GOLD
		if skin_t:
			var s_id := str(cfg.get("skin_id", ""))
			var r_key := str(GameData.WEAPON_SKINS.get(s_id, {}).get("rarity", "RARA"))
			rcol = Color(GameData.RARITY_COLORS.get(r_key, COL_GOLD))
		if is_final:
			rcol = COL_GOLD

		var card_bg := Color("#1B2130") if selected else (COL_CARD if unlocked else COL_CARD_DIM)
		var card_bd := COL_ACCENT if selected else (COL_GOLD if (unlocked and not claimed) else (COL_BORDER_HI if is_final else COL_BORDER))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(142, 168)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel(card_bg, card_bd, 3 if (selected or is_final) else 2, 1, 2 if selected else 1, 3, 0))
		if claimed and not selected:
			card.modulate = Color(1.0, 1.0, 1.0, 0.74)
		elif not unlocked and not selected:
			card.modulate = Color(0.82, 0.85, 0.90, 0.85)
		track_hb.add_child(card)

		# Make whole card clickable via transparent overlay Button
		var card_btn := Button.new()
		card_btn.flat = true
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var t_click := tnum
		var can_quick_claim := (selected and unlocked and not claimed)
		card_btn.pressed.connect(func():
			if can_quick_claim:
				callbacks["on_claim_bp"].call(t_click)
			else:
				callbacks["on_select_bp_tier"].call(t_click)
		)
		card.add_child(card_btn)

		var cvb := VBoxContainer.new()
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.add_theme_constant_override("separation", 4)
		card_btn.add_child(cvb)

		# Top 3px Rarity Accent Bar
		var top_stripe := ColorRect.new()
		top_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_stripe.color = rcol
		top_stripe.custom_minimum_size = Vector2(0, 3)
		cvb.add_child(top_stripe)

		# Tier Number Row
		var top_m := MarginContainer.new()
		top_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_m.add_theme_constant_override("margin_left", 8)
		top_m.add_theme_constant_override("margin_right", 8)
		top_m.add_theme_constant_override("margin_top", 2)
		cvb.add_child(top_m)

		var num_hb := HBoxContainer.new()
		num_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_m.add_child(num_hb)

		var num_l := Label.new()
		num_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_l.text = "%02d" % tnum
		num_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num_l.add_theme_font_size_override("font_size", 13)
		num_l.add_theme_color_override("font_color", COL_GOLD_HI if is_final else (COL_TEXT if unlocked else COL_DIM))
		num_hb.add_child(num_l)

		if is_final:
			num_hb.add_child(_icon("crown", COL_GOLD_HI, COL_GOLD, Vector2(14, 14)))
		elif unlocked and not claimed:
			var dot := ColorRect.new()
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.color = COL_ACCENT
			dot.custom_minimum_size = Vector2(7, 7)
			num_hb.add_child(dot)

		# Center Visual: Real 3D Weapon Thumbnail (UPDATE_ONCE cached) OR Gold Vector Emblem
		var thumb_box := CenterContainer.new()
		thumb_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cvb.add_child(thumb_box)

		if skin_t:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.custom_minimum_size = Vector2(124, 72)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			Preview3DService.bind_weapon_3d(tr, str(cfg["weapon_id"]), str(cfg["skin_id"]))
			thumb_box.add_child(tr)
		else:
			var coin_vb := VBoxContainer.new()
			coin_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			coin_vb.alignment = BoxContainer.ALIGNMENT_CENTER
			coin_vb.add_theme_constant_override("separation", 4)
			thumb_box.add_child(coin_vb)
			var c_center := CenterContainer.new()
			c_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c_center.add_child(_icon("coin", COL_GOLD_HI, COL_GOLD, Vector2(36, 36), 2.1))
			coin_vb.add_child(c_center)
			var c_amt := Label.new()
			c_amt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c_amt.text = "+%d" % int(cfg.get("coins", 0))
			c_amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c_amt.add_theme_font_size_override("font_size", 15)
			c_amt.add_theme_color_override("font_color", COL_GOLD_HI)
			coin_vb.add_child(c_amt)

		# Item Name
		var nm_m := MarginContainer.new()
		nm_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm_m.add_theme_constant_override("margin_left", 6)
		nm_m.add_theme_constant_override("margin_right", 6)
		cvb.add_child(nm_m)

		var nm_l := Label.new()
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm_l.text = str(cfg["label"]).to_upper()
		nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_l.clip_text = true
		nm_l.add_theme_font_size_override("font_size", 11)
		nm_l.add_theme_color_override("font_color", COL_TEXT if unlocked else COL_MUTED)
		nm_m.add_child(nm_l)

		# Bottom Status Footer (No neon green buttons!)
		var foot := PanelContainer.new()
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f_bg := Color("#102218") if claimed else (Color("#2A1809") if unlocked else Color("#0C0F16"))
		var f_bd := Color(0.09, 0.64, 0.29, 0.35) if claimed else (COL_ACCENT if unlocked else Color.TRANSPARENT)
		foot.add_theme_stylebox_override("panel", _panel(f_bg, f_bd, 1, 0, 0, 0, 4))
		cvb.add_child(foot)

		var fhb := HBoxContainer.new()
		fhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fhb.alignment = BoxContainer.ALIGNMENT_CENTER
		fhb.add_theme_constant_override("separation", 4)
		foot.add_child(fhb)

		if claimed:
			fhb.add_child(_icon("check", COL_SUCCESS_HI, COL_SUCCESS_HI, Vector2(12, 12)))
			var fl := Label.new()
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fl.text = "RESGATADO"
			fl.add_theme_font_size_override("font_size", 10)
			fl.add_theme_color_override("font_color", COL_SUCCESS_HI)
			fhb.add_child(fl)
		elif unlocked:
			var fl := Label.new()
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fl.text = "RESGATAR"
			fl.add_theme_font_size_override("font_size", 10)
			fl.add_theme_color_override("font_color", COL_GOLD_HI if not selected else COL_ACCENT)
			fhb.add_child(fl)
		else:
			fhb.add_child(_icon("lock", COL_DIM, COL_DIM, Vector2(11, 11)))
			var fl := Label.new()
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fl.text = "BLOQUEADO"
			fl.add_theme_font_size_override("font_size", 10)
			fl.add_theme_color_override("font_color", COL_DIM)
			fhb.add_child(fl)

# ==============================================================================
# TAB 2: MISSÕES & DESAFIOS (ESTRELAS DIÁRIAS + ABAS UNIFORMES SEM ARCO-ÍRIS)
# ==============================================================================
static func _build_missions_tab(parent: VBoxContainer, p: Dictionary, state: Dictionary, callbacks: Dictionary, live_refs: Dictionary) -> void:
	var period := str(state.get("period", "hourly"))
	var daily_stars := int(p.get("daily_stars", 0))
	var star_claimed: Array = p.get("star_claimed", [])

	# ---- TOP STRIP: ESTRELAS DIÁRIAS (0 / 7) ----
	var stars_panel := PanelContainer.new()
	stars_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 2, 1, 1, 3, 12))
	parent.add_child(stars_panel)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 10)
	stars_panel.add_child(svb)

	var shdr := HBoxContainer.new()
	shdr.add_theme_constant_override("separation", 10)
	svb.add_child(shdr)

	shdr.add_child(_icon("star", COL_GOLD_HI, COL_GOLD, Vector2(18, 18)))
	var stitle := Label.new()
	stitle.text = "ESTRELAS DIÁRIAS"
	stitle.add_theme_font_size_override("font_size", 14)
	stitle.add_theme_color_override("font_color", COL_TEXT)
	shdr.add_child(stitle)

	var sp_lbl := Label.new()
	sp_lbl.text = "%d / 7 CONCLUÍDAS  (RESGATE MISSÕES PARA GANHAR ESTRELAS)" % daily_stars
	sp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_lbl.add_theme_font_size_override("font_size", 11)
	sp_lbl.add_theme_color_override("font_color", COL_MUTED)
	shdr.add_child(sp_lbl)

	# Clean Streak Badge
	var streak_pill := PanelContainer.new()
	streak_pill.add_theme_stylebox_override("panel", _panel(Color("#1F1610"), Color(1.0, 0.42, 0.0, 0.45), 1, 1, 1, 3, 5))
	shdr.add_child(streak_pill)
	var strk_hb := HBoxContainer.new()
	strk_hb.add_theme_constant_override("separation", 5)
	streak_pill.add_child(strk_hb)
	strk_hb.add_child(_icon("flame", COL_GOLD_HI, COL_ACCENT, Vector2(14, 14)))
	var strk_l := Label.new()
	strk_l.text = "OFENSIVA: %d DIAS" % int(p.get("star_streak", 0))
	strk_l.add_theme_font_size_override("font_size", 11)
	strk_l.add_theme_color_override("font_color", COL_GOLD_HI)
	strk_hb.add_child(strk_l)

	# Horizontal Connecting Progress Bar + 7 Star Nodes
	var sbar := ProgressBar.new()
	sbar.min_value = 0.0
	sbar.max_value = 7.0
	sbar.value = float(daily_stars)
	sbar.show_percentage = false
	sbar.custom_minimum_size = Vector2(0, 5)
	var sbst := _bar_styles(Color("#090C12"), COL_GOLD, 2)
	sbar.add_theme_stylebox_override("background", sbst[0])
	sbar.add_theme_stylebox_override("fill", sbst[1])
	svb.add_child(sbar)

	var star_row := HBoxContainer.new()
	star_row.add_theme_constant_override("separation", 8)
	svb.add_child(star_row)

	for idx in range(1, 8):
		var rw := int(ProgressionService.STAR_REWARDS[idx - 1])
		var unlocked := daily_stars >= idx
		var claimed := star_claimed.has(idx)

		var node_p := PanelContainer.new()
		node_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nbg := Color("#102218") if claimed else (Color("#271A0A") if unlocked else COL_CARD_DIM)
		var nbd := COL_SUCCESS if claimed else (COL_GOLD if unlocked else COL_BORDER)
		node_p.add_theme_stylebox_override("panel", _panel(nbg, nbd, 2 if unlocked else 1, 1, 1, 3, 6))
		star_row.add_child(node_p)

		var nvb := VBoxContainer.new()
		nvb.alignment = BoxContainer.ALIGNMENT_CENTER
		nvb.add_theme_constant_override("separation", 4)
		node_p.add_child(nvb)

		var top_rw := HBoxContainer.new()
		top_rw.alignment = BoxContainer.ALIGNMENT_CENTER
		top_rw.add_theme_constant_override("separation", 4)
		nvb.add_child(top_rw)
		top_rw.add_child(_icon("coin", COL_GOLD_HI if unlocked else COL_DIM, COL_GOLD if unlocked else COL_DIM, Vector2(12, 12)))
		var rwl := Label.new()
		rwl.text = "+%d" % rw
		rwl.add_theme_font_size_override("font_size", 11)
		rwl.add_theme_color_override("font_color", COL_GOLD_HI if unlocked else COL_MUTED)
		top_rw.add_child(rwl)

		var sbtn := Button.new()
		sbtn.custom_minimum_size = Vector2(0, 28)
		sbtn.add_theme_font_size_override("font_size", 10)
		var s_inner := HBoxContainer.new()
		s_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s_inner.alignment = BoxContainer.ALIGNMENT_CENTER
		s_inner.add_theme_constant_override("separation", 4)
		s_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sbtn.add_child(s_inner)

		if claimed:
			sbtn.disabled = true
			_style_btn(sbtn, Color("#122B1E"), COL_SUCCESS, COL_SUCCESS_HI, Color.TRANSPARENT, 6, 3)
			s_inner.add_child(_icon("check", COL_SUCCESS_HI, COL_SUCCESS_HI, Vector2(13, 13)))
			var sl := Label.new()
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sl.text = "OK"
			sl.add_theme_font_size_override("font_size", 10)
			sl.add_theme_color_override("font_color", COL_SUCCESS_HI)
			s_inner.add_child(sl)
		elif unlocked:
			_style_btn(sbtn, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 6, 3)
			s_inner.add_child(_icon("star", Color("#0B0E14"), Color("#0B0E14"), Vector2(13, 13)))
			var sl := Label.new()
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sl.text = "RESGATAR"
			sl.add_theme_font_size_override("font_size", 10)
			sl.add_theme_color_override("font_color", Color("#0B0E14"))
			s_inner.add_child(sl)
			var tier_i := idx
			sbtn.pressed.connect(func(): callbacks["on_claim_star"].call(tier_i))
		else:
			sbtn.disabled = true
			_style_btn(sbtn, Color("#141923"), COL_BORDER, COL_DIM, Color.TRANSPARENT, 6, 3)
			s_inner.add_child(_icon("star_empty", COL_DIM, COL_DIM, Vector2(13, 13)))
			var sl := Label.new()
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sl.text = "%d/7" % idx
			sl.add_theme_font_size_override("font_size", 10)
			sl.add_theme_color_override("font_color", COL_DIM)
			s_inner.add_child(sl)
		nvb.add_child(sbtn)

	# ---- MISSIONS PANEL WITH UNIFIED TACTICAL TABS (ZERO RAINBOW BUTTONS) ----
	var miss_panel := PanelContainer.new()
	miss_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	miss_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 1, 1, 1, 3, 12))
	parent.add_child(miss_panel)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 10)
	miss_panel.add_child(mvb)

	# Unified Category Filter Bar
	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 8)
	mvb.add_child(fbar)

	var p_tabs := [
		["hourly", "POR HORA"],
		["daily", "DIÁRIAS"],
		["weekly", "SEMANAIS"],
		["monthly", "MENSAIS"],
	]
	for pt in p_tabs:
		var pk := str(pt[0])
		var plbl := str(pt[1])
		var is_act := (pk == period)
		var ready_n := ProgressionService.get_claimable_missions_count(pk)

		var pwrap := PanelContainer.new()
		pwrap.add_theme_stylebox_override("panel", _panel(
			Color("#1B2230") if is_act else Color("#0F131B"),
			COL_ACCENT if is_act else COL_BORDER,
			1, 1, 3 if is_act else 1, 2, 0
		))
		fbar.add_child(pwrap)

		var pb := Button.new()
		pb.flat = true
		pb.custom_minimum_size = Vector2(118, 32)
		pb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var pk_ref := pk
		pb.pressed.connect(func(): callbacks["on_period"].call(pk_ref))
		pwrap.add_child(pb)

		var phb := HBoxContainer.new()
		phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phb.alignment = BoxContainer.ALIGNMENT_CENTER
		phb.add_theme_constant_override("separation", 6)
		phb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pb.add_child(phb)

		var l_pt := Label.new()
		l_pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_pt.text = plbl
		l_pt.add_theme_font_size_override("font_size", 12)
		l_pt.add_theme_color_override("font_color", COL_TEXT if is_act else COL_MUTED)
		phb.add_child(l_pt)

		if ready_n > 0:
			var dot_p := ColorRect.new()
			dot_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot_p.color = COL_ACCENT
			dot_p.custom_minimum_size = Vector2(7, 7)
			phb.add_child(dot_p)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fbar.add_child(fsp)

	var active_ready := ProgressionService.get_claimable_missions_count(period)
	if active_ready >= 2:
		var claim_all_m := Button.new()
		claim_all_m.text = "RESGATAR CONCLUÍDAS (%d)" % active_ready
		claim_all_m.custom_minimum_size = Vector2(190, 32)
		claim_all_m.add_theme_font_size_override("font_size", 11)
		_style_btn(claim_all_m, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 12, 5, 2)
		var p_ref := period
		claim_all_m.pressed.connect(func(): callbacks["on_claim_all_missions"].call(p_ref))
		fbar.add_child(claim_all_m)

	var mt_hb := HBoxContainer.new()
	mt_hb.add_theme_constant_override("separation", 5)
	fbar.add_child(mt_hb)
	mt_hb.add_child(_icon("clock", COL_MUTED, COL_ACCENT, Vector2(14, 14)))
	var mtimer := Label.new()
	mtimer.text = "RESETA EM " + ProgressionService.get_time_left_str(period)
	mtimer.add_theme_font_size_override("font_size", 12)
	mtimer.add_theme_color_override("font_color", COL_MUTED)
	mt_hb.add_child(mtimer)
	live_refs["mission_timer"] = mtimer

	# Mission Cards List
	var m_list := VBoxContainer.new()
	m_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_list.add_theme_constant_override("separation", 8)
	mvb.add_child(m_list)

	for m in ProgressionService.get_missions_for_period(period):
		var done_ready := bool(m["completed"]) and not bool(m["claimed"])
		var is_cl := bool(m["claimed"])

		var row := PanelContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_stylebox_override("panel", _panel(
			COL_CARD if not is_cl else COL_CARD_DIM,
			COL_SUCCESS if done_ready else COL_BORDER,
			1, 3 if done_ready else 1, 1, 3, 10
		))
		m_list.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		# Vector Category Icon Box
		var ico_box := PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(40, 40)
		ico_box.add_theme_stylebox_override("panel", _panel(Color("#0E121B"), COL_BORDER_HI if done_ready else COL_BORDER, 1, 1, 1, 3, 4))
		var ico_c := CenterContainer.new()
		ico_c.add_child(_icon(str(m["icon"]), COL_TEXT, COL_SUCCESS_HI if done_ready else COL_ACCENT, Vector2(22, 22), 1.9))
		ico_box.add_child(ico_c)
		hb.add_child(ico_box)

		# Title + Progress Bar
		var mid_vb := VBoxContainer.new()
		mid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		mid_vb.add_theme_constant_override("separation", 6)
		hb.add_child(mid_vb)

		var top_r := HBoxContainer.new()
		mid_vb.add_child(top_r)
		var m_lbl := Label.new()
		m_lbl.text = str(m["title"])
		m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_lbl.clip_text = true
		m_lbl.add_theme_font_size_override("font_size", 13)
		m_lbl.add_theme_color_override("font_color", COL_TEXT if not is_cl else COL_MUTED)
		top_r.add_child(m_lbl)

		var prog_lbl := Label.new()
		prog_lbl.text = "%d / %d" % [int(m["cur"]), int(m["target"])]
		prog_lbl.add_theme_font_size_override("font_size", 12)
		prog_lbl.add_theme_color_override("font_color", COL_SUCCESS_HI if bool(m["completed"]) else COL_MUTED)
		top_r.add_child(prog_lbl)

		var pbar := ProgressBar.new()
		pbar.min_value = 0.0
		pbar.max_value = float(m["target"])
		pbar.value = float(m["cur"])
		pbar.show_percentage = false
		pbar.custom_minimum_size = Vector2(0, 6)
		var bstyles := _bar_styles(Color("#090C12"), COL_SUCCESS if bool(m["completed"]) else COL_ACCENT, 2)
		pbar.add_theme_stylebox_override("background", bstyles[0])
		pbar.add_theme_stylebox_override("fill", bstyles[1])
		mid_vb.add_child(pbar)

		# Right-Aligned Reward Summary
		var rew_vb := VBoxContainer.new()
		rew_vb.custom_minimum_size = Vector2(150, 0)
		rew_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		rew_vb.add_theme_constant_override("separation", 2)
		hb.add_child(rew_vb)

		var rw_top := HBoxContainer.new()
		rw_top.alignment = BoxContainer.ALIGNMENT_END
		rw_top.add_theme_constant_override("separation", 5)
		rew_vb.add_child(rw_top)
		rw_top.add_child(_icon("coin", COL_GOLD_HI, COL_GOLD, Vector2(13, 13)))
		var clbl := Label.new()
		clbl.text = "+%d MOEDAS" % int(m["coins"])
		clbl.add_theme_font_size_override("font_size", 12)
		clbl.add_theme_color_override("font_color", COL_GOLD_HI)
		rw_top.add_child(clbl)

		var rw_sub := Label.new()
		rw_sub.text = "+1 ESTRELA  •  +%d XP" % int(m["bp_xp"])
		rw_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rw_sub.add_theme_font_size_override("font_size", 10)
		rw_sub.add_theme_color_override("font_color", COL_MUTED)
		rew_vb.add_child(rw_sub)

		# Action Button
		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(108, 32)
		act_btn.add_theme_font_size_override("font_size", 11)
		var mid := str(m["id"])
		if is_cl:
			act_btn.text = "CONCLUÍDA"
			act_btn.disabled = true
			_style_btn(act_btn, Color("#102218"), Color(0.09, 0.64, 0.29, 0.45), COL_SUCCESS_HI, Color.TRANSPARENT, 8, 4)
		elif done_ready:
			act_btn.text = "RESGATAR"
			_style_btn(act_btn, COL_SUCCESS, COL_SUCCESS_HI, Color("#052010"), Color("#1FC059"), 10, 4, 2)
			act_btn.pressed.connect(func(): callbacks["on_claim_mission"].call(period, mid))
		else:
			var pct := int(round((float(m["cur"]) / maxf(1.0, float(m["target"]))) * 100.0))
			act_btn.text = "%d%%" % pct
			act_btn.disabled = true
			_style_btn(act_btn, Color("#141923"), COL_BORDER, COL_MUTED, Color.TRANSPARENT, 8, 4)
		hb.add_child(act_btn)

# ==============================================================================
# TAB 3: RECOMPENSAS DIÁRIAS (LOGIN D1-D7 COM MAGMA 3D + TEMPO DE JOGO)
# ==============================================================================
static func _build_daily_tab(parent: VBoxContainer, p: Dictionary, _state: Dictionary, callbacks: Dictionary, live_refs: Dictionary) -> void:
	# ---- PANEL 1: CALENDÁRIO DE LOGIN DIÁRIO (D1-D6 + DESTAQUE 3D DIA 7 MAGMA) ----
	var login_panel := PanelContainer.new()
	login_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	login_panel.size_flags_stretch_ratio = 1.25
	login_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 2, 1, 1, 3, 14))
	parent.add_child(login_panel)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 10)
	login_panel.add_child(lvb)

	var lhdr := HBoxContainer.new()
	lhdr.add_theme_constant_override("separation", 8)
	lvb.add_child(lhdr)
	lhdr.add_child(_icon("calendar", COL_TEXT, COL_ACCENT, Vector2(18, 18)))
	var lt := Label.new()
	lt.text = "CALENDÁRIO DE LOGIN DIÁRIO"
	lt.add_theme_font_size_override("font_size", 15)
	lt.add_theme_color_override("font_color", COL_TEXT)
	lhdr.add_child(lt)

	var lsub := Label.new()
	lsub.text = "ENTRE TODOS OS DIAS PARA DESBLOQUEAR A SKIN MAGMA EXCLUSIVA NO DIA 7"
	lsub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsub.add_theme_font_size_override("font_size", 11)
	lsub.add_theme_color_override("font_color", COL_MUTED)
	lhdr.add_child(lsub)

	var lstreak := int(p.get("login_streak", 0))
	var ls_pill := PanelContainer.new()
	ls_pill.add_theme_stylebox_override("panel", _panel(Color("#1F1610"), Color(1.0, 0.42, 0.0, 0.45), 1, 1, 1, 3, 5))
	lhdr.add_child(ls_pill)
	var ls_hb := HBoxContainer.new()
	ls_hb.add_theme_constant_override("separation", 5)
	ls_pill.add_child(ls_hb)
	ls_hb.add_child(_icon("flame", COL_GOLD_HI, COL_ACCENT, Vector2(14, 14)))
	var ls_l := Label.new()
	ls_l.text = "SEQUÊNCIA: %d / 7 DIAS" % lstreak
	ls_l.add_theme_font_size_override("font_size", 11)
	ls_l.add_theme_color_override("font_color", COL_GOLD_HI)
	ls_hb.add_child(ls_l)

	var can_login := ProgressionService.can_claim_login()
	var next_day := (lstreak % 7) + 1

	var cal_hb := HBoxContainer.new()
	cal_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cal_hb.add_theme_constant_override("separation", 12)
	lvb.add_child(cal_hb)

	# Left: Days 1-6 (3x2 Grid)
	var d_grid := GridContainer.new()
	d_grid.columns = 3
	d_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_grid.size_flags_stretch_ratio = 1.45
	d_grid.add_theme_constant_override("h_separation", 8)
	d_grid.add_theme_constant_override("v_separation", 8)
	cal_hb.add_child(d_grid)

	for d in range(1, 7):
		var d_done := (d < next_day) if can_login else (d <= (((lstreak - 1) % 7) + 1 if lstreak > 0 else 0))
		var is_today := can_login and d == next_day
		var dp := PanelContainer.new()
		dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dp.add_theme_stylebox_override("panel", _panel(
			Color("#102218") if d_done else (Color("#271A0A") if is_today else COL_CARD_DIM),
			COL_SUCCESS if d_done else (COL_ACCENT if is_today else COL_BORDER),
			2 if is_today else 1, 1, 1, 3, 8
		))
		d_grid.add_child(dp)

		var dvb := VBoxContainer.new()
		dvb.alignment = BoxContainer.ALIGNMENT_CENTER
		dvb.add_theme_constant_override("separation", 4)
		dp.add_child(dvb)

		var dl1 := Label.new()
		dl1.text = "DIA %d" % d
		dl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl1.add_theme_font_size_override("font_size", 11)
		dl1.add_theme_color_override("font_color", COL_GOLD_HI if is_today else (COL_SUCCESS_HI if d_done else COL_MUTED))
		dvb.add_child(dl1)

		var chb := HBoxContainer.new()
		chb.alignment = BoxContainer.ALIGNMENT_CENTER
		chb.add_theme_constant_override("separation", 5)
		dvb.add_child(chb)
		chb.add_child(_icon("coin", COL_GOLD_HI, COL_GOLD, Vector2(16, 16)))
		var dl2 := Label.new()
		dl2.text = "+%d" % int(ProgressionService.LOGIN_REWARDS[d - 1])
		dl2.add_theme_font_size_override("font_size", 16)
		dl2.add_theme_color_override("font_color", COL_TEXT if (is_today or d_done) else COL_MUTED)
		chb.add_child(dl2)

		var st_l := Label.new()
		st_l.text = "COLETADO" if d_done else ("HOJE • DISPONÍVEL" if is_today else "BLOQUEADO")
		st_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_l.add_theme_font_size_override("font_size", 10)
		st_l.add_theme_color_override("font_color", COL_SUCCESS_HI if d_done else (COL_ACCENT if is_today else COL_DIM))
		dvb.add_child(st_l)

	# Right: Expanded Special Showcase Card for DAY 7 (3D Skin Magma + 220 Moedas)
	var d7_done := (not can_login) and lstreak > 0 and (((lstreak - 1) % 7) + 1 == 7)
	var d7_today := can_login and next_day == 7
	var d7_card := PanelContainer.new()
	d7_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d7_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d7_card.size_flags_stretch_ratio = 1.0
	d7_card.add_theme_stylebox_override("panel", _panel(
		Color("#1C1110") if not d7_done else Color("#102218"),
		Color("#F59E0B") if not d7_done else COL_SUCCESS,
		3, 1, 2, 4, 12
	))
	cal_hb.add_child(d7_card)

	var d7vb := VBoxContainer.new()
	d7vb.alignment = BoxContainer.ALIGNMENT_CENTER
	d7vb.add_theme_constant_override("separation", 6)
	d7_card.add_child(d7vb)

	var d7_hdr := HBoxContainer.new()
	d7_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	d7_hdr.add_theme_constant_override("separation", 6)
	d7vb.add_child(d7_hdr)
	d7_hdr.add_child(_icon("crown", COL_GOLD_HI, COL_GOLD, Vector2(16, 16)))
	var d7_t := Label.new()
	d7_t.text = "DIA 7  •  GRANDE PRÊMIO"
	d7_t.add_theme_font_size_override("font_size", 12)
	d7_t.add_theme_color_override("font_color", COL_GOLD_HI)
	d7_hdr.add_child(d7_t)

	var magma_tr := TextureRect.new()
	magma_tr.custom_minimum_size = Vector2(220, 92)
	magma_tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	magma_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	magma_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Preview3DService.bind_weapon_3d(magma_tr, "tacticalShotgun", "magma")
	d7vb.add_child(magma_tr)

	var d7_name := Label.new()
	d7_name.text = "SKIN MAGMA EXCLUSIVA + 220 MOEDAS"
	d7_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d7_name.add_theme_font_size_override("font_size", 12)
	d7_name.add_theme_color_override("font_color", COL_TEXT)
	d7vb.add_child(d7_name)

	var d7_st := Label.new()
	d7_st.text = "COLETADO" if d7_done else ("DISPONÍVEL HOJE" if d7_today else "COMPLETE 7 DIAS SEGUIDOS")
	d7_st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d7_st.add_theme_font_size_override("font_size", 10)
	d7_st.add_theme_color_override("font_color", COL_SUCCESS_HI if d7_done else (COL_ACCENT if d7_today else COL_MUTED))
	d7vb.add_child(d7_st)

	# Login Action Button
	var l_btn := Button.new()
	l_btn.custom_minimum_size = Vector2(0, 38)
	l_btn.add_theme_font_size_override("font_size", 13)
	if can_login:
		l_btn.text = "RESGATAR LOGIN DIA %d (+%d MOEDAS)" % [next_day, int(ProgressionService.LOGIN_REWARDS[next_day - 1])]
		_style_btn(l_btn, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 14, 8, 2)
		l_btn.pressed.connect(callbacks["on_claim_login"])
	else:
		l_btn.text = "LOGIN DE HOJE COLETADO"
		l_btn.disabled = true
		_style_btn(l_btn, Color("#102218"), Color(0.09, 0.64, 0.29, 0.45), COL_SUCCESS_HI, Color.TRANSPARENT, 14, 8)
	lvb.add_child(l_btn)

	# ---- PANEL 2: MARCOS DE TEMPO DE JOGO (2m, 5m, 15m, 30m, 60m) ----
	var pt_panel := PanelContainer.new()
	pt_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pt_panel.size_flags_stretch_ratio = 0.85
	pt_panel.add_theme_stylebox_override("panel", _panel(COL_PANEL, COL_BORDER, 1, 1, 1, 3, 14))
	parent.add_child(pt_panel)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 10)
	pt_panel.add_child(pvb)

	var phdr := HBoxContainer.new()
	phdr.add_theme_constant_override("separation", 8)
	pvb.add_child(phdr)
	phdr.add_child(_icon("clock", COL_TEXT, COL_ACCENT, Vector2(18, 18)))
	var ptitle := Label.new()
	ptitle.text = "MARCOS DE TEMPO DE JOGO"
	ptitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ptitle.add_theme_font_size_override("font_size", 15)
	ptitle.add_theme_color_override("font_color", COL_TEXT)
	phdr.add_child(ptitle)

	var pt_sec := int(p.get("playtime_sec", 0))
	var pt_lbl := Label.new()
	pt_lbl.text = "TEMPO ONLINE: " + ProgressionService.format_duration(pt_sec, false)
	pt_lbl.add_theme_font_size_override("font_size", 13)
	pt_lbl.add_theme_color_override("font_color", COL_GOLD_HI)
	phdr.add_child(pt_lbl)
	live_refs["playtime_lbl"] = pt_lbl

	# Continuous Auto-Filling Progress Track
	var pt_bar := ProgressBar.new()
	pt_bar.min_value = 0.0
	pt_bar.max_value = 3600.0
	pt_bar.value = minf(float(pt_sec), 3600.0)
	pt_bar.show_percentage = false
	pt_bar.custom_minimum_size = Vector2(0, 6)
	var pbst := _bar_styles(Color("#090C12"), COL_ACCENT, 2)
	pt_bar.add_theme_stylebox_override("background", pbst[0])
	pt_bar.add_theme_stylebox_override("fill", pbst[1])
	pvb.add_child(pt_bar)
	live_refs["playtime_bar"] = pt_bar
	live_refs["playtime_target_sec"] = 3600

	var pt_claimed: Array = p.get("playtime_claimed", [])
	var claimable_list := ProgressionService.get_claimable_playtime_milestones()
	var pt_row := HBoxContainer.new()
	pt_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pt_row.add_theme_constant_override("separation", 8)
	pvb.add_child(pt_row)

	for m in ProgressionService.PLAYTIME_MILESTONES:
		var mid := str(m["id"])
		var reached := pt_sec >= int(m["sec"])
		var cl := pt_claimed.has(mid)
		var has_skin := str(m.get("skin_id", "")) != ""

		var mp := PanelContainer.new()
		mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mp.add_theme_stylebox_override("panel", _panel(
			Color("#102218") if cl else (Color("#271A0A") if reached else COL_CARD_DIM),
			COL_SUCCESS if cl else (COL_GOLD if reached else COL_BORDER),
			2 if (reached or has_skin) else 1, 1, 1, 3, 8
		))
		pt_row.add_child(mp)

		var mvb := VBoxContainer.new()
		mvb.alignment = BoxContainer.ALIGNMENT_CENTER
		mvb.add_theme_constant_override("separation", 4)
		mp.add_child(mvb)

		var ml1 := Label.new()
		ml1.text = str(m["label"]).to_upper()
		ml1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml1.add_theme_font_size_override("font_size", 11)
		ml1.add_theme_color_override("font_color", COL_GOLD_HI if reached else COL_MUTED)
		mvb.add_child(ml1)

		var m_rw_hb := HBoxContainer.new()
		m_rw_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		m_rw_hb.add_theme_constant_override("separation", 4)
		mvb.add_child(m_rw_hb)
		if cl:
			m_rw_hb.add_child(_icon("check", COL_SUCCESS_HI, COL_SUCCESS_HI, Vector2(14, 14)))
			var ml2 := Label.new()
			ml2.text = "COLETADO"
			ml2.add_theme_font_size_override("font_size", 11)
			ml2.add_theme_color_override("font_color", COL_SUCCESS_HI)
			m_rw_hb.add_child(ml2)
		else:
			m_rw_hb.add_child(_icon("coin", COL_GOLD_HI, COL_GOLD, Vector2(14, 14)))
			var ml2 := Label.new()
			ml2.text = "+%d" % int(m["coins"])
			ml2.add_theme_font_size_override("font_size", 13)
			ml2.add_theme_color_override("font_color", COL_TEXT if reached else COL_MUTED)
			m_rw_hb.add_child(ml2)

		if has_skin:
			var sk_l := Label.new()
			sk_l.text = "+ SKIN NEON"
			sk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sk_l.add_theme_font_size_override("font_size", 10)
			sk_l.add_theme_color_override("font_color", Color("#EC4899"))
			mvb.add_child(sk_l)

	var next_m := ProgressionService.get_next_playtime_milestone()
	var pt_btn := Button.new()
	pt_btn.custom_minimum_size = Vector2(0, 38)
	pt_btn.add_theme_font_size_override("font_size", 13)
	if claimable_list.size() >= 2:
		var sum_c := 0
		for cm in claimable_list:
			sum_c += int(cm["coins"])
		pt_btn.text = "RESGATAR TODOS OS MARCOS (%d • +%d MOEDAS)" % [claimable_list.size(), sum_c]
		_style_btn(pt_btn, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 14, 8, 2)
		pt_btn.pressed.connect(callbacks["on_claim_all_playtime"])
	elif claimable_list.size() == 1:
		var cm0: Dictionary = claimable_list[0]
		pt_btn.text = "RESGATAR MARCO %s (+%d MOEDAS)" % [str(cm0["label"]).to_upper(), int(cm0["coins"])]
		_style_btn(pt_btn, COL_SUCCESS, COL_SUCCESS_HI, Color("#052010"), Color("#1FC059"), 14, 8, 2)
		var target_mid := str(cm0["id"])
		pt_btn.pressed.connect(func(): callbacks["on_claim_playtime"].call(target_mid))
	elif next_m.is_empty():
		pt_btn.text = "TODOS OS MARCOS DE TEMPO RESGATADOS"
		pt_btn.disabled = true
		_style_btn(pt_btn, Color("#102218"), Color(0.09, 0.64, 0.29, 0.45), COL_SUCCESS_HI, Color.TRANSPARENT, 14, 8)
	else:
		var rem_m := maxi(1, int(ceil(float(int(next_m["sec"]) - pt_sec) / 60.0)))
		pt_btn.text = "FALTA ~%d MIN PARA MARCO %s (+%d MOEDAS)" % [rem_m, str(next_m["label"]).to_upper(), int(next_m["coins"])]
		pt_btn.disabled = true
		_style_btn(pt_btn, Color("#141923"), COL_BORDER, COL_MUTED, Color.TRANSPARENT, 14, 8)
	pvb.add_child(pt_btn)
	live_refs["playtime_btn"] = pt_btn
	live_refs["playtime_claimable_empty"] = claimable_list.is_empty()
	live_refs["playtime_next"] = next_m
	live_refs["on_claim_playtime"] = callbacks["on_claim_playtime"]

# ==============================================================================
# SKIN UNLOCK REVEAL MINI-OVERLAY
# ==============================================================================
static func _build_skin_reveal_overlay(parent: Control, reveal: Dictionary, callbacks: Dictionary) -> void:
	var sid := str(reveal.get("skin_id", ""))
	var wid := str(reveal.get("weapon_id", "ak47"))
	if sid == "" or not GameData.WEAPON_SKINS.has(sid):
		return
	var sk: Dictionary = GameData.WEAPON_SKINS[sid]
	var wname := str(GameData.WEAPONS.get(wid, {}).get("name", wid.to_upper()))
	var rarity := str(sk.get("rarity", "ÉPICA"))
	var rcol := Color(GameData.RARITY_COLORS.get(rarity, COL_GOLD))

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)

	var modal := PanelContainer.new()
	modal.custom_minimum_size = Vector2(460, 320)
	modal.add_theme_stylebox_override("panel", _panel(Color("#0E121B"), rcol, 3, 1, 2, 4, 20))
	center.add_child(modal)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	modal.add_child(vb)

	var tag := Label.new()
	tag.text = "NOVA SKIN DESBLOQUEADA  •  %s" % rarity
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", rcol.lightened(0.2))
	vb.add_child(tag)

	var title := Label.new()
	title.text = "%s // %s" % [wname, str(sk.get("name", sid)).to_upper()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COL_TEXT)
	vb.add_child(title)

	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(320, 140)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Preview3DService.bind_weapon_3d(tr, wid, sid)
	vb.add_child(tr)

	var desc := Label.new()
	desc.text = str(sk.get("power_desc", "Adicionada ao seu Inventário 3D."))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(desc)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	if callbacks.has("on_open_inventory"):
		var eq_b := Button.new()
		eq_b.text = "EQUIPAR NO INVENTÁRIO"
		eq_b.custom_minimum_size = Vector2(200, 36)
		eq_b.add_theme_font_size_override("font_size", 12)
		_style_btn(eq_b, COL_ACCENT, Color("#FF9A4D"), Color("#0B0E14"), Color("#FF8022"), 12, 6, 2)
		eq_b.pressed.connect(func(): callbacks["on_open_inventory"].call(wid, sid))
		btn_row.add_child(eq_b)

	var ok_b := Button.new()
	ok_b.text = "CONTINUAR"
	ok_b.custom_minimum_size = Vector2(130, 36)
	ok_b.add_theme_font_size_override("font_size", 12)
	_style_btn(ok_b, Color("#181E29"), COL_BORDER_HI, COL_TEXT, Color("#242C3D"), 12, 6, 2)
	ok_b.pressed.connect(callbacks["on_dismiss_reveal"])
	btn_row.add_child(ok_b)

# ==============================================================================
# LIVE 1-SECOND TIMER UPDATES
# ==============================================================================
static func tick_live_labels(refs: Dictionary) -> void:
	if refs.is_empty():
		return
	var mt = refs.get("mission_timer", null)
	if is_instance_valid(mt):
		mt.text = "RESETA EM " + ProgressionService.get_time_left_str(str(refs.get("period", "hourly")))
	var st = refs.get("season_timer", null)
	if is_instance_valid(st):
		var p_s := ProgressionService.ensure_initialized()
		var rem_s := maxi(0, int(p_s.get("bp_season_end", 0)) - int(Time.get_unix_time_from_system()))
		st.text = "TERMINA EM " + _format_season_compact(rem_s)
	var pl = refs.get("playtime_lbl", null)
	var p := ProgressionService.ensure_initialized()
	var sec := int(p.get("playtime_sec", 0))
	if is_instance_valid(pl):
		pl.text = "TEMPO ONLINE: " + ProgressionService.format_duration(sec, false)
	var pb = refs.get("playtime_bar", null)
	var tsec := int(refs.get("playtime_target_sec", 0))
	if is_instance_valid(pb) and tsec > 0:
		pb.value = minf(float(sec), float(tsec))
	var pt_btn = refs.get("playtime_btn", null)
	var next_m: Dictionary = refs.get("playtime_next", {})
	if is_instance_valid(pt_btn) and bool(refs.get("playtime_claimable_empty", false)) and not next_m.is_empty():
		if sec >= int(next_m.get("sec", 999999)):
			refs["playtime_claimable_empty"] = false
			var b := pt_btn as Button
			b.text = "RESGATAR MARCO %s (+%d MOEDAS)" % [str(next_m["label"]).to_upper(), int(next_m["coins"])]
			b.disabled = false
			_style_btn(b, COL_SUCCESS, COL_SUCCESS_HI, Color("#052010"), Color("#1FC059"), 14, 8, 2)
			var mid := str(next_m["id"])
			var cb: Callable = refs.get("on_claim_playtime", Callable())
			if cb.is_valid():
				b.pressed.connect(func(): cb.call(mid))
		else:
			var rem_m := maxi(1, int(ceil(float(int(next_m["sec"]) - sec) / 60.0)))
			(pt_btn as Button).text = "FALTA ~%d MIN PARA MARCO %s (+%d MOEDAS)" % [rem_m, str(next_m["label"]).to_upper(), int(next_m["coins"])]
