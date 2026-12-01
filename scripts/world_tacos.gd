extends "res://scripts/maps/zombie_map_base.gd"

## Re-engineered Taqueria El Muerto (92m x 76m watertight looping night market).
## Zones: Start Plaza Centro (32x42m), West Avenue (30x42m), East Alley (30x42m), South Crossing (92x34m).
## Features zero-Z-fighting floor inlays, covered market roof (5.0m), 2 wide 7.0m loop archways,
## clean Taco_stand centerpiece without Road/OXXO clipping, and surface-flush windows/wallbuys.

const TACOS_GLB := "res://assets/models/maps/tacos/Tacos.glb"

var _mat_taco_ground: StandardMaterial3D
var _mat_taco_plaza: StandardMaterial3D
var _mat_taco_alley: StandardMaterial3D
var _mat_taco_south: StandardMaterial3D
var _mat_taco_wall: StandardMaterial3D
var _mat_taco_dado: StandardMaterial3D
var _mat_taco_ceil: StandardMaterial3D
var _mat_taco_beam: StandardMaterial3D
var _mat_taco_bulb: StandardMaterial3D

func _get_map_id() -> String:
	return "tacos"

func _init_materials() -> void:
	super._init_materials()
	_mat_taco_ground = _make_pbr_mat("asphalt_dark", Color("#565862"), Vector3(0.30, 0.30, 0.30), 0.84, 0.04, 0.95)
	_mat_taco_plaza = _make_pbr_mat("hospital_tile", Color("#9a7f68"), Vector3(0.38, 0.38, 0.38), 0.72, 0.04, 0.88)
	_mat_taco_alley = _make_pbr_mat("brick_aged", Color("#7c6256"), Vector3(0.38, 0.38, 0.38), 0.80, 0.03, 0.95)
	_mat_taco_south = _make_pbr_mat("asphalt_dark", Color("#606774"), Vector3(0.32, 0.32, 0.32), 0.84, 0.03, 0.92)
	_mat_taco_wall = _make_pbr_mat("brick_aged", Color("#b87c60"), Vector3(0.32, 0.32, 0.32), 0.82, 0.03, 0.95)
	_mat_taco_dado = _make_pbr_mat("concrete_worn", Color("#6b5246"), Vector3(0.30, 0.30, 0.30), 0.76, 0.05, 0.90)
	_mat_taco_ceil = _make_pbr_mat("wood_planks", Color("#78655a"), Vector3(0.24, 0.24, 0.24), 0.84, 0.02, 0.85)
	_mat_taco_beam = _make_pbr_mat("metal_plate", Color("#2d323e"), Vector3(0.45, 0.45, 0.45), 0.52, 0.55, 0.75)
	_mat_taco_bulb = StandardMaterial3D.new()
	_mat_taco_bulb.albedo_color = Color("#fde68a")
	_mat_taco_bulb.emission_enabled = true
	_mat_taco_bulb.emission = Color("#f59e0b")
	_mat_taco_bulb.emission_energy_multiplier = 2.0

func _sanitize_tacos_glb(n: Node, parent_xf: Transform3D) -> void:
	var xf := parent_xf * (n as Node3D).transform if n is Node3D else parent_xf
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lname := mi.name.to_lower()
		var wa := xf * mi.mesh.get_aabb() if mi.mesh != null else AABB()
		var center := wa.position + wa.size * 0.5
		var keep_stand := (
			lname.contains("taco")
			or lname.contains("stand")
			or lname.contains("cart")
		) and center.x >= -6.0 and center.x <= 14.0 and center.z >= -24.0 and center.z <= -10.0 and wa.end.y <= 4.75
		if not keep_stand:
			mi.visible = false
		elif mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is StandardMaterial3D:
					var sm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.roughness = maxf(sm.roughness, 0.84)
					sm.metallic = 0.0
					mi.set_surface_override_material(s, sm)
	for ch in n.get_children():
		_sanitize_tacos_glb(ch, xf)

