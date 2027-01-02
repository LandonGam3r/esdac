// Starting, electricity and the propeller governor. All figures not marked (e) come from the manual AN 01-60JE-2:
// battery 24 V, 34 Ah (p.350 of the scan); generator 28.5 V, 100 A, regulator 27.5 to 28.5 V (p.339, p.341); Eclipse 840 starter
// that cranks directly, with a booster coil for the spark (p.229-232); booster pump 12 to 14 lb/sq in; primer 3 to 4 seconds cold,
// 1 second hot (p.76); Hamilton Standard 24D50-65 with blade stops at 23 and 65 degrees, no feathering (p.189).
#pragma once
#include "plant.hpp"
namespace ww2 {
enum Sw : unsigned { BATT = 1, GENR = 2, MAGR = 4, MAGL = 8, FUEL = 16, BOOST = 32, PRIME = 64, CRANK = 128, MIXRUN = 256, MIXRICH = 512, HORNOFF = 1024, NOMG = 2048, NOMK = 4096 }; // the last two: this press of a trigger is not for the machine guns, or not for the cannon (K-4)
constexpr unsigned FLYING = BATT | GENR | MAGR | MAGL | FUEL | BOOST | MIXRUN;
struct Electric {
  static constexpr double AH = 34, INNER = 0.022 /* ohm (e) */; double soc = 1, bus = 28, battA = 0, genA = 0, load = 0, starterA = 0; bool battOk = true, genOk = true, charging = false;
  double open() const { return battOk ? 22.6 + 2.6 * std::pow(clampd(soc, 0, 1), 0.6) : 0; }
  // the generator comes in at about 1,150 engine rpm (e); below that the battery carries everything
  void step(double dt, unsigned sw, double rpm, double extra) {
    const bool bat = (sw & BATT) && battOk && soc > 0; charging = (sw & GENR) && genOk && rpm > (charging ? 1000 : 1150); load = 14 /* inverter, radio, instruments (e) */ + ((sw & BOOST) && (sw & FUEL) ? 7 : 0) + ((sw & PRIME) ? 2 : 0) + extra; const double all = load + starterA; double g = 0, b = 0;
    if (charging) { g = std::min(100.0, all + (bat ? clampd((28.2 - open()) / 0.09, 0, 100) : 0)); b = bat ? g - all : 0; bus = g >= all || bat ? (g < all ? open() + b * INNER : 28.2) : 0; } else { b = bat ? -all : 0; bus = bat ? std::max(0.0, open() - all * INNER) : 0; }
    genA = g; battA = b; soc = clampd(soc + b * dt / (AH * 3600) * (b > 0 ? 0.85 : 1), 0, 1); }
};
struct Motor {
  double lit = 1, wet = 0, beta = -1, beat = 0, jerk = 0, was = 0, shaft = 0; int next = 0, pops = 0; std::array<float, 12> fired{}; Rng r; static constexpr double INERTIA = 24.8; // crank, blower and propeller at crank speed, kg m2; the propeller is 90% of it
  // ---- the propeller. Blade angle at 42 in from the hub; the blade's own zero-lift angle sits 5.06 degrees below its chord (tuned: windmills at J = 1.05 on the fine stop)
  static constexpr double FINE = 23, COARSE = 65, ZERO = 5.06, ST = PI * 42 / 67, SLOPE = 0.11 / 28.06 /* 2,300 rpm at 30 inHg standing still */, FAST = 1.18;
  static double inflow(double J) { return std::atan(J / ST) * 180 / PI; }
  static double cp(double beta, double J) { return SLOPE * std::max(-15.0, beta + ZERO - inflow(J)) * (1 + FAST * J * J); }
  static double angleFor(double want, double J) { return clampd(want / (SLOPE * (1 + FAST * J * J)) + inflow(J) - ZERO, FINE, COARSE); }
  // Oil from the governor turns the blades coarse, springless flyweights feel the speed. Without oil the blades twist themselves to the fine stop
  void govern(double dt, double rpm, double set, double oilP) { const double k = clampd((oilP - 8 * PSI) / (22 * PSI), 0, 1), acc = (rpm - was) / dt; was = rpm; jerk += (acc - jerk) * std::min(1.0, dt * 40); beta = clampd(beta + (clampd((rpm - set + 0.35 * jerk) * 0.12, -15, 15) * k - 4 * (1 - k)) * dt, FINE, COARSE); }
  // ---- starting: beat by beat, until the engine runs by itself
  double need(double coolT) const { return clampd(1 - (coolT - 15) / 60, 0.28, 1); } // how much priming a cold or a hot engine wants
  struct In { double dt, rpm, coolT, fuelP, volts, feed; unsigned sw; bool fuel, dead; };
  void step(const In &q, double &kick) {
    kick = 0; const bool sparks = q.sw & (MAGL | MAGR), mix = (q.sw & (MIXRUN | MIXRICH)) && (q.sw & FUEL) && q.fuel && q.feed > 0.25, turning = q.rpm > (lit > 0.5 ? 230 : 285);
    lit = clampd(lit + ((sparks && mix && turning && !q.dead ? 1.0 : 0.0) - lit) * std::min(1.0, q.dt / (sparks && mix ? 0.9 : 0.30)), 0, 1); if (lit > 0.985 && sparks && mix && !q.dead) { lit = 1; wet = 0; return; }
    if ((q.sw & PRIME) && (q.sw & FUEL) && q.volts > 15 && q.fuelP > 5 * PSI) wet += q.dt / 3.5; if (mix && lit < 0.3 && q.rpm < 170 && q.fuelP > 5 * PSI) wet += q.dt * 0.35; /* with the mixture open the carburettor floods a standing engine */ wet *= 1 - q.dt / 45;
    beat += q.rpm / 10 * q.dt; while (beat >= 1) { beat -= 1; const int k = next; next = (next + 1) % 12; const double x = wet / need(q.coolT), carb = mix ? 0.9 * clampd((q.rpm - 130) / 200, 0, 1) : 0 /* the carburettor takes over as air begins to flow */, spark = !sparks ? 0 : (q.sw & CRANK) && q.volts > 15 ? 1 : clampd((q.rpm - 120) / 150, 0, 1), p = std::max({x > 0.02 ? 0.72 * std::exp(-std::pow(std::log(x) / 0.75, 2)) : 0.0, 0.97 * lit, carb}) * spark; wet *= 0.985;
      const bool go = !q.dead && r.u() < p; fired[k] = go ? float(0.7 + 0.6 * r.u()) : 0; if (go) { pops++; if (lit < 0.9) kick += 2100 * fired[k] * clampd(1 - q.rpm / 900, 0, 1) * (1 - lit); } }
  }
};
// What the crew chief's check list does, step by step. It only moves the switches, so a replay sees the same start
class AutoStart {
public:
  int phase = 0; double t = 0; int tries = 0, p0 = 0; static constexpr int STARTING = 1, STOPPING = 10;
  bool busy() const { return phase != 0; } void start() { phase = STARTING; t = 0; tries = 0; } void stop() { phase = STOPPING; t = 0; }
  const char *says() const { static const char *S[] = {"", "Battery on, fuel on, booster pump on", "Priming", "Ignition on both, starter", "It fires: mixture to run"}; return phase >= 10 ? "Mixture to idle cut-off" : S[phase]; }
  void step(double dt, unsigned &sw, double rpm, const Motor &m, const Plant &s) { if (!phase) return; t += dt; auto to = [&](int p) { phase = p; t = 0; };
    if (phase == 1) { sw = (sw | BATT | GENR | FUEL | BOOST) & ~(MIXRUN | MIXRICH | MAGL | MAGR | CRANK | PRIME); if (t > 1.2 && (s.fuelP > 9 * PSI || t > 5)) to(2); }
    else if (phase == 2) { sw |= PRIME; sw &= ~CRANK; if (m.wet >= m.need(s.coolT) * 0.95 || t > 6) { sw &= ~PRIME; to(3); } }
    else if (phase == 3) { sw |= MAGL | MAGR | CRANK; if (t < dt * 1.5) p0 = m.pops; if (rpm > 200 && m.pops > p0 + 3) to(4); else if (t > 9) { if (++tries > 5) { sw &= ~(CRANK | MAGL | MAGR); phase = 0; } else to(2); } }
    else if (phase == 4) { sw |= MIXRUN; if (rpm > 420) sw &= ~CRANK; if (m.lit > 0.9) { sw &= ~CRANK; phase = 0; } else if (rpm < 120 && t > 3) { sw &= ~MIXRUN; if (++tries > 5) { sw &= ~(CRANK | MAGL | MAGR); phase = 0; } else to(2); } }
    else { sw &= ~(MIXRUN | MIXRICH | PRIME | CRANK | BOOST); if (rpm < 25 || t > 25) { sw &= ~(MAGL | MAGR | FUEL | BATT | GENR); phase = 0; } } }
};
}
