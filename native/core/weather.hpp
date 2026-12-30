// The air of the whole world as a formula of place, height, time and a seed. Nothing is stored and nothing is random while
// flying, so every computer that knows the few numbers in Params feels the same gust at the same spot: ready for multiplayer.
#pragma once
#include <cmath>
#include <cstdint>
#include <functional>
#include "vec.hpp"
namespace ww2 {
class Sky {
public:
  struct Params { uint32_t seed = 1; double wind = 3, from = 5.6, high = 14, veer = 0.44, rough = 0.6, thermal = 1.5, base = 1300, top = 2900, cover = 0.45, warm = 0; int kind = 0; }; // wind m/s at 10 m and the compass direction it comes from (radians); high: m/s at 6 km; veer: how far it turns with height; rough: gusts, rms m/s near the ground; thermal: strongest core m/s; base and top of the clouds; warm: degrees above the standard day
  const Params p; explicit Sky(const Params &q) : p(q) {}
  // 0 calm morning, 1 summer afternoon, 2 fresh wind, 3 rough front
  static Params scene(int kind, uint32_t seed) { Params q; q.seed = seed; q.kind = kind; const double a = u(seed, 1, 2, 3), b = u(seed, 4, 5, 6), c = u(seed, 7, 8, 9); q.from = 3.4 + 2.4 * a; // mostly from the south-west to the north-west
    switch (kind) { case 0: q.wind = 1 + b; q.high = 6 + 4 * c; q.rough = 0.12; q.thermal = 0; q.cover = 0.20 + 0.1 * c; q.warm = -4; break; case 1: q.wind = 2 + 2 * b; q.high = 9 + 6 * c; q.rough = 0.6; q.thermal = 3.5 + b; q.cover = 0.45; q.warm = 9; break; case 2: q.wind = 8 + 3 * b; q.high = 22 + 8 * c; q.rough = 1.5; q.thermal = 1.5; q.cover = 0.5; break; default: q.wind = 11 + 4 * b; q.high = 30 + 10 * c; q.rough = 2.6; q.thermal = 2.5; q.cover = 0.62; q.base = 1000; q.warm = -3; } return q; }

