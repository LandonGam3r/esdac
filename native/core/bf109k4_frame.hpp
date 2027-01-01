// The structure of the Bf 109 K-4 for airframe.hpp, in metres. One spar at 45% of the chord carries the bending together with the skin; a light channel near the flaps
// closes the box (handbook K-4, part 5). Ribs: measured in the wing drawing of the parts list G, page 208. Frames: handbook part 1, figure 1, scaled by the whole length.
// Estimates (e): sheet thickness, weights, the breaking load, and therefore the caps, which are worked back from it.
#pragma once
namespace ww2 { namespace k4 {
constexpr double HALF = 4.962, ROOT = 2.34, TIP = 0.895, SPAR = 0.45, AUX = 0.74;
// bay borders: centre, fuselage side, ribs 1 to 13 with the formers between them, tip
constexpr double RIB[19] = {0, 0.25, 0.50, 0.82, 1.14, 1.425, 1.675, 1.943, 2.248, 2.553, 2.918, 3.076, 3.264, 3.458, 3.641, 3.832, 4.035, 4.45, 4.962};
// metres behind the firewall: firewall, spar, frames 1 to 8 (from the fifth value on), joint with the tail
constexpr double FRAME[13] = {0, 0.28, 0.55, 1.00, 1.515, 1.975, 2.405, 2.84, 3.27, 3.70, 4.14, 4.57, 5.00};
constexpr double FIREWALL = 0.07; // ahead of the centre of gravity
constexpr double TAILH[9] = {0, 4, 12, 20, 28, 36, 44, 52, 59}, TAILV[7] = {8, 16, 25, 34, 43, 52, 60}, HINGE[8] = {28, 55, 28, 55, 0, 14, 34, 54}; // inches, like the other tail (e)
// The load that breaks the wing. German rules asked 1.8 times the safe load; 9.2 g at 3,400 kg is our estimate until a stress report turns up (e)
constexpr double BREAK = 9.2 * 3400 * 9.80665;
inline double skin(double y) { return y < 1.15 ? 0.0015 : y < 2.6 ? 0.0012 : y < 4.05 ? 0.0010 : 0.0008; } // (e)
// weight of half a wing in each metre: structure 205 kg, leg and wheel bay parts 70, radiator with water 48, bottles 12 (e)
inline double weigh(double y0, double y1, double c) { auto in = [&](double kg, double a, double b) { const double u = (y1 < b ? y1 : b) - (y0 > a ? y0 : a); return u > 0 ? kg * u / (b - a) : 0.0; }; return 205 * c / 1.6175 * (y1 - y0) / HALF + in(70, 0.5, 2.0) + in(48, 0.55, 1.42) + in(12, 2.9, 4.0); }
} }
