#!/usr/bin/env python3
"""Pictures for the Discord presence. Own drawings, made from flight paths. Usage: tools/cards.py out_folder"""
import sys, os, math, numpy as np, cv2
out = sys.argv[1]; os.makedirs(out, exist_ok=True); S = 1024; F = cv2.FONT_HERSHEY_DUPLEX; AA = cv2.LINE_AA
def base():
    y = np.linspace(0, 1, S)[:, None]; top, low = np.array([74, 52, 34.]), np.array([128, 104, 84.])
    return np.repeat((top * (1 - y) + low * y)[:, None, :], S, 1).astype(np.uint8)
def text(im, t, y=950, s=1.9):
    while cv2.getTextSize(t, F, s, 3)[0][0] > 900: s *= .95
    w = cv2.getTextSize(t, F, s, 3)[0][0]; cv2.putText(im, t, ((S - w) // 2, y), F, s, (235, 240, 245), 3, AA)
def save(im, n): cv2.imwrite(f"{out}/{n}.png", im)
def fly(turn, n=600, roll0=0.):
    """fly a path from (pull, roll rate) in radians over the whole time: positions, wing and up directions"""
    f, u = np.array([0, 0, -1.]), np.array([math.sin(roll0), math.cos(roll0), 0.]); p = np.zeros(3); P, W, U, Fd = [], [], [], []
    for i in range(n):
        t = i / n; pull, roll = turn(t); v = 1.
        a = pull / n; f2 = f * math.cos(a) + u * math.sin(a); u = u * math.cos(a) - f * math.sin(a); f = f2
        r = np.cross(f, u); a = roll / n; u = u * math.cos(a) + r * math.sin(a); r = np.cross(f, u); p = p + f * v / n; P.append(p.copy()); W.append(r.copy()); U.append(u.copy()); Fd.append(f.copy())
    return map(np.array, (P, W, U, Fd))
MESH = [((0, 0, -1.0), (.09, 0, -.55), (.09, 0, .5), (.03, 0, 1.0), (-.03, 0, 1.0), (-.09, 0, .5), (-.09, 0, -.55)), ((.08, 0, -.35), (1.1, 0, -.08), (1.1, 0, .12), (.08, 0, .28)), ((-.08, 0, -.35), (-1.1, 0, -.08), (-1.1, 0, .12), (-.08, 0, .28)), ((0, 0, .72), (.4, 0, .84), (.4, 0, .97), (0, 0, .98), (-.4, 0, .97), (-.4, 0, .84)), ((0, 0, .6), (0, .36, .84), (0, .36, 1.0), (0, 0, 1.0))]
def path(name, title, turn, az=55, el=18, roll0=0.):
    P, W, U, Fd = fly(turn, roll0=roll0); a, e = math.radians(az), math.radians(el)
    R = np.array([[math.cos(a), 0, math.sin(a)], [math.sin(a) * math.sin(e), math.cos(e), -math.cos(a) * math.sin(e)], [-math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)]])
    Q = P @ R.T; size = max(np.ptp(Q[:, 0]), np.ptp(Q[:, 1]) * 1.1, .25); k = 700 / size; mid = (Q[:, :2].max(0) + Q[:, :2].min(0)) / 2
    def at(p): q = p @ R.T; return np.stack([S / 2 + (q[..., 0] - mid[0]) * k, 450 - (q[..., 1] - mid[1]) * k], -1), q[..., 2]
    im = base(); half = 34 / k; A, da = at(P - W * half); B, _ = at(P + W * half); items = []; view = R[2]
    for i in range(len(P) - 1):
        up = U[i] @ view > 0; c = np.array([58, 178, 238.]) if up else np.array([245, 190, 125.]); c = c * (.7 + .3 * abs(U[i] @ view)) * (.65 + .35 * i / len(P)); items.append((da[i], [np.array([A[i], A[i + 1], B[i + 1], B[i]])], c))
    m = 78 / k; polys = [at(np.array([P[-1] + Fd[-1] * m * .9 + (W[-1] * v[0] + U[-1] * v[1] - Fd[-1] * v[2]) * m for v in q])) for q in MESH]; items.append((max(z.max() for _, z in polys) + 1, [q for q, _ in polys], np.array([245, 245, 245.])))
    for z, ps, c in sorted(items, key=lambda x: x[0]):
        for q in ps:
            q = (q * 16).astype(np.int32); cv2.fillPoly(im, [q], c.tolist(), AA, 4)
            if c[0] == 245: cv2.polylines(im, [q], True, (90, 80, 70), 3, AA, 4)
    text(im, title); save(im, name)
T = 2 * math.pi; seg = lambda t, a, b, v: v / (b - a) if a <= t < b else 0
path("loop", "Loop", lambda t: (seg(t, .12, .88, T), 0), az=62)
path("immelmann", "Immelmann", lambda t: (seg(t, .2, .62, T / 2), seg(t, .66, .84, T / 2)), az=62)
path("split_s", "Split-S", lambda t: (seg(t, .38, .8, T / 2), seg(t, .14, .32, T / 2)), az=62)
path("aileron_roll", "Aileron roll", lambda t: (0, seg(t, .12, .88, T)), az=50, el=22)
path("barrel_roll", "Barrel roll", lambda t: (seg(t, .08, .92, 4.6), seg(t, .08, .92, T)), az=70)
path("break_turn", "Break turn", lambda t: (seg(t, .3, .85, 2.4), 0), az=20, el=50, roll0=1.35)
path("sustained_turn", "Sustained turn", lambda t: (T * 1.6, 0), az=20, el=30, roll0=1.42)
path("zoom_climb", "Zoom climb", lambda t: (seg(t, .15, .5, 1.05), 0), az=70)
path("steep_dive", "Steep dive", lambda t: (seg(t, .1, .4, -1.15), 0), az=48, el=30)
path("dive_pullout", "Dive pull-out", lambda t: (seg(t, .02, .1, -1.1) + seg(t, .42, .8, 1.5), 0), az=48, el=30)
path("stall", "Stall", lambda t: (seg(t, .1, .45, .8) + seg(t, .55, .72, -1.9), seg(t, .55, .8, .7)), az=70)
for i in range(6):
    im = base(); c = (512, 520); cv2.ellipse(im, c, (330, 330), 0, 150, 390, (90, 80, 72), 60, AA)
    if i: cv2.ellipse(im, c, (330, 330), 0, 150, 150 + 48 * i, (58, 178, 238) if i < 5 else (60, 90, 240), 60, AA)
    a = math.radians(150 + 48 * i); cv2.line(im, c, (int(512 + 260 * math.cos(a)), int(520 + 260 * math.sin(a))), (245, 245, 245), 16, AA); cv2.circle(im, c, 34, (245, 245, 245), -1, AA); text(im, f"Power {i * 20}%"); save(im, f"power_{i}")
im = base() # a V-12 from the front: two banks at 60 degrees, crank, rods, pistons
for s in (-1, 1):
    a = math.radians(-90 + 30 * s); d = np.array([math.cos(a), math.sin(a)]); n = np.array([-d[1], d[0]]); o = np.array([512, 660]); q = lambda u, v: (o + d * u + n * v).astype(int)
    cv2.fillPoly(im, [np.array([q(230, -92), q(560, -92), q(560, 92), q(230, 92)])], (92, 84, 76), AA); cv2.fillPoly(im, [np.array([q(230, -70), q(530, -70), q(530, 70), q(230, 70)])], (52, 44, 38), AA); pin = o + np.array([70 * .6 * s, -50]); r = 330 if s < 0 else 390
    if s > 0: cv2.fillPoly(im, [np.array([q(r + 48, -68), q(528, -68), q(528, 68), q(r + 48, 68)])], (40, 130, 250), AA)
    cv2.line(im, tuple(np.array([540, 610])), tuple(q(r, 0)), (200, 200, 205), 30, AA); cv2.fillPoly(im, [np.array([q(r - 45, -68), q(r + 45, -68), q(r + 45, 68), q(r - 45, 68)])], (225, 225, 230), AA)
cv2.circle(im, (512, 660), 120, (92, 84, 76), 22, AA); cv2.line(im, (512, 660), (540, 610), (58, 178, 238), 60, AA); cv2.circle(im, (512, 660), 34, (245, 245, 245), -1, AA); text(im, "Engine"); save(im, "engine")
im = base(); G = [(70, 60, 210), (60, 130, 235), (70, 200, 235), (110, 190, 110), (170, 130, 70)] # wing seen from above with load colours
for s in (-1, 1):
    for i in range(10):
        x0, x1 = 60 + 38 * i, 60 + 38 * (i + 1); L = lambda x: (300 + (x - 60) * .22, 640 - (x - 60) * .32); c = G[min(4, i // 2)]
        for j in range(4):
            f = lambda x, j: L(x)[0] + (L(x)[1] - L(x)[0]) * j / 4; cc = tuple(int(v * (1 - .1 * abs(j - 1))) for v in c); q = np.array([(512 + s * x0, f(x0, j)), (512 + s * x1, f(x1, j)), (512 + s * x1, f(x1, j + 1)), (512 + s * x0, f(x0, j + 1))]).astype(int); cv2.fillPoly(im, [q], cc, AA); cv2.polylines(im, [q], True, (50, 42, 36), 3, AA)
cv2.ellipse(im, (512, 500), (62, 330), 0, 0, 360, (205, 205, 210), -1, AA); text(im, "Airframe load"); save(im, "stress")
im = base(); cv2.circle(im, (512, 450), 260, (235, 240, 245), 14, AA)
for a in range(0, 360, 30): u = np.array([math.cos(math.radians(a)), math.sin(math.radians(a))]); cv2.line(im, tuple((np.array([512, 450]) + u * 215).astype(int)), tuple((np.array([512, 450]) + u * 245).astype(int)), (235, 240, 245), 8, AA)
for x in (0, 150): cv2.fillPoly(im, [np.array([(540 - x, 340), (540 - x, 560), (380 - x + 25, 450)])], (58, 178, 238), AA)
text(im, "Replay"); save(im, "replay")
im = base(); c = (512, 450); cv2.circle(im, c, 230, (58, 178, 238), 14, AA); cv2.circle(im, c, 12, (58, 178, 238), -1, AA)
for a in (0, 90, 180, 270): u = np.array([math.cos(math.radians(a)), math.sin(math.radians(a))]); cv2.line(im, tuple((np.array(c) + u * 190).astype(int)), tuple((np.array(c) + u * 320).astype(int)), (58, 178, 238), 14, AA)
cv2.fillPoly(im, [np.array([(420, 455), (600, 420), (612, 436), (520, 470), (440, 474)])], (245, 245, 245), AA); cv2.fillPoly(im, [np.array([(340, 520), (505, 440), (530, 448), (690, 372), (694, 384), (530, 474), (356, 532)])], (225, 225, 230), AA); text(im, "Dogfight"); save(im, "fight")
