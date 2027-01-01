// Flight help and autopilot. Both only move the normal controls.
#pragma once
#include "aircraft.hpp"
namespace ww2 {
struct Cmd { double roll = 0, pitch = 0, yaw = 0; };
class Assist {
public:
  double p = 0, r = 0, y = 0, hi = 0, hdg = 0, off = 9, spinT = 0, wantR = 0, lead = 1, down = 0; bool haveHdg = false, landing = false, spinning = false;
  void sync(const Aircraft &a) { p = a.defl[1]; r = a.defl[0]; y = a.defl[2]; haveHdg = false; landing = false; down = 0; if (std::fabs(p) > 0.35) p = 0; lead = a.out.valid ? a.out.gLoad : 1; }
  // 6.5 g: the 8 g limit was set for 8,000 lb, and we weigh 9,760. Rolling hard loads one wing more, so follow() then eases the pull
  static double topG(const Aircraft &a) { const auto &o = a.out; const double qb = 0.5 * o.rho * o.V * o.V, m = 1 - 0.42 * clampd((o.mach - 0.28) / 0.42, 0, 1); return std::min(a.data.type.gUse, qb * a.data.wing.area * (a.data.type.clUse * m + 0.45 * a.flap) / (a.mass * G0) * 0.95); }
  // follow a wanted g and roll command without passing the stalling angle
  void follow(Aircraft &a, double dt, double want, double rollCmd, double yawCmd) {
    want = std::min(want, 6.8 * (1 - 0.22 * std::fabs(clampd(rollCmd, -1, 1))));
    const auto &o = a.out; auto &c = a.ctl; const double qb = 0.5 * o.rho * o.V * o.V, k = clampd(7400 / std::max(qb, 1.0), 0.12, 2.5), base = std::cos(o.pitch) * std::cos(o.roll), aLim = (a.data.type.alphaUse - 5 * clampd((o.mach - 0.28) / 0.42, 0, 1)) / 57.3, e = std::min(want - o.gLoad, (aLim - o.alpha - a.w.y * 0.12) * 22), qRef = G0 * (want - base) / std::max(o.V, 40.0);
    p = clampd(p + e * dt * 0.40 * k, -0.9, 1); lead += (want - lead) * std::min(1.0, dt * 3.2); const double push = clampd((want - lead) * 0.13 * k, -0.5, 0.5); /* a pilot pulls harder at first, until the nose moves */ c.pitch = clampd(p + push + e * 0.05 * k - (a.w.y - qRef) * 0.45 * k, -1, 1);
    // a spin: the wing is past the stall and the aircraft turns about its own path. Stick forward, ailerons in the middle, rudder against the turn, until it stops
    const double turn = a.w.x * std::cos(o.alpha) + a.w.z * std::sin(o.alpha); if (!a.onGround && o.alpha > aLim + 0.02 && std::fabs(turn) > 2.0 && a.w.x * a.w.z > 0 && std::fabs(a.w.z) > 0.7) spinT += dt; else spinT = std::max(0.0, spinT - dt * 2);
    if (spinT > 0.35) spinning = true; if (spinning && o.alpha < 0.17 && std::fabs(turn) < 1.2) { spinning = false; spinT = 0; p = r = 0; lead = o.gLoad; }
    if (spinning) { c.throttle = 0; c.pitch = -1; c.roll = 0; c.yaw = clampd(-turn * 2, -1, 1); return; }
    const bool free = std::fabs(rollCmd) < 0.03; const double low = free && o.agl < 25 && a.gear > 0.5 && std::fabs(o.roll) < 0.6 ? -o.roll * 3.2 : 0; if (free && std::fabs(a.w.x) < 0.3) r = clampd(r - a.w.x * dt * 0.9 * k, -0.5, 0.5); if (low != 0) r = clampd(r + low * dt, -0.5, 0.5); c.roll = clampd(rollCmd + low + r - (free ? a.w.x * 0.5 * k : 0), -1, 1);
    const double feet = clampd(1 - std::fabs(yawCmd) / 0.15, 0, 1); /* fades out as the pedals take over, instead of switching */ y = clampd(y + o.beta * dt * 2.5 * k * feet, -1, 1); c.yaw = clampd(yawCmd * 0.9 + y + o.beta * 1.6 * k * feet - a.w.z * 0.25 * k * (std::fabs(o.roll) < 0.3 ? 1 : 0), -1, 1); a.strain(c.pitch, c.roll);
  }
  // light help: stick and ailerons go straight through, so what you move is what moves. The help only does the feet, and trims slowly while the stick is in the middle
  void light(Aircraft &a, double dt, const Cmd &m) {
    const double p0 = p, r0 = r; apply(a, dt, m); const auto &o = a.out; auto &c = a.ctl; if (!o.valid) return; p = p0; r = r0; if (spinning) return;
    const double qb = 0.5 * o.rho * o.V * o.V, k = clampd(7400 / std::max(qb, 1.0), 0.12, 2.5); if (a.onGround) { p *= 1 - dt; r *= 1 - dt; }
    else { const double level = clampd(std::cos(o.pitch) * std::cos(o.roll), 0.2, 1); if (std::fabs(m.pitch) < 0.04) p = clampd(p + ((level - o.gLoad) * 0.14 - a.w.y * 0.5) * k * dt, -0.35, 0.35); if (std::fabs(m.roll) < 0.04) r = clampd(r - a.w.x * k * 0.5 * dt, -0.25, 0.25); }
    double hp = p * (1 - std::fabs(m.pitch)), hr = r * (1 - std::fabs(m.roll)); a.strain(hp, hr); c.pitch = clampd(m.pitch + hp, -1, 1); c.roll = clampd(m.roll + hr, -1, 1);
  }
  void apply(Aircraft &a, double dt, const Cmd &m) {
    const auto &o = a.out; auto &c = a.ctl; c.toe[0] = c.toe[1] = 0; if (!o.valid) { c.roll = m.roll; c.pitch = m.pitch; c.yaw = m.yaw; return; }
    // Landing: coming down with little power and the wheels out. A small bounce does not count as flying again, so the feet keep steering the same way
    const double height = o.agl - 1.5, track = std::atan2(a.vel.y, a.vel.x), along = std::hypot(a.vel.x, a.vel.y); if (c.throttle > 0.45 || a.gear < 0.9) landing = false; else if (!a.onGround && o.climb < 0.3 && (height > 0.4 || off > 3)) landing = true;
    down = a.onGround ? 2.5 : std::max(0.0, down - dt); const bool hop = landing && !a.onGround && down > 0 && height < 3;
    if (a.onGround || o.ias < 38 || hop) {
      // The help holds one heading from standstill until the wheels leave the ground. The pedals turn that heading, so letting go never makes a jump
      if (!haveHdg) { haveHdg = true; wantR = 0; hdg = landing && along > 15 ? track : o.heading; hi = clampd(a.defl[2], -0.5, 0.5); }
      const double v = std::max(o.ias, 3.0), kv = clampd(28 / v, 0.35, 1.6), askR = m.yaw * std::min(0.30, 0.03 + v / 48) * (v > 30 ? 30 / v : 1); wantR += (askR - wantR) * std::min(1.0, dt * 5); hdg = wrapPi(hdg + wantR * dt); if (landing && along > 12) hdg = wrapPi(hdg + wrapPi(track - hdg) * std::min(1.0, dt * 0.8)); /* roll where it is going */ double e = wrapPi(hdg - o.heading); if (std::fabs(e) > 0.12) { hdg = wrapPi(o.heading + clampd(e, -0.12, 0.12)); e = clampd(e, -0.12, 0.12); }
      hi = clampd(hi + (e * 1.6 + (wantR - a.w.z)) * dt * std::min(1.0, v / 15), -0.75, 0.75); c.yaw = clampd(hi + e * 8 * kv + (wantR - a.w.z) * 6 * kv + m.yaw * 0.25, -1, 1); if (a.ctl.brake > 0.01 && o.ias < 20 && std::fabs(m.yaw) > 0.05) c.yaw = m.yaw;
      // toe brakes help when the rudder alone is not enough, as on the real aircraft; never both, never hard
      if (landing && a.onGround && v < 50 && v > 4) { const double t = clampd((std::fabs(e * 8 + (wantR - a.w.z) * 5) - 0.35) * 0.9, 0, 0.45); c.toe[e * 8 + (wantR - a.w.z) * 5 > 0] = t; }
      c.roll = clampd(m.roll - o.roll * 3 - a.w.x * 0.8, -1, 1);
      const double still = clampd((9 - o.ias) / 4, 0, 1); /* standing or creeping: what you move is what moves */
      const double nose = o.ias < 28 ? 0.35 : c.throttle > 0.5 ? clampd((0.12 - o.pitch) * 4, -0.3, 0.5) : landing ? 0.10 + 0.5 * clampd((40 - o.ias) / 14, 0, 1) : 0.1; c.pitch = clampd(m.pitch + nose - a.w.y * 1.6, -1, 1); if (landing && o.ias > 30) c.pitch = clampd((0.06 + 0.011 * std::max(0.0, 45 - o.ias) - o.pitch) * 2.5 - a.w.y * 4.5 + m.pitch * 0.25, -1, 1); /* at speed it holds the nose where it is, so a bounce does not become a leap */ if (still > 0 && a.onGround) { c.yaw = lerpd(c.yaw, m.yaw, still); c.roll = lerpd(c.roll, m.roll, still); c.pitch = lerpd(c.pitch, m.pitch, still); } p = c.pitch * 0.5; r = 0; y = hi; lead = o.gLoad; off = 0; return;
    }
    haveHdg = false; off += dt;
    const double base = std::cos(o.pitch) * std::cos(o.roll), top = topG(a), want = clampd(m.pitch >= 0 ? base + m.pitch * std::max(0.0, top - base) : base + m.pitch * (base + 2.5), -std::min(3.0, top * 0.63), std::max(top, 0.2)); follow(a, dt, want, m.roll, m.yaw);
    // the last metres: bring the nose in line with the way it moves over the ground, however the wind blows
    if (landing && height < 5 && std::fabs(o.roll) < 0.35) { const double w = clampd((5 - height) / 3, 0, 1), k = clampd(1300 / std::max(400.0, 0.5 * o.rho * o.V * o.V), 0.5, 2), e = clampd(wrapPi(track - o.heading), -0.3, 0.3); y = clampd(y + e * dt * 1.2 * w, -1, 1); c.yaw = clampd(c.yaw * (1 - w) + w * (y + e * 3.2 * k - a.w.z * 1.4 * k + m.yaw * 0.6), -1, 1); }
  }
};
class AutoPilot {
public:
  double iPitch = 0, iElev = 0, iRoll = 0, iYaw = 0, iIas = 0, last = -1;
  void fly(Aircraft &a, double dt, int mode, double v, double bank = 0) { // mode 0: altitude, 1: airspeed, 2: pitch angle
    const auto &o = a.out; if (!o.valid) return; auto &c = a.ctl; const double k = clampd(9000 / std::max(800.0, 0.5 * o.rho * o.V * o.V), 0.12, 3); double th = v;
    if (mode == 0) { const double vs = clampd((v - o.alt) * 0.12, -12, 12), e = clampd((vs - o.climb) / std::max(o.V, 40.0), -0.2, 0.2); iPitch = clampd(iPitch + e * dt * 0.5, -0.3, 0.45); th = iPitch + e * 1.1; }
    else if (mode == 1) { const double e = (o.ias - v) / 60, de = last < 0 ? 0 : (o.ias - last) / dt; last = o.ias; iIas = clampd(iIas + e * dt * 0.10, -0.6, 0.8); th = iIas + e * 0.9 + clampd(de * 0.045, -0.2, 0.2); }
    const double e = clampd(th - o.pitch, -0.35, 0.35), re = wrapPi(bank - o.roll); iElev = clampd(iElev + e * dt * 1.2 * k, -0.8, 0.8); c.pitch = clampd((e * 2.6 * k + iElev - a.w.y * 0.9 * k) * (std::fabs(std::cos(o.roll)) > 0.3 ? 1 : 0.5), -1, 1);
    iRoll = clampd(iRoll + re * dt * 0.4 * k, -0.6, 0.6); c.roll = clampd(re * 1.5 * k - a.w.x * 0.35 * k + iRoll, -1, 1); iYaw = clampd(iYaw + o.beta * dt * 2.5 * k, -1, 1); c.yaw = clampd(iYaw + o.beta * 2.0 * k - a.w.z * 0.3 * k * (bank != 0 ? 0 : 1), -1, 1); a.strain(c.pitch, c.roll);
  }
};
}
