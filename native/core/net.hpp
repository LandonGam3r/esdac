// Multiplayer. Every computer flies its own aircraft, and flies the others too, with the same flight model, from the last
// thing their owners said. One of them is the host: it passes everything on and checks what it is told.
// No engine code and no sockets here: bytes go through a Link (udp.hpp for real ones, MemNet below for tests).
// Privacy: this file never sees an address, only the numbers a Link gives to its connections.
#pragma once
#include <array>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <string>
#include <vector>
#include <functional>
#include <random>
#include "combat.hpp"
#include "p51d_data.hpp"
namespace ww2 {
namespace net {
constexpr int PROTOCOL = 2; // raise it with every change to a message: other versions are refused with a clear reason
constexpr double TICK = 1.0 / 240; constexpr int MAXPLANES = 48, NOONE = 63; constexpr size_t MTU = 1150;
using Bytes = std::vector<uint8_t>;
// SipHash-2-4 (Aumasson and Bernstein): a short keyed hash. Without the key nobody can work out the answer for another address
inline uint64_t sip(const uint64_t key[2], uint64_t a, uint64_t b) { uint64_t v0 = key[0] ^ 0x736f6d6570736575ull, v1 = key[1] ^ 0x646f72616e646f6dull, v2 = key[0] ^ 0x6c7967656e657261ull, v3 = key[1] ^ 0x7465646279746573ull; auto rot = [](uint64_t x, int n) { return x << n | x >> (64 - n); };
  auto round = [&](int n) { for (; n > 0; n--) { v0 += v1; v1 = rot(v1, 13); v1 ^= v0; v0 = rot(v0, 32); v2 += v3; v3 = rot(v3, 16); v3 ^= v2; v0 += v3; v3 = rot(v3, 21); v3 ^= v0; v2 += v1; v1 = rot(v1, 17); v1 ^= v2; v2 = rot(v2, 32); } }; for (uint64_t m : {a, b, uint64_t(16) << 56}) { v3 ^= m; round(2); v0 ^= m; } v2 ^= 0xff; round(4); return v0 ^ v1 ^ v2 ^ v3; }
inline uint32_t dice() { static thread_local std::random_device d; return uint32_t(d()); } // the system's own random numbers

// ---------------------------------------------------------------- numbers in as few bits as they need
struct Writer { Bytes b; int free = 0;
  void bits(uint64_t v, int n) { while (n > 0) { if (!free) { b.push_back(0); free = 8; } const int k = std::min(n, free); b.back() |= uint8_t(((v >> (n - k)) & ((1u << k) - 1)) << (free - k)); free -= k; n -= k; } }
  void num(double x, double lo, double hi, int n) { const double m = double((1ull << n) - 1); if (!std::isfinite(x)) x = lo; bits(uint64_t(std::llround((clampd(x, lo, hi) - lo) / (hi - lo) * m)), n); }
  void text(const std::string &s, size_t most) { const size_t n = std::min(s.size(), most); bits(n, 8); for (size_t i = 0; i < n; i++) bits(uint8_t(s[i]), 8); }
};
struct Reader { const uint8_t *p; size_t n; size_t at = 0; bool bad = false; // reads zeros past the end and remembers it: nothing sent can make it leave the packet
  Reader(const uint8_t *d, size_t len) : p(d), n(len * 8) {}
  uint64_t bits(int k) { if (at + size_t(k) > n) { bad = true; at = n; return 0; } uint64_t v = 0; for (; k > 0; k--, at++) v = v << 1 | (p[at / 8] >> (7 - at % 8) & 1); return v; }
  double num(double lo, double hi, int k) { return lo + double(bits(k)) / double((1ull << k) - 1) * (hi - lo); }
  std::string text(size_t most) { const size_t k = bits(8); if (k > most) { bad = true; return {}; } std::string s; for (size_t i = 0; i < k; i++) s += char(bits(8)); return bad ? std::string() : s; }
};
// a name others can read: plain text, no control signs, not empty
inline std::string tidy(const std::string &s) { std::string o; for (unsigned char c : s) if (c >= 32 && c != 127 && c != '[' && c != ']') o += char(c); while (!o.empty() && o.front() == ' ') o.erase(0, 1); if (o.size() > 24) { o.resize(24); while (!o.empty() && (o.back() & 0xC0) == 0x80) o.pop_back(); if (!o.empty() && (o.back() & 0x80)) o.pop_back(); } while (!o.empty() && o.back() == ' ') o.pop_back(); return o.empty() ? "Pilot" : o; }

// ---------------------------------------------------------------- what is said about an aircraft
struct State { int id = 0, life = 0; double at = 0; V3 pos, vel, w; double q[4] = {1, 0, 0, 0}; Controls c; double gear = 0, flap = 0, rpm = 0, fuel = 1, defl[3] = {0, 0, 0}; // at: seconds on the host's clock
  static State of(const Aircraft &a, int id, int life, double at) { State s; s.id = id; s.life = life; s.at = at; s.pos = a.pos; if (a.crashed == Crash::None) { s.vel = a.vel; s.w = a.w; } /* a wreck lies still */ for (int i = 0; i < 4; i++) s.q[i] = a.q[i]; s.c = a.ctl; s.gear = a.gear; s.flap = a.flap; s.rpm = a.rpm; s.fuel = a.fuelTotal() / a.data.fuel; for (int i = 0; i < 3; i++) s.defl[i] = a.defl[i]; return s; }
  void put(Writer &o) const { o.bits(id, 6); o.bits(life & 7, 3); o.bits(uint64_t(std::llround(std::max(0.0, at) * 10000)), 36);
    for (double v : {pos.x, pos.y}) o.num(v, -80000, 80000, 25); o.num(pos.z, -16000, 1000, 22); for (double v : {vel.x, vel.y, vel.z}) o.num(v, -330, 330, 17); for (double v : {w.x, w.y, w.z}) o.num(v, -10, 10, 14);
    int big = 0; for (int i = 1; i < 4; i++) if (std::fabs(q[i]) > std::fabs(q[big])) big = i; const double sg = q[big] < 0 ? -1 : 1; o.bits(big, 2); for (int i = 0; i < 4; i++) if (i != big) o.num(q[i] * sg, -0.70711, 0.70711, 15); // the largest follows from the other three
    for (double v : {c.roll, c.pitch, c.yaw}) o.num(v, -1, 1, 11); for (double v : {c.trimPitch, c.trimYaw, c.trimRoll}) o.num(v, -1, 1, 8); for (double v : defl) o.num(v, -1, 1, 10); o.num(c.throttle, 0, 1, 8); o.num(c.rpm, 1000, 3200, 7); o.num(c.flap, 0, 1, 5); o.num(c.brake, 0, 1, 3); o.bits(c.wep, 1); o.bits(c.gearDown, 1); o.bits(c.fire, 1); o.bits(c.sw & 0xFFFF, 16);
    o.num(gear, 0, 1, 6); o.num(flap, 0, 1, 6); o.num(rpm, 0, 4000, 10); o.num(fuel, 0, 1.5, 8); }
  static State get(Reader &i) { State s; s.id = int(i.bits(6)); s.life = int(i.bits(3)); s.at = double(i.bits(36)) / 10000;
    s.pos.x = i.num(-80000, 80000, 25); s.pos.y = i.num(-80000, 80000, 25); s.pos.z = i.num(-16000, 1000, 22); for (double *v : {&s.vel.x, &s.vel.y, &s.vel.z}) *v = i.num(-330, 330, 17); for (double *v : {&s.w.x, &s.w.y, &s.w.z}) *v = i.num(-10, 10, 14);
    const int big = int(i.bits(2)); double k = 0; for (int j = 0; j < 4; j++) if (j != big) { s.q[j] = i.num(-0.70711, 0.70711, 15); k += s.q[j] * s.q[j]; } s.q[big] = std::sqrt(std::max(0.0, 1 - k)); const double n = std::sqrt(k + s.q[big] * s.q[big]); for (double &v : s.q) v /= n;
    for (double *v : {&s.c.roll, &s.c.pitch, &s.c.yaw}) *v = i.num(-1, 1, 11); for (double *v : {&s.c.trimPitch, &s.c.trimYaw, &s.c.trimRoll}) *v = i.num(-1, 1, 8); for (double &v : s.defl) v = i.num(-1, 1, 10); s.c.throttle = i.num(0, 1, 8); s.c.rpm = i.num(1000, 3200, 7); s.c.flap = i.num(0, 1, 5); s.c.brake = i.num(0, 1, 3); s.c.wep = i.bits(1); s.c.gearDown = i.bits(1); s.c.fire = i.bits(1); s.c.sw = unsigned(i.bits(16));
    s.gear = i.num(0, 1, 6); s.flap = i.num(0, 1, 6); s.rpm = i.num(0, 4000, 10); s.fuel = i.num(0, 1.5, 8); return s; }
  void set(Aircraft &a) const { a.pos = pos; a.vel = vel; a.w = w; for (int i = 0; i < 4; i++) a.q[i] = q[i]; a.ctl = c; a.gear = gear; a.flap = flap; if (std::fabs(a.rpm - rpm) > 40) a.rpm = rpm; for (int i = 0; i < 3; i++) a.defl[i] = defl[i]; const double f = fuel * a.data.fuel; a.mass += f - a.fuelTotal(); const double all = a.fuelTotal(); for (double &t : a.fuel) t = all > 1 ? t * f / all : f / 2; a.rot(); }
};
// how an aircraft is doing: only sent when it changes
struct Cond { int life = 0; std::array<uint8_t, 32> skin{}; int n = 0, fire = 0, cool = 0, oil = 0, leak[2] = {0, 0}, pilot = 31, grip[3] = {7, 7, 7}, down = 0, by = NOONE; bool dead = false, torn = false, awake = true, out = false; // out: destroyed or without a living pilot
  bool operator==(const Cond &o) const { return life == o.life && skin == o.skin && fire == o.fire && cool == o.cool && oil == o.oil && leak[0] == o.leak[0] && leak[1] == o.leak[1] && pilot == o.pilot && awake == o.awake && grip[0] == o.grip[0] && grip[1] == o.grip[1] && grip[2] == o.grip[2] && down == o.down && by == o.by && dead == o.dead && torn == o.torn; }
  static Cond of(const Aircraft &a, int life, int by) { Cond c; c.life = life; c.n = std::min<int>(32, int(a.sec.size())); for (int i = 0; i < c.n; i++) c.skin[i] = a.sec[i].gone ? 0 : uint8_t(1 + std::lround(clampd(a.sec[i].skin, 0, 1) * 14)); const auto &d = a.dmg; auto q = [](double v) { return int(std::ceil(clampd(v, 0, 1) * 15)); }; c.fire = q(d.fire); c.cool = q(d.coolantLeak); c.oil = q(d.oilLeak); c.leak[0] = q(d.fuelLeak[0] / 4); c.leak[1] = q(d.fuelLeak[1] / 4); c.pilot = int(std::lround(clampd(d.pilot, 0, 1) * 31)); c.awake = a.awake; for (int i = 0; i < 3; i++) c.grip[i] = int(std::lround(clampd(a.grip[i], 0, 1) * 7)); c.down = int(a.crashed); c.by = by; c.dead = d.engineDead; c.torn = a.torn; return c; }
  void put(Writer &o) const { o.bits(life & 7, 3); o.bits(n, 6); for (int i = 0; i < n; i++) o.bits(skin[i], 4); for (int v : {fire, cool, oil, leak[0], leak[1]}) o.bits(v, 4); o.bits(pilot, 5); o.bits(awake, 1); for (int v : grip) o.bits(v, 3); o.bits(down, 4); o.bits(by, 6); o.bits(dead, 1); o.bits(torn, 1); }
  static Cond get(Reader &i) { Cond c; c.life = int(i.bits(3)); c.n = int(i.bits(6)); if (c.n > 32) { i.bad = true; c.n = 0; } for (int k = 0; k < c.n; k++) c.skin[k] = uint8_t(i.bits(4)); for (int *v : {&c.fire, &c.cool, &c.oil, &c.leak[0], &c.leak[1]}) *v = int(i.bits(4)); c.pilot = int(i.bits(5)); c.awake = i.bits(1); for (int &v : c.grip) v = int(i.bits(3)); c.down = int(i.bits(4)); if (c.down > int(Crash::Numerical)) i.bad = true; c.by = int(i.bits(6)); c.dead = i.bits(1); c.torn = i.bits(1); return c; }
};
struct Hit { int by = 0, target = 0, life = 0; V3 p0, u; double speed = 0; // where a bullet meets an aircraft, in that aircraft's own axes
  void put(Writer &o) const { o.bits(by, 6); o.bits(target, 6); o.bits(life & 7, 3); for (double v : {p0.x, p0.y, p0.z}) o.num(v, -20, 20, 15); for (double v : {u.x, u.y, u.z}) o.num(v, -1, 1, 14); o.num(speed, 0, 1500, 11); }
  static Hit get(Reader &i) { Hit h; h.by = int(i.bits(6)); h.target = int(i.bits(6)); h.life = int(i.bits(3)); for (double *v : {&h.p0.x, &h.p0.y, &h.p0.z}) *v = i.num(-20, 20, 15); for (double *v : {&h.u.x, &h.u.y, &h.u.z}) *v = i.num(-1, 1, 14); h.speed = i.num(0, 1500, 11); if (h.u.len() < 0.5) i.bad = true; h.u = h.u.norm(); return h; }
};

// ---------------------------------------------------------------- the line
struct Datagram { int from = 0; Bytes b; double at = 0; }; // at: when it came in, on this computer's clock
struct Link { virtual ~Link() = default; virtual void send(int to, const Bytes &b) = 0; virtual bool recv(Datagram &d) = 0; virtual void drop(int) {} virtual void hold(int) {} }; // hold: a real player, keep his place; drop: forget him
struct Line { double delay = 0, back = -1, jitter = 0, loss = 0, twice = 0; }; // seconds one way (back: the other way, when it differs), then parts of one
// several computers inside one program, with a line between them as bad as asked
class MemNet { struct Item { double due; int to; Datagram d; }; std::vector<Item> air; Rng r; public: double now = 0; Line line; long sent = 0, bytes = 0, lost = 0;
  struct End : Link { MemNet *n; int me; End(MemNet *m, int i) : n(m), me(i) {} void send(int to, const Bytes &b) override { n->post(me, to, b); } bool recv(Datagram &d) override { return n->take(me, d); } };
  void post(int from, int to, const Bytes &b) { sent++; bytes += long(b.size()) + 28; if (r.u() < line.loss) { lost++; return; } const double base = from > to && line.back >= 0 ? line.back : line.delay; for (int k = r.u() < line.twice ? 2 : 1; k > 0; k--) { Item i; i.due = now + base + line.jitter * std::fabs(r.n()); i.to = to; i.d = {from, b, i.due}; air.push_back(std::move(i)); } }
  bool take(int me, Datagram &d) { int best = -1; for (int i = 0; i < int(air.size()); i++) if (air[i].to == me && air[i].due <= now && (best < 0 || air[i].due < air[best].due)) best = i; if (best < 0) return false; d = std::move(air[best].d); air.erase(air.begin() + best); return true; }
};
// makes a real line worse, to try things out at home
class WorseLink : public Link { Link &in; Rng r; std::deque<std::pair<double, Datagram>> in_, out_; public: Line line; double now = 0; explicit WorseLink(Link &l) : in(l) {}
  void send(int to, const Bytes &b) override { if (r.u() < line.loss) return; const double d = line.delay + line.jitter * std::fabs(r.n()); if (d <= 0) { in.send(to, b); return; } out_.push_back({now + d, {to, b, 0}}); }
  bool recv(Datagram &d) override { for (size_t i = 0; i < out_.size();) if (out_[i].first <= now) { in.send(out_[i].second.from, out_[i].second.b); out_.erase(out_.begin() + long(i)); } else i++; return in.recv(d); }
  void drop(int c) override { in.drop(c); } };

// ---------------------------------------------------------------- one computer in the game
class Peer {
public:
  enum Stage { Off, Joining, In, Out } stage = Off; bool hosting = false, dedicated = false; std::string name = "Pilot", why, build; // why: the reason a connection ended, for the player to read
  struct Plane { bool used = false, mine = false, seen = false; int local = -1, owner = 0, life = 0, team = 0; std::string name; std::unique_ptr<Aircraft> base; double baseAt = 0, heard = 0, off = 0; State last; Cond cond; double condAt = -1; double budget = 60; int odd = 0; };
  struct Note { enum K { Join, Leave, Refused, Closed } k; int plane; std::string text; }; std::vector<Note> notes;
  std::array<Plane, MAXPLANES> planes; int maxPlayers = 16; double rate = 20, silence = 6; long badPackets = 0, refusedHits = 0, refusedMoves = 0;
  struct Quality { double rtt = 0, loss = 0, wrong = 0, up = 0, down = 0; } quality; // seconds, part of one, metres that the last corrections moved an aircraft, kbit/s
  std::function<int(int team)> newPlane; // makes room in the world for an aircraft and returns its number there
  std::function<void(int local)> freed;

