// Guns, bullets, hits and the world that holds several aircraft.
#pragma once
#include <memory>
#include <string>
#include <vector>
#include "aircraft.hpp"
#include "assist.hpp"
namespace ww2 {
// Drag coefficient of a .50 calibre API M8 bullet by Mach number (shape follows BRL-MR-3810 style data; values approximate).
inline double cd50(double m) { static const double M[] = {0, 0.8, 0.95, 1.05, 1.2, 1.6, 2.0, 2.5, 3.0, 4.0}, C[] = {0.13, 0.13, 0.22, 0.40, 0.42, 0.37, 0.33, 0.295, 0.27, 0.23}; for (int i = 1; i < 10; i++) if (m < M[i]) return lerpd(C[i - 1], C[i], (m - M[i - 1]) / (M[i] - M[i - 1])); return 0.23; }
struct Bullet { V3 pos, vel, prev; int owner; float age; bool tracer; int kind = 0; };
struct GunMount { V3 r; int ammo; bool jammed = false; double next = 0; int count = 0; int kind = 0; int load = 0; };
inline double sightUp(const Aircraft &a);
constexpr double SIGHT = 1.0; // the sight line runs this far above the centre of gravity (figure 435)
struct GunSpec { double muzzle = 875, rate = 800 / 60.0, mass = 0.0429, calibre = 0.0127, spread = 0.0011, converge = 274; int tracerEvery = 5; double explosive = 0; /* kg */ };
// 0 stands for the .50 of the world (World::gun). 1: MG 131 with 13 mm armour piercing tracer, slowed a little by the gear that fires it through the propeller. 2: MK 108 with the 30 mm mine shell: thin wall, 85 g of explosive.
// Muzzle speed, rate and weights are the commonly published ones (e until a handbook is found)
inline const GunSpec &gunKind(int k) { static const GunSpec G[3] = {{}, {730, 820 / 60.0, 0.0345, 0.0131, 0.0014, 400, 4, 0}, {505, 620 / 60.0, 0.330, 0.030, 0.0017, 300, 4, 0.085}}; return G[k]; }
inline double sightUp(const Aircraft &a) { return a.data.type.frame ? 0.632 : SIGHT; } // the Revi of the K-4 sits at the pilot's eye: tools/models/bf109_mesh.py
enum class Ev { Shot, Hit, PartLost, Fire, FireOut, EngineDead, PilotHit, Crash, GroundHit, PartOut, PanelOff };
struct Event { Ev type; int id, a = 0, b = 0; V3 pos; int by = -1; };

class World {
public:
  struct Entry { std::unique_ptr<Aircraft> a; Assist assist; std::vector<GunMount> guns; int team = 0; double lastBy = -1; int kills = 0, shots = 0, hits = 0; bool wasDead = false, wasFire = false, wasPilot = false, credited = false;
    // multiplayer: this aircraft is flown on another computer, and here only by prediction (net.hpp). down: how its owner says it ended
    bool remote = false; Crash down = Crash::None; V3 shift, twist; }; // shift and twist: what is left of the last correction, for the eye only
  // a hit by one of our own guns on an aircraft that lives elsewhere: its own computer works out the damage
  struct Report { int by, target; V3 p0, u; double speed; }; std::vector<Report> reports;
  void setSky(const Sky::Params &p) { skies.push_back(std::make_shared<const Sky>(p)); wx.sky = skies.back().get(); wx.wind = wx.sky->mean(500, 500); wx.turbulence = 0; } // old skies stay: replays and predictions may still point at them
  std::vector<Entry> planes; std::vector<Bullet> bullets; std::vector<Event> events; GunSpec gun; GroundFn ground = [](double, double) { return 0.0; }; Rng rng; double time = 0; Weather wx; std::vector<std::shared_ptr<const Sky>> skies; double skyAhead = 0; /* added to our own time to get the time of the weather */ bool unlimitedAmmo = false, online = false;

