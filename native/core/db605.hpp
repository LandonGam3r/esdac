// What the DB 605 DB of the Bf 109 K-4 needs to live: water with glycol through two radiators in the wing, oil that also drives the blower, and water-methanol.
// From papers: radiator fronts 36 and 8.5 dm2 (Messerschmitt A/IV/294/44), 610 l/h of fuel and 180 l/h of MW at 1.8 ata (engine card 9-605 DB), blower 10.07 turns for one of the crank and the coupling
// that opens from 2,100 m (Daimler-Benz teaching charts of 10.41), rules for MW 50 (card L.Dv.T. 2109 G-14/Fl). (e) marks an estimate
#pragma once
#include "plant.hpp"
namespace ww2 {
struct Db605 {
  static constexpr double WATER = 0.36, OIL = 0.085, MWTANK = 75, LPERHP = 0.3343, GEAR = 10.07;
  double mw = MWTANK, flapW = 0.3, flapO = 0.3, share = 0.7 /* of the full blower speed that the coupling passes on */, hard = 0 /* seconds at emergency power */, blowerRpm = 0, heatW = 0, heatO = 0; bool spray = false; double hole = 0; /* in its tank, m2 */
  double power(bool wep, double map) const { return wep && map > 46 && !spray ? 0.973 : 1; } // card 9-605 DC: 1,800 PS without the spray, 1,850 with it
  double drag() const { return WATER * (0.06 + 0.62 * flapW * flapW) + OIL * (0.06 + 0.62 * flapO * flapO); } // added to the body, m2 (e)
  static double through(double front, double flap, double rho, double V, double warm) { const double v = std::max(4.0, (0.045 + 0.255 * flap) * V), m = rho * front * v; return m * 1005 * (1 - std::exp(-1.25 * std::pow(18 / v, 0.4))) * std::max(0.0, warm) / 1000; } // kW (e)
  void step(double dt, const Plant::In &q, Plant &s, bool wep) {
    const double n = std::max(0.0, q.rpm) / 2800, Ta = q.Tair - 273.15, kw = q.run ? std::max(0.0, q.hp) * 0.7457 : 0, map = q.map / 3386.39, V = std::max(q.V, 8 + 14 * n);
    // ---- the coupling: a pump gives it a fixed share of oil, a pressure box adds more from 2,100 m; above full pressure height it hardly slips
    const double h = (1 - std::pow(clampd(q.pAir / 101325, 0.05, 1.1), 0.1903)) * 44331; share += (lerpd(0.72, 0.98, clampd((h - 2100) / 3900, 0, 1)) - share) * std::min(1.0, dt * 2); blowerRpm = q.rpm * GEAR * share;
    const double air = 0.00094 * std::max(q.hp, 60.0), lift = 118 * n * n * share * share, shaft = air * 1.005 * lift, slip = q.run ? shaft * (1 - share) / share : 0;
    // ---- water-methanol, pressed in by the boost. Without it, B4 fuel at 1.8 ata knocks the engine to pieces
    spray = q.run && wep && map > 44 && mw > 0; if (spray) mw = std::max(0.0, mw - 180.0 / 3600 * dt); if (hole > 0) mw = std::max(0.0, mw - jet(hole, 12000, 900) * dt); // the tank is under boost pressure (e)
    if (q.run && map > 47.5 && !spray) for (auto &c : s.cyl) c.seal = std::max(0.0, c.seal - 0.022 * (map - 47.5) / 4.6 * dt);
    hard = clampd(hard + (q.run && map > 46 ? dt : -2 * dt), 0, 900); if (hard > 600) for (auto &c : s.cyl) c.seal = std::max(0.0, c.seal - 0.0006 * dt); // ten minutes, then five of rest
    // ---- water
    const double lv = s.coolLevel(), prime = clampd((lv - 0.25) / 0.45, 0, 1); s.boilT = Plant::boil(q.pAir + s.coolP); s.coolFlow = 11.5 * n * prime; heatW = q.run ? 0.29 * kw + 42 * n : 0;
    const double to = 3.6 * (0.1 + 0.9 * prime) * std::pow(std::max(0.03, n), 0.3) * (s.headT - s.coolT); s.headT += (heatW - to) / 60 * dt; flapW = s.flapOpen = clampd(flapW + clampd(clampd((s.coolT - 88) / 17, 0.03, 1) - flapW, -dt * 0.10, dt * 0.10) * (q.rpm > 300 ? 1 : 0), 0, 1); s.flapMoves = false; // a thermostat and oil pressure move the flaps
    const double away = through(WATER, flapW, q.rho, V, s.coolT - Ta) * std::pow(std::max(0.0, n * prime), 0.2), C = 60 + 150 * lv; s.coolT += (to - away) / C * dt; if (s.coolFlow > 0.1) s.coolIn = s.coolT - std::min(25.0, away / (3.8 * s.coolFlow));
    s.steam = 0; if (s.coolT > s.boilT && s.cool > 0) { const double ex = (s.coolT - s.boilT) * C; s.steam = std::min(s.cool, ex / 2200 * std::min(1.0, dt * 2)); s.coolT -= s.steam * 2200 / C; s.cool -= s.steam; s.steam /= std::max(dt, 1e-6); }
    s.coolP += (clampd((s.coolT - 20) / 85, 0, 1.3) * 11 * PSI * (s.coolHole > 0 ? 0.35 : 1) - s.coolP) * std::min(1.0, dt * 1.5); s.cool = std::max(0.0, s.cool - jet(s.coolHole, s.coolP + 10 * PSI * n * prime + 2500, 1030) * dt); if (s.headT > 300) for (auto &c : s.cyl) c.seal = std::max(0.0, c.seal - (s.headT - 300) * 0.00035 * dt);
    // ---- oil: bearings, piston cooling and the slip of the coupling heat it
    const bool dry = s.oil < 1 || q.g < 0.05; s.supply = clampd(s.supply + (dry ? -dt : dt * 4), 0, 10); const double thin = std::exp(0.024 * (s.oilT - 80)) * (1 + 1.5 * (1 - s.bearing)), aim = Plant::solve(1.6 * n * (s.supply > 0), 1.1 / (70 * PSI) * thin, s.oilLineHole, 880, 78 * PSI); s.oilP += (aim - s.oilP) * std::min(1.0, dt * 4); s.oilFlow = 1.1 * s.oilP / (70 * PSI) * thin; s.oil = std::max(0.0, s.oil - jet(s.oilLineHole, s.oilP, 880) * dt);
    heatO = q.run ? 0.038 * kw + 12 * n + 0.8 * slip : 0; flapO = clampd(flapO + clampd(clampd((s.oilT - 68) / 14, 0.03, 1) - flapO, -dt * 0.1, dt * 0.1), 0, 1); s.oilT += (heatO * clampd(s.oilFlow / 0.5, 0, 1) - through(OIL, flapO, q.rho, V, s.oilT - Ta) * clampd(s.oilFlow / 0.7, 0, 1)) / (55 + 75 * s.oilLevel()) * dt;
    const double film = clampd(s.oilP / (28 * PSI), 0, 1); s.bearingT += (s.oilT + 27 * n + (1 - film) * 520 * n * n - s.bearingT) * std::min(1.0, dt / 14); if (s.bearingT > 165) s.bearing = std::max(0.0, s.bearing - (s.bearingT - 165) * 0.00035 * dt);
    // ---- fuel, air temperatures, oxygen
    s.fuelFlow = q.run ? std::max(q.hp, 50.0) * LPERHP / 3600 : 0; const bool open = (q.sw & 16) && q.fuel > 0; s.fuelP += ((!open ? 0 : std::max(s.fuelPump ? 21 * PSI * clampd(n * 3, 0, 1) : 0, (q.sw & 32) && q.volts > 14 ? 11 * PSI : 0.0)) /* the electric pump in the tank is enough to start with (e) */ - s.fuelP) * std::min(1.0, dt * 2); s.airT[0] = q.Tair; s.airT[1] = s.airT[2] = q.Tair + lift; s.airT[3] = s.airT[2] - (spray ? 48 : 0); s.airP[0] = s.airP[1] = q.pAir; s.airP[2] = s.airP[3] = q.map; s.charge = 1; s.o2 = std::max(0.0, s.o2 - (s.o2Hole ? 60 * PSI : q.pAir < 69700 ? 400 * PSI / 18000 : 0) * dt); if (s.bearing <= 0.02 || s.health() <= 0.02) s.dead = true;
  }
};
}
