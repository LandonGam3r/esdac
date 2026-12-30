// The dedicated host: no graphics, no aircraft of its own. It prints names and counts, never addresses, and writes no files.
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include "../net/udp.hpp"
#include "../core/version.hpp"
using namespace ww2; static volatile std::sig_atomic_t quit = 0;
int main(int n, char **v) {
  if (n > 1 && std::string(v[1]) == "--help") { printf("esdac-server [name] [most players] [port]\n"); return 0; }
  const std::string name = n > 1 ? net::tidy(v[1]) : "E.S.D.A.C. server"; const int most = n > 2 ? std::max(1, std::min(32, atoi(v[2]))) : 16, port = n > 3 ? atoi(v[3]) : Udp::PORT; std::signal(SIGINT, [](int) { quit = 1; }); std::signal(SIGTERM, [](int) { quit = 1; });
  World w; w.ground = [](double, double) { return -1e5; }; w.wx.wind = {-1, 1.5, 0}; w.wx.turbulence = 0.5; Udp u; if (!u.open(true, uint16_t(port))) { printf("Port %d is in use.\n", port); return 1; }
  net::Peer p(w, u); p.build = VERSION; p.dedicated = true; p.maxPlayers = most; p.host(name, int(std::chrono::system_clock::now().time_since_epoch().count() & 0x7fffffff)); printf("%s, version %s, room for %d players, port %d. Ctrl+C stops.\n", name.c_str(), VERSION, most, port); fflush(stdout);
  double sim = wallClock(); while (!quit) { const double now = wallClock(); if (now - sim > 0.5) sim = now - 0.5; while (sim + net::TICK <= now) { p.before(sim, now); w.step(net::TICK); w.events.clear(); sim += net::TICK; p.after(sim, now); } for (auto &q : p.notes) { printf("%s%s (%d here)\n", q.text.c_str(), q.k == net::Peer::Note::Join ? " joined" : "", p.players()); fflush(stdout); } p.notes.clear(); u.setSign(name + "  ·  " + std::to_string(p.players()) + " of " + std::to_string(most)); std::this_thread::sleep_for(std::chrono::milliseconds(p.players() ? 3 : 20)); }
  p.leave(); printf("Stopped.\n"); }
