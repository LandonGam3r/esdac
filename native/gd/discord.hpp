// Discord presence: tells the Discord program on this computer what you are doing, over its local pipe. Nothing goes
// to the internet from here, and nothing is sent without an application ID. All waiting happens on its own thread.
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <mutex>
#include <string>
#include <thread>
#ifdef _WIN32
#include <windows.h>
#else
#include <poll.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#endif
class DiscordPresence : public godot::RefCounted {
  GDCLASS(DiscordPresence, godot::RefCounted)
  std::thread th; std::mutex mx; std::condition_variable cv; std::string id, want, sent; bool quit = false, fresh = false; std::atomic<int> state{0}, taken{0}, refused{0}; // 0 off, 1 looking for Discord, 2 connected
#ifdef _WIN32
  HANDLE h = INVALID_HANDLE_VALUE; bool isOpen() const { return h != INVALID_HANDLE_VALUE; }
  void shut() { if (isOpen()) CloseHandle(h); h = INVALID_HANDLE_VALUE; }
  bool open(int n) { wchar_t p[64]; swprintf(p, 64, L"\\\\?\\pipe\\discord-ipc-%d", n); h = CreateFileW(p, GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr); return isOpen(); }
  bool put(const std::string &b) { DWORD w = 0; return WriteFile(h, b.data(), DWORD(b.size()), &w, nullptr) && w == b.size(); }
  int waiting() { DWORD n = 0; return PeekNamedPipe(h, nullptr, 0, nullptr, &n, nullptr) ? int(n) : -1; }
  bool get(char *b, int n) { DWORD r = 0; while (n > 0) { if (!ReadFile(h, b, DWORD(n), &r, nullptr) || r == 0) return false; b += r; n -= int(r); } return true; }
  static long self() { return long(GetCurrentProcessId()); }
#else
  int h = -1; bool isOpen() const { return h >= 0; }
  void shut() { if (h >= 0) ::close(h); h = -1; }
  bool open(int n) { const char *d = getenv("XDG_RUNTIME_DIR"); sockaddr_un a{}; a.sun_family = AF_UNIX; snprintf(a.sun_path, sizeof a.sun_path, "%s/discord-ipc-%d", d ? d : "/tmp", n); h = socket(AF_UNIX, SOCK_STREAM, 0); if (h >= 0 && ::connect(h, reinterpret_cast<sockaddr *>(&a), sizeof a) == 0) return true; shut(); return false; }
  bool put(const std::string &b) { return send(h, b.data(), b.size(), MSG_NOSIGNAL) == ssize_t(b.size()); }
  int waiting() { pollfd p{h, POLLIN, 0}; if (poll(&p, 1, 0) <= 0) return 0; char c; const ssize_t n = recv(h, &c, 1, MSG_PEEK); return n > 0 ? 8 : -1; }
  bool get(char *b, int n) { while (n > 0) { const ssize_t r = recv(h, b, size_t(n), 0); if (r <= 0) return false; b += r; n -= int(r); } return true; }
  static long self() { return long(getpid()); }
#endif
  // one message: a number for the kind, the length, then the text, all in one write
  bool message(uint32_t op, const std::string &js) { std::string b(8, '\0'); const uint32_t n = uint32_t(js.size()); for (int i = 0; i < 4; i++) { b[size_t(i)] = char(op >> (8 * i)); b[size_t(4 + i)] = char(n >> (8 * i)); } return put(b + js); }
  // reads what Discord says; false when it hung up
  bool listen(int ms, bool one, std::string *out = nullptr) { for (int t = 0; t <= ms; t += 25) { int n; while ((n = waiting()) >= 8) { unsigned char q[8]; if (!get(reinterpret_cast<char *>(q), 8)) return false; const uint32_t op = q[0], len = q[4] | q[5] << 8 | q[6] << 16 | uint32_t(q[7]) << 24; if (len > 1 << 20) return false; std::string s(len, '\0'); if (len && !get(&s[0], int(len))) return false; if (op == 2) return false; if (op == 3) message(4, s); if (op == 1 && s.find("\"SET_ACTIVITY\"") != std::string::npos) { (s.find("\"ERROR\"") != std::string::npos ? refused : taken)++; } if (out) *out = s; if (one) return true; } if (n < 0) return false; if (t < ms) std::this_thread::sleep_for(std::chrono::milliseconds(25)); } return !one; }
  bool join(const std::string &app) { for (int n = 0; n < 10; n++) { if (!open(n)) continue; std::string r; if (message(0, "{\"v\":1,\"client_id\":\"" + app + "\"}") && listen(3000, true, &r) && r.find("READY") != std::string::npos) return true; shut(); } return false; }
  void work() { auto last = std::chrono::steady_clock::now() - std::chrono::hours(1); int nonce = 0; std::unique_lock<std::mutex> lk(mx); while (!quit) { const std::string app = id; lk.unlock(); bool ok = isOpen(); if (!ok) { state = 1; ok = join(app); if (ok) { std::lock_guard<std::mutex> g(mx); fresh = true; } } else ok = listen(0, false); if (!ok) shut(); state = ok ? 2 : 1; lk.lock(); if (quit) break;
      const auto now = std::chrono::steady_clock::now(); if (ok && fresh && !want.empty() && now - last > std::chrono::milliseconds(1500)) { const std::string a = want; fresh = false; last = now; lk.unlock(); if (!message(1, "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + std::to_string(self()) + ",\"activity\":" + a + "},\"nonce\":\"" + std::to_string(++nonce) + "\"}")) { shut(); state = 1; } lk.lock(); }
      cv.wait_for(lk, ok ? std::chrono::milliseconds(500) : std::chrono::milliseconds(20000), [&] { return quit; }); }
    lk.unlock(); if (isOpen()) { message(1, "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + std::to_string(self()) + "},\"nonce\":\"bye\"}"); listen(150, true); } shut(); state = 0; }
protected:
  static void _bind_methods() { using namespace godot; ClassDB::bind_method(D_METHOD("start", "app_id"), &DiscordPresence::start); ClassDB::bind_method(D_METHOD("stop"), &DiscordPresence::stop); ClassDB::bind_method(D_METHOD("accepted"), &DiscordPresence::accepted); ClassDB::bind_method(D_METHOD("rejected"), &DiscordPresence::rejected); ClassDB::bind_method(D_METHOD("show", "activity_json"), &DiscordPresence::show); ClassDB::bind_method(D_METHOD("status"), &DiscordPresence::status); }
public:
  ~DiscordPresence() { stop(); }
  void start(const godot::String &app) { stop(); if (app.length() < 15 || !app.is_valid_int()) return; id = app.utf8().get_data(); quit = false; state = 1; th = std::thread([this] { work(); }); }
  void stop() { { std::lock_guard<std::mutex> g(mx); quit = true; } cv.notify_all(); if (th.joinable()) th.join(); }
  void show(const godot::String &js) { std::lock_guard<std::mutex> g(mx); want = js.utf8().get_data(); fresh = true; }
  int status() const { return state; }
  int accepted() const { return taken; } int rejected() const { return refused; }
};
