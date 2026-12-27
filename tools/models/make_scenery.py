"""Trees, houses, church, barns, hangar, control tower and huts, with their painted textures."""
import os, sys, numpy as np, cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from meshlib import Mesh
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game'); rng = np.random.default_rng(12)
# ---- leaves: four clusters of twigs and leaves on one sheet
S = 1024; ss = 2; leaf = np.zeros((S * ss, S * ss, 4), np.float32); leaf[..., :3] = (.10, .20, .12)
def ell(c, a, l, w, col): t = np.linspace(0, 6.283, 13)[:-1]; e = np.c_[np.cos(t) * l, np.sin(t) * w * (1 - .35 * np.cos(t))]; R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]); cv2.fillPoly(leaf, [np.round((e @ R.T + c) * 16).astype(np.int32)], (*col, 1.), cv2.LINE_AA, 4)
for q in range(4):
    cx, cy = (q % 2 + .5) * S, (q // 2 + .5) * S
    for br in range(26):
        a = br / 26 * 6.283 + rng.normal(0, .15); L = rng.uniform(.55, .92) * S * .5; p = np.array([cx, cy]) + rng.normal(0, 40, 2); e = p + np.array([np.cos(a), np.sin(a)]) * L * .8; cv2.line(leaf, tuple(np.round(p * 16).astype(int)), tuple(np.round(e * 16).astype(int)), (.10, .13, .17, 1.), 5, cv2.LINE_AA, 4)
        for _ in range(34): t = rng.random() ** .7; c = p + (e - p) * t + rng.normal(0, 34, 2) * (1.2 - t * .5); r = np.hypot(*(c - (cx, cy))); 
        for _ in range(40):
            t = rng.random() ** .7; c = p + (e - p) * t + rng.normal(0, 46, 2)
            if np.hypot(*(c - (cx, cy))) > S * .475: continue
            v = rng.uniform(.62, 1.25); ell(c, a + rng.choice([-1, 1]) * rng.uniform(.3, 1.3), rng.uniform(17, 31), rng.uniform(9, 15), (np.array([.050, .165, .088]) + rng.normal(0, .012, 3)) * v)
leaf = cv2.resize(leaf, (S, S), interpolation=cv2.INTER_AREA); al = leaf[..., 3]; k = cv2.GaussianBlur(leaf, (0, 0), 9); m = al < .5; leaf[m, :3] = (k[..., :3] / np.maximum(k[..., 3:], .05))[m] * .9 if False else leaf[m, :3]; srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, 1) ** (1 / 2.4) - .055)
cv2.imwrite(f'{G}/textures/leaves.png', np.clip(np.dstack([srgb(leaf[..., :3]), np.clip(al * 1.15, 0, 1)]) * 255, 0, 255).astype(np.uint8))
def tree(M, name, blobs, trunk, cards, big, sd):
    r = np.random.default_rng(sd); cen = np.array([0, .60, 0]); br = (.55, .5, .45, 1)
    M.tube(name, 'bark', [[0, -.02, 0], [.004, trunk * .5, .003], [0, trunk, 0], [.01, .62, .01]], [.030, .021, .017, .006], 7, 6., br)
    for b in blobs[:7]: M.tube(name, 'bark', [[0, trunk * r.uniform(.75, 1.1), 0], np.array(b[:3]) * .55 + [0, .22, 0], b[:3]], [.011, .007, .002], 4, 6., br, cap=False)
    w = np.array([b[3] ** 2 for b in blobs]); w /= w.sum()
    for i in range(cards):
        b = blobs[r.choice(len(blobs), p=w)]; d = r.normal(size=3); d[1] = d[1] * .9 + .18; d /= np.linalg.norm(d); p = np.array(b[:3]) + d * b[3] * r.uniform(.62, 1.0) * np.array([1, .85, 1]); f = d + r.normal(0, .42, 3); f /= np.linalg.norm(f); u = np.cross(f, r.normal(size=3)); u /= np.linalg.norm(u); v = np.cross(f, u); h = big * r.uniform(.8, 1.2) / 2; q = r.integers(4); o = np.array([q % 2, q // 2]) * .5; uv = [o + [0, .5], o + [.5, .5], o + [.5, 0], o]; P = [p - u * h - v * h, p + u * h - v * h, p + u * h + v * h, p - u * h + v * h]
        n = [];
        for c in P: a = (c - np.array(b[:3])) / b[3] * .65 + (c - cen) * 1.5; n.append(a / (np.linalg.norm(a) + 1e-9))
        ao = np.clip(.42 + .75 * np.linalg.norm((p - cen) * [1, .8, 1]) / .45 * .62 + .28 * (p[1] - .45), .30, 1.0); M.add(name, 'leaf', P, n, uv, [0, 1, 2, 0, 2, 3], (ao, r.uniform(.85, 1.15), r.random(), 1))
def crown(M, name, blobs, sd, seg=7):
    r = np.random.default_rng(sd); P = []; 
    for i, el in enumerate(np.linspace(-1.15, 1.5, 5)):
        row = []
        for a in np.linspace(0, 2 * np.pi, seg + 1)[:-1]:
            d = np.array([np.cos(a) * np.cos(el), np.sin(el), np.sin(a) * np.cos(el)]); o = np.array([0, .60, 0]); t = 0
            for b in blobs: c = np.array(b[:3]) - o; k = c @ d; D = k * k - c @ c + b[3] ** 2; t = max(t, k + np.sqrt(D) if D > 0 else 0)
            row.append(o + d * max(t, .12) * .97)
        P.append(row + row[:1])
    ro = np.arange(5)[:, None] * np.ones(seg + 1); M.grid(name, 'crown', P, np.dstack([np.tile(np.linspace(0, 3, seg + 1), (5, 1)), ro / 2.]), col=np.dstack([.42 + .14 * ro, np.ones_like(ro), np.zeros_like(ro), np.ones_like(ro)]))
T = Mesh(); oak = [(.0, .66, .0, .30), (.24, .56, .06, .21), (-.22, .58, .10, .22), (.05, .54, -.25, .21), (-.06, .56, .26, .20), (.14, .80, .08, .18), (-.13, .82, -.08, .17), (.22, .47, -.18, .14), (-.24, .46, -.12, .15)]; ash = [(.0, .74, .0, .22), (.13, .60, .05, .18), (-.13, .62, -.05, .18), (.02, .48, .14, .17), (-.03, .50, -.14, .17), (.03, .88, .02, .12), (.0, .36, .0, .16)]
for n, b, tr, s in (('oak', oak, .30, 3), ('ash', ash, .24, 9)): tree(T, n + '_near', b, tr, 170, .30, s); tree(T, n + '_mid', b, tr, 40, .50, s + 1); crown(T, n + '_far', b, s)
T.save(f'{G}/models/raw/trees.bin')
# ---- building textures: one 2048 sheet of 4 x 4 tiles, 6.4 m a tile
B = 2048; t = B // 4; at = np.zeros((B, B, 3), np.float32); hgt = np.zeros((B, B), np.float32)
def nz(n, s, k): return cv2.resize(np.random.default_rng(k).random((max(2, n // s),) * 2).astype(np.float32), (n, n), interpolation=cv2.INTER_CUBIC)
yy, xx = np.mgrid[0:t, 0:t].astype(np.float32); m = t / 6.4
def brick(a, b, k):
    bh, bw = 6., 18.; r = np.floor(yy / bh); u = xx + (r % 2) * bw / 2; c = np.floor(u / bw); v = np.random.default_rng(k).random((200, 60)).astype(np.float32)[r.astype(int) % 200, c.astype(int) % 60]; mort = ((yy % bh) < 1.0) | ((u % bw) < 1.0); o = np.array(a, np.float32) * (1 - v[..., None]) + np.array(b, np.float32) * v[..., None]; o[mort] = (.30, .33, .36); return o * (.82 + .3 * nz(t, 40, k))[..., None], np.where(mort, 0, .5)
def plaster(c, k): return np.array(c, np.float32) * (.86 + .20 * nz(t, 60, k) + .08 * nz(t, 6, k + 1))[..., None], np.zeros((t, t), np.float32)
def tiles(a, b, k, h=11., w=13.): r = np.floor(yy / h); u = xx + (r % 2) * w / 2; v = np.random.default_rng(k).random((99, 99)).astype(np.float32)[r.astype(int) % 99, np.floor(u / w).astype(int) % 99]; s = (yy % h) / h; o = (np.array(a, np.float32) * (1 - v[..., None]) + np.array(b, np.float32) * v[..., None]) * (.62 + .45 * s)[..., None]; o[(u % w) < 1] *= .55; o *= (.75 + .45 * nz(t, 50, k))[..., None]; return o, s * .6
def boards(c, k, w=17): v = np.random.default_rng(k).random(60).astype(np.float32)[np.floor(xx / w).astype(int)]; o = np.array(c, np.float32) * (.7 + .5 * v)[..., None] * (.8 + .35 * cv2.resize(np.random.default_rng(k).random((8, 128)).astype(np.float32), (t, t)))[..., None]; o[(xx % w) < 1.4] *= .3; return o, np.where((xx % w) < 1.4, 0, .5)
def corr(c, k): w = np.sin(xx * 2 * np.pi / 8.); o = np.array(c, np.float32) * (.80 + .22 * w)[..., None] * (.7 + .5 * nz(t, 30, k))[..., None]; rust = np.clip(nz(t, 70, k + 5) * 1.6 - .95, 0, 1)[..., None]; return o * (1 - rust) + np.array((.045, .085, .16)) * rust, w * .5
def windows(o, h, kind):
    def win(x, y, w, hh): 
        x0, y0, x1, y1 = [int(v * m) for v in (x, y, x + w, y + hh)]; f = 3; o[y0 - 5:y1 + 7, x0 - 5:x1 + 5] = (.50, .55, .58) if kind != 'barn' else (.1, .12, .14); g = np.random.default_rng(x0 + y0).uniform(.012, .05); o[y0:y1, x0:x1] = (g * 1.5, g * 1.2, g); h[y0:y1, x0:x1] = -1.5
        for i in range(1, 3): q = x0 + (x1 - x0) * i // 3; o[y0:y1, q - 1:q + 2] = .55
        for i in range(1, 4): q = y0 + (y1 - y0) * i // 4; o[q - 1:q + 1, x0:x1] = .55
    if kind == 'house':
        for y in (.75, 3.55): [win(x, y, .95, 1.35) for x in (.75, 4.7)]
        win(2.75, .75, .9, 1.35); x0, x1, y0 = int(2.7 * m), int(3.7 * m), int(4.05 * m); o[y0 - 6:, x0 - 5:x1 + 5] = .5; o[y0:, x0:x1] = [(.05, .10, .03), (.12, .03, .03), (.03, .03, .14)][int(o[0, 0, 0] * 1e4) % 3]
    elif kind == 'church':
        for x in (1.1, 4.3): x0, x1 = int(x * m), int((x + 1.0) * m); y0 = int(1.6 * m); cv2.ellipse(o, ((x0 + x1) // 2, y0 + 30), ((x1 - x0) // 2 + 5, 52), 0, 180, 360, (.42, .46, .5), -1); o[y0 + 28:int(5.2 * m), x0 - 5:x1 + 5] = (.42, .46, .5); cv2.ellipse(o, ((x0 + x1) // 2, y0 + 30), ((x1 - x0) // 2, 44), 0, 180, 360, (.05, .04, .035), -1); o[y0 + 28:int(5.1 * m), x0:x1] = (.05, .04, .035); o[y0:int(5.1 * m), (x0 + x1) // 2 - 2:(x0 + x1) // 2 + 2] = .4
    return o, h
C = [windows(*brick((.055, .095, .23), (.075, .13, .30), 1), 'house'), windows(*plaster((.44, .52, .57), 2), 'house'), windows(*brick((.10, .16, .27), (.17, .24, .34), 3), 'house'), windows(*brick((.20, .25, .28), (.30, .34, .36), 4), 'church'), tiles((.035, .062, .15), (.05, .09, .24), 5), tiles((.075, .07, .065), (.13, .115, .10), 6), brick((.055, .095, .23), (.075, .13, .30), 7), brick((.20, .25, .28), (.30, .34, .36), 8), boards((.055, .065, .075), 9), corr((.13, .155, .15), 10), corr((.075, .105, .085), 11), plaster((.36, .40, .41), 12), plaster((.44, .52, .57), 13), tiles((.09, .13, .16), (.15, .20, .22), 14, 16, 16), plaster((.02, .022, .024), 15), windows(*plaster((.36, .40, .41), 16), 'house')]
for i, (o, h) in enumerate(C): y, x = divmod(i, 4); at[y * t:y * t + t, x * t:x * t + t] = o; hgt[y * t:y * t + t, x * t:x * t + t] = h
cv2.imwrite(f'{G}/textures/buildings.png', np.clip(srgb(at) * 255, 0, 255).astype(np.uint8)); gx = cv2.Sobel(hgt, cv2.CV_32F, 1, 0) * .28; gy = cv2.Sobel(hgt, cv2.CV_32F, 0, 1) * .28; l = np.sqrt(gx ** 2 + gy ** 2 + 1); cv2.imwrite(f'{G}/textures/buildings_n.png', np.dstack([.5 + .5 / l, .5 + gy / l * .5, .5 - gx / l * .5]).__mul__(255).astype(np.uint8))
E_ = .004
def face(M, part, tile, a, b, c, d, w, h, x0=0., y0=0.):
    """wall w x h metres using a tile; repeats by cutting into tiles"""
    a, b, c, d = map(np.array, (a, b, c, d)); ty, tx = divmod(tile, 4); nx, ny = max(1, round(w / 6.4)), max(1, int(np.ceil(h / 6.4 - .05)))
    for i in range(nx):
        for j in range(ny):
            u0, u1 = i / nx, (i + 1) / nx; hh = h / 6.4; v0, v1 = j / hh, min(1, (j + 1) / hh); P = lambda u, v: (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v; vv = (v1 - v0) * hh; U = lambda u, v: ((tx + E_ + u * (1 - 2 * E_)) / 4, (ty + 1 - E_ - v * (1 - 2 * E_)) / 4); M.quad(part, 'build', P(u0, v0), P(u1, v0), P(u1, v1), P(u0, v1), (U(0, 0), U(1, 0), U(1, vv), U(0, vv)))
def house(M, name, w, d, h, rh, wall, side, roof, chim=2, over=.35):
    x, z = w / 2, d / 2; f = 0.5
    face(M, name, wall, (-x, 0, z), (x, 0, z), (x, h, z), (-x, h, z), w, h); face(M, name, wall, (x, 0, -z), (-x, 0, -z), (-x, h, -z), (x, h, -z), w, h)
    for s in (-1, 1): face(M, name, side, (s * x, 0, s * z), (s * x, 0, -s * z), (s * x, h, -s * z), (s * x, h, s * z), d, h); ty, tx = divmod(side, 4); M.tri(name, 'build', (s * x, h, s * z), (s * x, h, -s * z), (s * x, h + rh, 0), [((tx + .02) / 4, (ty + .98) / 4), ((tx + .98) / 4, (ty + .98) / 4), ((tx + .5) / 4, (ty + .3) / 4)])
    k = (rh + over * rh / z); 
    for s in (-1, 1): face(M, name, roof, (-s * (x + over), h - over * rh / z, s * (z + over)), (s * (x + over), h - over * rh / z, s * (z + over)), (s * (x + over), h + rh, 0), (-s * (x + over), h + rh, 0), w + .7, np.hypot(z + over, k)); face(M, name, 14, (s * (x + over), h - over * rh / z - .02, s * (z + over)), (-s * (x + over), h - over * rh / z - .02, s * (z + over)), (-s * (x + over), h + rh - .06, 0), (s * (x + over), h + rh - .06, 0), w + .7, 3)
    for i in range(chim): cx = (-x + .7) if i == 0 else (x - .7); [face(M, name, 6, *q, .9, 1.) for q in (((cx - .45, h + rh * .5, .4), (cx + .45, h + rh * .5, .4), (cx + .45, h + rh + 1.1, .4), (cx - .45, h + rh + 1.1, .4)), ((cx + .45, h + rh * .5, -.4), (cx - .45, h + rh * .5, -.4), (cx - .45, h + rh + 1.1, -.4), (cx + .45, h + rh + 1.1, -.4)), ((cx + .45, h + rh * .5, .4), (cx + .45, h + rh * .5, -.4), (cx + .45, h + rh + 1.1, -.4), (cx + .45, h + rh + 1.1, .4)), ((cx - .45, h + rh * .5, -.4), (cx - .45, h + rh * .5, .4), (cx - .45, h + rh + 1.1, .4), (cx - .45, h + rh + 1.1, -.4)), ((cx - .45, h + rh + 1.1, .4), (cx + .45, h + rh + 1.1, .4), (cx + .45, h + rh + 1.1, -.4), (cx - .45, h + rh + 1.1, -.4)))]
H = Mesh(); house(H, 'h0', 8.5, 6.2, 4.9, 3.0, 0, 6, 4); house(H, 'h1', 9.5, 6.6, 5.1, 3.2, 1, 12, 5); house(H, 'h2', 19, 7.2, 5.3, 3.1, 2, 6, 5, 2); house(H, 'h4', 17, 8.5, 4.2, 4.4, 8, 8, 4, 0)
house(H, 'h3', 20, 8.5, 6.4, 5.2, 3, 7, 5, 0); x0 = -13; 
for a, b in (((x0 - 3, 3), (x0 + 3, 3)), ((x0 + 3, 3), (x0 + 3, -3)), ((x0 + 3, -3), (x0 - 3, -3)), ((x0 - 3, -3), (x0 - 3, 3))): face(H, 'h3', 7, (a[0], 0, a[1]), (b[0], 0, b[1]), (b[0], 17, b[1]), (a[0], 17, a[1]), 6, 17); H.tri('h3', 'build', (a[0], 17, a[1]), (b[0], 17, b[1]), (x0, 27, 0), [(.26, .49), (.49, .49), (.375, .27)])
# T2 hangar, tower, hut
def hangar(M, n, w, l, h, r):
    x, z = w / 2, l / 2; pr = [(-x, 0), (-x, h), (-x * .5, h + r * .72), (0, h + r), (x * .5, h + r * .72), (x, h), (x, 0)]
    for (a, b), (c, d) in zip(pr[:-1], pr[1:]): face(M, n, 10, (a, b, -z), (a, b, z), (c, d, z), (c, d, -z), l, np.hypot(c - a, d - b))
    for s in (-1, 1): face(M, n, 9, (-s * x, 0, s * z), (s * x, 0, s * z), (s * x, h, s * z), (-s * x, h, s * z), w, h); [M.tri(n, 'build', (-s * x, h, s * z), (s * x, h, s * z), (s * q[0], q[1], s * z), [(.27, .74), (.48, .74), (.37, .6)]) for q in ((0, h + r),)]
hangar(H, 'hangar', 35, 72, 7.6, 4.4); face(H, 'hangar', 14, (-13, 0, 36.05), (13, 0, 36.05), (13, 6.6, 36.05), (-13, 6.6, 36.05), 26, 6)
def flat(M, n, x, z, y0, y1, wt, roof=11): 
    for a, b, w in (((-x, z), (x, z), 2 * x), ((x, z), (x, -z), 2 * z), ((x, -z), (-x, -z), 2 * x), ((-x, -z), (-x, z), 2 * z)): face(M, n, wt, (a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1]), w, y1 - y0)
    face(M, n, roof, (-x, y1, z), (x, y1, z), (x, y1, -z), (-x, y1, -z), 2 * x, 2 * z)
flat(H, 'tower', 5.4, 5.0, 0, 6.2, 15); flat(H, 'tower', 2.6, 2.6, 6.2, 8.9, 14, 11); H.box('tower', 'white', (-2.9, 8.9, -2.9), (2.9, 9.1, 2.9)); 
for s in (-1, 1):
    for y in (6.7, 7.2): H.tube('tower', 'white', [(-5.3, y, s * 4.9), (5.3, y, s * 4.9)], .025, 5); H.tube('tower', 'white', [(s * 5.3, y, -4.9), (s * 5.3, y, 4.9)], .025, 5)
    for i in range(7): H.tube('tower', 'white', [(-5.3 + i * 1.767, 6.2, s * 4.9), (-5.3 + i * 1.767, 7.2, s * 4.9)], .025, 5)
an = np.linspace(0, np.pi, 11)
for a, b in zip(an[:-1], an[1:]): p = lambda q, z: (-np.cos(q) * 2.45, np.sin(q) * 2.45, z); face(H, 'hut', 10, p(a, -5.5), p(a, 5.5), p(b, 5.5), p(b, -5.5), 11, .77)
for s in (-1, 1): c = [(-s * np.cos(q) * 2.45, np.sin(q) * 2.45, s * 5.5) for q in an]; [H.tri('hut', 'build', (0, 0, s * 5.5), c[i + 1], c[i], [(.6, .9)] * 3) for i in range(10)]; H.quad('hut', 'white', (-s * .5, 0, s * 5.53), (s * .5, 0, s * 5.53), (s * .5, 1.95, s * 5.53), (-s * .5, 1.95, s * 5.53))
H.save(f'{G}/models/raw/buildings.bin')
