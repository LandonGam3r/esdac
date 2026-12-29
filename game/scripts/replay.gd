class_name ReplayBar extends Control
## The bar under a replay: time, marks for what happened, and everything needed to look around in it.
var game: Node
var marks := [] ## [second, kind] with kind 0 hit taken, 1 enemy hit, 2 aircraft down, 3 manoeuvre, 4 part lost, 5 layer opened
const TINT := [Color(1, 0.35, 0.25), Color(1, 0.85, 0.35), Color(1, 1, 1), Color(0.45, 0.8, 1), Color(1, 0.55, 0.2), Color(0.55, 1, 0.75)]
var grab := false
func _ready() -> void: set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); offset_top = -180; offset_bottom = -102; visible = false
func line() -> Rect2: return Rect2(60, 34, size.x - 120, 12)
func _process(_d: float) -> void: if visible: queue_redraw()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: grab = e.pressed
	if grab and (e is InputEventMouseButton or e is InputEventMouseMotion): game.replay_to(clampf((e.position.x - line().position.x) / line().size.x, 0, 1) * game.sim.replay_length()); accept_event()
static func clock(s: float) -> String: return "%d:%05.2f" % [int(s) / 60, fmod(s, 60.0)]
func _draw() -> void:
	var n: float = maxf(0.01, game.sim.replay_length()); var t: float = game.sim.replay_time(); var l := line(); draw_rect(Rect2(30, -6, size.x - 60, 84), Color(0.05, 0.06, 0.05, 0.75)); draw_rect(l, Color(1, 1, 1, 0.18)); draw_rect(Rect2(l.position, Vector2(l.size.x * t / n, l.size.y)), Color(0.93, 0.70, 0.16, 0.9))
	for m in marks: var x: float = l.position.x + l.size.x * clampf(m[0] / n, 0, 1); draw_rect(Rect2(x - 1.5, l.position.y - 5, 3, l.size.y + 10), TINT[m[1]])
	draw_circle(l.position + Vector2(l.size.x * t / n, 6), 8, Color.WHITE); var h: Hud = game.hud; var speed: String = "paused" if game.halted else "real time" if game.tempo == 1.0 else "time 1/%d" % roundi(1.0 / game.tempo); var c: Controls = game.controls
	draw_string(h.font, Vector2(60, 20), "Replay  %s of %s   %s" % [clock(t), clock(n), speed], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.7))
	draw_string(h.font, Vector2(60, 68), "%s play or pause     Left, Right 5 s     Shift + Left, Right one step     %s slower     %s faster     %s look inside     %s close" % [c.names_for("pause"), c.key_name(c.keys_for("slower")[0]) if c.keys_for("slower") else "-", c.key_name(c.keys_for("faster")[0]) if c.keys_for("faster") else "-", c.names_for("cutaway"), c.names_for("replay")], HORIZONTAL_ALIGNMENT_LEFT, size.x - 120, 14, Color(1, 1, 1, 0.75))
