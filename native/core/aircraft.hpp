// Six-degree-of-freedom aircraft built from separate sections, with engine heat, fuel and
// battle damage. World axes: north, east, down. Body axes: forward, right, down. SI units.
#pragma once
#include <array>
#include "human.hpp"
#include "weather.hpp"
#include "bf109k4_parts.hpp"
#include "start.hpp"
#include "db605.hpp"
#include "airframe.hpp"
#include <functional>
#include <memory>
#include <vector>
#include "aircraft_data.hpp"
namespace ww2 {
constexpr double HP = 745.7, LB = 0.45359237, FT = 0.3048, MPH = 0.44704;
using GroundFn = std::function<double(double, double)>; // height above sea at north, east

struct Section {
  enum Kind { Wing, HTail, VTail } kind; int side, index; V3 r, down; double area, chord, halfSpan, inc; const Foil *foil;
  double slat = 0, open = 0; double ail = 0, flap = 0, wash = 0, att = 1, cl = 0, alpha = 0, lift = 0;
  double skin = 1;   // how clean the surface still is (1 = undamaged)
  double spar = 1;   // structural strength left
  bool gone = false; // broken off
  double ind = 0;    // downwash angle it makes for itself, eased so that it cannot flutter from step to step
  double mom = 0;    // pitching moment for each metre of span
};
struct Controls { double roll = 0, pitch = 0, yaw = 0, throttle = 0.7, rpm = 3000, flap = 0, brake = 0, skew = 0, trimPitch = 0, trimYaw = 0, trimRoll = 0, toe[2] = {0, 0}; bool wep = false, gearDown = false, fire = false; unsigned sw = FLYING; };
struct Damage {
  double engine = 1, coolant = 1, oil = 1, coolantLeak = 0, oilLeak = 0, fuelLeak[2] = {0, 0}, pilot = 1, aileron = 1, elevator = 1, rudder = 1, fire = 0; int hits = 0;
  bool engineDead = false;
  // What is left of each internal part (1 = whole, 0 = failed), in the order of PARTS
  std::array<float, MAXPARTS> part; double seal[2] = {0, 0}; bool gearStuck = false; int longerons = 0;
  // cables that are shot through: 0 1 pull the elevator up, 2 3 down, 4 5 the left and right pedal, 6 7 the loop to each aileron, 8 9 10 the trim tabs of elevator, rudder and left aileron
  bool cut[11] = {}; double held[3] = {0, 0, 0}; // a trim tab without its cable stays where it was
  void snap(int i, double tab) { if (cut[i]) return; cut[i] = true; if (i >= 8) held[i - 8] = tab; elevator = (elevator_(true) + elevator_(false)) / 2; rudder = (2 - cut[4] - cut[5]) / 2.0; aileron = (2 - cut[6] - cut[7]) / 2.0; }
  double elevator_(bool up) const { const int n = up ? cut[0] + cut[1] : cut[2] + cut[3]; return n == 0 ? 1 : n == 1 ? 0.6 : 0; } // one cable of a pair pulls less hard
  Damage() { part.fill(1); }
};
struct Readings { double V = 0, mach = 0, ias = 0, alt = 0, agl = 0, alpha = 0, beta = 0, climb = 0, pitch = 0, roll = 0, heading = 0, gLoad = 1, gSide = 0, gLong = 0, buffet = 0, rho = 1.225, map = 10, hp = 0, thrust = 0, vi = 0, CL = 0, propEff = 0; bool valid = false; };
struct Weather { V3 wind; double turbulence = 0; const Sky *sky = nullptr; double t = 0; /* with a sky the first two are not used */ }; // turbulence: rms gust in m/s near the ground
enum class Crash { None, Ground, Nose, Wing, Hard, Sea, Exploded, Collision, Numerical };

class Aircraft {
public:
  AircraftData data; Controls ctl; Damage dmg; Readings out; std::vector<Section> sec; M3 R; double strut[3] = {}, strutV[3] = {}; float squash[3] = {}; bool flat[3] = {}; // how far each shock strut is pressed in, and tyres that are shot through
  V3 pos{0, 0, -1000}, vel{100, 0, 0}, w; double q[4] = {1, 0, 0, 0};
  double mass, fuel[2], time = 0, rpm = 2700, gear = 0, flap = 0, defl[3] = {0, 0, 0}, alphaI = 0, coolantT = 100, oilT = 75; int blower = 0;
  bool burnFuel = true, heat = true, onGround = false, breakable = true; Crash crashed = Crash::None; GroundFn ground = [](double, double) { return 0.0; }; Weather wx; Rng rng;
  double wheelJ = 0; bool wheelIn = false; /* flywheel of the K-4's starter: energy in joule, and whether it drives the engine */
  Db605 db; Motor mot; Electric el; Plant sys; Airframe frame; bool torn = false; double duct = 1; int tick = 0; // duct: how much of the ram pressure still reaches the carburettor // what flows, and what carries the load
  struct Lost { int kind, side, from; }; std::vector<Lost> lost; std::vector<Airframe::Off> peeled; // parts that broke off this step

  explicit Aircraft(const AircraftData &d) : data(d) { frame.type = d.type.frame; build(); mass = d.gross; fuel[0] = fuel[1] = d.fuel / 2; }
  Aircraft(const Aircraft &o) = default; Aircraft &operator=(const Aircraft &) = delete;
  std::unique_ptr<Aircraft> copy() const { auto p = std::make_unique<Aircraft>(*this); for (auto &s : p->sec) s.foil = s.kind == Section::Wing ? &p->data.wing.foil : s.kind == Section::HTail ? &p->data.htail.foil : &p->data.vtail.foil; return p; } // for replays and looking ahead

