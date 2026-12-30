"""The pilot seen from outside: a body of soft shapes (signed distances, joined smoothly), dressed as in late 1944:
helmet, goggles, oxygen mask and hose, scarf, jacket, life vest, harness, trousers, gloves and boots.
Coordinates are those of the cockpit: right, up, back, in metres. Hands lie on stick and throttle, feet on the pedals."""
import numpy as np
from skimage.measure import marching_cubes
V = lambda *a: np.array(a, float)
def ell(P, c, r): q = (P - V(*c)) / V(*r); k = np.linalg.norm(q, axis=-1); g = np.linalg.norm(q / V(*r), axis=-1); return k * (k - 1) / np.maximum(g, 1e-9)
def cone(P, a, b, ra, rb, folds=0., n=6.):
    a, b = V(*a), V(*b); d = b - a; h = np.clip(((P - a) @ d) / (d @ d), 0, 1); w = np.linalg.norm(P - a - h[..., None] * d, axis=-1) - (ra + (rb - ra) * h)
    if folds: s = V(.6, .5, .62); w -= folds * np.sin(h * n * 2 * np.pi + (P @ s) * 38) * (.35 + .65 * np.abs(2 * h - 1))  # cloth gathers at the joints
    return w
def join(*d, k=.04):
    o = d[0]
    for e in d[1:]: h = np.clip(.5 + .5 * (e - o) / k, 0, 1); o = e * (1 - h) + o * h - k * h * (1 - h)
    return o
