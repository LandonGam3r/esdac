"""The inside of the Bf 109 K-4 for the layers Systems, Stress and Engine: metal frame, skin and rivets numbered as in native/core/airframe.hpp, and a DB 605 whose parts move.
Places of ribs and frames: native/core/bf109k4_frame.hpp (parts list G page 208, handbook part 1). Engine: bore 154, stroke 160, gear 1 : 1.685, inverted V of 60 degrees, one blower on the left side (engine papers, docs/10-bf109.md);
the spacing of the cylinders follows the exhaust stubs of the side view (e); every shape without a drawing is our own (e). The cranktrain is the one of p51_inside.py with other sizes, turned upside down by the game."""
import os, sys, json, numpy as np
H_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H_)
import bf109_mesh as K
from bf109_mesh import PX, PY, HALF, wing_pt, thick, ring, row, wide, full, px, sill, HX, cy, TAU
from meshlib import Mesh
G = os.path.join(H_, '../../game')
# ---- the Merlin's cranktrain with the sizes of the DB 605
src = open(H_ + '/p51_inside.py').read(); SP = .2317; h = SP / 2; GAP = .170
for a, b in (("z - .0775 - .026, z - .0775 + .026", f"z - {h} - {h - .051}, z - {h} + {h - .051}"), ("teeth('pinion', .0533, .066, 21, STEEL); teeth('gear', .1117, .066, 44, STEEL)", "teeth('pinion', .0633, .060, 35, STEEL); teeth('gear', .1067, .060, 59, STEEL)"), ('V-1650', 'V-1650')): assert a in src or a == b, a; src = src.replace(a, b)
P = {'__name__': 'p51_inside', '__file__': H_ + '/p51_inside.py'}; exec(compile(src, 'p51_inside_605', 'exec'), P)
Z = [PX(262 + 44 * i) for i in range(6)]; CR = float(cy + GAP); P.update(CRANKY=CR, PROPY=CR + GAP, ROD=.275, THROW=.080, BORE=.154, CYLZ=Z); P['Zs_'] = lambda q: {1: Z[0] - .24, -7: Z[0] - .40, -6: Z[0] - .385, -3.5: Z[0] - .33, 4: Z[0] - .16, -3: Z[0] - .27}.get(q, Z[0] - .24)
P['engine'](); M = P['M']; lathe, cyl, C, tag = P['lathe'], P['cyl'], P['C'], P['tag']; CAST, STEEL, DARK, BLACK = C(.50, .52, .53), C(.62, .63, .66), C(.20, .21, .22), C(.05, .05, .055)
for k in [q for q in M.parts if q[0] in ('blower', 'intake', 'wheel2')]: del M.parts[k]
z1 = Z[5] + .13; BX_, BY_, BZ_ = .300, CR - .02, z1 + .135 # the blower: on the real left side, which is +x here because the game turns the engine over
lathe('blower', 'cast', [(.075, -.17), (.085, -.12), (.105, -.075), (.185, -.05), (.205, -.015), (.200, .030), (.165, .055), (.07, .065), (.0, .066)], axis='x', at=(BX_, BY_, BZ_), seg=36, col=CAST); M.tube('blower', 'cast', [(BX_ + .0, BY_ + .15, BZ_ - .03), (BX_ - .03, BY_ + .22, BZ_ - .10), (.14, CR + .29, z1 - .03), (.03, CR + .31, z1 - .10)], [.060, .058, .058, .060], 16, col=CAST)
M.tube('blower', 'cast', [(BX_ + .15, BY_, BZ_), (BX_ + .165, BY_, BZ_ + .01)], .082, 24, col=C(.35, .36, .36)); M.box('blower', 'cast', (-.16, CR - .15, z1 - .02), (.16, CR + .17, z1 + .09), col=CAST); cyl('blower', 'cast', .085, z1 + .09, z1 + .20, at=(-.04, CR - .05, 0), seg=24, col=DARK) # accessories: coupling housing, starter
cyl('blower', 'metal', .060, .0, .20, axis='y', at=(-.14, CR - .33, z1 + .01), seg=18, col=BLACK); M.box('blower', 'cast', (-.24, CR + .02, z1 - .10), (-.15, CR + .16, z1 + .06), col=C(.42, .42, .40)) # magneto, injection pump between the banks (e)
M.tube('intake', 'cast', [(0, CR + .315, z1 - .06), (0, CR + .33, Z[0] - .05)], [.060, .050], 16, col=CAST)
for z in Z:
    for s in (-1, 1): u = .275 + .080 + .146; M.tube('intake', 'cast', [(0, CR + .325, z), (s * (np.sin(np.pi / 6) * u - .135 * np.cos(np.pi / 6)), CR + np.cos(np.pi / 6) * u + .135 * .5, z)], .034, 12, col=CAST, cap=False)
