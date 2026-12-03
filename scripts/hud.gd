extends CanvasLayer

const TacticalIconScript := preload("res://scripts/ui/tactical_icon.gd")

@export var hud_sway_enabled: bool = true
@export var radar_enabled: bool = true

@onready var hud_motion_root: Control = %HUDMotionRoot
@onready var operator_card: Control = %OperatorCard
@onready var bars_column: VBoxContainer = %BarsColumn
@onready var hp_bar: ProgressBar = %HealthBar
@onready var hp_lbl: Label = %HealthLabel
@onready var perk_badges_row: HBoxContainer = %PerkBadgesRow
@onready var perks_lbl: Label = %PerksLabel
@onready var round_row: HBoxContainer = %RoundRow
@onready var round_num_lbl: Label = %RoundNumLabel
@onready var round_sub_lbl: Label = %RoundSubLabel

@onready var points_lbl: Label = %PointsLabel
@onready var pts_popup_lbl: Label = %PointsPopupLabel

@onready var bottom_right_corner: Control = %BottomRightAmmoCorner
@onready var weapon_name_lbl: Label = %WeaponNameLabel
@onready var rarity_lbl: Label = %RarityLabel
@onready var rarity_line: ColorRect = %RarityAccentLine
@onready var ammo_lbl: Label = %AmmoLabel
@onready var reserve_lbl: Label = %ReserveAmmoLabel
@onready var weapon_icon: TextureRect = %WeaponIcon
@onready var secondary_lbl: Label = %SecondaryLabel
@onready var supply_icons_row: HBoxContainer = %SupplyIconsRow
@onready var supply_lbl: Label = %SupplyLabel

@onready var interact_lbl: Label = %InteractPromptLabel
@onready var toast_lbl: Label = %ToastLabel
@onready var hitmarker: Label = %HitmarkerLabel
@onready var powerup_lbl: Label = %PowerupLabel
@onready var blood_flash: ColorRect = %BloodFlash
@onready var cross_group: Control = %CrosshairGroup
@onready var cross_top: ColorRect = %CrossTop
@onready var cross_bot: ColorRect = %CrossBot
@onready var cross_left: ColorRect = %CrossLeft
@onready var cross_right: ColorRect = %CrossRight
@onready var reload_bar: ProgressBar = %ReloadBar

var _player_ref: Node = null
var _world_ref: Node = null

var _toast_timer: float = 0.0
var _hit_timer: float = 0.0
var _hit_max_time: float = 0.12
var _blood_alpha: float = 0.0
var _low_hp_pulse: float = 0.0
var _nuke_alpha: float = 0.0
var _dir_dmg_timer: float = 0.0
var _round_banner_timer: float = 0.0
var _round_flash_timer: float = 0.0
var _last_banner_round: int = 0

var _last_hp: float = 100.0
var _last_max_hp: float = 100.0
var _last_points: int = -1
var _hit_spawned_pts_frame: int = -1
var _last_icon_key: String = ""
var _last_perks_sig: String = "__init__"
var _last_mag: int = -1
var _last_wep_id: String = ""
var _ammo_kick_scale: float = 1.0
var _last_medkit: int = -1
var _last_grenades: int = -1

var _hp_lag_bar: ProgressBar = null
var _hp_lag_tween: Tween = null
var _hp_fill_sb: StyleBoxFlat = null
var _hp_bg_sb: StyleBoxFlat = null
var _stamina_bar: ProgressBar = null
var _stamina_fill_sb: StyleBoxFlat = null

var _blood_vignette: TextureRect = null
var _ads_vignette: TextureRect = null
var _nuke_flash: ColorRect = null
var _dir_dmg_arc: Control = null
var _crosshair_ctrl: Control = null
var _sniper_scope_ctrl: Control = null
var _hit_dash_ctrl: Control = null
var _low_ammo_hint: PanelContainer = null

var _compass_ctrl: Control = null
var _compass_poi_lbl: Label = null
var _unlock_banner: PanelContainer = null
var _unlock_title_lbl: Label = null
var _unlock_sub_lbl: Label = null
var _unlock_banner_timer: float = 0.0
var _fps_lbl: Label = null
var _f3_diag_panel: PanelContainer = null
var _f3_diag_lbl: Label = null
var _f3_diag_visible: bool = false
var _ping_lbl: Label = null
var _ping_probe_timer: float = 0.2
var _hud_aux_timer: float = 0.0
var _web_low_fps_streak: int = 0
var _web_high_fps_streak: int = 0
var _fps_timer: float = 0.0

var _op_backdrop: Control = null
var _wep_backdrop: Control = null
var _round_prefix_lbl: Label = null
var _tally_icon: TacticalIconScript = null
var _zombie_skull_icon: TacticalIconScript = null

var _round_banner_panel: VBoxContainer = null
var _round_banner_lbl: Label = null
var _round_banner_sub: Label = null
var _round_banner_detail: Label = null
var _round_banner_threat: Label = null
var _round_banner_rule: ColorRect = null
var _next_wave_box: VBoxContainer = null
var _next_wave_num: Label = null
var _intermission_active: bool = false
var _defense_wheel: Control = null
var _defense_wheel_open: bool = false
var _defense_place_hint: Label = null

var _revive_lbl: Label = null
var _revive_bar: ProgressBar = null
var _spectate_lbl: Label = null

var _interact_pill: PanelContainer = null
var _interact_key_panel: PanelContainer = null
var _interact_key_lbl: Label = null
var _interact_action_lbl: Label = null
var _interact_cost_lbl: Label = null
var _interact_hold_bar: ProgressBar = null
var _interact_target_visible: bool = false
var _interact_fade: float = 0.0
var _last_prompt_raw: String = "__init__"
var _last_prompt_affordable: bool = true

var _perk_slots: Dictionary = {}
var _supply_slots: Dictionary = {}
var _powerup_slots: Dictionary = {}
var _powerup_badges_row: HBoxContainer = null
var _score_popups: Array[Dictionary] = []
var _score_pool_idx: int = 0
var _feed_vbox: VBoxContainer = null
var _feed_slots: Array[Dictionary] = []
var _feed_items: Array[Dictionary] = []

var _scoreboard_panel: PanelContainer = null
var _scoreboard_lbl: Label = null
var _sb_refresh_timer: float = 0.0
var force_scoreboard: bool = false

var _sway_pos: Vector2 = Vector2.ZERO
var _prev_yaw: float = 0.0
var _prev_pitch: float = 0.0
var _compass_yaw_deg: float = -999.0
var _compass_obj_cache: String = ""
var _radar_ctrl: Control = null
var _radar_refresh_timer: float = 0.0
var _downed_pill: PanelContainer = null
var _downed_pill_lbl: Label = null

class GradientBackdropControl:
	extends Control
	var flip_rtl: bool = false
	var base_color: Color = Color(0.03, 0.04, 0.06, 0.72)
	var accent_color: Color = Color(0.22, 0.74, 0.97, 0.92)
	var accent_width: float = 2.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		if s.x <= 2.0 or s.y <= 2.0:
			return
		var c_solid := base_color
		var c_zero := Color(base_color.r, base_color.g, base_color.b, 0.0)
		var c_left := c_zero if flip_rtl else c_solid
		var c_right := c_solid if flip_rtl else c_zero
		var pts := PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0.0), s, Vector2(0.0, s.y)])
		var cols := PackedColorArray([c_left, c_right, c_right, c_left])
		draw_polygon(pts, cols)
		var ax := (s.x - accent_width) if flip_rtl else 0.0
		draw_rect(Rect2(Vector2(ax, 0.0), Vector2(accent_width, s.y)), accent_color, true)

class StaminaSegmentOverlay:
	extends Control
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var s := size
		if s.x <= 8.0 or s.y <= 1.0:
			return
		var gap_col := Color(0.02, 0.03, 0.05, 0.92)
		for i in [1, 2, 3]:
			var x := roundf(s.x * (float(i) * 0.25))
			draw_rect(Rect2(Vector2(x - 1.0, 0.0), Vector2(2.0, s.y)), gap_col, true)

class TacticalCrosshairControl:
	extends Control
	var gap: float = 6.5
	var tick_len: float = 9.0
	var core_col: Color = Color(0.95, 0.98, 1.0, 0.96)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var ol := Color(0.0, 0.0, 0.0, 0.88)
		var g := gap
		var tl := tick_len
		# 1px dark outline behind center pip and all 4 ticks
		draw_rect(Rect2(c - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), ol, true)
		draw_rect(Rect2(Vector2(c.x - 2.0, c.y - g - tl - 1.0), Vector2(4.0, tl + 2.0)), ol, true)
		draw_rect(Rect2(Vector2(c.x - 2.0, c.y + g - 1.0), Vector2(4.0, tl + 2.0)), ol, true)
		draw_rect(Rect2(Vector2(c.x - g - tl - 1.0, c.y - 2.0), Vector2(tl + 2.0, 4.0)), ol, true)
		draw_rect(Rect2(Vector2(c.x + g - 1.0, c.y - 2.0), Vector2(tl + 2.0, 4.0)), ol, true)
		# High-contrast inner core
		draw_rect(Rect2(c - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), core_col, true)
		draw_rect(Rect2(Vector2(c.x - 1.0, c.y - g - tl), Vector2(2.0, tl)), core_col, true)
		draw_rect(Rect2(Vector2(c.x - 1.0, c.y + g), Vector2(2.0, tl)), core_col, true)
		draw_rect(Rect2(Vector2(c.x - g - tl, c.y - 1.0), Vector2(tl, 2.0)), core_col, true)
		draw_rect(Rect2(Vector2(c.x + g, c.y - 1.0), Vector2(tl, 2.0)), core_col, true)

class SniperScopeOverlayControl:
	extends Control
	var scope_alpha: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if scope_alpha <= 0.01:
			return
		var s := size
		var c := s * 0.5
		var rad := minf(s.x, s.y) * 0.36
		var bezel_w := maxf(24.0, rad * 0.14)
		var outer_r := rad + bezel_w
		var dark := Color(0.015, 0.018, 0.024, 0.98 * scope_alpha)

		# Solid black peripheral mask outside the scope bezel (4 rectangles + corner fill ring)
		if c.x - outer_r > 0.0:
			draw_rect(Rect2(0.0, 0.0, c.x - outer_r + 2.0, s.y), dark, true)
			draw_rect(Rect2(c.x + outer_r - 2.0, 0.0, s.x - (c.x + outer_r) + 2.0, s.y), dark, true)
		if c.y - outer_r > 0.0:
			draw_rect(Rect2(c.x - outer_r, 0.0, outer_r * 2.0, c.y - outer_r + 2.0), dark, true)
			draw_rect(Rect2(c.x - outer_r, c.y + outer_r - 2.0, outer_r * 2.0, s.y - (c.y + outer_r) + 2.0), dark, true)
		# Fill curved corners cleanly with thick dark ring outside outer_r
		var corner_pad := maxf(s.x, s.y) * 0.40
		draw_arc(c, outer_r + corner_pad * 0.5 - 2.0, 0.0, TAU, 64, dark, corner_pad, true)

		# Metallic dark scope housing ring + subtle inner rim highlight
		draw_arc(c, rad + bezel_w * 0.5, 0.0, TAU, 64, Color(0.06, 0.07, 0.09, 0.99 * scope_alpha), bezel_w, true)
		draw_arc(c, rad + 2.0, 0.0, TAU, 64, Color(0.22, 0.25, 0.30, 0.55 * scope_alpha), 3.0, true)
		draw_arc(c, rad - 1.5, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.85 * scope_alpha), 3.0, true)

		# Fine black mil-dot stadia hairlines (CoD Sniper Scope)
		var line_col := Color(0.02, 0.02, 0.03, 0.95 * scope_alpha)
		var heavy_col := Color(0.02, 0.02, 0.03, 0.98 * scope_alpha)
		var inner_gap := 14.0
		var thick_start := rad * 0.52
		# Thin hairlines
		draw_line(Vector2(c.x - rad, c.y), Vector2(c.x - inner_gap, c.y), line_col, 1.5, true)
		draw_line(Vector2(c.x + inner_gap, c.y), Vector2(c.x + rad, c.y), line_col, 1.5, true)
		draw_line(Vector2(c.x, c.y - rad), Vector2(c.x, c.y - inner_gap), line_col, 1.5, true)
		draw_line(Vector2(c.x, c.y + inner_gap), Vector2(c.x, c.y + rad), line_col, 1.5, true)
		# Heavy outer posts (left, right, bottom)
		draw_line(Vector2(c.x - rad, c.y), Vector2(c.x - thick_start, c.y), heavy_col, 4.2, true)
		draw_line(Vector2(c.x + thick_start, c.y), Vector2(c.x + rad, c.y), heavy_col, 4.2, true)
		draw_line(Vector2(c.x, c.y + thick_start), Vector2(c.x, c.y + rad), heavy_col, 4.2, true)
		# Mil-dot range ticks along horizontal & vertical hairlines
		for mi in [1, 2, 3]:
			var off := float(mi) * (rad * 0.14)
			var th := 4.0 if mi != 2 else 6.0
			draw_line(Vector2(c.x - off, c.y - th), Vector2(c.x - off, c.y + th), line_col, 1.4, true)
			draw_line(Vector2(c.x + off, c.y - th), Vector2(c.x + off, c.y + th), line_col, 1.4, true)
			draw_line(Vector2(c.x - th, c.y + off), Vector2(c.x + th, c.y + off), line_col, 1.4, true)

		# Glowing red illuminated center reticle dot + soft halo
		draw_circle(c, 9.5, Color(1.0, 0.12, 0.18, 0.24 * scope_alpha))
		draw_circle(c, 4.2, Color(1.0, 0.18, 0.22, 0.85 * scope_alpha))
		draw_circle(c, 2.0, Color(1.0, 0.92, 0.92, 0.98 * scope_alpha))

class HitDashControl:
	extends Control
	var dash_col: Color = Color.WHITE
	var double_mark: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var inner := 5.5
		var outer := 13.5
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var d := Vector2(sx, sy).normalized()
				draw_line(c + d * inner, c + d * outer, Color(0, 0, 0, 0.72), 4.0, true)
				draw_line(c + d * inner, c + d * outer, dash_col, 2.2, true)
				if double_mark:
					draw_line(c + d * (outer + 3.2), c + d * (outer + 8.5), Color(0, 0, 0, 0.65), 3.6, true)
					draw_line(c + d * (outer + 3.2), c + d * (outer + 8.5), dash_col, 2.0, true)

class DirectionalDamageArcControl:
	extends Control
	var arc_alpha: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if arc_alpha <= 0.01:
			return
		var c := size * 0.5
		var rad := 142.0
		var center_ang := -PI * 0.5
		var glow_col := Color(0.82, 0.06, 0.08, arc_alpha * 0.34)
		var core_col := Color(0.95, 0.14, 0.14, arc_alpha * 0.92)
		draw_arc(c, rad, center_ang - 0.34, center_ang + 0.34, 18, glow_col, 14.0, true)
		draw_arc(c, rad, center_ang - 0.24, center_ang + 0.24, 16, core_col, 4.5, true)
		var tip := c + Vector2(cos(center_ang), sin(center_ang)) * (rad + 8.0)
		var b_l := c + Vector2(cos(center_ang - 0.08), sin(center_ang - 0.08)) * (rad - 1.0)
		var b_r := c + Vector2(cos(center_ang + 0.08), sin(center_ang + 0.08)) * (rad - 1.0)
		draw_colored_polygon(PackedVector2Array([tip, b_r, b_l]), core_col)

