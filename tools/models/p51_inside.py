"""The inside of the P-51D: a V-1650-7 whose parts move, the pipes and tanks, and the metal frame down to its rivets.
Places come from the manual AN 01-60JE-2 (figures 1-2, 84, 115, 164-198, 250, 262, 272, 303) and data/p51d_parts.js; engine sizes from
the Merlin maintenance manual (bore 5.4, stroke 6.0, 60 degree V). Shapes without a drawing are our own and marked (e).
Element numbers in UV.x match native/core/airframe.hpp, circuit numbers match game/scripts/inside.gd."""
import os, sys, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from meshlib import Mesh
from p51_shape import Zs_, IN, HALF, Y0, wing, wing_pt, htail, fin, FZ, ring, thick, GUNS
HERE = os.path.dirname(os.path.abspath(__file__)); RAW = os.path.join(HERE, '../../game/models/raw/')
WB, WE, FB, FE = 18, 18, 12, 12; RIB = np.array([0, 27, 38.5, 50, 61.5, 75, 85.5, 93.5, 100.5, 108.8125, 117.125, 125.5, 135.5, 145.5, 155.5, 166.5, 178.5, 190.4375, 217.2]) * IN; FRAME = [80.75, 89.75, 104, 133, 150, 168, 184, 200, 216, 232, 248, 282, 317]
CRANKY, PROPY = -9.5 * IN, -1.37 * IN; ROD, THROW, BORE = 10.5 * IN, 3.0 * IN, 5.4 * IN; CYLZ = [Zs_(9.6 + 6.1 * i) for i in range(6)]
M = Mesh(); C = lambda *c: np.array([*c, 1.], np.float32); rig = {}
# Every triangle of the plain parts gets a number in UV.x that stands for a name and its source; the hangar shows them. Stress, flow and cable parts have numbers of their own
NAMES, _now, _add = [['Part without a name', '']], [0], M.add
def tag(name, source=''):
    n = [name, source]
    if n not in NAMES: NAMES.append(n)
    _now[0] = NAMES.index(n)
def _named(part, mat, pos, nrm, uv, idx, col=None):
    if mat in ('metal', 'metal2', 'cast', 'cover', 'pipe'): uv = np.broadcast_to(np.array([_now[0] + .5, 0.], np.float32), (np.asarray(pos).reshape(-1, 3).shape[0], 2)).copy()
    _add(part, mat, pos, nrm, uv, idx, col)
M.add = _named
def T(P, z=0): P = np.asarray(P, float); return P
def lathe(part, mat, prof, axis='z', at=(0, 0, 0), seg=24, col=None, uv=None):
    """turns (radius, along) points round an axis; along x, y or z"""
    prof = np.asarray(prof, float); a = np.linspace(0, 2 * np.pi, seg + 1); c, s = np.cos(a), np.sin(a); P = []
    for r, l in prof: P.append(np.stack({'z': (r * c, r * s, np.full_like(a, l)), 'y': (r * s, np.full_like(a, l), r * c), 'x': (np.full_like(a, l), r * c, r * s)}[axis], -1) + at)
    P = np.array(P); U = np.stack([np.broadcast_to(a / 6.283, P.shape[:2]), np.broadcast_to(prof[:, 1:2], P.shape[:2])], -1) if uv is None else np.broadcast_to(np.asarray(uv, float), P.shape[:2] + (2,)); M.grid(part, mat, P, U, flip=False, col=None if col is None else np.broadcast_to(col, (P.shape[0] * P.shape[1], 4)))
def cyl(part, mat, r, l0, l1, **k): s = 1 if l1 > l0 else -1; lathe(part, mat, [(0, l0), (r, l0), (r, l0), (r, l1), (r, l1), (0, l1)], **k)
def tilt(part, side):
    """turns everything in a part made upright into the slant of one bank, about the crankshaft"""
    b = side * np.pi / 6; R = np.array([[np.cos(b), np.sin(b), 0], [-np.sin(b), np.cos(b), 0], [0, 0, 1]])
    for key in list(M.parts):
        if key[0] == part: M.parts[key] = [((p @ R.T).astype(np.float32) + np.array([0, CRANKY, 0], np.float32), (n @ R.T).astype(np.float32), u, i, c) for p, n, u, i, c in M.parts[key]]
