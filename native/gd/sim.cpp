// The thin layer between the flight core and Godot. It only translates axes and types.
// Core: north, east, down. Godot: x east, y up, z south.
#include "../net/udp.hpp"
#include "../core/version.hpp"
#include <gdextension_interface.h>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <array>
#include <atomic>
#include <deque>
#include <thread>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <cstring>
#include <memory>
#include <godot_cpp/classes/ref.hpp>
#include "sticks.hpp"
#include "discord.hpp"
#include "../core/ai.hpp"
#include "../core/p51d_data.hpp"
#include "../core/fields.hpp"
#include "../core/synth.hpp"
#include "../core/moves.hpp"
#include "../core/squadron.hpp"
#include <deque>
using namespace godot; using namespace ww2;

// the learning pilots, training on their own threads
class PilotSquadron : public RefCounted {
  GDCLASS(PilotSquadron, RefCounted)
  ww2::Squadron q{p51d()};
  static Dictionary tell(const Flyer &f) { Dictionary d; d["id"] = f.id; d["name"] = String::utf8(f.name.c_str()); d["elo"] = f.elo; d["fights"] = f.fights; d["won"] = f.won; d["lost"] = f.lost; d["hits"] = f.hits; d["taken"] = f.taken; d["lessons"] = f.lessons; d["kept"] = f.kept; d["beat"] = f.beat; d["fell"] = f.fell; d["last"] = f.last; const Body b = f.body(); d["quick"] = b.quick; d["steady"] = b.steady; d["tough"] = b.tough; return d; }
protected:
  static void _bind_methods() { ClassDB::bind_method(D_METHOD("load", "text"), &PilotSquadron::load); ClassDB::bind_method(D_METHOD("save"), &PilotSquadron::save); ClassDB::bind_method(D_METHOD("train", "threads"), &PilotSquadron::train); ClassDB::bind_method(D_METHOD("pilots"), &PilotSquadron::pilots); ClassDB::bind_method(D_METHOD("pilot", "id"), &PilotSquadron::pilot); ClassDB::bind_method(D_METHOD("pick", "without"), &PilotSquadron::pick); ClassDB::bind_method(D_METHOD("decide", "id"), &PilotSquadron::decide); ClassDB::bind_method(D_METHOD("met", "id", "result", "hits", "taken"), &PilotSquadron::met); ClassDB::bind_method(D_METHOD("stats"), &PilotSquadron::stats); }
public:
  bool load(const String &s) { const int n = q.threads(); q.train(0); const bool ok = q.load(s.utf8().get_data()); if (ok) q.train(n); return ok; }
  String save() { return String::utf8(q.save().c_str()); }
  void train(int n) { if (q.all.size() > 1) q.train(n); }
  Array pilots() { Array a; for (auto &f : q.list()) a.push_back(tell(f)); return a; }
  Dictionary pilot(int id) { Flyer f; return q.get(id, f) ? tell(f) : Dictionary(); }
  int pick(const PackedInt32Array &w) { std::vector<int> v; for (int i = 0; i < w.size(); i++) v.push_back(w[i]); return q.pick(v); }
  double decide(int id) { Flyer f; return q.get(id, f) ? q.decide(f) : 0; }
  void met(int id, int result, int hits, int taken) { q.met(id, result, hits, taken); }
  Dictionary stats() { Dictionary d; d["threads"] = q.threads(); d["fights"] = int64_t(q.flown); d["lessons"] = int64_t(q.tried); d["kept"] = int64_t(q.kept); d["retired"] = int64_t(q.retired); d["minutes"] = q.minutes; return d; }
  bool flyer(int id, Flyer &f) { return q.get(id, f); }
};

// a second computer inside this one, for practising with a bad line: its own world, its own computer pilot
struct Elsewhere { World w; net::MemNet::End end; net::Peer peer; AiPilot ai; double dead = -1; int falls = 0;
  Elsewhere(net::MemNet &n, const AircraftData &d, GroundFn g, double skill) : end(&n, 1), peer(w, end) { w.ground = g; w.rng.s = 4711; w.add(d, 1); peer.build = VERSION; ai.skill = skill; ai.homeAlt = 2800; ai.station = {0, 0, -2800}; }
  void place(double n, double e, double alt, double hd) { auto &a = *w.planes[0].a; a.repair(); a.place(n, e, alt, 150, hd, 0); a.rpm = 2900; a.gear = 0; a.ctl = Controls(); a.ctl.throttle = 0.9; auto &q = w.planes[0]; q.credited = q.wasDead = q.wasFire = q.wasPilot = false; q.lastBy = -1; w.rearm(0); dead = -1; }
  void before(double s, double now) { peer.before(s, now); ai.fly(w, 0, net::TICK); } void after(double s, double now) { w.events.clear(); peer.after(s, now); } };

