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
U = dict(green=tile(0, (74, 88, 52), .13, ((60, 1), (6, .4)), rivs), black=tile(1, (27, 27, 27), .30, ((3, 1), (40, .4)), chips), leather=tile(2, (62, 42, 28), .35, ((30, 1), (4, .5))), web=tile(3, (150, 142, 108), .12, ((40, 1),), web), ply=tile(4, (112, 88, 58), .20, ((90, 1), (5, .3)), chips), steel=tile(5, (150, 150, 146), .12, ((40, 1), (3, .5))), red=tile(6, (165, 26, 20), .10, ((40, 1),)), glow=tile(7, (225, 222, 200), .02, ((40, 1),)), sage=tile(8, (96, 106, 70), .10, ((50, 1),), chips), yellow=tile(9, (205, 150, 22), .10, ((40, 1),)))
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
# left: throttle quadrant, trim wheels, flap lever. right: radio, electrics, canopy crank
box('shell', 'black', (-.395, .275, .02), (-.325, .375, .30)); box('shell', 'black', (-.385, .02, .10), (-.27, .13, .52)); [tube('shell', 'black', [(-.268, .075, z), (-.250, .075, z)], r, 20) for z, r in ((.18, .034), (.43, .030))]; tube('shell', 'black', [(-.33, .13, .30), (-.33, .152, .30)], .046, 22); [tube('shell', 'steel', [(-.25, .075, z), (-.247, .075, z)], .008, 10) for z in (.18, .43)]
def lever(n, x, z, L, t, k): p = (x, .315, z); tube(n, 'steel', [p, (x + .004, .315 + L, z)], .0055, 8); tube(n, t, [(x - k * .3, .315 + L, z), (x + k, .315 + L, z)], .0145, 12); rig[n] = dict(p=list(p), a=[1, 0, 0])
lever('l_throttle', -.318, .165, .125, 'black', .055); lever('l_prop', -.330, .200, .085, 'black', .020); lever('l_mix', -.340, .225, .070, 'red', .014); tube('l_flap', 'steel', [(-.30, -.05, .20), (-.30, .06, .16)], .007, 8); tube('l_flap', 'black', [(-.30, .06, .16), (-.30, .095, .147)], .013, 10); rig['l_flap'] = dict(p=[-.30, -.05, .20], a=[1, 0, 0]); tube('l_gear', 'steel', [(-.31, -.10, .02), (-.31, .03, -.02)], .008, 8); tube('l_gear', 'red', [(-.31, .03, -.02), (-.31, .062, -.03)], .015, 12); rig['l_gear'] = dict(p=[-.31, -.10, .02], a=[1, 0, 0])
box('shell', 'black', (.31, .22, .10), (.405, .40, .42)); [tube('shell', 'black', [(.309, y, z), (.295, y, z)], .013, 14) for y in (.27, .35) for z in (.16, .23, .30, .37)]; [tube('shell', 'glow', [(.296, y, z), (.294, y, z)], .003, 6) for y in (.27, .35) for z in (.16, .23, .30, .37)]; box('shell', 'black', (.30, .02, .12), (.40, .16, .55)); box('shell', 'sage', (.30, .165, .55), (.40, .30, .75)); tube('shell', 'steel', [(.36, .475, .30), (.325, .475, .30)], .010, 10); tube('shell', 'steel', [(.325, .475, .30), (.325, .43, .36)], .007, 8); tube('shell', 'black', [(.335, .43, .36), (.285, .43, .36)], .012, 10); tube('shell', 'yellow', [(.355, .53, .02), (.355, .53, .09)], .007, 8); tube('shell', 'red', [(-.352, .515, -.02), (-.352, .515, .05)], .009, 8)
# stick with pistol grip, pedals, seat
sp = (0, -.36, .30); tube('stick', 'black', [sp, (0, -.10, .255), (0, .06, .245)], [.016, .015, .013], 12); tube('stick', 'black', [(0, .05, .247), (0, .09, .245), (0, .13, .250), (0, .165, .262)], [.019, .0175, .019, .021], 14); tube('stick', 'red', [(0, .172, .255), (0, .183, .252)], .007, 10); tube('stick', 'black', [(0, .135, .232), (0, .112, .222)], .006, 8); tube('shell', 'leather', [(0, -.385, .30), (0, -.30, .295)], [.075, .022], 14); rig['stick'] = dict(p=list(sp), a=[1, 0, 0])
for s, n in ((-1, 'pedalL'), (1, 'pedalR')): box(n, 'steel', (s * .145 - .05, -.25, -.215), (s * .145 + .05, -.10, -.200)); [box(n, 'black', (s * .145 - .05, y, -.200), (s * .145 + .05, y + .012, -.192)) for y in (-.235, -.205, -.175, -.145, -.115)]; tube(n, 'steel', [(s * .145, -.18, -.215), (s * .145, .02, -.33)], .010, 8); rig[n] = dict(p=[0, 0, 0], a=[0, 0, 1])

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