STEEL, CAST, DARK, BRASS, RED, BLACK = C(.62, .63, .66), C(.50, .52, .53), C(.20, .21, .22), C(.70, .55, .26), C(.55, .09, .06), C(.05, .05, .055)
# ---------------------------------------------------------------- moving engine parts, each round its own origin
def engine():
    FIRE = [0, 240, 480, 120, 600, 360]
    tag('Crankshaft', 'Merlin manual (1946); shape estimated')
    for i in range(6): # crankshaft: journals, webs with balance weights, pins. Pin of cylinder 1 points up
        b = np.radians(FIRE[i] % 360); d = np.array([np.sin(b), np.cos(b), 0]); z = CYLZ[i]; e = np.array([np.cos(b), -np.sin(b), 0]); cyl('crank', 'metal', .0349, z - .030, z + .030, at=tuple(d * THROW), seg=20, col=STEEL)
        for s in (-1, 1):
            zc = z + s * .041; out = [(-.045, .040), (-.052, -.01), (-.070, -.055), (-.045, -.098), (0, -.108), (.045, -.098), (.070, -.055), (.052, -.01), (.045, .040), (.040, .095), (0, .115), (-.040, .095)]
            for f in (-1, 1): ps = [d * y + e * x + [0, 0, zc + f * .010] for x, y in out]; c = np.mean(ps, 0); [M.tri('crank', 'metal', *( (c, ps[(k + 1) % 12], ps[k]) if f > 0 else (c, ps[k], ps[(k + 1) % 12])), [[.5, .5]] * 3, STEEL) for k in range(12)]
            for k in range(12): (x0, y0), (x1, y1) = out[k], out[(k + 1) % 12]; q = lambda x, y, f: d * y + e * x + [0, 0, zc + f * .010]; M.quad('crank', 'metal', q(x0, y0, -1), q(x1, y1, -1), q(x1, y1, 1), q(x0, y0, 1), col=STEEL * [.8, .8, .8, 1])
        cyl('crank', 'metal', .043, z - .0775 - .026, z - .0775 + .026, seg=20, col=STEEL)
    cyl('crank', 'metal', .043, CYLZ[5] + .051, CYLZ[5] + .16, seg=20, col=STEEL); cyl('crank', 'metal', .040, Zs_(-3), CYLZ[0] - .10, seg=20, col=STEEL)
    tag('Propeller reduction gears, 21 to 44 teeth', 'Merlin manual (1946); shape estimated')
    teeth('pinion', .0533, .066, 21, STEEL); teeth('gear', .1117, .066, 44, STEEL); lathe('gear', 'metal', [(0, -.32), (.052, -.32), (.052, .05), (0, .05)], seg=24, col=STEEL) # 21 to 44 teeth: 0.477
    tag('Piston', 'Merlin manual (1946); shape estimated')
    r = BORE / 2 - .0006; h0 = .056; lathe('piston', 'metal', [(0, h0 - .004), (r * .8, h0 - .002), (r, h0), (r, h0 - .010), (r * .965, h0 - .010), (r * .965, h0 - .0135), (r, h0 - .0135), (r, h0 - .021), (r * .965, h0 - .021), (r * .965, h0 - .0245), (r, h0 - .0245), (r, h0 - .032), (r * .965, h0 - .032), (r * .965, h0 - .037), (r, h0 - .037), (r, -.052), (r * .93, -.052), (r * .93, h0 - .02), (0, h0 - .02)], axis='y', seg=28, col=C(.72, .73, .74)); cyl('piston', 'metal', .0165, -.055, .055, axis='z', seg=14, col=STEEL)
    tag('Connecting rod', 'Merlin manual (1946); shape estimated')
    for y0, y1, w0, w1 in ((.042, ROD - .026, .024, .017),): # rod: H section from the big end (origin) to the small end
        for x0, x1, t in ((-1, -.72, .013), (.72, 1, .013), (-.72, .72, .003)):
            a = lambda u, w, y, s: (u * w, y, s * t); P = [a(x0, w0, y0, 1), a(x1, w0, y0, 1), a(x1, w1, y1, 1), a(x0, w1, y1, 1)]; Q = [a(x0, w0, y0, -1), a(x1, w0, y0, -1), a(x1, w1, y1, -1), a(x0, w1, y1, -1)]; M.quad('rod', 'metal', *P, col=STEEL); M.quad('rod', 'metal', Q[1], Q[0], Q[3], Q[2], col=STEEL); M.quad('rod', 'metal', Q[0], P[0], P[3], Q[3], col=STEEL * [.8, .8, .8, 1]); M.quad('rod', 'metal', P[1], Q[1], Q[2], P[2], col=STEEL * [.8, .8, .8, 1])
    for y, ro, ri, t in ((0, .052, .0352, .021), (ROD, .028, .0168, .018)): lathe('rod', 'metal', [(ri, -t), (ro, -t), (ro, t), (ri, t), (ri, -t)], at=(0, y, 0), seg=24, col=STEEL)
    tag('Valve', 'Merlin manual (1946); shape estimated')
    for n, r in (('valveI', .0239), ('valveE', .0221)): lathe(n, 'metal', [(0, 0), (r, 0), (r, .0035), (.0075, .018), (.0055, .03), (.0055, .135), (0, .135)], axis='y', seg=16, col=C(.45, .50, .62) if n == 'valveI' else C(.60, .36, .24)); [lathe(n, 'metal', [(.0125, y), (.0150, y + .003), (.0125, y + .006)], axis='y', seg=12, col=DARK) for y in np.linspace(.075, .122, 6)]
    tag('Camshaft', 'Merlin manual (1946); shape estimated')
    for i in range(6): # one camshaft for each bank, 4 lobes to a cylinder
        for k, (dz, ph) in enumerate(((-.050, 0), (-.018, 1), (.018, 0), (.050, 1))): a = np.linspace(0, 2 * np.pi, 25); b = np.radians((FIRE[i] + (108 if ph else 329) + (132 if ph else 131.5)) / 2); r = .017 + .0125 * np.maximum(0, np.cos(a - b)) ** 6; P = np.array([np.stack([q * np.sin(a), q * np.cos(a), np.full_like(a, CYLZ[i] + dz + z)], -1) for q, z in ((r * 0, -.007), (r, -.007), (r, .007), (r * 0, .007))]); M.grid('cam', 'metal', P, np.zeros(P.shape[:2] + (2,)), flip=True, col=np.broadcast_to(STEEL, (P.shape[0] * P.shape[1], 4)))
    cyl('cam', 'metal', .014, CYLZ[0] - .10, CYLZ[5] + .16, seg=14, col=STEEL)
    tag('Supercharger wheel', 'Merlin manual (1946); shape estimated')
    for n, D in (('wheel1', 12.0), ('wheel2', 10.2)): # supercharger wheels with bent-over blade tips
        R = D * IN / 2; lathe(n, 'metal', [(0, -.055), (.030, -.055), (.036, -.035), (.055, -.005), (R * .7, .010), (R, .014), (R, .018), (0, .018)], seg=36, col=C(.70, .71, .73))
        for k in range(16):
            a0 = k * np.pi / 8; P = []
            for u in np.linspace(0, 1, 7): rr = .034 + (R - .034) * u; a = a0 + .55 * (1 - u) ** 3; zb = np.interp(rr, [.030, .036, .055, R * .7, R], [-.055, -.035, -.005, .010, .014]); zt = -.058 + .055 * u ** .7; P.append([[rr * np.cos(a), rr * np.sin(a), zb], [rr * np.cos(a), rr * np.sin(a), min(zt, zb - .002)]])
            P = np.array(P); M.grid(n, 'metal2', P, np.zeros(P.shape[:2] + (2,)), col=np.broadcast_to(C(.74, .75, .77), (14, 4)))
    lathe('gas', 'gas', [(0, 0), (BORE / 2 * .985, 0), (BORE / 2 * .985, 1), (0, 1)], axis='y', seg=28)
    # ---- what stands still
    tag('Cylinder block and head', 'Merlin manual (1946); shape estimated')
    for sd, bk in ((1, 'bankA'), (-1, 'bankB')):
        dk = ROD + THROW + .086; z0, z1 = CYLZ[0] - .088, CYLZ[5] + .088; CB = CAST * [.92, .92, .95, 1]
        for i in range(6): lathe(bk, 'cast', [(BORE / 2 + .004, .165), (BORE / 2 + .004, dk)], axis='y', at=(0, 0, CYLZ[i]), seg=28, col=C(.6, .65, .72)); lathe(bk, 'cast', [(BORE / 2 + .010, .30), (BORE / 2 + .014, .33)], axis='y', at=(0, 0, CYLZ[i]), seg=28, col=CB)
        M.box(bk, 'cast', (-.098, .19, z0), (.098, dk, z1), col=CB); M.box(bk, 'cast', (-.105, dk, z0 - .01), (.105, dk + .095, z1 + .01), col=CAST) # skirt with water jacket, head
        P = np.array([[(x, y, z) for x, y in ((-.100, dk + .095), (-.092, dk + .130), (-.055, dk + .158), (0, dk + .166), (.055, dk + .158), (.092, dk + .130), (.100, dk + .095))] for z in (z0 - .005, z1 + .005)]); M.grid(bk, 'cover', P, np.zeros((2, 7, 2)), col=np.broadcast_to(BLACK, (14, 4))); [M.quad(bk, 'cover', P[r][0], P[r][2], P[r][4], P[r][6], col=BLACK) for r in (0, 1)]
        for i in range(6):
            for k in (-.026, .026): M.tube(bk, 'pipe', [(sd * .100, dk + .045, CYLZ[i] + k), (sd * .150, dk + .040, CYLZ[i] + k + .008), (sd * .185, dk + .022, CYLZ[i] + k + .040)], [.024, .023, .021], seg=10, col=C(.36, .24, .17), cap=False) # exhaust ports to stubs
            M.tube(bk, 'pipe', [(-sd * .100, dk + .045, CYLZ[i]), (-sd * .135, dk + .060, CYLZ[i])], .034, seg=12, col=CAST, cap=False)
            for q, o in ((sd * .101, .02), (-sd * .101, -.02)): cyl(bk, 'metal', .008, dk + .02, dk + .06, axis='y', at=(q, 0, CYLZ[i] + o), seg=8, col=C(.85, .83, .78))
        tilt(bk, sd)
    tag('Crankcase', 'Merlin manual (1946); shape estimated')
    z0, z1 = CYLZ[0] - .10, CYLZ[5] + .10; cs = [(-.17, .10), (-.185, .02), (-.175, -.06), (-.12, -.155), (-.05, -.19), (.05, -.19), (.12, -.155), (.175, -.06), (.185, .02), (.17, .10), (.06, .20), (-.06, .20)]; P = np.array([[(x, y + CRANKY, z) for x, y in cs + cs[:1]] for z in (z0, z1)]); M.grid('case', 'cast', P, np.zeros((2, 13, 2)), flip=True, col=np.broadcast_to(CAST, (26, 4)))
    for z in np.linspace(z0, z1, 8): P = np.array([[(x * k, y * k + CRANKY, z) for x, y in cs + cs[:1]] for k in (.99, 1.05)]); M.grid('case', 'cast', P, np.zeros((2, 13, 2)), col=np.broadcast_to(CAST, (26, 4)))
    tag('Reduction gear housing', 'shaft heights: drawing 102-00009')
    lathe('case', 'cast', [(.10, Zs_(-7)), (.13, Zs_(-6)), (.20, Zs_(-3.5)), (.215, Zs_(1)), (.19, Zs_(4)), (.17, z0)], at=(0, (PROPY * 2 + CRANKY) / 3, 0), seg=28, col=CAST)
    tag('Supercharger casing', 'Merlin manual (1946); shape estimated')
    sy = CRANKY + 1.5 * IN; lathe('blower', 'cast', [(.10, z1), (.17, z1 + .02), (.215, z1 + .045), (.22, z1 + .10), (.17, z1 + .13), (.195, z1 + .15), (.20, z1 + .20), (.13, z1 + .235), (.085, z1 + .30)], at=(0, sy, 0), seg=32, col=CAST)
    rig['wheel1'] = [0, sy, z1 + .205]; rig['wheel2'] = [0, sy, z1 + .095]
    tag('Carburettor, Bendix-Stromberg PD-18A1', 'manual p.219')
    M.tube('blower', 'cast', [(0, sy, z1 + .30), (0, sy - .06, z1 + .36), (0, sy - .20, z1 + .37)], [.085, .09, .085], seg=18, col=CAST); M.box('blower', 'cast', (-.10, sy - .36, z1 + .27), (.10, sy - .19, z1 + .47), col=C(.42, .42, .40)) # carburettor
    tag('Aftercooler', 'manual p.254')
    M.tube('intake', 'cast', [(0, sy + .19, z1 + .09), (0, sy + .30, z1 + .08), (0, sy + .36, z1 - .02)], [.07, .08, .075], seg=16, col=CAST); M.box('intake', 'cast', (-.15, sy + .27, z1 - .01), (.15, sy + .47, z1 + .15), col=C(.45, .47, .42)) # aftercooler
    tag('Intake pipe to the cylinders', 'Merlin manual (1946); shape estimated')
    M.tube('intake', 'cast', [(0, sy + .37, z1), (0, sy + .37, CYLZ[0] - .03)], [.062, .050], seg=14, col=CAST)
    for i in range(6):
        for s in (-1, 1): u = ROD + THROW + .146; M.tube('intake', 'cast', [(0, sy + .36, CYLZ[i]), (s * (np.sin(np.pi / 6) * u - .135 * np.cos(np.pi / 6)), CRANKY + np.cos(np.pi / 6) * u + .135 * .5, CYLZ[i])], .032, seg=10, col=CAST, cap=False)
    tag('Magneto', 'Merlin manual (1946); shape estimated')
    for s in (-1, 1): cyl('blower', 'metal', .052, 0, .15, axis='y', at=(s * .19, CRANKY + .10, z1 + .06), seg=16, col=BLACK) # magnetos
    tag('Oil and coolant pumps', 'manual p.246, p.253')
    M.box('blower', 'cast', (-.07, CRANKY - .27, z1 - .06), (.07, CRANKY - .16, z1 + .04), col=DARK); cyl('blower', 'metal', .06, z1 + .01, z1 + .13, at=(.15, CRANKY - .15, 0), seg=18, col=CAST); cyl('blower', 'metal', .045, z1 + .01, z1 + .11, at=(-.16, CRANKY - .14, 0), seg=16, col=CAST) # oil pumps, coolant pump, aftercooler pump
def teeth(part, R, w, n, col):
    a = []; r = []
    for k in range(n):
        for u, q in ((0, .94), (.22, .94), (.36, 1.05), (.62, 1.05), (.78, .94)): a.append((k + u) / n * 2 * np.pi); r.append(q * R)
    a.append(2 * np.pi); r.append(r[0]); a, r = np.array(a), np.array(r); P = np.array([np.stack([r * k * np.cos(a), r * k * np.sin(a), np.full_like(a, z)], -1) for k, z in ((0, -w / 2), (1, -w / 2), (1, w / 2), (0, w / 2))]); M.grid(part, 'metal', P, np.zeros(P.shape[:2] + (2,)), col=np.broadcast_to(col, (P.shape[0] * P.shape[1], 4)))
