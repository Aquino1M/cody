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
var _backdrop_light_mats: Dictionary = {}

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
	if not flags.has("alpha") and not flags.has("fence"):
		mat.cull_mode = BaseMaterial3D.CULL_BACK

	var alb := _load_depot_tex(str(mdef.get("map", "")))
	if alb != null:
		mat.albedo_texture = alb
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# Depot 9 GLB meshes omit TEXCOORD_0 and rely on world-space triplanar projection
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		var surf_t := str(mdef.get("surface", ""))
		var tile_s := 0.32 if (flags.has("floor") or surf_t == "dirt" or surf_t == "sand") else 0.48
		mat.uv1_scale = Vector3(tile_s, tile_s, tile_s)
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
		mat.roughness = maxf(mat.roughness, 0.72)
		if mat.metallic < 0.15 and mat.roughness > 0.60:
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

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

func _get_backdrop_light_material(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if _backdrop_light_mats.has(key):
		return _backdrop_light_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * 0.42
	m.disable_fog = false
	_backdrop_light_mats[key] = m
	return m

func _apply_depot_materials_recursive(n: Node, mat_defs: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.name == "VL__rubble" or mi.name == "VL__steel_rust":
			mi.visible = false
			return
		var is_outside_backdrop := false
		var is_high_ceiling := false
		if mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			var wc: Vector3 = mi.transform * aabb.get_center()
			# Playable Depot 9 yard perimeter: X in [-27.5, 27.5], Z in [-59.5, 20.5]
			is_outside_backdrop = absf(wc.x) > 27.5 or wc.z < -59.5 or wc.z > 20.5
			is_high_ceiling = (wc.y - aabb.size.y * 0.5) > 4.2
		if OS.has_feature("web"):
			var rn := mi.name
			if is_outside_backdrop:
				mi.visibility_range_end = 92.0
				mi.visibility_range_end_margin = 8.0
			elif "grass" in rn or "paper" in rn or "trashbag" in rn or "bottle" in rn or "can" in rn:
				mi.visibility_range_end = 22.0
				mi.visibility_range_end_margin = 4.0
		if mi.mesh != null:
			var raw_name := mi.name
			var stripped := raw_name.trim_prefix("VL__").trim_prefix("LM__").trim_prefix("GL__").trim_prefix("arch_GL_")
			for s in mi.mesh.get_surface_count():
				var cur := mi.mesh.surface_get_material(s)
				var mkey := ""
				if cur != null and cur.resource_name != "" and mat_defs.has(cur.resource_name):
					mkey = cur.resource_name
				elif mat_defs.has(stripped):
					mkey = stripped
				elif mat_defs.has(raw_name):
					mkey = raw_name
				if is_outside_backdrop or (OS.has_feature("web") and is_high_ceiling):
					var bcol := Color("#5A4E44")
					if mkey != "" and mat_defs[mkey] is Dictionary:
						var c_arr: Array = (mat_defs[mkey] as Dictionary).get("color", [0.45, 0.40, 0.36])
						if c_arr.size() >= 3:
							bcol = Color(float(c_arr[0]), float(c_arr[1]), float(c_arr[2]))
					mi.set_surface_override_material(s, _get_backdrop_light_material(bcol))
				elif mkey != "":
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
	# Layer 1 = solid wall (blocks movement + bullets); Layer 16 = chainlink/railing (blocks player movement, lets bullets pass cleanly!)
	sb.collision_layer = 1 if block_bullets else 16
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
	var pitch := atan2(dy, absf(dz)) * (1.0 if dz >= 0.0 else -1.0)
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
			_carve_depot9_window_openings(inst)
			map_geometry.add_child(inst)

	# 3. Build watertight safety subfloor + all surface-tagged colliders from level.json (skipping cutouts around COD barricade windows!)
	var safety_floor := _add_collider_box("DepotSafetyFloor", Vector3(2.0, -0.55, -24.5), Vector3(72.0, 1.0, 92.0), map_geometry)
	safety_floor.set_meta("surface", "concrete")
	var win_cutouts: Array[Vector3] = [
		Vector3(-12.2, 0.0, -8.6), Vector3(-12.2, 0.0, -2.6),
		Vector3(-12.2, 0.0, 3.4), Vector3(-12.2, 0.0, 9.4),
		Vector3(12.2, 0.0, 4.8), Vector3(12.2, 0.0, 10.6),
		Vector3(-14.2, 0.0, -57.675), Vector3(5.6, 0.0, -57.675),
	]
	for c_raw in lj.get("colliders", []):
		var c: Dictionary = c_raw
		var cp: Array = c["c"]
		var ch: Array = c["h"]
		var cpos := Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
		var che := Vector3(float(ch[0]), float(ch[1]), float(ch[2]))
		var skip_win := false
		if cpos.y < 3.5 and che.x < 3.0 and che.z < 3.0:
			for wp in win_cutouts:
				if absf(cpos.x - wp.x) < 0.8 and absf(cpos.z - wp.z) < 1.2:
					skip_win = true
					break
		if absf(cpos.x - 15.25) < 0.35 and absf(cpos.z + 22.33) < 0.35:
			continue
		if absf(cpos.x - 15.375) < 0.35 and absf(cpos.z + 31.5) < 0.35:
			continue
		if skip_win:
			continue
		_add_depot_collider(
			cpos,
			che,
			float(c.get("yaw", 0.0)),
			str(c.get("s", "concrete")),
			bool(c.get("b", true)),
			bool(c.get("m", true))
		)

	# 4. Build all 4 walkable stair/dock ramps (Mezzanine, Guard Tower, Loading Dock)
	for r_raw in lj.get("ramps", []):
		_add_depot_ramp(r_raw as Dictionary)
	# Smooth sloped dirt ballast ramps along both north & south edges of the railway bed (Y=0.0 -> 0.22)
	# so walking/sprinting onto or across the tracks never snags on the 22cm vertical ballast step.
	_add_depot_ramp({"x0": -26.0, "x1": 30.0, "zTop": -40.7, "zBot": -39.4, "yTop": 0.22, "yBot": 0.0, "s": "dirt"})
	_add_depot_ramp({"x0": -26.0, "x1": 30.0, "zTop": -49.3, "zBot": -50.6, "yTop": 0.22, "yBot": 0.0, "s": "dirt"})

	# 5. Water puddles removed for maximum FPS and clean floor visibility
	# _spawn_water_puddles(lj.get("puddles", []))

	# 6. Place AAA Duskline Tactical Gunsmith Workbench (depot9_station.glb) inside Warehouse
	_spawn_duskline_workbench(Vector3(-7.6, 0.396, 12.6), PI)

	# 7. Place strategic industrial dusk OmniLights (2 key lights on WebGL2 for 60 FPS, 6 on Desktop)
	var is_web := OS.has_feature("web")
	if is_web:
		_add_depot_light(Vector3(0.0, 6.2, -3.0), Color(1.0, 0.68, 0.36), 3.6, 38.0, false)
		_add_depot_light(Vector3(0.0, 6.0, -36.0), Color(1.0, 0.72, 0.44), 3.0, 44.0, false)
	else:
		_add_depot_light(Vector3(0.0, 6.2, 3.0), Color(1.0, 0.68, 0.36), 3.4, 34.0, false)
		_add_depot_light(Vector3(-2.5, 6.2, -10.0), Color(1.0, 0.66, 0.34), 3.2, 34.0, false)
		_add_depot_light(Vector3(14.6, 3.0, -6.5), Color(0.65, 0.86, 1.0), 2.5, 22.0, true)
		_add_depot_light(Vector3(23.2, 5.2, -8.5), Color(1.0, 0.70, 0.38), 2.8, 28.0, true)
		_add_depot_light(Vector3(0.0, 6.0, -34.0), Color(1.0, 0.72, 0.44), 2.6, 42.0, false)
		_add_depot_light(Vector3(-2.0, 5.0, -54.0), Color(1.0, 0.66, 0.34), 3.0, 34.0, false)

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
			{"kind": "window", "center": 3.4, "width": 2.2},
			{"kind": "window", "center": 9.4, "width": 2.2},
		]},
		{"name": "DepotEastWall", "along_x": false, "fixed": 12.2, "thickness": 0.40, "span_start": -18.0, "span_end": 14.0, "openings": [
			{"kind": "window", "center": 4.8, "width": 2.2},
			{"kind": "window", "center": 10.6, "width": 2.2},
		]},
		{"name": "DepotSouthWall", "along_x": true, "fixed": 14.2, "thickness": 0.40, "span_start": -12.0, "span_end": 12.0, "openings": []},
		{"name": "DepotAnnexWall", "along_x": false, "fixed": 17.35, "thickness": 0.30, "span_start": -15.0, "span_end": -1.8, "openings": []},
		{"name": "DepotWestYardWall", "along_x": false, "fixed": -13.65, "thickness": 0.40, "span_start": -31.6, "span_end": -18.3, "openings": []},
		{"name": "DepotNorthDockWall", "along_x": true, "fixed": -57.675, "thickness": 0.35, "span_start": -20.0, "span_end": 14.0, "openings": [
			{"kind": "window", "center": -14.2, "width": 2.2},
			{"kind": "window", "center": 5.6, "width": 2.2},
		]},
	]