M.box('intake', 'cast', (-.045, CR + .215, Z[0] - .02), (.045, CR + .255, Z[5] + .05), col=DARK) # injection pump, twelve pistons in a row (e)
# hub of the VDM propeller, hollow for the cannon; in its own place, turning about the propeller's axis
zp = PX(170); lathe('hub', 'metal', [(.040, zp - .13), (.075, zp - .13), (.11, zp - .09), (.125, zp - .03), (.125, zp + .05), (.095, zp + .09), (.062, zp + .12), (.055, Z[0] - .30), (.040, Z[0] - .30)], seg=32, col=STEEL)
for k in range(3): t = np.pi / 2 + k * TAU / 3; d = np.array([np.cos(t), np.sin(t), 0]); M.tube('hub', 'metal', [d * .10 + [0, 0, zp], d * .19 + [0, 0, zp]], [.072, .062], 20, col=STEEL); M.tube('hub', 'metal', [d * .19 + [0, 0, zp], d * .30 + [0, 0, zp]], .055, 20, col=DARK)
# wheel of the blower turns about z like everything; the game lays its axis crosswise
# ---- not turned over: bearers of the engine, the cannon and its magazine, oil tank ahead of the engine (e)
for s in (-1, 1): # one forged arm a side, from the firewall at two heights to the crankcase
    A_, B_, D_ = np.array([s * .335, .17, -.075]), np.array([s * .360, -.36, -.075]), np.array([s * .215, cy + GAP - .03, Z[1]])
    for p, q, r in ((A_, D_, (.030, .024)), (B_, np.array([s * .245, cy + GAP - .06, Z[3]]), (.024, .020))): M.tube('bearer', 'metal', [p, (p + q) / 2 + [s * .020, 0, 0], q], [r[0], r[0], r[1]], 12, col=C(.42, .44, .45))
    for q in (D_, [s * .245, cy + GAP - .06, Z[3]]): M.tube('bearer', 'metal', [np.array(q) - [s * .02, 0, 0], np.array(q) + [s * .03, 0, 0]], .045, 16, col=DARK)
    M.tube('bearer', 'metal', [A_ + [0, 0, -.01], A_ + [0, 0, .02]], .050, 16, col=STEEL); M.tube('bearer', 'metal', [B_ + [0, 0, -.01], B_ + [0, 0, .02]], .044, 16, col=STEEL)
