"""Bf 109 K-4 shape in metres, first stage: outside only, wheels up. X right, Y up, Z back; origin at the centre of gravity, 2.60 m behind the tip of the spinner.
Side view: traced from the factory drawing in the parts list BF 109 G, page 308 (scan 340), scale from the length 8.94 m (Messerschmitt IV/43/42). Wing: parts list page 208 and data/bf109k4.js.
K-4 against that G-2: no mast, wider bulges, clear hood with one frame, taller tail, retracted tail wheel. Estimates (e): widths, section shapes, tall tail, hood."""
import sys, json, numpy as np
S = .005265; PX = lambda x: (x - 100) * S - 2.60
# Heights: that side view is a sketch. Checked against the handbook part 1, figure 1 (page 108, true to scale: its spar lies 0.546 m behind the firewall, ours 0.551) it is 17% too tall, and its hood too flat. So its heights are squeezed about the propeller axis
PY = lambda y: (301 - y) * S * .855 - .1125
# the handbook's own drawing, from the firewall back: dots of its picture at 200 dpi
HX = lambda x: -.083 + (x - 72) * .00374; HY = lambda y: -.621 + (677 - y) * .00374
px = lambda x: (HX(x) + 2.6) / S + 100; py = lambda y: 301 - (HY(y) + .1125) / (S * .855) # the same places in dots of the sketch
# along the body, in dots of the sketch: x, top, bottom | half width in metres (e), squareness above and below (e)
NOSE = [(197, 218, 374, .350, 2.0, 2.0), (250, 200, 388, .378, 2.05, 2.1), (300, 188, 398, .397, 2.1, 2.2), (348, 179, 406, .410, 2.15, 2.3), (420, 170, 411, .42, 2.2, 2.4), (500, 164, 412, .42, 2.3, 2.5)]
BACK = [(72, 373, 675, .42, 2.4, 2.5), (150, 369, 677, .42, 2.5, 2.5), (199, 367, 677, .42, 2.5, 2.5), (219, 369, 677, .42, 2.5, 2.5), (232, 392, 677, .42, 2.7, 2.5), (297, 408, 676, .42, 3.0, 2.5), (400, 410, 671, .418, 3.0, 2.5), (478, 410, 667, .41, 3.0, 2.5), (500, 404, 665, .408, 2.8, 2.5), (530, 378, 663, .404, 2.5, 2.5), (560, 349, 660, .400, 2.3, 2.45), (585, 326, 657, .394, 2.15, 2.4), (599, 326.5, 655, .390, 2.1, 2.4),
        (715, 332, 643, .355, 2.0, 2.3), (832, 340, 629, .315, 2.0, 2.2), (949, 348, 611, .27, 2.0, 2.1), (1064, 357, 591, .222, 2.0, 2.0), (1181, 368, 571, .178, 2.0, 2.0), (1296, 381, 550, .142, 2.0, 2.0), (1409, 396, 529, .112, 2.0, 2.0)]
BODY = NOSE + [(px(x), py(t), py(b), w, e, f) for x, t, b, w, e, f in BACK] + [(1600, 205, 297, .072, 2.0, 2.0), (1700, 212, 276, .04, 2.0, 2.0), (1775, 218, 256, .018, 2.0, 2.0)]
HALF, ROOT, TIP, INC, DIH = 4.962, 2.34, .895, np.radians(1.7), np.radians(6.53); WY = -.47
def cubic(R, k):
    from scipy.interpolate import PchipInterpolator as P
    R = np.array(R, float); t = np.concatenate([np.linspace(a, b, k, endpoint=False) for a, b in zip(R[:-1, 0], R[1:, 0])] + [[R[-1, 0]]]); return np.c_[t, P(R[:, 0], R[:, 1:])(t)]
class Mesh:
    def __init__(s): s.p, s.n, s.t, s.m, s.k = [], [], [], [], 0
    def grid(s, P, mat, flip=False):
        P = np.asarray(P, float); a, b = P.shape[:2]; du = np.gradient(P, axis=0); dv = np.gradient(P, axis=1); N = np.cross(dv, du); L = np.linalg.norm(N, axis=-1, keepdims=True); N = N / np.maximum(L, 1e-12); N = -N if flip else N
        i = np.arange(a * b).reshape(a, b); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); t = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]] + s.k; s.p.append(P.reshape(-1, 3)); s.n.append(N.reshape(-1, 3)); s.t.append(t); s.m.append(np.full(len(t), MATS.index(mat))); s.k += a * b
    def done(s): return [np.concatenate(x) for x in (s.p, s.n, s.t, s.m)]
