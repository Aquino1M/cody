extends Node

const MAP_SCENE_PATHS := {
	"hospital": "res://scenes/world_hospital.tscn",
	"escola": "res://scenes/world_escola.tscn",
	"tacos": "res://scenes/world_tacos.tscn",
	"metro": "res://scenes/world_metro.tscn",
}
const HUD_SCENE_PATH := "res://scenes/hud.tscn"
const RoomsUI := preload("res://scripts/ui/rooms_ui.gd")
const SdkUI := preload("res://scripts/ui/sdk_ui.gd")
const LobbyDioramaScript := preload("res://scripts/ui/lobby_diorama_3d.gd")
const TacticalIconScript := preload("res://scripts/ui/tactical_icon.gd")
var _map_scene_cache: Dictionary = {}
var _hud_scene_cache: PackedScene = null

const MAP_DOSSIER_META := {
	"hospital": {
		"sector": "SETOR 01 // ALA 935",
		"short": "HOSPITAL ABANDONADO",
		"accent": Color("#22d3ee"),
		"tags": ["CONTENÇÃO BIOLÓGICA", "3 PORTAS • 4 PERKS", "PACK-A-PUNCH"],
	},
	"escola": {
		"sector": "SETOR 02 // CAMPUS",
		"short": "ESCOLA ABANDONADA",
		"accent": Color("#f59e0b"),
		"tags": ["CAMPUS ISOLADO", "2 PORTAS • 4 PERKS", "COMBATE CQB"],
	},
	"tacos": {
		"sector": "SETOR 03 // DEPOT 9",
		"short": "DUSKLINE DEPOT 9",
		"accent": Color("#f59e0b"),
		"tags": ["PÁTIO FERROVIÁRIO", "BARRIS EXPLOSIVOS", "TORRETA SENTINELA"],
	},
	"metro": {
		"sector": "SETOR 04 // SUBSOLO",
		"short": "ESTAÇÃO METRÔ PSX",
		"accent": Color("#38bdf8"),
		"tags": ["100% ABERTO", "TRILHOS & TREM", "SEM PORTAS"],
	},
}

const MENU_SCRIM_SHADER_CODE := """
shader_type canvas_item;
uniform float time_sec = 0.0;
void fragment() {
	vec2 uv = UV;
	float left_grad = smoothstep(0.56, 0.06, uv.x);
	float vig = smoothstep(0.36, 0.96, length((uv - vec2(0.60, 0.48)) * vec2(1.10, 1.30)));
	float scan = sin(uv.y * 540.0 + time_sec * 1.4) * 0.010;
	float grain = (fract(sin(dot(uv + fract(time_sec * 0.13), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.018;
	float alpha = clamp(0.06 + left_grad * 0.78 + vig * 0.24 + scan + grain, 0.04, 0.88);
	COLOR = vec4(0.024, 0.030, 0.044, alpha);
}
"""

const CTA_SHEEN_SHADER_CODE := """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	vec3 top_col = vec3(1.0, 0.42, 0.06);
	vec3 bot_col = vec3(0.76, 0.14, 0.05);
	vec3 col = mix(top_col, bot_col, uv.y);
	float cycle = fract(TIME * 0.32);
	float beam_pos = cycle * 2.4 - 0.5;
	float diag = uv.x + uv.y * 0.35;
	float sheen = smoothstep(0.14, 0.0, abs(diag - beam_pos)) * 0.28;
	float edge = smoothstep(0.06, 0.0, min(uv.y, 1.0 - uv.y)) * 0.14;
	COLOR = vec4(clamp(col + sheen + edge, 0.0, 1.0), COLOR.a);
}
"""

const TITLE_GRADIENT_SHADER_CODE := """
shader_type canvas_item;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 top_c = vec3(1.0, 0.56, 0.14);
	vec3 mid_c = vec3(0.96, 0.25, 0.08);
	vec3 bot_c = vec3(0.72, 0.07, 0.07);
	float t = UV.y;
	vec3 grad = mix(mix(top_c, mid_c, smoothstep(0.15, 0.55, t)), bot_c, smoothstep(0.55, 0.90, t));
	COLOR = vec4(grad, tex.a);
}
"""

@onready var menu_root: Control = %MenuRoot
@onready var lobby_diorama_host: Control = %LobbyDioramaHost
@onready var menu_scrim_overlay: ColorRect = %MenuScrimOverlay
@onready var top_nav_bar: PanelContainer = %TopNavBar
@onready var tab_ops_btn: Button = %TabOpsBtn
@onready var shop_btn: Button = %ShopBtn
@onready var hero_left: VBoxContainer = %HeroLeft
@onready var map_dossier_card: PanelContainer = %MapDossierCard
@onready var sub_title_lbl: Label = %SubTitle
@onready var desc_lbl: Label = %Desc
@onready var map_tags_row: HBoxContainer = %MapTagsRow
@onready var play_btn: Button = %PlayBtn
@onready var bottom_footer: HBoxContainer = %BottomFooter
@onready var controls_btn: Button = %ControlsBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var quit_btn: Button = %QuitBtn
@onready var op_dot: ColorRect = %OpDot
@onready var op_user_lbl: Label = %OpUserLabel
@onready var op_xp_bar_fill: ColorRect = %OpXpBarFill
@onready var build_watermark_lbl: Label = %BuildWatermark
@onready var menu_stats_lbl: Label = %MenuStatsLabel
@onready var shop_overlay: PanelContainer = %ShopOverlay
@onready var shop_title_lbl: Label = %ShopTitleLabel
@onready var shop_wallet_lbl: Label = %ShopWalletLabel
@onready var shop_grid: GridContainer = %ShopGrid
@onready var shop_scroll: ScrollContainer = $ShopOverlay/VBox/Scroll
@onready var crate_inspector_box: VBoxContainer = %CrateInspectorBox
@onready var shop_filter_bar: VBoxContainer = %ShopFilterBar
@onready var tab_crates_btn: Button = %TabCratesBtn
@onready var tab_weapons_btn: Button = %TabWeaponsBtn
@onready var market_btn: Button = %MarketBtn
@onready var inventory_btn: Button = %InventoryBtn
@onready var progress_btn: Button = %ProgressBtn
@onready var server_login_btn: Button = %ServerLoginBtn
@onready var sdk_btn: Button = %SdkBtn
@onready var auth_overlay: PanelContainer = %AuthOverlay
@onready var auth_vbox: VBoxContainer = %AuthVBox
@onready var market_overlay: PanelContainer = %MarketOverlay
@onready var market_vbox: VBoxContainer = %MarketVBox
@onready var progression_overlay: PanelContainer = %ProgressionOverlay
@onready var progression_vbox: VBoxContainer = %ProgressionVBox
@onready var inventory_overlay: PanelContainer = %InventoryOverlay
@onready var inventory_vbox: VBoxContainer = %InventoryVBox
@onready var rooms_overlay: PanelContainer = %RoomsOverlay
@onready var rooms_vbox: VBoxContainer = %RoomsVBox
@onready var sdk_overlay: PanelContainer = %SdkOverlay
@onready var sdk_vbox: VBoxContainer = %SdkVBox

@onready var modal_backdrop: ColorRect = %ModalBackdrop
@onready var controls_overlay: PanelContainer = %ControlsOverlay
@onready var settings_overlay: PanelContainer = %SettingsOverlay
@onready var sens_lbl: Label = %SensLbl
@onready var sens_slider: HSlider = %SensSlider
@onready var fov_lbl: Label = %FovLbl
@onready var fov_slider: HSlider = %FovSlider
@onready var upscale_lbl: Label = %UpscaleLbl
@onready var upscale_slider: HSlider = %UpscaleSlider
@onready var quality_option: OptionButton = %QualityOption
@onready var show_fps_check: CheckButton = %ShowFpsCheck
@onready var motion_blur_check: CheckButton = %MotionBlurCheck
@onready var fxaa_check: CheckButton = %FxaaCheck
@onready var glow_bloom_check: CheckButton = %GlowBloomCheck
@onready var screen_shake_check: CheckButton = %ScreenShakeCheck
@onready var particles_check: CheckButton = %ParticlesCheck
@onready var vol_lbl: Label = %VolLbl
@onready var volume_slider: HSlider = %VolumeSlider
@onready var mute_audio_check: CheckButton = %MuteAudioCheck
@onready var invert_y_check: CheckButton = %InvertYCheck
@onready var pause_overlay: PanelContainer = %PauseOverlay
@onready var gameover_overlay: PanelContainer = %GameOverOverlay
@onready var gameover_stats_lbl: Label = %GameOverStatsLabel
@onready var loading_overlay: PanelContainer = %LoadingOverlay
@onready var loading_status_lbl: Label = %LoadingStatusLabel
@onready var loading_bar: ProgressBar = %LoadingProgressBar

var active_world: Node = null
var active_hud: CanvasLayer = null
var shop_mode: String = "crates" # "crates", "catalog", or "match_armory"
var in_match: bool = false
var _launching_match: bool = false
var _selected_crate_id: String = ""
var _crate_spin: Dictionary = {}
var _shop_catalog_state: Dictionary = {"rarity": "TODAS", "weapon_type": "all", "crate_id": "all", "search": "", "inspect_item": {}}
var _shop_chrome_ready: bool = false
var _shop_coin_pill: PanelContainer = null
var _shop_coin_lbl: Label = null
var _market_state: Dictionary = {"tab": "buy", "cat": "all", "search": "", "min_price": "", "max_price": "", "float_min": "", "float_max": "", "qcode": "", "qcodes": [], "rarities": [], "sort": "recent", "ptab": "all", "notice": "", "notice_err": false, "inspect_item": {}, "confirm_buy_listing": {}}
var _prog_state: Dictionary = {"tab": "pass", "period": "hourly", "selected_tier": 0, "prev_coins": 0, "reveal_skin": {}, "notice": "", "notice_err": false}
var _prog_live_refs: Dictionary = {}
var _inv_state: Dictionary = {"wep_cat": "all", "weapon_id": "pistol", "preview_skin_id": "standard", "skin_owned_only": false, "search": "", "confirm_trade_up": false, "notice": "", "notice_err": false}
var _rooms_state: Dictionary = {"notice": "", "notice_err": false, "draft_name": "", "draft_code": "", "draft_map": "hospital", "draft_private": false, "draft_max_players": 4, "search": "", "map_filter": "all", "hide_unavailable": false, "_creating": false}
var _sdk_state: Dictionary = {"notice": "", "notice_err": false}
var _auth_after_target: String = "market"
var _room_poll_tick: int = 0
var _room_poll_busy: bool = false
var _last_lobby_sig: String = ""
var _inspect_return_to: String = "inventory"
var _modal_backdrop_active: bool = false
var _auth_cb_ref: Callable
var _tick_cb_ref: Callable
var _pre_match_best_round: int = 0
var inspector_3d: WeaponInspector3D = null
var _lobby_diorama: LobbyDioramaScript = null
var _map_card_refs: Dictionary = {}
var _market_tab_icon: TacticalIconScript = null
var _progress_tab_icon: TacticalIconScript = null
var _coop_tab_icon: TacticalIconScript = null
var _solo_mode_btn: Button = null
var _online_mode_btn: Button = null
var _online_mode_icon: TacticalIconScript = null
var _was_mouse_captured: bool = false
var _pointer_lock_banner: PanelContainer = null
var _auth_mode: String = "login"
var _cta_pulse_tween: Tween = null
var _menu_entrance_tween: Tween = null
var _map_select_silent: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("[CODY_ZOMBIES_BOOT] platform=%s renderer=%s quality=%d scale=%.2f log=%s" % [
		OS.get_name(),
		RenderingServer.get_current_rendering_method(),
		int(GameData.save_data.get("graphics_quality", 0)),
		float(GameData.save_data.get("render_scale", 0.60)),
		ProjectSettings.globalize_path("user://logs/cody_zombies.log")
	])
	if quality_option.item_count == 0:
		quality_option.add_item("Baixo (Máximo FPS)", 0)
		quality_option.add_item("Médio (Equilibrado)", 1)
		quality_option.add_item("Alto (Qualidade)", 2)
	_sync_settings_widgets()
	apply_graphics_and_audio_settings()
	sens_slider.value_changed.connect(func(_v: float): _update_settings_labels())
	fov_slider.value_changed.connect(func(_v: float): _update_settings_labels())
	upscale_slider.value_changed.connect(func(v: float):
		_update_settings_labels()
		var vp := get_viewport()
		if vp:
			vp.scaling_3d_scale = clampf(v / 100.0, 0.50, 1.0)
	)
	volume_slider.value_changed.connect(func(v: float):
		_update_settings_labels()
		AudioSynth.set_master_volume(0.0 if mute_audio_check.button_pressed else v / 100.0)
	)
	mute_audio_check.toggled.connect(func(on: bool):
		AudioSynth.set_master_volume(0.0 if on else float(volume_slider.value) / 100.0)
	)
	get_node("%ResetSettingsBtn").pressed.connect(_on_reset_settings_pressed)
	get_node("%CancelSettingsBtn").pressed.connect(_on_cancel_settings_pressed)
	get_node("%PauseControlsBtn").pressed.connect(_on_controls_pressed)
	get_node("%PauseSettingsBtn").pressed.connect(_on_settings_pressed)
	get_node("%GameOverShopBtn").pressed.connect(func():
		_show_main_menu()
		_on_shop_pressed()
	)
	get_node("%GameOverProgBtn").pressed.connect(func():
		_show_main_menu()
		_on_progression_pressed()
	)
	if tab_crates_btn:
		tab_crates_btn.pressed.connect(_on_tab_crates_pressed)
	if market_btn:
		market_btn.pressed.connect(_on_market_pressed)
	if inventory_btn:
		inventory_btn.pressed.connect(_on_inventory_pressed)
	if progress_btn:
		progress_btn.pressed.connect(_on_progression_pressed)
	if server_login_btn:
		server_login_btn.pressed.connect(_on_server_login_pressed)
	if sdk_btn:
		sdk_btn.pressed.connect(_on_sdk_pressed)
	_auth_cb_ref = func(_ok: bool): _refresh_account_badges()
	MarketService.auth_changed.connect(_auth_cb_ref)
	_tick_cb_ref = func():
		if progression_overlay.visible:
			ProgressionUI.tick_live_labels(_prog_live_refs)
		if rooms_overlay.visible and not _room_poll_busy:
			_room_poll_tick += 1
			if NetService.is_in_room():
				var room_poll_interval := 15 if NetService._ws_joined else 6
				if _room_poll_tick >= room_poll_interval:
					_room_poll_tick = 0
					_room_poll_busy = true
					await NetService.poll_current_room()
					_room_poll_busy = false
					if rooms_overlay.visible:
						var cur_sig := JSON.stringify(NetService.current_room)
						if cur_sig != _last_lobby_sig:
							_last_lobby_sig = cur_sig
							_render_rooms()
			elif not NetService.is_in_room() and _room_poll_tick >= 7:
				_room_poll_tick = 0
				_room_poll_busy = true
				await NetService.fetch_rooms()
				_room_poll_busy = false
				if rooms_overlay.visible and not NetService.is_in_room():
					RoomsUI.rebuild_room_rows(
						_rooms_state,
						_rooms_state.get("_join_cb", _on_rooms_join),
						_rooms_state.get("_quick_create_cb", Callable()),
						_rooms_state.get("_refresh_cb", _on_rooms_refresh)
					)
	ProgressionService.tick_1s.connect(_tick_cb_ref)
	NetService.match_start_requested.connect(_on_net_match_start_requested)
	NetService.lobby_member_event.connect(_on_lobby_member_event)
	NetService.room_changed.connect(func(_r: Dictionary):
		if rooms_overlay.visible:
			var cur_sig := JSON.stringify(NetService.current_room)
			if cur_sig != _last_lobby_sig:
				_last_lobby_sig = cur_sig
				_render_rooms()
	)
	_init_aaa_main_menu()
	_select_map(GameData.selected_map_id)
	_map_select_silent = false
	_show_main_menu()

