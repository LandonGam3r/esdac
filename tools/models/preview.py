"""Picture of a mesh without a graphics card: preview.py mesh.npz out.png azimuth elevation distance [fov]. Paint of the Bf 109 K-4: RLM 74, 75 and 76 (tones by eye)."""
import sys, numpy as np, cv2
def noise(P, f, seed=0):
    r = np.random.default_rng(seed); o = 0
    for k in range(7): d = r.normal(size=3) * f; o = o + np.sin(P @ d + r.uniform(0, 6.28))
    return o / 2.6
def paint(P, N, K):
    M = ['body', 'wing', 'tail', 'glass', 'frame', 'metal', 'dark', 'spinner', 'blade', 'control']; g74, g75, g76 = np.array([.105, .125, .115]), np.array([.215, .22, .225]), np.array([.47, .55, .57]); x, y, z = P.T; C = np.tile(g76, (len(P), 1)); up = N[:, 1]
    splint = ((np.floor((z * .9 + x * .55) / 1.05) + np.floor((x * .8 - z * .35 + 9) / 1.5)) % 2) > 0; top = np.where(splint[:, None], g74, g75); bodyish = np.isin(K, [0, 4]); wing = (K == 1) | ((K == 2) & (np.abs(x) > .09)); fin = (K == 2) & ~wing
    a = np.clip((up + .05) * 30, 0, 1) * wing; C = C * (1 - a[:, None]) + top * a[:, None]
    fil = K == 9; a = np.clip((up - .12) * 8, 0, 1) * np.clip((.02 - y) * 9, 0, 1) * fil; C = C * (1 - a[:, None]) + top * a[:, None]
    edge = np.interp(z, [-2.1, 0, 2, 5], [.20, .22, .16, .15]) + .05 * noise(P, 3.0, 3); a = np.clip((y - edge) * 14, 0, 1) * (bodyish & (up > -.3)); C = C * (1 - a[:, None]) + top * a[:, None]
    mot = np.clip((noise(P, 7.5, 5) - .45) * 3, 0, .75) * np.clip((bodyish & (y < edge + .05)) * np.clip((y + .36) * 7, 0, 1) + fin, 0, 1); C = C * (1 - mot[:, None]) + (g75 * .9 + g74 * .1) * mot[:, None]
    def cross(u, v, s): m = np.maximum(np.abs(u), np.abs(v)) < s; i = np.minimum(np.abs(u), np.abs(v)); return m & (i < s * .36), m & (i < s * .22)
    for w, b, sel in [(*cross(z - 2.15, y - .12, .36), (K == 0) & (np.abs(N[:, 0]) > .5)), *[(*cross(z - .30, np.abs(x) - 3.35, .42), (K == 1) & (up * s > .3)) for s in (1, -1)]]:
        C[w & sel] = .62; C[b & sel & (up < .3)] = .03; C[b & sel & (up >= .3) & (K == 1)] = C[b & sel & (up >= .3) & (K == 1)]*0 + top[b & sel & (up >= .3) & (K == 1)]
    t = np.arctan2(y - .026, x); r = np.hypot(x, y - .026); sp = K == 7; C[sp] = .035; spir = sp & (((t / 6.2832 + (r - .1) * 1.9) % 1) < .17); C[spir] = .62
    ln = np.zeros(len(P), bool) # panel lines and gaps of the control surfaces
    w = K == 1; c = (z - (-.585 + .066 * np.abs(x))) / (2.34 - 1.445 * np.abs(x) / 4.962); A = np.abs(x); ln |= w & (np.abs(c - .785) < .0035) & (A > 2.918) & (A < 4.45); ln |= w & (np.abs(c - .745) < .0035) & (A > 1.44) & (A < 2.90)
    for q in (1.43, 2.909, 4.45): ln |= w & (np.abs(A - q) < .005) & (c > .745)
    ln |= w & (np.abs(c - .115) < .0035) & (A > 2.553) & (A < 4.45) & (up > 0); ln |= w & (np.abs(A - 2.553) < .005) & (c < .115); ln |= w & (np.abs(A - 4.45) < .005); ln |= w & (np.abs(c - .45) < .0016); ln |= (K == 2) & (np.abs(z - 5.545) < .006) & (np.abs(x) > .09); ln |= fin & (np.abs(z - 5.66) < .006)
    b = (K == 0) | fil
    for q in (-2.09, -.11, 1.405, 1.865, 2.295, 2.73, 3.16, 3.59, 4.03, 4.46, 4.89): ln |= b & (np.abs(z - q) < .0045)
    ln |= b & (z < -.11) & (np.abs(y - .17) < .004); C[ln] *= .35
    C[K == 3] = [.10, .14, .15]; C[K == 5] = [.10, .075, .06]; C[K == 6] = .012; C[K == 8] = [.035, .045, .035]; C[K == 4] = g74 * .9
    soot = np.exp(-((y + .03 - .02 * (z + 1)) / .11) ** 2) * np.clip((z + 1.5) * 1.5, 0, 1) * np.clip(1 - (z + .5) / 2.2, 0, 1) * (b | w) * (np.abs(x) < .62); return C * (1 - .62 * soot[:, None])
