// Sound made from the engine's own numbers: each of the twelve cylinders fires in order, so
// the note follows rpm and manifold pressure exactly, and a hurt cylinder is heard missing its beat. No recordings.
#pragma once
#include "vec.hpp"
namespace ww2 {
class EngineSynth {
  double ph = 0, bl = 0, prop = 0, e1 = 0, e2 = 0, lp = 0, lp2 = 0, w1 = 0, w2 = 0, r1 = 0, r2 = 0, b1 = 0, hp = 0, hx = 0, s1 = 0, s2 = 0; double cyl[12]; float pulse = 0; int last = -1; double amp = 0, dec = 0, miss = 0, i1 = 0, i2 = 0; Rng rng; double rpmS = 0, mapS = 10;
public:
  explicit EngineSynth(int seed) { rng.s = 0xABCDEFull * (seed + 1) + 3; for (double &c : cyl) c = 0.85 + 0.3 * rng.u(); }
  void render(float *o, int n, double rate, double rpm, double map, double ias, double buffet, double gear, double flap, double health, const float *bang, bool inside, double roll) {
    const double dt = 1 / rate; for (int i = 0; i < n; i++) {
      rpmS += (rpm - rpmS) * dt * 12; mapS += (map - mapS) * dt * 12; const double load = clampd((mapS - 10) / 57, 0, 1), rev = rpmS / 60, on = clampd(rpmS / 500, 0, 1);
      ph += rev / 2 * dt; if (ph >= 1) ph -= 1; const int k = int(ph * 12); if (k != last) { last = k; miss = bang[k] * (bang[k] < 0.75 && rng.u() < 0.35 ? 0.4 : 1); amp = cyl[k] * (0.9 + 0.2 * rng.u()) * miss * (health > 0 ? 1 : 0.12); dec = 1; if (load < 0.16 && rpmS > 1500 && rng.u() < 0.05) amp *= 3.5 + 3 * rng.u(); } // throttled back at speed, unburnt fuel goes off in the exhaust: crackle
      // exhaust stub: a sharp pressure pulse followed by a short ring, left and right bank slightly apart
      // the fuller the cylinder, the steeper the front of the pulse and the longer it blows
      const double hard = std::pow(load, 1.25); dec *= std::exp(-dt * (520 - 230 * hard + rpmS * 0.20)); const double puff = amp * dec * (1 + (0.25 + 0.85 * hard) * (rng.u() * 2 - 1)); const double bank = (k & 1) ? 1 : 0.82;
      const double f1 = 105 + 55 * hard, f2 = 300 + 190 * hard; r1 += dt * 2 * PI * f1 * (puff * bank - e1 - 0.55 * r1); e1 += dt * 2 * PI * f1 * r1; r2 += dt * 2 * PI * f2 * (puff - e2 - 0.42 * r2); e2 += dt * 2 * PI * f2 * r2;
      double x = (0.95 * r1 + (0.22 + 0.62 * hard) * r2 + (0.10 + 0.50 * hard) * (puff - 0.2)) * (0.13 + 0.87 * hard);
      { const double z0 = rng.u() * 2 - 1; i1 += (z0 - i1) * clampd((400 + 1500 * hard) * 2 * PI * dt, 0, 1); i2 += (i1 - i2) * clampd(180 * 2 * PI * dt, 0, 1); x += (i1 - i2) * 0.75 * hard * rev / 50; } // air rushing into the blower
      prop += rev * 0.479 * 4 * dt; if (prop >= 1) prop -= 1; const double thump = std::sin(2 * PI * prop) + 0.5 * std::sin(4 * PI * prop + 0.6) + 0.22 * std::sin(6 * PI * prop + 1.1); x += thump * (0.07 + 0.16 * load) * clampd(rpmS / 1500, 0, 1.4);
      bl += rev * 7.6 * dt; if (bl >= 1) bl -= 1; x += std::sin(2 * PI * bl) * 0.022 * hard * clampd((rpmS - 1500) / 1200, 0, 1); x *= on; // supercharger whine
      const double nz = rng.u() * 2 - 1; const double v = ias / 180; w1 += (nz - w1) * clampd((900 + ias * 22) * 2 * PI * dt, 0, 1); w2 += (w1 - w2) * clampd(260 * 2 * PI * dt, 0, 1); double wind = (w1 - w2) * v * v * (0.75 + 0.5 * gear + 0.4 * flap); b1 += (nz - b1) * clampd(55 * 2 * PI * dt, 0, 1); wind += b1 * (buffet * 5 + (roll > 1 ? std::min(3.0, roll * 0.07) : 0));
      double y = x * (inside ? 0.62 : 0.85) + wind * (inside ? 0.55 : 0.8); const double fc = inside ? 480 + 2100 * hard : 2300 + 4200 * hard; lp += (y - lp) * clampd(fc * 2 * PI * dt, 0, 1); lp2 += (lp - lp2) * clampd(fc * 1.6 * 2 * PI * dt, 0, 1); hp = 0.9985 * (hp + lp2 - hx); hx = lp2; const double z = std::tanh(hp * 1.15);
      s1 += (z - s1) * 0.35; o[i * 2] = float(z * 0.8 + s1 * 0.1); o[i * 2 + 1] = float(s1 * 0.6 + z * 0.3); }
  }
};
inline void renderShot(float *o, int n, double rate, int seed) { Rng r; r.s = 0x77777ull * (seed + 1); double a = 0, b = 0, c = 0, ph = 0; for (int i = 0; i < n; i++) { const double t = i / rate, nz = r.u() * 2 - 1; a += (nz - a) * 0.45; b += (nz - b) * 0.05; ph += (62 + 120 * std::exp(-t * 60)) / rate; c = std::sin(2 * PI * ph) * std::exp(-t * 26); const double y = std::tanh((a * std::exp(-t * 95) * 2.4 + b * std::exp(-t * 24) * 3.2 + c * 1.5) * 1.3) * std::min(1.0, i / 12.0); o[i * 2] = o[i * 2 + 1] = float(y * 0.8); } }
}