  void place(double north, double east, double alt, double tas, double heading, double pitch = 0, double roll = 0) {
    pos = {north, east, -alt}; vel = {tas * std::cos(heading), tas * std::sin(heading), 0}; w = {};
    double c0 = std::cos(roll / 2), c1 = std::cos(pitch / 2), c2 = std::cos(heading / 2), n0 = std::sin(roll / 2), n1 = std::sin(pitch / 2), n2 = std::sin(heading / 2);
    q[0] = c0 * c1 * c2 + n0 * n1 * n2; q[1] = n0 * c1 * c2 - c0 * n1 * n2; q[2] = c0 * n1 * c2 + n0 * c1 * n2; q[3] = c0 * c1 * n2 - n0 * n1 * c2;
    crashed = Crash::None; alphaI = 0; for (int i = 0; i < 3; i++) strut[i] = strutV[i] = 0; defl[0] = defl[1] = defl[2] = 0; for (auto &s : sec) { s.att = 1; s.cl = s.ind = 0; } gust = {}; felt = false; out.valid = false; rot();
  }
  // the man in the seat. bodily false: he sits in another computer, which tells us his strength (grip) and whether he is awake
  Human man; bool bodily = true, suit = true, awake = true; double grip[3] = {1, 1, 1}; // hands, left leg, right leg
  void seat(double dt) { auto part = [&](double v, int i) { return std::fabs(clampd(v, -1, 1)) * std::min(1.0, std::fabs(defl[i]) / std::max(0.02, hold[i])) * clampd(out.rho * out.V * out.V / 2 / 6000, 0, 1); }; Human::Env e; e.gz = out.valid ? clampd(out.gLoad, -12, 20) : 1; e.p = air.p; const double h = -pos.z; e.oxygen = sys.o2 > 20 * PSI ? 0.21 + 0.79 * clampd((h - 1500) / 7500, 0, 1) : 0.21; /* the regulator mixes in more oxygen with height */ e.effort = std::max(part(ctl.roll, 0), part(ctl.pitch, 1)); e.fire = dmg.fire; e.smoke = dmg.fire * 0.5; e.suit = suit; e.strains = true; man.step(dt, e); dmg.pilot = std::min(dmg.pilot, man.health()); awake = man.awake() && dmg.pilot > 0.05; grip[0] = man.hands(); grip[1] = man.leg(false); grip[2] = man.leg(true); }
  // How far a leg pushing 180 lb moves the rudder. Pedal force for each degree of sideslip on the Mustang III with anti-balance tab and dorsal fin (R&M 2317,
  // table in 5.1; the value at 150 mph read from figure 7), times 0.70 degrees of rudder for each degree of sideslip (figures 8 and 12). With power on it hardly gets heavier with speed
  double legHolds(double qbar) const { if (data.type.lbRudder > 0) return std::min(1.0, 180 / (data.type.lbRudder * std::max(qbar, 1.0) / 1e4)); static const double V[] = {150, 250, 350, 450}, ON[] = {3.6, 7, 9.5, 8}, OFF[] = {3.6, 8.5, 16, 24.5}; const double v = clampd(std::sqrt(2 * std::max(qbar, 1.0) / 1.225) / 0.44704, 0, 505); int i = v < 250 ? 0 : v < 350 ? 1 : 2; const double u = std::max(0.0, (v - V[i]) / 100), pw = clampd(out.hp / 1400, 0, 1), f = lerpd(lerpd(OFF[i], OFF[i + 1], u), lerpd(ON[i], ON[i + 1], u), pw); return std::min(1.0, 180 / f * 0.70 / (data.ctl.rudder * 57.29578)); }
  // What an average pilot can do with one hand, in pounds (NACA, Gough and Beard 1936): pull 91 with the stick in the middle and far less with it near the body, push 76, sideways 35.
  // Nobody can tell a joystick how heavy the stick is, so the stick of the aircraft stops where his strength ends
  static constexpr double PULL = 91, PUSH = 76, SIDE = 35;
  double stickLimit(int i, double way, double qbar) const { const auto &C = data.ctl; const double q = std::max(qbar, 1.0) / 1e4; if (i == 0) return std::min(1.0, SIDE / (C.lbAileron * q));
    // in a pull-up the air under the tail lifts the elevator along with the hand: that is why a few pounds more give another g
    const double cla = data.wing.foil.a0 * 0.80, tail = 0.55 * (out.gLoad - 1) * mass * G0 / (std::max(qbar, 400.0) * data.wing.area * cla) + w.y * std::fabs(data.htail.x) / std::max(out.V, 30.0), full = way > 0 ? C.elevUp : C.elevDown, by = C.floats * tail * way / full, k = C.lbElevator * q * full / C.elevUp;
    return way > 0 ? clampd((PULL + k * by) / (k + 45), 0.02, 1) /* 45: what he loses as the stick comes back to him */ : clampd((PUSH + k * by) / std::max(1.0, k - 20), 0.02, 1); }
  // the flight help and the computer pilots say how hard they pull; this turns it into how far the stick goes
  void strain(double &pitch, double &roll) const { const double qb = 0.5 * out.rho * out.V * out.V; pitch *= stickLimit(1, pitch >= 0 ? 1 : -1, qb); roll *= stickLimit(0, 1, qb); }
  // pounds on the stick and pedals at this moment, and the most he can give with the stick where it is now
  void force(int i, double &now, double &most) const { const double d = defl[i]; most = i == 0 ? SIDE : i == 2 ? 180 : d >= 0 ? PULL - 45 * d : PUSH + 20 * -d; most *= i == 2 ? grip[d > 0 ? 2 : 1] : grip[0]; now = hold[i] > 1e-3 && out.valid ? most * std::min(1.0, std::fabs(d) / hold[i]) * (hold[i] < 1 ? 1 : std::min(1.0, 0.5 * out.rho * out.V * out.V / 1e4 * (i == 0 ? data.ctl.lbAileron : i == 1 ? data.ctl.lbElevator : 300) / std::max(1.0, most))) : 0; }
  double hold[3] = {1, 1, 1}; // share of the full travel that the pilot can hold at this moment
  void repair() { const bool easy = man.tough; man = Human(); man.tough = easy; awake = true; grip[0] = grip[1] = grip[2] = 1; dmg = Damage(); torn = false; duct = 1; for (bool &f : flat) f = false; for (auto &s : sec) { s.skin = s.spar = 1; s.gone = false; } fuel[0] = fuel[1] = data.fuel / 2; mass = data.gross; coolantT = 100; oilT = 75; sys.reset(); db = Db605(); mot = Motor(); el = Electric(); frame.reset(); lost.clear(); peeled.clear(); crashed = Crash::None; }
  double fuelTotal() const { return fuel[0] + fuel[1]; }