MATS = ['body', 'wing', 'tail', 'glass', 'frame', 'metal', 'dark', 'spinner', 'blade', 'control']
def thick(c, xm=.30): c = np.asarray(c, float); return np.where(c < xm, np.sqrt(np.maximum(0, 1 - ((xm - c) / xm) ** 2)), 1 - ((np.maximum(c, xm) - xm) / (1 - xm)) ** 1.75 * .985) / 2
def wing_at(y):
    e = np.abs(y) / HALF; ch = ROOT + (TIP - ROOT) * e; lead = -.585 + .066 * np.abs(y); q = np.clip((np.abs(y) - 4.45) / (HALF - 4.45), 0, 1); r = np.sqrt(1 - q ** 2.4) if q > 0 else 1.; mid = lead + .42 * ch; return lead + (mid - lead) * (1 - r), ch * r, (.142 - .0285 * e) * (1 if r > .999 else max(r, .05) ** .25)
def wing_pt(y, c, up): le, ch, t = wing_at(y); z = le + c * ch; return np.array([y, WY + abs(y) * np.tan(DIH) + .018 * ch * np.sin(np.pi * c ** .8) + up * float(thick(c)) * t * ch - (c - .25) * ch * np.sin(INC), z])
def build():
    M = Mesh(); R = cubic(BODY, 6); a = np.linspace(np.pi / 2, -3 * np.pi / 2, 73)
    def ring(r):
        x, t, b, w, et, eb = r; t, b = PY(t), PY(b); y0 = b + (t - b) * .46; c, s = np.cos(a), np.sin(a); e = np.where(s >= 0, et, eb); return np.c_[w * np.sign(c) * np.abs(c) ** (2 / e), np.where(s >= 0, y0 + (t - y0) * np.abs(s) ** (2 / e), y0 - (y0 - b) * np.abs(s) ** (2 / e)), np.full(len(a), PX(x))]
    B = np.array([ring(r) for r in R]); M.grid(B, 'body'); M.grid(np.array([B[-1], np.repeat(B[-1].mean(0)[None], len(a), 0)]), 'body')
    # spinner with the mouth of the 30 mm gun
    sp = [(100, .168), (103, .172), (115, .215), (130, .262), (150, .318), (175, .372), (197, .404)]; sp = cubic(sp, 5); cy = PY(296); M.grid(np.array([np.c_[r * np.cos(a), cy + r * np.sin(a), np.full(len(a), PX(x))] for x, r in sp]), 'spinner'); M.grid(np.array([np.c_[r * np.cos(a), cy + r * np.sin(a), np.full(len(a), PX(x))] for x, r in ((100, .168), (101, .075), (102, .06))]), 'spinner'); M.grid(np.array([np.c_[r * np.cos(a), cy + r * np.sin(a), np.full(len(a), PX(x))] for x, r in ((102, .06), (130, .05), (131, .001))]), 'dark')
    for k in range(3): # blades: 9-12159, broad; outline and twist (e)
        th = np.radians(90 + 120 * k + 14); rr = np.linspace(.30, 1.5, 26); G = []
        for r in rr:
            u = (r - .30) / 1.2; ch = np.interp(u, [0, .12, .3, .55, .8, .93, 1], [.15, .20, .295, .315, .255, .17, .03]); be = np.radians(np.interp(u, [0, .3, 1], [62, 44, 24])); tk = np.interp(u, [0, .15, .4, 1], [.60, .26, .11, .06]); c = np.r_[np.linspace(1, 0, 9), np.linspace(0, 1, 9)[1:]]; h = np.r_[thick(np.linspace(1, 0, 9)), -.35 * thick(np.linspace(0, 1, 9)[1:])] * tk * ch; x = (.42 - c) * ch; tang, ax = x * np.cos(be) - h * np.sin(be), -(x * np.sin(be) + h * np.cos(be)); G.append(np.c_[r * np.cos(th) - tang * np.sin(th), cy + r * np.sin(th) + tang * np.cos(th), PX(170) + ax])
        M.grid(np.array(G), 'blade')
    # wing in one piece from tip to tip on each side; ailerons and flaps are drawn as lines for now
    cs = (1 - np.cos(np.linspace(0, np.pi, 30))) / 2
    for s in (-1, 1):
        ys = np.r_[np.linspace(.12, 4.45, 46), 4.45 + (HALF - 4.45) * np.sin(np.linspace(0, np.pi / 2, 14))[1:] * .9995]
        for up in (1, -1): M.grid(np.array([[wing_pt(s * y, c, up) for c in cs] for y in ys]), 'wing', flip=(s * up > 0))
        # fillet between wing and body, from the drawing: it runs out to the back at pixel 908
        F = [];
        for c in np.linspace(.0, 1, 24): p = wing_pt(s * .78, min(c, .995), 1); q = np.array([s * .395, PY(np.interp(c, [0, .12, .5, .8, 1], [392, 300, 289, 330, 398])), PX(500 + 405 * c)]); w = np.linspace(0, 1, 9)[:, None]; bow = np.array([-s * .09, -.05, 0]); F.append(p + (q - p) * w + bow * np.sin(np.pi * w))
        M.grid(np.array(F), 'control', flip=s > 0)
        # radiator bath under the wing, split flap behind it
        G = []
        for c, d in ((.50, .0), (.53, .03), (.58, .125), (.66, .14), (.74, .125), (.84, .085), (.97, .035)):
            row = []
            for u in np.linspace(0, 1, 15): y = .56 + .86 * u; b = (1 - abs(2 * u - 1) ** 7) ; p = wing_pt(s * y, c, -1); row.append(p - np.array([0, d * b - .002, 0]))
            G.append(row)
        M.grid(np.array(G), 'wing', flip=s > 0); M.grid(np.array([[wing_pt(s * (.60 + .78 * u), c, -1) - np.array([0, d, 0]) for u in np.linspace(0, 1, 9)] for c, d in ((.548, .018), (.5485, .112))]), 'dark', flip=s < 0)
        # bulge of the large wheel on the wing
        th = np.linspace(0, np.pi * 2, 33); M.grid(np.array([[wing_pt(s * (1.55 + .33 * r * np.cos(t)), .25 + .17 * r * np.sin(t), 1) + np.array([0, .035 * (1 - r ** 2) ** 1.0 + .001, 0]) for t in th] for r in np.linspace(0.001, 1, 7)]), 'wing', flip=s > 0)
        # tailplane
        G0 = lambda y: (PX(1553) + .17 * (y / 1.495), .89 - (.89 - .62) * y / 1.495)
        ye = np.r_[np.linspace(.03, 1.30, 12), 1.30 + .195 * np.sin(np.linspace(0, np.pi / 2, 10))[1:] * .9995]
        for up in (1, -1):
            P = []
            for y in ye: le, ch = G0(y); q = max(0, (y - 1.30) / .195); r = max(.02, np.sqrt(max(0, 1 - q ** 2.3))); le, ch = le + .42 * ch * (1 - r), ch * r; P.append([[s * y, PY(182) + up * float(thick(c)) * .10 * ch, le + c * ch] for c in cs])
            M.grid(np.array(P), 'tail', flip=(s * up > 0))
        # exhausts: six stubs each side, 4 cm below the middle of the cowl side (e)
        for i in range(6):
            z = PX(262 + 44 * i); x0 = .405; c = np.linspace(0, 2 * np.pi, 13); M.grid(np.array([np.c_[s * (x0 + o) + .0 * c, -.02 + .032 * np.sin(c), z + o * 1.1 + .05 * np.cos(c)] for o in (-.03, .03, .075)]), 'metal', flip=s < 0)
        M.grid(np.array([[[s * (.424 + .012 * np.sin(np.pi * v)), .055 + .01 * v + .0 * u, z] for v in np.linspace(0, 1, 4)] for z in np.linspace(PX(245), PX(520), 12) for u in (0,)]), 'metal', flip=s > 0)
        # bulge over the breech of the MG 131, faired on the K-4 (e)
        M.grid(np.array([[[s * (.20 + .19 * r * np.cos(t) * .8), PY(171) - .075 + .045 * (1 - r ** 2) - .05 * r * np.cos(t), PX(560) + .55 * r * np.sin(t)] for t in th] for r in np.linspace(.001, 1, 7)]), 'body', flip=s > 0)
    # supercharger intake on the left
    c = np.linspace(0, 2 * np.pi, 25); M.grid(np.array([np.c_[-.50 + r * np.cos(c), .05 + r * np.sin(c), np.full(25, PX(x))] for x, r in ((486, .10), (480, .125), (492, .135), (520, .135), (560, .11), (600, .06), (622, .02))]), 'body'); M.grid(np.array([np.c_[-.50 + r * np.cos(c), .05 + r * np.sin(c), np.full(25, PX(x))] for x, r in ((500, .001), (487, .10))]), 'dark')
    # oil cooler under the nose
    M.grid(np.array([[[w * .27 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .5, PY(np.interp(x, [300, 348, 420, 500], [398, 408, 416, 419])) + .02 - d * abs(np.sin(t)) ** .6, PX(x)] for t in np.linspace(0, -np.pi, 21)] for x, w, d in ((332, .9, .05), (338, 1, .115), (370, 1, .13), (420, 1, .125), (470, .95, .075), (500, .85, .02))]), 'body'); M.grid(np.array([[[.24 * u, PY(405) - .01 - v, PX(336)] for u in np.linspace(-1, 1, 5)] for v in (0, .085)]), 'dark')
    # fin and the taller rudder of the K-4 (e), slightly cambered fin left out
    fz = lambda h: (PX(np.interp(h, [15, 45, 196], [1632, 1608, 1497])), PX(np.interp(h, [12, 15, 24, 40, 75, 130, 190, 222, 240, 256], [1700, 1722, 1745, 1757, 1771, 1786, 1797, 1797, 1790, 1770]))); hs = np.r_[np.linspace(254, 198, 9), np.linspace(195, 35, 18), 29, 24, 20, 17, 15, 14]
    for s in (-1, 1): M.grid(np.array([[[s * float(thick(c)) * (.095 if h > 18 else .03) * (b - a), PY(h), a + c * (b - a)] for c in cs] for h in hs for a, b in (fz(h) if h < 197 else (PX(1560), fz(h)[1]),)]), 'tail', flip=s < 0)
    # windscreen and hood: flat panes; clear hood with one frame at the back
    def pane(P, mat='glass', fl=False): P = np.array(P, float); u = np.linspace(0, 1, 3); G = np.array([[(1 - i) * (1 - j) * P[0] + i * (1 - j) * P[1] + i * j * P[2] + (1 - i) * j * P[3] for j in u] for i in u]); M.grid(G, mat, fl)
    w0, w1, h0, h1 = .175, .145, PY(196), PY(147); z0, z1, z2, z3 = PX(672), PX(706), PX(736), PX(932); side = lambda s, z, y: [s * np.interp(y, [PY(222), PY(150)], [.335, .19]), y, z]; sill = PY(222)
    bars = []
    def bar(a, b, r=.013): bars.append((np.array(a, float), np.array(b, float), r))
    pane([[-w0, h0, z0], [-w1, h1, z1], [w1, h1, z1], [w0, h0, z0]]); pane([[-w1, h1, z1], [-.15, h1 + .005, z2], [.15, h1 + .005, z2], [w1, h1, z1]])
    for s in (-1, 1):
        A, Bt, C, Dn, E_ = [s * w0, h0, z0], [s * w1, h1, z1], [s * .15, h1 + .005, z2], side(s, z2, sill), [s * .30, sill + .02, PX(706)]; pane([A, Bt, C, Dn], fl=s < 0)
        ang = np.linspace(0, 1, 9); hood = lambda z: [[s * np.interp(u, [0, .5, .75, .9, 1], [.335, .27, .20, .11, 0]), np.interp(u, [0, .5, .75, .9, 1], [sill, PY(172), PY(151), PY(144), PY(142)]), z] for u in ang]; M.grid(np.array([hood(z) for z in np.linspace(z2, z3, 8)]), 'glass', flip=s < 0)
        for p, q in ((A, Bt), (A, Dn), (Bt, C), (Dn, side(s, z3, sill))): bar(p, q)
        for z in (z2, z3): H = hood(z); [bar(H[i], H[i + 1], .014) for i in range(8)]
    bar([-w0, h0, z0], [w0, h0, z0]); bar([-w1, h1, z1], [w1, h1, z1])
    for p, q, r in bars: d = (q - p) / max(1e-9, np.linalg.norm(q - p)); u = np.cross(d, [0.3, 1, .2]); u /= np.linalg.norm(u); v = np.cross(d, u); c = np.linspace(0, 2 * np.pi, 7); M.grid(np.array([p + r * (np.outer(np.cos(c), u) + np.outer(np.sin(c), v)), q + r * (np.outer(np.cos(c), u) + np.outer(np.sin(c), v))]), 'frame')
    # something behind the glass: cockpit tub, seat armour, head plate
    M.grid(np.array([[[.30 * u, sill - .03, z] for u in np.linspace(-1, 1, 4)] for z in (PX(700), PX(905))]), 'dark'); M.grid(np.array([[[.15 * u, y, PX(872) - (y - sill) * .1] for u in np.linspace(-1, 1, 4)] for y in (sill - .05, PY(156))]), 'frame')
    return M.done()
if __name__ == '__main__': P, N, T, K = build(); np.savez_compressed('/tmp/bf109.npz', P=P, N=N, T=T, K=K); print(len(P), 'points', len(T), 'triangles; span %.3f length %.3f' % (np.ptp(P[:, 0]), np.ptp(P[:, 2])))