  Peer(World &w, Link &l) : w(w), link(l) {}
  void host(const std::string &n) { reset(); hosting = true; stage = In; name = tidy(n); me = 0; w.online = true; }
  void join(int to, const std::string &n, int team, uint32_t nonce) { reset(); hosting = false; stage = Joining; name = tidy(n); side = team; server = to; hello = nonce; w.online = true; }
  // the host says which aircraft in his world he flies, himself or with a computer pilot
  int own(int local, const std::string &n, int team) { for (int i = 0; i < MAXPLANES; i++) if (!planes[i].used) { Plane &p = planes[i]; p = Plane(); p.used = p.mine = p.seen = true; p.local = local; p.team = team; p.name = tidy(n); tell(i, true); return i; } return -1; }
  void again(int local) { for (auto &p : planes) if (p.used && p.mine && p.local == local) { p.life = (p.life + 1) & 7; p.condAt = -1; } } // this aircraft starts a new life
  void leave() { if (stage == In || stage == Joining) for (auto &c : conns) for (int i = 0; i < 3; i++) { Writer o = head(Bye, c.second.key); o.text("left the game", 60); out(c.first, o); } if (stage == Joining || (stage == In && !hosting && conns.empty())) { Writer o = head(Bye, 0); out(server, o); } conns.clear(); stage = Off; w.online = false; for (auto &e : w.planes) if (e.remote) hide(e); }
  int netId(int local) const { for (int i = 0; i < MAXPLANES; i++) if (planes[i].used && planes[i].local == local) return i; return -1; }
  int players() const { return int(conns.size()) + !dedicated; }
  double hostTime(double wall) const { return wall + offset; }

