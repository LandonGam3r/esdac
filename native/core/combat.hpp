// Guns, bullets, hits and the world that holds several aircraft.
#pragma once
#include <memory>
#include <vector>
#include "aircraft.hpp"
#include "assist.hpp"
namespace ww2 {
// Drag coefficient of a .50 calibre API M8 bullet by Mach number (shape follows BRL-MR-3810 style data; values approximate).
inline double cd50(double m) { static const double M[] = {0, 0.8, 0.95, 1.05, 1.2, 1.6, 2.0, 2.5, 3.0, 4.0}, C[] = {0.13, 0.13, 0.22, 0.40, 0.42, 0.37, 0.33, 0.295, 0.27, 0.23}; for (int i = 1; i < 10; i++) if (m < M[i]) return lerpd(C[i - 1], C[i], (m - M[i - 1]) / (M[i] - M[i - 1])); return 0.23; }
struct Bullet { V3 pos, vel, prev; int owner; float age; bool tracer; };
struct GunMount { V3 r; int ammo; double next = 0; int count = 0; };
struct GunSpec { double muzzle = 875, rate = 800 / 60.0, mass = 0.0429, calibre = 0.0127, spread = 0.0011, converge = 274; int tracerEvery = 5; };
enum class Ev { Shot, Hit, PartLost, Fire, FireOut, EngineDead, PilotHit, Crash, GroundHit };
struct Event { Ev type; int id, a = 0, b = 0; V3 pos; int by = -1; };
enum Zone { ZWing = 0, ZTailplane, ZFin, ZEngine, ZCockpit, ZTank, ZTail, ZRadiator };

class World {
public:
  struct Entry { std::unique_ptr<Aircraft> a; Assist assist; std::vector<GunMount> guns; int team = 0; double lastBy = -1; int kills = 0, shots = 0, hits = 0; bool wasDead = false, wasFire = false, wasPilot = false, credited = false; };
  std::vector<Entry> planes; std::vector<Bullet> bullets; std::vector<Event> events; GunSpec gun; GroundFn ground = [](double, double) { return 0.0; }; Rng rng; double time = 0; Weather wx; bool unlimitedAmmo = false;

  int add(const AircraftData &d, int team) {
    Entry e; e.a = std::make_unique<Aircraft>(d); e.a->ground = ground; e.a->rng.s = 0x1234567ull * (planes.size() + 3) + 77; e.team = team;
    for (int s : {-1, 1}) for (int i = 0; i < 3; i++) e.guns.push_back({V3{0.95, s * (2.08 + i * 0.22), 0.27 - i * 0.02}, i == 0 ? 400 : 270});
    planes.push_back(std::move(e)); return int(planes.size()) - 1;
  }
  void rearm(int id) { auto &g = planes[id].guns; for (size_t i = 0; i < g.size(); i++) g[i].ammo = i % 3 == 0 ? 400 : 270; }
  int ammo(int id) const { int n = 0; for (auto &g : planes[id].guns) n += g.ammo; return n; }
  bool alive(int id) const { const auto &a = *planes[id].a; return a.crashed == Crash::None && a.dmg.pilot > 0.05; }

