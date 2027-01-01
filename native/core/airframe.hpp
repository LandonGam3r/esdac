// Stress in the airframe, element by element: spar caps, webs, skin strips and rivet rows of the wing, and longerons,
// skin panels and rivet rows of the fuselage. The loads are the ones the aircraft feels at that moment. When an element
// gives way its neighbours carry the load in the next step, so damage spreads (or stops) by itself.
// Layout: manual AN 01-60JE-2. Ribs, spar webs and rivets of the wing: factory drawings NAA 102-14001 (covered wing), 102-14004
// (front spar) and 102-14005 (rear spar) of the P-51B, whose main structure the D kept. Total strength: real P-51D wings broke at
// 89,600 lb (NACA TM 1397); the caps are worked back from that. Tail: ribs from the parts catalogue AN 01-60JE-4 (figure 6), strength from NACA TN 1719. Skins inboard of station 135.5 and the fuselage: estimates (e).
#pragma once
#include "vec.hpp"
#include "bf109k4_frame.hpp"
namespace ww2 {
struct Airframe {
  int type = 0; // whose structure: 0 P-51D, 1 Bf 109 K-4 (bf109k4_frame.hpp). The elements have the same meaning in both
  static constexpr int WB = 18, WE = 18, FB = 12, FE = 12, T0 = 2 * WB * WE + FB * FE, HB = 8, VB = 6, TE = 15, H0 = T0 + (2 * HB + VB) * TE, M0 = H0 + 8, G0E = M0 + 14, N = G0E + 15; static constexpr double INCH = 0.0254, HALF = 217.2 * INCH;
  double half() const { return type ? k4::HALF : HALF; }
  double rib(int i) const { if (type) return k4::RIB[i]; static const double S[WB + 1] = {0, 27, 38.5, 50, 61.5, 75, 85.5, 93.5, 100.5, 108.8125, 117.125, 125.5, 135.5, 145.5, 155.5, 166.5, 178.5, 190.4375, 217.2}; return S[i] * INCH; }
  double frame(int i) const { if (type) return k4::FRAME[i]; static const double S[FB + 1] = {80.75, 89.75, 104, 133, 150, 168, 184, 200, 216, 232, 248, 282, 317}; return S[i]; }
  double station(double x) const { return type ? k4::FIREWALL - x : 99 - (x - 0.09) / 0.0254; } // from the body axes to the measure that frame() uses
  // fuselage stations in inches: parts catalogue figure 10, up to the joint with the rear section at 248
  // wing elements: 0 1 main caps (upper, lower), 2 3 rear caps, 4 main web, 5 rear web, 6-8 upper skin (nose, middle, aft), 9-11 lower skin, 12-14 upper rivet rows (main spar, stringer, rear spar), 15-17 lower rows
  // fuselage elements: 0-3 longerons (upper left, upper right, lower left, lower right), 4-7 skin (top, right, bottom, left), 8-11 rivet rows along the longerons
  float left[N], load[N]; // strength left (1 = whole) and stress as a share of what a whole element can bear
  double fus[FB + 1][3] = {}; // bending up, bending sideways, twist at each frame
  struct Off { int side, bay, strip; }; Off off[8]; int offs = 0; int collapse[2] = {-1, -1}; bool tail = false; int tailOff[3] = {-1, -1, -1}; double hold[2] = {1, 1}; bool engineOff = false; double ctl[3][2] = {{1, 1}, {1, 1}, {1, 1}}; double worst = 0; int worstAt = 0;
  Airframe() { reset(); }
  void reset() { for (int i = 0; i < N; i++) { left[i] = 1; load[i] = 0; } offs = 0; collapse[0] = collapse[1] = -1; tail = engineOff = false; for (bool &l : legOff) l = false; hold[0] = hold[1] = 1; for (int s = 0; s < 3; s++) { tailOff[s] = -1; ctl[s][0] = ctl[s][1] = 1; } for (auto &s : skinArea) for (auto &b : s) b = 1; }
  static int wing(int s, int b, int k) { return (s * WB + b) * WE + k; } static int body(int b, int k) { return 2 * WB * WE + b * FE + k; }
  int bayAt(double y) const { y = std::fabs(y); for (int i = 0; i < WB; i++) if (y < rib(i + 1)) return i; return WB - 1; }
  int frameAt(double fs) const { for (int i = 0; i < FB; i++) if (fs < frame(i + 1)) return i; return FB - 1; }
  double edge(int i) const { static const double P[3] = {0.25, 0.43, 0.61}, K[3] = {k4::SPAR, 0.60, k4::AUX}; return (type ? K : P)[i]; } // where the strips of skin meet, as share of the chord
  int strip(double c) const { return c < edge(0) ? 0 : c < edge(1) ? 1 : 2; }
  double skinArea[2][WB]; // share of the outer skin still on, for the airflow
  // a bullet through the wing surface: a hole in the strip, and torn rivets when it passes close to a row
  void holeWing(int s, double y, double c, bool upper, double k) { const int b = bayAt(y), st = strip(c), o = upper ? 0 : 3; if (c > edge(2)) return; const double ch = chord(y), w = (type ? (st == 0 ? 0.45 : 0.145) : st == 0 ? 0.25 : 0.18) * ch; hurt(wing(s, b, 6 + o + st), 0.040 * k / w); const double R[3] = {edge(0), edge(1), edge(2)}; for (int r = 0; r < 3; r++) if (std::fabs(c - R[r]) * ch < 0.045) hurt(wing(s, b, 12 + o + r), 0.06 * k / (rib(b + 1) - rib(b))); }
  void holeBody(double fs, double y, double z, double k) { const int b = frameAt(fs), p = std::fabs(z) > std::fabs(y) * 1.2 ? (z < 0 ? 0 : 2) : (y > 0 ? 1 : 3); hurt(body(b, 4 + p), 0.055 * k); static const int Q[4][2] = {{0, 1}, {1, 3}, {2, 3}, {0, 2}}; const double edge = std::fabs(std::fabs(z) - std::fabs(y) * 1.2); if (edge < 0.06) hurt(body(b, 8 + Q[p][z > 0 ? 1 : 0]), 0.10 * k); }
  void hurt(int i, double k) { left[i] = std::max(0.0f, left[i] - float(k)); }
  double chord(double y) const { if (type) return k4::ROOT + (k4::TIP - k4::ROOT) * std::fabs(y) / k4::HALF; return 2.642 + (1.256 - 2.642) * std::fabs(y) / HALF; }
  // how lift lies along the span: halfway between the chord and an ellipse of the same area (Schrenk, NACA TM 948), here in metres of chord
  double spread(double y) const { if (type) { const double e = std::min(1.0, std::fabs(y) / k4::HALF); return 0.5 * chord(y) + 0.5 * (k4::ROOT + k4::TIP) / 2 * 4 / PI * std::sqrt(1 - e * e); } const double e = std::min(1.0, std::fabs(y) / HALF); return 0.5 * chord(y) + 0.5 * (2.642 + 1.256) / 2 * 4 / PI * std::sqrt(1 - e * e); }
  double depth(double y) const { if (type) { const double e = std::fabs(y) / k4::HALF; return (0.142 + (0.1135 - 0.142) * e) * chord(y) * 0.95; } const double e = std::fabs(y) / HALF; return (0.1668 + (0.114 - 0.1668) * e) * chord(y) * 0.95; } // at the main spar: 16.48 in at the centreline (102-14004)
  // rivets that hold the skin, as shear strength in N for each 19 mm: 3/16 in inboard of station 75, 1/8 in outboard, counted on 102-14001
  double rivets(int b, int row) const { if (type) return row == 1 ? 2900 : rib(b) < 2.6 ? 5200 : 2900; /* (e) */ const bool in = rib(b) < 74 * INCH; return row == 0 ? (in ? 7440 : rib(b) < 135 * INCH ? 3452 : 2500) : row == 2 ? (in ? 5660 : 3452) : 3452; }

