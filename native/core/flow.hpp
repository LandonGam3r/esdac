// The air around the aircraft, made visible. Every wing and tail section is a vortex as strong as its lift at this moment
// (lifting-line theory); together with the propeller stream they give the speed of the air anywhere nearby. The body and the
// thickness of the wing are left out, so lines may cross the skin. For looking at: the flight itself does not use this.
#pragma once
#include <vector>
#include "aircraft.hpp"
namespace ww2 {
class Flow { struct Vortex { V3 a, b; double g; }; std::vector<Vortex> vx; V3 vb, w, back; double V = 0, vi = 0, spin = 0, zp = 0;
  static V3 seg(const V3 &p, const V3 &a, const V3 &b, double g) { const V3 r1 = p - a, r2 = p - b, r0 = b - a, c = r1.cross(r2); const double k = c.dot(c), core = 0.09 * r0.dot(r0) < 0.12 ? 0.09 * r0.dot(r0) : 0.12; const double l1 = r1.len(), l2 = r2.len(); if (l1 < 1e-4 || l2 < 1e-4) return {}; return c * (g / (4 * PI) * (r0.dot(r1) / l1 - r0.dot(r2) / l2) / (k + core * r0.dot(r0))); }
public:
  explicit Flow(const Aircraft &a) { const auto &o = a.out; V = std::max(1.0, o.V); vb = V3{std::cos(o.beta) * std::cos(o.alpha), std::sin(o.beta), std::cos(o.beta) * std::sin(o.alpha)} * V; w = a.w; back = vb * (-1 / V); vi = a.torn ? 0 : o.vi; spin = a.torn ? 0 : a.rpm * a.data.engine.gear * 2 * PI / 60; zp = a.data.prop.z;
    for (auto &s : a.sec) { if (s.gone || V < 12) continue; const V3 ax = V3{0, s.down.z, -s.down.y}.norm(); vx.push_back({s.r - ax * s.halfSpan, s.r + ax * s.halfSpan, s.lift / (o.rho * V * 2 * s.halfSpan)}); } }
  // everything the picture needs, as plain numbers, so that a moment of the past can be drawn later
  std::vector<double> save() const { std::vector<double> o{vb.x, vb.y, vb.z, w.x, w.y, w.z, V, vi, spin, zp}; for (auto &q : vx) for (double v : {q.a.x, q.a.y, q.a.z, q.b.x, q.b.y, q.b.z, q.g}) o.push_back(v); return o; }
  explicit Flow(const double *p, size_t n) { if (n < 10) return; vb = {p[0], p[1], p[2]}; w = {p[3], p[4], p[5]}; V = std::max(1.0, p[6]); vi = p[7]; spin = p[8]; zp = p[9]; back = vb * (-1 / V); for (size_t i = 10; i + 7 <= n; i += 7) vx.push_back({{p[i], p[i + 1], p[i + 2]}, {p[i + 3], p[i + 4], p[i + 5]}, p[i + 6]}); }
  double alpha() const { return std::atan2(vb.z, std::max(1.0, vb.x)); }
  // speed of the air at p (aircraft axes) as the aircraft feels it
  V3 at(const V3 &p) const { V3 u = (vb + w.cross(p)) * -1.0; for (auto &q : vx) { const V3 fa = q.a + back * 60, fb = q.b + back * 60; u += seg(p, fa, q.a, q.g) + seg(p, q.a, q.b, q.g) + seg(p, q.b, fb, q.g); }
    const double x = 2.97 - p.x, y = p.y, z = p.z - zp, r = std::sqrt(y * y + z * z), in = clampd((1.62 - r) / 0.25, 0, 1); if (in > 0 && vi > 0) { const double k = vi * (1 + x / std::sqrt(x * x + 2.4)) * in; u.x -= k; if (x > 0 && r > 0.15) { const double sw = std::min(0.35 * vi, 0.05 * spin * r) * in; u += V3{0, -z / r, y / r} * sw; } } return u; }
  double speed() const { return V; }
  std::vector<V3> line(V3 p, int n, double ds, std::vector<float> &cp) const { std::vector<V3> o; for (int i = 0; i < n; i++) { const V3 u = at(p); const double s = u.len(); o.push_back(p); cp.push_back(float(1 - s * s / (V * V))); if (s < 1) break; const V3 m = at(p + u * (ds / 2 / s)); p += m.norm() * ds; } return o; }
};
} // namespace ww2
