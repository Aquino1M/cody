extends Node

# Lightweight 3D Preview Studio for Loja & Caixas:
# Renders real 3D weapons (with active skins/GLBs) and 3D Crates using ONE single shared
# offscreen SubViewport (cached into ImageTextures so grids stay 60 FPS in WebGL2/browsers),
# plus provides live rotating/draggable 3D showcase viewports for active selections & winners.

const FPS_SCRIPT := preload("res://scripts/fps_player.gd")
const MAX_CACHE_ENTRIES := 84

var _cache: Dictionary = {} # key -> ImageTexture
var _cache_order: Array[String] = []
var _pending_subs: Dictionary = {} # key -> Array[WeakRef]
var _queue: Array[Dictionary] = [] # [{key, kind, weapon_id, skin_id, crate_cfg}]
var _baking: bool = false

var _vp: SubViewport = null
var _stage: Node3D = null
var _holder_pivot: Node3D = null
var _cam: Camera3D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Lazy-init offscreen studio on first thumbnail request so boot creates ZERO SubViewports!

func _exit_tree() -> void:
	_queue.clear()
	_pending_subs.clear()
	_cache.clear()
	_cache_order.clear()
	if is_instance_valid(_holder_pivot):
		for c in _holder_pivot.get_children():
			_holder_pivot.remove_child(c)
			c.free()
	if is_instance_valid(_vp):
		_vp.queue_free()
		_vp = null

func _ensure_studio() -> void:
	if _vp != null:
		return
	var is_web := OS.has_feature("web")
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = Vector2i(256, 160)
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.positional_shadow_atlas_size = 0
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	_stage = Node3D.new()
	_vp.add_child(_stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	if not is_web:
		var studio_sky := Sky.new()
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color("#475569")
		psky.sky_horizon_color = Color("#1e293b")
		psky.ground_bottom_color = Color("#0f172a")
		psky.ground_horizon_color = Color("#1e293b")
		studio_sky.sky_material = psky
		env.sky = studio_sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cbd5e1")
	env.ambient_light_energy = 1.05 if is_web else 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)

	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-32.0, 42.0, 0.0)
	key_l.light_energy = 1.45 if is_web else 1.25
	key_l.light_color = Color("#fff6e6")
	_stage.add_child(key_l)

	var rim_l := DirectionalLight3D.new()
	rim_l.rotation_degrees = Vector3(24.0, -142.0, 0.0)
	rim_l.light_energy = 1.65 if is_web else 1.85
	rim_l.light_color = Color("#bae6fd")
	_stage.add_child(rim_l)

	if not is_web:
		var fill_l := DirectionalLight3D.new()
		fill_l.rotation_degrees = Vector3(12.0, 14.0, 0.0)
		fill_l.light_energy = 0.78
		fill_l.light_color = Color("#cbd5e1")
		_stage.add_child(fill_l)

		var kicker_l := DirectionalLight3D.new()
		kicker_l.rotation_degrees = Vector3(-62.0, -148.0, 0.0)
		kicker_l.light_energy = 0.85
		kicker_l.light_color = Color("#e2e8f0")
		_stage.add_child(kicker_l)

	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 34.0
	_cam.near = 0.05
	_cam.position = Vector3(0.0, 0.06, 1.42)
	_stage.add_child(_cam)

	_holder_pivot = Node3D.new()
	_stage.add_child(_holder_pivot)

func is_baking() -> bool:
	return _baking or not _queue.is_empty()

func bind_weapon_3d(tr: TextureRect, weapon_id: String, skin_id: String) -> void:
	if not is_instance_valid(tr):
		return
	var wid := weapon_id if GameData.WEAPONS.has(weapon_id) else "ak47"
	var sid := skin_id if GameData.WEAPON_SKINS.has(skin_id) else "standard"
	var key := "w|%s|%s" % [wid, sid]
	if _cache.has(key):
		tr.texture = _cache[key]
		return
	if OS.has_feature("web"):
		# On WebGL2, avoid synchronous SubViewport glReadPixels stalls when opening Market / Battle Pass
		var icon_p := str(GameData.WEAPONS.get(wid, {}).get("icon", ""))
		if icon_p != "" and ResourceLoader.exists(icon_p):
			var tex := ResourceLoader.load(icon_p) as Texture2D
			if tex != null:
				_cache[key] = tex
				tr.texture = tex
				return
	_enqueue({"key": key, "kind": "weapon", "weapon_id": wid, "skin_id": sid}, tr)

