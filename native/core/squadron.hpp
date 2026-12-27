// A squadron of pilots that learn. Each one has a name, a body, a record and his own small brain (Brain, 177 numbers).
// They train by themselves on spare processor time: league fights for the ranking, and practice, where a pilot tries a small
// change of himself on the same fights as before and keeps it only when it clearly does better. Now and then the weakest
// retires, and a newcomer learns from two of the better ones. No engine code here; everything can run without a screen.
#pragma once
#include <atomic>
#include <chrono>
#include <cstring>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include "ai.hpp"
#ifdef _WIN32
#define NOMINMAX
#include <windows.h>
#else
#include <unistd.h>
#endif
namespace ww2 {
struct Body { double quick = -1, steady = -1, tough = -1, bold = 0; };
struct Duel { double score = 0, secs = 0; int won = 0, lost = 0, hits = 0, taken = 0; };
// one fight, 1 against 1, without graphics; a null brain flies by the written rules
inline Duel duel(const AircraftData &D, const Brain *a, const Brain *b, const Body &ba, const Body &bb, uint64_t seed, double skill, const std::atomic<bool> *stop = nullptr, double limit = 130, double DT = 1.0 / 120) {
  World w; w.rng.s = seed * 0x9E3779B97F4A7C15ull + 1; w.ground = [](double x, double y) { return 60 + 50 * std::sin(x / 1900) * std::cos(y / 2300); }; Rng r; r.s = seed * 104729 + 7; for (int i = 0; i < 8; i++) r.u(); AiPilot ai[2]; ai[0].brain = a; ai[1].brain = b;
  const Body *bd[2] = {&ba, &bb}; const int kind = int(seed % 4); const double h = 2200 + 1400 * r.u(), side = r.u() < 0.5 ? -1 : 1;
  for (int i = 0; i < 2; i++) { w.add(D, i); ai[i].skill = skill; ai[i].quick = bd[i]->quick; ai[i].steady = bd[i]->steady; ai[i].tough = bd[i]->tough; ai[i].bold = bd[i]->bold; ai[i].rng.s = seed * 31 + 977 * (i + 1); auto &p = *w.planes[i].a; const bool me = i == int(seed / 4 % 2); // who gets which place changes, so neither side has the better start
    if (kind < 2) p.place(i ? 2400 : -2400, (r.u() - 0.5) * 900, h + (r.u() - 0.5) * 300, 150, i ? PI : 0); // head-on
    else if (kind == 2) p.place(0, i ? 1500 : 0, h, 145, i ? 0.4 : -0.4); // side by side
    else p.place(me ? -900 : 0, side * (me ? 200 : 0), h + (me ? 150 : 0), 150, 0); // one behind the other
    ai[i].station = p.pos; ai[i].homeAlt = h; }
  double aim = 0; Duel o; for (int s = 0; w.time < limit && !(stop && *stop); s++) { for (int i = 0; i < 2; i++) ai[i].fly(w, i, DT); w.step(DT); w.events.clear();
    if (s % int(0.1 / DT + 0.5) == 0) { const auto &x = *w.planes[0].a, &y = *w.planes[1].a; const V3 d = y.pos - x.pos; const double R = d.len(); if (R < 1200) { const V3 u = d * (1 / R); aim += (x.R.out({1, 0, 0}).dot(u) + y.R.out({1, 0, 0}).dot(u)) * 0.5 * (R < 600 ? 1 : 0.4) * 0.1; } } // being behind him counts, having him behind counts against
    const bool A = w.alive(0) && !World::wingless(*w.planes[0].a), B = w.alive(1) && !World::wingless(*w.planes[1].a); if (!A || !B) { o.won = A && !B; o.lost = B && !A; break; } }
  o.hits = w.planes[0].hits; o.taken = w.planes[1].hits; o.secs = w.time; const auto ruined = [&](int i) { return w.planes[i].a->dmg.engineDead || w.planes[i].a->dmg.elevator < 0.1; }; if (!o.won && !o.lost) { o.won = ruined(1) && !ruined(0); o.lost = ruined(0) && !ruined(1); }
  o.score = o.won * (o.hits > 2 ? 1.0 : 0.4) - o.lost * (o.taken > 2 ? 1.0 : 0.7) + 0.6 * std::tanh((o.hits - o.taken) / 20.0) + 0.15 * std::tanh(aim / 25); return o; }

struct Flyer {
  int id = 0; std::string name; Brain brain; double quick = 0.6, steady = 0.6, tough = 0.6; // born with; experience brings it out
  double elo = 1200; int fights = 0, won = 0, lost = 0, hits = 0, taken = 0, lessons = 0, kept = 0, beat = 0, fell = 0, last = 0; // beat/fell: against the player; last: +1 beat him last time, -1 fell
  double ripe() const { return 0.62 + 0.38 * (1 - std::exp(-(fights + 2.0 * lessons) / 150.0)); }
  Body body(double bold = 0) const { const double k = ripe(); return {quick * k, steady * k, tough * k, bold}; }
  double rate() const { return fights ? (won + 0.5 * (fights - won - lost)) / fights : 0.5; }
};

class Squadron {
public:
  static constexpr int SIZE = 24, VERSION = 1; AircraftData D; std::vector<Flyer> all; long matches = 0, flown = 0, tried = 0, kept = 0, retired = 0; double minutes = 0;
  explicit Squadron(const AircraftData &d) : D(d) { rng.s = 0x51D0ull ^ uint64_t(std::chrono::system_clock::now().time_since_epoch().count()); for (int i = 0; i < 9; i++) rng.u(); }
  ~Squadron() { train(0); }
  // a fresh squadron; `seed` is a brain to start from
  void found(const Brain &seed) { std::lock_guard<std::mutex> g(mx); all.clear(); next = 1; flown = tried = kept = retired = 0; minutes = 0; for (int i = 0; i < SIZE; i++) { Flyer f = born(); const double much = i % 3 == 0 ? 0 : rng.u(); for (int k = 0; k < Brain::N; k++) f.brain.p[k] = float(seed.p[k] * much + rng.n() * (i ? 0.08 : 0)); all.push_back(f); } }
  std::string save() { std::lock_guard<std::mutex> g(mx); std::ostringstream o; o.precision(6); o << "squadron " << VERSION << ' ' << Brain::N << ' ' << all.size() << ' ' << next << ' ' << flown << ' ' << tried << ' ' << kept << ' ' << retired << ' ' << minutes << '\n';
    for (auto &f : all) { std::string n = f.name; for (char &c : n) if (c == ' ') c = '_'; o << f.id << ' ' << n << ' ' << f.quick << ' ' << f.steady << ' ' << f.tough << ' ' << f.elo; for (int v : {f.fights, f.won, f.lost, f.hits, f.taken, f.lessons, f.kept, f.beat, f.fell, f.last}) o << ' ' << v; for (float v : f.brain.p) o << ' ' << v; o << '\n'; } return o.str(); }
  // refuses a file of another shape and then leaves everything as it was
  bool load(const std::string &s) { std::istringstream i(s); std::string h; int ver = 0, n = 0, nx = 1; size_t count = 0; long a, b, c, d; double m; if (!(i >> h >> ver >> n >> count >> nx >> a >> b >> c >> d >> m) || h != "squadron" || ver != VERSION || n != Brain::N || count < 2 || count > 200) return false; std::vector<Flyer> v;
    for (size_t k = 0; k < count; k++) { Flyer f; if (!(i >> f.id >> f.name >> f.quick >> f.steady >> f.tough >> f.elo)) return false; for (int *q : {&f.fights, &f.won, &f.lost, &f.hits, &f.taken, &f.lessons, &f.kept, &f.beat, &f.fell, &f.last}) if (!(i >> *q)) return false; for (float &q : f.brain.p) if (!(i >> q) || !std::isfinite(q)) return false; for (double *q : {&f.quick, &f.steady, &f.tough}) *q = clampd(*q, 0.1, 1); for (char &q : f.name) if (q == '_') q = ' '; v.push_back(f); }
    std::lock_guard<std::mutex> g(mx); all = v; next = nx; flown = a; tried = b; kept = c; retired = d; minutes = m; return true; }
  // how many threads train; 0 stops and waits
  void train(int n) { n = std::clamp(n, 0, 16); if (n == int(crew.size())) return; stop = true; for (auto &t : crew) t.join(); crew.clear(); stop = false; for (int i = 0; i < n; i++) crew.emplace_back([this, i] { work(i); }); }
  int threads() const { return int(crew.size()); }
  bool get(int id, Flyer &f) { std::lock_guard<std::mutex> g(mx); for (auto &q : all) if (q.id == id) { f = q; return true; } return false; }
  std::vector<Flyer> list() { std::lock_guard<std::mutex> g(mx); auto v = all; std::sort(v.begin(), v.end(), [](const Flyer &a, const Flyer &b) { return a.elo > b.elo; }); return v; }
  int pick(const std::vector<int> &not_these) { std::lock_guard<std::mutex> g(mx); std::vector<int> v; for (auto &f : all) if (std::find(not_these.begin(), not_these.end(), f.id) == not_these.end()) v.push_back(f.id); return v.empty() ? -1 : v[size_t(rng.u() * v.size()) % v.size()]; }
  // he looks at his own record and at what happened with you, and decides how hard to fly today
  double decide(const Flyer &f) { std::lock_guard<std::mutex> g(mx); return clampd((f.rate() - 0.5) * 1.6 + (f.elo - 1200) / 500 + 0.35 * f.last + 0.12 * (f.beat - f.fell) + rng.n() * 0.35, -1, 1); }
  // a fight with the player counts too. result: 1 he won, -1 he went down, 0 undecided
  void met(int id, int result, int hits, int taken, double yours = 1250) { std::lock_guard<std::mutex> g(mx); for (auto &f : all) if (f.id == id) { f.fights++; f.won += result > 0; f.lost += result < 0; f.hits += hits; f.taken += taken; if (result) { f.last = result; (result > 0 ? f.beat : f.fell)++; } f.elo += 24 * (0.5 + 0.5 * result - chance(f.elo, yours)); } }
  static double chance(double a, double b) { return 1 / (1 + std::pow(10.0, (b - a) / 400)); }

private:
  std::mutex mx; std::vector<std::thread> crew; std::atomic<bool> stop{false}; Rng rng; int next = 1;
  Flyer born() { // invented people
    static const char *A[] = {"Ada", "Alec", "Amos", "Arlo", "Astrid", "Basil", "Bram", "Casper", "Cleo", "Corin", "Dora", "Edda", "Elias", "Enzo", "Esme", "Ezra", "Felix", "Fern", "Finn", "Greta", "Hana", "Hugo", "Ida", "Ines", "Iris", "Ivo", "Jonas", "Juno", "Kaya", "Lars", "Leif", "Lena", "Levi", "Lotte", "Lucian", "Mabel", "Magnus", "Marek", "Mila", "Milo", "Nadia", "Nell", "Nico", "Nora", "Odin", "Olive", "Orla", "Oskar", "Otto", "Pia", "Quinn", "Remy", "Rosa", "Rufus", "Saskia", "Silas", "Sven", "Tess", "Theo", "Thora", "Tobias", "Una", "Vera", "Viggo", "Wilma", "Yara", "Zeno", "Zora"};
    static const char *B[] = {"Abbott", "Achterberg", "Ainsley", "Aldane", "Barlow", "Bekker", "Birch", "Blackwood", "Bloem", "Brandt", "Brook", "Calloway", "Castell", "Corbin", "Dahl", "Draycott", "Dunmore", "Ekholm", "Fairley", "Falk", "Feld", "Fenn", "Garrick", "Gray", "Hale", "Harrow", "Hartog", "Hollis", "Holm", "Jansma", "Keane", "Kestrel", "Kramer", "Lang", "Larkin", "Linden", "Lowe", "Marlow", "Meyer", "Moreau", "Nash", "Novak", "Oakes", "Orme", "Pike", "Prior", "Quill", "Ravn", "Reyes", "Rook", "Rowe", "Sander", "Shaw", "Sorel", "Stark", "Steen", "Storm", "Tallis", "Thorne", "Vance", "Vos", "Wade", "Weller", "West", "Winter", "Wolff", "Yates", "Zeller"};
    Flyer f; f.id = next++; for (int k = 0; k < 40; k++) { f.name = std::string(A[int(rng.u() * std::size(A)) % std::size(A)]) + " " + B[int(rng.u() * std::size(B)) % std::size(B)]; bool used = false; for (auto &q : all) used |= q.name == f.name; if (!used) break; }
    for (double *q : {&f.quick, &f.steady, &f.tough}) *q = clampd(0.72 + rng.n() * 0.17, 0.35, 1.0); return f; }
  void work(int k) {
#ifdef _WIN32
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_LOWEST);
#else
    if (nice(10) == -1) {}
#endif
    Rng r; { std::lock_guard<std::mutex> g(mx); r.s = uint64_t(rng.u() * 1e15) + 7919 * (k + 1); } for (int i = 0; i < 9; i++) r.u(); auto t0 = std::chrono::steady_clock::now();
    while (!stop) { { std::lock_guard<std::mutex> g(mx); if (all.size() < 2) return; } if (r.u() < 0.45) league(r); else practise(r); const auto t = std::chrono::steady_clock::now(); { std::lock_guard<std::mutex> g(mx); minutes += std::chrono::duration<double>(t - t0).count() / 60; } t0 = t; } }
  static uint64_t draw(Rng &r) { return 1000 + uint64_t(r.u() * 4e8); }
  void league(Rng &r) { Flyer a, b; { std::lock_guard<std::mutex> g(mx); size_t i = size_t(r.u() * all.size()) % all.size(), j = 0; double best = 1e9; for (int k = 0; k < 4; k++) { const size_t q = size_t(r.u() * all.size()) % all.size(); if (q != i && std::fabs(all[q].elo - all[i].elo) < best) { best = std::fabs(all[q].elo - all[i].elo); j = q; } } if (best > 1e8) return; a = all[i]; b = all[j]; }
    const Duel o = duel(D, &a.brain, &b.brain, a.body(), b.body(), draw(r), 0.7, &stop); if (stop) return; const double s = o.won ? 1 : o.lost ? 0 : 0.5 + 0.35 * std::tanh((o.hits - o.taken) / 25.0);
    std::lock_guard<std::mutex> g(mx); flown++; Flyer *p = nullptr, *q = nullptr; for (auto &f : all) { if (f.id == a.id) p = &f; if (f.id == b.id) q = &f; } if (!p || !q) return; const double d = 20 * (s - chance(p->elo, q->elo)); p->elo += d; q->elo -= d; p->fights++; q->fights++; p->won += o.won; q->lost += o.won; p->lost += o.lost; q->won += o.lost; p->hits += o.hits; q->taken += o.hits; p->taken += o.taken; q->hits += o.taken;
    if (++matches % 150 == 0) replace(); }
  // the weakest who never met the player makes room for a newcomer
  void replace() { int w = -1; for (int i = 0; i < int(all.size()); i++) if (all[i].fights >= 25 && all[i].beat + all[i].fell == 0 && (w < 0 || all[i].elo < all[w].elo)) w = i; if (w < 0) return; auto v = all; std::sort(v.begin(), v.end(), [](const Flyer &a, const Flyer &b) { return a.elo > b.elo; }); const size_t h = std::max<size_t>(2, v.size() / 3); const Flyer &x = v[size_t(rng.u() * h) % h], &y = v[size_t(rng.u() * h) % h];
    Flyer f = born(); for (int k = 0; k < Brain::N; k++) f.brain.p[k] = (rng.u() < 0.5 ? x : y).brain.p[k] + float(rng.n() * 0.03); f.elo = 1150; all[w] = f; retired++; }
  void practise(Rng &r) { Flyer a; std::vector<Flyer> foe; { std::lock_guard<std::mutex> g(mx); const size_t i = size_t(r.u() * all.size()) % all.size(); a = all[i]; for (int k = 0; k < 3; k++) { const size_t q = size_t(r.u() * all.size()) % all.size(); if (q != i) foe.push_back(all[q]); } if (r.u() < 0.25) for (auto &f : all) if (f.elo > a.elo + 60 && r.u() < 0.3) { foe.push_back(f); break; } }
    Brain c = a.brain; const double how = r.u(); if (how < 0.25 && !foe.empty() && foe.back().elo > a.elo) { const double m = 0.15 + 0.35 * r.u(); for (int k = 0; k < Brain::N; k++) c.p[k] += float(m * (foe.back().brain.p[k] - c.p[k])); } // learn from a better one
    else { const double sg = 0.05 + 0.20 * r.u() * r.u(), part = 0.15 + 0.85 * r.u(); for (int k = 0; k < Brain::N; k++) if (r.u() < part) c.p[k] += float(sg * r.n()); }
    for (float &x : c.p) x = float(clampd(x, -3, 3)); double sum = 0, sq = 0; int n = 0; const Body me = a.body(); std::vector<std::pair<uint64_t, int>> seen;
    for (; n < 24 && !stop; n++) { const int f = foe.empty() || n % 4 == 3 ? -1 : n % int(foe.size()); const uint64_t s = draw(r); const Brain *fb = f < 0 ? nullptr : &foe[f].brain; const Body bb = f < 0 ? Body{} : foe[f].body(); const double x = duel(D, &c, fb, me, bb, s, 0.85, &stop).score - duel(D, &a.brain, fb, me, bb, s, 0.85, &stop).score; sum += x; sq += x * x; const double m = sum / (n + 1), se = std::sqrt(std::max(1e-6, sq / (n + 1) - m * m) / (n + 1)); if (n >= 7 && m < 0.3 * se) { n++; break; } } // soon clear that it doesn't help
    if (stop) return; const double m = sum / n, se = std::sqrt(std::max(1e-6, sq / n - m * m) / n); const bool good = n >= 24 && m > 1.3 * se && m > 0.02; std::lock_guard<std::mutex> g(mx); flown += 2 * n; tried++; for (auto &f : all) if (f.id == a.id) { f.lessons++; if (good) { f.brain = c; f.kept++; kept++; } } }
};
}