  void step(double dt) {
    lost.clear(); peeled.clear(); tick++; if (crashed != Crash::None) return;
    rot(); const double h = -pos.z; air = wx.sky ? wx.sky->air(h) : atmosphere(h);
    if (wx.sky) { wx.t += dt; if (!felt || (tick & 3) == 0) { // the air in the middle and at both wing tips: a gust under one wing rolls the aircraft
        const V3 y = R.out({0, 4, 0}); breeze = wx.sky->at(pos.x, pos.y, h, wx.t, ground); const V3 a1 = wx.sky->at(pos.x + y.x, pos.y + y.y, h - y.z, wx.t, ground), a2 = wx.sky->at(pos.x - y.x, pos.y - y.y, h + y.z, wx.t, ground); rollGust = R.in(a1 - a2).z / 8; felt = true; } } else { breeze = wx.wind; rollGust = 0; }
    V3 va = vel - breeze; if (wx.turbulence > 0 && !wx.sky) va = va - gustStep(dt, std::max(5.0, out.agl), va.len());
    const V3 vb = R.in(va); const double p = w.x, qq = w.y, r = w.z, V = vb.len(), Mach = V / air.a, qbar = 0.5 * air.rho * V * V;
    F = {}; M = {};
    { const double dg0 = (ctl.gearDown ? 1 : 0) - gear, df0 = ctl.flap - flap; double dg, df; sys.hydraulics(dt, rpm, dg0 > 1e-6 ? 1 : dg0 < -1e-6 ? -1 : 0, df0 > 1e-6 ? 1 : df0 < -1e-6 ? -1 : 0, qbar / 7000 * 250 * flap, dg, df); dmg.gearStuck = sys.hydP < 160 * PSI && sys.hyd < 0.5; if (dmg.gearStuck && ctl.gearDown) dg = 0.055; // without pressure the wheels only fall down
      gear = clampd(gear + clampd(dg * dt, -std::fabs(dg0), std::fabs(dg0)), 0, 1); flap = clampd(flap + clampd(df * dt, -std::fabs(df0), std::fabs(df0)), 0, 1); }
    const auto &C = data.ctl;
    if (bodily && tick % 4 == 0) seat(dt * 4); const double fit = dmg.pilot > 0.05 && awake ? 1 : 0, hands = grip[0] * fit, foot = grip[ctl.yaw > 0 ? 2 : 1] * fit; // a weak arm still moves the stick at low speed, but not against 400 mph
    // a cable can only pull: with one gone the surface still goes the other way, and streams back to where its tab holds it
    const double el = dmg.elevator_(ctl.pitch > 0), tabE = dmg.cut[8] ? dmg.held[0] : ctl.trimPitch, tabR = dmg.cut[9] ? dmg.held[1] : ctl.trimYaw, tabA = dmg.cut[10] ? dmg.held[2] : ctl.trimRoll;
    hold[0] = stickLimit(0, 1, qbar) * hands; hold[1] = stickLimit(1, ctl.pitch >= 0 ? 1 : -1, qbar) * el * hands; const double want[3] = {clampd(ctl.roll, -hold[0], hold[0]) + tabA * 0.2, clampd(ctl.pitch, -hold[1], hold[1]) + (data.type.tailUp > 0 ? 0 : tabE * 0.35), (dmg.cut[ctl.yaw > 0 ? 5 : 4] ? 0 : clampd(ctl.yaw, -1, 1) * std::min(1.0, legHolds(qbar) * foot)) + tabR * 0.35}; hold[2] = std::min(1.0, legHolds(qbar) * foot);
    // a muscle slows down as it nears what it can hold (Hill 1938, a / F0 = 0.25); letting go is quick, for the air pushes the surface back
    for (int i = 0; i < 3; i++) { const double go = clampd(want[i], -1, 1) - defl[i], top = i == 2 && !hold[2] ? 0 : hold[i], f = go * defl[i] > 0 && top > 1e-3 && qbar > 50 ? std::min(1.0, std::fabs(defl[i]) / top * (top < 1 ? 1 : std::min(1.0, qbar / 4000))) : 0, v = C.rate * std::max(0.06, (1 - f) / (1 + f / 0.25)); defl[i] += clampd(go, -v * dt, v * dt); }
    const double dA = defl[0] * C.aileron, dE = defl[1] * (defl[1] > 0 ? C.elevUp : C.elevDown), dR = defl[2] * C.rudder;

    const double hp = engine(dt, std::max(0.0, vb.x), Mach), T = torn ? 0 : propeller(hp, std::max(0.0, vb.x), air.rho);
    const double jet = hp > 0 ? data.engine.exhaustN * hp * std::pow(1.225 / air.rho, 0.25) * clampd(rpm / data.type.ratedRpm, 0, 1) : 0;
    { const double sag = data.prop.tilt + 0.05 * (2 - frame.hold[0] - frame.hold[1]), slew = 0.06 * (frame.hold[1] - frame.hold[0]); push({T * std::cos(sag), T * slew, T * std::sin(sag)}, {data.type.propX, 0, data.prop.z}); } /* a loose engine hangs and points aside */ push({jet, 0, 0}, {data.type.exhaustX, 0, data.prop.z});
    const double om = rpm * data.engine.gear * 2 * PI / 60, tq = torn ? 0 : mot.shaft / data.engine.gear; M.x -= tq;
    const double H = torn ? 0 : data.prop.inertia * om; turning = tq; gyro = r * H; M.y -= r * H; M.z += qq * H;
    const double aP = clampd(std::atan2(vb.z, std::max(20.0, vb.x)), -0.5, 0.5), bP = clampd(std::atan2(vb.y, std::max(20.0, vb.x)), -0.5, 0.5), pf = std::max(0.0, T) * data.prop.diameter * 0.16; M.z -= pf * aP; M.y -= pf * bP;
    const double propA = PI * data.prop.diameter * data.prop.diameter / 4, vi = out.vi, swirl = hp > 0 ? 0.42 * tq / (air.rho * propA * std::max(25.0, vb.x + vi) * 1.1) : 0;

    const auto &W = data.wing; const double fl = flap * W.flapMax, sf = std::sin(fl), gh = ground(pos.x, pos.y), agl = std::max(0.5, h - gh), hb = agl / W.span, ge = 1 / (1 + 0.065 / (hb * hb)), aI = alphaI;
    // ailerons lose strength as the wing twists and when the flow over them breaks down near the speed of sound
    const double ailEff = W.ailEff * std::max(0.1, 1 - qbar / W.ailRev) * (1 - 0.5 * clampd((Mach - W.ailM0) / (W.ailM1 - W.ailM0), 0, 1.4)); double lift = 0, wingArea = 0, minAtt = 1; const double pa = p - rollGust;
    for (auto &s : sec) {
      if (s.kind == Section::Wing) wingArea += s.area; if (s.gone) { s.cl = s.lift = 0; continue; }
      const double wash = s.wash * vi * (s.kind == Section::Wing ? 1.3 : 1.7), u = vb.x + qq * s.r.z - r * s.r.y + wash, v = vb.y + r * s.r.x - pa * s.r.z, ww = vb.z + pa * s.r.y - qq * s.r.x - (data.type.coupled && s.kind == Section::Wing ? 0.6 * swirl * s.wash * s.side : 0); // the turning wash meets the wing, falling on the right and rising on the left, and gives back part of the propeller's torque. K-4 only so far
      if (s.kind == Section::Wing) {
        const double dl = dmg.cut[s.side > 0 ? 7 : 6] ? 0 : s.ail * -s.side * dA * (-s.side * dA > 0 ? data.type.ailDown : data.type.ailUp), d = dl * ailEff + s.flap * W.flapEff * std::sin(std::min(fl, 0.55)) * 0.95;
        lift += surface(s, u, v * s.down.y + ww * s.down.z, d, s.flap * W.flapClmax * std::min(1.0, sf / (data.type.coupled ? 0.50 : 0.72)) + (data.type.coupled ? 2.6 * std::max(0.0, dl * ailEff) + 1.6 * s.wash * clampd(vi / std::max(20.0, vb.x), 0, 0.8) : 0), /* K-4: the propeller's wash keeps the inner wing from stalling (e); small flap angles cost 2 to 3 degrees of stall angle, and an aileron that goes down also raises the highest lift, by about half of what it adds */ s.flap * W.flapCd * sf * sf + s.ail * 0.012 * std::fabs(dl), aI, Mach, dt); minAtt = std::min(minAtt, s.att);
      } else if (s.kind == Section::HTail) { if (data.type.tailUp > 0) s.inc = data.htail.inc - (tabE > 0 ? tabE * data.type.tailUp : tabE * data.type.tailDown); surface(s, u, ww, -dE * data.htail.eff * frame.ctl[s.side > 0][s.index], 0.25 * std::fabs(dE), 0.01 * dE * dE, 1.62 * aI * ge + own(s, data.htail.ar), Mach, dt); }
      else { const double hinged = frame.ctl[2][s.index]; /* a hinged rudder turns the flow less per degree beyond about 15, and lets the fin carry more before it stalls */ surface(s, u, v - swirl * s.wash, dR * data.vtail.eff * (1 - 0.30 * std::pow(std::fabs(dR) / 0.5236, 3)) * hinged, 1.0 * std::fabs(dR) * hinged, 0.02 * dR * dR, own(s, data.vtail.ar), Mach, dt); }
    }
    const double CL = lift / std::max(1.0, qbar * wingArea), aiT = clampd(CL, -2.5, 2.5) / (PI * W.span * W.span / wingArea * W.oswald) * ge; alphaI += (aiT - alphaI) * std::min(1.0, dt * 25);
    const auto &B = data.body; const double qs = 0.5 * air.rho * V, cda = B.cdA * (1 + waveDrag(Mach) / 0.012) + B.gearCdA * gear * (3 - frame.legOff[0] - frame.legOff[1] - frame.legOff[2]) / 3.0 + (torn ? 0.55 : 0) + (data.type.coupled ? db.drag() : 0);
    push({-qs * vb.x * cda, 0, 0}, {0, 0, 0.1 + 0.9 * gear * B.gearCdA / cda});
    push({0, -0.5 * air.rho * std::fabs(vb.y) * vb.y * B.sideArea * B.sideCd - qbar * 0.55 * (V > 1 ? vb.y / V : 0), -0.5 * air.rho * std::fabs(vb.z) * vb.z * 3.2}, {B.sideX, 0, 0});
    if (V > 1) { M.y += qbar * B.munkPitch * vb.z * vb.x / (V * V); M.z -= qbar * B.munkYaw * vb.y * vb.x / (V * V) + qbar * B.yawDamp * r / std::max(V, 20.0); }
    if (fuel[0] != fuel[1]) M.x += (fuel[1] - fuel[0]) * G0 * 1.6 * R.m[8]; // uneven tanks make one wing heavy
    contact(h, gh);
    if (torn) { const double back = 1.89 * GONE / mass; M.y -= back * F.z; M.z += back * F.y; } // the balance point moves back by this much
    out.gLoad = -F.z / (mass * G0); out.gSide = F.y / (mass * G0); out.gLong = F.x / (mass * G0);
    if (breakable) structure(qbar);
    if (heat) systems(dt);

    const double im = 1 / mass; const V3 a = R.out(F) * im; vel += V3{a.x, a.y, a.z + G0} * dt; pos += vel * dt;
    const double Ix = data.ixx, Iy = data.iyy * (torn ? 0.55 : 1), Iz = data.izz * (torn ? 0.65 : 1), Xz = data.ixz, Lx = M.x - (Iz - Iy) * qq * r + Xz * p * qq, Ly = M.y - (Ix - Iz) * p * r - Xz * (p * p - r * r), Lz = M.z - (Iy - Ix) * p * qq - Xz * qq * r, det = Ix * Iz - Xz * Xz;
    w.x += (Iz * Lx + Xz * Lz) / det * dt; w.y += Ly / Iy * dt; w.z += (Xz * Lx + Ix * Lz) / det * dt;
    const double k = dt / 2, qa = q[0], qb = q[1], qc = q[2], qd = q[3]; q[0] = qa + k * (-qb * w.x - qc * w.y - qd * w.z); q[1] = qb + k * (qa * w.x + qc * w.z - qd * w.y); q[2] = qc + k * (qa * w.y - qb * w.z + qd * w.x); q[3] = qd + k * (qa * w.z + qb * w.y - qc * w.x);
    const double nn = 1 / std::sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]); for (double &v : q) v *= nn; time += dt;
    out.V = V; out.mach = Mach; out.ias = casOf(impactP(air.p, Mach)); out.alt = h; out.agl = agl; out.CL = CL; out.alpha = std::atan2(vb.z, std::max(1.0, vb.x)); out.beta = V > 5 ? std::asin(clampd(vb.y / V, -1, 1)) : 0; out.climb = -vel.z; out.buffet = V > 25 ? clampd((0.86 - minAtt) / 0.5, 0, 1) : 0; out.rho = air.rho;
    out.pitch = std::asin(clampd(-R.m[6], -1, 1)); out.roll = std::atan2(R.m[7], R.m[8]); out.heading = std::atan2(R.m[3], R.m[0]); out.valid = true;
    if (!std::isfinite(pos.x + w.x + V)) crashed = Crash::Numerical;
  }
  void rot() { const double a = q[0], b = q[1], c = q[2], d = q[3]; R.m[0] = 1 - 2 * (c * c + d * d); R.m[1] = 2 * (b * c - a * d); R.m[2] = 2 * (b * d + a * c); R.m[3] = 2 * (b * c + a * d); R.m[4] = 1 - 2 * (b * b + d * d); R.m[5] = 2 * (c * d - a * b); R.m[6] = 2 * (b * d - a * c); R.m[7] = 2 * (c * d + a * b); R.m[8] = 1 - 2 * (b * b + c * c); }
  void breakOff(int kind, int side, int from) { bool any = false; for (auto &s : sec) if (s.kind == kind && (kind == Section::VTail || s.side == side) && s.index >= from && !s.gone) { s.gone = true; any = true; mass -= kind == Section::Wing ? s.area * 28 : s.area * 14; } if (any) lost.push_back({kind, side, from}); if (kind == Section::Wing && from <= 2) { int t = side > 0; mass -= fuel[t]; fuel[t] = 0; } }

