"""Collects triangles into named parts and writes one simple binary file that build_meshes.gd turns into Godot meshes."""
import json, numpy as np
class Mesh:
    def __init__(s): s.parts = {}
    def add(s, part, mat, pos, nrm, uv, idx, col=None):
        pos = np.asarray(pos, np.float32).reshape(-1, 3); nrm = np.asarray(nrm, np.float32).reshape(-1, 3); uv = np.asarray(uv, np.float32).reshape(-1, 2); col = np.ones((len(pos), 4), np.float32) if col is None else np.broadcast_to(np.asarray(col, np.float32), (len(pos), 4)); s.parts.setdefault((part, mat), []).append((pos, nrm, uv, np.asarray(idx, np.int32).ravel(), col))
    def quad(s, part, mat, a, b, c, d, uv=((0, 1), (1, 1), (1, 0), (0, 0)), col=None):
        """a b c d run anticlockwise seen from the front"""
        a, b, c, d = map(lambda v: np.asarray(v, float), (a, b, c, d)); n = np.cross(b - a, d - a); n /= np.linalg.norm(n) + 1e-12; s.add(part, mat, [a, b, c, d], [n] * 4, uv, [0, 1, 2, 0, 2, 3], col)
    def tri(s, part, mat, a, b, c, uv, col=None): n = np.cross(np.subtract(b, a), np.subtract(c, a)); n = n / (np.linalg.norm(n) + 1e-12); s.add(part, mat, [a, b, c], [n] * 3, uv, [0, 1, 2], col)
    def box(s, part, mat, lo, hi, uvs=1., col=None, skip=''):
        (x0, y0, z0), (x1, y1, z1) = lo, hi; w, h, d = (x1 - x0) * uvs, (y1 - y0) * uvs, (z1 - z0) * uvs; q = lambda W, H: ((0, H), (W, H), (W, 0), (0, 0))
        for k, v, u in (('+z', ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)), q(w, h)), ('-z', ((x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)), q(w, h)), ('+x', ((x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)), q(d, h)), ('-x', ((x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)), q(d, h)), ('+y', ((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0)), q(w, d)), ('-y', ((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)), q(w, d))):
            if k not in skip: s.quad(part, mat, *v, u, col)
    def grid(s, part, mat, P, uv, closed=False, flip=False, col=None, caps=False, smooth=True):
        """smooth skin over a rows x columns grid of points"""
        P = np.asarray(P, float); R, C = P.shape[:2]; uv = np.asarray(uv, float); idx = []; N = np.zeros_like(P)
        for r in range(R - 1):
            for c in range(C if closed else C - 1):
                d = (c + 1) % C; q = [(r, c), (r + 1, c), (r + 1, d), (r, d)]
                if flip: q = q[::-1]
                for t in ((0, 1, 2), (0, 2, 3)):
                    v = [q[i] for i in t]; n = np.cross(P[v[1]] - P[v[0]], P[v[2]] - P[v[0]])
                    if np.linalg.norm(n) > 1e-12:
                        for a in v: N[a] += n
                        idx += [a[0] * C + a[1] for a in v]
        l = np.linalg.norm(N, axis=2, keepdims=True); N = N / np.where(l < 1e-12, 1, l); s.add(part, mat, P, N, uv, idx, None if col is None else np.asarray(col).reshape(-1, 4)); return N
    def tube(s, part, mat, pts, rad, seg=8, uvs=1., col=None, cap=True):
        pts = np.asarray(pts, float); rad = np.broadcast_to(rad, len(pts)); rows = []; uv = []; L = 0; ref = np.array([.0, 0, 1.])
        for i, p in enumerate(pts):
            t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; t /= np.linalg.norm(t) + 1e-12
            if abs(t @ ref) > .95: ref = next(q for q in (np.array([1., 0, 0]), np.array([0, 1., 0])) if abs(t @ q) < .95)
            a = np.cross(ref, t); a /= np.linalg.norm(a); b = np.cross(t, a); L += np.linalg.norm(p - pts[max(i - 1, 0)]); an = np.linspace(0, 2 * np.pi, seg + 1); rows.append(p + rad[i] * (np.cos(an)[:, None] * a + np.sin(an)[:, None] * b)); uv.append(np.c_[an / 6.283 * 2, np.full(seg + 1, L * uvs)])
        s.grid(part, mat, rows, uv, flip=True, col=None if col is None else np.broadcast_to(col, (len(pts) * (seg + 1), 4)))
        if cap:
            for i, sg in ((0, -1), (-1, 1)):
                t = (pts[1] - pts[0] if i == 0 else pts[-1] - pts[-2]); t = t / np.linalg.norm(t) * sg
                for k in range(seg): a, b = rows[i][k], rows[i][k + 1]; s.add(part, mat, [pts[i], a, b] if sg > 0 else [pts[i], b, a], [t] * 3, [[.5, .5]] * 3, [0, 1, 2], col)
    def shift(s, names, by):
        """moves whole parts"""
        for (p, m), L in s.parts.items():
            if p in names:
                for q in L: q[0][:] = q[0] + np.asarray(by, np.float32)
    def save(s, path):
        head = []; blob = b''
        for (p, m), L in s.parts.items():
            o = 0; ix = []
            for q in L: ix.append(q[3] + o); o += len(q[0])
            v = np.concatenate([np.concatenate(q, 1).astype(np.float32) for q in ((a[0], a[1], a[2], a[4]) for a in L)]); i = np.concatenate(ix).astype(np.int32).reshape(-1, 3)[:, ::-1]; head.append({'part': p, 'mat': m, 'verts': len(v), 'indices': int(i.size), 'at': len(blob)}); blob += v.tobytes() + i.tobytes()
        h = json.dumps(head).encode(); open(path, 'wb').write(len(h).to_bytes(4, 'little') + h + blob); print(path.split('/')[-1], sum(x['verts'] for x in head), 'verts', sum(x['indices'] for x in head) // 3, 'tris')