func bind_crate_3d(tr: TextureRect, crate_cfg: Dictionary) -> void:
	if not is_instance_valid(tr):
		return
	var cid := str(crate_cfg.get("id", "anime"))
	var key := "c|%s" % cid
	if _cache.has(key):
		tr.texture = _cache[key]
		return
	_enqueue({"key": key, "kind": "crate", "crate_cfg": crate_cfg}, tr)

func _enqueue(job: Dictionary, tr: TextureRect) -> void:
	var key := str(job["key"])
	if not _pending_subs.has(key):
		_pending_subs[key] = []
		_queue.append(job)
	(_pending_subs[key] as Array).append(weakref(tr))
	if not _baking:
		_process_queue()

func _process_queue() -> void:
	_baking = true
	_ensure_studio()
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var key := str(job["key"])
		for c in _holder_pivot.get_children():
			if c is Node3D:
				(c as Node3D).visible = false
			c.queue_free()

		var model := Node3D.new()
		if str(job["kind"]) == "crate":
			populate_crate_node(model, job["crate_cfg"])
			_holder_pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(-34.0), 0.0)
			_cam.position = Vector3(0.0, 0.05, 1.32)
		else:
			populate_weapon_node(model, str(job["weapon_id"]), str(job["skin_id"]), 1.04)
			_holder_pivot.rotation = Vector3(deg_to_rad(7.0), deg_to_rad(-50.0), deg_to_rad(3.0))
			_cam.position = Vector3(0.0, 0.02, 1.56)
		_holder_pivot.add_child(model)

		var tex: ImageTexture = null
		if DisplayServer.get_name() == "headless":
			var ph := Image.create(64, 40, false, Image.FORMAT_RGBA8)
			ph.fill(Color(0.2, 0.25, 0.35, 1.0))
			tex = ImageTexture.create_from_image(ph)
		else:
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var img := _vp.get_texture().get_image()
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)

		if tex != null:
			_cache[key] = tex
			_cache_order.append(key)
			while _cache_order.size() > MAX_CACHE_ENTRIES:
				var oldest: String = str(_cache_order.pop_front())
				_cache.erase(oldest)
			var subs: Array = _pending_subs.get(key, [])
			for wr in subs:
				var node = (wr as WeakRef).get_ref()
				if node is TextureRect and is_instance_valid(node):
					(node as TextureRect).texture = tex
		_pending_subs.erase(key)
		if OS.has_feature("web") and not _queue.is_empty():
			await get_tree().process_frame
	if is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_baking = false

