// The computer pilot: see, decide, attack, break off. It moves the same controls as a person
// and flies the same aircraft, with reaction time and aiming error set by its skill.
#pragma once
#include "combat.hpp"
namespace ww2 {
class AiPilot {
public:
  enum Mode { Patrol, Attack, Defend, Extend, Climb, Recover, Land } mode = Patrol; int target = -1; double skill = 0.7; double homeAlt = 1800; V3 station; Rng rng;
  void fly(World &w, int id, double dt) {
    auto &e = w.planes[id]; Aircraft &a = *e.a; auto &o = a.out; auto &c = a.ctl; if (a.crashed != Crash::None || !o.valid) return; c.fire = false; if (a.dmg.pilot <= 0.05) { c.throttle = std::min(c.throttle, 0.4); return; }
    if (a.onGround) { c.throttle = 1; c.flap = 0.4; e.assist.apply(a, dt, {}); return; } c.gearDown = false; c.flap = 0; c.trimPitch = c.trimRoll = c.trimYaw = 0; c.rpm = 3000;
    think -= dt; hold -= dt; if (think <= 0) { think = 0.15 + 0.9 * (1 - skill); pick(w, id); }
    V3 want = a.R.out({1, 0, 0}), los; double throttle = 0.8, gMax = Assist::topG(a) * (0.52 + 0.47 * skill); bool wep = false; const V3 fwd = a.R.out({1, 0, 0});
    if (mode == Patrol || target < 0) { const V3 d = station - a.pos; const double hd = std::hypot(d.x, d.y) > 2500 ? std::atan2(d.y, d.x) : o.heading + 0.25; const double climb = clampd((homeAlt - o.alt) / 1500, -0.15, 0.18); want = level(o, hd, climb); gMax = std::min(gMax, 2.5); }
    else { const Aircraft &t = *w.planes[target].a; const V3 d = t.pos - a.pos; const double R = std::max(1.0, d.len()), t1 = w.flightTime(std::min(R, 900.0), o.rho / 1.225);
      const V3 acc = (t.vel - seenVel) * (1 / std::max(dt, 1e-4)); const double lag = dt / (0.08 + 0.7 * (1 - skill)); seenAcc += (acc - seenAcc) * std::min(1.0, lag); seenVel = t.vel; if (seenAcc.len() > 80) seenAcc = seenAcc.norm() * 80;
      const V3 dir = d * (1 / R), rv = t.vel - a.vel; const double closing = -rv.dot(dir), off = std::acos(clampd(fwd.dot(dir), -1, 1)), aspect = std::acos(clampd(t.R.out({1, 0, 0}).dot(dir), -1, 1)); // aspect 0: I am behind him
      if (mode == Attack) { wep = R < 1500; throttle = 1; V3 aimAt = d; if (R < 1100) aimAt = d + rv * t1 + seenAcc * (0.5 * t1 * t1) - V3{0, 0, 0.5 * G0 * t1 * t1 * 0.6}; else aimAt = d + t.vel * std::min(6.0, R / 220) * 0.7;
        if (R < 1100) aimAt = aimAt - a.R.out({0, 0, 0.137 - (0.137 + SIGHT) * R / w.gun.converge}); // the guns sit below the sight line and cross it at 300 yd
        if (R < 700 && closing > 45 && off > 0.5 && aspect > 0.7) aimAt.z -= R * 0.45; // too fast to follow the turn: go high instead
        if (R < 900 && aspect < 0.8) { const double wantClose = clampd((R - 130) * 0.09, -8, 60); throttle = clampd(0.62 + (wantClose - closing) * 0.05, 0, 1); }
        style -= dt; if (style <= 0) { style = 5 + 5 * rng.u(); vertical = rng.u() < 0.55; } if (off > 0.9 && R < 2500) { if (o.ias > 118 && vertical) aimAt.z -= R * 0.7 + 200; else if (o.ias > 118 && skill > 0.4) throttle = 0.35; else if (o.ias < 85 && o.agl > 700) aimAt.z += R * 0.12; } if (R < 1100) los = (rv - dir * rv.dot(dir)) * (1 / R); const bool headOn = aspect > 2.0 && closing > 120; if ((R < 70 && closing > 3) || (R < closing * 1.6 && closing > 6 && aspect < 2.0 && R < 160) || (headOn && R < closing * 2.1)) { los = {}; aimAt = d.norm() * std::max(R, 60.0) + V3{-dir.y, dir.x, d.z > 0 ? -0.5 : 0.5} * 130; } // pass each other on the right
        noise += (rng.n() * 0.030 * (1 - skill) - noise) * std::min(1.0, dt * 1.5); noise2 += (rng.n() * 0.030 * (1 - skill) - noise2) * std::min(1.0, dt * 1.5); want = aimAt.norm() + a.R.out({0, noise * 3, noise2 * 3}); want = want.norm();
        const double miss = std::acos(clampd(fwd.dot(want), -1, 1)), width = 5.0 / R; const bool ok = R < 300 + 150 * skill && R > 45 && miss < width * 0.75 + 0.004 && e.team != w.planes[target].team; if (ok) burst = 0.35 + 0.4 * rng.u(); burst -= dt; c.fire = burst > 0 && ok; for (size_t i = 0; i < w.planes.size(); i++) if (int(i) != id && w.planes[i].team == e.team && w.planes[i].a->crashed == Crash::None) { const V3 f = w.planes[i].a->pos - a.pos; if (f.len() < R + 80 && fwd.dot(f.norm()) > 0.995) c.fire = false; } }
      else if (mode == Defend) { wep = true; throttle = 1; if (hold <= 0) { hold = 2.5 + 2 * rng.u(); jink = rng.u() < 0.35 ? -jink : jink; } V3 side = a.R.in(dir); const double s = side.y >= 0 ? 1 : -1; V3 lvl = V3{-std::sin(o.heading), std::cos(o.heading), 0} * (s * jink); want = (fwd * 0.4 + lvl + V3{0, 0, o.alt > 900 ? 0.16 : -0.02}).norm(); }
      else if (mode == Extend) { wep = true; throttle = 1; want = level(o, std::atan2(-d.y, -d.x), o.ias < 105 ? 0.06 : o.agl > 500 ? -0.04 : 0.02); gMax = std::min(gMax, 4.0); }
      else if (mode == Climb) { wep = true; throttle = 1; const double hd = std::atan2(dir.y, dir.x), g = o.ias > 95 ? 0.32 : o.ias > 75 ? 0.18 : 0.02; want = level(o, hd, g); gMax = std::min(gMax, 3.0); } }
    if (o.agl < 700 && want.z > 0 && mode != Patrol) { want.z *= clampd((o.agl - 150) / 550, 0, 1); want = want.norm(); } // keep height in hand
    if (a.coolantT > 118) wep = false; if (a.coolantT > 121 || a.dmg.engine < 0.5) throttle = std::min(throttle, 0.8);
    // stay clear of every aircraft that is about to come within a few wingspans
    for (int i = 0; i < int(w.planes.size()); i++) { if (i == id || w.planes[i].a->crashed != Crash::None) continue; const V3 d = w.planes[i].a->pos - a.pos, v = w.planes[i].a->vel - a.vel; const double vv = v.dot(v); if (d.len() > 700 || vv < 4) continue; const double tc = -d.dot(v) / vv; if (tc < 0 || tc > 1.9) continue; V3 m = d + v * tc; if (m.len() > 32) continue; V3 side = m.len() > 3 ? m.norm() * -1 : a.R.out({0, 0.7, -0.7}); side = side - fwd * side.dot(fwd); want = (fwd + side.norm() * 0.6).norm(); los = {}; gMax = Assist::topG(a); if (tc < 0.8) c.fire = false; }
    // never fly into the ground: compare the height left with the height a pull-out needs
    const double sink = std::max(0.0, -o.climb), gA = std::max(1.5, Assist::topG(a) * 0.72) - 1, need = sink * sink / (2 * G0 * gA) + sink * (1.1 + 1.1 * std::fabs(o.roll) / PI) + 130; double ahead = 0; for (double s : {1.5, 3.0, 5.0, 7.0}) { const double x = a.pos.x + a.vel.x * s, y = a.pos.y + a.vel.y * s; ahead = std::max(ahead, w.ground(x, y) + 90 - (o.alt + o.climb * s * 0.5) ); }
    if (o.agl < need || ahead > 0) { const V3 f{std::cos(o.heading), std::sin(o.heading), 0}; want = (f + V3{0, 0, -0.55}).norm(); los = {}; gMax = Assist::topG(a); c.fire = false; throttle = 1; urgent = 0.4; } urgent -= dt;
    if (o.ias < 52 && o.agl > 150) { want = V3{std::cos(o.heading), std::sin(o.heading), 0.25}.norm(); los = {}; gMax = 1.0; throttle = 1; }
    steer(e.assist, a, dt, want, los, gMax); c.throttle += clampd(throttle - c.throttle, -dt * 1.2, dt * 1.2); c.wep = wep && c.throttle > 0.97;
  }

private:
  static V3 level(const Readings &o, double hd, double climb) { const double h = o.heading + clampd(wrapPi(hd - o.heading), -0.9, 0.9); return {std::cos(h) * std::cos(climb), std::sin(h) * std::cos(climb), -std::sin(climb)}; }
  double think = 0, hold = 0, jink = 1, burst = 0, style = 0, noise = 0, noise2 = 0, urgent = 0; V3 seenVel, seenAcc; bool vertical = false;
  void pick(World &w, int id) {
    auto &e = w.planes[id]; Aircraft &a = *e.a; double best = 1e18; int bi = -1, threat = -1; double tr = 1e9;
    for (int i = 0; i < int(w.planes.size()); i++) { if (i == id || w.planes[i].team == e.team || !w.alive(i) || World::wingless(*w.planes[i].a)) continue; const Aircraft &t = *w.planes[i].a; const V3 d = t.pos - a.pos; const double R = d.len(), ang = std::acos(clampd(a.R.out({1, 0, 0}).dot(d.norm()), -1, 1)); double s = R * (1 + 0.6 * ang) * (i == target ? 0.7 : 1); for (auto &p : w.planes) (void)p; if (R < 14000 && s < best) { best = s; bi = i; }
      const double his = std::acos(clampd(t.R.out({1, 0, 0}).dot(d.norm() * -1), -1, 1)); if (R < 950 && his < 0.55 && ang > 1.35 && R < tr) { tr = R; threat = i; } }
    if (bi != target) { target = bi; if (bi >= 0) seenVel = w.planes[bi].a->vel; seenAcc = {}; }
    if (threat >= 0 && rng.u() < 0.35 + 0.65 * skill) { if (threat != target) { target = threat; seenVel = w.planes[threat].a->vel; } mode = Defend; return; }
    if (target < 0) { mode = Patrol; return; } const Aircraft &t = *w.planes[target].a; const V3 d = t.pos - a.pos; const double R = d.len(), mine = a.out.alt + a.out.V * a.out.V / 19.6, his = t.out.alt + t.out.V * t.out.V / 19.6, off = std::acos(clampd(a.R.out({1, 0, 0}).dot(d.norm()), -1, 1));
    if (w.ammo(id) <= 0) { mode = Extend; return; } if (mode == Extend && R < 1700 && a.out.ias < 140) return; if (a.out.ias < 72 && off > 1.4 && R < 1200) { mode = Extend; return; } if (R > 2200 && his > mine + 250) { mode = Climb; return; } mode = Attack;
  }
  // Point the lift where the turn needs it: aim error plus the target's drift across the sky, plus holding up the weight.
  static void steer(Assist &as, Aircraft &a, double dt, const V3 &want, const V3 &los, double gMax) {
    const auto &o = a.out; const V3 fwd = a.R.out({1, 0, 0}); const double c = clampd(fwd.dot(want), -1, 1), ang = std::acos(c); V3 perp = want - fwd * c; perp = ang > 1e-4 ? perp.norm() * ang : V3{};
    const double K = ang < 0.12 ? 2.6 : 2.2; const V3 acc = (perp * K + (los - fwd * los.dot(fwd))) * o.V; const V3 L = a.R.in(acc - V3{0, 0, G0}) * (1 / G0); const V3 b = a.R.in(want);
    double g = std::hypot(L.y, L.z), err = std::atan2(L.y, -L.z); if (g < 0.9 && -L.z < 0.35 && std::fabs(L.y) < 0.7) { err = -clampd(o.roll, -0.5, 0.5) * 0.3 + L.y * 0.8; g = -L.z; } else g *= std::fabs(err) < 1.3 ? std::max(0.0, std::cos(err)) : 0.0; g = clampd(g, -1.2, gMax); if (std::fabs(err) >= 1.3) g = 0.3;
    double roll = clampd(err * 2.1 - a.w.x * 0.42, -1, 1); if (std::fabs(roll) < 0.031) roll = 0.031; as.follow(a, dt, g, roll, ang < 0.05 && b.y != 0 ? clampd(b.y * 9, -0.35, 0.35) : 0);
  }
};
}