private:
  static constexpr double GONE = 1200; Air air; double turning = 0, gyro = 0; V3 F, M, gust; double shake[4] = {}; public: V3 breeze; double rollGust = 0; bool felt = false; private:
  void push(const V3 &f, const V3 &r) { F += f; M += r.cross(f); }
  static double own(Section &s, double ar) { return s.ind += (s.cl / (PI * ar * 0.85) - s.ind) * 0.25; }
  double waveDrag(double m) const { const auto &W = data.wave; return (m > W.m0 ? W.k1 * (m - W.m0) * (m - W.m0) : 0) + (m > W.m1 ? W.k2 * (m - W.m1) * (m - W.m1) : 0); }
  void build() {
    const auto &w0 = data.wing; const double half = w0.span / 2; const int n = w0.sections;
    for (int side : {-1, 1}) for (int i = 0; i < n; i++) { const double a = double(i) / n, b = double(i + 1) / n, m = (a + b) / 2, ch = lerpd(w0.rootChord, w0.tipChord, m), y = m * half, cd = std::cos(w0.dihedral), sd = std::sin(w0.dihedral); auto cover = [&](double f, double t) { return clampd((std::min(b, t) - std::max(a, f)) / (b - a), 0, 1); };
      Section s{Section::Wing, side, i, {w0.x, side * y * cd, w0.z - y * sd}, {0, side * sd, cd}, ch * half / n, ch, half / n / 2, lerpd(w0.incRoot, w0.incTip, m), &data.wing.foil}; s.ail = cover(w0.ailFrom, w0.ailTo); s.flap = cover(w0.flapFrom, w0.flapTo); s.slat = cover(data.type.slatFrom, data.type.slatTo); s.wash = clampd((1.75 - a * half) / (half / n), 0, 1) * 0.55; sec.push_back(s); }
    double sum = 0; for (int i = 0; i < n; i++) sum += sec[i].area; for (auto &s : sec) s.area *= w0.area / 2 / sum;
    const auto &h = data.htail; for (int side : {-1, 1}) for (int i = 0; i < 2; i++) { Section s{Section::HTail, side, i, {h.x, side * h.span / 2 * (i + 0.5) / 2, h.z}, {0, 0, 1}, h.area / 4 * (i ? 0.88 : 1.12), h.area / h.span, h.span / 8, h.inc, &data.htail.foil}; s.wash = i ? 0.35 : 0.9; sec.push_back(s); }
    const auto &v = data.vtail; for (int i = 0; i < 2; i++) { Section s{Section::VTail, 0, i, {v.x, 0, v.z - (i - 0.5) * v.span / 2}, {0, 1, 0}, v.area * (i ? 0.42 : 0.58), v.area / v.span, v.span / 4, v.inc, &data.vtail.foil}; s.wash = i ? 0.4 : 0.85; sec.push_back(s); }
  }
  double engine(double dt, double V, double Mach) {
    const auto &E = data.engine; const double intake = air.p + E.ram * duct * impactP(air.p, Mach), rr = rpm / data.type.ratedRpm, want = ctl.throttle <= 0 ? 9 : (ctl.wep ? E.wepMap : lerpd(12, E.milMap, ctl.throttle));
    struct Gp { double map, hp; }; auto gp = [&](const Blower &b) { Gp g; g.map = std::max(8.0, std::min(want, std::max(28 * intake / 101325, E.wepMap * intake / b.pCrit * std::pow(rr, 1.6)))); g.hp = b.k * (g.map - b.m0) * (data.type.coupled ? 1 - data.type.drop * clampd((101325 - intake) / (101325 - b.pCrit), 0, 1) : 1) * (1 - E.altLoss * clampd((intake - b.pCrit) / 30000, 0, 1)) * rr; if (data.type.coupled) g.hp = g.hp * db.power(ctl.wep, g.map) - 30 * std::max(0.0, 24 - g.map) * rr; /* nearly closed, the blower eats most of it (e) */ return g; };
    const Gp lo = gp(E.low), hi = gp(E.high); if (data.type.coupled) blower = 0; else if (!blower && hi.hp > lo.hp + E.switchUpHp && el.bus > 17) blower = 1; else if (blower && (lo.hp > hi.hp || el.bus < 14)) blower = 0; /* a solenoid shifts the blower: no current, no high gear */ const Gp g = blower ? hi : lo;
    double hp = g.hp - E.frictionHp * (1 - clampd((g.map - 9) / 12, 0, 1)) * (0.3 + rr * rr); const double all = cylinders(dt, g.map); const int plugs = !!(ctl.sw & MAGL) + !!(ctl.sw & MAGR); if (hp > 0) hp *= std::max(0.0, all) * (plugs == 1 ? 0.93 : 1) * ((ctl.sw & MIXRICH) ? 0.97 : 1);
    // ---- the shaft: what the engine gives, the starter adds, the oil holds back and the propeller takes
    const auto &P = data.prop; double kick; mot.step({dt, rpm, sys.coolT, sys.fuelP, el.bus, sys.feed(), ctl.sw, fuelTotal() > 0, dmg.engineDead}, kick); if (kick > 0) { const double w0 = rpm * 2 * PI / 60; rpm = std::sqrt(w0 * w0 + 2 * kick / data.type.inertia) * 60 / (2 * PI); }
    const double om = rpm * 2 * PI / 60, slow = 700 * 2 * PI / 60, drag = E.frictionHp * HP * (0.3 + rr * rr) / std::max(om, slow) * (1 + 1.2 * std::exp(-std::max(0.0, sys.oilT) / 25)) + (dmg.engineDead ? 1500 : 0), run = hp * HP / std::max(om, 25.0) + clampd((E.idleRpm - rpm) * 4, 0, 420);
    double tq = mot.lit * run; if (mot.lit < 1) { const double hold = (1 - mot.lit) * drag; tq -= om > 0.4 ? hold : 0; }
    el.starterA = 0; if (data.type.coupled) { // flywheel starter: ground crew turn the crank for five seconds, then the wheel is let in and gives its energy to the engine (type: engine card 9-605; figures (e))
      if (!(ctl.sw & CRANK)) { wheelIn = false; wheelJ = std::max(0.0, wheelJ - 1500 * dt); } else if (!wheelIn) { wheelJ = std::min(34e3, wheelJ + 6800 * dt); wheelIn = wheelJ >= 34e3; } else if (rpm < 400) { const double st = 1500 * std::min(1.0, wheelJ / 9e3) * std::max(0.0, 1 - rpm / 260); tq += st; if (om <= 0.4) tq -= std::min(tq, drag * 0.9); wheelJ -= st * std::max(om, 3.0) * dt; if (wheelJ < 300) { wheelJ = 0; wheelIn = false; } } }
    else if ((ctl.sw & CRANK) && el.bus > 9 && rpm < 600) { const double v = el.bus / 22, st = 900 * v * std::max(0.0, 1 - rpm / (125 * v)); el.starterA = 45 + 340 * st / 900; tq += st; if (om <= 0.4) tq -= std::min(tq, drag * 0.9); }
    mot.shaft = tq; hp = tq * om / HP; const double n = std::max(rpm, 1.0) * E.gear / 60, J = V / (n * P.diameter), D5 = std::pow(P.diameter, 5);
    if (mot.beta < 0) { mot.was = rpm; mot.beta = Motor::angleFor(rpm > 300 ? hp * HP / (air.rho * n * n * n * D5 * data.type.bite) : 0, J); }
    mot.govern(dt, rpm, data.type.lever ? (ctl.wep ? E.maxRpm : lerpd(1600, data.type.cruiseRpm, clampd(ctl.throttle * 1.4, 0, 1))) : clampd(ctl.rpm, 1200, E.maxRpm), sys.oilP); const double take = Motor::cp(mot.beta, J) * data.type.bite * air.rho * n * n * D5 / (2 * PI) * E.gear; double dw = (tq - take) / data.type.inertia; if (om <= 0.4 && dw < drag / data.type.inertia && el.starterA == 0 && !wheelIn && mot.lit < 0.05) dw = -om / dt; /* standing still: compression holds it */
    rpm = clampd(rpm + dw * dt * 60 / (2 * PI), 0, 4200); if (rpm > 3400 && breakable) sys.bearing = std::max(0.0, sys.bearing - (rpm - 3400) / 400 * 0.03 * dt); /* 3,240 is the limit in a dive */
    if (burnFuel && !dmg.engineDead && mot.lit > 0.5) { double f = (data.type.coupled ? std::max(hp, 50.0) * Db605::LPERHP * 0.74 : std::max(hp, 60.0) * 0.62 * LB) / 3600 * dt; int t = fuel[0] >= fuel[1] ? 0 : 1; f = std::min(f, fuel[t]); fuel[t] -= f; mass -= f; if (sys.fuelHole > 0) { const double l = std::min(fuel[t], std::max(0.0, 0.36 - sys.fuelFlow) * 0.72 * dt); fuel[t] -= l; mass -= l; } }
    const double still = 29.92 * air.p / 101325; out.map = lerpd(still, g.map, dmg.engineDead ? 0 : clampd(rpm / 550, 0, 1)); out.hp = hp; return take * om / HP; // the propeller pulls with what it takes, not with what the engine gives
  }
  double propeller(double hp, double V, double dens) {
    const auto &P = data.prop; const double n = rpm * data.engine.gear / 60, tip = std::hypot(PI * n * P.diameter, V) / air.a, eff = P.profile * (1 - P.tipLoss * std::pow(std::max(0.0, tip - P.tipM0), 1.5)) * (data.type.slow > 0 ? 1 - data.type.slow * clampd((1.7 - V / std::max(1.0, n * P.diameter)) / 1.0, 0, 1) : 1), A = PI * P.diameter * P.diameter / 4; double T = 0, vi = 0;
    if (hp > 0) { const double pw = hp * HP * eff, k = 2 * dens * A; vi = std::cbrt(pw / k); if (V > 5) vi = std::min(vi, pw / (k * V * V)); for (int i = 0; i < 12; i++) { const double a = V + vi, d = (k * vi * a * a - pw) / (k * (a * a + 2 * vi * a)); vi -= d; if (std::fabs(d) < 1e-5) break; } T = k * vi * (V + vi); const double ts = data.type.thrustTop * std::pow(dens / 1.225, 0.4); T /= std::pow(1 + std::pow(T / ts, 6), 1.0 / 6); }
    else T = 1.25 * hp * HP / std::max(V, 25.0);
    out.thrust = T; out.vi = vi; out.propEff = hp > 1 ? T * V / (hp * HP) : 0; return T;
  }
  double surface(Section &s, double u, double wd, double delta, double dClmax, double extraCd, double aInd, double Mach, double dt) {
    const Foil &f = *s.foil; const double beta = std::sqrt(std::max(0.40, 1 - Mach * Mach)), flow = std::atan2(wd, u) - aInd, al = flow + s.inc, slope = f.a0 / beta, slatUp = s.slat > 0 ? s.slat * data.type.slatLift * (s.open += (clampd((al - data.type.slatOut) / 0.035, 0, 1) - s.open) * std::min(1.0, dt * 9)) : 0, lin = slope * (al - f.alpha0 + delta), mf = 1 - 0.42 * clampd((Mach - 0.28) / 0.42, 0, 1), rough = 1 - s.skin;
    const double amax = (f.clmax * mf * (s.side < 0 ? f.leftStall : 1) * (1 - 0.45 * rough) + dClmax + slatUp) / slope + f.alpha0 - delta, amin = (f.clmin * mf + std::min(0.0, delta) * 1.2) / slope + f.alpha0 - std::max(0.0, delta), x = std::max(al - amax, amin - al) / f.soft, want = 1 / (1 + std::exp(clampd(x * 1.6, -30, 30)));
    s.att += (want - s.att) * std::min(1.0, dt * (want < s.att ? 16 : 9)); const double at = s.att, s2 = std::sin(2 * al), s1 = std::sin(al);
    const double cl = (at * clampd(lin, -3, 3) + (1 - at) * (1.25 * s2 * (1 - 0.25 * s1 * s1) + delta * 0.5)) * (1 - 0.55 * rough), cd = f.cd0 + f.k * (cl - f.clD) * (cl - f.clD) * at + (1 - at) * (0.02 + 1.75 * s1 * s1) + extraCd + waveDrag(Mach) + 0.05 * rough, cm = f.cm0 - (1 - at) * 0.36 * s1 - delta * 0.55 * at;
    const double qa = 0.5 * air.rho * (u * u + wd * wd) * s.area, L = qa * cl, D = qa * cd, c = std::cos(flow), sn = std::sin(flow), fd = -L * c - D * sn; push({L * sn - D * c, fd * s.down.y, fd * s.down.z}, s.r); const double m = qa * cm * s.chord; s.mom = m / std::max(0.1, 2 * s.halfSpan); M.y += m * s.down.z; M.z -= m * s.down.y; s.cl = cl; s.alpha = al; s.lift = L; return L;
  }
  // How hard the cylinders still pull compared with sound ones. In detail they are followed by crank angle; otherwise their state is averaged.
  double cylinders(double dt, double map) {
    double w = 0; bool whole = true; for (auto &c : sys.cyl) { const double v = c.worth(); w += v / 12; whole &= v > 0.999; } const double fd = sys.feed(); whole &= fd >= 0.999;
    if (sys.detail) { sys.core.step(dt, rpm, map * 3386.39, sys.airT[3], air.p, sys.headT + 250, fd, sys.cyl, !sys.dead && fuelTotal() > 0); sys.ratio = whole ? 1 : sys.core.ratio; }
    else sys.ratio = whole ? 1 : (w * (fd < 0.25 ? 0 : fd) - 0.13) / 0.87;
    return sys.ratio * sys.charge * sys.blow * (0.6 + 0.4 * clampd(sys.bearing * 2, 0, 1)); }
  // The airframe feels its loads 120 times a second; what gives way comes off.
  void structure(double qbar) {
    const int n = data.wing.sections; const double dt = 1.0 / 120; if (tick & 1) { frame.offs = 0; frame.worst *= 0.97; }
    if (tick & 1) for (int s = 0; s < 2; s++) { double L[Airframe::WB], m[Airframe::WB]; for (int b = 0; b < Airframe::WB; b++) { const double y = (frame.rib(b) + frame.rib(b + 1)) / 2; const Section &c = sec[s * n + std::min(n - 1, int(y / (data.wing.span / 2) * n))]; L[b] = c.gone ? 0 : c.lift / (2 * c.halfSpan); m[b] = c.gone ? 0 : c.mom; }
      // the strips above know nothing of the air that slips round the tip. Schrenk (NACA TM 948): the real load lies halfway between the strips and an ellipse
      { double all = 0; bool whole = true; for (int i = 0; i < n; i++) whole = whole && !sec[s * n + i].gone; for (int b = 0; b < Airframe::WB; b++) all += L[b] * (frame.rib(b + 1) - frame.rib(b)); if (whole) for (int b = 0; b < Airframe::WB; b++) { const double y = (frame.rib(b) + frame.rib(b + 1)) / 2 / frame.half(); L[b] = 0.5 * L[b] + 0.5 * all / frame.half() * 4 / PI * std::sqrt(1 - y * y); } }
      frame.stepWing(s, dt, L, m, fuel[s], 100, out.gLoad); if (frame.collapse[s] >= 0) { const int at = std::min(n - 1, int(frame.rib(frame.collapse[s]) / (data.wing.span / 2) * n + 0.15)); if (!sec[s * n + at].gone) breakOff(Section::Wing, s ? 1 : -1, at); }
      for (int i = 0; i < n; i++) { Section &c = sec[s * n + i]; if (c.gone) continue; double on = 1, cap = 1; for (int b = 0; b < Airframe::WB; b++) if (frame.rib(b) < (i + 1) * data.wing.span / 2 / n - 0.01 && frame.rib(b + 1) > i * data.wing.span / 2 / n + 0.01) { on = std::min(on, frame.skinArea[s][b]); cap = std::min(cap, frame.wingLeft(s, b)); } c.skin = std::min(c.skin, 0.15 + 0.85 * on); c.spar = cap; } }
    if (tick & 1 && !torn) { frame.stepMount(dt, out.gLoad, out.gSide, turning, gyro); if (frame.engineOff) { torn = true; mass -= GONE; rpm = 0; sys.dead = true; sys.fuelHole += 40 * HOLE50; sys.coolHole += 200 * HOLE50; sys.oilLineHole += 100 * HOLE50; lost.push_back({3, 0, 0}); } }
    if (tick & 1) { double fz = 0, fy = 0, mx = 0; for (auto &c : sec) { if (c.gone) continue; if (c.kind == Section::HTail) { fz += c.lift; mx += c.lift * c.r.y; } else if (c.kind == Section::VTail) { fy += c.lift; mx += c.lift * 0.9; } } frame.stepBody(dt, fz, fy, mx, out.gLoad, out.gSide);
      if (frame.tail) { breakOff(Section::HTail, -1, 0); breakOff(Section::HTail, 1, 0); breakOff(Section::VTail, 1, 0); } for (int i = 0; i < frame.offs; i++) { const auto &o = frame.off[i]; if (!sec[o.side * n + std::min(n - 1, int(frame.rib(o.bay) / (data.wing.span / 2) * n))].gone) peeled.push_back(o); } }
    if (tick & 1) for (int s = 0; s < 3; s++) { // the tail. A stalled wing shakes it: peaks of 0.376 times pressure and area on the whole tailplane (NACA TN 1719)
      const Section *in = nullptr, *tip = nullptr; for (auto &c : sec) if (c.kind == (s < 2 ? Section::HTail : Section::VTail) && (s == 2 || (c.side > 0) == (s == 1))) (c.index ? tip : in) = &c; if (in->gone) continue;
      if (s == 0) shake[3] += (rng.n() * 1.6 - shake[3]) * 0.45; shake[s] += (rng.n() * 1.6 - shake[s]) * 0.45; const double sh = out.buffet * qbar * 0.125 * (s < 2 ? 0.8 * shake[3] + 0.6 * shake[s] : 0.5 * shake[s]); const int B = Airframe::bays(s); double L[8]; for (int b = 0; b < B; b++) { const double st = (frame.tailRib(s, b) + frame.tailRib(s, b + 1)) / 2; const Section &c = b < B / 2 ? *in : *tip; L[b] = (c.gone ? 0 : c.lift / (2 * c.halfSpan)) + sh * frame.tailChord(s, st); }
      frame.stepTail(s, dt, L, qbar, s < 2 ? defl[1] * (defl[1] > 0 ? data.ctl.elevUp : data.ctl.elevDown) : defl[2] * data.ctl.rudder); if (frame.tailOff[s] >= 0) { const int at = frame.tailOff[s] < B / 2 ? 0 : 1; if (!(at ? tip : in)->gone) breakOff(s < 2 ? Section::HTail : Section::VTail, s == 1 ? 1 : -1, at); } }
    if (out.ias > data.vne * 1.16 && rng.u() < (out.ias / data.vne - 1.16) * 0.05) breakOff(rng.u() < 0.6 ? Section::HTail : Section::Wing, rng.u() < 0.5 ? -1 : 1, 0); (void)qbar;
  }
  // the simple figures that the computer pilots, messages and older tests read