  // Before the world takes its step. sim: the moment this step begins, wall: now; both on this computer's own clock, in seconds
  void before(double sim, double wall) {
    if (stage == Off || stage == Out) return; const double T = hostTime(sim); now = wall; Datagram d; for (int n = 0; n < 400 && link.recv(d); n++) { got += long(d.b.size()) + 28; receive(d, T); }
    w.skyAhead = hostTime(sim) - w.time;
    if (stage == Joining && wall >= nextHello) { nextHello = wall + 0.5; if (firstHello < 0) firstHello = wall; if (wall - firstHello > 12) { end("No answer from that game."); return; } Writer o = head(Hello, hello); o.text(build, 24); o.text(name, 24); o.bits(side & 3, 2); o.bits(proof, 32); out(server, o); }
    for (auto &c : conns) c.second.faults = std::max(0.0, c.second.faults - 0.5 * TICK);
    for (auto &p : planes) if (p.used) p.budget = std::min(120.0, p.budget + 95 * TICK); // six guns fire about 80 rounds a second
    for (auto it = conns.begin(); it != conns.end();) if (wall - it->second.heard > silence) { const int c = it->first; ++it; if (hosting) kick(c, "The connection was lost."); else { end("The connection to the host was lost."); return; } } else ++it;
    for (auto &p : planes) if (p.used && !p.mine && p.local >= 0 && p.seen) { Aircraft &a = *w.planes[p.local].a; if (T - p.last.at > 1.5) { a.ctl.roll = a.ctl.pitch = a.ctl.yaw = 0; a.ctl.fire = false; } auto &e = w.planes[p.local]; const double k = std::exp(-TICK / 0.12); e.shift = e.shift * k; e.twist = e.twist * k; }
  }
  // After the step. sim: the moment it ended
  void after(double sim, double wall) {
    if (stage != In) { w.reports.clear(); return; } const double T = hostTime(sim); now = wall;
    for (auto &r : w.reports) { const int by = netId(r.by), to = netId(r.target); if (by < 0 || to < 0) continue; Hit h; h.by = by; h.target = to; h.life = planes[to].life; h.p0 = r.p0; h.u = r.u; h.speed = r.speed; if (hosting) pass(h, 0); else if (!conns.empty()) { Writer o; o.bits(MHit, 4); h.put(o); reliable(conns.begin()->second, o); } } w.reports.clear();
    for (int i = 0; i < MAXPLANES; i++) { Plane &p = planes[i]; if (!p.used || !p.mine || wall < p.condAt + 0.2) continue; const auto &e = w.planes[p.local]; const int by = e.lastBy >= 0 ? netId(int(e.lastBy)) : -1; const Cond c = Cond::of(*e.a, p.life, by < 0 ? NOONE : by); if (p.condAt < 0 || !(c == p.cond)) { p.cond = c; p.condAt = wall; Writer o; o.bits(MCond, 4); o.bits(i, 6); c.put(o); for (auto &q : conns) reliable(q.second, o); } }
    for (auto &p : planes) if (p.used && p.mine && w.planes[p.local].a->ctl.fire) p.off = wall; // remembers a short press until it is sent
    if (wall < nextSend) return; nextSend = std::max(nextSend + 1 / rate, wall - 0.05); round++;
    for (auto &c : conns) talk(c.first, c.second, T);
    if (wall - tally >= 1) { const double k = 8 / 1000.0 / (wall - tally); quality.up = double(gone) * k; quality.down = double(got) * k; gone = got = 0; tally = wall; long want = 0, have = 0; double rt = 0; for (auto &c : conns) { want += c.second.want; have += c.second.have; c.second.want = c.second.have = 0; rt = std::max(rt, c.second.rtt); } if (want > 0) quality.loss += (clampd(1 - double(have) / double(want), 0, 1) - quality.loss) * 0.4; quality.rtt = rt; }
  }

private:
  enum Kind { Hello = 1, Welcome, Refuse, Data, Bye, Prove }; enum Msg { MJoin = 1, MLeave, MCond, MHit };
  struct Conn { uint32_t key = 0; double heard = 0, peerSent = 0, peerAt = -1, rtt = 0; uint16_t seqOut = 0, seqIn = 0; std::deque<std::pair<uint16_t, Bytes>> wait; std::map<int, double> sentAt; uint16_t pk = 0, lastPk = 0; bool any = false; long want = 0, have = 0; std::string name; int plane = -1; double faults = 0; };
  World &w; Link &link; std::map<int, Conn> conns; int me = 0, side = 1, server = 0; uint32_t hello = 0, proof = 0; uint64_t secret[2] = {}; double now = 0, nextHello = 0, firstHello = -1, nextSend = 0, offset = 0, tally = 0; long got = 0, gone = 0, round = 0; struct Sample { double rtt, off; }; std::deque<Sample> clock; bool synced = false;

