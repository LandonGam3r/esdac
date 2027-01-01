// The K-14 gyro sight. A gyro held by magnets lags behind when the aircraft turns; the lag, times the bullet's time of flight, is the lead.
// The range grip weakens the magnets: a longer range gives more lead and a slower picture. Ring of six diamonds: span / range. Pilot's manual for the P-47N, 1945
// (600 to 2400 ft, 30 to 120 ft, "hold one second before firing", lead of 85 to 100 mils is about the end of it). How fast it settles is an estimate: one time of flight.
#pragma once
#include "vec.hpp"
namespace ww2 {
struct GyroSight {
  static constexpr double NEAR_ = 182.88, FAR_ = 731.52, MOST = 0.105; double x = 0, y = 0; // where the dot stands, in radians: to the right of and above the sight line
  // p, q, r: turning rates of the aircraft; T: time of flight; fall: how far below the sight line the bullets pass there, as an angle; roll: bank
  void step(double dt, double q, double r, double T, double fall, double roll) { const double tx = -r * T + fall * std::sin(roll), ty = -q * T - fall * std::cos(roll), k = 1 - std::exp(-dt / std::max(0.05, T)); x += (tx - x) * k; y += (ty - y) * k; const double l = std::hypot(x, y); if (l > MOST) { x *= MOST / l; y *= MOST / l; } }
};
}