func _exit_tree() -> void:
	var st_ctrl = _inv_state.get("_stage_ctrl", null)
	if st_ctrl != null and is_instance_valid(st_ctrl) and (st_ctrl as Node).get_parent() == null:
		(st_ctrl as Node).queue_free()
	var bp_st = _prog_state.get("_bp_stage", null)
	if bp_st != null and is_instance_valid(bp_st) and (bp_st as Node).get_parent() == null:
		(bp_st as Node).queue_free()
	if NetService.is_in_room():
		NetService.leave_room()
	_clear_rooms_ui_refs()
	if _auth_cb_ref.is_valid() and MarketService.auth_changed.is_connected(_auth_cb_ref):
		MarketService.auth_changed.disconnect(_auth_cb_ref)
	if _tick_cb_ref.is_valid() and ProgressionService.tick_1s.is_connected(_tick_cb_ref):
		ProgressionService.tick_1s.disconnect(_tick_cb_ref)
	AudioSynth.play_menu_ambient(false)
	load("res://scripts/fps_player.gd").clear_static_caches()
	load("res://scripts/zombie.gd").clear_static_caches()
	load("res://scripts/maps/zombie_map_base.gd").clear_static_caches()
	load("res://scripts/world_hospital.gd").clear_static_caches()
	CrateStoreUI.clear_static_caches()

func _ensure_inspector() -> WeaponInspector3D:
	if inspector_3d != null and is_instance_valid(inspector_3d):
		return inspector_3d
	inspector_3d = WeaponInspector3D.new()
	inspector_3d.visible = false
	add_child(inspector_3d)
	inspector_3d.closed.connect(_on_inspect_closed)
	inspector_3d.skin_equipped.connect(func(wid: String, sid: String, global_mode: bool):
		AudioSynth.play_weapon_equip()
		GameData.set_equipped_loadout(wid, sid, not global_mode)
		if global_mode:
			GameData.write_save()
		var msg := ("Skin %s equipada globalmente!" % str(GameData.get_skin_bonuses(sid)["name"])) if global_mode else ("Equipado: %s (%s)!" % [str(GameData.WEAPONS[wid]["name"]), str(GameData.get_skin_bonuses(sid)["name"])])
		_inv_state["weapon_id"] = wid
		_inv_state["preview_skin_id"] = sid
		_inv_state["notice"] = msg
		_inv_state["notice_err"] = false
		_inv_state["_equip_flash"] = true
		if is_instance_valid(_lobby_diorama):
			_lobby_diorama.refresh_equipped_weapon(wid)
		if inventory_overlay.visible:
			_render_inventory()
	)
	return inspector_3d

func _can_capture_gameplay_mouse() -> bool:
	var def_open: bool = is_instance_valid(active_hud) and active_hud.get("_defense_wheel_open") == true
	return in_match and not _launching_match and not get_tree().paused \
		and not pause_overlay.visible and not gameover_overlay.visible \
		and not shop_overlay.visible and not settings_overlay.visible \
		and not controls_overlay.visible and not loading_overlay.visible \
		and not def_open

func _ensure_pointer_lock_banner() -> void:
	if is_instance_valid(_pointer_lock_banner):
		return
	var p := PanelContainer.new()
	p.name = "PointerLockBanner"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.16
	p.anchor_bottom = 0.16
	p.offset_left = -260.0
	p.offset_right = 260.0
	p.offset_top = 0.0
	p.offset_bottom = 42.0
	p.z_index = 90
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.88)
	sb.border_color = Color("#FF6A00")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = "CLIQUE NA TELA PARA TRAVAR E ESCONDER O MOUSE  •  ESC PARA PAUSAR"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(lbl)
	p.visible = false
	add_child(p)
	_pointer_lock_banner = p

func _input(event: InputEvent) -> void:
	if _can_capture_gameplay_mouse() and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _can_capture_gameplay_mouse() and DisplayServer.get_name() != "headless":
		var captured := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		if OS.has_feature("web") and _was_mouse_captured and not captured:
			_was_mouse_captured = false
			if is_instance_valid(_pointer_lock_banner):
				_pointer_lock_banner.visible = false
			_open_pause()
			return
		_was_mouse_captured = captured
		_ensure_pointer_lock_banner()
		if is_instance_valid(_pointer_lock_banner):
			_pointer_lock_banner.visible = not captured
	else:
		_was_mouse_captured = false
		if is_instance_valid(_pointer_lock_banner):
			_pointer_lock_banner.visible = false
	if is_instance_valid(menu_scrim_overlay) and menu_root.visible and menu_scrim_overlay.material is ShaderMaterial:
		(menu_scrim_overlay.material as ShaderMaterial).set_shader_parameter("time_sec", Time.get_ticks_msec() * 0.001)
	if bool(_crate_spin.get("active", false)):
		_crate_spin["elapsed"] = float(_crate_spin["elapsed"]) + delta
		var dur := float(_crate_spin.get("duration", 4.5))
		var t := clampf(float(_crate_spin["elapsed"]) / dur, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 4.2)
		var clip_ref = _crate_spin.get("clip_ref", null)
		var strip_ref = _crate_spin.get("strip_ref", null)
		var clip_w := float(clip_ref.size.x) if is_instance_valid(clip_ref) and clip_ref.size.x > 40.0 else 680.0
		var target_x := clip_w * 0.5 - float(_crate_spin.get("win_center_x", 4482.0))
		var cur_x := lerpf(0.0, target_x, ease_t)
		_crate_spin["offset_x"] = cur_x
		if is_instance_valid(strip_ref):
			strip_ref.position.x = cur_x
		var tick_idx := int(floor((-cur_x + clip_w * 0.5) / 130.0))
		if tick_idx != int(_crate_spin.get("last_tick_idx", -999)):
			_crate_spin["last_tick_idx"] = tick_idx
			AudioSynth.play_crate_tick()
		if t >= 1.0:
			_finish_crate_spin()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if in_match and not get_tree().paused and not pause_overlay.visible and not gameover_overlay.visible and not shop_overlay.visible:
			_open_pause()

func _unhandled_input(event: InputEvent) -> void:
	if inventory_overlay.visible and not (inspector_3d != null and is_instance_valid(inspector_3d) and inspector_3d.visible):
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).keycode
			if k == KEY_ESCAPE:
				_on_inventory_close()
				get_viewport().set_input_as_handled()
				return
			var fo := get_viewport().gui_get_focus_owner()
			if not (fo is LineEdit or fo is TextEdit):
				if k == KEY_E:
					_on_inv_equip_current()
					get_viewport().set_input_as_handled()
					return
				elif k == KEY_R:
					var st_ctrl = _inv_state.get("_stage_ctrl", null)
					if is_instance_valid(st_ctrl):
						AudioSynth.play_ui_tab()
						st_ctrl.reset_camera()
						get_viewport().set_input_as_handled()
						return
	if shop_overlay.visible and event is InputEventKey and event.pressed and not event.echo:
		var ks := (event as InputEventKey).keycode
		var f_own := get_viewport().gui_get_focus_owner()
		var typing := (f_own is LineEdit or f_own is TextEdit)
		var cat_insp: Dictionary = _shop_catalog_state.get("inspect_item", {})
		if not cat_insp.is_empty():
			if ks == KEY_ESCAPE:
				_on_shop_catalog_close_inspect()
				get_viewport().set_input_as_handled()
				return
			elif ks == KEY_E and not typing:
				var sid_i := str(cat_insp.get("skin_id", ""))
				if bool(GameData.save_data["owned_skins"].get(sid_i, false)):
					_on_shop_catalog_equip(str(cat_insp.get("weapon_id", "")), sid_i)
					get_viewport().set_input_as_handled()
					return
		elif shop_mode == "crates" and _selected_crate_id != "" and not typing:
			if ks == KEY_SPACE and bool(_crate_spin.get("active", false)):
				_on_skip_crate_spin()
				get_viewport().set_input_as_handled()
				return
			elif ks == KEY_E and _crate_spin.has("last_result"):
				var w_drop: Dictionary = _crate_spin["last_result"].get("winner", {})
				if not w_drop.is_empty():
					_on_equip_won_drop(str(w_drop.get("weapon_id", "")), str(w_drop.get("skin_id", "")))
					get_viewport().set_input_as_handled()
					return
	if progression_overlay.visible and event is InputEventKey and event.pressed and not event.echo:
		var kp := (event as InputEventKey).keycode
		if kp == KEY_E and str(_prog_state.get("tab", "pass")) == "pass" and (_prog_state.get("reveal_skin", {}) as Dictionary).is_empty():
			var sel_t := int(_prog_state.get("selected_tier", 0))
			if sel_t >= 1 and sel_t <= ProgressionService.BATTLE_PASS_TIERS.size():
				var p_cur := ProgressionService.ensure_initialized()
				var bp_cl: Array = p_cur.get("bp_claimed", [])
				if ProgressionService.get_bp_level() >= sel_t and not bp_cl.has(sel_t):
					_on_prog_claim_bp(sel_t)
					get_viewport().set_input_as_handled()
					return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1 and menu_root.visible and not controls_overlay.visible and not settings_overlay.visible:
		_on_controls_pressed()
		return
	if not (event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)):
		return
	if inspector_3d != null and is_instance_valid(inspector_3d) and inspector_3d.visible:
		return
	if settings_overlay.visible:
		_on_cancel_settings_pressed()
	elif controls_overlay.visible:
		_on_close_controls_pressed()
	elif shop_overlay.visible:
		_on_close_shop_pressed()
		if not (_shop_catalog_state.get("inspect_item", {}) as Dictionary).is_empty():
			_on_shop_catalog_close_inspect()
		elif shop_mode == "crates" and _selected_crate_id != "" and not bool(_crate_spin.get("active", false)):
			_on_back_from_crate()
		else:
			_on_close_shop_pressed()
	elif market_overlay.visible:
		if not (_market_state.get("confirm_buy_listing", {}) as Dictionary).is_empty():
			_market_state["confirm_buy_listing"] = {}
			_render_market()
		elif not (_market_state.get("inspect_item", {}) as Dictionary).is_empty():
			_market_state["inspect_item"] = {}
			_render_market()
		else:
			_on_market_close()
	elif auth_overlay.visible:
		_on_auth_close()
	elif progression_overlay.visible:
		if not (_prog_state.get("reveal_skin", {}) as Dictionary).is_empty():
			_on_prog_dismiss_reveal()
		else:
			_on_progression_close()
	elif inventory_overlay.visible:
		_on_inventory_close()
	elif rooms_overlay.visible:
		_on_rooms_close()
	elif sdk_overlay.visible:
		_on_sdk_close()
	elif in_match and not gameover_overlay.visible:
		if is_instance_valid(active_hud) and active_hud.get("_defense_wheel_open") == true:
			active_hud._toggle_defense_wheel()
			return
		if is_instance_valid(active_world) and active_world.has_method("is_placing_defense") and active_world.is_placing_defense():
			active_world.cancel_defense_placement()
			return
		if pause_overlay.visible:
			_on_resume_pressed()
		else:
			_open_pause()

func _clear_crate_inspector() -> void:
	if is_instance_valid(crate_inspector_box):
		for c in crate_inspector_box.get_children():
			crate_inspector_box.remove_child(c)
			c.queue_free()

