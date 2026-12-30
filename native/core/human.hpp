// A human body: heart, blood, oxygen, consciousness, wounds and tiredness. It knows nothing about aircraft, so that the same body can
// later walk, run and take cover. Give it the load, the air and the work it does; it tells how well it sees, thinks and moves.
// Figures: 22 mmHg of blood pressure lost at the eyes per g and about 5 s of oxygen in the brain (FAA, Sustained Acceleration Exposure);
// the eye goes dark when the pressure falls to that inside it, about 20 mmHg; suits of 1944 gave 1.1 to 1.7 g (AAF Technical Report 5433);
// time of useful consciousness without oxygen: 20-30 min at 18,000 ft, 3-5 at 25,000, 1-2 at 30,000 (FAA, Hypoxia).
#pragma once
#include <algorithm>
#include <cmath>
namespace ww2 {
class Human {
  static double c01(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
  static double ramp(double a, double b, double x) { const double t = c01((x - a) / (b - a)); return t * t * (3 - 2 * t); }
public:
  enum Part { Head, Chest, Belly, ArmL, ArmR, LegL, LegR, PARTS };
  struct Env { double gz = 1, p = 101325, oxygen = 0.21, effort = 0, smoke = 0, fire = 0; bool suit = false, strains = false; }; // p in Pa; oxygen: share of the breathed air; effort 0..1 of full strength; smoke: carbon monoxide, share of deadly
  static constexpr double BLOOD = 5.2; // litres
  double wound[PARTS] = {}, bleed[PARTS] = {}; // 0..1; litres a minute at normal pressure
  double blood = BLOOD, reflex = 0, pool = 0, systolic = 120, eyes = 98, pulse = 72, breath = 14, sat = 0.98, co = 0, fresh = 1, breathHold = 1, strain = 0, reserve = 1, sight = 98, burn = 0, shock = 0, down = 0, daze = 0, starved = 0, beat = 0, over = 0;
  bool alive = true, tough = false; // tough: load and thin air do nothing (a setting for people who only want to fly)
  int faints = 0;

  // ---- what others ask
  bool awake() const { return alive && down <= 0 && reserve > 0; }
  double lost() const { return 1 - blood / BLOOD; }
  double pain() const { double s = 0; static const double W[PARTS] = {0.6, 0.9, 0.9, 0.5, 0.5, 0.6, 0.6}; for (int i = 0; i < PARTS; i++) s += wound[i] * W[i]; return c01(s + burn * 1.2); }
  double mind() const { return !awake() ? 0 : c01((1 - 0.75 * daze) * ramp(0.42, 0.93, sat * (1 - co)) * (0.25 + 0.75 * c01(reserve * 1.5)) * (1 - 0.3 * shock) * (1 - 0.6 * wound[Head])); } // how clearly he thinks
  double muscle() const { return c01(0.35 + 0.65 * fresh) * (1 - 0.45 * shock) * (1 - 0.6 * c01((lost() - 0.15) / 0.3)) * (0.4 + 0.6 * mind()) * (1 - 0.35 * wound[Chest] - 0.35 * wound[Belly]); }
  double hands() const { const double r = 1 - 0.95 * wound[ArmR], l = 1 - 0.95 * wound[ArmL]; return awake() ? muscle() * std::max({0.0, 0.75 * r + 0.25 * l, 0.7 * l}) : 0; } // on the stick: the right hand, and the left when needed
  double leg(bool right) const { return awake() ? muscle() * c01(1 - 0.95 * wound[right ? LegR : LegL]) : 0; }
  double grey() const { return awake() ? std::max(1 - ramp(28, 52, sight), 0.8 * (1 - ramp(0.62, 0.86, sat * (1 - co)))) : 1; } // colours fade and the edges go
  double dark() const { return awake() ? 1 - ramp(18, 34, sight) : 1; }
  double red() const { return c01((over - 132) / 45); }
  double hears() const { return awake() ? 1 - 0.75 * (1 - ramp(8, 26, sight)) : 0.0; }
  double health() const { return !alive ? 0 : std::max(0.06, 1 - std::max({wound[Head] / 0.9, wound[Chest] / 0.98, burn / 0.98, lost() / 0.5, 0.75 * pain()})); }

  // ---- what happens to him. hard: 0..1, one .50 bullet or splinter going through is about 1; luck: 0..1
  void hit(Part at, double hard, double luck = 0.5) { static const double DEEP[PARTS] = {1.0, 0.85, 0.75, 0.78, 0.78, 0.72, 0.72}, FLOW[PARTS] = {0.18, 1.50, 1.20, 0.40, 0.40, 0.85, 0.85}; const double d = c01(hard) * DEEP[at] * (0.7 + 0.6 * luck); wound[at] = c01(wound[at] + d); bleed[at] = std::max(bleed[at], FLOW[at] * wound[at] * wound[at] * (0.5 + luck)); shock = c01(shock + 0.5 * d); if (at == Head) { daze = c01(daze + d); if (d > 0.35) down = std::max(down, 40 * d); } if ((at == Chest || at == Belly) && d > 0.5) { daze = std::max(daze, c01(d)); shock = c01(shock + 0.3); down = std::max(down, 25 * (d - 0.4)); } /* the blow alone puts him out for a while */ if (wound[Head] >= 0.9 || wound[Chest] >= 0.98) alive = false; }
  // wounds as another computer reports them: never better than what we already know
  void atLeast(Part at, double deep) { if (deep > wound[at] + 0.08) { static const double FLOW[PARTS] = {0.18, 1.50, 1.20, 0.40, 0.40, 0.85, 0.85}; shock = c01(shock + 0.5 * (deep - wound[at])); if (at == Head) daze = c01(daze + deep - wound[at]); wound[at] = deep; bleed[at] = std::max(bleed[at], FLOW[at] * deep * deep); if (wound[Head] >= 0.9 || wound[Chest] >= 0.98) alive = false; } }
  // presses on a wound: done by himself when he has a hand free, or by a comrade
  void treat(double dt) { int w = 0; auto k = [](int i) { return i == Chest || i == Belly ? 0.15 : 1.0; }; for (int i = 1; i < PARTS; i++) if (bleed[i] * k(i) > bleed[w] * k(w)) w = i; bleed[w] *= std::exp(-dt / 12 * k(w)); } // pressing hardly helps for chest and belly

  void step(double dt, const Env &e) {
    if (!alive) { systolic += -systolic * dt / 4; eyes = systolic; pulse += -pulse * dt / 3; breath = 0; sight = 0; return; }
    const double gz = tough ? 1 : e.gz; const bool on = awake();
    // blood sinks into legs and belly under load; the suit squeezes it back
    pool += ((gz > 0 ? 0.13 * (gz - 1) * (e.suit ? 0.45 : 1) : -0.05) - pool) * dt / 4; const double volume = blood - pool, stroke = std::max(0.0, 1 - 1.9 * (1 - volume / BLOOD));
    // the pressure sensors in the neck let the heart beat faster and the vessels narrow, but that takes seconds. After a push they are slow to come back
    const double neck = systolic - 17 * gz, want = std::clamp((103 - neck) / 38 + 0.35 * shock + 0.25 * e.effort, -1.0, 1.0); reflex += (want - reflex) * dt / (want < reflex ? (want < 0 ? 1.5 : 5.0) : 5.5);
    // he tenses his muscles and holds his breath against the load, as he was taught. That tires
    const double asks = on && e.strains && gz > 3 ? c01((gz - 3) / 1.8) : 0; strain += (asks * c01(breathHold * 3) - strain) * dt / 0.7; breathHold = c01(breathHold + (asks > 0 ? -strain / 38 : 1.0 / 60) * dt);
    const double up = std::max(0.0, reflex), dn = std::max(0.0, -reflex), base = std::min(stroke * (1 + 0.9 * up) * (1 + 0.7 * up), 1 + 0.13 * up) * (1 - 0.30 * dn);
    systolic += (120 * base + 27 * strain + (e.suit ? 27 * c01((gz - 1.8) / 2.2) : 0) - systolic) * dt / 0.8; systolic = std::max(0.0, systolic); eyes = std::max(-40.0, systolic - 22 * gz);
    pulse += (72 * (1 + 0.95 * up - 0.35 * dn) * (1 + 0.25 * e.effort + 0.2 * (1 - sat) * 2) - pulse) * dt / 3; pulse = std::min(pulse, 190.0); beat += pulse / 60 * dt;
    // breath: what the lungs give the blood. Thin air makes him breathe harder, which helps a little
    const double hard = c01((0.97 - sat) * 4), pco2 = 40 - 20 * hard, pa = std::max(4.0, e.oxygen * (e.p / 133.322 - 47) - pco2 / (0.85 + 0.15 * e.oxygen)), a = std::max(2.0, (pa - 3) * (1 + 0.18 * hard)), dis = 1 / (23400 / (a * a * a + 150 * a) + 1), lung = c01(1 - 0.5 * wound[Chest]);
    breath += (14 + 14 * hard + 12 * e.effort + 8 * shock + 60 * co * (co < 0.2) - breath) * dt / 5; if (!tough) sat += (std::min(dis, 0.985) * (0.5 + 0.5 * lung) - sat) * dt / (dis < sat ? 110 : 12); co = c01(co + (e.smoke * 0.012 - co / 9000) * dt);
    // eyes and brain live on what arrives: pressure times oxygen
    sight += (eyes - sight) * dt / 1.6; over += (std::max(0.0, eyes) - over) * dt / 1.2; const double flow = c01((eyes + 8) / 48), gets = flow * sat * (1 - co) / 0.97; if (gets < 0.56) reserve -= (0.56 - gets) / 0.56 / 5.2 * dt; else reserve += dt / 4 * (gets - 0.5) * 2; reserve = std::clamp(reserve, -0.6, 1.0);
    if (reserve <= 0) { if (down <= 0) faints++; down = std::max(down, 11.0); daze = 1; } else if (down > 0) down -= dt; if (down <= 0) daze = std::max(wound[Head] * 0.7, daze - dt / 14);
    starved = gets < 0.22 ? starved + dt : std::max(0.0, starved - dt); if (starved > 240) alive = false;
    // wounds bleed with the pressure; small ones close, and he presses on the worst when he can
    double out = 0; for (int i = 0; i < PARTS; i++) { if (bleed[i] <= 0) continue; out += bleed[i] * systolic / 120; bleed[i] *= std::exp(-dt * (wound[i] < 0.55 ? 1.0 / 240 : 1.0 / 1500)); } blood -= out / 60 * dt; if (on && gz < 2.5 && gz > 0 && e.effort < 0.5 && out > 0.02) treat(dt * 0.12);
    if (lost() > 0.50) alive = false; shock += (c01(0.6 * pain() + 1.5 * std::max(0.0, lost() - 0.15)) - shock) * dt / 60;
    burn = c01(burn + e.fire * 0.012 * dt); if (burn >= 0.98) alive = false;
    // arms tire when they pull hard and recover when they rest (after Liu, Brown and Yue, 2002)
    fresh = c01(fresh + ((1 - fresh) * 0.03 - fresh * e.effort * e.effort * 0.022) * dt);
  }
};
} // namespace ww2
