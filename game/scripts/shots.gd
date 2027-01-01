extends Node3D
## Developer tool: renders still pictures from fixed places. Run with res://tools/shots.tscn -- name x y z yaw pitch fov ...
var w: GameWorld
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); w = GameWorld.new(); add_child(w); var sim := FlightSim.new(); var t := Time.get_ticks_msec(); w.setup(sim); var sc := Scenery.new(); add_child(sc); sc.setup(w); print("setup ms ", Time.get_ticks_msec() - t)
	var cam := Camera3D.new(); cam.near = 0.1; cam.far = 150000; add_child(cam); cam.make_current()
	for i in range(0, a.size(), 7):
		var p := Vector3(float(a[i + 1]), float(a[i + 2]), float(a[i + 3])); p.y = maxf(p.y, sim.ground(p.x, p.z) + p.y if p.y < 60 else p.y); cam.rotation = Vector3(deg_to_rad(float(a[i + 5])), deg_to_rad(float(a[i + 4])), 0); cam.fov = float(a[i + 6])
		for k in 5:
			w.follow(cam, p.x, p.y, p.z, 0.02)
			if k == 0: var t2 := Time.get_ticks_msec(); sc.follow(p.x, p.y, p.z, true, 100000); sc.follow(p.x, p.y, p.z, false, 1); print("trees ms ", Time.get_ticks_msec() - t2)
			cam.position = w.local(p.x, p.y, p.z); await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/shot_%s.jpg" % a[i], 0.9); print(a[i], " ", Time.get_ticks_msec())
	get_tree().quit()
