class_name SdkUI
extends RefCounted

const MarketUI := preload("res://scripts/ui/market_ui.gd")

static func _sbtn(b: Button, bg: String, border: String, fsize: int, min_sz: Vector2) -> void:
	MarketUI._style_btn(b, Color(bg), Color(border), Color.WHITE, 7)
	b.add_theme_font_size_override("font_size", fsize)
	if min_sz != Vector2.ZERO:
		b.custom_minimum_size = min_sz

static func _spanel(bg: String, border: String, corner: int = 6, margin: int = 10) -> StyleBoxFlat:
	return MarketUI._panel_style(Color(bg), Color(border), 1, 2, corner, margin)

static func build_sdk_view(
	root_vbox: VBoxContainer,
	state: Dictionary,
	on_select_mutator: Callable,
	on_toggle_mod: Callable,
	on_reload: Callable,
	on_export_run: Callable,
	on_open_mods_dir: Callable,
	on_close: Callable
) -> void:
	for c in root_vbox.get_children():
		root_vbox.remove_child(c)
		c.queue_free()

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_vbox.add_child(hdr)

	var title := Label.new()
	title.text = "🏆 SDK DE CAMPEONATO & MODS (v%s • API %d)" % [ZombieSDK.SDK_VERSION, ZombieSDK.API_LEVEL]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("#facc15"))
	hdr.add_child(title)

	var stats_lbl := Label.new()
	stats_lbl.text = "Armas: %d  |  Skins: %d  |  Zumbis: %d  |  Mapas: %d" % [
		GameData.WEAPONS.size(), GameData.WEAPON_SKINS.size(), GameData.ZOMBIES.size(), GameData.MAPS.size()
	]
	stats_lbl.add_theme_font_size_override("font_size", 13)
	stats_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	hdr.add_child(stats_lbl)

	var btn_reload := Button.new()
	btn_reload.text = "🔄 RECARREGAR"
	_sbtn(btn_reload, "#1e293b", "#38bdf8", 12, Vector2(125, 36))
	btn_reload.pressed.connect(on_reload)
	hdr.add_child(btn_reload)

	if not OS.has_feature("web"):
		var btn_dir := Button.new()
		btn_dir.text = "📁 PASTA MODS"
		_sbtn(btn_dir, "#1e293b", "#94a3b8", 12, Vector2(125, 36))
		btn_dir.pressed.connect(on_open_mods_dir)
		hdr.add_child(btn_dir)

	var btn_close := Button.new()
	btn_close.text = "✖ VOLTAR"
	_sbtn(btn_close, "#3f1d28", "#ef4444", 12, Vector2(105, 36))
	btn_close.pressed.connect(on_close)
	hdr.add_child(btn_close)

	var notice := str(state.get("notice", ""))
	if notice != "":
		var is_err := bool(state.get("notice_err", false))
		var np := PanelContainer.new()
		np.add_theme_stylebox_override("panel", _spanel("#3f151d" if is_err else "#113322", "#ef4444" if is_err else "#22c55e", 6, 8))
		root_vbox.add_child(np)
		var nl := Label.new()
		nl.text = notice
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", Color("#fecaca") if is_err else Color("#bbf7d0"))
		np.add_child(nl)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_vbox.add_child(body)

	# Left Column: Championship Mutators & Signed Run Submission
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _spanel("#0c131d", "#243447", 8, 12))
	body.add_child(left_panel)

	var l_vbox := VBoxContainer.new()
	l_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(l_vbox)

	var mut_hdr := Label.new()
	mut_hdr.text = "⚡ REGRAS / MUTADORES DE CAMPEONATO"
	mut_hdr.add_theme_font_size_override("font_size", 15)
	mut_hdr.add_theme_color_override("font_color", Color("#38bdf8"))
	l_vbox.add_child(mut_hdr)

	var cur_mut := ZombieSDK.get_active_mutator_id()
	var mut_scroll := ScrollContainer.new()
	mut_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_vbox.add_child(mut_scroll)
	var mut_list := VBoxContainer.new()
	mut_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mut_list.add_theme_constant_override("separation", 6)
	mut_scroll.add_child(mut_list)

	for mid in ZombieSDK.mutators.keys():
		var m: Dictionary = ZombieSDK.mutators[mid]
		var active := (str(mid) == cur_mut)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _spanel("#14263c" if active else "#111924", "#38bdf8" if active else "#223044", 6, 8))
		mut_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_col)
		var nm := Label.new()
		nm.text = ("✅ " if active else "") + str(m["name"])
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", Color("#facc15") if active else Color("#e2e8f0"))
		info_col.add_child(nm)
		var ds := Label.new()
		ds.text = str(m.get("desc", ""))
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD
		ds.add_theme_font_size_override("font_size", 11)
		ds.add_theme_color_override("font_color", Color("#94a3b8"))
		info_col.add_child(ds)
		var b_use := Button.new()
		b_use.text = "ATIVO" if active else "ATIVAR"
		b_use.disabled = active
		_sbtn(b_use, "#166534" if active else "#1e293b", "#22c55e" if active else "#38bdf8", 11, Vector2(78, 32))
		b_use.pressed.connect(func(): on_select_mutator.call(str(mid)))
		row.add_child(b_use)

	var sub_hdr := Label.new()
	sub_hdr.text = "📜 TELEMETRIA & SUBMISSÃO ASSINADA (SHA-256)"
	sub_hdr.add_theme_font_size_override("font_size", 14)
	sub_hdr.add_theme_color_override("font_color", Color("#4ade80"))
	l_vbox.add_child(sub_hdr)

	var rep: Dictionary = ZombieSDK.last_run_report
	var rep_lbl := Label.new()
	if rep.is_empty():
		rep_lbl.text = "Jogue ou exporte para gerar o JSON assinado (SHA-256 + HMAC servidor)."
	else:
		var srv_hmac := str(rep.get("server_hmac", ""))
		var srv_tag := (" | HMAC: " + srv_hmac.substr(0, 14) + "...") if srv_hmac != "" else " | Modo Local"
		rep_lbl.text = "Última: %s | Round %d | Kills %d (HS %d)\nHash: %s...%s" % [
			str(rep.get("map_id", "")), int(rep.get("round_reached", 1)), int(rep.get("kills", 0)),
			int(rep.get("headshots", 0)), str(rep.get("run_hash", "")).substr(0, 22), srv_tag
		]
	rep_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rep_lbl.add_theme_font_size_override("font_size", 11)
	rep_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	l_vbox.add_child(rep_lbl)

	var btn_exp := Button.new()
	btn_exp.text = "📤 EXPORTAR SUBMISSÃO DE CAMPEONATO (.JSON)"
	_sbtn(btn_exp, "#14532d", "#22c55e", 12, Vector2(0, 38))
	btn_exp.pressed.connect(on_export_run)
	l_vbox.add_child(btn_exp)

	# Right Column: Discovered SDK Mods & Packages
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _spanel("#0c131d", "#243447", 8, 12))
	body.add_child(right_panel)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 8)
	right_panel.add_child(r_vbox)

	var mod_hdr := Label.new()
	mod_hdr.text = "🧩 MODS & PACOTES DO CAMPEONATO (mods/*/mod.json)"
	mod_hdr.add_theme_font_size_override("font_size", 15)
	mod_hdr.add_theme_color_override("font_color", Color("#c084fc"))
	r_vbox.add_child(mod_hdr)

	var doc_lbl := Label.new()
	doc_lbl.text = "Crie mods plug-and-play em user://mods/<seu_mod>/mod.json ou use res://SDK.md via ZombieSDK."
	doc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	doc_lbl.add_theme_font_size_override("font_size", 11)
	doc_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	r_vbox.add_child(doc_lbl)

	var mod_scroll := ScrollContainer.new()
	mod_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_vbox.add_child(mod_scroll)
	var mod_list := VBoxContainer.new()
	mod_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mod_list.add_theme_constant_override("separation", 8)
	mod_scroll.add_child(mod_list)

	if ZombieSDK.discovered_mods.is_empty():
		var empty_l := Label.new()
		empty_l.text = "Nenhum mod encontrado ainda."
		empty_l.add_theme_color_override("font_color", Color("#64748b"))
		mod_list.add_child(empty_l)
	else:
		for mod_id in ZombieSDK.discovered_mods.keys():
			var md: Dictionary = ZombieSDK.discovered_mods[mod_id]
			var en := bool(md.get("enabled", false))
			var man: Dictionary = md.get("manifest", {})
			var counts := "Armas:%d • Skins:%d • Zumbis:%d • Mut:%d" % [
				(man.get("weapons", {}) as Dictionary).size(),
				(man.get("skins", {}) as Dictionary).size(),
				(man.get("zombies", {}) as Dictionary).size(),
				(man.get("mutators", {}) as Dictionary).size(),
			]
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _spanel("#181326" if en else "#111824", "#a855f7" if en else "#243245", 6, 10))
			mod_list.add_child(card)
			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 10)
			card.add_child(hbox)
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(col)
			var t := Label.new()
			t.text = "%s v%s  —  por %s" % [str(md["name"]), str(md["version"]), str(md["author"])]
			t.add_theme_font_size_override("font_size", 14)
			t.add_theme_color_override("font_color", Color("#f3e8ff") if en else Color("#cbd5e1"))
			col.add_child(t)
			var d := Label.new()
			d.text = "%s\n[%s] %s" % [str(md.get("description", "")), str(md.get("source", "mods")), counts]
			d.autowrap_mode = TextServer.AUTOWRAP_WORD
			d.add_theme_font_size_override("font_size", 11)
			d.add_theme_color_override("font_color", Color("#94a3b8"))
			col.add_child(d)
			var btn_t := Button.new()
			btn_t.text = "ATIVO ✅" if en else "LIGAR MOD"
			_sbtn(btn_t, "#4c1d95" if en else "#1e293b", "#c084fc" if en else "#38bdf8", 11, Vector2(100, 36))
			btn_t.pressed.connect(func(): on_toggle_mod.call(str(mod_id), not en))
			hbox.add_child(btn_t)