  void reset() { conns.clear(); keys.clear(); proof = 0; for (auto &q : secret) q = uint64_t(dice()) << 32 | dice(); for (auto &p : planes) p = Plane(); notes.clear(); why.clear(); clock.clear(); synced = false; offset = 0; nextHello = nextSend = tally = 0; firstHello = -1; got = gone = 0; badPackets = refusedHits = refusedMoves = 0; quality = {}; w.reports.clear(); }
  void end(const std::string &s) { why = s; stage = Out; conns.clear(); w.online = false; for (auto &e : w.planes) if (e.remote) hide(e); notes.push_back({Note::Closed, -1, s}); }
  static void hide(World::Entry &e) { e.down = Crash::Exploded; e.a->crashed = Crash::Exploded; e.credited = true; }
  static Writer head(int kind, uint32_t k) { Writer o; o.bits(0xE5, 8); o.bits(PROTOCOL, 8); o.bits(kind, 4); o.bits(k, 32); return o; }
  void out(int to, const Writer &o) { gone += long(o.b.size()) + 28; link.send(to, o.b); }
  static void reliable(Conn &c, const Writer &o) { if (c.wait.size() < 4000) c.wait.push_back({c.seqOut++, o.b}); }
  void tell(int i, bool here, int but = -1) { Writer o; const Plane &p = planes[i]; o.bits(here ? MJoin : MLeave, 4); o.bits(i, 6); if (here) { o.bits(p.team & 3, 2); o.text(p.name, 40); } for (auto &c : conns) if (c.first != but) reliable(c.second, o); }
  void kick(int c, const std::string &s) { auto it = conns.find(c); if (it == conns.end()) return; Writer o = head(Bye, it->second.key); o.text(s, 60); out(c, o); const int i = it->second.plane; conns.erase(it); link.drop(c); if (i >= 0) { tell(i, false); remove(i, s); } }
  void remove(int i, const std::string &s) { Plane &p = planes[i]; if (!p.used) return; notes.push_back({Note::Leave, i, p.name + ": " + s}); if (p.local >= 0 && !p.mine) { hide(w.planes[p.local]); if (freed) freed(p.local); } p = Plane(); }

