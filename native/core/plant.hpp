// Everything that flows in the aircraft: coolant, aftercooler coolant, oil, fuel, hydraulic fluid, oxygen and the air
// through the supercharger. Pumps push, valves and holes let go, and pressures follow from that. SI units inside.
// Capacities and pressures: manual AN 01-60JE-2 (PDF pages 21, 73-74, 251-258, 286-299). Heat and flow: NACA test of the
// V-1650-7. (e) marks an estimate. A leak is a real hole: its flow follows from its size and the pressure behind it.
#pragma once
#include "merlin.hpp"
namespace ww2 {
constexpr double PSI = 6894.76, GPM = 3.785412 / 60, BTUM = 1.05506 / 60; // Pa, litres a second, kilowatts per Btu a minute
constexpr double HOLE50 = PI * 0.0127 * 0.0127 / 4; // a clean hole of a .50 bullet, m2
inline double jet(double area, double gauge, double rho) { return gauge > 0 && area > 0 ? 0.62 * area * std::sqrt(2 * gauge / rho) * 1000 : 0; } // litres a second
struct Plant {
  static constexpr double COOL = 63.2, AFTER = 18.2, OILTANK = 47.3, OILSYS = 79.5, HYD = 13.2, HYDRES = 7.0, HYDLINES = 6.2;
  // coolant loop
  double cool = COOL, coolHole = 0, coolP = 0, coolFlow = 0, coolT = 100, coolIn = 95, headT = 200, flapOpen = 0.3, steam = 0, boilT = 130;
  // aftercooler loop and the air path: carburettor, first wheel, second wheel, aftercooler, manifold
  double after = AFTER, afterHole = 0, afterT = 40, afterFlow = 0, airT[4] = {288, 330, 370, 330}, airP[4] = {1e5, 1.3e5, 2e5, 1.6e5};
  // oil
  double oil = OILTANK, oilTankHole = 0, oilLineHole = 0, oilP = 75 * PSI, oilT = 75, oilFlow = 0, bearing = 1, bearingT = 90, supply = 10; // supply: seconds of oil left at the pump when the tank outlet sucks air
  // fuel
  bool flapMoves = false; double fuelP = 16 * PSI, fuelHole = 0, fuelFlow = 0; bool fuelPump = true;
  // hydraulics
  double hyd = HYDRES, acc = 1.176, hydP = 1050 * PSI, hydHole = 0, hydFlow = 0; bool loaded = false, hydPump = true; static constexpr double ACCV = 1.9; // (e) accumulator size
  double o2 = 400 * PSI; bool o2Hole = false;
  Cylinder cyl[12]; Merlin core; double ratio = 1, blow = 1, charge = 1; /* charge: how dense the mixture is compared with a sound aftercooler */ bool detail = false, dead = false; double wearT = 0;
  void reset() { const bool d = detail; *this = Plant(); detail = d; }
  double coolLevel() const { return cool / COOL; } double oilLevel() const { return oil / OILTANK; } double hydLevel() const { return hyd / HYDRES; }
  double feed() const { return clampd(fuelP / (8 * PSI), 0, 1); }
  double health() const { double n = 0; for (auto &c : cyl) n += c.worth(); return clampd(n / 12, 0, 1) * clampd(bearing * 4, 0, 1); }
  // what the real pump makes of what it is given: P from supply = bearings + holes, below the relief valve
  static double solve(double pump, double k, double hole, double rho, double relief) { const double h = 0.62 * hole * std::sqrt(2 / rho) * 1000, s = k > 0 ? (-h + std::sqrt(h * h + 4 * k * pump)) / (2 * k) : h > 0 ? pump / h : 1e9; return std::min(relief, s * s); }
  struct In { double rpm, hp, map, rho, V, Tair, pAir, g, fuel; bool high, ground, run; unsigned sw; double volts; };
  void step(double dt, const In &q) {
    const double n = std::max(0.0, q.rpm) / 3000, Ta = q.Tair - 273.15, wind = clampd(std::pow(std::max(1.0, q.rho / 1.225 * std::max(q.V, q.ground ? 20.0 : 12.0)) / 130, 0.6), 0.2, 1.4), hp = q.run ? std::max(0.0, q.hp) : 0;
    // ---- coolant. NACA: 12,600 Btu/min at 630 hp and 22,700 at 1,700 hp; 209 US gallons a minute at 3,000 rpm
    boilT = boil(q.pAir + coolP); const double lv = coolLevel(), prime = clampd((lv - 0.25) / 0.45, 0, 1); coolFlow = 209 * GPM * std::pow(n, 1.32) * prime;
    const double heat = q.run ? std::min((12600 + (hp - 630) * 9.439) * BTUM, 221.5 * 3000 / 1602 * n * 0.62 + hp * 0.10) : 0; const double hA = 2.66 * std::pow(std::max(0.02, coolFlow / (209 * GPM)), 0.3) * (0.08 + 0.92 * prime);
    const double toCool = hA * (headT - coolT); headT += (heat - toCool - 0.12 * (headT - Ta) * wind * (headT > 120 ? 1 : 0.3)) / 62 * dt;
    { const double want = clampd((coolT - 98) / 14, 0.10, 1) - flapOpen; flapMoves = q.volts > 16 && std::fabs(want) > 0.03; if (q.volts > 16) flapOpen += clampd(want, -dt * 0.12, dt * 0.12); } /* an electric motor moves the exit door; without current it stays where it is */ const double rad = 7.6 * wind * flapOpen * std::pow(std::max(0.0, coolFlow / (209 * GPM)), 0.25) * (coolT - Ta);
    const double C = 90 + 235 * lv; coolT += (toCool - rad - 0.05 * (coolT - Ta)) / C * dt; if (coolFlow > 0.05) coolIn = coolT - std::min(25.0, rad / (3.75 * std::max(0.5, coolFlow)));
    steam = 0; if (coolT > boilT && cool > 0) { const double ex = (coolT - boilT) * C; steam = std::min(cool, ex / 2200 * std::min(1.0, dt * 2)); coolT -= steam * 2200 / C; cool -= steam; steam /= std::max(dt, 1e-6); }
    const double tight = coolHole > 0 ? 0.35 : 1; coolP += (std::min(30 * PSI, std::max(0.0, (coolT - 20) / 85 * 20 * PSI * tight * clampd(lv * 1.2, 0, 1))) - coolP) * std::min(1.0, dt * 1.5); cool = std::max(0.0, cool - jet(coolHole, coolP + 12 * PSI * n * prime + 2500, 1030) * dt);
    if (headT > 330) for (auto &c : cyl) c.seal = std::max(0.0, c.seal - (headT - 330) * 0.00035 * dt); // the head warps and the joints go
    // ---- the air path. Two wheels on one shaft; the aftercooler takes heat out behind them
    const double t1 = Merlin::stageRise(q.rpm, q.high, v1650::WHEEL1), t2 = Merlin::stageRise(q.rpm, q.high, v1650::WHEEL2); airT[0] = q.Tair; airP[0] = q.pAir; airT[1] = airT[0] + t1; airT[2] = airT[1] + t2; auto rise = [](double T, double d) { return std::pow(1 + 0.70 * d / T, 3.5); };
    const double thr = clampd(q.map / std::max(1.0, q.pAir * rise(airT[0], t1) * rise(airT[1], t2)), 0.05, 1); airP[0] *= thr; airP[1] = airP[0] * rise(airT[0], t1); airP[2] = airP[1] * rise(airT[1], t2); airP[3] = q.map; // the throttle sits before the wheels
    const double air = (0.169 + 0.00076 * hp) * clampd(n * 2, 0, 1), al = after / AFTER; afterFlow = 30 * GPM * n * clampd((al - 0.2) / 0.5, 0, 1); const double e = 0.70 * clampd(afterFlow / (12 * GPM), 0, 1), got = air * 1.005 * e * std::max(-20.0, airT[2] - 273.15 - afterT); airT[3] = airT[2] - got / std::max(0.05, air * 1.005); charge = clampd((airT[2] - 0.70 * (airT[2] - 273.15 - 48)) / airT[3], 0.8, 1); if (after > AFTER * 0.9) charge = 1;
    afterT += (got - 1.35 * wind * (afterT - Ta)) / (25 + 65 * al) * dt; after = std::max(0.0, after - jet(afterHole, 6 * PSI * n + 2500, 1030) * dt);
    const double knock = std::max(0.0, (airT[3] - 273.15 - 125) / 40) * clampd((q.map - 1.7e5) / 4e4, 0, 1.5); if (knock > 0 && q.run) for (auto &c : cyl) c.seal = std::max(0.0, c.seal - 0.012 * knock * dt);
    // ---- oil. Pump, relief valve at 75 lb/sq in, bearings that let through more when the oil is thin, and holes
    const bool dry = oil < 1.0 || q.g < 0.05; supply = clampd(supply + (dry ? -dt : dt * 4), 0, 10); const double suck = supply > 0 ? 1 : 0, pump = 1.75 * n * suck, thin = std::exp(0.024 * (oilT - 80)) * (1 + 1.5 * (1 - bearing));
    const double aim = solve(pump, 1.18 / (75 * PSI) * thin, oilLineHole, 880, 75 * PSI); oilP += (aim - oilP) * std::min(1.0, dt * 4); oilFlow = 1.18 * oilP / (75 * PSI) * thin; oil = std::max(0.0, oil - (jet(oilLineHole, oilP, 880) + jet(oilTankHole, 880 * G0 * 0.35 * clampd(oilLevel(), 0, 1) * std::max(0.0, q.g) + 1500, 880) * (oil > 0)) * dt);
    const double qo = q.run ? std::max(35.0 * n, (1030 + (hp - 630) * 3.336) * BTUM) : 0; const double oc = 1.42 * wind * clampd((oilT - 58) / 24, 0.05, 1.15) * clampd(oilFlow / 0.8, 0, 1); oilT += (qo * clampd(oilFlow / 0.5, 0, 1) - oc * (oilT - Ta) + 0.06 * (coolT - oilT)) / (75 + 85 * oilLevel()) * dt;
    const double film = clampd(oilP / (28 * PSI), 0, 1); bearingT += ((oilT + 25 * n + (1 - film) * 520 * n * n) - bearingT) * std::min(1.0, dt / 14); if (bearingT > 175) bearing = std::max(0.0, bearing - (bearingT - 175) * 0.00030 * dt); // white metal starts to wipe
    // ---- fuel. The engine pump holds 16 to 18 lb/sq in; a holed pipe takes what the pump gives
    fuelFlow = q.run ? std::max(hp, 60.0) * 0.62 * 0.45359237 / 3600 / 0.72 : 0; const bool open = (q.sw & 16) && q.fuel > 0, boost = open && (q.sw & 32) && q.volts > 14; const double own = fuelPump && open ? clampd(n * 2.5, 0, 1) : 0, fp = 0.36 * std::max(own, boost ? 0.30 : 0.0); const double fa = fp > fuelFlow ? solve(fp - fuelFlow, 1e-9, fuelHole, 720, own > 0.35 ? 17 * PSI : 13 * PSI * clampd(q.volts / 27, 0, 1.05)) : 17 * PSI * fp / std::max(1e-6, fuelFlow) * 0.4; fuelP += (fa - fuelP) * std::min(1.0, dt * 2.0);
    // ---- oxygen: four low-pressure bottles, used above 10,000 ft
    o2 = std::max(0.0, o2 - (o2Hole ? 60 * PSI : q.pAir < 69700 ? 400 * PSI / 18000 : 0) * dt);
    if (bearing <= 0.02 || health() <= 0.02) dead = true;
  }
  // hydraulics: returns how far wheels and flaps may move this step. gear and flap: wanted direction (-1, 0, 1)
  void hydraulics(double dt, double rpm, int gear, int flap, double load, double &dg, double &df) {
    const double pump = hydPump && hyd > 0.05 ? 3.5 * GPM * clampd(rpm / 2000, 0, 1.15) : 0; if (hydP > 1050 * PSI) loaded = false; else if (hydP < 825 * PSI) loaded = true; double in = loaded ? pump : 0, out = 0; dg = df = 0;
    if (gear) { const double q = 0.62 * std::sqrt(std::max(0.0, hydP - (gear < 0 ? 420 : 120) * PSI) / (1000 * PSI)); dg = gear * q / 2.6; out += q; } // 2.6 litres move the wheels and doors (e)
    if (flap) { const double q = 0.11 * std::sqrt(std::max(0.0, hydP - (flap > 0 ? 150 + load : 80) * PSI) / (1000 * PSI)); df = flap * q / 0.95; out += q; }
    const double leak = jet(hydHole, hydP, 860); acc = clampd(acc + (in - out - leak) * dt, 0, ACCV * 0.78); hyd = clampd(hyd + (out - in) * dt, 0, HYDRES); hydFlow = in + out; const double air = 400 * PSI; hydP = acc > 0.004 ? air * ACCV / (ACCV - acc) : hydP * std::max(0.0, 1 - dt * 6); }
  static double boil(double p) { return 1 / (1 / 377.6 - std::log(p / 101325) * 8.314 / 40700) - 273.15; } // 30% glycol boils at 104 C at sea level pressure
};
}
