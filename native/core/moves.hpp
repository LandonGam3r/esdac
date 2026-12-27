// Recognises manoeuvres from how the aircraft turned: the sum of pitching and rolling over the last seconds.
#pragma once
#include "aircraft.hpp"
namespace ww2 {
class Moves {
public:
  enum Kind { None, Loop, Immelmann, SplitS, AileronRoll, BarrelRoll, BreakTurn, SustainedTurn, ZoomClimb, SteepDive, PullOut, Stall }; static constexpr int N = 12;
  static const char *name(int k) { static const char *S[N] = {"", "Loop", "Immelmann", "Split-S", "Aileron roll", "Barrel roll", "Break turn", "Sustained turn", "Zoom climb", "Steep dive", "Dive pull-out", "Stall"}; return S[k < 0 || k >= N ? 0 : k]; }
  int last = None; double at = -99, peak = 0, change = 0; // what, when, highest g, height won or lost
  void step(const Aircraft &a, double dt) {
    const auto &o = a.out; if (!o.valid || a.onGround || a.crashed != Crash::None) { reset(); return; } t += dt; if ((wait += dt) < 0.05) { q += a.w.y * dt; p += a.w.x * dt; hi = std::max(hi, o.gLoad); return; }
    q += a.w.y * dt; p += a.w.x * dt; hi = std::max(hi, o.gLoad); S s{t, q, p, o.alt, hi, o.heading, o.roll, o.pitch, o.climb, o.ias}; q = p = 0; hi = -9; wait = 0; h[n % M] = s; n++;
    if (t < quiet) return; double Q = 0, P = 0, H = 0, g = -9, late = 0, steep = 0; const S now = s; const int k = std::min(n, M);
    for (int i = 0; i < k; i++) { const S &x = h[(n - 1 - i) % M]; if (x.t < start || now.t - x.t > 30) break; Q += x.q; P += x.p; g = std::max(g, x.g); steep = std::max(steep, std::fabs(x.pitch)); if (i) H += wrapPi(prev.hd - x.hd); prev = x; const double T = now.t - x.t, dh = now.alt - x.alt; const bool flat = std::fabs(now.roll) < 0.7; if (T < 4) late += x.p;
      if (Q > 5.9 && std::fabs(P) < 1.3) return done(Loop, g, dh, now);
      if (Q > 2.6 && Q < 4.4 && std::fabs(P) > 2.4 && std::fabs(P) < 4.0 && T > 4 && flat && std::fabs(now.pitch) < 0.6) { if (dh > 200 && std::fabs(late) > 1.8) return done(Immelmann, g, dh, now); if (dh < -200 && std::fabs(late) < 1.2) return done(SplitS, g, dh, now); }
      if (std::fabs(P) > 5.8 && T < 14 && flat) return done(Q > 0.45 ? BarrelRoll : AileronRoll, g, dh, now);
      if (T > 2 && T < 3.2 && steep < 0.8 && std::fabs(H) > 0.75 && g > 4.2 && std::fabs(now.roll) > 1.0 && std::fabs(P) < 1.5) return done(BreakTurn, g, dh, now);
      if (steep < 0.7 && std::fabs(H) > 3.1 && T > 6 && std::fabs(dh) < 400 && std::fabs(P) < 2.5) return done(SustainedTurn, g, dh, now);
      if (now.t > small && T > 4 && dh > 350 && now.pitch > 0.45 && std::fabs(P) < 1.2) { small = now.t + 15; return done(ZoomClimb, g, dh, now, true); }
      if (now.t > small && T > 3 && dh < -350 && now.pitch < -0.42 && std::fabs(P) < 1.2) { diving = true; small = now.t + 15; return done(SteepDive, g, dh, now, true); } }
    if (diving && now.climb > -10 && now.g > 2.5) { diving = false; return done(PullOut, now.g, 0, now); }
    if (o.buffet > 0.85 && o.ias < 60) return done(Stall, now.g, 0, now); }
  void reset() { n = 0; t = 0; at = -99; last = None; quiet = start = small = 0; q = p = wait = 0; hi = -9; diving = false; }
  double age() const { return t - at; }
private:
  struct S { double t, q, p, alt, g, hd, roll, pitch, climb, ias; }; static constexpr int M = 640; S h[M], prev{}; int n = 0; double t = 0, q = 0, p = 0, hi = -9, wait = 0, quiet = 0, start = 0, small = 0; bool diving = false;
  void done(int k, double g, double dh, const S &now, bool part = false) { last = k; at = now.t; peak = g; change = dh; quiet = now.t + (part ? 0.3 : 1.5); if (!part) start = now.t; } // a climb or dive can still grow into a loop or a split-S
};
}
