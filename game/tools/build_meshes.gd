extends SceneTree
## Turns models/raw/*.bin into Godot meshes with simpler versions for distance.
## Run: godot --headless --path game -s res://tools/build_meshes.gd
func _init() -> void:
	for f in DirAccess.get_files_at("res://models/raw"):
		if not f.ends_with(".bin"): continue
		var b := FileAccess.get_file_as_bytes("res://models/raw/" + f); var hl := b.decode_u32(0); var head: Array = JSON.parse_string(b.slice(4, 4 + hl).get_string_from_utf8()); var base := 4 + hl; var by := {}
		for h in head: by.get_or_add(h.part, []).append(h)
		for part in by:
			var im := ImporterMesh.new()
			for h in by[part]:
				var n := int(h.verts); var fl := b.slice(base + int(h.at), base + int(h.at) + n * 48).to_float32_array(); var ix := b.slice(base + int(h.at) + n * 48, base + int(h.at) + n * 48 + int(h.indices) * 4).to_int32_array()
				var v := PackedVector3Array(); var nr := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); v.resize(n); nr.resize(n); uv.resize(n); c.resize(n)
				for i in n: var k := i * 12; v[i] = Vector3(fl[k], fl[k + 1], fl[k + 2]); nr[i] = Vector3(fl[k + 3], fl[k + 4], fl[k + 5]); uv[i] = Vector2(fl[k + 6], fl[k + 7]); c[i] = Color(fl[k + 8], fl[k + 9], fl[k + 10], fl[k + 11])
				var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
				if h.mat not in ["leaf", "crown", "glass", "disc", "metal", "metal2", "cast", "cover", "pipe", "flow", "liquid", "stress", "gas"]: var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); a = st.commit_to_arrays()
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, h.mat)
			if not f.begins_with("trees") and not f.begins_with("inside"): im.generate_lods(60, 25, [])
			var m := im.get_mesh(); for i in m.get_surface_count(): m.surface_set_name(i, by[part][i].mat)
			ResourceSaver.save(m, "res://models/%s_%s.res" % [f.get_basename(), part], ResourceSaver.FLAG_COMPRESS)
		print(f, " ", by.size(), " parts")
	_static(); quit()

## the whole aircraft, wheels down, as one mesh for parked aircraft
func _static() -> void:
	var m := AircraftModel.new(); m.setup(false); m.pose(PackedFloat32Array([0, -0.6, 0, 0, 1, 0]), 0.0); var by := {}
	var st := [[m, Transform3D()]]
	while st:
		var e: Array = st.pop_back()
		for c in e[0].get_children():
			if not c.visible: continue
			var t: Transform3D = e[1] * c.transform; st.append([c, t])
			if c is MeshInstance3D:
				for i in c.mesh.get_surface_count(): by.get_or_add(c.mesh.surface_get_name(i), []).append([c.mesh, i, t])
	var im := ImporterMesh.new(); var names := []
	for k in by:
		if k == "disc": continue
		var s := SurfaceTool.new(); for q in by[k]: s.append_from(q[0], q[1], q[2])
		s.index(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s.commit_to_arrays(), [], {}, null, k); names.append(k)
	im.generate_lods(60, 25, []); m.free(); var r := im.get_mesh(); for i in names.size(): r.surface_set_name(i, names[i])
	ResourceSaver.save(r, "res://models/static_p51.res", ResourceSaver.FLAG_COMPRESS); print("static ", names.size(), " materials")