  // one packet: the clock, what the other side has received, news that must arrive, and as many aircraft as fit
  void talk(int to, Conn &c, double T) {
    Writer o = head(Data, c.key); o.bits(c.pk++, 16); o.bits(uint64_t(std::llround(std::max(0.0, now) * 10000)) & 0xFFFFFFFFFull, 36); const bool e = c.peerAt >= 0 && now - c.peerAt < 6; o.bits(e, 1); if (e) { o.bits(uint64_t(std::llround(c.peerSent * 10000)), 36); o.bits(uint64_t(std::llround((now - c.peerAt) * 10000)), 16); }
    o.bits(c.seqIn, 16); std::vector<const std::pair<uint16_t, Bytes> *> go; size_t room = 500; for (auto &m : c.wait) { auto s = c.sentAt.find(m.first); if (s != c.sentAt.end() && now - s->second < std::max(0.06, c.rtt * 1.3)) continue; if (m.second.size() + 4 > room || go.size() >= 60) break; room -= m.second.size() + 4; c.sentAt[m.first] = now; go.push_back(&m); }
    o.bits(go.size(), 6); for (auto *m : go) { o.bits(m->first, 16); o.bits(m->second.size(), 10); for (uint8_t b : m->second) o.bits(b, 8); }
    const V3 at = c.plane >= 0 && planes[c.plane].seen && planes[c.plane].local >= 0 ? w.planes[planes[c.plane].local].a->pos : V3{};
    for (int i = 0; i < MAXPLANES; i++) { Plane &p = planes[i]; if (!p.used || !p.seen || p.local < 0 || i == c.plane || (!hosting && !p.mine) || o.b.size() + 64 > MTU) continue; const Aircraft &a = *w.planes[p.local].a;
      State s = p.last; if (p.mine) { s = State::of(a, i, p.life, T); s.c.fire = s.c.fire || (p.off > 0 && now - p.off < 0.08); } else if (now - p.heard > 2) continue; if (hosting && c.plane >= 0 && (a.pos - at).len() > 4000 && (round + i) & 1) continue; // far away: half as often
      o.bits(1, 1); s.put(o); }
    o.bits(0, 1); out(to, o);
  }

