extends Node3D
## close look at the K-4 by itself: gd.sh ... res://tools/look109.tscn -- out.png yaw pitch distance gear flap hide,parts
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var m := AircraftModel.new(); add_child(m); m.setup(false, Color(1, 1, 1), 1)
	var sf := PackedFloat32Array(); sf.resize(18); sf[3] = float(a[5]); sf[4] = float(a[4]); sf[5] = 900; sf[6] = 0.1; sf[7] = 0.1; sf[8] = 0.08; sf[15] = 0.5; m.pose(sf, 0.001, 0.0)
	if a.size() > 6: for p in a[6].split(","): if m.parts.has(p): m.parts[p].visible = false
	var e := WorldEnvironment.new(); var n := Environment.new(); n.background_mode = Environment.BG_COLOR; n.background_color = Color(0.45, 0.52, 0.6); n.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; n.ambient_light_color = Color(0.8, 0.85, 0.9); n.ambient_light_energy = 0.7; n.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.environment = n; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.8, 0.6, 0); s.light_energy = 1.2; add_child(s)
	var at := Vector3(0, 0, 0.6); if a.size() > 7: var q := a[7].split(","); at = Vector3(float(q[0]), float(q[1]), float(q[2])) # what to look at
	var c := Camera3D.new(); add_child(c); var y := float(a[1]); var p := float(a[2]); c.position = Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * float(a[3]) + at; c.look_at(at - Vector3(0, 0.1, 0)); c.fov = 45
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
