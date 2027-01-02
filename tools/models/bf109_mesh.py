"""The Bf 109 K-4 for the game: the shape of bf109_shape.py cut into parts that move or break off, with undercarriage and a cockpit. Writes game/models/raw/k4.bin and k4_rig.json.
Axes: X right, Y up, Z back, from the centre of gravity. Estimates (e): undercarriage details, cockpit sizes, pivots of flaps and slats."""
import os, sys, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from meshlib import Mesh; import bf109_shape as B
from bf109_shape import PX, PY, HALF, WY, wing_at, wing_pt, thick, cubic, BODY, HX, HY, px, py
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game'); M = Mesh(); rig = {}; TAU = 2 * np.pi
def put(part, mat, P, out):
    """grid with its front on the side that `out` points to (a point inside or a direction), so that windings never have to be guessed"""
    P = np.asarray(P, float); n = np.cross(P[1:, :-1] - P[:-1, :-1], P[:-1, 1:] - P[:-1, :-1]); c = (P[1:, :-1] + P[:-1, 1:]) / 2; d = (c - np.array(out[1])) if out[0] == 'from' else np.broadcast_to(np.array(out[1], float), c.shape); flip = (n * d).sum() < 0; M.grid(part, mat, P, np.zeros(P.shape[:2] + (2,)), flip=flip)
F = lambda *p: ('from', p); D = lambda *p: ('dir', p)
# ---- body, and the nose ahead of the firewall
R = cubic(BODY, 6); a = np.linspace(np.pi / 2, -3 * np.pi / 2, 73)
def ring(r):
    x, t, b, w, et, eb = r; t, b = PY(t), PY(b); y0 = b + (t - b) * .46; c, s = np.cos(a), np.sin(a); e = np.where(s >= 0, et, eb); return np.c_[w * np.sign(c) * np.abs(c) ** (2 / e), np.where(s >= 0, y0 + (t - y0) * np.abs(s) ** (2 / e), y0 - (y0 - b) * np.abs(s) ** (2 / e)), np.full(len(a), PX(x))]
FW = px(72); row = lambda x: np.array([np.interp(x, R[:, 0], R[:, i]) for i in range(6)])
def loft(part, x0, x1, n):
    X = np.linspace(x0, x1, n); P = np.array([ring(row(x)) for x in X]); return P
def outward(P): c = P.mean(1, keepdims=True); return (P - c)
def skin(part, P, mat='paint109'):
    P = np.asarray(P, float); o = P.mean((0, 1)); A, B_, C, E = P[:-1, :-1] - o, P[1:, :-1] - o, P[1:, 1:] - o, P[:-1, 1:] - o; vol = (np.cross(A, B_) * C).sum() + (np.cross(A, C) * E).sum(); M.grid(part, mat, P, np.zeros(P.shape[:2] + (2,)), flip=vol < 0); return
    c = P.mean((0, 1)); n = np.cross(P[1:, :-1] - P[:-1, :-1], P[:-1, 1:] - P[:-1, :-1]); d = (P - P.mean(1, keepdims=True))[:-1, :-1]; M.grid(part, mat, P, np.zeros(P.shape[:2] + (2,)), flip=(n * d).sum() < 0)
skin('nose', loft('nose', 197, FW, 40))
# Behind the seat the whole round section begins on a flat slope (handbook part 1, figures 1 and 7): the hood's last frame lies on it
TOP1 = 585; sill, zc0, zc1 = HY(427), HX(221), HX(478); slope = lambda y: zc1 + (HX(TOP1) - zc1) * (y - sill) / (HY(326) - sill) # where the slope stands at height y
def full(x): return ring([px(x), py(np.interp(x, [478, 585, 599], [321, 326, 326.5])), *[np.interp(x, [478, 500, 530, 560, 585, 599], q) for q in ([py(667), py(665), py(663), py(660), py(657), py(655)], [.410, .408, .404, .400, .394, .390])], 2.15, 2.4])
skin('body', loft('body', FW, px(221), 16))
def opened(R_, n=61): # a ring without what lies above the sill: from the sill on the right, under the belly, to the sill on the left
    L = [R_[j] for j in range(73)]; a_ = next(j for j in range(1, 37) if R_[j, 1] < sill); b_ = next(j for j in range(71, 36, -1) if R_[j, 1] < sill); at_ = lambda u, v: u + (v - u) * (sill - u[1]) / (v[1] - u[1]); L = np.array([at_(R_[a_ - 1], R_[a_])] + L[a_:b_ + 1] + [at_(R_[b_ + 1], R_[b_])]); d_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; return np.array([np.interp(np.linspace(0, d_[-1], n), d_, L[:, c_]) for c_ in range(3)]).T
def wide(x): # the round section goes on under the hood, as high as the spine; only its part below the sill is there. It grows out of the cowl over 20 cm
    q = row(px(x)); k = np.clip((x - 221) / 55, 0, 1) ** .7; top_y = HY(np.interp(x, [221, 478], [321, 321])); return ring([q[0], py(HY(677)) * 0 + (301 - ((PY(q[1]) + (top_y - PY(q[1])) * k) + .1125) / (.005265 * .855)), q[2], .42 + (q[3] - .42) * (1 - k), q[4] + (2.15 - q[4]) * k, q[5]])
OP = np.array([opened(wide(x)) for x in np.linspace(221, 455, 26)] + [opened(full(478))]); print('half width at the sill', OP[::5, 0, 0].round(3)); skin('body', OP); bsill = lambda z: float(np.interp(z, OP[:, 0, 2], OP[:, 0, 0]))
XF = np.linspace(478, 599, 49); FR = np.array([full(x) for x in XF]); SL = []
for i in range(73): # every line along the body starts on the slope
    c_ = FR[:, i]; k0 = next((k for k in range(len(c_)) if c_[k, 2] >= slope(max(c_[k, 1], sill)) - 1e-9), len(c_) - 1); st = c_[k0] if k0 == 0 else c_[k0 - 1] + (c_[k0] - c_[k0 - 1]) * np.clip((slope(c_[k0 - 1, 1]) - c_[k0 - 1, 2]) / max(1e-9, (c_[k0, 2] - c_[k0 - 1, 2]) - (slope(c_[k0, 1]) - slope(c_[k0 - 1, 1]))), 0, 1); zs = np.linspace(st[2], HX(599), 9); SL.append([st] + [[np.interp(z, c_[:, 2], c_[:, 0]), np.interp(z, c_[:, 2], c_[:, 1]), z] for z in zs[1:]])
SL = np.array(SL); skin('body', SL); EDGE = SL[:, 0]; half_ = np.array(sorted([q for q in EDGE[:37] if q[1] >= sill - .03 and q[0] >= -1e-6], key=lambda q: q[1])) # its edge, right side, from the sill up
cont = lambda y: float(np.interp(y, half_[:, 1], half_[:, 0]))
put('body', 'rlm66', [half_ * [k, 1, 1] for k in np.linspace(-1, 1, 7)], D(0, .6, -1)); put('body', 'rlm66b', [[[x, y, slope(y) - .012] for x in (-.20, .20)] for y in (sill + .04, sill + .20)], D(0, .6, -1))
TB = loft('body', px(599), 1690, 60); TB[0] = SL[:, -1]; skin('body', TB); put('body', 'dark', np.array([TB[-1], np.repeat(TB[-1].mean(0)[None], 73, 0)]), D(0, 0, 1)); put('body', 'dark', np.array([ring(row(FW)), np.repeat(ring(row(FW)).mean(0)[None], 73, 0)]), D(0, 0, -1))
cy = PY(296); circ = lambda x, y, r, z, n=25: np.c_[x + r * np.cos(np.linspace(0, TAU, n)), y + r * np.sin(np.linspace(0, TAU, n)), np.full(n, z)]
sq = np.r_[0, np.geomspace(.006, 1, 26)]; put('spin', 'spin109', [circ(0, cy, .046 + .304 * (1 - (1 - q) ** 1.9) ** .80, PX(100 + 97 * q), 61) for q in sq], F(0, cy, PX(190))) # pointed, with the mouth of the MK 108 in a rolled lip (e)
put('spin', 'spin109', [circ(0, cy, .041 + .005 * np.sin(t), PX(100) - .005 * np.cos(t) + .004, 41) for t in np.linspace(np.pi / 2, -np.pi / 2, 7)], D(0, 0, -1)); put('spin', 'dark', [circ(0, cy, .036, PX(100), 41), circ(0, cy, .034, PX(118), 41), circ(0, cy, .001, PX(119), 41)], F(0, cy, PX(60))); put('spin', 'steel', [circ(0, cy, .031, PX(106), 31), circ(0, cy, .019, PX(106), 31)], D(0, 0, -1)); put('spin', 'dark', [circ(0, cy, .350, PX(197), 61), circ(0, cy, .001, PX(197), 61)], D(0, 0, 1))
for p in ('spin', 'blades', 'disc'): rig[p] = dict(p=[0, cy, PX(170)], a=[0, 0, 1])
for k in range(3):
    th = np.radians(90 + 120 * k); Q = []
    for r in np.linspace(.30, 1.5, 26):
        u = (r - .30) / 1.2; ch = np.interp(u, [0, .12, .3, .55, .8, .93, 1], [.15, .20, .295, .315, .255, .17, .03]); be = np.radians(np.interp(u, [0, .3, 1], [62, 44, 24])); tk = np.interp(u, [0, .15, .4, 1], [.60, .26, .11, .06]); c = np.r_[np.linspace(1, 0, 9), np.linspace(0, 1, 9)[1:]]; h = np.r_[thick(np.linspace(1, 0, 9)), -.35 * thick(np.linspace(0, 1, 9)[1:])] * tk * ch; x = (.42 - c) * ch; tang, ax = x * np.cos(be) - h * np.sin(be), -(x * np.sin(be) + h * np.cos(be)); Q.append(np.c_[r * np.cos(th) - tang * np.sin(th), cy + r * np.sin(th) + tang * np.cos(th), PX(170) + ax])
    put('blades', 'blade109', Q, D(0, 0, -1))
