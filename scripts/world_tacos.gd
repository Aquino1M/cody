extends "res://scripts/maps/zombie_map_base.gd"

## SETOR 03 // DUSKLINE — DEPOT 9 (Industrial Dusk Rail Yard, 58m x 79m).
## Full Godot 4 port of Duskline Depot 9:
## - 141-mesh optimized Depot 9 GLB architecture + 132 PBR materials (albedo/ARM/normal/emissive/alpha)
## - 297 surface-tagged oriented BoxShape3D colliders (concrete, brick, metal, wood, sand, dirt, plastic)
## - 4 walkable steel/concrete ramps (Warehouse Mezzanine, West Watchtower, North Loading Dock)
## - 12 reflective dusk rain puddles with water-splash footsteps & bullet impacts
## - 8 shootable explosive red barrels (depot9_barrel.glb) with chain detonations
## - AAA Duskline Gunsmith Workbench (depot9_station.glb) + Deployable Tactical Sentry Turret
## - Real golden-hour HDR panorama sky + flickering industrial sodium/fluorescent lights (<=7 OmniLights)

const DEPOT9_GLB := "res://assets/models/maps/depot9/depot9_level.glb"
const DEPOT9_JSON := "res://assets/models/maps/depot9/level.json"
const DEPOT9_STATION_GLB := "res://assets/models/maps/depot9/depot9_station.glb"
const DEPOT9_TEX_ROOT := "res://assets/maps/depot9/tex/"

var _depot_mats: Dictionary = {}
var _depot_tex_cache: Dictionary = {}

func _get_map_id() -> String:
	return "tacos"

func _load_depot_tex(rel_path: String) -> Texture2D:
	if rel_path == "":
		return null
	var clean := rel_path.replace("tex/", "").replace(".jpg", ".webp").replace(".jpeg", ".webp").replace(".png", ".webp")
	var full := DEPOT9_TEX_ROOT + clean
	if _depot_tex_cache.has(full):
		return _depot_tex_cache[full]
	if ResourceLoader.exists(full):
		var t := ResourceLoader.load(full)
		if t is Texture2D:
			_depot_tex_cache[full] = t
			return t
	_depot_tex_cache[full] = null
	return null