func _carve_depot9_window_openings(arch_root: Node3D) -> void:
	# Carve clean 2.04m x 1.62m openings in Depot9Architecture wall meshes so each
	# barricade window reveals the deep lit 3D spawn alcove behind the boards.
	var cutouts: Array[Dictionary] = [
		{"axis": "x", "fixed": -12.2, "u0": -9.62, "u1": -7.58, "y0": 0.92, "y1": 2.54},
		{"axis": "x", "fixed": -12.2, "u0": -3.62, "u1": -1.58, "y0": 0.92, "y1": 2.54},
		{"axis": "x", "fixed": -12.2, "u0": 2.38, "u1": 4.42, "y0": 0.92, "y1": 2.54},
		{"axis": "x", "fixed": -12.2, "u0": 8.38, "u1": 10.42, "y0": 0.92, "y1": 2.54},
		{"axis": "x", "fixed": 12.2, "u0": 3.78, "u1": 5.82, "y0": 0.92, "y1": 2.54},
		{"axis": "x", "fixed": 12.2, "u0": 9.58, "u1": 11.62, "y0": 0.92, "y1": 2.54},
		{"axis": "z", "fixed": -57.675, "u0": -15.22, "u1": -13.18, "y0": 2.12, "y1": 3.74},
		{"axis": "z", "fixed": -57.675, "u0": 4.58, "u1": 6.62, "y0": 2.12, "y1": 3.74},
	]
	var meshes: Array[MeshInstance3D] = []
	_collect_depot_meshes(arch_root, meshes)
	for mi in meshes:
		if not (mi.mesh is ArrayMesh):
			continue
		var xf := _depot_rel_xf(arch_root, mi)
		var inv_xf := xf.affine_inverse()
		var nxf := xf.basis.inverse().transposed()
		var inv_nxf := nxf.inverse()
		var wb := _depot_world_aabb(mi.mesh.get_aabb(), xf)
		var hit_cuts: Array[Dictionary] = []
		for c in cutouts:
			var ax: String = str(c["axis"])
			var fx: float = float(c["fixed"])
			var cmin := Vector3(fx - 0.55, float(c["y0"]), float(c["u0"])) if ax == "x" else Vector3(float(c["u0"]), float(c["y0"]), fx - 0.55)
			var cmax := Vector3(fx + 0.55, float(c["y1"]), float(c["u1"])) if ax == "x" else Vector3(float(c["u1"]), float(c["y1"]), fx + 0.55)
			var caabb := AABB(cmin, cmax - cmin)
			if wb.intersects(caabb):
				hit_cuts.append(c)
		if hit_cuts.is_empty():
			continue

		var orig := mi.mesh as ArrayMesh
		var carved := ArrayMesh.new()
		var changed := false
		for s in orig.get_surface_count():
			var mat := orig.surface_get_material(s)
			var mdt := MeshDataTool.new()
			if mdt.create_from_surface(orig, s) != OK:
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var surf_changed := false
			for fi in mdt.get_face_count():
				var poly: Array[Dictionary] = []
				for corner in 3:
					var vi := mdt.get_face_vertex(fi, corner)
					poly.append({
						"p": xf * mdt.get_vertex(vi),
						"n": (nxf * mdt.get_vertex_normal(vi)).normalized(),
						"uv": mdt.get_vertex_uv(vi),
					})
				var polys: Array = [poly]
				for c in hit_cuts:
					var next_polys: Array = []
					for pl in polys:
						var res := _subtract_cutout_from_poly(pl as Array[Dictionary], c)
						if res.size() != 1 or res[0] != pl:
							surf_changed = true
						next_polys.append_array(res)
					polys = next_polys
					if polys.is_empty():
						break
				for pl in polys:
					var p_arr := pl as Array[Dictionary]
					if p_arr.size() < 3:
						continue
					for ti in range(1, p_arr.size() - 1):
						for v_idx in [0, ti, ti + 1]:
							var v: Dictionary = p_arr[v_idx]
							st.set_normal((inv_nxf * (v["n"] as Vector3)).normalized())
							st.set_uv(v["uv"] as Vector2)
							st.add_vertex(inv_xf * (v["p"] as Vector3))
			if surf_changed:
				changed = true
			var ns_idx := carved.get_surface_count()
			st.commit(carved)
			if carved.get_surface_count() > ns_idx and mat != null:
				carved.surface_set_material(ns_idx, mat)
		if changed and carved.get_surface_count() > 0:
			mi.mesh = carved

