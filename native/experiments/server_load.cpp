// How much computer does the dedicated host need? Real clients over the loopback line, each with a computer pilot, against a running esdac_server.
// server_load <clients> <seconds> <server pid> [port]
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include "../core/ai.hpp"
#include "../core/p51d_data.hpp"
#include "../core/version.hpp"
#include "../net/udp.hpp"
using namespace ww2; struct Pc { World w; Udp u; std::unique_ptr<net::Peer> p; AiPilot ai; };
static double cpu(int pid) { std::ifstream f("/proc/" + std::to_string(pid) + "/stat"); std::string s; std::getline(f, s); std::istringstream i(s.substr(s.rfind(')') + 2)); std::string t; for (int k = 0; k < 11; k++) i >> t; double a, b; i >> a >> b; return (a + b) / 100; }
static long mem(int pid) { std::ifstream f("/proc/" + std::to_string(pid) + "/status"); std::string s; while (std::getline(f, s)) if (s.rfind("VmRSS", 0) == 0) return atol(s.c_str() + 6); return 0; }
int main(int, char **v) {
  const int n = atoi(v[1]), secs = atoi(v[2]), pid = atoi(v[3]), port = v[4] ? atoi(v[4]) : Udp::PORT; const AircraftData D = p51d(); std::vector<std::unique_ptr<Pc>> all;
  for (int i = 0; i < n; i++) { auto c = std::make_unique<Pc>(); c->w.ground = [](double, double) { return 0.0; }; c->w.add(D, i % 2); auto &a = *c->w.planes[0].a; a.place(i % 2 ? 2500 : -2500, i * 120.0, 3000 + i * 20, 150, i % 2 ? PI : 0); a.sys.detail = false; c->u.open(false); c->p = std::make_unique<net::Peer>(c->w, c->u); c->p->build = VERSION; c->p->join(c->u.reach("127.0.0.1", uint16_t(port)), "Bot", i % 2, net::dice()); c->ai.rng.s = i + 5; all.push_back(std::move(c)); }
  double sim = wallClock(), t0 = 0, c0 = 0; const double start = sim; double behind = 0; while (wallClock() - start < secs + 6) { const double now = wallClock(); behind = std::max(behind, now - sim); while (sim + net::TICK <= now) { for (auto &c : all) { c->ai.fly(c->w, 0, net::TICK); c->p->before(sim, now); c->w.step(net::TICK); c->w.events.clear(); c->p->after(sim, now); } sim += net::TICK; } if (!t0 && now - start > 6) { t0 = now; c0 = cpu(pid); } std::this_thread::sleep_for(std::chrono::milliseconds(4)); }
  int in = 0; double up = 0, down = 0; for (auto &c : all) { in += c->p->stage == net::Peer::In; up += c->p->quality.up; down += c->p->quality.down; } printf("%d clients, %d connected: server %.1f%% of a core, %.1f MB; each client sends %.0f and receives %.0f kbit/s; server sends %.2f Mbit/s; test ran %.2f s behind at worst\n", n, in, 100 * (cpu(pid) - c0) / (wallClock() - t0), mem(pid) / 1024.0, up / n, down / n, down / 1000, behind); }