e = 1.5; M.add('disc', 'disc', [(-e, cy - e, PX(170)), (e, cy - e, PX(170)), (e, cy + e, PX(170)), (-e, cy + e, PX(170))], [(0, 0, 1)] * 4, [(-1, -1), (1, -1), (1, 1), (-1, 1)], [0, 1, 2, 0, 2, 3])
# ---- wings: seven bays a side, which break off one by one; surfaces that move are cut out
cs = lambda c0, c1, n: c0 + (c1 - c0) * (1 - np.cos(np.linspace(0, np.pi if c0 == 0 and c1 == 1 else np.pi / 2 if c0 == 0 else np.pi / 2, n))) / (2 if c0 == 0 and c1 == 1 else 1)
CUT = [(0.0, 1.43, 1.0), (1.43, 2.909, .745), (2.909, 4.45, .785), (4.45, HALF, 1.0)]; bay = HALF / 7
WHEEL_UP = .125 # where the middle of the tyre ends above the lower skin: 19 cm wide, it lies 3 cm inside and stays under the bulge above
for s, n in ((-1, 'L'), (1, 'R')):
    for i in range(7):
        y0, y1 = i * bay, (i + 1) * bay; marks = sorted({max(y0, .37), y1} | {q for q in (1.43, 2.909, 4.45) if y0 < q < y1})
        for u, v in zip(marks[:-1], marks[1:]):
            cut = next(c for A_, B_, c in CUT if A_ - 1e-6 <= (u + v) / 2 <= B_); tip = u >= 4.45 - 1e-6; ys = 4.45 + (HALF - 4.45) * np.sin(np.linspace(0, np.pi / 2, 14)) * .9995 if tip else np.linspace(u, v, 7)
            if tip and u > 4.45 + 1e-6: ys = ys[ys >= u - 1e-6]
            C = cs(0, 1, 26) if cut == 1 else cut * (1 - np.cos(np.linspace(0, np.pi / 2, 20))) ** 1.0
            for up in (1, -1): put(f'wing{n}{i}', 'paint109', [[wing_pt(s * y, c, up) for c in C] for y in ys], D(0, up, 0))
            if cut < 1: put(f'wing{n}{i}', 'dark', [[wing_pt(s * y, cut, w) for w in (1, -1)] for y in ys], D(0, 0, 1))
    def surface(part, y0, y1, c0, piv):
        C = np.linspace(c0 + .004, 1, 9); ys = np.linspace(y0 + .012, y1 - .012, 9); rows = []
        for y in ys: up = [wing_pt(s * y, c, 1) for c in C]; lo = [wing_pt(s * y, c, -1) for c in C]; m = (up[0] + lo[0]) / 2; h = np.linalg.norm(up[0] - lo[0]) / 2; nose = [m + np.array([0, h * np.cos(t), -h * .8 * np.sin(t)]) for t in np.linspace(0, np.pi, 7)[1:-1]]; rows.append(up[::-1] + nose + lo)
        rows = np.array(rows); skin(part, rows); 
        for k, dr in ((0, -s), (-1, s)): put(part, 'paint109', [rows[k][:9 + 2], rows[k][::-1][:9 + 2]], D(dr, 0, 0))
        p0, p1 = (wing_pt(s * y0, piv, 1) + wing_pt(s * y0, piv, -1)) / 2, (wing_pt(s * y1, piv, 1) + wing_pt(s * y1, piv, -1)) / 2; ax = (p1 - p0) * s; rig[part] = dict(p=p0.tolist(), a=(ax / np.linalg.norm(ax)).tolist())
    surface('ail' + n, 2.909, 4.45, .785, .80); surface('flap' + n, 1.43, 2.909, .745, .755)
    # slat: a thin copy of the nose that slides forward and down
    ys = np.linspace(2.56, 4.44, 12); put('slat' + n, 'paint109', [[wing_pt(s * y, c, u) + np.array([0, .0015 * u, -.002]) for c, u in [(c, 1) for c in np.linspace(.115, 0, 12) ** 1.0] + [(c, -1) for c in np.linspace(0, .025, 4)[1:]]] for y in ys], D(0, .6, -1)); put('slat' + n, 'dark', [[wing_pt(s * y, .112, 1) - np.array([0, .002, 0]), wing_pt(s * y, .022, -1)] for y in ys], D(0, -.5, 1))
    # fillet; radiator bath and its flap
    Q = []
    for c in np.linspace(.0, 1, 24): p = wing_pt(s * .78, min(c, .995), 1); q = np.array([s * .405, np.interp(c, [0, .12, .5, .8, 1], [-.50, -.14, -.09, -.23, -.53]), PX(500 + 405 * c)]); w = np.linspace(0, 1, 9)[:, None]; Q.append(p + (q - p) * w + np.array([-s * .09, -.05, 0]) * np.sin(np.pi * w))
    put('body', 'fillet109', Q, D(s * .6, 1, 0)); Q = []
    for c, d in ((.50, .0), (.53, .03), (.58, .125), (.66, .14), (.74, .125), (.80, .10)): Q.append([wing_pt(s * (.56 + .86 * u), c, -1) - np.array([0, d * (1 - abs(2 * u - 1) ** 7) - .002, 0]) for u in np.linspace(0, 1, 15)])
    half = [q for q in Q]; put(f'wing{n}0', 'paint109', [r[:8] for r in half] if s else None, D(0, -1, 0)); put(f'wing{n}1', 'paint109', [r[7:] for r in half], D(0, -1, 0)); put(f'wing{n}1', 'dark', [[wing_pt(s * (.60 + .78 * u), c, -1) - np.array([0, d, 0]) for u in np.linspace(0, 1, 9)] for c, d in ((.548, .018), (.5485, .112))], D(0, 0, -1))
    r0 = [wing_pt(s * (.58 + .82 * u), .80, -1) - np.array([0, .10 * (1 - abs(2 * u - 1) ** 7), 0]) for u in np.linspace(0, 1, 11)]; r1 = [wing_pt(s * (.58 + .82 * u), .985, -1) - np.array([0, .03, 0]) for u in np.linspace(0, 1, 11)]; put('rad' + n, 'paint109', [r0, r1], D(0, -1, 0)); put('rad' + n, 'rlm02', [np.array(r0) + [0, .006, 0], np.array(r1) + [0, .006, 0]], D(0, 1, 0)); rig['rad' + n] = dict(p=r0[5].tolist(), a=[1, 0, 0])
    th = np.linspace(0, TAU, 33); BUL = lambda u, v: .052 * np.clip((1 - abs(u) ** 3.2) * 1.25, 0, 1) * np.clip((1 - abs(v) ** 3.2) * 1.25, 0, 1) ** .8 # the long flat bulge of the K-4 over its larger wheel (e)
    put(f'wing{n}2', 'paint109', [[wing_pt(s * (1.655 + .37 * u), .29 + .25 * v, 1) + np.array([0, BUL(u, v) - .0015, 0]) for v in np.linspace(-1, 1, 25)] for u in np.linspace(-1, 1, 25)], D(0, 1, 0))
    # ---- tail
    # Tailplane after the parts list G, scan 340 and 194; elevator after the K-4 handbook part 3, figure 6, 1.49 mm to the dot: a horn for balance outside the last hinge, the root cut off at an angle for the rudder
    TY = .52; HZ = PX(1668); LE_ = lambda y: np.interp(y, [0, 1.28, 1.40, 1.46, 1.485, 1.495], [5.050, 5.251, 5.312, 5.370, 5.425, 5.500]); TE_ = lambda y: np.interp(y, [.05, 1.21, 1.28, 1.345, 1.40, 1.44, 1.47, 1.488, 1.495], [6.056, 5.938, 5.922, 5.885, 5.830, 5.765, 5.690, 5.610, 5.520]); SP_ = lambda y: HZ - max(0., y - 1.217) * .775; IN_ = lambda y: HZ + .137 + (y - .055) * 1.62 # inner edge
    Yt = np.r_[np.linspace(.02, 1.217, 14), np.linspace(1.217, 1.40, 7)[1:], 1.42, 1.44, 1.455, 1.47, 1.48, 1.488, 1.494]
    def tq(y, z, up): le, te = LE_(y), TE_(y); c = np.clip((z - le) / max(1e-4, te - le), 0, 1); return np.array([s * y, TY + up * float(thick(c)) * .095 * (te - le), z])
    for k, sel in enumerate((Yt[Yt <= .77], Yt[Yt >= .70])):
        for up in (1, -1): put(f'tail{n}{k}', 'paint109', [[tq(y, LE_(y) + (SP_(y) - LE_(y)) * (1 - np.cos(t)), up) for t in np.linspace(0, np.pi / 2, 13)] for y in sel], D(0, up, 0))
        put(f'tail{n}{k}', 'dark', [[tq(y, SP_(y), up) for up in (1, -1)] for y in sel], D(0, 0, 1))
    Ye = np.r_[np.linspace(.055, .24, 9), Yt[Yt > .26]]; ez = lambda y: np.linspace(min(SP_(y) + .006, TE_(y) - .001), min(TE_(y), IN_(y)), 9)
    for up in (1, -1): put('elev' + n, 'paint109', [[tq(y, z, up) for z in ez(y)] for y in Ye], D(0, up, 0))
    put('elev' + n, 'paint109', [[tq(y, ez(y)[0], up) + [0, 0, -.004 * (1 - up * up)] for up in (1, 0, -1)] for y in Ye], D(0, 0, -1)); put('elev' + n, 'paint109', [[tq(y, IN_(y), up) for up in (1, -1)] for y in np.linspace(.055, .235, 9)], D(-s, 0, .6)); put('elev' + n, 'paint109', [[tq(.055, z, up) for z in ez(.055)] for up in (1, -1)], D(-s, 0, 0))
    for w in (1, -1): put('elev' + n, 'paint109', [[[s * y, TY, TE_(y) - .004 + q * .022] for q in (0, 1)] for y in (.72, .97)], D(0, w, 0)) # bent by hand for trim
    rig['elev' + n] = dict(p=[0, TY, HZ], a=[1, 0, 0])
    for i in range(6): z = PX(262 + 44 * i); c = np.linspace(0, TAU, 13); put('nose', 'exhaust', [np.c_[np.full(13, s * (.405 + o)), -.155 + .032 * np.sin(c), z + o * 1.1 + .05 * np.cos(c)] for o in (-.03, .03, .075)], F(s * .405, -.155, z)); put('nose', 'dark', [np.c_[np.full(13, s * .476), -.155 + r * .032 * np.sin(c), z + .078 + r * .05 * np.cos(c)] for r in (.95, .01)], D(s, 0, .4))
    # bulge over the breech of each MG 131, riding on the cowl, and the barrel in its trough
    def on(z, q, h): r_ = ring(row((z + 2.6) / .005265 + 100)); k = (np.pi / 2 - q) / (TAU) * 72; i_ = int(k); o = r_[i_] + (r_[i_ + 1] - r_[i_]) * (k - i_); c_ = np.array([0, r_[:, 1].mean(), z]); n_ = (o - c_) / np.linalg.norm(o - c_); return o + n_ * h
    put('nose', 'paint109', [[(lambda o: o * [s, 1, 1])(on(-.34 + .30 * r * np.sin(t), .93 + .33 * r * np.cos(t), .052 * (1 - r ** 2) ** 1.3 - .001)) for t in th] for r in np.linspace(.001, 1, 9)], D(s * .5, 1, 0))
    put('nose', 'dark', [[(on(z, 1.19 + w, .0025)) * [s, 1, 1] for w in np.linspace(-.05, .05, 7)] for z in np.linspace(-1.30, -.80, 9)], D(s * .2, 1, 0)); M.tube('nose', 'dark', [on(-1.20, 1.19, -.004) * [s, 1, 1], on(-.85, 1.19, -.012) * [s, 1, 1]], .0175, 12)
    # Fin and the tall rudder of the K-4 after the handbook part 3, figure 2 (its own drawing of this tail), set upright and scaled to the chord of the side view. q: 0 at the top, 1 at the bottom of the rudder
    YT, YB, RZ = 1.305, .0, PX(1692); yq = lambda q: YT - (YT - YB) * q; RT = lambda q: RZ + np.interp(q, [0, .004, .012, .024, .06, .11, .17, .28, .52, .757, .80, .835, .86, 1], [.02, .075, .135, .20, .305, .395, .440, .470, .533, .553, .550, .525, .480, .095]); RL = lambda q: RZ + np.interp(q, [0, .006, .02, .90, .905, .96, 1], [.012, .004, 0, 0, .0, .02, .07])
    FL = lambda y: np.interp(y, [.28, .36, 1.14, 1.20, 1.245, 1.28, 1.30, 1.305], [4.62, 4.755, 5.348, 5.402, 5.455, 5.530, 5.62, 5.74]) # leading edge: straight, then round into the top
    def fq(y, z, q=None): a_ = FL(y); b_ = RT((YT - y) / (YT - YB)); c = np.clip((z - a_) / (b_ - a_), 0, 1); return [s * float(thick(c)) * .088 * min(b_ - a_, 1.15), y, z]
    Fy = np.r_[YT - .0005, 1.302, 1.298, 1.29, 1.28, 1.265, 1.245, 1.22, np.linspace(1.19, .28, 19)]
    for k, sel in enumerate((Fy[Fy >= .80], Fy[Fy <= .85])): put(f'fin{k}', 'paint109', [[fq(y, FL(y) + (RZ - .004 - FL(y)) * (1 - np.cos(t))) for t in np.linspace(0, np.pi / 2, 14)] for y in sel], D(s, 0, 0)); put(f'fin{k}', 'dark', [[np.array(fq(y, RZ - .004)) * [w, 1, 1] for w in (1, -1)] for y in sel], D(0, 0, 1))
    Rq = np.r_[0, .004, .012, .024, .042, .06, .085, .11, .14, .17, np.linspace(.21, .80, 17), .82, .835, .86, .89, .92, .96, 1]; rw = lambda q: float(np.interp(yq(q), [0, .28], [.040, .047])); 
    def rp(q, u): a_, b_ = RL(q), RT(q); y = yq(q); w0 = abs(fq(max(y, .28), RZ)[0]) if y > .28 else rw(q); z = a_ + (b_ - a_) * u; f = (RT(q) - z) / max(.05, RT(q) - RZ); return [s * (w0 * np.clip(f, 0, 1) ** .9 + .0015 * (u < 1)), y, z]
    put('rudder', 'paint109', [[rp(q, u) for u in np.linspace(0, 1, 10)] for q in Rq], D(s, 0, 0)); put('rudder', 'paint109', [[np.array(rp(q, 0)) * [w, 1, 1] - [0, 0, .012 * (1 - w * w)] for w in (1, .5, 0)] for q in Rq], D(0, 0, -1)); put('rudder', 'paint109', [[np.array(rp(1, u)) * [w, 1, 1] for u in np.linspace(0, 1, 6)] for w in (1, 0)], D(0, -1, 0))
    tab = [(.345, RT(.345) - .002), (.345, RT(.345) - .078), (.60, RT(.60) - .085), (.60, RT(.60) - .002)] # trim tab, and the strips bent by hand above and below it
    for (q0, z0), (q1, z1) in zip(tab[:-1], tab[1:]): put('rudder', 'dark', [[np.array([rp(q0 + (q1 - q0) * v, 0)[0] * 0, yq(q0 + (q1 - q0) * v), z0 + (z1 - z0) * v]) + [s * (rp(q0 + (q1 - q0) * v, (z0 + (z1 - z0) * v - RL(.5)) / (RT(q0 + (q1 - q0) * v) - RL(.5)))[0] + .0012), g_ * (abs(q1 - q0) < .01), g_ * (abs(q1 - q0) >= .01)] for v in np.linspace(0, 1, 5)] for g_ in (-.003, .003)], D(s, 0, 0))
    for q0, q1, w in ((.17, .30, .040), (.66, .80, .022)): put('rudder', 'paint109', [[[s * .0015, yq(q), RT(q) - .006 + (w + .006) * v * (1 - .35 * (q in (q0,)) )] for v in (0, 1)] for q in np.linspace(q0, q1, 4)], D(s, 0, 0))
    # sheet over the gap between fin and body, drawn out forward
    put('body', 'paint109', [[[s * (.016 + .075 * (1 - v) ** 2.2) * np.sin(np.clip(u * 3, 0, 1) * np.pi / 2), np.interp(z_, [4.45, 5.0, 5.78], [.445, .385, .36]) - .035 + .11 * v * min(1, u * 1.6), z_] for v in np.linspace(0, 1, 7)] for u, z_ in zip(np.linspace(0, 1, 16), np.linspace(4.45, 5.775, 16))], D(s, .5, 0))
    # ---- undercarriage: hinged at the body, wheels fold outwards into the wing. Wheel 660 x 190, track 2.06 m
    # drawn with the strut 5 cm in, wheels where data/bf109k4.js has them. Folding turns the leg outwards and a little back, and lays the wheel flat
    # Places from the handbook part 2, figure 2, scaled by the track of 2.06 m: hinge at 0.60, end of the leg at 0.92 m. The wheel leans 19 degrees with its top inwards (figure 1), which lets it lie flat in the wing
    cen = np.array([s * 1.03, -1.52, -.78]); axl = np.array([s * np.cos(.33), np.sin(.33), 0]); hub = cen - axl * .065; top = np.array([s * .60, -.415, -.40]); g = 'gear' + n; d = hub - top; upn = np.array([-s * np.sin(.114), np.cos(.114), -.03]); upn /= np.linalg.norm(upn); wc = wing_pt(s * 1.66, .30, -1) + upn * WHEEL_UP
    along = d @ axl; r0 = d - axl * along; u0 = r0 / np.linalg.norm(r0); q_ = wc - top - upn * .065; u1 = q_ - upn * (q_ @ upn); u1 /= np.linalg.norm(u1); Rg = np.c_[u1, upn, np.cross(u1, upn)] @ np.c_[u0, axl, np.cross(u0, axl)].T; land = top + Rg @ (cen - top); assert np.abs(land - wc)[1] < .03, ('the wheel does not lie in the wing', land, wc)
    an_ = np.arccos(np.clip((np.trace(Rg) - 1) / 2, -1, 1)); ax_ = np.array([Rg[2, 1] - Rg[1, 2], Rg[0, 2] - Rg[2, 0], Rg[1, 0] - Rg[0, 1]]); leg = d / np.linalg.norm(d); rig[g] = dict(p=top.tolist(), a=(ax_ / np.linalg.norm(ax_)).tolist(), up=float(an_), leg=leg.tolist()); M.tube(g, 'steel', [top - leg * .05, top + d * .60], .050, 16); M.tube(g, 'steel', [top + d * .57, top + d * .61], .058, 16); M.tube(g, 'steel', [top + d * .58, top + d * .97], .036, 14); M.tube(g, 'steel', [top + d * .92, hub, cen - axl * .03], [.045, .045, .032], 12); M.tube(g, 'dark', [top + leg * .05 + [s * .03, 0, .06], top + d * .9 + [s * .01, 0, .055]], .008, 6)
    wh = 'wheel' + n; eu = np.array([-s * np.sin(.33), np.cos(.33), 0]); ring_ = lambda x, r, m_=45: [cen + axl * x + eu * r * np.cos(t) + np.array([0, 0, 1.]) * r * np.sin(t) for t in np.linspace(0, TAU, m_)]
    prof = [(-.072, .205), (-.084, .225), (-.094, .255), (-.090, .288), (-.072, .313), (-.045, .326), (0, .330), (.045, .326), (.072, .313), (.090, .288), (.094, .255), (.084, .225), (.072, .205)]; put(wh, 'tyre', [ring_(x, r) for x, r in prof], F(*cen))
    for sd in (-1, 1): put(wh, 'rlm02', [ring_(sd * x, r) for x, r in ((.074, .207), (.066, .196), (.045, .185), (.040, .10), (.062, .075), (.068, .045), (.066, .001))], D(*(axl * sd)))
    for h_ in range(8): t_ = TAU * h_ / 8; put(wh, 'dark', [[cen + axl * .0425 + (eu * np.cos(t_) + np.array([0, 0, 1.]) * np.sin(t_)) * .142 + (eu * np.cos(a_) + np.array([0, 0, 1.]) * np.sin(a_)) * r_ for a_ in np.linspace(0, TAU, 13)] for r_ in (.026, .001)], D(*axl)) # lightening holes
    rig[wh] = dict(p=cen.tolist(), a=(axl * s).tolist(), parent=g)
    # Covers in two sheets: cut out of the lower skin itself where they close the opening, and carried back from there to the leg that is out. So they lie flush when the wheel is in
    def low_skin(x, z): C_ = np.linspace(0, .9, 120); L_ = np.array([wing_pt(s * x, c_, -1) for c_ in C_]); return np.array([s * x, np.interp(z, L_[:, 2], L_[:, 1]), z])
    A_, B_ = np.array([.60, -.40]), np.array([1.66, .08]); AB = B_ - A_; PE = np.array([-AB[1], AB[0]]) / np.linalg.norm(AB); back = lambda q: top + Rg.T @ (q - top)
    for us, wf in ((np.linspace(-.06, .60, 8), lambda u: .097), (np.linspace(.605, 1.06, 14), lambda u: np.interp(u, [.6, .70, .78, .90, 1.0, 1.06], [.097, .10, .19, .245, .235, .18]))):
        for w, mt in ((0, 'paint109'), (.006, 'rlm02')): put(g, mt, [[back(low_skin(*(A_ + AB * u + PE * wf(u) * v)) + [0, w + .002, 0]) for v in np.linspace(-1, 1, 7)] for u in us], D(*(Rg.T @ (upn * (1 if w else -1)))))
    # the well itself: the shader leaves out the skin over wheel and leg (game/shaders/k4skin.gdshader), here only its rim
    put(f'wing{n}2', 'rlm02', [[wing_pt(s * (1.66 + .345 * np.cos(t)), np.clip((.08 + .345 * np.sin(t) + .585 - .066 * 1.66) / 1.85, .02, .9), -1) + np.array([0, h_, 0]) for t in th] for h_ in (0, .13)], F(s * 1.685, 50, .05) if 0 else ('from', (s * 1.66, -.2, .08)))
