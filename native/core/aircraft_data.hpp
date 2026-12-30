#pragma once
#include <vector>
#include <string>
#include "vec.hpp"
namespace ww2 {
struct Foil { double a0, alpha0, clmax, clmin, cd0, k, clD, cm0, leftStall, soft; };
struct WingData { double span, area, rootChord, tipChord, x, z, dihedral, incRoot, incTip; int sections; double oswald; Foil foil; double ailFrom, ailTo, ailEff, flapFrom, flapTo, flapEff, flapClmax, flapCd, flapMax, ailRev, ailM0, ailM1; };
struct TailData { double span, area, x, z, inc; Foil foil; double eff, ar; };
struct BodyData { double cdA, sideArea, sideCd, sideX, munkPitch, munkYaw, yawDamp, gearCdA; };
struct WaveData { double m0, k1, m1, k2; };
struct ControlData { double aileron, elevUp, elevDown, rudder, qAileron, qElevator, qRudder, rate; };
struct Blower { double k, m0, pCrit; };
struct EngineData { double gear, idleRpm, maxRpm, milMap, wepMap; Blower low, high; double ram, altLoss, switchUpHp, frictionHp, exhaustN; };
struct PropData { double diameter, inertia, profile, tipM0, tipLoss, cpFine, jWind, z, tilt; };
struct Wheel { double x, y, z, k, c, air, stroke, room; bool brake, tail; }; // z of the tyre's lowest point with the strut out; k tyre, c oil, air spring: first load, travel, length of the air space
struct AircraftData {
  int schema = 1; std::string name; double gross, fuel, ixx, iyy, izz, ixz;
  WingData wing; TailData htail, vtail; BodyData body; WaveData wave; ControlData ctl; EngineData engine; PropData prop; double cgBelow = 0;
  double gearTime; std::vector<Wheel> wheels; std::vector<V3> hard; double vne, gearSpeed;
};
}