M.tube('cannon', 'metal', [(0, cy, .05), (0, cy, PX(122))], .027, 20, col=C(.24, .24, .26)); M.tube('cannon', 'metal', [(0, cy, -.10), (0, cy, .36)], [.045, .050], 20, col=C(.20, .20, .22)); M.box('cannon', 'metal', (-.065, cy - .085, .16), (.065, cy + .060, .66), col=C(.17, .17, .19))
M.box('cannon', 'metal', (-.26, cy - .32, .06), (-.10, cy + .10, .30), col=C(.30, .31, .28)) # box for 65 rounds (e)
for s in (-1, 1): y = .24; M.tube('cannon', 'metal', [(s * .125, y, -.24), (s * .125, y - .012, -.62)], .014, 14, col=C(.22, .22, .24)); M.box('cannon', 'metal', (s * .125 - .045, y - .05, -.26), (s * .125 + .045, y + .05, .20), col=C(.17, .17, .19)) # MG 131
# ---- metal frame. Numbers of the elements as in airframe.hpp
WB, WE, FB, FE, TE = 18, 18, 12, 12, 15; T0 = 2 * WB * WE + FB * FE
RIB = [0, 0.25, 0.50, 0.82, 1.14, 1.425, 1.675, 1.943, 2.248, 2.553, 2.918, 3.076, 3.264, 3.458, 3.641, 3.832, 4.035, 4.45, 4.962]; FRAME = np.array([0, 0.28, 0.55, 1.00, 1.515, 1.975, 2.405, 2.84, 3.27, 3.70, 4.14, 4.57, 5.00]) - .07; SPAR, AUX = .45, .74
wel = lambda s, b, k: ((s > 0) * WB + b) * WE + k; fel = lambda b, k: 2 * WB * WE + b * FE + k; tel = lambda s, b, k: T0 + ((0, 8, 16)[s] + b) * TE + k
rivets = []; plate = P['plate']
def g2(part, Q, e, skin=0.): Q = np.asarray(Q, float); uv = np.broadcast_to([e + .5, skin], Q.shape[:2] + (2,)); M.grid(part, 'stress', Q, uv); skin or M.grid(part, 'stress', Q, uv, flip=True)
def wpt(s, y, c, u, off=0.): return wing_pt(s * y, c, u) + np.array([0, -u * off, 0])
for s in (-1, 1):
    for b in range(WB):
        y0, y1 = max(RIB[b], .02), min(RIB[b + 1], HALF * .985); far = b / WB
        for r, c in enumerate((SPAR, AUX)): # one main spar with heavy caps, a light channel behind
            cw = (.042, .012)[r] * (1 - .6 * far); t = (.018, .006)[r] * (1 - .55 * far)
            for u, k in ((1, 0), (-1, 1)):
                p, q = wpt(s, y0, c, u, .008), wpt(s, y1, c, u, .008); dz = np.array([0, 0, cw]); dy = np.array([0, -u * t, 0]); e = wel(s, b, k + 2 * r)
                plate('frame', 'stress', p - dz, q - dz, q + dz, p + dz, e); plate('frame', 'stress', p - dz + dy, q - dz + dy, q + dz + dy, p + dz + dy, e); [plate('frame', 'stress', p + z, q + z, q + z + dy, p + z + dy, e) for z in (dz, -dz)]
            a, bb, cc, d = wpt(s, y0, c, 1, .010), wpt(s, y1, c, 1, .010), wpt(s, y1, c, -1, .010), wpt(s, y0, c, -1, .010); e = wel(s, b, 4 + r); plate('frame', 'stress', a, bb, cc, d, e)
            for f in np.linspace(0, 1, max(3, int((y1 - y0) / .13) + 1))[1:-1]: p, q = a + (bb - a) * f, d + (cc - d) * f; x = np.array([.006, 0, 0]); z = np.array([0, 0, .014]); plate('frame', 'stress', p - x, p + x, q + x, q - x, e); plate('frame', 'stress', p, p + z, q + z, q, e)
        for u, o in ((1, 0), (-1, 3)):
            for c in (.08, .16, .25, .34, .53, .60, .67):
                if 1.43 < (y0 + y1) / 2 < 2.0 and o == 3 and c < SPAR: continue # the wheel lies here
                k = 6 + o + (0 if c < SPAR else 1 if c < .60 else 2); p, q = wpt(s, y0, c, u, .008), wpt(s, y1, c, u, .008); z = np.array([0, 0, .009]); y = np.array([0, -u * .016, 0]); e = wel(s, b, k)
                plate('frame', 'stress', p - z, q - z, q - z * .5 + y, p - z * .5 + y, e); plate('frame', 'stress', p + z, q + z, q + z * .5 + y, p + z * .5 + y, e)
            for k, (c0, c1) in enumerate(((.0, SPAR), (SPAR, .60), (.60, AUX))):
                cs = (np.linspace(0, 1, 8) ** 1.7) * SPAR if k == 0 else np.linspace(c0, c1, 4); Q = np.array([[wpt(s, y, c, u, -.0015) for c in cs] for y in np.linspace(y0, y1, 3)]); M.grid('skinload', 'stress', Q, np.broadcast_to([wel(s, b, 6 + o + k) + .5, 1.], Q.shape[:2] + (2,)), flip=s * u > 0)
            for r, c in enumerate((SPAR, .60, AUX)):
                for dz in ((-.014, .014) if r == 0 else (0,)):
                    for y in np.arange(y0 + .008, y1, .024): p = wpt(s, y, c, u, -.0022); rivets.append([*(p + [0, 0, dz]), 0, u, 0, wel(s, b, 12 + o + r)])
    for b in range(1, WB + 1): # pressed ribs with round holes
        y = RIB[b] if b < WB else HALF * .985; w = min(b, WB - 1); xs = np.array([s, 0, 0]) * .008
        for k, (c0, c1) in enumerate(((.02, SPAR - .015), (SPAR + .015, .60), (.60, AUX - .01))):
            if k == 0 and 1.43 < y < 2.0: c1 = .12
            e = wel(s, w, 6 + k); up = [wpt(s, y, c, 1, .009) for c in np.linspace(c0, c1, 9)]; lo = [wpt(s, y, c, -1, .009) for c in np.linspace(c1, c0, 9)]; out = np.array(up + lo + up[:1]); mid = out[:-1].mean(0); hg = np.linalg.norm(up[4] - lo[4]); d = out - mid; a = np.arctan2(d[:, 1], d[:, 2]); wd = abs(up[-1][2] - up[0][2]); inn = mid + np.stack([0 * a, np.sin(a) * hg * .27, np.cos(a) * min(wd * .33, hg * .55)], -1); inn[:, 0] = out[:, 0].mean()
            g2('frame', [out, inn], e)
            for q in (up, lo): g2('frame', [q, np.array(q) + xs * 1.6], e)
        for u, o in ((1, 0), (-1, 3)):
            for z in np.arange(.03, AUX, .024 / max(.9, 2.34 - .291 * y)): p = wpt(s, y, z, u, -.0022); rivets.append([p[0] + xs[0] * .8, p[1], p[2], 0, u, 0, wel(s, w, 6 + o + (0 if z < SPAR else 1 if z < .60 else 2))])
