class_name TacticalIcon
extends Control

var icon_kind: String = "play":
	set(v):
		icon_kind = v
		queue_redraw()
var icon_color: Color = Color("#F4F6F9"):
	set(v):
		icon_color = v
		queue_redraw()
var accent_color: Color = Color("#FF6A00"):
	set(v):
		accent_color = v
		queue_redraw()
var tally_value: int = 4:
	set(v):
		tally_value = v
		queue_redraw()
var stroke_w: float = 1.8:
	set(v):
		stroke_w = v
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(18, 18)

func setup(p_kind: String, p_color: Color = Color("#F4F6F9"), p_accent: Color = Color("#FF6A00"), p_size: Vector2 = Vector2(18, 18), p_stroke: float = 1.8) -> void:
	icon_kind = p_kind
	icon_color = p_color
	accent_color = p_accent
	custom_minimum_size = p_size
	stroke_w = p_stroke
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	var cx := s.x * 0.5
	var cy := s.y * 0.5
	var r := minf(s.x, s.y) * 0.38
	var w := stroke_w
	var col := icon_color
	var acc := accent_color

	match icon_kind:
		"play":
			var pts := PackedVector2Array([
				Vector2(cx - r * 0.55, cy - r * 0.85),
				Vector2(cx + r * 0.95, cy),
				Vector2(cx - r * 0.55, cy + r * 0.85),
			])
			draw_colored_polygon(pts, col)
		"refresh":
			draw_arc(Vector2(cx, cy), r * 0.78, 0.35, TAU - 0.65, 18, col, w, true)
			var ax := cx + cos(0.35) * r * 0.78
			var ay := cy + sin(0.35) * r * 0.78
			draw_line(Vector2(ax, ay), Vector2(ax - r * 0.36, ay - r * 0.08), acc, w)
			draw_line(Vector2(ax, ay), Vector2(ax - r * 0.04, ay + r * 0.36), acc, w)
		"copy":
			draw_rect(Rect2(Vector2(cx - r * 0.68, cy - r * 0.78), Vector2(r * 0.95, r * 1.12)), col, false, w * 0.9)
			draw_rect(Rect2(Vector2(cx - r * 0.22, cy - r * 0.30), Vector2(r * 0.95, r * 1.12)), Color(0.05, 0.06, 0.08, 0.95), true)
			draw_rect(Rect2(Vector2(cx - r * 0.22, cy - r * 0.30), Vector2(r * 0.95, r * 1.12)), acc, false, w)
		"crown":
			var pts := PackedVector2Array([
				Vector2(cx - r * 0.82, cy + r * 0.52),
				Vector2(cx - r * 0.90, cy - r * 0.44),
				Vector2(cx - r * 0.34, cy + r * 0.05),
				Vector2(cx, cy - r * 0.68),
				Vector2(cx + r * 0.34, cy + r * 0.05),
				Vector2(cx + r * 0.90, cy - r * 0.44),
				Vector2(cx + r * 0.82, cy + r * 0.52),
			])
			draw_colored_polygon(pts, Color(acc.r, acc.g, acc.b, 0.28))
			pts.append(pts[0])
			draw_polyline(pts, acc, w, true)
		"check":
			draw_polyline(PackedVector2Array([
				Vector2(cx - r * 0.72, cy + r * 0.04),
				Vector2(cx - r * 0.16, cy + r * 0.56),
				Vector2(cx + r * 0.78, cy - r * 0.54),
			]), acc, w + 0.4, true)
		"search":
			draw_arc(Vector2(cx - r * 0.14, cy - r * 0.14), r * 0.56, 0.0, TAU, 16, col, w, true)
			draw_line(Vector2(cx + r * 0.26, cy + r * 0.26), Vector2(cx + r * 0.85, cy + r * 0.85), acc, w + 0.3)
		"chevron_r":
			var pts := PackedVector2Array([
				Vector2(cx - r * 0.35, cy - r * 0.65),
				Vector2(cx + r * 0.45, cy),
				Vector2(cx - r * 0.35, cy + r * 0.65),
			])
			draw_polyline(pts, acc, w + 0.3, true)
		"crate", "shop":
			var b := Rect2(Vector2(cx - r, cy - r * 0.72), Vector2(r * 2.0, r * 1.48))
			draw_rect(b, Color(col.r, col.g, col.b, 0.10), true)
			draw_rect(b, col, false, w)
			draw_line(Vector2(b.position.x, cy - r * 0.16), Vector2(b.end.x, cy - r * 0.16), acc, w)
			draw_line(Vector2(cx, cy - r * 0.16), Vector2(cx, b.end.y), col, w * 0.9)
		"market":
			draw_line(Vector2(cx - r, cy - r * 0.35), Vector2(cx + r, cy - r * 0.35), col, w)
			draw_line(Vector2(cx + r * 0.45, cy - r * 0.75), Vector2(cx + r, cy - r * 0.35), col, w)
			draw_line(Vector2(cx + r, cy + r * 0.35), Vector2(cx - r, cy + r * 0.35), acc, w)
			draw_line(Vector2(cx - r * 0.45, cy + r * 0.75), Vector2(cx - r, cy + r * 0.35), acc, w)
		"lock":
			var body := Rect2(Vector2(cx - r * 0.75, cy - r * 0.12), Vector2(r * 1.5, r * 1.05))
			draw_rect(body, col, false, w)
			draw_arc(Vector2(cx, cy - r * 0.15), r * 0.46, PI, TAU, 12, acc, w, true)
			draw_circle(Vector2(cx, cy + r * 0.40), r * 0.16, acc)
		"equip":
			draw_arc(Vector2(cx, cy), r * 0.78, 0.0, TAU, 20, col, w, true)
			draw_line(Vector2(cx - r * 1.08, cy), Vector2(cx - r * 0.36, cy), acc, w)
			draw_line(Vector2(cx + r * 0.36, cy), Vector2(cx + r * 1.08, cy), acc, w)
			draw_line(Vector2(cx, cy - r * 1.08), Vector2(cx, cy - r * 0.36), acc, w)
			draw_line(Vector2(cx, cy + r * 0.36), Vector2(cx, cy + r * 1.08), acc, w)
			draw_circle(Vector2(cx, cy), r * 0.16, acc)
		"inventory":
			var case_r := Rect2(Vector2(cx - r * 0.95, cy - r * 0.48), Vector2(r * 1.9, r * 1.25))
			draw_rect(case_r, col, false, w)
			draw_rect(Rect2(Vector2(cx - r * 0.42, cy - r * 0.84), Vector2(r * 0.84, r * 0.36)), acc, false, w)
			draw_line(Vector2(cx - r * 0.95, cy + r * 0.04), Vector2(cx + r * 0.95, cy + r * 0.04), col, w * 0.85)
		"progress":
			for k in 3:
				var yo := cy + r * 0.55 - float(k) * (r * 0.48)
				var c := acc if k == 2 else col
				draw_polyline(PackedVector2Array([
					Vector2(cx - r * 0.75, yo + r * 0.18),
					Vector2(cx, yo - r * 0.25),
					Vector2(cx + r * 0.75, yo + r * 0.18),
				]), c, w, true)
		"coop":
			draw_circle(Vector2(cx - r * 0.42, cy - r * 0.34), r * 0.32, col)
			draw_arc(Vector2(cx - r * 0.42, cy + r * 0.68), r * 0.52, PI + 0.25, TAU - 0.25, 10, col, w)
			draw_circle(Vector2(cx + r * 0.45, cy - r * 0.24), r * 0.26, acc)
			draw_arc(Vector2(cx + r * 0.45, cy + r * 0.68), r * 0.44, PI + 0.35, TAU - 0.35, 10, acc, w * 0.9)
		"sdk":
			var hex := PackedVector2Array()
			for i in 6:
				var a := deg_to_rad(float(i) * 60.0 - 30.0)
				hex.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
			hex.append(hex[0])
			draw_polyline(hex, col, w, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx - r * 0.28, cy - r * 0.32),
				Vector2(cx - r * 0.56, cy),
				Vector2(cx - r * 0.28, cy + r * 0.32),
			]), acc, w, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx + r * 0.28, cy - r * 0.32),
				Vector2(cx + r * 0.56, cy),
				Vector2(cx + r * 0.28, cy + r * 0.32),
			]), acc, w, true)
		"controls":
			var pad := Rect2(Vector2(cx - r * 0.95, cy - r * 0.55), Vector2(r * 1.9, r * 1.1))
			draw_rect(pad, col, false, w)
			draw_line(Vector2(cx - r * 0.45, cy - r * 0.28), Vector2(cx - r * 0.45, cy + r * 0.28), acc, w)
			draw_line(Vector2(cx - r * 0.72, cy), Vector2(cx - r * 0.18, cy), acc, w)
			draw_circle(Vector2(cx + r * 0.45, cy - r * 0.16), r * 0.14, col)
			draw_circle(Vector2(cx + r * 0.65, cy + r * 0.16), r * 0.14, acc)
		"settings":
			draw_arc(Vector2(cx, cy), r * 0.52, 0.0, TAU, 16, col, w, true)
			for i in 6:
				var a := float(i) * (TAU / 6.0)
				draw_line(Vector2(cx + cos(a) * r * 0.58, cy + sin(a) * r * 0.58), Vector2(cx + cos(a) * r * 0.98, cy + sin(a) * r * 0.98), acc, w + 0.3)
		"quit":
			draw_arc(Vector2(cx, cy + r * 0.05), r * 0.75, -0.85, PI + 0.85, 18, col, w, true)
			draw_line(Vector2(cx, cy - r * 0.95), Vector2(cx, cy + r * 0.05), acc, w + 0.2)
		"coin":
			var oct := PackedVector2Array()
			for i in 8:
				var a := deg_to_rad(float(i) * 45.0 + 22.5)
				oct.append(Vector2(cx + cos(a) * r * 0.95, cy + sin(a) * r * 0.95))
			draw_colored_polygon(oct, Color(acc.r, acc.g, acc.b, 0.22))
			oct.append(oct[0])
			draw_polyline(oct, acc, w, true)
			draw_line(Vector2(cx, cy - r * 0.45), Vector2(cx, cy + r * 0.45), col, w)
		"skull":
			draw_arc(Vector2(cx, cy - r * 0.15), r * 0.68, PI * 0.85, TAU + PI * 0.15, 16, col, w, true)
			draw_rect(Rect2(Vector2(cx - r * 0.38, cy + r * 0.25), Vector2(r * 0.76, r * 0.55)), col, false, w * 0.9)
			draw_circle(Vector2(cx - r * 0.24, cy - r * 0.08), r * 0.17, acc)
			draw_circle(Vector2(cx + r * 0.24, cy - r * 0.08), r * 0.17, acc)
		"operator":
			var pts := PackedVector2Array()
			for i in 6:
				var a := deg_to_rad(float(i) * 60.0 - 90.0)
				pts.append(Vector2(cx + cos(a) * r * 0.95, cy + sin(a) * r * 0.95))
			draw_colored_polygon(pts, Color(acc.r, acc.g, acc.b, 0.18))
			pts.append(pts[0])
			draw_polyline(pts, acc, w, true)
			draw_circle(Vector2(cx, cy - r * 0.14), r * 0.24, col)
			draw_arc(Vector2(cx, cy + r * 0.52), r * 0.36, PI + 0.3, TAU - 0.3, 10, col, w)
		"tally":
			_draw_tally_group(s, maxi(1, tally_value), col, acc, w)
		"tally_watermark":
			# Subtle chalk tally watermark I II III IIII across left hero block
			var col_w := Color(acc.r, acc.g, acc.b, 0.16)
			_draw_chalk_cluster(Vector2(8.0, s.y * 0.15), s.y * 0.70, 5, col_w, w + 0.8)
			_draw_chalk_cluster(Vector2(66.0, s.y * 0.22), s.y * 0.58, 3, Color(col_w.r, col_w.g, col_w.b, 0.11), w + 0.6)
		"bolt":
			var pts := PackedVector2Array([
				Vector2(cx + r * 0.18, cy - r * 0.92),
				Vector2(cx - r * 0.46, cy + r * 0.08),
				Vector2(cx + r * 0.06, cy + r * 0.08),
				Vector2(cx - r * 0.18, cy + r * 0.92),
				Vector2(cx + r * 0.48, cy - r * 0.08),
				Vector2(cx - r * 0.06, cy - r * 0.08),
			])
			draw_colored_polygon(pts, acc)
		"gun":
			draw_rect(Rect2(Vector2(cx - r * 0.88, cy - r * 0.28), Vector2(r * 1.46, r * 0.34)), col, false, w)
			draw_line(Vector2(cx + r * 0.58, cy - r * 0.14), Vector2(cx + r * 1.02, cy - r * 0.14), acc, w + 0.3)
			draw_line(Vector2(cx - r * 0.64, cy + r * 0.06), Vector2(cx - r * 0.82, cy + r * 0.62), col, w + 0.4)
			draw_line(Vector2(cx - r * 0.12, cy + r * 0.06), Vector2(cx + r * 0.06, cy + r * 0.52), acc, w)
		"eye":
			draw_arc(Vector2(cx, cy + r * 0.22), r * 0.92, PI + 0.45, TAU - 0.45, 16, col, w, true)
			draw_arc(Vector2(cx, cy - r * 0.22), r * 0.92, 0.45, PI - 0.45, 16, col, w, true)
			draw_circle(Vector2(cx, cy), r * 0.32, acc)
			draw_circle(Vector2(cx, cy), r * 0.12, Color("#0B0E14"))
		"orbit":
			draw_arc(Vector2(cx, cy), r * 0.84, 0.2, PI - 0.25, 14, col, w * 0.9, true)
			draw_arc(Vector2(cx, cy), r * 0.84, PI + 0.2, TAU - 0.25, 14, col, w * 0.9, true)
			draw_circle(Vector2(cx, cy), r * 0.20, acc)
			draw_line(Vector2(cx + r * 0.72, cy + r * 0.35), Vector2(cx + r * 0.94, cy + r * 0.12), acc, w * 0.9)
		"tag":
			var pts := PackedVector2Array([
				Vector2(cx - r * 0.82, cy - r * 0.12),
				Vector2(cx - r * 0.12, cy - r * 0.82),
				Vector2(cx + r * 0.82, cy - r * 0.82),
				Vector2(cx + r * 0.82, cy + r * 0.12),
				Vector2(cx + r * 0.12, cy + r * 0.82),
				Vector2(cx - r * 0.82, cy - r * 0.12),
			])
			draw_polyline(pts, col, w, true)
			draw_circle(Vector2(cx + r * 0.36, cy - r * 0.36), r * 0.16, acc)
		"close":
			draw_line(Vector2(cx - r * 0.72, cy - r * 0.72), Vector2(cx + r * 0.72, cy + r * 0.72), col, w + 0.2)
			draw_line(Vector2(cx + r * 0.72, cy - r * 0.72), Vector2(cx - r * 0.72, cy + r * 0.72), col, w + 0.2)
		"edit":
			draw_line(Vector2(cx - r * 0.72, cy + r * 0.72), Vector2(cx + r * 0.56, cy - r * 0.56), col, w + 0.5)
			draw_line(Vector2(cx + r * 0.36, cy - r * 0.76), Vector2(cx + r * 0.76, cy - r * 0.36), acc, w)
			draw_line(Vector2(cx - r * 0.76, cy + r * 0.76), Vector2(cx - r * 0.40, cy + r * 0.72), acc, w)
		"trash":
			draw_line(Vector2(cx - r * 0.76, cy - r * 0.45), Vector2(cx + r * 0.76, cy - r * 0.45), acc, w)
			draw_line(Vector2(cx - r * 0.30, cy - r * 0.75), Vector2(cx + r * 0.30, cy - r * 0.75), col, w)
			draw_rect(Rect2(Vector2(cx - r * 0.56, cy - r * 0.45), Vector2(r * 1.12, r * 1.25)), col, false, w)
			draw_line(Vector2(cx - r * 0.18, cy - r * 0.16), Vector2(cx - r * 0.18, cy + r * 0.52), col, w * 0.85)
			draw_line(Vector2(cx + r * 0.18, cy - r * 0.16), Vector2(cx + r * 0.18, cy + r * 0.52), col, w * 0.85)
		"filter":
			var fpts := PackedVector2Array([
				Vector2(cx - r * 0.85, cy - r * 0.65),
				Vector2(cx + r * 0.85, cy - r * 0.65),
				Vector2(cx + r * 0.20, cy + r * 0.05),
				Vector2(cx + r * 0.20, cy + r * 0.78),
				Vector2(cx - r * 0.20, cy + r * 0.56),
				Vector2(cx - r * 0.20, cy + r * 0.05),
				Vector2(cx - r * 0.85, cy - r * 0.65),
			])
			draw_polyline(fpts, col, w, true)
		"light":
			draw_circle(Vector2(cx, cy), r * 0.42, acc)
			for i in 8:
				var a := float(i) * (TAU / 8.0)
				draw_line(Vector2(cx + cos(a) * r * 0.62, cy + sin(a) * r * 0.62), Vector2(cx + cos(a) * r * 0.94, cy + sin(a) * r * 0.94), col, w * 0.85)
		"crate":
			draw_rect(Rect2(Vector2(cx - r * 0.78, cy - r * 0.46), Vector2(r * 1.56, r * 1.18)), col, false, w)
			draw_line(Vector2(cx - r * 0.88, cy - r * 0.46), Vector2(cx + r * 0.88, cy - r * 0.46), acc, w + 0.3)
			draw_line(Vector2(cx - r * 0.62, cy - r * 0.78), Vector2(cx + r * 0.62, cy - r * 0.78), col, w)
			draw_line(Vector2(cx - r * 0.84, cy - r * 0.46), Vector2(cx - r * 0.62, cy - r * 0.78), col, w)
			draw_line(Vector2(cx + r * 0.84, cy - r * 0.46), Vector2(cx + r * 0.62, cy - r * 0.78), col, w)
			draw_rect(Rect2(Vector2(cx - r * 0.16, cy - r * 0.22), Vector2(r * 0.32, r * 0.44)), acc, true)
		"forward":
			var t1 := PackedVector2Array([
				Vector2(cx - r * 0.82, cy - r * 0.56),
				Vector2(cx - r * 0.82, cy + r * 0.56),
				Vector2(cx - r * 0.04, cy),
			])
			var t2 := PackedVector2Array([
				Vector2(cx + r * 0.02, cy - r * 0.56),
				Vector2(cx + r * 0.02, cy + r * 0.56),
				Vector2(cx + r * 0.82, cy),
			])
			draw_colored_polygon(t1, col)
			draw_colored_polygon(t2, acc)
		"medkit":
			var box_r := Rect2(Vector2(cx - r * 0.84, cy - r * 0.64), Vector2(r * 1.68, r * 1.28))
			draw_rect(box_r, Color(col.r, col.g, col.b, 0.14), true)
			draw_rect(box_r, col, false, w)
			draw_line(Vector2(cx - r * 0.36, cy - r * 0.64), Vector2(cx - r * 0.36, cy - r * 0.88), col, w * 0.9)
			draw_line(Vector2(cx + r * 0.36, cy - r * 0.64), Vector2(cx + r * 0.36, cy - r * 0.88), col, w * 0.9)
			draw_line(Vector2(cx - r * 0.36, cy - r * 0.88), Vector2(cx + r * 0.36, cy - r * 0.88), col, w * 0.9)
			draw_line(Vector2(cx - r * 0.38, cy), Vector2(cx + r * 0.38, cy), acc, w + 0.6)
			draw_line(Vector2(cx, cy - r * 0.38), Vector2(cx, cy + r * 0.38), acc, w + 0.6)
		"grenade":
			draw_rect(Rect2(Vector2(cx - r * 0.48, cy - r * 0.30), Vector2(r * 0.96, r * 1.06)), Color(col.r, col.g, col.b, 0.18), true)
			draw_rect(Rect2(Vector2(cx - r * 0.48, cy - r * 0.30), Vector2(r * 0.96, r * 1.06)), col, false, w)
			draw_line(Vector2(cx - r * 0.48, cy + r * 0.22), Vector2(cx + r * 0.48, cy + r * 0.22), acc, w * 0.85)
			draw_line(Vector2(cx, cy - r * 0.30), Vector2(cx, cy + r * 0.76), col, w * 0.75)
			draw_rect(Rect2(Vector2(cx - r * 0.24, cy - r * 0.64), Vector2(r * 0.48, r * 0.34)), acc, false, w * 0.9)
			draw_arc(Vector2(cx - r * 0.56, cy - r * 0.56), r * 0.26, 0.0, TAU, 10, acc, w * 0.85, true)
		"headshot":
			draw_arc(Vector2(cx, cy), r * 0.72, 0.0, TAU, 18, col, w, true)
			draw_line(Vector2(cx - r * 1.02, cy), Vector2(cx - r * 0.42, cy), acc, w)
			draw_line(Vector2(cx + r * 0.42, cy), Vector2(cx + r * 1.02, cy), acc, w)
			draw_line(Vector2(cx, cy - r * 1.02), Vector2(cx, cy - r * 0.42), acc, w)
			draw_line(Vector2(cx, cy + r * 0.42), Vector2(cx, cy + r * 1.02), acc, w)
			var hd := PackedVector2Array([Vector2(cx, cy - r * 0.26), Vector2(cx + r * 0.26, cy), Vector2(cx, cy + r * 0.26), Vector2(cx - r * 0.26, cy)])
			draw_colored_polygon(hd, acc)
		"diamond":
			var dm := PackedVector2Array([Vector2(cx, cy - r * 0.88), Vector2(cx + r * 0.88, cy), Vector2(cx, cy + r * 0.88), Vector2(cx - r * 0.88, cy)])
			draw_colored_polygon(dm, Color(acc.r, acc.g, acc.b, 0.28))
			dm.append(dm[0])
			draw_polyline(dm, acc, w, true)
		"nuke":
			draw_arc(Vector2(cx, cy), r * 0.84, 0.0, TAU, 20, col, w, true)
			for i in 3:
				var a0 := float(i) * (TAU / 3.0) - PI * 0.5 - 0.34
				draw_arc(Vector2(cx, cy), r * 0.52, a0, a0 + 0.68, 6, acc, w + 1.2, true)
			draw_circle(Vector2(cx, cy), r * 0.20, acc)
		"perk_jug":
			var sh := PackedVector2Array([
				Vector2(cx, cy - r * 0.92),
				Vector2(cx + r * 0.78, cy - r * 0.56),
				Vector2(cx + r * 0.62, cy + r * 0.34),
				Vector2(cx, cy + r * 0.92),
				Vector2(cx - r * 0.62, cy + r * 0.34),
				Vector2(cx - r * 0.78, cy - r * 0.56),
			])
			draw_colored_polygon(sh, Color(acc.r, acc.g, acc.b, 0.22))
			sh.append(sh[0])
			draw_polyline(sh, acc, w, true)
			draw_line(Vector2(cx - r * 0.34, cy - r * 0.04), Vector2(cx + r * 0.34, cy - r * 0.04), col, w + 0.7)
			draw_line(Vector2(cx, cy - r * 0.38), Vector2(cx, cy + r * 0.30), col, w + 0.7)
		"perk_speed":
			for i in 2:
				var xo := (float(i) - 0.5) * r * 0.58
				draw_polyline(PackedVector2Array([
					Vector2(cx + xo - r * 0.22, cy - r * 0.58),
					Vector2(cx + xo + r * 0.30, cy),
					Vector2(cx + xo - r * 0.22, cy + r * 0.58),
				]), acc if i == 1 else col, w + 0.5, true)
		"perk_double":
			for i in 2:
				var xo := (float(i) - 0.5) * r * 0.68
				draw_rect(Rect2(Vector2(cx + xo - r * 0.16, cy - r * 0.32), Vector2(r * 0.32, r * 0.96)), col, false, w * 0.95)
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx + xo - r * 0.16, cy - r * 0.32),
					Vector2(cx + xo, cy - r * 0.78),
					Vector2(cx + xo + r * 0.16, cy - r * 0.32),
				]), acc)
		"perk_stamin":
			draw_polyline(PackedVector2Array([
				Vector2(cx - r * 0.68, cy - r * 0.45),
				Vector2(cx - r * 0.08, cy),
				Vector2(cx - r * 0.68, cy + r * 0.45),
			]), col, w + 0.4, true)
			draw_polyline(PackedVector2Array([
				Vector2(cx - r * 0.02, cy - r * 0.62),
				Vector2(cx + r * 0.68, cy),
				Vector2(cx - r * 0.02, cy + r * 0.62),
			]), acc, w + 0.8, true)
		"star", "star_empty":
			var pts := PackedVector2Array()
			for i in 10:
				var a := deg_to_rad(float(i) * 36.0 - 90.0)
				var rad := r * (0.96 if i % 2 == 0 else 0.42)
				pts.append(Vector2(cx + cos(a) * rad, cy + sin(a) * rad))
			if icon_kind == "star":
				draw_colored_polygon(pts, Color(acc.r, acc.g, acc.b, 0.85))
			pts.append(pts[0])
			draw_polyline(pts, acc if icon_kind == "star" else col, w, true)
		"flame":
			var fpts := PackedVector2Array([
				Vector2(cx, cy - r * 0.96),
				Vector2(cx + r * 0.54, cy - r * 0.16),
				Vector2(cx + r * 0.64, cy + r * 0.42),
				Vector2(cx + r * 0.22, cy + r * 0.88),
				Vector2(cx - r * 0.22, cy + r * 0.88),
				Vector2(cx - r * 0.64, cy + r * 0.42),
				Vector2(cx - r * 0.48, cy - r * 0.22),
			])
			draw_colored_polygon(fpts, Color(acc.r, acc.g, acc.b, 0.30))
			fpts.append(fpts[0])
			draw_polyline(fpts, acc, w, true)
			var inner := PackedVector2Array([
				Vector2(cx, cy - r * 0.18),
				Vector2(cx + r * 0.24, cy + r * 0.36),
				Vector2(cx, cy + r * 0.68),
				Vector2(cx - r * 0.24, cy + r * 0.36),
			])
			draw_colored_polygon(inner, col)
		"clock":
			draw_arc(Vector2(cx, cy), r * 0.86, 0.0, TAU, 20, col, w, true)
			draw_line(Vector2(cx, cy), Vector2(cx, cy - r * 0.52), acc, w)
			draw_line(Vector2(cx, cy), Vector2(cx + r * 0.42, cy + r * 0.18), col, w)
			draw_circle(Vector2(cx, cy), r * 0.12, acc)
		"trophy":
			var cup := PackedVector2Array([
				Vector2(cx - r * 0.68, cy - r * 0.72),
				Vector2(cx + r * 0.68, cy - r * 0.72),
				Vector2(cx + r * 0.48, cy + r * 0.10),
				Vector2(cx, cy + r * 0.34),
				Vector2(cx - r * 0.48, cy + r * 0.10),
			])
			draw_colored_polygon(cup, Color(acc.r, acc.g, acc.b, 0.22))
			cup.append(cup[0])
			draw_polyline(cup, col, w, true)
			draw_line(Vector2(cx, cy + r * 0.34), Vector2(cx, cy + r * 0.74), acc, w)
			draw_line(Vector2(cx - r * 0.46, cy + r * 0.76), Vector2(cx + r * 0.46, cy + r * 0.76), acc, w + 0.3)
		"damage":
			for i in 8:
				var a := float(i) * (TAU / 8.0) + 0.2
				var r0 := r * (0.28 if i % 2 == 0 else 0.42)
				var r1 := r * (0.95 if i % 2 == 0 else 0.72)
				draw_line(Vector2(cx + cos(a) * r0, cy + sin(a) * r0), Vector2(cx + cos(a) * r1, cy + sin(a) * r1), acc if i % 2 == 0 else col, w)
			draw_circle(Vector2(cx, cy), r * 0.22, acc)
		"calendar":
			var cal := Rect2(Vector2(cx - r * 0.84, cy - r * 0.66), Vector2(r * 1.68, r * 1.48))
			draw_rect(cal, Color(col.r, col.g, col.b, 0.10), true)
			draw_rect(cal, col, false, w)
			draw_line(Vector2(cal.position.x, cy - r * 0.22), Vector2(cal.end.x, cy - r * 0.22), acc, w)
			draw_line(Vector2(cx - r * 0.42, cy - r * 0.88), Vector2(cx - r * 0.42, cy - r * 0.50), acc, w)
			draw_line(Vector2(cx + r * 0.42, cy - r * 0.88), Vector2(cx + r * 0.42, cy - r * 0.50), acc, w)
			draw_rect(Rect2(Vector2(cx - r * 0.22, cy + r * 0.06), Vector2(r * 0.44, r * 0.40)), acc, true)

