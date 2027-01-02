"""The office: instrument panel with working dials, gunsight, controls and structure."""
import os, sys, json, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from meshlib import Mesh; from p51_shape import fus_x as _s, WIN, HOOD, CKP
def _skin(z, y): return _s(z + CKP[2], y + CKP[1])
def fus_x(z, y): return max(_skin(z, y), .402 - .30 * max(0., y - .36)) if y > .36 else _skin(z, y) # the sill stays wide where the outer skin curves in
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game'); PZ, PY, TILT = -.10, .505, 10 * np.pi / 180  # panel centre and lean
PW, PH, K = .74, .44, 2700; SW, SH = 2048, 2048
def font(n, b=True):
    for q in (('LiberationSansNarrow-Bold.ttf', 'LiberationSans-Bold.ttf', 'DejaVuSans-Bold.ttf') if b else ('LiberationSans-Regular.ttf', 'DejaVuSans.ttf')):
        try: return ImageFont.truetype(q, n)
        except OSError: pass
INK, DIM, YEL, RED, GRN = (232, 230, 210), (170, 168, 150), (240, 190, 30), (205, 40, 28), (70, 150, 70)
im = Image.new('RGB', (SW, SH), (30, 31, 30)); d = ImageDraw.Draw(im); hz = np.zeros((SH, SW), np.float32)
rng = np.random.default_rng(4); GA = {}
def P(x, y): return ((x + PW / 2) * K, (PH / 2 - y) * K)
def screw(x, y, r=.0032): c = P(x, y); q = r * K; d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], (74, 75, 72)); d.line([c[0] - q * .7, c[1] - q * .4, c[0] + q * .7, c[1] + q * .4], (18, 18, 18), 2)
def dial(n, x, y, r, a0, a1, v0, v1, major, minor, lab=lambda v: f'{v:g}', name='', unit='', arcs=(), fs=.30, tr=.66):
    """angles in degrees clockwise from the top"""
    c = P(x, y); R = r * K; d.ellipse([c[0] - R * 1.13, c[1] - R * 1.13, c[0] + R * 1.13, c[1] + R * 1.13], (14, 14, 14)); d.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], (9, 10, 10)); cv = lambda v: np.radians(a0 + (v - v0) / (v1 - v0) * (a1 - a0)); pt = lambda a, q: (c[0] + np.sin(a) * R * q, c[1] - np.cos(a) * R * q)
    for lo, hi, col in arcs: t = np.linspace(cv(lo), cv(hi), 40); d.line([pt(a, .955) for a in t], col, max(3, int(R * .055)))
    for v in np.arange(v0, v1 + minor * .01, minor): a = cv(v); d.line([pt(a, .97), pt(a, .86)], INK, max(2, int(R * .018)))
    f = font(int(R * fs))
    for v in np.arange(v0, v1 + major * .01, major):
        a = cv(v); d.line([pt(a, .97), pt(a, .80)], INK, max(3, int(R * .036))); t = lab(v)
        if t and not (abs(a1 - a0) >= 359 and v >= v1 - 1e-6): q = pt(a, tr); d.text(q, t, INK, f, anchor='mm')
    g = font(int(R * .165)); 
    if name: d.text((c[0], c[1] + R * .36), name, DIM, g, anchor='mm')
    if unit: d.text((c[0], c[1] - R * .34), unit, DIM, g, anchor='mm')
    GA[n] = dict(x=x, y=y, r=r, a0=a0, a1=a1, v0=v0, v1=v1)
    for k in range(3): a = np.radians(60 + 120 * k); 
    for k in range(4): a = np.radians(45 + 90 * k); screw(x + np.sin(a) * r * 1.24, y + np.cos(a) * r * 1.24, .0026)
dial('ias', -.150, .100, .0415, 0, 322, 0, 700, 100, 20, lambda v: f'{v:.0f}' if v else '0', 'AIRSPEED', 'M.P.H.', [(505, 512, RED)]); dial('alt', -.150, .000, .0415, 0, 360, 0, 10, 1, .2, name='ALTITUDE', unit='FEET', fs=.34); dial('turn', -.045, -.002, .0415, -26, 26, -1, 1, 1, 2, lambda v: '', '', ''); dial('vsi', .060, -.002, .0415, -90 - 172, -90 + 172, -6, 6, 2, .5, lambda v: f'{abs(v):g}', 'CLIMB', '1000 FT/MIN')
dial('map', .238, .100, .0415, -155, 155, 10, 75, 10, 1, lambda v: f'{v:g}', 'MANIFOLD', 'IN. HG', [(26, 36, GRN), (36, 46, GRN), (60.5, 61.5, RED), (66.5, 67.5, RED)]); dial('rpm', .238, .000, .0415, -150, 150, 0, 4500, 500, 100, lambda v: f'{v / 100:.0f}', 'R.P.M.', 'HUNDREDS', [(1600, 2700, GRN), (2990, 3030, RED)]); dial('coolant', .155, .112, .0290, -130, 130, -70, 150, 50, 10, lambda v: f'{v + 20:.0f}' if False else f'{v:.0f}', 'COOLANT', '°C', [(100, 110, GRN), (119, 123, RED)], fs=.27)
dial('carb', .155, .042, .0270, -130, 130, -70, 150, 70, 10, lambda v: f'{v:.0f}', 'CARB', '°C', fs=.27); dial('clock', -.245, .110, .0300, 0, 360, 0, 12, 1, .2, lambda v: f'{int(v) or 12}', '', '', fs=.30); dial('gmeter', -.245, .036, .0290, -150, 190, -5, 12, 2, 1, lambda v: f'{v:g}', 'ACCEL', 'G', [(7.8, 8.2, RED), (-4.2, -3.8, RED)], fs=.27); dial('suction', -.245, -.038, .0270, -120, 120, 0, 10, 2, 1, lambda v: f'{v:g}', 'SUCTION', '', [(4.8, 5.2, GRN)], fs=.27)
dial('fuel', -.150, -.098, .0300, -120, 120, 0, 92, 20, 10, lambda v: f'{v:.0f}', 'FUEL', 'GAL', fs=.27); dial('oxy', .300, -.098, .0290, -120, 120, 0, 500, 100, 50, lambda v: f'{v:.0f}' if v % 200 == 0 else '', 'OXYGEN', '', fs=.25)
# engine unit: three small scales in one case
c = P(.155, -.080); R = .040 * K; d.ellipse([c[0] - R * 1.13, c[1] - R * 1.13, c[0] + R * 1.13, c[1] + R * 1.13], (14, 14, 14)); d.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], (9, 10, 10))
def sub(n, x, y, r, a0, a1, v0, v1, maj, name, arcs): 
    c = P(x, y); R = r * K; cv = lambda v: np.radians(a0 + (v - v0) / (v1 - v0) * (a1 - a0)); pt = lambda a, q: (c[0] + np.sin(a) * R * q, c[1] - np.cos(a) * R * q)
    for lo, hi, col in arcs: d.line([pt(a, .95) for a in np.linspace(cv(lo), cv(hi), 20)], col, 6)
    for v in np.arange(v0, v1 + .1, maj / 2): d.line([pt(cv(v), 1.0), pt(cv(v), .84)], INK, 3)
    for v in np.arange(v0, v1 + .1, maj): d.text(pt(cv(v), .66), f'{v:.0f}', INK, font(17), anchor='mm')
    d.text((c[0], c[1] + R * .30), name, DIM, font(15), anchor='mm'); GA[n] = dict(x=x, y=y, r=r, a0=a0, a1=a1, v0=v0, v1=v1)