# body: frames of Z section, four longerons, stringers, skin in two half shells
def sec(z, k=1.):
    x = 72 + (z + .083) / .00374; R_ = ring(row(z)) if x < 221 else wide(x) if x < 478 else full(x) if x < 599 else ring(row(z)); c_ = np.array([0, (R_[:, 1].max() + R_[:, 1].min()) / 2, 0]); o = (R_ - c_) * [k, k, 1] + c_; o[:, 2] = z; return o
SKIN = lambda i: 4 if i < 9 or i >= 63 else 5 if i < 27 else 6 if i < 45 else 7
for b in range(FB):
    f0, f1 = FRAME[b], FRAME[b + 1]; A, B = sec(f0, .992), sec(f1, .992); cut = b in (2, 3); ok = lambda i: not cut or max(A[i % 72, 1], B[i % 72, 1]) < sill + .002
    nrm_ = lambda i: (lambda v: v / (np.linalg.norm(v) + 1e-9))(np.array([A[(i + 1) % 72, 1] - A[i - 1, 1], A[i - 1, 0] - A[(i + 1) % 72, 0], 0]) * (1 if (np.array([A[(i + 1) % 72, 1] - A[i - 1, 1], A[i - 1, 0] - A[(i + 1) % 72, 0], 0]) @ (A[i] - [0, A[:, 1].mean(), f0])) > 0 else -1))
    for j, i in enumerate((62, 10, 44, 28)): # upper left, upper right, lower left, lower right
        if cut and j < 2: p, q = np.array([A[i][0] * 0 + (-1 if j == 0 else 1) * .385, sill - .01, f0]), np.array([(-1 if j == 0 else 1) * .385, sill - .01, f1]); nr = np.array([-1. if j == 0 else 1., 0, 0]) # along the sill of the cockpit
        else: p, q, nr = A[i], B[i], nrm_(i)
        tn = np.array([-nr[1], nr[0], 0]); w = .022 * (1 - .45 * b / FB); e = fel(b, j)
        for o in (0, .024): plate('frame', 'stress', p - tn * w - nr * o, q - tn * w - nr * o, q + tn * w - nr * o, p + tn * w - nr * o, e)
        plate('frame', 'stress', p, q, q - nr * .024, p - nr * .024, e)
        for k in range(int((f1 - f0) / .024)): t = (k + .5) * .024 / (f1 - f0); [rivets.append([*(p + (q - p) * t + nr * .004 + tn * d), *nr, fel(b, 8 + j)]) for d in (-.010, .010)]
    for i in (4, 15, 19, 23, 33, 39, 49, 53, 57, 68):
        if not ok(i): continue
        p, q, nr = A[i], B[i], nrm_(i); tn = np.array([-nr[1], nr[0], 0]) * .008; e = fel(b, SKIN(i)); plate('frame', 'stress', p - tn, q - tn, q - nr * .014, p - nr * .014, e); plate('frame', 'stress', p + tn, q + tn, q - nr * .014, p - nr * .014, e)
    S0, S1 = sec(f0, 1.002), sec(f1, 1.002)
    for i in range(72):
        if ok(i) and ok(i + 1): Q = np.array([[S0[i], S0[i + 1]], [S1[i], S1[i + 1]]]); M.grid('skinload', 'stress', Q, np.broadcast_to([fel(b, SKIN(i)) + .5, 1.], (2, 2, 2)), flip=True)
    I = sec(f0, .88)
    for i in range(72):
        if ok(i) and ok(i + 1): g2('frame', [[A[i], A[i + 1]], [I[i], I[i + 1]]], fel(b, SKIN(i)))
    arc = 0
    for i in range(72):
        p, q = S0[i], S0[i + 1]; L = np.linalg.norm(q - p)
        while arc < L:
            if ok(i): rivets.append([*(p + (q - p) * arc / L), *nrm_(i % 72), fel(b, SKIN(i))])
            arc += .028
        arc -= L
