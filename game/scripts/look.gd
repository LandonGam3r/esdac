extends Node3D
## Developer tool: pictures of the aircraft model. args: name dist yaw pitch fov tx ty tz [inside]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var w := GameWorld.new(); add_child(w); var sim := FlightSim.new(); w.setup(sim); w.set_weather(0.42); var m := AircraftModel.new(); add_child(m); m.setup(true)
	var cam := Camera3D.new(); cam.near = 0.03; cam.far = 150000; add_child(cam); cam.make_current(); var P := Vector3(-2500, 900, 4200)
	for i in range(0, a.size(), 9):
		var ins := a[i + 8] == "1"; m.set_inside(ins); var gear := 1.0 if a[i + 8] == "2" else 0.0; m.pose(PackedFloat32Array([0.0, 0.05, 0.0, 0.4 if gear > 0 else 0.0, gear, 2700.0 if gear == 0 else 0.0]), 0.013)
		if a[i + 8] == "3": var d := PackedFloat32Array(); d.resize(20); d.fill(1.0); d[1] = 0.4; d[2] = 0.4; d[3] = 0.4; d[11] = -1.0; d[12] = -1.0; d[13] = -1.0; m.damage(d, 0.0)
		m.basis = Basis.from_euler(Vector3(0.05, 0.6, 0.12)) if gear == 0 else Basis.from_euler(Vector3(0.0, 0.6, 0)); m.position = Vector3(P.x - w.origin.x, P.y, P.z - w.origin.y)
		if ins: m.instruments({"alt": 1900.0, "ias": 125.0, "climb": 3.0, "map": 46.0, "rpm": 2700.0, "coolant": 104.0, "g": 1.0, "fuel_l": 200.0, "fuel_r": 210.0, "oil": 76.0, "roll": 0.12, "pitch": 0.05, "tas": 140.0, "gside": 0.02, "heading": -0.6}, {"oil": 1.0}, {"throttle": 0.7, "rpm": 2700.0, "flap": 0.0, "gear": false, "stick": Vector3.ZERO}, 0.1)
		cam.fov = float(a[i + 4]); var yaw := deg_to_rad(float(a[i + 2])); var pit := deg_to_rad(float(a[i + 3])); var t := Vector3(float(a[i + 5]), float(a[i + 6]), float(a[i + 7])); var off := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit)
		for k in 6:
			w.follow(cam, P.x, P.y, P.z, 0.02); m.position = w.local(P.x, P.y, P.z); cam.global_transform = m.global_transform * Transform3D(off, t + off * Vector3(0, 0, float(a[i + 1]))); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/tmp/look_%s.jpg" % a[i], 0.92); print(a[i], " ", Time.get_ticks_msec())
	get_tree().quit()
