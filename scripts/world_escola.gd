extends "res://scripts/maps/zombie_map_base.gd"

## Expanded Escola Abandonada (78m x 56m watertight looping campus, zero holes, zero Z-fighting).
## Zones: Start Patio/Hall (26x22m), West Classroom 103 (26x30m), East Library (26x30m), North Gym/Auditorium (78x26m).

const FBX_BASE := "res://assets/models/maps/escola/FBX/"

var _mat_school_floor: StandardMaterial3D
var _mat_school_tile_alt: StandardMaterial3D
var _mat_school_gym: StandardMaterial3D
var _mat_school_wall: StandardMaterial3D
var _mat_school_dado: StandardMaterial3D
var _mat_school_ceil: StandardMaterial3D

func _get_map_id() -> String:
	return "escola"

func _init_materials() -> void:
	super._init_materials()
	_mat_school_floor = _make_pbr_mat("concrete_worn", Color("#646e7c"), Vector3(0.26, 0.26, 0.26), 0.72, 0.04, 0.88)
	_mat_school_tile_alt = _make_pbr_mat("hospital_tile", Color("#98a2ae"), Vector3(0.32, 0.32, 0.32), 0.56, 0.06, 0.85)
	_mat_school_gym = _make_pbr_mat("wood_planks", Color("#a4774a"), Vector3(0.26, 0.26, 0.26), 0.54, 0.04, 0.90)
	_mat_school_wall = _make_pbr_mat("concrete_worn", Color("#c8cfd8"), Vector3(0.30, 0.30, 0.30), 0.74, 0.03, 0.82)
	_mat_school_dado = _make_pbr_mat("subway_tile", Color("#72889c"), Vector3(0.36, 0.36, 0.36), 0.58, 0.05, 0.85)
	_mat_school_ceil = _make_pbr_mat("concrete_worn", Color("#7a8796"), Vector3(0.24, 0.24, 0.24), 0.84, 0.02, 0.78)

func _disable_shadows_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows_recursive(c)