  // the steady wind (north, east, down). agl decides how much the ground slows it, height the rest
  V3 mean(double h, double agl) const { const double z = clampd(agl, 0.5, 600), low = p.wind * std::log(z / 0.08) / std::log(10 / 0.08), k = clampd((h - 300) / 5700, 0, 1.6), s = (low * (1 - k) + p.high * k), a = p.from + p.veer * (1 - std::exp(-std::max(0.0, agl) / 700)); return {-s * std::cos(a), -s * std::sin(a), 0}; }
  // Gusts: smooth noise in five sizes from 25 m to 900 m, larger ones stronger as in measured air (size to the power 1/3), carried along by the wind
  V3 gust(double n, double e, double h, double agl, double t) const { if (p.rough <= 0) return {}; const double sg = p.rough * std::exp(-agl / 2500), near = clampd(agl / 150, 0.15, 1); const V3 m = mean(500, 500); const double x = n - m.x * t, y = e - m.y * t; V3 o; static const double L[5] = {900, 380, 160, 65, 25}, A[5] = {0.66, 0.50, 0.37, 0.275, 0.20}; for (int i = 0; i < 5; i++) { const double k = 1 / L[i]; o += noise(x * k + 17.3 * i, y * k - 5.1 * i, h * k + t * 0.02, i) * A[i]; } return {o.x * sg * SCALE, o.y * sg * SCALE, o.z * sg * SCALE * near * 0.8}; }
  // Thermals: columns of rising air under the clouds, with sinking air around them. They drift with the wind, grow and fade
  double lift(double n, double e, double agl, double t) const { if (p.thermal <= 0 || agl > p.base * 1.15) return 0; const V3 m = mean(500, 500); const double x = n - m.x * t, y = e - m.y * t, C = 2600; const int i0 = int(std::floor(x / C)), j0 = int(std::floor(y / C)); double w = 0; for (int i = i0 - 1; i <= i0 + 1; i++) for (int j = j0 - 1; j <= j0 + 1; j++) { const uint32_t s = p.seed * 31u + 7u; const double life = 900 + 600 * u(s, i, j, 5), ph = t / life + u(s, i, j, 6), age = ph - std::floor(ph); const int gen = int(std::floor(ph)); const double cx = (i + 0.2 + 0.6 * u(s, i, j, 11 + gen * 2)) * C, cy = (j + 0.2 + 0.6 * u(s, i, j, 12 + gen * 2)) * C, r = (180 + 220 * u(s, i, j, 9)) * (0.6 + 0.4 * std::min(1.0, agl / 400)), d2 = ((x - cx) * (x - cx) + (y - cy) * (y - cy)) / (r * r); if (d2 > 14) continue; const double str = u(s, i, j, 13 + gen); if (str < 0.35) continue; w += p.thermal * str * std::sin(PI * age) * ((1 - 0.33 * d2) * std::exp(-0.55 * d2)); }
    const double z = clampd(agl / p.base, 0, 1.15); return w * std::min(1.0, std::cbrt(z) * 1.35) * clampd((1.15 - z) / 0.3, 0, 1); }
  // Wind that meets a slope goes up; behind the hill it comes down again
  double slope(const V3 &m, double gn, double ge, double agl) const { return clampd(m.x * gn + m.y * ge, -8, 8) * std::exp(-agl / 220); }
  using Ground = std::function<double(double, double)>;
  V3 at(double n, double e, double h, double t, const Ground &g) const { const double gh = g(n, e), agl = std::max(0.5, h - gh), D = 120; const V3 m = mean(h, agl); V3 o = m + gust(n, e, h, agl, t); double up = lift(n, e, agl, t); if (agl < 900) up += slope(m, (g(n + D, e) - g(n - D, e)) / (2 * D), (g(n, e + D) - g(n, e - D)) / (2 * D), agl); o.z -= up * clampd(agl / 40, 0, 1); return o; }
  Air air(double h) const { Air a = atmosphere(h); if (p.warm != 0) { const double k = 1 + p.warm / a.T; a.T *= k; a.rho /= k; a.a *= std::sqrt(k); } return a; }
  static constexpr double SCALE = 2.59; // makes the noise as strong as asked: checked in the tests
private:
  static uint32_t mix(uint32_t h) { h ^= h >> 16; h *= 0x85ebca6bu; h ^= h >> 13; h *= 0xc2b2ae35u; return h ^ (h >> 16); }
  static uint32_t hash(uint32_t s, int a, int b, int c) { return mix(s + uint32_t(a) * 0x9E3779B1u + uint32_t(b) * 0x85EBCA77u + uint32_t(c) * 0xC2B2AE3Du); }
  static double u(uint32_t s, int a, int b, int c) { return hash(s, a, b, c) / 4294967296.0; }
  V3 noise(double x, double y, double z, int layer) const { const double fx = std::floor(x), fy = std::floor(y), fz = std::floor(z); const int i = int(fx), j = int(fy), k = int(fz); const double a = x - fx, b = y - fy, c = z - fz; auto s = [](double v) { return v * v * v * (v * (v * 6 - 15) + 10); }; const double wa[2] = {1 - s(a), s(a)}, wb[2] = {1 - s(b), s(b)}, wc[2] = {1 - s(c), s(c)}; V3 o; for (int q = 0; q < 8; q++) { const uint32_t h = hash(p.seed + uint32_t(layer) * 977u, i + (q & 1), j + (q >> 1 & 1), k + (q >> 2)); const double w = wa[q & 1] * wb[q >> 1 & 1] * wc[q >> 2]; o.x += w * (double(h & 1023) / 511.5 - 1); o.y += w * (double(h >> 10 & 1023) / 511.5 - 1); o.z += w * (double(h >> 20 & 1023) / 511.5 - 1); } return o; }
};
} // namespace ww2
