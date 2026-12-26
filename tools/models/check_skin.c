// Finds places where you could look through a model: seen from outside, the nearest surface must face the viewer.
// gcc -O3 -march=native check_skin.c -lm -o check_skin ; ./check_skin tris.bin   (float32 x9 + int32 part per triangle)
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#define S 700
typedef struct { float v[9]; int part; } T;
static float zb[S*S]; static int id[S*S];
int main(int c, char** a) {
  FILE* f = fopen(a[1], "rb"); fseek(f, 0, 2); long n = ftell(f) / sizeof(T); rewind(f); T* t = malloc(n * sizeof(T)); if (fread(t, sizeof(T), n, f) != (size_t)n) return 1;
  static long bad[256], tot[256]; static double pos[256][3]; long B = 0, A = 0; int NV = 60;
  for (int k = 0; k < NV; k++) { if (c > 2 && k >= NV * 0.45) break; // buildings: seen from above only
    double y = 1 - 2 * (k + .5) / NV, r = sqrt(1 - y*y), p = k * 2.399963; double d[3] = {r*cos(p), y, r*sin(p)}; // direction towards the viewer
    double u[3] = {d[2], 0, -d[0]}, l = hypot(u[0], u[2]); u[0] /= l; u[2] /= l; double w[3] = {d[1]*u[2]-d[2]*u[1], d[2]*u[0]-d[0]*u[2], d[0]*u[1]-d[1]*u[0]};
    for (int i = 0; i < S*S; i++) zb[i] = -1e9, id[i] = -1;
    for (long i = 0; i < n; i++) { double q[3][3]; for (int j = 0; j < 3; j++) { float* v = t[i].v + 3*j; q[j][0] = (v[0]*u[0]+v[1]*u[1]+v[2]*u[2]) * 55 + S/2; q[j][1] = (v[0]*w[0]+v[1]*w[1]+v[2]*w[2]) * 55 + S/2; q[j][2] = v[0]*d[0]+v[1]*d[1]+v[2]*d[2]; }
      double ar = (q[1][0]-q[0][0])*(q[2][1]-q[0][1]) - (q[2][0]-q[0][0])*(q[1][1]-q[0][1]); if (fabs(ar) < 1e-9) continue;
      int x0 = fmax(0, floor(fmin(q[0][0], fmin(q[1][0], q[2][0])))), x1 = fmin(S-1, ceil(fmax(q[0][0], fmax(q[1][0], q[2][0])))), y0 = fmax(0, floor(fmin(q[0][1], fmin(q[1][1], q[2][1])))), y1 = fmin(S-1, ceil(fmax(q[0][1], fmax(q[1][1], q[2][1]))));
      for (int yy = y0; yy <= y1; yy++) for (int x = x0; x <= x1; x++) { double e1 = ((q[1][0]-x)*(q[2][1]-yy)-(q[2][0]-x)*(q[1][1]-yy))/ar, e2 = ((q[2][0]-x)*(q[0][1]-yy)-(q[0][0]-x)*(q[2][1]-yy))/ar, e3 = 1-e1-e2; if (e1 < 0 || e2 < 0 || e3 < 0) continue; double z = e1*q[0][2]+e2*q[1][2]+e3*q[2][2]; if (z > zb[yy*S+x] + 1e-5) zb[yy*S+x] = z, id[yy*S+x] = ar > 0 ? (int)i : -2 - (int)i; } }
    for (int i = 0; i < S*S; i++) { if (id[i] == -1) continue; int b = id[i] >= 0; long j = b ? id[i] : -2 - id[i]; int P = t[j].part & 255; int two = t[j].part >> 8; tot[P]++; A++; if (b && !two) { if (getenv("SKIN_LIST")) printf("@ %d %.1f %.1f %.1f\n", P, t[j].v[0], t[j].v[1], t[j].v[2]); bad[P]++; B++; for (int m = 0; m < 3; m++) pos[P][m] += t[j].v[m]; } }
  }
  for (int p = 0; p < 256; p++) if (tot[p]) printf("%d %ld %ld %.2f %.2f %.2f\n", p, bad[p], tot[p], bad[p] ? pos[p][0]/bad[p] : 0, bad[p] ? pos[p][1]/bad[p] : 0, bad[p] ? pos[p][2]/bad[p] : 0);
  fprintf(stderr, "see-through share %.3f%%\n", 100.0*B/A); return 0; }
