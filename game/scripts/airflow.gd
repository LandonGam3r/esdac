class_name Airflow extends Node3D
## The fourth inside layer: the air around the aircraft, worked out from the lift of every wing section at this moment (native/core/flow.hpp).
var ribbons := MeshInstance3D.new()
var arrows := MeshInstance3D.new()
var mesh := ArrayMesh.new()
var amesh := ArrayMesh.new()
var last := {}
var smooth := {}

func _init() -> void:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.render_priority = 20
	var s: StandardMaterial3D = m.duplicate(); s.render_priority = 21; s.no_depth_test = true
	for q in [[ribbons, mesh, m], [arrows, amesh, s]]: q[0].mesh = q[1]; q[0].material_override = q[2]; q[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q[0].custom_aabb = AABB(Vector3(-20, -20, -30), Vector3(40, 40, 60)); add_child(q[0])

func update(sim: FlightSim, id: int, cam: Camera3D) -> void:
	show_flow(sim.airflow(id, global_transform.affine_inverse() * cam.global_position), global_transform.affine_inverse() * cam.global_position)

func show_flow(d: Dictionary, eye: Vector3) -> void:
	last = d; mesh.clear_surfaces(); amesh.clear_surfaces(); if not d.has("verts") or d.verts.is_empty(): return
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = d.verts; a[Mesh.ARRAY_COLOR] = d.colors; mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var P := PackedVector3Array(); var C := PackedColorArray(); var s: PackedFloat32Array = d.sections
	for i in range(0, s.size(), 9):
		if s[i + 8] > 0.5: continue
		var at := Vector3(s[i], s[i + 1], s[i + 2]); var f := Vector3(s[i + 3], s[i + 4], s[i + 5]) * 0.00033; _arrow(P, C, at, at + f, eye, 0.030, Color(0.25, 0.75, 1.0).lerp(Color(1.0, 0.16, 0.06), clampf((1.0 - s[i + 6]) * 1.6, 0, 1)))
	# the four big ones: lift, weight, pull and drag; and the wind of the weather
	var k := 0.00006; var dn := (global_basis.inverse() * Vector3.DOWN).normalized(); var wind: Vector3 = d.wind_here
	_arrow(P, C, Vector3.ZERO, dn * d.weight * k, eye, 0.055, Color(0.95, 0.95, 0.95, 0.9)); if wind.length() > 0.5: _arrow(P, C, Vector3(0, 3.2, 0) - wind * 0.12, Vector3(0, 3.2, 0) + wind * 0.12, eye, 0.045, Color(0.65, 1.0, 0.45, 0.95))
	a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_COLOR] = C; amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)

static func _arrow(P: PackedVector3Array, C: PackedColorArray, a: Vector3, b: Vector3, eye: Vector3, w: float, c: Color) -> void:
	var d := b - a; var l := d.length(); if l < 0.05: return
	d /= l; var s := d.cross(eye - a).normalized() * w; var n := b - d * minf(l * 0.45, w * 6.0)
	for q in [a - s, a + s, n - s, n - s, a + s, n + s, n - s * 2.6, n + s * 2.6, b]: P.append(q); C.append(c)