func _place_fbx(rel_path: String, pos: Vector3, rot_deg_y: float = 0.0, scl: Vector3 = Vector3.ONE, col_sz: Vector3 = Vector3.ZERO, col_offset_y: float = 0.5) -> Node3D:
	var packed := ResourceLoader.load(FBX_BASE + rel_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = rot_deg_y
	inst.scale = scl
	_disable_shadows_recursive(inst)
	map_geometry.add_child(inst)
	if col_sz != Vector3.ZERO:
		var cb := _add_collider_box("PropCol", pos + Vector3(0, col_offset_y, 0), col_sz, map_geometry)
		cb.rotation_degrees.y = rot_deg_y
	return inst

func _add_school_light(pos: Vector3, col: Color, energy: float = 2.6, rng: float = 24.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	map_geometry.add_child(l)

func _build_map_environment() -> void:
	var wall_h := 5.00
	var gym_h := 5.60
	var ext_t := 0.80
	var int_t := 0.60

	# 1. Continuous watertight floor slab +8m exterior margin (x[-47..+47], z[-42..+30]) -> zero sky/floor holes
	build_continuous_base_slab(-39.0, 39.0, -34.0, 22.0, 8.0, _mat_school_floor)

	# Non-overlapping visual floor inlays (+0.014m clean elevation above slab -> zero Z-fighting)
	add_floor_zone_overlay("FloorPatio", -13.0, 13.0, 0.0, 22.0, _mat_school_tile_alt)
	add_floor_zone_overlay("FloorWestClass", -39.0, -13.0, -8.0, 22.0, _mat_school_tile_alt)
	add_floor_zone_overlay("FloorEastLib", 13.0, 39.0, -8.0, 22.0, _mat_school_tile_alt)
	add_floor_zone_overlay("FloorNorthGym", -39.0, 39.0, -34.0, -8.0, _mat_school_gym)

	# 2. Sealed watertight ceiling slabs (overlapping wall tops cleanly -> zero sky gaps)
	add_sealed_ceiling_slab("CeilSouthHalf", -39.6, 39.6, -8.3, 22.6, wall_h, _mat_school_ceil)
	add_sealed_ceiling_slab("CeilNorthGym", -39.6, 39.6, -34.6, -7.7, gym_h, _mat_school_ceil)

	# 3. Perimeter walls segmented mathematically around windows from GameData.MAPS["escola"]
	build_wall_segment_with_openings("OuterSouth", -39.4, 39.4, 22.0, ext_t, wall_h, true, -1.0,
		wall_openings_from_map("escola", true, 22.0, -39.0, 39.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("OuterNorth", -39.4, 39.4, -34.0, ext_t, gym_h, true, 1.0,
		wall_openings_from_map("escola", true, -34.0, -39.0, 39.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("OuterWestLower", -8.0, 22.4, -39.0, ext_t, wall_h, false, 1.0,
		wall_openings_from_map("escola", false, -39.0, -8.0, 22.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("OuterWestGym", -34.4, -8.0, -39.0, ext_t, gym_h, false, 1.0, [], _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("OuterEastLower", -8.0, 22.4, 39.0, ext_t, wall_h, false, -1.0,
		wall_openings_from_map("escola", false, 39.0, -8.0, 22.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("OuterEastGym", -34.4, -8.0, 39.0, ext_t, gym_h, false, -1.0, [], _mat_school_wall, _mat_school_dado)

	# 4. Interior wing dividers with carved doorways (West, East, North) + wide North Loop Archways (6.5m)
	build_wall_segment_with_openings("DivWest", -8.0, 22.0, -13.0, int_t, wall_h, false, 1.0,
		wall_openings_from_map("escola", false, -13.0, -8.0, 22.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("DivEast", -8.0, 22.0, 13.0, int_t, wall_h, false, -1.0,
		wall_openings_from_map("escola", false, 13.0, -8.0, 22.0), _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("DivPatioNorth", -13.0, 13.0, 0.0, int_t, wall_h, true, 1.0,
		wall_openings_from_map("escola", true, 0.0, -13.0, 13.0), _mat_school_wall, _mat_school_dado)

	# Wide loop arches connecting West Classroom <-> North Gym (x=-26) and East Library <-> North Gym (x=+26)
	build_wall_segment_with_openings("LoopSealWest", -39.0, -13.0, -8.0, int_t, wall_h, true, -1.0,
		[{"kind": "door", "center": -26.0, "width": 6.8, "sill": 0.0, "height": 3.9}], _mat_school_wall, _mat_school_dado)
	build_wall_segment_with_openings("LoopSealEast", 13.0, 39.0, -8.0, int_t, wall_h, true, -1.0,
		[{"kind": "door", "center": 26.0, "width": 6.8, "sill": 0.0, "height": 3.9}], _mat_school_wall, _mat_school_dado)
	# Upper fascia closing step between 5.0m South wings & 5.6m North Gym ceiling at z = -8.0
	_add_solid_box("GymStepFascia", Vector3(0.0, 5.30, -8.0), Vector3(78.8, 0.64, int_t), _mat_school_dado)

	# Doorway hazard floor strips (above floor overlay +0.020m -> zero Z-fighting)
	for hd in [
		[Vector3(-13.0, 0.020, 11.0), Vector3(1.2, 0.012, 5.2)],
		[Vector3(13.0, 0.020, 11.0), Vector3(1.2, 0.012, 5.2)],
		[Vector3(0.0, 0.020, 0.0), Vector3(5.2, 0.012, 1.2)],
	]:
		var dmi := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = hd[1]
		dmi.mesh = dbm
		dmi.material_override = _mat_hazard
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.position = hd[0]
		map_geometry.add_child(dmi)

	# 5. Classroom 103 & Library Props tucked cleanly along edges (>= 8m open central training lanes)
	_place_fbx("Furniture/SM_School_Desk_Teacher.fbx", Vector3(-31.0, 0.0, -5.0), 0.0, Vector3.ONE, Vector3(1.5, 0.9, 0.9), 0.45)
	_place_fbx("Furniture/SM_School_Chair_Office.fbx", Vector3(-31.0, 0.0, -6.0), 0.0)
	for rz in [3.5, 9.5, 15.5]:
		_place_fbx("Furniture/SM_School_Desk_Student.fbx", Vector3(-33.5, 0.0, rz), 90.0, Vector3.ONE, Vector3(0.8, 0.8, 0.7), 0.40)
		_place_fbx("Furniture/SM_School_Desk_Student.fbx", Vector3(-18.5, 0.0, rz), -90.0, Vector3.ONE, Vector3(0.8, 0.8, 0.7), 0.40)

	for sx in [18.0, 32.0]:
		_place_fbx("Furniture/SM_School_Shelf_Wood_366x30.fbx", Vector3(sx, 0.0, -7.2), 0.0, Vector3.ONE, Vector3(3.6, 2.2, 0.6), 1.1)
		_place_fbx("Furniture/SM_School_BookRow_Class_87_0.fbx", Vector3(sx, 1.0, -7.2), 0.0)
	_place_fbx("Furniture/SM_School_Desk_Teacher.fbx", Vector3(19.0, 0.0, 17.5), 180.0, Vector3.ONE, Vector3(1.5, 0.9, 0.9), 0.45)

	# Gym tactical training crates in North Auditorium (ample circular kiting lanes around them)
	for gp in [Vector3(-18.0, 0.75, -21.0), Vector3(18.0, 0.75, -21.0)]:
		_add_solid_box("GymCrate", gp, Vector3(2.2, 1.5, 2.2), _mat_wood)

	# 6. Lighting (6 OmniLight3D <= 7 WebGL2 budget)
	_add_school_light(Vector3(0.0, 4.3, 11.0), Color("#f4efe6"), 3.5, 32.0)
	_add_school_light(Vector3(-26.0, 4.3, 7.5), Color("#dbeafe"), 3.4, 34.0)
	_add_school_light(Vector3(26.0, 4.3, 7.5), Color("#ffedd5"), 3.4, 34.0)
	_add_school_light(Vector3(-22.0, 4.8, -21.0), Color("#dbeafe"), 3.6, 38.0)
	_add_school_light(Vector3(0.0, 4.8, -21.0), Color("#e0f2fe"), 3.8, 38.0)
	_add_school_light(Vector3(22.0, 4.8, -21.0), Color("#fed7aa"), 3.6, 38.0)

	# 7. Structural Ceiling Infrastructure, Chalkboard w/ Chalk Writing, BR Room Signs & Decals
	var esc_art := "res://assets/maps/escola/"
	var mat_esc_frame := _make_pbr_mat("metal_plate", Color("#1e293b"), Vector3(0.45, 0.45, 0.45), 0.48, 0.52, 0.70)
	_add_ceiling_infrastructure(-38.6, 38.6, -7.5, 21.6, wall_h, _mat_school_dado, _mat_metal, 11.0, [-26.0, 0.0, 26.0])
	_add_ceiling_infrastructure(-38.6, 38.6, -33.6, -8.5, gym_h, _mat_school_dado, _mat_metal, 10.0, [-22.0, 0.0, 22.0])

	_add_framed_sign("EscolaLousaGiz", Vector3(-26.0, 2.15, -7.62), 0.0, Vector2(4.4, 2.0), esc_art + "lousa_giz_br.png", mat_esc_frame, 0.16)
	_add_framed_sign("EscolaSignSala102", Vector3(-12.62, 4.05, 11.0), PI * 0.5, Vector2(3.2, 0.76), esc_art + "sign_sala102.png", mat_esc_frame, 0.65)
	_add_framed_sign("EscolaSignBiblio", Vector3(12.62, 4.05, 11.0), -PI * 0.5, Vector2(3.2, 0.76), esc_art + "sign_biblioteca.png", mat_esc_frame, 0.65)
	_add_framed_sign("EscolaSignGinasio", Vector3(0.0, 4.10, 0.42), 0.0, Vector2(4.0, 0.85), esc_art + "sign_ginasio.png", mat_esc_frame, 0.72)
	_add_framed_sign("EscolaSignDiretoria", Vector3(0.0, 4.10, 21.52), PI, Vector2(3.8, 0.82), esc_art + "sign_diretoria.png", mat_esc_frame, 0.60)

	for eb in [Vector3(-12.0, 4.6, 21.0), Vector3(12.0, 4.6, 21.0), Vector3(-38.0, 5.1, -33.0), Vector3(38.0, 5.1, -33.0)]:
		_add_emergency_beacon(eb, Color("#f59e0b"))
	for fx in [[Vector3(-12.55, 1.25, 6.0), PI * 0.5], [Vector3(12.55, 1.25, 6.0), -PI * 0.5], [Vector3(0.0, 1.25, -33.48), 0.0]]:
		_add_fire_extinguisher(fx[0], float(fx[1]))
	for cp in [Vector3(-10.0, 0.0, 8.0), Vector3(10.0, 0.0, 8.0), Vector3(-22.0, 0.0, -14.0), Vector3(22.0, 0.0, -14.0)]:
		_add_safety_cone(cp)

	_scatter_window_decals("escola")
	for crk in [Vector3(0.0, 0.022, 12.0), Vector3(-26.0, 0.022, 6.0), Vector3(26.0, 0.022, 6.0), Vector3(0.0, 0.022, -20.0)]:
		_add_floor_decal("res://assets/maps/shared_decals/decal_crack.png", crk, Vector2(2.8, 2.8), crk.x * 0.5, 0.68)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(-12.64, 1.9, 18.0), Vector2(2.8, 1.4), PI * 0.5, 0.82)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(0.0, 2.1, -33.54), Vector2(3.4, 1.7), 0.0, 0.82)

	# 8. AAA Tactical Systems: Explosive Barrels, Sentry Turret Pad, Gunsmith Workbench & Reflective Puddles
	_spawn_explosive_barrels([
		Vector3(-6.0, 0.0, 15.0), Vector3(6.0, 0.0, 15.0),
		Vector3(-26.0, 0.0, 12.0), Vector3(26.0, 0.0, 12.0),
		Vector3(-12.0, 0.0, -18.0), Vector3(12.0, 0.0, -18.0),
	])
	_setup_sentry_turret_pad(Vector3(0.0, 0.0, 5.5), 0.0)
	_spawn_duskline_workbench(Vector3(35.2, 0.0, 7.5), -PI * 0.5)
	_spawn_water_puddles([
		[-5.0, 18.0, 1.8, 1.4, 0.4], [5.5, 17.5, 1.7, 1.3, 1.3],
		[-24.0, 4.0, 1.9, 1.5, 0.8], [24.0, 4.0, 1.9, 1.5, 2.0],
		[0.0, -14.0, 2.5, 1.9, 0.2],
	])
