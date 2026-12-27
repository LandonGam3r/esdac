/* The fictional island: ground height, forests, villages, clouds. The same numbers feed
 * the picture and the physics, so what you see is what you hit. No drawing here.
 * Map coordinates: east, north in metres; the airfield is at 0,0. */
(function (root, factory) { const m = factory(); if (typeof module === 'object' && module.exports) module.exports = m; else (root.WW = root.WW || {}).world = m; })
(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const N = 1024, CELL = 40, SIZE = N * CELL, HALF = SIZE / 2, FIELD_H = 24, RUNWAY = { half: 750, width: 46 };
  const cl = (x, a, b) => x < a ? a : x > b ? b : x, smooth = (a, b, x) => { x = cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };
  const h2 = (x, y) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
  function noise(x, y) { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g); const a = h2(i, j), b = h2(i + 1, j), c = h2(i, j + 1), d = h2(i + 1, j + 1); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
  function fbm(x, y, o) { let s = 0, a = 0.5, t = 0; for (let i = 0; i < o; i++) { s += a * noise(x, y); t += a; a *= 0.5; x = x * 2.03 + 17.1; y = y * 2.03 + 9.7; } return s / t; }
  function shape(e, n) {
    const d = Math.hypot(e / 17200, (n - 1500) / 14500), coast = 1 - d + (fbm(e / 4200 + 40, n / 4200, 4) - 0.5) * 0.62;
    const land = smooth(-0.02, 0.10, coast), hills = Math.pow(fbm(e / 5200, n / 5200 + 80, 5), 2.2);
    let h = -26 + land * (40 + 26 * fbm(e / 1500 + 7, n / 1500, 4) + 720 * hills * smooth(0.05, 0.55, coast) * smooth(2500, 8000, Math.hypot(e, n)));
    return h;
  }
  function create() {
    const H = new Float32Array(N * N), F = new Uint8Array(N * N * 4);
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const e = i * CELL - HALF, n = j * CELL - HALF; H[j * N + i] = shape(e, n) + (FIELD_H - shape(e, n)) * (1 - smooth(1500, 2900, Math.hypot(e * 1.25, n))); }
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const e = i * CELL - HALF, n = j * CELL - HALF, k = j * N + i, L = H[k - (i > 0)], R = H[k + (i < N - 1)], D = H[k - (j > 0 ? N : 0)], U = H[k + (j < N - 1 ? N : 0)];
      const nx = (L - R) / (2 * CELL), nn = (D - U) / (2 * CELL), l = 1 / Math.hypot(nx, nn, 1), steep = 1 - l;
      const f = smooth(0.53, 0.60, fbm(e / 1300 + 200, n / 1300 + 60, 4) + steep * 1.6) * smooth(1000, 1500, Math.hypot(e * 1.5, n)) * smooth(6, 14, H[k]);
      F[k * 4] = 127.5 + nx * l * 127.5; F[k * 4 + 1] = 127.5 + nn * l * 127.5; F[k * 4 + 2] = f * 255; F[k * 4 + 3] = cl(fbm(e / 700, n / 700 + 300, 3), 0, 1) * 255;
    }
    function sample(e, n) { const x = cl((e + HALF) / CELL, 0, N - 1.001), y = cl((n + HALF) / CELL, 0, N - 1.001), i = x | 0, j = y | 0, u = x - i, v = y - j, k = j * N + i; return (H[k] * (1 - u) + H[k + 1] * u) * (1 - v) + (H[k + N] * (1 - u) + H[k + N + 1] * u) * v; }
    const forest = (e, n) => { const i = cl(Math.round((e + HALF) / CELL), 0, N - 1), j = cl(Math.round((n + HALF) / CELL), 0, N - 1); return F[(j * N + i) * 4 + 2] / 255; };
    const height = (e, n) => Math.max(0, sample(e, n));
    /* houses, hangars */
    const boxes = [], rnd = (() => { let s = 77; return () => (s = (s * 16807) % 2147483647) / 2147483647; })();
    const villages = []; for (let t = 0; t < 400 && villages.length < 15; t++) { const e = (rnd() - 0.5) * 26000, n = (rnd() - 0.45) * 24000, h = sample(e, n); if (h > 12 && h < 130 && forest(e, n) < 0.2 && Math.hypot(e, n) > 2600 && villages.every(v => Math.hypot(v.e - e, v.n - n) > 3000)) villages.push({ e, n }); }
    for (const v of villages) { const a = rnd() * 3; for (let i = 0; i < 46; i++) { const s = (rnd() - 0.5) * 620 * (i % 3 ? 1 : 0.4), o = (i % 2 ? 1 : -1) * (13 + rnd() * rnd() * 130), e = v.e + s * Math.cos(a) - o * Math.sin(a), n = v.n + s * Math.sin(a) + o * Math.cos(a); boxes.push({ kind: 'house', e, n, h: sample(e, n), yaw: a + (rnd() > 0.7 ? 1.57 : 0), s: [7 + rnd() * 6, 5 + rnd() * 2.5, 6 + rnd() * 2], tint: rnd() }); } boxes.push({ kind: 'house', e: v.e, n: v.n + 20, h: sample(v.e, v.n + 20), yaw: a, s: [20, 11, 9], tint: 0.1 }, { kind: 'tower', e: v.e - 12 * Math.cos(a), n: v.n + 20 - 12 * Math.sin(a), h: sample(v.e, v.n), yaw: a, s: [6, 24, 6], tint: 0.1 }); }
    for (let i = 0; i < 4; i++) boxes.push({ kind: 'hangar', e: 235, n: -330 + i * 95, h: FIELD_H, yaw: 0, s: [38, 13, 46], tint: 0.5 });
    boxes.push({ kind: 'block', e: 175, n: 90, h: FIELD_H, yaw: 0, s: [11, 8, 13], tint: 0.9 }); for (let i = 0; i < 9; i++) boxes.push({ kind: 'house', e: 300 + (i % 3) * 26, n: 110 + ((i / 3) | 0) * 34, h: FIELD_H, yaw: 0, s: [8, 4, 20], tint: 0.6 });
    const parked = [0, 1, 2, 3, 4].map(i => ({ e: 128, n: -300 + i * 34 + (i > 2 ? 30 : 0), yaw: -1.57 + 0.0 }));
    /* fair-weather clouds: clusters of puffs with a flat base */
    const puffs = []; for (let c = 0; c < 105; c++) { const e = (rnd() - 0.5) * 44000, n = (rnd() - 0.5) * 44000, big = 260 + rnd() * rnd() * 900, base = 1350 + rnd() * 160, m = 9 + (big / 45 | 0); if (Math.hypot(e, n) < 1500) continue;
      for (let i = 0; i < m; i++) { const r = Math.sqrt(rnd()), t = rnd() * 6.283, up = Math.pow(rnd(), 1.3) * (1 - r * 0.8) * big * 0.75, z = big * (0.30 + rnd() * 0.28) * (1 - 0.35 * r); puffs.push({ e: e + Math.cos(t) * r * big, n: n + Math.sin(t) * r * big * 0.75, h: base + up + z * 0.45, r: z, lit: cl(0.35 + up / (big * 0.65) * 0.65 + (Math.cos(t - 2.4) * r) * 0.18, 0, 1), rot: rnd() * 6.28, kind: i % 4 }); } }
    return { H, F, N, CELL, HALF, FIELD_H, RUNWAY, height, sample, forest, boxes, parked, puffs, villages, hash: h2, noise };
  }
  return { create, RUNWAY, FIELD_H };
});