  // everything that decides what happens next, so that a flight can be replayed exactly
  struct Snap { std::vector<Entry> planes; std::vector<Bullet> bullets; Rng rng; double time = 0; Weather wx; };
  static Entry twin(const Entry &e) { Entry o; o.a = e.a->copy(); o.assist = e.assist; o.guns = e.guns; o.team = e.team; o.lastBy = e.lastBy; o.kills = e.kills; o.shots = e.shots; o.hits = e.hits; o.wasDead = e.wasDead; o.wasFire = e.wasFire; o.wasPilot = e.wasPilot; o.credited = e.credited; o.remote = e.remote; o.down = e.down; o.shift = e.shift; o.twist = e.twist; return o; }
  Snap save() const { Snap s; for (auto &e : planes) s.planes.push_back(twin(e)); s.bullets = bullets; s.rng = rng; s.time = time; s.wx = wx; return s; }
  void load(const Snap &s) { planes.clear(); for (auto &e : s.planes) planes.push_back(twin(e)); bullets = s.bullets; rng = s.rng; time = s.time; wx = s.wx; events.clear(); }
  const GunSpec &spec(int kind) const { return kind ? gunKind(kind) : gun; }
  int add(const AircraftData &d, int team) {
    Entry e; e.a = std::make_unique<Aircraft>(d); e.a->ground = ground; e.a->rng.s = 0x1234567ull * (planes.size() + 3) + 77; e.team = team;
    if (d.type.frame) { auto put = [&](V3 r, int n, int kind) { GunMount g{r, n}; g.kind = kind; g.load = n; e.guns.push_back(g); }; put({2.62, 0, 0.09}, 65, 2); put({1.28, -0.15, -0.40}, 300, 1); put({1.28, 0.15, -0.40}, 300, 1); } else
    for (int s : {-1, 1}) for (int i = 0; i < 3; i++) e.guns.push_back({V3{0.95, s * (79.123 + 7.976 * i) * 0.0254, 0.137}, i == 0 ? 400 : 270});
    planes.push_back(std::move(e)); return int(planes.size()) - 1;
  }
  void rearm(int id) { auto &g = planes[id].guns; for (size_t i = 0; i < g.size(); i++) { g[i].ammo = g[i].load ? g[i].load : i % 3 == 0 ? 400 : 270; g[i].jammed = false; } }
  int ammo(int id) const { int n = 0; for (auto &g : planes[id].guns) n += g.ammo; return n; }
  bool alive(int id) const { const auto &a = *planes[id].a; return a.crashed == Crash::None && a.dmg.pilot > 0.05; }

