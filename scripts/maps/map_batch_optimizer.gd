class_name MapBatchOptimizer
extends RefCounted

## Spatial Chunking + Material Batching for WebGL2 FPS performance.
## Splits static map geometry into 16m x 16m XZ spatial chunks grouped by Material
## so Frustum Culling discards everything behind the player (even large floors/walls),
## enforces CULL_BACK on opaque materials, and bakes box-projected UV0 on Web.

const CHUNK_SIZE := 16.0
const MAX_BATCH_VERTS := 24000

static func optimize_static_map(root: Node3D, is_web: bool) -> Dictionary:
	if not is_instance_valid(root):
		return {"merged": 0, "batches": 0, "chunks": 0}
	var chunk_buckets: Dictionary = {} # "matId_cx_cz" -> { "mat": Material, "cx": int, "cz": int, "st": SurfaceTool, "verts": int, "batches": int }
	var mat_clones: Dictionary = {} # orig_mat -> optimized_mat
	var candidates: Array[MeshInstance3D] = []
	_collect_static_meshes(root, candidates)

	var merged_count := 0
	var batch_count := 0
	var chunk_keys_seen: Dictionary = {}

	for mi in candidates:
		if not is_instance_valid(mi) or not mi.visible or mi.mesh == null:
			continue
		if mi.visibility_range_end > 0.0:
			continue
		var xf := _relative_transform(root, mi)
		var nxf := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat == null:
				continue
			var eff_mat := mat
			var bake_box_uv := false
			var uvs := Vector3.ONE
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				uvs = bm.uv1_scale
				var needs_clone := false
				var arrays := mi.mesh.surface_get_arrays(s)
				var has_uv := arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null
				if is_web and bm.uv1_triplanar and not has_uv:
					bake_box_uv = true
					needs_clone = true
				elif is_web and (bm.clearcoat_enabled or bm.rim_enabled or bm.subsurf_scatter_enabled):
					needs_clone = true
				if bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and bm.cull_mode != BaseMaterial3D.CULL_BACK:
					bm.cull_mode = BaseMaterial3D.CULL_BACK
				if needs_clone:
					if not mat_clones.has(mat):
						var cm := bm.duplicate() as BaseMaterial3D
						if bake_box_uv:
							cm.uv1_triplanar = false
							cm.uv1_world_triplanar = false
							cm.uv1_scale = Vector3.ONE
						if is_web:
							cm.clearcoat_enabled = false
							cm.rim_enabled = false
							cm.subsurf_scatter_enabled = false
						if cm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
							cm.cull_mode = BaseMaterial3D.CULL_BACK
						mat_clones[mat] = cm
					eff_mat = mat_clones[mat]

			var mdt := MeshDataTool.new()
			if mdt.create_from_surface(mi.mesh, s) != OK:
				continue
			var mat_id := eff_mat.get_instance_id()
			var fc := mdt.get_face_count()
			for fi in fc:
				var v0_i := mdt.get_face_vertex(fi, 0)
				var v1_i := mdt.get_face_vertex(fi, 1)
				var v2_i := mdt.get_face_vertex(fi, 2)
				var wp0 := xf * mdt.get_vertex(v0_i)
				var wp1 := xf * mdt.get_vertex(v1_i)
				var wp2 := xf * mdt.get_vertex(v2_i)
				var cent := (wp0 + wp1 + wp2) * (1.0 / 3.0)
				var cx := floori(cent.x / CHUNK_SIZE)
				var cz := floori(cent.z / CHUNK_SIZE)
				var bkey := "%d_%d_%d" % [mat_id, cx, cz]
				chunk_keys_seen["%d_%d" % [cx, cz]] = true

				var bucket: Dictionary
				if chunk_buckets.has(bkey):
					bucket = chunk_buckets[bkey]
				else:
					var st_new := SurfaceTool.new()
					st_new.begin(Mesh.PRIMITIVE_TRIANGLES)
					bucket = {"mat": eff_mat, "cx": cx, "cz": cz, "st": st_new, "verts": 0, "batches": 0}
					chunk_buckets[bkey] = bucket

				if int(bucket["verts"]) + 3 > MAX_BATCH_VERTS:
					_commit_chunk_batch(root, bucket["st"] as SurfaceTool, eff_mat, cx, cz, int(bucket["batches"]))
					batch_count += 1
					bucket["batches"] = int(bucket["batches"]) + 1
					var st_next := SurfaceTool.new()
					st_next.begin(Mesh.PRIMITIVE_TRIANGLES)
					bucket["st"] = st_next
					bucket["verts"] = 0

				var st: SurfaceTool = bucket["st"]
				var vis := [v0_i, v1_i, v2_i]
				var wps := [wp0, wp1, wp2]
				for c in 3:
					var vi: int = vis[c]
					var wp: Vector3 = wps[c]
					var wn := (nxf * mdt.get_vertex_normal(vi)).normalized()
					st.set_normal(wn)
					if bake_box_uv:
						var an := wn.abs()
						var uv := Vector2(wp.x * uvs.x, wp.z * uvs.z)
						if an.x >= an.y and an.x >= an.z:
							uv = Vector2(wp.z * uvs.z, wp.y * uvs.y)
						elif an.z >= an.x and an.z >= an.y:
							uv = Vector2(wp.x * uvs.x, wp.y * uvs.y)
						st.set_uv(uv)
					else:
						st.set_uv(mdt.get_vertex_uv(vi))
					st.add_vertex(wp)
				bucket["verts"] = int(bucket["verts"]) + 3
			merged_count += 1
		mi.visible = false

	for bkey in chunk_buckets.keys():
		var bucket: Dictionary = chunk_buckets[bkey]
		if int(bucket["verts"]) > 0:
			_commit_chunk_batch(root, bucket["st"] as SurfaceTool, bucket["mat"] as Material, int(bucket["cx"]), int(bucket["cz"]), int(bucket["batches"]))
			batch_count += 1

	return {"merged": merged_count, "batches": batch_count, "chunks": chunk_keys_seen.size()}

static func _commit_chunk_batch(root: Node3D, st: SurfaceTool, mat: Material, cx: int, cz: int, sub_idx: int) -> void:
	var am := st.commit()
	if am == null:
		return
	var bmi := MeshInstance3D.new()
	bmi.name = "StaticChunk_%d_%d_%02d" % [cx, cz, sub_idx]
	bmi.mesh = am
	bmi.material_override = mat
	bmi.extra_cull_margin = 0.0
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bmi)

static func _collect_static_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is Skeleton3D or n is AnimationPlayer:
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var has_dyn := false
		for ch in mi.get_children():
			if ch is Light3D or ch is Area3D:
				has_dyn = true
				break
		if not has_dyn and mi.mesh is ArrayMesh and not mi.has_meta("_is_puddle"):
			out.append(mi)
	for ch in n.get_children():
		_collect_static_meshes(ch, out)

static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
