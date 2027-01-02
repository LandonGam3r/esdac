extends SceneTree
## How much of the land that should be seen is not there yet, at high speed and low height. Headless: the picture goes faster than the clock, so the worker threads get less time than on a real PC.
func _init() -> void: run.call_deferred()
func run() -> void:
	var g: Node = load("res://main.tscn").instantiate(); g.test = {"x": "1"}; root.add_child(g); for i in 5: await process_frame
	g.cfg.d.clips = 0; g.start("free"); var S: Node = g.scenery; var z := 4000.0; var miss := {}; var all := {}
	for f in 2400:
		z -= 190.0 / 60.0; g.sim.place(0, -3000, g.sim.ground(-3000, z) + 60.0, z, 190, 0, 0.0, false); await process_frame; OS.delay_msec(12)
		if f < 240 or f % 20: continue
		var o: Vector3 = g.cam.global_position; var cx: float = o.x + g.world.origin.x; var cz: float = o.z + g.world.origin.y
		var late := {}; for w_ in S.waiting_: late[[w_[0].size, w_[0].lo, w_[1]]] = true
		for n in S.layers.size():
			var L: Dictionary = S.layers[n]; if L.has("clip"): continue
			var r := ceili(L.r / L.size) + 1; for i in range(floori(cx / L.size) - r, floori(cx / L.size) + r + 1):
				for j in range(floori(cz / L.size) - r, floori(cz / L.size) + r + 1):
					var k := Vector2i(i, j); if S._dist(k, L.size, cx, cz) > L.r - 5.0: continue
					all[n] = all.get(n, 0) + 1; miss[n] = miss.get(n, 0) + (0 if L.c.has(k) and not late.has([L.size, L.lo, k]) else 1)
	for n in all: print("layer %d size %d: %.2f%% of %d not there" % [n, S.layers[n].size, 100.0 * miss[n] / all[n], all[n]])
	quit()
