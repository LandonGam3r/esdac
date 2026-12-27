"""Paints the RAF-style airfield: three concrete runways, perimeter track, dispersals. RGB colour, A = paving."""
import os, numpy as np, cv2
P = 4096; SPAN = 2800.; S = P / SPAN; rng = np.random.default_rng(5); OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/world')
px = lambda p: tuple(int(round((v + SPAN / 2) * S * 16)) for v in p)
mask = np.zeros((P, P), np.uint8); run = np.zeros_like(mask); mark = np.zeros((P, P), np.float32); stain = np.zeros((P, P), np.float32)
def strip(m, a, b, w): a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); n = np.array([-d[1], d[0]]) * w / 2; cv2.fillPoly(m, [np.array([px(q) for q in (a + n, b + n, b - n, a - n)])], 255, cv2.LINE_AA, 4)
R = [((0, 915), (0, -915), 46, '36', '18')]; c = (110., 60.); 
for ang, l, t0, t1 in ((62, 1280, '06', '24'), (120, 1280, '12', '30')): d = np.array([np.sin(np.radians(ang)), -np.cos(np.radians(ang))]) * l / 2; R.append((tuple(np.array(c) - d), tuple(np.array(c) + d), 46, t0, t1))
for a, b, w, *_ in R: strip(run, a, b, w)
ends = [np.array(e, float) for a, b, *_ in R for e in (a, b)]; cen = np.array([60., 0.]); ends.sort(key=lambda e: np.arctan2(*(e - cen))); loop = []
for i, e in enumerate(ends):
    n = ends[(i + 1) % len(ends)]; loop.append(e + (e - cen) / np.linalg.norm(e - cen) * 12); m = (e + n) / 2; loop.append(cen + (m - cen) / np.linalg.norm(m - cen) * max(np.linalg.norm(m - cen) * 1.12, 640))
q = np.array(loop)
for _ in range(4): q = np.vstack([np.vstack([.75 * a + .25 * b, .25 * a + .75 * b]) for a, b in zip(q, np.roll(q, -1, 0))])
cv2.polylines(mask, [np.array([px(v) for v in q])], True, 255, int(15 * S), cv2.LINE_AA, 4)
disp = []; step = np.cumsum(np.r_[0, np.linalg.norm(np.diff(q, axis=0), axis=1)])
for s in np.arange(90, step[-1], 175):
    k = np.searchsorted(step, s) % len(q); t = q[(k + 1) % len(q)] - q[k]; t /= np.linalg.norm(t) + 1e-9; n = np.array([-t[1], t[0]]); n *= np.sign(n @ (q[k] - cen)) * (1 if rng.random() < .75 else -1); p = q[k] + n * 46
    if min(abs(p[0]), 1e9) < 60 and abs(p[1]) < 1000: continue
    if (np.abs(p) > 1330).any() or (p[0] > 600 and abs(p[1]) < 330): continue
    strip(mask, q[k], p, 11); cv2.circle(mask, px(p), int(19 * S * 16), 255, -1, cv2.LINE_AA, 4); disp.append([float(p[0]), float(p[1]), float(np.arctan2(t[0], -t[1]))])
apron = np.array([[770, -190], [905, -190], [905, 200], [770, 200]], float); k = int(np.argmin(np.hypot(q[:, 0] - 770, q[:, 1]))); cv2.fillPoly(mask, [np.array([px(v) for v in apron])], 255, cv2.LINE_AA, 4); strip(mask, q[k], (800, 0), 18)
def text(s, at, ang, h):
    im = np.zeros((420, 700), np.uint8); cv2.putText(im, s, (60, 340), cv2.FONT_HERSHEY_SIMPLEX, 11, 255, 48, cv2.LINE_AA); ys, xs = np.nonzero(im); im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; k = h * S / im.shape[0]; M = cv2.getRotationMatrix2D((im.shape[1] / 2, im.shape[0] / 2), -ang, k); o = np.array(px(at)) / 16; M[:, 2] += o - [im.shape[1] / 2, im.shape[0] / 2]; return cv2.warpAffine(im, M, (P, P), flags=cv2.INTER_AREA).astype(np.float32) / 255
for a, b, w, t0, t1 in R:
    a, b = np.array(a), np.array(b); d = (b - a) / np.linalg.norm(b - a); n = np.array([-d[1], d[0]]); L = np.linalg.norm(b - a); ang = np.degrees(np.arctan2(d[0], -d[1]))
    mm = np.zeros((P, P), np.uint8)
    for s in np.arange(120, L - 120, 55): strip(mm, a + d * s, a + d * (s + 28), 1.1)
    mark = np.maximum(mark, mm / 255. * .75); mark = np.maximum(mark, text(t0, a + d * 62, ang, 17) * .8); mark = np.maximum(mark, text(t1, b - d * 62, ang + 180, 17) * .8)
    for e, dd in ((a, d), (b, -d)):
        for _ in range(150): o = rng.normal(0, 3.4) + rng.choice([-1.8, 1.8]); s = abs(rng.normal(190, 90)); m = np.zeros((P, P), np.uint8) if False else None; p0 = e + dd * s + n * o; cv2.line(stain, px(p0), px(p0 + dd * rng.uniform(12, 50) + n * rng.normal(0, .5)), float(rng.uniform(.25, .7)), 1, cv2.LINE_AA, 4)
stain = cv2.GaussianBlur(stain, (0, 0), .8); pave = np.maximum(mask, run)
def nz(s, k): a = cv2.resize(np.random.default_rng(k).random((max(2, int(P / s)),) * 2).astype(np.float32), (P, P), interpolation=cv2.INTER_CUBIC); return a
yy, xx = np.mgrid[0:P, 0:P].astype(np.float32); base = .335 + .05 * (nz(60, 1) - .5) + .05 * (nz(300, 2) - .5) + .035 * (nz(3, 3) - .5); slab = np.random.default_rng(8).normal(0, .016, (P // 8 + 2, P // 8 + 2)).astype(np.float32); base += slab[(yy / 8.8).astype(int), (xx / 8.8).astype(int)]
joint = np.minimum(np.abs((xx % 8.8) - 4.4), np.abs((yy % 8.8) - 4.4)); base *= 1 - .16 * (joint < .5); cr = np.abs(nz(26, 5) - .5); base *= 1 - .20 * (cr < .008); base *= np.where(run > 0, .93, 1.0)
col = np.dstack([base * .90, base * .97, base * 1.0]); col *= (1 - .62 * stain[..., None]); wear = np.clip(mark * (.55 + .7 * nz(5, 9)), 0, 1)[..., None]; col = col * (1 - wear) + wear * .72
ed = cv2.GaussianBlur(pave, (0, 0), 2.2).astype(np.float32) / 255 + .28 * (nz(4, 11) - .5); a = np.clip((ed - .42) * 5, 0, 1) * (pave > 8)
srgb = np.where(col <= .0031308, col * 12.92, 1.055 * np.clip(col, 0, 1) ** (1 / 2.4) - .055); im = np.dstack([srgb, a]); cv2.imwrite(f'{OUT}/airfield.png', np.clip(im * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 4])
import json; json.dump({'dispersals': disp, 'span': SPAN}, open(f'{OUT}/airfield.json', 'w')); g = np.full_like(col, .1); g[..., 1] = .2; v = g * (1 - a[..., None]) + col * a[..., None]; cv2.imwrite('/tmp/af.jpg', cv2.resize((v.astype(np.float32) ** (1 / 2.2) * 255).astype(np.uint8), (1000, 1000), interpolation=cv2.INTER_AREA)); print(len(disp), 'dispersals')