# ---------------------------------------------------------------- pipes and tanks. UV.x = circuit, UV.y = metres along the pipe, or fill height of a tank
def P3(L): return np.array([(bl * IN, wl * IN, Zs_(fs)) for fs, bl, wl in L])
def smooth(L, k=5):
    L = np.asarray(L, float); o = [L[0]]
    for i in range(1, len(L) - 1): a, b, c = L[i - 1], L[i], L[i + 1]; ra = min(.45, .10 / max(np.linalg.norm(b - a), 1e-6)); rc = min(.45, .10 / max(np.linalg.norm(c - b), 1e-6)); p, q = b + (a - b) * ra, b + (c - b) * rc; o += [(1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q for t in np.linspace(0, 1, k)]
    return np.array(o + [L[-1]])
def pipe(circ, L, r, seg=10, part='pipes'):
    n0 = {k: len(v) for k, v in M.parts.items()}; M.tube(part, 'flow', smooth(P3(L)), r * IN, seg=seg); key = (part, 'flow')
    M.parts[key][n0.get(key, 0):] = [(p, n, np.stack([np.full(len(u), circ + .5), u[:, 1]], 1).astype(np.float32), i, c) for p, n, u, i, c in M.parts[key][n0.get(key, 0):]]
def tank(circ, pts, part='tanks', rnd=.12):
    """rounded box between two corners (inches: fs, bl, wl)"""
    a, b = P3([pts[0], pts[1]]); lo, hi = np.minimum(a, b), np.maximum(a, b); c, h = (lo + hi) / 2, (hi - lo) / 2; u = np.linspace(-np.pi / 2, np.pi / 2, 9); v = np.linspace(0, 2 * np.pi, 25); f = lambda x: np.sign(x) * np.abs(x) ** (rnd * 2); P = np.array([[(f(np.cos(q)) * f(np.cos(w)), f(np.sin(q)), f(np.cos(q)) * f(np.sin(w))) for w in v] for q in u]); Q = c + P * h; U = np.stack([np.full(Q.shape[:2], circ + .5), (Q[..., 1] - lo[1]) / (hi[1] - lo[1])], -1); M.grid(part, 'liquid', Q, U, flip=False)
HOTC, COLDC, HOTA, COLDA, OILIN, OILOUT, FUEL, HYDP, HYDR, OXY, WIRE = range(11)
def pipes():
    for s in (-1, 1): pipe(HOTC, [(44, s * 9.5, 12), (20, s * 10.5, 14), (3, s * 7, 10)], .75); pipe(HOTC, [(0, s * 7, 0), (6, s * 11.5, -9), (40, s * 13, -14), (74, s * 9, -22), (84, 3 * s - 5, -27)], .85)
    pipe(HOTC, [(84, -5, -27), (120, -9, -30.5), (160, -13.6, -27), (180, -11.6, -22), (186, -8, -21)], 1.1); pipe(COLDC, [(186, 8, -30), (180, 12, -31), (160, 13.8, -29), (120, 9, -31), (84, 9, -28), (66, 7, -21), (56, 6, -15)], 1.1)
    pipe(HOTA, [(52, 5, 15), (62, 9, 12), (72, 8, -14), (84, 1, -28), (120, 3, -31.5), (160, 13.4, -25), (180, 11.4, -20), (186, 4, -19)], .6); pipe(COLDA, [(186, -4, -32), (180, -11.8, -32), (160, -13.6, -30), (120, -3, -31.5), (84, -1, -29), (66, -7, -21), (55, -6.5, -15), (50, -7, 2), (52, -5, 14)], .6)
    pipe(OILIN, [(80, 2, -5), (76, 3, -16), (64, 3, -22), (52, 1, -19)], .75); pipe(OILOUT, [(48, -2, -18), (62, -4, -24), (84, 4, -29), (120, 6, -33), (150, 13.6, -34), (161, 6, -38)], .65); pipe(OILIN, [(168, -5, -39), (150, -13.6, -34), (120, 0, -33), (86, 1, -30), (73, 9, -12), (74, 8, 14), (80, 5, 17)], .65)
    for s in (-1, 1): pipe(FUEL, [(108, s * 32, -25), (112, s * 16, -26), (111, s * 4, -27)], .5); pipe(HYDP, [(118, s * 3, -24), (100, s * 20, -23.5), (92, s * 44, -22), (90, s * 60, -20)], .25); pipe(HYDR, [(119, s * 5, -25), (101, s * 22, -24.5), (93, s * 46, -23), (91, s * 62, -21)], .25)
    pipe(FUEL, [(150, 0, -8), (140, -3, -22), (112, -3, -27)], .5); pipe(FUEL, [(111, 0, -27), (90, -5, -27), (74, -7, -22), (62, -4, -19)], .55)
    pipe(HYDR, [(77, -11, 6), (70, -11, -6), (60, -9, -11)], .35); pipe(HYDP, [(60, -10, -11), (76, -13, -14), (90, -12, -22), (104, 4, -24), (118, 3, -24)], .3); pipe(HYDR, [(119, 5, -25), (100, -10, -25), (82, -13, -8), (78, -12, 5)], .3); pipe(HYDP, [(118, 3, -24), (135, 6, -25), (146, 5, -23)], .25); pipe(HYDP, [(118, -3, -24), (180, -4, -27), (240, -3, -14), (262, -2, -5)], .22)
    pipe(OXY, [(204, 5, 3), (170, 12, 6), (130, 14, 4), (108, 13, 2)], .22)
    tank(HOTC, [(-5, -10, 1), (3, 10, 13)]); tank(OILIN, [(75, -10, -5), (87.5, 10, 18)]); tank(HYDR, [(76, -15, 5), (82, -7, 15)], rnd=.3); 
    for s in (-1, 1): # fuel cells follow the wing between the spars, stations 13 to 72
        es = np.linspace(13, 72, 7) * IN / HALF; cs = np.linspace(.285, .59, 7); up = np.array([[wing_pt(wing(s, e), np.array(c), 1) for c in cs] for e in es]); lo = np.array([[wing_pt(wing(s, e), np.array(c), -1) for c in cs] for e in es]); mid = (up + lo) / 2; up, lo = mid + (up - mid) * .84, mid + (lo - mid) * .84; y0 = lo[..., 1].min(); y1 = up[..., 1].max(); k = 'tankL' if s < 0 else 'tankR'
        U = lambda Q: np.stack([np.full(Q.shape[:2], FUEL + .5), (Q[..., 1] - y0) / (y1 - y0)], -1); M.grid(k, 'liquid', up, U(up), flip=s > 0); M.grid(k, 'liquid', lo, U(lo), flip=s < 0)
        for a, b, f in ((up[0], lo[0], s < 0), (up[-1], lo[-1], s > 0), (up[:, 0], lo[:, 0], s > 0), (up[:, -1], lo[:, -1], s < 0)): Q = np.array([a, b]); M.grid(k, 'liquid', Q, U(Q), flip=f)
    tag('Oxygen bottle, type D-2', 'manual p.428')
    for f, b in ((205, -5), (205, 5)): lathe('gear_', 'metal', [(0, 0), (.09, .03), (.118, .10), (.118, .42), (.09, .50), (0, .53)], at=(b * IN, 0, Zs_(f)), seg=20, col=C(.80, .74, .18))
    tag('Hydraulic accumulator', 'manual p.300')
    lathe('gear_', 'metal', [(0, 0), (.055, .01), (.06, .03), (.06, .21), (.055, .23), (0, .24)], axis='y', at=(6 * IN, -26 * IN, Zs_(112)), seg=18, col=C(.68, .22, .36)) # accumulator
    tag('Landing gear operating strut', 'manual p.123, p.140')
    for s in (-1, 1): a, b = P3([(92, s * 44, -22), (91, s * 61, -20)]); M.tube('gear_', 'metal', [a, b], .028, seg=12, col=C(.68, .22, .36)); M.tube('gear_', 'metal', [b, b + (b - a) * .5], .012, seg=8, col=STEEL)
    tag('Flap operating strut', 'manual p.115')
    a, b = P3([(132, 6, -25), (146, 6, -23)]); M.tube('gear_', 'metal', [a, b], .024, seg=12, col=C(.68, .22, .36))
    # radiator and oil cooler as finned blocks, scoop duct
    for lo, hi, n in (((185, -12.9, -33.9), (199, 12.9, -14.4), 30), ((161, -9.4, -42.9), (170, 9.4, -36), 18)):
        tag('Coolant radiator' if n == 30 else 'Oil cooler', 'place and size from drawing 102-00008')
        a, b = P3([lo, hi]); q0, q1 = np.minimum(a, b), np.maximum(a, b)
        for x in np.linspace(q0[0], q1[0], n): M.box('gear_', 'metal', (x - .0012, q0[1], q0[2]), (x + .0012, q1[1], q1[2]), col=C(.55, .38, .22))
        for y in np.linspace(q0[1], q1[1], 7): M.box('gear_', 'metal', (q0[0], y - .003, q0[2] + .01), (q1[0], y + .003, q1[2] - .01), col=C(.60, .44, .26))
    # Browning M2 guns, ammunition trays
    for s in (-1, 1):
        for i, e in enumerate(GUNS):
            tag('Browning M2 .50 machine gun', 'manual p.404, p.410')
            w = wing(s, e); x, y = w['x'], w['y'] + .012 - i * .004; z = w['le'] + (.52 + .015 * i) * (w['te'] - w['le']); M.box('gear_', 'metal', (x - .030, y - .052, z - .60), (x + .030, y + .046, z), col=BLACK * 2); M.box('gear_', 'metal', (x - .022, y + .046, z - .42), (x + .022, y + .060, z - .20), col=DARK); lathe('gear_', 'metal', [(.030, z - 1.02), (.034, z - 1.0), (.034, z - .60)], at=(x, y, 0), seg=14, col=BLACK * 2.4); lathe('gear_', 'metal', [(.0065, w['le'] - .10), (.013, w['le'] - .10), (.017, z - 1.02), (.017, z - .6)], at=(x, y, 0), seg=12, col=BLACK * 1.5)
            tag('Ammunition tray', 'manual p.404')
            c0 = .31 + .07 * i; q = wing(s, 116 * IN / HALF); L = (q['te'] - q['le']); za = q['le'] + c0 * L; x0, x1 = 100 * IN, (135 if i == 0 else 129) * IN; M.box('gear_', 'metal', (min(s * x0, s * x1), q['y'] - .05, za), (max(s * x0, s * x1), q['y'] + .05, za + .13), col=C(.36, .38, .22))
            tag('Round of .50 ammunition', 'manual p.404')
            for k in np.arange(x0 + .02, x1, .021): cyl('gear_', 'metal2', .0098, za + .012, za + .118, at=(s * k, q['y'] + .058, 0), seg=6, col=BRASS)
# ---------------------------------------------------------------- electricity. Units and sides from the manual (PDF p.229, 324-341, 350); exact places inside a compartment are estimates (e)
def electrics():
    GREY, OLIVE = C(.34, .36, .37), C(.24, .27, .16)
    def box(fs, bl, wl, col): a, b = P3([(fs[0], bl[0], wl[0]), (fs[1], bl[1], wl[1])]); M.box('gear_', 'metal', np.minimum(a, b), np.maximum(a, b), col=col)
    def drum(fs0, fs1, bl, wl, r, col): a, b = Zs_(fs0), Zs_(fs1); lathe('gear_', 'metal', [(0, a), (r * .8, a), (r, a + (b - a) * .08), (r, a + (b - a) * .92), (r * .8, b), (0, b)], at=(bl * IN, wl * IN, 0), seg=20, col=col)
    tag('Generator, type O-4', 'manual p.341')
    drum(37, 50, -13.6, -5.6, .073, BLACK * 2); drum(46.5, 49, -13.6, -5.6, .077, BRASS) # generator O-4, left side of the engine; commutator end
    tag('Starter, Eclipse type', 'manual p.344')
    drum(50, 61, 9.6, -7, .058, OLIVE); drum(47, 50, 9.6, -7, .070, CAST) # Eclipse 840 starter and its gears, right side
    tag('Battery, 24 V', 'manual p.350')
    box((199, 210), (-6, 6), (6, 14.5), BLACK * 2.4); box((198.6, 210.4), (-6.3, 6.3), (14.5, 15.3), GREY); [cyl('gear_', 'metal', .012, 15.3 * IN, 16.3 * IN, axis='y', at=(x * IN, 0, Zs_(201)), seg=10, col=BRASS) for x in (-3.5, 3.5)] # battery, behind the command radio
    tag('Command radio', 'manual p.350')
    box((180, 198), (-8, 8), (6, 15), C(.11, .12, .11)); [box((180.0, 179.4), (x - 1.6, x + 1.6), (8, 13), GREY) for x in (-5, 0, 5)] # radio
    tag('Electrical boxes', 'manual p.229, p.324 to 341')
    box((81.5, 85), (6.5, 13), (-6, 4), GREY); box((64, 69), (11.2, 14), (-7, -2), GREY); box((101, 111), (13.5, 15.5), (1, 9), BLACK * 2); box((96, 97.5), (-5, 7), (3, 6.5), BLACK * 2); box((112, 120), (14, 16), (-4, 3), OLIVE); box((190, 197), (2, 7), (0, 4.5), GREY) # control box, booster coil, right and front switch boxes, main power panel, inverter
    tag('Fuel booster pump', 'manual p.238')
    for bl, fs, wl in ((-27, 105, -27.5), (27, 105, -27.5), (0, 151, -11)): cyl('gear_', 'metal', .040, (wl - 1.5) * IN, (wl + 3.2) * IN, axis='y', at=(bl * IN, 0, Zs_(fs)), seg=16, col=C(.70, .52, .16)) # booster pumps in the three tanks
    tag('Wheels-up warning horn', 'manual p.325')
    lathe('gear_', 'metal', [(.012, Zs_(153)), (.018, Zs_(155)), (.050, Zs_(157.5)), (.047, Zs_(157.5)), (0, Zs_(155))], at=(-9 * IN, 21 * IN, 0), seg=18, col=C(.60, .12, .08)) # wheels-up horn
    for fs, bl, wl in ((186, 0, -27), (157, 0, -36.5)): drum(fs, fs + 7, bl, wl, .032, OLIVE); a, b = P3([(fs + 7, bl, wl), (fs + 13, bl, wl - 2)]); M.tube('gear_', 'metal', [a, b], .011, seg=8, col=STEEL) # motors of the two air exit doors
    drum(53, 57, -10, 3, .026, OLIVE) # blower gear solenoid, left
    # propeller: barrel, dome with its piston, governor on the nose (e)
    lathe('hub', 'metal', [(.06, Zs_(-8)), (.125, Zs_(-9)), (.135, Zs_(-12)), (.125, Zs_(-15)), (.092, Zs_(-16)), (.092, Zs_(-22)), (.070, Zs_(-24.5)), (0, Zs_(-25.5))], at=(0, 0, 0), seg=28, col=C(.58, .60, .63))
    for k in range(4): a = k * np.pi / 2 + .4; d = np.array([np.cos(a), np.sin(a), 0]); o = np.array([0, 0, Zs_(-12)]); M.tube('hub', 'metal', [o + d * .09, o + d * .235], [.074, .066], seg=16, col=C(.58, .60, .63)); M.tube('hub', 'metal', [o + d * .235, o + d * .255], [.080, .080], seg=16, col=BRASS)
    cyl('gear_', 'metal', .034, 5.5 * IN, 11 * IN, axis='y', at=(4.5 * IN, 0, Zs_(-1.5)), seg=16, col=CAST); cyl('gear_', 'metal', .024, 11 * IN, 12.5 * IN, axis='y', at=(4.5 * IN, 0, Zs_(-1.5)), seg=16, col=BRASS)
    w = lambda L, r=.16: pipe(WIRE, L, r, seg=6)
    w([(48, -13.6, -5), (60, -14, 0), (76, -14.5, 5), (82, -8, 7), (83, 6, 4)], .28); w([(83, 9, 4), (92, 14.5, 7), (103, 15, 6)], .28); w([(208, 6, 11), (180, 13.5, 10), (140, 15.5, 6), (118, 15.6, 2)], .30); w([(113, 15.5, 2), (108, 15.2, 4)], .30) # generator to control box to bus; battery to bus
    w([(83, 11, -3), (74, 12.5, -7), (60, 11, -9)], .30); w([(82, 9, -2), (68, 13, -3)], .12); w([(66, 13.5, -2.4), (58, 10, 3), (54, 6, 4)], .12) # starter cable, booster coil, spark to the magneto
    w([(102, 14, 3), (97, 6, 5)], .14); w([(97, 0, 6), (95.5, 0, 19)], .10) # front switches, gun sight
    for s in (-1, 1):
        w([(112, 14.5 * s if s > 0 else -14.5, -3), (108, 20 * s, -24), (105, 27 * s, -25)], .13); L = [(112, s * 15, -4), (107, s * 24, -21.5), (104, s * 60, -19)] + [(103, s * b, -18 + .087 * (b - 60)) for b in (79, 95, 130, 170, 205)]; w(L, .13) # pumps; guns, camera and wing tip light
        for b in (79, 87, 95): w([(103, s * b, -18 + .087 * (b - 60)), (110, s * b, -17.5 + .087 * (b - 60))], .10)
    w([(113, 14, 2), (112, 0, 10), (113, -14, 2)], .12); w([(118, 14, -3), (150, 12, -12), (184, 6, -24), (187, 0, -27)], .13); w([(150, 12, -12), (156, 5, -33), (158, 0, -36)], .12); w([(150, 13, -4), (151, 3, -9)], .12)
    w([(118, 15.4, 3), (150, 12, 18), (156, -8, 21)], .10); w([(197, 7, 10), (240, 5, 8), (300, 2, 6), (318, 0, 20), (322, 0, 58)], .11); w([(56, -10, 3.4), (70, -14, 3), (82, -8, 5)], .10); w([(198, 6, 5), (196, 5, 4.4)], .12)
# ---------------------------------------------------------------- the frame. UV.x = element, so that stress can colour each one
def wel(s, b, k): return ((s > 0) * WB + b) * WE + k
def fel(b, k): return 2 * WB * WE + b * FE + k
def plate(part, mat, a, b, c, d, el, two=True): U = [[el + .5, 0]] * 4; M.quad(part, mat, a, b, c, d, U); two and M.quad(part, mat, d, c, b, a, U)
rivets = [] # x y z, normal, element
def wpt(s, y, c, u, off=0.): w = wing(s, y / HALF); p = wing_pt(w, np.array(float(c)), u); return p + np.array([0, -u * off, 0])
def frame():
    for s in (-1, 1):
        for b in range(WB):
            y0, y1 = RIB[b], RIB[b + 1]; y1_ = min(y1, HALF * .985)
            for r, c in enumerate((.25, .61)): # spars: caps as angles, web with stiffeners
                cw = (.034, .026)[r] * (1 - .45 * b / WB); t = (.014, .009)[r] * (1 - .5 * b / WB)
                for u, k in ((1, 0), (-1, 1)):
                    p, q = wpt(s, y0, c, u, .010), wpt(s, y1_, c, u, .010); dz = np.array([0, 0, cw]); dy = np.array([0, -u * t, 0]); e = wel(s, b, k + 2 * r); plate('frame', 'stress', p - dz, q - dz, q + dz, p + dz, e); plate('frame', 'stress', p - dz + dy, q - dz + dy, q + dz + dy, p + dz + dy, e); [plate('frame', 'stress', p + z, q + z, q + z + dy, p + z + dy, e) for z in (dz, -dz)]; plate('frame', 'stress', p + dy, q + dy, q + dy * 3.2, p + dy * 3.2, e)
                a, bb, cc, d = wpt(s, y0, c, 1, .011), wpt(s, y1_, c, 1, .011), wpt(s, y1_, c, -1, .011), wpt(s, y0, c, -1, .011); e = wel(s, b, 4 + r); plate('frame', 'stress', a, bb, cc, d, e)
                for f in np.linspace(0, 1, max(2, int((y1_ - y0) / .16)))[1:-1]: p, q = a + (bb - a) * f, d + (cc - d) * f; x = np.array([.007, 0, 0]); z = np.array([0, 0, .016]); plate('frame', 'stress', p - x, p + x, q + x, q - x, e); plate('frame', 'stress', p, p + z, q + z, q, e)
            for u, o in ((1, 0), (-1, 3)): # stringers: one hat section every 9 cm between the spars, three in the nose
                for c in (.07, .13, .19, .31, .37, .43, .49, .55):
                    if o == 3 and b <= 4 and .25 < c < .61: continue # the tank door has its own stiffeners
                    k = 6 + o + (0 if c < .25 else 1 if c < .43 else 2); p, q = wpt(s, y0, c, u, .010), wpt(s, y1_, c, u, .010); z = np.array([0, 0, .010]); y = np.array([0, -u * .018, 0]); e = wel(s, b, k); plate('frame', 'stress', p - z, q - z, q - z * .5 + y, p - z * .5 + y, e); plate('frame', 'stress', p + z, q + z, q + z * .5 + y, p + z * .5 + y, e); plate('frame', 'stress', p - z * .5 + y, q - z * .5 + y, q + z * .5 + y, p + z * .5 + y, e)
                for k, (c0, c1) in enumerate(((.0, .25), (.25, .43), (.43, .61))): # skin as the stress sees it
                    cs = np.linspace(c0, c1, 5) if k else (np.linspace(0, 1, 7) ** 1.7) * .25; P = np.array([[wpt(s, y, c, u, -.0015) for c in cs] for y in np.linspace(y0, y1_, 3)]); M.grid('skinload', 'stress', P, np.broadcast_to([wel(s, b, 6 + o + k) + .5, 1.], P.shape[:2] + (2,)), flip=s * u > 0)
                for r, c in enumerate((.25, .43, .61)): # rivet rows along the span
                    for dz in ((-.012, .012) if r != 1 else (0,)):
                        for y in np.arange(y0 + .008, y1_, .019): p = wpt(s, y, c, u, -.0022); rivets.append([*(p + [0, 0, dz]), 0, u, 0, wel(s, b, 12 + o + r)])
            if b > 0: rib(s, b, y0)
        rib(s, WB, HALF * .985)
    # ---- fuselage: frames, four longerons, stringers, skin
    F = lambda fs: ring([np.interp(Zs_(fs), FZ[:, 0], FZ[:, i]) for i in range(7)])
    for b in range(FB):
        f0, f1 = FRAME[b], FRAME[b + 1]; A, B = F(f0), F(f1); n = len(A) # half ring from top to bottom
        ang = {0: 10, 2: 30} # points of the ring where the longerons run
        cut = 100 <= (f0 + f1) / 2 <= 150 # open cockpit: nothing above the sill
        for j, i in ang.items():
            for s in (-1, 1):
                sx = np.array([s, 1, 1]); p, q = A[i] * sx, B[i] * sx; nrm = p * [1, 1, 0]; nrm = nrm / np.linalg.norm(nrm); tn = np.array([-nrm[1], nrm[0], 0]); w = .024 * (1 - .4 * b / FB); e = fel(b, j + (s > 0)); p, q = p - nrm * .004, q - nrm * .004
                for o in (0, .030): plate('frame', 'stress', p - tn * w - nrm * o, q - tn * w - nrm * o, q + tn * w - nrm * o, p + tn * w - nrm * o, e)
                plate('frame', 'stress', p, q, q - nrm * .030, p - nrm * .030, e)
                for k in range(int((f1 - f0) * IN / .019)): t = (k + .5) * .019 / ((f1 - f0) * IN); [rivets.append([*(p + (q - p) * t + nrm * .0055 + tn * d), *nrm, fel(b, 8 + j + (s > 0))]) for d in (-.012, .012)]
        for s in (-1, 1):
            sx = np.array([s, 1, 1]); side = 1 if s > 0 else 3
            for i in (4, 14, 18, 22, 26, 36):
                if cut and i < 10: continue
                p, q = A[i] * sx, B[i] * sx; nrm = p * [1, 1, 0]; nrm = nrm / np.linalg.norm(nrm); tn = np.array([-nrm[1], nrm[0], 0]) * .009; e = fel(b, 4 + (0 if i < 10 else 2 if i > 30 else side)); plate('frame', 'stress', p - tn, q - tn, q - nrm * .016, p - nrm * .016, e); plate('frame', 'stress', p + tn, q + tn, q - nrm * .016, p - nrm * .016, e)
            for k, (i0, i1) in ((0, (0, 10)), (side, (10, 30)), (2, (30, n - 1))):
                if cut and k == 0: continue
                P = np.array([np.stack([A[i] * sx * [1.003, 1.003, 1], B[i] * sx * [1.003, 1.003, 1]]) for i in range(i0, i1 + 1)]); M.grid('skinload', 'stress', P, np.broadcast_to([fel(b, 4 + k) + .5, 1.], P.shape[:2] + (2,)), flip=s > 0)
            i0 = 10 if cut else 0; P = np.array([A[i0:] * sx, A[i0:] * sx * [.90, .92, 1]]); P2 = P + [0, 0, .003]; e = fel(b, side + 4); [M.grid('frame', 'stress', Q, np.broadcast_to([e + .5, 0.], Q.shape[:2] + (2,)), flip=f) for Q, f in ((P, s > 0), (P2, s < 0))]
            arc = 0
            for i in range(i0, n - 1): # rivets round each frame
                p, q = A[i] * sx, A[i + 1] * sx; L = np.linalg.norm(q - p)
                while arc < L: c = p + (q - p) * arc / L; nr = np.array([(q - p)[1], -(q - p)[0], 0]) * -s; nr = nr / (np.linalg.norm(nr) + 1e-9); nr = nr if nr @ (c * [1, 1, 0]) > 0 else -nr; rivets.append([*(c + nr * .0025), *nr, fel(b, 4 + (0 if i < 10 else 2 if i >= 30 else side))]); arc += .022
                arc -= L
# ---------------------------------------------------------------- the tail, on the rib stations of the parts catalogue AN 01-60JE-4, figure 6
TE = 15; T0 = 2 * WB * WE + FB * FE; HR = [0, 3.47, 15, 24.75, 35.25, 46.75, 59, 70.5, 77.1]; HREAR = [4.875, 15, 24.75, 35.25, 46.75, 59, 62.875, 70.5]; VR = [10, 19, 29.5, 40, 50.5, 61.5, 69.4]
def tel(s, b, k): return T0 + ((0, 8, 16)[s] + b) * TE + k
def tpt(s, st, c, u, off=.004):
    """a point of the tail: surface 0 left, 1 right, 2 fin; station in inches; share of the chord; u: upper or lower (fin: right or left)"""
    if s < 2: w = htail(1 if s else -1, st * IN / 1.958); return wing_pt(w, np.array(float(c)), u) + np.array([0, -u * off, 0])
    w = fin((st - 11) / 58.4); ch = w['te'] - w['le']; return np.array([u * (float(thick(c)) * w['t'] * ch - off), w['h'], w['le'] + c * ch])
def tail():
    FS, RS, HG = .20, .60, .64
    for s in (0, 1, 2):
        R = HR if s < 2 else VR; nb = len(R) - 1; xs = np.array([0, .006, 0]) if s == 2 else np.array([.006 if s else -.006, 0, 0]); face = lambda u: np.array([u, 0, 0]) if s == 2 else np.array([0, u, 0]); bay = lambda st: min(nb - 1, max(0, int(np.searchsorted(R, st, 'right')) - 1))
        for b in range(nb):
            y0, y1 = R[b], R[b + 1]; q0 = max(y0, 11) if s == 2 else y0; q1 = min(y1, 76.5 if s < 2 else 68.5)
            for r, c in enumerate((FS, RS)): # spars
                cw = np.array([0, 0, .013 if r == 0 else .010])
                for k, u in ((0, 1), (1, -1)):
                    p, q = tpt(s, q0, c, u), tpt(s, q1, c, u); e = tel(s, b, 2 * r + k); d = -face(u) * .005; plate('tail', 'stress', p - cw, q - cw, q + cw, p + cw, e); plate('tail', 'stress', p - cw + d, q - cw + d, q + cw + d, p + cw + d, e); [plate('tail', 'stress', p + z, q + z, q + z + d, p + z + d, e) for z in (cw, -cw)]
                a, bb, cc, d = tpt(s, q0, c, 1), tpt(s, q1, c, 1), tpt(s, q1, c, -1), tpt(s, q0, c, -1); plate('tail', 'stress', a, bb, cc, d, tel(s, b, 4 + r))
            for u, o in ((1, 0), (-1, 1)): # stringers, skin, rivets along the spars
                for c in ((.30, .40, .50) if s < 2 else (.33, .47)): p, q = tpt(s, q0, c, u), tpt(s, q1, c, u); z = np.array([0, 0, .007]); d = -face(u) * .011; e = tel(s, b, 7 + 2 * o); plate('tail', 'stress', p - z, q - z, q + d, p + d, e); plate('tail', 'stress', p + z, q + z, q + d, p + d, e)
                for k, (c0, c1) in enumerate(((0., FS), (FS, RS + .04))):
                    cs = np.linspace(0, 1, 6) ** 1.7 * FS if k == 0 else np.linspace(c0, c1, 5); P = np.array([[tpt(s, y, c, u, -.0012) for c in cs] for y in (q0, (q0 + q1) / 2, q1)]); M.grid('tailskin', 'stress', P, np.broadcast_to([tel(s, b, 6 + k + 2 * o) + .5, 1.], P.shape[:2] + (2,)), flip=(s * 2 - 1) * u > 0 if s < 2 else u < 0)
                P = np.array([[tpt(s, y, c, u, .0) for c in np.linspace(HG + .02, .995, 6)] for y in (q0, (q0 + q1) / 2, q1)]); M.grid('tailskin', 'stress', P, np.broadcast_to([tel(s, b, 13 + o) + .5, 1.], P.shape[:2] + (2,)), flip=(s * 2 - 1) * u > 0 if s < 2 else u < 0) # fabric
                for r, c in enumerate((FS, RS)):
                    for dz in (-.008, .008):
                        for y in np.arange(q0 + .3, q1, .75): p = tpt(s, y, c, u, -.0018) + [0, 0, dz]; rivets.append([*p, *face(u), tel(s, b, 10 + o)])
            p, q = [(tpt(s, y, HG + .035, 1) + tpt(s, y, HG + .035, -1)) / 2 for y in (q0, q1)]; M.tube('tail', 'stress', [p, q], .013, seg=10); k = ('tail', 'stress'); t = M.parts[k][-1]; M.parts[k][-1] = (t[0], t[1], np.broadcast_to(np.array([tel(s, b, 12) + .5, 0], np.float32), t[2].shape).copy(), t[3], t[4])
        def web(st, c0, c1, k, hole, n=7): # pressed rib: flange, web with a round hole
            e = tel(s, bay(st), k); up = [tpt(s, st, c, 1) for c in np.linspace(c0, c1, n)]; lo = [tpt(s, st, c, -1) for c in np.linspace(c1, c0, n)]; out = np.array(up + lo + up[:1]); mid = out[:-1].mean(0); h = np.linalg.norm(up[n // 2] - lo[n // 2]); d = out - mid; a = np.arctan2(d @ np.abs(face(1)), d[:, 2]); r = hole * h; inn = mid + np.outer(np.sin(a), np.abs(face(1))) * r + np.outer(np.cos(a), [0, 0, 1]) * min(r * 1.5, abs(up[-1][2] - up[0][2]) * .33); P = np.array([out, inn]); [M.grid('tail', 'stress', P, np.broadcast_to([e + .5, 0.], P.shape[:2] + (2,)), flip=f) for f in (0, 1)]
            for L in (up, lo): Q = np.array([L, np.array(L) + xs * 1.4]); [M.grid('tail', 'stress', Q, np.broadcast_to([e + .5, 0.], Q.shape[:2] + (2,)), flip=f) for f in (0, 1)]
            if k < 12:
                for u in (1, -1):
                    for c in np.arange(c0 + .02, c1, .035): rivets.append([*(tpt(s, st, c, u, -.0018) + xs * .7), *face(u), tel(s, bay(st), k + (0 if u > 0 else 2))])
        for st in ([3.47, 15, 24.75, 35.25, 46.75, 70.5, 76.4] if s < 2 else [19, 29.5, 40, 50.5, 61.5, 68.4]): web(st, .02, FS - .01, 6, .26) # nose ribs
        for st in ([3.94, 15, 24.75, 35.25, 46.75, 59, 70.5, 76.4] if s < 2 else [19, 29.5, 40, 50.5, 54.56, 61.5, 68.4]): web(st, FS + .01, RS - .01, 7, .30) # between the spars
        for st in (HREAR if s < 2 else [11.5, 19, 29.5, 40, 50.5, 68.4]): web(st, RS + .005, HG - .005, 7, .20, 4) # behind the rear spar
        for st in (np.arange(6, 76, 5.8) if s < 2 else np.arange(13, 68, 6.2)): web(st, HG + .05, .985, 12, .24) # ribs of the elevator or rudder, spacing (e)
    for h, (s, st) in enumerate(((0, 36), (0, 72), (1, 36), (1, 72), (1, 0.), (2, 13), (2, 36), (2, 60))): # hinges
        p = (tpt(s, max(st, 11.2 if s == 2 else 0), .64, 1) + tpt(s, max(st, 11.2 if s == 2 else 0), .64, -1)) / 2; ax = np.array([0, 1, 0]) if s == 2 else np.array([1, 0, 0]); w = .045 if h == 4 else .018
        for part in ([p - ax * w, p + ax * w], [p, p - [0, 0, .045]]): M.tube('tail', 'stress', part, .012 if part[1][2] == p[2] or h == 4 else .008, seg=10); k = ('tail', 'stress'); t = M.parts[k][-1]; M.parts[k][-1] = (t[0], t[1], np.broadcast_to(np.array([T0 + 22 * TE + h + .5, 0], np.float32), t[2].shape).copy(), t[3], t[4])
def rib(s, b, y):
    """pressed rib: flange round the section and a web with a round hole in every cell"""
    w = min(b, WB - 1); xs = np.array([s, 0, 0]) * .009
    for k, (c0, c1) in enumerate(((.015, .245), (.255, .43), (.43, .605))):
        e = wel(s, w, 6 + k); n = 8; up = [wpt(s, y, c, 1, .010) for c in np.linspace(c0, c1, n)]; lo = [wpt(s, y, c, -1, .010) for c in np.linspace(c1, c0, n)]; out = np.array(up + lo + up[:1]); mid = out[:-1].mean(0); hgt = np.linalg.norm(up[n // 2] - lo[n // 2]); r = min(hgt * .30, (c1 - c0) * 1.0 * (2.6 - 1.4 * y / HALF) * .36); d = out - mid; a = np.arctan2(d[:, 1], d[:, 2]); inn = mid + np.stack([0 * a, np.sin(a) * r, np.cos(a) * r], 1); lip = inn + xs
        P = np.array([out, inn]); [M.grid('frame', 'stress', P, np.broadcast_to([e + .5, 0.], P.shape[:2] + (2,)), flip=f) for f in (0, 1)]; P = np.array([inn, lip]); [M.grid('frame', 'stress', P, np.broadcast_to([e + .5, 0.], P.shape[:2] + (2,)), flip=f) for f in (0, 1)]
        for q in (up, lo): Q = np.array([q, np.array(q) + xs * 1.6]); [M.grid('frame', 'stress', Q, np.broadcast_to([e + .5, 0.], Q.shape[:2] + (2,)), flip=f) for f in (0, 1)]
    for u, o in ((1, 0), (-1, 3)):
        for z in np.arange(.03, .60, .019 / (2.9 - 1.5 * y / HALF)): p = wpt(s, y, z, u, -.0022); rivets.append([p[0] + xs[0] * .8, p[1], p[2], 0, u, 0, wel(s, w, 6 + o + (0 if z < .25 else 1 if z < .43 else 2))])
# ---------------------------------------------------------------- engine mount: manual figure 165, parts catalogue figure 9. Stations of frames and bolts are given; depth and width of the beams are read by eye (e)
MT = T0 + 22 * TE + 8
def mel(kind, s): return MT + kind * 2 + (s > 0)
def stube(part, pts, r, e, seg=10):
    M.tube(part, 'stress', pts, r, seg=seg); t = M.parts[(part, 'stress')]
    for k in range(len(t) - 1, max(-1, len(t) - 2 - 2 * seg), -1):
        if t[k][2].max() < 600: t[k] = (t[k][0], t[k][1], np.broadcast_to(np.array([e + .5, 0], np.float32), t[k][2].shape).copy(), t[k][3], t[k][4])
def beam(a0, a1, b0, b1, w, e, holes=(), rows=True):
    """box beam: upper edge a0 to a1, lower edge b0 to b1, w wide; holes: (place along it, size as a share of the depth)"""
    a0, a1, b0, b1 = (np.asarray(P3([q])[0]) for q in (a0, a1, b0, b1)); x = np.array([w / 2 * IN, 0, 0]); pt = lambda t, v: (a0 + (a1 - a0) * t) * (1 - v) + (b0 + (b1 - b0) * t) * v
    for u, v in ((a0, a1), (b0, b1)): plate('mount', 'stress', u - x * 1.25, v - x * 1.25, v + x * 1.25, u + x * 1.25, e)
    cuts = sorted(holes); ed = [0.] + [(cuts[k][0] + cuts[k + 1][0]) / 2 for k in range(len(cuts) - 1)] + [1.] if cuts else [0., 1.]
    for sd in (-1, 1):
        if not cuts: plate('mount', 'stress', *(pt(t, v) + x * sd for t, v in ((0, 0), (1, 0), (1, 1), (0, 1))), e); continue
        for k, (c, r) in enumerate(cuts): # a panel with a round hole, its edge turned in
            m = pt(c, .5); rad = r * np.linalg.norm(pt(c, 0) - pt(c, 1)); per = [(ed[k] + (ed[k + 1] - ed[k]) * q, 0) for q in np.linspace(0, 1, 9)] + [(ed[k + 1], q) for q in np.linspace(0, 1, 7)[1:]] + [(ed[k + 1] + (ed[k] - ed[k + 1]) * q, 1) for q in np.linspace(0, 1, 9)[1:]] + [(ed[k], 1 - q) for q in np.linspace(0, 1, 7)[1:]]
            O = np.array([pt(*q) for q in per]); d = O - m; n = np.linalg.norm(d, axis=1, keepdims=True); I = m + d / n * rad; P = np.array([O, I, I - x * sd * .35]) + x * sd; [M.grid('mount', 'stress', P, np.broadcast_to([e + .5, 0.], P.shape[:2] + (2,)), flip=f) for f in (0, 1)]
        if rows:
            L = np.linalg.norm(a1 - a0)
            for v in (.05, .95):
                for q in np.arange(.012, L, .022): rivets.append([*(pt(q / L, v) + x * sd * 1.03), sd, 0, 0, e])
def mount():
    tag('Engine mount fitting', 'manual figure 165')
    for s in (-1, 1):
        e = lambda k: mel(k, s)
        beam((3.44, s * 12.2, -11), (48, s * 14, -8.5), (3.44, s * 12.2, -17), (48, s * 14, -17.5), 2.0, e(0), ((.10, .20), (.26, .24), (.42, .28), (.58, .28), (.75, .22), (.90, .18)))
        beam((48, s * 14, -8.5), (74.5, s * 13.4, -21.5), (48, s * 14, -17.5), (74.5, s * 13.4, -28), 2.0, e(1), ((.13, .20), (.38, .28), (.62, .26), (.86, .18)))
        beam((49, s * 14.1, -8.4), (80, s * 15.4, 12), (54.5, s * 14.2, -11), (82, s * 15.4, 8.8), 1.7, e(2), rows=True)
        stube('mount', P3([(64, s * 14.1, .8), (65, s * 13.8, -17)]), .011, e(2)); stube('mount', P3([(71, s * 14.6, 4.5), (66, s * 13.8, -17.6)]), .009, e(2)) # jury brace
        stube('mount', P3([(72.5, s * 13.4, -20.8), (72.5, s * 13.4, -18.6)]), .013, e(1)); a = P3([(72.5, s * 13.4, -17.6)])[0]; ring_ = [a + np.array([0, .024 * np.cos(q), .024 * np.sin(q)]) for q in np.linspace(0, 2 * np.pi, 13)]; stube('mount', ring_, .007, e(1), 6) # hoisting lug
        tag('Rubber bushing of the engine mount, with adapter', 'manual figure 165, catalogue figure 9')
        for fs, wl, k, bl in ((8, -13.5, 3, 9.6), (46, -12.5, 4, 11.0)): # a pair of rubber bushings in steel housings, and the adapter to the crankcase
            for d in (-2.1, 2.1):
                lathe('mount', 'stress', [(0, (wl - 2.4) * IN), (.040, (wl - 2.4) * IN), (.046, (wl - 2.0) * IN), (.046, (wl + 1.6) * IN)], axis='y', at=(s * bl * IN, 0, Zs_(fs + d)), seg=20); t = M.parts[('mount', 'stress')]; q = t[-1]; t[-1] = (q[0], q[1], np.broadcast_to(np.array([e(k) + .5, 0], np.float32), q[2].shape).copy(), q[3], q[4])
                lathe('mount', 'cast', [(.044, (wl + 1.6) * IN), (.040, (wl + 2.1) * IN), (.014, (wl + 2.2) * IN)], axis='y', at=(s * bl * IN, 0, Zs_(fs + d)), seg=20, col=BLACK * 1.4); lathe('mount', 'metal', [(.014, (wl + 2.2) * IN), (.014, (wl + 2.9) * IN), (0, (wl + 2.9) * IN)], axis='y', at=(s * bl * IN, 0, Zs_(fs + d)), seg=6, col=STEEL)
            a, b = P3([(fs - 3.6, s * 6.4, wl + 2.2), (fs + 3.6, s * (bl + .8), wl + 3.1)]); M.box('mount', 'cast', np.minimum(a, b), np.maximum(a, b), col=CAST); a, b = P3([(fs - 3.4, s * bl, wl - 1.8), (fs + 3.4, s * (12.0 if fs < 20 else 13.2), wl + .8)]); M.box('mount', 'cast', np.minimum(a, b), np.maximum(a, b), col=C(.36, .39, .20))
        tag('Firewall fitting', 'catalogue figure 9')
        for fs, bl, wl, k in ((80.75, 15.45, 10.4, 5), (75, 13.4, -24.8, 6)): # forged fittings and the four bolts at the firewall
            a, b = P3([(fs - 2.6, s * bl - 1.3, wl - 1.9), (fs - .2, s * bl + 1.3, wl + 1.9)]); M.box('mount', 'cast', np.minimum(a, b), np.maximum(a, b), col=C(.40, .42, .40)); a, b = P3([(fs + .1, s * bl - 1.4, wl - 2.1), (fs + 3.4, s * bl + 1.4, wl + 2.1)]); M.box('mount', 'cast', np.minimum(a, b), np.maximum(a, b), col=C(.33, .36, .18)); stube('mount', P3([(fs - 3.7, s * bl, wl), (fs + 4.4, s * bl, wl)]), .0095, e(k), 8); [stube('mount', P3([(fs + q, s * bl, wl), (fs + q + d, s * bl, wl)]), .017, e(k), 6) for q, d in ((-3.6, .55), (3.5, .6))]
    for fs, lean, top, low, w, k in ((3.44, 0, -13, -23.6, 12.2, 0), (48, 5.5, -13, -27.5, 14, 0)): # the two cross frames: an arch under the engine; the rear one is canted
        n = 17; an = np.linspace(-np.pi / 2, np.pi / 2, n); rows = []
        for r in (1., .84): rows.append([(fs + lean * np.cos(q) ** 2, w * r * np.sign(np.sin(q)) * abs(np.sin(q)) ** .7, top + (low - top) * r * np.cos(q) ** .8) for q in an])
        O, I = (P3(r) for r in rows); z = np.array([0, 0, .028]); el = np.array([[mel(k, -1 if i < n // 2 else 1) + .5, 0.] for i in range(n)])
        for P in (np.array([O, I]), np.array([O - z, O + z]), np.array([I - z * .6, I + z * .6])): [M.grid('mount', 'stress', P, np.broadcast_to(el, (2, n, 2)), flip=f) for f in (0, 1)]
# ---------------------------------------------------------------- control cables: data/p51d_cables.json (manual figures 104, 108, 109, 111, 112). Vertex: UV.x cable, UV.y metres along it; COLOR.r place of the turnbuckle / 12 m, g length / 12 m, b which way it runs
def cable(k, pts, way=1., tb=.45, inches=True):
    P = smooth(P3(pts) if inches else np.asarray(pts, float), 7); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(4, int(d[-1] / .02)); u = np.linspace(0, d[-1], n); Q = np.stack([np.interp(u, d, P[:, i]) for i in range(3)], 1); M.tube('cables', 'cable', Q, .0016, seg=6, col=np.array([tb * d[-1] / 12, d[-1] / 12, .5 + .5 * way, 1]), cap=False); t = M.parts[('cables', 'cable')]; q = t[-1]; t[-1] = (q[0], q[1], np.stack([np.full(len(q[2]), k + .5), q[2][:, 1]], 1).astype(np.float32), q[3], q[4])
    R = P3(pts) if inches else np.asarray(pts, float)
    for i in range(1, len(R) - 1): # a pulley at every bend
        a, b = R[i - 1] - R[i], R[i + 1] - R[i]; a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); m = a + b; ax = np.cross(a, b)
        if np.linalg.norm(m) < .02: continue
        tag('Cable pulley, AN210', 'manual figures 104 to 112'); r = .038 if k < 8 else .019; ax = ax / np.linalg.norm(ax); c = R[i] + m / np.linalg.norm(m) * (r + .001); M.tube('gear_', 'metal', [c - ax * .006, c - ax * .003, c + ax * .003, c + ax * .006], [r, r * .90, r * .90, r], seg=18, col=C(.42, .30, .18)); M.tube('gear_', 'metal', [c - ax * .016, c + ax * .016], .006, seg=8, col=STEEL)
def cables():
    J = json.load(open(HERE + '/../../data/p51d_cables.json')); side = lambda n, s: [(f, b * s, w) for f, b, w in J[n]]
    for i, s in enumerate((-1, 1)):
        cable(i, side('elevUp', s), 1, .40 + .03 * i); cable(2 + i, side('elevDown', s), 1, .44 + .03 * i); cable(4 + i, side('rudder', s), 1, .52)
        cable(4 + i, [(104, s * 7, -9), (92, s * 9, -11), (90, 0, -11)], -1, .4) # balance cable, forward of the pedals
        for o, w in ((.632, 1), (.648, -1)): cable(6 + i, [wpt(s, y * IN, .64, 1, .05) * [1, 1, 0] + [0, -.012 * w, wing(s, y * IN / HALF)['le'] + o * (wing(s, y * IN / HALF)['te'] - wing(s, y * IN / HALF)['le'])] for y in (6, 60, 125, 166)], w, .5 + .04 * w, False)
    for o, w in ((-.45, 1), (.45, -1)):
        cable(8, [(f, b + o, h + o * .5) for f, b, h in J['trimE']] + [(300, o * 2, 13.2)], w, .5 + .03 * w); cable(8, [(300, o * 2, 13.2), (301.5, 22.5 * np.sign(o), 13.4)], w, .5)
        cable(9, [(f, b + o, h) for f, b, h in J['trimR']], w, .46 + .03 * w)
        cable(10, [wpt(-1, y * IN, .66, 1, .05) * [1, 1, 0] + [0, o * .02, wing(-1, y * IN / HALF)['le'] + .665 * (wing(-1, y * IN / HALF)['te'] - wing(-1, y * IN / HALF)['le'])] for y in (6, 70, 140)], w, .5 + .05 * w, False)
    tag('Trim tab drum and screw', 'manual figures 109 and 112')
    for s in (-1, 1): p, q = P3([(301.5, s * 22.0, 13.4), (301.5, s * 23.0, 13.4)]); M.tube('gear_', 'metal', [p, q], .022, seg=16, col=BRASS); M.tube('gear_', 'metal', P3([(301.5, s * 22.5, 13.4), (315, s * 22.5, 13.4)]), .004, seg=8, col=STEEL) # drums and screws of the elevator tabs
    M.tube('gear_', 'metal', P3([(306, -1.2, 36), (306, -.3, 36)]), .022, seg=16, col=BRASS); M.tube('gear_', 'metal', P3([(306, -.8, 36), (324, -.8, 36)]), .004, seg=8, col=STEEL)
    M.tube('gear_', 'metal', P3([(115, -13, -5), (115, -11, -5)]), .030, seg=18, col=BRASS); M.tube('gear_', 'metal', P3([(114, -12.6, -7), (114, -12.6, -6)]), .026, seg=18, col=BRASS)
    # cranks, about their own pivots (moved by the game)
    def crank(part, arms, ax, w):
        tag({'ecrank': 'Elevator bellcrank', 'ehorn': 'Elevator horn', 'rcrank': 'Rudder bellcrank'}[part], 'manual figures 108 and 111')
        M.tube(part, 'metal', [-np.array(ax) * w, np.array(ax) * w], .013, seg=12, col=STEEL)
        for a, r in arms: M.tube(part, 'metal', [np.zeros(3) + np.array(ax) * r, np.array(a) * IN + np.array(ax) * r], [.012, .008], seg=8, col=C(.60, .62, .60))
    X, Y = np.array([1., 0, 0]), np.array([0, 1., 0]); d = P3([(147, 0, -22.75), (308, 0, 12.25), (296, 0, 1.5), (126, 0, -19)]); rig['cranks'] = dict(ecrank=d[0].tolist(), ehorn=d[1].tolist(), rcrank=d[2].tolist(), stickroot=d[3].tolist())
    crank('ecrank', [((0, 3.25, 0), .066), ((0, 3.25, 0), -.066), ((0, -3.25, 0), .036), ((0, -3.25, 0), -.036), ((0, 3.4, 0), 0)], X, .10); crank('ehorn', [((0, 3.75, 0), .036), ((0, 3.75, 0), -.036), ((0, -3.75, 0), .023), ((0, -3.75, 0), -.023)], X, .09); crank('rcrank', [((3, 0, 0), 0), ((-3, 0, 0), 0), ((-1.4, 0, 3), .02)], Y, .05)
    tag('Push-pull rod', 'manual figures 108 and 111')
    M.tube('erod', 'metal', P3([(126, 0, -19.35), (147, 0, -19.35)]), .012, seg=10, col=C(.62, .64, .62)); M.tube('rrod', 'metal', P3([(299, -1.4, 2.3), (324, -1.4, 3.4)]), .010, seg=10, col=C(.62, .64, .62))
# ---------------------------------------------------------------- undercarriage: the same shapes as outside, coloured by stress; the game lays them over the moving parts
from p51_shape import undercarriage, lean, PIVZ
GE = MT + 14
class Loaded:
    def paint(s, part, el, n0):
        t = M.parts.get((part, 'stress'), [])
        for k in range(n0, len(t)): q = t[k]; t[k] = (q[0], q[1], np.broadcast_to(np.array([GE + el + .5, 0], np.float32), q[2].shape).copy(), q[3], q[4])
    def tube(s, part, mat, el, pts, r, seg=12):
        if el is None: return
        p = 'ug_' + part; n = len(M.parts.get((p, 'stress'), [])); M.tube(p, 'stress', pts, r, seg=seg); s.paint(p, el, n)
    def lathe(s, part, mat, el, prof, axis, at, seg=24):
        if el is None:
            tag('Tail wheel' + (', tyre' if mat == 'tyre' else '') if part == 'legT' else 'Main wheel, 27 in' + (', tyre' if mat == 'tyre' else ''), 'catalogue figures 15 and 19')
            if mat in ('tyre', 'hub'): lathe('ug_' + part, 'cast', prof, axis=axis, at=at, seg=seg, col=BLACK * 1.6 if mat == 'tyre' else C(.55, .57, .56))
            return
        p = 'ug_' + part; n = len(M.parts.get((p, 'stress'), [])); lathe(p, 'stress', prof, axis=axis, at=at, seg=seg); s.paint(p, el, n)
    def quad(s, *a, **k): pass
def castings():
    """the magnesium casting that carries the pivot shaft, bolted to the front spar and both skins"""
    for s in (-1, 1):
        x, y = s * 1.773, Y0 + 1.80 * np.tan(5 * np.pi / 180) - .06; e = GE + (6 if s > 0 else 0) + 4; w = wing(s, abs(x) / HALF); z1 = w['le'] + .25 * (w['te'] - w['le']); up, lo = (wing_pt(wing(s, (abs(x) + d) / HALF), np.array(.12), u)[1] for d, u in ((0, 1), (0, -1)))
        for d in (-.075, .075):
            c = np.array([x, y, 0]); an = np.linspace(0, 2 * np.pi, 25); z = PIVZ + .10 + d; O = np.array([[x + np.clip(1.5 * np.cos(a), -1, 1) * .13, (up + lo) / 2 + np.clip(1.5 * np.sin(a), -1, 1) * (up - lo) / 2 * .96, z] for a in an]); I = np.array([[x + .070 * np.cos(a), y + .070 * np.sin(a), z] for a in an])
            for P in (np.array([O, I]), np.array([O - [0, 0, .010], O + [0, 0, .010]])): [M.grid('ug_cast', 'stress', P, np.broadcast_to([e + .5, 0.], P.shape[:2] + (2,)), flip=f) for f in (0, 1)]
        for a in (-.12, -.06, .06, .12): plate('ug_cast', 'stress', (x + a, lo + .01, PIVZ + .01), (x + a, up - .01, PIVZ + .01), (x + a, up - .01, z1), (x + a, lo + .01, z1), e)
        for yy in np.linspace(lo + .02, up - .02, 4):
            for a in (-.10, .10): stube('ug_cast', [(x + a, yy, z1 - .02), (x + a, yy, z1 + .02)], .008, e - 0, 6)
# ---------------------------------------------------------------- carburettor air: mouth from drawing 102-00009, duct behind it from the manual, figures 165 and 241 (e)
AIR = 11
def airduct():
    import p51_lines as pl
    cs, L = pl.MOUTH[-1]; h = np.array([(b, pl.thrust(cs) - d) for b, d in L]); loop = np.r_[h, h[-2:0:-1] * [-1, 1]]; ang = np.arange(len(loop)); m = np.array([0, loop[:, 1].mean()]); q = loop - m; box_ = lambda w, t: np.stack([np.clip(1.6 * q[:, 0] / 7.55, -1, 1) * w, np.clip(1.5 * q[:, 1] / abs(q[:, 1]).max(), -1, 1) * t], 1); rows = []
    for fs, k, w, t, wl, up in ((-3, 0, 0, 0, m[1], 0), (0, .25, 7.4, 2.3, m[1] - .8, 0), (4, .6, 7.2, 2.4, m[1] - 1.8, 0), (9, 1, 6.8, 2.5, -20.8, 0), (20, 1, 6.2, 2.5, -21.6, 0), (34, 1, 5.4, 2.5, -22.2, 0), (46, 1, 4.6, 2.6, -22.8, 0), (52, 1, 4.2, 2.8, -23.0, .25), (56, 1, 4.0, 3.2, -22.6, .65), (58.6, 1, 3.8, 3.6, -21.2, 1.0), (58.8, 1, 3.7, 3.6, -19.6, 1.0)):
        s_ = q * (1 - k) + (box_(w, t) if k else 0) * k; a = up * np.pi / 2; rows.append([(fs - p[1] * np.sin(a), p[0], wl + p[1] * np.cos(a)) for p in s_])
    P = np.array([P3(r) for r in rows]); P = np.concatenate([P, P[:, :1]], 1); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P.mean(1), axis=0), axis=1))]
    f = np.linspace(0, len(d) - 1, 46); i = np.minimum(f.astype(int), len(d) - 2); w = (f - i)[:, None, None]; Q = P[i] * (1 - w) + P[i + 1] * w; v = np.interp(f, np.arange(len(d)), d); [M.grid('airduct', 'flow', Q, np.stack(np.broadcast_arrays(AIR + .5, v[:, None], ), -1) * np.ones(Q.shape[:2] + (1,)), flip=b) for b in (0, 1)]
    tag('Carburettor air duct joint', 'manual figure 165')
    for r in (3, 5, 7): O = P[r]; M.tube('airduct', 'cast', O + (O - O.mean(0)) * .02, .006, seg=6, col=C(.45, .47, .42)) # joints
    tag('Carburettor air filter', 'manual figure 164')
    for s in (-1, 1): # filters on both sides behind the perforated panels, and their doors
        for fs in (8, 11, 14, 17): a, b = P3([(fs, s * 7.2, -23.2), (fs + 2.4, s * 10.2, -18.4)]); M.box('airduct', 'cast', np.minimum(a, b), np.maximum(a, b), col=C(.50, .40, .20))
        for fs in np.arange(7.6, 20.5, .8): M.tube('airduct', 'metal', P3([(fs, s * 10.4, -23.2), (fs, s * 10.4, -18.4)]), .0022, seg=5, col=STEEL)
    tag('Ram air gate', 'manual figure 241')
    M.tube('airduct', 'metal', P3([(2, -7.6, -19.6), (2, 7.6, -19.6)]), .006, seg=8, col=STEEL); a, b = P3([(2.0, -7, -20.6), (7.5, 7, -20.4)]); M.box('airduct', 'metal', np.minimum(a, b), np.maximum(a, b), col=C(.60, .62, .60)) # ram air gate, open
    tag('Carburettor air control rod', 'manual figure 241')
    M.tube('airduct', 'metal', P3([(4, -7.9, -19.8), (30, -8.6, -19.5), (62, -12, -22), (84, -13, -20)]), .0045, seg=6, col=C(.62, .64, .62)) # rod to the cockpit lever
# ---------------------------------------------------------------- the radiator's air: duct frames from drawings 102-00007 and -00008, and lines that show the flow
COOLAIR, WARMAIR = 12, 13
def cooling():
    import p51_lines as pl
    loop = lambda r_: np.array([P3([q])[0] for q in pl.box_loop(*r_)]); part = lambda r_, x, y: P3([(r_[0], x * (r_[1] * (1 - y) + r_[2] * y) * .8, -(r_[3] + (r_[4] - r_[3]) * (.12 + .76 * y)))])[0]
    for L, nm in ((pl.DUCT, 'Radiator duct, front'), (pl.DUCT_COOL, 'Coolant radiator duct'), (pl.DUCT_OIL, 'Oil cooler duct')):
        tag(nm, 'drawings 102-00007 and 102-00008'); Q = [loop(r_) for r_ in L]
        for q in Q: M.tube('coolduct', 'cast', np.concatenate([q, q[:1]]), .0055, seg=6, col=C(.62, .66, .60), cap=False)
        for k in range(0, 24, 3): M.tube('coolduct', 'cast', [q[k] for q in Q], .0035, seg=5, col=C(.62, .66, .60), cap=False)
    def stream(circ, pts):
        n0 = {k: len(v) for k, v in M.parts.items()}; M.tube('coolduct', 'flow', smooth(np.array(pts), 4), .0075, seg=6, cap=False); key = ('coolduct', 'flow'); M.parts[key][n0.get(key, 0):] = [(p, n, np.stack([np.full(len(u), circ + .5), u[:, 1]], 1).astype(np.float32), i, c) for p, n, u, i, c in M.parts[key][n0.get(key, 0):]]
    F, CO, OI = pl.DUCT, pl.DUCT_COOL, pl.DUCT_OIL
    for x in (-.9, -.45, 0, .45, .9):
        for y in (.1, .5, .9):
            yy = y * .52; front = [part(r_, x, yy) for r_ in F[:-1]]; stream(COOLAIR, front + [part(r_, x, y) for r_ in CO if r_[0] <= 185]); stream(WARMAIR, [part(r_, x, y) for r_ in CO if r_[0] >= 200])
        for y in (.25, .75): stream(COOLAIR, [part(r_, x, .62 + .34 * y) for r_ in F[:-1]] + [part(OI[0], x, y)]); stream(WARMAIR, [part(r_, x, y) for r_ in OI[1:]])
if __name__ == '__main__':
    cooling()
    undercarriage(Loaded(), {}); lean(M, None, 'ug_'); castings(); airduct(); M.parts = {k: v for k, v in M.parts.items() if v}
    engine(); pipes(); electrics(); frame(); tail(); mount(); cables(); M.save(RAW + 'inside.bin'); R = np.array(rivets, np.float32); open(HERE + '/../../game/models/inside_rivets.bin', 'wb').write(R.tobytes()); print(len(R), 'rivets')
    rig.update(elev=[0, 13.5 * IN, Zs_(307.5)], rud=[0, .28, Zs_(326.5)], cranky=CRANKY, propy=PROPY, rod=ROD, throw=THROW, bore=BORE, cylz=CYLZ, gearz=Zs_(1.0), deck=ROD + THROW + .086, crown=.056, elements=2 * WB * WE + FB * FE + 22 * TE + 37); rig['names'] = NAMES; json.dump(rig, open(HERE + '/../../game/models/inside_rig.json', 'w'))