rig['rudder'] = dict(p=[0, .6, PX(1692)], a=[0, 1, 0])
# tail wheel, half drawn in
M.tube('gearT', 'steel', [(0, PY(300), PX(1572)), (0, PY(330), PX(1592))], .03, 10); put('gearT', 'tyre', [[[x, PY(335) + r * np.cos(t), PX(1600) + r * np.sin(t)] for t in np.linspace(0, TAU, 25)] for x, r in ((-.06, .10), (-.05, .155), (0, .172), (.05, .155), (.06, .10))], F(0, PY(335), PX(1600)))
for sd in (-1, 1): put('gearT', 'rlm02', [[[sd * .055, PY(335) + r * np.cos(t), PX(1600) + r * np.sin(t)] for t in np.linspace(0, TAU, 25)] for r in (.11, .001)], D(sd, 0, 0))
rig['gearT'] = dict(p=[0, PY(300), PX(1572)], a=[1, 0, 0])
# intake, oil cooler
c = np.linspace(0, TAU, 25); put('nose', 'paint109', [np.c_[-.50 + r * np.cos(c), -.05 + r * np.sin(c), np.full(25, PX(x))] for x, r in ((486, .10), (480, .125), (492, .135), (520, .135), (560, .11), (600, .06), (622, .02))], F(-.50, -.05, PX(540))); put('nose', 'dark', [np.c_[-.50 + r * np.cos(c), -.05 + r * np.sin(c), np.full(25, PX(488))] for r in (.10, .001)], D(0, 0, -1))
def belly(x): return PY(np.interp(x, [300, 348, 420, 500, 578], [398, 406, 411, 412, 412]))
put('nose', 'paint109', [[[w * .25 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .45, belly(x) + .03 - (dd + .03) * abs(np.sin(t)) ** .5, PX(x)] for t in np.linspace(0, -np.pi, 27)] for x, w, dd in ((334, .93, .070), (338, 1, .100), (360, 1.02, .118), (400, 1.02, .120), (440, 1, .100), (475, .95, .060), (505, .86, .020), (525, .78, -.01))], D(0, -1, 0))
put('nose', 'dark', [[[.225 * u, belly(336) + .01 - v * (1 - abs(u) ** 6 * .5), PX(337)] for u in np.linspace(-1, 1, 15)] for v in (0, .095)], D(0, 0, -1))
# ---- glass and its frames
# Windscreen and hood from the handbook part 1, figures 1, 4 and 8. The hood ends on the slope of figure 1
def roof(x): return HY(np.interp(x, [270, 293, 478, 585], [317, 313, 317.5, 325]))
from scipy.interpolate import PchipInterpolator as PI_
# Section of the hood: nearly upright sides up to two rails, a flat roof between them (handbook part 1, figure 6: one piece, no frame in the middle)
WQ = PI_([0, .25, .50, .66, .76, .88, 1], [.352, .333, .300, .268, .228, .115, 0]); HQ = PI_([0, .25, .50, .66, .76, .88, 1], [0, .32, .66, .87, .955, .990, 1]); RAIL = .74
def hood(u, q, o=0.): # u along, q up: 0 sill, 1 middle of the roof, o: outwards
    hh = float(HQ(q)); a_ = HX(293) + .012 * (1 - hh); y = sill + (roof(293 if u == 0 else 293 + (585 - 293) * u) - sill) * hh
    for _ in range(4): z = a_ + (slope(min(y, HY(326))) - a_) * u; y = sill + (roof((z + .083) / .00374 + 72) - sill) * hh
    w = float(WQ(q)); k = u ** 1.6; w = w + (cont(min(y, HY(326.2))) * (hh < .999) - w) * k; n_ = np.array([w, .35 * hh + .02, 0]) if q < .999 else np.array([0, 1., 0]); return np.array([w, y, z]) + o * n_ / np.linalg.norm(n_)
