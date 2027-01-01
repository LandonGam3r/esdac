// Flies the P-51 through a fixed set of movements and prints one number for everything it did. If a change is not meant to touch the P-51, the number stays the same, bit for bit.
#include "../core/assist.hpp"
#include "../core/p51d_data.hpp"
#include <cstdio>
#include <cstring>
using namespace ww2;
int main() { uint64_t H = 1469598103934665603ull; auto mix = [&](double v) { uint64_t u; std::memcpy(&u, &v, 8); H = (H ^ u) * 1099511628211ull; };
  for (int k = 0; k < 12; k++) { Aircraft a(p51d()); a.ground = [](double, double) { return 0.0; }; if (k == 11) { a.place(0, 0, 1.7, 0, 0, 0.2); a.gear = 1; a.ctl.gearDown = true; } else a.place(0, 0, 1500 + 700 * k, 70 + 14 * k, 0.3 * k); Assist s; s.sync(a); AutoPilot ap;
    for (int i = 0; i < 240 * 25; i++) { const double t = i / 240.0; a.ctl.throttle = k == 11 ? 1 : 0.5 + 0.05 * k; a.ctl.wep = k & 1; a.ctl.flap = k == 2 ? 0.5 : 0; a.ctl.trimPitch = k == 3 ? 0.2 : 0; const Cmd c{std::sin(t * 1.3 + k), 0.8 * std::sin(t * 0.9), k > 7 ? std::sin(t * 2) : 0.0}; if (k % 3 == 0) s.apply(a, 1 / 240.0, c); else if (k % 3 == 1) { a.ctl.roll = c.roll; a.ctl.pitch = c.pitch * 0.6; a.ctl.yaw = c.yaw; } else ap.fly(a, 1 / 240.0, 0, 3000); a.step(1 / 240.0);
      if (i % 24 == 0) { for (double v : {a.pos.x, a.pos.y, a.pos.z, a.vel.x, a.w.x, a.w.y, a.w.z, a.q[0], a.rpm, a.out.map, a.coolantT, a.frame.worst}) mix(v); } } }
  printf("%016llx\n", (unsigned long long)H); }
