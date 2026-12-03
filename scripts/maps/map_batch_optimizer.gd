class_name MapBatchOptimizer
extends RefCounted

## Merges static MeshInstance3D nodes by shared Material to drastically reduce
## WebGL2 Draw Calls, and bakes box-projected UV0 on triplanar-only meshes on Web.

const MAX_BATCH_VERTS := 28000

static func optimize_static_map(root: Node3D, is_web: bool) -> Dictionary:
	if not is_instance_valid(root):
		return {"merged": 0, "batches": 0}
	var buckets: Dictionary = {} # mat_rid_or_id -> { "mat": Material, "items": Array }
	var mat_clones: Dictionary = {} # orig_mat -> non_triplanar_mat
	var candidates: Array[MeshInstance3D] = []
	_collect_static_meshes(root, candidates)

	for mi in candidates:
		if not is_instance_valid(mi) or not mi.visible or mi.mesh == null:
			continue
		if mi.visibility_range_end > 0.0:
			continue
		var xf := _relative_transform(root, mi)
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat == null:
				continue
			var eff_mat := mat
			var bake_box_uv := false
			if is_web and mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				if bm.uv1_triplanar:
					var arrays := mi.mesh.surface_get_arrays(s)
					var has_uv := arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null
					if not has_uv:
						bake_box_uv = true
						if not mat_clones.has(mat):
							var cm := bm.duplicate() as BaseMaterial3D
							cm.uv1_triplanar = false
							cm.uv1_world_triplanar = false
							cm.uv1_scale = Vector3.ONE
							mat_clones[mat] = cm
						eff_mat = mat_clones[mat]
			var key := eff_mat.get_instance_id()
			if not buckets.has(key):
				buckets[key] = {"mat": eff_mat, "items": []}
			(buckets[key]["items"] as Array).append({
				"mesh": mi.mesh,
				"surf": s,
				"xf": xf,
				"bake_uv": bake_box_uv,
				"uv_scale": (mat as BaseMaterial3D).uv1_scale if mat is BaseMaterial3D else Vector3.ONE,
			})
		# Only hide single-surface or fully bucketed meshes
		mi.visible = false

	var batch_count := 0
	var merged_count := 0
	for k in buckets.keys():
		var b: Dictionary = buckets[k]
		var mat: Material = b["mat"]
		var items: Array = b["items"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v_acc := 0
		for it in items:
			var msh: Mesh = it["mesh"]
			var s_idx: int = int(it["surf"])
			var xf: Transform3D = it["xf"]
			var mdt := MeshDataTool.new()
			if mdt.create_from_surface(msh, s_idx) != OK:
				continue
			var vc := mdt.get_vertex_count()
			if v_acc > 0 and v_acc + vc > MAX_BATCH_VERTS:
				_commit_batch(root, st, mat, batch_count)
				batch_count += 1
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				v_acc = 0
			var bake_uv: bool = bool(it["bake_uv"])
			var uvs: Vector3 = it["uv_scale"]
			var nxf := xf.basis.inverse().transposed()
			var fc := mdt.get_face_count()
			for fi in fc:
				for corner in 3:
					var vi := mdt.get_face_vertex(fi, corner)
					var lp := mdt.get_vertex(vi)
					var wp := xf * lp
					var wn := (nxf * mdt.get_vertex_normal(vi)).normalized()
					st.set_normal(wn)
					if bake_uv:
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
			v_acc += vc
			merged_count += 1
		if v_acc > 0:
			_commit_batch(root, st, mat, batch_count)
			batch_count += 1
	return {"merged": merged_count, "batches": batch_count}

static func _commit_batch(root: Node3D, st: SurfaceTool, mat: Material, idx: int) -> void:
	var am := st.commit()
	if am == null:
		return
	var bmi := MeshInstance3D.new()
	bmi.name = "StaticBatch_%03d" % idx
	bmi.mesh = am
	bmi.material_override = mat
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
		if not has_dyn and mi.mesh is ArrayMesh:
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