  void step(double dt) {
    time += dt;
    for (int id = 0; id < int(planes.size()); id++) { auto &e = planes[id]; Aircraft &a = *e.a; const bool was = a.crashed != Crash::None; a.wx = wx; a.wx.t = time + skyAhead; if (e.remote) a.wx.turbulence = 0; a.step(dt); if (e.remote) a.crashed = e.down; /* only its owner knows how it ends */ if (!was) shoot(id, dt);
      for (auto &l : a.lost) events.push_back({Ev::PartLost, id, l.kind, l.side * 100 + l.from * (l.side < 0 ? -1 : 1), a.pos, int(e.lastBy)});
      for (auto &p : a.peeled) { const double y = (a.frame.rib(p.bay) + a.frame.rib(p.bay + 1)) / 2 * (p.side ? 1 : -1); events.push_back({Ev::PanelOff, id, p.side * 100 + p.bay, p.strip, a.pos + a.R.out({-0.2, y, 0.3}), int(e.lastBy)}); }
      if (a.dmg.engineDead && !e.wasDead) { e.wasDead = true; events.push_back({Ev::EngineDead, id, 0, 0, a.pos, int(e.lastBy)}); }
      if ((a.dmg.fire > 0) != e.wasFire) { e.wasFire = a.dmg.fire > 0; events.push_back({e.wasFire ? Ev::Fire : Ev::FireOut, id, 0, 0, a.pos, int(e.lastBy)}); }
      if (a.dmg.pilot <= 0.05 && !e.wasPilot) { e.wasPilot = true; events.push_back({Ev::PilotHit, id, 0, 0, a.pos, int(e.lastBy)}); }
      if (!was && a.crashed != Crash::None) events.push_back({Ev::Crash, id, int(a.crashed), 0, a.pos, int(e.lastBy)});
    }
    for (size_t i = 0; i < planes.size(); i++) for (size_t j = i + 1; j < planes.size(); j++) { Aircraft &a = *planes[i].a, &b = *planes[j].a; if (a.crashed == Crash::None && b.crashed == Crash::None && (a.pos - b.pos).len() < 6.5) for (int k : {int(i), int(j)}) { if (planes[k].remote) continue; planes[k].a->crashed = Crash::Collision; events.push_back({Ev::Crash, k, int(Crash::Collision), 0, planes[k].a->pos, -1}); } }
    fly(dt);
    for (int id = 0; id < int(planes.size()); id++) { auto &e = planes[id]; if (!e.credited && (e.a->crashed != Crash::None || !alive(id) || wingless(*e.a))) { e.credited = true; if (e.lastBy >= 0 && int(e.lastBy) != id) planes[int(e.lastBy)].kills++; } }
  }
  static bool wingless(const Aircraft &a) { int n = 0; for (auto &s : a.sec) if (s.gone && s.kind == Section::Wing) n++; int t = 0; for (auto &s : a.sec) if (s.gone && s.kind == Section::HTail) t++; return n >= 2 || t >= 3; }
  // where the guns' mean point of impact is at a distance, in body axes (used by sight and AI)
  double flightTime(double range, double rho = 1.0) const { return range / (gun.muzzle * (1 - 0.00042 * range * rho)); }
  double flightTime(const GunSpec &G, double range, double rho) const { return range / (G.muzzle * std::max(0.3, 1 - 0.00042 * range * rho)); }
  // the gun a pilot aims with: the cannon as long as it has shells
  const GunMount *aimGun(int id) const { const GunMount *b = nullptr; for (auto &g : planes[id].guns) if (g.ammo > 0 && !g.jammed && (!b || spec(g.kind).mass > spec(b->kind).mass)) b = &g; return b ? b : planes[id].guns.empty() ? nullptr : &planes[id].guns[0]; }

private:
  void shoot(int id, double dt) {
    auto &e = planes[id]; Aircraft &a = *e.a; if (!a.ctl.fire || !a.awake || a.dmg.pilot <= 0.05 || a.el.bus < 14) { for (auto &g : e.guns) g.next = std::max(0.0, g.next - dt); return; }
    int gi = 0; for (auto &g : e.guns) { const int side = g.r.y > 0; const GunSpec &G = spec(g.kind); if (!g.kind && a.sec[side * a.data.wing.sections + 2].gone) { gi++; continue; } g.next -= dt; if (g.kind && (a.ctl.sw & (g.kind == 1 ? NOMG : NOMK))) { g.next = std::max(0.0, g.next); gi++; continue; } if (g.jammed) { gi++; continue; } if (g.next <= 0 && g.ammo > 0) { g.next += (1 / G.rate) * (0.96 + 0.08 * rng.u()); if (g.next < 0) g.next = 0; if (!unlimitedAmmo) g.ammo--; e.shots++; g.count++;
        // barrels toe in and tilt up slightly to meet the sight line at the chosen distance
        const double t = G.converge / (G.muzzle * (1 - 0.00042 * G.converge)), drop = 0.5 * G0 * t * t; V3 aim{G.converge, 0, -sightUp(a) - drop}; V3 d = (aim - g.r).norm(); d = (d + V3{0, G.spread * rng.n(), G.spread * rng.n()}).norm();
        Bullet b; b.pos = a.pos + a.R.out(g.r + V3{0.4, 0, 0}); b.prev = b.pos; b.vel = a.vel + a.R.out(a.w.cross(g.r)) + a.R.out(d) * G.muzzle; b.owner = id; b.kind = g.kind; b.age = float(-dt * rng.u()); b.tracer = g.count % G.tracerEvery == 0; bullets.push_back(b); events.push_back({Ev::Shot, id, gi, 0, b.pos, id});
        a.vel += a.R.out(d) * (-G.mass * G.muzzle * 1.35 / a.mass); } gi++; }
  }
  void fly(double dt) {
    double ks[3]; for (int q = 0; q < 3; q++) { const GunSpec &G = spec(q); ks[q] = 0.5 * PI * G.calibre * G.calibre / 4 / G.mass * (q == 2 ? 1.25 : 1); } // the blunt mine shell brakes harder (e)
    for (size_t i = 0; i < bullets.size();) { Bullet &b = bullets[i]; const double k = ks[b.kind]; const double bh = std::max(0.0, -b.pos.z); const Air air = wx.sky ? wx.sky->air(bh) : atmosphere(bh); const V3 rel = b.vel - (wx.sky ? wx.sky->mean(bh, 300) : wx.wind); const double v = rel.len(); b.vel += rel * (-k * air.rho * v * cd50(v / air.a) * dt); b.vel.z += G0 * dt; b.prev = b.pos; b.pos += b.vel * dt; b.age += float(dt); bool dead = b.age > 6;
      const double gh = ground(b.pos.x, b.pos.y); if (!dead && -b.pos.z < gh) { events.push_back({Ev::GroundHit, -1, gh <= 0.01 ? 1 : 0, 0, {b.pos.x, b.pos.y, -gh}, b.owner}); dead = true; }
      for (int id = 0; !dead && id < int(planes.size()); id++) { if (id == b.owner && b.age < 0.5) continue; Aircraft &a = *planes[id].a; if (a.crashed != Crash::None) continue; const V3 d = b.pos - a.pos; const double L = (b.pos - b.prev).len(); if (d.dot(d) > (9 + L) * (9 + L)) continue; dead = strike(id, b, dt); }
      if (dead) { bullets[i] = bullets.back(); bullets.pop_back(); } else i++; }
  }
  // enters and leaves a part: fractions of the path d from p, false when missed
  static bool cross(const Cell &c, const V3 &p, const V3 &d, double &t0, double &t1) {
    t0 = 0; t1 = 1; if (!c.line) { const V3 q = p - c.a; const double k = c.lean.z, z = q.z - k * q.y, dz = d.z - k * d.y, x = q.x - c.lean.x * q.y - c.lean.y * z, dx = d.x - c.lean.x * d.y - c.lean.y * dz; // straighten the lean
      const double P[3] = {x, q.y, z}, V[3] = {dx, d.y, dz}, H[3] = {c.b.x, c.b.y, c.b.z}; for (int i = 0; i < 3; i++) { if (std::fabs(V[i]) < 1e-12) { if (std::fabs(P[i]) > H[i]) return false; continue; } double a = (-H[i] - P[i]) / V[i], b = (H[i] - P[i]) / V[i]; if (a > b) std::swap(a, b); t0 = std::max(t0, a); t1 = std::min(t1, b); } return t0 < t1; }
    const V3 e = c.b - c.a, w0 = p - c.a; const double A = d.dot(d), B = d.dot(e), C = e.dot(e), D = d.dot(w0), E = e.dot(w0), den = A * C - B * B; double s = den > 1e-12 ? clampd((B * E - C * D) / den, 0, 1) : 0; const double u = clampd((B * s + E) / C, 0, 1); s = clampd((B * u - D) / A, 0, 1); // closest approach of two lines
    const double r = c.lean.x + 0.00635, g = (p + d * s - (c.a + e * u)).len(); if (g > r) return false; const double h = std::sqrt(r * r - g * g) / std::sqrt(A); t0 = std::max(0.0, s - h); t1 = std::min(1.0, s + h); return t0 < t1; }
  // the outer skin of the fuselage, as three leaning ellipses along it: enough to know that the skin was holed
  static bool hull(const V3 &p, const V3 &d, double &t, int frame) { static const double M[4][7] = {{2.55, 0.10, -0.03, 0.00, 0.34, 0.44, 0}, {0.10, -1.45, -0.03, -0.03, 0.42, 0.56, 0}, {-1.45, -4.95, -0.03, -0.31, 0.26, 0.38, 0}, {-0.35, -1.55, -0.46, -0.46, 0.27, 0.38, 0}}; static const double P[4][7] = {{2.70, -0.90, -0.10, -0.10, 0.44, 0.68, 0}, {-0.90, -2.75, -0.10, -0.10, 0.42, 0.75, 0}, {-2.75, -5.75, -0.24, -0.50, 0.24, 0.42, 0}, {-0.40, -2.15, -1.00, -0.95, 0.30, 0.30, 0}}; const auto &H = frame ? M : P; bool any = false; t = 2;
    for (auto &h : H) for (int i = 0; i <= 160; i++) { const double u = i / 160.0; const V3 q = p + d * u; if (q.x > h[0] || q.x < h[1]) continue; const double m = (h[0] - q.x) / (h[0] - h[1]), z = lerpd(h[2], h[3], m), y = q.y / h[4]; const double k = (q.z - z) / h[5]; if (y * y + k * k < 1) { if (u < t) t = u; any = true; break; } } return any; }

public:
  bool strike(int id, Bullet &b, double dt) {
    auto &e = planes[id]; Aircraft &a = *e.a; const V3 rel = b.vel - a.vel, p1 = a.R.in(b.pos - a.pos), p0 = a.R.in(b.prev - (a.pos - a.vel * dt)), step = p1 - p0; if (step.len() < 1e-6) return false;
    return impact(id, b.owner, p0, step.norm(), step.len() / 14.0, rel.len(), b.kind);
  }
  // a bullet at p0 going along u, both in the aircraft's own axes. reach: how far it gets in this step, as part of 14 m
  bool impact(int id, int owner, const V3 &p0, const V3 &u, double reach, double speed, int kind = 0) {
    auto &e = planes[id]; Aircraft &a = *e.a; const bool mine = owner < 0 || !planes[owner].remote || reach > 1;
    // follow the bullet's straight line right through the aircraft, and settle everything at once when it first touches
    const V3 d = u * 14.0; struct H { double t0, t1; int kind, i, cell; }; H hit[48]; int n = 0; double t0, t1;
    for (int i = 0; i < int(a.sec.size()) && n < 40; i++) { const Section &s = a.sec[i]; if (s.gone) continue; const double dn = d.dot(s.down); if (std::fabs(dn) < 1e-9) continue; const double t = (s.r - p0).dot(s.down) / dn; if (t < 0 || t > 1) continue; const V3 q = p0 + d * t - s.r; if (q.x > 0.27 * s.chord || q.x < -0.75 * s.chord) continue; const double y = s.kind == Section::VTail ? q.z : q.y; if (std::fabs(y) > s.halfSpan) continue; hit[n++] = {t, t, 0, i, -1}; }
    const PartSet set = partsOf(a.data.type.frame); const bool body = hull(p0, d, t0, a.data.type.frame); if (body) hit[n++] = {t0, t0, 1, 0, -1}; if (!n) return false; int last = -1;
    for (int i = 0; i < set.cells && n < 47; i++) { const Cell &c = set.cell[i]; if (c.sec >= 0 && a.sec[(c.a.y > 0) * a.data.wing.sections + std::min(c.sec, a.data.wing.sections - 1)].gone) continue; if (!cross(c, p0, d, t0, t1)) continue; if (c.part == last && hit[n - 1].kind == 2) { hit[n - 1].t0 = std::min(hit[n - 1].t0, t0); hit[n - 1].t1 = std::max(hit[n - 1].t1, t1); continue; } hit[n++] = {t0, t1, 2, c.part, i}; last = c.part; }
    std::sort(hit, hit + n, [](const H &x, const H &y) { return x.t0 < y.t0; }); if (hit[0].t0 > reach) return false; // not there yet: the next step finds it
    if (e.remote || !mine) { // seen here, decided elsewhere
      if (e.remote && mine && owner >= 0) { reports.push_back({owner, id, p0, u, speed}); planes[owner].hits++; } events.push_back({Ev::Hit, id, -1, 0, a.pos + a.R.out(p0 + d * hit[0].t0), owner}); return true; }
    auto &D = a.dmg; D.hits++; if (owner >= 0) { e.lastBy = owner; planes[owner].hits++; }
    // armour the bullet can still go through, in millimetres: about 22 mm of steel close in for a .50 API round, less as it slows
    if (kind == 2) { burst(id, p0 + d * std::min(1.0, hit[0].t0 + 0.30 / 14), a.pos + a.R.out(p0 + d * hit[0].t0)); if (D.pilot < 0) D.pilot = 0; a.gauges(); events.push_back({Ev::Hit, id, -2, 0, a.pos + a.R.out(p0 + d * hit[0].t0), owner}); return true; }
    double power = (kind == 1 ? 17 : 22) * std::pow(speed / (kind == 1 ? 730 : 870), 1.6); int first = -1; const V3 at = a.pos + a.R.out(p0 + d * hit[0].t0);
    for (int i = 0; i < n && power > 0.3; i++) { const H &h = hit[i];
      if (h.kind == 0) { Section &s = a.sec[h.i]; const double k = std::min(1.3, power / 16); s.skin = std::max(0.15, s.skin - (s.kind == Section::Wing ? 0.042 : 0.05) * k); if (s.kind != Section::Wing) { const V3 w = p0 + d * h.t0; const bool fin = s.kind == Section::VTail; const double st = fin ? 40 - (w.z - a.data.vtail.z) / 0.0254 : std::fabs(w.y) / 0.0254; a.frame.holeTail(fin ? 2 : s.side > 0, st, 0.25 - (w.x - s.r.x) / a.frame.tailChord(fin ? 2 : 0, st), k); } else { const V3 w = p0 + d * h.t0; const double c = 0.25 - (w.x - s.r.x) / s.chord; a.frame.holeWing(s.side > 0, w.y, c, true, k); a.frame.holeWing(s.side > 0, w.y, c, false, k); } power -= 0.8 / std::max(0.15, std::fabs(u.dot(s.down))); continue; }
      if (h.kind == 1) { const V3 w = p0 + d * h.t0; a.frame.holeBody(a.frame.station(w.x), w.y, w.z + 0.1, 1); power -= 0.8; continue; }
      const Part &p = set.part[h.i]; const double need = p.stop * (h.t1 - h.t0) * 14.0, took = std::min(power, need); if (took < 0.25 && p.sys != Sys::pilot && p.stop > 30) { power -= took; continue; } const double bite = std::min(1.0, 0.35 + took / 8); if (first < 0) first = h.i; injure(id, h.i, set.cell[h.cell], p0 + d * h.t0, bite, power, at); power -= need; }
    if (D.pilot < 0) D.pilot = 0; a.gauges(); events.push_back({Ev::Hit, id, first, 0, at, owner}); return true;
  }
private:
  // A mine shell goes off 30 cm behind the skin. Its gas blows the skin off from inside and breaks what stands near; there are few splinters. Reach and
  // strength are an estimate, set so that about three hits put a fighter out (e)
  void burst(int id, const V3 &q, const V3 &at) {
    auto &e = planes[id]; Aircraft &a = *e.a; auto &F = a.frame; if (burstDepth > 1) return; burstDepth++; const double R = 0.95; auto close_ = [&](double r) { return clampd(1.15 * (1 - r / R), 0, 1); };
    for (auto &s : a.sec) { if (s.gone) continue; const V3 v = q - s.r; const double flat = std::fabs(v.dot(s.down)), y = std::fabs(s.kind == Section::VTail ? v.z : v.y), out = std::max(0.0, y - s.halfSpan), fore = std::max({0.0, v.x - 0.25 * s.chord, -0.75 * s.chord - v.x}), r = std::sqrt(flat * flat + out * out + fore * fore), k = close_(r); if (k <= 0) continue; s.skin = std::max(0.15, s.skin - 0.6 * k);
      if (s.kind == Section::Wing) { const int w = s.side > 0; for (int b = 0; b < Airframe::WB; b++) { const double m = (F.rib(b) + F.rib(b + 1)) / 2, k2 = close_(std::hypot(r, std::fabs(m - std::fabs(q.y)))); if (k2 <= 0 || m < (s.index) * s.halfSpan * 2 || m > (s.index + 1) * s.halfSpan * 2) continue; const double c = 0.25 - v.x / s.chord; for (int j = 0; j < 6; j++) F.hurt(Airframe::wing(w, b, 6 + j), 1.1 * k2); for (int j = 0; j < 6; j++) F.hurt(Airframe::wing(w, b, 12 + j), 0.8 * k2); const double sp = clampd(1 - std::fabs(c - F.edge(0)) * s.chord / 0.7, 0, 1); for (int j = 0; j < 2; j++) F.hurt(Airframe::wing(w, b, j), 0.62 * k2 * sp); F.hurt(Airframe::wing(w, b, 4), 0.7 * k2 * sp); F.hurt(Airframe::wing(w, b, 5), 0.8 * k2); } }
      else { const int t = s.kind == Section::VTail ? 2 : s.side > 0; const double st = t == 2 ? 36 - v.z / 0.0254 : std::fabs(q.y) / 0.0254; for (int b = 0; b < Airframe::bays(t); b++) { const double m = (F.tailRib(t, b) + F.tailRib(t, b + 1)) / 2, k2 = close_(std::hypot(r, (m - st) * 0.0254)); if (k2 > 0) for (int j = 0; j < Airframe::TE; j++) F.hurt(Airframe::tailEl(t, b, j), 0.85 * k2); } } }
    { const double fs = F.station(q.x), unit = F.type ? 1 : 0.0254; const double inside = std::max(0.0, std::fabs(q.y) - 0.35); for (int b = 0; b < Airframe::FB; b++) { const double k = close_(std::hypot(inside, ((F.frame(b) + F.frame(b + 1)) / 2 - fs) * unit)); if (k <= 0) continue; for (int j = 4; j < 12; j++) F.hurt(Airframe::body(b, j), 0.9 * k); for (int j = 0; j < 4; j++) F.hurt(Airframe::body(b, j), 0.45 * k); } }
    const PartSet set = partsOf(a.data.type.frame); std::vector<std::pair<double, int>> close(set.parts, {9.0, -1}); for (int i = 0; i < set.cells; i++) { const Cell &c = set.cell[i]; double r; if (c.line) { const V3 ab = c.b - c.a; const double u = clampd((q - c.a).dot(ab) / std::max(1e-9, ab.dot(ab)), 0, 1); r = (q - (c.a + ab * u)).len() - c.lean.x; } else { const V3 v = q - c.a; r = V3{std::max(0.0, std::fabs(v.x) - c.b.x), std::max(0.0, std::fabs(v.y) - c.b.y), std::max(0.0, std::fabs(v.z) - c.b.z)}.len(); } if (r < close[c.part].first) close[c.part] = {r, i}; }
    for (int p = 0; p < set.parts; p++) { const double k = close_(close[p].first); if (k <= 0.05) continue; const Part &P = set.part[p]; if (P.sys == Sys::spar || P.sys == Sys::spar2 || P.sys == Sys::longeron || P.sys == Sys::armour || P.sys == Sys::mount) continue; const int times = 1 + int(k * (P.stop > 100 ? 2 : 4)); for (int j = 0; j < times; j++) injure(id, p, set.cell[close[p].second], q, k, 12 * k, at); }
    a.w += V3{a.rng.n(), a.rng.n(), a.rng.n()} * 0.05; burstDepth--; }
  int burstDepth = 0;
  void spark(Damage &D, double chance) { if (rng.u() < chance) D.fire = std::max(D.fire, 0.25); } // the one thing still left to chance: whether an incendiary lights what it hits
  void injure(int id, int part, const Cell &c, const V3 &q, double bite, double power, const V3 &at) {
    auto &e = planes[id]; Aircraft &a = *e.a; auto &D = a.dmg; const Part &p = partsOf(a.data.type.frame).part[part]; const int side = p.side > 0; float &left = D.part[part]; const bool was = left > 0; left = std::max(0.0f, left - float(bite / p.hp)); const bool out = was && left <= 0.001f; if (out) left = 0;
    const double fuelThere = a.fuel[side]; Plant &S = a.sys; const int pot = int(clampd((99 - (q.x - 0.09) / 0.0254 - 6) / 7, 0, 5)); // which cylinder of the row
    switch (p.sys) {
      case Sys::armour: case Sys::glass: case Sys::radio: case Sys::panel: case Sys::sight: break; case Sys::battery: if (out) (std::string(p.id) == "battery" ? a.el.battOk : a.el.genOk) = false; break; case Sys::oxygen: if (out) S.o2Hole = true; break; // plates only stop; the game reads the others
      case Sys::gear: S.bearing -= 0.08 * bite; S.oilLineHole += HOLE50 * 0.25 * bite; if (out) S.dead = true; break;
      case Sys::block: S.bearing -= 0.07 * bite; S.cyl[pot + (q.y > 0 ? 0 : 6)].seal -= 0.20 * bite; if (power > 12) S.oilLineHole += HOLE50 * 0.35 * bite; if (out) S.dead = true; spark(D, 0.010); break;
      case Sys::bank: { Cylinder &y = S.cyl[pot + (side ? 0 : 6)]; y.seal = std::max(0.0, y.seal - 0.30 * bite); if (power > 6) y.hole += HOLE50 * bite; if (q.z < c.a.z - c.b.z * 0.4) y.spark = std::max(0.0, y.spark - 0.5); S.coolHole += HOLE50 * 0.35 * bite; spark(D, 0.010); break; } // the cylinder that was hit, not the engine as a whole
      case Sys::blower: S.blow = std::max(0.3, S.blow - 0.06 * bite - (out ? 0.30 : 0)); S.afterHole += HOLE50 * 0.6 * bite; break;
      case Sys::carb: spark(D, 0.06); if (out) S.fuelPump = false; break;
      case Sys::mount: a.frame.hurt(Airframe::M0 + p.n, 1.05 * bite / p.hp); break; // the mount's own element: the rest carries on until the load is too much
      case Sys::coolant: S.coolHole += HOLE50 * bite * p.leak / 0.028; break;
      case Sys::oil: (std::string(p.id) == "oil_tank" ? S.oilTankHole : S.oilLineHole) += HOLE50 * bite * (std::string(p.id) == "oil_cooler" ? 0.6 : 1); break;
      case Sys::fuel: if (fuelThere > 5) { D.fuelLeak[side] += bite; D.seal[side] += out || left <= 0 ? 2.5 : 0.02; spark(D, left <= 0 ? 0.10 : 0.030); } break; // sealed until the rubber is shot to pieces
      case Sys::fuel_empty: spark(D, 0.010); break;
      case Sys::fuel_line: if (out) S.fuelHole += HOLE50; spark(D, 0.07); break;
      case Sys::pilot: { const double hurt = std::min(1.0, power / 8); const double u = a.rng.u(), luck = a.rng.u(); const std::string q = p.id; a.man.hit(q == "pilot_head" ? Human::Head : q == "pilot_body" ? (u < 0.42 ? Human::Chest : u < 0.72 ? Human::Belly : u < 0.86 ? Human::ArmL : Human::ArmR) : u < 0.5 ? Human::LegL : Human::LegR, hurt, luck); D.pilot = std::min(D.pilot, a.man.health()); break; }
      case Sys::elevator: if (out) D.snap(p.n, a.ctl.trimPitch); break;
      case Sys::rudder: if (out) D.snap(p.n, a.ctl.trimYaw); break;
      case Sys::aileron: if (out) D.snap(p.n, a.ctl.trimRoll); break;
      case Sys::gun: if (out) e.guns[p.n].jammed = true; break;
      case Sys::ammo: if (out) e.guns[p.n].ammo = 0; break;
      case Sys::spar: case Sys::spar2: { const double z = std::fabs((q.z - c.a.z) - c.lean.z * (q.y - c.a.y)) / c.b.z; const bool top = (q.z - c.a.z) - c.lean.z * (q.y - c.a.y) < 0, rear = p.sys == Sys::spar2; const int b = a.frame.bayAt(q.y); a.frame.hurt(Airframe::wing(side, b, z > 0.68 ? (rear ? 2 : 0) + !top : 4 + rear), (z > 0.68 ? 0.24 : 0.05) * bite); left = 1; for (int j = 0; j < Airframe::WB; j++) for (int m = 0; m < 2; m++) left = std::min(left, std::max(0.02f, a.frame.left[Airframe::wing(side, j, m + 2 * rear)])); return; } // the caps carry the load, the web between them little
      case Sys::longeron: { const int b = a.frame.frameAt(a.frame.station(q.x)); a.frame.hurt(Airframe::body(b, (p.id[5] == 'u' ? 0 : 2) + side), 0.25 * bite); if (out) D.longerons++; break; }
      case Sys::leg: if (a.gear < 0.5) a.frame.hurt(Airframe::leg(side, p.n), 0.16 * bite); break; // the wheels are in the wing: hits count while they are up
      case Sys::tyre: if (a.gear < 0.5) a.flat[side] = true; break;
      case Sys::mw: a.db.hole += HOLE50 * bite; break;
      case Sys::ammo30: if (out) { e.guns[p.n].ammo = 0; if (a.rng.u() < 0.25) burst(id, q, at); } break;
      case Sys::duct: a.duct = std::max(0.25, a.duct - 0.06 * bite); break;
      case Sys::hydraulic: S.hydHole += 1.2e-5 * bite; if (out) S.hydPump = false; break;
    }
    S.bearing = std::max(0.0, S.bearing); for (auto &y : S.cyl) y.seal = std::max(0.0, y.seal); if (S.dead) { D.engine = 0; D.engineDead = true; }
    if (out) events.push_back({Ev::PartOut, id, part, 0, at, int(e.lastBy)});
  }
};
}
