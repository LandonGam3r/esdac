"""Builds the island. Writes game/world/*.bin and *.png. Run: python3 tools/world/make_world.py"""
import ctypes, heapq, json, os, subprocess
import numpy as np, cv2
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../game/world'); os.makedirs(OUT, exist_ok=True)
subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', '/tmp/erode.so', os.path.join(HERE, 'erode.c'), '-lm'], check=True)
L = ctypes.CDLL('/tmp/erode.so'); F = np.ctypeslib.ndpointer(np.float32); L.base.argtypes = [F, ctypes.c_int, ctypes.c_float]; L.droplets.argtypes = [F, ctypes.c_int, ctypes.c_int, ctypes.c_uint32]
L.noise_map.argtypes = [F, ctypes.c_int, ctypes.c_float, ctypes.c_float, ctypes.c_float, ctypes.c_int]; L.flow.argtypes = [F, ctypes.c_int, F, np.ctypeslib.ndpointer(np.int32)]; L.cloud3d.argtypes = [np.ctypeslib.ndpointer(np.uint8), ctypes.c_int]
N, CELL = 2048, 20.0; HALF = (N - 1) * CELL / 2; rng = np.random.default_rng(1944)
def noise(n, scale, ox, oy, o=5): a = np.zeros((n, n), np.float32); L.noise_map(a, n, scale, ox, oy, o); return a
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
H = np.zeros((N, N), np.float32); L.base(H, N, CELL); L.droplets(H, N, 2600000, 7); H = cv2.GaussianBlur(H, (0, 0), .8)
ax = (np.arange(N) * CELL - HALF).astype(np.float32); X, Z = np.meshgrid(ax, ax); FIELD = 32.0
# flatten the airfield and ease the ground around it
r = np.maximum(np.abs(X) / 1.0, np.abs(Z) / 1.12); k = 1 - smooth(1250, 2500, r); H = H * (1 - k) + FIELD * k
acc = np.zeros((N, N), np.float32); to = np.zeros((N, N), np.int32); L.flow(H, N, acc, to)
# rivers: follow the biggest streams to the sea and cut their beds
big = 4096; S = big / N; riv = np.zeros((big, big), np.uint8); river = acc > 5200; river &= (r > 1500); idx = np.flatnonzero(river)
ys, xs = np.divmod(idx, N); t = to.ravel()[idx]; bed = np.zeros((N, N), np.uint8)
for x, y, q in zip(xs, ys, t):
    if q < 0: continue
    y2, x2 = divmod(int(q), N); w = int(np.clip(np.sqrt(acc[y, x]) / 150, 1, 3)); cv2.line(riv, (int(x * S), int(y * S)), (int(x2 * S), int(y2 * S)), 255, w, cv2.LINE_AA); cv2.line(bed, (int(x), int(y)), (x2, y2), 255, 1)
riv = cv2.GaussianBlur(riv, (0, 0), 1.6); near = cv2.distanceTransform(255 - bed, cv2.DIST_L2, 5) * CELL; H -= np.where(H > 0, 3.2 * np.exp(-(near / 45) ** 2), 0).astype(np.float32)
wet = np.exp(-near / 170) * (H > 0); gy, gx = np.gradient(H, CELL); slope = np.hypot(gx, gy)
# villages where the ground is gentle, and roads that prefer easy slopes
vill = []; tries = 0
while len(vill) < 24 and tries < 6000:
    tries += 1; i, j = rng.integers(60, N - 60, 2); x, z = ax[i], ax[j]
    if H[j, i] < 9 or H[j, i] > 170 or slope[j, i] > .07 or max(abs(x), abs(z)) < 2700 or near[j, i] < 90: continue
    if all(np.hypot(x - v[0], z - v[1]) > 3100 for v in vill): vill.append((float(x), float(z), float(rng.uniform(.6, 1.6))))