bars = []; qs = np.linspace(0, 1, 45); flip_ = lambda v, s: v * [s, 1, 1]
def pane(pts, out): put('glass', 'glass', [[pts[0], pts[1]], [pts[3], pts[2]]], D(*out))
def flat(L, wv, out): L = np.array(L); wv = np.broadcast_to(np.array(wv, float), L.shape); put('frames', 'frame109', [L - wv, L + wv], D(*out)) # a strip of sheet
A0 = np.array([.250, HY(388), HX(199)]); A1 = np.array([.185, HY(368), HX(217)]); A2 = np.array([.172, HY(322), HX(266)]); A3 = hood(0, RAIL); A4 = hood(0, 0)
pane([flip_(A1, -1), flip_(A2, -1), A2, A1], (0, .7, -1))
RF = [[A2 * [v, 1, 1] + (hood(0, 1 - (1 - RAIL) * abs(v)) * [np.sign(v), 1, 1] - A2 * [v, 1, 1]) * w for v in np.linspace(-1, 1, 13)] for w in np.linspace(0, 1, 4)]; put('glass', 'glass', RF, D(0, 1, 0)) # glass above the windscreen too, with two bars in it
for v in (-.13, .13): flat([A2 * [v, 1, 1] + [0, .003, 0], hood(0, 1) * [0, 1, 1] + [A3[0] * v, .003, 0]], (.011, 0, 0), (0, 1, 0))
for s in (-1, 1):
    a0, a1, a2, a3, a4 = (flip_(v, s) for v in (A0, A1, A2, A3, A4)); lower = [flip_(hood(0, q), s) for q in np.linspace(0, RAIL, 12)]; put('glass', 'glass', [[a0 + (a2 - a0) * t for t in np.linspace(0, 1, 12)], lower], D(s, .3, -.2)); pane([a0, a1, a2, a2], (s, .3, -.3)); H = np.array([[flip_(hood(u, q), s) for q in qs] for u in np.linspace(0, 1, 21)]); put('hood', 'glass', H, D(s, .7, 0))
    bars += [[a0, a1], [a0, a2], [a2, a3]]; flat([a0 + (a2 - a0) * t + [s * .003, .002, -.002] for t in (0, .5, 1)], (0, .008, .014), (s, .3, -.3)); M.tube('frames', 'frame109', [a1, a2], .013, 7); flat([a2 + [0, .004, 0], a3 + [0, .004, 0]], (.013, 0, 0), (0, 1, 0))
    for u, o_, w_ in ((0, .003, .024), (1, .004, .026)): # last hoop of the windscreen with the first of the hood; last hoop of the hood, on the slope
        L_ = np.array([flip_(hood(u, q, o_), s) for q in qs]); dirw = np.array([0, 0, w_]) if u == 0 else None; W_ = np.broadcast_to(dirw, L_.shape) if u == 0 else np.array([flip_(hood(1, q, o_), s) - flip_(hood(.955, q, o_), s) for q in qs]); M.tube('frames', 'frame109', [flip_(hood(u, q, -.006), s) for q in qs], .008, 7); put('frames', 'frame109', [L_ - W_, L_ + W_ * (1 if u == 0 else .15)], D(s, .7, 0))
    us = np.linspace(.01, .985, 16); put('frames', 'frame109', [[flip_(hood(u, RAIL + w, .003), s) for u in us] for w in (-.045, -.015, .015, .045)], D(s * .5, 1, 0)); put('frames', 'frame109', [[flip_(hood(u, q, .003), s) for u in us] for q in (.0, .05, .10)], D(s, 0, 0)) # rail of the roof, rail on the sill
    flat([a0 + [s * .002, .0, 0], a4 + [s * .002, .012, 0]], (0, .016, 0), (s, .2, 0))
    # the plate under the windscreen (Geraeteabdeckung) closes the gap down to the sill
    put('body', 'paint109', [[a0, a4], [[s * bsill(HX(225)), sill - .003, HX(222)], [s * bsill(HX(297)), sill - .003, HX(297)]]], D(s, .4, 0)); put('body', 'paint109', [[flip_(hood(u, 0), s), [s * bsill(hood(u, 0)[2]), sill - .003, hood(u, 0)[2]]] for u in np.linspace(0, .97, 12)], D(s, 1, 0))
