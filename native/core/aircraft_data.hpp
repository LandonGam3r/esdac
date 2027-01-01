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
struct ControlData { double aileron, elevUp, elevDown, rudder; double lbAileron, lbElevator, floats; double rate; }; // lb: force on the stick for full travel at 10 kPa of dynamic pressure; floats: how far the elevator follows the air by itself when the tail meets it at an angle
struct Blower { double k, m0, pCrit; };
struct EngineData { double gear, idleRpm, maxRpm, milMap, wepMap; Blower low, high; double ram, altLoss, switchUpHp, frictionHp, exhaustN; };
struct PropData { double diameter, inertia, profile, tipM0, tipLoss, cpFine, jWind, z, tilt; };
struct Wheel { double x, y, z, k, c, air, stroke, room; bool brake, tail; }; // z of the tyre's lowest point with the strut out; k tyre, c oil, air spring: first load, travel, length of the air space
// What differs from one type to the next beyond size. The values given here are those of the P-51, so its own data file need not name them
struct TypeData {
  int frame = 0;                                      // whose structure and parts (airframe.hpp)
  double ratedRpm = 3000, inertia = 24.8;             // crank speed the power figures belong to; crank, blower and propeller at crank speed, kg m2
  bool coupled = false; double drop = 0;              // one blower driven through a fluid coupling (DB 605): no gears to change, power falls evenly by this share up to the full pressure height
  bool lever = false; double cruiseRpm = 2400;        // one lever sets boost and propeller speed together
  double bite = 1, thrustTop = 21500, propX = 2.97, exhaustX = 2.6; // how much power the blades take at the same angle; greatest pull standing still, N; places
  double slatFrom = 2, slatTo = 2, slatLift = 0, slatOut = 0.14;    // slats: share of the half span; lift gained; angle of attack at which they come out by themselves
  double tailUp = 0, tailDown = 0;                    // tailplane set by a wheel in place of a trim tab: most nose-up and nose-down setting, radians
  double ailUp = 1, ailDown = 1;                      // ailerons that go further up than down, against the middle value
  double slow = 0;                                    // what heavily loaded blades lose at low speed
  double lbRudder = 0;                                // pounds on the pedal for full rudder at 10 kPa; 0: the table measured on the Mustang
  double clUse = 1.38, alphaUse = 14.2, gUse = 6.5;   // what the flight help dares to ask
};
struct AircraftData {
  int schema = 1; std::string name; double gross, fuel, ixx, iyy, izz, ixz;
  WingData wing; TailData htail, vtail; BodyData body; WaveData wave; ControlData ctl; EngineData engine; PropData prop; double cgBelow = 0;
  TypeData type; double gearTime; std::vector<Wheel> wheels; std::vector<V3> hard; double vne, gearSpeed;
};
}
