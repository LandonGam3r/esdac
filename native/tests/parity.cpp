// Prints a flight so that tests can compare it with the browser version, step for step.
#include <cstdio>
#include "../core/p51d_data.hpp"
#include "../core/assist.hpp"
using namespace ww2;
int main() { Aircraft a(p51d()); a.heat = a.breakable = false; a.ground = [](double, double) { return -9000.0; }; a.place(0, 0, 3000, 130, 0.3, 0.05, 0.1); double dt = 1.0 / 240;
  for (int i = 0; i < 240 * 40; i++) { double t = i * dt; a.ctl.roll = 0.5 * std::sin(t * 0.7); a.ctl.pitch = 0.25 + 0.3 * std::sin(t * 0.4); a.ctl.yaw = 0.2 * std::sin(t * 0.9); a.ctl.throttle = 0.6 + 0.4 * std::sin(t * 0.2); a.ctl.flap = t > 25 ? 0.5 : 0; a.ctl.gearDown = t > 30; a.ctl.wep = t < 8; a.step(dt); if (i % 480 == 479) printf("%.6f %.6f %.6f %.6f %.6f %.6f %.6f\n", a.pos.x, a.pos.y, a.pos.z, a.out.V, a.out.gLoad, a.rpm, a.out.roll); } }