class FlightSim : public RefCounted {
  GDCLASS(FlightSim, RefCounted)
  // ---- multiplayer
  std::unique_ptr<Udp> udp; std::unique_ptr<net::MemNet> inside; std::unique_ptr<net::MemNet::End> near_; std::unique_ptr<net::WorseLink> worse; std::unique_ptr<Elsewhere> there; std::unique_ptr<net::Peer> peer; net::Line badness; double simWall = 0; std::vector<int> spare; std::map<int, int> foundNo; int most = 8;
  void connect(net::Link &l) { peer = std::make_unique<net::Peer>(w, l); peer->build = VERSION; peer->newPlane = [this](int team) { if (!spare.empty()) { const int i = spare.back(); spare.pop_back(); return i; } return add_plane(team); }; peer->freed = [this](int i) { spare.push_back(i); }; simWall = wallClock(); acc = 0; rec = false; steps.clear(); keys.clear(); first = head = 0; }
  // Together with others time cannot stand still, so it runs on the computer's own clock and not on the picture's
  double together() { const double now = wallClock(); if (now - simWall > 0.6) simWall = now - 0.1; if (inside) { inside->now = now; inside->line = badness; } if (worse) { worse->now = now; worse->line = badness; }
    while (simWall + DT <= now) { peer->before(simWall, now); if (there) there->before(simWall, now); tick(); if (there) there->w.step(DT); simWall += DT; peer->after(simWall, now); if (there) { there->after(simWall, now); again(); } }
    if (udp && peer->hosting) udp->setSign(peer->name + "  ·  " + std::to_string(peer->players()) + " of " + std::to_string(most)); acc = now - simWall; return acc; }
  void again() { auto &a = *there->w.planes[0].a; if (there->dead < 0 && (!there->w.alive(0) || World::wingless(a) || a.dmg.engineDead)) { there->dead = 0; there->falls++; } if (there->dead >= 0 && (there->dead += DT) > 12 && !w.planes.empty()) { const auto &me = *w.planes[0].a; const V3 f = me.R.out({1, 0, 0}); const double h = std::atan2(f.y, f.x); there->place(me.pos.x + 3500 * std::cos(h), me.pos.y + 3500 * std::sin(h), std::max(1500.0, -me.pos.z + 100), h + PI); there->peer.again(0); } }
public:
  bool net_host(const String &n, int side, int most_) { net_leave(); if (w.planes.empty()) return false; udp = std::make_unique<Udp>(); if (!udp->open(true)) { udp.reset(); return false; } worse = std::make_unique<net::WorseLink>(*udp); connect(*worse); most = most_; peer->maxPlayers = most; peer->host(n.utf8().get_data(), int(wallClock() * 1e6) ^ int(std::chrono::system_clock::now().time_since_epoch().count())); w.planes[0].team = side; peer->own(0, peer->name, side); return true; }
  void net_find() { if (peer) return; if (!udp) { udp = std::make_unique<Udp>(); if (!udp->open(false)) { udp.reset(); return; } } udp->look(); }
  Array net_found() { Array o; if (!udp || peer) return o; for (auto &q : udp->found()) { Dictionary d; d["id"] = q.first; d["text"] = String::utf8(q.second.c_str()); o.push_back(d); } return o; }
  bool net_join(const Variant &to, const String &n, int side) { if (w.planes.empty()) return false; if (peer) net_leave(); if (!udp) { udp = std::make_unique<Udp>(); if (!udp->open(false)) { udp.reset(); return false; } } const int c = to.get_type() == Variant::INT ? int(to) : udp->reach(String(to).strip_edges().utf8().get_data()); if (c < 0) return false; worse = std::make_unique<net::WorseLink>(*udp); connect(*worse); w.planes[0].team = side; peer->join(c, n.utf8().get_data(), side, uint32_t(std::chrono::high_resolution_clock::now().time_since_epoch().count())); return true; }
  void net_practice(const String &n, double skill) { net_leave(); if (w.planes.empty()) return; inside = std::make_unique<net::MemNet>(); inside->now = wallClock(); near_ = std::make_unique<net::MemNet::End>(inside.get(), 0); connect(*near_); peer->host(n.utf8().get_data()); peer->own(0, peer->name, 0); there = std::make_unique<Elsewhere>(*inside, data, w.ground, skill); const auto &me = *w.planes[0].a; const V3 f = me.R.out({1, 0, 0}); const double h = std::atan2(f.y, f.x); there->place(me.pos.x + 5000 * std::cos(h), me.pos.y + 5000 * std::sin(h) + 300, -me.pos.z, h + PI); there->peer.join(0, "Visitor", 1, 77); }
  void net_line(double delay, double jitter, double loss) { badness = {}; badness.delay = clampd(delay, 0, 1); badness.jitter = clampd(jitter, 0, 0.5); badness.loss = clampd(loss, 0, 0.6); }
  void net_leave() { if (peer) { if (worse) worse->line = {}; peer->leave(); } peer.reset(); there.reset(); worse.reset(); near_.reset(); inside.reset(); udp.reset(); spare.clear(); w.online = false; for (auto &e : w.planes) e.shift = e.twist = {}; }
  Dictionary net_state() { Dictionary d; d["on"] = bool(peer); if (!peer) return d; d["stage"] = int(peer->stage); d["hosting"] = peer->hosting; d["why"] = String::utf8(peer->why.c_str()); d["name"] = String::utf8(peer->name.c_str()); d["players"] = peer->players(); d["rtt"] = peer->quality.rtt; d["loss"] = peer->quality.loss; d["wrong"] = peer->quality.wrong; d["up"] = peer->quality.up; d["down"] = peer->quality.down; d["me"] = peer->netId(0); d["practice"] = bool(there); int n = 0; for (auto &p : peer->planes) n += p.used; d["planes"] = n; return d; }
  Array net_planes() { Array o; if (!peer) return o; for (int i = 0; i < net::MAXPLANES; i++) { const auto &p = peer->planes[i]; if (!p.used || p.local < 0 || !p.seen) continue; Dictionary d; d["net"] = i; d["id"] = p.local; d["name"] = String::utf8(p.name.c_str()); d["team"] = p.team; d["life"] = p.life; d["mine"] = p.mine; o.push_back(d); } return o; }
  Array net_notes() { Array o; if (!peer) return o; for (auto &n : peer->notes) { Dictionary d; d["kind"] = int(n.k); d["text"] = String::utf8(n.text.c_str()); o.push_back(d); } peer->notes.clear(); return o; }
  void net_respawn(double x, double alt, double z, double tas, double hd) { if (!peer || w.planes.empty()) return; place(0, x, alt, z, tas, hd, 0, false); w.rearm(0); w.planes[0].wasFire = false; peer->again(0); }
private:
  World w; std::vector<AiPilot> ai; std::vector<int> pilot; std::vector<Cmd> cmd; std::vector<AutoPilot> ap; std::vector<double> apAlt; PackedFloat32Array hm; int N = 0; double cell = 1, half = 0; AircraftData data = p51d(); double acc = 0; std::vector<std::unique_ptr<EngineSynth>> syn; std::vector<std::array<double, 5>> ears;
  static constexpr double DT = 1.0 / 240;
  // ---- recording: the player's controls for every step, and the whole state every two seconds. A replay loads a state and
  // flies on with the same controls, so everything happens again exactly, inside the engine too.
  struct Step { uint8_t pilot, wep, gear, fire; uint16_t sw; Cmd c; double thr, rpm, flap, brake, skew, tp, ty, tr; };
  struct Key { size_t at = 0; bool must = false; World::Snap w; std::vector<AiPilot> ai; std::vector<int> pilot; std::vector<Cmd> cmd; std::vector<AutoPilot> ap; std::vector<double> apAlt; Moves mv; };
  std::deque<Step> steps; std::deque<Key> keys; size_t first = 0, head = 0; bool rec = false, replaying = false; Key live; Moves mv; int moveCount[Moves::N] = {}; std::deque<Brain> crew; // the brains of the pilots in this flight
  AutoStart crewChief; // does the starting steps for the player when asked
  static constexpr size_t LONGEST = 240 * 60 * 20, EVERY = 480;
  Key snap(bool must) const { return {head, must, w.save(), ai, pilot, cmd, ap, apAlt, mv}; }
  void put(const Key &k) { w.load(k.w); for (auto &e : w.planes) e.a->ground = w.ground; ai = k.ai; pilot = k.pilot; cmd = k.cmd; ap = k.ap; apAlt = k.apAlt; mv = k.mv; head = k.at; }
  void touched() { if (rec && !replaying && !w.planes.empty()) { if (!keys.empty() && keys.back().at == head) keys.pop_back(); keys.push_back(snap(true)); } } // something changed the state from outside
  bool tick() {
    if (replaying) { if (head >= first + steps.size()) return false; for (auto it = keys.rbegin(); it != keys.rend() && it->at >= head; ++it) if (it->at == head && it->must) { put(*it); break; } const Step &q = steps[head - first]; pilot[0] = q.pilot; cmd[0] = q.c; auto &c = w.planes[0].a->ctl; c.wep = q.wep; c.sw = q.sw; c.gearDown = q.gear; c.fire = q.fire; c.throttle = q.thr; c.rpm = q.rpm; c.flap = q.flap; c.brake = q.brake; c.skew = q.skew; c.trimPitch = q.tp; c.trimYaw = q.ty; c.trimRoll = q.tr; }
    else if (!w.planes.empty()) { auto &s0 = *w.planes[0].a; crewChief.step(DT, s0.ctl.sw, s0.rpm, s0.mot, s0.sys); if (rec) { if (keys.empty() || head >= keys.back().at + EVERY) keys.push_back(snap(false)); const auto &c = w.planes[0].a->ctl; steps.push_back({uint8_t(pilot[0]), c.wep, c.gearDown, c.fire, uint16_t(c.sw), cmd[0], c.throttle, c.rpm, c.flap, c.brake, c.skew, c.trimPitch, c.trimYaw, c.trimRoll}); if (steps.size() > LONGEST && keys.size() > 2) { const size_t to = keys[1].at; steps.erase(steps.begin(), steps.begin() + long(to - first)); first = to; keys.pop_front(); } } }
    run(w, ai, pilot, cmd, ap, apAlt, DT); if (!w.planes.empty()) { const double was = mv.at; mv.step(*w.planes[0].a, DT); if (!replaying && mv.last && mv.at != was) moveCount[mv.last]++; } head++; return true; }
  static void run(World &w, std::vector<AiPilot> &ai, std::vector<int> &pilot, std::vector<Cmd> &cmd, std::vector<AutoPilot> &ap, std::vector<double> &apAlt, double dt) { for (int i = 0; i < int(w.planes.size()); i++) { if (w.planes[i].remote) continue; auto &a = *w.planes[i].a; switch (pilot[i]) { case 1: ai[i].fly(w, i, dt); break; case 2: w.planes[i].assist.apply(a, dt, cmd[i]); break; case 3: ap[i].fly(a, dt, 0, apAlt[i]); break; default: a.ctl.roll = cmd[i].roll; a.ctl.pitch = cmd[i].pitch; a.ctl.yaw = cmd[i].yaw; } } w.step(dt); }
  // ---- looking ahead: a copy of the fight flies on by itself on another thread
  std::thread ahead; std::atomic<int> aheadState{0}; struct Ahead { double t = 0, alt = 0, ias = 0, hd = 0, g = 0, fuel = 0, x = 0, z = 0, pitch = 0, roll = 0; bool alive = true; int left = 0; } guess;
  void wait() { if (ahead.joinable()) ahead.join(); }
  double height(double n, double e) const { if (!N || !std::isfinite(n + e)) return 0; const float *h = hm.ptr(); double x = clampd((e + half) / cell, 0, N - 1.001), y = clampd((half - n) / cell, 0, N - 1.001); int i = int(x), j = int(y); double u = x - i, v = y - j; int64_t k = int64_t(j) * N + i; return std::max(0.0, (h[k] * (1 - u) + h[k + 1] * u) * (1 - v) + (h[k + N] * (1 - u) + h[k + N + 1] * u) * v); }
  bool ok(int i) const { return i >= 0 && i < int(w.planes.size()); }
protected:
  static void _bind_methods() {
#define B(n, ...) ClassDB::bind_method(D_METHOD(#n, ##__VA_ARGS__), &FlightSim::n)
    B(version); B(reset); B(net_host, "name", "side", "most"); B(net_find); B(net_found); B(net_join, "to", "name", "side"); B(net_leave); B(net_practice, "name", "skill"); B(net_line, "delay", "jitter", "loss"); B(net_state); B(net_planes); B(net_notes); B(net_respawn, "x", "alt", "z", "tas", "heading"); B(set_heightmap, "heights", "n", "cell"); B(ground, "x", "z"); B(add_plane, "team"); B(place, "id", "x", "alt", "z", "tas", "heading", "pitch", "parked"); B(settle, "id", "seconds"); B(set_ai, "id", "on", "skill"); B(set_station, "id", "x", "alt", "z"); B(set_controls, "id", "roll", "pitch", "yaw", "help"); B(cold, "id", "degrees"); B(set_switches, "id", "bits"); B(switches, "id"); B(engine_start, "on"); B(engine_says); B(set_levers, "id", "throttle", "wep", "flap", "gear", "brake", "fire", "rpm"); B(set_brakes, "id", "force", "skew"); B(set_trim, "id", "pitch", "yaw", "roll"); B(trim_now, "id"); B(set_autopilot, "id", "on"); B(advance, "delta"); B(basis, "id"); B(position, "id"); B(velocity, "id"); B(readings, "id"); B(surfaces, "id"); B(cables, "id"); B(cut_cable, "id", "which"); B(sections, "id"); B(damage, "id"); B(bullets, "tracers_only"); B(take_events); B(ammo, "id"); B(rearm, "id"); B(repair, "id"); B(alive, "id"); B(score, "id"); B(ai_mode, "id"); B(set_weather, "x", "z", "turbulence"); B(set_unlimited_ammo, "on"); B(lead_point, "id", "target"); B(engine_audio, "id", "frames", "rate", "inside"); B(shot_noise, "kind", "seed", "rate"); B(set_ear, "id", "ahead", "side", "pan", "distance", "echo"); B(break_part, "id", "kind", "side", "from"); B(count); B(set_cover, "cover", "lines", "n", "big"); B(scatter, "x", "z", "size", "spacing", "kind"); B(field_probe, "x", "z"); B(hedges, "x", "z", "size"); B(test_hits, "id", "n"); B(set_detail, "id", "on"); B(systems, "id"); B(cylinders, "id"); B(traces, "id"); B(stress, "id"); B(torn, "id"); B(hurt_element, "id", "element", "amount"); B(hurt_system, "id", "what", "amount"); B(record, "on"); B(replay_length); B(replay_time); B(replay_on); B(replay_begin); B(replay_seek, "time"); B(replay_end); B(predict, "seconds"); B(prediction); B(moves); B(set_flyer, "id", "squadron", "who", "bold"); 
#undef B
  }
public:
  String version() const { return VERSION; }
  int count() const { return int(w.planes.size()); }
  ~FlightSim() { wait(); net_leave(); }
  void reset() { wait(); net_leave(); aheadState = 0; replaying = false; steps.clear(); keys.clear(); first = head = 0; mv = Moves(); for (int &v : moveCount) v = 0; w.planes.clear(); w.bullets.clear(); w.events.clear(); ai.clear(); pilot.clear(); cmd.clear(); ap.clear(); apAlt.clear(); syn.clear(); ears.clear(); crew.clear(); crewChief = AutoStart(); acc = 0; w.ground = [this](double n, double e) { return height(n, e); }; }
  void set_heightmap(const PackedFloat32Array &h, int n, double c) { hm = h; N = n; cell = c; half = (n - 1) * c / 2; reset(); }
  double ground(double x, double z) const { return height(-z, x); }
  int add_plane(int team) { int id = w.add(data, team); ai.emplace_back(); ai.back().rng.s = 991 * (id + 1) + 17; pilot.push_back(0); cmd.push_back({}); ap.emplace_back(); apAlt.push_back(0); syn.push_back(std::make_unique<EngineSynth>(id)); ears.push_back({-0.3, 0, 0, 20, 0}); return id; }
  void place(int id, double x, double alt, double z, double tas, double hdg, double pitch, bool parked) { if (!ok(id)) return; auto &a = *w.planes[id].a; a.repair(); a.place(-z, x, alt, tas, hdg, pitch); a.gear = parked; a.ctl = Controls(); a.ctl.gearDown = parked; a.flap = a.ctl.flap = parked ? 0.4 : 0; a.rpm = parked ? 750 : 2900; a.ctl.throttle = parked ? 0 : 0.75; auto &e = w.planes[id]; e.assist = Assist(); e.lastBy = -1; e.kills = e.shots = e.hits = 0; e.wasDead = e.wasFire = e.wasPilot = e.credited = false; w.rearm(id); ap[id] = AutoPilot(); }
  void settle(int id, double sec) { if (!ok(id)) return; auto &a = *w.planes[id].a; V3 p = a.pos; double t0 = a.time; AutoPilot q; a.burnFuel = false; for (; sec > 0; sec -= DT) { a.step(DT); q.fly(a, DT, 0, -p.z); } a.burnFuel = true; a.pos = p; a.time = t0; w.planes[id].assist.sync(a); }
  void set_ai(int id, bool on, double skill) { if (!ok(id)) return; pilot[id] = on ? 1 : 0; ai[id].skill = skill; ai[id].station = w.planes[id].a->pos; ai[id].homeAlt = std::max(900.0, -w.planes[id].a->pos.z); }
  void set_station(int id, double x, double alt, double z) { if (ok(id)) { ai[id].station = {-z, x, -alt}; ai[id].homeAlt = alt; } }
  void set_controls(int id, double r, double p, double y, bool help) { if (!ok(id)) return; cmd[id] = {r, p, y}; if (pilot[id] == 1 || pilot[id] == 3) return; int m = help ? 2 : 0; if (m == 2 && pilot[id] != 2) w.planes[id].assist.sync(*w.planes[id].a); pilot[id] = m; }
  void set_brakes(int id, double force, double skew) { if (!ok(id) || pilot[id] == 1) return; auto &c = w.planes[id].a->ctl; c.brake = clampd(force, 0, 1); c.skew = clampd(skew, -1, 1); }
  void set_levers(int id, double thr, bool wep, double flap, bool gear, double brake, bool fire, double rpm) { if (!ok(id) || pilot[id] == 1) return; auto &c = w.planes[id].a->ctl; c.throttle = thr; c.wep = wep; c.flap = flap; c.gearDown = gear; c.brake = brake; c.fire = fire; c.rpm = rpm; }
  void set_trim(int id, double p, double y, double r) { if (ok(id)) { auto &c = w.planes[id].a->ctl; c.trimPitch = p; c.trimYaw = y; c.trimRoll = r; } }
  // ---- starting: a stopped engine at a given temperature, and the switches as bits (see Sw in start.hpp)
  void cold(int id, double deg) { if (!ok(id)) return; auto &a = *w.planes[id].a; a.rpm = 0; a.mot = Motor(); a.mot.lit = 0; a.mot.beta = Motor::FINE; a.mot.r.s = 0x51ull * uint64_t(a.pos.x * 7 + a.time * 1000 + 12345) + 99; a.ctl.sw = 0; a.el = Electric(); a.el.bus = 0; auto &s = a.sys; s.fuelP = s.oilP = 0; s.coolT = s.headT = s.coolIn = deg; s.oilT = s.bearingT = s.afterT = deg; s.coolP = 0; s.flapOpen = 0.1; a.gauges(); if (id == 0) crewChief = AutoStart(); touched(); }
  void set_switches(int id, int b) { if (ok(id)) { w.planes[id].a->ctl.sw = unsigned(b); if (id == 0) crewChief.phase = 0; } } int switches(int id) const { return ok(id) ? int(w.planes[id].a->ctl.sw) : 0; }
  void engine_start(bool on) { if (on) crewChief.start(); else crewChief.stop(); } String engine_says() const { return crewChief.busy() ? String(crewChief.says()) : String(); }
  Vector3 trim_now(int id) { if (!ok(id)) return {}; auto &a = *w.planes[id].a; Vector3 t(clampd(a.defl[1] / 0.35, -1, 1), clampd(a.defl[2] / 0.35, -1, 1), clampd(a.defl[0] / 0.2, -1, 1)); set_trim(id, t.x, t.y, t.z); return t; }
  void set_autopilot(int id, bool on) { if (!ok(id)) return; auto &a = *w.planes[id].a; if (on) { pilot[id] = 3; ap[id] = AutoPilot(); ap[id].iPitch = a.out.pitch; ap[id].iElev = a.defl[1]; apAlt[id] = a.out.alt; set_trim(id, 0, 0, 0); } else if (pilot[id] == 3) pilot[id] = 0; touched(); }
  // runs the physics at 240 steps a second and returns how far into the next step we are
  double advance(double delta) { if (peer) return together(); acc += std::min(delta, 0.1); while (acc >= DT) { if (!tick()) { acc = 0; break; } acc -= DT; } return acc; }
  void record(bool on) { rec = on; replaying = false; steps.clear(); keys.clear(); first = head = 0; }
  double replay_length() const { return double(steps.size()) * DT; } double replay_time() const { return double(head - first) * DT + acc; } bool replay_on() const { return replaying; }
  bool replay_begin() { if (replaying || steps.size() < 240 || w.planes.empty()) return false; live = snap(true); replaying = true; replay_seek(0); return true; }
  void replay_seek(double t) { if (!replaying) return; const size_t to = first + std::min(steps.size(), size_t(std::max(0.0, t) / DT)); const Key *k = nullptr; for (auto &q : keys) if (q.at <= to && (!k || q.at >= k->at)) k = &q; if (!k) return; if (head > to || head < k->at) put(*k); while (head < to && tick()) {} w.events.clear(); acc = head < first + steps.size() ? clampd(t - double(to - first) * DT, 0, DT * 0.999) : 0; }
  // back to the moment the replay was opened. Returns how far the replay's end lies from the real one, in metres (0 = exact)
  double replay_end() { if (!replaying) return -1; double off = -1; if (head == live.at) { off = 0; for (size_t i = 0; i < w.planes.size(); i++) off = std::max(off, (w.planes[i].a->pos - live.w.planes[i].a->pos).len()); } put(live); replaying = false; w.events.clear(); acc = 0; return off; }
  void predict(double secs) { if (aheadState == 1 || w.planes.empty()) return; wait(); aheadState = 1; auto c = std::make_shared<Key>(snap(false)); c->w.planes[0].a->sys.detail = false; ahead = std::thread([this, c, secs] { World q; q.ground = [this](double n, double e) { return height(n, e); }; q.load(c->w); for (auto &e : q.planes) e.a->ground = q.ground; q.gun = w.gun; if (c->pilot[0] == 0 || c->pilot[0] == 2) { q.planes[0].assist.sync(*q.planes[0].a); c->pilot[0] = 2; } const Cmd c0 = c->cmd[0]; const int n = int(secs * 120); for (int i = 0; i < n; i++) { const double k = std::exp(-i / 120.0 / 1.5); c->cmd[0] = {c0.roll * k, c0.pitch * k, c0.yaw * k}; run(q, c->ai, c->pilot, c->cmd, c->ap, c->apAlt, 1.0 / 120); q.events.clear(); }
      const auto &a = *q.planes[0].a; Ahead g; g.t = secs; g.alt = a.out.alt; g.ias = a.out.ias; g.hd = a.out.heading; g.g = a.out.gLoad; g.fuel = a.fuelTotal(); g.pitch = a.out.pitch; g.roll = a.out.roll; g.x = a.pos.y; g.z = -a.pos.x; g.alive = q.alive(0); for (size_t i = 1; i < q.planes.size(); i++) g.left += q.planes[i].team != 0 && q.alive(int(i)) && !World::wingless(*q.planes[i].a); guess = g; aheadState = 2; }); }
  Dictionary prediction() { Dictionary d; if (aheadState != 2) return d; wait(); aheadState = 0; d["after"] = guess.t; d["alt"] = guess.alt; d["ias"] = guess.ias; d["heading"] = guess.hd; d["g"] = guess.g; d["fuel"] = guess.fuel; d["pitch"] = guess.pitch; d["roll"] = guess.roll; d["x"] = guess.x; d["z"] = guess.z; d["alive"] = guess.alive; d["left"] = guess.left; return d; }
  Dictionary moves() const { Dictionary d; d["name"] = Moves::name(mv.last); d["kind"] = mv.last; d["age"] = mv.age(); d["g"] = mv.peak; d["height"] = mv.change; PackedInt32Array n; for (int v : moveCount) n.push_back(v); d["count"] = n; return d; }
  // a learning pilot takes this aircraft, as he is now. What he learns later does not change a flight or its replay
  bool set_flyer(int id, const Ref<PilotSquadron> &s, int who, double bold) { Flyer f; if (!ok(id) || s.is_null() || !s->flyer(who, f)) return false; crew.push_back(f.brain); auto &p = ai[id]; p.brain = &crew.back(); const Body b = f.body(bold); p.quick = b.quick; p.steady = b.steady; p.tough = b.tough; p.bold = b.bold; p.skill = 0.8; pilot[id] = 1; return true; }
  Basis basis(int id) const { if (!ok(id)) return {}; const auto &a = *w.planes[id].a; const V3 r = a.w * (a.crashed == Crash::None ? acc : 0); auto g = [&](const V3 &e) { V3 v = a.R.out((e + r.cross(e)).norm()); v += w.planes[id].twist.cross(v); return Vector3(v.y, -v.z, -v.x); }; return Basis(g({0, 1, 0}), -g({0, 0, 1}), -g({1, 0, 0})).orthonormalized(); }
  PackedFloat64Array position(int id) const { PackedFloat64Array o; o.resize(3); if (!ok(id)) return o; const auto &a = *w.planes[id].a; const bool mv = a.crashed == Crash::None; const V3 p = a.pos + a.vel * (mv ? acc : 0) + w.planes[id].shift; o[0] = p.y; o[1] = -p.z; o[2] = -p.x; return o; }
  Vector3 velocity(int id) const { if (!ok(id)) return {}; const V3 &v = w.planes[id].a->vel; return Vector3(v.y, -v.z, -v.x); }
  Dictionary readings(int id) const { Dictionary d; if (!ok(id)) return d; const auto &a = *w.planes[id].a; const auto &o = a.out; d["ias"] = o.ias; d["tas"] = o.V; d["mach"] = o.mach; d["alt"] = o.alt; d["agl"] = o.agl; d["climb"] = o.climb; d["heading"] = o.heading; d["pitch"] = o.pitch; d["roll"] = o.roll; d["g"] = o.gLoad; d["gside"] = o.gSide; d["alpha"] = o.alpha; d["beta"] = o.beta; d["buffet"] = o.buffet; d["map"] = o.map; d["hp"] = o.hp; d["rpm"] = a.rpm; d["fuel_l"] = a.fuel[0]; d["fuel_r"] = a.fuel[1]; d["coolant"] = a.coolantT; d["oil"] = a.oilT; d["on_ground"] = a.onGround; d["crashed"] = int(a.crashed); d["throttle"] = a.ctl.throttle; d["wep"] = a.ctl.wep; d["time"] = a.time; d["firing"] = a.ctl.fire && w.ammo(id) > 0; d["blower"] = a.blower; d["yaw_rate"] = a.w.z; d["x"] = a.pos.y; d["z"] = -a.pos.x; return d; }
  PackedFloat32Array surfaces(int id) const { PackedFloat32Array o; o.resize(16); if (!ok(id)) return o; const auto &a = *w.planes[id].a; o[0] = a.defl[0]; o[1] = a.defl[1]; o[2] = a.defl[2]; o[3] = a.flap; o[4] = a.gear; o[5] = a.rpm; for (int i = 0; i < 3; i++) { o[6 + i] = a.strut[i]; o[9 + i] = a.frame.legOff[i] ? 2 : a.flat[i] ? 1 : 0; o[12 + i] = a.squash[i]; } o[15] = a.sys.flapOpen; return o; } // then the three shock struts in metres, and 1 for a flat tyre, 2 for a leg that is gone, how far each tyre is pressed in, and how far the radiator door is open
  // the eleven cables of Damage::cut: how far each has run (-1 to 1 of its travel) and whether it is shot through, then the tabs
  PackedFloat32Array cables(int id) const { PackedFloat32Array o; o.resize(22); if (!ok(id)) return o; const auto &a = *w.planes[id].a; const auto &m = a.dmg; const double e = a.defl[1], r = a.defl[2], t[3] = {m.cut[8] ? m.held[0] : a.ctl.trimPitch, m.cut[9] ? m.held[1] : a.ctl.trimYaw, m.cut[10] ? m.held[2] : a.ctl.trimRoll}, go[11] = {-e, -e, e, e, r, -r, a.defl[0], a.defl[0], t[0], t[1], t[2]}; for (int i = 0; i < 11; i++) { o[i] = float(go[i]); o[11 + i] = m.cut[i]; } return o; }
  void cut_cable(int id, int which) { if (ok(id) && which >= 0 && which < 11) { auto &a = *w.planes[id].a; a.dmg.snap(which, which == 8 ? a.ctl.trimPitch : which == 9 ? a.ctl.trimYaw : a.ctl.trimRoll); } } // for tests
  PackedFloat32Array sections(int id) const { PackedFloat32Array o; if (!ok(id)) return o; for (auto &s : w.planes[id].a->sec) o.push_back(s.gone ? -1.0f : float(s.skin)); o.push_back(w.planes[id].a->torn ? -1.0f : 1.0f); return o; } // the last one is the engine
  Dictionary damage(int id) const { Dictionary d; if (!ok(id)) return d; const auto &m = w.planes[id].a->dmg; d["engine"] = m.engine; d["engine_dead"] = m.engineDead; d["coolant"] = m.coolant; d["coolant_leak"] = m.coolantLeak; d["oil"] = m.oil; d["oil_leak"] = m.oilLeak; d["fuel_leak_l"] = m.fuelLeak[0]; d["fuel_leak_r"] = m.fuelLeak[1]; d["pilot"] = m.pilot; d["fire"] = m.fire; d["hits"] = m.hits; d["aileron"] = m.aileron; d["elevator"] = m.elevator; d["rudder"] = m.rudder; d["gear_stuck"] = m.gearStuck; PackedFloat32Array q; for (float v : m.part) q.push_back(v); d["parts"] = q; return d; }
  PackedVector3Array bullets(bool tr) const { PackedVector3Array o; for (auto &b : w.bullets) { if (tr && !b.tracer) continue; const V3 p = b.pos + b.vel * acc; o.push_back(Vector3(p.y, -p.z, -p.x)); o.push_back(Vector3(b.vel.y, -b.vel.z, -b.vel.x)); o.push_back(Vector3(b.age, b.owner, 0)); } return o; }
  PackedFloat32Array take_events() { PackedFloat32Array o; for (auto &e : w.events) { o.push_back(float(int(e.type))); o.push_back(e.id); o.push_back(e.a); o.push_back(e.b); o.push_back(e.pos.y); o.push_back(-e.pos.z); o.push_back(-e.pos.x); o.push_back(e.by); } w.events.clear(); return o; }
  int ammo(int id) const { return ok(id) ? w.ammo(id) : 0; }
  void rearm(int id) { if (ok(id)) w.rearm(id); }
  void repair(int id) { if (ok(id)) w.planes[id].a->repair(); }
  bool alive(int id) const { return ok(id) && w.alive(id) && !World::wingless(*w.planes[id].a); }
  Vector3 score(int id) const { return ok(id) ? Vector3(w.planes[id].kills, w.planes[id].shots, w.planes[id].hits) : Vector3(); }
  int ai_mode(int id) const { return ok(id) ? int(ai[id].mode) : 0; }
  void set_weather(double x, double z, double t) { if (peer && !peer->hosting) return; /* the host decides */ w.wx.wind = {-z, x, 0}; w.wx.turbulence = t; touched(); }
  void set_unlimited_ammo(bool b) { w.unlimitedAmmo = b; }
  void break_part(int id, int kind, int side, int from) { if (ok(id)) { w.planes[id].a->breakOff(kind, side, from); touched(); } }
  PackedByteArray cov, lin; int cn = 0, bn = 0;
  void set_cover(const PackedByteArray &c, const PackedByteArray &l, int n, int b) { cov = c; lin = l; cn = n; bn = b; }
  Vector2 field_probe(double x, double z) const { FieldInfo f = fieldAt(x, z); return Vector2(f.hedge, float(f01(f.id))); }
  double cover(double x, double z, int ch) const { double u = clampd((x + half) / cell, 0, cn - 1.001), v = clampd((z + half) / cell, 0, cn - 1.001); int i = int(u), j = int(v); u -= i; v -= j; const uint8_t *p = cov.ptr(); auto g = [&](int a, int b) { return p[(int64_t(b) * cn + a) * 4 + ch] / 255.0; }; return (g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v; }
  double line(double x, double z, int ch) const { double span = cn * cell; int i = int(clampd((x + half) / span * bn + 0.5, 0, bn - 1)), j = int(clampd((z + half) / span * bn + 0.5, 0, bn - 1)); return lin.ptr()[(int64_t(j) * bn + i) * 2 + ch] / 255.0; }
  // Trees for one square of land, as a ready MultiMesh buffer (transform rows plus four random numbers). kind 0 and 1: two sorts of tree
  PackedFloat32Array scatter(double x0, double z0, double size, double sp, int kind) const {
    PackedFloat32Array o; if (!cn) return o; std::vector<float> v; const int i0 = int(std::floor(x0 / sp)), j0 = int(std::floor(z0 / sp)), n = int(std::round(size / sp)); const double keep = (8.5 * 8.5) / (sp * sp), grow = std::min(1.25, std::sqrt(sp / 8.5));
    for (int j = j0; j < j0 + n; j++) for (int i = i0; i < i0 + n; i++) { const uint32_t h = fhash(i, j, 21), h2 = fhash(i, j, 22), h3 = fhash(i, j, 23); if (int(h3 & 7) < 3 ? kind != 1 : kind != 0) continue; double x = (i + 0.08 + 0.84 * f01(h)) * sp, z = (j + 0.08 + 0.84 * f01(h2)) * sp; const double g0 = height(-z, x); if (g0 < 3.5) continue; const double wd = cover(x, z, 0); double s = 0; const double u = f01(h3);
        if (wd > 0.5) s = 11.5 + 7 * f01(fhash(i, j, 24)) - 4.5 * (wd < 0.75); else { if (std::max(std::fabs(x), std::fabs(z) / 1.1) < 1330) continue; const double vb = cover(x, z, 2); FieldInfo f = fieldAt(x, z); if (f.hedge < sp * 0.55 && u < 0.20 / keep * 0.9 && g0 < 170) { const double e = 1.5, gx = fieldAt(x + e, z).hedge - f.hedge, gz = fieldAt(x, z + e).hedge - f.hedge, l = std::hypot(gx, gz); if (l > 1e-6) { x -= gx / l * f.hedge; z -= gz / l * f.hedge; } s = u < 0.035 / keep ? 14 + 4 * f01(fhash(i, j, 24)) : 5 + 6 * f01(fhash(i, j, 24)); } else if (vb > 0.2 && u < 0.10 / keep) s = 5 + 6 * f01(fhash(i, j, 24)); else if (cover(x, z, 1) > 0.80 && u < 0.10) s = 7 + 5 * f01(fhash(i, j, 24)); if (s > 0) { const double d = 8, sl = std::hypot(height(-z, x + d) - g0, height(-z - d, x) - g0) / d; if (sl > 0.16) continue; } }
        if (s <= 0 || line(x, z, 0) * 80 < 5.5 || line(x, z, 1) > 0.25) continue; const double y = height(-z, x), a = 6.2832 * f01(fhash(i, j, 25)), w = s * (0.85 + 0.3 * f01(fhash(i, j, 26))) * grow, c = std::cos(a) * w, sn = std::sin(a) * w; const float q[16] = {float(c), 0, float(sn), float(x - x0), 0, float(s), 0, float(y - 0.25), float(-sn), 0, float(c), float(z - z0), float(f01(fhash(i, j, 27))), float(f01(fhash(i, j, 28))), float(s), 0}; v.insert(v.end(), q, q + 16); }
    o.resize(v.size()); if (!v.empty()) memcpy(o.ptrw(), v.data(), v.size() * 4); return o; }
  // Bushes standing on the hedge lines, for the land close to the camera
  PackedFloat32Array hedges(double x0, double z0, double size) const {
    PackedFloat32Array o; if (!cn) return o; std::vector<float> v; const double sp = 2.3; const int i0 = int(std::floor(x0 / sp)), j0 = int(std::floor(z0 / sp)), n = int(std::round(size / sp));
    for (int j = j0; j < j0 + n; j++) for (int i = i0; i < i0 + n; i++) { double x = (i + 0.5) * sp, z = (j + 0.5) * sp; const double g0 = height(-z, x); if (g0 < 3.5 || g0 > 170 || cover(x, z, 0) > 0.5 || std::max(std::fabs(x), std::fabs(z) / 1.1) < 1330) continue; const FieldInfo f = fieldAt(x, z); if (f.hedge > sp * 0.62) continue; if (line(x, z, 0) * 80 < 5.0 || line(x, z, 1) > 0.25 || cover(x, z, 2) > 0.3) continue;
      const double e = 0.6, gx = fieldAt(x + e, z).hedge - f.hedge, gz = fieldAt(x, z + e).hedge - f.hedge, l = std::hypot(gx, gz); if (l > 1e-6) { x -= gx / l * f.hedge; z -= gz / l * f.hedge; } const double r = f01(fhash(i, j, 41)), s = 1.7 + 1.0 * r, a = 6.2832 * f01(fhash(i, j, 42)), w = 3.4 + 0.9 * f01(fhash(i, j, 43)), c = std::cos(a) * w, sn = std::sin(a) * w; const float q[16] = {float(c), 0, float(sn), float(x - x0), 0, float(s * 1.25), 0, float(height(-z, x) - s * 0.33), float(-sn), 0, float(c), float(z - z0), float(f01(fhash(i, j, 44)) * 0.6), float(0.25 + 0.4 * r), float(s), 0}; v.insert(v.end(), q, q + 16); }
    o.resize(v.size()); if (!v.empty()) memcpy(o.ptrw(), v.data(), v.size() * 4); return o; }
  // a burst from behind, for tests and pictures
  void test_hits(int id, int n) { if (!ok(id)) return; auto &a = *w.planes[id].a; for (int k = 0; n > 0 && k < 9999; k++) { ww2::Bullet b; b.owner = -1; b.age = 0; b.tracer = false; const ww2::V3 t{-0.8 + 1.6 * w.rng.n(), 1.8 * w.rng.n(), 0.5 * w.rng.n()}, u = ww2::V3{1, 0.05 * w.rng.n(), 0.18}.norm(); b.pos = a.pos + a.R.out(t + u * 5); b.prev = a.pos + a.R.out(t - u * 9); b.vel = a.vel + a.R.out(u) * 780; if (w.strike(id, b, 0)) n--; } touched(); }
  // ---- the inside of the aircraft. Pressures in lb/sq in, temperatures in C, flows in US gallons a minute, as on the real gauges
  void set_detail(int id, bool on) { if (ok(id)) w.planes[id].a->sys.detail = on; }
  std::array<float, 12> bangs(const Aircraft &a, int) const { std::array<float, 12> o; const auto &c = a.sys.core; for (int k = 0; k < 12; k++) { const int i = v1650::ORDER[k]; o[k] = a.sys.detail && c.g[12].lastWork > 100 ? float(clampd(c.g[i].lastWork / c.g[12].lastWork, 0.05, 1.1)) : float(std::max(0.05, a.sys.cyl[i].worth())); } return o; }
  Dictionary systems(int id) const { Dictionary d; if (!ok(id)) return d; const auto &a = *w.planes[id].a; const auto &s = a.sys; d["torn"] = a.torn; d["loose"] = 1 - std::min(a.frame.hold[0], a.frame.hold[1]);
    d["oil_psi"] = s.oilP / PSI; d["oil_c"] = s.oilT; d["oil_flow"] = s.oilFlow / GPM; d["oil_level"] = s.oilLevel(); d["bearing"] = s.bearing; d["bearing_c"] = s.bearingT; d["cool_psi"] = s.coolP / PSI; d["cool_c"] = s.coolT; d["cool_in_c"] = s.coolIn; d["cool_flow"] = s.coolFlow / GPM; d["cool_level"] = s.coolLevel(); d["boil_c"] = s.boilT; d["steam"] = s.steam; d["head_c"] = s.headT; d["flap"] = s.flapOpen;
    d["after_c"] = s.afterT; d["after_flow"] = s.afterFlow / GPM; d["after_level"] = s.after / Plant::AFTER; PackedFloat32Array t, p; for (int i = 0; i < 4; i++) { t.push_back(float(s.airT[i] - 273.15)); p.push_back(float(s.airP[i] / 3386.39)); } d["air_c"] = t; d["air_inhg"] = p; d["fuel_psi"] = s.fuelP / PSI; d["fuel_flow"] = s.fuelFlow / GPM * 60; d["hyd_psi"] = s.hydP / PSI; d["hyd_level"] = s.hydLevel(); d["hyd_flow"] = s.hydFlow / GPM; d["o2_psi"] = s.o2 / PSI; d["cool_leak"] = s.coolHole > 0; d["oil_leak"] = s.oilLineHole + s.oilTankHole > 0; d["hyd_leak"] = s.hydHole > 0; d["fuel_cut"] = s.fuelHole > 0; d["after_leak"] = s.afterHole > 0;
    d["theta"] = std::fmod(s.core.theta + a.rpm * 6 * acc, 720.0); d["ratio"] = s.ratio; d["brake_hp"] = s.core.brakeHp(a.rpm, a.blower == 1); d["indicated_hp"] = s.core.indicated; d["torque"] = s.core.torque; d["swing"] = s.core.swing; double pk = 0; for (int i = 0; i < 12; i++) pk = std::max(pk, s.core.g[i].lastPeak); d["peak_psi"] = pk / PSI; d["air_flow"] = s.core.airflow; d["g_worst"] = a.frame.worst; d["worst_at"] = a.frame.worstAt; d["lit"] = a.mot.lit; d["pops"] = a.mot.pops; d["wet"] = a.mot.wet / a.mot.need(s.coolT); d["blade"] = a.mot.beta; d["volts"] = a.el.bus; d["amps"] = a.el.genA; d["batt_amps"] = a.el.battA; d["batt"] = a.el.soc; d["batt_ok"] = a.el.battOk; d["gen_ok"] = a.el.genOk; d["starter"] = a.el.starterA; d["load_amps"] = a.el.load; d["horn"] = horn(a); return d; }
  static bool horn(const Aircraft &a) { return !a.onGround && a.gear < 0.999 && a.ctl.throttle < 0.22 && a.el.bus > 12 && !(a.ctl.sw & HORNOFF); }
  PackedFloat32Array cylinders(int id) const { PackedFloat32Array o; if (!ok(id)) return o; for (auto &c : w.planes[id].a->sys.cyl) { o.push_back(float(c.worth())); o.push_back(float(c.seal)); o.push_back(float(c.spark)); o.push_back(float(c.hole / HOLE50)); } return o; }
  // the last full cycle of every cylinder: pressure (lb/sq in) and temperature (K) for each 4 degrees, counted from its own firing top
  PackedFloat32Array traces(int id) const { PackedFloat32Array o; if (!ok(id)) return o; o.resize(12 * 180 * 2); float *q = o.ptrw(); const auto &c = w.planes[id].a->sys.core; for (int i = 0; i < 12; i++) for (int k = 0; k < 180; k++) { *q++ = c.tp[i][k] / float(PSI); *q++ = c.tT[i][k]; } return o; }
  PackedFloat32Array stress(int id) const { PackedFloat32Array o; if (!ok(id)) return o; const auto &f = w.planes[id].a->frame; o.resize(Airframe::N * 2); float *q = o.ptrw(); for (int i = 0; i < Airframe::N; i++) { q[i] = f.load[i]; q[Airframe::N + i] = f.left[i]; } return o; }
  // skin strips that are gone: for each of the six strips one number, with a bit for every bay (left wing 0-10, right wing 11-21)
  PackedInt32Array torn(int id) const { PackedInt32Array o; o.resize(12); if (!ok(id)) return o; const auto &f = w.planes[id].a->frame; for (int k = 0; k < 12; k++) { int b = 0; for (int i = 0; i < Airframe::WB; i++) if (f.left[Airframe::wing(k / 6, i, 6 + k % 6)] <= 0) b |= 1 << i; o.set(k, b); } return o; }
  void hurt_element(int id, int e, double k) { if (ok(id) && e >= 0 && e < Airframe::N) { w.planes[id].a->frame.hurt(e, k); touched(); } }
  void hurt_system(int id, const String &n, double k) { if (!ok(id)) return; auto &s = w.planes[id].a->sys; if (n == "coolant") s.coolHole += HOLE50 * k; else if (n == "oil") s.oilLineHole += HOLE50 * k; else if (n == "hydraulic") s.hydHole += 1.2e-5 * k; else if (n == "fuel") s.fuelHole += HOLE50 * k; else if (n.begins_with("cyl")) s.cyl[int(clampd(double(n.substr(3).to_int()), 0, 11))].hole += HOLE50 * k; touched(); }
  // where to aim to hit a target, as a direction from the shooter (Godot axes)
  Vector3 lead_point(int id, int t) const { if (!ok(id) || !ok(t)) return {}; const auto &a = *w.planes[id].a, &b = *w.planes[t].a; V3 d = b.pos - a.pos; double T = w.flightTime(d.len(), a.out.rho / 1.225); V3 p = d + (b.vel - a.vel) * T - V3{0, 0, 0.5 * G0 * T * T * 0.6}; return Vector3(p.y, -p.z, -p.x); }
  PackedVector2Array engine_audio(int id, int n, double rate, bool inside) { PackedVector2Array o; o.resize(n); if (!ok(id)) return o; const auto &a = *w.planes[id].a; const auto b = bangs(a, id); EngineSynth::Hear h; h.rpm = a.crashed != Crash::None ? 0 : a.rpm; h.map = a.out.map; h.ias = a.out.ias; h.buffet = a.out.buffet; h.gear = a.gear; h.flap = a.flap; h.health = a.dmg.engineDead ? 0 : a.dmg.engine; h.bang = b.data(); h.inside = inside; h.roll = a.onGround ? a.out.V : 0; h.lit = a.dmg.engineDead ? 1 : a.mot.lit; h.fired = a.mot.fired.data(); h.starter = a.el.starterA; h.volts = a.el.bus; h.pump = (a.ctl.sw & BOOST) && (a.ctl.sw & FUEL); h.horn = id == 0 && horn(a); h.tip = std::hypot(PI * a.rpm * a.data.engine.gear / 60 * a.data.prop.diameter, a.out.V) / 335; const auto &e = ears[id]; h.ahead = e[0]; h.side = e[1]; h.pan = e[2]; h.dist = e[3]; h.echo = e[4]; h.slip = a.out.beta; h.high = a.blower == 1; syn[id]->render(reinterpret_cast<float *>(o.ptrw()), n, rate, h); return o; }
  PackedVector2Array shot_noise(int kind, int seed, double rate) { PackedVector2Array o; const int n = int(shotLength(kind) * rate); o.resize(n); renderShot(reinterpret_cast<float *>(o.ptrw()), n, rate, seed, kind); return o; }
  // where the ear is, for the next piece of engine sound: ahead, side, pan, distance in metres, delay of the echo from the ground
  void set_ear(int id, double ahead, double side, double pan, double dist, double echo) { if (ok(id)) ears[id] = {ahead, side, pan, dist, echo}; }
};
static void init_mod(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) { GDREGISTER_CLASS(PilotSquadron); GDREGISTER_CLASS(FlightSim); GDREGISTER_CLASS(FlightSticks); GDREGISTER_CLASS(DiscordPresence); } }
static void exit_mod(ModuleInitializationLevel) {}
// Screen recorders (OBS, Bandicam) and overlays hook themselves into the graphics driver of every Vulkan program. All four
// crashes seen so far had two of them loaded. The library is loaded before the graphics start, so they can be asked to stay out here.
static void keepHooksOut() {
#ifdef _WIN32
  wchar_t dir[MAX_PATH] = {}; if (GetEnvironmentVariableW(L"APPDATA", dir, MAX_PATH)) { std::wstring p = std::wstring(dir) + L"\\Godot\\app_userdata\\WW2 Flight Test Bed\\settings.json"; if (FILE *f = _wfopen(p.c_str(), L"rb")) { std::string s(65536, '\0'); s.resize(fread(&s[0], 1, s.size(), f)); fclose(f); const size_t k = s.find("\"recorders\""); if (k != std::string::npos && s.find("true", k) < s.find_first_of(",}", k)) return; } }
  SetEnvironmentVariableW(L"VK_LOADER_LAYERS_DISABLE", L"~implicit~"); SetEnvironmentVariableW(L"DISABLE_VULKAN_OBS_CAPTURE", L"1");
#else
  setenv("VK_LOADER_LAYERS_DISABLE", "~implicit~", 0); if (getenv("WW2_TRACE")) fprintf(stderr, "hooks kept out\n");
#endif
}
extern "C" GDExtensionBool GDE_EXPORT ww2_init(GDExtensionInterfaceGetProcAddress p, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) { keepHooksOut(); godot::GDExtensionBinding::InitObject o(p, l, r); o.register_initializer(init_mod); o.register_terminator(exit_mod); o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return o.init(); }