  void step(double dt) {
    time += dt;
    for (int id = 0; id < int(planes.size()); id++) { auto &e = planes[id]; Aircraft &a = *e.a; const bool was = a.crashed != Crash::None; a.wx = wx; a.step(dt); if (!was) shoot(id, dt);
      for (auto &l : a.lost) events.push_back({Ev::PartLost, id, l.kind, l.side * 100 + l.from * (l.side < 0 ? -1 : 1), a.pos, int(e.lastBy)});
      if (a.dmg.engineDead && !e.wasDead) { e.wasDead = true; events.push_back({Ev::EngineDead, id, 0, 0, a.pos, int(e.lastBy)}); }
      if ((a.dmg.fire > 0) != e.wasFire) { e.wasFire = a.dmg.fire > 0; events.push_back({e.wasFire ? Ev::Fire : Ev::FireOut, id, 0, 0, a.pos, int(e.lastBy)}); }
      if (a.dmg.pilot <= 0.05 && !e.wasPilot) { e.wasPilot = true; events.push_back({Ev::PilotHit, id, 0, 0, a.pos, int(e.lastBy)}); }
      if (!was && a.crashed != Crash::None) events.push_back({Ev::Crash, id, int(a.crashed), 0, a.pos, int(e.lastBy)});
    }
    for (size_t i = 0; i < planes.size(); i++) for (size_t j = i + 1; j < planes.size(); j++) { Aircraft &a = *planes[i].a, &b = *planes[j].a; if (a.crashed == Crash::None && b.crashed == Crash::None && (a.pos - b.pos).len() < 6.5) for (int k : {int(i), int(j)}) { planes[k].a->crashed = Crash::Collision; events.push_back({Ev::Crash, k, int(Crash::Collision), 0, planes[k].a->pos, -1}); } }
    fly(dt);
    for (int id = 0; id < int(planes.size()); id++) { auto &e = planes[id]; if (!e.credited && (e.a->crashed != Crash::None || !alive(id) || wingless(*e.a))) { e.credited = true; if (e.lastBy >= 0 && int(e.lastBy) != id) planes[int(e.lastBy)].kills++; } }
  }
  static bool wingless(const Aircraft &a) { int n = 0; for (auto &s : a.sec) if (s.gone && s.kind == Section::Wing) n++; int t = 0; for (auto &s : a.sec) if (s.gone && s.kind == Section::HTail) t++; return n >= 2 || t >= 3; }
  // where the guns' mean point of impact is at a distance, in body axes (used by sight and AI)
  double flightTime(double range, double rho = 1.0) const { return range / (gun.muzzle * (1 - 0.00042 * range * rho)); }

private:
  void shoot(int id, double dt) {
    auto &e = planes[id]; Aircraft &a = *e.a; if (!a.ctl.fire || a.dmg.pilot <= 0.05) { for (auto &g : e.guns) g.next = std::max(0.0, g.next - dt); return; }
    int gi = 0; for (auto &g : e.guns) { const int side = g.r.y > 0; if (a.sec[side * a.data.wing.sections + 2].gone) { gi++; continue; } g.next -= dt; if (g.next <= 0 && g.ammo > 0) { g.next += (1 / gun.rate) * (0.96 + 0.08 * rng.u()); if (g.next < 0) g.next = 0; if (!unlimitedAmmo) g.ammo--; e.shots++; g.count++;
        // barrels toe in and tilt up slightly to meet the sight line at the chosen distance
        const double t = flightTime(gun.converge), drop = 0.5 * G0 * t * t; V3 aim{gun.converge, 0, -drop}; V3 d = (aim - g.r).norm(); d = (d + V3{0, gun.spread * rng.n(), gun.spread * rng.n()}).norm();
        Bullet b; b.pos = a.pos + a.R.out(g.r + V3{0.4, 0, 0}); b.prev = b.pos; b.vel = a.vel + a.R.out(a.w.cross(g.r)) + a.R.out(d) * gun.muzzle; b.owner = id; b.age = float(-dt * rng.u()); b.tracer = g.count % gun.tracerEvery == 0; bullets.push_back(b); events.push_back({Ev::Shot, id, gi, 0, b.pos, id});
        a.vel += a.R.out(d) * (-gun.mass * gun.muzzle * 1.35 / a.mass); } gi++; }
  }
  void fly(double dt) {
    const double k = 0.5 * PI * gun.calibre * gun.calibre / 4 / gun.mass;
    for (size_t i = 0; i < bullets.size();) { Bullet &b = bullets[i]; const Air air = atmosphere(std::max(0.0, -b.pos.z)); const V3 rel = b.vel - wx.wind; const double v = rel.len(); b.vel += rel * (-k * air.rho * v * cd50(v / air.a) * dt); b.vel.z += G0 * dt; b.prev = b.pos; b.pos += b.vel * dt; b.age += float(dt); bool dead = b.age > 6;
      const double gh = ground(b.pos.x, b.pos.y); if (!dead && -b.pos.z < gh) { events.push_back({Ev::GroundHit, -1, gh <= 0.01 ? 1 : 0, 0, {b.pos.x, b.pos.y, -gh}, b.owner}); dead = true; }
      for (int id = 0; !dead && id < int(planes.size()); id++) { if (id == b.owner && b.age < 0.5) continue; Aircraft &a = *planes[id].a; if (a.crashed != Crash::None) continue; const V3 d = b.pos - a.pos; const double L = (b.pos - b.prev).len(); if (d.dot(d) > (9 + L) * (9 + L)) continue; dead = strike(id, b, dt); }
      if (dead) { bullets[i] = bullets.back(); bullets.pop_back(); } else i++; }
  }
  static bool capsule(const V3 &p, const V3 &d, double x0, double x1, double y, double z, double rad, double &t) { // axis along the fuselage
    const double py = p.y - y, pz = p.z - z, A = d.y * d.y + d.z * d.z; double t0 = 0, t1 = 1; if (A < 1e-12) { if (py * py + pz * pz > rad * rad) return false; } else { const double B = py * d.y + pz * d.z, C = py * py + pz * pz - rad * rad, D = B * B - A * C; if (D < 0) return false; const double s = std::sqrt(D); t0 = std::max(t0, (-B - s) / A); t1 = std::min(t1, (-B + s) / A); }
    if (std::fabs(d.x) < 1e-12) { if (p.x < x0 || p.x > x1) return false; } else { double a = (x0 - p.x) / d.x, b = (x1 - p.x) / d.x; if (a > b) std::swap(a, b); t0 = std::max(t0, a); t1 = std::min(t1, b); } if (t0 > t1) return false; t = t0; return true; }
  bool strike(int id, Bullet &b, double dt) {
    auto &e = planes[id]; Aircraft &a = *e.a; const V3 p1 = a.R.in(b.pos - a.pos), p0 = a.R.in(b.prev - (a.pos - a.vel * dt)), d = p1 - p0; struct H { double t; int zone, sec; }; H hit[6]; int n = 0; double t;
    for (int i = 0; i < int(a.sec.size()) && n < 3; i++) { const Section &s = a.sec[i]; if (s.gone) continue; const double dn = d.dot(s.down); if (std::fabs(dn) < 1e-9) continue; t = (s.r - p0).dot(s.down) / dn; if (t < 0 || t > 1) continue; const V3 q = p0 + d * t - s.r; if (q.x > 0.27 * s.chord || q.x < -0.75 * s.chord) continue; const double y = s.kind == Section::VTail ? q.z : q.y; if (std::fabs(y) > s.halfSpan) continue; hit[n++] = {t, int(s.kind), i}; }
    static const struct { double x0, x1, y, z, r; int zone; } Z[] = {{0.55, 2.75, 0, 0, 0.42, ZEngine}, {-1.35, 0.45, 0, -0.22, 0.42, ZCockpit}, {-2.25, -1.35, 0, 0, 0.42, ZTank}, {-5.3, -2.25, 0, 0, 0.27, ZTail}, {-2.1, -0.2, 0, 0.80, 0.27, ZRadiator}};
    for (auto &z : Z) if (n < 6 && capsule(p0, d, z.x0, z.x1, z.y, z.z, z.r, t)) hit[n++] = {t, z.zone, -1};
    if (!n) return false; std::sort(hit, hit + n, [](const H &x, const H &y) { return x.t < y.t; });
    const double energy = clampd(((b.vel - a.vel).len() / 800) * ((b.vel - a.vel).len() / 800), 0.15, 1.5); auto &D = a.dmg; D.hits++; if (b.owner >= 0) { e.lastBy = b.owner; planes[b.owner].hits++; }
    double pow_ = energy; for (int i = 0; i < std::min(n, 3); i++) { const double u = rng.u(), k = pow_; switch (hit[i].zone) {
        case ZWing: { Section &s = a.sec[hit[i].sec]; const int side = s.side > 0; s.skin = std::max(0.15, s.skin - 0.042 * k); s.spar -= (u < 0.24 ? 0.19 : 0.015) * k; if (s.index < 3 && u > 0.55) { D.fuelLeak[side] += 0.10 * k * (rng.u() < 0.6 ? 0.25 : 1); if (a.fuel[side] > 10 && rng.u() < 0.035 * k) D.fire = std::max(D.fire, 0.25); } if (s.ail > 0 && u > 0.93) D.aileron *= 0.6; break; }
        case ZTailplane: { Section &s = a.sec[hit[i].sec]; s.skin = std::max(0.15, s.skin - 0.05 * k); s.spar -= (u < 0.2 ? 0.16 : 0.02) * k; if (u > 0.94) D.elevator *= 0.65; break; }
        case ZFin: { Section &s = a.sec[hit[i].sec]; s.skin = std::max(0.15, s.skin - 0.05 * k); s.spar -= (u < 0.2 ? 0.14 : 0.02) * k; if (u > 0.92) D.rudder *= 0.6; break; }
        case ZEngine: D.engine = std::max(0.0, D.engine - (u < 0.35 ? 0.14 : 0.04) * k); if (u > 0.60) D.coolantLeak += 0.012 * k; else if (u > 0.42) D.oilLeak += 0.010 * k; if (D.engine <= 0) D.engineDead = true; if (rng.u() < 0.022 * k) D.fire = std::max(D.fire, 0.2); break;
        case ZRadiator: D.coolantLeak += (u < 0.55 ? 0.02 : 0.004) * k; break;
        case ZCockpit: { const double front = std::fabs((b.vel - a.vel).norm().dot(a.R.out({1, 0, 0}))); if (u < (front > 0.93 ? 0.10 : 0.26)) D.pilot -= (0.35 + 0.6 * rng.u()) * k; break; } // armour plate and engine shield from behind and ahead
        case ZTank: if (u > 0.5) { D.fuelLeak[0] += 0.05 * k; D.fuelLeak[1] += 0.05 * k; } if (rng.u() < 0.03 * k) D.fire = std::max(D.fire, 0.25); break;
        case ZTail: if (u > 0.93) D.elevator *= 0.6; else if (u > 0.88) D.rudder *= 0.6; for (auto &s : a.sec) if (s.kind != Section::Wing) s.spar -= 0.006 * k; break; } pow_ *= 0.55; }
    if (D.pilot < 0) D.pilot = 0; const V3 at = a.pos + a.R.out(p0 + d * hit[0].t); events.push_back({Ev::Hit, id, hit[0].zone, hit[0].sec, at, b.owner}); return true;
  }
};
}