# Shared 3D Weapon Mesh + PBR Skin Builder (used by Thumbnailer, Crate Showcase, and WeaponInspector3D)
static func populate_weapon_node(holder: Node3D, weapon_id: String, skin_id: String, target_len: float = 1.15) -> void:
	var w: Dictionary = GameData.WEAPONS.get(weapon_id, GameData.WEAPONS["ak47"])
	var sk := GameData.get_skin_bonuses(skin_id)
	var use_skin_glb := str(sk["glb"]) != "" and str(sk["family"]) == str(w["skin_family"])
	var model_path := str(sk["glb"]) if use_skin_glb else str(w["model"])
	var res = ResourceLoader.load(model_path) if ResourceLoader.exists(model_path) else null
	if res is PackedScene:
		holder.add_child((res as PackedScene).instantiate())
	elif res is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = res
		holder.add_child(mi)

	var rot_y := GameData.skin_rot_y(weapon_id, skin_id if use_skin_glb else "standard")
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(holder, meshes)
	if meshes.is_empty():
		return

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for m in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if FPS_SCRIPT.is_decor_mesh_name(m.name):
			m.visible = false
			continue
		if m.mesh == null:
			continue
		var rel_xform := _rel_transform_to(m, holder)
		var bb := m.mesh.get_aabb()
		for i in 8:
			var pt := rel_xform * bb.get_endpoint(i)
			min_v = min_v.min(pt)
			max_v = max_v.max(pt)
	var sz := max_v - min_v
	if not is_finite(sz.x) or sz.length() < 0.001:
		return
	var scale_f := target_len / maxf(maxf(sz.x, sz.z), maxf(sz.y * 1.62, 0.05))
	var center := (min_v + max_v) * 0.5
	holder.rotation.y = rot_y
	holder.scale = Vector3.ONE * scale_f
	holder.position = -(Basis(Vector3.UP, rot_y) * (center * scale_f))

	var ext_pbr_tex := str(w.get("pbr_tex", ""))
	if ext_pbr_tex != "" and ResourceLoader.exists(ext_pbr_tex):
		var pmat := StandardMaterial3D.new()
		pmat.albedo_texture = ResourceLoader.load(ext_pbr_tex) as Texture2D
		pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pmat.roughness = 0.85
		pmat.metallic = 0.88
		var ext_arm := str(w.get("pbr_arm", ""))
		if ext_arm != "" and ResourceLoader.exists(ext_arm):
			var arm_t := ResourceLoader.load(ext_arm) as Texture2D
			if arm_t:
				pmat.ao_enabled = true
				pmat.ao_texture = arm_t
				pmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				pmat.ao_light_affect = 0.65
				pmat.roughness_texture = arm_t
				pmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				pmat.metallic_texture = arm_t
				pmat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		var ext_nrm := str(w.get("pbr_norm", ""))
		if ext_nrm != "" and ResourceLoader.exists(ext_nrm):
			var nrm_t := ResourceLoader.load(ext_nrm) as Texture2D
			if nrm_t:
				pmat.normal_enabled = true
				pmat.normal_texture = nrm_t
				pmat.normal_scale = 0.95
		var smat: StandardMaterial3D = null
		if skin_id != "standard":
			smat = pmat.duplicate() as StandardMaterial3D
			var st_path := str(sk.get("tex", ""))
			var st_tex: Texture2D = ResourceLoader.load(st_path) as Texture2D if (st_path != "" and ResourceLoader.exists(st_path)) else null
			var rar := str(sk.get("rarity", "COMUM"))
			var is_mythic := (rar == "MÍTICA")
			var is_legendary := (rar == "LENDÁRIA")
			var is_epic := (rar == "ÉPICA")
			var is_gold := (skin_id == "gold")
			if st_tex != null:
				smat.albedo_texture = st_tex
				smat.albedo_color = Color.WHITE
				smat.uv1_triplanar = true
				smat.uv1_scale = Vector3(1.65, 1.65, 1.65)
			else:
				smat.albedo_color = Color(str(sk.get("color", "#778995")))
			smat.metallic = 0.96 if is_gold else (0.78 if (is_mythic or is_legendary) else (0.62 if is_epic else 0.38))
			smat.roughness = 0.24 if is_gold else (0.30 if (is_mythic or is_legendary) else (0.42 if is_epic else 0.58))
			if str(sk.get("emissive", "")) != "":
				smat.emission_enabled = true
				if st_tex != null and (is_legendary or is_mythic or is_epic):
					smat.emission_texture = st_tex
					smat.emission = Color.WHITE.lerp(Color(str(sk["emissive"])), 0.35)
				else:
					smat.emission = Color(str(sk["emissive"]))
				smat.emission_energy_multiplier = 0.42 if is_mythic else (0.24 if is_legendary else (0.12 if is_epic else 0.06))
		for m in meshes:
			var mname := m.name.to_lower()
			if mname == "sight_holo" or mname == "holo_glass" or mname == "magnifier" or mname == "mag_lens":
				m.visible = false
				continue
			if not m.visible or m.mesh == null:
				continue
			var is_hw := ("sight_" in mname) or ("bolt" in mname) or ("charging" in mname) or ("trigger" in mname) or ("selector" in mname) or ("mag" in mname) or ("shell" in mname)
			for s in m.mesh.get_surface_count():
				var orig := m.mesh.surface_get_material(s)
				var oname := str(orig.resource_name).to_lower() if orig else ""
				if ("glass" in oname) or ("lens" in oname):
					continue
				var is_accent := is_hw or ("black" in oname) or ("rubber" in oname) or ("grip" in oname) or ("optic" in oname) or ("steel" in oname) or ("brass" in oname) or ("red" in oname)
				m.set_surface_override_material(s, pmat if (smat == null or is_accent) else smat)
		return
	if use_skin_glb or (skin_id == "standard" and model_path.ends_with(".glb")):
		return
	var skin_tex: Texture2D = ResourceLoader.load(str(sk["tex"])) as Texture2D if (str(sk["tex"]) != "" and ResourceLoader.exists(str(sk["tex"]))) else null
	var skin_col := Color(str(sk["color"]))
	for mi_idx in meshes.size():
		var m := meshes[mi_idx]
		if not m.visible or m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var orig := m.mesh.surface_get_material(s)
			var orig_name := str(orig.resource_name).to_lower() if orig else ""
			var mat := StandardMaterial3D.new()
			if skin_id != "standard":
				var rar := str(sk.get("rarity", "COMUM"))
				var is_mythic := (rar == "MÍTICA")
				var is_legendary := (rar == "LENDÁRIA")
				var is_epic := (rar == "ÉPICA")
				var is_gold := (skin_id == "gold")
				var is_wood_or_grip := ("wood" in orig_name) or ("brown" in orig_name) or ("grip" in orig_name) or ("rubber" in orig_name) or ("optic" in orig_name) or ("scope" in orig_name) or ("rail" in orig_name)
				if s == 0 or not is_wood_or_grip:
					var primary := (s == 0)
					if skin_tex:
						mat.albedo_texture = skin_tex
						mat.albedo_color = Color.WHITE if primary else Color.WHITE.lerp(skin_col, 0.22)
						mat.uv1_triplanar = true
						mat.uv1_scale = Vector3(1.85, 1.85, 1.85)
					elif orig is StandardMaterial3D and not primary:
						mat.albedo_color = skin_col.lerp((orig as StandardMaterial3D).albedo_color, 0.18)
					else:
						mat.albedo_color = skin_col if primary else skin_col.darkened(0.08)
					mat.metallic = 0.92 if is_gold else (0.82 if (is_mythic or is_legendary) else (0.62 if is_epic else 0.45))
					mat.roughness = 0.14 if is_gold else (0.18 if (is_mythic or is_legendary) else (0.26 if is_epic else 0.36))
					if (is_legendary or is_mythic) and not OS.has_feature("web"):
						mat.clearcoat_enabled = true
						mat.clearcoat = 0.85
						mat.clearcoat_roughness = 0.14
					if str(sk["emissive"]) != "":
						mat.emission_enabled = true
						if skin_tex != null and (is_legendary or is_mythic or is_epic):
							mat.emission_texture = skin_tex
							mat.emission = Color.WHITE.lerp(Color(str(sk["emissive"])), 0.35)
						else:
							mat.emission = Color(str(sk["emissive"]))
						mat.emission_energy_multiplier = 0.48 if is_mythic else (0.28 if is_legendary else (0.14 if is_epic else 0.08))
				else:
					if orig is StandardMaterial3D:
						var std_w := orig as StandardMaterial3D
						mat.albedo_color = std_w.albedo_color
						mat.albedo_texture = std_w.albedo_texture
					else:
						mat.albedo_color = Color("#2d3748")
					mat.metallic = 0.10
					mat.roughness = 0.64
			else:
				if orig is StandardMaterial3D:
					var std := orig as StandardMaterial3D
					mat.albedo_color = std.albedo_color
					mat.albedo_texture = std.albedo_texture
				else:
					mat.albedo_color = Color("#2d3748")
				mat.metallic = 0.50
				mat.roughness = 0.42
			m.set_surface_override_material(s, mat)

