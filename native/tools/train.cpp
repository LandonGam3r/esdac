// Trains the computer pilot by letting it fight itself, without graphics and much faster than real time.
//   train minutes [threads] [start file] [out file]      trains and saves the best pilot
//   train test file [fights]                             lets a saved pilot fight the written rules
// Method: evolution strategy. Every round tries small random changes, each with its mirror image, on the same fights,
// and moves the pilot towards what won. Opponents: the written rules, and earlier versions of itself.
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <thread>
#include "../core/ai.hpp"
#include "../core/p51d_data.hpp"
using namespace ww2; static const AircraftData D = p51d();
struct Result { double score = 0; int won = 0, lost = 0, hits = 0, taken = 0; };
// one fight, 1 against 1; pilot A is brain a (or the rules when null)
static Result fight(const Brain *a, const Brain *b, uint64_t seed, double skill, double limit = 130, double DT = 1.0 / 240) {
  World w; w.rng.s = seed * 0x9E3779B97F4A7C15ull + 1; w.ground = [](double x, double y) { return 60 + 50 * std::sin(x / 1900) * std::cos(y / 2300); }; Rng r; r.s = seed * 104729 + 7; for (int i = 0; i < 8; i++) r.u(); AiPilot ai[2]; ai[0].brain = a; ai[1].brain = b;
  const int kind = int(seed % 4); const double h = 2200 + 1400 * r.u(), side = r.u() < 0.5 ? -1 : 1; for (int i = 0; i < 2; i++) { w.add(D, i); ai[i].skill = skill; ai[i].rng.s = seed * 31 + 977 * (i + 1); auto &p = *w.planes[i].a; const bool me = i == int(seed / 4 % 2); // who gets which place changes, so neither side has the better start
    if (kind < 2) p.place(i ? 2400 : -2400, (r.u() - 0.5) * 900, h + (r.u() - 0.5) * 300, 150, i ? PI : 0); // head-on
    else if (kind == 2) p.place(0, i ? 1500 : 0, h, 145, i ? 0.4 : -0.4); // side by side
    else p.place(me ? -900 : 0, side * (me ? 200 : 0), h + (me ? 150 : 0), 150, 0); // one behind the other
    ai[i].station = p.pos; ai[i].homeAlt = h; }
  double aim = 0; Result o; for (int s = 0; w.time < limit; s++) { for (int i = 0; i < 2; i++) ai[i].fly(w, i, DT); w.step(DT); w.events.clear();
    if (s % int(0.1 / DT + 0.5) == 0) { const auto &x = *w.planes[0].a, &y = *w.planes[1].a; const V3 d = y.pos - x.pos; const double R = d.len(); if (R < 1200) { const V3 u = d * (1 / R); aim += (x.R.out({1, 0, 0}).dot(u) + y.R.out({1, 0, 0}).dot(u)) * 0.5 * (R < 600 ? 1 : 0.4) * 0.1; } } // being behind him counts, having him behind counts against
    const bool A = w.alive(0) && !World::wingless(*w.planes[0].a), B = w.alive(1) && !World::wingless(*w.planes[1].a); if (!A || !B) { o.won = A && !B; o.lost = B && !A; break; } }
  o.hits = w.planes[0].hits; o.taken = w.planes[1].hits; const auto ruined = [&](int i) { return w.planes[i].a->dmg.engineDead || w.planes[i].a->dmg.elevator < 0.1; }; if (!o.won && !o.lost) { o.won = ruined(1) && !ruined(0); o.lost = ruined(0) && !ruined(1); }
  o.score = 1.0 * (o.won - o.lost) + 0.25 * std::tanh((o.hits - o.taken) / 25.0) + 0.15 * std::tanh(aim / 25); return o; }