public:
  void gauges() { coolantT = sys.coolT; oilT = sys.oilT; dmg.engine = std::min(sys.health(), 1.0) * sys.blow; if (sys.dead) { dmg.engine = 0; dmg.engineDead = true; } dmg.coolant = sys.coolLevel(); dmg.oil = sys.oilLevel(); dmg.coolantLeak = sys.coolHole > 0 || sys.steam > 0.05 ? 1 : 0; dmg.oilLeak = sys.oilLineHole + sys.oilTankHole > 0 ? 1 : 0; }
private:
  // Fluids, heat, leaks and fire. Normal coolant 100-110 C, limit 121 C; oil 70-80 C, limit 90 C.
  void systems(double dt) {
    if (tick % 4 == 0) { el.step(dt * 4, ctl.sw, rpm, (sys.flapMoves ? 5 : 0) + (ctl.fire ? 12 : 0)); Plant::In q{rpm, out.hp, out.map * 3386.39, out.rho, out.V, air.T, air.p, out.gLoad, fuelTotal(), blower == 1, onGround, !dmg.engineDead && fuelTotal() > 0 && mot.lit > 0.3, ctl.sw, el.bus}; if (data.type.coupled) db.step(dt * 4, q, sys, ctl.wep); else sys.step(dt * 4, q); gauges(); }
    for (int i = 0; i < 2; i++) dmg.fuelLeak[i] += (dmg.seal[i] - dmg.fuelLeak[i]) * std::min(1.0, dt / 5); // self-sealing rubber swells shut in a few seconds; both are counted in clean bullet holes
    for (int i = 0; i < 2; i++) if (dmg.fuelLeak[i] > 0 && fuel[i] > 0) { const double lv = fuel[i] / (data.fuel / 2), l = std::min(fuel[i], 0.72 * jet(dmg.fuelLeak[i] * HOLE50, 720 * G0 * 0.30 * lv * std::max(0.1, out.gLoad) + 700, 720) * dt); fuel[i] -= l; mass -= l; }
    if (dmg.fire > 0) { dmg.fire = std::min(1.0, dmg.fire + dt * 0.05); for (int w = 0; w < 2; w++) for (int b = 0; b < 4; b++) for (int k = 0; k < 2; k++) frame.hurt(Airframe::wing(w, b, k), dt * 0.010 * dmg.fire); /* fire eats the spar */ if (out.V > 185 && rng.u() < dt * 0.10) dmg.fire = 0; else if (fuelTotal() > 5 && rng.u() < dt * 0.014 * dmg.fire) crashed = Crash::Exploded; }
    if (dmg.pilot < 0) dmg.pilot = 0;
  }
  V3 gustStep(double dt, double agl, double V) { const double L = std::min(530.0, 60 + agl), sg = wx.turbulence * std::exp(-agl / 2500), k = std::min(1.0, dt * std::max(V, 20.0) / L), n = std::sqrt(2 * k) * sg; gust.x += -gust.x * k + n * rng.n(); gust.y += -gust.y * k + n * rng.n(); gust.z += -gust.z * k + n * 0.7 * rng.n(); return gust; }
  void contact(double h, double gh) {
    onGround = false; if (h - gh > 12) return; auto world = [&](const V3 &r) { return pos + R.out(r); };
    // each wheel hangs on a shock strut: air that is squeezed, and oil pressed through a small hole. The tyre is a spring of its own under it
    const double dt = 1.0 / 240; for (int i = 0; i < 3; i++) { const auto &g = data.wheels[i]; if (gear < 0.95 || frame.legOff[i]) { strut[i] = strutV[i] = 0; squash[i] = 0; continue; }
      const V3 r{g.x, g.y, g.z}, p = world(r); const double pen = p.z + ground(p.x, p.y); const V3 v = vel + R.out(w.cross(r)); if (v.z > 9 && pen > 0) { crashed = Crash::Hard; return; }
      const double kt = flat[i] ? g.k * 0.22 : g.k, m = g.tail ? 14 : 45; double N = 0; for (int q = 0; q < 2; q++) { const double h = dt / 2, s = strut[i], sv = strutV[i]; N = std::max(0.0, kt * (pen - s) + (pen > s ? 1500 * (v.z - sv) : 0)); const double air = g.air * std::pow(g.room / std::max(0.012, g.room - s), 1.2) + 2.5e6 * std::max(0.0, s - g.stroke), oil = (sv > 0 ? 1 : 3) * g.c * std::fabs(sv) + 1200; strutV[i] = (sv + h * (N - air) / m) / (1 + h * oil / m); strut[i] = s + strutV[i] * h; if (strut[i] < 0) strut[i] = strutV[i] = 0; }
      squash[i] = float(std::max(0.0, pen - strut[i])); if (N <= 0) { if (tick & 1) frame.stepLeg(i, 1.0 / 120, 0, 0, 0); continue; } onGround = true; const V3 r2{g.x, g.y, g.z - std::max(0.0, pen)};
      // tail wheel: 30 degrees of rudder turn it 6 (manual p.130). A roller on the elevator horn lets it swing free when the stick is well forward
      /* K-4: no steering. A lever on the left wall locks the wheel straight (handbook part 2, 11); our pilot does that himself above walking pace */ const bool lock = g.tail && data.type.coupled; const double free_ = lock && std::hypot(v.x, v.y) < 4 && ctl.throttle < 0.5 ? 1 : 0; const double held = lock ? 1 - free_ : g.tail ? 1 - clampd((-defl[1] - 0.45) / 0.25, 0, 1) : 1, steer = lock ? 0 : g.tail ? defl[2] * data.ctl.rudder / 5 * held : 0, side = g.y > 0 ? 1 - std::max(0.0, -ctl.skew) : 1 - std::max(0.0, ctl.skew); // skew: how much more one wheel brakes, right is positive
      const double hd = std::atan2(R.m[3], R.m[0]) - steer, ch = std::cos(hd), sh = std::sin(hd), vl = v.x * ch + v.y * sh, vs = -v.x * sh + v.y * ch, fl = -N * ((flat[i] ? 0.13 : 0.022) + (g.brake ? 0.42 * std::max(ctl.brake * side, ctl.toe[g.y > 0]) : 0)) * clampd(vl / 0.4, -1, 1);
      // a rolling tyre grips more the further it is turned from its path, up to about 9 degrees
      const double fs = -N * (g.tail ? 0.6 * (0.05 + 0.95 * held) : 0.75) * std::tanh(vs / std::max(0.5, 0.11 * std::fabs(vl))); push(R.in({fl * ch - fs * sh, fl * sh + fs * ch, -N}), r2);
      if (tick & 1 && breakable) { frame.stepLeg(i, 1.0 / 120, N, fs, fl); if (frame.legOff[i]) lost.push_back({4, i == 0 ? -1 : 1, i == 2 ? 1 : 0}); } }
    const bool fell = frame.legOff[0] || frame.legOff[1];
    for (const V3 &r : data.hard) { if (std::fabs(r.y) > 5 && sec[(r.y > 0 ? data.wing.sections : 0) + data.wing.sections - 1].gone) continue; const V3 p = world(r); const double g = ground(p.x, p.y); if (p.z + g > 0) { crashed = g <= 0.01 ? Crash::Sea : fell && gear > 0.9 ? Crash::Hard : r.x > 2 ? Crash::Nose : std::fabs(r.y) > 5 ? Crash::Wing : Crash::Ground; return; } }
  }
};
}
