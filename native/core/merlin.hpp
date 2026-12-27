// The Packard V-1650-7 from the inside: twelve cylinders followed by crank angle. Each holds a mass of gas with one
// pressure and temperature; valves let it in and out, the spark burns it, the walls cool it, the piston takes the work.
// Sources: bore, stroke, compression, firing order, valve timing: Merlin maintenance manual (1946). Blower wheels, gear
// ratios, spark timing, heat to coolant, oil and aftercooler: NACA test of the V-1650-7. Marked (e): estimate.
#pragma once
#include "vec.hpp"
namespace ww2 {
namespace v1650 {
constexpr double BORE = 5.4 * 0.0254, STROKE = 6.0 * 0.0254, CRANK = STROKE / 2, ROD = 10.5 * 0.0254 /* (e) */, CR = 6.0, AP = PI * BORE * BORE / 4, VD = AP * STROKE, VC = VD / (CR - 1);
constexpr double IO = 360 - 31, IC = 540 + 52, EO = 180 - 72, EC = 360 + 12; // degrees after the firing top dead centre: intake opens 31 before, shuts 52 after; exhaust opens 72 before, shuts 12 after
constexpr int ORDER[12] = {0, 11, 3, 8, 1, 10, 5, 6, 2, 9, 4, 7}; // 1A 6B 4A 3B 2A 5B 6A 1B 3A 4B 5A 2B; 0-5 bank A, 6-11 bank B
constexpr double LOW = 5.802, HIGH = 7.349, WHEEL1 = 12.0 * 0.0254, WHEEL2 = 10.2 * 0.0254;
inline double fireAt(int c) { for (int i = 0; i < 12; i++) if (ORDER[i] == c) return i * 60.0; return 0; }
inline double pistonDrop(double deg) { const double a = deg * PI / 180, s = std::sin(a); return CRANK * (1 - std::cos(a)) + ROD - std::sqrt(ROD * ROD - CRANK * CRANK * s * s); }
inline double lift(double a, double open, double shut) { a = std::fmod(a - open + 1440, 720); const double w = std::fmod(shut - open + 720, 720); if (a >= w) return 0; const double s = std::sin(PI * a / w); return s * s * (1.6 - 0.6 * s * s); }
}
struct Cylinder { // what battle damage and wear do to one cylinder
  double seal = 1, spark = 1, hole = 0; // compression left, sparking plugs working (two: 1, one: 0.5), hole to the outside in m2
  double worth() const { return clampd(seal * (spark <= 0 ? 0 : 0.92 + 0.08 * clampd(spark * 2 - 1, 0, 1)) * std::exp(-hole * 9000), 0, 1); }
};
class Merlin {
public:
  struct Gas { double m = 0.002, T = 350, p = 1e5, fuel = 0, burnt = 0, work = 0, peak = 0, ang = 0, lastWork = 0, lastPeak = 0; }; Gas g[13]; // number 12 is an undamaged cylinder, the yardstick
  float tp[12][180] = {}, tT[12][180] = {}; double theta = 0, torque = 0, indicated = 0, ratio = 1, airflow = 0, swing = 0; bool warm = false;
  static double frictionHp(double rpm) { const double n = rpm / 1000, f = (0.97 + 0.15 * n + 0.05 * n * n) * 1e5; return f * 12 * v1650::VD * rpm / 120 / 745.7; }
  // map: manifold pressure in Pa, Tm: mixture temperature in K, pe: outside pressure, wall: cylinder wall in K, feed: share of the wanted fuel that arrives
  void step(double dt, double rpm, double map, double Tm, double pe, double wall, double feed, const Cylinder *c, bool lit) {
    using namespace v1650; const double turn = rpm * 6 * dt; if (turn <= 0) { torque = 0; return; } if (!warm) { warm = true; for (int i = 0; i < 13; i++) { g[i].ang = std::fmod(720 - (i < 12 ? fireAt(i) : 0), 720); g[i].T = Tm; g[i].p = map; g[i].m = map * (VC + AP * pistonDrop(g[i].ang)) / (287 * Tm); } }
    const int n = std::max(1, int(std::ceil(turn / 4))); const double da = turn / n, h = dt / n, om = rpm * 2 * PI / 60, Sp = 2 * STROKE * rpm / 60; double tq = 0, lo = 1e18, hi = -1e18, in = 0;
    for (int k = 0; k < n; k++) { double t = 0; for (int i = 0; i < 13; i++) { Gas &q = g[i]; static const Cylinder whole; const Cylinder &d = i < 12 ? c[i] : whole; const double a0 = q.ang, a1 = a0 + da, V0 = VC + AP * pistonDrop(a0), V1 = VC + AP * pistonDrop(a1);
        const double R = 287, gam = clampd(1.40 - 7.0e-5 * (q.T - 300), 1.24, 1.4), cv = R / (gam - 1);
        // squeeze or stretch the gas, then add and remove heat and mass
        double T = q.T * std::pow(V0 / V1, gam - 1), m = q.m, p = m * R * T / V1, E = 0;
        const double sp = lit && d.spark > 0 ? 45 : -1, len = d.spark > 0.75 ? 62 : 80; // two flames burn faster than one
        if (sp > 0 && q.fuel > 0) { double x = std::fmod(a1 + sp, 720) / len; x = x < 0 ? 0 : x; const double f = x >= 1 || std::fmod(a1 + sp, 720) > 300 ? (x > 0 && std::fmod(a1 + sp, 720) < 300 ? 1 : q.burnt) : 1 - std::exp(-5 * x * x * x); if (f > q.burnt) { E += (f - q.burnt) * q.fuel; q.burnt = f; } }
        const double w = 2.28 * Sp + (q.burnt > 0 && a1 < 200 ? 8 : 0), hc = 3.26 * std::pow(BORE, -0.2) * std::pow(std::max(p, 1e3) / 1000, 0.8) * std::pow(T, -0.55) * std::pow(w, 0.8), Aw = 2.3 * AP + PI * BORE * (V1 / AP); E -= hc * Aw * (T - wall) * h * 0.80;
        T = std::max(200.0, T + E / (m * cv)); p = m * R * T / V1;
        auto flow = [&](double area, double pu, double Tu, double pd) { if (area <= 0 || pu <= pd) return 0.0; const double r = std::max(pd / pu, 0.528); return area * pu / std::sqrt(R * Tu) * std::sqrt(7.0 * (std::pow(r, 1.4286) - std::pow(r, 1.7143))); };
        auto swap = [&](double area, double po, double To, bool out) { if (area <= 0) return 0.0; double dm = po > p ? flow(area, po, To, p) * h : -flow(area, p, T, po) * h; const double full = (po * V1 / (R * (po > p ? To : T)) - m) * 0.45; dm = std::fabs(dm) > std::fabs(full) ? full : dm; if (dm > 0 && out) { /* air drawn back in */ } const double cp = cv + R; T = std::max(200.0, (m * cv * T + dm * cp * (dm > 0 ? To : T)) / ((m + dm) * cv)); m += dm; p = m * R * T / V1; return dm; };
        const double li = lift(a1, IO, IC), le = lift(a1, EO, EC); const double got = swap(li * 0.00205, map, Tm, false); if (got > 0 && i < 12) in += got; swap(le * 0.0019, pe * 1.06, 900, true);
        if (d.hole > 0 || d.seal < 1) swap(0.6 * d.hole + (1 - d.seal) * 1.6e-4, pe, 320, true);
        if (a0 < IC && a1 >= IC) { q.fuel = m * clampd(1 - 0.055 * 1.0, 0, 1) * 0.0665 * 43.5e6 * FUELUSE * (i == 12 ? 1 : feed < 0.25 ? 0 : clampd(feed, 0, 1)); q.burnt = 0; } // rich mixture: the air sets the heat
        q.work += (q.p + p) / 2 * (V1 - V0) - pe * (V1 - V0); q.peak = std::max(q.peak, p); q.T = T; q.m = m; q.p = p;
        if (a1 >= 720) { q.ang = a1 - 720; q.lastWork = q.work; q.lastPeak = q.peak; q.work = 0; q.peak = 0; } else q.ang = a1;
        if (i < 12) { const int b = std::min(179, int(q.ang / 4)); tp[i][b] = float(p); tT[i][b] = float(T); t += (p - pe) * (V1 - V0) / (da * PI / 180); } }
      tq += t; lo = std::min(lo, t); hi = std::max(hi, t); }
    theta = std::fmod(theta + turn, 720); torque = tq / n; const double k = std::min(1.0, dt * 8); swing += ((hi - lo) - swing) * k; airflow += (in / dt - airflow) * k;
    double sum = 0; for (int i = 0; i < 12; i++) sum += g[i].lastWork; const double f = frictionHp(rpm) * 745.7 * 120 / std::max(rpm, 60.0), best = 12 * g[12].lastWork; indicated = sum * rpm / 120 / 745.7; ratio = best > f * 1.05 ? clampd((sum - f) / (best - f), -1, 1.05) : 1; (void)om; }
  // power at the propeller shaft: indicated less friction and what the blower takes (kg/s through both wheels)
  double brakeHp(double rpm, bool high, double hot = 0) const { return indicated - frictionHp(rpm) - airflow * 1005 * blowerRise(rpm, high) / 745.7 - hot; }
  static double stageRise(double rpm, bool high, double wheel) { const double u = PI * wheel * rpm * (high ? v1650::HIGH : v1650::LOW) / 60; return 0.88 * u * u / 1005; }
  static double blowerRise(double rpm, bool high) { return stageRise(rpm, high, v1650::WHEEL1) + stageRise(rpm, high, v1650::WHEEL2); }
  static constexpr double FUELUSE = 0.90; // share of the heat that is released in time (tuned to 1,490 hp at 61 inHg)
};
}