func _init_aaa_main_menu() -> void:
	# 1. Real-time 3D Tactical Bunker Diorama behind UI
	if is_instance_valid(lobby_diorama_host):
		_lobby_diorama = LobbyDioramaScript.new()
		lobby_diorama_host.add_child(_lobby_diorama)
	if is_instance_valid(top_nav_bar):
		top_nav_bar.clip_contents = true

	# 2. Atmospheric Scrim + Gradient Vignette + Scanlines Shader
	if is_instance_valid(menu_scrim_overlay):
		var sh := Shader.new()
		sh.code = MENU_SCRIM_SHADER_CODE
		var sm := ShaderMaterial.new()
		sm.shader = sh
		menu_scrim_overlay.material = sm

	# 3. Title Header Tally Marks Watermark behind COD ZOMBIES + Gradient Title Shader
	var tz := get_node_or_null("%TitleZombies") as Label
	if tz != null:
		var t_sh := Shader.new()
		t_sh.code = TITLE_GRADIENT_SHADER_CODE
		var t_mat := ShaderMaterial.new()
		t_mat.shader = t_sh
		tz.material = t_mat
	var th := get_node_or_null("MenuRoot/HeroLeft/TitleHeader") as Control
	if th != null:
		var wm := TacticalIconScript.new()
		wm.setup("tally_watermark", Color("#C81E1E"), Color("#FF5500"), Vector2(88, 44), 2.2)
		wm.anchor_left = 1.0
		wm.anchor_right = 1.0
		wm.offset_left = -92.0
		wm.offset_top = 4.0
		wm.offset_right = -4.0
		wm.offset_bottom = 48.0
		wm.modulate = Color(1.0, 1.0, 1.0, 0.30)
		wm.z_index = 0
		th.add_child(wm)
		th.move_child(wm, 0)

	# 4. Brand Geometric Emblem
	var brand_row := get_node_or_null("MenuRoot/TopNavBar/NavHBox/BrandRow") as HBoxContainer
	if brand_row != null:
		var b_ico := TacticalIconScript.new()
		b_ico.setup("skull", Color("#F4F6F9"), Color("#FF6A00"), Vector2(22, 22), 1.8)
		brand_row.add_child(b_ico)
		brand_row.move_child(b_ico, 0)

	# 5. Top Navigation Tabs: Crisp Vector Icons + CoD Active Indicator + Hover Tween
	_style_nav_tab(tab_ops_btn, "play", true)
	_style_nav_tab(inventory_btn, "inventory", false)
	_style_nav_tab(shop_btn, "crate", false)
	_market_tab_icon = _style_nav_tab(market_btn, "lock", false)
	_progress_tab_icon = _style_nav_tab(progress_btn, "lock", false)
	_coop_tab_icon = _style_nav_tab(server_login_btn, "coop", false)
	_style_nav_tab(sdk_btn, "sdk", false)

	# Operator Card Octagonal Coin Token
	var op_hbox := get_node_or_null("MenuRoot/TopNavBar/NavHBox/OperatorCard/OpHBox") as HBoxContainer
	if op_hbox != null and is_instance_valid(menu_stats_lbl):
		var coin_ico := TacticalIconScript.new()
		coin_ico.setup("coin", Color("#FACC15"), Color("#FF8800"), Vector2(16, 16), 1.6)
		op_hbox.add_child(coin_ico)
		var lbl_idx := menu_stats_lbl.get_index()
		op_hbox.move_child(coin_ico, lbl_idx)

	# 6. Stylize 2x2 Visual Map Cards
	var map_btn_paths := {
		"hospital": "MenuRoot/HeroLeft/MapSelectorHBox/MapHospitalBtn",
		"escola": "MenuRoot/HeroLeft/MapSelectorHBox/MapEscolaBtn",
		"tacos": "MenuRoot/HeroLeft/MapSelectorHBox/MapTacosBtn",
		"metro": "MenuRoot/HeroLeft/MapSelectorHBox/MapMetroBtn",
	}
	for mid in map_btn_paths.keys():
		var btn := get_node_or_null(str(map_btn_paths[mid])) as Button
		if btn == null:
			continue
		var meta: Dictionary = MAP_DOSSIER_META[mid]
		var acc: Color = meta["accent"]
		btn.text = "%s\n%s" % [str(meta["sector"]), str(meta["short"])]
		var sb_n := StyleBoxFlat.new()
		sb_n.bg_color = Color(0.048, 0.060, 0.082, 0.78)
		sb_n.border_color = Color(1.0, 1.0, 1.0, 0.14)
		sb_n.set_border_width_all(1)
		sb_n.border_width_left = 3
		sb_n.set_corner_radius_all(2)
		sb_n.set_content_margin_all(10)
		sb_n.content_margin_right = 26.0
		btn.add_theme_stylebox_override("normal", sb_n)

		var chev := TacticalIconScript.new()
		chev.setup("chevron_r", acc, acc, Vector2(14, 14), 2.0)
		chev.anchor_left = 1.0
		chev.anchor_right = 1.0
		chev.anchor_top = 0.5
		chev.anchor_bottom = 0.5
		chev.offset_left = -22.0
		chev.offset_top = -7.0
		chev.offset_right = -8.0
		chev.offset_bottom = 7.0
		chev.visible = false
		btn.add_child(chev)

		var sw := ColorRect.new()
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.color = acc
		sw.anchor_right = 1.0
		sw.offset_bottom = 2.0
		btn.add_child(sw)

		_map_card_refs[mid] = {"btn": btn, "sb": sb_n, "chev": chev, "sw": sw, "accent": acc}
		_bind_aaa_hover(btn, Vector2(4.0, 0.0), 1.015, false)

	# 7. Primary Play CTA with Fiery Metallic Sheen Shader + Vector Play Icon + Subtle Border Pulse
	if is_instance_valid(play_btn):
		play_btn.add_theme_color_override("font_color", Color.WHITE)
		play_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		play_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		play_btn.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.80))
		play_btn.add_theme_constant_override("shadow_offset_x", 1)
		play_btn.add_theme_constant_override("shadow_offset_y", 2)
		var cta_bg := ColorRect.new()
		cta_bg.name = "CtaSheenBg"
		cta_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cta_bg.show_behind_parent = true
		cta_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		var cta_sh := Shader.new()
		cta_sh.code = CTA_SHEEN_SHADER_CODE
		var cta_mat := ShaderMaterial.new()
		cta_mat.shader = cta_sh
		cta_bg.material = cta_mat
		play_btn.clip_contents = true
		play_btn.add_child(cta_bg)
		play_btn.move_child(cta_bg, 0)
		_attach_btn_icon(play_btn, "play", Color.WHITE, Color("#FFE0B2"), Vector2(16, 16), 12.0)
		_bind_aaa_hover(play_btn, Vector2.ZERO, 1.02, true)
		var sb_p := play_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb_p != null and DisplayServer.get_name() != "headless":
			var sb_dup := sb_p.duplicate() as StyleBoxFlat
			sb_dup.bg_color = Color(0.95, 0.35, 0.04, 0.12)
			play_btn.add_theme_stylebox_override("normal", sb_dup)
			var hover_sb := sb_dup.duplicate() as StyleBoxFlat
			hover_sb.border_color = Color(1.0, 0.88, 0.60, 1.0)
			play_btn.add_theme_stylebox_override("hover", hover_sb)
			_cta_pulse_tween = create_tween().set_loops()
			_cta_pulse_tween.tween_property(sb_dup, "border_color", Color(1.0, 0.78, 0.40, 1.0), 1.1).set_trans(Tween.TRANS_SINE)
			_cta_pulse_tween.tween_property(sb_dup, "border_color", Color(1.0, 0.42, 0.05, 0.78), 1.1).set_trans(Tween.TRANS_SINE)

	# 7b. Quick Mode Selector Row (MODO SOLO vs MULTIPLAYER ONLINE) directly below INICIAR OPERAÇÃO
	var hero_left := get_node_or_null("MenuRoot/HeroLeft") as VBoxContainer
	if hero_left != null and is_instance_valid(play_btn) and hero_left.get_node_or_null("ModeSelectorHBox") == null:
		var mode_hb := HBoxContainer.new()
		mode_hb.name = "ModeSelectorHBox"
		mode_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_hb.add_theme_constant_override("separation", 10)
		hero_left.add_child(mode_hb)
		hero_left.move_child(mode_hb, play_btn.get_index() + 1)

		_solo_mode_btn = Button.new()
		_solo_mode_btn.name = "SoloModeBtn"
		_solo_mode_btn.text = "MODO SOLO"
		_solo_mode_btn.tooltip_text = "Jogar solo/offline imediatamente sem precisar de login."
		_solo_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_solo_mode_btn.custom_minimum_size = Vector2(0, 44)
		_solo_mode_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_solo_mode_btn.add_theme_font_size_override("font_size", 13)
		var sb_solo := StyleBoxFlat.new()
		sb_solo.bg_color = Color(0.055, 0.068, 0.095, 0.86)
		sb_solo.border_color = Color("#FF7A1A")
		sb_solo.set_border_width_all(1)
		sb_solo.border_width_left = 3
		sb_solo.set_corner_radius_all(3)
		sb_solo.set_content_margin_all(10)
		var sb_solo_h := sb_solo.duplicate() as StyleBoxFlat
		sb_solo_h.bg_color = Color(0.14, 0.09, 0.05, 0.92)
		sb_solo_h.border_color = Color("#FFA94D")
		_solo_mode_btn.add_theme_stylebox_override("normal", sb_solo)
		_solo_mode_btn.add_theme_stylebox_override("hover", sb_solo_h)
		_solo_mode_btn.add_theme_stylebox_override("pressed", sb_solo_h)
		_solo_mode_btn.add_theme_color_override("font_color", Color("#F8FAFC"))
		_solo_mode_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		_attach_btn_icon(_solo_mode_btn, "play", Color("#FF8A00"), Color("#FDE68A"), Vector2(14, 14), 10.0)
		_solo_mode_btn.pressed.connect(_on_play_pressed)
		mode_hb.add_child(_solo_mode_btn)
		_bind_aaa_hover(_solo_mode_btn, Vector2(0.0, -2.0), 1.018, false)

		_online_mode_btn = Button.new()
		_online_mode_btn.name = "OnlineModeBtn"
		_online_mode_btn.text = "MULTIPLAYER ONLINE"
		_online_mode_btn.tooltip_text = "Conta obrigatória (LOBBY 01 SERVIDOR): Co-op Online, Mercado P2P e Passe de Batalha."
		_online_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_online_mode_btn.custom_minimum_size = Vector2(0, 44)
		_online_mode_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_online_mode_btn.add_theme_font_size_override("font_size", 13)
		var sb_on := StyleBoxFlat.new()
		sb_on.bg_color = Color(0.045, 0.075, 0.115, 0.88)
		sb_on.border_color = Color("#38BDF8")
		sb_on.set_border_width_all(1)
		sb_on.border_width_left = 3
		sb_on.set_corner_radius_all(3)
		sb_on.set_content_margin_all(10)
		var sb_on_h := sb_on.duplicate() as StyleBoxFlat
		sb_on_h.bg_color = Color(0.07, 0.14, 0.22, 0.94)
		sb_on_h.border_color = Color("#7DD3FC")
		_online_mode_btn.add_theme_stylebox_override("normal", sb_on)
		_online_mode_btn.add_theme_stylebox_override("hover", sb_on_h)
		_online_mode_btn.add_theme_stylebox_override("pressed", sb_on_h)
		_online_mode_btn.add_theme_color_override("font_color", Color("#E0F2FE"))
		_online_mode_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		_online_mode_icon = _attach_btn_icon(_online_mode_btn, "coop", Color("#38BDF8"), Color("#22C55E"), Vector2(15, 15), 10.0)
		_online_mode_btn.pressed.connect(_on_server_login_pressed)
		mode_hb.add_child(_online_mode_btn)
		_bind_aaa_hover(_online_mode_btn, Vector2(0.0, -2.0), 1.018, false)

	# 8. Footer Utility Buttons
	_attach_btn_icon(controls_btn, "controls", Color("#E2E8F0"), Color("#FF6A00"), Vector2(15, 15))
	_attach_btn_icon(settings_btn, "settings", Color("#E2E8F0"), Color("#FF6A00"), Vector2(15, 15))
	_attach_btn_icon(quit_btn, "quit", Color("#F87171"), Color("#EF4444"), Vector2(14, 14))
	_bind_aaa_hover(controls_btn, Vector2(0.0, -2.0), 1.02, false)
	_bind_aaa_hover(settings_btn, Vector2(0.0, -2.0), 1.02, false)
	_bind_aaa_hover(quit_btn, Vector2(0.0, -2.0), 1.02, false)

func _style_nav_tab(btn: Button, icon_kind: String, is_active: bool) -> TacticalIconScript:
	if btn == null:
		return null
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(1.0, 0.42, 0.0, 0.11) if is_active else Color(0.06, 0.075, 0.10, 0.0)
	sb_n.border_color = Color("#FF6A00") if is_active else Color(1, 1, 1, 0.0)
	sb_n.border_width_bottom = 2
	sb_n.set_content_margin_all(5)
	sb_n.content_margin_left = 22.0
	sb_n.content_margin_right = 7.0
	btn.add_theme_stylebox_override("normal", sb_n)
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(1.0, 0.42, 0.0, 0.16)
	sb_h.border_color = Color(1.0, 0.55, 0.15, 0.85)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_color_override("font_color", Color.WHITE if is_active else Color("#B4C0D0"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	var ico: TacticalIconScript = _attach_btn_icon(btn, icon_kind, Color.WHITE if is_active else Color("#C8D2E0"), Color("#FF6A00"), Vector2(12, 12), 6.0)
	_bind_aaa_hover(btn, Vector2.ZERO, 1.03, false, true)
	return ico

func _attach_btn_icon(btn: Button, icon_kind: String, col: Color, acc: Color, sz: Vector2 = Vector2(15, 15), pad_x: float = 8.0) -> TacticalIconScript:
	if btn == null:
		return null
	var min_left := pad_x + sz.x + 8.0
	for state_name in ["normal", "hover", "pressed"]:
		var st := btn.get_theme_stylebox(state_name)
		if st is StyleBoxFlat and (st as StyleBoxFlat).content_margin_left < min_left:
			var dup := (st as StyleBoxFlat).duplicate() as StyleBoxFlat
			dup.content_margin_left = min_left
			btn.add_theme_stylebox_override(state_name, dup)
	var ico := TacticalIconScript.new()
	ico.setup(icon_kind, col, acc, sz, 1.7)
	ico.anchor_left = 0.0
	ico.anchor_top = 0.5
	ico.anchor_bottom = 0.5
	ico.offset_left = pad_x
	ico.offset_top = -sz.y * 0.5
	ico.offset_right = pad_x + sz.x
	ico.offset_bottom = sz.y * 0.5
	btn.add_child(ico)
	return ico

func _bind_aaa_hover(btn: Button, nudge: Vector2, scale_to: float, is_primary: bool, is_tab: bool = false) -> void:
	if btn == null:
		return
	btn.resized.connect(func(): btn.pivot_offset = btn.size * 0.5)
	btn.mouse_entered.connect(func():
		AudioSynth.play_ui_hover()
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2.ONE * scale_to, 0.14)
		if nudge != Vector2.ZERO:
			tw.tween_property(btn, "modulate", Color(1.14, 1.10, 1.06, 1.0), 0.14)
	)
	btn.mouse_exited.connect(func():
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.16)
		tw.tween_property(btn, "modulate", Color.WHITE, 0.16)
	)
	btn.pressed.connect(func():
		if is_primary:
			AudioSynth.play_ui_confirm()
		elif is_tab:
			AudioSynth.play_ui_tab()
		else:
			AudioSynth.play_ui_hover()
	)

func _set_menu_active(active: bool) -> void:
	if is_instance_valid(menu_root):
		menu_root.visible = active
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.set_active(active)
	AudioSynth.play_menu_ambient(active)

func _play_menu_entrance() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _menu_entrance_tween != null and _menu_entrance_tween.is_running():
		_menu_entrance_tween.kill()
	var blocks: Array[Control] = []
	for cand in [top_nav_bar, get_node_or_null("MenuRoot/HeroLeft/TitleHeader"), map_dossier_card, get_node_or_null("MenuRoot/HeroLeft/MapSelectorHBox"), play_btn, bottom_footer]:
		if is_instance_valid(cand):
			blocks.append(cand as Control)
	_menu_entrance_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in blocks.size():
		var b := blocks[i]
		b.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_menu_entrance_tween.tween_property(b, "modulate:a", 1.0, 0.34).set_delay(float(i) * 0.05)

func _show_main_menu() -> void:
	GameData.flush_save()
	var was_in_match := in_match or is_instance_valid(active_world)
	in_match = false
	if was_in_match and NetService.is_in_room():
		NetService.leave_room()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_clear_crate_inspector()
	if is_instance_valid(active_world):
		active_world.queue_free()
		active_world = null
	if is_instance_valid(active_hud):
		active_hud.queue_free()
		active_hud = null
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	progression_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = false
	sdk_overlay.visible = false
	if inspector_3d != null and is_instance_valid(inspector_3d):
		inspector_3d.visible = false
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	pause_overlay.visible = false
	gameover_overlay.visible = false
	_set_menu_active(true)
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.set_map_theme(GameData.selected_map_id)
		_lobby_diorama.refresh_equipped_weapon()
	_refresh_account_badges()
	var lvl := int(GameData.save_data["level"])
	var xp := int(GameData.save_data.get("xp", 0))
	var xp_target := maxi(1, 100 + lvl * 50)
	if is_instance_valid(op_xp_bar_fill):
		op_xp_bar_fill.offset_right = clampf(64.0 * (float(xp) / float(xp_target)), 4.0, 64.0)
	menu_stats_lbl.text = "%d MOEDAS  •  R%d  •  NV %d" % [
		int(GameData.save_data["coins"]),
		int(GameData.save_data["best_round"]),
		lvl,
	]
	_refresh_lobby_bp_widget()
	_play_menu_entrance()

func _on_play_pressed() -> void:
	if _launching_match:
		return
	_launching_match = true
	AudioSynth.play_ui_confirm()
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	progression_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = false
	sdk_overlay.visible = false
	if inspector_3d != null and is_instance_valid(inspector_3d):
		inspector_3d.visible = false
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	pause_overlay.visible = false
	gameover_overlay.visible = false
	loading_overlay.visible = true
	loading_bar.value = 18.0
	var map_cfg: Dictionary = GameData.MAPS.get(GameData.selected_map_id, GameData.MAPS["hospital"])
	loading_status_lbl.text = "Carregando %s..." % str(map_cfg["name"])
	var ltitle := get_node_or_null("LoadingOverlay/CenterVBox/LoadingTitle") as Label
	if ltitle:
		ltitle.text = str(map_cfg["name"])
	_ensure_loading_warzone_briefing()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	await get_tree().process_frame

	var scene_path := str(MAP_SCENE_PATHS.get(GameData.selected_map_id, map_cfg.get("scene", "res://scenes/world_hospital.tscn")))
	if OS.has_feature("web") and _map_scene_cache.size() > 0 and not _map_scene_cache.has(GameData.selected_map_id):
		_map_scene_cache.clear()
	var map_scene: PackedScene = _map_scene_cache.get(GameData.selected_map_id, null)
	if map_scene == null and OS.has_feature("web") and ResourceLoader.load_threaded_get_status(scene_path) == ResourceLoader.THREAD_LOAD_LOADED:
		map_scene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
		if map_scene != null:
			_map_scene_cache[GameData.selected_map_id] = map_scene
	if map_scene == null:
		if OS.has_feature("web") or DisplayServer.get_name() == "headless":
			# Single-threaded Web / headless: yield before and after load so browser stays responsive
			loading_bar.value = 34.0
			loading_status_lbl.text = "Carregando cenário %s..." % str(map_cfg["name"])
			await get_tree().process_frame
			map_scene = ResourceLoader.load(scene_path) as PackedScene
		else:
			var req_err := ResourceLoader.load_threaded_request(scene_path)
			if req_err == OK:
				var prog := []
				while true:
					var st := ResourceLoader.load_threaded_get_status(scene_path, prog)
					if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
						var p_val := float(prog[0]) if not prog.is_empty() else 0.5
						loading_bar.value = lerpf(20.0, 56.0, clampf(p_val, 0.0, 1.0))
						await get_tree().process_frame
					elif st == ResourceLoader.THREAD_LOAD_LOADED:
						map_scene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
						break
					else:
						map_scene = ResourceLoader.load(scene_path) as PackedScene
						break
			else:
				map_scene = ResourceLoader.load(scene_path) as PackedScene
		if map_scene != null and not OS.has_feature("web"):
			_map_scene_cache[GameData.selected_map_id] = map_scene
	if map_scene == null:
		loading_overlay.visible = false
		_launching_match = false
		_show_main_menu()
		return
	_pre_match_best_round = int(GameData.save_data["best_round"])
	loading_bar.value = 60.0
	loading_status_lbl.text = "Montando geometria e iluminação..."
	await get_tree().process_frame
	active_world = map_scene.instantiate()
	add_child(active_world)
	loading_bar.value = 78.0
	loading_status_lbl.text = "Preparando armas 3D, skins e zumbis..."
	await get_tree().process_frame

	if _hud_scene_cache == null:
		_hud_scene_cache = ResourceLoader.load(HUD_SCENE_PATH) as PackedScene
	active_hud = _hud_scene_cache.instantiate()
	add_child(active_hud)
	var player: Node = active_world.get_node("FPSPlayer")
	active_hud.bind_to(active_world, player)
	player.open_armory_requested.connect(_open_match_armory)
	active_world.game_over_triggered.connect(_on_game_over)
	loading_bar.value = 100.0
	loading_status_lbl.text = "Pronto! Entrando na partida..."
	await get_tree().process_frame

	loading_overlay.visible = false
	in_match = true
	_launching_match = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_map_hospital_pressed() -> void:
	_select_map("hospital")

