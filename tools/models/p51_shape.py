"""P-51D shape in metres. X right, Y up, Z back; Y = 0 is the fuselage reference line, origin at the centre of gravity.
Measured from the manual AN 01-60JE-2 (1945): figure 1 (three views), figure 2 (stations) and the table of principal dimensions.
Lengths there are inches: FS = fuselage station, WL = height above the reference line, BL = distance from the centreline."""
import os, sys, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from meshlib import Mesh; import p51_lines
D = np.pi / 180; lerp = lambda a, b, t: a + (b - a) * t
WPX, WS, FPX, FW, FH = 356., 4096, 413., 4096, 2048   # pixels per metre and sheet sizes, shared with p51_paint.py
def cubic(rows, k):
    R = np.array(rows, float); o = []
    for i in range(len(R) - 1):
        a, b, c, d = R[max(0, i - 1)], R[i], R[i + 1], R[min(len(R) - 1, i + 2)]; h = c[0] - b[0]; m0 = (c - a) / max(c[0] - a[0], 1e-9) * h; m1 = (d - b) / max(d[0] - b[0], 1e-9) * h
        for t in np.arange(k) / k: t2, t3 = t * t, t ** 3; q = (2 * t3 - 3 * t2 + 1) * b + (t3 - 2 * t2 + t) * m0 + (3 * t2 - 2 * t3) * c + (t3 - t2) * m1; q[0] = lerp(b[0], c[0], t); o.append(q)
    return np.array(o + [R[-1]])
IN = .0254; Zs_ = lambda fs: (fs - 99) * IN - .09   # wing 25% line is FS 99
# FS, half width, top, bottom (inches), squareness of top, of bottom, height of the widest line. Outline traced from figure 2, widths from figure 1.
FUS = [(z, w * IN, t * IN, b * IN, et, eb, y * IN) for z, w, t, b, et, eb, y in [(Zs_(f), *r) for f, *r in [
    (-7.25, 14.0, 12.2, -20.5, 2.0, 2.0, -3), (0, 15.2, 13.7, -24.0, 2.05, 2.1, -4), (11.6, 16.0, 15.5, -27.4, 2.15, 2.3, -4), (30.5, 16.8, 18.0, -30.8, 2.3, 2.5, -4), (47, 17.3, 19.2, -32.4, 2.4, 2.6, -4), (64, 17.5, 20.1, -33.4, 2.5, 2.6, -4), (82.6, 17.5, 20.5, -34.0, 2.5, 2.6, -4), (97.7, 17.5, 20.5, -34.4, 2.5, 2.6, -4),
    (112, 17.5, 19.8, -34.2, 2.5, 2.5, -4), (125, 17.5, 18.6, -33.8, 2.5, 2.5, -4), (141, 17.5, 18.2, -33.1, 2.5, 2.5, -4), (161, 17.1, 19.2, -32.3, 2.4, 2.4, -3.5), (178, 16.3, 21.0, -31.8, 2.3, 2.3, -3), (189, 15.6, 22.0, -31.4, 2.2, 2.2, -2.5), (204.6, 14.3, 20.9, -30.8, 2.1, 2.15, -2), (212, 13.6, 20.6, -30.0, 2.05, 2.1, -1.5), (224, 12.4, 20.1, -27.4, 2.0, 2.1, 0), (239.6, 11.1, 19.4, -21.9, 2.0, 2.0, 1), (252, 10.1, 19.0, -18.8, 2.0, 2.0, 2), (269, 8.7, 18.4, -16.7, 2.0, 2.0, 3),
    (286, 7.1, 17.2, -14.3, 2.0, 2.0, 3.5), (300, 5.5, 15.8, -12.1, 2.0, 2.0, 3.5), (317, 3.3, 13.8, -9.1, 2.0, 2.0, 3), (327, 2.0, 12.4, -7.3, 2.0, 2.0, 3)]]]
def old_ring(row, n=20):
    """right half of a section from top (0) to bottom, as the manual's outline gives it"""
    z, w, t, b, et, eb, y0 = row; a = np.linspace(np.pi / 2, -np.pi / 2, 2 * n + 1); c, s = np.cos(a), np.sin(a); e = np.where(s >= 0, et, eb); x = w * np.abs(c) ** (2 / e); y = np.where(s >= 0, y0 + (t - y0) * np.abs(s) ** (2 / e), y0 - (y0 - b) * np.abs(s) ** (2 / e)); x[0] = x[-1] = 0; return np.c_[x, y, np.full_like(x, z)]
