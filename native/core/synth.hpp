// Sound made from the engine's own numbers: each of the twelve cylinders fires in order, so
// the note follows rpm and manifold pressure exactly, and a hurt cylinder is heard missing its beat. No recordings.
#pragma once
#include "vec.hpp"
namespace ww2 {
inline int v1650k(int beat) { return beat; } // the starting model counts beats in the firing order too
class EngineSynth {
  double ph = 0, bl = 0, prop = 0, e1 = 0, e2 = 0, lp = 0, lp2 = 0, w1 = 0, w2 = 0, r1 = 0, r2 = 0, b1 = 0, hp = 0, hx = 0, s1 = 0, s2 = 0; double cyl[12]; float pulse = 0; int last = -1; double amp = 0, dec = 0, miss = 0, i1 = 0, i2 = 0; Rng rng; double rpmS = 0, mapS = 10; bool known = false, cranking = false; double gearWas = 0, flapWas = 0, rollWas = 0, clunk = 0, chirp = 0, hyd = 0, stS = 0, stN = 0, sp = 0, pp = 0, hp1 = 0, h1 = 0, h2 = 0, c1 = 0, c2 = 0, q1 = 0, q2 = 0, t1 = 0, t2 = 0, wv = 0;
public:
  explicit EngineSynth(int seed) { rng.s = 0xABCDEFull * (seed + 1) + 3; for (double &c : cyl) c = 0.85 + 0.3 * rng.u(); }
  // everything about the aircraft that can be heard
  struct Hear { double rpm = 0, map = 10, ias = 0, buffet = 0, gear = 0, flap = 0, health = 1; const float *bang = nullptr; bool inside = false; double roll = 0, lit = 1; const float *fired = nullptr; double starter = 0, volts = 28, tip = 0; bool pump = false, horn = false; };
  void render(float *o, int n, double rate, double rpm, double map, double ias, double buffet, double gear, double flap, double health, const float *bang, bool inside, double roll) { Hear h; h.rpm = rpm; h.map = map; h.ias = ias; h.buffet = buffet; h.gear = gear; h.flap = flap; h.health = health; h.bang = bang; h.inside = inside; h.roll = roll; render(o, n, rate, h); }
  void render(float *o, int n, double rate, const Hear &H) {
    const double rpm = H.rpm, map = H.map, ias = H.ias, buffet = H.buffet, gear = H.gear, flap = H.flap, health = H.health, roll = H.roll; const float *bang = H.bang; const bool inside = H.inside;
    // what moved since the last piece: wheels, flaps, the tyres touching down, the starter's clutch
    const double span = std::max(1e-3, n / rate); if (!known) { known = true; gearWas = gear; flapWas = flap; rollWas = roll; } const double gm = clampd(std::fabs(gear - gearWas) / span * 12, 0, 1), fm = clampd(std::fabs(flap - flapWas) / span * 12, 0, 1); if (gm > 0.02 && (gear <= 0.001 || gear >= 0.999)) clunk = 1; if (rollWas < 1 && roll > 18) chirp = clampd(roll / 45, 0.3, 1); if (H.starter > 0 && !cranking) clunk = 0.45; cranking = H.starter > 0; gearWas = gear; flapWas = flap; rollWas = roll;
    const double dt = 1 / rate; for (int i = 0; i < n; i++) {
      rpmS += (rpm - rpmS) * dt * 12; mapS += (map - mapS) * dt * 12; const double load = clampd((mapS - 10) / 57, 0, 1), rev = rpmS / 60, rough = 1 - H.lit, on = std::max(clampd(rpmS / 500, 0, 1), rough * clampd(rpmS / 25, 0, 1));
      ph += rev / 2 * dt; if (ph >= 1) ph -= 1; const int k = int(ph * 12); if (k != last) { last = k; miss = bang[k] * (bang[k] < 0.75 && rng.u() < 0.35 ? 0.4 : 1); amp = cyl[k] * (0.9 + 0.2 * rng.u()) * miss * (health > 0 ? 1 : 0.12); dec = 1; if (rough > 0.02 && H.fired) amp = cyl[k] * (H.lit * miss + rough * (H.fired[v1650k(k)] > 0 ? 2.6 * H.fired[v1650k(k)] : 0.16)); /* coughs while it starts, only breath when nothing burns */ if (rough < 0.5 && load < 0.16 && rpmS > 1500 && rng.u() < 0.05) amp *= 3.5 + 3 * rng.u(); } // throttled back at speed, unburnt fuel goes off in the exhaust: crackle
      // exhaust stub: a sharp pressure pulse followed by a short ring, left and right bank slightly apart
      // the fuller the cylinder, the steeper the front of the pulse and the longer it blows
      const double hard = std::pow(load, 1.25); dec *= std::exp(-dt * (520 - 230 * hard + rpmS * 0.20) * (1 - 0.55 * rough)); const double puff = amp * dec * (1 + (0.25 + 0.85 * hard) * (rng.u() * 2 - 1)); const double bank = (k & 1) ? 1 : 0.82;
      const double f1 = 105 + 55 * hard, f2 = 300 + 190 * hard; r1 += dt * 2 * PI * f1 * (puff * bank - e1 - 0.55 * r1); e1 += dt * 2 * PI * f1 * r1; r2 += dt * 2 * PI * f2 * (puff - e2 - 0.42 * r2); e2 += dt * 2 * PI * f2 * r2;
      double x = (0.95 * r1 + (0.22 + 0.62 * hard) * r2 + (0.10 + 0.50 * hard) * (puff - 0.2 * (1 - rough))) * (0.13 + 0.87 * hard + 0.30 * rough);
      { const double z0 = rng.u() * 2 - 1; i1 += (z0 - i1) * clampd((400 + 1500 * hard) * 2 * PI * dt, 0, 1); i2 += (i1 - i2) * clampd(180 * 2 * PI * dt, 0, 1); x += (i1 - i2) * 0.75 * hard * rev / 50; } // air rushing into the blower
      prop += rev * 0.479 * 4 * dt; if (prop >= 1) prop -= 1; const double thump = std::sin(2 * PI * prop) + 0.5 * std::sin(4 * PI * prop + 0.6) + 0.22 * std::sin(6 * PI * prop + 1.1); x += thump * (0.07 + 0.16 * load) * clampd(rpmS / 1500, 0, 1.4);
      bl += rev * 7.6 * dt; if (bl >= 1) bl -= 1; x += std::sin(2 * PI * bl) * 0.022 * hard * clampd((rpmS - 1500) / 1200, 0, 1); x *= on; // supercharger whine
      const double nz = rng.u() * 2 - 1; const double v = ias / 180; w1 += (nz - w1) * clampd((900 + ias * 22) * 2 * PI * dt, 0, 1); w2 += (w1 - w2) * clampd(260 * 2 * PI * dt, 0, 1); double wind = (w1 - w2) * v * v * (0.75 + 0.5 * gear + 0.4 * flap); b1 += (nz - b1) * clampd(55 * 2 * PI * dt, 0, 1); wind += b1 * (buffet * 5 + (roll > 1 ? std::min(3.0, roll * 0.07) : 0));
      // the starter's gears, singing with the speed and labouring against every compression
      stS += ((H.starter > 0 ? 1 : 0) - stS) * dt * (H.starter > 0 ? 30 : 7); double more = 0; if (stS > 0.001) { stN += ((H.starter > 0 ? std::min(rpmS, 190.0) : 0) - stN) * dt * (H.starter > 0 ? 25 : 2.2); sp += (130 + stN * 8.5 * (1 - 0.05 * std::cos(2 * PI * ph * 12))) * dt; sp -= std::floor(sp); more += stS * (0.055 * std::sin(2 * PI * sp) + 0.035 * std::sin(4 * PI * sp + 0.7) + 0.020 * std::sin(10 * PI * sp) + 0.05 * nz * nz * nz); }
      if (H.pump && inside) { pp += 193 * H.volts / 28 * dt; pp -= std::floor(pp); more += 0.0045 * std::sin(2 * PI * pp) + 0.0030 * std::sin(6 * PI * pp); } // booster pump under the floor
      hyd += (std::max(gm, 0.6 * fm) - hyd) * dt * 9; if (hyd > 0.002) { h1 += (nz - h1) * clampd(2600 * 2 * PI * dt, 0, 1); h2 += (h1 - h2) * clampd(700 * 2 * PI * dt, 0, 1); more += (h1 - h2) * hyd * (inside ? 0.17 : 0.05); } // hydraulic oil through the valves
      if (clunk > 0.001) { clunk *= std::exp(-dt * 22); c1 += dt * 2 * PI * 74 * (nz * clunk * 2.2 - c2 - 0.35 * c1); c2 += dt * 2 * PI * 74 * c1; more += c1 * (inside ? 0.55 : 0.2); }
      if (chirp > 0.001) { chirp *= std::exp(-dt * 7); q1 += dt * 2 * PI * 1150 * (nz * chirp * 1.4 - q2 - 0.12 * q1); q2 += dt * 2 * PI * 1150 * q1; more += q1 * (inside ? 0.05 : 0.14); } // tyres
      if (H.horn && inside && H.volts > 12) { hp1 += 415 * dt; hp1 -= std::floor(hp1); more += 0.11 * std::tanh(4 * std::sin(2 * PI * hp1) + 1.5 * std::sin(2 * PI * hp1 * 2.01)); } // wheels-up horn
      // the Mustang's howl: air across the open gun ports and ducts, a note that climbs with the speed
      const double hw = clampd((ias - 118) / 75, 0, 1); if (hw > 0) { const double f = 2.55 * ias; t1 += dt * 2 * PI * f * (nz * 0.55 - t2 - 0.045 * t1); t2 += dt * 2 * PI * f * t1; more += t1 * hw * hw * (inside ? 0.018 : 0.085); }
      if (H.tip > 0.70 && !inside) { const double b = prop * 1.0, saw = std::pow(1 - b, 7) - 0.125; more += saw * clampd((H.tip - 0.70) / 0.25, 0, 1.2) * 0.34 * on * (0.4 + 0.6 * load); } // blade tips near the speed of sound: the snarl of a fast pass
      double y = x * (inside ? 0.62 : 0.85) + more + wind * (inside ? 0.55 : 0.8); const double fc = inside ? 480 + 2100 * hard : 2300 + 4200 * hard; lp += (y - lp) * clampd(fc * 2 * PI * dt, 0, 1); lp2 += (lp - lp2) * clampd(fc * 1.6 * 2 * PI * dt, 0, 1); hp = 0.9985 * (hp + lp2 - hx); hx = lp2; const double z = std::tanh(hp * 1.15);
      s1 += (z - s1) * 0.35; o[i * 2] = float(z * 0.8 + s1 * 0.1); o[i * 2 + 1] = float(s1 * 0.6 + z * 0.3); }
  }
};
inline void renderShot(float *o, int n, double rate, int seed) { Rng r; r.s = 0x77777ull * (seed + 1); double a = 0, b = 0, c = 0, ph = 0; for (int i = 0; i < n; i++) { const double t = i / rate, nz = r.u() * 2 - 1; a += (nz - a) * 0.45; b += (nz - b) * 0.05; ph += (62 + 120 * std::exp(-t * 60)) / rate; c = std::sin(2 * PI * ph) * std::exp(-t * 26); const double y = std::tanh((a * std::exp(-t * 95) * 2.4 + b * std::exp(-t * 24) * 3.2 + c * 1.5) * 1.3) * std::min(1.0, i / 12.0); o[i * 2] = o[i * 2 + 1] = float(y * 0.8); } }
}