  void receive(const Datagram &d, double T) {
    Reader i(d.b.data(), d.b.size()); if (d.b.size() > 1400 || i.bits(8) != 0xE5) { badPackets++; return; } const int proto = int(i.bits(8)), kind = int(i.bits(4)); const uint32_t k = uint32_t(i.bits(32)); auto it = conns.find(d.from);
    if (!hosting && kind == Prove && d.from == server && stage == Joining && k == hello) { const uint32_t p = uint32_t(i.bits(32)); if (!i.bad) { proof = p; nextHello = 0; } return; }
    if (kind == Hello && hosting) { if (it != conns.end()) { if (it->second.key != keyFor(k, d.from)) return; welcome(d.from, it->second, k); return; }
      auto no = [&](const std::string &s) { Writer o = head(Refuse, k); o.text(s, 80); out(d.from, o); link.drop(d.from); }; if (proto != PROTOCOL) { no("Different version. The host has " + build + "."); return; }
      const std::string theirs = i.text(24), who = i.text(24); const int team = int(i.bits(2)); const uint32_t shown = uint32_t(i.bits(32)); if (i.bad) { badPackets++; return; }
      // Whoever says hello first has to show that he really gets our answers: otherwise a forged address could make us send a flight to somebody who never asked
      const uint32_t want = uint32_t(sip(secret, k, uint64_t(uint32_t(d.from)))) | 1; if (shown != want) { Writer o = head(Prove, k); o.bits(want, 32); out(d.from, o); return; } if (theirs != build) { no("Different version: the host has " + build + ", you have " + theirs + "."); return; } int slot = -1; for (int j = 0; j < MAXPLANES; j++) if (!planes[j].used) { slot = j; break; } if (players() >= maxPlayers || slot < 0) { no("The game is full."); return; }
      Conn c; c.key = keyFor(k, d.from); c.heard = now; c.plane = slot; std::string nm = tidy(who); for (int n = 2; ; n++) { bool twin = nm == name; for (auto &p : planes) twin = twin || (p.used && p.name == nm); if (!twin) break; nm = tidy(who).substr(0, 20) + " (" + std::to_string(n) + ")"; } c.name = nm; Plane &p = planes[slot]; p = Plane(); p.used = true; p.owner = d.from; p.team = team; p.name = nm;
      for (int j = 0; j < MAXPLANES; j++) if (planes[j].used && j != slot) { Writer o; o.bits(MJoin, 4); o.bits(j, 6); o.bits(planes[j].team & 3, 2); o.text(planes[j].name, 40); reliable(c, o); if (planes[j].seen) { Writer q; q.bits(MCond, 4); q.bits(j, 6); planes[j].cond.put(q); reliable(c, q); } }
      conns[d.from] = std::move(c); link.hold(d.from); tell(slot, true, d.from); notes.push_back({Note::Join, slot, nm}); welcome(d.from, conns[d.from], k); return; }
    if (proto != PROTOCOL && kind != Refuse) { badPackets++; return; }
    if (!hosting && d.from == server && stage == Joining && k == hello) {
      if (kind == Refuse) { const std::string s = i.text(80); end(i.bad || s.empty() ? "The host refused." : tidyLong(s)); return; }
      if (kind == Welcome) { const uint32_t key2 = uint32_t(i.bits(32)); const int slot = int(i.bits(6)); const std::string nm = i.text(40); V3 wind; wind.x = i.num(-60, 60, 14); wind.y = i.num(-60, 60, 14); const double tu = i.num(0, 10, 8); const bool sky = i.bits(1); const Sky::Params air = sky ? getSky(i) : Sky::Params(); const double clk = double(i.bits(36)) / 10000; if (i.bad || slot >= MAXPLANES) { badPackets++; return; }
        Conn c; c.key = key2; c.heard = now; c.name = "host"; conns[server] = std::move(c); stage = In; w.wx = {}; w.wx.wind = wind; w.wx.turbulence = tu; if (sky) w.setSky(air); offset = clk - d.at; Plane &p = planes[slot]; p = Plane(); p.used = p.mine = p.seen = true; p.local = 0; p.team = side; p.name = nm; name = nm; mySlot = slot; return; } return; }
    if (it == conns.end() || it->second.key != k) { if (it != conns.end()) badPackets++; return; } Conn &c = it->second;
    if (kind == Bye) { const std::string s = tidyLong(i.text(60)); if (hosting) { const int pl = c.plane; conns.erase(it); link.drop(d.from); if (pl >= 0) { tell(pl, false); remove(pl, "left"); } } else end(s.empty() || s == "left the game" ? "The host closed the game." : s); return; }
    if (kind != Data) return; const uint16_t pk = uint16_t(i.bits(16)); const double sent = double(i.bits(36)) / 10000; const bool echo = i.bits(1); double back = 0, hold = 0; if (echo) { back = double(i.bits(36)) / 10000; hold = double(i.bits(16)) / 10000; } if (i.bad) { fault(d.from, c); return; }
    const int16_t step = int16_t(uint16_t(pk - c.lastPk)); if (!c.any || step > 0) { c.want += c.any ? step : 1; c.lastPk = pk; c.any = true; c.peerSent = sent; c.peerAt = d.at; } c.have++; c.heard = now;
    if (echo) { const double rtt = d.at - back - hold; if (rtt > -0.001 && rtt < 5) { c.rtt += (std::max(0.0, rtt) - c.rtt) * (c.rtt <= 0 ? 1 : 0.1); if (!hosting) tune(rtt, sent + std::max(0.0, rtt) / 2 - d.at); } }
    const uint16_t ack = uint16_t(i.bits(16)); while (!c.wait.empty() && int16_t(uint16_t(ack - c.wait.front().first)) > 0) { c.sentAt.erase(c.wait.front().first); c.wait.pop_front(); }
    const int m = int(i.bits(6)); for (int j = 0; j < m; j++) { const uint16_t seq = uint16_t(i.bits(16)); const size_t len = size_t(i.bits(10)); Bytes b; for (size_t q = 0; q < len && !i.bad; q++) b.push_back(uint8_t(i.bits(8))); if (i.bad) { fault(d.from, c); return; } if (seq == c.seqIn) { c.seqIn++; if (!message(d.from, c, b)) { fault(d.from, c); return; } if (!conns.count(d.from)) return; } }
    while (i.bits(1)) { const State s = State::get(i); if (i.bad) { fault(d.from, c); return; } heard(s, d.from, c, T); }
    if (kickLater >= 0) { const int k = kickLater; kickLater = -1; kick(k, "Impossible movement."); }
  }
  // the weather goes over exactly, not rounded: a formula with slightly other numbers would be other weather
  static void putSky(Writer &o, const Sky::Params &p) { o.bits(p.seed, 32); o.bits(p.kind & 7, 3); for (double v : {p.wind, p.from, p.high, p.veer, p.rough, p.thermal, p.base, p.top, p.cover, p.warm}) { const float f = float(v); uint32_t b; std::memcpy(&b, &f, 4); o.bits(b, 32); } }
  static Sky::Params getSky(Reader &i) { Sky::Params p; p.seed = uint32_t(i.bits(32)); p.kind = int(i.bits(3)); double *v[] = {&p.wind, &p.from, &p.high, &p.veer, &p.rough, &p.thermal, &p.base, &p.top, &p.cover, &p.warm}; const double lo[] = {0, -10, 0, -3, 0, 0, 200, 300, 0, -40}, hi[] = {40, 10, 90, 3, 8, 12, 6000, 12000, 1, 40}; for (int k = 0; k < 10; k++) { const uint32_t b = uint32_t(i.bits(32)); float f; std::memcpy(&f, &b, 4); if (!std::isfinite(f)) { i.bad = true; f = 0; } *v[k] = clampd(f, lo[k], hi[k]); } return p; }
  void fault(int from, Conn &c) { badPackets++; if (hosting && (c.faults += 1) > 40) kick(from, "Too many damaged messages."); }
  static std::string tidyLong(const std::string &s) { std::string o; for (unsigned char c : s) if (c >= 32 && c != 127 && c != '[' && c != ']') o += char(c); return o; }
  uint32_t keyFor(uint32_t nonce, int from) { auto it = keys.find({nonce, from}); if (it != keys.end()) return it->second; if (keys.size() > 500) keys.clear(); return keys[{nonce, from}] = dice() | 1; } std::map<std::pair<uint32_t, int>, uint32_t> keys; int mySlot = -1;
  void welcome(int to, Conn &c, uint32_t nonce) { Writer o = head(Welcome, nonce); o.bits(c.key, 32); o.bits(c.plane, 6); o.text(c.name, 40); o.num(w.wx.wind.x, -60, 60, 14); o.num(w.wx.wind.y, -60, 60, 14); o.num(w.wx.turbulence, 0, 10, 8); o.bits(w.wx.sky != nullptr, 1); if (w.wx.sky) putSky(o, w.wx.sky->p); o.bits(uint64_t(std::llround(std::max(0.0, now) * 10000)), 36); out(to, o); }
  // the host's clock: the answer that travelled fastest tells most. Small errors are taken out slowly, so that nobody jumps
  void tune(double rtt, double off) { clock.push_back({rtt, off}); if (clock.size() > 40) clock.pop_front(); const Sample *b = &clock[0]; for (auto &s : clock) if (s.rtt <= b->rtt) b = &s; const double e = b->off - offset; if (!synced || std::fabs(e) > 0.05) { offset = b->off; synced = true; } else offset += clampd(e * 0.1, -0.0005, 0.0005); }