def _sections():
    """the factory's half breadths where they hold for the P-51D, the manual's outline above the sill and under the wing"""
    from scipy.interpolate import PchipInterpolator as Pchip
    o = []
    for f, (pts, top, bot) in sorted(p51_lines.stations().items()):
        old = old_ring([np.interp(Zs_(f), FZ0[:, 0], FZ0[:, i]) for i in range(7)]) / IN; Y, X = old[::-1, 1], old[::-1, 0]; ox = lambda y: np.interp(y, Y, X); t, b, hi, lo = top, bot, 99, -99
        if f > 97: t = min(old[0, 1], top); hi = 10 if f < 270 else 5 if f < 295 else 0
        if bot is None: b, lo = old[-1, 1], -10
        elif 60 < f < 160: b, lo = min(bot, old[-1, 1]), -20
        P = dict(q for q in pts if lo <= q[0] <= hi and b < q[0] < t); ymax, ymin = max(P), min(P)
        if hi < 99: # keep the way the old curve closes, joined to the last factory width
            for u in np.linspace(.12, .97, 9): y = ymax + (t - ymax) * u; yo = ymax + (old[0, 1] - ymax) * u; P[y] = P[ymax] * ox(yo) / ox(ymax)
        if lo > -99:
            for u in np.linspace(.12, .97, 9): y = ymin + (b - ymin) * u; yo = ymin + (old[-1, 1] - ymin) * u; P[y] = P[ymin] * ox(yo) / ox(ymin)
        P[t] = P[b] = 0.; ys = np.array(sorted(P)); g = Pchip(ys, np.array([P[y] for y in ys]) ** 2); yy = b + (t - b) * (1 - np.cos(np.linspace(0, np.pi, 400))) / 2; xx = np.sqrt(np.maximum(g(yy), 0)); c = np.c_[xx, yy][::-1]
        L = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]; q = np.r_[0, np.cumsum(np.hypot(*np.diff(old[:, :2], axis=0).T))]; q = q / q[-1] * L[-1]; o.append([Zs_(f), *(np.interp(q, L, c[:, 0]) * IN), *(np.interp(q, L, c[:, 1]) * IN)]) # same share of the way round as before
    return cubic(o, 5)
FZ0 = cubic(FUS, 5); SEC = _sections(); _m = 41
FZ = np.array([[r[0], r[1:1 + _m].max(), r[1 + _m], r[2 * _m], *[np.interp(r[0], FZ0[:, 0], FZ0[:, i]) for i in (4, 5)], r[1 + _m + int(np.argmax(r[1:1 + _m]))]] for r in SEC])
def ring(row):
    """right half of a fuselage section from top (0) to bottom, at the place of this row"""
    z = row[0]; i = int(np.clip(np.searchsorted(SEC[:, 0], z) - 1, 0, len(SEC) - 2)); a, b = SEC[i], SEC[i + 1]; q = a + (b - a) * np.clip((z - a[0]) / (b[0] - a[0]), 0, 1); return np.c_[q[1:1 + _m], q[1 + _m:], np.full(_m, z)]
def fus_x(z, y): r = ring([z]); return float(np.interp(y, r[::-1, 1], r[::-1, 0]))
def thick(x): x = np.asarray(x, float); xm = .39; return np.where(x < xm, np.sqrt(np.maximum(0, 1 - ((xm - x) / xm) ** 2)) ** 1.08, 1 - ((np.maximum(x, xm) - xm) / (1 - xm)) ** 1.72 * (1 - .012)) / 2
HALF, Y0, DI = 217.2 * IN, -26.5 * IN, 5 * D   # wing reference line 26 1/2 in below; rounded tip adds .125 m, span 37 ft 5/16 in
def wing(s, e): ch = lerp(2.642, 1.256, e); lex = max(0., .283 - e) / .2025 * .267; le = -.09 - .25 * ch - lex; return dict(x=s * e * HALF, y=Y0 + e * HALF * np.tan(DI), le=le, te=-.09 + .75 * ch, t=lerp(.152, .114, e), tw=lerp(1, -1, e) * D)
def wing_pt(w, c, up): ch = w['te'] - w['le']; z = w['le'] + c * ch; cam = .012 * ch * np.sin(np.pi * np.minimum(c, 1) ** .8); y = w['y'] + cam + up * thick(c) * w['t'] * ch * .985 - (z - w['le'] - .25 * ch) * np.sin(w['tw']); return np.stack(np.broadcast_arrays(w['x'], y, z), -1)
def wing_uv(P, up): u = (P[..., 0] + 5.75) * WPX / WS; v = ((P[..., 2] + 1.25) + (0 if up > 0 else 2.92)) * WPX / WS; return np.stack([u, v], -1)
HTZ = Zs_(307.5) # elevator hinge
def htail(s, e): le = HTZ - lerp(30.3, 17.6, e) * IN; ch = HTZ + lerp(17.0, 9.0, e) * IN - le; return dict(x=s * e * 1.958, y=13.5 * IN, le=le, te=le + ch, t=.10, tw=2 * D)
def ht_uv(P, up): return np.stack([(P[..., 0] + 2.15 + (0 if up > 0 else 4.35)) * WPX / WS, (P[..., 2] - 4.5 + 5.90) * WPX / WS], -1)
def fin(e):
    te = Zs_(lerp(351, 337.9, e)) if e >= 0 else Zs_(351 - 16 * (e / -.28) ** 2.2); le = Zs_(lerp(286.3, 313.5, e)) if e >= 0 else (Zs_(325.9) - .612 * te) / .388   # below the fin only the rudder continues
    return dict(h=lerp(11, 69.4, e) * IN, le=le, te=te, t=lerp(.095, .085, e))
