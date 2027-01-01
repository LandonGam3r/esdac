// A fly-past as a microphone beside the runway hears it, to compare the synthesis with measured recordings in numbers.
// soundpass out.raw speed(m/s) rpm manifold(inHg) distance(m) seconds alpha(deg) [the numbers of Voice] | writes 22,050 Hz mono float; the aircraft passes halfway
#include <cstdio>
#include <cstdlib>
#include "../core/synth.hpp"
using namespace ww2;
int main(int n, char **v) {
  if (n < 8) return 1; const double V = atof(v[2]), rpm = atof(v[3]), map = atof(v[4]), D = atof(v[5]), T = atof(v[6]), al = atof(v[7]) / 57.29578, c = 340, H = 25, rate = 22050; const int N = 256; Voice vo; { double *p = &vo.late; for (int k = 8; k < n && k < 24; k++) p[k - 8] = atof(v[k]); } EngineSynth s(1, vo); float bang[12]; for (float &b : bang) b = 1; FILE *f = fopen(v[1], "wb"); double te0 = 0; bool first = true; std::vector<float> o(2 * N), m(N);
  for (int i = 0; i * N < T * rate; i++) { const double t = i * N / rate - T / 2; double te = t; for (int k = 0; k < 40; k++) te = t - std::hypot(V * te, D) / c; if (first) { te0 = te - N / rate; first = false; } const double pitch = (te - te0) / (N / rate); te0 = te; const double x = V * te, d = std::hypot(x, D);
    EngineSynth::Hear h; h.rpm = rpm; h.map = map; h.ias = V; h.bang = bang; h.ahead = -x / d; h.side = D / d * 0.9; h.pan = 0; h.dist = d; h.tip = std::hypot(PI * rpm * 0.479 / 60 * 3.404, V) / 335; h.echo = 2 * H * 1.7 / d / c; h.alpha = al; s.render(o.data(), N, rate / pitch, h); const double g = 30 / std::max(30.0, d); for (int k = 0; k < N; k++) m[k] = float((o[2 * k] + o[2 * k + 1]) * 0.5 * g); fwrite(m.data(), 4, N, f); }
  fclose(f); }