static func _rel_transform_to(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform

static func _add_crate_part(holder: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	return mi

static func populate_crate_node(holder: Node3D, crate_cfg: Dictionary) -> void:
	var cid := str(crate_cfg.get("id", "anime"))
	var base_col: Color = crate_cfg.get("body_color", Color("#2e184f"))
	var acc_col: Color = crate_cfg.get("accent_color", Color("#a855f7"))
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = base_col
	body_mat.metallic = 0.38
	body_mat.roughness = 0.48
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = base_col.lightened(0.16)
	lid_mat.metallic = 0.45
	lid_mat.roughness = 0.40
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#181e29")
	trim_mat.metallic = 0.78
	trim_mat.roughness = 0.28
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#D97706") if cid == "lionheart" else Color("#94A3B8")
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.24
	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = acc_col
	neon_mat.emission_enabled = true
	neon_mat.emission = acc_col
	neon_mat.emission_energy_multiplier = 1.5

	var add_box := func(sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
		var bm := BoxMesh.new()
		bm.size = sz
		_add_crate_part(holder, bm, mat, pos, rot_deg)

	var add_cyl := func(r: float, h: float, segs: int, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = segs
		_add_crate_part(holder, cm, mat, pos, rot_deg)

	match cid:
		"anime":
			# Sleek cyber polymer tech-capsule with glowing OLED visor + side fin antennas
			add_box.call(Vector3(0.76, 0.28, 0.44), Vector3(0.0, -0.06, 0.0), body_mat)
			add_box.call(Vector3(0.70, 0.12, 0.40), Vector3(0.0, 0.14, 0.0), lid_mat)
			add_box.call(Vector3(0.56, 0.08, 0.04), Vector3(0.0, 0.03, 0.23), neon_mat)
			add_box.call(Vector3(0.18, 0.04, 0.22), Vector3(0.0, 0.21, 0.0), neon_mat)
			add_box.call(Vector3(0.05, 0.36, 0.18), Vector3(-0.39, 0.06, 0.0), trim_mat, Vector3(0.0, 0.0, 14.0))
			add_box.call(Vector3(0.05, 0.36, 0.18), Vector3(0.39, 0.06, 0.0), trim_mat, Vector3(0.0, 0.0, -14.0))
		"viridiana":
			# Biohazard cryo-containment locker with pressurized emerald cylinders on both ends
			var cryo_mat := StandardMaterial3D.new()
			cryo_mat.albedo_color = Color("#16A34A")
			cryo_mat.metallic = 0.28
			cryo_mat.roughness = 0.25
			cryo_mat.emission_enabled = true
			cryo_mat.emission = Color("#22C55E")
			cryo_mat.emission_energy_multiplier = 0.65
			add_box.call(Vector3(0.64, 0.36, 0.46), Vector3(0.0, 0.0, 0.0), body_mat)
			add_box.call(Vector3(0.66, 0.09, 0.48), Vector3(0.0, 0.21, 0.0), trim_mat)
			add_cyl.call(0.10, 0.44, 12, Vector3(-0.36, 0.02, 0.0), cryo_mat, Vector3(90.0, 0.0, 0.0))
			add_cyl.call(0.10, 0.44, 12, Vector3(0.36, 0.02, 0.0), cryo_mat, Vector3(90.0, 0.0, 0.0))
			add_cyl.call(0.115, 0.08, 12, Vector3(-0.36, 0.02, 0.0), trim_mat, Vector3(90.0, 0.0, 0.0))
			add_cyl.call(0.115, 0.08, 12, Vector3(0.36, 0.02, 0.0), trim_mat, Vector3(90.0, 0.0, 0.0))
			add_box.call(Vector3(0.24, 0.10, 0.04), Vector3(0.0, 0.05, 0.24), cryo_mat)
		"nebula":
			# Faceted cosmic octagonal vault + floating crystal prism core on lid
			add_cyl.call(0.38, 0.34, 6, Vector3(0.0, -0.04, 0.0), body_mat, Vector3(0.0, 30.0, 0.0))
			add_cyl.call(0.35, 0.11, 6, Vector3(0.0, 0.18, 0.0), lid_mat, Vector3(0.0, 30.0, 0.0))
			add_cyl.call(0.40, 0.05, 6, Vector3(0.0, 0.11, 0.0), neon_mat, Vector3(0.0, 30.0, 0.0))
			var pm := PrismMesh.new()
			pm.size = Vector3(0.18, 0.24, 0.18)
			_add_crate_part(holder, pm, neon_mat, Vector3(0.0, 0.28, 0.0), Vector3(15.0, 45.0, 0.0))
		"finish_line":
			# Low aerodynamic carbon motorsport speed-trunk with rear wing & twin louver vents
			add_box.call(Vector3(0.84, 0.22, 0.50), Vector3(0.0, -0.07, 0.0), body_mat)
			add_box.call(Vector3(0.80, 0.09, 0.44), Vector3(0.0, 0.08, 0.02), lid_mat)
			add_box.call(Vector3(0.86, 0.04, 0.13), Vector3(0.0, 0.24, -0.18), trim_mat, Vector3(-16.0, 0.0, 0.0))
			add_box.call(Vector3(0.05, 0.18, 0.06), Vector3(-0.28, 0.14, -0.18), neon_mat)
			add_box.call(Vector3(0.05, 0.18, 0.06), Vector3(0.28, 0.14, -0.18), neon_mat)
			add_box.call(Vector3(0.12, 0.10, 0.48), Vector3(-0.14, 0.09, 0.02), neon_mat)
			add_box.call(Vector3(0.12, 0.10, 0.48), Vector3(0.14, 0.09, 0.02), neon_mat)
		"apex":
			# Heavy spec-ops military pelicase with bumper guards, dual latches & top carry handle
			add_box.call(Vector3(0.78, 0.30, 0.48), Vector3(0.0, -0.05, 0.0), body_mat)
			add_box.call(Vector3(0.80, 0.12, 0.50), Vector3(0.0, 0.16, 0.0), lid_mat)
			for cx in [-0.36, 0.36]:
				add_box.call(Vector3(0.10, 0.45, 0.53), Vector3(cx, 0.04, 0.0), trim_mat)
			add_box.call(Vector3(0.10, 0.16, 0.06), Vector3(-0.16, 0.08, 0.26), neon_mat)
			add_box.call(Vector3(0.10, 0.16, 0.06), Vector3(0.16, 0.08, 0.26), neon_mat)
			add_box.call(Vector3(0.32, 0.06, 0.08), Vector3(0.0, 0.25, 0.0), gold_mat)
		"lionheart":
			# Ornate crimson & gilded war-chest with vaulted cylindrical barrel lid & royal crest
			add_box.call(Vector3(0.76, 0.28, 0.44), Vector3(0.0, -0.08, 0.0), body_mat)
			add_cyl.call(0.22, 0.74, 10, Vector3(0.0, 0.08, 0.0), lid_mat, Vector3(0.0, 0.0, 90.0))
			add_cyl.call(0.235, 0.07, 10, Vector3(-0.24, 0.08, 0.0), gold_mat, Vector3(0.0, 0.0, 90.0))
			add_cyl.call(0.235, 0.07, 10, Vector3(0.24, 0.08, 0.0), gold_mat, Vector3(0.0, 0.0, 90.0))
			add_box.call(Vector3(0.16, 0.18, 0.06), Vector3(0.0, 0.05, 0.24), gold_mat, Vector3(0.0, 0.0, 45.0))
			add_box.call(Vector3(0.09, 0.09, 0.075), Vector3(0.0, 0.05, 0.24), neon_mat, Vector3(0.0, 0.0, 45.0))
		_:
			add_box.call(Vector3(0.74, 0.30, 0.46), Vector3(0.0, -0.05, 0.0), body_mat)
			add_box.call(Vector3(0.76, 0.12, 0.48), Vector3(0.0, 0.16, 0.0), lid_mat)
			add_box.call(Vector3(0.06, 0.44, 0.50), Vector3(-0.24, 0.04, 0.0), trim_mat)
			add_box.call(Vector3(0.06, 0.44, 0.50), Vector3(0.24, 0.04, 0.0), trim_mat)
			add_box.call(Vector3(0.08, 0.14, 0.06), Vector3(0.0, 0.08, 0.245), neon_mat)

# Creates ONE interactive rotating + draggable live 3D showcase box (Crate or Skinned Weapon)
static func make_live_showcase(min_size: Vector2, weapon_id: String, skin_id: String, crate_cfg: Dictionary = {}, show_weapon: bool = true) -> SubViewportContainer:
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = min_size
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(vp)

	var st := Node3D.new()
	vp.add_child(st)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cbd5e1")
	env.ambient_light_energy = 0.96
	var we := WorldEnvironment.new()
	we.environment = env
	st.add_child(we)

	var l1 := DirectionalLight3D.new()
	l1.rotation_degrees = Vector3(-36.0, 35.0, 0.0)
	l1.light_energy = 1.85
	st.add_child(l1)
	var l2 := DirectionalLight3D.new()
	l2.rotation_degrees = Vector3(20.0, -145.0, 0.0)
	l2.light_energy = 0.85
	l2.light_color = Color("#bae6fd")
	st.add_child(l2)

	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 36.0
	cam.near = 0.04
	cam.position = Vector3(0.0, 0.05, 1.38 if show_weapon else 1.24)
	st.add_child(cam)

	var pivot := Node3D.new()
	st.add_child(pivot)
	var model := Node3D.new()
	if show_weapon:
		populate_weapon_node(model, weapon_id, skin_id, 1.10)
		pivot.rotation = Vector3(deg_to_rad(8.0), deg_to_rad(-40.0), 0.0)
	else:
		populate_crate_node(model, crate_cfg)
		pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(-34.0), 0.0)
	pivot.add_child(model)

	# Lightweight mouse drag + gentle auto-rotate script helper stored in meta & timer
	var t := Timer.new()
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.wait_time = 0.033
	t.autostart = true
	pivot.add_child(t)
	var state := {"drag": false}
	svc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			state["drag"] = ev.pressed
		elif ev is InputEventMouseMotion and bool(state["drag"]):
			pivot.rotate_y((ev as InputEventMouseMotion).relative.x * 0.014)
	)
	t.timeout.connect(func():
		if not is_instance_valid(svc) or not is_instance_valid(pivot):
			return
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			state["drag"] = false
		if not svc.is_visible_in_tree():
			return
		if not bool(state["drag"]):
			pivot.rotate_y(0.018)
	)
	return svc

static func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes(c, out)