def fin_uv(P, sd): return np.stack([((P[..., 2] - 2.7) + (0 if sd > 0 else 3.95)) * WPX / WS, (1.95 - P[..., 1] + 7.60) * WPX / WS], -1)
CS = lambda a, b, n: a + (b - a) * (1 - np.cos(np.linspace(0, np.pi / 2, n)))   # finer spacing at a leading edge
def lifting(M, part, st, uvf, es, c0, c1, side, caps=(True, True), n=11, mat='wing'):
    cs = CS(c0, c1, n) if c0 == 0 else np.linspace(c0, c1, 6); rows = {1: [], -1: []}
    for e in es: w = st(side, e); [rows[u].append(wing_pt(w, cs, u)) for u in (1, -1)]
    for u in (1, -1): P = np.array(rows[u]); M.grid(part, mat, P, uvf(P, u), flip=(side * u > 0))
    if c0 > 0: # rounded nose of a control surface, open slot face of a fixed panel
        a, b = np.array(rows[1])[:, 0], np.array(rows[-1])[:, 0]; m = (a + b) / 2 - [0, 0, .035]; P = np.stack([a, m, b], 1); M.grid(part, 'dark' if mat == 'wing' else mat, P, np.zeros(P.shape[:2] + (2,)) + .5, flip=(side < 0))
    if c1 < 1: a, b = np.array(rows[1])[:, -1], np.array(rows[-1])[:, -1]; P = np.stack([a, b], 1); M.grid(part, 'dark', P, np.zeros(P.shape[:2] + (2,)) + .5, flip=(side > 0))
    for k, on in ((0, caps[0]), (-1, caps[1])):
        if on: a, b = np.array(rows[1])[k], np.array(rows[-1])[k]; P = np.stack([a, b], 0); M.grid(part, 'rib', P, np.stack([np.stack([P[..., 2], P[..., 1]], -1)], 0)[0], flip=((side > 0) == (k == 0)))
