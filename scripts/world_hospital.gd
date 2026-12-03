extends "res://scripts/maps/zombie_map_base.gd"

## Expanded Hospital Abandonado (116m x 92m watertight looping complex).
## Zones: Start Reception (32x32m), West Ward (42x48m), East ER Wing (42x48m), North Morgue Ring (116x44m).

static var _shared_hosp_floor_mat: StandardMaterial3D = null

static func clear_static_caches() -> void:
	_shared_hosp_floor_mat = null

var _mat_hosp_floor: StandardMaterial3D
var _mat_hosp_morgue_floor: StandardMaterial3D
var _mat_hosp_wall: StandardMaterial3D
var _mat_hosp_dado: StandardMaterial3D
var _mat_hosp_ceiling: StandardMaterial3D

func _get_map_id() -> String:
	return "hospital"

func _init_materials() -> void:
	super._init_materials()
	_mat_hosp_floor = _make_pbr_mat("hospital_tile", Color("#c6d8d4"), Vector3(0.32, 0.32, 0.32), 0.48, 0.08, 0.88)
	_mat_hosp_morgue_floor = _make_pbr_mat("concrete_worn", Color("#566974"), Vector3(0.26, 0.26, 0.26), 0.68, 0.08, 0.92)
	_mat_hosp_wall = _make_pbr_mat("subway_tile", Color("#cde0dc"), Vector3(0.36, 0.36, 0.36), 0.58, 0.04, 0.82)
	_mat_hosp_dado = _make_pbr_mat("concrete_worn", Color("#567c86"), Vector3(0.30, 0.30, 0.30), 0.56, 0.10, 0.85)
	_mat_hosp_ceiling = _make_pbr_mat("concrete_worn", Color("#8fa3b0"), Vector3(0.24, 0.24, 0.24), 0.84, 0.02, 0.78)
	_mat_metal = _make_pbr_mat("metal_plate", Color("#7d909e"), Vector3(0.45, 0.45, 0.45), 0.40, 0.55, 0.75)
	_mat_wood = _make_pbr_mat("wood_planks", Color("#9c714a"), Vector3(0.50, 0.50, 0.50), 0.76, 0.02, 0.88)

