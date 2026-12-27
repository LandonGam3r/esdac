// The patchwork of fields. terrain.gdshader holds the same rules, so hedges and trees line up.
#pragma once
#include <cstdint>
#include "vec.hpp"
namespace ww2 {
struct FieldInfo { double hedge; uint32_t id; };
inline uint32_t fhash(int32_t x, int32_t y, uint32_t s) { uint32_t h = uint32_t(x) * 374761393u + uint32_t(y) * 668265263u + s * 1274126177u; h = (h ^ (h >> 13)) * 1103515245u; h = (h ^ (h >> 15)) * 2246822519u; return h ^ (h >> 16); }
inline double f01(uint32_t h) { return double(h >> 8) / 16777216.0; }
inline FieldInfo fieldAt(double x, double z) {
  constexpr double RS = 1150; const double wx = x + 34 * std::sin(z / 173.0) + 21 * std::sin(x / 97.0 + 1.7), wz = z + 31 * std::sin(x / 151.0 + 0.6) + 18 * std::sin(z / 83.0); const int ci = int(std::floor(wx / RS)), cj = int(std::floor(wz / RS)); double d1 = 1e18, d2 = 1e18, ax = 0, az = 0, bx = 0, bz = 0; int ri = 0, rj = 0;
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { const int X = ci + i, Y = cj + j; const double px = (X + 0.15 + 0.7 * f01(fhash(X, Y, 1))) * RS, pz = (Y + 0.15 + 0.7 * f01(fhash(X, Y, 2))) * RS, d = (px - wx) * (px - wx) + (pz - wz) * (pz - wz); if (d < d1) { d2 = d1; bx = ax; bz = az; d1 = d; ax = px; az = pz; ri = X; rj = Y; } else if (d < d2) { d2 = d; bx = px; bz = pz; } }
  const double redge = (d2 - d1) / (2 * std::max(1.0, std::hypot(bx - ax, bz - az))), an = f01(fhash(ri, rj, 3)) * 1.5708, c = std::cos(an), s = std::sin(an), lx = wx - ax, lz = wz - az, qx = c * lx + s * lz, qz = -s * lx + c * lz;
  const double sx = 250 + 170 * f01(fhash(ri, rj, 4)), sz = 170 + 120 * f01(fhash(ri, rj, 5)); const int fx = int(std::floor(qx / sx)), fz = int(std::floor(qz / sz)); double u = qx - fx * sx, v = qz - fz * sz, e = std::min({u, sx - u, v, sz - v}); const uint32_t h = fhash(fx + ri * 37, fz + rj * 53, 6); const double k = f01(h), t = 0.36 + 0.28 * f01(fhash(fx + ri * 37, fz + rj * 53, 7)); uint32_t half = 0;
  if (k < 0.40) { const double m = u - t * sx; e = std::min(e, std::fabs(m)); half = m > 0; } else if (k < 0.72) { const double m = v - t * sz; e = std::min(e, std::fabs(m)); half = m > 0; }
  return {std::min(e, redge), fhash(int32_t(h & 0xffffff), int32_t(half), 8)};
}
}