def draw(f, out, az, el, dist, fov=26, W=1500, H=844, ss=2, at=(0, -.02, .75)):
    d = np.load(f); P, N, T, K = d['P'], d['N'], d['T'], d['K']; W2, H2 = W * ss, H * ss; az, el = np.radians(az), np.radians(el); eye = np.array(at) + dist * np.array([np.sin(az) * np.cos(el), np.sin(el), -np.cos(az) * np.cos(el)]); f_ = np.array(at) - eye; f_ /= np.linalg.norm(f_); r = np.cross(f_, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f_); V = np.c_[(P - eye) @ r, (P - eye) @ u, (P - eye) @ f_]; F = W2 / 2 / np.tan(np.radians(fov) / 2); S = np.c_[W2 / 2 + F * V[:, 0] / V[:, 2], H2 / 2 - F * V[:, 1] / V[:, 2]]
    Z = np.full((H2, W2), 1e9, np.float32); I = np.full((H2, W2), -1, np.int32); BC = np.zeros((H2, W2, 2), np.float32); glass = []
    def ras(ts, Z, I, BC):
        for ti in ts:
            a, b, c = T[ti]; A, B, C = S[a], S[b], S[c]; x0, x1 = int(max(0, np.floor(min(A[0], B[0], C[0])))), int(min(W2 - 1, np.ceil(max(A[0], B[0], C[0])))); y0, y1 = int(max(0, np.floor(min(A[1], B[1], C[1])))), int(min(H2 - 1, np.ceil(max(A[1], B[1], C[1]))))
            if x1 < x0 or y1 < y0: continue
            den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
            if abs(den) < 1e-9: continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); l0 = ((B[1] - C[1]) * (X - C[0]) + (C[0] - B[0]) * (Y - C[1])) / den; l1 = ((C[1] - A[1]) * (X - C[0]) + (A[0] - C[0]) * (Y - C[1])) / den; l2 = 1 - l0 - l1; m = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6)
            if not m.any(): continue
            iz = l0 / V[a, 2] + l1 / V[b, 2] + l2 / V[c, 2]; z = 1 / np.maximum(iz, 1e-9); sub = Z[y0:y1 + 1, x0:x1 + 1]; m &= z < sub; sub[m] = z[m]; I[y0:y1 + 1, x0:x1 + 1][m] = ti; BC[y0:y1 + 1, x0:x1 + 1][m] = np.stack([l0 / V[a, 2] * z, l1 / V[b, 2] * z], -1)[m]
    ras(np.where(K != 3)[0], Z, I, BC); Z2, I2, BC2 = Z.copy(), np.full_like(I, -1), BC.copy(); ras(np.where(K == 3)[0], Z2, I2, BC2); sun = np.array([-.45, .78, -.42]); sun /= np.linalg.norm(sun)
    yy = np.linspace(0, 1, H2)[:, None, None]; img = (np.array([.20, .33, .52]) * (1 - yy) + np.array([.62, .70, .76]) * yy) * np.ones((H2, W2, 1))
    def shade(I, BC, m):
        t = I[m]; b = BC[m]; w = np.c_[b, 1 - b.sum(1)][:, :, None]; p = (P[T[t]] * w).sum(1); n = (N[T[t]] * w).sum(1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); v = eye - p; v /= np.linalg.norm(v, axis=1, keepdims=True); n = np.where(((n * v).sum(1) < 0)[:, None], -n, n); k = K[t]; C = paint(p, n, k); d = np.maximum(0, n @ sun); h = sun + v; h /= np.linalg.norm(h, axis=1, keepdims=True); spec = np.maximum(0, (n * h).sum(1)) ** 30 * .07; fr = .04 + .5 * (1 - np.abs((n * v).sum(1))) ** 5; up = n[:, 1:2] * .5 + .5; amb = np.array([.50, .62, .80]) * up * .75 + np.array([.34, .33, .27]) * (1 - up) * .6
        return C * (d[:, None] * np.array([1.45, 1.36, 1.2]) + amb * .72) + spec[:, None] + fr[:, None] * np.array([.5, .6, .72]) * .5, fr
    m = I >= 0; img[m] = shade(I, BC, m)[0]; g = I2 >= 0; c, fr = shade(I2, BC2, g); al = np.clip(.16 + fr * 1.2, 0, .9)[:, None]; img[g] = img[g] * (1 - al) * .92 + (c * .6 + np.array([.5, .6, .7]) * .45) * al
    img = img / (1 + img * .28); img = np.clip(img * 1.12, 0, 1) ** (1 / 2.2); img = cv2.resize(img.astype(np.float32), (W, H), interpolation=cv2.INTER_AREA); cv2.imwrite(out, (img[:, :, ::-1] * 255).astype(np.uint8))
if __name__ == '__main__': a = sys.argv; draw(a[1], a[2], *map(float, a[3:6]), *(map(float, a[6:7])))
