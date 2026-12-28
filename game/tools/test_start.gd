extends SceneTree
## Cold start through the same calls the game uses, the switches by hand, and a replay of a start.
var bad := 0
func ok(t: String, v: bool) -> void: print(("ok   " if v else "FAIL ") + t); bad += 0 if v else 1
func _init() -> void:
	var s := FlightSim.new(); s.reset(); var id := s.add_plane(0); s.place(id, 0, 1.4, 0, 0, 0, 0.237, true); s.cold(0, 15.0); s.set_detail(0, true); s.record(true); s.set_levers(0, 0.05, false, 0, true, 1.0, false, 3000)
	var run := func(t: float) -> void: for i in int(t * 20): s.advance(0.05)
	run.call(1.0); ok("cold and still", s.readings(0).rpm == 0.0 and s.systems(0).volts == 0.0 and Switches.advice(s.systems(0), s.switches(0), 0).begins_with("Battery"))
	s.engine_start(true); run.call(3.0); ok("it says what it does: " + s.engine_says(), s.engine_says() != ""); run.call(27.0); var y := s.systems(0); ok("running at %.0f rpm, oil %.0f lb/sq in" % [s.readings(0).rpm, y.oil_psi], y.lit == 1.0 and y.oil_psi > 50 and s.engine_says() == "")
	s.replay_begin(); s.replay_seek(0.0); var seen: bool = s.readings(0).rpm == 0.0; for i in 700: s.advance(0.05)
	ok("the replay shows the same start", seen and s.systems(0).lit == 1.0); var off := s.replay_end(); ok("and ends in exactly the same state: %.6f m" % off, off == 0.0)
	s.engine_start(false); run.call(12.0); ok("stopped, everything off", s.readings(0).rpm < 1.0 and s.switches(0) & (Switches.BATT | Switches.MIXRUN) == 0)
	# by hand, following the advice
	var W := Switches; s.set_switches(0, W.BATT | W.GENR | W.FUEL | W.BOOST); run.call(2.0); s.set_switches(0, s.switches(0) | W.PRIME); run.call(3.4); ok("primed: " + W.advice(s.systems(0), s.switches(0) & ~W.PRIME, 0), s.systems(0).wet > 0.6); s.set_switches(0, (s.switches(0) & ~W.PRIME) | W.MAGL | W.MAGR | W.CRANK); var t := 0.0
	while t < 12.0 and s.readings(0).rpm < 200: s.advance(0.05); t += 0.05
	ok("fires after %.1f s" % t, t < 12.0); s.set_switches(0, s.switches(0) | W.MIXRUN); run.call(3.0); s.set_switches(0, s.switches(0) & ~W.CRANK); run.call(4.0); ok("started by hand", s.systems(0).lit > 0.98)
	s.place(0, 0, 1500, 0, 90, 0, 0, false); s.set_levers(0, 0.1, false, 0, false, 0, false, 3000); run.call(0.5); ok("horn with the wheels up and the throttle closed", s.systems(0).horn); s.set_levers(0, 0.6, false, 0, false, 0, false, 3000); run.call(0.2); ok("silent with power", not s.systems(0).horn)
	print("start: %d failed" % bad); quit(1 if bad else 0)
