// Flight help and autopilot. Both only move the normal controls.
#pragma once
#include "aircraft.hpp"
namespace ww2 {
struct Cmd { double roll = 0, pitch = 0, yaw = 0; };
class Assist {
public:
  double p = 0, r = 0, y = 0, hi = 0, hdg = 0; bool haveHdg = false;
  void sync(const Aircraft &a) { p = a.defl[1]; r = a.defl[0]; y = a.defl[2]; haveHdg = false; }
  // 6.5 g: the 8 g limit was set for 8,000 lb, and we weigh 9,760. Rolling hard loads one wing more, so follow() then eases the pull
  static double topG(const Aircraft &a) { const auto &o = a.out; const double qb = 0.5 * o.rho * o.V * o.V, m = 1 - 0.42 * clampd((o.mach - 0.28) / 0.42, 0, 1); return std::min(6.5, qb * a.data.wing.area * (1.38 * m + 0.45 * a.flap) / (a.mass * G0) * 0.95); }
  // follow a wanted g and roll command without passing the stalling angle
  void follow(Aircraft &a, double dt, double want, double rollCmd, double yawCmd) {
    want = std::min(want, 6.8 * (1 - 0.22 * std::fabs(clampd(rollCmd, -1, 1))));
    const auto &o = a.out; auto &c = a.ctl; const double qb = 0.5 * o.rho * o.V * o.V, k = clampd(7400 / std::max(qb, 1.0), 0.12, 2.5), base = std::cos(o.pitch) * std::cos(o.roll), aLim = (14.2 - 5 * clampd((o.mach - 0.28) / 0.42, 0, 1)) / 57.3, e = std::min(want - o.gLoad, (aLim - o.alpha - a.w.y * 0.12) * 22), qRef = G0 * (want - base) / std::max(o.V, 40.0);
    p = clampd(p + e * dt * 0.30 * k, -0.9, 1); c.pitch = clampd(p + e * 0.05 * k - (a.w.y - qRef) * 0.45 * k, -1, 1);
    const bool free = std::fabs(rollCmd) < 0.03; const double low = free && o.agl < 25 && a.gear > 0.5 && std::fabs(o.roll) < 0.6 ? -o.roll * 3.2 : 0; if (free && std::fabs(a.w.x) < 0.3) r = clampd(r - a.w.x * dt * 0.9 * k, -0.5, 0.5); if (low != 0) r = clampd(r + low * dt, -0.5, 0.5); c.roll = clampd(rollCmd + low + r - (free ? a.w.x * 0.5 * k : 0), -1, 1);
    if (yawCmd == 0) y = clampd(y + o.beta * dt * 2.5 * k, -1, 1); c.yaw = clampd(yawCmd * 0.8 + y + (yawCmd != 0 ? 0 : o.beta * 1.6 * k) - a.w.z * 0.25 * k * (std::fabs(o.roll) < 0.3 ? 1 : 0), -1, 1);
  }
  void apply(Aircraft &a, double dt, const Cmd &m) {
    const auto &o = a.out; auto &c = a.ctl; if (!o.valid) { c.roll = m.roll; c.pitch = m.pitch; c.yaw = m.yaw; return; }
    if (a.onGround || o.ias < 38) {
      if (m.yaw != 0 || !a.onGround) haveHdg = false; else if (!haveHdg) { haveHdg = true; hdg = o.heading; hi = 0; } const double e = haveHdg ? wrapPi(hdg - o.heading) : 0;
      hi = clampd(hi + e * dt * 4 * std::min(1.0, o.ias / 15), -0.6, 0.6); c.yaw = clampd(m.yaw + (m.yaw != 0 ? 0 : e * 7 + hi) - a.w.z * 2.2, -1, 1); c.roll = clampd(m.roll - o.roll * 3 - a.w.x * 0.8, -1, 1);
      const double nose = o.ias < 28 ? 0.35 : c.throttle > 0.5 ? clampd((0.12 - o.pitch) * 4, -0.3, 0.5) : 0.1; c.pitch = clampd(m.pitch + nose - a.w.y * 1.6, -1, 1); p = c.pitch * 0.5; r = 0; y = c.yaw * 0.5; return;
    }
    const double base = std::cos(o.pitch) * std::cos(o.roll), top = topG(a), want = clampd(m.pitch >= 0 ? base + m.pitch * std::max(0.0, top - base) : base + m.pitch * (base + 2.5), -std::min(3.0, top * 0.63), std::max(top, 0.2)); follow(a, dt, want, m.roll, m.yaw);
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
    iRoll = clampd(iRoll + re * dt * 0.4 * k, -0.6, 0.6); c.roll = clampd(re * 1.5 * k - a.w.x * 0.35 * k + iRoll, -1, 1); iYaw = clampd(iYaw + o.beta * dt * 2.5 * k, -1, 1); c.yaw = clampd(iYaw + o.beta * 2.0 * k - a.w.z * 0.3 * k * (bank != 0 ? 0 : 1), -1, 1);
  }
};
}