func _build_depot_material(mname: String, mdef: Dictionary) -> StandardMaterial3D:
	if _depot_mats.has(mname):
		return _depot_mats[mname]
	var is_web := OS.has_feature("web")
	var mat := StandardMaterial3D.new()
	var col_arr: Array = mdef.get("color", [1.0, 1.0, 1.0])
	var col := Color(
		clampf(float(col_arr[0]), 0.0, 1.0),
		clampf(float(col_arr[1]), 0.0, 1.0),
		clampf(float(col_arr[2]), 0.0, 1.0),
		1.0
	)
	var flags: Array = mdef.get("flags", [])
	mat.albedo_color = col
	mat.metallic = clampf(float(mdef.get("metal", 0.0)), 0.0, 1.0)
	mat.roughness = clampf(float(mdef.get("rough", 0.85)), 0.08, 1.0)

	var alb := _load_depot_tex(str(mdef.get("map", "")))
	if alb != null:
		mat.albedo_texture = alb
	if not is_web:
		var nrm := _load_depot_tex(str(mdef.get("normal", "")))
		if nrm != null:
			mat.normal_enabled = true
			mat.normal_texture = nrm
			mat.normal_scale = 0.85
		var arm := _load_depot_tex(str(mdef.get("arm", "")))
		if arm != null:
			mat.roughness_texture = arm
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			mat.metallic_texture = arm
			mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			if not flags.has("noao"):
				mat.ao_enabled = true
				mat.ao_texture = arm
				mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				mat.ao_light_affect = 0.55
	else:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.roughness = maxf(mat.roughness, 0.72)

	if flags.has("twosided"):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if flags.has("keyed") or float(mdef.get("alphaTest", 0.0)) > 0.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = clampf(float(mdef.get("alphaTest", 0.45)), 0.2, 0.8)
	elif flags.has("glass"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.34
		mat.roughness = 0.10
		mat.metallic = 0.12

	if flags.has("emit") or mdef.has("emissive"):
		var em_arr: Array = mdef.get("emissive", [1.0, 0.8, 0.5])
		var peak := maxf(float(em_arr[0]), maxf(float(em_arr[1]), float(em_arr[2])))
		var norm := maxf(1.0, peak)
		mat.emission_enabled = true
		mat.emission = Color(float(em_arr[0]) / norm, float(em_arr[1]) / norm, float(em_arr[2]) / norm)
		mat.emission_energy_multiplier = clampf(peak * 0.32, 1.2, 4.2)

	_depot_mats[mname] = mat
	return mat

func _apply_depot_materials_recursive(n: Node, mat_defs: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			var raw_name := mi.name
			var stripped := raw_name.trim_prefix("VL__").trim_prefix("LM__")
			for s in mi.mesh.get_surface_count():
				var cur := mi.mesh.surface_get_material(s)
				var mkey := ""
				if cur != null and cur.resource_name != "" and mat_defs.has(cur.resource_name):
					mkey = cur.resource_name
				elif mat_defs.has(stripped):
					mkey = stripped
				elif mat_defs.has(raw_name):
					mkey = raw_name
				if mkey != "":
					mi.set_surface_override_material(s, _build_depot_material(mkey, mat_defs[mkey]))
	for ch in n.get_children():
		_apply_depot_materials_recursive(ch, mat_defs)

func _add_depot_collider(center: Vector3, half_ext: Vector3, yaw: float, surf: String, block_bullets: bool, block_move: bool) -> void:
	if not block_bullets and not block_move:
		return
	var sb := StaticBody3D.new()
	sb.name = "DepotCol_" + surf
	sb.position = center
	sb.rotation.y = yaw
	sb.collision_layer = (1 if block_move else 0) | (1 if block_bullets else 0)
	sb.set_meta("surface", surf)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(0.08, half_ext.x * 2.0), maxf(0.08, half_ext.y * 2.0), maxf(0.08, half_ext.z * 2.0))
	cs.shape = sh
	sb.add_child(cs)
	map_geometry.add_child(sb)

func _add_depot_ramp(r: Dictionary) -> void:
	var x0 := float(r["x0"])
	var x1 := float(r["x1"])
	var z_top := float(r["zTop"])
	var z_bot := float(r["zBot"])
	var y_top := float(r["yTop"])
	var y_bot := float(r["yBot"])
	var surf := str(r.get("s", "metal"))
	var w := absf(x1 - x0)
	var dz := z_bot - z_top
	var dy := y_top - y_bot
	var slope_len := sqrt(dz * dz + dy * dy)
	var pitch := atan2(dy, dz)
	var sb := StaticBody3D.new()
	sb.name = "DepotRamp_" + surf
	sb.position = Vector3((x0 + x1) * 0.5, (y_top + y_bot) * 0.5 - 0.14, (z_top + z_bot) * 0.5)
	sb.rotation.x = pitch
	sb.collision_layer = 1
	sb.set_meta("surface", surf)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(0.6, w), 0.28, maxf(0.6, slope_len + 0.35))
	cs.shape = sh
	sb.add_child(cs)
	map_geometry.add_child(sb)

func _add_depot_light(pos: Vector3, col: Color, energy: float, rng: float, do_flicker: bool = false) -> void:
	var ol := OmniLight3D.new()
	ol.position = pos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = rng
	ol.shadow_enabled = false
	if OS.has_feature("web"):
		ol.light_specular = 0.0
	map_geometry.add_child(ol)
	if do_flicker and not OS.has_feature("web"):
		_flicker_lights.append({
			"node": ol,
			"base_energy": energy,
			"phase": pos.x * 0.37 + pos.z * 0.19,
		})