C = 8; h8 = H[::C, ::C]; s8 = slope[::C, ::C]; b8 = near[::C, ::C]; M = h8.shape[0]; cost = 1 + s8 * 34 + np.where(h8 < 3, 500, 0) + np.where(b8 < 60, 5, 0) + np.where((np.maximum(abs(X), abs(Z)) < 1750)[::C, ::C], 90, 0); used = np.ones_like(cost)
def path(a, b):
    a, b = [tuple(int(round((v + HALF) / CELL / C)) for v in p) for p in (a, b)]; D = {a: 0.}; P = {}; q = [(0., a)]
    while q:
        _, c = heapq.heappop(q)
        if c == b: break
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1), (2, 1), (1, 2), (-1, 2), (-2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1)):
            n = (c[0] + dx, c[1] + dy)
            if not (0 <= n[0] < M and 0 <= n[1] < M): continue
            d = D[c] + np.hypot(dx, dy) * (cost[n[1], n[0]] * used[n[1], n[0]])
            if d < D.get(n, 1e18): D[n] = d; P[n] = c; heapq.heappush(q, (d + np.hypot(n[0] - b[0], n[1] - b[1]) * .4, n))
    o = [b]
    while o[-1] in P: o.append(P[o[-1]])
    for x, y in o: used[y, x] = .42
    return o[::-1]
gate = (330., 1500.); pts = [gate] + [(v[0], v[1]) for v in vill]; links = set()
for i in range(len(pts)):
    for j in sorted(range(len(pts)), key=lambda j: np.hypot(pts[i][0] - pts[j][0], pts[i][1] - pts[j][1]))[1:4]: links.add((min(i, j), max(i, j)))
def curve(o):
    p = np.array(o, float) * CELL * C - HALF
    for _ in range(3): p = np.vstack([p[:1], *[np.vstack([.75 * a + .25 * b, .25 * a + .75 * b]) for a, b in zip(p[:-1], p[1:])], p[-1:]])
    return p
road = np.full((big, big), 255, np.uint8); roads = []; PX = (N * CELL) / big
def topx(p): return ((np.asarray(p) + HALF) / PX * 16).astype(np.int32)
for i, j in links:
    p = curve(path(pts[i], pts[j])); roads.append(p); cv2.polylines(road, [topx(p)], False, 0, 1, cv2.LINE_AA, 4)
p = curve([tuple((np.array(q) + HALF) / CELL / C) for q in (gate, (330., 1250.), (300., 900.))]); roads.append(p); cv2.polylines(road, [topx(p)], False, 0, 1, cv2.LINE_AA, 4)
up = cv2.resize(road, None, fx=1, fy=1); dist = cv2.distanceTransform((up > 128).astype(np.uint8), cv2.DIST_L2, 5) * PX; rd = np.clip(dist / 80, 0, 1)
# woods: on slopes, hilltops and wet corners, never on the airfield
nf = noise(N, CELL / 1250, 200, 60, 5) + .30 * np.clip(slope, 0, .4) + .05 * smooth(120, 260, H); woods = smooth(.565, .600, nf) * smooth(1450, 1900, r) * smooth(5, 12, H)
for v in vill: woods *= smooth(260, 520, np.hypot(X - v[0], Z - v[1]))
rd2 = cv2.resize(rd, (N, N), interpolation=cv2.INTER_AREA); woods *= smooth(.12, .25, rd2); vmask = np.zeros((N, N), np.float32)
houses = []; dw = cv2.resize(dist, (N, N), interpolation=cv2.INTER_AREA)
def hat(x, z): return float(H[int(np.clip((z + HALF) / CELL, 0, N - 1)), int(np.clip((x + HALF) / CELL, 0, N - 1))])
for v in vill:
    vmask = np.maximum(vmask, 1 - smooth(60, 330 * v[2], np.hypot(X - v[0], Z - v[1]))); placed = []; want = int(42 * v[2] ** 1.5)
    for _ in range(9000):
        if len(placed) >= want: break
        rad = abs(rng.normal(0, 150 * v[2])); a = rng.uniform(0, 6.283); x, z = v[0] + rad * np.cos(a), v[1] + rad * np.sin(a); i, j = int((x + HALF) / PX), int((z + HALF) / PX)
        if not (4 < i < big - 5 and 4 < j < big - 5): continue
        d = dist[j, i]
        if d < 11 or d > (32 if rng.random() < .8 else 75) or hat(x, z) < 4: continue
        g = np.array([dist[j, i + 2] - dist[j, i - 2], dist[j + 2, i] - dist[j - 2, i]]); yaw = np.arctan2(g[0], g[1]) if np.hypot(*g) > 1e-3 else a
        if all(np.hypot(x - q[0], z - q[1]) > 15 for q in placed): placed.append((x, z)); houses.append([x, z, yaw + rng.normal(0, .06), int(rng.choice([0, 0, 0, 1, 1, 2])), float(rng.random())])
    houses.append([v[0] + 38, v[1] + 34, float(rng.uniform(0, 3)), 3, .5])