func _on_map_escola_pressed() -> void:
	_select_map("escola")

func _on_map_tacos_pressed() -> void:
	_select_map("tacos")

func _on_map_metro_pressed() -> void:
	_select_map("metro")

func _select_map(map_id: String) -> void:
	if not GameData.MAPS.has(map_id):
		return
	if not _map_select_silent:
		AudioSynth.play_ui_tab()
	GameData.selected_map_id = map_id
	var cfg: Dictionary = GameData.MAPS[map_id]
	var meta: Dictionary = MAP_DOSSIER_META.get(map_id, MAP_DOSSIER_META["hospital"])
	var ltitle := get_node_or_null("LoadingOverlay/CenterVBox/LoadingTitle") as Label
	if is_instance_valid(sub_title_lbl):
		sub_title_lbl.text = str(cfg["name"])
		sub_title_lbl.add_theme_color_override("font_color", meta["accent"])
	if is_instance_valid(desc_lbl):
		desc_lbl.text = str(cfg["subtitle"])
	if is_instance_valid(map_tags_row):
		for c in map_tags_row.get_children():
			c.queue_free()
		for tg in meta["tags"]:
			var tag_p := PanelContainer.new()
			var sb_t := StyleBoxFlat.new()
			sb_t.bg_color = Color(1.0, 1.0, 1.0, 0.06)
			sb_t.border_color = Color(1.0, 1.0, 1.0, 0.16)
			sb_t.set_border_width_all(1)
			sb_t.set_corner_radius_all(2)
			sb_t.set_content_margin_all(4)
			sb_t.content_margin_left = 7.0
			sb_t.content_margin_right = 7.0
			tag_p.add_theme_stylebox_override("panel", sb_t)
			var tl := Label.new()
			tl.text = str(tg)
			tl.add_theme_font_size_override("font_size", 10)
			tl.add_theme_color_override("font_color", Color("#CBD5E1"))
			tag_p.add_child(tl)
			map_tags_row.add_child(tag_p)
	if is_instance_valid(play_btn):
		play_btn.text = "INICIAR OPERAÇÃO  •  %s" % str(meta["short"])
	if ltitle:
		ltitle.text = str(cfg["name"])
	for mid in _map_card_refs.keys():
		var cref: Dictionary = _map_card_refs[mid]
		var btn: Button = cref["btn"]
		var sb: StyleBoxFlat = cref["sb"]
		var chev: TacticalIconScript = cref["chev"]
		var sw: ColorRect = cref["sw"]
		var acc: Color = cref["accent"]
		var sel: bool = (str(mid) == map_id)
		btn.button_pressed = sel
		btn.add_theme_color_override("font_color", Color.WHITE if sel else Color("#C4CEDC"))
		sb.bg_color = Color(0.09, 0.08, 0.075, 0.90) if sel else Color(0.048, 0.060, 0.082, 0.78)
		sb.border_color = Color("#FF6A00") if sel else Color(1.0, 1.0, 1.0, 0.14)
		sb.border_width_left = 4 if sel else 2
		chev.visible = sel
		sw.color = Color("#FF6A00") if sel else acc
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.set_map_theme(map_id)

func _refresh_lobby_bp_widget() -> void:
	if not is_instance_valid(menu_root):
		return
	var card := menu_root.get_node_or_null("LobbyBPWidget") as PanelContainer
	if card == null:
		card = PanelContainer.new()
		card.name = "LobbyBPWidget"
		card.anchor_left = 0.0
		card.anchor_top = 1.0
		card.anchor_right = 0.0
		card.anchor_bottom = 1.0
		card.offset_left = 28.0
		card.offset_top = -126.0
		card.offset_right = 274.0
		card.offset_bottom = -64.0
		card.add_theme_stylebox_override("panel", CrateStoreUI._panel_style(Color(0.05, 0.07, 0.11, 0.90), Color("#2B384B"), 1, 3, 10, 7))
		var vb := VBoxContainer.new()
		vb.name = "VB"
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var top_r := HBoxContainer.new()
		top_r.name = "TopR"
		top_r.add_theme_constant_override("separation", 6)
		vb.add_child(top_r)
		var title := Label.new()
		title.name = "BPTitle"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 11)
		title.add_theme_color_override("font_color", Color("#F5C451"))
		top_r.add_child(title)
		var cbtn := Button.new()
		cbtn.name = "ContractsBtn"
		cbtn.text = "CONTRATOS"
		cbtn.custom_minimum_size = Vector2(78, 20)
		cbtn.add_theme_font_size_override("font_size", 10)
		cbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cbtn.pressed.connect(_on_progression_pressed)
		top_r.add_child(cbtn)
		var pb := ProgressBar.new()
		pb.name = "BPBar"
		pb.custom_minimum_size = Vector2(0, 6)
		pb.min_value = 0.0
		pb.max_value = float(ProgressionService.BP_XP_PER_TIER)
		pb.show_percentage = false
		vb.add_child(pb)
		menu_root.add_child(card)
	var bp_lvl := ProgressionService.get_bp_level()
	var p := ProgressionService.ensure_initialized()
	var bp_xp := int(p.get("bp_xp", 0)) % ProgressionService.BP_XP_PER_TIER
	var tl := card.get_node_or_null("VB/TopR/BPTitle") as Label
	if tl:
		tl.text = "PASSE DE BATALHA • TIER %d" % bp_lvl
	var bar := card.get_node_or_null("VB/BPBar") as ProgressBar
	if bar:
		bar.value = float(bp_xp)

func _ensure_loading_warzone_briefing() -> void:
	var cv := get_node_or_null("LoadingOverlay/CenterVBox") as VBoxContainer
	if cv == null:
		return
	var brief := cv.get_node_or_null("WarzoneBriefing") as VBoxContainer
	if brief == null:
		brief = VBoxContainer.new()
		brief.name = "WarzoneBriefing"
		brief.add_theme_constant_override("separation", 6)
		var sub := Label.new()
		sub.name = "BriefSub"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color("#94A3B8"))
		brief.add_child(sub)
		var strip := Label.new()
		strip.name = "BriefPillars"
		strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		strip.add_theme_font_size_override("font_size", 12)
		strip.add_theme_color_override("font_color", Color("#F5C451"))
		strip.text = "1. SAQUEAR & COMPRAR   •   2. MELHORAR (PACK-A-PUNCH)   •   3. SOBREVIVER"
		brief.add_child(strip)
		cv.add_child(brief)
		cv.move_child(brief, 1)
	var sub_lbl := brief.get_node_or_null("BriefSub") as Label
	if sub_lbl:
		var map_cfg: Dictionary = GameData.MAPS.get(GameData.selected_map_id, {})
		sub_lbl.text = "OPERAÇÃO TÁTICA // %s" % str(map_cfg.get("subtitle", "SOBREVIVÊNCIA ZOMBIE")).to_upper()

func _refresh_pause_challenges() -> void:
	var vb := pause_overlay.get_node_or_null("VBox") as VBoxContainer
	if vb == null:
		return
	pause_overlay.offset_left = -275.0
	pause_overlay.offset_right = 275.0
	pause_overlay.offset_top = -235.0
	pause_overlay.offset_bottom = 235.0
	var box := vb.get_node_or_null("WarzonePauseChallenges") as PanelContainer
	if box == null:
		box = PanelContainer.new()
		box.name = "WarzonePauseChallenges"
		box.add_theme_stylebox_override("panel", CrateStoreUI._panel_style(Color("#0D131D"), Color("#2A3648"), 1, 4, 10, 8))
		var inner := VBoxContainer.new()
		inner.name = "Inner"
		inner.add_theme_constant_override("separation", 5)
		box.add_child(inner)
		vb.add_child(box)
		vb.move_child(box, 1)
	var inner_vb := box.get_node_or_null("Inner") as VBoxContainer
	if inner_vb == null:
		return
	for ch in inner_vb.get_children():
		ch.queue_free()
	var hdr := Label.new()
	hdr.text = "DESAFIOS DIÁRIOS DA OPERAÇÃO  •  ROUND %d  •  %d ABATES" % [GameData.match_round, GameData.match_kills]
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color("#F5C451"))
	inner_vb.add_child(hdr)
	var missions := ProgressionService.get_missions_for_period("daily")
	for i in mini(3, missions.size()):
		var m: Dictionary = missions[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		inner_vb.add_child(row)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = str(m.get("title", ""))
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color("#4ADE80") if bool(m.get("completed", false)) else Color("#CBD5E1"))
		row.add_child(lbl)
		var prog := Label.new()
		prog.text = "%d/%d" % [int(m.get("cur", 0)), int(m.get("target", 1))]
		prog.add_theme_font_size_override("font_size", 11)
		prog.add_theme_color_override("font_color", Color("#38BDF8") if bool(m.get("completed", false)) else Color("#94A3B8"))
		row.add_child(prog)

func _render_gameover_warzone_aar(final_round: int, kills: int, hs: int, rew: Dictionary) -> void:
	var vb := gameover_overlay.get_node_or_null("VBox") as VBoxContainer
	if vb == null:
		return
	gameover_overlay.offset_left = -335.0
	gameover_overlay.offset_right = 335.0
	gameover_overlay.offset_top = -270.0
	gameover_overlay.offset_bottom = 270.0
	var aar := vb.get_node_or_null("WarzoneAARPanel") as PanelContainer
	if aar == null:
		aar = PanelContainer.new()
		aar.name = "WarzoneAARPanel"
		aar.add_theme_stylebox_override("panel", CrateStoreUI._panel_style(Color("#0D131D"), Color("#2E3B4E"), 1, 4, 12, 10))
		var inner := VBoxContainer.new()
		inner.name = "Inner"
		inner.add_theme_constant_override("separation", 6)
		aar.add_child(inner)
		vb.add_child(aar)
		vb.move_child(aar, 1)
	var inner_vb := aar.get_node_or_null("Inner") as VBoxContainer
	if inner_vb == null:
		return
	for ch in inner_vb.get_children():
		ch.queue_free()
	var total_xp := int(rew.get("xp", 0))
	var xp_hdr := Label.new()
	xp_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_hdr.text = "TOTAL DA OPERAÇÃO: +%d XP" % total_xp
	xp_hdr.add_theme_font_size_override("font_size", 24)
	xp_hdr.add_theme_color_override("font_color", Color("#38BDF8") if total_xp > 0 else Color("#94A3B8"))
	inner_vb.add_child(xp_hdr)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 3)
	inner_vb.add_child(grid)
	var rows := [
		["BÔNUS DE ROUND (R%d)" % final_round, "+%d XP" % int(rew.get("round_xp", 0))],
		["BÔNUS DE ABATES (%d)" % kills, "+%d XP" % int(rew.get("kills_xp", 0))],
		["BÔNUS DE HEADSHOT (%d)" % hs, "+%d XP" % int(rew.get("hs_xp", 0))],
		["PASSE DE BATALHA", "+%d XP" % int(rew.get("bp_xp", 0))],
		["MOEDAS GANHAS", "+%d" % int(rew.get("coins", 0))],
		["PATENTE ATUAL", "NV %d%s" % [int(GameData.save_data["level"]), "  [SUBIU!]" if bool(rew.get("leveled_up", false)) else ""]],
	]
	for r_item in rows:
		var k_lbl := Label.new()
		k_lbl.text = str(r_item[0])
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_lbl.add_theme_font_size_override("font_size", 12)
		k_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
		grid.add_child(k_lbl)
		var v_lbl := Label.new()
		v_lbl.text = str(r_item[1])
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.add_theme_font_size_override("font_size", 12)
		v_lbl.add_theme_color_override("font_color", Color("#F5C451") if "SUBIU" in str(r_item[1]) or "MOEDAS" in str(r_item[0]) else Color("#E2E8F0"))
		grid.add_child(v_lbl)
	var lvl := int(GameData.save_data["level"])
	var cur_xp := int(GameData.save_data.get("xp", 0))
	var req_xp := maxi(1, 100 + lvl * 50)
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, 8)
	pb.min_value = 0.0
	pb.max_value = float(req_xp)
	pb.value = float(cur_xp)
	pb.show_percentage = false
	inner_vb.add_child(pb)

func _open_pause() -> void:
	var is_coop := NetService.is_multiplayer_match()
	get_tree().paused = not is_coop
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	modal_backdrop.visible = true
	pause_overlay.visible = true
	_refresh_pause_challenges()
	var p_lbl := pause_overlay.find_child("Title", true, false) as Label
	if p_lbl == null:
		for ch in pause_overlay.find_children("*", "Label", true, false):
			if ch is Label and ("PAUSAD" in (ch as Label).text or "ONLINE" in (ch as Label).text):
				p_lbl = ch as Label
				break
	if p_lbl != null:
		p_lbl.text = "MENU CO-OP (JOGO CONTINUA)" if is_coop else "JOGO PAUSADO"

func _on_resume_pressed() -> void:
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	pause_overlay.visible = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_back_to_menu_pressed() -> void:
	_show_main_menu()

func _on_game_over(final_round: int, kills: int) -> void:
	GameData.flush_save()
	in_match = false
	shop_overlay.visible = false
	pause_overlay.visible = false
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var map_name := str(GameData.MAPS.get(GameData.selected_map_id, {}).get("name", GameData.selected_map_id))
	var hs := GameData.match_headshots
	var hs_pct := int(round((float(hs) / maxf(1.0, float(kills))) * 100.0)) if kills > 0 else 0
	var rew := ProgressionService.award_match_completion(final_round, kills, hs)
	_render_gameover_warzone_aar(final_round, kills, hs, rew)
	var rew_txt := ""
	if int(rew.get("xp", 0)) > 0:
		rew_txt = "\nRECOMPENSA: +%d XP  •  +%d XP PASSE  •  +%d MOEDAS" % [int(rew["xp"]), int(rew["bp_xp"]), int(rew["coins"])]
		if bool(rew.get("leveled_up", false)):
			rew_txt += "  [SUBIU DE NÍVEL!]"
	var record_txt := "\n[ NOVO RECORDE PESSOAL ]" if final_round > _pre_match_best_round else ("\nMelhor Round: %d" % int(GameData.save_data["best_round"]))
	gameover_stats_lbl.text = "%s\nROUND ALCANÇADO: %d%s\nELIMINAÇÕES: %d  •  HEADSHOTS: %d (%d%%)%s\nMOEDAS: %d  •  NÍVEL %d  •  PASSE NV %d" % [
		map_name, final_round, record_txt, kills, hs, hs_pct, rew_txt, int(GameData.save_data["coins"]), int(GameData.save_data["level"]), ProgressionService.get_bp_level()
	]
	gameover_overlay.visible = true

