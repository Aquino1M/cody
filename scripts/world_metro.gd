extends ZombieMapBase

## Metrô de São Paulo — Estação Sé / Paraíso (64m x 92m, 100% aberta e brasileira).
## Arquitetura PBR realista, teto estrutural com vigas/eletrocalhas/luminárias MultiMesh,
## bilheteria Bilhete Único, catracas metálicas com passagens largas, vagão Metrô SP atravessável,
## mapas iluminados da Rede Metroviária SP, placas suspensas oficiais, 8 MUPIs/cartazes BR e decals.

const METRO_ART := "res://assets/maps/metro_sp/"

func _get_map_id() -> String:
	return "metro"

func _build_map_environment() -> void:
	_build_metro_station()

func _build_metro_station() -> void:
	# 1. Real PBR Materials (Poly Haven CC0 Albedo + Normal + Roughness)
	var mat_floor := _make_pbr_mat("concrete_worn", Color("#768292"), Vector3(0.24, 0.24, 0.24), 0.72, 0.08, 0.90)
	var mat_plat := _make_pbr_mat("hospital_tile", Color("#adb8c6"), Vector3(0.32, 0.32, 0.32), 0.56, 0.08, 0.85)
	var mat_wall := _make_pbr_mat("subway_tile", Color("#dce4ec"), Vector3(0.38, 0.38, 0.38), 0.50, 0.06, 0.90)
	var mat_dado := _make_pbr_mat("concrete_worn", Color("#5c6d80"), Vector3(0.30, 0.30, 0.30), 0.68, 0.10, 0.95)
	var mat_beam := _make_pbr_mat("concrete_worn", Color("#98a6b8"), Vector3(0.28, 0.28, 0.28), 0.64, 0.10, 0.85)
	var mat_ceil := _make_pbr_mat("concrete_worn", Color("#9aaac0"), Vector3(0.22, 0.22, 0.22), 0.90, 0.02, 0.80)
	var mat_duct := _make_pbr_mat("metal_plate", Color("#7c8ea4"), Vector3(0.42, 0.42, 0.42), 0.50, 0.25, 0.80)
	var mat_ballast := _make_pbr_mat("asphalt_dark", Color("#566070"), Vector3(0.45, 0.45, 0.45), 0.90, 0.02, 1.0)
	var mat_tie := _make_pbr_mat("wood_planks", Color("#87674d"), Vector3(0.50, 0.50, 0.50), 0.82, 0.02, 0.95)
	var mat_rail := _make_pbr_mat("metal_plate", Color("#dbe5f0"), Vector3(0.55, 0.55, 0.55), 0.34, 0.30, 0.65)
	var mat_train_silver := _make_pbr_mat("metal_plate", Color("#d8e2ec"), Vector3(0.42, 0.42, 0.42), 0.40, 0.16, 0.45)
	var mat_train_roof := _make_pbr_mat("concrete_worn", Color("#6d7e94"), Vector3(0.32, 0.32, 0.32), 0.62, 0.14, 0.75)
	var mat_dark_metal := _make_pbr_mat("metal_plate", Color("#1e2736"), Vector3(0.45, 0.45, 0.45), 0.46, 0.55, 0.70)

	var mat_sp_blue := StandardMaterial3D.new()
	mat_sp_blue.albedo_color = Color("#00539f")
	mat_sp_blue.roughness = 0.36
	mat_sp_blue.metallic = 0.18

	var mat_sp_red := StandardMaterial3D.new()
	mat_sp_red.albedo_color = Color("#dc2626")
	mat_sp_red.roughness = 0.38
	mat_sp_red.metallic = 0.15

	var mat_yellow := StandardMaterial3D.new()
	mat_yellow.albedo_color = Color("#eab308")
	mat_yellow.roughness = 0.52
	mat_yellow.metallic = 0.08

	var mat_glow_white := StandardMaterial3D.new()
	mat_glow_white.albedo_color = Color("#e0f2fe")
	mat_glow_white.emission_enabled = true
	mat_glow_white.emission = Color("#bae6fd")
	mat_glow_white.emission_energy_multiplier = 1.45

	var mat_glow_amber := StandardMaterial3D.new()
	mat_glow_amber.albedo_color = Color("#fde68a")
	mat_glow_amber.emission_enabled = true
	mat_glow_amber.emission = Color("#f59e0b")
	mat_glow_amber.emission_energy_multiplier = 1.9

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.14, 0.28, 0.42, 0.52)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.12
	mat_glass.metallic = 0.22

	var wall_h := 5.80
	var ext_t := 0.80

	# 2. Continuous watertight floor slab (80m x 108m) & sealed structural roof
	build_continuous_base_slab(-32.0, 32.0, -44.0, 48.0, 8.0, mat_floor)
	add_sealed_ceiling_slab("MetroCeilingMain", -32.6, 32.6, -44.6, 48.6, wall_h, mat_ceil)

	# 3. Outer perimeter walls segmented cleanly around 8 windows with alcoves
	build_wall_segment_with_openings("MetroOuterWest", -44.4, 48.4, -32.0, ext_t, wall_h, false, 1.0,
		wall_openings_from_map("metro", false, -32.0, -44.0, 48.0), mat_wall, mat_dado)
	build_wall_segment_with_openings("MetroOuterEast", -44.4, 48.4, 32.0, ext_t, wall_h, false, -1.0,
		wall_openings_from_map("metro", false, 32.0, -44.0, 48.0), mat_wall, mat_dado)
	build_wall_segment_with_openings("MetroOuterNorth", -32.4, 32.4, -44.0, ext_t, wall_h, true, 1.0,
		wall_openings_from_map("metro", true, -44.0, -32.0, 32.0), mat_wall, mat_dado)
	build_wall_segment_with_openings("MetroOuterSouth", -32.4, 32.4, 48.0, ext_t, wall_h, true, -1.0,
		wall_openings_from_map("metro", true, 48.0, -32.0, 32.0), mat_wall, mat_dado)

	# Iconic Metrô SP Twin Line Frieze Bands (Linha 1-Azul + Linha 3-Vermelha, y=4.35..4.85)
	_add_visual_box("StripeBlueW", Vector3(-31.58, 4.66, 2.0), Vector3(0.04, 0.34, 91.2), mat_sp_blue)
	_add_visual_box("StripeRedW", Vector3(-31.58, 4.42, 2.0), Vector3(0.04, 0.14, 91.2), mat_sp_red)
	_add_visual_box("StripeBlueE", Vector3(31.58, 4.66, 2.0), Vector3(0.04, 0.34, 91.2), mat_sp_blue)
	_add_visual_box("StripeRedE", Vector3(31.58, 4.42, 2.0), Vector3(0.04, 0.14, 91.2), mat_sp_red)
	_add_visual_box("StripeBlueN", Vector3(0.0, 4.66, -43.58), Vector3(63.2, 0.34, 0.04), mat_sp_blue)
	_add_visual_box("StripeRedN", Vector3(0.0, 4.42, -43.58), Vector3(63.2, 0.14, 0.04), mat_sp_red)
	_add_visual_box("StripeBlueS", Vector3(0.0, 4.66, 47.58), Vector3(63.2, 0.34, 0.04), mat_sp_blue)
	_add_visual_box("StripeRedS", Vector3(0.0, 4.42, 47.58), Vector3(63.2, 0.14, 0.04), mat_sp_red)

	# 4. Platforms, Yellow Tactile Safety Strips & Track Curbs
	add_floor_zone_overlay("PlatOverlayW", -31.6, -11.0, -43.5, 47.5, mat_plat, 0.014)
	add_floor_zone_overlay("PlatOverlayE", 11.0, 31.6, -43.5, 47.5, mat_plat, 0.014)
	add_floor_zone_overlay("TactileEdgeW", -11.0, -10.35, -43.5, 47.5, mat_yellow, 0.016)
	add_floor_zone_overlay("TactileEdgeE", 10.35, 11.0, -43.5, 47.5, mat_yellow, 0.016)
	_add_visual_box("PlatformCurbW", Vector3(-10.22, 0.055, 2.0), Vector3(0.24, 0.11, 91.0), mat_beam)
	_add_visual_box("PlatformCurbE", Vector3(10.22, 0.055, 2.0), Vector3(0.24, 0.11, 91.0), mat_beam)

	# Dual Central Subway Tracks + MultiMesh Wooden Crossties
	for tx in [-6.0, 6.0]:
		add_floor_zone_overlay("Ballast_%s" % str(tx), tx - 2.2, tx + 2.2, -43.5, 47.5, mat_ballast, 0.012)
		_add_visual_box("RailL_%s" % str(tx), Vector3(tx - 0.85, 0.032, 2.0), Vector3(0.12, 0.022, 91.0), mat_rail)
		_add_visual_box("RailR_%s" % str(tx), Vector3(tx + 0.85, 0.032, 2.0), Vector3(0.12, 0.022, 91.0), mat_rail)

	var tie_mm := MultiMeshInstance3D.new()
	tie_mm.name = "MetroCrossties"
	var tie_res := MultiMesh.new()
	tie_res.transform_format = MultiMesh.TRANSFORM_3D
	var tie_box := BoxMesh.new()
	tie_box.size = Vector3(2.6, 0.012, 0.26)
	tie_res.mesh = tie_box
	var tie_z_count := 40
	tie_res.instance_count = tie_z_count * 2
	var ti := 0
	for zi in tie_z_count:
		var zv := -41.0 + float(zi) * 2.2
		for tx in [-6.0, 6.0]:
			tie_res.set_instance_transform(ti, Transform3D(Basis.IDENTITY, Vector3(tx, 0.018, zv)))
			ti += 1
	tie_mm.multimesh = tie_res
	tie_mm.material_override = mat_tie
	tie_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(tie_mm)

	# 5. Structural Ceiling Infrastructure (Ribbed Beams, HVAC Ducts, Cable Trays, Fluorescent Fixtures & Red Emergency Beacons)
	_add_ceiling_infrastructure(-31.6, 31.6, -43.6, 47.6, wall_h, mat_beam, mat_duct, 12.0, [-25.0, -13.0, 0.0, 13.0, 25.0])
	var strip_mm := MultiMeshInstance3D.new()
	strip_mm.name = "CeilingLightStrips"
	var strip_res := MultiMesh.new()
	strip_res.transform_format = MultiMesh.TRANSFORM_3D
	var strip_box := BoxMesh.new()
	strip_box.size = Vector3(0.85, 0.06, 4.4)
	strip_res.mesh = strip_box
	var hous_mm := MultiMeshInstance3D.new()
	hous_mm.name = "CeilingHousingMM"
	var hous_res := MultiMesh.new()
	hous_res.transform_format = MultiMesh.TRANSFORM_3D
	var hous_box := BoxMesh.new()
	hous_box.size = Vector3(1.20, 0.12, 4.75)
	hous_res.mesh = hous_box
	var strip_xs := [-21.0, -6.0, 6.0, 21.0]
	var strip_zs := [-34.0, -18.0, -2.0, 14.0, 30.0, 42.0]
	strip_res.instance_count = strip_xs.size() * strip_zs.size()
	hous_res.instance_count = strip_res.instance_count
	var si := 0
	for sx in strip_xs:
		for sz in strip_zs:
			hous_res.set_instance_transform(si, Transform3D(Basis.IDENTITY, Vector3(sx, wall_h - 0.10, sz)))
			strip_res.set_instance_transform(si, Transform3D(Basis.IDENTITY, Vector3(sx, wall_h - 0.17, sz)))
			si += 1
	hous_mm.multimesh = hous_res
	hous_mm.material_override = mat_dark_metal
	hous_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(hous_mm)
	strip_mm.multimesh = strip_res
	strip_mm.material_override = mat_glow_white
	strip_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_geometry.add_child(strip_mm)

	for eb_pos in [Vector3(-30.5, 5.2, -42.5), Vector3(30.5, 5.2, -42.5), Vector3(-30.5, 5.2, 46.5), Vector3(30.5, 5.2, 46.5)]:
		_add_emergency_beacon(eb_pos, Color("#ef4444"))

	# 6. Coated Station Pillars (Metrô SP Blue/Red Band + Kickplates + Platform Benches + Fire Extinguishers)
	for px: float in [-18.0, 18.0]:
		for pz: float in [-16.0, 16.0]:
			_add_solid_box("MetroCol_%d_%d" % [int(px), int(pz)], Vector3(px, wall_h * 0.5, pz), Vector3(1.10, wall_h, 1.10), mat_beam)
			_add_visual_box("ColBase_%d_%d" % [int(px), int(pz)], Vector3(px, 0.22, pz), Vector3(1.18, 0.44, 1.18), mat_dark_metal)
			_add_visual_box("ColBlue_%d_%d" % [int(px), int(pz)], Vector3(px, 3.35, pz), Vector3(1.14, 0.36, 1.14), mat_sp_blue)
			_add_visual_box("ColRed_%d_%d" % [int(px), int(pz)], Vector3(px, 3.08, pz), Vector3(1.14, 0.14, 1.14), mat_sp_red)
			_add_fire_extinguisher(Vector3(px, 1.25, pz + (0.56 if pz < 0.0 else -0.56)), 0.0 if pz < 0.0 else PI)
			var bench_z: float = pz + (1.55 if pz < 0.0 else -1.55)
			_add_solid_box("MetroBench_%d_%d" % [int(px), int(pz)], Vector3(px, 0.24, bench_z), Vector3(2.40, 0.46, 0.72), mat_dark_metal)
			_add_visual_box("MetroBenchSeat_%d_%d" % [int(px), int(pz)], Vector3(px, 0.49, bench_z), Vector3(2.44, 0.06, 0.74), mat_sp_blue)
	for cz in [-26.0, 2.0, 30.0]:
		_add_solid_box("TrackSpinePier_%d" % int(cz), Vector3(0.0, wall_h * 0.5, cz), Vector3(1.10, wall_h, 1.20), mat_beam)
		_add_visual_box("PierBand_%d" % int(cz), Vector3(0.0, 3.35, cz), Vector3(1.14, 0.36, 1.24), mat_sp_blue)

	# 7. Authentic Pass-Through Metrô SP Train Car (Stainless Silver + Linha 1-Azul Stripe + Yellow Grab Poles + Blue Seats)
	var car_wall_openings := [
		{"kind": "window", "center": -9.0, "width": 1.90, "height": 1.20, "sill": 1.15},
		{"kind": "door", "center": -5.5, "width": 2.70, "height": 2.25, "sill": 0.0},
		{"kind": "window", "center": -1.8, "width": 1.90, "height": 1.20, "sill": 1.15},
		{"kind": "door", "center": 1.5, "width": 2.70, "height": 2.25, "sill": 0.0},
		{"kind": "window", "center": 5.0, "width": 1.90, "height": 1.20, "sill": 1.15},
		{"kind": "door", "center": 8.5, "width": 2.70, "height": 2.25, "sill": 0.0},
		{"kind": "window", "center": 11.8, "width": 1.80, "height": 1.20, "sill": 1.15},
	]
	var car_end_opening := [{"kind": "door", "center": -6.0, "width": 2.40, "height": 2.25, "sill": 0.0}]
	build_wall_segment_with_openings("TrainWallW", -12.0, 14.0, -7.85, 0.18, 2.80, false, 1.0, car_wall_openings, mat_train_silver)
	build_wall_segment_with_openings("TrainWallE", -12.0, 14.0, -4.15, 0.18, 2.80, false, -1.0, car_wall_openings, mat_train_silver)
	build_wall_segment_with_openings("TrainEndN", -7.94, -4.06, -11.91, 0.18, 2.80, true, 1.0, car_end_opening, mat_train_silver)
	build_wall_segment_with_openings("TrainEndS", -7.94, -4.06, 13.91, 0.18, 2.80, true, -1.0, car_end_opening, mat_train_silver)
	_add_solid_box("TrainRoof", Vector3(-6.0, 2.91, 1.0), Vector3(3.92, 0.22, 26.2), mat_train_roof)
	_add_visual_box("TrainRoofCowling", Vector3(-6.0, 3.06, 1.0), Vector3(2.85, 0.10, 25.0), mat_dark_metal)
	for seg_z in [[-11.8, -7.0], [-4.0, 0.0], [3.0, 7.0], [10.0, 13.8]]:
		var z_mid := (float(seg_z[0]) + float(seg_z[1])) * 0.5
		var z_len := float(seg_z[1]) - float(seg_z[0])
		_add_visual_box("TrainBlueW_%d" % int(z_mid * 10.0), Vector3(-7.96, 1.02, z_mid), Vector3(0.03, 0.28, z_len), mat_sp_blue)
		_add_visual_box("TrainBlueE_%d" % int(z_mid * 10.0), Vector3(-4.04, 1.02, z_mid), Vector3(0.03, 0.28, z_len), mat_sp_blue)
		# Interior longitudinal blue subway seats (tucked against walls, leaving 2.6m clear center walkway!)
		_add_visual_box("TrainSeatW_%d" % int(z_mid * 10.0), Vector3(-7.48, 0.36, z_mid), Vector3(0.42, 0.42, z_len - 0.3), mat_sp_blue)
		_add_visual_box("TrainSeatE_%d" % int(z_mid * 10.0), Vector3(-4.52, 0.36, z_mid), Vector3(0.42, 0.42, z_len - 0.3), mat_sp_blue)
	# Yellow vertical interior handrails/poles (decorative, no collider -> smooth passage!)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.028
	pole_mesh.bottom_radius = 0.028
	pole_mesh.height = 2.65
	pole_mesh.radial_segments = 8
	for pz_pole in [-8.5, -2.0, 4.8, 11.2]:
		for px_pole in [-7.18, -4.82]:
			var pmi := MeshInstance3D.new()
			pmi.mesh = pole_mesh
			pmi.material_override = mat_yellow
			pmi.position = Vector3(px_pole, 1.38, pz_pole)
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			map_geometry.add_child(pmi)

	for win_z: float in [-9.0, -1.8, 5.0, 11.8]:
		var w_w := 1.72 if win_z > 10.0 else 1.82
		_add_visual_box("TrainGlassW_%d" % int(win_z * 10.0), Vector3(-7.85, 1.75, win_z), Vector3(0.03, 1.12, w_w), mat_glass)
		_add_visual_box("TrainGlassE_%d" % int(win_z * 10.0), Vector3(-4.15, 1.75, win_z), Vector3(0.03, 1.12, w_w), mat_glass)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.22
	wheel_mesh.bottom_radius = 0.22
	wheel_mesh.height = 0.10
	wheel_mesh.radial_segments = 14
	for bz_bog: float in [-9.6, -8.0, 10.0, 11.6]:
		_add_visual_box("TrainAxle_%d" % int(bz_bog * 10.0), Vector3(-6.0, 0.18, bz_bog), Vector3(3.35, 0.16, 0.50), mat_ballast)
		for wx: float in [-7.60, -4.40]:
			var wmi := MeshInstance3D.new()
			wmi.mesh = wheel_mesh
			wmi.material_override = mat_rail
			wmi.position = Vector3(wx, 0.22, bz_bog)
			wmi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			map_geometry.add_child(wmi)
	_add_visual_box("TrainFloorMat", Vector3(-6.0, 0.022, 1.0), Vector3(3.40, 0.012, 25.4), mat_train_roof)
	_add_visual_box("TrainGlowStrip", Vector3(-6.0, 2.72, 1.0), Vector3(0.45, 0.04, 22.0), mat_glow_white)
	_add_visual_box("TrainHeadlightN", Vector3(-6.0, 1.45, -12.02), Vector3(1.8, 0.28, 0.05), mat_glow_amber)
	_add_visual_box("TrainHeadlightS", Vector3(-6.0, 1.45, 14.02), Vector3(1.8, 0.28, 0.05), mat_glow_amber)

	# 8. North Concourse: Bilheterias Bilhete Único + Totens Autoatendimento + Catracas Metálicas (amplas passagens!)
	for bx in [-22.0, 22.0]:
		_add_solid_box("TicketBooth_%d" % int(bx), Vector3(bx, 0.55, -28.0), Vector3(3.6, 1.10, 1.05), mat_beam)
		_add_visual_box("TicketTrim_%d" % int(bx), Vector3(bx, 1.12, -28.0), Vector3(3.64, 0.08, 1.08), mat_sp_blue)
		_add_visual_box("TicketGlass_%d" % int(bx), Vector3(bx, 1.95, -28.0), Vector3(3.30, 1.50, 0.08), mat_glass)
		_add_visual_box("TicketCanopy_%d" % int(bx), Vector3(bx, 2.82, -28.0), Vector3(3.75, 0.24, 1.25), mat_dark_metal)
		_add_framed_sign("SignBilheteria_%d" % int(bx), Vector3(bx, 3.25, -27.45), 0.0, Vector2(3.1, 0.72), METRO_ART + "sign_bilheteria.png", mat_dark_metal, 0.65)
		# Máquina de Recarga Bilhete Único (Azul/Branco)
		var kx: float = bx + (-3.2 if bx < 0.0 else 3.2)
		_add_solid_box("BilheteKiosk_%d" % int(bx), Vector3(kx, 0.95, -28.0), Vector3(0.85, 1.90, 0.70), mat_sp_blue)
		_add_visual_box("KioskScreen_%d" % int(bx), Vector3(kx, 1.32, -27.63), Vector3(0.56, 0.44, 0.04), mat_glow_white)

	# Catracas Metálicas (leaving 8m+ open center & side lanes so zombies/player NEVER get stuck)
	for tx_c in [-29.0, -27.5, -16.5, -15.0, 15.0, 16.5, 27.5, 29.0]:
		_add_solid_box("Catraca_%d" % int(tx_c * 10.0), Vector3(tx_c, 0.48, -22.0), Vector3(0.32, 0.96, 1.15), mat_rail)
		_add_visual_box("CatracaTop_%d" % int(tx_c * 10.0), Vector3(tx_c, 0.98, -22.0), Vector3(0.34, 0.05, 1.18), mat_sp_blue)

	# 9. Official Metrô SP Overhead Hanging Signs (Double-Sided, Rods to Ceiling) & LED Alert Boards
	_add_framed_sign("SignSaidaSe", Vector3(0.0, 4.55, -23.5), 0.0, Vector2(4.8, 1.05), METRO_ART + "sign_saida_se.png", mat_dark_metal, 0.72, true, wall_h)
	_add_framed_sign("SignTransfL3", Vector3(0.0, 4.55, 27.5), PI, Vector2(4.8, 1.05), METRO_ART + "sign_transf_l3.png", mat_dark_metal, 0.72, true, wall_h)
	_add_framed_sign("SignPlat1", Vector3(-18.0, 4.55, 2.0), PI * 0.5, Vector2(4.6, 1.00), METRO_ART + "sign_plat1_tucuruvi.png", mat_dark_metal, 0.68, true, wall_h)
	_add_framed_sign("SignPlat2", Vector3(18.0, 4.55, 2.0), -PI * 0.5, Vector2(4.6, 1.00), METRO_ART + "sign_plat2_jabaquara.png", mat_dark_metal, 0.68, true, wall_h)
	_add_framed_sign("SignFaixaAmarelaW", Vector3(-12.5, 4.55, -10.0), 0.0, Vector2(4.2, 0.92), METRO_ART + "sign_faixa_amarela.png", mat_dark_metal, 0.65, true, wall_h)
	_add_framed_sign("SignLedN", Vector3(0.0, 4.55, -14.0), 0.0, Vector2(5.2, 0.90), METRO_ART + "sign_led_alerta.png", mat_dark_metal, 1.15, true, wall_h)
	_add_framed_sign("SignLedS", Vector3(0.0, 4.55, 16.0), PI, Vector2(5.2, 0.90), METRO_ART + "sign_led_alerta.png", mat_dark_metal, 1.15, true, wall_h)

	# 10. Illuminated Metrô SP Network Maps on Walls (Backlit Frames, Clear of Windows & Wallbuys)
	_add_framed_sign("MapSP_West1", Vector3(-31.50, 2.35, 12.0), PI * 0.5, Vector2(3.8, 1.95), METRO_ART + "mapa_rede_metro_sp.png", mat_dark_metal, 0.65)
	_add_framed_sign("MapSP_East1", Vector3(31.50, 2.35, -8.0), -PI * 0.5, Vector2(3.8, 1.95), METRO_ART + "mapa_rede_metro_sp.png", mat_dark_metal, 0.65)
	_add_framed_sign("MapSP_North", Vector3(-11.0, 2.40, -43.48), 0.0, Vector2(4.0, 2.05), METRO_ART + "mapa_rede_metro_sp.png", mat_dark_metal, 0.65)
	_add_framed_sign("MapSP_South", Vector3(11.0, 2.40, 47.48), PI, Vector2(4.0, 2.05), METRO_ART + "mapa_rede_metro_sp.png", mat_dark_metal, 0.65)

	# 11. 8 Brazilian MUPIs & Posters + Hero VIBE JAM DEZEMBRO 2026 Backlit Lightboxes
	var wall_posters := [
		["PosterBU", Vector3(-31.50, 2.25, -24.0), PI * 0.5, "poster_bilhete_unico.png"],
		["PosterVao", Vector3(-31.50, 2.25, -6.0), PI * 0.5, "poster_vao_trem.png"],
		["PosterDC", Vector3(-31.50, 2.25, 28.0), PI * 0.5, "poster_defesa_civil.png"],
		["PosterTriagem", Vector3(31.50, 2.25, -24.0), -PI * 0.5, "poster_triagem.png"],
		["PosterCafe", Vector3(31.50, 2.25, 8.0), -PI * 0.5, "poster_cafe_pao.png"],
		["PosterVirada", Vector3(31.50, 2.25, 28.0), -PI * 0.5, "poster_virada_sp.png"],
		["PosterBairro", Vector3(14.0, 2.25, -43.48), 0.0, "poster_mapa_bairro.png"],
		["PosterQuar", Vector3(-14.0, 2.25, 47.48), PI, "poster_quarentena.png"],
	]
	for wp in wall_posters:
		_add_framed_sign(str(wp[0]), wp[1], float(wp[2]), Vector2(1.45, 2.15), METRO_ART + str(wp[3]), mat_dark_metal, 0.55)

	# Hero VIBE JAM DEZEMBRO 2026 MUPI Billboards (high-visibility backlit frames on both platforms + concourse)
	_add_framed_sign("VibeJamBillboardW", Vector3(-31.48, 2.35, -14.5), PI * 0.5, Vector2(3.60, 2.40), METRO_ART + "poster_vibejam.png", mat_dark_metal, 0.85)
	_add_framed_sign("VibeJamBillboardE", Vector3(31.48, 2.35, 16.5), -PI * 0.5, Vector2(3.60, 2.40), METRO_ART + "poster_vibejam.png", mat_dark_metal, 0.85)
	_add_framed_sign("VibeJamBillboardN", Vector3(0.0, 2.45, -43.46), 0.0, Vector2(3.80, 2.52), METRO_ART + "poster_vibejam.png", mat_dark_metal, 0.90)

	# 11B. Authentic São Paulo Metrô Platform Screen Doors (PSD), Tunnel Line Stripe & Green Platform Bins
	var mat_psd_glass := StandardMaterial3D.new()
	mat_psd_glass.albedo_color = Color(0.70, 0.86, 0.96, 0.28)
	mat_psd_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_psd_glass.roughness = 0.12
	mat_psd_glass.metallic = 0.25
	var mat_psd_orange := StandardMaterial3D.new()
	mat_psd_orange.albedo_color = Color("#f97316")
	mat_psd_orange.roughness = 0.35
	var mat_sp_green := StandardMaterial3D.new()
	mat_sp_green.albedo_color = Color("#16a34a")
	mat_sp_green.roughness = 0.38
	var mat_bin_green := StandardMaterial3D.new()
	mat_bin_green.albedo_color = Color("#15803d")
	mat_bin_green.roughness = 0.42
	# Platform Screen Door fascia & glass partitions along West platform edge (aligned with open train boarding doors at z=-7, 1, 9)
	_add_visual_box("PSD_HeaderW", Vector3(-10.65, 2.74, 1.0), Vector3(0.18, 0.30, 26.8), mat_psd_orange)
	_add_visual_box("PSD_HeaderTrimW", Vector3(-10.65, 2.52, 1.0), Vector3(0.20, 0.14, 26.8), mat_dark_metal)
	for psd_z in [-10.8, -3.0, 5.0, 12.8]:
		_add_solid_box("PSD_GlassW_%d" % int(psd_z * 10.0), Vector3(-10.65, 1.24, psd_z), Vector3(0.10, 2.42, 3.60), mat_psd_glass)
		_add_visual_box("PSD_PostL_%d" % int(psd_z * 10.0), Vector3(-10.65, 1.24, psd_z - 1.82), Vector3(0.16, 2.48, 0.14), mat_dark_metal)
		_add_visual_box("PSD_PostR_%d" % int(psd_z * 10.0), Vector3(-10.65, 1.24, psd_z + 1.82), Vector3(0.16, 2.48, 0.14), mat_dark_metal)
	# Yellow/black hazard boarding threshold strips at the 3 open PSD boarding doors
	for b_z in [-7.0, 1.0, 9.0]:
		_add_visual_box("PSD_BoardStrip_%d" % int(b_z), Vector3(-10.95, 0.022, b_z), Vector3(0.65, 0.012, 3.20), mat_yellow)
	# Iconic Metrô SP horizontal green/blue line identification stripes along both side walls
	_add_visual_box("MetroStripeW_Green", Vector3(-31.56, 1.15, 2.0), Vector3(0.05, 0.24, 88.0), mat_sp_green)
	_add_visual_box("MetroStripeE_Blue", Vector3(31.56, 1.15, 2.0), Vector3(0.05, 0.24, 88.0), mat_sp_blue)
	# Green post-mounted São Paulo Metrô trash bins along both platform walls
	for bin_z in [-18.0, 2.0, 20.0]:
		for side_x in [-30.85, 30.85]:
			_add_visual_box("MetroBinPost_%d_%d" % [int(side_x), int(bin_z)], Vector3(side_x, 0.50, bin_z), Vector3(0.08, 1.00, 0.08), mat_dark_metal)
			_add_visual_box("MetroBinBody_%d_%d" % [int(side_x), int(bin_z)], Vector3(side_x + (0.14 if side_x < 0.0 else -0.14), 0.78, bin_z), Vector3(0.32, 0.56, 0.36), mat_bin_green)

	# 12. Urban Chaos Props (No-collision Safety Cones + Floor/Wall Decals)
	for cpos in [
		Vector3(-12.2, 0.0, -22.0), Vector3(12.2, 0.0, -22.0),
		Vector3(-11.4, 0.0, -12.5), Vector3(-11.4, 0.0, 14.5),
		Vector3(11.4, 0.0, -4.0), Vector3(11.4, 0.0, 12.0),
	]:
		_add_safety_cone(cpos)

	_scatter_window_decals("metro")
	for crk in [Vector3(-22.0, 0.022, -4.0), Vector3(22.0, 0.022, 6.0), Vector3(-16.0, 0.022, 24.0), Vector3(16.0, 0.022, -18.0)]:
		_add_floor_decal("res://assets/maps/shared_decals/decal_crack.png", crk, Vector2(3.2, 3.2), crk.x * 0.3, 0.72)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(-31.54, 1.8, 36.0), Vector2(3.2, 1.6), PI * 0.5, 0.85)
	_add_wall_decal("res://assets/maps/shared_decals/decal_graffiti_br.png", Vector3(31.54, 1.8, -34.0), Vector2(3.2, 1.6), -PI * 0.5, 0.85)

	# 13. 6 Balanced Station OmniLight3Ds (<= 7 WebGL2 budget, cool platform + warm train contrast)
	var lights := [
		[Vector3(-10.0, 4.7, -34.0), Color("#d8f0ff"), 4.6, 48.0],
		[Vector3(12.0, 4.7, 34.0), Color("#d8f0ff"), 4.2, 46.0],
		[Vector3(-22.0, 4.7, 2.0), Color("#eef6ff"), 4.2, 44.0],
		[Vector3(22.0, 4.7, 2.0), Color("#eef6ff"), 4.2, 44.0],
		[Vector3(-6.0, 4.5, 1.0), Color("#ffe4a8"), 3.8, 38.0],
		[Vector3(6.0, 4.6, 2.0), Color("#d6ecff"), 3.8, 38.0],
	]
	for lc in lights:
		var l := OmniLight3D.new()
		l.position = lc[0]
		l.light_color = lc[1]
		l.light_energy = float(lc[2])
		l.omni_range = float(lc[3])
		l.shadow_enabled = false
		map_geometry.add_child(l)

	# 14. AAA Tactical Systems: Explosive Barrels, Sentry Turret Pad, Gunsmith Workbench & Reflective Puddles
	_spawn_explosive_barrels([
		Vector3(18.0, 0.0, -14.0), Vector3(18.0, 0.0, 14.0),
		Vector3(-18.0, 0.0, -14.0), Vector3(-18.0, 0.0, 14.0),
		Vector3(-8.0, 0.0, -32.0), Vector3(8.0, 0.0, 32.0),
	])
	_setup_sentry_turret_pad(Vector3(16.0, 0.0, 2.0), PI * 0.5)
	_spawn_duskline_workbench(Vector3(28.0, 0.0, 26.0), -PI * 0.5)
	_spawn_water_puddles([
		[18.0, -6.0, 2.1, 1.5, 0.3], [19.0, 10.0, 1.9, 1.4, 1.2],
		[-18.0, -6.0, 2.2, 1.6, 0.7], [-19.0, 10.0, 2.0, 1.5, 2.2],
		[0.0, -28.0, 2.6, 1.8, 0.5], [0.0, 28.0, 2.6, 1.8, 1.9],
	])

func _add_visual_box(box_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	map_geometry.add_child(mi)
	return mi