sub('oilt', .155, -.068, .026, -75, 75, 0, 100, 50, 'OIL °C', [(70, 80, GRN), (89, 92, RED)]); sub('oilp', .137, -.100, .0175, -200, -20, 0, 200, 100, 'OIL', []); sub('fuelp', .173, -.100, .0175, 20, 200, 0, 25, 25, 'FUEL', [])
for x, y in ((-.045, .100), (.060, .100)): # gyro openings
    c = P(x, y); R = .0445 * K; d.rounded_rectangle([c[0] - R * 1.12, c[1] - R * 1.12, c[0] + R * 1.12, c[1] + R * 1.12], 26, (15, 15, 15)); [screw(x + a * .044, y + b * .044) for a in (-1, 1) for b in (-1, 1)]
d.rectangle([*P(-.081, .112), *P(-.009, .088)], (6, 7, 7)); 
for (x, y, t) in ((-.045, .063, 'DIRECTIONAL GYRO'), (.060, .046, ''), (-.245, -.075, ''), (.300, -.140, ''), (.02, .158, 'P-51D-15   WAR EMERGENCY POWER 67 IN. 5 MIN.   DIVE 505 M.P.H.')): d.text(P(x, y), t, DIM, font(20), anchor='mm')
c = P(-.045, -.002); q = .0415 * K; d.rounded_rectangle([c[0] - q * .56, c[1] + q * .28, c[0] + q * .56, c[1] + q * .56], 14, (205, 202, 180)); [d.line([c[0] + s * q * .15, c[1] + q * .28, c[0] + s * q * .15, c[1] + q * .56], (20, 20, 20), 4) for s in (-1, 1)]; d.text((c[0] - q * .66, c[1] - q * .55), 'L', INK, font(26), anchor='mm'); d.text((c[0] + q * .66, c[1] - q * .55), 'R', INK, font(26), anchor='mm')
c = P(.300, .045); d.rectangle([c[0] - 60, c[1] - 85, c[0] + 60, c[1] + 85], (22, 22, 22), (70, 70, 68), 3); d.text((c[0], c[1] - 60), 'GEAR', INK, font(22), anchor='mm')
c = P(-.02, -.112); d.rectangle([c[0] - 235, c[1] - 78, c[0] + 175, c[1] + 78], (23, 24, 23), (62, 62, 60), 3); [d.text((c[0] - 195 + i * 82, c[1] + 58), t, INK, font(17), anchor='mm') for i, t in enumerate(('GUNS', 'SIGHT', 'BATT', 'GEN', 'PITOT'))]
for i in range(5): x = c[0] - 195 + i * 82; d.ellipse([x - 15, c[1] - 15, x + 15, c[1] + 15], (88, 88, 84)); d.line([x, c[1], x, c[1] - 38], (150, 150, 145), 13)
for (x, y) in [(a, b) for a in np.linspace(-.35, .35, 7) for b in (-.205, .205)]: screw(x, y)
A = np.array(im).astype(np.float32); h, w = int(PH * K), int(PW * K); n = cv2.resize(rng.random((int(h / 2), int(w / 2))).astype(np.float32), (w, h)); A[:h, :w] *= (.90 + .20 * n)[..., None]; sc = cv2.resize(rng.random((h // 60, w // 60)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); wear = np.zeros((h, w), np.float32)
for _ in range(170): x, y = rng.uniform(0, w), rng.choice([rng.uniform(h * .80, h), rng.uniform(0, h)], p=[.6, .4]); a = rng.normal(0, .5); l = rng.exponential(28); cv2.line(wear, (int(x), int(y)), (int(x + l * np.cos(a)), int(y + l * np.sin(a))), float(rng.uniform(.1, .5)), 1, cv2.LINE_AA)
A[:h, :w] = A[:h, :w] * (1 - wear[..., None] * .6) + 120 * wear[..., None] * .6
# lower part of the sheet: 0 green paint, 1 black crackle, 2 leather, 3 webbing, 4 placards, 5 floor ply
Y0 = h + 20; T = 380
def tile(i, col, var, sc_, f=None):
    x = i % 5 * (T + 20); y = Y0 + i // 5 * (T + 20); r = np.random.default_rng(i + 60); g = sum(cv2.resize(r.random((max(2, int(T / s)),) * 2).astype(np.float32), (T, T), interpolation=cv2.INTER_CUBIC) * k for s, k in sc_) / sum(k for _, k in sc_); B = np.array(col, np.float32) * (1 - var + 2 * var * g)[..., None]; B = f(B, r) if f else B; A[y:y + T, x:x + T] = B; return ((x + 6) / SW, (y + 6) / SH, (T - 12) / SW, (T - 12) / SH)
def chips(B, r): m = np.zeros((T, T), np.float32); [cv2.line(m, tuple(r.integers(0, T, 2).tolist()), tuple(r.integers(0, T, 2).tolist()), float(r.uniform(.05, .25)), 1, cv2.LINE_AA) for _ in range(12)]; [cv2.circle(m, tuple(r.integers(0, T, 2).tolist()), int(r.integers(1, 5)), .8, -1, cv2.LINE_AA) for _ in range(26)]; return B * (1 - m[..., None]) + np.array((150, 152, 140), np.float32) * m[..., None]
def rivs(B, r): 
    B = chips(B, r)
    for q in (T // 6, T // 2, T * 5 // 6): 
        for k in range(8, T, 19): cv2.circle(B, (k, q), 3, (B[q, k] * 1.25).tolist(), -1, cv2.LINE_AA); cv2.ellipse(B, (k, q + 1), (3, 3), 0, 0, 180, (B[q, k] * .5).tolist(), 1, cv2.LINE_AA)
    return B
def web(B, r): B *= (.8 + .2 * np.sin(np.arange(T) * 1.1))[:, None, None]; B[:, ::9] *= .82; return B
U = dict(green=tile(0, (74, 88, 52), .13, ((60, 1), (6, .4)), rivs), black=tile(1, (27, 27, 27), .30, ((3, 1), (40, .4)), chips), leather=tile(2, (54, 42, 32), .35, ((30, 1), (4, .5))), web=tile(3, (150, 142, 108), .12, ((40, 1),), web), ply=tile(4, (74, 66, 52), .16, ((90, 1), (5, .3)), chips), steel=tile(5, (112, 114, 116), .12, ((40, 1), (3, .5))), red=tile(6, (165, 26, 20), .10, ((40, 1),)), glow=tile(7, (225, 222, 200), .02, ((40, 1),)), sage=tile(8, (96, 106, 70), .10, ((50, 1),), chips), yellow=tile(9, (205, 150, 22), .10, ((40, 1),)))
cv2.imwrite(f'{G}/textures/cockpit_a.png', np.clip(A[..., ::-1], 0, 255).astype(np.uint8)); g = cv2.GaussianBlur(A.mean(2), (0, 0), .8); gx, gy = cv2.Sobel(g, cv2.CV_32F, 1, 0) * .004, cv2.Sobel(g, cv2.CV_32F, 0, 1) * .004; l = np.sqrt(gx ** 2 + gy ** 2 + 1); cv2.imwrite(f'{G}/textures/cockpit_n.png', np.clip(np.dstack([.5 + .5 / l, .5 + gy / l * .5, .5 - gx / l * .5]) * 255, 0, 255).astype(np.uint8))
# ================= shape =================
M = Mesh(); rig = {}; ct, st = np.cos(TILT), np.sin(TILT); at = lambda x, y, o=0.: np.array([x, PY + y * ct + o * st, PZ - y * st + o * ct]); nrm = np.array([0, st, ct])
class T_:  # places a unit patch of a tile on simple shapes
    def __init__(s, n): s.u = U[n]
    def uv(s, q): q = np.asarray(q, float); return np.stack([s.u[0] + np.mod(q[..., 0], 1.0001) * s.u[2], s.u[1] + np.mod(q[..., 1], 1.0001) * s.u[3]], -1)
def box(part, t, lo, hi, m='ck', col=None): n = Mesh(); n.box('a', 'a', lo, hi, 1.); [M.add(part, m, p, q, T_(t).uv(np.clip(u, 0, 1)), i, col) for p, q, u, i, _ in n.parts[('a', 'a')]]
def tube(part, t, pts, r, seg=10, m='ck'): n = Mesh(); n.tube('a', 'a', pts, r, seg, 1.); [M.add(part, m, p, q, T_(t).uv(np.c_[u[:, 0] / 2.01, np.abs(np.mod(u[:, 1] * 3, 2) - 1) * .99]), i) for p, q, u, i, _ in n.parts[('a', 'a')]]
def grid(part, t, Q, uv, flip=False, m='ck'): M.grid(part, m, Q, T_(t).uv(uv), flip=flip)
# panel cut to the fuselage outline
Q = []; V = []; ys = np.linspace(PH / 2, -PH / 2, 15)
for y in ys:
    p = at(0, y); w = min(PW / 2, fus_x(PZ, min(p[1], .555)) - .012) if p[1] < .56 else .36 * np.sqrt(max(.05, 1 - ((p[1] - .56) / .215) ** 2)); xs = np.linspace(-w, w, 17); Q.append([at(x, y) for x in xs]); V.append([((x + PW / 2) * K / SW, (PH / 2 - y) * K / SH) for x in xs])
M.grid('panel', 'panel', np.array(Q), np.array(V)); M.grid('panel', 'ck', np.array(Q) - nrm * .004, T_('black').uv(np.zeros((15, 17, 2)) + .5), flip=True)
for n, q in GA.items(): # bezels and glass
    if n in ('oilp', 'fuelp', 'oilt'): continue
    r = q['r']; an = np.linspace(0, 2 * np.pi, 33); R = np.array([[at(q['x'] + k * r * np.sin(a), q['y'] + k * r * np.cos(a), o) for a in an] for k, o in ((1.0, .0005), (1.02, .006), (1.08, .007), (1.13, .0005))]); grid('panel', 'black', R, np.stack(np.broadcast_arrays(an / 6.3, np.linspace(0, .2, 4)[:, None]), -1), flip=False); R = np.array([[at(q['x'] + k * r * np.sin(a), q['y'] + k * r * np.cos(a), .0045) for a in an] for k in (.0, 1.01)]); M.grid('dialglass', 'dialglass', R, R[..., :2])
r = .040; an = np.linspace(0, 2 * np.pi, 33); R = np.array([[at(.155 + k * r * np.sin(a), -.080 + k * r * np.cos(a), o) for a in an] for k, o in ((1.0, .0005), (1.02, .006), (1.08, .007), (1.13, .0005))]); grid('panel', 'black', R, np.stack(np.broadcast_arrays(an / 6.3, np.linspace(0, .2, 4)[:, None]), -1))
def needle(n, L, w=.0022, o=.0028, tail=.22, g=None, t='glow', arrow=False):
    q = GA[g or n]; p = 'n_' + n; r = q['r']; pts = [(-w, -r * tail), (w, -r * tail), (w * (1 if not arrow else .7), r * L * .72), (0, r * L), (-w * (1 if not arrow else .7), r * L * .72)]; c = [at(q['x'] + x, q['y'] + y, o) for x, y in pts]; M.add(p, 'glow', c, [nrm] * 5, T_(t).uv(np.zeros((5, 2)) + .5), [0, 1, 2, 0, 2, 3, 0, 3, 4]); an = np.linspace(0, 6.283, 13); R = np.array([[at(q['x'] + k * np.sin(a), q['y'] + k * np.cos(a), o + .0004) for a in an] for k in (0., .0042)]); M.grid(p, 'ck', R, T_('black').uv(np.zeros((2, 13, 2)) + .5)); rig[p] = dict(p=at(q['x'], q['y']).tolist(), a=(-nrm).tolist(), a0=q['a0'], a1=q['a1'], v0=q['v0'], v1=q['v1'])
[needle(n, .84) for n in ('ias', 'vsi', 'map', 'rpm', 'coolant', 'carb', 'gmeter', 'suction', 'fuel', 'oxy')]; needle('alt100', .86, .0018, .0036, g='alt'); needle('alt1k', .60, .0030, .0030, g='alt'); needle('alt10k', .34, .0040, .0024, g='alt'); needle('turn', .80, .0026); needle('hour', .50, .0024, g='clock'); needle('minute', .80, .0016, .0034, g='clock'); needle('sec', .84, .0007, .004, g='clock'); [needle(n, .95, .0011, .0026, .1) for n in ('oilt', 'oilp', 'fuelp')]
an = np.linspace(0, 6.283, 17); R = np.array([[at(-.045 + k * np.sin(a), -.002 - .0415 * .42 + k * np.cos(a), .002) for a in an] for k in (0., .0049)]); M.grid('ball', 'ck', R, T_('black').uv(np.zeros((2, 17, 2)) + .5)); rig['ball'] = dict(p=at(-.045, .09).tolist(), a=(-nrm).tolist())
for n, x, y, w, h_ in (('gyro_h', .060, .100, .043, .043), ('gyro_d', -.045, .100, .036, .012)): M.quad('dials', n, at(x - w, y - h_, .001), at(x + w, y - h_, .001), at(x + w, y + h_, .001), at(x - w, y + h_, .001))
# coaming with a padded edge
ex = lambda a: (.375 * np.cos(a), .555 + .165 * np.sin(a) ** .62); an = np.linspace(.0, np.pi, 25); R = np.array([[(ex(a)[0] * k, ex(a)[1] + dy, z) for a in an] for z, k, dy in ((-.52, .90, -.045), (-.40, .94, -.02), (-.24, 1., .0), (-.03, 1.0, .004), (-.012, .985, -.006), (-.02, .96, -.016), (-.10, .95, -.018))]); grid('shell', 'black', R, np.stack(np.broadcast_arrays(an / 3.2, np.linspace(0, .9, 7)[:, None]), -1), flip=True)
# K-14 gyro sight after figure 98 of the parts catalogue: keyhole mount, body, motor drum on the left, the gyro's round house with its toothed rim on the right, two lenses,
# span dial with the range pulley behind it towards the pilot, glass plate on a hinged frame, selector and dimmer below on the right. Shapes from the figure, sizes by eye
def drum(t, c, ax, r, L, seg=22, part='shell'): c = np.array(c, float); ax = np.array(ax, float); tube(part, t, [c, c + ax * L], r, seg)
box('shell', 'black', (-.052, .748, -.185), (.052, .757, -.045)); drum('black', (.020, .748, -.050), (0, 1, 0), .046, .009, 26) # mount
for s in (-1, 1): drum('steel', (s * .040, .757, -.165), (0, 1, 0), .005, .006, 8); drum('steel', (s * .034, .757, -.060), (0, 1, 0), .005, .006, 8)
box('shell', 'black', (-.070, .757, -.165), (.046, .816, -.050)); box('shell', 'black', (-.062, .816, -.155), (.056, .827, -.060)) # body, top plate
drum('black', (-.070, .788, -.128), (-1, 0, 0), .030, .052); drum('steel', (-.122, .788, -.128), (-1, 0, 0), .022, .004); [drum('black', (-.078 - k * .008, .788, -.128), (-1, 0, 0), .0315, .003) for k in range(5)] # gyro motor with cooling ribs
th = np.linspace(0, 2 * np.pi, 25); ph = np.linspace(-np.pi / 2, np.pi / 2, 11); R = np.array([[(.066 + .040 * np.cos(p) * np.cos(t), .792 + .040 * np.sin(p), -.098 + .058 * np.cos(p) * np.sin(t)) for t in th] for p in ph]); grid('shell', 'black', R, np.stack(np.broadcast_arrays(th / 7, np.linspace(0, .9, 11)[:, None]), -1), flip=True)
for t in np.linspace(0, 2 * np.pi, 40, endpoint=False): c = np.array((.066 + .0405 * np.cos(t), .797, -.098 + .0585 * np.sin(t))); box('shell', 'steel', c - .0017, c + .0017)
for x in (-.032, .030): drum('steel', (x, .825, -.102), (0, 1, 0), .029, .0055, 28); drum('black', (x, .8300, -.102), (0, 1, 0), .0255, .0012, 28) # lenses
drum('black', (-.034, .783, -.050), (0, 0, 1), .031, .016, 30); drum('steel', (-.034, .783, -.034), (0, 0, 1), .0275, .003, 30); drum('black', (-.034, .783, -.031), (0, 0, 1), .024, .002, 30) # range pulley and span dial
for t in np.linspace(0, 2 * np.pi, 6, endpoint=False): tube('shell', 'steel', [(-.034 + .007 * np.cos(t), .783 + .007 * np.sin(t), -.028), (-.034 + .022 * np.cos(t), .783 + .022 * np.sin(t), -.028)], .0016, 5)
drum('steel', (-.034, .783, -.029), (0, 0, 1), .007, .005, 12); tube('shell', 'black', [(-.064, .775, -.040), (-.10, .765, -.03), (-.16, .735, -.06), (-.26, .62, -.10)], .0035, 7) # cable to the throttle
for s in (-1, 1): tube('shell', 'black', [(s * .068, .826, -.130), (s * .068, .932, -.0655)], .0030, 6); tube('shell', 'black', [(s * .062, .822, -.120), (s * .070, .834, -.126)], .005, 8)
tube('shell', 'black', [(-.068, .838, -.1235), (.068, .838, -.1235)], .0030, 6)
M.quad('sightglass', 'sightglass', (-.066, 0.838, -.122), (.066, 0.838, -.122), (.066, 0.932, -.0655), (-.066, 0.932, -.0655)); box('shell', 'black', (-.045, .676, -.03), (.045, .748, -.022))
box('shell', 'black', (.078, .700, -.030), (.128, .742, .004)); [drum('steel', (x, .721, .004), (0, 0, 1), r, .008, 14) for x, r in ((.092, .009), (.114, .007))]; box('shell', 'steel', (.0905, .721, .012), (.0935, .733, .015)) # selector and dimmer
# side walls, ribs, stringers
zs = np.linspace(-.42, 1.18, 9)
for s in (1, -1):
    R = np.array([[(s * (fus_x(z, y) - .014), y, z) for y in np.linspace(.545, -.42, 12)] for z in zs]); grid('shell', 'green', R, np.stack(np.broadcast_arrays(np.linspace(0, .98, 12), (np.arange(9)[:, None] % 2) * .9 + .05), -1), flip=s < 0)
    for z in np.arange(-.30, 1.2, .24): tube('shell', 'green', [(s * (fus_x(z, y) - .026), y, z) for y in np.linspace(.54, -.40, 10)], .011, 6)
    for y in (.36, .10, -.14): tube('shell', 'green', [(s * (fus_x(z, y) - .024), y, z) for z in zs], .009, 6)
    tube('shell', 'sage', [(s * (fus_x(z, .56) - .032), .560, z) for z in np.linspace(-.40, 1.16, 9)], .017, 8)
    for k, (y, r) in enumerate(((.27, .006), (.25, .004), (-.02, .008), (.18, .004))): tube('shell', 'black' if k % 2 else 'steel', [(s * (fus_x(z, y) - .034), y + .012 * np.sin(z * 9 + k), z) for z in np.linspace(-.35, 1.1, 14)], r, 5)
box('shell', 'ply', (-.40, -.275, -.42), (.40, -.262, 1.2)); R = np.array([[(x, y, -.43) for x in np.linspace(-.42, .42, 3)] for y in (.60, -.42)]); grid('shell', 'black', R, R[..., :2] * .5 + .5); R = np.array([[(x, y, 1.0 + (y + .4) * .10) for x in np.linspace(-.42, .42, 3)] for y in (.56, -.42)]); grid('shell', 'green', R, R[..., :2] * .5 + .5, flip=True)
# ---- placards: small lettered plates on a sheet of their own (textures/cockpit_p.png)
PS = 1024; PI_ = Image.new('RGB', (PS, PS), (22, 22, 22)); PD = ImageDraw.Draw(PI_); PL = {}; _px = [0, 0, 0]
def placard(name, w, h_, lines, ink=(226, 222, 202), back=(18, 18, 18), fs=None, draw=None): # size in metres, 2,600 dots to the metre
    W, H_ = int(w * 2600), int(h_ * 2600)
    if _px[0] + W > PS: _px[0], _px[1], _px[2] = 0, _px[1] + _px[2] + 6, 0
    x, y = _px[0], _px[1]; assert y + H_ <= PS, name; PD.rectangle([x, y, x + W - 1, y + H_ - 1], fill=back, outline=(70, 70, 68)); n = max(1, len(lines)); z = fs or int(min(H_ / n * .74, 60))
    while lines and max(font(z).getlength(t) for t in lines) > W * .9: z -= 1
    for q, t in enumerate(lines): PD.text((x + W / 2, y + H_ * (q + .5) / n), t, font=font(z), fill=ink, anchor='mm')
    draw and draw(x, y, W, H_); PL[name] = ((x + .5) / PS, (y + .5) / PS, (W - 1) / PS, (H_ - 1) / PS); _px[0] += W + 6; _px[2] = max(_px[2], H_)
def stick_on(name, c, ux, uy, w, h_): # a placard round the point c; ux to the right and uy up for the reader
    c, ux, uy = (np.array(q, float) for q in (c, ux, uy)); u, v, a, b = PL[name]; P4 = [c - ux * w / 2 - uy * h_ / 2, c + ux * w / 2 - uy * h_ / 2, c + ux * w / 2 + uy * h_ / 2, c - ux * w / 2 + uy * h_ / 2]; M.quad('shell', 'plac', *P4, uv=((u, v + b), (u + a, v + b), (u + a, v), (u, v)))
def dome(c, ax, r, h_, t='black', n=20, part='shell'): # stepped and knurled knob, axis ax
    c, ax = np.array(c, float), np.array(ax, float); ax /= np.linalg.norm(ax); tube(part, t, [c, c + ax * h_ * .45], r, n); tube(part, t, [c + ax * h_ * .45, c + ax * h_], r * .72, n); a = np.cross(ax, [0, 0, 1.] if abs(ax[2]) < .9 else [1., 0, 0]); a /= np.linalg.norm(a); b = np.cross(ax, a)
    for q in np.linspace(0, 2 * np.pi, 14, endpoint=False): d = a * np.cos(q) + b * np.sin(q); tube(part, t, [c + d * r * .98 + ax * h_ * .04, c + d * r * .98 + ax * h_ * .42], r * .09, 5)
    tube(part, 'steel', [c + ax * h_, c + ax * (h_ + .002)], r * .16, 8)
def ball(c, r, t='black', part='shell'): th, ph = np.linspace(0, 2 * np.pi, 15), np.linspace(-np.pi / 2, np.pi / 2, 9); c = np.array(c, float); grid(part, t, np.array([[c + r * np.array([np.cos(b) * np.cos(a), np.sin(b), np.cos(b) * np.sin(a)]) for a in th] for b in ph]), np.stack(np.broadcast_arrays(th / 7, np.linspace(0, .9, 9)[:, None]), -1), flip=True)
def toggle(c, ax, up, red=False): c, ax, up = (np.array(q, float) for q in (c, ax, up)); tube('shell', 'steel', [c, c + ax * .004], .0065, 10); tube('shell', 'red' if red else 'steel', [c + ax * .003, c + ax * .019 + up * .006], .0027, 7)
I3, J3, K3 = np.eye(3)
# ---- left side, after the manual's figures of the pedestal (p.109 of the scan) and of the throttle box (p.327): pedestal with a round front, slot of the flap handle, two trim knobs on top, the elevator's trim wheel on its side
placard('rud', .034, .010, ['RUDDER TAB']); placard('ail', .034, .010, ['AILERON TAB']); placard('elev', .050, .012, ['ELEVATOR TAB']); placard('flap', .012, .110, [], draw=lambda x, y, W, H_: [PD.text((x + W / 2, y + H_ * (q + .5) / 6), t, font=font(22), fill=(226, 222, 202), anchor='mm') for q, t in enumerate(('UP', '10', '20', '30', '40', '50'))])
placard('plate', .075, .045, ['MAXIMUM DIVING SPEED', 'FLAPS 165 MPH AT 50 DEG', 'GEAR DOWN 170 MPH', 'DO NOT EXCEED 3000 RPM'], fs=19); placard('air', .175, .036, [], draw=lambda x, y, W, H_: [PD.text((x + W * q, y + 14), t, font=font(17), fill=(226, 222, 202), anchor='mm') for q, t in ((.16, 'COOLANT'), (.40, 'OIL'), (.62, 'LDG LT'), (.84, 'L.H. LIGHT'))])
placard('data', .050, .030, ['NORTH AMERICAN', 'AVIATION INC.', 'P-51D'], fs=17, back=(120, 120, 116), ink=(15, 15, 15)); placard('oxy', .050, .012, ['OXYGEN']); placard('scr', .072, .014, ['SCR-522  OFF  A  B  C  D'], fs=17); placard('fuel', .120, .120, [], draw=lambda x, y, W, H_: [PD.ellipse([x + 20, y + 20, x + W - 20, y + H_ - 20], outline=(226, 222, 202), width=3)] + [PD.text((x + W / 2 + 108 * np.sin(a), y + H_ / 2 - 108 * np.cos(a)), t, font=font(19), fill=(226, 222, 202), anchor='mm') for a, t in ((0, 'FUS'), (1.05, 'RH MAIN'), (2.1, 'RH DROP'), (3.14, 'OFF'), (4.19, 'LH DROP'), (5.24, 'LH MAIN'))])
placard('front', .160, .150, [], draw=lambda x, y, W, H_: [PD.text((x + W * a, y + H_ * b), t, font=font(17), fill=(226, 222, 202), anchor='mm') for a, b, t in ((.24, .06, 'IGNITION'), (.60, .06, 'COCKPIT'), (.86, .06, 'SIGHT'), (.12, .55, 'FUEL'), (.12, .60, 'BOOSTER'), (.36, .55, 'SUPCHGR'), (.60, .55, 'STARTER'), (.84, .55, 'OIL DIL'))] + [PD.text((x + W * .24 + 78 * np.sin(a), y + H_ * .28 - 78 * np.cos(a)), t, font=font(15), fill=(226, 222, 202), anchor='mm') for a, t in ((-1.2, 'OFF'), (-.4, 'R'), (.4, 'L'), (1.2, 'BOTH'))])
placard('elec', .230, .150, [], draw=lambda x, y, W, H_: [PD.text((x + W * (.10 + .2 * (q % 5)), y + H_ * (.07 if q < 5 else .56)), t, font=font(18), fill=(226, 222, 202), anchor='mm') for q, t in enumerate(('BATTERY', 'GENER', 'PITOT HT', 'GUN HT', 'SEAT', 'POSITION', 'TAIL', 'WING', 'R.H. LT', 'CAMERA'))])
pz0, pz1, py1 = .045, .530, .130; xo, xi = -.395, -.275 # pedestal: outer side at the wall, inner side towards the pilot
def prof_(z): u = np.clip((z - pz0) / .085, 0, 1); return -.262 + (py1 + .262) * np.sqrt(1 - (1 - u) ** 2) # rounded front
zz_ = np.r_[pz0 + .085 * (1 - np.cos(np.linspace(0, np.pi / 2, 9))), np.linspace(pz0 + .10, pz1, 9)]; top_ = np.array([[(x, prof_(z), z) for z in zz_] for x in (xo, xi)]); grid('shell', 'sage', top_, np.stack(np.broadcast_arrays(np.linspace(0, .9, len(zz_)), np.array([.1, .4])[:, None]), -1)); grid('shell', 'sage', top_, np.stack(np.broadcast_arrays(np.linspace(0, .9, len(zz_)), np.array([.1, .4])[:, None]), -1), flip=True)
side_ = np.array([[(xi, y_ if y_ > -.2 else -.262, z) for z in zz_] for y_ in (-.262, 0)]); side_[1, :, 1] = [prof_(z) for z in zz_]; [grid('shell', 'sage', side_, np.stack(np.broadcast_arrays(np.linspace(0, .9, len(zz_)), np.array([.5, .9])[:, None]), -1), flip=f) for f in (0, 1)]; box('shell', 'sage', (xo, -.262, pz1 - .004), (xi, py1, pz1)); tube('shell', 'sage', [(xi, prof_(z), z) for z in zz_], .0045, 6)
for z in np.arange(.16, .52, .045): tube('shell', 'steel', [(xi, py1 - .012, z), (xi + .0015, py1 - .012, z)], .003, 6)
box('shell', 'black', (-.312, py1, .135), (-.294, py1 + .0015, .250)); [box('shell', 'steel', (x - .0015, py1, .132), (x + .0015, py1 + .004, .253)) for x in (-.3135, -.2925)]; stick_on('flap', (-.284, py1 + .0012, .192), I3, -K3, .012, .110)
tube('l_flap', 'steel', [(-.303, .00, .200), (-.303, .165, .168)], .0055, 8); tube('l_flap', 'black', [(-.303, .160, .169), (-.303, .215, .158)], .0125, 12); rig['l_flap'] = dict(p=[-.303, .00, .200], a=[1, 0, 0])
for n_, z in (('rud', .315), ('ail', .415)): tube('shell', 'black', [(-.335, py1, z), (-.335, py1 + .004, z)], .040, 26); dome((-.335, py1 + .004, z), J3, .033, .034); stick_on(n_, (-.335, py1 + .0012, z + .047), I3, -K3, .034, .010); tube('shell', 'glow', [(-.335, py1 + .0385, z - .020), (-.335, py1 + .0385, z - .004)], .0014, 5)
tube('shell', 'black', [(xi, .045, .375), (xi + .010, .045, .375)], .066, 34); dome((xi + .010, .045, .375), I3, .056, .026, n=30); stick_on('elev', (xi + .0012, .120, .375), -K3, J3, .050, .012); stick_on('plate', (xi + .0012, .055, .480), -K3, J3, .075, .045); tube('shell', 'glow', [(xi + .0375, .045, .375), (xi + .0375, .078, .375)], .0015, 5)
tube('l_gear', 'steel', [(-.262, -.16, .065), (-.262, -.02, .020)], .0085, 8); ball((-.262, .000, .013), .019, 'black', 'l_gear'); tube('l_gear', 'red', [(-.262, -.05, .030), (-.262, -.035, .025)], .012, 10); rig['l_gear'] = dict(p=[-.262, -.16, .065], a=[1, 0, 0]); box('shell', 'black', (-.275, -.20, .035), (-.252, -.13, .095))
# small panel above the pedestal: doors of the radiators, landing light, lamp
xp = -.372; box('shell', 'black', (xp - .012, .195, .225), (xp, .236, .405)); stick_on('air', (xp + .0008, .2155, .315), -K3, J3, .175, .036)
for z, rd in ((.3745, 0), (.3325, 0), (.2940, 1)): toggle((xp, .210, z), I3, J3, rd)
dome((xp, .209, .2555), I3, .010, .014, n=14); stick_on('data', (-fus_x(.52, .30) + .030, .300, .520), -K3, J3, .050, .030)
# throttle box: two round plates with the scale of the propeller, levers with ball knobs; the mixture's handle points down
qc = np.array([-.352, .292, .155]); an_ = np.linspace(-1.25, 1.25, 21)
for dx in (.0, .034):
    R = np.array([[qc + [dx, k * .088 * np.cos(a), k * .088 * np.sin(a)] for a in an_] for k in (.0, 1.)]); two_ = lambda f: grid('shell', 'black', R, np.stack(np.broadcast_arrays(an_ / 6 + .5, np.array([.1, .6])[:, None]), -1), flip=f); two_(0); two_(1); tube('shell', 'steel', [qc + [dx, .088 * np.cos(a), .088 * np.sin(a)] for a in an_], .0018, 5); tube('shell', 'black', [qc + [dx - .001, -.012, 0], qc + [dx + .002, -.012, 0]], .052, 26)
for a in np.linspace(-.85, .85, 9): tube('shell', 'glow', [qc + [.0355, .070 * np.cos(a), .070 * np.sin(a)], qc + [.0355, .080 * np.cos(a), .080 * np.sin(a)]], .0011, 4)
tube('shell', 'black', [qc + [.034, -.004, 0], qc + [.052, -.004, 0]], .021, 20); tube('shell', 'steel', [qc + [.052, -.018, .010], qc + [.052, .012, -.012]], .0055, 8); tube('shell', 'black', [qc + [.0, -.055, .050], qc + [.0, -.055, .200]], .0055, 8); box('shell', 'steel', tuple(qc + [-.006, -.070, .050]), tuple(qc + [.012, -.020, .070])) # friction lock, push rod, microswitch
def lever(n, dx, L, r, bend, t): c = qc + [dx, 0, 0]; tube(n, 'steel', [c, c + [0, L * .72, 0], c + [bend, L * .86, 0]], .0052, 8); ball(c + [bend, L, 0], r, t, n); tube(n, 'steel', [c + [bend, L * .84, 0], c + [bend, L - r * .8, 0]], .0052, 8); rig[n] = dict(p=c.tolist(), a=[1, 0, 0])
lever('l_throttle', .017, .165, .0200, .034, 'black'); lever('l_prop', .008, .140, .0150, -.004, 'black'); c = qc + [.026, 0, 0]; tube('l_mix', 'steel', [c, c + [.006, -.085, .018]], .0050, 8); ball(c + [.006, -.098, .021], .0145, 'red', 'l_mix'); rig['l_mix'] = dict(p=c.tolist(), a=[1, 0, 0]); tube('l_throttle', 'red', [qc + [.071, .165, 0], qc + [.0745, .165, 0]], .0055, 8)
tube('shell', 'red', [(-.352, .515, -.02), (-.352, .515, .05)], .009, 8)
# ---- right side. Front switch panel after the wiring figure p.364: ignition, rheostats, booster pump, supercharger, starter, oil dilution; the switch box behind it; SCR-522 and IFF; canopy crank; oxygen
def face(name, c, yaw, w, h_, thick_=.035): # a box whose face looks at the pilot; gives a function from places on the face to the world
    n_ = np.array([-np.cos(yaw), 0, np.sin(yaw)]); r_ = np.array([np.sin(yaw), 0, np.cos(yaw)]) * np.array([1, 1, 1]); r_ = np.cross(J3, n_); c = np.array(c, float); P8 = lambda u, v, o: c + r_ * u + J3 * v + n_ * o
    for a, b, d, e in (((-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)), ((-1, 1, 0), (1, 1, 0), (1, 1, -1), (-1, 1, -1)), ((-1, -1, -1), (1, -1, -1), (1, -1, 0), (-1, -1, 0)), ((-1, -1, -1), (-1, -1, 0), (-1, 1, 0), (-1, 1, -1)), ((1, -1, 0), (1, -1, -1), (1, 1, -1), (1, 1, 0))): Q_ = np.array([[P8(a[0] * w / 2, a[1] * h_ / 2, a[2] * thick_), P8(b[0] * w / 2, b[1] * h_ / 2, b[2] * thick_)], [P8(e[0] * w / 2, e[1] * h_ / 2, e[2] * thick_), P8(d[0] * w / 2, d[1] * h_ / 2, d[2] * thick_)]]); [grid('shell', 'black', Q_, np.array([[(.1, .1), (.5, .1)], [(.1, .5), (.5, .5)]]), flip=f) for f in (0, 1)]
    stick_on(name, P8(0, 0, .0010), r_, J3, w * .985, h_ * .985); return P8, n_, r_
pt, nn_, rr_ = face('front', (.345, .285, .020), .42, .160, .150)
dome(pt(-.0416, .033, 0), nn_, .019, .010); tube('shell', 'steel', [pt(-.0416 - .016, .033, .013), pt(-.0416 + .016, .033, .013)], .0042, 8); dome(pt(.016, .033, 0), nn_, .012, .014, n=16); dome(pt(.0576, .033, 0), nn_, .012, .014, n=16)
for u, rd in ((-.061, 1), (-.0224, 0), (.016, 1), (.0544, 0)): box_ = [pt(u - .010, -.058, .001), pt(u + .010, -.022, .001)]; toggle(pt(u, -.042, 0), nn_, J3, rd)
tube('shell', 'yellow', [pt(-.003, -.060, 0), pt(-.003, -.060, .006)], .0055, 10)
pt, nn_, rr_ = face('elec', (.372, .275, .235), .0, .230, .150)
for q in range(10): toggle(pt(-.092 + .046 * (q % 5), .036 if q < 5 else -.037, 0), nn_, J3 * (1 if q % 3 else -1), q in (3,)); tube('shell', 'black', [pt(-.092 + .046 * (q % 5), .010 if q < 5 else -.062, 0), pt(-.092 + .046 * (q % 5), .010 if q < 5 else -.062, .006)], .0058, 10)
for u in (-.108, .108):
    for v in (-.068, .068): tube('shell', 'steel', [pt(u, v, 0), pt(u, v, .002)], .0035, 8)
tube('shell', 'black', [(.385, .20, .20), (.390, .10, .22), (.385, -.10, .24), (.37, -.25, .25)], .011, 8); tube('shell', 'black', [(.385, .20, .26), (.392, .12, .30), (.390, .02, .42)], .008, 8)
box('shell', 'black', (.318, .030, .380), (.398, .105, .560)); stick_on('scr', (.355, .1058, .470), K3, I3, .072, .014)
for k in range(5): tube('shell', 'red' if k == 0 else 'black', [(.336, .105, .405 + .032 * k), (.336, .113, .405 + .032 * k)], .0085, 12); tube('shell', 'glow', [(.322, .105, .405 + .032 * k), (.322, .1068, .405 + .032 * k)], .003, 8)
toggle((.382, .105, .530), J3, K3); dome((.382, .105, .420), J3, .011, .012, n=14); box('shell', 'black', (.318, -.055, .400), (.398, .018, .540)); [dome((.318, -.018, z), -I3, .012, .012, n=14) for z in (.435, .500)]
box('shell', 'sage', (.300, -.262, .100), (.395, -.060, .340)); [tube('shell', 'steel', [(.300, y, z), (.2985, y, z)], .003, 6) for y in (-.25, -.072) for z in np.arange(.115, .34, .042)]; tube('shell', 'green', [(.300, -.150, .175), (.276, -.150, .175)], .048, 30); tube('shell', 'black', [(.276, -.150, .175), (.266, -.150, .175)], .034, 26); dome((.300, -.100, .285), -I3, .017, .022, 'red'); stick_on('oxy', (.2988, -.205, .225), K3, J3, .050, .012) # demand regulator and its emergency valve
h_ = np.array([(.286, -.190, .200), (.262, -.185, .300), (.285, -.110, .430), (.330, -.085, .560), (.345, .02, .660), (.330, .14, .72)]); t_ = np.linspace(0, 5, 46); H3 = np.stack([np.interp(t_, np.arange(6), h_[:, a]) for a in range(3)], 1)
for _ in range(6): H3[1:-1] = (H3[:-2] + 2 * H3[1:-1] + H3[2:]) / 4
tube('shell', 'black', H3, .0125, 12)
for k in range(1, 45): d_ = H3[k + 1] - H3[k - 1]; d_ /= np.linalg.norm(d_); tube('shell', 'black', [H3[k] - d_ * .002, H3[k] + d_ * .002], .0148, 12)
# canopy crank: wheel plate on the sill, arm, folding handle, lock button
cc = np.array([.372, .470, .300]); tube('shell', 'sage', [cc, cc + [-.016, 0, 0]], .036, 26); tube('shell', 'steel', [cc + [-.016, 0, 0], cc + [-.030, 0, 0]], .014, 16); box('shell', 'steel', tuple(cc + [-.030, -.008, -.006]), tuple(cc + [-.022, .008, .105])); tube('shell', 'steel', [cc + [-.022, 0, .098], cc + [-.070, 0, .098]], .0055, 8); tube('shell', 'black', [cc + [-.034, 0, .098], cc + [-.080, 0, .098]], .0120, 14); tube('shell', 'red', [cc + [-.030, 0, 0], cc + [-.036, 0, 0]], .0065, 10)
for a in np.linspace(0, 2 * np.pi, 6, endpoint=False): tube('shell', 'steel', [cc + [-.016, .029 * np.cos(a), .029 * np.sin(a)], cc + [-.0185, .029 * np.cos(a), .029 * np.sin(a)]], .0035, 6)
tube('shell', 'yellow', [(.355, .53, .02), (.355, .53, .09)], .007, 8)
# ---- floor: plywood in three boards with screws, heel plates, fuel cock between the feet ahead of the stick, hydraulic hand pump beside the seat
for s in (-1, 1): # the wing runs through under the cockpit and stands higher at the sides: a step in the floor covers it
    box('shell', 'sage', (min(s * .205, s * .42), -.262, -.42), (max(s * .205, s * .42), -.190, .98)); tube('shell', 'sage', [(s * .207, -.191, -.41), (s * .207, -.191, .97)], .0045, 6); [tube('shell', 'steel', [(s * x, -.190, z), (s * x, -.1885, z)], .0035, 6) for x in (.225, .30) for z in np.arange(-.36, .96, .10)]
for x in (-.105, .105): box('shell', 'black', (x - .0015, -.2620, -.42), (x + .0015, -.2612, .80))
for x in (-.245, -.110, .110, .245):
    for z in np.arange(-.36, .80, .11): tube('shell', 'steel', [(x, -.262, z), (x, -.2605, z)], .0042, 8)
for s in (-1, 1): box('shell', 'steel', (s * .145 - .048, -.262, -.16), (s * .145 + .048, -.2595, .10)); [box('shell', 'black', (s * .145 - .044, -.2595, z), (s * .145 + .044, -.2588, z + .006)) for z in np.arange(-.145, .09, .022)]
stick_on('fuel', (0, -.2600, .080), I3, -K3, .120, .120); dome((0, -.262, .080), J3, .019, .020); tube('shell', 'red', [(0, -.240, .080), (-.038, -.238, .052)], .0062, 8)
tube('shell', 'steel', [(.262, -.262, .420), (.262, -.215, .420)], .018, 14); tube('shell', 'steel', [(.262, -.215, .420), (.258, -.120, .360)], .0075, 8); tube('shell', 'black', [(.258, -.125, .363), (.256, -.070, .329)], .0125, 12)
PI_.save(f'{G}/textures/cockpit_p.png')
# stick with pistol grip, pedals, seat
sp = (0, -.36, .30); tube('stick', 'black', [sp, (0, -.10, .255), (0, .06, .245)], [.016, .015, .013], 12); tube('stick', 'black', [(0, .05, .247), (0, .09, .245), (0, .13, .250), (0, .165, .262)], [.019, .0175, .019, .021], 14); tube('stick', 'red', [(0, .172, .255), (0, .183, .252)], .007, 10); tube('stick', 'black', [(0, .135, .232), (0, .112, .222)], .006, 8); tube('shell', 'leather', [(0, -.385, .30), (0, -.30, .295)], [.075, .022], 14); rig['stick'] = dict(p=list(sp), a=[1, 0, 0])
for s, n in ((-1, 'pedalL'), (1, 'pedalR')): # pedal (figure 110): cast frame, rubber treads, hanger tube, brake link, adjusting lever
    box(n, 'sage', (s * .145 - .052, -.252, -.214), (s * .145 + .052, -.098, -.206)); [box(n, 'black', (s * .145 - .049, y, -.206), (s * .145 + .049, y + .013, -.196)) for y in np.arange(-.244, -.11, .0225)]; [tube(n, 'steel', [(s * .145 + q * .054, -.255, -.210), (s * .145 + q * .054, -.095, -.210), (s * .145 + q * .030, -.070, -.214)], .0055, 8) for q in (-1, 1)]
    tube(n, 'sage', [(s * .145, -.090, -.215), (s * .145, .06, -.33)], .0125, 10); tube(n, 'steel', [(s * .145 + .020, -.235, -.218), (s * .145 + .020, -.06, -.300)], .0045, 6); tube(n, 'steel', [(s * .145 - .034, -.080, -.214), (s * .145 + .034, -.080, -.214)], .008, 8); tube(n, 'red', [(s * .145 + s * .040, -.115, -.222), (s * .145 + s * .062, -.090, -.226)], .0045, 6); rig[n] = dict(p=[0, 0, 0], a=[0, 0, 1])

# ---- seat after figures 102 and 103 of the parts catalogue (Warren McArthur): dished pan with rolled lip, back frame of bent tube with a sheet,
# braces, two support tubes with lifting springs, armour plate, round head rest, quilted cushion, harness. The catalogue gives shapes and order; sizes are read by eye
bz = lambda y: .848 + (y + .10) * .05  # the back leans a little
def two(part, t, Q, uv): grid(part, t, Q, uv); grid(part, t, Q, uv, flip=True)
def strap(pts, w, t='web', part='seat'):
    p = np.array(pts, float); k = np.linspace(0, len(p) - 1, len(p) * 5); p = np.stack([np.interp(k, np.arange(len(p)), p[:, a]) for a in range(3)], 1)
    for _ in range(3): p[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
    x = np.array([w / 2, 0, 0]); two(part, t, np.array([p - x, p + x]), np.stack(np.broadcast_arrays(np.linspace(0, .95, len(p)), np.array([0., .3])[:, None]), -1))
an = np.linspace(0, 2 * np.pi, 41); se = lambda a, p=.62: (np.sign(np.cos(a)) * abs(np.cos(a)) ** p, np.sign(np.sin(a)) * abs(np.sin(a)) ** p)
pan = lambda k, y: [(.205 * k * se(a)[0] * (1 - .10 * max(0, -se(a)[1])), y - .018 * max(0, -se(a)[1]) ** 2 * (k > .8), .610 + .222 * k * se(a)[1]) for a in an]
R = np.array([pan(k, y) for k, y in ((1.02, -.040), (.985, -.046), (.93, -.085), (.80, -.112), (.45, -.120), (.0, -.122))]); two('seat', 'sage', R, np.stack(np.broadcast_arrays(an / 6.4, np.linspace(0, .95, 6)[:, None]), -1)); tube('seat', 'steel', pan(1.02, -.040), .0065, 8)
R = np.array([pan(k, y) for k, y in ((.93, -.088), (.90, -.066), (.78, -.052), (.40, -.047), (.0, -.049))]); two('seat', 'leather', R, np.stack([R[..., 0] * 2.2 + .5, (R[..., 2] - .61) * 2.0 + .5], -1)) # cushion
fr = [(-.188, -.10), (-.188, .47)] + [(-.188 + .07 - .07 * np.cos(a), .47 + .07 * np.sin(a)) for a in np.linspace(.2, np.pi / 2, 6)]; fr += [(-x, y) for x, y in fr[::-1]]; tube('seat', 'steel', [(x, y, bz(y)) for x, y in fr], .0143, 12)
ys = np.linspace(-.085, .535, 13); R = np.array([[(x * (1 if y < .47 else .80), y, bz(y) + .016 * (1 - (x / .18) ** 2)) for x in np.linspace(-.18, .18, 9)] for y in ys]); two('seat', 'sage', R, np.stack(np.meshgrid(np.linspace(0, .9, 9), np.linspace(0, .95, 13)), -1))
tube('seat', 'steel', [(-.11, .552, bz(.55)), (.11, .552, bz(.55))], .007, 6)
for s in (-1, 1):
    tube('seat', 'steel', [(s * .196, -.040, .47), (s * .200, .285, bz(.285) - .006)], .0085, 8); [box('seat', 'black', (s * .190 - .020, y - .026, bz(y) - .020), (s * .190 + .020, y + .026, bz(y) + .050)) for y in (-.03, .285, .40)]
    tube('seat', 'steel', [(s * .165, -.262, bz(0) + .044), (s * .165, .47, bz(0) + .044)], .0160, 14); tube('seat', 'black', [(s * .165, .47, bz(0) + .044), (s * .165, .505, bz(0) + .044)], .0215, 14); tube('seat', 'black', [(s * .165, -.262, bz(0) + .044), (s * .165, -.235, bz(0) + .044)], .024, 14)
    tube('seat', 'steel', [(s * .165 + .0185 * np.cos(a), .505 + .22 * a / (2 * np.pi * 15), bz(0) + .044 + .0185 * np.sin(a)) for a in np.linspace(0, 2 * np.pi * 15, 15 * 9)], .0022, 5)
    box('seat', 'black', (s * .185 - .030, -.075, .47 - .02), (s * .185 + .030, -.045, .47 + .05)); [tube('seat', 'steel', [(s * .20, y, bz(y) - .022), (s * .20, y, bz(y) - .028)], .0055, 6) for y in (-.045, -.015, .27, .30, .385, .415)]
tube('seat', 'steel', [(.0, -.11, bz(0) + .042), (.0, .24, bz(0) + .042)], .0110, 10); tube('seat', 'black', [(.0, .24, bz(0) + .042), (.0, .275, bz(0) + .042)], .015, 10); tube('seat', 'steel', [(-.19, -.105, bz(0) + .02), (.19, -.105, bz(0) + .02)], .010, 8) # height lock and its cross tube
tube('seat', 'steel', [(.205, -.085, .70), (.232, -.060, .56), (.236, -.030, .485)], .0055, 8); tube('seat', 'black', [(.236, -.030, .485), (.237, -.018, .455)], .011, 10); tube('seat', 'steel', [(-.205, -.085, .70), (-.232, -.060, .58), (-.236, -.045, .52)], .0050, 8); tube('seat', 'red', [(-.236, -.045, .52), (-.236, -.036, .495)], .0095, 10) # height, harness lock
# armour plate with its two rows of slots, and the head rest
az = .940; prof = [(-.20, .200), (-.05, .200), (.10, .200), (.25, .200), (.40, .200), (.55, .200), (.60, .190), (.645, .150), (.67, .098), (.74, .088), (.80, .082), (.84, .066), (.855, .040)]; R = np.array([[(x * w, y, az + (y + .2) * .012) for x in np.linspace(-1, 1, 9)] for y, w in prof]); uv = np.stack([R[..., 0] * 1.6 + .5, np.abs(np.mod((R[..., 1] + .2) * 1.6, 1.9) - .95)], -1); grid('seat', 'green', R, uv); grid('seat', 'green', R + np.array([0, 0, .011]), uv, flip=True); E_ = np.array([[(s * w * k, y, az + (y + .2) * .012 + o) for y, w in prof] for o in (0, .011) for s, k in ((1, 1),)]); [two('seat', 'green', E_ * np.array([s, 1, 1]), np.zeros((2, len(prof), 2)) + .4) for s in (-1, 1)]
for y, n in ((.575, 6), (.610, 5)):
    for x in (np.arange(n) - (n - 1) / 2) * .052: q = np.linspace(0, 2 * np.pi, 15); R = np.array([[(x + k * (.012 * np.sign(np.cos(a)) + .0055 * np.cos(a)), y + k * .0055 * np.sin(a), az + .0075) for a in q] for k in (0., 1.)]); two('seat', 'black', R, np.zeros((2, 15, 2)) + .3)
q = np.linspace(0, 2 * np.pi, 29); R = np.array([[(.080 * k * np.cos(a), .885 - .02 + .075 * k * np.sin(a), z) for a in q] for k, z in ((0., .800), (.35, .801), (.70, .808), (.92, .822), (1., .842), (1., .872), (.96, .880), (0., .880))]); two('seat', 'leather', R, np.stack([R[..., 0] * 5 + .5, (R[..., 1] - .865) * 5 + .5], -1)); tube('seat', 'steel', [(.081 * np.cos(a), .865 + .076 * np.sin(a), .857) for a in q], .003, 5); box('seat', 'black', (-.055, .80, .878), (.055, .85, .952))
# quilted back cushion
nx, ny = 29, 45; X, Y = np.meshgrid(np.linspace(-1, 1, nx), np.linspace(0, 1, ny)); edge = (1 - np.abs(X) ** 6) * (1 - np.abs(2 * Y - 1) ** 10); quilt = np.abs(np.sin((X * 1.5 + Y * 4.5) * np.pi / 2 * 1.35)) ** .45 * np.abs(np.sin((X * 1.5 - Y * 4.5) * np.pi / 2 * 1.35)) ** .45
R = np.stack([X * .160, -.040 + Y * .52, .846 - edge * (.030 + .013 * quilt)], -1); grid('seat', 'leather', R, np.stack([X * .47 + .5, Y * .95], -1)); grid('seat', 'leather', R, np.stack([X * .47 + .5, Y * .95], -1), flip=True)
for s in (-1, 1): # harness: over the back, down the cushion, and the lap belt with its buckles
    strap([(s * .050, .30, .915), (s * .052, .52, .905), (s * .055, .566, .872), (s * .062, .545, .828), (s * .078, .36, .797), (s * .098, .14, .795), (s * .110, .00, .790), (s * .100, -.040, .74)], .043); box('seat', 'steel', (s * .098 - .029, .150, .787), (s * .098 + .029, .190, .7945)); box('seat', 'steel', (s * .100 - .018, -.047, .715), (s * .100 + .018, -.039, .752))
    strap([(s * .196, -.062, .815), (s * .188, -.030, .785), (s * .150, -.034, .715), (s * .085, -.040, .655), (s * .035, -.040, .625)], .060); box('seat', 'steel', (s * .150 - .034, -.034, .700), (s * .150 + .034, -.027, .735))
box('seat', 'steel', (-.038, -.041, .595), (.038, -.030, .655))
# windscreen frame from the inside, a little thicker
A_ = {k: tuple(np.array(v) - CKP) for k, v in WIN.items()}; [tube('shell', 'black', [A_[a], A_[b]], .0125, 8) for a, b in (('fl', 'tl'), ('fr', 'tr'), ('tl', 'tr'), ('fl', 'fr'), ('tl', 'ul'), ('tr', 'ur'), ('ul', 'sl'), ('ur', 'sr'), ('fl', 'sl'), ('fr', 'sr'))]; h0 = HOOD[0]; R = [tuple(np.array((h0[1] * np.cos(a), 12.8 * .0254 + (h0[2] - 12.8 * .0254) * np.sin(a) ** .92, h0[0] + .005)) - CKP) for a in np.linspace(0, np.pi, 21)]; tube('shell', 'black', R, .017, 8); tube('mirror', 'black', [tuple(np.array((0, h0[2], h0[0])) - CKP), tuple(np.array((0, h0[2] + .02, h0[0] + .03)) - CKP)], .008, 6)
M.save(f'{G}/models/raw/cockpit.bin'); json.dump(rig, open(f'{G}/models/cockpit_rig.json', 'w')); cv2.imwrite('/tmp/ck.jpg', cv2.resize(np.clip(A[..., ::-1], 0, 255).astype(np.uint8), (1300, 1300), interpolation=3))