  // lift, pitching moment per metre of span at each bay (upwards positive), g: load factor along the body's up axis
  void stepWing(int s, double dt, const double *lift, const double *mom, double fuel, double ammo, double g) {
    double V = 0, M = 0, T = 0; collapse[s] = -1; for (int b = WB - 1; b >= 0; b--) {
      const double y0 = rib(b), y1 = rib(b + 1), dy = y1 - y0, ym = (y0 + y1) / 2, c = chord(ym), h = depth(ym), hr = h * (type ? 0.52 : 0.72); // weight carried by this bay pulls the other way
      double w = type ? k4::weigh(y0, y1, c) : 470 * (c / 2.642) * dy / (HALF * 0.74); auto put = [&](double kg, double a, double z) { w += kg * std::max(0.0, std::min(y1, z * INCH) - std::max(y0, a * INCH)) / ((z - a) * INCH); }; if (!type) { put(fuel, 13, 72); put(ammo + 95, 77, 128); put(215, 44, 75); }
      const double L = lift[b] * dy - w * G0 * g; M += V * dy + L * dy / 2; V += L; T += (lift[b] * (type ? 0.17 : 0.10) * c + mom[b]) * dy;
      float *e = &left[wing(s, b, 0)], *r = &load[wing(s, b, 0)]; const Size &z = size(b, *this);
      // bending: caps and skin strips share it by area and height, about their common middle
      const double zz[10] = {h / 2, -h / 2, hr / 2, -hr / 2, h * 0.42, h * 0.47, h * 0.40, -h * 0.42, -h * 0.47, -h * 0.40}; const int id[10] = {0, 1, 2, 3, 6, 7, 8, 9, 10, 11}; const bool up = M >= 0; double A[10], S = 0, Q = 0, I = 0; for (int k = 0; k < 10; k++) { const bool top = zz[k] > 0, squeezed = top == up; const double a = k < 2 ? z.cap : k < 4 ? z.cap2 : z.skin[(k - 4) % 3] * (squeezed ? 0.55 : 0.85); A[k] = a * std::max(0.002, double(e[id[k]])); S += A[k]; Q += A[k] * zz[k]; } const double mid = Q / S; for (int k = 0; k < 10; k++) I += A[k] * (zz[k] - mid) * (zz[k] - mid);
      double big = 0; for (int k = 0; k < 10; k++) { const bool top = zz[k] > 0, squeezed = top == up; const double sg = std::fabs(M * (zz[k] - mid) / I), can = (k < 4 ? (squeezed ? 393e6 : 427e6) : (squeezed ? 378e6 : 410e6)); r[id[k]] = float(sg / can); if (k < 2) big = std::max(big, sg / can); }
      // shear in the two webs, twist round the two cells of the box
      const double cw = h * z.web * std::max(0.02, double(e[4])), cr = hr * z.web2 * std::max(0.02, double(e[5])), q1 = std::fabs(V) * cw / (cw + cr) / h, q2 = std::fabs(V) * cr / (cw + cr) / hr; const double sk[2] = {std::min(e[6], e[9]), std::min(std::min(e[7], e[8]), std::min(e[10], e[11]))}, A1 = (type ? k4::SPAR : 0.25) * c * h * 0.72, A2 = (type ? k4::AUX - k4::SPAR : 0.36) * c * h * 0.88, k1 = A1 * A1 * (sk[0] > 0.12 ? sk[0] : 0), k2 = A2 * A2 * (sk[1] > 0.12 ? sk[1] : 0), K = k1 + k2, qt1 = K > 0 ? std::fabs(T) * k1 / K / (2 * A1) : 0, qt2 = K > 0 ? std::fabs(T) * k2 / K / (2 * A2) : 0, open = K > 0 ? 0 : std::fabs(T) / (h * 0.36 * c);
      r[4] = float((q1 + std::fabs(qt1 - qt2) + open) / (z.web * std::max(0.05, double(e[4])) * 255e6)); r[5] = float((q2 + qt2 + open) / (z.web2 * std::max(0.05, double(e[5])) * 255e6));
      for (int k = 0; k < 6; k++) { const double q = k % 3 ? qt2 : qt1, t = z.t * std::max(0.04, double(e[6 + k])); r[6 + k] = float(std::hypot(double(r[6 + k]), q / (t * 230e6))); }
      // rivet rows: shear flow along them, and the suction on the skin trying to lift it off. 
      const double suck = std::max(0.0, lift[b] / c), pt = 0.019, wide = (type ? 0.145 : 0.18) * c; for (int k = 0; k < 6; k++) { const bool top = k < 3; const int j = k % 3; const double shear = (j == 0 ? std::fabs(qt1 - qt2) + q1 * 0.35 : j == 1 ? qt2 : qt2 + q2 * 0.35) * pt, pull = suck * (top ? 1.15 : 0.12) * wide * pt * 1.6; r[12 + k] = float(std::hypot(shear / rivets(b, j), pull / (rivets(b, j) * 0.667)) / std::max(0.05, double(e[12 + k]))); }
      for (int k = 0; k < WE; k++) { if (r[k] > worst) worst = r[k], worstAt = wing(s, b, k); if (r[k] > 1 && e[k] > 0) e[k] = std::max(0.0f, e[k] - float(dt * (4 + 30 * (r[k] - 1)))); }
      // a strip with its rivets gone on one side lifts in the airflow and is carried away
      for (int k = 0; k < 6; k++) { float &sk_ = e[6 + k]; const int o = k < 3 ? 12 : 15, j = k % 3; if (sk_ < 0) continue; const float ra = j ? e[o + j - 1] : 1, rb = e[o + j]; const double hold = std::min(ra, rb), wind = suck * (k < 3 ? 1.0 : 0.35); if (sk_ > 0 && ((hold < 0.10 && wind > 900) || sk_ < 0.06 || (sk_ < 0.55 && wind * (1 - sk_) > 9000))) { sk_ = 0; hurt(wing(s, b, o + j), 0.25); if (j) hurt(wing(s, b, o + j - 1), 0.25); if (offs < 8) off[offs++] = {s, b, k}; } }
      double on = 0; for (int k = 0; k < 6; k++) on += (e[6 + k] > 0) * (k < 3 ? 0.24 : 0.09); skinArea[s][b] = on;
      if (big > 1.02 && std::min(e[0], e[1]) < 0.12) { collapse[s] = b; return; }
    } }
  // tail lift up, tail side force, twist, nose weight: the fuselage is held by the wing between frames 1 and 4
  void stepBody(double dt, double Fz, double Fy, double Mx, double gz, double gy) {
    tail = false; for (int b = 0; b < FB; b++) { const bool aft = b >= 4; if (b == 2 || b == 3) { for (int k = 0; k < FE; k++) load[body(b, k)] *= 0.98f; continue; } const double fs = aft ? frame(b) : frame(b + 1), x = type ? (aft ? 5.27 - fs : fs + 1.15) : aft ? (292 - fs) * INCH : (fs - 28) * INCH, kg = type ? (aft ? 125 * (5 - fs) / 3.485 : 1130) : aft ? 165 * (317 - fs) / 185 : 1240, back = aft ? (type ? 5 - fs : (317 - fs) * INCH) * 0.42 : 0; // weight behind the frame, or the engine in front of it
      const double Mz = aft ? std::fabs(-Fz * x - kg * G0 * gz * back) : kg * G0 * std::fabs(gz) * x, My = aft ? std::fabs(Fy * x + kg * G0 * gy * back) : kg * G0 * std::fabs(gy) * x, V = aft ? std::hypot(Fz, Fy) : kg * G0 * std::hypot(gz, gy), Tx = std::fabs(Mx);
      fus[b][0] = Mz; fus[b][1] = My; fus[b][2] = Tx; const double t = type ? clampd((fs - 1.515) / 3.485, 0, 1) : clampd((fs - 150) / 167, 0, 1), H = type ? 1.20 - 0.70 * t : 1.05 - 0.62 * t, W = type ? 0.82 - 0.60 * t : 0.80 - 0.60 * t; float *e = &left[body(b, 0)], *r = &load[body(b, 0)]; const double A = (aft ? 2.9e-4 : 5.2e-4) * (1 - 0.45 * t), Ask = 0.0010 * (H + W) / 2 * 0.30; // (e)
      // each corner carries its longeron and half of the two panels next to it
      static const int P[4][2] = {{0, 3}, {0, 1}, {2, 3}, {2, 1}}; double a[4]; for (int k = 0; k < 4; k++) a[k] = A * std::max(0.01, double(e[k])) + Ask * (e[4 + P[k][0]] + e[4 + P[k][1]]) / 2; const double up = a[0] + a[1], lo = a[2] + a[3], lf = a[0] + a[2], rt = a[1] + a[3];
      for (int k = 0; k < 4; k++) { const double sg = Mz / H / (k < 2 ? up : lo) + My / W / (k % 2 ? rt : lf); r[k] = float(sg / 400e6); }
      const double q = Tx / (2 * H * W * 0.85); for (int k = 0; k < 4; k++) { const double th = 0.0010 * std::max(0.05, double(e[4 + k])), qs = q + (k % 2 ? std::fabs(aft ? Fz : kg * G0 * gz) / (2 * H) : std::fabs(aft ? Fy : kg * G0 * gy) / (2 * W)); r[4 + k] = float(qs / (th * 175e6)); r[8 + k] = float((qs * 0.019 / 1726) / std::max(0.05, double(e[8 + k]))); } (void)V;
      int gone = 0; double top = 0; for (int k = 0; k < FE; k++) { if (r[k] > worst) worst = r[k], worstAt = body(b, k); if (r[k] > 1 && e[k] > 0) e[k] = std::max(0.0f, e[k] - float(dt * (4 + 30 * (r[k] - 1)))); if (k < 4) { gone += e[k] <= 0.05; top = std::max(top, double(r[k])); } }
      if (aft && (gone >= 3 || (gone >= 2 && top > 1))) tail = true; } }
  // ---- the tail. Surfaces: 0 left and 1 right half of the tailplane, 2 the fin. Bays run between the ribs of the catalogue
  // elements of a bay: 0 1 front spar caps (upper, lower; on the fin right, left), 2 3 rear caps, 4 front web, 5 rear web, 6 7 upper skin (nose, box), 8 9 lower skin,
  // 10 11 rivet rows, 12 tube of the elevator or rudder, 13 14 its fabric. After those, the hinges: left elevator middle and outer, right the same, the horn, rudder lower, centre, upper
  static constexpr double TSPAR = 0.20, TREAR = 0.60, THINGE = 0.64; // share of the chord (e)
  static int bays(int s) { return s < 2 ? HB : VB; } static int tailEl(int s, int b, int k) { return T0 + ((s < 2 ? s * HB : 2 * HB) + b) * TE + k; }
  double tailRib(int s, int i) const { if (type) return s < 2 ? k4::TAILH[i] : k4::TAILV[i]; static const double H[HB + 1] = {0, 3.47, 15, 24.75, 35.25, 46.75, 59, 70.5, 79.05}, V[VB + 1] = {10, 19, 29.5, 40, 50.5, 61.5, 69.4}; return (s < 2 ? H[i] : V[i]); } // inches; the fin's stations are heights above the thrust reference
  double tailChord(int s, double st) const { if (type) return s < 2 ? 0.93 + (0.615 - 0.93) * st / 59 : 1.36 + (0.76 - 1.36) * clampd((st - 8) / 52, 0, 1); return s < 2 ? (47.3 + (26.6 - 47.3) * st / 77.1) * INCH : (64.7 + (24.4 - 64.7) * clampd((st - 11) / 58.4, 0, 1)) * INCH; }
  double hingeAt(int h) const { if (type) return k4::HINGE[h]; static const double S[8] = {36, 72, 36, 72, 0, 13, 36, 60}; return S[h]; }
  static constexpr double LIMIT_H = 5570 * 4.448222, AREA_H = 3.81, AREA_V = 1.86, ULTIMATE = 1.5; // tailplane yields at 5,570 lb (NACA TN 1719, F-51D); fails at one and a half times that. The fin has no figure: 1.6 times as much for its size lets a sound one live through a spin at 200 mph, which the manual allows (e)
  void holeTail(int s, double st, double c, double k) { int b = 0; while (b < bays(s) - 1 && st > tailRib(s, b + 1)) b++; auto h = [&](int e, double v) { hurt(tailEl(s, b, e), v * k); }; if (c > THINGE) { h(13, 0.05); h(14, 0.05); if (c < THINGE + 0.05) h(12, 0.22); } else { const int j = c < TSPAR ? 0 : 1; h(6 + j, 0.045); h(8 + j, 0.045); if (std::fabs(c - TSPAR) < 0.03) { h(4, 0.16); h(k > 0.7 ? 0 : 1, 0.20); h(10, 0.08); } if (std::fabs(c - TREAR) < 0.03) { h(5, 0.16); h(3, 0.20); h(11, 0.08); } }
    if (c > TREAR && c < THINGE + 0.05) for (int i = s == 0 ? 0 : s == 1 ? 2 : 5, e = s == 0 ? 2 : s == 1 ? 4 : 8; i < e; i++) if (std::fabs(st - hingeAt(i)) < 2.2) hurt(H0 + i, 0.45 * k); if (s < 2 && st < 3.5 && c > THINGE) hurt(H0 + 4, 0.35 * k); }
  // lift: force per metre in each bay, along the surface's own upward (or sideways) direction; press: airflow pressure on the moving part, turn: its angle
  void stepTail(int s, double dt, const double *lift, double qbar, double turn) {
    tailOff[s] = -1; const int B = bays(s); const Bear &z = bear(s, *this); double V = 0, M = 0, T = 0, onHinge = 0; turn = std::fabs(turn);
    for (int b = B - 1; b >= 0; b--) { const double y0 = tailRib(s, b) * INCH, y1 = tailRib(s, b + 1) * INCH, dy = y1 - y0, c = tailChord(s, (y0 + y1) / 2 / INCH), L = lift[b] * dy, move = qbar * 0.36 * c * dy * 1.1 * std::sin(turn) + 0.12 * std::fabs(L);
      M += V * dy + L * dy / 2; V += L; T += (std::fabs(L) * 0.10 + move * 0.40) * c; onHinge += move; float *e = &left[tailEl(s, b, 0)], *r = &load[tailEl(s, b, 0)];
      static const double W[4] = {0.38, 0.22, 0.15, 0.25}; const int side[2][4] = {{0, 2, 6, 7}, {1, 3, 8, 9}}; double S[2] = {}; for (int u = 0; u < 2; u++) for (int k = 0; k < 4; k++) S[u] += W[k] * e[side[u][k]];
      const double m = std::fabs(M) / z.M[b], v = std::fabs(V) / z.V[b], t = T / z.T[b], Sw = 0.6 * e[4] + 0.4 * e[5]; for (int u = 0; u < 2; u++) for (int k = 0; k < 4; k++) { const double x = m / std::max(0.05, S[u]); r[side[u][k]] = float(k < 2 ? x : std::hypot(x, 0.7 * t / std::max(0.05, double(e[side[u][k]])))); }
      r[4] = r[5] = float(v / std::max(0.05, Sw)); for (int u = 0; u < 2; u++) r[10 + u] = float((0.62 * v + 0.35 * t) / std::max(0.05, double(e[10 + u])));
      r[12] = float(move / (2600 * dy / 0.27) / std::max(0.05, double(e[12]))); for (int u = 0; u < 2; u++) r[13 + u] = float(qbar * (0.35 + turn) / 20000 / std::max(0.05, double(e[13 + u])));
      wear(tailEl(s, b, 0), TE, dt); for (int u = 0; u < 2; u++) if (e[13 + u] < 0.12) e[13 + u] = 0; for (int k = 6; k < 10; k++) if (e[k] > 0 && e[k] < 0.06) e[k] = 0;
      if (std::min(S[0], S[1]) < 0.22) { tailOff[s] = b; for (int i = b; i < B; i++) for (int k = 0; k < TE; k++) left[tailEl(s, i, k)] = load[tailEl(s, i, k)] = 0; return; } }
    // hinges share what the elevator or rudder feels; the horn takes its part from both elevators
    const int h0 = s == 0 ? 0 : s == 1 ? 2 : 5, hn = s < 2 ? 2 : 3; double sum = s < 2 ? 0.5 * left[H0 + 4] : 0; for (int i = 0; i < hn; i++) sum += left[H0 + h0 + i]; for (int i = 0; i < hn; i++) load[H0 + h0 + i] = float(onHinge / std::max(0.1, sum) / 3500); if (s == 1) load[H0 + 4] = float(onHinge / std::max(0.1, sum) / 3500); wear(H0 + h0, hn, dt); if (s == 1) wear(H0 + 4, 1, dt);
    for (int i = 0; i < 2; i++) { double on = 0, w = 0, tube = 1; for (int b = 0; b < B; b++) if ((b < B / 2) == (i == 0)) { const double dy = tailRib(s, b + 1) - tailRib(s, b); on += dy * std::min(left[tailEl(s, b, 13)], left[tailEl(s, b, 14)]); w += dy; } for (int b = 0; b < B && ((b < B / 2) || i); b++) if (left[tailEl(s, b, 12)] <= 0.05) tube = 0; ctl[s][i] = sum < 0.4 ? 0 : tube * (0.08 + 0.92 * on / w); } }
  // ---- the engine mount: manual figure 165, parts catalogue figure 9. On each side a Y-shaped box beam with a strut up to the upper longeron, two rubber
  // (Lord) bushings under the engine and two bolts at the firewall. Elements, left then right: 0 beam between the bushings, 2 beam behind them, 4 strut, 6 front bushing, 8 rear bushing, 10 upper bolt, 12 lower bolt
  static constexpr double MOUNTED = 1100, ARM = 1.27, WIDE = 0.71, TALL = 0.93, BETWEEN = 0.965; // kg of engine, propeller and what hangs on them (e); metres: engine to firewall, between the beams, between the bolts, between the bushings
  static int mount(int kind, int s) { return M0 + kind * 2 + s; }
  // what each kind carries on one side: pull along the body's up and side axes, turning force of the propeller on the airframe, and its gyroscopic moment
  static void mountForce(double *o, double share, double turn, double gz, double gy, double gyro) {
    const double Fs = MOUNTED * G0 * gz * share + turn, side = MOUNTED * G0 * gy * share, Ff = 0.47 * Fs + gyro * share / BETWEEN, Fr = 0.53 * Fs - gyro * share / BETWEEN, m = std::fabs(Fs) * ARM / TALL, ax = std::fabs(side) * ARM / WIDE;
    o[0] = std::fabs(Ff) + 0.3 * std::fabs(side); o[1] = o[2] = m * 1.25 + ax * 0.5; o[3] = std::hypot(Ff, 0.47 * side); o[4] = std::hypot(Fr, 0.53 * side); o[5] = o[6] = std::hypot(m + ax * 0.5, 0.5 * std::fabs(Fs)); }
  void stepMount(double dt, double gz, double gy, double torque, double gyro) {
    if (engineOff) return; static double can[7]; static const bool ready = [] { mountForce(can, 0.5, 7400 / WIDE, 12, 2, 4000); return true; }(); (void)ready; // sized for 12 g with full power and a hard turn at once (e)
    const double sum = std::max(0.05, hold[0] + hold[1]); for (int s = 0; s < 2; s++) { double f[7]; mountForce(f, hold[s] / sum, (s ? -1 : 1) * torque / WIDE * std::min(hold[0], hold[1]), gz, gy, gyro); // the propeller's torque presses the left side down
      const double up = std::min(left[mount(2, s)], left[mount(5, s)]); f[1] *= 1 + 2.5 * (1 - up); for (int k = 0; k < 7; k++) load[mount(k, s)] = float(f[k] / can[k] / std::max(0.05, double(left[mount(k, s)]))); }
    wear(M0, 14, dt);
    for (int s = 0; s < 2; s++) { auto e = [&](int k) { return double(left[mount(k, s)]); }; hold[s] = std::min(std::min(e(0), 0.5 * (e(3) + e(4))), std::min(e(1), e(6)) * (0.3 + 0.7 * std::min(e(2), e(5)))); }
    if (hold[0] + hold[1] < 0.16) { engineOff = true; for (int i = 0; i < 14; i++) left[M0 + i] = load[M0 + i] = 0; } }
  // ---- the undercarriage: parts catalogue figures 15, 16 and 19, manual figures 123 to 130. For each main leg: 0 outer cylinder, 1 piston and half fork, 2 torque links, 3 axle, 4 pivot
  // shaft and its casting on the front spar, 5 down-lock pin. Tail wheel: 12 strut, 13 fork, 14 lock. What they bear is an estimate: one leg takes about three times the aircraft's weight (e)
  bool legOff[3] = {false, false, false};
  static int leg(int s, int k) { return G0E + s * 6 + k; }
  void stepLeg(int s, double dt, double up, double side, double drag) {
    if (legOff[s]) return; const double n = std::fabs(up) / (s < 2 ? 125e3 : 42e3), a = std::fabs(side) / (s < 2 ? 42e3 : 14e3), d = std::fabs(drag) / (s < 2 ? 48e3 : 16e3); const int K = s < 2 ? 6 : 3; double f[6];
    if (s < 2) { f[0] = std::hypot(0.55 * n, std::hypot(a, d)); f[1] = std::hypot(0.85 * n, 0.7 * std::hypot(a, d)); f[2] = 0.45 * a + 0.55 * d; f[3] = 0.95 * n + 0.45 * a; f[4] = std::hypot(n, std::hypot(0.8 * a, 0.9 * d)); f[5] = 0.95 * a + 0.1 * n; } else { f[0] = std::hypot(n, std::hypot(a, d)); f[1] = 0.9 * n + 0.6 * a; f[2] = 0.7 * n + 0.6 * d; }
    double least = 1; for (int k = 0; k < K; k++) load[leg(s, k)] = float(f[k] / std::max(0.05, double(left[leg(s, k)]))); wear(leg(s, 0), K, dt); for (int k = 0; k < K; k++) if (k != 2 || s == 2) least = std::min(least, double(left[leg(s, k)])); if (least <= 0.02) { legOff[s] = true; for (int k = 0; k < K; k++) left[leg(s, k)] = load[leg(s, k)] = 0; } }
  double wingLeft(int s, int b) const { return std::min(left[wing(s, b, 0)], left[wing(s, b, 1)]); }
private:
  void wear(int at, int n, double dt) { for (int i = at; i < at + n; i++) { if (load[i] > worst && left[i] > 0) worst = load[i], worstAt = i; if (load[i] > 1 && left[i] > 0) left[i] = std::max(0.0f, left[i] - float(dt * (4 + 30 * (load[i] - 1)))); } }
  struct Bear { double M[8], V[8], T[8]; }; // what each bay of the tail can take: the failing load spread over the area, with metal to spare towards the tip (e)
  static const Bear &bear(int s, const Airframe &a) { static Bear ZZ[2][3]; static const bool ready = [] { for (int ty = 0; ty < 2; ty++) { Airframe f; f.type = ty; Bear *Z = ZZ[ty]; for (int q = 0; q < 3; q++) { const double p = LIMIT_H * ULTIMATE / AREA_H * (q == 2 ? 1.6 : 1); double V = 0, M = 0, T = 0; for (int b = bays(q) - 1; b >= 0; b--) { const double y0 = f.tailRib(q, b) * INCH, y1 = f.tailRib(q, b + 1) * INCH, dy = y1 - y0, c = f.tailChord(q, (y0 + y1) / 2 / INCH), L = p * c * dy; M += V * dy + L * dy / 2; V += L; T += L * 0.30 * c; const double more = 1 + 0.07 * std::max(0, b - 1); Z[q].M[b] = M * more; Z[q].V[b] = V * 1.10 * more; Z[q].T[b] = T * 1.6 * more; } } } return true; }(); (void)ready; return ZZ[a.type][s]; }
  struct Size { double cap, cap2, web, web2, t, skin[3]; };
  // Caps are sized so that the wing gives way at the load that broke real ones (1.17 is fitted); the outer wing also carries the ailerons in a rolling pull-out (e).
  static const Size &size(int b, const Airframe &a) { static Size ZS[2][WB]; static bool done[2] = {}; Size *S = ZS[a.type]; bool &ready = done[a.type]; if (!ready) { ready = true; auto rib = [&](int i) { return a.rib(i); }; auto chord = [&](double y) { return a.chord(y); }; auto spread = [&](double y) { return a.spread(y); }; auto depth = [&](double y) { return a.depth(y); };
      if (a.type) { double V = 0, M = 0, all = 0; for (int i = 0; i < WB; i++) all += spread((rib(i) + rib(i + 1)) / 2) * (rib(i + 1) - rib(i)); // the same way of working back from the breaking load, with thick skins and one real spar
        for (int i = WB - 1; i >= 0; i--) { const double y = (rib(i) + rib(i + 1)) / 2, dy = rib(i + 1) - rib(i), c = chord(y), h = depth(y), hr = h * 0.52, L = k4::BREAK / 2 * spread(y) * dy / all - k4::weigh(rib(i), rib(i + 1), c) * k4::BREAK / 3400; M += V * dy + L * dy / 2; V += L; Size &z = S[i]; z.t = k4::skin(y); z.web = y < 1.2 ? 0.0040 : y < 2.6 ? 0.0025 : 0.0015; z.web2 = 0.0010; for (int k = 0; k < 3; k++) z.skin[k] = z.t * (k ? 0.145 * 1.25 : 0.45 * 0.62) * c; /* only the back of the nose helps in bending */
          double Is = 0; for (int k = 0; k < 3; k++) { const double zk = h * (k == 0 ? 0.42 : k == 1 ? 0.47 : 0.40); Is += z.skin[k] * 1.4 * zk * zk; } const double need = std::max(0.0, M) * (h / 2) / 393e6 * 1.10 * (1 + 0.5 * clampd((y - 2.0) / 1.5, 0, 1)) - Is, unit = 2 * h * h / 4 + 0.15 * 2 * hr * hr / 4; z.cap = std::max(y < 2.6 ? 2.4e-4 : 1.5e-4, need / unit); z.cap2 = z.cap * 0.15; } return S[b]; }
      const double half = 89600 * 0.45359237 * G0 / 2; double V[WB + 1] = {}, M[WB + 1] = {}; double all = 0; for (int i = 0; i < WB; i++) { const double y = (rib(i) + rib(i + 1)) / 2; all += spread(y) * (rib(i + 1) - rib(i)); }
      for (int i = WB - 1; i >= 0; i--) { const double y = (rib(i) + rib(i + 1)) / 2, dy = rib(i + 1) - rib(i), c = chord(y), n = half / (9760 * 0.45359237 / 2 * G0); double w = 470 * (c / 2.642) * dy / (HALF * 0.74); auto put = [&](double kg, double a, double z) { w += kg * std::max(0.0, std::min(rib(i + 1), z * INCH) - std::max(rib(i), a * INCH)) / ((z - a) * INCH); }; put(245, 13, 72); put(230, 77, 128); put(215, 44, 75); const double L = half * spread(y) * dy / all - w * G0 * n; M[i] = M[i + 1] + V[i + 1] * dy + L * dy / 2; V[i] = V[i + 1] + L;
        Size &z = S[i]; const double h = depth(y), hr = h * 0.72; const double st = y / INCH; z.t = st < 75 ? 0.00130 : st < 190.4 ? 0.040 * INCH : 0.032 * INCH; z.web = (st < 64.5 ? 0.125 : st < 110 ? 0.250 : st < 117 ? 0.227 : 0.102) * INCH; z.web2 = (st < 125 ? 0.064 : 0.051) * INCH; /* webs 0.125 to station 110 and 0.102 beyond, joined by 0.125 plates */ for (int k = 0; k < 3; k++) z.skin[k] = z.t * (k ? 0.18 : 0.25) * c * (k ? 1.35 : 0.8); // stringers add to the middle strips
        double Is = 0; for (int k = 0; k < 3; k++) { const double zk = h * (k == 0 ? 0.42 : k == 1 ? 0.47 : 0.40); Is += z.skin[k] * (0.55 + 0.85) * zk * zk; } const double need = std::max(0.0, M[i]) * (h / 2) / 393e6 * 1.17 * (1 + 0.6 * clampd((st - 85) / 55, 0, 1)) - Is; const double unit = 2 * h * h / 4 + 0.45 * 2 * hr * hr / 4; z.cap = std::max(2.25 * (st < 110 ? 0.125 : 0.102) * INCH * INCH, need / unit);  z.cap2 = z.cap * 0.45; } } return S[b]; }
};
}