func _subtract_cutout_from_poly(poly: Array[Dictionary], c: Dictionary) -> Array:
	var ax: String = str(c["axis"])
	var fx: float = float(c["fixed"])
	var u0: float = float(c["u0"])
	var u1: float = float(c["u1"])
	var y0: float = float(c["y0"])
	var y1: float = float(c["y1"])
	var min_f := fx + 100.0
	var max_f := fx - 100.0
	var min_u := 1e9
	var max_u := -1e9
	var min_y := 1e9
	var max_y := -1e9
	for v in poly:
		var p: Vector3 = v["p"]
		var fv := p.x if ax == "x" else p.z
		var uv := p.z if ax == "x" else p.x
		min_f = minf(min_f, fv)
		max_f = maxf(max_f, fv)
		min_u = minf(min_u, uv)
		max_u = maxf(max_u, uv)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	if max_f < fx - 0.50 or min_f > fx + 0.50 or max_u <= u0 or min_u >= u1 or max_y <= y0 or min_y >= y1:
		return [poly]

	var kept: Array = []
	var rem: Array[Dictionary] = poly
	# Clip against u < u0 (keep outside), u > u1 (keep outside), y < y0 (keep outside), y > y1 (keep outside)
	var planes := [
		{"comp": "u", "val": u0, "keep_less": true},
		{"comp": "u", "val": u1, "keep_less": false},
		{"comp": "y", "val": y0, "keep_less": true},
		{"comp": "y", "val": y1, "keep_less": false},
	]
	for pl in planes:
		if rem.size() < 3:
			break
		var out_keep: Array[Dictionary] = []
		var out_in: Array[Dictionary] = []
		_split_poly_plane(rem, ax, str(pl["comp"]), float(pl["val"]), bool(pl["keep_less"]), out_keep, out_in)
		if out_keep.size() >= 3:
			kept.append(out_keep)
		rem = out_in
	return kept

