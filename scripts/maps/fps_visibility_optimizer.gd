class_name FPSVisibilityOptimizer
extends RefCounted

## Off-Screen Throttling & Visibility Optimizer for WebGL2 FPS.
## Runs at low frequency (~15 Hz / every 4 frames) to disable lights behind the player,
## throttle off-screen zombie skinning/animation + emissive eyes, and pause behind-camera FX,
## with a ~15 deg angular margin before screen edges to prevent pop-in.

static var current_stats: Dictionary = {
	"lights_active": 0,
	"lights_total": 0,
	"zombies_visible": 0,
	"zombies_offscreen": 0,
	"chunks_total": 0,
}

var _timer: float = 0.0
var _lights: Array[Light3D] = []
var _particles: Array[Node3D] = []
var _lights_scanned: bool = false

func reset(chunks_total: int = 0) -> void:
	_timer = 0.0
	_lights.clear()
	_particles.clear()
	_lights_scanned = false
	current_stats["chunks_total"] = chunks_total

func scan_scene(map_geometry: Node3D) -> void:
	_lights.clear()
	_particles.clear()
	if is_instance_valid(map_geometry):
		for ch in map_geometry.find_children("*", "Light3D", true, false):
			if ch is OmniLight3D or ch is SpotLight3D:
				_lights.append(ch as Light3D)
		for pt in map_geometry.find_children("*", "CPUParticles3D", true, false):
			_particles.append(pt as Node3D)
		for gpt in map_geometry.find_children("*", "GPUParticles3D", true, false):
			_particles.append(gpt as Node3D)
	_lights_scanned = true

func tick(dt: float, cam: Camera3D, map_geometry: Node3D, zombies_root: Node3D, extra_fx: Array[Node3D] = []) -> void:
	if not is_instance_valid(cam):
		return
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 0.065

	if not _lights_scanned:
		scan_scene(map_geometry)

	var cam_pos := cam.global_position
	var cam_fwd := -cam.global_transform.basis.z
	# ~15 deg angular safety margin beyond horizontal/diagonal half-FOV
	var half_fov := deg_to_rad(cam.fov * 0.65) + deg_to_rad(15.0)
	var min_dot := clampf(cos(half_fov), -0.35, 0.15)

	var l_active := 0
	var l_total := 0
	for l in _lights:
		if not is_instance_valid(l):
			continue
		l_total += 1
		var to_l := l.global_position - cam_pos
		var dist := to_l.length()
		var dot := cam_fwd.dot(to_l / maxf(0.001, dist))
		var r := (l as OmniLight3D).omni_range if l is OmniLight3D else ((l as SpotLight3D).spot_range if l is SpotLight3D else 10.0)
		# Keep ON if inside light's local radius + 4m, or within 42m in front/side cone
		var vis := (dist <= r + 4.0) or (dist <= 42.0 and dot >= -0.25)
		if l.visible != vis:
			l.visible = vis
		if vis:
			l_active += 1

	var z_vis := 0
	var z_off := 0
	if is_instance_valid(zombies_root):
		for ch in zombies_root.get_children():
			if not is_instance_valid(ch) or not ch.has_method("set_offscreen_throttled"):
				continue
			if ch.has_method("is_dead") and ch.is_dead():
				continue
			if ch.has_method("is_pooled") and ch.is_pooled():
				continue
			var to_z: Vector3 = (ch as Node3D).global_position - cam_pos
			var dist := to_z.length()
			var dot := cam_fwd.dot(to_z / maxf(0.001, dist))
			var in_view := (dist <= 4.5) or (dist <= 64.0 and dot >= min_dot)
			ch.set_offscreen_throttled(not in_view)
			if in_view:
				z_vis += 1
			else:
				z_off += 1

	for p in _particles:
		if not is_instance_valid(p):
			continue
		var to_p := p.global_position - cam_pos
		var dist := to_p.length()
		var dot := cam_fwd.dot(to_p / maxf(0.001, dist))
		var p_vis := (dist <= 8.0) or (dist <= 38.0 and dot >= -0.25)
		if p.visible != p_vis:
			p.visible = p_vis
		if p is CPUParticles3D:
			(p as CPUParticles3D).emitting = p_vis
		elif p is GPUParticles3D:
			(p as GPUParticles3D).emitting = p_vis

	for fx in extra_fx:
		if not is_instance_valid(fx):
			continue
		var to_fx := fx.global_position - cam_pos
		var dist := to_fx.length()
		var dot := cam_fwd.dot(to_fx / maxf(0.001, dist))
		var fx_vis := (dist <= 7.0) or (dist <= 48.0 and dot >= -0.25)
		if fx.visible != fx_vis:
			fx.visible = fx_vis

	current_stats["lights_active"] = l_active
	current_stats["lights_total"] = l_total
	current_stats["zombies_visible"] = z_vis
	current_stats["zombies_offscreen"] = z_off