func _on_retry_pressed() -> void:
	if _launching_match:
		return
	_show_main_menu()
	await get_tree().process_frame
	_on_play_pressed()

func _ensure_shop_chrome() -> void:
	if _shop_chrome_ready:
		return
	_shop_chrome_ready = true
	var hdr: Node = shop_title_lbl.get_parent() if is_instance_valid(shop_title_lbl) else null
	if hdr is HBoxContainer and is_instance_valid(shop_wallet_lbl):
		_shop_coin_pill = PanelContainer.new()
		_shop_coin_pill.add_theme_stylebox_override("panel", CrateStoreUI._panel_style(Color("#1A140A"), Color("#D97706"), 1, 1, 3, 6))
		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 5)
		_shop_coin_pill.add_child(chb)
		chb.add_child(CrateStoreUI.icon_ctrl("coin", Color("#FEF08A"), CrateStoreUI.COL_GOLD, Vector2(14, 14)))
		_shop_coin_lbl = Label.new()
		_shop_coin_lbl.add_theme_color_override("font_color", Color("#FCD34D"))
		_shop_coin_lbl.add_theme_font_size_override("font_size", 13)
		chb.add_child(_shop_coin_lbl)
		hdr.add_child(_shop_coin_pill)
		var w_idx := shop_wallet_lbl.get_index()
		hdr.move_child(_shop_coin_pill, w_idx)
		var close_b := hdr.get_node_or_null("CloseShopBtn")
		if close_b is Button:
			CrateStoreUI.style_btn(close_b, Color("#181D29"), Color("#334155"), CrateStoreUI.COL_TEXT, 10, 4)
			CrateStoreUI.icon_btn_row(close_b as Button, "close", CrateStoreUI.COL_TEXT, CrateStoreUI.COL_MUTED, "VOLTAR [ESC]", 11, Vector2(12, 12), 5)
	if is_instance_valid(tab_crates_btn):
		var cl := CrateStoreUI.icon_btn_row(tab_crates_btn, "crate", CrateStoreUI.COL_TEXT, CrateStoreUI.COL_COD_ORANGE, "CAIXAS", 12, Vector2(14, 14), 6)
		tab_crates_btn.set_meta("_tab_lbl", cl)
	if is_instance_valid(tab_weapons_btn):
		var wl := CrateStoreUI.icon_btn_row(tab_weapons_btn, "gun", CrateStoreUI.COL_TEXT, CrateStoreUI.COL_COD_ORANGE, "SKINS & RARIDADES", 12, Vector2(14, 14), 6)
		tab_weapons_btn.set_meta("_tab_lbl", wl)

func _on_shop_pressed() -> void:
	shop_mode = "crates"
	_selected_crate_id = ""
	_crate_spin.clear()
	_shop_catalog_state["inspect_item"] = {}
	_clear_crate_inspector()
	_set_menu_active(false)
	shop_overlay.visible = true
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	progression_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	tab_crates_btn.visible = true
	tab_weapons_btn.visible = true
	_render_shop()

func _open_match_armory() -> void:
	if not in_match or not is_instance_valid(active_world) or gameover_overlay.visible:
		return
	_was_mouse_captured = false
	if is_instance_valid(_pointer_lock_banner):
		_pointer_lock_banner.visible = false
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	shop_mode = "match_armory"
	_selected_crate_id = ""
	_crate_spin.clear()
	_shop_catalog_state["inspect_item"] = {}
	_clear_crate_inspector()
	tab_crates_btn.visible = false
	tab_weapons_btn.visible = false
	if is_instance_valid(shop_filter_bar):
		shop_filter_bar.visible = false
	shop_overlay.visible = true
	_render_shop()

func _on_close_shop_pressed() -> void:
	_crate_spin.clear()
	_selected_crate_id = ""
	_shop_catalog_state["inspect_item"] = {}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, {}, {})
	_clear_crate_inspector()
	shop_overlay.visible = false
	if in_match:
		if pause_overlay.visible or gameover_overlay.visible:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			_was_mouse_captured = false
			get_tree().paused = false
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		_show_main_menu()

func _on_tab_crates_pressed() -> void:
	AudioSynth.play_ui_tab()
	_crate_spin.clear()
	_selected_crate_id = ""
	_shop_catalog_state["inspect_item"] = {}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, {}, {})
	_clear_crate_inspector()
	shop_mode = "crates"
	_render_shop(false)

func _on_tab_weapons_pressed() -> void:
	AudioSynth.play_ui_tab()
	_crate_spin.clear()
	_selected_crate_id = ""
	_shop_catalog_state["inspect_item"] = {}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, {}, {})
	_clear_crate_inspector()
	shop_mode = "catalog"
	_render_shop(false, true)

func _render_shop(preserve_scroll: bool = true, rebuild_catalog_toolbar: bool = true) -> void:
	_ensure_shop_chrome()
	var prev_scroll := shop_scroll.scroll_vertical if preserve_scroll else 0
	for c in shop_grid.get_children():
		shop_grid.remove_child(c)
		c.queue_free()

	if shop_mode == "match_armory":
		var arm_sb := StyleBoxFlat.new()
		arm_sb.bg_color = CrateStoreUI.COL_BG_DARK
		arm_sb.border_color = CrateStoreUI.COL_COD_ORANGE
		arm_sb.set_border_width_all(2)
		arm_sb.set_content_margin_all(24)
		shop_overlay.add_theme_stylebox_override("panel", arm_sb)
		shop_wallet_lbl.visible = true
		if is_instance_valid(_shop_coin_pill):
			_shop_coin_pill.visible = false
		if is_instance_valid(shop_filter_bar):
			shop_filter_bar.visible = false
		crate_inspector_box.visible = false
		shop_scroll.visible = true
		shop_grid.columns = 3
		shop_title_lbl.text = "ARSENAL DA PARTIDA — UPGRADES & SUPRIMENTOS"
		shop_wallet_lbl.text = "$ %d (DINHEIRO DA PARTIDA)" % GameData.match_points
		_build_match_armory_cards()
		if preserve_scroll and prev_scroll > 0:
			shop_scroll.call_deferred("set_v_scroll", prev_scroll)
		return

	shop_wallet_lbl.text = "%d MOEDAS DE SKIN" % int(GameData.save_data["coins"])
	# Clean fullscreen AAA dark canvas (zero giant orange outer border)
	var shop_sb := StyleBoxFlat.new()
	shop_sb.bg_color = CrateStoreUI.COL_BG_DARK
	shop_sb.border_color = Color(1.0, 1.0, 1.0, 0.08)
	shop_sb.set_border_width_all(1)
	shop_sb.set_corner_radius_all(0)
	shop_sb.content_margin_left = 22.0
	shop_sb.content_margin_right = 22.0
	shop_sb.content_margin_top = 16.0
	shop_sb.content_margin_bottom = 16.0
	shop_overlay.add_theme_stylebox_override("panel", shop_sb)

	shop_wallet_lbl.visible = false
	if is_instance_valid(_shop_coin_pill):
		_shop_coin_pill.visible = true
	if is_instance_valid(_shop_coin_lbl):
		_shop_coin_lbl.text = "%d MOEDAS" % int(GameData.save_data["coins"])

	_sync_shop_tab_styles()
	shop_title_lbl.text = "ARSENAL // CAIXAS & SKINS"
	if shop_mode == "crates":
		if is_instance_valid(shop_filter_bar):
			shop_filter_bar.visible = false
		if _selected_crate_id != "":
			var c_cfg := GameData.get_crate_by_id(_selected_crate_id)
			shop_title_lbl.text = "CAIXA: %s — PROBABILIDADES & ROLETA NA SORTE" % str(c_cfg["name"]).to_upper()
			shop_scroll.visible = false
			crate_inspector_box.visible = true
			CrateStoreUI.build_crate_inspector(
				crate_inspector_box, _selected_crate_id, _crate_spin,
				_on_open_crate, _on_skip_crate_spin, _on_equip_won_drop, _on_back_from_crate,
				_on_crate_preview_item
			)
		else:
			crate_inspector_box.visible = false
			shop_scroll.visible = true
			shop_title_lbl.text = "CAIXAS DE SKINS — MODELOS 3D COM SUAS SKINS!"
			CrateStoreUI.build_crates_grid(shop_grid, _on_view_crate)
	else:
		crate_inspector_box.visible = false
		shop_scroll.visible = true
		shop_grid.columns = 4
		shop_title_lbl.text = "SKINS & RARIDADES — CATÁLOGO COMPLETO 3D (%d SKINS)" % GameData.WEAPON_SKINS.size()
		var cat_cbs := {
			"on_filter": _on_shop_catalog_filter,
			"on_inspect_catalog": _on_shop_catalog_inspect,
		}
		if is_instance_valid(shop_filter_bar):
			shop_filter_bar.visible = true
			if rebuild_catalog_toolbar or shop_filter_bar.get_child_count() == 0:
				CrateStoreUI.build_catalog_toolbar(shop_filter_bar, _shop_catalog_state, cat_cbs)
		CrateStoreUI.build_catalog_grid(shop_grid, _shop_catalog_state, cat_cbs)
		if not (_shop_catalog_state.get("inspect_item", {}) as Dictionary).is_empty():
			CrateStoreUI.build_catalog_inspect_modal(shop_overlay, _shop_catalog_state["inspect_item"], {
				"on_equip_catalog": _on_shop_catalog_equip,
				"on_go_crate": _on_shop_catalog_go_crate,
				"on_close_inspect": _on_shop_catalog_close_inspect,
			})

	shop_scroll.call_deferred("set_v_scroll", prev_scroll if preserve_scroll else 0)

func _make_btn_box(bg: Color, border: Color, bw_bottom: int = 3, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(pad)
	return sb

func _style_shop_btn(btn: Control, bg: Color, border: Color, fg: Color = Color.WHITE, dis_bg: Color = Color("#111827"), dis_fg: Color = Color("#86efac"), pad: int = 7) -> void:
	btn.add_theme_stylebox_override("normal", _make_btn_box(bg, border, 3, pad))
	btn.add_theme_stylebox_override("hover", _make_btn_box(bg.lightened(0.10), border.lightened(0.12), 3, pad))
	btn.add_theme_stylebox_override("pressed", _make_btn_box(bg.darkened(0.12), border, 2, pad))
	btn.add_theme_stylebox_override("focus", _make_btn_box(bg, border, 3, pad))
	btn.add_theme_stylebox_override("disabled", _make_btn_box(dis_bg, border.darkened(0.25), 2, pad))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", dis_fg)

func _sync_shop_tab_styles() -> void:
	var tabs := [
		[tab_crates_btn, shop_mode == "crates"],
		[tab_weapons_btn, shop_mode == "catalog"],
	]
	for entry in tabs:
		var b: Button = entry[0]
		if not is_instance_valid(b):
			continue
		var act := bool(entry[1])
		var fg := Color.WHITE if act else Color("#94A3B8")
		_style_shop_btn(b, Color("#1B212E") if act else Color("#0E121A"), CrateStoreUI.COL_COD_ORANGE if act else Color("#232A3B"), fg, Color("#0E121A"), Color("#64748B"), 8)
		if b.has_meta("_tab_lbl"):
			var tl = b.get_meta("_tab_lbl")
			if tl is Label:
				(tl as Label).add_theme_color_override("font_color", fg)

func _on_view_crate(crate_id: String) -> void:
	_crate_spin.clear()
	_selected_crate_id = crate_id
	AudioSynth.play_purchase(true)
	_render_shop(false)

func _on_crate_preview_item(wid: String, sid: String) -> void:
	if bool(_crate_spin.get("active", false)):
		return
	if sid == "__refresh_reveal__":
		_render_shop()
		return
	_crate_spin.erase("last_result")
	_crate_spin["preview_weapon_id"] = wid
	_crate_spin["preview_skin_id"] = sid
	var prev_scroll := 0
	for ch in crate_inspector_box.get_children():
		if ch is ScrollContainer:
			prev_scroll = (ch as ScrollContainer).scroll_vertical
			break
	_render_shop()
	if prev_scroll > 0:
		for ch in crate_inspector_box.get_children():
			if ch is ScrollContainer:
				(ch as ScrollContainer).call_deferred("set_v_scroll", prev_scroll)
				break

func _on_back_from_crate() -> void:
	_crate_spin.clear()
	_clear_crate_inspector()
	_selected_crate_id = ""
	_render_shop(false)

func _on_open_crate(crate_id: String, count: int) -> void:
	if bool(_crate_spin.get("active", false)):
		return
	var pre_owned: Dictionary = (GameData.save_data["owned_skins"] as Dictionary).duplicate()
	var roll_res := GameData.roll_crate(crate_id, count)
	if not bool(roll_res.get("ok", false)):
		AudioSynth.play_purchase(false)
		shop_title_lbl.text = "🪙 MOEDAS INSUFICIENTES (PRECISA %d 🪙 — MATE ZUMBIS PARA GANHAR!)" % int(roll_res.get("cost", 0))
		_render_shop()
		return

	var hide_sids: Array = []
	for r_it in roll_res["results"]:
		var sid_r := str(r_it["skin_id"])
		if not bool(pre_owned.get(sid_r, false)):
			hide_sids.append(sid_r)

	var entries: Array = roll_res["entries"]
	var total_w := 0.0
	var near_miss_pool: Array[Dictionary] = []
	for e in entries:
		total_w += float(e["weight"])
		var rn := str(e.get("rarity", ""))
		if rn == "LENDÁRIA" or rn == "MÍTICA" or rn == "ÉPICA":
			near_miss_pool.append(e)
	var strip_items: Array[Dictionary] = []
	var win_idx := 34
	var win_rar := str(roll_res["winner"].get("rarity", ""))
	for i in 42:
		if i == win_idx:
			strip_items.append(roll_res["winner"])
		elif (i == win_idx - 1 or i == win_idx + 1) and not near_miss_pool.is_empty() and win_rar != "MÍTICA":
			strip_items.append(near_miss_pool[randi() % near_miss_pool.size()])
		else:
			var r := randf() * total_w
			var acc := 0.0
			var picked: Dictionary = entries[0]
			for e in entries:
				acc += float(e["weight"])
				if r <= acc:
					picked = e
					break
			strip_items.append(picked)

	_crate_spin = {
		"active": true,
		"elapsed": 0.0,
		"duration": 4.5,
		"offset_x": 0.0,
		"last_tick_idx": -1,
		"win_center_x": float(win_idx) * 130.0 + 62.0 + randf_range(-26.0, 26.0),
		"strip_items": strip_items,
		"hide_owned_sids": hide_sids,
		"pending_result": roll_res,
	}
	_render_shop()

func _on_skip_crate_spin() -> void:
	if bool(_crate_spin.get("active", false)):
		_finish_crate_spin()

func _finish_crate_spin() -> void:
	if not bool(_crate_spin.get("active", false)):
		return
	var pending: Dictionary = _crate_spin.get("pending_result", {})
	var win_rar := str(pending.get("winner", {}).get("rarity", "RARA"))
	_crate_spin = {"active": false, "just_finished": true, "last_result": pending}
	AudioSynth.play_crate_reveal(win_rar)
	_render_shop()

func _on_equip_won_drop(wid: String, sid: String) -> void:
	if not bool(GameData.save_data["owned_skins"].get(sid, false)):
		return
	GameData.set_equipped_loadout(wid, sid, true)
	AudioSynth.play_weapon_equip()
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.refresh_equipped_weapon(wid)
	_render_shop()

func _on_shop_catalog_filter(updates: Dictionary, rebuild_toolbar: bool = true) -> void:
	for k in updates.keys():
		_shop_catalog_state[k] = updates[k]
	_render_shop(false, rebuild_toolbar)

func _on_shop_catalog_inspect(wid: String, sid: String, crate_id: String) -> void:
	_shop_catalog_state["inspect_item"] = {"weapon_id": wid, "skin_id": sid, "crate_id": crate_id}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, _shop_catalog_state["inspect_item"], {
		"on_equip_catalog": _on_shop_catalog_equip,
		"on_go_crate": _on_shop_catalog_go_crate,
		"on_close_inspect": _on_shop_catalog_close_inspect,
	})

