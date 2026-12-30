// The real line: UDP on Windows and Linux. The only file that ever touches a network address. Addresses stay in this
// object's memory while a connection lasts; they are never written, shown or passed on. Everyone else gets a number.
#pragma once
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#else
#include <arpa/inet.h>
#include <netdb.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
#endif
#include <atomic>
#include <cstring>
#include <chrono>
#include <mutex>
#include <thread>
#include "../core/net.hpp"
namespace ww2 {
inline double wallClock() { static const auto t0 = std::chrono::steady_clock::now(); return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() + 10; }
class Udp : public net::Link {
#ifdef _WIN32
  using Sock = SOCKET; static constexpr Sock NONE = INVALID_SOCKET; static void shut(Sock s) { closesocket(s); }
  static bool ready() { static const bool ok = [] { WSADATA d; return WSAStartup(MAKEWORD(2, 2), &d) == 0; }(); return ok; }
#else
  using Sock = int; static constexpr Sock NONE = -1; static void shut(Sock s) { ::close(s); } static bool ready() { return true; }
#endif
  using Key = std::pair<uint32_t, uint16_t>;
  Sock s = NONE; std::thread ear; std::atomic<bool> stop{false}; std::mutex mx; std::deque<net::Datagram> in; std::map<Key, int> number; std::map<int, Key> where; std::map<int, bool> held; int next = 1; std::string sign, code, wanted; int answered = -1; std::map<int, std::string> seen; bool hosting = false;
  static sockaddr_in to(const Key &k) { sockaddr_in a{}; a.sin_family = AF_INET; a.sin_addr.s_addr = k.first; a.sin_port = k.second; return a; }
  int numberOf(const Key &k) { auto i = number.find(k); if (i != number.end()) return i->second; if (number.size() > 4000) for (auto q = where.begin(); q != where.end(); ++q) if (!held.count(q->first)) { number.erase(q->second); where.erase(q); break; } /* the oldest stranger makes room, never a player */ number[k] = next; where[next] = k; return next++; }
  void raw(const Key &k, const void *p, size_t n) { sockaddr_in a = to(k); ::sendto(s, static_cast<const char *>(p), int(n), 0, reinterpret_cast<sockaddr *>(&a), sizeof a); }
  void listen() { uint8_t b[1500]; while (!stop) { sockaddr_in a{}; socklen_t l = sizeof a; const auto n = ::recvfrom(s, reinterpret_cast<char *>(b), sizeof b, 0, reinterpret_cast<sockaddr *>(&a), &l); if (n <= 0) continue; const double at = wallClock(); const Key k{a.sin_addr.s_addr, a.sin_port}; std::lock_guard<std::mutex> g(mx);
      if (n >= 2 && b[0] == 0xE6) { // looking for games on the home network
        if (b[1] == 3 && hosting && code.size() == 8 && n == 10 && std::memcmp(b + 2, code.data(), 8) == 0) { std::string r = "\xE6\x04" + code; raw(k, r.data(), r.size()); } else if (b[1] == 4 && !hosting && wanted.size() == 8 && n == 10 && std::memcmp(b + 2, wanted.data(), 8) == 0) answered = numberOf(k); else if (b[1] == 1 && hosting && !sign.empty()) { std::string r = std::string("\xE6\x02") + sign; raw(k, r.data(), r.size()); } else if (b[1] == 2 && !hosting && n < 120 && seen.size() < 30) { const std::string t(reinterpret_cast<char *>(b) + 2, size_t(n) - 2); std::string c; for (unsigned char x : t) if (x >= 32 && x != 127 && x != '[' && x != ']') c += char(x); seen[numberOf(k)] = c; } continue; }
      if (hosting || number.count(k)) if (in.size() < 4000) in.push_back({numberOf(k), net::Bytes(b, b + n), at}); } }
public:
  static constexpr uint16_t PORT = 47150;
  ~Udp() override { close(); }
  bool open(bool host, uint16_t port = PORT) { close(); if (!ready()) return false; s = ::socket(AF_INET, SOCK_DGRAM, 0); if (s == NONE) return false; hosting = host; int on = 1; setsockopt(s, SOL_SOCKET, SO_BROADCAST, reinterpret_cast<const char *>(&on), sizeof on);
#ifdef _WIN32
    DWORD ms = 200; setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char *>(&ms), sizeof ms); BOOL off = FALSE; DWORD r = 0; WSAIoctl(s, _WSAIOW(IOC_VENDOR, 12), &off, sizeof off, nullptr, 0, &r, nullptr, nullptr); // a closed port at the other side must not end our own socket
#else
    timeval tv{0, 200000}; setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
#endif
    sockaddr_in a{}; a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_ANY); a.sin_port = htons(host ? port : 0); if (::bind(s, reinterpret_cast<sockaddr *>(&a), sizeof a) != 0) { shut(s); s = NONE; return false; } stop = false; ear = std::thread([this] { listen(); }); return true; }
  void close() { stop = true; if (ear.joinable()) ear.join(); if (s != NONE) shut(s); s = NONE; in.clear(); number.clear(); where.clear(); held.clear(); seen.clear(); sign.clear(); code.clear(); wanted.clear(); answered = -1; }
  bool isOpen() const { return s != NONE; }
  void setSign(const std::string &t) { std::lock_guard<std::mutex> g(mx); sign = t.substr(0, 100); } // what others on the home network read when they look for games
  void look(uint16_t port = PORT) { if (s == NONE) return; const uint8_t q[2] = {0xE6, 1}; for (uint32_t a : {uint32_t(INADDR_BROADCAST), uint32_t(INADDR_LOOPBACK)}) raw({htonl(a), htons(port)}, q, 2); }
  // an invite code: only the game that has it answers, and only to who knows it
  void setCode(const std::string &t) { std::lock_guard<std::mutex> g(mx); code = t; }
  void seek(const std::string &t, uint16_t port = PORT) { if (s == NONE || t.size() != 8) return; { std::lock_guard<std::mutex> g(mx); if (wanted != t) answered = -1; wanted = t; } const std::string q = "\xE6\x03" + t; for (uint32_t a : {uint32_t(INADDR_BROADCAST), uint32_t(INADDR_LOOPBACK)}) raw({htonl(a), htons(port)}, q.data(), q.size()); }
  int sought() { std::lock_guard<std::mutex> g(mx); return answered; }
  std::map<int, std::string> found() { std::lock_guard<std::mutex> g(mx); return seen; }
  // a computer by the name or address the player typed; returns its number, or -1
  int reach(const std::string &host, uint16_t port = PORT) { addrinfo h{}, *r = nullptr; h.ai_family = AF_INET; h.ai_socktype = SOCK_DGRAM; if (!ready() || getaddrinfo(host.c_str(), nullptr, &h, &r) != 0 || !r) return -1; const Key k{reinterpret_cast<sockaddr_in *>(r->ai_addr)->sin_addr.s_addr, htons(port)}; freeaddrinfo(r); std::lock_guard<std::mutex> g(mx); return numberOf(k); }
  void send(int c, const net::Bytes &b) override { Key k; { std::lock_guard<std::mutex> g(mx); auto i = where.find(c); if (i == where.end()) return; k = i->second; } if (s != NONE) raw(k, b.data(), b.size()); }
  bool recv(net::Datagram &d) override { std::lock_guard<std::mutex> g(mx); if (in.empty()) return false; d = std::move(in.front()); in.pop_front(); return true; }
  void hold(int c) override { std::lock_guard<std::mutex> g(mx); held[c] = true; }
  void drop(int c) override { std::lock_guard<std::mutex> g(mx); held.erase(c); }
};
}