bars += [[flip_(A1, -1), A1], [flip_(A2, -1), A2]]
M.box('frames', 'frame109', (-.05, roof(560) - .004, HX(548)), (.05, roof(560) + .012, HX(580))) # guide of the aerial wire
for b_ in bars: M.tube('frames', 'frame109', b_, .0095, 7)
# ---- cockpit: built round the old place of the eye and moved to the handbook's at the end
COCK = len(M.p) if hasattr(M, 'p') and isinstance(M.p, list) else None; true_sill = sill; SH = np.array([0, -.033, -.14]); sill = true_sill + .033
# Places of the gauges: measured in the picture of the handbook part 9A, figure 1, at 1.05 mm to the dot (its big gauges are 80 mm wide). Scales: ranges from its text, divisions (e)
ck = 'ck'; eye = [.065, .665, 1.17]; zb = .62; BX = lambda q: (q - 572) * .00105; BY = lambda q: .500 - (q - 320) * .00105
def plate(pts, z, mat='rlm66'): c = np.mean(pts, 0); [M.tri(ck, mat, (c[0], c[1], z), (pts[k][0], pts[k][1], z), (pts[k - 1][0], pts[k - 1][1], z), ((0, 0),) * 3) for k in range(len(pts))]
plate([(BX(a_), BY(b_)) for a_, b_ in ((398, 320), (768, 320), (834, 400), (834, 582), (655, 582), (655, 540), (390, 540), (310, 582), (310, 400))], zb); plate([(BX(a_), BY(b_)) for a_, b_ in ((428, 326), (640, 326), (661, 342), (650, 526), (432, 526), (414, 342))], zb + .006, 'rlm66b')
put(ck, 'rlm66', [[[BX(572) + .19 * np.cos(t) * r, .495 + .065 * np.sin(t) * r, zb - .03] for t in np.linspace(0, np.pi, 21)] for r in (1, .001)], D(0, 0, 1)); put(ck, 'rlm66', [[[BX(572) + .19 * np.cos(t), .495 + .065 * np.sin(t), z] for t in np.linspace(0, np.pi, 21)] for z in (zb - .03, .44)], D(0, 1, 0))
GA = dict(ias=(455, 378, 37, 0), vario=(626, 378, 37, 1), alt=(465, 470, 36, 2), comp=(543, 482, 37, 3), afn=(618, 471, 30, 4), press=(699, 374, 31, 5), cool=(758, 360, 21, 6), rpm=(700, 449, 36, 7), oilt=(768, 405, 20, 8), pitch=(772, 459, 30, 9), boost=(699, 540, 36, 10), fuel=(771, 546, 30, 11), mw=(686, 275, 24, 12), clock=(380, 392, 28, 13), gear=(372, 540, 32, 14))
def disc(part, mat, x, y, z, r, u0=0, v0=0, k=1., n=40): t = np.linspace(0, TAU, n + 1)[:-1]; M.add(part, mat, [(x, y, z)] + [(x + r * np.cos(q), y + r * np.sin(q), z) for q in t], [(0, 0, 1)] * (n + 1), [(u0 + .5 * k, v0 + .5 * k)] + [(u0 + k * (.5 + .5 * np.cos(q)), v0 + k * (.5 - .5 * np.sin(q))) for q in t], [w for q in range(n) for w in (0, 1 + q, 1 + (q + 1) % n)])
def hand(name, g, length, wide, v0, v1, a0, a1, tail=.25, lift=0.):
    x, y, r, _ = GA[g]; x, y, r = BX(x), BY(y), r * .00105 * .9; z = zb + .014 + lift; L = r * length; w = r * wide; part = 'n_' + name
    for tri in (((x - w, y - L * tail, z), (x + w, y - L * tail, z), (x + w * .7, y + L * .8, z)), ((x - w, y - L * tail, z), (x + w * .7, y + L * .8, z), (x - w * .7, y + L * .8, z)), ((x - w * .7, y + L * .8, z), (x + w * .7, y + L * .8, z), (x, y + L, z))): M.tri(part, 'needle109', *tri, ((0, 0),) * 3)
    rig[part] = dict(p=[x, y, z], a=[0, 0, -1], v0=v0, v1=v1, a0=a0, a1=a1)
for g, (x, y, r, c) in GA.items(): r_ = r * .00105; M.tube(ck, 'dark', [(BX(x), BY(y), zb - .0), (BX(x), BY(y), zb + .010)], r_, 28); disc('dials', 'dials109', BX(x), BY(y), zb + .0105, r_ * .92, (c % 4) / 4, (c // 4) / 4, .25)
x, y, r = BX(540), BY(378), .042; M.tube(ck, 'dark', [(x, y, zb), (x, y, zb + .010)], r, 32); disc('horizon', 'horizon109', x, y, zb + .0105, r * .92)
hand('ias', 'ias', .82, .05, 100, 900, 0, 330); hand('vario', 'vario', .80, .05, -30, 30, -250, 70); hand('altf', 'alt', .84, .045, 0, 1, 0, 360, lift=.002); hand('altk', 'alt', .50, .08, 0, 10, 0, 360); hand('comp', 'comp', .78, .07, 0, 360, 0, 360); hand('fuelp', 'press', .74, .05, 0, 3, -150, -30); hand('oilp', 'press', .74, .05, 0, 15, 150, 30, lift=.002)
hand('cool', 'cool', .74, .07, 0, 130, -120, 120); hand('oilt', 'oilt', .74, .07, 0, 130, -120, 120); hand('rpm', 'rpm', .82, .05, 500, 3500, -150, 150); hand('pitch', 'pitch', .74, .05, 0, 1, -80, 80); hand('boost', 'boost', .82, .05, .6, 1.8, -150, 150); hand('fuel', 'fuel', .74, .05, 0, 400, -110, 110); hand('mw', 'mw', .72, .06, 0, 1, -130, 130); hand('hour', 'clock', .50, .09, 0, 12, 0, 360); hand('minute', 'clock', .78, .05, 0, 12, 0, 360, lift=.002)
# ---- the fittings, by their numbers in the handbook part 9A, figure 1 (page 7). Places from that drawing and from the photographs part 4, figures 1, 2 and 5 (left side) and part 9A, figure 8 (right side); sizes by eye from the same (e)
def knob(x, y, z, r, mat='black109', part=ck, n=10): put(part, mat, [[[x + r * np.sin(a_) * np.cos(t), y + r * np.cos(a_), z + r * np.sin(a_) * np.sin(t)] for t in np.linspace(0, TAU, n + 1)] for a_ in np.linspace(0, np.pi, 6)], F(x, y, z))
def rod(pts, r, mat='black109', n=8, part=ck): M.tube(part, mat, pts, r, n)
def drum(c, ax, r, h, mat='rlm66', n=24, part=ck): c = np.array(c, float); d = np.array(ax, float); d /= np.linalg.norm(d); M.tube(part, mat, [c, c + d * h], r, n)
def block(c, half, mat='rlm66', yaw=0., pitch=0., part=ck): # a box that may stand at an angle
    cy_, sy_, cp, sp = np.cos(yaw), np.sin(yaw), np.cos(pitch), np.sin(pitch); A_ = np.array([[cy_, 0, sy_], [0, 1, 0], [-sy_, 0, cy_]]) @ np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]); c = np.array(c, float); h_ = np.array(half, float)
    for ax in range(3):
        for sg in (-1, 1):
            u, v = [q for q in range(3) if q != ax]; P = np.zeros((2, 2, 3)); 
            for a_ in (0, 1):
                for b_ in (0, 1): w = np.zeros(3); w[ax] = sg * h_[ax]; w[u] = (a_ * 2 - 1) * h_[u]; w[v] = (b_ * 2 - 1) * h_[v]; P[a_, b_] = c + A_ @ w
            put(part, mat, P, F(*c))
    return lambda q: c + A_ @ np.array(q, float)
WX = lambda y: float(np.interp(y, [-.275, 0, sill], [.30, .345, .325])) # half width between the walls
# 52 cover of the MK 108 between the legs, 51 auxiliary board with the fuse box ZSK 244 A, 54 cocking knob
put(ck, 'rlm66b', [[[.135 * np.cos(t), .20 - .44 * u, zb - .10 + .20 * np.sin(t) * (1 - .35 * u) + .05 * u] for t in np.linspace(np.pi, 0, 25)] for u in np.linspace(0, 1, 10)], F(0, 0, zb - .2)); M.box(ck, 'rlm66', (BX(516), BY(716), zb - .02), (BX(620), BY(570), zb + .086)); M.box(ck, 'rlm02', (BX(518), BY(714), zb + .086), (BX(618), BY(572), zb + .091))
rod([(BX(556), BY(650), zb + .09), (BX(556), BY(590), zb + .104)], .007, 'black109', 6); drum((BX(556), BY(622), zb + .091), (0, 0, 1), .013, .006, 'black109')
for k in range(4): drum((BX(604), BY(596 + 28 * k), zb + .091), (0, 0, 1), .0075, .007, 'bare109', 12); drum((BX(604), BY(596 + 28 * k), zb + .098), (0, 0, 1), .005, .002, 'black109', 12)
for x_ in (522, 614):
    for y_ in (578, 708): drum((BX(x_), BY(y_), zb + .091), (0, 0, 1), .003, .0012, 'bare109', 8)