func _draw_tally_group(s: Vector2, count: int, col: Color, slash_col: Color, lw: float) -> void:
	var h := s.y * 0.76
	var y0 := s.y * 0.12
	var clamped := mini(count, 5)
	var step := minf(12.0, s.x * 0.19)
	_draw_chalk_cluster(Vector2(6.0, y0), h, clamped, col, lw, slash_col, step)

func _draw_chalk_cluster(origin: Vector2, h: float, strokes: int, col: Color, lw: float, slash_col: Color = Color.TRANSPARENT, step: float = 11.0) -> void:
	var sc := col if slash_col == Color.TRANSPARENT else slash_col
	var glow := Color(0.45, 0.03, 0.03, col.a * 0.42)
	var edge := Color(col.r, col.g, col.b, col.a * 0.55)
	var vert := mini(strokes, 4)
	for i in vert:
		var tilt := ((float((i * 7 + 3) % 5) - 2.0) * 0.9)
		var x := origin.x + float(i) * step
		var p0 := Vector2(x + tilt + float(i % 2) * 0.7, origin.y + float((i * 3) % 5) - 1.0)
		var p1 := Vector2(x - tilt - float((i + 1) % 2) * 0.8, origin.y + h - float((i * 2 + 1) % 5))
		draw_line(p0, p1, glow, lw + 3.0, true)
		draw_line(p0, p1, col, lw, true)
		draw_line(p0 + Vector2(1.1, 1.5), p1 + Vector2(-0.8, -1.2), edge, maxf(1.0, lw * 0.36), true)
	if strokes >= 5:
		var x0 := origin.x - 5.5
		var x1 := origin.x + float(vert - 1) * step + 6.5
		var s0 := Vector2(x0, origin.y + h * 0.84)
		var s1 := Vector2(x1, origin.y + h * 0.14)
		draw_line(s0, s1, glow, lw + 3.4, true)
		draw_line(s0, s1, sc, lw * 1.15, true)