func _add_taco_light(pos: Vector3, col: Color, energy: float = 2.6, rng: float = 28.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	map_geometry.add_child(l)

func _build_map_environment() -> void:
	var wall_h := 5.00
	var ext_t := 0.80
	var int_t := 0.60

	# 1. Continuous watertight floor slab covering 108m x 92m (+8m margin beyond outer walls)
	build_continuous_base_slab(-38.0, 54.0, -38.0, 38.0, 8.0, _mat_taco_ground)

	# Non-overlapping visual floor inlays (+0.014m clean elevation -> zero Z-fighting)
	add_floor_zone_overlay("FloorPlazaCentro", -8.0, 24.0, -38.0, 4.0, _mat_taco_plaza)
	add_floor_zone_overlay("FloorWestAve", -38.0, -8.0, -38.0, 4.0, _mat_taco_ground)
	add_floor_zone_overlay("FloorEastAlley", 24.0, 54.0, -38.0, 4.0, _mat_taco_alley)
	add_floor_zone_overlay("FloorSouthCrossing", -38.0, 54.0, 4.0, 38.0, _mat_taco_south)

	# 2. Sealed night market roof slab (5.00m height -> zero sky/wall slits)
	add_sealed_ceiling_slab("TacosCeilingMain", -38.6, 54.6, -38.6, 38.6, wall_h, _mat_taco_ceil)

	# Overhead structural pergola beams & warm cantina light strips (2 draw calls via MultiMesh)
	for bz in [-26.0, -12.0, 4.0, 18.0, 30.0]:
		var beam := MeshInstance3D.new()
		beam.name = "MarketBeam_%d" % int(bz)
		var bbm := BoxMesh.new()
		bbm.size = Vector3(91.2, 0.24, 0.45)
		beam.mesh = bbm
		beam.material_override = _mat_taco_beam
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(8.0, wall_h - 0.14, bz)
		map_geometry.add_child(beam)

	var bulb_mm := MultiMeshInstance3D.new()
	bulb_mm.name = "CantinaLightsMM"
	var bulb_res := MultiMesh.new()
	bulb_res.transform_format = MultiMesh.TRANSFORM_3D
	var bulb_box := BoxMesh.new()
	bulb_box.size = Vector3(1.4, 0.10, 0.35)
	bulb_box.material = _mat_taco_bulb
	bulb_res.mesh = bulb_box
	var bxs := [-28.0, -14.0, 2.0, 14.0, 32.0, 44.0]
	var bzs := [-26.0, -12.0, 18.0, 30.0]
	bulb_res.instance_count = bxs.size() * bzs.size()
	var bi := 0
	for bx in bxs:
		for bz in bzs:
			bulb_res.set_instance_transform(bi, Transform3D(Basis.IDENTITY, Vector3(bx, wall_h - 0.28, bz)))
			bi += 1
	bulb_mm.multimesh = bulb_res
	bulb_mm.material_override = _mat_taco_bulb
	bulb_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(bulb_mm)

	# 3. Outer Perimeter Walls with carved barricade window openings (sill=0.90..2.60)
	build_wall_segment_with_openings("OuterNorth", -38.4, 54.4, -38.0, ext_t, wall_h, true, 1.0,
		wall_openings_from_map("tacos", true, -38.0, -38.0, 54.0), _mat_taco_wall, _mat_taco_dado)
	build_wall_segment_with_openings("OuterSouth", -38.4, 54.4, 38.0, ext_t, wall_h, true, -1.0,
		wall_openings_from_map("tacos", true, 38.0, -38.0, 54.0), _mat_taco_wall, _mat_taco_dado)
	build_wall_segment_with_openings("OuterWest", -38.4, 38.4, -38.0, ext_t, wall_h, false, 1.0,
		wall_openings_from_map("tacos", false, -38.0, -38.0, 38.0), _mat_taco_wall, _mat_taco_dado)
	build_wall_segment_with_openings("OuterEast", -38.4, 38.4, 54.0, ext_t, wall_h, false, -1.0,
		wall_openings_from_map("tacos", false, 54.0, -38.0, 38.0), _mat_taco_wall, _mat_taco_dado)

	# 4. Wing Dividers with carved Buyable Doors + Two Wide 7.0m Open Loop Archways
	build_wall_segment_with_openings("DivWest", -38.0, 4.0, -8.0, int_t, wall_h, false, 1.0,
		wall_openings_from_map("tacos", false, -8.0, -38.0, 4.0), _mat_taco_wall, _mat_taco_dado)
	build_wall_segment_with_openings("DivEast", -38.0, 4.0, 24.0, int_t, wall_h, false, -1.0,
		wall_openings_from_map("tacos", false, 24.0, -38.0, 4.0), _mat_taco_wall, _mat_taco_dado)
	build_wall_segment_with_openings("DivSouth", -38.0, 54.0, 4.0, int_t, wall_h, true, -1.0,
		wall_openings_from_map("tacos", true, 4.0, -38.0, 54.0, [
			{"kind": "door", "center": -23.0, "width": 7.0, "sill": 0.0, "height": 3.9},
			{"kind": "door", "center": 39.0, "width": 7.0, "sill": 0.0, "height": 3.9},
		]), _mat_taco_wall, _mat_taco_dado)

	# Doorway hazard threshold strips (+0.020m -> zero Z-fighting)
	for hd in [
		[Vector3(-8.0, 0.020, -12.0), Vector3(1.2, 0.012, 5.4)],
		[Vector3(24.0, 0.020, -12.0), Vector3(1.2, 0.012, 5.4)],
		[Vector3(8.0, 0.020, 4.0), Vector3(5.4, 0.012, 1.2)],
	]:
		var dmi := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = hd[1]
		dmi.mesh = dbm
		dmi.material_override = _mat_hazard
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.position = hd[0]
		map_geometry.add_child(dmi)

	# 5. Signature Taco Stand from Tacos.glb (filtering out all Road/OXXO/buildings Z-fighting/clipping meshes)
	var packed := ResourceLoader.load(TACOS_GLB) as PackedScene
	if packed != null:
		var inst := packed.instantiate()
		inst.position = Vector3(0.0, 0.02, 0.0)
		_sanitize_tacos_glb(inst, Transform3D(Basis.IDENTITY, inst.position))
		map_geometry.add_child(inst)
	_add_collider_box("TacoStandCol", Vector3(3.96, 1.35, -15.90), Vector3(3.8, 2.7, 2.3), map_geometry)

	# Market Crates & Looping Cover Clusters (ample >= 6m kiting clearance everywhere)
	for cp in [
		Vector3(-23.0, 0.70, -18.0),
		Vector3(39.0, 0.70, -18.0),
		Vector3(8.0, 0.70, 21.0),
	]:
		_add_solid_box("MarketCrate", cp, Vector3(2.2, 1.4, 2.2), _mat_wood)

	# 6. Lighting (6 OmniLight3D <= 7 WebGL2 budget)
	_add_taco_light(Vector3(6.0, 4.1, -16.0), Color(1.0, 0.76, 0.42), 3.4, 32.0)
	_add_taco_light(Vector3(12.0, 4.2, -4.0), Color(1.0, 0.86, 0.68), 3.0, 30.0)
	_add_taco_light(Vector3(-23.0, 4.2, -16.0), Color(0.96, 0.72, 0.50), 3.2, 34.0)
	_add_taco_light(Vector3(39.0, 4.2, -16.0), Color(0.76, 0.90, 1.0), 3.2, 34.0)
	_add_taco_light(Vector3(-12.0, 4.2, 22.0), Color(1.0, 0.64, 0.40), 3.4, 38.0)
	_add_taco_light(Vector3(28.0, 4.2, 22.0), Color(0.85, 0.88, 1.0), 3.4, 38.0)

	map_geometry.add_child(_make_world_label("TAQUERIA EL MUERTO", Vector3(4.0, 3.3, -14.2), Color("#f59e0b"), BaseMaterial3D.BILLBOARD_DISABLED))

	# 7. Festive Papel Picado Banners, Glowing Neon Signs, Menu Board, Beverage Fridges & Decals
	var taco_art := "res://assets/maps/taqueria/"
	_add_ceiling_infrastructure(-37.6, 53.6, -37.6, 37.6, wall_h, _mat_taco_beam, _mat_taco_beam, 16.0, [-23.0, 8.0, 39.0])

	# Colorful Papel Picado Bunting Flags on visible horizontal cords (4 batched MultiMesh draw calls)
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color("#1e1b18")
	cord_mat.roughness = 0.85
	for fz_c in [-20.0, -6.0, 12.0, 26.0]:
		var cmi := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(84.0, 0.025, 0.025)
		cmi.mesh = cbm
		cmi.material_override = cord_mat
		cmi.position = Vector3(8.0, 4.52, fz_c)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(cmi)
	var flag_cols := [Color("#dc2626"), Color("#16a34a"), Color("#eab308"), Color("#db2777")]
	for ci in flag_cols.size():
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = flag_cols[ci]
		fmat.roughness = 0.80
		var fmm := MultiMeshInstance3D.new()
		var fres := MultiMesh.new()
		fres.transform_format = MultiMesh.TRANSFORM_3D
		var fbox := BoxMesh.new()
		fbox.size = Vector3(0.52, 0.38, 0.02)
		fres.mesh = fbox
		var pts: Array[Vector3] = []
		for fz in [-20.0, -6.0, 12.0, 26.0]:
			for fx_i in range(0, 48):
				if fx_i % 4 == ci:
					pts.append(Vector3(-32.0 + float(fx_i) * 1.72, 4.32, fz))
		fres.instance_count = pts.size()
		for pi in pts.size():
			fres.set_instance_transform(pi, Transform3D(Basis.IDENTITY, pts[pi]))
		fmm.multimesh = fres
		fmm.material_override = fmat
		fmm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(fmm)

	_add_framed_sign("TacoNeonMain", Vector3(8.0, 4.10, 3.60), PI, Vector2(4.4, 0.95), taco_art + "neon_el_muerto.png", _mat_taco_beam, 1.05, true, wall_h)
	_add_framed_sign("TacoNeonBeer", Vector3(-7.60, 3.95, -12.0), PI * 0.5, Vector2(3.6, 0.85), taco_art + "neon_tacos_cerveza.png", _mat_taco_beam, 1.05)
	_add_framed_sign("TacoNeonEast", Vector3(23.60, 3.95, -12.0), -PI * 0.5, Vector2(3.6, 0.85), taco_art + "neon_tacos_cerveza.png", _mat_taco_beam, 1.05)
	_add_framed_sign("TacoMenuBoard", Vector3(23.62, 2.20, -24.0), -PI * 0.5, Vector2(1.45, 2.15), taco_art + "cardapio_el_muerto.png", _mat_taco_beam, 0.52)

	# Illuminated Beverage Display Fridges tucked cleanly against walls
	var mat_fridge_glow := StandardMaterial3D.new()
	mat_fridge_glow.albedo_color = Color("#bae6fd")
	mat_fridge_glow.emission_enabled = true
	mat_fridge_glow.emission = Color("#38bdf8")
	mat_fridge_glow.emission_energy_multiplier = 0.85
	for fr_x in [-7.0, 22.8]:
		_add_solid_box("TacoFridge_%d" % int(fr_x), Vector3(fr_x, 1.10, -3.5), Vector3(0.95, 2.20, 1.20), _mat_taco_beam)
		var gmi := MeshInstance3D.new()
		var gbm := BoxMesh.new()
		gbm.size = Vector3(0.05, 1.55, 0.92)
		gmi.mesh = gbm
		gmi.material_override = mat_fridge_glow
		gmi.position = Vector3(fr_x + (0.49 if fr_x < 0.0 else -0.49), 1.25, -3.5)
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map_geometry.add_child(gmi)

	for fx in [[Vector3(-7.62, 1.25, -24.0), PI * 0.5], [Vector3(23.62, 1.25, -4.0), -PI * 0.5]]:
		_add_fire_extinguisher(fx[0], float(fx[1]))
	for cp in [Vector3(-12.0, 0.0, 10.0), Vector3(28.0, 0.0, 10.0), Vector3(-28.0, 0.0, -8.0), Vector3(44.0, 0.0, -8.0)]:
		_add_safety_cone(cp)

	_scatter_window_decals("tacos")
	for crk in [Vector3(8.0, 0.022, -6.0), Vector3(-20.0, 0.022, -10.0), Vector3(36.0, 0.022, -10.0), Vector3(8.0, 0.022, 16.0)]:
		_add_floor_decal("res://assets/maps/shared_decals/decal_crack.png", crk, Vector2(3.2, 3.2), crk.x * 0.3, 0.72)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(-7.64, 1.9, -30.0), Vector2(3.0, 1.5), PI * 0.5, 0.85)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(8.0, 2.0, 37.54), Vector2(3.4, 1.7), PI, 0.85)