rod([(.03, -.02, zb + .11), (.03, -.02, zb + .15)], .010, 'bare109'); drum((.03, -.02, zb + .15), (0, 0, 1), .019, .014, 'black109', 16); rod([(-.02, -.03, zb + .11), (.03, -.02, zb + .12)], .006, 'bare109')
for s in (-1, 1):
    put(ck, 'rlm66', [[[s * WX(y), y, z] for z in np.linspace(.10, 1.60, 12)] for y in np.linspace(-.275, sill, 7)], D(-s, 0, 0)); M.box(ck, 'rlm66b', (min(s * .325, s * .345), sill - .03, zb - .02), (max(s * .325, s * .345), sill + .004, 1.7))
    for z in np.linspace(.74, 1.60, 7): # frames of the side wall: a flange riveted to it
        put(ck, 'rlm66b', [[[s * (WX(y) - .004), y, z + d] for d in (-.011, .011)] for y in np.linspace(-.27, sill - .03, 9)], D(-s, 0, 0))
        for y in np.linspace(-.24, sill - .05, 12): drum((s * (WX(y) - .004), y, z), (-s, 0, 0), .0022, .0010, 'rlm66', 6)
    # pedal (part 4, figure 2): toe plate with ribs and strap above, slotted heel shell below, on a slide
    pd = 'pedal' + 'LR'[s > 0]; cx = s * .150; put(pd, 'bare109', [[[cx + q * (.046 - .012 * u), -.100 + .105 * u, .345 - .030 * u] for q in (-1, 1)] for u in (0, 1)], D(0, .2, 1)); put(pd, 'bare109', [[[cx + q * (.046 - .012 * u), -.100 + .105 * u, .342 - .030 * u] for q in (-1, 1)] for u in (0, 1)], D(0, -.2, -1))
    for k in range(9): y_ = -.030 + .0042 * k; rod([(cx - .036, y_, .329 - .0012 * k), (cx + .036, y_, .329 - .0012 * k)], .0017, 'bare109', 5, pd)
    def heel(a_, u): r_ = .036 + .026 * u; return [cx + r_ * np.sin(a_), -.145 - .100 * u, .352 + r_ * .55 * np.cos(a_) - .012]
    edge_ = np.linspace(-1.25, 1.25, 8)
    for k in range(7): # seven ribs leave the slots open
        for a0_, a1_, u0, u1 in ((edge_[k], edge_[k + 1], 0, .22), (edge_[k], edge_[k + 1], .80, 1)) + (((edge_[k], edge_[k + 1], .22, .80),) if k % 2 == 0 else ()): put(pd, 'bare109', [[heel(a_, u) for a_ in np.linspace(a0_, a1_, 4)] for u in (u0, u1)], D(0, 0, 1))
    rod([heel(a_, 1) for a_ in np.linspace(-1.25, 1.25, 12)], .0035, 'bare109', 6, pd); rod([(cx - .03, -.14, .36), (cx - .034, -.10, .345)], .005, 'bare109', 6, pd); rod([(cx + .03, -.14, .36), (cx + .034, -.10, .345)], .005, 'bare109', 6, pd)
    put(pd, 'seat109', [[[cx + .058 * np.sin(a_), -.060 + .010 * np.sin(a_) + w, .345 + .050 * np.cos(a_)] for a_ in np.linspace(-1.75, 1.75, 17)] for w in (-.011, .011)], D(0, 0, 1)); put(pd, 'seat109', [[[cx + .056 * np.sin(a_), -.060 + .010 * np.sin(a_) + w, .345 + .048 * np.cos(a_)] for a_ in np.linspace(-1.75, 1.75, 17)] for w in (-.011, .011)], D(0, 0, -1))
    rod([(cx, -.262, .20), (cx, -.262, .48)], .009, 'bare109'); block((cx, -.250, .345), (.030, .010, .035), 'black109', part=pd)
    # 18 ultraviolet lamp on the foot of the windscreen, 3 air for the cabin
    rod([(s * .285, sill + .045, .66), (s * .262, sill + .125, .70)], .0165, 'black109', 14); rod([(s * .300, sill + .00, .65), (s * .285, sill + .045, .66)], .007, 'bare109', 8); drum((s * .262, sill + .125, .70), (-s * .3, .8, .4), .013, .002, 'glass109', 14)
    drum((s * (WX(.08) - .002), .08, 1.33), (-s, 0, 0), .026, .012, 'rlm66b', 18); rod([(s * (WX(.08) - .02), .055, 1.33), (s * (WX(.08) - .02), .105, 1.33)], .006, 'black109', 8)
# floor, step over the spar with its slots (the box ahead of the seat), rear wall
put(ck, 'rlm66', [[[x, -.275, z] for z in np.linspace(.10, 1.60, 4)] for x in (-.3, .3)], D(0, 1, 0)); put(ck, 'rlm66', [[[x, y, 1.34 + (y - .1) * .36] for x in np.linspace(-.35, .35, 5)] for y in np.linspace(-.275, sill + .02, 5)], D(0, 0, -1)); put(ck, 'rlm66', [[[x, sill - .01, z] for x in (-.33, .33)] for z in (1.42, 1.60)], D(0, 1, 0)); put(ck, 'black109', [[[x, y, .12] for x in (-.28, .28)] for y in (-.275, .36)], D(0, 0, 1))
put(ck, 'rlm66b', [[[x, y_, z_] for x in np.linspace(-.20, .20, 5)] for y_, z_ in ((-.274, .80), (-.205, .815), (-.185, .84), (-.150, 1.02))], D(0, 1, -.3))
for x0_, x1_ in ((-.165, -.02), (.02, .165)):
    for z_ in (.86, .925): put(ck, 'black109', [[[x, -.1835 + (z_ + d - .84) * .194, z_ + d] for x in (x0_, x1_)] for d in (-.006, .006)], D(0, 1, 0))
M.box(ck, 'rlm66b', (-.205, -.155, 1.01), (.205, -.120, 1.40)); put(ck, 'seat109', [[[x, -.085 - .030 * (abs(x) / .19) ** 4 - .02 * max(0, (1.06 - z) / .05) ** 2, z] for x in np.linspace(-.19, .19, 13)] for z in np.linspace(1.015, 1.38, 9)], D(0, 1, 0)); M.box(ck, 'seat109', (-.19, -.122, 1.015), (.19, -.112, 1.38)); M.box(ck, 'rlm66', (-.21, -.14, 1.38), (.21, .34, 1.41)); M.box(ck, 'rlm66', (-.15, .40, 1.36), (.15, .70, 1.372)); M.tube(ck, 'bare109', [(-.15, .44, 1.37), (-.25, sill, 1.50)], .01, 6); M.tube(ck, 'bare109', [(.15, .44, 1.37), (.25, sill, 1.50)], .01, 6)
# 53 stick KG 13 A: the tube comes up between the legs with a bend, a clamp, the black grip, 57 trigger of the MG 131, 56 button of the cannon, 55 bomb button
M.tube('stick', 'rlm66', [(0, -.25, .86), (.005, -.215, .855), (.022, -.165, .865), (.032, -.125, .88)], [.024, .024, .021, .019], 14); M.tube('stick', 'black109', [(.0315, -.130, .878), (.0335, -.112, .8845)], .023, 14); M.tube('stick', 'black109', [(.033, -.115, .883), (.036, -.09, .893), (.040, -.05, .898), (.042, -.02, .897), (.043, .005, .895), (.044, .026, .886), (.044, .036, .874)], [.019, .021, .0185, .020, .022, .020, .012], 14)
M.tube('stick', 'bare109', [(.044, .030, .868), (.0445, .014, .860), (.044, -.012, .866)], [.0055, .0065, .004], 8); knob(.044, .044, .886, .0085, 'red109', 'stick'); drum((.024, .012, .893), (-1, .2, 0), .008, .006, 'bare109', 12, 'stick'); rod([(.033, -.115, .90), (.020, -.19, .895), (.01, -.26, .92)], .0045, 'black109', 6, 'stick'); rig['stick'] = dict(p=[0, -.25, .86], a=[1, 0, 0])
# ---- left side. 16 power lever with its thumb switch on the large round box, 14 fuel cock, 13 quick stop, 15 winter start, 12 end switch
LX = -.338; QC = np.array([LX, .055, .835]); drum(QC, (1, 0, 0), .110, .020, 'rlm66b', 40); drum(QC + [.020, 0, 0], (1, 0, 0), .022, .030, 'rlm66', 20); drum(QC + [.050, 0, 0], (1, 0, 0), .012, .004, 'bare109', 12); arc = lambda r, a_: QC + [.021, r * np.cos(a_), r * np.sin(a_)]
put(ck, 'black109', [[arc(r, a_) for a_ in np.linspace(-1.05, .75, 24)] for r in (.082, .092)], D(1, 0, 0)); rod([arc(.113, a_) for a_ in np.linspace(-1.5, 1.7, 30)], .0055, 'rlm66', 8)
for a_ in np.linspace(0, TAU, 9)[:-1]: q = arc(.103, a_); drum(q, (1, 0, 0), .0035, .002, 'bare109', 8)
M.tube('lever', 'bare109', [(LX + .030, .055, .835), (LX + .034, .165, .835), (LX + .046, .205, .835)], [.010, .008, .008], 10); M.tube('lever', 'black109', [(LX + .046, .200, .835), (LX + .048, .222, .835), (LX + .050, .285, .835), (LX + .050, .300, .835)], [.014, .018, .019, .012], 14); rod([(LX + .066, .262, .835), (LX + .076, .262, .835)], .006, 'bare109', 8, 'lever')
for k in range(5): M.tube('lever', 'rlm66', [(LX + .0490, .228 + .011 * k, .835), (LX + .0490, .231 + .011 * k, .835)], .0200, 14)
rig['lever'] = dict(p=[LX + .030, .055, .835], a=[1, 0, 0])
for a_, L_, col in ((-1.0, .075, 'red109'), (.95, .070, 'yellow109')): q0, q1 = QC + [.045, 0, 0], QC + [.050, L_ * np.cos(a_), L_ * np.sin(a_)]; rod([q0, q1], .0055, 'bare109'); knob(*q1, .0115, col)
drum((LX + .002, .215, .760), (1, .1, 0), .027, .045, 'rlm66', 20); drum((LX + .047, .2195, .760), (1, .1, 0), .022, .004, 'black109', 20); rod([(LX + .02, .205, .735), (LX + .05, .17, .70), (-.27, .13, .655)], .006, 'black109') # small motor and its lead
rod([(LX + .006, .16, .90), (LX + .012, .215, .89), (LX + .010, .26, .87), (LX + .006, .25, .80)], .0065, 'black109'); rod([(LX + .006, -.02, .93), (LX + .012, .02, .955), (LX + .008, .10, .945), (LX + .006, .16, .90)], .0065, 'black109')
rod([(LX + .012, sill - .060, .700), (LX + .040, sill - .052, .690)], .008, 'rlm02', 10); rod([(LX + .038, sill - .078, .690), (LX + .042, sill - .026, .688)], .0075, 'red109', 8)  # 19 emergency release of the hood
rod([(LX + .018, .020, .955), (LX + .018, .055, 1.60)], .0035, 'bare109', 6); rod([(LX + .018, .000, .955), (LX + .018, .030, 1.60)], .0035, 'bare109', 6); rod([(LX + .020, .030, 1.02), (LX + .020, .034, 1.10)], .0095, 'rlm02', 10); knob(LX + .026, .037, 1.03, .012, 'black109') # 5 locks the tail wheel
block((LX + .012, .145, 1.10), (.010, .026, .020), 'rlm66b'); rod([(LX + .022, .135, 1.10), (LX + .040, .160, 1.10)], .005, 'bare109'); knob(LX + .042, .165, 1.10, .009, 'red109') # 4 valves
drum((LX + .002, -.085, .95), (1, 0, 0), .020, .030, 'brass109', 16); rod([(LX + .032, -.085, .95), (LX + .085, -.085, .95)], .005, 'bare109'); rod([(LX + .085, -.110, .95), (LX + .085, -.060, .95)], .008, 'black109') # 8 hand pump for starting
rod([(LX + .03, -.13, .86), (LX + .055, -.10, .80)], .009, 'yellow109', 8); rod([(LX + .035, -.120, .80), (LX + .075, -.082, .80)], .007, 'yellow109', 8) # 9 emergency release of bombs or tank
M.box(ck, 'rlm66', (LX, -.235, .925), (LX + .075, -.150, .970)); put(ck, 'glass109', [[[x, y, .924] for x in (LX + .012, LX + .064)] for y in (-.215, -.170)], D(0, 0, -1)); put(ck, 'black109', [[[x, -.1495, z] for x in (LX + .010, LX + .066)] for z in (.932, .963)], D(0, 1, 0)); rod([(LX + .038, -.1485, .956), (LX + .050, -.1485, .938)], .0018, 'needle109', 4) # 7 where the tailplane stands
# 1, 2 hand wheels: five broad spokes, the front one for the tailplane, the other for the flaps
for x, z, r in ((-.285, 1.120, .145), (-.318, 1.135, .145)):
    put(ck, 'rlm66b', [[[x + .0095 * np.cos(q), -.06 + (r + .0125 * np.sin(q)) * np.cos(t), z + (r + .0125 * np.sin(q)) * np.sin(t)] for t in np.linspace(0, TAU, 49)] for q in np.linspace(0, TAU, 9)][::-1], F(x, -.06, z) if 0 else D(1, 0, 0)); drum((x - .008, -.06, z), (1, 0, 0), .026, .018, 'rlm66b', 20); drum((x + .010, -.06, z), (1, 0, 0), .011, .008, 'bare109', 12)
    for k in range(5):
        t = TAU * k / 5 + .3; u_, v_ = np.array([0, np.cos(t), np.sin(t)]), np.array([0, -np.sin(t), np.cos(t)]); c_ = np.array([x, -.06, z])
        for sd in (-1, 1): put(ck, 'rlm66b', [[c_ + [.004 * sd, 0, 0] + u_ * q + v_ * w * (.020 - .05 * (q - .02)) for w in (-1, 1)] for q in (.02, r)], D(sd, 0, 0))