func _build_map_environment() -> void:
	_floor_aabb = AABB(Vector3(-30.0, -1.0, -66.0), Vector3(64.0, 14.0, 84.0))
	_registered_walls.clear()
	_depot_mats.clear()

	# 1. Load Duskline Depot 9 JSON metadata
	var lj: Dictionary = {}
	if FileAccess.file_exists(DEPOT9_JSON):
		var fa := FileAccess.open(DEPOT9_JSON, FileAccess.READ)
		if fa != null:
			var parsed = JSON.parse_string(fa.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				lj = parsed

	var mat_defs: Dictionary = lj.get("materials", {})

	# 2. Instantiate real 141-mesh Duskline Depot 9 3D GLB & bind all 132 PBR materials
	if ResourceLoader.exists(DEPOT9_GLB):
		var scene := ResourceLoader.load(DEPOT9_GLB)
		if scene is PackedScene:
			var inst := (scene as PackedScene).instantiate()
			inst.name = "Depot9Architecture"
			_apply_depot_materials_recursive(inst, mat_defs)
			map_geometry.add_child(inst)

	# 3. Build watertight safety subfloor + all 297 surface-tagged colliders from level.json
	var safety_floor := _add_collider_box("DepotSafetyFloor", Vector3(2.0, -0.55, -24.5), Vector3(72.0, 1.0, 92.0), map_geometry)
	safety_floor.set_meta("surface", "concrete")
	for c_raw in lj.get("colliders", []):
		var c: Dictionary = c_raw
		var cp: Array = c["c"]
		var ch: Array = c["h"]
		_add_depot_collider(
			Vector3(float(cp[0]), float(cp[1]), float(cp[2])),
			Vector3(float(ch[0]), float(ch[1]), float(ch[2])),
			float(c.get("yaw", 0.0)),
			str(c.get("s", "concrete")),
			bool(c.get("b", true)),
			bool(c.get("m", true))
		)

	# 4. Build all 4 walkable stair/dock ramps (Mezzanine, Guard Tower, Loading Dock)
	for r_raw in lj.get("ramps", []):
		_add_depot_ramp(r_raw as Dictionary)

	# 5. Build all 12 reflective dusk rain puddles + register water puddle zones for footsteps/impacts
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.10, 0.13, 0.17, 0.56)
	puddle_mat.metallic = 0.65
	puddle_mat.roughness = 0.06
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pud_cyl := CylinderMesh.new()
	pud_cyl.top_radius = 1.0
	pud_cyl.bottom_radius = 1.0
	pud_cyl.height = 0.012
	pud_cyl.radial_segments = 18
	_water_puddles.clear()
	for p_raw in lj.get("puddles", []):
		var pa: Array = p_raw
		if pa.size() >= 5:
			var px := float(pa[0])
			var pz := float(pa[1])
			var rx := float(pa[2])
			var rz := float(pa[3])
			var ry := float(pa[4])
			_water_puddles.append({"x": px, "z": pz, "rx": rx, "rz": rz})
			var pmi := MeshInstance3D.new()
			pmi.mesh = pud_cyl
			pmi.material_override = puddle_mat
			pmi.position = Vector3(px, 0.012, pz)
			pmi.rotation.y = ry
			pmi.scale = Vector3(rx, 1.0, rz)
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			map_geometry.add_child(pmi)

	# 6. Place AAA Duskline Tactical Gunsmith Workbench (depot9_station.glb) inside Warehouse
	if ResourceLoader.exists(DEPOT9_STATION_GLB):
		var st_sc := ResourceLoader.load(DEPOT9_STATION_GLB)
		if st_sc is PackedScene:
			var st_inst := (st_sc as PackedScene).instantiate() as Node3D
			st_inst.name = "DusklineWorkbench"
			st_inst.position = Vector3(-7.6, 0.396, 12.6)
			st_inst.rotation.y = PI
			var s_mat := StandardMaterial3D.new()
			var sa := ResourceLoader.load("res://assets/models/maps/depot9/shop_albedo.webp")
			if sa is Texture2D:
				s_mat.albedo_texture = sa
			if not OS.has_feature("web"):
				var sn := ResourceLoader.load("res://assets/models/maps/depot9/shop_normal.webp")
				if sn is Texture2D:
					s_mat.normal_enabled = true
					s_mat.normal_texture = sn
				var sarm := ResourceLoader.load("res://assets/models/maps/depot9/shop_arm.webp")
				if sarm is Texture2D:
					s_mat.roughness_texture = sarm
					s_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
					s_mat.metallic_texture = sarm
					s_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			s_mat.roughness = 0.72
			s_mat.metallic = 0.35
			_apply_single_mat_recursive(st_inst, s_mat)
			map_geometry.add_child(st_inst)

	# 7. Place 6 strategic industrial dusk OmniLights (strictly <= 7 WebGL2 budget!)
	var is_web := OS.has_feature("web")
	var lscale := 1.15 if is_web else 1.0
	_add_depot_light(Vector3(0.0, 6.2, 3.0), Color(1.0, 0.68, 0.36), 3.4 * lscale, 34.0, false)
	_add_depot_light(Vector3(-2.5, 6.2, -10.0), Color(1.0, 0.66, 0.34), 3.2 * lscale, 34.0, false)
	_add_depot_light(Vector3(14.6, 3.0, -6.5), Color(0.65, 0.86, 1.0), 2.5 * lscale, 22.0, true)
	_add_depot_light(Vector3(23.2, 5.2, -8.5), Color(1.0, 0.70, 0.38), 2.8 * lscale, 28.0, true)
	_add_depot_light(Vector3(0.0, 6.0, -34.0), Color(1.0, 0.72, 0.44), 2.6 * lscale, 42.0, false)
	_add_depot_light(Vector3(-2.0, 5.0, -54.0), Color(1.0, 0.66, 0.34), 3.0 * lscale, 34.0, false)

	# 8. Spawn all 8 shootable Explosive Red Barrels from Duskline level.json
	var barrel_pts: Array[Vector3] = []
	for e_raw in lj.get("explosives", []):
		var ea: Array = e_raw
		if ea.size() >= 3:
			barrel_pts.append(Vector3(float(ea[0]), float(ea[1]), float(ea[2])))
	_spawn_explosive_barrels(barrel_pts)

	# 9. Place Deployable Tactical Sentry Turret Pad overlooking the Warehouse Bay & Yard
	_setup_sentry_turret_pad(Vector3(3.4, 0.0, -14.8), 0.0)

	# 10. Register real Depot 9 architectural wall faces for Wall-Buy & Window QA validator
	_registered_walls = [
		{"name": "DepotWestWall", "along_x": false, "fixed": -12.2, "thickness": 0.40, "span_start": -18.0, "span_end": 14.0, "openings": [
			{"kind": "window", "center": -8.6, "width": 2.2},
			{"kind": "window", "center": -2.6, "width": 2.2},
		]},
		{"name": "DepotEastWall", "along_x": false, "fixed": 12.2, "thickness": 0.40, "span_start": -18.0, "span_end": 14.0, "openings": [
			{"kind": "window", "center": 10.6, "width": 2.2},
		]},
		{"name": "DepotSouthWall", "along_x": true, "fixed": 14.2, "thickness": 0.40, "span_start": -12.0, "span_end": 12.0, "openings": []},
		{"name": "DepotAnnexWall", "along_x": false, "fixed": 17.35, "thickness": 0.30, "span_start": -15.0, "span_end": -1.8, "openings": []},
		{"name": "DepotWestYardWall", "along_x": false, "fixed": -13.65, "thickness": 0.40, "span_start": -31.6, "span_end": -18.3, "openings": []},
		{"name": "DepotNorthDockWall", "along_x": true, "fixed": -57.675, "thickness": 0.35, "span_start": -20.0, "span_end": 14.0, "openings": [
			{"kind": "window", "center": -14.2, "width": 2.2},
			{"kind": "window", "center": 5.6, "width": 2.2},
		]},
		{"name": "DepotWestFence", "along_x": false, "fixed": -25.5, "thickness": 0.24, "span_start": -57.6, "span_end": -31.6, "openings": [
			{"kind": "window", "center": -44.6, "width": 2.2},
		]},
		{"name": "DepotEastFence", "along_x": false, "fixed": 26.0, "thickness": 0.24, "span_start": -57.6, "span_end": -31.6, "openings": [
			{"kind": "window", "center": -44.6, "width": 2.2},
		]},
		{"name": "DepotEastBayWall", "along_x": false, "fixed": 28.85, "thickness": 0.30, "span_start": -15.2, "span_end": -1.6, "openings": [
			{"kind": "window", "center": -8.4, "width": 2.2},
		]},
	]

func _apply_single_mat_recursive(n: Node, mat: StandardMaterial3D) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, mat)
	for ch in n.get_children():
		_apply_single_mat_recursive(ch, mat)