def cut(a, b, k=.008): h = np.clip(.5 - .5 * (a + b) / k, 0, 1); return a * (1 - h) - b * h + k * h * (1 - h)
def solid(M, part, mat, f, lo, hi, cell):
    ax = [np.arange(l, h + cell, cell) for l, h in zip(lo, hi)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = f(G)
    v, t, _, _ = marching_cubes(D, 0., spacing=(cell,) * 3); v = v + V(*lo); e = 1.5e-3; n = np.stack([f(v + e * a) - f(v - e * a) for a in np.eye(3)], -1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    c = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); back = (c * n[t[:, 0]]).sum(1) < 0; t = t.copy(); t[back] = t[back][:, ::-1]  # the same winding as the other models
    M.add(part, mat, v, n, v[:, :2] * 3, t.ravel().tolist())
SH, EL, HA = {1: (.180, .655, .620), -1: (-.180, .655, .615)}, {1: (.258, .365, .545), -1: (-.278, .385, .500)}, {1: (.052, .160, .292), -1: (-.312, .415, .205)}
HI, KN, AN = (lambda s: (s * .092, .050, .640)), (lambda s: (s * .158, .172, .200)), (lambda s: (s * .146, -.165, -.055))
def torso(P): return join(ell(P, (0, .06, .640), (.170, .115, .130)), ell(P, (0, .26, .640), (.158, .185, .118)), ell(P, (0, .50, .635), (.182, .205, .125)), *[cone(P, (0, .745, .600), SH[s], .062, .072) for s in (1, -1)], k=.07)
def jacket(P): return join(torso(P), *[cone(P, SH[s], EL[s], .066, .052, .0035, 2.2) for s in (1, -1)], *[cone(P, EL[s], tuple(V(*EL[s]) * .22 + V(*HA[s]) * .78), .053, .040, .003, 2.6) for s in (1, -1)], k=.035)
def trousers(P): return join(ell(P, (0, .045, .640), (.176, .110, .136)), *[cone(P, HI(s), KN(s), .088, .068, .004, 2.) for s in (1, -1)], *[cone(P, KN(s), AN(s), .066, .046, .004, 3.) for s in (1, -1)], k=.045)
def boot(s): return lambda P: join(cone(P, tuple(V(*KN(s)) * .30 + V(*AN(s)) * .70), AN(s), .055, .046), cone(P, (s * .146, -.190, -.035), (s * .146, -.205, -.075), .042, .040), cone(P, (s * .146, -.190, -.085), (s * .148, -.130, -.185), .042, .034), k=.03)
def glove(s):
    w = V(*HA[s])
    if s > 0: a, b, side = V(.002, .150, .268), V(.0, .080, .250), -1  # round the grip of the stick
    else: a, b, side = V(-.330, .440, .165), V(-.262, .440, .165), -1  # over the throttle
    d = b - a; f = [a + d * (k + .5) / 4 for k in range(4)]; u = V(0, 0, -1) if s > 0 else V(0, .4, -.9)
    def g(P):
        palm = join(cone(P, tuple(w), tuple((a + b) / 2 + V(.030, .012, .018) if s > 0 else (a + b) / 2 + V(0, .012, .028)), .030, .034), cone(P, tuple(V(*EL[s]) * .24 + V(*HA[s]) * .76), tuple(w), .043, .033), k=.03)
        fi = [cone(P, tuple(q + (V(.028, 0, -.004) if s > 0 else V(0, .020, .012))), tuple(q + (V(.004, 0, -.030) if s > 0 else V(0, .012, -.024))), .0115, .0105) for q in f] + [cone(P, tuple(q + (V(.004, 0, -.030) if s > 0 else V(0, .012, -.024))), tuple(q + (V(-.024, -.002, -.010) if s > 0 else V(0, -.014, -.018))), .0105, .0095) for q in f]
        return join(palm, *fi, k=.012)
    return g
HC = (0, .915, .525)
def skull(P): return ell(P, HC, (.084, .118, .104))
def face(P): return join(ell(P, (0, .885, .505), (.069, .105, .088)), ell(P, (0, .810, .468), (.036, .030, .034)), cone(P, (0, .905, .420), (0, .876, .405), .010, .014), k=.03)
def helmet(P):
    h = cut(join(ell(P, HC, (.092, .125, .112)), ell(P, (0, .845, .545), (.074, .080, .080)), k=.04), ell(P, (0, .872, .405), (.064, .083, .098)), .010); seams = np.minimum(np.abs(P[..., 0]), np.abs(P[..., 2] - .525 - .02)); return join(h - .0016 * np.exp(-(seams / .003) ** 2), *[ell(P, (s * .089, .893, .528), (.021, .040, .036)) for s in (1, -1)], k=.012)
def build(M):
    lo, hi = (-.42, -.26, -.24), (.32, .74, .82)
    solid(M, 'pilot', 'jacket', jacket, (-.40, .0, .16), (.34, .86, .80), .0165); solid(M, 'pilot', 'cloth', trousers, (-.27, -.24, -.12), (.27, .17, .80), .018)
    for s in (1, -1): solid(M, 'pilot', 'leather', boot(s), (s * .146 - .075, -.26, -.24), (s * .146 + .075, .02, .06), .013); solid(M, 'pilot', 'leather', glove(s), *(((-.05, .04, .20), (.14, .24, .40)) if s > 0 else ((-.38, .34, .12), (-.22, .50, .32))), .0082)
    solid(M, 'pilot', 'skin', lambda P: cone(P, (0, .73, .590), (0, .86, .540), .056, .054), (-.08, .66, .44), (.08, .92, .67), .010)
    solid(M, 'pilot', 'scarf', lambda P: np.abs(cone(P, (0, .750, .588), (0, .815, .566), .066, .060) + .006 + .003 * np.sin(np.arctan2(P[..., 0], P[..., 2] - .58) * 9 + P[..., 1] * 60)) - .008 + np.maximum(0, np.abs(P[..., 1] - .782) - .040), (-.10, .69, .46), (.10, .86, .70), .0095)
    # life vest: two lobes and a collar, laid on the chest
    chest = lambda P: torso(P) - .012; solid(M, 'pilot', 'vest', lambda P: cut(join(*[cone(P, (s * .074, .690, .520), (s * .078, .370, .512), .054, .062) for s in (1, -1)], *[cone(P, (s * .074, .700, .525), (s * .082, .785, .625), .050, .042) for s in (1, -1)], cone(P, (-.082, .785, .640), (.082, .785, .640), .038, .038), k=.03), -(chest(P) - .022), .02), (-.16, .28, .42), (.16, .85, .74), .0135)
    def surf(x, y): z = np.linspace(.36, .66, 400); P = np.stack([np.full(400, x), np.full(400, y), z], -1); d = np.minimum(torso(P) - .036, jacket(P)); return z[np.argmax(d < 0)] if (d < 0).any() else .62
    for s in (1, -1): # parachute harness over the vest
        p = [(s * .108, .735, .600), (s * .112, .710, .555)] + [(s * (.112 - .02 * k), .67 - .37 * k, surf(s * (.112 - .02 * k), .67 - .37 * k) - .009) for k in np.linspace(0, 1, 9)] + [(s * .105, .20, .505), (s * .125, .10, .485)]; p = np.array(p); w = V(.021, 0, 0)
        for fl in (False, True): M.grid('pilot', 'web', np.array([p - w, p + w]), np.zeros((2, len(p), 2)), flip=fl)
    c = surf(0, .50) - .012; M.box('pilot', 'steel', (-.030, .485, c - .004), (.030, .525, c + .004)); q = np.array([(x, .505, surf(x, .505) - .010) for x in np.linspace(-.105, .105, 11)]); w = V(0, .019, 0); [M.grid('pilot', 'web', np.array([q - w, q + w]), np.zeros((2, 11, 2)), flip=fl) for fl in (False, True)]
    # head: turns by itself
    solid(M, 'head', 'skin', face, (-.09, .76, .37), (.09, 1.0, .62), .0095); solid(M, 'head', 'leather', helmet, (-.13, .74, .37), (.13, 1.07, .67), .0085)
    solid(M, 'head', 'dark', lambda P: cut(join(*[ell(P, (s * .034, .915, .428), (.041, .035, .021)) for s in (1, -1)], k=.012), skull(P) + .004), (-.09, .87, .39), (.09, .96, .46), .0068); [solid(M, 'head', 'lens', (lambda s: lambda P: ell(P, (s * .035, .915, .4165), (.031, .026, .0135)))(s), (s * .035 - .036, .885, .398), (s * .035 + .036, .945, .434), .0068) for s in (1, -1)]
    a = np.linspace(-.42, 2 * np.pi + .42 - 2 * np.pi, 2); t = np.linspace(-np.pi / 2 + .42, 3 * np.pi / 2 - .42, 40); M.tube('head', 'dark', [(.0965 * np.cos(x), .918 + .012 * np.sin(x), .525 + .1165 * np.sin(x)) for x in t], .0062, 6)
    solid(M, 'head', 'mask', lambda P: join(ell(P, (0, .858, .420), (.040, .046, .036)), ell(P, (0, .838, .398), (.027, .030, .026)), k=.02), (-.06, .79, .36), (.06, .92, .47), .0068); [M.tube('head', 'mask', [(s * .034, .862, .412), (s * .068, .872, .440), (s * .092, .885, .492)], .0045, 6) for s in (1, -1)]
    k = np.linspace(0, 1, 60); H = np.array([(0, .815, .392), (.004, .770, .378), (.034, .710, .400), (.090, .630, .420), (.145, .540, .430), (.200, .430, .420)]); m = np.linspace(0, 5, 60); H = np.stack([np.interp(m, range(6), H[:, i]) for i in range(3)], -1)
    for _ in range(12): H[1:-1] = (H[:-2] + 2 * H[1:-1] + H[2:]) / 4
    M.tube('pilot', 'mask', H, .0155 + .0022 * np.sin(np.arange(60) * np.pi * .9), 9)
