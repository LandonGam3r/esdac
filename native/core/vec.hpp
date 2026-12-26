// Small maths and atmosphere helpers. Standard C++ only: no engine code anywhere in core/.
#pragma once
#include <cmath>
#include <cstdint>
#include <algorithm>
namespace ww2 {
constexpr double G0 = 9.80665, PI = 3.14159265358979323846;
inline double clampd(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
inline double wrapPi(double a) { while (a > PI) a -= 2 * PI; while (a < -PI) a += 2 * PI; return a; }
struct V3 {
  double x = 0, y = 0, z = 0;
  V3 operator+(const V3 &o) const { return {x + o.x, y + o.y, z + o.z}; }
  V3 operator-(const V3 &o) const { return {x - o.x, y - o.y, z - o.z}; }
  V3 operator*(double k) const { return {x * k, y * k, z * k}; }
  V3 &operator+=(const V3 &o) { x += o.x; y += o.y; z += o.z; return *this; }
  double dot(const V3 &o) const { return x * o.x + y * o.y + z * o.z; }
  V3 cross(const V3 &o) const { return {y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x}; }
  double len() const { return std::sqrt(dot(*this)); }
  V3 norm() const { double l = len(); return l > 1e-12 ? *this * (1 / l) : V3{1, 0, 0}; }
};
struct M3 { // body to world
  double m[9] = {1, 0, 0, 0, 1, 0, 0, 0, 1};
  V3 out(const V3 &v) const { return {m[0] * v.x + m[1] * v.y + m[2] * v.z, m[3] * v.x + m[4] * v.y + m[5] * v.z, m[6] * v.x + m[7] * v.y + m[8] * v.z}; }
  V3 in(const V3 &v) const { return {m[0] * v.x + m[3] * v.y + m[6] * v.z, m[1] * v.x + m[4] * v.y + m[7] * v.z, m[2] * v.x + m[5] * v.y + m[8] * v.z}; }
};
struct Rng { // small repeatable random source
  uint64_t s = 0x9E3779B97F4A7C15ull;
  double u() { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return double(s >> 11) / 9007199254740992.0; }
  double n() { double a = std::max(1e-12, u()), b = u(); return std::sqrt(-2 * std::log(a)) * std::cos(2 * PI * b); }
};
struct Air { double T, p, rho, a; };
inline Air atmosphere(double h) {
  Air o; if (h < 11000) { o.T = 288.15 - 0.0065 * h; o.p = 101325 * std::pow(o.T / 288.15, G0 / (287.053 * 0.0065)); }
  else { o.T = 216.65; o.p = 22632.06 * std::exp(-G0 * (h - 11000) / (287.053 * o.T)); }
  o.rho = o.p / (287.053 * o.T); o.a = std::sqrt(1.4 * 287.053 * o.T); return o;
}
inline double impactP(double p, double M) { return p * (std::pow(1 + 0.2 * M * M, 3.5) - 1); }
inline double casOf(double qc) { return 340.294 * std::sqrt(5 * (std::pow(qc / 101325 + 1, 2.0 / 7) - 1)); }
inline double tasFromCas(double vc, double h) { Air s = atmosphere(h); double qc = impactP(101325, vc / 340.294); return s.a * std::sqrt(5 * (std::pow(qc / s.p + 1, 2.0 / 7) - 1)); }
}
