class_name PresenceCard extends Control
## Draws the Discord card as others see it and, under it, a live picture made from the flight.
var presence: Presence
var game: Node
func _process(_d: float) -> void: queue_redraw()
func _draw() -> void:
	var F: Font = game.hud.font; var p := presence.shown; draw_rect(Rect2(0, 0, 540, 116), Color(0.17, 0.18, 0.21)); draw_rect(Rect2(14, 14, 88, 88), Color(0.29, 0.31, 0.36)); draw_string(F, Vector2(14, 64), p.get("pic", "logo"), HORIZONTAL_ALIGNMENT_CENTER, 88, 13, Color(1, 1, 1, 0.7))
	var x := 118.0; draw_string(F, Vector2(x, 34), "%s %s" % [Presence.TITLE, Presence.VERSION], HORIZONTAL_ALIGNMENT_LEFT, 410, 17, Color.WHITE); draw_string(F, Vector2(x, 57), p.get("details", "Nothing sent yet"), HORIZONTAL_ALIGNMENT_LEFT, 410, 15, Color(0.86, 0.87, 0.9)); draw_string(F, Vector2(x, 78), p.get("state", ""), HORIZONTAL_ALIGNMENT_LEFT, 410, 15, Color(0.86, 0.87, 0.9))
	var t := int(Time.get_unix_time_from_system()) - presence.since; draw_string(F, Vector2(x, 99), "%02d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60], HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.35, 0.78, 0.48))
	draw_set_transform(Vector2(0, 128)); draw_rect(Rect2(0, 0, 540, 168), Color(0.08, 0.10, 0.09)); var r: Dictionary = game.r; if not game.flying or r.is_empty(): draw_string(F, Vector2(20, 90), "Start a flight to see the live picture.", HORIZONTAL_ALIGNMENT_LEFT, 500, 16, Color(1, 1, 1, 0.6)); return
	# artificial horizon
	var c := Vector2(88, 84); var rad := 66.0; draw_circle(c, rad, Color(0.33, 0.53, 0.72)); var pts := PackedVector2Array(); var up := Vector2(sin(-r.roll), -cos(-r.roll)); var off := clampf(r.pitch / 0.9, -0.95, 0.95); var half := acos(-off if off < 0 else -off); var down := (-up).angle()
	var w := PI - half; for i in 33: pts.append(c + Vector2.from_angle(down - w + 2 * w * i / 32.0) * rad)
	if w > 0.05: draw_colored_polygon(pts, Color(0.42, 0.31, 0.20))
	draw_line(c - Vector2(30, 0), c - Vector2(8, 0), Color.YELLOW, 3); draw_line(c + Vector2(8, 0), c + Vector2(30, 0), Color.YELLOW, 3); draw_arc(c, rad, 0, TAU, 48, Color(0.8, 0.8, 0.75), 2, true)
	var s: Dictionary = game.sim.systems(0); var m: bool = game.cfg.d.units == "metric"; var bars := [["Speed", Presence.speed(r.ias, m), r.ias / 225.0], ["Height", Presence.height(r.alt, m), r.alt / 12000.0], ["Power", "%d hp" % roundi(s.brake_hp), s.brake_hp / 1720.0], ["Load", "%.1f g" % r.g, absf(r.g) / 8.0], ["Airframe", "%d%%" % roundi(s.g_worst * 100), s.g_worst]]
	for i in bars.size(): var y := 26.0 + i * 29; draw_string(F, Vector2(178, y), bars[i][0], HORIZONTAL_ALIGNMENT_LEFT, 80, 15, Color(1, 1, 1, 0.75)); draw_rect(Rect2(256, y - 11, 170, 11), Color(1, 1, 1, 0.12)); draw_rect(Rect2(256, y - 11, 170 * clampf(bars[i][2], 0, 1), 11), Color(0.93, 0.70, 0.16) if bars[i][2] < 0.9 else Color(1, 0.35, 0.25)); draw_string(F, Vector2(438, y), bars[i][1], HORIZONTAL_ALIGNMENT_LEFT, 95, 15, Color.WHITE)
