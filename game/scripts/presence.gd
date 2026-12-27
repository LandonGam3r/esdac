class_name Presence extends RefCounted
## Shows on Discord what you are doing. Off until an application ID is filled in; see docs/MAINTENANCE.md.
const APP_ID := "1586740208001482879" ## built-in Discord application ID; the one in the settings goes first
var pipe := DiscordPresence.new()
var id := ""
var since := int(Time.get_unix_time_from_system())
var last := ""
var wait := 0.0

func apply(cfg: Settings) -> void:
	var want: String = (cfg.d.discord_id if cfg.d.discord_id else APP_ID) if cfg.d.discord else ""
	if want == id: return
	id = want; last = ""
	if id: pipe.start(id)
	else: pipe.stop()
func stop() -> void: pipe.stop(); id = ""
func status() -> String: return "Off" if id.is_empty() else ["That doesn't look like an application ID", "Looking for Discord", "Connected to Discord"][pipe.status()]

## the two lines under the game's name; tested by game/tools/test_settings.gd
static func lines(g: Dictionary) -> Array:
	if not g.flying: return ["In the hangar", "P-51D Mustang"]
	var h := ("%d m" % (roundi(g.alt / 50.0) * 50) if g.metric else "%d ft" % (roundi(g.alt / 0.3048 / 100.0) * 100)); var v := ("%d km/h" % (roundi(g.ias * 3.6 / 10) * 10) if g.metric else "%d mph" % (roundi(g.ias / 0.44704 / 10) * 10)); var air := "P-51D at %s, %s" % [h, v]
	if g.dead: return ["Shot down" if g.mode == "fight" else "Down", "%d shot down" % g.kills if g.mode == "fight" else "P-51D Mustang"]
	if g.mode == "fight": return ["Dogfight, %d shot down" % g.kills if g.left > 0 else "Dogfight won, %d shot down" % g.kills, ("%d left  ·  " % g.left if g.left > 0 else "") + air]
	return ["On the runway" if g.ground else "Flying over the coast", "P-51D Mustang" if g.ground else air]

func tick(dt: float, g: Dictionary) -> void:
	wait -= dt; if id.is_empty() or wait > 0: return
	wait = 15.0; var l := lines(g); var js := JSON.stringify({"details": l[0], "state": l[1], "timestamps": {"start": since}, "assets": {"large_image": "logo", "large_text": "WW2 Flight Test Bed"}})
	if js != last: last = js; pipe.show(js)