func _on_shop_catalog_close_inspect() -> void:
	_shop_catalog_state["inspect_item"] = {}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, {}, {})

func _on_shop_catalog_equip(wid: String, sid: String) -> void:
	if not bool(GameData.save_data["owned_skins"].get(sid, false)):
		return
	GameData.set_equipped_loadout(wid, sid, true)
	AudioSynth.play_weapon_equip()
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.refresh_equipped_weapon(wid)
	_render_shop(true, true)

func _on_shop_catalog_go_crate(crate_id: String) -> void:
	_shop_catalog_state["inspect_item"] = {}
	CrateStoreUI.build_catalog_inspect_modal(shop_overlay, {}, {})
	_crate_spin.clear()
	shop_mode = "crates"
	_selected_crate_id = crate_id
	AudioSynth.play_ui_confirm()
	_render_shop(false)

func _build_match_armory_cards() -> void:
	var player: Node = active_world.get_node("FPSPlayer")
	var wid := str(player.current_weapon)
	var w: Dictionary = GameData.WEAPONS[wid]
	var u: Dictionary = player.upgrades[wid]

	# Weapon upgrades with Match Money ($)
	for stat_key in [["damage", "DANO +22%"], ["rate", "CADÊNCIA +14%"], ["mag", "CARREGADOR +"]]:
		var key: String = stat_key[0]
		var label_txt: String = stat_key[1]
		var lvl := int(u[key])
		var price := 450 + lvl * 400
		var card := _make_card_panel(Color("#f97316"), 2)
		var vb := VBoxContainer.new()
		card.add_child(vb)
		var h := Label.new()
		h.text = "%s (%s) • NV %d/5" % [str(w["name"]), label_txt, lvl]
		vb.add_child(h)
		var b := Button.new()
		b.text = "MÁXIMO" if lvl >= 5 else "UPGRADE • $ %d" % price
		b.disabled = lvl >= 5
		b.pressed.connect(func():
			if GameData.match_points < price:
				AudioSynth.play_purchase(false)
				return
			GameData.match_points -= price
			u[key] = lvl + 1
			player.refill_ammo(wid)
			AudioSynth.play_purchase(true)
			call_deferred("_render_shop")
		)
		vb.add_child(b)
		shop_grid.add_child(card)

	# Supplies with Match Money ($)
	for sup in [["ammo", "MUNIÇÃO CHEIA", 250], ["medkit", "+1 MEDI-SHOT [H]", 300], ["grenades", "+1 GRANADA [G]", 350]]:
		var sid: String = sup[0]
		var sname: String = sup[1]
		var price: int = sup[2]
		var card := _make_card_panel(Color("#38bdf8"), 2)
		var vb := VBoxContainer.new()
		card.add_child(vb)
		var h := Label.new()
		h.text = sname
		vb.add_child(h)
		var b := Button.new()
		b.text = "COMPRAR • $ %d" % price
		b.pressed.connect(func():
			if GameData.match_points < price:
				AudioSynth.play_purchase(false)
				return
			GameData.match_points -= price
			if sid == "ammo":
				player.refill_ammo(wid)
			else:
				player.consumables[sid] = int(player.consumables[sid]) + 1
			player.emit_signal("stats_changed")
			AudioSynth.play_purchase(true)
			call_deferred("_render_shop")
		)
		vb.add_child(b)
		shop_grid.add_child(card)

