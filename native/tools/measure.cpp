// Flies our aircraft through the same measurements as the wartime test reports, for docs/PERFORMANCE.md.
// Build: g++ -std=c++17 -O2 native/tools/measure.cpp -o /tmp/measure -pthread
#include "../core/assist.hpp"
#include "../core/p51d_data.hpp"
#include <cstdio>
using namespace ww2; static const auto D = p51d(); constexpr double DT = 1 / 240.0, DEG = 180 / PI;
int main() {
  printf("Full stick roll at 10,000 ft\n"); for (double mph : {150., 200., 250., 300., 350., 400., 450.}) { Aircraft a(D); a.place(0, 0, 3048, mph * MPH * 1.163, 0, 0); a.ctl.throttle = 0.8; double best = 0, r0 = 0; bool on = false; for (int i = 0; i < 240 * 5; i++) { a.ctl.roll = i > 60 ? 1 : 0; a.step(DT); if (i > 60) best = std::max(best, std::fabs(a.w.x)); } (void)r0; (void)on; printf("  %3.0f mph IAS: %5.1f deg/s, pb/2V %.4f\n", mph, best * DEG, best * D.wing.span / 2 / a.out.V); }
}