for _ in range(330): # farms
    x, z = rng.uniform(-HALF * .9, HALF * .9, 2); i, j = int((x + HALF) / CELL), int((z + HALF) / CELL)
    if H[j, i] > 8 and slope[j, i] < .12 and woods[j, i] < .1 and r[j, i] > 2300 and 25 < dw[j, i] < 420:
        y = rng.uniform(0, 3.14)
        for k, (dx, dz, t) in enumerate(((0, 0, 0), (26, 4, 4), (-4, 27, 4), (24, 30, 4))[:rng.integers(2, 5)]): houses.append([x + dx * np.cos(y) + dz * np.sin(y), z - dx * np.sin(y) + dz * np.cos(y), y + (k % 2) * 1.57, t, float(rng.random())])
H.astype(np.float32); q = np.clip((H + 100) * 64, 0, 65535).astype('<u2'); q.tofile(f'{OUT}/height.bin')
var = noise(N, CELL / 640, 9, 300, 4); np.dstack([woods * 255, wet * 255, np.clip(vmask, 0, 1) * 255, np.clip(var, 0, 1) * 255]).astype(np.uint8).tofile(f'{OUT}/cover.bin')
np.dstack([rd * 255, riv]).astype(np.uint8).tofile(f'{OUT}/lines.bin'); json.dump({'n': N, 'cell': CELL, 'big': big, 'field_h': FIELD, 'villages': vill, 'houses': [[round(float(a), 3) for a in h] for h in houses]}, open(f'{OUT}/places.json', 'w'))
c = np.zeros((128, 128, 128, 2), np.uint8); L.cloud3d(c, 128); c.tofile(f'{OUT}/cloud3d.bin')
# cloud map: R where cumulus grow, G how tall, B thin high cloud. It tiles.
n = 1024; f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.rfftfreq(n)[None] ** 2; f[0, 0] = 1
def band(p, lo, hi, s): g = np.random.default_rng(s); w = np.fft.rfft2(g.normal(size=(n, n))); k = np.sqrt(f) * n; w *= (k ** -p) * (k > lo) * (k < hi); a = np.fft.irfft2(w, (n, n)); return (a - a.mean()) / a.std()
a = band(.4, 6, 26, 1) + .55 * band(1, 1, 6, 2); t = band(1, 2, 14, 4); ci = np.abs(band(1.2, 2, 200, 5)); np.dstack([np.clip(.5 + a * .20, 0, 1), np.clip(.5 + t * .2, 0, 1), np.clip(ci * .4, 0, 1)]).__mul__(255).astype(np.uint8).tofile(f'{OUT}/cloudmap.bin')
hs = np.clip((gx * -.7 + gy * .7) * 2.2 + .72, 0, 1); im = np.dstack([.35 + .1 * wet, .55 - .2 * woods, .38 - .2 * woods]) * hs[..., None]; im[H <= 0] = (.45, .28, .12); im = cv2.resize(im.astype(np.float32), (1024, 1024), interpolation=cv2.INTER_AREA); l = cv2.resize(rd, (1024, 1024), interpolation=cv2.INTER_AREA); im[l < .12] = (.6, .8, .9); im[cv2.resize(riv, (1024, 1024), interpolation=cv2.INTER_AREA) > 60] = (.8, .5, .2); cv2.imwrite('/tmp/map.png', im * 255); print(len(vill), 'villages', len(houses), 'buildings', len(roads), 'roads; height', H.min(), H.max())
nl = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1); np.dstack([127.5 - gx * nl * 127.5, 127.5 - gy * nl * 127.5]).astype(np.uint8).tofile(f'{OUT}/normal.bin')