# tail: surface 0 left, 1 right, 2 fin. Stations of bf109k4_frame.hpp laid over the real shapes
TY, HZ = K.TY, K.HZ; HT = np.array([0, 4, 12, 20, 28, 36, 44, 52, 59]) / 59 * 1.47; VT = .30 + (np.array([8, 16, 25, 34, 43, 52, 60]) - 8) / 52 * .965
def tpt(s, st, c, u, off=.003):
    if s < 2: le, te = K.LE_(st), K.TE_(max(st, .05)); ch = te - le; return np.array([(1 if s else -1) * max(st, .03), TY + u * (float(thick(c)) * .095 * ch - off), le + c * ch])
    a_, b_ = K.FL(st), K.RT((K.YT - st) / (K.YT - K.YB)); ch = b_ - a_; return np.array([u * (float(thick(c)) * .088 * min(ch, 1.15) - off), st, a_ + c * ch])
for s in (0, 1, 2):
    R_ = HT if s < 2 else VT; HGE = HZ if s < 2 else K.RZ; face = np.array([0, 1., 0]) if s < 2 else np.array([1., 0, 0]); hc = lambda st: float(np.clip((HGE - (K.LE_(st) if s < 2 else K.FL(st))) / ((K.TE_(max(st, .05)) - K.LE_(st)) if s < 2 else (K.RT((K.YT - st) / (K.YT - K.YB)) - K.FL(st))), .2, .9))
    for b in range(len(R_) - 1):
        q0, q1 = R_[b], R_[b + 1]; h0, h1 = hc(q0), hc(q1)
        for r, f in enumerate((.33, .94)):
            c0, c1 = h0 * f, h1 * f; cw = np.array([0, 0, .012 if r == 0 else .009])
            for k, u in ((0, 1), (1, -1)):
                p, q = tpt(s, q0, c0, u), tpt(s, q1, c1, u); e = tel(s, b, 2 * r + k); d = -face * u * .004; plate('tail', 'stress', p - cw, q - cw, q + cw, p + cw, e); plate('tail', 'stress', p - cw + d, q - cw + d, q + cw + d, p + cw + d, e)
                for y in np.arange(.01, 1, .022 / (q1 - q0)): rivets.append([*(p + (q - p) * y + face * u * .0035), *(face * u), tel(s, b, 10 + k)])
            plate('tail', 'stress', tpt(s, q0, c0, 1), tpt(s, q1, c1, 1), tpt(s, q1, c1, -1), tpt(s, q0, c0, -1), tel(s, b, 4 + r))
        for u, o in ((1, 0), (-1, 1)):
            for k, (f0, f1) in enumerate(((0., .33), (.33, .98))):
                cs = np.linspace(0, 1, 6) ** 1.7 * .33 if k == 0 else np.linspace(f0, f1, 5); Q = np.array([[tpt(s, y, c * hh, u, -.0012) for c in cs] for y, hh in ((q0, h0), (q1, h1))]); M.grid('tailskin', 'stress', Q, np.broadcast_to([tel(s, b, 6 + k + 2 * o) + .5, 1.], Q.shape[:2] + (2,)), flip=(s * 2 - 1) * u > 0 if s < 2 else u < 0)
            Q = np.array([[tpt(s, y, hh + .02 + (.995 - hh - .02) * v, u, 0) for v in np.linspace(0, 1, 6)] for y, hh in ((q0, h0), (q1, h1))]); M.grid('tailskin', 'stress', Q, np.broadcast_to([tel(s, b, 13 + o) + .5, 1.], Q.shape[:2] + (2,)), flip=(s * 2 - 1) * u > 0 if s < 2 else u < 0)
        def web(st, c0, c1, k, n=7):
            up = [tpt(s, st, c, 1) for c in np.linspace(c0, c1, n)]; lo = [tpt(s, st, c, -1) for c in np.linspace(c1, c0, n)]; out = np.array(up + lo + up[:1]); mid = out[:-1].mean(0); hg = np.linalg.norm(up[n // 2] - lo[n // 2]); d = out - mid; a = np.arctan2(d @ face, d[:, 2]); inn = mid + np.outer(np.sin(a), face) * hg * .26 + np.outer(np.cos(a), [0, 0, 1]) * hg * .5; g2('tail', [out, inn], tel(s, b, k))
        web(q0 + .004, h0 * .03, h0 * .32, 6); web(q0 + .004, h0 * .34, h0 * .93, 7)
        for st in np.linspace(q0, q1, 3)[:2] + .02: hh = hc(st); web(st, hh + .03, .985, 12)
        p, q = [(tpt(s, y, hh + .03, 1) + tpt(s, y, hh + .03, -1)) / 2 for y, hh in ((q0, h0), (q1, h1))]; M.tube('tail', 'stress', [p, q], .011, seg=10); k = ('tail', 'stress'); t = M.parts[k][-1]; M.parts[k][-1] = (t[0], t[1], np.broadcast_to(np.array([tel(s, b, 12) + .5, 0], np.float32), t[2].shape).copy(), t[3], t[4])
for i, (s, st) in enumerate(((0, 28), (0, 55), (1, 28), (1, 55), (1, 0), (2, 14), (2, 34), (2, 54))): # hinges
    y = st / 59 * 1.47 if s < 2 else .30 + (st - 8) / 52 * .965; hz_ = HZ if s < 2 else K.RZ; p = np.array([(1 if s else -1) * y, TY, hz_]) if s < 2 else np.array([0, y, hz_]); ax = np.array([1., 0, 0]) if s < 2 else np.array([0, 1., 0]); w = .05 if i == 4 else .018
    for part in ([p - ax * w, p + ax * w], [p, p - [0, 0, .05]]): M.tube('tail', 'stress', part, .012, seg=10); k = ('tail', 'stress'); t = M.parts[k][-1]; M.parts[k][-1] = (t[0], t[1], np.broadcast_to(np.array([T0 + 22 * TE + i + .5, 0], np.float32), t[2].shape).copy(), t[3], t[4])
M.save(G + '/models/raw/k4works.bin'); R_ = np.array(rivets, np.float32); open(G + '/models/k4works_rivets.bin', 'wb').write(R_.tobytes()); print(len(R_), 'rivets')
rig = P['rig']; rig.pop('wheel2'); rig.update(wheel1=[BX_, BY_, BZ_], flip=1, gear=-1 / 1.685, spin=10.07, elev=[0, float(TY), float(HZ)], rud=[0, 0, float(K.RZ)], cranky=CR, propy=CR + GAP, rod=.275, throw=.080, bore=.154, cylz=[float(z) for z in Z], gearz=float(Z[0] - .24), deck=.275 + .080 + .086, crown=.056, names=P['NAMES'])
json.dump(rig, open(G + '/models/k4works_rig.json', 'w'), default=float)