rod([(-.34, -.06, 1.128), (-.27, -.06, 1.120)], .008, 'bare109')
# 20 starter switch, 21 buttons of the undercarriage, 23 its lights, 24 ignition switch, 25 MW 50, 28 main switch: the board under the left end of the panel
b = block((BX(372), BY(600), zb + .012), (.052, .050, .010), 'rlm66', pitch=-.15); 
for k, (u, v, c_) in enumerate(((-.030, .022, 'red109'), (-.030, -.004, 'green109'), (-.030, -.030, 'black109'))): drum(b((u, v, .010)), (0, .15, 1), .0085, .008, c_, 14)
drum(b((.018, .010, .010)), (0, .15, 1), .024, .008, 'rlm66b', 24); rod([b((.006, -.004, .022)), b((.032, .026, .022))], .006, 'yellow109', 8)
for k in range(3): drum(b((-.004 + .022 * k, -.034, .010)), (0, .15, 1), .0055, .004, 'bare109', 10); rod([b((-.004 + .022 * k, -.034, .012)), b((-.004 + .022 * k, -.026, .026))], .0028, 'bare109', 6)
b = block((BX(437), BY(556), zb + .010), (.020, .018, .008), 'rlm66'); [rod([b((-.008 + .016 * k, 0, .008)), b((-.008 + .016 * k, .008, .022))], .0028, 'bare109', 6) for k in range(2)]; knob(BX(412), BY(405), zb + .016, .007, 'red109')
# 29 safety switch of the guns, 30 counters of the rounds, 33 foot of the sight: on the cowl above the panel
M.box(ck, 'rlm66b', (BX(428), .512, zb - .028), (BX(508), .556, zb - .010))
for k in range(2): M.box(ck, 'black109', (BX(464 + 20 * k), .516, zb - .010), (BX(476 + 20 * k), .552, zb - .007)); M.box(ck, 'white109', (BX(466 + 20 * k), .516, zb - .007), (BX(474 + 20 * k), .516 + (.030 if k else .028), zb - .0062))
drum((BX(442), .532, zb - .010), (0, 0, 1), .009, .008, 'black109', 14); rod([(BX(442), .532, zb - .004), (BX(442), .544, zb + .006)], .0032, 'red109', 6)
# 49 emergency lowering of the undercarriage, 50 lamp for the last fuel, 58 lever of the radiator flaps, 59 quick drain
rod([(BX(806), BY(528), zb + .010), (BX(806), BY(528), zb + .032)], .006, 'bare109'); rod([(BX(786), BY(528), zb + .034), (BX(826), BY(528), zb + .034)], .008, 'red109', 10); drum((BX(806), BY(572), zb), (0, 0, 1), .009, .008, 'bare109', 14); drum((BX(806), BY(572), zb + .008), (0, 0, 1), .0065, .003, 'red109', 14)
RX = .335; rod([(RX - .01, -.10, .70), (RX - .055, -.055, .74)], .006, 'bare109'); rod([(RX - .060, -.060, .720), (RX - .060, -.050, .765)], .011, 'black109', 10); rod([(RX - .03, .06, .68), (RX - .045, .04, .71)], .005, 'bare109'); knob(RX - .047, .037, .714, .011, 'red109')
# ---- right side. 60 circuit breakers on a slanting board, 61 deviation card
q0, q1 = np.array([RX - .006, sill - .045, .70]), np.array([RX - .012, -.06, .86]); wd = np.array([0, .030, .065]); put(ck, 'rlm02', [[q0 + [-.014, 0, 0], q1 + [-.014, 0, 0]], [q0 + wd + [-.014, 0, 0], q1 + wd + [-.014, 0, 0]]], D(-1, 0, 0)); put(ck, 'rlm02', [[q0, q1], [q0 + [-.014, 0, 0], q1 + [-.014, 0, 0]]], D(0, -.3, -1)); put(ck, 'rlm02', [[q0 + wd, q1 + wd], [q0 + wd + [-.014, 0, 0], q1 + wd + [-.014, 0, 0]]], D(0, .3, 1))
for k in range(13):
    c_ = q0 + (q1 - q0) * (k + .7) / 13.4 + wd * .32 + [-.014, 0, 0]; drum(c_, (-1, 0, 0), .0078, .009, 'black109', 12); drum(c_ + [-.009, 0, 0], (-1, 0, 0), .0045, .002, 'red109' if k % 4 == 1 else 'white109', 10)
    c_ = c_ + wd * .42; put(ck, 'white109', [[c_ + [-.0006, a_, d_] for d_ in (-.010, .010)] for a_ in (-.0045, .0045)], D(-1, 0, 0))
put(ck, 'rlm66b', [[[WX(y) - .006, y, z] for z in (.955, 1.045)] for y in (.03, .20)], D(-1, 0, 0)); put(ck, 'white109', [[[WX(y) - .0075, y, z] for z in (.965, 1.035)] for y in (.04, .19)], D(-1, 0, 0))
for k in range(8): y = .055 + .017 * k; put(ck, 'rlm66', [[[WX(y) - .0082, y + d, z] for z in (.972, 1.028)] for d in (0, .0011)], D(-1, 0, 0))
# 65 breathing regulator, 62 oxygen watch, 63 oxygen pressure, 66 valve, 64 sight glass, 72 hose
M.box(ck, 'rlm66b', (.235, -.262, .860), (.325, -.105, .985)); put(ck, 'rlm02', [[[.240 + .080 * u, -.105 + .024 * np.sin(np.pi * v) * np.sin(np.pi * np.clip(u, .06, .94)) ** .4, .872 + .100 * v] for u in np.linspace(0, 1, 9)] for v in np.linspace(0, 1, 11)], D(0, 1, 0)); drum((.280, -.150, .986), (0, 0, 1), .011, .008, 'yellow109', 14)
for x, z, r in ((.262, .815, .026), (.312, .838, .024)): drum((x, -.105, z), (0, 1, .25), r, .014, 'black109', 26); disc_ = np.array([0, 1, .25]) / np.hypot(1, .25); c_ = np.array([x, -.105, z]) + disc_ * .0148; put(ck, 'white109', [[c_ + [r * .82 * np.cos(t) * k, -.25 * r * .82 * np.sin(t) * k * .97, r * .82 * np.sin(t) * k * .97] for t in np.linspace(0, TAU, 21)] for k in (1, .001)], D(0, 1, .2)); rod([c_ + disc_ * .001, c_ + disc_ * .001 + [r * .5, -.05 * r, .2 * r]], .0014, 'red109', 4)
M.box(ck, 'rlm66', (.235, -.262, .78), (.330, -.108, .860)); drum((.285, -.10, .775), (0, 1, 0), .013, .022, 'blue109', 14); rod([(.285, -.10, .775), (.285, -.20, .74), (.31, -.26, .70)], .006, 'bare109')
hs = [(.245, -.16, .88), (.225, -.13, .87), (.222, -.08, .90)]; M.tube(ck, 'hose109', hs, .015, 12)
t_ = np.linspace(0, 1, 40); hose = np.array([[WX(.1) - .020, .135 + .060 * np.sin(np.pi * (q * 1.75 - .25)), 1.10 + .30 * np.sin(np.pi * min(q * 1.1, 1) * .62)] for q in t_]); M.tube(ck, 'hose109', hose, .0155, 12)
for k in range(1, 39): d_ = hose[k + 1] - hose[k - 1]; d_ /= np.linalg.norm(d_); M.tube(ck, 'hose109', [hose[k] - d_ * .0022, hose[k] + d_ * .0022], .0175, 12)
# 67, 68, 69, 70, 71 radio FuG 16 ZY, FuG 25 a and the plug of the flying helmet: boxes on the bench
M.box(ck, 'rlm66', (.232, -.262, .985), (.335, -.160, 1.42)); 
for x0, x1, z0, z1, h_, kn in ((.236, .296, .995, 1.075, .045, .017), (.300, .334, .990, 1.040, .038, .010), (.300, .334, 1.046, 1.096, .038, .010), (.236, .296, 1.082, 1.150, .030, .014)):
    M.box(ck, 'rlm66b', (x0, -.160, z0), (x1, -.160 + h_, z1)); xm, zm = (x0 + x1) / 2, (z0 + z1) / 2; drum((xm, -.160 + h_, zm), (0, 1, 0), kn, .010, 'black109', 18); rod([(xm - kn, -.147 + h_, zm), (xm + kn, -.147 + h_, zm)], .003, 'white109', 6)
    for a_, b_ in ((x0 + .004, z0 + .004), (x1 - .004, z0 + .004), (x0 + .004, z1 - .004), (x1 - .004, z1 - .004)): drum((a_, -.160 + h_, b_), (0, 1, 0), .0022, .001, 'bare109', 6)