template <class F> static void spread(int n, int threads, F f) { std::atomic<int> next{0}; std::vector<std::thread> t; for (int k = 0; k < threads; k++) t.emplace_back([&] { for (int i; (i = next++) < n;) f(i); }); for (auto &x : t) x.join(); }
static bool load(const char *p, Brain &b) { FILE *f = fopen(p, "r"); if (!f) return false; int n = 0; char head[64]; if (fscanf(f, "%63s %d", head, &n) != 2 || strcmp(head, "ww2pilot1") || n != Brain::N) { fclose(f); return false; } for (float &x : b.p) if (fscanf(f, "%f", &x) != 1) { fclose(f); return false; } fclose(f); return true; }
static void save(const char *p, const Brain &b) { FILE *f = fopen(p, "w"); if (!f) return; fprintf(f, "ww2pilot1 %d\n", Brain::N); for (int i = 0; i < Brain::N; i++) fprintf(f, "%.6g%c", b.p[i], i % 8 == 7 ? '\n' : ' '); fclose(f); }
static Result series(const Brain *a, const Brain *b, int n, int threads, uint64_t from, double skill) { std::vector<Result> r(n); spread(n, threads, [&](int i) { r[i] = fight(a, b, from + i, skill); }); Result o; for (auto &x : r) { o.score += x.score / n; o.won += x.won; o.lost += x.lost; o.hits += x.hits; o.taken += x.taken; } return o; }
int main(int c, char **v) {
  const int hw = std::max(1, int(std::thread::hardware_concurrency())); if (c > 2 && !strcmp(v[1], "test")) { Brain b; if (!load(v[2], b)) { puts("cannot read that pilot"); return 1; } const int n = c > 3 ? atoi(v[3]) : 400; for (double sk : {0.45, 0.75, 1.0}) { Result r = series(&b, nullptr, n, hw, 900000 + int(sk * 100) * 5000, sk), e = series(nullptr, nullptr, n, hw, 900000 + int(sk * 100) * 5000, sk); const int d = r.won + r.lost; const double p = d ? double(r.won) / d : 0, m = d ? 1.96 * std::sqrt(p * (1 - p) / d) : 0; printf("skill %.2f: trained %d, rules %d of %d fights (wins %.0f%% +- %.0f%% of the decided ones). Hits %d to %d. Rules against rules: %d-%d\n", sk, r.won, r.lost, n, p * 100, m * 100, r.hits, r.taken, e.won, e.lost); } return 0; }
  const double minutes = c > 1 ? atof(v[1]) : 10; const int threads = c > 2 ? atoi(v[2]) : hw; Brain mean, best; const char *in = c > 3 ? v[3] : "", *out = c > 4 ? v[4] : "trained.txt"; if (*in && load(in, mean)) printf("starting from %s\n", in); best = mean;
  constexpr int PAIRS = 12, FIGHTS = 8; const double sigma[2] = {0.12, 0.10}, rate[2] = {0.10, 0.06}; std::vector<Brain> past; Rng rng; rng.s = 0xBADC0FFEEull + uint64_t(std::chrono::system_clock::now().time_since_epoch().count() / 1000000000); double m1[Brain::N] = {}, m2[Brain::N] = {}; double bestScore = -9; if (*in) { Result r = series(&mean, nullptr, 96, threads, 500000, 0.85); bestScore = r.score; printf("so far: exam %d-%d, score %.3f\n", r.won, r.lost, r.score); fflush(stdout); } auto t0 = std::chrono::steady_clock::now(); auto gone = [&] { return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() / 60; };
  long total = 0; for (int gen = 1; gone() < minutes; gen++) { std::vector<std::array<float, Brain::N>> eps(PAIRS); for (auto &e : eps) for (float &x : e) x = float(rng.n()); std::vector<double> sc(2 * PAIRS * FIGHTS); const uint64_t base = 1000 + uint64_t(gen) * FIGHTS; const Brain old = past.empty() ? Brain() : past[size_t(rng.u() * past.size())]; const bool have = !past.empty();
    spread(2 * PAIRS * FIGHTS, threads, [&](int j) { const int q = j / FIGHTS, k = j % FIGHTS; Brain b = mean; const double sg = q % 2 ? -1 : 1; for (int i = 0; i < Brain::N; i++) b.p[i] += float(sg * sigma[i >= Brain::GENES] * eps[q / 2][i]); sc[j] = fight(&b, have && k % 3 == 2 ? &old : nullptr, base + k, 0.6 + 0.4 * (k % 2), 100, 1.0 / 120).score; }); total += 2 * PAIRS * FIGHTS;
    double g[Brain::N] = {}, avg = 0; for (int q = 0; q < PAIRS; q++) { double d = 0; for (int k = 0; k < FIGHTS; k++) { d += sc[2 * q * FIGHTS + k] - sc[(2 * q + 1) * FIGHTS + k]; avg += sc[2 * q * FIGHTS + k] + sc[(2 * q + 1) * FIGHTS + k]; } for (int i = 0; i < Brain::N; i++) g[i] += d / FIGHTS * eps[q][i] / (2 * PAIRS); } avg /= 2 * PAIRS * FIGHTS;
    for (int i = 0; i < Brain::N; i++) { m1[i] = 0.85 * m1[i] + 0.15 * g[i]; m2[i] = 0.98 * m2[i] + 0.02 * g[i] * g[i]; const double hat1 = m1[i] / (1 - std::pow(0.85, gen)), hat2 = m2[i] / (1 - std::pow(0.98, gen)); mean.p[i] = float(clampd(mean.p[i] * 0.999 + rate[i >= Brain::GENES] * hat1 / (std::sqrt(hat2) + 1e-6) * 0.5, -3, 3)); }
    if (gen % 10 == 0) { Result r = series(&mean, nullptr, 96, threads, 500000, 0.85); total += 96; printf("%5.1f min, round %d, %ld fights: practice %.3f, exam %d-%d, score %.3f%s\n", gone(), gen, total, avg, r.won, r.lost, r.score, r.score > bestScore ? "  <- best so far" : ""); fflush(stdout); if (r.score > bestScore) { bestScore = r.score; best = mean; save(out, best); past.push_back(mean); if (past.size() > 6) past.erase(past.begin()); } } }
  printf("%ld fights\n", total); return 0; }