class TacticalCompassControl:
	extends Control
	var yaw_deg: float = 0.0
	var obj_valid: bool = false
	var obj_deg: float = 0.0
	var obj_dist: int = 0
	var obj_label: String = ""
	var obj_color: Color = Color("#F59E0B")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		if s.x <= 40.0 or s.y <= 10.0:
			return
		var cx := s.x * 0.5
		var half_w := s.x * 0.5
		var rule_y := 27.0
		# Soft edge-faded horizontal dark gradient backing
		var c_edge := Color(0.03, 0.04, 0.06, 0.0)
		var c_mid := Color(0.03, 0.04, 0.06, 0.58)
		var x1 := s.x * 0.14
		var x2 := s.x * 0.86
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(x1, 0), Vector2(x1, s.y), Vector2(0, s.y)]), PackedColorArray([c_edge, c_mid, c_mid, c_edge]))
		draw_polygon(PackedVector2Array([Vector2(x1, 0), Vector2(x2, 0), Vector2(x2, s.y), Vector2(x1, s.y)]), PackedColorArray([c_mid, c_mid, c_mid, c_mid]))
		draw_polygon(PackedVector2Array([Vector2(x2, 0), Vector2(s.x, 0), s, Vector2(x2, s.y)]), PackedColorArray([c_mid, c_edge, c_edge, c_mid]))
		draw_line(Vector2(x1, rule_y), Vector2(x2, rule_y), Color(1.0, 1.0, 1.0, 0.16), 1.0)
		draw_line(Vector2(0.0, rule_y), Vector2(x1, rule_y), Color(1.0, 1.0, 1.0, 0.05), 1.0)
		draw_line(Vector2(x2, rule_y), Vector2(s.x, rule_y), Color(1.0, 1.0, 1.0, 0.05), 1.0)

		var fnt := ThemeDB.fallback_font
		# Top header band: exact center numeric bearing + triangle pointer (never overlaps POI distance)
		if fnt != null:
			var deg_str := "%d°" % int(round(fposmod(yaw_deg, 360.0)))
			var dw := fnt.get_string_size(deg_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(fnt, Vector2(cx - dw * 0.5 + 1.0, 10.0), deg_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.72))
			draw_string(fnt, Vector2(cx - dw * 0.5, 9.0), deg_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.98, 1.0, 0.92))
		var tri := PackedVector2Array([Vector2(cx - 4.0, 11.5), Vector2(cx + 4.0, 11.5), Vector2(cx, 16.5)])
		draw_colored_polygon(tri, Color("#FACC15"))

		var span_deg := 95.0
		var px_per_deg := half_w / span_deg
		var card_names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
		for step_deg in range(0, 360, 15):
			var diff := wrapf(float(step_deg) - yaw_deg, -180.0, 180.0)
			if absf(diff) > span_deg:
				continue
			var px := cx + diff * px_per_deg
			var edge_a := clampf(1.0 - pow(absf(diff) / span_deg, 2.2), 0.0, 1.0)
			var is_major := (step_deg % 45 == 0)
			var tick_h := 7.0 if is_major else 3.5
			var tick_col := Color(0.95, 0.97, 1.0, (0.76 if is_major else 0.36) * edge_a)
			draw_line(Vector2(px, rule_y - tick_h), Vector2(px, rule_y), tick_col, 1.5 if is_major else 1.0)
			if is_major and fnt != null:
				var lbl: String = card_names[step_deg]
				var fs := 11 if (step_deg % 90 == 0) else 9
				var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var is_card_prime := (step_deg % 90 == 0)
				var tcol := Color(0.98, 0.80, 0.25, 0.94 * edge_a) if is_card_prime else Color(0.84, 0.88, 0.94, 0.80 * edge_a)
				if absf(diff) > 13.0:
					draw_string(fnt, Vector2(px - tw * 0.5, rule_y - 9.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)

		# Bottom band: Amber/Purple/Red geometric diamond objective POI + distance
		if obj_valid:
			var odiff := wrapf(obj_deg - yaw_deg, -180.0, 180.0)
			var clamped_diff := clampf(odiff, -(span_deg - 12.0), span_deg - 12.0)
			var ox := cx + clamped_diff * px_per_deg
			var oy := rule_y
			var d_sz := 6.0
			var dm := PackedVector2Array([
				Vector2(ox, oy - d_sz),
				Vector2(ox + d_sz, oy),
				Vector2(ox, oy + d_sz),
				Vector2(ox - d_sz, oy),
			])
			draw_colored_polygon(dm, obj_color)
			var dm_border := dm.duplicate()
			dm_border.append(dm[0])
			draw_polyline(dm_border, Color(0.02, 0.03, 0.05, 0.95), 1.4, true)
			if fnt != null:
				var dist_str := "%dm" % obj_dist if obj_label == "" else ("%s %dm" % [obj_label, obj_dist])
				var mw := fnt.get_string_size(dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var tx := clampf(ox - mw * 0.5, 8.0, s.x - mw - 8.0)
				draw_string(fnt, Vector2(tx + 1.0, 44.0), dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.80))
				draw_string(fnt, Vector2(tx, 43.0), dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, obj_color.lightened(0.20))

class TacticalRadarControl:
	extends Control
	var world_ref: Node = null
	var player_ref: Node = null
	var wall_segments: Array[Vector4] = []
	var max_range_m: float = 26.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func cache_world_walls(world: Node) -> void:
		wall_segments.clear()
		if not is_instance_valid(world) or not ("_registered_walls" in world):
			return
		for wrec in world._registered_walls:
			var along_x := bool(wrec.get("along_x", true))
			var fx := float(wrec.get("fixed", 0.0))
			var s0 := float(wrec.get("span_start", 0.0))
			var s1 := float(wrec.get("span_end", 0.0))
			var ops: Array = []
			for op in wrec.get("openings", []):
				if op is Dictionary:
					ops.append(op)
			ops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("center", 0.0)) < float(b.get("center", 0.0)))
			var cur := s0
			for op in ops:
				var opd: Dictionary = op
				var oc := float(opd.get("center", 0.0))
				var kind := str(opd.get("kind", "window"))
				var ow := float(opd.get("width", 2.20 if kind == "window" else 4.50))
				var oa := clampf(oc - ow * 0.5, s0, s1)
				var ob := clampf(oc + ow * 0.5, oa, s1)
				if oa - cur > 0.25:
					wall_segments.append(Vector4(cur, fx, oa, fx) if along_x else Vector4(fx, cur, fx, oa))
				cur = maxf(cur, ob)
			if s1 - cur > 0.25:
				wall_segments.append(Vector4(cur, fx, s1, fx) if along_x else Vector4(fx, cur, fx, s1))
		queue_redraw()

	static func _clip_seg_circle(a: Vector2, b: Vector2, r: float) -> Array[Vector2]:
		var d := b - a
		var aa := d.length_squared()
		if aa < 0.0001:
			return [a, b] if a.length() <= r else []
		var bb := 2.0 * a.dot(d)
		var cc := a.length_squared() - r * r
		var disc := bb * bb - 4.0 * aa * cc
		if disc <= 0.0:
			return []
		var sq := sqrt(disc)
		var t0 := clampf((-bb - sq) / (2.0 * aa), 0.0, 1.0)
		var t1 := clampf((-bb + sq) / (2.0 * aa), 0.0, 1.0)
		if t0 >= t1:
			return []
		return [a + d * t0, a + d * t1]

	func _draw() -> void:
		if not is_instance_valid(player_ref) or not ("global_position" in player_ref):
			return
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 6.0
		var px_per_m := rad / max_range_m

		# Dark tactical circular container + subtle range rings + 42deg FOV wedge
		draw_circle(c, rad + 2.0, Color(0.025, 0.035, 0.055, 0.76))
		draw_arc(c, rad, 0.0, TAU, 48, Color(0.75, 0.85, 0.96, 0.20), 1.5, true)
		draw_arc(c, rad * 0.5, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.07), 1.0, true)
		var cone_len := rad * 0.88
		var cone_a := deg_to_rad(28.0)
		draw_colored_polygon(PackedVector2Array([
			c,
			c + Vector2(-sin(cone_a), -cos(cone_a)) * cone_len,
			c + Vector2(sin(cone_a), -cos(cone_a)) * cone_len,
		]), Color(0.35, 0.72, 0.98, 0.08))

		var yaw := float(player_ref.yaw) if "yaw" in player_ref else 0.0
		var p_pos: Vector3 = (player_ref as Node3D).global_position
		var p_xz := Vector2(p_pos.x, p_pos.z)
		var fwd_xz := Vector2(-sin(yaw), -cos(yaw))
		var rgt_xz := Vector2(cos(yaw), -sin(yaw))

		var to_radar := func(w_xz: Vector2) -> Vector2:
			var d := w_xz - p_xz
			return Vector2(d.dot(rgt_xz), -d.dot(fwd_xz)) * px_per_m

		# Architectural map walls clipped cleanly inside radar perimeter
		var wall_col := Color(0.72, 0.80, 0.92, 0.56)
		for ws in wall_segments:
			var a: Vector2 = to_radar.call(Vector2(ws.x, ws.y))
			var b: Vector2 = to_radar.call(Vector2(ws.z, ws.w))
			var clipped := _clip_seg_circle(a, b, rad - 2.0)
			if clipped.size() == 2:
				draw_line(c + clipped[0], c + clipped[1], wall_col, 1.8, true)

		if is_instance_valid(world_ref):
			# Unbought Doors (amber dashed blocker bars)
			if "doors" in world_ref:
				for d in world_ref.doors:
					if not bool(d.get("opened", true)) and is_instance_valid(d.get("node")):
						var dpos := (d["node"] as Node3D).global_position
						var rp: Vector2 = to_radar.call(Vector2(dpos.x, dpos.z))
						if rp.length() <= rad - 3.0:
							draw_rect(Rect2(c + rp - Vector2(3.5, 1.5), Vector2(7.0, 3.0)), Color("#F59E0B"), true)

			# Unbought Perks (tiny colored tactical pips)
			if "perks" in world_ref and "active_perks" in player_ref:
				for pk in world_ref.perks:
					if not bool(player_ref.active_perks.get(pk.get("id", ""), false)) and is_instance_valid(pk.get("node")):
						var pkp := (pk["node"] as Node3D).global_position
						var rp: Vector2 = to_radar.call(Vector2(pkp.x, pkp.z))
						if rp.length() <= rad - 3.0:
							var pcol: Color = pk.get("cfg", {}).get("color", Color("#38BDF8"))
							draw_rect(Rect2(c + rp - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), pcol, true)

			# Pack-a-Punch (purple diamond, clamped to rim if distant)
			var pap = world_ref.get("pap_node")
			if is_instance_valid(pap):
				var ppos := (pap as Node3D).global_position
				var rp: Vector2 = to_radar.call(Vector2(ppos.x, ppos.z))
				if rp.length() > rad - 5.0:
					rp = rp.normalized() * (rad - 5.0)
				draw_rect(Rect2(c + rp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("#A855F7"), true)

			# Mystery Box (amber diamond, clamped to rim if distant)
			var mbox = world_ref.get("mystery_box_node")
			if is_instance_valid(mbox):
				var mpos := (mbox as Node3D).global_position
				var rp: Vector2 = to_radar.call(Vector2(mpos.x, mpos.z))
				if rp.length() > rad - 5.0:
					rp = rp.normalized() * (rad - 5.0)
				var dp := c + rp
				draw_colored_polygon(PackedVector2Array([
					dp + Vector2(0, -4.0), dp + Vector2(4.0, 0), dp + Vector2(0, 4.0), dp + Vector2(-4.0, 0)
				]), Color("#F59E0B"))

			# Live Zombies (crimson dots / larger diamond for bosses)
			var zr = world_ref.get("zombies_root")
			if is_instance_valid(zr):
				for z in zr.get_children():
					if not is_instance_valid(z) or (z.has_method("is_dead") and z.is_dead()):
						continue
					var zpos := (z as Node3D).global_position
					var rp: Vector2 = to_radar.call(Vector2(zpos.x, zpos.z))
					if rp.length() > rad - 3.0:
						continue
					var is_b := bool(z.get("is_boss"))
					if is_b:
						draw_circle(c + rp, 3.8, Color("#EF4444"))
						draw_arc(c + rp, 4.4, 0.0, TAU, 10, Color("#FACC15"), 1.0)
					else:
						draw_circle(c + rp, 2.2, Color("#EF4444"))

			# Co-op Allies (emerald chevron alive, urgent flashing crimson cross clamped when downed)
			var rps = world_ref.get("_remote_players")
			if rps is Dictionary:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
				for uname in rps.keys():
					var ally: Dictionary = rps[uname]
					var anode = ally.get("node")
					if not is_instance_valid(anode):
						continue
					var apos := (anode as Node3D).global_position
					var rp: Vector2 = to_radar.call(Vector2(apos.x, apos.z))
					if rp.length() > rad - 5.0:
						rp = rp.normalized() * (rad - 5.0)
					var dp := c + rp
					if bool(ally.get("downed", false)):
						var dcol := Color("#EF4444").lerp(Color.WHITE, pulse * 0.65)
						draw_arc(dp, 5.5, 0.0, TAU, 12, dcol, 1.5, true)
						draw_line(dp - Vector2(3.2, 0), dp + Vector2(3.2, 0), dcol, 1.8)
						draw_line(dp - Vector2(0, 3.2), dp + Vector2(0, 3.2), dcol, 1.8)
					else:
						draw_circle(dp, 3.2, Color("#4ADE80"))

		# Center Player Chevron + Rotating 'N' Bearing Tag
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -5.5),
			c + Vector2(4.2, 4.0),
			c + Vector2(0.0, 1.8),
			c + Vector2(-4.2, 4.0),
		]), Color("#F8FAFC"))
		var north_dir := Vector2(sin(yaw), -cos(yaw))
		var np := c + north_dir * (rad + 1.0)
		var fnt := ThemeDB.fallback_font
		if fnt != null:
			draw_circle(np, 6.5, Color(0.04, 0.05, 0.08, 0.92))
			draw_string(fnt, np + Vector2(-3.5, 3.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#FACC15"))

func _ready() -> void:
	_setup_vignettes()
	_setup_operator_and_vital_bars()
	_setup_perk_tray_pool()
	_setup_round_cluster()
	_setup_weapon_cluster()
	_setup_compass_and_telemetry()
	_setup_center_combat_overlays()
	_setup_interact_pill()
	_setup_powerup_pool()
	_setup_feed_and_popup_pools()
	_setup_scoreboard_and_coop()

func _setup_vignettes() -> void:
	blood_flash.color = Color(0.65, 0.0, 0.0, 0.0)
	var bgrad := Gradient.new()
	bgrad.offsets = PackedFloat32Array([0.0, 0.40, 0.70, 1.0])
	bgrad.colors = PackedColorArray([
		Color(0.55, 0.02, 0.04, 0.0),
		Color(0.55, 0.02, 0.04, 0.0),
		Color(0.62, 0.02, 0.04, 0.58),
		Color(0.45, 0.01, 0.02, 0.98),
	])
	var btex := GradientTexture2D.new()
	btex.width = 128
	btex.height = 128
	btex.fill = GradientTexture2D.FILL_RADIAL
	btex.fill_from = Vector2(0.5, 0.5)
	btex.fill_to = Vector2(1.0, 0.5)
	btex.gradient = bgrad
	_blood_vignette = TextureRect.new()
	_blood_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_blood_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blood_vignette.texture = btex
	_blood_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(_blood_vignette)
	move_child(_blood_vignette, blood_flash.get_index() + 1)

	# Duskline Walk / Sprint / Slide / Fast-Turn Radial Motion Blur (WebGL2-safe 6-tap directional+radial streak)
	var mb_rect := ColorRect.new()
	mb_rect.name = "DusklineMotionBlur"
	mb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	mb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb_rect.visible = bool(GameData.save_data.get("motion_blur", true))
	var mb_sh := Shader.new()
	mb_sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float u_strength = 0.0;
uniform vec2 u_turn = vec2(0.0, 0.0);
void fragment() {
	float turn_len = length(u_turn);
	if (u_strength <= 0.004 && turn_len <= 0.001) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float dist = length(dir);
	float radial_mask = smoothstep(0.12, 0.85, dist) * u_strength;
	float edge_mask = smoothstep(0.08, 0.78, dist);
	vec2 step_uv = dir * (radial_mask * 0.068) + u_turn * (0.35 + 0.65 * edge_mask);
	vec4 col = texture(screen_tex, uv) * 0.28;
	col += texture(screen_tex, clamp(uv - step_uv * 0.35, vec2(0.002), vec2(0.998))) * 0.22;
	col += texture(screen_tex, clamp(uv - step_uv * 0.70, vec2(0.002), vec2(0.998))) * 0.18;
	col += texture(screen_tex, clamp(uv - step_uv * 1.05, vec2(0.002), vec2(0.998))) * 0.14;
	col += texture(screen_tex, clamp(uv - step_uv * 1.45, vec2(0.002), vec2(0.998))) * 0.10;
	col += texture(screen_tex, clamp(uv - step_uv * 1.85, vec2(0.002), vec2(0.998))) * 0.08;
	float a = clamp(max(radial_mask * 1.45, turn_len * 18.0 * (0.30 + 0.70 * edge_mask)), 0.0, 0.92);
	COLOR = vec4(col.rgb, a);
}
"""
	var mb_mat := ShaderMaterial.new()
	mb_mat.shader = mb_sh
	mb_rect.material = mb_mat
	add_child(mb_rect)
	move_child(mb_rect, blood_flash.get_index())
	set_meta("motion_blur_rect", mb_rect)
	set_meta("motion_blur_mat", mb_mat)

	var agrad := Gradient.new()
	agrad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	agrad.colors = PackedColorArray([Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.92)])
	var atex := GradientTexture2D.new()
	atex.width = 96
	atex.height = 96
	atex.fill = GradientTexture2D.FILL_RADIAL
	atex.fill_from = Vector2(0.5, 0.5)
	atex.fill_to = Vector2(1.04, 1.0)
	atex.gradient = agrad
	_ads_vignette = TextureRect.new()
	_ads_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ads_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ads_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ads_vignette.texture = atex
	_ads_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(_ads_vignette)
	move_child(_ads_vignette, _blood_vignette.get_index() + 1)

	_nuke_flash = ColorRect.new()
	_nuke_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nuke_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nuke_flash.color = Color(1.0, 0.98, 0.85, 0.0)
	add_child(_nuke_flash)

func _setup_operator_and_vital_bars() -> void:
	if is_instance_valid(operator_card):
		_op_backdrop = GradientBackdropControl.new()
		_op_backdrop.flip_rtl = false
		_op_backdrop.base_color = Color(0.03, 0.04, 0.06, 0.72)
		_op_backdrop.accent_color = Color("#38BDF8")
		_op_backdrop.accent_width = 2.5
		_op_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		operator_card.add_child(_op_backdrop)
		operator_card.move_child(_op_backdrop, 0)

	# Stack lag damage bar cleanly right behind ice-white HealthBar
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(216, 10)
	hp_stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hp_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var idx := hp_bar.get_index()
	bars_column.add_child(hp_stack)
	bars_column.move_child(hp_stack, idx)

	_hp_lag_bar = ProgressBar.new()
	_hp_lag_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lag_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_lag_bar.max_value = 100.0
	_hp_lag_bar.value = 100.0
	_hp_lag_bar.show_percentage = false
	var lag_bg := StyleBoxFlat.new()
	lag_bg.bg_color = Color(0.05, 0.07, 0.11, 0.84)
	lag_bg.set_corner_radius_all(2)
	var lag_fill := StyleBoxFlat.new()
	lag_fill.bg_color = Color("#DC2626")
	lag_fill.set_corner_radius_all(2)
	_hp_lag_bar.add_theme_stylebox_override("background", lag_bg)
	_hp_lag_bar.add_theme_stylebox_override("fill", lag_fill)
	hp_stack.add_child(_hp_lag_bar)

	hp_bar.reparent(hp_stack, false)
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bg_sb = StyleBoxFlat.new()
	_hp_bg_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_hp_bg_sb.set_corner_radius_all(2)
	_hp_fill_sb = StyleBoxFlat.new()
	_hp_fill_sb.bg_color = Color("#F1F5F9")
	_hp_fill_sb.set_corner_radius_all(2)
	hp_bar.add_theme_stylebox_override("background", _hp_bg_sb)
	hp_bar.add_theme_stylebox_override("fill", _hp_fill_sb)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(216, 5)
	_stamina_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_bg := StyleBoxFlat.new()
	st_bg.bg_color = Color(0.04, 0.06, 0.10, 0.82)
	st_bg.set_corner_radius_all(1)
	_stamina_fill_sb = StyleBoxFlat.new()
	_stamina_fill_sb.bg_color = Color("#38BDF8")
	_stamina_fill_sb.set_corner_radius_all(1)
	_stamina_bar.add_theme_stylebox_override("background", st_bg)
	_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill_sb)
	bars_column.add_child(_stamina_bar)
	var seg_overlay := StaminaSegmentOverlay.new()
	seg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stamina_bar.add_child(seg_overlay)

func _setup_perk_tray_pool() -> void:
	perks_lbl.visible = false
	perks_lbl.text = ""
	perk_badges_row.visible = false
	var perk_defs := {
		"juggernog": "perk_jug",
		"speedCola": "perk_speed",
		"doubleTap": "perk_double",
		"staminUp": "perk_stamin",
	}
	for pk_id in ["juggernog", "speedCola", "doubleTap", "staminUp"]:
		var pc: Dictionary = GameData.PERKS.get(pk_id, {})
		var pcol: Color = pc.get("color", Color("#FACC15"))
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(36, 36)
		badge.pivot_offset = Vector2(18, 18)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.045, 0.055, 0.08, 0.86)
		bsb.border_color = Color(pcol.r, pcol.g, pcol.b, 0.88)
		bsb.set_border_width_all(1)
		bsb.border_width_bottom = 3
		bsb.set_corner_radius_all(3)
		bsb.set_content_margin_all(4)
		badge.add_theme_stylebox_override("panel", bsb)
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon: TacticalIconScript = TacticalIconScript.new()
		icon.setup(str(perk_defs[pk_id]), Color("#F8FAFC"), pcol, Vector2(22, 22), 2.1)
		center.add_child(icon)
		badge.add_child(center)
		perk_badges_row.add_child(badge)
		_perk_slots[pk_id] = badge

func _setup_round_cluster() -> void:
	_tally_icon = TacticalIconScript.new()
	_tally_icon.setup("tally", Color("#D91E1E"), Color("#EF4444"), Vector2(86, 46), 4.2)
	_tally_icon.tally_value = 1
	round_row.add_child(_tally_icon)
	round_row.move_child(_tally_icon, 0)

	_round_prefix_lbl = Label.new()
	_round_prefix_lbl.text = "ROUND"
	_round_prefix_lbl.visible = false
	_round_prefix_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	_round_prefix_lbl.add_theme_font_size_override("font_size", 11)
	_round_prefix_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94, 0.78))
	_round_prefix_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	_round_prefix_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_round_prefix_lbl.add_theme_constant_override("shadow_offset_y", 1)
	round_row.add_child(_round_prefix_lbl)
	round_row.move_child(_round_prefix_lbl, 1)

	round_num_lbl.visible = false
	round_num_lbl.text = "6"

	_zombie_skull_icon = TacticalIconScript.new()
	_zombie_skull_icon.setup("skull", Color(0.88, 0.91, 0.96, 0.84), Color("#D91E1E"), Vector2(14, 14), 1.6)
	var sr := round_sub_lbl.get_parent()
	sr.add_child(_zombie_skull_icon)
	sr.move_child(_zombie_skull_icon, 0)

	# Duskline AAA 2-Stage Cinematic Wave Transition Banner (Stage 1: ÁREA LIMPA + Countdown | Stage 2: ONDA XX + Tactical Title)
	_round_banner_panel = VBoxContainer.new()
	_round_banner_panel.anchor_left = 0.5
	_round_banner_panel.anchor_right = 0.5
	_round_banner_panel.anchor_top = 0.14
	_round_banner_panel.anchor_bottom = 0.14
	_round_banner_panel.offset_left = -420.0
	_round_banner_panel.offset_right = 420.0
	_round_banner_panel.offset_top = -36.0
	_round_banner_panel.offset_bottom = 136.0
	_round_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_round_banner_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_round_banner_panel.add_theme_constant_override("separation", 5)
	_round_banner_panel.visible = false
	add_child(_round_banner_panel)

	_round_banner_sub = Label.new()
	_round_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_banner_sub.add_theme_font_size_override("font_size", 13)
	_round_banner_sub.add_theme_color_override("font_color", Color("#F5C451"))
	_round_banner_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_round_banner_sub.add_theme_constant_override("shadow_offset_x", 1)
	_round_banner_sub.add_theme_constant_override("shadow_offset_y", 2)
	_round_banner_panel.add_child(_round_banner_sub)

	_round_banner_lbl = Label.new()
	_round_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_banner_lbl.add_theme_font_size_override("font_size", 54)
	_round_banner_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	_round_banner_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_round_banner_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_round_banner_lbl.add_theme_constant_override("shadow_offset_y", 4)
	_round_banner_panel.add_child(_round_banner_lbl)

	_round_banner_rule = ColorRect.new()
	_round_banner_rule.custom_minimum_size = Vector2(360, 1)
	_round_banner_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_round_banner_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_round_banner_rule.color = Color(0.96, 0.77, 0.32, 0.65)
	_round_banner_panel.add_child(_round_banner_rule)

	_round_banner_detail = Label.new()
	_round_banner_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_banner_detail.add_theme_font_size_override("font_size", 15)
	_round_banner_detail.add_theme_color_override("font_color", Color("#E2E8F0"))
	_round_banner_detail.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	_round_banner_detail.add_theme_constant_override("shadow_offset_x", 1)
	_round_banner_detail.add_theme_constant_override("shadow_offset_y", 2)
	_round_banner_panel.add_child(_round_banner_detail)

	_round_banner_threat = Label.new()
	_round_banner_threat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_banner_threat.add_theme_font_size_override("font_size", 12)
	_round_banner_threat.add_theme_color_override("font_color", Color("#F5C451"))
	_round_banner_threat.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	_round_banner_threat.add_theme_constant_override("shadow_offset_x", 1)
	_round_banner_threat.add_theme_constant_override("shadow_offset_y", 1)
	_round_banner_panel.add_child(_round_banner_threat)

	# Duskline Lower-Center Intermission Countdown ("PRÓXIMA ONDA / 05..01")
	_next_wave_box = VBoxContainer.new()
	_next_wave_box.anchor_left = 0.5
	_next_wave_box.anchor_right = 0.5
	_next_wave_box.anchor_top = 0.65
	_next_wave_box.anchor_bottom = 0.65
	_next_wave_box.offset_left = -140.0
	_next_wave_box.offset_right = 140.0
	_next_wave_box.offset_top = -30.0
	_next_wave_box.offset_bottom = 44.0
	_next_wave_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_wave_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_next_wave_box.add_theme_constant_override("separation", 2)
	_next_wave_box.visible = false
	add_child(_next_wave_box)
	var nw_lbl := Label.new()
	nw_lbl.text = "P R Ó X I M A   O N D A"
	nw_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nw_lbl.add_theme_font_size_override("font_size", 11)
	nw_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	nw_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	nw_lbl.add_theme_constant_override("shadow_offset_x", 1)
	nw_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_next_wave_box.add_child(nw_lbl)
	_next_wave_num = Label.new()
	_next_wave_num.text = "05"
	_next_wave_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_wave_num.add_theme_font_size_override("font_size", 38)
	_next_wave_num.add_theme_color_override("font_color", Color("#F8FAFC"))
	_next_wave_num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_next_wave_num.add_theme_constant_override("shadow_offset_x", 2)
	_next_wave_num.add_theme_constant_override("shadow_offset_y", 3)
	_next_wave_box.add_child(_next_wave_num)
	_build_duskline_defense_wheel()

func _setup_weapon_cluster() -> void:
	if is_instance_valid(bottom_right_corner):
		_wep_backdrop = GradientBackdropControl.new()
		_wep_backdrop.flip_rtl = true
		_wep_backdrop.base_color = Color(0.03, 0.04, 0.06, 0.72)
		_wep_backdrop.accent_color = Color("#3B82F6")
		_wep_backdrop.accent_width = 2.5
		_wep_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		bottom_right_corner.add_child(_wep_backdrop)
		bottom_right_corner.move_child(_wep_backdrop, 0)

	ammo_lbl.pivot_offset = Vector2(36.0, 26.0)
	supply_lbl.visible = false

	var items := [
		{"key": "medkit", "bind": "H", "icon": "medkit", "acc": Color("#22C55E")},
		{"key": "grenades", "bind": "G", "icon": "grenade", "acc": Color("#F59E0B")},
	]
	for it in items:
		var slot := HBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_constant_override("separation", 6)

		var kpanel := PanelContainer.new()
		kpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = Color(0.05, 0.065, 0.09, 0.88)
		ksb.border_color = Color(1.0, 1.0, 1.0, 0.24)
		ksb.set_border_width_all(1)
		ksb.set_corner_radius_all(2)
		ksb.content_margin_left = 5.0
		ksb.content_margin_right = 5.0
		ksb.content_margin_top = 1.0
		ksb.content_margin_bottom = 1.0
		kpanel.add_theme_stylebox_override("panel", ksb)
		var klbl := Label.new()
		klbl.text = str(it["bind"])
		klbl.add_theme_font_size_override("font_size", 10)
		klbl.add_theme_color_override("font_color", Color("#E2E8F0"))
		kpanel.add_child(klbl)
		slot.add_child(kpanel)

		var ic: TacticalIconScript = TacticalIconScript.new()
		ic.setup(str(it["icon"]), Color("#E2E8F0"), it["acc"], Vector2(16, 16), 1.7)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.add_child(ic)

		var cnt_lbl := Label.new()
		cnt_lbl.text = "1"
		cnt_lbl.add_theme_font_size_override("font_size", 13)
		cnt_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		cnt_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
		cnt_lbl.add_theme_constant_override("shadow_offset_x", 1)
		cnt_lbl.add_theme_constant_override("shadow_offset_y", 1)
		slot.add_child(cnt_lbl)

		supply_icons_row.add_child(slot)
		_supply_slots[str(it["key"])] = {"root": slot, "count": cnt_lbl}

func _setup_compass_and_telemetry() -> void:
	_radar_ctrl = TacticalRadarControl.new()
	_radar_ctrl.offset_left = 28.0
	_radar_ctrl.offset_top = 18.0
	_radar_ctrl.offset_right = 162.0
	_radar_ctrl.offset_bottom = 152.0
	hud_motion_root.add_child(_radar_ctrl)

	_compass_ctrl = TacticalCompassControl.new()
	_compass_ctrl.anchor_left = 0.5
	_compass_ctrl.anchor_right = 0.5
	_compass_ctrl.offset_left = -190.0
	_compass_ctrl.offset_top = 14.0
	_compass_ctrl.offset_right = 190.0
	_compass_ctrl.offset_bottom = 58.0
	hud_motion_root.add_child(_compass_ctrl)

	_compass_poi_lbl = Label.new()
	_compass_poi_lbl.anchor_left = 0.5
	_compass_poi_lbl.anchor_right = 0.5
	_compass_poi_lbl.offset_left = -220.0
	_compass_poi_lbl.offset_top = 58.0
	_compass_poi_lbl.offset_right = 220.0
	_compass_poi_lbl.offset_bottom = 76.0
	_compass_poi_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_compass_poi_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass_poi_lbl.add_theme_font_size_override("font_size", 11)
	_compass_poi_lbl.add_theme_color_override("font_color", Color("#F5C451"))
	_compass_poi_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_compass_poi_lbl.add_theme_constant_override("shadow_offset_y", 1)
	var poi_map := {
		"hospital": "ALA 935 // HOSPITAL ABANDONADO",
		"escola": "CAMPUS // ESCOLA ABANDONADA",
		"tacos": "DEPOT 9 // PÁTIO FERROVIÁRIO",
		"metro": "SUBSOLO // ESTAÇÃO METRÔ PSX",
	}
	_compass_poi_lbl.text = str(poi_map.get(GameData.selected_map_id, "ZONA DE COMBATE"))
	hud_motion_root.add_child(_compass_poi_lbl)

	_unlock_banner = PanelContainer.new()
	_unlock_banner.anchor_left = 0.5
	_unlock_banner.anchor_right = 0.5
	_unlock_banner.offset_left = -210.0
	_unlock_banner.offset_top = 84.0
	_unlock_banner.offset_right = 210.0
	_unlock_banner.offset_bottom = 136.0
	_unlock_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_banner.visible = false
	var usb := StyleBoxFlat.new()
	usb.bg_color = Color(0.07, 0.09, 0.13, 0.92)
	usb.border_color = Color("#F5C451")
	usb.set_border_width_all(1)
	usb.border_width_top = 3
	usb.set_corner_radius_all(3)
	usb.content_margin_left = 14.0
	usb.content_margin_right = 14.0
	usb.content_margin_top = 6.0
	usb.content_margin_bottom = 6.0
	_unlock_banner.add_theme_stylebox_override("panel", usb)
	var uvb := VBoxContainer.new()
	uvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uvb.add_theme_constant_override("separation", 2)
	_unlock_banner.add_child(uvb)
	_unlock_title_lbl = Label.new()
	_unlock_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_title_lbl.add_theme_font_size_override("font_size", 14)
	_unlock_title_lbl.add_theme_color_override("font_color", Color("#F5C451"))
	uvb.add_child(_unlock_title_lbl)
	_unlock_sub_lbl = Label.new()
	_unlock_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_sub_lbl.add_theme_font_size_override("font_size", 11)
	_unlock_sub_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	uvb.add_child(_unlock_sub_lbl)
	hud_motion_root.add_child(_unlock_banner)

	_downed_pill = PanelContainer.new()
	_downed_pill.anchor_left = 0.5
	_downed_pill.anchor_right = 0.5
	_downed_pill.anchor_top = 0.5
	_downed_pill.anchor_bottom = 0.5
	_downed_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_downed_pill.visible = false
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.08, 0.02, 0.03, 0.90)
	dsb.border_color = Color("#EF4444")
	dsb.set_border_width_all(1)
	dsb.border_width_left = 3
	dsb.set_corner_radius_all(3)
	dsb.content_margin_left = 8.0
	dsb.content_margin_right = 10.0
	dsb.content_margin_top = 4.0
	dsb.content_margin_bottom = 4.0
	_downed_pill.add_theme_stylebox_override("panel", dsb)
	var dhb := HBoxContainer.new()
	dhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dhb.add_theme_constant_override("separation", 6)
	_downed_pill.add_child(dhb)
	var dic: TacticalIconScript = TacticalIconScript.new()
	dic.setup("medkit", Color("#F8FAFC"), Color("#EF4444"), Vector2(16, 16), 1.8)
	dic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dhb.add_child(dic)
	_downed_pill_lbl = Label.new()
	_downed_pill_lbl.add_theme_font_size_override("font_size", 11)
	_downed_pill_lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
	dhb.add_child(_downed_pill_lbl)
	add_child(_downed_pill)

	_fps_lbl = Label.new()
	_fps_lbl.anchor_left = 1.0
	_fps_lbl.anchor_right = 1.0
	_fps_lbl.offset_left = -280.0
	_fps_lbl.offset_top = 16.0
	_fps_lbl.offset_right = -28.0
	_fps_lbl.offset_bottom = 34.0
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_lbl.add_theme_font_size_override("font_size", 11)
	_fps_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.72))
	_fps_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	_fps_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_fps_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_fps_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps_lbl)

	_f3_diag_panel = PanelContainer.new()
	_f3_diag_panel.anchor_left = 1.0
	_f3_diag_panel.anchor_right = 1.0
	_f3_diag_panel.offset_left = -330.0
	_f3_diag_panel.offset_top = 54.0
	_f3_diag_panel.offset_right = -24.0
	_f3_diag_panel.offset_bottom = 214.0
	_f3_diag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_f3_diag_panel.visible = false
	var f3sb := StyleBoxFlat.new()
	f3sb.bg_color = Color(0.03, 0.05, 0.09, 0.86)
	f3sb.border_color = Color("#38BDF8")
	f3sb.set_border_width_all(1)
	f3sb.set_corner_radius_all(3)
	f3sb.content_margin_left = 8.0
	f3sb.content_margin_right = 8.0
	f3sb.content_margin_top = 5.0
	f3sb.content_margin_bottom = 5.0
	_f3_diag_panel.add_theme_stylebox_override("panel", f3sb)
	_f3_diag_lbl = Label.new()
	_f3_diag_lbl.add_theme_font_size_override("font_size", 11)
	_f3_diag_lbl.add_theme_color_override("font_color", Color("#BAE6FD"))
	_f3_diag_panel.add_child(_f3_diag_lbl)
	add_child(_f3_diag_panel)

	_ping_lbl = Label.new()
	_ping_lbl.anchor_left = 1.0
	_ping_lbl.anchor_right = 1.0
	_ping_lbl.offset_left = -280.0
	_ping_lbl.offset_top = 33.0
	_ping_lbl.offset_right = -28.0
	_ping_lbl.offset_bottom = 50.0
	_ping_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ping_lbl.add_theme_font_size_override("font_size", 11)
	_ping_lbl.add_theme_color_override("font_color", Color("#4ADE80"))
	_ping_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	_ping_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_ping_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_ping_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ping_lbl.visible = false
	add_child(_ping_lbl)

func _setup_center_combat_overlays() -> void:
	cross_top.visible = false
	cross_bot.visible = false
	cross_left.visible = false
	cross_right.visible = false
	_crosshair_ctrl = TacticalCrosshairControl.new()
	_crosshair_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross_group.add_child(_crosshair_ctrl)

	_sniper_scope_ctrl = SniperScopeOverlayControl.new()
	_sniper_scope_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sniper_scope_ctrl.visible = false
	add_child(_sniper_scope_ctrl)
	move_child(_sniper_scope_ctrl, 0)

	var rb_bg := StyleBoxFlat.new()
	rb_bg.bg_color = Color(0.04, 0.06, 0.09, 0.85)
	rb_bg.set_corner_radius_all(2)
	var rb_fill := StyleBoxFlat.new()
	rb_fill.bg_color = Color("#38BDF8")
	rb_fill.set_corner_radius_all(2)
	reload_bar.add_theme_stylebox_override("background", rb_bg)
	reload_bar.add_theme_stylebox_override("fill", rb_fill)

	if is_instance_valid(hitmarker):
		hitmarker.visible = false
	_hit_dash_ctrl = HitDashControl.new()
	_hit_dash_ctrl.anchor_left = 0.5
	_hit_dash_ctrl.anchor_right = 0.5
	_hit_dash_ctrl.anchor_top = 0.5
	_hit_dash_ctrl.anchor_bottom = 0.5
	_hit_dash_ctrl.offset_left = -26.0
	_hit_dash_ctrl.offset_top = -26.0
	_hit_dash_ctrl.offset_right = 26.0
	_hit_dash_ctrl.offset_bottom = 26.0
	_hit_dash_ctrl.pivot_offset = Vector2(26.0, 26.0)
	_hit_dash_ctrl.visible = false
	add_child(_hit_dash_ctrl)

	_dir_dmg_arc = DirectionalDamageArcControl.new()
	_dir_dmg_arc.anchor_left = 0.5
	_dir_dmg_arc.anchor_right = 0.5
	_dir_dmg_arc.anchor_top = 0.5
	_dir_dmg_arc.anchor_bottom = 0.5
	_dir_dmg_arc.offset_left = -180.0
	_dir_dmg_arc.offset_top = -180.0
	_dir_dmg_arc.offset_right = 180.0
	_dir_dmg_arc.offset_bottom = 180.0
	_dir_dmg_arc.pivot_offset = Vector2(180.0, 180.0)
	_dir_dmg_arc.visible = false
	add_child(_dir_dmg_arc)

	# Discreet [R] RECARREGAR pill below crosshair when low ammo
	_low_ammo_hint = PanelContainer.new()
	_low_ammo_hint.anchor_left = 0.5
	_low_ammo_hint.anchor_right = 0.5
	_low_ammo_hint.anchor_top = 0.5
	_low_ammo_hint.anchor_bottom = 0.5
	_low_ammo_hint.offset_left = -64.0
	_low_ammo_hint.offset_right = 64.0
	_low_ammo_hint.offset_top = 46.0
	_low_ammo_hint.offset_bottom = 68.0
	_low_ammo_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.05, 0.06, 0.09, 0.78)
	lsb.border_color = Color(0.96, 0.62, 0.04, 0.75)
	lsb.set_border_width_all(1)
	lsb.set_corner_radius_all(3)
	lsb.content_margin_left = 8.0
	lsb.content_margin_right = 8.0
	lsb.content_margin_top = 2.0
	lsb.content_margin_bottom = 2.0
	_low_ammo_hint.add_theme_stylebox_override("panel", lsb)
	var ll := Label.new()
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ll.text = "[R] RECARREGAR"
	ll.add_theme_font_size_override("font_size", 11)
	ll.add_theme_color_override("font_color", Color("#FBBF24"))
	_low_ammo_hint.add_child(ll)
	_low_ammo_hint.visible = false
	add_child(_low_ammo_hint)

func _setup_interact_pill() -> void:
	interact_lbl.visible = false
	_interact_pill = PanelContainer.new()
	_interact_pill.anchor_left = 0.5
	_interact_pill.anchor_right = 0.5
	_interact_pill.anchor_top = 1.0
	_interact_pill.anchor_bottom = 1.0
	_interact_pill.offset_left = -180.0
	_interact_pill.offset_right = 180.0
	_interact_pill.offset_top = -134.0
	_interact_pill.offset_bottom = -96.0
	_interact_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_interact_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_pill.visible = false
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.06, 0.08, 0.84)
	psb.border_color = Color(1.0, 1.0, 1.0, 0.16)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 12.0
	psb.content_margin_right = 12.0
	psb.content_margin_top = 6.0
	psb.content_margin_bottom = 5.0
	_interact_pill.add_theme_stylebox_override("panel", psb)
	add_child(_interact_pill)

	var pv := VBoxContainer.new()
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_constant_override("separation", 4)
	_interact_pill.add_child(pv)

	var ph := HBoxContainer.new()
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 9)
	pv.add_child(ph)

	_interact_key_panel = PanelContainer.new()
	_interact_key_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.10, 0.12, 0.16, 0.96)
	ksb.border_color = Color(0.95, 0.97, 1.0, 0.82)
	ksb.set_border_width_all(1)
	ksb.set_corner_radius_all(3)
	ksb.content_margin_left = 7.0
	ksb.content_margin_right = 7.0
	ksb.content_margin_top = 1.0
	ksb.content_margin_bottom = 1.0
	_interact_key_panel.add_theme_stylebox_override("panel", ksb)
	_interact_key_lbl = Label.new()
	_interact_key_lbl.text = "E"
	_interact_key_lbl.add_theme_font_size_override("font_size", 12)
	_interact_key_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	_interact_key_panel.add_child(_interact_key_lbl)
	ph.add_child(_interact_key_panel)

	_interact_action_lbl = Label.new()
	_interact_action_lbl.add_theme_font_size_override("font_size", 13)
	_interact_action_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	_interact_action_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_interact_action_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_interact_action_lbl.add_theme_constant_override("shadow_offset_y", 1)
	ph.add_child(_interact_action_lbl)

	_interact_cost_lbl = Label.new()
	_interact_cost_lbl.visible = false
	_interact_cost_lbl.add_theme_font_size_override("font_size", 13)
	_interact_cost_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_interact_cost_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_interact_cost_lbl.add_theme_constant_override("shadow_offset_y", 1)
	ph.add_child(_interact_cost_lbl)

	_interact_hold_bar = ProgressBar.new()
	_interact_hold_bar.custom_minimum_size = Vector2(180, 3)
	_interact_hold_bar.max_value = 1.0
	_interact_hold_bar.value = 0.0
	_interact_hold_bar.show_percentage = false
	_interact_hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_hold_bar.visible = false
	var hbg := StyleBoxFlat.new()
	hbg.bg_color = Color(0.08, 0.10, 0.14, 0.90)
	hbg.set_corner_radius_all(1)
	var hfill := StyleBoxFlat.new()
	hfill.bg_color = Color("#F97316")
	hfill.set_corner_radius_all(1)
	_interact_hold_bar.add_theme_stylebox_override("background", hbg)
	_interact_hold_bar.add_theme_stylebox_override("fill", hfill)
	pv.add_child(_interact_hold_bar)

func _setup_powerup_pool() -> void:
	powerup_lbl.visible = false
	_powerup_badges_row = HBoxContainer.new()
	_powerup_badges_row.anchor_left = 0.5
	_powerup_badges_row.anchor_right = 0.5
	_powerup_badges_row.anchor_top = 1.0
	_powerup_badges_row.anchor_bottom = 1.0
	_powerup_badges_row.offset_left = -220.0
	_powerup_badges_row.offset_right = 220.0
	_powerup_badges_row.offset_top = -182.0
	_powerup_badges_row.offset_bottom = -142.0
	_powerup_badges_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_powerup_badges_row.add_theme_constant_override("separation", 12)
	_powerup_badges_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_powerup_badges_row)

	var pu_defs := [
		{"id": "insta_kill", "title": "INSTA-KILL", "icon": "skull", "col": Color("#10B981"), "acc": Color("#EF4444")},
		{"id": "double_points", "title": "2X PONTOS", "icon": "bolt", "col": Color("#10B981"), "acc": Color("#38BDF8")},
	]
	for p in pu_defs:
		var pcol: Color = p["col"]
		var pill := PanelContainer.new()
		pill.visible = false
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.04, 0.055, 0.075, 0.86)
		psb.border_color = Color(pcol.r, pcol.g, pcol.b, 0.72)
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(3)
		psb.content_margin_left = 10.0
		psb.content_margin_right = 10.0
		psb.content_margin_top = 4.0
		psb.content_margin_bottom = 4.0
		pill.add_theme_stylebox_override("panel", psb)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 3)
		pill.add_child(vb)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		vb.add_child(hb)

		var ic: TacticalIconScript = TacticalIconScript.new()
		ic.setup(str(p["icon"]), Color("#F8FAFC"), p["acc"], Vector2(15, 15), 1.8)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)

		var tl := Label.new()
		tl.text = "%s  25s" % str(p["title"])
		tl.add_theme_font_size_override("font_size", 11)
		tl.add_theme_color_override("font_color", Color("#A7F3D0"))
		hb.add_child(tl)

		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(106, 3)
		bar.max_value = 25.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bbg := StyleBoxFlat.new()
		bbg.bg_color = Color(0.06, 0.10, 0.12, 0.85)
		var bfl := StyleBoxFlat.new()
		bfl.bg_color = pcol
		bar.add_theme_stylebox_override("background", bbg)
		bar.add_theme_stylebox_override("fill", bfl)
		vb.add_child(bar)

		_powerup_badges_row.add_child(pill)
		_powerup_slots[str(p["id"])] = {"pill": pill, "lbl": tl, "bar": bar, "title": str(p["title"])}

func _setup_feed_and_popup_pools() -> void:
	# Pooled 6 Floating Score Popups anchored exclusively beside/above PointsRow inside OperatorCard (never touches Health/Stamina bars)
	var popup_host := Control.new()
	popup_host.offset_left = 144.0
	popup_host.offset_top = -22.0
	popup_host.offset_right = 332.0
	popup_host.offset_bottom = 34.0
	popup_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(operator_card):
		operator_card.add_child(popup_host)
	else:
		hud_motion_root.add_child(popup_host)
	for pi in 6:
		var pl := Label.new()
		pl.visible = false
		pl.add_theme_font_size_override("font_size", 15)
		pl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
		pl.add_theme_constant_override("shadow_offset_x", 1)
		pl.add_theme_constant_override("shadow_offset_y", 2)
		popup_host.add_child(pl)
		_score_popups.append({"lbl": pl, "life": 0.0, "vel_x": 0.0, "vel_y": 0.0})

	# Pooled 4 Cold War Kill / Score Feed rows at top-right below telemetry
	_feed_vbox = VBoxContainer.new()
	_feed_vbox.anchor_left = 1.0
	_feed_vbox.anchor_right = 1.0
	_feed_vbox.offset_left = -310.0
	_feed_vbox.offset_top = 46.0
	_feed_vbox.offset_right = -28.0
	_feed_vbox.offset_bottom = 166.0
	_feed_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_vbox.add_theme_constant_override("separation", 4)
	hud_motion_root.add_child(_feed_vbox)

	for fi in 4:
		var wrap := Control.new()
		wrap.visible = false
		wrap.custom_minimum_size = Vector2(280, 20)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 7)
		wrap.add_child(row)

		var pts_l := Label.new()
		pts_l.add_theme_font_size_override("font_size", 12)
		pts_l.add_theme_color_override("font_color", Color("#FACC15"))
		pts_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		pts_l.add_theme_constant_override("shadow_offset_x", 1)
		pts_l.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(pts_l)

		var act_l := Label.new()
		act_l.add_theme_font_size_override("font_size", 11)
		act_l.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.94))
		act_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		act_l.add_theme_constant_override("shadow_offset_x", 1)
		act_l.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(act_l)

		var fic: TacticalIconScript = TacticalIconScript.new()
		fic.setup("skull", Color("#F8FAFC"), Color("#EF4444"), Vector2(14, 14), 1.6)
		fic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(fic)

		_feed_vbox.add_child(wrap)
		_feed_slots.append({"wrap": wrap, "row": row, "pts": pts_l, "act": act_l, "icon": fic})

func _setup_scoreboard_and_coop() -> void:
	_revive_lbl = Label.new()
	_revive_lbl.anchor_left = 0.5
	_revive_lbl.anchor_right = 0.5
	_revive_lbl.anchor_top = 0.62
	_revive_lbl.anchor_bottom = 0.62
	_revive_lbl.offset_left = -220.0
	_revive_lbl.offset_right = 220.0
	_revive_lbl.offset_top = -18.0
	_revive_lbl.offset_bottom = 12.0
	_revive_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_lbl.add_theme_font_size_override("font_size", 16)
	_revive_lbl.add_theme_color_override("font_color", Color("#4ADE80"))
	_revive_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	_revive_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_revive_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_revive_lbl.visible = false
	add_child(_revive_lbl)

	_revive_bar = ProgressBar.new()
	_revive_bar.anchor_left = 0.5
	_revive_bar.anchor_right = 0.5
	_revive_bar.anchor_top = 0.67
	_revive_bar.anchor_bottom = 0.67
	_revive_bar.offset_left = -150.0
	_revive_bar.offset_right = 150.0
	_revive_bar.offset_top = 0.0
	_revive_bar.offset_bottom = 8.0
	_revive_bar.max_value = 5.0
	_revive_bar.show_percentage = false
	_revive_bar.visible = false
	var rvb_bg := StyleBoxFlat.new()
	rvb_bg.bg_color = Color(0.05, 0.07, 0.10, 0.86)
	var rvb_fill := StyleBoxFlat.new()
	rvb_fill.bg_color = Color("#4ADE80")
	_revive_bar.add_theme_stylebox_override("background", rvb_bg)
	_revive_bar.add_theme_stylebox_override("fill", rvb_fill)
	add_child(_revive_bar)

	_spectate_lbl = Label.new()
	_spectate_lbl.anchor_left = 0.5
	_spectate_lbl.anchor_right = 0.5
	_spectate_lbl.anchor_top = 0.80
	_spectate_lbl.anchor_bottom = 0.80
	_spectate_lbl.offset_left = -260.0
	_spectate_lbl.offset_right = 260.0
	_spectate_lbl.offset_top = -18.0
	_spectate_lbl.offset_bottom = 14.0
	_spectate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spectate_lbl.add_theme_font_size_override("font_size", 15)
	_spectate_lbl.add_theme_color_override("font_color", Color("#38BDF8"))
	_spectate_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_spectate_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_spectate_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_spectate_lbl.visible = false
	add_child(_spectate_lbl)

	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.anchor_left = 0.5
	_scoreboard_panel.anchor_right = 0.5
	_scoreboard_panel.anchor_top = 0.5
	_scoreboard_panel.anchor_bottom = 0.5
	_scoreboard_panel.offset_left = -430.0
	_scoreboard_panel.offset_right = 430.0
	_scoreboard_panel.offset_top = -155.0
	_scoreboard_panel.offset_bottom = 155.0
	_scoreboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.035, 0.042, 0.062, 0.94)
	sb_style.border_color = Color("#FF6A00")
	sb_style.set_border_width_all(1)
	sb_style.border_width_top = 3
	sb_style.set_corner_radius_all(5)
	sb_style.set_content_margin_all(18)
	_scoreboard_panel.add_theme_stylebox_override("panel", sb_style)
	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 10)
	_scoreboard_panel.add_child(sb_vb)
	_scoreboard_lbl = Label.new()
	_scoreboard_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scoreboard_lbl.add_theme_font_size_override("font_size", 16)
	_scoreboard_lbl.add_theme_color_override("font_color", Color("#FACC15"))
	sb_vb.add_child(_scoreboard_lbl)
	sb_vb.add_child(HSeparator.new())
	var sb_grid := GridContainer.new()
	sb_grid.name = "ScoreboardGrid"
	sb_grid.columns = 7
	sb_grid.add_theme_constant_override("h_separation", 20)
	sb_grid.add_theme_constant_override("v_separation", 7)
	sb_vb.add_child(sb_grid)
	_scoreboard_panel.visible = false
	add_child(_scoreboard_panel)

func bind_to(world: Node, player: Node) -> void:
	_world_ref = world
	_player_ref = player
	_last_banner_round = 0
	_feed_items.clear()
	_sync_feed_slots(0.0)
	player.stats_changed.connect(func(): _refresh_player(player))
	player.interaction_prompt_changed.connect(_on_prompt)
	player.hit_feedback.connect(_on_hit)
	player.game_message.connect(_on_message)
	if player.has_signal("directional_damage"):
		player.directional_damage.connect(_on_directional_damage)
	world.round_changed.connect(_on_round_changed)
	if world.has_signal("wave_intermission"):
		world.wave_intermission.connect(_on_wave_intermission)
	if world.has_signal("defense_wheel_requested"):
		world.defense_wheel_requested.connect(_toggle_defense_wheel)
	world.powerup_changed.connect(_on_powerups)
	if world.has_signal("nuke_triggered"):
		world.nuke_triggered.connect(_on_nuke)
	_last_hp = float(player.hp)
	_last_max_hp = maxf(1.0, float(player.max_hp))
	_last_points = GameData.match_points
	if is_instance_valid(_hp_lag_bar):
		_hp_lag_bar.max_value = _last_max_hp
		_hp_lag_bar.value = _last_hp
	if "yaw" in player:
		_prev_yaw = float(player.yaw)
	if "pitch" in player:
		_prev_pitch = float(player.pitch)
	if is_instance_valid(_radar_ctrl):
		var rc := _radar_ctrl as TacticalRadarControl
		rc.world_ref = world
		rc.player_ref = player
		rc.cache_world_walls(world)
	_refresh_player(player)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_update_telemetry(dt)
	_update_timers_and_vfx(dt)
	_update_feed_and_popups(dt)
	_update_interact_pill_motion(dt)
	_update_player_realtime(dt)
	_update_hud_sway(dt)

func _update_telemetry(dt: float) -> void:
	var is_online := NetService.is_multiplayer_match() or MarketService.is_logged_in()
	# Never fire HTTP /api/ping during active match combat; ping uses WS/WebRTC Realtime metrics.
	if is_online and DisplayServer.get_name() != "headless" and get_tree().paused and MarketService.supabase_anon_key == "":
		_ping_probe_timer -= dt
		if _ping_probe_timer <= 0.0:
			_ping_probe_timer = 8.0
			NetService.measure_ping()
	if not is_instance_valid(_fps_lbl):
		return
	var show_fps := bool(GameData.save_data.get("show_fps", true))
	_fps_lbl.visible = show_fps
	if is_instance_valid(_ping_lbl):
		_ping_lbl.visible = is_online
	if not show_fps and not is_online:
		return
	_fps_timer -= dt
	if _fps_timer <= 0.0:
		_fps_timer = 0.30
		var cur_fps := Engine.get_frames_per_second()
		if OS.has_feature("web") and not get_tree().paused:
			var vp_w := get_viewport()
			if vp_w:
				var cur_sc := float(GameData.save_data.get("render_scale", 0.80))
				if cur_fps > 0 and cur_fps < 48:
					_web_low_fps_streak += 1
					_web_high_fps_streak = 0
					if _web_low_fps_streak >= 2 and cur_sc > 0.50:
						cur_sc = maxf(0.50, snappedf(cur_sc - 0.05, 0.01))
						GameData.save_data["render_scale"] = cur_sc
						vp_w.scaling_3d_scale = cur_sc
						_web_low_fps_streak = 0
				elif cur_fps >= 58:
					_web_high_fps_streak += 1
					_web_low_fps_streak = 0
					if _web_high_fps_streak >= 8 and cur_sc < 0.92:
						cur_sc = minf(0.92, snappedf(cur_sc + 0.03, 0.01))
						GameData.save_data["render_scale"] = cur_sc
						vp_w.scaling_3d_scale = cur_sc
						_web_high_fps_streak = 0
				else:
					_web_low_fps_streak = 0
					_web_high_fps_streak = 0
		var rpct := int(round(float(GameData.save_data.get("render_scale", 0.75)) * 100.0))
		if show_fps:
			_fps_lbl.text = "%d FPS  |  ESCALA %d%%" % [cur_fps, rpct]
		if _f3_diag_visible and is_instance_valid(_f3_diag_lbl):
			var dc := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0
			var objs := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
			var phy_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var frm_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var active_svp := 0
			for sv in get_tree().root.find_children("*", "SubViewport", true, false):
				if (sv as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED:
					active_svp += 1
			var fps_opt := preload("res://scripts/maps/fps_visibility_optimizer.gd")
			var vst: Dictionary = fps_opt.current_stats
			_f3_diag_lbl.text = "[F3] DIAGNÓSTICO DE PERFORMANCE\nFPS: %d  |  ESCALA 3D: %d%%\nDRAW CALLS: %d  |  OBJETOS: %d\nPRIMITIVES: %d  |  VRAM: %.1f MB\nPHYSICS: %.2f ms  |  FRAME: %.2f ms\nLUZES ATIVAS: %d / %d  |  CHUNKS: %d\nZUMBIS TELA/OFF: %d / %d\nSUBVIEWPORTS ATIVOS: %d" % [cur_fps, rpct, dc, objs, prims, vram_mb, phy_ms, frm_ms, int(vst.get("lights_active", 0)), int(vst.get("lights_total", 0)), int(vst.get("chunks_total", 0)), int(vst.get("zombies_visible", 0)), int(vst.get("zombies_offscreen", 0)), active_svp]
		if is_instance_valid(_ping_lbl) and is_online:
			var pms := 0
			if is_instance_valid(_world_ref) and _world_ref.has_method("get_effective_ping_ms"):
				pms = int(_world_ref.get_effective_ping_ms())
			else:
				pms = int(NetService.lobby_ping_ms)
			if pms > 0:
				_ping_lbl.text = "PING %d ms" % pms
				var pcol := Color("#4ADE80") if pms < 75 else (Color("#FACC15") if pms < 150 else Color("#F87171"))
				_ping_lbl.add_theme_color_override("font_color", pcol)
			else:
				_ping_lbl.text = "PING ONLINE"
				_ping_lbl.add_theme_color_override("font_color", Color("#38BDF8"))

func _update_timers_and_vfx(dt: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0:
			toast_lbl.visible = false
	if _unlock_banner_timer > 0.0 and is_instance_valid(_unlock_banner):
		_unlock_banner_timer -= dt
		_unlock_banner.modulate.a = clampf(_unlock_banner_timer * 1.4, 0.0, 1.0)
		if _unlock_banner_timer <= 0.0:
			_unlock_banner.visible = false
	if _hit_timer > 0.0:
		_hit_timer -= dt
		if is_instance_valid(_hit_dash_ctrl):
			_hit_dash_ctrl.scale = _hit_dash_ctrl.scale.lerp(Vector2.ONE, clampf(dt * 28.0, 0.0, 1.0))
			_hit_dash_ctrl.modulate.a = clampf(_hit_timer / maxf(0.05, _hit_max_time), 0.0, 1.0)
			if _hit_timer <= 0.0:
				_hit_dash_ctrl.visible = false
	if _dir_dmg_timer > 0.0 and is_instance_valid(_dir_dmg_arc):
		_dir_dmg_timer -= dt
		(_dir_dmg_arc as DirectionalDamageArcControl).arc_alpha = clampf(_dir_dmg_timer / 0.70, 0.0, 1.0)
		_dir_dmg_arc.queue_redraw()
		if _dir_dmg_timer <= 0.0:
			_dir_dmg_arc.visible = false
	if _nuke_alpha > 0.0 and is_instance_valid(_nuke_flash):
		_nuke_alpha = maxf(0.0, _nuke_alpha - dt * 1.45)
		_nuke_flash.color = Color(1.0, 0.98, 0.85, _nuke_alpha)
	if is_instance_valid(_defense_place_hint) and is_instance_valid(_world_ref) and _world_ref.has_method("is_placing_defense"):
		_defense_place_hint.visible = _world_ref.is_placing_defense()
	if not _intermission_active and _round_banner_timer > 0.0 and is_instance_valid(_round_banner_panel):
		_round_banner_timer -= dt
		_round_banner_panel.modulate.a = clampf(_round_banner_timer * 1.15, 0.0, 1.0)
		if _round_banner_timer <= 0.0:
			_round_banner_panel.visible = false
	if _round_flash_timer > 0.0:
		_round_flash_timer = maxf(0.0, _round_flash_timer - dt)
		var ft := clampf(_round_flash_timer / 0.65, 0.0, 1.0)
		var flash_col := Color("#D91E1E").lerp(Color.WHITE, ft * ft)
		var shk := sin(_round_flash_timer * 58.0) * 2.8 * ft
		if is_instance_valid(_tally_icon) and _tally_icon.visible:
			_tally_icon.icon_color = flash_col
			_tally_icon.position.x = shk
		if is_instance_valid(round_num_lbl) and round_num_lbl.visible:
			round_num_lbl.add_theme_color_override("font_color", flash_col)
	if _ammo_kick_scale > 1.001:
		_ammo_kick_scale = lerpf(_ammo_kick_scale, 1.0, clampf(dt * 18.0, 0.0, 1.0))
		ammo_lbl.scale = Vector2.ONE * _ammo_kick_scale
	if _blood_alpha > 0.0:
		_blood_alpha = maxf(0.0, _blood_alpha - dt * 1.8)

	# Smooth active power-up bars every frame without allocating nodes
	if is_instance_valid(_world_ref) and "active_powerups" in _world_ref:
		var ap: Dictionary = _world_ref.active_powerups
		for pu_id in _powerup_slots.keys():
			var slot: Dictionary = _powerup_slots[pu_id]
			var rem := float(ap.get(pu_id, 0.0))
			var pill: Control = slot["pill"]
			if rem > 0.05:
				pill.visible = true
				(slot["bar"] as ProgressBar).value = clampf(rem, 0.0, 25.0)
				(slot["lbl"] as Label).text = "%s  %ds" % [str(slot["title"]), int(ceil(rem))]
			else:
				pill.visible = false

func _update_feed_and_popups(dt: float) -> void:
	for sp_it in _score_popups:
		var l_rem := float(sp_it["life"])
		if l_rem > 0.0:
			l_rem -= dt
			sp_it["life"] = l_rem
			var lbl: Label = sp_it["lbl"]
			if is_instance_valid(lbl):
				lbl.position.y += float(sp_it["vel_y"]) * dt
				lbl.position.x += float(sp_it["vel_x"]) * dt
				lbl.modulate.a = clampf(l_rem / 0.85, 0.0, 1.0)
				if l_rem <= 0.0:
					lbl.visible = false
	_sync_feed_slots(dt)

func _update_interact_pill_motion(dt: float) -> void:
	if not is_instance_valid(_interact_pill):
		return
	var want_show := _interact_target_visible and not get_tree().paused
	var target_a := 1.0 if want_show else 0.0
	_interact_fade = lerpf(_interact_fade, target_a, clampf(dt * 16.0, 0.0, 1.0))
	_interact_pill.visible = _interact_fade > 0.02
	if _interact_pill.visible:
		_interact_pill.modulate.a = _interact_fade
		_interact_pill.pivot_offset = _interact_pill.size * 0.5
		_interact_pill.scale = Vector2.ONE * lerpf(0.95, 1.0, _interact_fade)
		var hold_p := 0.0
		if is_instance_valid(_world_ref) and _world_ref.has_method("get_hold_interact_progress"):
			hold_p = float(_world_ref.get_hold_interact_progress())
		_interact_hold_bar.visible = hold_p > 0.01
		if _interact_hold_bar.visible:
			_interact_hold_bar.value = hold_p

func _update_player_realtime(dt: float) -> void:
	var low_hp_floor := 0.0
	if is_instance_valid(_player_ref) and "hp" in _player_ref:
		var ratio := clampf(float(_player_ref.hp) / maxf(1.0, float(_player_ref.max_hp)), 0.0, 1.0)
		var crit_hp := ratio > 0.0 and ratio <= 0.35
		if ratio > 0.0 and ratio <= 0.40:
			_low_hp_pulse += dt * 4.8
			low_hp_floor = (0.48 + 0.18 * sin(_low_hp_pulse)) * clampf(1.0 - ratio / 0.40, 0.42, 1.0)
		if _hp_fill_sb:
			if crit_hp:
				var p_t := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)
				_hp_fill_sb.bg_color = Color("#F97316").lerp(Color("#EF4444"), p_t)
			else:
				_hp_fill_sb.bg_color = Color("#F1F5F9")
		if is_instance_valid(_op_backdrop):
			var want_acc := Color("#EF4444") if crit_hp else Color("#38BDF8")
			if (_op_backdrop as GradientBackdropControl).accent_color != want_acc:
				(_op_backdrop as GradientBackdropControl).accent_color = want_acc
				_op_backdrop.queue_redraw()

		var paused := get_tree().paused
		var is_dead := bool(_player_ref.get("_is_dead"))
		var is_down := bool(_player_ref.get("downed"))
		var rel := bool(_player_ref.reloading)
		var ads_b := float(_player_ref.get("_ads_blend")) if "_ads_blend" in _player_ref else (1.0 if Input.is_action_pressed("ads") else 0.0)
		var aiming := (Input.is_action_pressed("ads") or ads_b > 0.45) and not rel

		if paused or is_dead:
			cross_group.visible = false
			reload_bar.visible = false
			if is_instance_valid(_sniper_scope_ctrl):
				_sniper_scope_ctrl.visible = false
			if is_instance_valid(_low_ammo_hint):
				_low_ammo_hint.visible = false
		else:
			var cross_alpha := clampf(1.0 - ads_b * 1.45, 0.0, 1.0)
			cross_group.visible = (cross_alpha > 0.02) and not is_down
			cross_group.modulate.a = cross_alpha
			if cross_group.visible and is_instance_valid(_crosshair_ctrl):
				var spd := Vector2(_player_ref.velocity.x, _player_ref.velocity.z).length() if "velocity" in _player_ref else 0.0
				var rec := (_player_ref.recoil_pos as Vector3).z if "recoil_pos" in _player_ref else 0.0
				var air_spread := 5.5 if (_player_ref.has_method("is_on_floor") and not _player_ref.is_on_floor()) else 0.0
				var gap := clampf(6.5 + spd * 1.15 + air_spread + rec * 145.0, 6.0, 24.0)
				var cc := _crosshair_ctrl as TacticalCrosshairControl
				var on_enemy := bool(_player_ref.get("aiming_at_enemy")) if "aiming_at_enemy" in _player_ref else false
				cc.gap = lerpf(cc.gap, gap, clampf(dt * 20.0, 0.0, 1.0))
				cc.core_col = Color("#EF4444") if on_enemy else Color(0.95, 0.98, 1.0, 0.96)
				cc.queue_redraw()
			if is_instance_valid(_sniper_scope_ctrl):
				var is_snip_wep := str(GameData.WEAPONS.get(str(_player_ref.current_weapon), {}).get("type", "")) == "sniper"
				var sc_alpha := clampf((ads_b - 0.58) / 0.32, 0.0, 1.0) if (is_snip_wep and not rel and not is_down) else 0.0
				var sc := _sniper_scope_ctrl as SniperScopeOverlayControl
				sc.visible = sc_alpha > 0.01
				if sc.visible:
					sc.scope_alpha = sc_alpha
					sc.queue_redraw()

			reload_bar.visible = rel
			if rel:
				reload_bar.value = clampf(float(_player_ref.reload_elapsed) / maxf(0.18, float(_player_ref.reload_duration)), 0.0, 1.0)
			if is_instance_valid(_low_ammo_hint):
				var wep_id := str(_player_ref.current_weapon)
				var w_cfg: Dictionary = GameData.WEAPONS.get(wep_id, GameData.WEAPONS["pistol"])
				var a_cfg: Dictionary = _player_ref.ammo.get(wep_id, {"mag": 0, "reserve": 0})
				var cur_mag := int(a_cfg.get("mag", 0))
				var cur_res := int(a_cfg.get("reserve", 0))
				var low_thresh := maxi(2, int(w_cfg.get("mag", 8)) / 4)
				_low_ammo_hint.visible = not rel and not is_down and cur_res > 0 and cur_mag <= low_thresh
				if _low_ammo_hint.visible:
					_low_ammo_hint.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.009)

			var raw_rp = _world_ref.get("_revive_progress") if is_instance_valid(_world_ref) else null
			var rp := float(raw_rp) if raw_rp != null else 0.0
			if is_down and is_instance_valid(_revive_lbl):
				var raw_bt = _player_ref.get("bleedout_timer")
				var bt := int(ceil(float(raw_bt if raw_bt != null else 0.0)))
				_revive_lbl.text = "DERRUBADO! AGUARDANDO RESGATE (%ds)" % bt
				_revive_lbl.add_theme_color_override("font_color", Color("#EF4444"))
				_revive_lbl.visible = true
				_revive_bar.visible = false
			elif is_instance_valid(_world_ref) and rp > 0.05:
				_revive_lbl.text = "REVIVENDO @%s... %.1fs / 5.0s" % [str(_world_ref.get("_revive_target")), rp]
				_revive_lbl.add_theme_color_override("font_color", Color("#4ADE80"))
				_revive_lbl.visible = true
				_revive_bar.value = rp
				_revive_bar.visible = true
			elif is_instance_valid(_revive_lbl):
				_revive_lbl.visible = false
				_revive_bar.visible = false

		if is_instance_valid(_stamina_bar):
			var st_val := float(_player_ref.get("stamina")) if "stamina" in _player_ref else 100.0
			_stamina_bar.value = st_val
			if _stamina_fill_sb:
				_stamina_fill_sb.bg_color = Color("#F59E0B") if bool(_player_ref.get("_sprint_exhausted")) else Color("#38BDF8")
			_stamina_bar.visible = not paused and not is_dead
		if is_instance_valid(_ads_vignette):
			var ads_on := not paused and Input.is_action_pressed("ads") and not rel and not is_down and not is_dead
			var is_sniper := str(GameData.WEAPONS.get(str(_player_ref.current_weapon), {}).get("type", "")) == "sniper"
			var want_a := (0.48 if is_sniper else 0.16) if ads_on else 0.0
			_ads_vignette.modulate.a = lerpf(_ads_vignette.modulate.a, want_a, clampf(dt * 14.0, 0.0, 1.0))
		if is_instance_valid(_spectate_lbl):
			var spec := str(_player_ref.get("spectating_name")) if is_dead else ""
			_spectate_lbl.visible = spec != "" and not paused
			if _spectate_lbl.visible:
				_spectate_lbl.text = "ESPECTADOR: @%s  |  REVIVE NO PRÓXIMO ROUND" % spec
		if OS.has_feature("web"):
			_hud_aux_timer -= dt
			if _hud_aux_timer <= 0.0:
				_hud_aux_timer = 0.066
				_refresh_compass()
				_refresh_radar_and_allies(0.066, paused, is_dead)
		else:
			_refresh_compass()
			_refresh_radar_and_allies(dt, paused, is_dead)
		if is_instance_valid(_scoreboard_panel):
			var show_sb := not paused and (force_scoreboard or Input.is_action_pressed("scoreboard") or Input.is_key_pressed(KEY_TAB))
			_scoreboard_panel.visible = show_sb
			if show_sb:
				_sb_refresh_timer -= dt
				if _sb_refresh_timer <= 0.0:
					_sb_refresh_timer = 0.12
					_refresh_scoreboard()

	if is_instance_valid(_blood_vignette):
		_blood_vignette.modulate.a = clampf(maxf(_blood_alpha, low_hp_floor), 0.0, 0.95)
	blood_flash.color = Color(0.65, 0.0, 0.0, 0.0)

func _update_hud_sway(dt: float) -> void:
	if not is_instance_valid(hud_motion_root):
		return
	var mb_rect: CanvasItem = get_meta("motion_blur_rect", null) as CanvasItem
	var mb_mat: ShaderMaterial = get_meta("motion_blur_mat", null) as ShaderMaterial
	var mb_on := bool(GameData.save_data.get("motion_blur", true))
	var sway_on := hud_sway_enabled and bool(GameData.save_data.get("fx_shake", true))
	if get_tree().paused or not is_instance_valid(_player_ref):
		_sway_pos = _sway_pos.lerp(Vector2.ZERO, clampf(dt * 12.0, 0.0, 1.0))
		hud_motion_root.position = _sway_pos
		if _defense_wheel_open and DisplayServer.get_name() != "headless":
			if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if mb_mat != null:
			mb_mat.set_shader_parameter("u_strength", 0.0)
			mb_mat.set_shader_parameter("u_turn", Vector2.ZERO)
		if is_instance_valid(mb_rect):
			mb_rect.visible = false
		return
	var yaw := float(_player_ref.yaw) if "yaw" in _player_ref else 0.0
	var pitch := float(_player_ref.pitch) if "pitch" in _player_ref else 0.0
	var dyaw := wrapf(yaw - _prev_yaw, -PI, PI)
	var dpitch := pitch - _prev_pitch
	_prev_yaw = yaw
	_prev_pitch = pitch

	if sway_on:
		var vel_x := 0.0
		if "velocity" in _player_ref:
			var vel: Vector3 = _player_ref.velocity
			var rgt := Vector3(cos(yaw), 0.0, -sin(yaw))
			vel_x = vel.dot(rgt)
		var ads_damp := 0.35 if Input.is_action_pressed("ads") else 1.0
		var target := Vector2(
			clampf(dyaw * 85.0 - vel_x * 0.38, -5.0, 5.0) * ads_damp,
			clampf(dpitch * 80.0, -4.0, 4.0) * ads_damp
		)
		_sway_pos = _sway_pos.lerp(target, clampf(dt * 12.0, 0.0, 1.0))
		_sway_pos = _sway_pos.lerp(Vector2.ZERO, clampf(dt * 4.5, 0.0, 1.0))
		hud_motion_root.position = _sway_pos
	else:
		_sway_pos = _sway_pos.lerp(Vector2.ZERO, clampf(dt * 16.0, 0.0, 1.0))
		hud_motion_root.position = _sway_pos

	if _defense_wheel_open and DisplayServer.get_name() != "headless":
		if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if mb_mat != null:
		if not mb_on:
			set_meta("motion_blur_val", 0.0)
			set_meta("motion_blur_turn", Vector2.ZERO)
			mb_mat.set_shader_parameter("u_strength", 0.0)
			mb_mat.set_shader_parameter("u_turn", Vector2.ZERO)
			if is_instance_valid(mb_rect):
				mb_rect.visible = false
			return
		var hspd := Vector2(_player_ref.velocity.x, _player_ref.velocity.z).length() if "velocity" in _player_ref else 0.0
		var spr_b := float(_player_ref.get("sprint_blend")) if "sprint_blend" in _player_ref else 0.0
		var sld_b := float(_player_ref.get("_slide_blend")) if "_slide_blend" in _player_ref else 0.0
		var ads_b := float(_player_ref.get("_ads_blend")) if "_ads_blend" in _player_ref else 0.0
		var safe_dt := maxf(dt, 0.004)
		var yaw_rate := dyaw / safe_dt
		var pitch_rate := dpitch / safe_dt
		var turn_spd := Vector2(yaw_rate, pitch_rate).length()
		var walk_m := clampf((hspd - 0.6) / 5.0, 0.0, 1.0) * 0.36
		var turn_m := clampf((turn_spd - 0.55) / 5.5, 0.0, 0.55)
		var blur_tgt := clampf((walk_m + spr_b * 0.72 + sld_b * 1.05 + turn_m) * (1.0 - ads_b * 0.90), 0.0, 1.15)
		var cur_b: float = float(get_meta("motion_blur_val", 0.0))
		var next_b := lerpf(cur_b, blur_tgt, clampf(dt * 14.0, 0.0, 1.0))
		var turn_tgt := Vector2(
			clampf(-yaw_rate * 0.0055, -0.028, 0.028),
			clampf(pitch_rate * 0.0045, -0.022, 0.022)
		) * (1.0 - ads_b * 0.85)
		var cur_t: Vector2 = get_meta("motion_blur_turn", Vector2.ZERO) as Vector2
		var next_t := cur_t.lerp(turn_tgt, clampf(dt * 16.0, 0.0, 1.0))
		set_meta("motion_blur_val", next_b)
		set_meta("motion_blur_turn", next_t)
		var active_blur := next_b > 0.015 or next_t.length() > 0.002
		if is_instance_valid(mb_rect):
			mb_rect.visible = active_blur
		if active_blur:
			mb_mat.set_shader_parameter("u_strength", next_b)
			mb_mat.set_shader_parameter("u_turn", next_t)

func _refresh_player(player: Node) -> void:
	var cur_hp := float(player.hp)
	var mhp := maxf(1.0, float(player.max_hp))
	if cur_hp < _last_hp:
		_blood_alpha = 0.65
		if is_instance_valid(_hp_lag_bar):
			_hp_lag_bar.max_value = mhp
			_hp_lag_bar.value = maxf(_hp_lag_bar.value, _last_hp)
			if is_instance_valid(_hp_lag_tween):
				_hp_lag_tween.kill()
			_hp_lag_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_hp_lag_tween.tween_property(_hp_lag_bar, "value", cur_hp, 0.55)
	elif is_instance_valid(_hp_lag_bar):
		_hp_lag_bar.max_value = mhp
		if _hp_lag_bar.value < cur_hp or absf(mhp - _last_max_hp) > 1.0:
			_hp_lag_bar.value = cur_hp
	_last_hp = cur_hp
	_last_max_hp = mhp
	hp_bar.max_value = mhp
	hp_bar.value = cur_hp
	hp_lbl.text = "%d / %d" % [int(ceil(cur_hp)), int(round(mhp))] if mhp > 100.5 else ("%d" % int(ceil(cur_hp)))

	# Perks tray: completely hidden when 0 perks owned; pooled 36x36 emblem shields with elastic pop on buy
	var perk_ids: Array[String] = []
	for id in player.active_perks.keys():
		if bool(player.active_perks[id]):
			perk_ids.append(str(id))
	perk_ids.sort()
	var p_sig := ",".join(perk_ids)
	if p_sig != _last_perks_sig:
		var prev_parts := _last_perks_sig.split(",", false)
		_last_perks_sig = p_sig
		perks_lbl.visible = false
		perks_lbl.text = ""
		perk_badges_row.visible = not perk_ids.is_empty()
		for slot_id in _perk_slots.keys():
			var b: Control = _perk_slots[slot_id]
			var owned := perk_ids.has(slot_id)
			var newly := owned and not prev_parts.has(slot_id) and _last_points >= 0
			b.visible = owned
			if newly and DisplayServer.get_name() != "headless":
				b.scale = Vector2(1.48, 1.48)
				var ptw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				ptw.tween_property(b, "scale", Vector2.ONE, 0.45)

	# Points & negative spend delta popups
	var cur_pts := GameData.match_points
	if _last_points >= 0 and cur_pts != _last_points:
		var delta_pts := cur_pts - _last_points
		if delta_pts < 0 or _hit_spawned_pts_frame != Engine.get_process_frames():
			_spawn_point_popup(delta_pts, delta_pts > 0)
	_last_points = cur_pts
	points_lbl.text = "$ %d" % cur_pts

	# Re-evaluate interact prompt cost affordability immediately when money changes
	if _last_prompt_raw != "__init__" and _last_prompt_raw != "":
		_apply_prompt_visuals(_last_prompt_raw)

	var wep_id := str(player.current_weapon)
	var w: Dictionary = GameData.WEAPONS.get(wep_id, GameData.WEAPONS["pistol"])
	var skin := GameData.get_weapon_skin(wep_id)
	var skin_id := GameData.get_weapon_skin_id(wep_id)
	var pap_lvl := int(player.get_pap_level(wep_id)) if player.has_method("get_pap_level") else (1 if bool(player.pack_a_punched.get(wep_id, false)) else 0)
	var is_pap := pap_lvl > 0
	weapon_name_lbl.text = ("PAP NV %d • %s" % [pap_lvl, str(w["pap_name"])]) if is_pap else str(w["name"])
	var rar := str(skin["rarity"]) if skin_id != "standard" else str(w["rarity"])
	rarity_lbl.text = "%s • %s" % [rar, str(skin["name"])]
	var rar_col: Color = GameData.RARITY_COLORS.get(rar, Color("#CBD5E1"))
	if rar == "COMUM":
		rar_col = Color("#CBD5E1")
	var final_rar_col := Color("#E879F9") if is_pap else rar_col
	rarity_lbl.modulate = final_rar_col
	if is_instance_valid(rarity_line):
		rarity_line.color = Color(final_rar_col.r, final_rar_col.g, final_rar_col.b, 0.90)
	if is_instance_valid(_wep_backdrop):
		(_wep_backdrop as GradientBackdropControl).accent_color = Color(final_rar_col.r, final_rar_col.g, final_rar_col.b, 0.92)
		_wep_backdrop.queue_redraw()

	var a: Dictionary = player.ammo.get(wep_id, {"mag": 0, "reserve": 0})
	var mag := int(a["mag"])
	var res := int(a["reserve"])
	if wep_id == _last_wep_id and _last_mag >= 0 and mag < _last_mag:
		_ammo_kick_scale = 1.14
		ammo_lbl.scale = Vector2.ONE * _ammo_kick_scale
	_last_wep_id = wep_id
	_last_mag = mag
	ammo_lbl.text = "%d" % mag
	ammo_lbl.modulate = Color("#EF4444") if mag == 0 else (Color("#F59E0B") if mag <= maxi(2, int(w["mag"]) / 4) else Color("#F8FAFC"))
	if is_instance_valid(reserve_lbl):
		reserve_lbl.text = "/ %d" % res

	if "loadout" in player and (player.loadout as Array).size() > 1:
		var other_id := ""
		for lw in player.loadout:
			if str(lw) != wep_id:
				other_id = str(lw)
				break
		if other_id != "" and GameData.WEAPONS.has(other_id):
			var oa: Dictionary = player.ammo.get(other_id, {"mag": 0, "reserve": 0})
			secondary_lbl.text = "[1/2] %s (%d/%d)" % [str(GameData.WEAPONS[other_id]["name"]), int(oa["mag"]), int(oa["reserve"])]
			secondary_lbl.visible = true
		else:
			secondary_lbl.visible = false
	else:
		secondary_lbl.visible = false

	var mk := int(player.consumables["medkit"])
	var gr := int(player.consumables["grenades"])
	supply_lbl.text = "[H] MEDI-SHOT: %d   |   [G] GRANADA: %d" % [mk, gr]
	if mk != _last_medkit and _supply_slots.has("medkit"):
		_last_medkit = mk
		var mslot: Dictionary = _supply_slots["medkit"]
		(mslot["count"] as Label).text = str(mk)
		(mslot["root"] as Control).modulate.a = 1.0 if mk > 0 else 0.35
	if gr != _last_grenades and _supply_slots.has("grenades"):
		_last_grenades = gr
		var gslot: Dictionary = _supply_slots["grenades"]
		(gslot["count"] as Label).text = str(gr)
		(gslot["root"] as Control).modulate.a = 1.0 if gr > 0 else 0.35

	var icon_key := "%s|%s" % [wep_id, skin_id]
	if icon_key != _last_icon_key:
		_last_icon_key = icon_key
		Preview3DService.bind_weapon_3d(weapon_icon, wep_id, skin_id)

func _build_duskline_defense_wheel() -> void:
	_defense_wheel = Control.new()
	_defense_wheel.name = "DusklineDefenseWheel"
	_defense_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defense_wheel.visible = false
	add_child(_defense_wheel)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.07, 0.62)
	_defense_wheel.add_child(dim)
	var center := PanelContainer.new()
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -260.0
	center.offset_right = 260.0
	center.offset_top = -190.0
	center.offset_bottom = 190.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, 0.92)
	sb.border_color = Color("#38e8ff")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	center.add_theme_stylebox_override("panel", sb)
	_defense_wheel.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)
	var ttl := Label.new()
	ttl.text = "D E F E S A S   T Á T I C A S"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 24)
	ttl.add_theme_color_override("font_color", Color("#F8FAFC"))
	vb.add_child(ttl)
	var sub := Label.new()
	sub.text = "COMPRE E POSICIONE NO CHÃO COM HOLOGRAMA (MÁX. 3 ATIVAS)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color("#38e8ff"))
	vb.add_child(sub)
	for opt in [
		{"key": "1", "id": "sentry", "label": "[1]  TORRETA SENTINELA MK I  •  $ 1.400", "desc": "Metralhadora automática ciano — caça zumbis à vista (90s)", "col": Color("#38e8ff")},
		{"key": "2", "id": "launcher", "label": "[2]  LANÇADOR DE MÍSSEIS MK I  •  $ 3.000", "desc": "Foguetes explosivos automáticos — limpa hordas em área (90s)", "col": Color("#fb923c")},
		{"key": "3", "id": "repair", "label": "[3]  REPARAR TODAS AS DEFESAS  •  $ 500", "desc": "Restaura +60s em todas as torretas e lançadores ativos", "col": Color("#4ade80")},
	]:
		var btn := Button.new()
		btn.text = "%s\n%s" % [opt["label"], opt["desc"]]
		btn.custom_minimum_size = Vector2(0, 64)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.08, 0.11, 0.16, 0.92)
		bsb.border_color = opt["col"]
		bsb.set_border_width_all(1)
		bsb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", bsb)
		btn.add_theme_color_override("font_color", Color("#F8FAFC"))
		var oid := str(opt["id"])
		btn.pressed.connect(func(): _pick_defense_option(oid))
		vb.add_child(btn)
	var foot := Label.new()
	foot.text = "[1-3] ESCOLHER   •   [CLIQUE ESQ] POSICIONAR   •   [ESC] FECHAR"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 11)
	foot.add_theme_color_override("font_color", Color("#94A3B8"))
	vb.add_child(foot)

	_defense_place_hint = Label.new()
	_defense_place_hint.text = "[CLIQUE ESQ] POSICIONAR NO CHÃO   •   [R] GIRAR   •   [CLIQUE DIR / ESC] CANCELAR"
	_defense_place_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defense_place_hint.anchor_left = 0.5
	_defense_place_hint.anchor_right = 0.5
	_defense_place_hint.anchor_top = 0.78
	_defense_place_hint.anchor_bottom = 0.78
	_defense_place_hint.offset_left = -360.0
	_defense_place_hint.offset_right = 360.0
	_defense_place_hint.offset_top = -14.0
	_defense_place_hint.offset_bottom = 18.0
	_defense_place_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_defense_place_hint.add_theme_font_size_override("font_size", 14)
	_defense_place_hint.add_theme_color_override("font_color", Color("#38e8ff"))
	_defense_place_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_defense_place_hint.add_theme_constant_override("shadow_offset_x", 1)
	_defense_place_hint.add_theme_constant_override("shadow_offset_y", 2)
	_defense_place_hint.visible = false
	add_child(_defense_place_hint)

func _toggle_defense_wheel() -> void:
	if not is_instance_valid(_defense_wheel):
		return
	_defense_wheel_open = not _defense_wheel_open
	_defense_wheel.visible = _defense_wheel_open
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _defense_wheel_open else Input.MOUSE_MODE_CAPTURED)
		if OS.has_feature("web") and _defense_wheel_open:
			JavaScriptBridge.eval("try{if(document.pointerLockElement)document.exitPointerLock()}catch(e){}")

func _pick_defense_option(opt_id: String) -> void:
	_defense_wheel_open = false
	if is_instance_valid(_defense_wheel):
		_defense_wheel.visible = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if not is_instance_valid(_world_ref) or not is_instance_valid(_player_ref):
		return
	if opt_id == "repair" and _world_ref.has_method("repair_all_defenses"):
		_world_ref.repair_all_defenses(_player_ref)
	elif _world_ref.has_method("start_defense_placement"):
		_world_ref.start_defense_placement(opt_id, _player_ref)

func _input(event: InputEvent) -> void:
	if _defense_wheel_open and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_1:
			_pick_defense_option("sentry")
			get_viewport().set_input_as_handled()
		elif kc == KEY_2:
			_pick_defense_option("launcher")
			get_viewport().set_input_as_handled()
		elif kc == KEY_3:
			_pick_defense_option("repair")
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			_toggle_defense_wheel()
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE or kc == KEY_4:
			_toggle_defense_wheel()
			get_viewport().set_input_as_handled()

func _on_wave_intermission(cleared_round: int, sec_left: float) -> void:
	if not is_instance_valid(_round_banner_panel):
		return
	if sec_left <= 0.05:
		_intermission_active = false
		if is_instance_valid(_next_wave_box):
			_next_wave_box.visible = false
		return
	_intermission_active = true
	_round_banner_sub.text = "Á R E A   L I M P A"
	_round_banner_sub.add_theme_color_override("font_color", Color("#F5C451"))
	_round_banner_lbl.text = "O N D A  %d  M A N T I D A" % cleared_round
	_round_banner_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	_round_banner_rule.color = Color(0.96, 0.77, 0.32, 0.65)
	if is_instance_valid(_round_banner_detail):
		_round_banner_detail.text = "+20 HP RECUPERADO  •  RECARREGUE E REFORCE AS JANELAS"
		_round_banner_detail.visible = true
	if is_instance_valid(_round_banner_threat):
		_round_banner_threat.visible = false
	_round_banner_panel.visible = true
	_round_banner_panel.modulate.a = clampf(sec_left * 1.5, 0.0, 1.0)
	if is_instance_valid(_next_wave_box) and is_instance_valid(_next_wave_num):
		_next_wave_box.visible = true
		_next_wave_num.text = "%02d" % maxi(1, int(ceil(sec_left)))

func _get_duskline_wave_meta(round_num: int) -> Dictionary:
	var presets := [
		{"title": "P R I M E I R O   C O N T A T O", "desc": "Infectados rompendo o perímetro — mantenha linha de tiro limpa"},
		{"title": "D O I S   A   D O I S", "desc": "Eles avançam em duplas: um distrai, o outro flanqueia"},
		{"title": "C E R C O   F E C H A D O", "desc": "Corredores rápidos detectados — proteja suas costas"},
		{"title": "F R E N E S I   C A R M E S I M", "desc": "Horda em aceleração constante pelas janelas"},
		{"title": "P R E S S Ã O   T O T A L", "desc": "Múltiplas frentes simultâneas — use barris e torreta"},
		{"title": "S O M B R A S   D A   N O I T E", "desc": "Avanço coordenado e resistente — mire na cabeça"},
		{"title": "A S S A L T O   B L I N D A D O", "desc": "Alvos pesados com blindagem — considere Pack-a-Punch"},
		{"title": "P R O T O C O L O   Z E R O", "desc": "Contenção máxima — sobreviva à onda letal"},
	]
	if round_num % 5 == 0:
		return {"title": "C H E F E   A L F A", "desc": "Horda de elite com Chefão blindado na zona de combate"}
	return presets[(round_num - 1) % presets.size()]

func _on_round_changed(round_num: int, remaining: int, total: int) -> void:
	if is_instance_valid(_tally_icon):
		_tally_icon.visible = round_num <= 5
		_tally_icon.tally_value = clampi(round_num, 1, 5)
		_tally_icon.icon_color = Color("#D91E1E")
		_tally_icon.position.x = 0.0
	if is_instance_valid(_round_prefix_lbl):
		_round_prefix_lbl.visible = false
	round_num_lbl.visible = round_num > 5
	round_num_lbl.text = "ROUND %d" % round_num
	round_num_lbl.add_theme_color_override("font_color", Color("#D91E1E"))
	round_sub_lbl.text = "%d RESTANTES" % remaining
	if round_num != _last_banner_round and is_instance_valid(_round_banner_panel):
		_intermission_active = false
		if is_instance_valid(_next_wave_box):
			_next_wave_box.visible = false
		_last_banner_round = round_num
		_round_flash_timer = 0.65
		var is_boss := (round_num % 5 == 0)
		var meta := _get_duskline_wave_meta(round_num)
		_round_banner_sub.text = "O N D A  %02d%s" % [round_num, "  •  A L E R T A   C H E F Ã O" if is_boss else ""]
		_round_banner_sub.add_theme_color_override("font_color", Color("#EF4444") if is_boss else Color("#F5C451"))
		_round_banner_lbl.text = str(meta["title"])
		_round_banner_lbl.add_theme_color_override("font_color", Color("#FCA5A5") if is_boss else Color("#F8FAFC"))
		_round_banner_rule.color = Color("#EF4444") if is_boss else Color(0.96, 0.77, 0.32, 0.70)
		if is_instance_valid(_round_banner_detail):
			_round_banner_detail.text = "%s\n%d INFECTADOS NO SETOR" % [str(meta["desc"]), maxi(remaining, total)]
			_round_banner_detail.visible = true
		if is_instance_valid(_round_banner_threat):
			var filled := clampi(round_num, 1, 10)
			var dots := "■ ".repeat(filled) + "· ".repeat(10 - filled)
			var lvl_txt := "AMEAÇA CRÍTICA" if (is_boss or round_num >= 8) else ("AMEAÇA ELEVADA" if round_num >= 4 else "CONTATO TÁTICO")
			_round_banner_threat.text = "%s  %s" % [dots.strip_edges(), lvl_txt]
			_round_banner_threat.add_theme_color_override("font_color", Color("#EF4444") if is_boss else Color("#F5C451"))
			_round_banner_threat.visible = true
		_round_banner_panel.visible = true
		_round_banner_panel.modulate.a = 1.0
		_round_banner_timer = 3.6
		if DisplayServer.get_name() != "headless":
			_round_banner_panel.pivot_offset = _round_banner_panel.size * 0.5
			_round_banner_panel.scale = Vector2(0.94, 0.94)
			var btw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			btw.tween_property(_round_banner_panel, "scale", Vector2.ONE, 0.42)
		if DisplayServer.get_name() != "headless" and is_instance_valid(_tally_icon) and _tally_icon.visible:
			_tally_icon.pivot_offset = _tally_icon.size * 0.5
			_tally_icon.scale = Vector2(1.42, 1.42)
			var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(_tally_icon, "scale", Vector2.ONE, 0.52)

func _on_prompt(prompt_text: String) -> void:
	var clean := _sanitize_hud_text(prompt_text)
	interact_lbl.text = clean
	interact_lbl.visible = false
	_last_prompt_raw = clean
	if clean == "":
		_interact_target_visible = false
		return
	_apply_prompt_visuals(clean)
	_interact_target_visible = true

func _apply_prompt_visuals(clean: String) -> void:
	if not is_instance_valid(_interact_pill):
		return
	var key_txt := ""
	var body := clean
	if body.begins_with("[SEGURE E] "):
		key_txt = "SEGURE E"
		body = body.substr(11)
	elif body.begins_with("[E] "):
		key_txt = "E"
		body = body.substr(4)
	_interact_key_panel.visible = key_txt != ""
	_interact_key_lbl.text = key_txt

	var cost_val := -1
	var action_part := body
	var cost_idx := body.find("• $ ")
	if cost_idx >= 0:
		var after_dollar := body.substr(cost_idx + 4)
		var sp_i := after_dollar.find(" ")
		var num_str := after_dollar if sp_i < 0 else after_dollar.substr(0, sp_i)
		if num_str.is_valid_int():
			cost_val = num_str.to_int()
			var tail := "" if sp_i < 0 else after_dollar.substr(sp_i)
			action_part = body.substr(0, cost_idx).strip_edges() + tail
	_interact_action_lbl.text = action_part

	if cost_val >= 0:
		var affordable := GameData.match_points >= cost_val
		_last_prompt_affordable = affordable
		_interact_cost_lbl.visible = true
		if affordable:
			_interact_cost_lbl.text = "$ %d" % cost_val
			_interact_cost_lbl.add_theme_color_override("font_color", Color("#FACC15"))
			_interact_key_panel.modulate.a = 1.0
		else:
			_interact_cost_lbl.text = "$ %d • FUNDOS INSUFICIENTES" % cost_val
			_interact_cost_lbl.add_theme_color_override("font_color", Color("#F87171"))
			_interact_key_panel.modulate.a = 0.45
	else:
		_last_prompt_affordable = true
		_interact_cost_lbl.visible = false
		_interact_key_panel.modulate.a = 1.0

func _on_hit(is_headshot: bool, is_kill: bool, dmg: int, _pos: Vector3, pts: int = 0) -> void:
	if dmg > 0 and is_instance_valid(_hit_dash_ctrl):
		var hc := _hit_dash_ctrl as HitDashControl
		hc.visible = true
		hc.double_mark = is_kill or is_headshot
		hc.dash_col = Color("#EF4444") if is_kill else (Color("#F97316") if is_headshot else Color.WHITE)
		hc.queue_redraw()
		hc.scale = Vector2(1.45, 1.45) if (is_kill or is_headshot) else Vector2(1.18, 1.18)
		hc.modulate.a = 1.0
	if dmg > 0:
		_hit_max_time = 0.15 if (is_kill or is_headshot) else 0.12
		_hit_timer = _hit_max_time
	if pts > 0:
		_hit_spawned_pts_frame = Engine.get_process_frames()
		_spawn_point_popup(pts, is_headshot or is_kill)
		if is_kill:
			_push_feed_event("headshot" if is_headshot else "skull", "TIRO NA CABEÇA" if is_headshot else "ABATE DE ZUMBI", pts, Color("#EF4444") if is_headshot else Color("#FACC15"))
		elif is_headshot:
			_push_feed_event("headshot", "ACERTO CRÍTICO", pts, Color("#F97316"))
		elif dmg == 0:
			_push_feed_event("crate", "BARREIRA REPARADA", pts, Color("#FACC15"))

func _spawn_point_popup(delta_pts: int, emphasize: bool = false) -> void:
	if _score_popups.is_empty():
		return
	for sp_prev in _score_popups:
		if float(sp_prev["life"]) > 0.0 and is_instance_valid(sp_prev["lbl"]):
			var pl_prev: Label = sp_prev["lbl"]
			pl_prev.position.y -= 17.0
			if pl_prev.position.y < -10.0:
				sp_prev["life"] = 0.0
				pl_prev.visible = false
	var slot: Dictionary = _score_popups[_score_pool_idx]
	_score_pool_idx = (_score_pool_idx + 1) % _score_popups.size()
	var lbl: Label = slot["lbl"]
	if not is_instance_valid(lbl):
		return
	lbl.text = ("+%d" % delta_pts) if delta_pts > 0 else str(delta_pts)
	lbl.modulate = Color("#EF4444") if delta_pts < 0 else (Color("#FACC15") if emphasize else Color("#FDE047"))
	lbl.position = Vector2(2.0, 28.0)
	lbl.visible = true
	slot["life"] = 0.85
	slot["vel_x"] = 22.0
	slot["vel_y"] = -14.0

func _on_directional_damage(angle_rad: float) -> void:
	if is_instance_valid(_dir_dmg_arc):
		_dir_dmg_arc.rotation = angle_rad
		(_dir_dmg_arc as DirectionalDamageArcControl).arc_alpha = 1.0
		_dir_dmg_arc.queue_redraw()
		_dir_dmg_arc.visible = true
		_dir_dmg_timer = 0.70

func _on_nuke() -> void:
	_nuke_alpha = 0.85
	_push_feed_event("nuke", "NUKE DETONADA", 0, Color("#22C55E"))

func _push_feed_event(icon_kind: String, action_title: String, pts: int, acc_col: Color) -> void:
	_feed_items.push_front({
		"icon": icon_kind,
		"title": _sanitize_hud_text(action_title),
		"pts": pts,
		"acc": acc_col,
		"life": 1.80,
		"slide": 18.0,
	})
	if _feed_items.size() > 4:
		_feed_items.resize(4)
	_sync_feed_slots(0.0)

func _sync_feed_slots(dt: float) -> void:
	for i in range(_feed_items.size() - 1, -1, -1):
		var it: Dictionary = _feed_items[i]
		it["life"] = float(it["life"]) - dt
		it["slide"] = lerpf(float(it["slide"]), 0.0, clampf(dt * 16.0, 0.0, 1.0))
		if float(it["life"]) <= 0.0:
			_feed_items.remove_at(i)
	for si in _feed_slots.size():
		var sl: Dictionary = _feed_slots[si]
		var wrap: Control = sl["wrap"]
		var row: HBoxContainer = sl["row"]
		if si < _feed_items.size():
			var d: Dictionary = _feed_items[si]
			var rem := float(d["life"])
			wrap.visible = true
			row.modulate.a = clampf(rem / 0.45, 0.0, 1.0)
			row.position.x = float(d["slide"])
			var pts_val := int(d["pts"])
			var pl: Label = sl["pts"]
			pl.visible = pts_val > 0
			pl.text = "+%d" % pts_val
			(sl["act"] as Label).text = str(d["title"])
			var fic: TacticalIconScript = sl["icon"]
			if fic.icon_kind != str(d["icon"]) or fic.accent_color != d["acc"]:
				fic.icon_kind = str(d["icon"])
				fic.accent_color = d["acc"]
		else:
			wrap.visible = false

func _refresh_compass() -> void:
	if not is_instance_valid(_compass_ctrl) or not is_instance_valid(_player_ref):
		return
	var yaw_f := float(_player_ref.yaw) if "yaw" in _player_ref else 0.0
	var deg := fposmod(rad_to_deg(-yaw_f), 360.0)
	var cc := _compass_ctrl as TacticalCompassControl
	var obj_sig := ""
	if is_instance_valid(_world_ref) and _world_ref.has_method("get_compass_objective"):
		var obj: Dictionary = _world_ref.get_compass_objective()
		if not obj.is_empty():
			var p_pos := (_player_ref as Node3D).global_position
			var t_pos: Vector3 = obj["pos"]
			var d_xz := Vector2(t_pos.x - p_pos.x, t_pos.z - p_pos.z)
			var dist := int(round(p_pos.distance_to(t_pos)))
			var o_deg := fposmod(rad_to_deg(atan2(d_xz.x, -d_xz.y)), 360.0)
			var o_lbl := str(obj.get("label", ""))
			var o_col: Color = obj.get("color", Color("#F59E0B"))
			obj_sig = "%s|%d|%.1f" % [o_lbl, dist, o_deg]
			cc.obj_valid = true
			cc.obj_deg = o_deg
			cc.obj_dist = dist
			cc.obj_label = o_lbl
			cc.obj_color = o_col
		else:
			cc.obj_valid = false
	else:
		cc.obj_valid = false

	if absf(deg - _compass_yaw_deg) > 0.12 or obj_sig != _compass_obj_cache:
		_compass_yaw_deg = deg
		_compass_obj_cache = obj_sig
		cc.yaw_deg = deg
		cc.queue_redraw()

func _refresh_radar_and_allies(dt: float, paused: bool, is_dead: bool) -> void:
	if is_instance_valid(_radar_ctrl):
		_radar_ctrl.visible = radar_enabled and not paused and not is_dead
		if _radar_ctrl.visible:
			_radar_refresh_timer -= dt
			if _radar_refresh_timer <= 0.0:
				_radar_refresh_timer = 0.055
				_radar_ctrl.queue_redraw()
	if not is_instance_valid(_downed_pill):
		return
	var show_d := false
	if not paused and not is_dead and is_instance_valid(_world_ref) and is_instance_valid(_player_ref):
		var rps = _world_ref.get("_remote_players")
		if rps is Dictionary:
			var p_pos := (_player_ref as Node3D).global_position
			var best_d := INF
			var best_name := ""
			var best_pos := Vector3.ZERO
			for uname in rps.keys():
				var rp: Dictionary = rps[uname]
				if bool(rp.get("downed", false)) and is_instance_valid(rp.get("node")):
					var rp_pos := (rp["node"] as Node3D).global_position
					var da := p_pos.distance_to(rp_pos)
					if da < best_d:
						best_d = da
						best_name = str(uname)
						best_pos = rp_pos
			if best_name != "":
				show_d = true
				var yaw_f := float(_player_ref.yaw) if "yaw" in _player_ref else 0.0
				var fwd := Vector2(-sin(yaw_f), -cos(yaw_f))
				var rgt := Vector2(cos(yaw_f), -sin(yaw_f))
				var dv := Vector2(best_pos.x - p_pos.x, best_pos.z - p_pos.z)
				var ang := atan2(dv.dot(rgt), dv.dot(fwd))
				var arrow := "^" if absf(ang) < 0.55 else (">" if ang >= 0.55 and ang <= 2.45 else ("<" if ang <= -0.55 and ang >= -2.45 else "v"))
				_downed_pill_lbl.text = "%s REVIVER @%s • %dm" % [arrow, best_name.substr(0, 12), int(round(best_d))]
				var vp_s := get_viewport().get_visible_rect().size
				var rad_x := minf(vp_s.x * 0.34, 340.0)
				var rad_y := minf(vp_s.y * 0.28, 190.0)
				var sx := clampf(sin(ang) * rad_x, -rad_x, rad_x)
				var sy := clampf(-cos(ang) * rad_y, -rad_y, rad_y)
				_downed_pill.offset_left = sx - 90.0
				_downed_pill.offset_right = sx + 90.0
				_downed_pill.offset_top = sy - 16.0
				_downed_pill.offset_bottom = sy + 16.0
				_downed_pill.modulate.a = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.012)
	_downed_pill.visible = show_d

func _refresh_scoreboard() -> void:
	if not is_instance_valid(_scoreboard_lbl) or not is_instance_valid(_world_ref) or not _world_ref.has_method("get_scoreboard_rows"):
		return
	var rows: Array = _world_ref.get_scoreboard_rows()
	var mode_str := "CO-OP SALA " + NetService.get_room_code() if NetService.is_multiplayer_match() else "MODO SOLO"
	_scoreboard_lbl.text = "PLACAR  •  CODY ZOMBIES  •  %s  •  ROUND %d" % [mode_str, GameData.match_round]
	var grid := _scoreboard_panel.find_child("ScoreboardGrid", true, false) as GridContainer
	if grid == null:
		return
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var hdrs := ["JOGADOR", "DINHEIRO", "KILLS", "CAIU", "REVIVES", "HEADSHOTS", "PING"]
	for i in hdrs.size():
		var hl := Label.new()
		hl.text = hdrs[i]
		hl.add_theme_font_size_override("font_size", 12)
		hl.add_theme_color_override("font_color", Color("#FF8A3D") if i == 0 else Color("#94A3B8"))
		if i == 0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(hl)
	for r in rows:
		var nm := str(r["name"]).substr(0, 18)
		var tag := " (CAÍDO)" if bool(r["downed"]) else (" [PAP]" if bool(r["pap"]) else "")
		var downs_n := int(r.get("downs", 0))
		var r_ping := int(r.get("ping", 0))
		var ping_str := ("%d ms" % r_ping) if r_ping > 0 else ("LOCAL" if not NetService.is_multiplayer_match() else "-- ms")
		var vals := [
			nm + tag,
			"$%d" % int(r["pts"]),
			str(int(r["kills"])),
			str(downs_n),
			str(int(r["revives"])),
			str(int(r["hs"])),
			ping_str,
		]
		var is_self := bool(r.get("self", false))
		var rcol := Color("#FACC15") if is_self else Color("#E2E8F0")
		for i in vals.size():
			var vl := Label.new()
			vl.text = vals[i]
			vl.add_theme_font_size_override("font_size", 14)
			var col := rcol
			if i == 1:
				col = Color("#4ADE80")
			elif i == 3 and downs_n > 0:
				col = Color("#F87171")
			elif i == 6 and r_ping > 0:
				col = Color("#4ADE80") if r_ping < 75 else (Color("#FACC15") if r_ping < 150 else Color("#F87171"))
			vl.add_theme_color_override("font_color", col)
			if i == 0:
				vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(vl)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_F3:
			_f3_diag_visible = not _f3_diag_visible
			if is_instance_valid(_f3_diag_panel):
				_f3_diag_panel.visible = _f3_diag_visible
			get_viewport().set_input_as_handled()

func show_warzone_unlock_banner(title: String, subtitle: String) -> void:
	if not is_instance_valid(_unlock_banner):
		return
	_unlock_title_lbl.text = title.to_upper()
	_unlock_sub_lbl.text = subtitle
	_unlock_banner.visible = true
	_unlock_banner.modulate.a = 1.0
	_unlock_banner_timer = 3.2

func _on_message(text: String, color: Color) -> void:
	var clean := _sanitize_hud_text(text)
	if "PACK-A-PUNCH" in clean.to_upper() or "SUBIU DE NÍVEL" in clean.to_upper() or "DESBLOQUEAD" in clean.to_upper():
		show_warzone_unlock_banner("MELHORIA // DESBLOQUEIO", clean)
		return
	toast_lbl.text = clean
	toast_lbl.modulate = color
	toast_lbl.visible = clean != ""
	_toast_timer = 2.2

func _on_powerups(pu: Dictionary) -> void:
	for pu_id in _powerup_slots.keys():
		var slot: Dictionary = _powerup_slots[pu_id]
		var rem := float(pu.get(pu_id, 0.0))
		var pill: Control = slot["pill"]
		if rem > 0.05:
			pill.visible = true
			(slot["bar"] as ProgressBar).value = clampf(rem, 0.0, 25.0)
			(slot["lbl"] as Label).text = "%s  %ds" % [str(slot["title"]), int(ceil(rem))]
		else:
			pill.visible = false
	powerup_lbl.visible = false

func _sanitize_hud_text(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var code := raw.unicode_at(i)
		if code >= 0x2600 or (code >= 0x2300 and code <= 0x25FF):
			continue
		out += raw[i]
	return out.strip_edges()