for k in range(4): rod([(.285 + (.036 + .004 * k) * np.cos(t), -.154 + .003 * k, 1.225 + (.036 + .004 * k) * np.sin(t)) for t in np.linspace(0, TAU, 25)], .0032, 'black109', 6)
drum((.285, -.160, 1.225), (0, 1, 0), .022, .012, 'black109', 20); rod([(.255, -.145, 1.19), (.262, -.11, 1.16), (.28, -.12, 1.12)], .0035, 'black109', 6)
# wires along the walls
for s, L_ in ((-1, [(.30, .60), (.24, .70), (.255, .95), (.245, 1.30), (.25, 1.58)]), (1, [(.29, .62), (.30, .90), (.285, 1.20), (.29, 1.58)])):
    for k in range(3): rod([(s * (WX(y) - .007), y - .0075 * k, z) for y, z in L_], .0028, ('black109', 'rlm02', 'black109')[k], 6)
gz = .665; M.box('revi', 'dark', (.030, .505, gz - .055), (.100, .580, gz + .050)); M.tube('revi', 'dark', [(.065, .58, gz), (.065, .600, gz)], .030, 20); M.tube('revi', 'steel', [(BX(572), .47, gz - .02), (.05, .50, gz - .02)], .010, 8); M.quad('reviglass', 'sightglass', (.022, .607, gz + .035), (.108, .607, gz + .035), (.108, .722, gz - .034), (.022, .722, gz - .034))
for a_, b_ in (((.022, .607, gz + .035), (.022, .722, gz - .034)), ((.108, .607, gz + .035), (.108, .722, gz - .034))): M.tube('revi', 'dark', [a_, b_], .0012, 6)
rig['eye'] = (np.array(eye) + SH).tolist(); rig['revi'] = (np.array([.065, .665, gz]) + SH).tolist(); rig['board'] = zb - .012 + SH[2]
print('cockpit', sum(len(q[3]) for (p_, m_), L_ in M.parts.items() if p_ in ('ck', 'stick', 'lever', 'pedalL', 'pedalR') for q in L_) // 3, 'triangles')
MOVE = {'ck', 'dials', 'horizon', 'stick', 'lever', 'pedalL', 'pedalR', 'revi', 'reviglass'} | {k for k in rig if k.startswith('n_')}
for k in [q for q in MOVE & set(rig) if isinstance(rig[q], dict)]: rig[k]['p'] = (np.array(rig[k]['p']) + SH).tolist()
M.shift(MOVE, SH); sill = true_sill
# ---- what shows when skin is gone: ribs, spar and the channel near the flaps, a hair inside the skin
S = Mesh(); INS = .994; W = [0.25, 0.50, 0.82, 1.14, 1.425, 1.675, 1.943, 2.248, 2.553, 2.918, 3.076, 3.264, 3.458, 3.641, 3.832, 4.035, 4.45, 4.80]; O_ = M; M = S
def inner(s, y, c, u): a_, b_ = wing_pt(s * y, c, 1), wing_pt(s * y, c, -1); m = (a_ + b_) / 2; return m + (a_ - b_) / 2 * u * .965
for s in (-1, 1):
    for y in W: put('frame', 'rib', [[inner(s, y, c, u) for c in np.linspace(.03, .74, 22)] for u in (-1, 1)], D(s, 0, 0))
    for c, w in ((.45, .035), (.74, .012)):
        put('frame', 'rib', [[inner(s, y, c, u) for y in np.linspace(.1, 4.85, 20)] for u in (-1, 1)], D(0, 0, 1))
        for u in (-1, 1): put('frame', 'rib', [[inner(s, y, c + w * q / (2.34 - .291 * y), u) for y in np.linspace(.1, 4.85, 20)] for q in (-1, 1)], D(0, u, 0))
    for c in (.10, .18, .27, .36, .54, .63):
        for u in (-1, 1): put('frame', 'rib', [[inner(s, y, c + w, u) for y in np.linspace(.3, 4.5, 16)] for w in (-.006, .006)], D(0, u, 0))
M = O_; S.save(f'{G}/models/raw/k4in.bin')
# ---- faces of the gauges: one picture of four by four
from PIL import Image, ImageDraw, ImageFont
Q = 512; im = Image.new('RGB', (Q * 4, Q * 4), (9, 9, 10)); dr = ImageDraw.Draw(im); INK, YE, RD = (226, 222, 200), (214, 170, 30), (190, 40, 25)
font = lambda n: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', n)
def face(g, v0, v1, a0, a1, big, small, fmt, text, arcs=(), fs=52, tr=.66):
    c = GA[g][3]; cx, cy_ = (c % 4 + .5) * Q, (c // 4 + .5) * Q; pol = lambda v, r: (lambda q: (cx + r * 256 * np.sin(q), cy_ - r * 256 * np.cos(q)))(np.radians(a0 + (v - v0) / (v1 - v0) * (a1 - a0)))
    for lo, hi, col in arcs: dr.line([pol(v, .95) for v in np.linspace(lo, hi, 30)], fill=col, width=14)
    for v in np.arange(v0, v1 + small / 2, small): dr.line([pol(v, .97), pol(v, .88)], fill=INK, width=4)
    for v in np.arange(v0, v1 + big / 2, big):
        dr.line([pol(v, .97), pol(v, .82)], fill=INK, width=9); w = fmt(v)
        if w: dr.text(pol(v, tr), w, font=font(fs), fill=INK, anchor='mm')
    for k, w in enumerate(text): dr.text((cx, cy_ + 70 + 42 * k), w, font=font(34), fill=INK, anchor='mm')
n0 = lambda v: f'{v:.0f}'
face('ias', 100, 900, 0, 330, 100, 20, n0, ['km/h'], [(0 + 100, 250, INK), (850, 900, RD)], 46); face('vario', -30, 30, -250, 70, 10, 2, lambda v: n0(abs(v)), ['m/s']); face('alt', 0, 10, 0, 360, 1, .2, lambda v: n0(v) if v < 9.5 else '', ['x 100 m', 'x 1 km'])
face('comp', 0, 360, 0, 360, 30, 10, lambda v: {0: 'N', 90: 'O', 180: 'S', 270: 'W'}.get(round(v) % 360 if v < 359 else -1, n0(v / 10) if v < 359 else ''), []); face('afn', -1, 1, -40, 40, 1, .25, lambda v: '', ['AFN 2']); face('press', 0, 3, -150, -30, 1, .5, n0, []); face('press', 0, 15, 150, 30, 5, 1, n0, ['kg/cm²'])
face('cool', 0, 130, -120, 120, 20, 10, lambda v: n0(v) if round(v) % 40 == 0 else '', ['°C', 'KÜHLST.'], [(70, 115, YE)], 62, .60); face('oilt', 0, 130, -120, 120, 20, 10, lambda v: n0(v) if round(v) % 40 == 0 else '', ['°C', 'SCHMST.'], [(50, 85, YE)], 62, .60)
face('rpm', 500, 3500, -150, 150, 500, 100, lambda v: n0(v / 100), ['x 100', 'U/min'], [(2000, 2600, INK), (2800, 2840, RD)]); face('pitch', 0, 1, -80, 80, .25, .05, lambda v: '', ['STEIGUNG']); face('boost', .6, 1.8, -150, 150, .2, .05, lambda v: f'{v:.1f}'.replace('.', ','), ['ata'], [(1.79, 1.8, RD)]); face('fuel', 0, 400, -110, 110, 100, 25, n0, ['LITER'], [(0, 40, RD)])
face('mw', 0, 1, -130, 130, .5, .1, lambda v: f'{v:.1f}'.replace('.', ','), ['MW', 'atü'], [], 60); face('clock', 0, 12, 0, 360, 1, .2, lambda v: n0(v) if v > .5 and round(v) % 3 == 0 else '', [], [], 70)
c = GA['gear'][3]; cx, cy_ = (c % 4 + .5) * Q, (c // 4 + .5) * Q; dr.text((cx, cy_ + 130), 'FAHRWERK', font=font(40), fill=INK, anchor='mm')
for k in (-1, 1): dr.ellipse([cx + k * 90 - 60, cy_ - 90, cx + k * 90 + 60, cy_ + 30], outline=INK, width=8)
im.save(f'{G}/textures/k4_dials.png')
# the pilot must see over the nose: nothing on it within 15 cm of the middle may stand closer than 5 cm under his line of sight
top_ = max(q[0][np.abs(q[0][:, 0]) < .15, 1].max() for (p_, m_), L_ in M.parts.items() if p_ in ('nose', 'body') for q in L_ if (np.abs(q[0][:, 0]) < .15).any() and q[0][:, 2].min() < rig['revi'][2] - .1 and q[0][:, 2].max() < 1.0)
assert top_ < rig['eye'][1] - .05, ('the nose blocks the sight', top_, rig['eye'][1]); print('nose top', round(float(top_), 3), 'eye', round(rig['eye'][1], 3))
for n_, s_ in (('L', -1), ('R', 1)): # when the wheel is in, nothing of leg, cover or tyre may hang below the wing
    gr = rig['gear' + n_]; ax_ = np.array(gr['a']); K_ = np.array([[0, -ax_[2], ax_[1]], [ax_[2], 0, -ax_[0]], [-ax_[1], ax_[0], 0]]); RR = np.eye(3) + np.sin(gr['up']) * K_ + (1 - np.cos(gr['up'])) * K_ @ K_; worst = (-9, '', 0, 0)
    for (p_, m_), L_ in M.parts.items():
        if p_ in ('gear' + n_, 'wheel' + n_):
            for q in L_:
                for v in (np.asarray(q[0]) - gr['p']) @ RR.T + gr['p']:
                    if abs(v[0]) < .62: continue
                    C_ = np.linspace(0, .9, 40); LS = np.array([wing_pt(v[0], c_, -1) for c_ in C_]); US = np.array([wing_pt(v[0], c_, 1) for c_ in C_]); dn = np.interp(v[2], LS[:, 2], LS[:, 1]) - v[1]; worst = max(worst, (dn, p_ + ' ' + m_ + ' below', *v.round(2))); worst = max(worst, (v[1] - np.interp(v[2], US[:, 2], US[:, 1]) - .045, p_ + ' above', *v.round(2)))
    print('wheel in, worst place', n_, worst); assert worst[0] < .012, 'the undercarriage hangs out of the wing'
M.save(f'{G}/models/raw/k4.bin'); json.dump(rig, open(f'{G}/models/k4_rig.json', 'w'))