WIN = dict(fl=(-.165, 20.6 * IN, Zs_(97.7)), fr=(.165, 20.6 * IN, Zs_(97.7)), tl=(-.145, 30.8 * IN, Zs_(115.1)), tr=(.145, 30.8 * IN, Zs_(115.1)), sl=(-.345, 12.8 * IN, Zs_(117)), sr=(.345, 12.8 * IN, Zs_(117)), ul=(-.262, 27.0 * IN, Zs_(115.8)), ur=(.262, 27.0 * IN, Zs_(115.8)))   # windscreen corners
HOOD = [(Zs_(f), w, t * IN) for f, w, t in ((116.5, .345, 31.3), (122.4, .356, 33.5), (131, .362, 35.2), (139.5, .360, 35.85), (149, .345, 35.4), (159.6, .312, 34.0), (169, .255, 31.2), (177.4, .180, 28.1), (185.6, .085, 23.8), (188.5, .03, 22.3))]
CKP = np.array([0, -.21, .19])   # where the cockpit parts sit in the aircraft
GUNS = [b / 217.2 for b in (79.123, 87.091, 95.076)]   # figure 435
def build():
    M = Mesh(); rig = {}
    # ---- fuselage
    rows = np.array([ring(r) for r in FZ]); arc = np.concatenate([np.zeros((len(rows), 1)), np.cumsum(np.linalg.norm(np.diff(rows, axis=1), axis=2), 1)], 1); open_ = (FZ[:, 0] > Zs_(98.5)) & (FZ[:, 0] < Zs_(149))
    for sd in (1, -1):
        P = rows * [sd, 1, 1]; uv = np.stack([(P[..., 2] + 3.35) * FPX / FW, (arc + (.03 if sd > 0 else 2.33)) * FPX / FH], -1); cut = np.argmax(rows[np.argmin(abs(FZ[:, 0] - Zs_(128)))][:, 0] > .335)
        k0 = np.argmax(open_); k1 = len(open_) - np.argmax(open_[::-1]) - 1
        for a, b, c in ((0, k0 + 1, 0), (k0, k1 + 1, cut), (k1, len(rows), 0)): M.grid('body', 'fus', P[a:b, c:], uv[a:b, c:], flip=sd < 0)
        # lining of the cockpit for outside views, so the open top never shows the ground
        Q = P[k0:k1 + 1, cut:] * [.965, .985, 1]; M.grid('pilot', 'bay', Q, Q[..., [2, 1]], flip=sd > 0)
        for r in (Q[0], Q[-1]): [M.tri('pilot', 'dark', (0, r[0, 1], r[0, 2]), r[i], r[i + 1], [[0, 0]] * 3) for i in range(len(r) - 1)]
        ed = P[k0:k1 + 1, cut]; M.tube('body', 'dark', ed, .012, 6)
    f = lambda z0, z1, w0, w1, t0, t1, b0, b1, ex=3.: None
    def loft(part, mat, rows, seg=28, uvf=None, ex=2.6, a0=0, a1=2 * np.pi, k=4, flip=True):
        R = cubic(rows, k); P = []
        for z, w, t, b in R: a = np.linspace(a0, a1, seg + 1); c, s = np.cos(a), np.sin(a); P.append(np.c_[w * np.sign(c) * np.abs(c) ** (2 / ex), (t + b) / 2 + (t - b) / 2 * np.sign(s) * np.abs(s) ** (2 / ex), np.full(seg + 1, z)])
        P = np.array(P); M.grid(part, mat, P, uvf(P) if uvf else np.stack([P[..., 2], P[..., 1]], -1) * .3, flip=flip); return P
    fu = lambda P: np.stack([(P[..., 2] + 3.35) * FPX / FW, (4.66 + (P[..., 0] * .35 + .15)) * FPX / FH], -1)
    TY = -.043; loft('spin', 'spinner', [(Zs_(f), r, TY + r, TY - r) for f, r in ((-33, .004), (-32.4, .058), (-31, .114), (-26.3, .200), (-18.9, .277), (-11.6, .329), (-6.6, .352))], 32, lambda P: np.stack([P[..., 0] + .5, P[..., 1] + .5], -1), 2, k=4)
    # belly scoop with lip, dark mouth and exit, outline from figure 2
    def scoop(mat, rows, seg, flip, ex=2.75):
        R = cubic(rows, 4); P = []
        for f, w, t, b, k in R: a = np.linspace(0, 2 * np.pi, seg + 1); c, q = np.cos(a), np.sin(a); y = (t + b) / 2 + (t - b) / 2 * np.sign(q) * np.abs(q) ** (2 / ex); P.append(np.c_[w * np.sign(c) * np.abs(c) ** (2 / ex) * IN, y * IN, [Zs_(f + k * (-36.075 - v)) for v in y]])
        P = np.array(P); M.grid('body', mat, P, fu(P) if mat == 'fus' else np.stack([P[..., 2], P[..., 1]], -1) * .3, flip=flip)
    scoop('fus', p51_lines.SCOOP, 36, True); f, w, t, b, k = p51_lines.SCOOP[0]; scoop('dark', [(f, w, t, b, k), (f + 2, w - .5, t - .3, b + .3, k), (f + 16, w - 1.2, t + 1.5, b + .4, k)], 36, False); M.quad('body', 'mesh', *[(x, y, Zs_(145)) for x, y in ((-.30, -42 * IN), (.30, -42 * IN), (.30, -34.5 * IN), (-.30, -34.5 * IN))])
    loft('body', 'dark', [(Zs_(190), .27, -26 * IN, -37 * IN), (Zs_(205), .285, -22 * IN, -34.4 * IN)], 24, None, 3.2, flip=False)
    M.box('radflap', 'wing', (-.27, -.895, Zs_(205)), (.27, -.882, Zs_(222))); rig['radflap'] = dict(p=[0, -.885, Zs_(205)], a=[1, 0, 0])
    # carburettor intake under the spinner
    M.tube('body', 'dark', [(0, -.452, Zs_(-7.6)), (0, -.46, Zs_(2))], [.066, .06], 16)
    EY = .095
    for s in (1, -1):
        for i in range(6): z = Zs_(13) + i * .188; x = fus_x(z, EY); M.tube('body', 'exhaust', [(s * (x - .05), EY, z), (s * (x + .045), EY + .003, z + .02), (s * (x + .085), EY, z + .10)], [.030, .032, .026], 9, 3., cap=False); M.tube('body', 'dark', [(s * (x + .055), EY + .002, z + .03), (s * (x + .084), EY, z + .098)], [.022, .023], 8, 3.)
        P = np.array([[(s * (fus_x(z, y) + .012), y, z) for y in (EY - .05, EY + .06)] for z in np.linspace(Zs_(9), Zs_(54), 9)]); M.grid('body', 'exhaust', P, P[..., [2, 1]] * 2, flip=s > 0)
    # ---- wings in seven breakable sections a side, plus rounded tips
    for s, N in ((1, 'R'), (-1, 'L')):
        for i in range(7):
            es = np.linspace(max(.045, i / 7), (i + 1) / 7, 5); p = f'wing{N}{i}'; ail = [(max(es[0], .608), min(es[-1], .978))]; fl = [(max(es[0], .095), min(es[-1], .602))]; lifting(M, p, wing, wing_uv, es, 0, .765, s, (i > 0, True))
            fixed = [(es[0], es[-1])]; cuts = sorted(q for q in ail + fl if q[1] > q[0]); a = es[0]
            for u, v in cuts + [(es[-1], None)]:
                if u - a > .002: lifting(M, p, wing, wing_uv, np.linspace(a, u, 3), .765, 1, s, n=6)
                a = v
        tip = [wing(s, 1.0)]; rows = {1: [], -1: []}
        for q in np.linspace(0, 1, 7): w = dict(tip[0]); a = q * np.pi / 2; w['x'] = s * (HALF + .125 * np.sin(a)); w['le'] += .13 * (1 - np.cos(a)); w['te'] -= .16 * (1 - np.cos(a)); w['t'] *= max(np.cos(a), .02); [rows[u].append(wing_pt(w, CS(0, 1, 11), u)) for u in (1, -1)]
        for u in (1, -1): P = np.array(rows[u]); M.grid(f'wing{N}6', 'wing', P, wing_uv(P, u), flip=(s * u > 0))
        for nm, a, b in (('ail', .610, .976), ('flap', .097, .600)): lifting(M, nm + N, wing, wing_uv, np.linspace(a, b, 7), .775, 1, s); p = [wing_pt(wing(s, e), np.array(.785), 0.) for e in (a, b)]; rig[nm + N] = dict(p=p[0].tolist(), a=((p[1] - p[0]) * s).tolist())
        # root fillet
        for up in (1, -1):
            F = []
            for c in np.r_[CS(0, .9, 12), .97, 1.0]:
                a, b = wing_pt(wing(s, .128), np.array(c), up), wing_pt(wing(s, .088), np.array(c), up); k = (.16 if up > 0 else .10) * (.35 + .65 * np.sin(np.pi * min(1, .15 + c * .8))); y = b[1] + up * k; q = np.array([s * fus_x(b[2], y), y, b[2] + (.10 if c > .9 else 0)]); t = np.linspace(0, 1, 6)[:, None]; F.append((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * q)
            F = np.array(F); M.grid('body', 'fus', F, fu(F), flip=(s * up > 0))
        for e in GUNS: w = wing(s, e); p = wing_pt(w, np.array(.02), 0.); M.tube(f'wing{N}2' if e < 3 / 7 else f'wing{N}3', 'gun', [p + [0, .01, -.075], p + [0, .01, .06]], .021, 12); M.tube(f'wing{N}2' if e < 3 / 7 else f'wing{N}3', 'dark', [p + [0, .01, -.078], p + [0, .01, -.04]], .012, 8)
    w = wing(1, .80); p = wing_pt(w, np.array(.25), -1); M.tube('wingR5', 'steel', [p, p + [0, -.17, .0], p + [0, -.17, -.42]], .013, 8); M.tube('wingR5', 'steel', [p + [0, -.17, -.40], p + [0, -.17, -.62]], .008, 6)
    # ---- tail
    for s, N in ((1, 'R'), (-1, 'L')):
        for i, (a, b) in enumerate(((.03, .5), (.5, 1.))): lifting(M, f'tail{N}{i}', htail, ht_uv, np.linspace(a, b, 4), 0, .655, s, (i > 0, True)); 
        lifting(M, 'elev' + N, htail, ht_uv, np.linspace(.055, .985, 6), .665, 1, s)
        w = htail(s, 1.); rows = {1: [], -1: []}
        for q in np.linspace(0, 1, 5): v = dict(w); a = q * np.pi / 2; v['x'] = s * (1.958 + .05 * np.sin(a)); v['le'] += .1 * (1 - np.cos(a)); v['te'] = v['le'] + .447 - .1 * (1 - np.cos(a)); v['t'] = .14 * max(np.cos(a), .03); [rows[u].append(wing_pt(v, CS(0, 1, 8), u)) for u in (1, -1)]
        for u in (1, -1): P = np.array(rows[u]); M.grid(f'tail{N}1', 'wing', P, ht_uv(P, u), flip=(s * u > 0))
    rig['elevL'] = rig['elevR'] = dict(p=[0, 13.5 * IN, HTZ], a=[1, 0, 0])
    def vert(part, es, c0, c1, n=10):
        cs = CS(c0, c1, n) if c0 == 0 else np.linspace(c0, c1, 6); R = {1: [], -1: []}
        for e in es: w = fin(e); ch = w['te'] - w['le']; [R[u].append(np.c_[u * thick(cs) * w['t'] * ch, np.full(n if c0 == 0 else 6, w['h']), w['le'] + cs * ch]) for u in (1, -1)]
        for u in (1, -1): P = np.array(R[u]); M.grid(part, 'wing', P, fin_uv(P, u), flip=u < 0)
        for k in (0, -1): P = np.stack([np.array(R[1])[k], np.array(R[-1])[k]], 0); M.grid(part, 'wing' if k else 'rib', P, fin_uv(P, 1), flip=(k == 0))
        for k in ([0] if c0 > 0 else []) + ([-1] if c1 < 1 else []): P = np.stack([np.array(R[1])[:, k], np.array(R[-1])[:, k]], 1); M.grid(part, 'dark', P, np.zeros(P.shape[:2] + (2,)), flip=(k == 0))
    vert('fin0', np.linspace(0, .5, 4), 0, .60); vert('fin1', np.linspace(.5, .97, 4), 0, .60); vert('rudder', np.r_[np.linspace(-.28, 0, 6), np.linspace(.12, .97, 7)], .612, 1); rig['rudder'] = dict(p=[0, .28, Zs_(326.5)], a=[0, 1, 0])
    w = fin(.97); P = []
    for q in np.linspace(0, 1, 5): a = q * np.pi / 2; c = CS(0, 1, 9); ch = (w['te'] - w['le']) * .62 - .08 * (1 - np.cos(a)); P.append(np.r_[[(thick(x) * .085 * ch * 1.3 * np.cos(a), w['h'] + .05 * np.sin(a), w['le'] + .05 * (1 - np.cos(a)) + x * ch) for x in c], [(-thick(x) * .085 * ch * 1.3 * np.cos(a), w['h'] + .05 * np.sin(a), w['le'] + .05 * (1 - np.cos(a)) + x * ch) for x in c[::-1]]])
    P = np.array(P); M.grid('fin1', 'wing', P, fin_uv(P, 1), flip=False)
    F = [] # dorsal fin of later aircraft, ridge line from figure 2
    for f in np.r_[np.linspace(240, 280, 6), np.linspace(284, 300, 7)]: z = Zs_(f); t = (f - 240) / 60; top = np.interp(z, FZ[:, 0], FZ[:, 2]); h = max(top + .002, np.interp(f, (240, 252, 260.7, 269, 279, 286, 290, 294, 300), (19.4, 19.8, 20.35, 20.9, 21.5, 22.8, 24.7, 28.2, 40)) * IN); b = .012 + .055 * t; F.append([(b * 1.6, top - .035, z), (b * .8, lerp(top, h, .45), z), (0.004, h, z), (-b * .8, lerp(top, h, .45), z), (-b * 1.6, top - .035, z)])
    F = np.array(F); M.grid('body', 'wing', F, fin_uv(F, 1), flip=True)
    # ---- canopy: three flat panes and a blown hood
    A = WIN; q = lambda *k: M.quad('glass', 'glass', *[A[i] for i in k]); q('fr', 'fl', 'tl', 'tr'); q('sr', 'fr', 'tr', 'ur'); q('fl', 'sl', 'ul', 'tl')
    R = cubic(HOOD, 3); base = lambda z: np.interp(z, (Zs_(117), Zs_(188)), (12.8 * IN, 22.0 * IN)); P = np.array([[(w * np.cos(a) * (1 + .05 * np.sin(2 * a) ** 2), base(z) + (t - base(z)) * np.sin(a) ** .92, z) for a in np.linspace(0, np.pi, 25)] for z, w, t in R]); M.grid('hood', 'glass', P, P[..., [2, 1]], flip=True)
    M.tube('hood', 'frame', P[0], .016, 6); [M.tube('hood', 'frame', P[:, k] + [0, -.004, 0], .015, 6) for k in (0, -1)]; rig['hood'] = dict(p=[0, 0, 0], a=[0, 0, 1])
    fr = lambda a, b, r=.013: M.tube('body', 'frame', [A[a], A[b]], r, 6); [fr(*k) for k in (('fl', 'tl'), ('fr', 'tr'), ('tl', 'tr'), ('fl', 'fr'), ('tl', 'ul'), ('tr', 'ur'), ('ul', 'sl'), ('ur', 'sr'), ('fl', 'sl'), ('fr', 'sr'))]
    M.tube('body', 'steel', [(0, .53, Zs_(203)), (0, .97, Zs_(204))], [.010, .006], 6); M.tube('body', 'steel', [(0, .95, Zs_(204)), (0, 1.74, Zs_(316))], .0022, 4)
    # ---- undercarriage
    for s, N in ((1, 'R'), (-1, 'L')):
        x, y, z = s * 1.80, Y0 + 1.80 * np.tan(DI) - .06, -.63; g = 'gear' + N; rig[g] = dict(p=[x * .985, y, z], a=[0, 0, s]); M.tube(g, 'gearpaint', [(x, y, z), (x, -1.05, z - .015)], [.058, .055], 14); M.tube(g, 'steel', [(x, -1.05, z - .015), (x, -1.35, z - .02)], .040, 12); M.tube(g, 'gearpaint', [(x, -1.31, z - .02), (x, -1.45, z - .025), (x - s * .02, -1.59, z - .03)], [.05, .055, .045], 10); M.tube(g, 'steel', [(x, -1.60, z - .03), (x - s * .20, -1.60, z - .03)], .035, 10)
        for a in (-1.01, -1.33): M.tube(g, 'gearpaint', [(x, a, z + .05), (x, -1.17, z + .15)], [.018, .014], 6)
        M.tube(g, 'dark', [(x + s * .05, y - .05, z + .04), (x + s * .06, -1.03, z + .05), (x - s * .02, -1.43, z + .07)], .008, 5)
        wh = 'wheel' + N; c = np.array([x - s * .155, -1.60, z - .03]); rig[wh] = dict(p=c.tolist(), a=[1, 0, 0], parent=g); r = .343; pr = [(-.105, .20), (-.115, .255), (-.100, .310), (-.060, r - .004), (0, r), (.060, r - .004), (.100, .310), (.115, .255), (.105, .20)]; an = np.linspace(0, 2 * np.pi, 33); P = np.array([[c + [o, q * np.cos(a), q * np.sin(a)] for a in an] for o, q in pr]); M.grid(wh, 'tyre', P, np.stack(np.broadcast_arrays(an / 6.283 * 14, np.linspace(0, 1, 9)[:, None]), -1), flip=True)
        for o, sg in ((.088, 1), (-.088, -1)):
            P = np.array([[c + [o - sg * d, q * np.cos(a), q * np.sin(a)] for a in an] for d, q in ((-.012, .205), (.0, .19), (.03, .16), (.028, .07), (-.01, .05), (-.012, .0))]); M.grid(wh, 'hub', P, np.stack([P[..., 1], P[..., 2]], -1) + .5, flip=sg > 0)
        dz = [-.30, .30]; M.quad(g, 'wing', *[(x + s * (.085 if k in (0, 3) else .085), yy, z + zz) for k, (yy, zz) in enumerate(((-1.30, -.22), (-1.30, .20), (y + .02, .30), (y + .02, -.30)))][::(1 if s > 0 else -1)], uv=((.02, .90), (.09, .90), (.09, .80), (.02, .80))); M.quad(g, 'gearpaint', *[(x + s * .080, yy, z + zz) for yy, zz in ((-1.30, -.22), (-1.30, .20), (y + .02, .30), (y + .02, -.30))][::(-1 if s > 0 else 1)])
        # wheel bays, seen when the gear is down
        for e0, e1, c0, c1 in ((.055, .165, .20, .60), (.165, .335, .20, .42)):
            P = np.array([[wing_pt(wing(s, e), np.array(c), -1) + [0, -.004, 0] for c in np.linspace(c0, c1, 6)] for e in np.linspace(e0, e1, 5)]); M.grid('bays', 'bay', P, P[..., [0, 2]], flip=(s < 0))
        P = np.array([[wing_pt(wing(s, e), np.array(c), -1) + [0, -.006, 0] for c in np.linspace(.20, .60, 6)] for e in np.linspace(.055, .165, 4)]); hx = P[0, :, :].copy(); O = P - P[0]; Q = P[0][None] + np.stack([O[..., 0] * .12, -np.abs(O[..., 0]) * .98, O[..., 2]], -1); M.grid('baydoors', 'wing', Q, wing_uv(P, -1), flip=(s > 0)); M.grid('baydoors', 'gearpaint', Q + [s * -.012, 0, 0], P[..., [0, 2]], flip=(s < 0))
    g = 'gearT'; rig[g] = dict(p=[0, .0, 4.11], a=[1, 0, 0]); M.tube(g, 'gearpaint', [(0, -.02, 4.11), (0, -.275, 4.28), (0, -.425, 4.32)], [.035, .032, .028], 10); [M.tube(g, 'gearpaint', [(0, -.405, 4.32), (s * .055, -.485, 4.36), (s * .055, -.655, 4.40)], .016, 7) for s in (1, -1)]; c = np.array([0, -.65, 4.405]); an = np.linspace(0, 2 * np.pi, 25); P = np.array([[c + [o, q * np.cos(a), q * np.sin(a)] for a in an] for o, q in ((-.03, .05), (-.042, .09), (-.032, .145), (0, .157), (.032, .145), (.042, .09), (.03, .05))]); M.grid(g, 'tyre', P, np.stack(np.broadcast_arrays(an, np.linspace(0, 1, 7)[:, None]), -1), flip=True)
    for s in (1, -1): M.quad(g + 'doors', 'wing', *[(s * (.12 + .02 * (yy < -.5)), yy, zz) for yy, zz in ((-.62, 3.86), (-.58, 4.56), (-.40, 4.62), (-.44, 3.84))][::(1 if s > 0 else -1)], uv=((.02, .9), (.09, .9), (.09, .8), (.02, .8)))
    PZ = Zs_(-7.25 - 7.094)
    # ---- propeller: four cuffed paddle blades with twist
    for b in range(4):
        R0 = [(.18, .16, .11, 62), (.34, .24, .085, 56), (.50, .285, .050, 50), (.66, .245, .034, 44), (.9, .272, .026, 37), (1.2, .285, .019, 30), (1.45, .265, .014, 26), (1.62, .205, .011, 24), (1.69, .11, .010, 23), (1.703, .02, .008, 23)]; a = b * np.pi / 2; rot = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]); P = []; U = []
        for r, ch, t, pit in cubic(R0, 3): t = t / ch; q = np.linspace(0, 1, 9); x = np.r_[q, q[::-1]]; u = np.r_[np.ones(9), -np.ones(9) * .35]; X = (.42 - x) * ch; Z = -u * thick(x) * t * ch; p = pit * D; P.append(np.c_[X * np.cos(p) - Z * np.sin(p) * -1 * 0 + Z * np.sin(p), np.full(18, r), Z * np.cos(p) - X * np.sin(p)] @ rot.T + [0, TY, PZ]); U.append(np.c_[x * .2 + .4, np.full(18, r / 1.72)])
        M.grid('blades', 'blade', np.array(P), np.array(U), closed=True, flip=False)
    rig['blades'] = rig['spin'] = rig['disc'] = dict(p=[0, TY, PZ], a=[0, 0, 1]); an = np.linspace(0, 2 * np.pi, 49); P = np.array([[(r * np.cos(a), TY + r * np.sin(a), PZ) for a in an] for r in (.2, .9, 1.706)]); M.grid('disc', 'disc', P, np.stack([P[..., 0], P[..., 1] - TY], -1) / 1.706, flip=True)
    # ---- pilot for the outside view
    def ball(part, mat, c, r, sy=1., n=12): a = np.linspace(0, np.pi, n); b = np.linspace(0, 2 * np.pi, n * 2); P = np.array([[np.array(c) + np.array([r * np.sin(p) * np.cos(t), r * sy * np.cos(p), r * np.sin(p) * np.sin(t)]) for t in b] for p in a]); M.grid(part, mat, P, np.zeros((n, n * 2, 2)), flip=True)
    n0 = {k: len(v) for k, v in M.parts.items()}
    ball('head', 'leather', (0, .90, .52), .118, 1.15); ball('head', 'skin', (0, .875, .478), .092, 1.15); ball('head', 'dark', (0, .905, .435), .052, .62); ball('head', 'mask', (0, .84, .43), .052, 1.1); rig['head'] = dict(p=[0, .80, .55], a=[0, 1, 0]); ball('pilot', 'jacket', (0, .56, .57), .225, .95); [ball('pilot', 'jacket', (s * .19, .58, .50), .105, 1.3) for s in (1, -1)]; M.tube('pilot', 'mask', [(0, .80, .40), (.10, .62, .36), (.14, .45, .42)], .018, 7)
    M.box('pilot', 'bay', (-.17, .30, .80), (.17, .80, .815)); M.box('pilot', 'leather', (-.10, .82, .745), (.10, .965, .80)); M.box('pilot', 'bay', (-.085, .78, .80), (.085, .97, .812))
    for k, v in M.parts.items(): # drawn around the cockpit origin, then moved with it
        if k[0] in ('head', 'pilot'): v[n0.get(k, 0):] = [(q[0] + np.array(CKP, np.float32), *q[1:]) for q in v[n0.get(k, 0):]]
    rig['head']['p'] = (np.array(rig['head']['p']) + CKP).tolist()
    # simple shape for far away and for parked aircraft shadows is made by Godot's own simplifier
    return M, rig