func _make_card_panel(border_col: Color, bw: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#111724")
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.border_width_top = bw
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	return card

func _refresh_account_badges() -> void:
	var logged := MarketService.is_logged_in()
	if is_instance_valid(server_login_btn):
		server_login_btn.text = "CO-OP"
	if is_instance_valid(market_btn):
		market_btn.text = "MERCADO P2P" if logged else "MERCADO"
	if is_instance_valid(_market_tab_icon):
		_market_tab_icon.icon_kind = "market" if logged else "lock"
		_market_tab_icon.accent_color = Color("#FF6A00") if logged else Color("#94A3B8")
	if is_instance_valid(_progress_tab_icon):
		_progress_tab_icon.icon_kind = "progress" if logged else "lock"
		_progress_tab_icon.accent_color = Color("#FF6A00") if logged else Color("#94A3B8")
	if is_instance_valid(_coop_tab_icon):
		_coop_tab_icon.accent_color = Color("#22C55E") if logged else Color("#FF6A00")
	if is_instance_valid(_online_mode_icon):
		_online_mode_icon.icon_color = Color("#22C55E") if logged else Color("#38BDF8")
	if is_instance_valid(_online_mode_btn):
		_online_mode_btn.text = "MULTIPLAYER ONLINE • CO-OP" if logged else "MULTIPLAYER ONLINE"
	if is_instance_valid(op_dot):
		op_dot.color = Color("#22C55E") if logged else Color("#FF6A00")
	if is_instance_valid(op_user_lbl):
		op_user_lbl.text = ("@" + MarketService.get_display_name()) if logged else "MODO OFFLINE"
	if is_instance_valid(build_watermark_lbl):
		var net_lbl := "CONECTADO" if logged else "LOCAL"
		build_watermark_lbl.text = "GRUPO 935 // BUILD 1.0  •  %s" % net_lbl

func _on_server_login_pressed() -> void:
	if MarketService.is_logged_in():
		await _open_rooms_view()
	else:
		_auth_after_target = "rooms"
		_open_auth_modal("Entre na sua conta ou crie uma nova (login e senha) para procurar salas e jogar com amigos.", false)

func _on_market_pressed() -> void:
	if not MarketService.is_logged_in():
		market_overlay.visible = false
		_auth_after_target = "market"
		_open_auth_modal("Acesso bloqueado: faça login no servidor para acessar o Mercado P2P.", true)
		return
	await _open_market_view("buy")

func _open_auth_modal(status_msg: String = "", is_error: bool = false) -> void:
	_set_menu_active(false)
	shop_overlay.visible = false
	market_overlay.visible = false
	rooms_overlay.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	auth_overlay.visible = true
	MarketUI.build_auth_modal(
		auth_vbox, status_msg, is_error,
		_on_auth_login, _on_auth_register, _on_auth_close,
		_auth_mode, _on_auth_mode_changed
	)

func _on_auth_mode_changed(new_mode: String) -> void:
	_auth_mode = "register" if new_mode == "register" else "login"
	AudioSynth.play_ui_tab()
	_open_auth_modal("", false)

func _on_auth_login(user_txt: String, pass_txt: String) -> void:
	_auth_mode = "login"
	var res: Dictionary = await MarketService.login(user_txt, pass_txt)
	if not auth_overlay.visible:
		return
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		_refresh_account_badges()
		if _auth_after_target == "rooms":
			await _open_rooms_view()
		elif _auth_after_target == "progression":
			_on_progression_pressed()
		else:
			await _open_market_view("buy")
	else:
		AudioSynth.play_purchase(false)
		_open_auth_modal(str(res.get("error", "Falha ao entrar no servidor.")), true)

func _on_auth_register(user_txt: String, pass_txt: String, confirm_txt: String = "") -> void:
	_auth_mode = "register"
	if user_txt.strip_edges().length() < 3:
		AudioSynth.play_purchase(false)
		_open_auth_modal("Nickname precisa ter pelo menos 3 caracteres.", true)
		return
	if pass_txt.length() < 4:
		AudioSynth.play_purchase(false)
		_open_auth_modal("Senha precisa ter pelo menos 4 caracteres.", true)
		return
	if confirm_txt == "":
		AudioSynth.play_purchase(false)
		_open_auth_modal("Preencha o campo 'Confirmar Senha' para criar sua conta.", true)
		return
	if pass_txt != confirm_txt:
		AudioSynth.play_purchase(false)
		_open_auth_modal("As senhas não conferem. Digite a mesma senha nos dois campos.", true)
		return
	var res: Dictionary = await MarketService.register(user_txt, pass_txt, confirm_txt)
	if not auth_overlay.visible:
		return
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		_refresh_account_badges()
		if _auth_after_target == "rooms":
			await _open_rooms_view()
		elif _auth_after_target == "progression":
			_on_progression_pressed()
		else:
			await _open_market_view("buy")
	else:
		AudioSynth.play_purchase(false)
		_open_auth_modal(str(res.get("error", "Falha ao criar conta no servidor.")), true)

func _on_auth_close() -> void:
	auth_overlay.visible = false
	_show_main_menu()

func _open_rooms_view() -> void:
	if not MarketService.is_logged_in():
		_on_server_login_pressed()
		return
	_rooms_state["notice"] = ""
	_rooms_state["notice_err"] = false
	_rooms_state["_creating"] = false
	_rooms_state["draft_map"] = str(_rooms_state.get("draft_map", GameData.selected_map_id))
	_room_poll_tick = 0
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	progression_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = true
	_last_lobby_sig = JSON.stringify(NetService.current_room)
	_render_rooms()
	if NetService.is_in_room():
		await NetService.poll_current_room()
	else:
		await NetService.fetch_rooms()
	await NetService.measure_ping()
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _render_rooms() -> void:
	RoomsUI.build_rooms_view(
		rooms_vbox,
		_rooms_state,
		_on_rooms_refresh,
		_on_rooms_create,
		_on_rooms_join,
		_on_rooms_leave,
		_on_rooms_start,
		_on_rooms_logout,
		_on_rooms_close,
		_on_rooms_ready_toggle,
		_on_rooms_update
	)

func _on_lobby_member_event(kind: String, uname: String) -> void:
	if kind == "joined":
		AudioSynth.play_ui_confirm()
		RoomsUI.show_toast(_rooms_state, "@%s ENTROU NO ESQUADRÃO!" % uname, false)
	elif kind == "left":
		AudioSynth.play_ui_tab()
		RoomsUI.show_toast(_rooms_state, "@%s SAIU DO ESQUADRÃO." % uname, true)

func _on_rooms_refresh() -> void:
	_room_poll_tick = 0
	_rooms_state["notice"] = ""
	_rooms_state["notice_err"] = false
	if NetService.is_in_room():
		await NetService.poll_current_room()
	else:
		await NetService.fetch_rooms()
	_rooms_state["notice"] = "LOBBY SINCRONIZADO" if NetService.is_in_room() else ("LISTA ATUALIZADA (%d SALAS PÚBLICAS)" % NetService.cached_rooms.size())
	_rooms_state["notice_err"] = false
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _on_rooms_create(room_name: String, map_id: String, is_private: bool, max_players: int = 4) -> void:
	_rooms_state["draft_name"] = room_name
	_rooms_state["draft_map"] = map_id
	_rooms_state["draft_private"] = is_private
	_rooms_state["draft_max_players"] = max_players
	var res: Dictionary = await NetService.create_room(room_name, map_id, is_private, max_players)
	_rooms_state["_creating"] = false
	if bool(res.get("ok", false)):
		AudioSynth.play_ui_confirm()
		_rooms_state["notice"] = "SALA CRIADA! COMPARTILHE O CÓDIGO %s COM SEU ESQUADRÃO." % NetService.get_room_code()
		_rooms_state["notice_err"] = false
	else:
		AudioSynth.play_purchase(false)
		_rooms_state["notice"] = str(res.get("error", "ERRO AO CRIAR SALA."))
		_rooms_state["notice_err"] = true
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _on_rooms_join(room_id: String, code: String) -> void:
	var res: Dictionary = await NetService.join_room(room_id, code)
	if bool(res.get("ok", false)):
		AudioSynth.play_ui_confirm()
		_rooms_state["draft_code"] = ""
		_rooms_state["notice"] = "CONECTADO AO ESQUADRÃO (%s)!" % NetService.get_room_code()
		_rooms_state["notice_err"] = false
	else:
		AudioSynth.play_purchase(false)
		_rooms_state["notice"] = str(res.get("error", "NÃO FOI POSSÍVEL ENTRAR NA SALA."))
		_rooms_state["notice_err"] = true
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _on_rooms_ready_toggle(ready_on: bool) -> void:
	var res: Dictionary = await NetService.set_ready(ready_on)
	if bool(res.get("ok", false)):
		RoomsUI.show_toast(_rooms_state, "STATUS: PRONTO PARA INICIAR" if ready_on else "STATUS: AGUARDANDO", false)
	else:
		_rooms_state["notice"] = str(res.get("error", "ERRO AO ALTERAR STATUS."))
		_rooms_state["notice_err"] = true
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _on_rooms_update(map_id: String, priv_state: int) -> void:
	var res: Dictionary = await NetService.update_room(map_id, priv_state)
	if bool(res.get("ok", false)):
		if map_id != "":
			_select_map(map_id)
		_rooms_state["notice"] = "CONFIGURAÇÕES DA SALA ATUALIZADAS."
		_rooms_state["notice_err"] = false
	else:
		_rooms_state["notice"] = str(res.get("error", "ERRO AO ATUALIZAR SALA."))
		_rooms_state["notice_err"] = true
	if rooms_overlay.visible:
		_last_lobby_sig = JSON.stringify(NetService.current_room)
		_render_rooms()

func _on_rooms_leave() -> void:
	await NetService.leave_room()
	_rooms_state["notice"] = "VOCÊ SAIU DO ESQUADRÃO."
	_rooms_state["notice_err"] = false
	await NetService.fetch_rooms()
	if rooms_overlay.visible:
		_last_lobby_sig = ""
		_render_rooms()

func _on_rooms_start() -> void:
	var res: Dictionary = await NetService.start_room_match()
	if not bool(res.get("ok", false)):
		_rooms_state["notice"] = str(res.get("error", "Erro ao iniciar partida."))
		_rooms_state["notice_err"] = true
		if rooms_overlay.visible:
			_render_rooms()
		return
	var mid := str(NetService.current_room.get("map_id", GameData.selected_map_id))
	_select_map(mid)
	# Brief sync beat so Guest receives WebSocket start_match and both enter at the exact same time
	if NetService.current_room.get("players", []).size() > 1:
		await get_tree().create_timer(0.45).timeout
		NetService.send_ws({"op": "start_match", "user": MarketService.get_username(), "map_id": mid})
	rooms_overlay.visible = false
	_on_play_pressed()

func _on_net_match_start_requested(map_id: String) -> void:
	_select_map(map_id)
	rooms_overlay.visible = false
	if not in_match:
		_on_play_pressed()

func _on_rooms_logout() -> void:
	await NetService.leave_room()
	MarketService.logout()
	_refresh_account_badges()
	rooms_overlay.visible = false
	_auth_after_target = "rooms"
	_open_auth_modal("Você saiu da conta. Entre novamente para acessar as salas.", false)

func _on_rooms_close() -> void:
	rooms_overlay.visible = false
	_clear_rooms_ui_refs()
	_show_main_menu()

func _clear_rooms_ui_refs() -> void:
	for k in ["_list_vb", "_toast_panel", "_toast_lbl", "_refresh_btn", "_join_cb", "_quick_create_cb", "_refresh_cb"]:
		_rooms_state.erase(k)

func _on_sdk_pressed() -> void:
	_sdk_state["notice"] = ""
	_sdk_state["notice_err"] = false
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	progression_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = false
	sdk_overlay.visible = true
	_render_sdk()

func _render_sdk() -> void:
	SdkUI.build_sdk_view(
		sdk_vbox,
		_sdk_state,
		_on_sdk_select_mutator,
		_on_sdk_toggle_mod,
		_on_sdk_reload,
		_on_sdk_export_run,
		_on_sdk_open_dir,
		_on_sdk_close
	)

func _on_sdk_select_mutator(mid: String) -> void:
	var res := ZombieSDK.set_active_mutator(mid)
	AudioSynth.play_purchase(bool(res.get("ok", false)))
	_sdk_state["notice_err"] = not bool(res.get("ok", false))
	_sdk_state["notice"] = ("Mutador ativado: " + str(ZombieSDK.get_active_mutator().get("name", mid))) if bool(res.get("ok", false)) else str(res.get("error", ""))
	if sdk_overlay.visible:
		_render_sdk()

func _on_sdk_toggle_mod(mod_id: String, enabled: bool) -> void:
	var res := ZombieSDK.set_mod_enabled(mod_id, enabled)
	AudioSynth.play_purchase(bool(res.get("ok", false)))
	_sdk_state["notice_err"] = not bool(res.get("ok", false))
	_sdk_state["notice"] = ("Mod '%s' %s! (%d armas / %d mapas no jogo)" % [mod_id, "ATIVADO" if enabled else "DESATIVADO", GameData.WEAPONS.size(), GameData.MAPS.size()]) if bool(res.get("ok", false)) else str(res.get("error", ""))
	if sdk_overlay.visible:
		_render_sdk()

func _on_sdk_reload() -> void:
	ZombieSDK.reload_mods()
	AudioSynth.play_purchase(true)
	_sdk_state["notice_err"] = false
	_sdk_state["notice"] = "Mods recarregados (%d descobertos, %d ativos)." % [ZombieSDK.discovered_mods.size(), ZombieSDK.active_mod_ids.size()]
	if sdk_overlay.visible:
		_render_sdk()

func _on_sdk_export_run() -> void:
	var res := ZombieSDK.export_last_run()
	AudioSynth.play_purchase(bool(res.get("ok", false)))
	_sdk_state["notice_err"] = not bool(res.get("ok", false))
	if bool(res.get("ok", false)):
		var rep: Dictionary = res["report"]
		_sdk_state["notice"] = "Submissão salva em:\n%s\nSHA-256: %s" % [str(res["path"]), str(rep.get("run_hash", "")).substr(0, 32) + "..."]
	else:
		_sdk_state["notice"] = str(res.get("error", "Falha ao exportar submissão"))
	if sdk_overlay.visible:
		_render_sdk()

func _on_sdk_open_dir() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://mods"))

func _on_sdk_close() -> void:
	sdk_overlay.visible = false
	_show_main_menu()

func _open_market_view(initial_tab: String = "") -> void:
	if not MarketService.is_logged_in():
		_on_market_pressed()
		return
	if initial_tab != "":
		_market_state["tab"] = initial_tab
	_market_state["notice"] = ""
	_market_state["notice_err"] = false
	_market_state["inspect_item"] = {}
	_market_state["confirm_buy_listing"] = {}
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	progression_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = false
	sdk_overlay.visible = false
	market_overlay.visible = true
	await MarketService.fetch_listings()
	if not market_overlay.visible:
		return
	if str(_market_state.get("tab", "buy")) == "profile":
		await MarketService.fetch_profile(str(_market_state.get("profile_query", "")))
		if not market_overlay.visible:
			return
	_render_market()

func _render_market() -> void:
	_refresh_account_badges()
	var callbacks := {
		"on_tab": _on_market_tab,
		"on_logout": _on_market_logout,
		"on_close": _on_market_close,
		"on_filter": _on_market_filter,
		"on_refresh": _on_market_refresh,
		"on_request_buy": _on_market_request_buy,
		"on_cancel_buy": _on_market_cancel_buy,
		"on_buy": _on_market_buy,
		"on_select_sell": _on_market_select_sell,
		"on_publish_sell": _on_market_publish_sell,
		"on_update_price": _on_market_update_price,
		"on_search_profile": _on_market_search_profile,
		"on_ptab": _on_market_ptab,
		"on_cancel": _on_market_cancel,
		"on_inspect": _on_market_inspect,
		"on_close_inspect": _on_market_close_inspect,
	}
	MarketUI.build_market_view(market_vbox, _market_state, callbacks)

func _on_market_inspect(wid: String, sid: String, ser: int, flt: float, listing: Dictionary = {}) -> void:
	AudioSynth.play_ui_tab()
	_market_state["inspect_item"] = {
		"weapon_id": wid,
		"skin_id": sid,
		"serial": ser,
		"float_val": flt,
		"listing": listing.duplicate(true) if not listing.is_empty() else {},
	}
	_render_market()

func _on_market_close_inspect() -> void:
	AudioSynth.play_ui_tab()
	_market_state["inspect_item"] = {}
	_render_market()

func _on_market_tab(tab_id: String) -> void:
	AudioSynth.play_ui_tab()
	_market_state["tab"] = tab_id
	_market_state["notice"] = ""
	_market_state["inspect_item"] = {}
	_market_state["confirm_buy_listing"] = {}
	if tab_id == "buy":
		await MarketService.fetch_listings()
	elif tab_id == "profile":
		await MarketService.fetch_profile(str(_market_state.get("profile_query", "")))
	if not market_overlay.visible:
		return
	_render_market()

func _on_market_filter(updates: Dictionary, rebuild_ui: bool = true) -> void:
	for k in updates.keys():
		_market_state[k] = updates[k]
	if rebuild_ui:
		_render_market()

func _on_market_refresh() -> void:
	AudioSynth.play_ui_tab()
	_market_state["notice"] = "Mercado P2P sincronizado com o servidor."
	_market_state["notice_err"] = false
	await MarketService.fetch_listings(true, true)
	if not market_overlay.visible:
		return
	_render_market()

func _on_market_request_buy(listing: Dictionary) -> void:
	AudioSynth.play_ui_tab()
	_market_state["confirm_buy_listing"] = listing.duplicate(true)
	_render_market()

func _on_market_cancel_buy() -> void:
	AudioSynth.play_ui_tab()
	_market_state["confirm_buy_listing"] = {}
	_render_market()

func _on_market_buy(listing_id: String) -> void:
	var res: Dictionary = await MarketService.buy_listing(listing_id)
	if not market_overlay.visible:
		return
	_market_state["confirm_buy_listing"] = {}
	_market_state["inspect_item"] = {}
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		var b: Dictionary = res.get("bought", res.get("listing", {}))
		var b_wid := str(b.get("weapon_id", "rifle"))
		var b_sid := str(b.get("skin_id", ""))
		var w_name := str(GameData.WEAPONS.get(b_wid, {}).get("name", b_wid)).to_upper()
		var s_name := str(GameData.WEAPON_SKINS.get(b_sid, {}).get("name", "Skin")).to_upper()
		var item_lbl := MarketUI._format_item_title(w_name, s_name)
		_market_state["notice"] = "%s ADQUIRIDA! ENVIADA AO INVENTÁRIO 3D" % item_lbl
		_market_state["notice_err"] = false
		await MarketService.fetch_listings()
	else:
		AudioSynth.play_purchase(false)
		_market_state["notice"] = str(res.get("error", "Não foi possível concluir a compra."))
		_market_state["notice_err"] = true
	if market_overlay.visible:
		_render_market()

func _on_market_select_sell(uid: String) -> void:
	AudioSynth.play_ui_tab()
	_market_state["sell_uid"] = uid
	_market_state["notice"] = ""
	_render_market()

func _on_market_publish_sell(uid: String, price: int) -> void:
	var res: Dictionary = await MarketService.sell_inventory_item(uid, price)
	if not market_overlay.visible:
		return
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		_market_state["sell_uid"] = ""
		_market_state["notice"] = "Anúncio publicado no Mercado P2P por %d moedas!" % price
		_market_state["notice_err"] = false
		await MarketService.fetch_listings()
	else:
		AudioSynth.play_purchase(false)
		_market_state["notice"] = str(res.get("error", "Não foi possível anunciar este item."))
		_market_state["notice_err"] = true
	if market_overlay.visible:
		_render_market()

func _on_market_update_price(listing_id: String, new_price: int) -> void:
	var res: Dictionary = await MarketService.update_listing_price(listing_id, new_price)
	if not market_overlay.visible:
		return
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		_market_state["notice"] = "Preço do anúncio atualizado para %d moedas." % new_price
		_market_state["notice_err"] = false
		await MarketService.fetch_listings()
		if market_overlay.visible and str(_market_state.get("tab", "")) == "profile":
			await MarketService.fetch_profile(str(_market_state.get("profile_query", "")))
	else:
		AudioSynth.play_purchase(false)
		_market_state["notice"] = str(res.get("error", "Não foi possível atualizar o preço."))
		_market_state["notice_err"] = true
	if market_overlay.visible:
		_render_market()

func _on_market_cancel(listing_id: String) -> void:
	var res: Dictionary = await MarketService.cancel_listing(listing_id)
	if not market_overlay.visible:
		return
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		_market_state["notice"] = "Anúncio cancelado e skin devolvida ao seu Inventário 3D."
		_market_state["notice_err"] = false
		await MarketService.fetch_listings()
		if market_overlay.visible and str(_market_state.get("tab", "")) == "profile":
			await MarketService.fetch_profile(str(_market_state.get("profile_query", "")))
	else:
		AudioSynth.play_purchase(false)
		_market_state["notice"] = str(res.get("error", "Falha ao cancelar anúncio."))
		_market_state["notice_err"] = true
	if market_overlay.visible:
		_render_market()

func _on_market_search_profile(query_user: String) -> void:
	_market_state["profile_query"] = query_user.strip_edges()
	var res: Dictionary = await MarketService.fetch_profile(_market_state["profile_query"])
	if not market_overlay.visible:
		return
	if not bool(res.get("ok", false)):
		_market_state["notice"] = str(res.get("error", "Usuário não encontrado."))
		_market_state["notice_err"] = true
	else:
		_market_state["notice"] = ""
		_market_state["notice_err"] = false
	_render_market()

func _on_market_ptab(ptab_id: String) -> void:
	AudioSynth.play_ui_tab()
	_market_state["ptab"] = ptab_id
	_render_market()

func _on_market_logout() -> void:
	MarketService.logout()
	_refresh_account_badges()
	_open_auth_modal("Você saiu da conta. Entre novamente para acessar o Mercado.", false)

func _on_market_close() -> void:
	AudioSynth.play_ui_tab()
	_market_state["inspect_item"] = {}
	_market_state["confirm_buy_listing"] = {}
	market_overlay.visible = false
	_show_main_menu()

func _on_progression_pressed() -> void:
	if not MarketService.is_logged_in():
		progression_overlay.visible = false
		_auth_after_target = "progression"
		_open_auth_modal("Acesso bloqueado: faça login na sua conta para acessar o Passe de Batalha e Missões.", true)
		return
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	inventory_overlay.visible = false
	_deactivate_gunsmith_stage()
	rooms_overlay.visible = false
	sdk_overlay.visible = false
	if inspector_3d != null and is_instance_valid(inspector_3d):
		inspector_3d.visible = false
	modal_backdrop.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	_prog_state["tab"] = "pass"
	_prog_state["selected_tier"] = 0
	_prog_state["prev_coins"] = int(GameData.save_data.get("coins", 0))
	_prog_state["reveal_skin"] = {}
	_prog_state["notice"] = ""
	_prog_state["notice_err"] = false
	progression_overlay.visible = true
	_render_progression()

func _render_progression() -> void:
	var cbs := {
		"on_tab": _on_prog_tab,
		"on_select_bp_tier": _on_prog_select_bp_tier,
		"on_period": _on_prog_period,
		"on_claim_mission": _on_prog_claim_mission,
		"on_claim_all_missions": _on_prog_claim_all_missions,
		"on_claim_star": _on_prog_claim_star,
		"on_claim_bp": _on_prog_claim_bp,
		"on_claim_all_bp": _on_prog_claim_all_bp,
		"on_claim_login": _on_prog_claim_login,
		"on_claim_playtime": _on_prog_claim_playtime,
		"on_claim_all_playtime": _on_prog_claim_all_playtime,
		"on_open_inventory": _on_prog_open_inventory,
		"on_dismiss_reveal": _on_prog_dismiss_reveal,
		"on_close": _on_progression_close,
	}
	_prog_live_refs = ProgressionUI.build_view(progression_vbox, _prog_state, cbs)

func _on_prog_tab(tab_id: String) -> void:
	AudioSynth.play_ui_tab()
	_prog_state["tab"] = tab_id
	_prog_state["notice"] = ""
	_prog_state["reveal_skin"] = {}
	_render_progression()

func _on_prog_select_bp_tier(tier_num: int) -> void:
	AudioSynth.play_ui_hover()
	_prog_state["selected_tier"] = tier_num
	_prog_state["_bp_flash"] = true
	_render_progression()

func _on_prog_period(period_key: String) -> void:
	AudioSynth.play_ui_tab()
	_prog_state["period"] = period_key
	_prog_state["notice"] = ""
	_render_progression()

func _apply_prog_result(res: Dictionary) -> void:
	var ok := bool(res.get("ok", false))
	AudioSynth.play_purchase(ok)
	_prog_state["notice"] = str(res.get("msg" if ok else "error", ""))
	_prog_state["notice_err"] = not ok
	if ok and str(res.get("skin_id", "")) != "":
		_prog_state["reveal_skin"] = {
			"skin_id": str(res["skin_id"]),
			"weapon_id": str(res.get("weapon_id", "ak47")),
		}
		_prog_state["_bp_flash"] = true
	_render_progression()

func _on_prog_claim_mission(period_key: String, mid: String) -> void:
	_apply_prog_result(ProgressionService.claim_mission(period_key, mid))

func _on_prog_claim_all_missions(period_key: String) -> void:
	_apply_prog_result(ProgressionService.claim_all_missions_in_period(period_key))

func _on_prog_claim_star(tier_idx: int) -> void:
	_apply_prog_result(ProgressionService.claim_star_tier(tier_idx))

func _on_prog_claim_bp(tier_num: int) -> void:
	_apply_prog_result(ProgressionService.claim_bp_tier(tier_num))

func _on_prog_claim_all_bp() -> void:
	_apply_prog_result(ProgressionService.claim_all_bp_tiers())

func _on_prog_claim_login() -> void:
	_apply_prog_result(ProgressionService.claim_login_reward())

func _on_prog_claim_playtime(mid: String) -> void:
	_apply_prog_result(ProgressionService.claim_playtime_milestone(mid))

func _on_prog_claim_all_playtime() -> void:
	_apply_prog_result(ProgressionService.claim_all_playtime_milestones())

func _on_prog_dismiss_reveal() -> void:
	_prog_state["reveal_skin"] = {}
	_render_progression()

func _on_prog_open_inventory(weapon_id: String, skin_id: String) -> void:
	_prog_state["reveal_skin"] = {}
	var bp_st = _prog_state.get("_bp_stage", null)
	if bp_st != null and is_instance_valid(bp_st):
		bp_st.set_active(false)
	progression_overlay.visible = false
	_prog_live_refs.clear()
	_inv_state["weapon_id"] = weapon_id
	_inv_state["preview_skin_id"] = skin_id
	_on_inventory_pressed()

func _on_progression_close() -> void:
	var bp_st = _prog_state.get("_bp_stage", null)
	if bp_st != null and is_instance_valid(bp_st):
		bp_st.set_active(false)
	_prog_state["reveal_skin"] = {}
	progression_overlay.visible = false
	_prog_live_refs.clear()
	_show_main_menu()

func _deactivate_gunsmith_stage() -> void:
	var st = _inv_state.get("_stage_ctrl", null)
	if st != null and is_instance_valid(st):
		st.set_active(false)

func _on_inventory_pressed() -> void:
	_set_menu_active(false)
	shop_overlay.visible = false
	auth_overlay.visible = false
	market_overlay.visible = false
	progression_overlay.visible = false
	rooms_overlay.visible = false
	sdk_overlay.visible = false
	if is_instance_valid(inspector_3d):
		inspector_3d.visible = false
	controls_overlay.visible = false
	settings_overlay.visible = false
	var eq_w: String = GameData.get_equipped_weapon()
	_inv_state["weapon_id"] = eq_w
	_inv_state["preview_skin_id"] = GameData.get_weapon_skin_id(eq_w)
	_inv_state["confirm_trade_up"] = false
	_inv_state["notice"] = ""
	_inv_state["notice_err"] = false
	_inv_state["_wep_scroll"] = 0
	_inv_state["_scroll_wep_to_sel"] = true
	_inv_state["_skin_scroll"] = 0
	var st_inv = _inv_state.get("_stage_ctrl", null)
	if st_inv != null and is_instance_valid(st_inv) and st_inv.has_method("set_view_mode"):
		st_inv.set_view_mode("weapon")
	inventory_overlay.visible = true
	_render_inventory()

func _on_equipment_pressed() -> void:
	_on_inventory_pressed()

func _render_inventory() -> void:
	var cbs := {
		"on_filter": _on_inv_filter,
		"on_select_weapon": _on_inv_select_weapon,
		"on_preview_skin": _on_inv_preview_skin,
		"on_equip_current": _on_inv_equip_current,
		"on_equip_weapon": _on_inv_equip_weapon,
		"on_equip_global": _on_inv_equip_global,
		"on_open_shop": _on_inv_open_shop,
		"on_inspect": _on_inv_inspect,
		"on_trade_up": _on_inv_trade_up,
		"on_sell_market": _on_inv_sell_market,
		"on_refresh": _render_inventory,
		"on_close": _on_inventory_close,
	}
	InventoryUI.build_view(inventory_vbox, _inv_state, cbs)

func _on_inv_select_weapon(wid: String) -> void:
	var target_w := wid if GameData.WEAPONS.has(wid) else GameData.get_equipped_weapon()
	_inv_state["weapon_id"] = target_w
	_inv_state["preview_skin_id"] = GameData.get_weapon_skin_id(target_w)
	_inv_state["confirm_trade_up"] = false
	_inv_state["notice"] = ""
	_inv_state["notice_err"] = false
	_inv_state["_scroll_wep_to_sel"] = true
	_inv_state["_skin_scroll"] = 0
	_inv_state["_preview_flash"] = true
	_render_inventory()

func _on_inv_preview_skin(sid: String) -> void:
	if not GameData.WEAPON_SKINS.has(sid):
		return
	_inv_state["preview_skin_id"] = sid
	_inv_state["confirm_trade_up"] = false
	_inv_state["notice"] = ""
	_inv_state["notice_err"] = false
	_inv_state["_preview_flash"] = true
	_render_inventory()

func _on_inv_equip_current() -> void:
	var wid := str(_inv_state.get("weapon_id", GameData.get_equipped_weapon()))
	if not GameData.WEAPONS.has(wid):
		wid = "pistol"
	var sid := str(_inv_state.get("preview_skin_id", GameData.get_weapon_skin_id(wid)))
	if not GameData.WEAPON_SKINS.has(sid):
		sid = "standard"
	if sid != "standard" and not bool(GameData.save_data.get("owned_skins", {}).get(sid, false)):
		AudioSynth.play_purchase(false)
		_inv_state["notice"] = "Skin %s bloqueada! Abra Caixas ou Mercado P2P." % str(GameData.get_skin_bonuses(sid)["name"])
		_inv_state["notice_err"] = true
		_render_inventory()
		return
	GameData.set_equipped_loadout(wid, sid, true)
	AudioSynth.play_weapon_equip()
	var sname := "Padrão" if sid == "standard" else str(GameData.get_skin_bonuses(sid)["name"])
	_inv_state["notice"] = "Equipado: %s (%s)" % [str(GameData.WEAPONS[wid]["name"]), sname]
	_inv_state["notice_err"] = false
	_inv_state["_equip_flash"] = true
	_inv_state["_skin_scroll"] = 0
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.refresh_equipped_weapon(wid)
	_render_inventory()

func _on_inv_open_shop(sid: String) -> void:
	var sk := GameData.get_skin_bonuses(sid)
	_deactivate_gunsmith_stage()
	inventory_overlay.visible = false
	_on_shop_pressed()
	if is_instance_valid(shop_title_lbl):
		shop_title_lbl.text = "OBTENHA A SKIN %s ABRINDO CAIXAS!" % str(sk["name"]).to_upper()

func _on_inv_sell_market(uid: String) -> void:
	_deactivate_gunsmith_stage()
	inventory_overlay.visible = false
	_market_state["tab"] = "sell"
	_market_state["sell_uid"] = uid
	if not MarketService.is_logged_in():
		_on_market_pressed()
	else:
		await _open_market_view("sell")

func _on_inv_filter(updates: Dictionary) -> void:
	for k in updates.keys():
		_inv_state[k] = updates[k]
	_render_inventory()

func _on_inv_inspect(entry: Dictionary) -> void:
	_inspect_return_to = "inventory"
	_deactivate_gunsmith_stage()
	inventory_overlay.visible = false
	_ensure_inspector().open_inspection(
		str(entry.get("weapon_id", "ak47")),
		str(entry.get("skin_id", "standard")),
		int(entry.get("serial", 0)),
		float(entry.get("float_val", 0.0))
	)

func _on_inspect_closed() -> void:
	if inspector_3d != null and is_instance_valid(inspector_3d):
		inspector_3d.visible = false
	if _inspect_return_to == "shop":
		shop_overlay.visible = true
		_render_shop()
	elif _inspect_return_to == "market":
		market_overlay.visible = true
		_render_market()
	else:
		inventory_overlay.visible = true
		_render_inventory()

func _open_inspect_from_shop(wid: String, sid: String) -> void:
	_inspect_return_to = "shop"
	shop_overlay.visible = false
	_ensure_inspector().open_inspection(wid, sid, 0, 0.0)

func _on_inv_equip_weapon(wid: String, sid: String) -> void:
	_inv_state["weapon_id"] = wid
	_inv_state["preview_skin_id"] = sid
	_on_inv_equip_current()

func _on_inv_equip_global(sid: String) -> void:
	GameData.save_data["equipped_skin"] = sid
	for wid in GameData.WEAPONS.keys():
		GameData.save_data["skin_by_weapon"][wid] = sid
	var cur_w := str(_inv_state.get("weapon_id", GameData.get_equipped_weapon()))
	GameData.set_equipped_loadout(cur_w, sid, true)
	AudioSynth.play_weapon_equip()
	_inv_state["preview_skin_id"] = sid
	_inv_state["notice"] = "Skin %s equipada globalmente!" % str(GameData.get_skin_bonuses(sid)["name"])
	_inv_state["notice_err"] = false
	_inv_state["_equip_flash"] = true
	_inv_state["_skin_scroll"] = 0
	if is_instance_valid(_lobby_diorama):
		_lobby_diorama.refresh_equipped_weapon(cur_w)
	_render_inventory()

func _on_inv_trade_up() -> void:
	_inv_state["confirm_trade_up"] = false
	var res: Dictionary = GameData.do_trade_up()
	if bool(res.get("ok", false)):
		AudioSynth.play_purchase(true)
		var it: Dictionary = res["item"]
		_inv_state["weapon_id"] = str(it.get("weapon_id", _inv_state.get("weapon_id", "ak47")))
		_inv_state["preview_skin_id"] = str(it["skin_id"])
		_inv_state["notice"] = "Melhorar Troca: obteve %s (%s #%d)!" % [str(GameData.get_skin_bonuses(str(it["skin_id"]))["name"]), str(res["rarity"]), int(it["serial"])]
		_inv_state["notice_err"] = false
		_inv_state["_preview_flash"] = true
	else:
		AudioSynth.play_purchase(false)
		_inv_state["notice"] = str(res.get("error", "Falha na troca."))
		_inv_state["notice_err"] = true
	call_deferred("_render_inventory")

func _on_inventory_close() -> void:
	_deactivate_gunsmith_stage()
	inventory_overlay.visible = false
	apply_graphics_and_audio_settings()
	_show_main_menu()

func _restore_pause_if_in_match() -> void:
	if in_match and not shop_overlay.visible and not gameover_overlay.visible and not controls_overlay.visible and not settings_overlay.visible:
		modal_backdrop.visible = true
		pause_overlay.visible = true

func _on_controls_pressed() -> void:
	settings_overlay.visible = false
	pause_overlay.visible = false
	modal_backdrop.visible = true
	controls_overlay.visible = true

func _on_close_controls_pressed() -> void:
	controls_overlay.visible = false
	modal_backdrop.visible = settings_overlay.visible
	_restore_pause_if_in_match()

func _sync_settings_widgets() -> void:
	var is_web := OS.has_feature("web")
	var fx_def := not is_web
	sens_slider.value = float(GameData.save_data.get("sensitivity", 0.0022)) * 1000.0
	fov_slider.value = float(GameData.save_data.get("fov", 78.0))
	upscale_slider.value = round(float(GameData.save_data.get("render_scale", 0.65 if is_web else 0.75)) * 100.0)
	quality_option.selected = clampi(int(GameData.save_data.get("graphics_quality", 0 if is_web else 1)), 0, 2)
	quality_option.disabled = false
	show_fps_check.button_pressed = bool(GameData.save_data.get("show_fps", true))
	motion_blur_check.button_pressed = bool(GameData.save_data.get("motion_blur", fx_def))
	fxaa_check.button_pressed = bool(GameData.save_data.get("fx_aa", fx_def))
	glow_bloom_check.button_pressed = bool(GameData.save_data.get("fx_glow", fx_def))
	screen_shake_check.button_pressed = bool(GameData.save_data.get("fx_shake", fx_def))
	particles_check.button_pressed = bool(GameData.save_data.get("fx_particles", fx_def))
	volume_slider.value = round(float(GameData.save_data.get("master_volume", 0.85)) * 100.0)
	mute_audio_check.button_pressed = bool(GameData.save_data.get("sfx_muted", false))
	invert_y_check.button_pressed = bool(GameData.save_data.get("invert_y", false))
	_update_settings_labels()

func _update_settings_labels() -> void:
	if is_instance_valid(sens_lbl):
		sens_lbl.text = "Sensibilidade do Mouse: %.1f" % float(sens_slider.value)
	if is_instance_valid(fov_lbl):
		fov_lbl.text = "Campo de Visão (FOV): %d°" % int(round(fov_slider.value))
	if is_instance_valid(upscale_lbl):
		var pct := int(round(upscale_slider.value))
		var tag := "Desempenho Máx" if pct <= 60 else ("Equilibrado" if pct <= 80 else ("Qualidade" if pct < 100 else "Nativo"))
		upscale_lbl.text = "Escala 3D (Upscale / FSR): %d%% (%s)" % [pct, tag]
	if is_instance_valid(vol_lbl):
		vol_lbl.text = "Volume Geral (SFX): %d%%" % int(round(volume_slider.value))

func apply_graphics_and_audio_settings() -> void:
	var muted := bool(GameData.save_data.get("sfx_muted", false))
	var vol := clampf(float(GameData.save_data.get("master_volume", 0.85)), 0.0, 1.0)
	AudioSynth.set_master_volume(0.0 if muted else vol)
	var is_web := OS.has_feature("web")
	var fx_def := not is_web
	if is_web:
		if not GameData.save_data.has("graphics_quality"):
			GameData.save_data["graphics_quality"] = 0
		GameData.save_data["render_scale"] = clampf(float(GameData.save_data.get("render_scale", 0.65)), 0.50, 1.0)
	var vp := get_viewport()
	if vp:
		var rscale := clampf(float(GameData.save_data.get("render_scale", 0.65 if is_web else 0.75)), 0.50, 1.0)
		var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_compat else Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = rscale
		var gq := clampi(int(GameData.save_data.get("graphics_quality", 0 if is_web else 1)), 0, 2)
		vp.msaa_3d = Viewport.MSAA_2X if (gq >= 2 and not is_web) else Viewport.MSAA_DISABLED
		var fxaa_on := bool(GameData.save_data.get("fx_aa", fx_def))
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa_on else Viewport.SCREEN_SPACE_AA_DISABLED
		if is_web:
			vp.use_debanding = false
			vp.use_occlusion_culling = true
			vp.mesh_lod_threshold = 2.0
	if active_hud and is_instance_valid(active_hud):
		active_hud.hud_sway_enabled = bool(GameData.save_data.get("fx_shake", fx_def))
		var mb_node := active_hud.get_node_or_null("DusklineMotionBlur") as CanvasItem
		if mb_node != null:
			mb_node.visible = bool(GameData.save_data.get("motion_blur", fx_def))
	if active_world and is_instance_valid(active_world):
		if active_world.has_method("apply_graphics_quality"):
			active_world.apply_graphics_quality()
		if active_world.has_node("FPSPlayer"):
			var p := active_world.get_node("FPSPlayer")
			if p.has_method("apply_graphics_settings"):
				p.apply_graphics_settings()

func _on_settings_pressed() -> void:
	controls_overlay.visible = false
	pause_overlay.visible = false
	_sync_settings_widgets()
	modal_backdrop.visible = true
	settings_overlay.visible = true

func _on_reset_settings_pressed() -> void:
	var is_web := OS.has_feature("web")
	var fx_def := not is_web
	sens_slider.value = 2.2
	fov_slider.value = 78.0
	upscale_slider.value = 65.0 if is_web else 75.0
	quality_option.selected = 0 if is_web else 1
	show_fps_check.button_pressed = true
	motion_blur_check.button_pressed = fx_def
	fxaa_check.button_pressed = fx_def
	glow_bloom_check.button_pressed = fx_def
	screen_shake_check.button_pressed = fx_def
	particles_check.button_pressed = fx_def
	volume_slider.value = 85.0
	mute_audio_check.button_pressed = false
	invert_y_check.button_pressed = false
	_update_settings_labels()
	AudioSynth.set_master_volume(0.85)
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 0.65 if is_web else 0.75

func _on_cancel_settings_pressed() -> void:
	apply_graphics_and_audio_settings()
	settings_overlay.visible = false
	modal_backdrop.visible = controls_overlay.visible
	_restore_pause_if_in_match()

func _on_close_settings_pressed() -> void:
	GameData.save_data["sensitivity"] = float(sens_slider.value) / 1000.0
	GameData.save_data["fov"] = float(fov_slider.value)
	GameData.save_data["render_scale"] = clampf(float(upscale_slider.value) / 100.0, 0.50, 1.0)
	GameData.save_data["graphics_quality"] = clampi(quality_option.selected, 0, 2)
	GameData.save_data["show_fps"] = bool(show_fps_check.button_pressed)
	GameData.save_data["motion_blur"] = bool(motion_blur_check.button_pressed)
	GameData.save_data["fx_aa"] = bool(fxaa_check.button_pressed)
	GameData.save_data["fx_glow"] = bool(glow_bloom_check.button_pressed)
	GameData.save_data["fx_shake"] = bool(screen_shake_check.button_pressed)
	GameData.save_data["fx_particles"] = bool(particles_check.button_pressed)
	GameData.save_data["master_volume"] = clampf(float(volume_slider.value) / 100.0, 0.0, 1.0)
	GameData.save_data["sfx_muted"] = bool(mute_audio_check.button_pressed)
	GameData.save_data["invert_y"] = bool(invert_y_check.button_pressed)
	apply_graphics_and_audio_settings()
	GameData.write_save()
	settings_overlay.visible = false
	modal_backdrop.visible = controls_overlay.visible
	_restore_pause_if_in_match()

func _on_quit_pressed() -> void:
	get_tree().quit()