func _split_poly_plane(poly: Array[Dictionary], ax: String, comp: String, val: float, keep_less: bool, out_keep: Array[Dictionary], out_in: Array[Dictionary]) -> void:
	var n := poly.size()
	for i in n:
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i + 1) % n]
		var va := _poly_coord(a["p"] as Vector3, ax, comp)
		var vb := _poly_coord(b["p"] as Vector3, ax, comp)
		var da := (val - va) if keep_less else (va - val)
		var db := (val - vb) if keep_less else (vb - val)
		var a_keep := da >= -0.0001
		var b_keep := db >= -0.0001
		var a_in := da <= 0.0001
		var b_in := db <= 0.0001
		if a_keep:
			out_keep.append(a)
		if a_in:
			out_in.append(a)
		if (da > 0.0001 and db < -0.0001) or (da < -0.0001 and db > 0.0001):
			var t := clampf(da / (da - db), 0.0, 1.0)
			var mid := {
				"p": (a["p"] as Vector3).lerp(b["p"] as Vector3, t),
				"n": ((a["n"] as Vector3).lerp(b["n"] as Vector3, t)).normalized(),
				"uv": (a["uv"] as Vector2).lerp(b["uv"] as Vector2, t),
			}
			out_keep.append(mid)
			out_in.append(mid)

func _poly_coord(p: Vector3, ax: String, comp: String) -> float:
	if comp == "y":
		return p.y
	return p.z if ax == "x" else p.x

func _collect_depot_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for ch in n.get_children():
		_collect_depot_meshes(ch, out)

func _depot_rel_xf(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _depot_world_aabb(local_box: AABB, xf: Transform3D) -> AABB:
	var b := AABB(xf * local_box.position, Vector3.ZERO)
	for xi in [0.0, 1.0]:
		for yi in [0.0, 1.0]:
			for zi in [0.0, 1.0]:
				b = b.expand(xf * (local_box.position + local_box.size * Vector3(xi, yi, zi)))
	return b