func _make_linoleum_mat() -> StandardMaterial3D:
	if _shared_hosp_floor_mat != null:
		return _shared_hosp_floor_mat
	var n := FastNoiseLite.new()
	n.seed = 9350
	n.frequency = 0.07
	var n_img := n.get_seamless_image(128, 128)
	var alb := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var bump := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var ly := y % 32
		var ty := int(y / 32)
		for x in 128:
			var lx := x % 32
			var tx := int(x / 32)
			var is_grout := (lx < 1) or (ly < 1)
			var g := n_img.get_pixel(x, y).r
			if is_grout:
				var gc := 0.22 + g * 0.06
				alb.set_pixel(x, y, Color(gc, gc * 1.04, gc * 1.08, 1.0))
				bump.set_pixel(x, y, Color(0.20, 0.20, 0.20, 1.0))
			else:
				var checker := ((tx + ty) % 2)
				var base := 0.46 if checker == 0 else 0.41
				var tone := base + (g - 0.5) * 0.08
				alb.set_pixel(x, y, Color(tone * 0.90, tone * 1.02, tone * 1.00, 1.0))
				var bh := clampf(0.68 + g * 0.22, 0.4, 1.0)
				bump.set_pixel(x, y, Color(bh, bh, bh, 1.0))
	bump.bump_map_to_normal_map(3.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(alb)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(bump)
	m.normal_scale = 0.70
	m.roughness = 0.52
	m.metallic = 0.08
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shared_hosp_floor_mat = m
	return m

func _disable_shadows_recursive(n: Node, max_vis_dist: float = 0.0) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if max_vis_dist > 0.0:
			mi.visibility_range_end = max_vis_dist
	for c in n.get_children():
		_disable_shadows_recursive(c, max_vis_dist)

func _place_model(res_path: String, pos: Vector3, rot_deg_y: float = 0.0, scl: Vector3 = Vector3.ONE, col_sz: Vector3 = Vector3.ZERO, col_offset_y: float = 0.65) -> Node3D:
	# On WebGL2, skip non-colliding decorative GLBs so Hospital loads fast without browser stall
	var is_web := OS.has_feature("web")
	if is_web and col_sz == Vector3.ZERO and (
		res_path.ends_with("12_GrilleFluorescent.glb")
		or res_path.ends_with("MED_IVPole_A.gltf")
		or res_path.ends_with("22_EntranceRibbedMat.glb")
		or res_path.ends_with("16_ClinicWallClock.glb")
		or res_path.ends_with("18_NoticeBoard.glb")
		or res_path.ends_with("FIX_ExitSign.gltf")
	):
		return null
	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = rot_deg_y
	inst.scale = scl
	_disable_shadows_recursive(inst, 28.0 if is_web else 0.0)
	map_geometry.add_child(inst)
	if col_sz != Vector3.ZERO:
		var cb := _add_collider_box("PropCol", pos + Vector3(0, col_offset_y, 0), col_sz, map_geometry)
		cb.rotation_degrees.y = rot_deg_y
	return inst

func _build_map_environment() -> void:
	var wall_h := 5.20
	var ext_t := 1.20
	var int_t := 1.00

	# 1. Continuous watertight base floor slab covering compact 76m x 64m Hospital (+8m margin)
	build_continuous_base_slab(-38.0, 38.0, -30.0, 34.0, 8.0, _mat_hosp_floor)
	add_floor_zone_overlay("FloorMorgueWing", -38.0, 38.0, -30.0, -10.0, _mat_hosp_morgue_floor)

	# 2. Fully sealed continuous ceiling across the entire 76x64m Hospital (zero sky slits)
	add_sealed_ceiling_slab("HospitalRoofMain", -38.6, 38.6, -30.6, 34.6, wall_h, _mat_hosp_ceiling)

	# 3. Outer Perimeter Walls with carved barricade window cutouts (sill=0.90 .. 2.60)
	build_wall_segment_with_openings("OuterNorth", -38.6, 38.6, -30.0, ext_t, wall_h, true, 1.0,
		wall_openings_from_map("hospital", true, -30.0, -38.0, 38.0), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("OuterSouth", -38.6, 38.6, 34.0, ext_t, wall_h, true, -1.0,
		wall_openings_from_map("hospital", true, 34.0, -38.0, 38.0), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("OuterWest", -30.6, 34.6, -38.0, ext_t, wall_h, false, 1.0,
		wall_openings_from_map("hospital", false, -38.0, -30.0, 34.0), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("OuterEast", -30.6, 34.6, 38.0, ext_t, wall_h, false, -1.0,
		wall_openings_from_map("hospital", false, 38.0, -30.0, 34.0), _mat_hosp_wall, _mat_hosp_dado)

	# 4. Wing Dividers with carved Buyable Doors & Open Loop Archways (tight, intense CoD Zombies corridors)
	build_wall_segment_with_openings("DivWest", -10.0, 34.0, -16.0, int_t, wall_h, false, 1.0,
		wall_openings_from_map("hospital", false, -16.0, -10.0, 34.0, [
			{"kind": "door", "center": -4.0, "width": 6.0, "sill": 0.0, "height": 4.0},
		]), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("DivEast", -10.0, 34.0, 16.0, int_t, wall_h, false, -1.0,
		wall_openings_from_map("hospital", false, 16.0, -10.0, 34.0, [
			{"kind": "door", "center": -4.0, "width": 6.0, "sill": 0.0, "height": 4.0},
		]), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("DivLobbyNorth", -16.0, 16.0, 2.0, int_t, wall_h, true, 1.0,
		wall_openings_from_map("hospital", true, 2.0, -16.0, 16.0), _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("WingSealWest", -38.0, -16.0, -10.0, int_t, wall_h, true, -1.0,
		[{"kind": "door", "center": -27.0, "width": 7.0, "sill": 0.0, "height": 4.0}], _mat_hosp_wall, _mat_hosp_dado)
	build_wall_segment_with_openings("WingSealEast", 16.0, 38.0, -10.0, int_t, wall_h, true, -1.0,
		[{"kind": "door", "center": 27.0, "width": 7.0, "sill": 0.0, "height": 4.0}], _mat_hosp_wall, _mat_hosp_dado)

	# Structural Columns (tight hospital architecture + clean kiting loops)
	for p in [Vector3(-8.5, 2.6, 20.0), Vector3(8.5, 2.6, 20.0), Vector3(-27.0, 2.6, 12.0), Vector3(27.0, 2.6, 12.0), Vector3(-14.0, 2.6, -20.0), Vector3(14.0, 2.6, -20.0)]:
		_add_solid_box("HospPillar", p, Vector3(1.0, 5.2, 1.0), _mat_hosp_dado)

	# Doorway Quarantine Hazard Strips (clean +0.020m above floor -> zero Z-fighting)
	for hd in [
		[Vector3(-16.0, 0.020, 10.0), Vector3(1.8, 0.012, 6.2)],
		[Vector3(16.0, 0.020, 10.0), Vector3(1.8, 0.012, 6.2)],
		[Vector3(0.0, 0.020, 2.0), Vector3(7.2, 0.012, 1.8)],
		[Vector3(0.0, 0.020, -24.5), Vector3(3.6, 0.012, 3.2)],
	]:
		var dmi := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = hd[1]
		dmi.mesh = dbm
		dmi.material_override = _mat_hazard
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.position = hd[0]
		map_geometry.add_child(dmi)

	# 5. Hospital Night Pack — Reception Lobby ("start" zone, wide open center)
	var night := "res://assets/models/hospital_night/parts/"
	# Flush sliding glass entrance against South wall (z=33.60) with solid dark night vestibule backing + full collider (prevents walking inside)
	_place_model(night + "15_AfterHoursEntrance.glb", Vector3(0.0, 0.0, 33.30), 180.0, Vector3(1.8, 1.4, 1.4), Vector3(4.9, 3.6, 0.65), 1.8)
	var mat_door_backing := StandardMaterial3D.new()
	mat_door_backing.albedo_color = Color("#081018")
	mat_door_backing.roughness = 0.24
	mat_door_backing.metallic = 0.32
	mat_door_backing.emission_enabled = true
	mat_door_backing.emission = Color("#0c1d2e")
	mat_door_backing.emission_energy_multiplier = 0.35
	_add_solid_box("AfterHoursDoorBacking", Vector3(0.0, 1.72, 33.48), Vector3(4.65, 3.44, 0.22), mat_door_backing)
	_place_model(night + "22_EntranceRibbedMat.glb", Vector3(0.0, 0.015, 31.70), 180.0, Vector3(1.8, 1.0, 1.5))
	_place_model(night + "04_NightReceptionCounter.glb", Vector3(-8.5, 0.0, 6.5), 0.0, Vector3(1.5, 1.35, 1.4), Vector3(4.2, 1.2, 1.6), 0.6)
	_place_model(night + "05_LitReceptionWindow.glb", Vector3(-8.5, 1.35, 6.4), 0.0, Vector3(1.5, 1.35, 1.4))
	_place_model(night + "16_ClinicWallClock.glb", Vector3(0.0, 4.1, 2.6), 0.0, Vector3(1.6, 1.6, 1.6))
	_place_model(night + "18_NoticeBoard.glb", Vector3(9.5, 1.9, 2.6), 0.0, Vector3(1.4, 1.4, 1.4))
	_place_model(night + "06_ThreeLinkedWaitingSeats.glb", Vector3(-11.5, 0.0, 15.0), 90.0, Vector3(1.35, 1.35, 1.35), Vector3(1.1, 0.9, 2.6), 0.45)
	_place_model(night + "07_TwoLinkedWaitingSeats.glb", Vector3(11.5, 0.0, 15.0), -90.0, Vector3(1.35, 1.35, 1.35), Vector3(1.1, 0.9, 1.9), 0.45)
	_place_model(night + "11_CompactDrinkVending.glb", Vector3(13.8, 0.0, 27.5), -90.0, Vector3(1.35, 1.35, 1.35), Vector3(1.3, 2.2, 1.4), 1.1)

	for fx in [-8.0, 0.0, 8.0]:
		for fz in [12.0, -12.0, -24.0]:
			_place_model(night + "12_GrilleFluorescent.glb", Vector3(fx, 4.95, fz), 0.0, Vector3(1.5, 1.0, 1.5))

	# 6. PSX Hospital Pack — West Ward, East Surgical & North Morgue (compact, richly dressed)
	var psx := "res://assets/models/hospital_psx/glTF/"
	for wz in [26.0, 16.0, 6.0]:
		_place_model(psx + "Props/Medical/MED_Bed_A.gltf", Vector3(-34.5, 0.0, wz), 90.0, Vector3(1.25, 1.25, 1.25), Vector3(2.4, 0.95, 1.3), 0.48)
		_place_model(psx + "Props/Medical/MED_IVPole_A.gltf", Vector3(-32.8, 0.0, wz - 1.2), 0.0, Vector3(1.25, 1.25, 1.25))
	_place_model(psx + "Props/Medical/MED_Wheelchair.gltf", Vector3(-23.0, 0.0, 18.0), -35.0, Vector3(1.25, 1.25, 1.25), Vector3(0.95, 1.0, 0.95), 0.5)
	for ez in [18.0, 8.0, -2.0]:
		_place_model(psx + "Props/Medical/MED_Stretcher_A.gltf", Vector3(24.0, 0.0, ez), -65.0 if ez > 0 else 15.0, Vector3(1.25, 1.25, 1.25), Vector3(2.1, 0.95, 1.1), 0.48)
	_place_model(psx + "Props/Medical/MED_Bed_C.gltf", Vector3(34.5, 0.0, 12.0), -90.0, Vector3(1.25, 1.25, 1.25), Vector3(2.4, 0.95, 1.3), 0.48)
	# Morgue surgical tables & medical beds so North wing feels dense and atmospheric
	_place_model(psx + "Props/Medical/MED_Bed_C.gltf", Vector3(-28.0, 0.0, -22.0), 90.0, Vector3(1.3, 1.3, 1.3), Vector3(2.4, 0.95, 1.3), 0.48)
	_place_model(psx + "Props/Medical/MED_Stretcher_B.gltf", Vector3(28.0, 0.0, -22.0), -75.0, Vector3(1.3, 1.3, 1.3), Vector3(2.1, 0.95, 1.1), 0.48)
	_place_model(psx + "Props/Medical/MED_Stretcher_A.gltf", Vector3(-9.5, 0.0, -17.5), 18.0, Vector3(1.25, 1.25, 1.25), Vector3(2.1, 0.95, 1.1), 0.48)
	_place_model(psx + "Props/Medical/MED_Stretcher_B.gltf", Vector3(9.5, 0.0, -17.5), -18.0, Vector3(1.25, 1.25, 1.25), Vector3(2.1, 0.95, 1.1), 0.48)
	_place_model(psx + "Props/Fixtures/FIX_ExitSign.gltf", Vector3(0.0, 4.3, 2.7), 0.0, Vector3(1.4, 1.4, 1.4))
	_place_model(psx + "Props/Fixtures/FIX_ExitSign.gltf", Vector3(-15.2, 4.3, 10.0), 90.0, Vector3(1.4, 1.4, 1.4))
	_place_model(psx + "Props/Fixtures/FIX_ExitSign.gltf", Vector3(15.2, 4.3, 10.0), -90.0, Vector3(1.4, 1.4, 1.4))

	# 7. Clinical Lighting (3 wide OmniLights on WebGL2 for locked 60 FPS; 7 on Desktop)
	var lights := [
		[Vector3(0.0, 4.3, 18.0), Color("#dff6ff"), 5.2, 42.0],
		[Vector3(-25.0, 4.3, 6.0), Color("#a7f3d0"), 5.0, 40.0],
		[Vector3(25.0, 4.3, 6.0), Color("#e0f2fe"), 5.0, 40.0],
	] if OS.has_feature("web") else [
		[Vector3(0.0, 4.3, 20.0), Color("#dff6ff"), 4.6, 30.0],
		[Vector3(0.0, 4.2, -5.0), Color("#93c5fd"), 4.2, 26.0],
		[Vector3(-27.0, 4.3, 12.0), Color("#a7f3d0"), 4.6, 30.0],
		[Vector3(27.0, 4.3, 12.0), Color("#e0f2fe"), 4.6, 30.0],
		[Vector3(-22.0, 4.3, -20.0), Color("#99f6e4"), 4.5, 28.0],
		[Vector3(22.0, 4.3, -20.0), Color("#ccfbf1"), 4.5, 28.0],
		[Vector3(0.0, 4.4, -22.5), Color("#fca5a5"), 4.5, 26.0],
	]
	for lc in lights:
		var omni := OmniLight3D.new()
		omni.position = lc[0]
		omni.light_color = lc[1]
		omni.light_energy = lc[2]
		omni.omni_range = lc[3]
		omni.shadow_enabled = false
		map_geometry.add_child(omni)

	# Glowing Emergency Cross at Reception
	var cross_mat := StandardMaterial3D.new()
	cross_mat.albedo_color = Color("#ef4444")
	cross_mat.emission_enabled = true
	cross_mat.emission = Color("#dc2626")
	cross_mat.emission_energy_multiplier = 2.0
	cross_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for c_sz in [Vector3(1.6, 0.45, 0.14), Vector3(0.45, 1.6, 0.14)]:
		var cmi := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = c_sz
		cmi.mesh = cbm
		cmi.material_override = cross_mat
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cmi.position = Vector3(-8.5, 3.8, 2.6)
		map_geometry.add_child(cmi)

	# 8. Structural Ceiling Beams, HVAC Ducts, BR Signage, Emergency Beacons & Decals
	var hosp_art := "res://assets/maps/hospital/"
	var mat_sign_frame := _make_pbr_mat("metal_plate", Color("#1e293b"), Vector3(0.45, 0.45, 0.45), 0.48, 0.52, 0.70)
	_add_ceiling_infrastructure(-37.0, 37.0, -29.0, 33.0, wall_h, _mat_hosp_dado, _mat_metal, 12.0, [-27.0, 0.0, 27.0])
	_add_framed_sign("HospSignEmerg", Vector3(0.0, 4.25, 2.62), 0.0, Vector2(4.4, 0.95), hosp_art + "sign_emergencia.png", mat_sign_frame, 0.85)
	_add_framed_sign("HospSignUTI", Vector3(-15.35, 4.10, 10.0), PI * 0.5, Vector2(3.6, 0.82), hosp_art + "sign_uti.png", mat_sign_frame, 0.75)
	_add_framed_sign("HospSignCirurg", Vector3(15.35, 4.10, 10.0), -PI * 0.5, Vector2(3.6, 0.82), hosp_art + "sign_cirurgica.png", mat_sign_frame, 0.75)
	_add_framed_sign("HospSignNecro", Vector3(0.0, 4.25, -21.0), 0.0, Vector2(4.6, 0.96), hosp_art + "sign_necroterio.png", mat_sign_frame, 0.85, true, wall_h)
	_add_framed_sign("HospPoster1", Vector3(-15.38, 2.15, 27.0), PI * 0.5, Vector2(1.30, 1.95), hosp_art + "poster_triagem_hosp.png", mat_sign_frame, 0.42)
	_add_framed_sign("HospPoster2", Vector3(15.38, 2.15, 27.0), -PI * 0.5, Vector2(1.30, 1.95), hosp_art + "poster_triagem_hosp.png", mat_sign_frame, 0.42)

	for eb in [Vector3(-15.0, 4.7, 32.5), Vector3(15.0, 4.7, 32.5), Vector3(-36.0, 4.7, -28.0), Vector3(36.0, 4.7, -28.0)]:
		_add_emergency_beacon(eb, Color("#ef4444"))
	for fx_p in [[Vector3(-8.5, 1.25, 20.55), 0.0], [Vector3(8.5, 1.25, 20.55), 0.0], [Vector3(-27.0, 1.25, 12.55), 0.0], [Vector3(27.0, 1.25, 12.55), 0.0]]:
		_add_fire_extinguisher(fx_p[0], float(fx_p[1]))
	for cp in [Vector3(-12.5, 0.0, 6.0), Vector3(12.5, 0.0, 14.0), Vector3(-24.0, 0.0, -14.0), Vector3(24.0, 0.0, -14.0)]:
		_add_safety_cone(cp)

	_scatter_window_decals("hospital")
	for crk in [Vector3(0.0, 0.022, 16.0), Vector3(-26.0, 0.022, 12.0), Vector3(26.0, 0.022, 12.0), Vector3(0.0, 0.022, -18.0)]:
		_add_floor_decal("res://assets/maps/shared_decals/decal_crack.png", crk, Vector2(3.0, 3.0), crk.x * 0.4, 0.72)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(-15.42, 1.8, 4.5), Vector2(2.8, 1.4), PI * 0.5, 0.84)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(0.0, 2.0, -29.32), Vector2(3.4, 1.7), 0.0, 0.84)

	# 9. AAA Tactical Systems: Explosive Barrels, Sentry Turret Pad, Gunsmith Workbench & Reflective Puddles
	_spawn_explosive_barrels([
		Vector3(-6.0, 0.0, 14.0), Vector3(6.0, 0.0, 14.0),
		Vector3(-25.0, 0.0, 16.0), Vector3(25.0, 0.0, 16.0),
		Vector3(-14.0, 0.0, -18.0), Vector3(14.0, 0.0, -18.0),
	])
	_setup_sentry_turret_pad(Vector3(0.0, 0.0, 10.5), 0.0)
	_spawn_duskline_workbench(Vector3(12.2, 0.0, 5.2), -PI * 0.5)
	_spawn_water_puddles([
		[-4.5, 25.0, 1.8, 1.4, 0.3], [5.2, 24.5, 1.6, 1.3, 1.1],
		[-26.0, 6.0, 2.0, 1.5, 0.6], [26.0, 6.0, 1.9, 1.5, 2.1],
		[0.0, -14.0, 2.4, 1.8, 0.4],
	])