  bool message(int from, Conn &c, const Bytes &b) {
    Reader i(b.data(), b.size()); const int t = int(i.bits(4)); if (t == MHit) { const Hit h = Hit::get(i); if (i.bad || h.by >= MAXPLANES || h.target >= MAXPLANES) return false; if (hosting) pass(h, &c); else apply(h); return true; }
    const int id = int(i.bits(6)); if (i.bad || id >= MAXPLANES) return false; Plane &p = planes[id];
    if (t == MCond) { const Cond k = Cond::get(i); if (i.bad) return false; if (hosting ? id != c.plane : p.mine) return true; if (!p.used) return true; p.cond = k; if (p.seen && k.life == p.life) show(p); if (hosting) { Writer o; o.bits(MCond, 4); o.bits(id, 6); k.put(o); for (auto &q : conns) if (q.first != from) reliable(q.second, o); } return true; }
    if (hosting) return false; // the rest is for the host to say
    if (t == MJoin) { const int team = int(i.bits(2)); const std::string n = i.text(40); if (i.bad) return false; if (p.used) { if (p.mine) return true; remove(id, "left"); } p = Plane(); p.used = true; p.team = team; p.name = tidyLong(n); notes.push_back({Note::Join, id, p.name}); return true; }
    if (t == MLeave) { if (!p.mine) remove(id, "left"); return true; } return false;
  }

  // Is this hit possible? The host looks at his own picture of both aircraft
  void pass(const Hit &h, Conn *from) {
    Plane &s = planes[h.by], &t = planes[h.target]; if (!s.used || !t.used || !s.seen || !t.seen || (from && h.by != from->plane)) { refusedHits++; return; } if (h.life != t.life) return; // it hit the aircraft he had before
    if (from) { const Aircraft &a = *w.planes[s.local].a, &b = *w.planes[t.local].a; const V3 d = b.pos - a.pos; const double R = d.len(); const bool aimed = R < 60 || a.R.out({1, 0, 0}).dot(d) / R > 0.5; if (R > 3000 || !aimed || s.budget < 1 || h.p0.len() > 16 || h.speed > 1300) { refusedHits++; return; } s.budget -= 1; }
    if (t.mine) { apply(h); return; } auto c = conns.find(t.owner); if (c != conns.end()) { Writer o; o.bits(MHit, 4); h.put(o); reliable(c->second, o); }
  }
  void apply(const Hit &h) { Plane &t = planes[h.target], &s = planes[h.by]; if (!t.used || !t.mine || h.life != t.life || t.local < 0 || !s.used || s.local < 0) return; w.impact(t.local, s.local, h.p0, h.u, 2, h.speed); }

