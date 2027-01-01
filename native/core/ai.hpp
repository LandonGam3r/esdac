// The computer pilot: see, decide, attack, break off. It moves the same controls as a person
// and flies the same aircraft, with reaction time and aiming error set by its skill.
#pragma once
#include "combat.hpp"
namespace ww2 {
// What a pilot can learn. First 20 numbers bend the rules below (0 = as written, +1 = 2.7 times as much, -1 = 0.37 times).
// The rest is a small neural network that looks at the fight and adds its own corrections; all zeros = no corrections.
struct Brain { static constexpr int GENES = 20, NIN = 14, NHID = 8, NOUT = 5, N = GENES + NIN * NHID + (NHID + 1) * NOUT; float p[N] = {};
  double gene(int i, double base) const { return base * std::exp(clampd(p[i], -1.5, 1.5)); }
  void think(const double *in, double *out) const { double h[NHID]; const float *q = p + GENES; for (double &x : h) { double s = 0; for (int i = 0; i < NIN; i++) s += *q++ * in[i]; x = std::tanh(s); } for (int o = 0; o < NOUT; o++) { double s = *q++; for (double x : h) s += *q++ * x; out[o] = std::tanh(s); } }
};
class AiPilot {
public:
  const Brain *brain = nullptr;
  // The body of a learning pilot. Negative = take the preset skill. quick: how fast he sees and decides; steady: how still he aims; tough: how much g he pulls
  double quick = -1, steady = -1, tough = -1, bold = 0; // bold, -1 to 1: how he chose to fly today
  double qk() const { return quick < 0 ? skill : quick; } double st() const { return steady < 0 ? skill : steady; } double tg() const { return tough < 0 ? skill : tough; }
  enum Mode { Patrol, Attack, Defend, Extend, Climb, Recover, Land } mode = Patrol; int target = -1; double skill = 0.7; double homeAlt = 1800; V3 station; Rng rng;
  // what he saw and decided at this moment, for whoever looks over his shoulder
  struct Mind { V3 want; double g = 0, gMax = 0, off = 0, aspect = 0, range = 0, closing = 0, flight = 0, energy = 0, need = 0, throttle = 0; double tip[Brain::NOUT] = {}; int rule = 0; bool fire = false; } mind; // rule: 0 none, 1 avoiding somebody, 2 pulling out, 3 too slow, 4 sight fading
  void fly(World &w, int id, double dt) {
    auto &e = w.planes[id]; Aircraft &a = *e.a; auto &o = a.out; auto &c = a.ctl; if (a.crashed != Crash::None || !o.valid) return; c.fire = false; if (!a.awake && a.dmg.pilot > 0.05) return; /* he has fainted */ if (a.dmg.pilot <= 0.05) { c.throttle = std::min(c.throttle, 0.4); return; }
    if (a.onGround) { c.throttle = 1; c.flap = 0.4; e.assist.apply(a, dt, {}); return; } c.gearDown = false; c.flap = 0; c.trimPitch = c.trimRoll = c.trimYaw = 0; c.rpm = 3000;
    const bool other = a.data.type.frame != 0; const GunMount *gm = other ? w.aimGun(id) : nullptr; const GunSpec &mg = gm ? w.spec(gm->kind) : w.gun; if (other) c.rpm = a.data.engine.maxRpm; // not a P-51: its own guns and engine
    think -= dt; hold -= dt; if (think <= 0) { think = 0.15 + 0.9 * (1 - qk()); pick(w, id); }
    V3 want = a.R.out({1, 0, 0}), los; double throttle = 0.8, gMax = Assist::topG(a) * G(17, 0.52 + 0.47 * tg()) * (1 + 0.08 * bold); gMax = std::min(gMax, Assist::topG(a)); bool wep = false; double tip[Brain::NOUT] = {}; const V3 fwd = a.R.out({1, 0, 0});
    if (mode == Patrol || target < 0) { const V3 d = station - a.pos; const double hd = std::hypot(d.x, d.y) > 2500 ? std::atan2(d.y, d.x) : o.heading + 0.25; const double climb = clampd((homeAlt - o.alt) / 1500, -0.15, 0.18); want = level(o, hd, climb); gMax = std::min(gMax, 2.5); }
    else { const Aircraft &t = *w.planes[target].a; const V3 d = t.pos - a.pos; const double R = std::max(1.0, d.len()), t1 = other ? w.flightTime(mg, std::min(R, 900.0), o.rho / 1.225) : w.flightTime(std::min(R, 900.0), o.rho / 1.225);
      const V3 acc = (t.vel - seenVel) * (1 / std::max(dt, 1e-4)); const double lag = dt / (0.08 + 0.7 * (1 - qk())); seenAcc += (acc - seenAcc) * std::min(1.0, lag); seenVel = t.vel; if (seenAcc.len() > 80) seenAcc = seenAcc.norm() * 80;
      const V3 dir = d * (1 / R), rv = t.vel - a.vel; const double closing = -rv.dot(dir), off = std::acos(clampd(fwd.dot(dir), -1, 1)), aspect = std::acos(clampd(t.R.out({1, 0, 0}).dot(dir), -1, 1)); // aspect 0: I am behind him
      if (brain && R < 3000) { const V3 b = a.R.in(dir); const double e = (o.alt + o.V * o.V / 19.6 - t.out.alt - t.out.V * t.out.V / 19.6) / 500, in[Brain::NIN] = {1, clampd(R / 600, 0, 3), clampd(closing / 80, -2, 2), off / 1.5, aspect / 1.5, clampd(-d.z / 400, -2, 2), clampd(e, -2, 2), o.ias / 120 - 1, t.out.V / 150 - 1, b.x, b.y, b.z, mode == Defend ? 1.0 : 0.0, clampd(o.gLoad / 5, -1, 1.5)}; brain->think(in, tip); }
      if (mode == Attack) { wep = R < 1500; throttle = 1; V3 aimAt = d; if (R < 1100) aimAt = d + rv * t1 + seenAcc * (0.5 * t1 * t1) - V3{0, 0, 0.5 * G0 * t1 * t1 * 0.6}; else aimAt = d + t.vel * std::min(6.0, R / 220) * 0.7;
        if (R < 1100) { const double low = gm ? gm->r.z : 0.137; aimAt = aimAt - a.R.out({0, 0, low - (low + sightUp(a)) * R / mg.converge}); } // the guns sit below the sight line and cross it at 300 yd
        if (R < 700 && closing > 45 && off > 0.5 && aspect > 0.7) aimAt.z -= R * G(3, 0.45); // too fast to follow the turn: go high instead
        if (R < 900 && aspect < 0.8) { const double wantClose = clampd((R - G(1, 130)) * G(0, 0.09), -8, 60); throttle = clampd(0.62 + (wantClose - closing) * G(2, 0.05), 0, 1); }
        style -= dt; if (style <= 0) { style = 5 + 5 * rng.u(); vertical = rng.u() < G(4, 0.55); } if (off > 0.9 && R < 2500) { if (o.ias > G(6, 118) && vertical) aimAt.z -= (R * 0.7 + 200) * G(5, 1); else if (o.ias > 118 && qk() > 0.4) throttle = 0.35; else if (o.ias < 85 && o.agl > 700) aimAt.z += R * 0.12; } if (R < 1100) los = (rv - dir * rv.dot(dir)) * (1 / R); const bool headOn = aspect > 2.0 && closing > 120; if ((R < 70 && closing > 3) || (R < closing * G(8, 1.6) && closing > 6 && aspect < 2.0 && R < 160) || (headOn && R < closing * G(7, 2.1))) { los = {}; aimAt = d.norm() * std::max(R, 60.0) + V3{-dir.y, dir.x, d.z > 0 ? -0.5 : 0.5} * 130; } // pass each other on the right
        noise += (rng.n() * 0.030 * (1 - st()) - noise) * std::min(1.0, dt * 1.5); noise2 += (rng.n() * 0.030 * (1 - st()) - noise2) * std::min(1.0, dt * 1.5); want = aimAt.norm() + a.R.out({0, noise * 3, noise2 * 3}); want = want.norm();
        const double miss = std::acos(clampd(fwd.dot(want), -1, 1)), width = 5.0 / R; const bool ok = R < G(9, 300 + 150 * st()) * (1 + 0.25 * bold) * (1 + 0.5 * tip[4]) && R > 45 && miss < width * G(10, 0.75) * (1 + 0.5 * tip[4]) + 0.004 && e.team != w.planes[target].team; if (ok) burst = G(11, 0.35 + 0.4 * rng.u()); burst -= dt; c.fire = burst > 0 && ok; for (size_t i = 0; i < w.planes.size(); i++) if (int(i) != id && w.planes[i].team == e.team && w.planes[i].a->crashed == Crash::None) { const V3 f = w.planes[i].a->pos - a.pos; if (f.len() < R + 80 && fwd.dot(f.norm()) > 0.995) c.fire = false; } }
      else if (mode == Defend) { wep = true; throttle = 1; if (hold <= 0) { hold = G(12, 2.5 + 2 * rng.u()); jink = rng.u() < 0.35 ? -jink : jink; } V3 side = a.R.in(dir); const double s = side.y >= 0 ? 1 : -1; V3 lvl = V3{-std::sin(o.heading), std::cos(o.heading), 0} * (s * jink); want = (fwd * 0.4 + lvl + V3{0, 0, o.alt > 900 ? G(13, 0.16) : -0.02}).norm(); }
      else if (mode == Extend) { wep = true; throttle = 1; want = level(o, std::atan2(-d.y, -d.x), o.ias < 105 ? 0.06 : o.agl > 500 ? -0.04 : 0.02); gMax = std::min(gMax, 4.0); }
      else if (mode == Climb) { wep = true; throttle = 1; const double hd = std::atan2(dir.y, dir.x), g = o.ias > 95 ? 0.32 : o.ias > 75 ? 0.18 : 0.02; want = level(o, hd, g); gMax = std::min(gMax, 3.0); } }
    mind.rule = 0; mind.range = 0; if (mode != Patrol && target >= 0) { const Aircraft &t = *w.planes[target].a; const V3 d = t.pos - a.pos; mind.range = d.len(); const V3 dir = d * (1 / std::max(1.0, mind.range)); mind.closing = -(t.vel - a.vel).dot(dir); mind.off = std::acos(clampd(fwd.dot(dir), -1, 1)); mind.aspect = std::acos(clampd(t.R.out({1, 0, 0}).dot(dir), -1, 1)); mind.flight = other ? w.flightTime(mg, std::min(mind.range, 900.0), o.rho / 1.225) : w.flightTime(std::min(mind.range, 900.0), o.rho / 1.225); mind.energy = o.alt + o.V * o.V / 19.6 - t.out.alt - t.out.V * t.out.V / 19.6; } for (int i = 0; i < Brain::NOUT; i++) mind.tip[i] = tip[i];
    if (brain && target >= 0 && mode != Patrol) { want = (want + a.R.out({0, tip[0] * 0.45, 0}) + V3{0, 0, -tip[1] * 0.45}).norm(); throttle = clampd(throttle + tip[2] * 0.6, 0, 1); gMax = std::min(gMax * (1 + 0.35 * tip[3]), Assist::topG(a)); if (std::fabs(tip[0]) + std::fabs(tip[1]) > 0.5) c.fire = false; }
    if (o.agl < 700 && want.z > 0 && mode != Patrol) { want.z *= clampd((o.agl - 150) / 550, 0, 1); want = want.norm(); } // keep height in hand
    if (other && (a.db.mw < 1 || a.db.hard > 570)) wep = false; /* without water-methanol, or after ten minutes, full boost kills the engine */ if (a.coolantT > 118) wep = false; if (a.coolantT > 121 || a.dmg.engine < 0.5) throttle = std::min(throttle, 0.8);
    gMax *= 1 - 0.55 * a.man.grey(); if (a.man.grey() > 0.4) mind.rule = 4; if (a.man.dark() > 0.7) c.fire = false; // he lets go a little when his sight fades
    // stay clear of every aircraft that is about to come within a few wingspans
    for (int i = 0; i < int(w.planes.size()); i++) { if (i == id || w.planes[i].a->crashed != Crash::None) continue; const V3 d = w.planes[i].a->pos - a.pos, v = w.planes[i].a->vel - a.vel; const double vv = v.dot(v); if (d.len() > 700 || vv < 4) continue; const double tc = -d.dot(v) / vv; if (tc < 0 || tc > 1.9) continue; V3 m = d + v * tc; if (m.len() > 32) continue; V3 side = m.len() > 3 ? m.norm() * -1 : a.R.out({0, 0.7, -0.7}); side = side - fwd * side.dot(fwd); want = (fwd + side.norm() * 0.6).norm(); los = {}; gMax = Assist::topG(a); mind.rule = 1; if (tc < 0.8) c.fire = false; }
    // never fly into the ground: compare the height left with the height a pull-out needs
    const double sink = std::min(o.V, std::max(0.0, -o.climb + 0.7 * G0 * std::max(0.0, -std::cos(o.roll)) * std::max(0.0, o.gLoad))), gA = std::max(1.5, Assist::topG(a) * 0.68) - 1, /* upside down, pulling makes the dive steeper still */ steep = o.V > 1 ? std::sqrt(std::max(0.0, 1 - sink * sink / (o.V * o.V))) : 1, need = o.V * o.V * (1 - steep) / (G0 * gA) + sink * (1.3 + 1.5 * std::fabs(o.roll) / PI / clampd(a.hold[0], 0.3, 1) /* rolling takes longer when the stick is heavy */) + 170; /* a circle flown at this speed, from the dive angle to level */ double ahead = 0; for (double s : {1.5, 3.0, 5.0, 7.0}) { const double x = a.pos.x + a.vel.x * s, y = a.pos.y + a.vel.y * s; ahead = std::max(ahead, w.ground(x, y) + 90 - (o.alt + o.climb * s * 0.5) ); }
    if (o.agl < need || ahead > 0) { const V3 f{std::cos(o.heading), std::sin(o.heading), 0}; want = (f + V3{0, 0, -0.55}).norm(); los = {}; gMax = Assist::topG(a); c.fire = false; throttle = o.pitch < -0.35 && o.ias > 170 ? 0.1 : 1; urgent = 0.4; mind.rule = 2; } urgent -= dt; mind.need = need;
    if (o.ias < 52 && o.agl > 150) { want = V3{std::cos(o.heading), std::sin(o.heading), 0.25}.norm(); los = {}; gMax = 1.0; throttle = 1; mind.rule = 3; }
    steer(e.assist, a, dt, want, los, gMax, G(18, 1)); c.throttle += clampd(throttle - c.throttle, -dt * 1.2, dt * 1.2); c.wep = wep && c.throttle > 0.97; mind.want = want; mind.gMax = gMax; mind.throttle = throttle; mind.fire = c.fire;
  }

private:
  double G(int i, double base) const { return brain ? brain->gene(i, base) : base; }
  static V3 level(const Readings &o, double hd, double climb) { const double h = o.heading + clampd(wrapPi(hd - o.heading), -0.9, 0.9); return {std::cos(h) * std::cos(climb), std::sin(h) * std::cos(climb), -std::sin(climb)}; }
  double think = 0, hold = 0, jink = 1, burst = 0, style = 0, noise = 0, noise2 = 0, urgent = 0; V3 seenVel, seenAcc; bool vertical = false;
  void pick(World &w, int id) {
    auto &e = w.planes[id]; Aircraft &a = *e.a; double best = 1e18; int bi = -1, threat = -1; double tr = 1e9;
    for (int i = 0; i < int(w.planes.size()); i++) { if (i == id || w.planes[i].team == e.team || !w.alive(i) || World::wingless(*w.planes[i].a)) continue; const Aircraft &t = *w.planes[i].a; const V3 d = t.pos - a.pos; const double R = d.len(), ang = std::acos(clampd(a.R.out({1, 0, 0}).dot(d.norm()), -1, 1)); double s = R * (1 + 0.6 * ang) * (i == target ? 0.7 : 1); for (auto &p : w.planes) (void)p; if (R < 14000 && s < best) { best = s; bi = i; }
      const double his = std::acos(clampd(t.R.out({1, 0, 0}).dot(d.norm() * -1), -1, 1)); if (R < G(19, 950) && his < 0.55 && ang > 1.35 && R < tr) { tr = R; threat = i; } }
    if (bi != target) { target = bi; if (bi >= 0) seenVel = w.planes[bi].a->vel; seenAcc = {}; }
    if (threat >= 0 && rng.u() < 0.35 + 0.65 * qk()) { if (threat != target) { target = threat; seenVel = w.planes[threat].a->vel; } mode = Defend; return; }
    if (target < 0) { mode = Patrol; return; } const Aircraft &t = *w.planes[target].a; const V3 d = t.pos - a.pos; const double R = d.len(), mine = a.out.alt + a.out.V * a.out.V / 19.6, his = t.out.alt + t.out.V * t.out.V / 19.6, off = std::acos(clampd(a.R.out({1, 0, 0}).dot(d.norm()), -1, 1));
    if (w.ammo(id) <= 0) { mode = Extend; return; } if (mode == Extend && R < 1700 && a.out.ias < G(14, 140)) return; if (a.out.ias < G(15, 72) * (1 - 0.15 * bold) && off > 1.4 && R < 1200) { mode = Extend; return; } if (R > 2200 && his > mine + G(16, 250)) { mode = Climb; return; } mode = Attack;
  }
  // Point the lift where the turn needs it: aim error plus the target's drift across the sky, plus holding up the weight.
  static void steer(Assist &as, Aircraft &a, double dt, const V3 &want, const V3 &los, double gMax, double keen) {
    const auto &o = a.out; const V3 fwd = a.R.out({1, 0, 0}); const double c = clampd(fwd.dot(want), -1, 1), ang = std::acos(c); V3 perp = want - fwd * c; perp = ang > 1e-4 ? perp.norm() * ang : V3{};
    const double K = (ang < 0.12 ? 2.6 : 2.2) * keen; const V3 acc = (perp * K + (los - fwd * los.dot(fwd))) * o.V; const V3 L = a.R.in(acc - V3{0, 0, G0}) * (1 / G0); const V3 b = a.R.in(want);
    double g = std::hypot(L.y, L.z), err = std::atan2(L.y, -L.z); if (g < 0.9 && -L.z < 0.35 && std::fabs(L.y) < 0.7) { err = -clampd(o.roll, -0.5, 0.5) * 0.3 + L.y * 0.8; g = -L.z; } else g *= std::fabs(err) < 1.3 ? std::max(0.0, std::cos(err)) : 0.0; g = clampd(g, -1.2, gMax); if (std::fabs(err) >= 1.3) g = 0.3;
    double roll = clampd(err * 2.1 - a.w.x * 0.42, -1, 1); if (std::fabs(roll) < 0.031) roll = 0.031; as.follow(a, dt, g, roll, ang < 0.05 && b.y != 0 ? clampd(b.y * 9, -0.35, 0.35) : 0);
  }
};
}
