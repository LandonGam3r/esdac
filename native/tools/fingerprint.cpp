// Flies the P-51 through a fixed set of movements and prints one number for everything it did. If a change is not meant to touch the P-51, the number stays the same, bit for bit.
#include "../core/combat.hpp"
#include "../core/p51d_data.hpp"
#include <cstdio>
#include <cstring>
using namespace ww2;
int main() { uint64_t H = 1469598103934665603ull; auto mix = [&](double v) { uint64_t u; std::memcpy(&u, &v, 8); H = (H ^ u) * 1099511628211ull; };
  for (int k = 0; k < 12; k++) { Aircraft a(p51d()); a.ground = [](double, double) { return 0.0; }; if (k == 11) { a.place(0, 0, 1.7, 0, 0, 0.2); a.gear = 1; a.ctl.gearDown = true; } else a.place(0, 0, 1500 + 700 * k, 70 + 14 * k, 0.3 * k); Assist s; s.sync(a); AutoPilot ap;
    for (int i = 0; i < 240 * 25; i++) { const double t = i / 240.0; a.ctl.throttle = k == 11 ? 1 : 0.5 + 0.05 * k; a.ctl.wep = k & 1; a.ctl.flap = k == 2 ? 0.5 : 0; a.ctl.trimPitch = k == 3 ? 0.2 : 0; const Cmd c{std::sin(t * 1.3 + k), 0.8 * std::sin(t * 0.9), k > 7 ? std::sin(t * 2) : 0.0}; if (k % 3 == 0) s.apply(a, 1 / 240.0, c); else if (k % 3 == 1) { a.ctl.roll = c.roll; a.ctl.pitch = c.pitch * 0.6; a.ctl.yaw = c.yaw; } else ap.fly(a, 1 / 240.0, 0, 3000); a.step(1 / 240.0);
      if (i % 24 == 0) { for (double v : {a.pos.x, a.pos.y, a.pos.z, a.vel.x, a.w.x, a.w.y, a.w.z, a.q[0], a.rpm, a.out.map, a.coolantT, a.frame.worst}) mix(v); } } }
  // and one that is shot at from all sides while it pulls: structure, parts, fluids, pilot
  for (int k = 0; k < 6; k++) { World w; w.ground = [](double, double) { return -9000.0; }; const int a = w.add(p51d(), 0), b = w.add(p51d(), 1); auto &A = *w.planes[a].a, &B = *w.planes[b].a; A.place(0, 0, 2500, 130, 0); B.place(-250, 3.0 * k - 7, 2500 + k, 135, 0); A.ctl.throttle = B.ctl.throttle = 0.9; B.ctl.fire = true; AutoPilot pa, pb;
    for (int i = 0; i < 240 * 12; i++) { pa.fly(A, 1 / 240.0, 0, 2500); pb.fly(B, 1 / 240.0, 0, 2500); if (i > 1400) A.ctl.pitch = 0.7; w.step(1 / 240.0); if (i % 24 == 0) { for (double v : {A.pos.x, A.pos.z, A.w.x, A.w.y, A.frame.worst, A.coolantT, A.sys.cool, A.sys.oil, A.dmg.pilot, double(A.dmg.hits), double(w.events.size())}) mix(v); double l = 0; for (float f : A.frame.left) l += f; for (float f : A.dmg.part) l += f; mix(l - double(A.dmg.part.size())); } w.events.clear(); } }
  printf("%016llx\n", (unsigned long long)H); }