  // ---- an aircraft from elsewhere: go back to what we last knew for certain, bring that up to the new message, and fly on from there to now
  void heard(const State &s, int from, Conn &c, double T) {
    if (s.id >= MAXPLANES) return; Plane &p = planes[s.id]; if (!p.used || p.mine || (hosting && s.id != c.plane)) return; if (p.seen && s.life == p.life && s.at <= p.last.at) return; // older than what we have
    const bool fresh = !p.seen || s.life != p.life; if (fresh && p.seen && int((s.life - p.life) & 7) > 4) return;
    if (s.at > T + 0.5 || s.at < T - 3) { refusedMoves += hosting; return; } // from the future, or too old to be of use
    if (hosting && !fresh) { const double dt = s.at - p.last.at, gap = (s.pos - p.last.pos - (s.vel + p.last.vel) * (dt / 2)).len(), push = (s.vel - p.last.vel).len(); const bool stopped = s.vel.len() < 0.1 && (s.pos - p.last.pos).len() < 30 + p.last.vel.len() * dt; if (!stopped && (s.vel.len() > 320 || gap > 8 + 60 * dt * dt || push > 12 + 160 * dt)) { refusedMoves++; if ((c.faults += 1) > 40) { kickLater = from; return; } if (++p.odd < 8) return; p.odd = 0; } /* a computer that really stood still may go on after a moment */ else p.odd = std::max(0, p.odd - 1); }
    if (p.local < 0) { p.local = newPlane ? newPlane(p.team) : w.add(p51d(), p.team); w.planes[p.local].remote = true; w.planes[p.local].team = p.team; } auto &e = w.planes[p.local]; if (fresh) { p.base = std::make_unique<Aircraft>(e.a->data); p.base->ground = w.ground; p.base->bodily = false; e.a->bodily = false; p.base->breakable = p.base->heat = p.base->burnFuel = false; p.base->gear = s.gear; p.base->flap = s.flap; p.base->rpm = s.rpm; e.a->repair(); w.rearm(p.local); e.down = Crash::None; e.lastBy = -1; e.wasDead = e.wasFire = e.wasPilot = e.credited = false; }
    Aircraft &b = *p.base; b.wx = w.wx; b.wx.t = p.baseAt; if (!fresh) { const double dt = s.at - p.baseAt; if (dt < 1) for (int n = int(std::lround(dt / TICK)); n > 0; n--) { b.step(TICK); b.crashed = Crash::None; } } s.set(b); p.baseAt = s.at; b.wx.t = s.at; p.last = s; p.heard = now; p.seen = true; p.life = s.life; if (fresh) { for (int n = 0; n < 24; n++) { b.step(TICK); b.crashed = Crash::None; } s.set(b); b.wx.t = s.at; }
    auto g = b.copy(); const double age = clampd(T - s.at, -0.05, 0.6); int n = int(std::floor(age / TICK)); const double rest = age - n * TICK; for (; n > 0; n--) { g->step(TICK); g->crashed = Crash::None; } { const double r = age < 0 ? age : rest; g->pos += g->vel * r; }
    // the damage is kept on the picture, not on the prediction it is made from
    Aircraft &old = *e.a; if (!fresh) { const V3 d = old.pos + e.shift - g->pos; quality.wrong += ((old.pos - g->pos).len() - quality.wrong) * 0.05; if (d.len() < 25) { e.shift = d; V3 tw; for (const V3 &x : {V3{1, 0, 0}, V3{0, 1, 0}, V3{0, 0, 1}}) tw += g->R.out(x).cross(old.R.out(x)); e.twist = e.twist + tw * 0.5; if (e.twist.len() > 0.5) e.twist = {}; } else e.shift = e.twist = {}; } else e.shift = e.twist = {};
    g->sys.detail = old.sys.detail; g->frame = old.frame; g->crashed = e.down; e.a = std::move(g); if (fresh) { show(p); } else dress(p);
  }
  int kickLater = -1;
  // puts the reported damage on the aircraft we show
  void dress(Plane &p) { auto &e = w.planes[p.local]; for (Aircraft *a : {e.a.get(), p.base.get()}) { const Cond &k = p.cond; if (k.life != p.life) return; for (int i = 0; i < std::min<int>(k.n, int(a->sec.size())); i++) { auto &s = a->sec[i]; if (!k.skin[i]) { if (!s.gone) { s.gone = true; a->mass -= s.kind == Section::Wing ? s.area * 28 : s.area * 14; } } else s.skin = (k.skin[i] - 1) / 14.0; }
      auto &d = a->dmg; d.fire = k.fire / 15.0; d.coolantLeak = k.cool / 15.0; d.oilLeak = k.oil / 15.0; for (int i = 0; i < 2; i++) d.fuelLeak[i] = k.leak[i] / 15.0 * 4; d.pilot = k.pilot / 31.0; a->bodily = false; a->awake = k.awake; for (int i = 0; i < 3; i++) a->grip[i] = k.grip[i] / 7.0; if (k.dead) { d.engineDead = true; d.engine = 0; a->sys.dead = true; } a->torn = k.torn; } }
  void show(Plane &p) { if (p.local < 0) return; auto &e = w.planes[p.local]; std::vector<bool> had; for (auto &s : e.a->sec) had.push_back(s.gone); dress(p); if (p.cond.life != p.life) return; const Cond &k = p.cond; e.lastBy = k.by == NOONE || k.by >= MAXPLANES || !planes[k.by].used ? -1 : planes[k.by].local;
    for (size_t i = 0; i < had.size(); i++) { const auto &s = e.a->sec[i]; if (s.gone && !had[i] && (i == 0 || e.a->sec[i - 1].kind != s.kind || e.a->sec[i - 1].side != s.side || !e.a->sec[i - 1].gone)) w.events.push_back({Ev::PartLost, p.local, s.kind, s.side * 100 + s.index * (s.side < 0 ? -1 : 1), e.a->pos, int(e.lastBy)}); }
    const Crash c = Crash(k.down); if (c != e.down) { e.down = c; e.a->crashed = c; if (c != Crash::None) w.events.push_back({Ev::Crash, p.local, int(c), 0, e.a->pos, int(e.lastBy)}); } }
};
} // namespace net
} // namespace ww2