if __name__ == '__main__':
    G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game'); M, rig = build()
    for k in [k for k in M.parts if k[0] == 'body']: # the nose is a part of its own, in front of the firewall: it can be lost with the engine
        keep, off = [], []
        for p, n, u, i, c in M.parts[k]: i = np.asarray(i).reshape(-1, 3); f = p[i][:, :, 2].mean(1) < Zs_(80.75); part = lambda t: (lambda w, r: (p[w], n[w], u[w], r.astype(np.int32), np.asarray(c)[w]))(*np.unique(t.ravel(), return_inverse=True)); keep += [part(i[~f])] if (~f).any() else []; off += [part(i[f])] if f.any() else []
        M.parts[k] = keep; M.parts[('nose', k[1])] = off
        if not off: del M.parts[('nose', k[1])]
        if not keep: del M.parts[k]
    A = ring([np.interp(Zs_(82), FZ[:, 0], FZ[:, i]) for i in range(7)]) * [.985, .985, 1]; W = np.array([A, A * [-1, 1, 1]]); [M.grid('body', 'rib', W, np.zeros((2, len(A), 2)), flip=f) for f in (0, 1)] # firewall, seen when the engine is gone
    M.save(f'{G}/models/raw/p51.bin'); json.dump(rig, open(f'{G}/models/p51_rig.json', 'w'))
