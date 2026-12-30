"""Paints the P-51D sheets: colour, normal, and packed AO/roughness/metal. Markings are invented, not a real aircraft's."""
import os, sys, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from p51_shape import *
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/textures'); rng = np.random.default_rng(51)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, 1) ** (1 / 2.4) - .055)
def noise(w, h, s, k): r = np.random.default_rng(k); return cv2.resize(r.random((max(2, int(h / s)), max(2, int(w / s)))).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC)
def fbm(w, h, s, k): return sum(noise(w, h, s / 2 ** i, k + i) * .5 ** i for i in range(4)) / 1.875
class Sheet:
    def __init__(s, w, h, ppm, alb, met, rgh): s.w, s.h, s.k = w, h, ppm; s.a = np.empty((h, w, 3), np.float32); s.a[:] = alb; s.m = np.full((h, w), met, np.float32); s.r = np.full((h, w), rgh, np.float32); s.z = np.zeros((h, w), np.float32); s.ox = s.oy = 0.; s.fx = 1; s.bare = np.ones((h, w), np.float32)
    def p(s, x, y): return (int(round((s.ox + s.fx * x) * s.k * 16)), int(round((s.oy + y) * s.k * 16)))
    def mask(s): return np.zeros((s.h, s.w), np.uint8)
    def poly(s, pts, m=None): m = s.mask() if m is None else m; cv2.fillPoly(m, [np.array([s.p(*q) for q in pts])], 255, cv2.LINE_AA, 4); return m
    def paint(s, m, col, rough=.55, metal=0., wear=.0, k=3):
        a = m.astype(np.float32) / 255 if m.dtype == np.uint8 else m
        if wear: e = a * (1 - cv2.GaussianBlur(a, (0, 0), 7)); n = fbm(s.w, s.h, 34, k); a = a * (1 - np.clip((n + e * .30 - (.86 - wear * .55)) * 14, 0, 1))
        s.a = s.a * (1 - a[..., None]) + np.array(col[::-1], np.float32) * a[..., None]; s.m = s.m * (1 - a) + metal * a; s.r = s.r * (1 - a) + rough * a; s.z += a * .12; s.bare *= 1 - a
    def lines(s, L, d=1.0, w=2): m = s.mask(); [cv2.polylines(m, [np.array([s.p(*q) for q in l])], False, 255, w, cv2.LINE_AA, 4) for l in L]; a = m.astype(np.float32) / 255; s.z -= a * d; s.a *= (1 - .42 * a * min(1, d))[..., None]; s.r += a * .15
    def rivets(s, L, pitch=.027, off=.014, d=.55):
        m = s.mask()
        for l in L:
            for a, b in zip(l[:-1], l[1:]):
                a, b = np.array(a, float), np.array(b, float); n = np.linalg.norm(b - a); t = (b - a) / max(n, 1e-6); q = np.array([-t[1], t[0]]) * off
                for i in np.arange(pitch, n, pitch):
                    for sd in (-1, 1): cv2.circle(m, s.p(*(a + t * i + q * sd)), int(1.15 * 16), 255, -1, cv2.LINE_AA, 4)
        a = m.astype(np.float32) / 255; s.z -= a * d; s.a *= (1 - .13 * a)[..., None]
    def star(s, c, r, flip=1, rot=0.):
        t = np.linspace(0, 6.283, 72); R = np.array([[np.cos(rot), -np.sin(rot)], [np.sin(rot), np.cos(rot)]]); P = lambda q: [tuple(np.array(c) + R @ (np.array(v) * r)) for v in q]; b = .125; bar = [(-2, -.25), (2, -.25), (2, .25), (-2, .25)]; o = [(-2 - b, -.25 - b), (2 + b, -.25 - b), (2 + b, .25 + b), (-2 - b, .25 + b)]; blue, white = (.012, .022, .060), (.62, .62, .60); m = s.poly(P(o)); s.poly(P([(np.cos(a) * (1 + b), np.sin(a) * (1 + b)) for a in t]), m); s.paint(m, blue, .5, 0, .10, 5); s.paint(s.poly(P(bar)), white, .52, 0, .10, 7); s.paint(s.poly(P([(np.cos(a), np.sin(a)) for a in t])), blue, .5, 0, .10, 5)
        s.paint(s.poly(P([(np.sin(i * np.pi / 5) * (1 if i % 2 == 0 else .382), -np.cos(i * np.pi / 5) * (1 if i % 2 == 0 else .382)) for i in range(10)])), white, .52, 0, .10, 7)
    def text(s, t, at, h, col, flip=False, stencil=False, sp=0., font='DejaVuSans-Bold.ttf', wear=.12, sx=1.):
        f = None
        for q in ([font] + ['LiberationSans-Bold.ttf', 'DejaVuSans-Bold.ttf']):
            try: f = ImageFont.truetype(q, 300); break
            except OSError: pass
        im = Image.new('L', (int(330 * len(t) + 80), 460)); d = ImageDraw.Draw(im); x = 30
        for c in t: d.text((x, 20), c, 255, font=f); x += d.textlength(c, font=f) + sp * 300
        a = np.array(im); ys, xs = np.nonzero(a); a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; H = int(h * s.k); W = int(a.shape[1] * H / a.shape[0] * sx); a = cv2.resize(a, (W, H), interpolation=cv2.INTER_AREA); a = a[:, ::-1] if flip else a
        if stencil: a[:, ::max(1, W // (len(t) * 2))] = a[:, ::max(1, W // (len(t) * 2))]
        cx, cy = s.p(*at); cx, cy = cx // 16 - W // 2, cy // 16 - H // 2; m = s.mask(); y0, y1, x0, x1 = max(0, cy), min(s.h, cy + H), max(0, cx), min(s.w, cx + W); m[y0:y1, x0:x1] = a[y0 - cy:y1 - cy, x0 - cx:x1 - cx]; s.paint(m, col, .55, 0, wear, 11)
    def streaks(s, items, col, k=1):
        """items: x, y, length, width, strength; run along +axis (0 = right, 1 = down)"""
        m = np.zeros((s.h, s.w), np.float32)
        for x, y, L, w, st, ax in items:
            n = 26
            for i in range(n): t = i / n; q = (x + L * t, y) if ax == 0 else (x, y + L * t); cv2.circle(m, s.p(*q), int(w * (.35 + .9 * t) * s.k * 16), float(st * (1 - t) ** 1.4), -1, cv2.LINE_AA, 4)
        m = cv2.GaussianBlur(m, (0, 0), 7) * (.55 + .75 * fbm(s.w, s.h, 60, k)); m = np.clip(m, 0, .92); s.a = s.a * (1 - m[..., None]) + np.array(col[::-1], np.float32) * m[..., None]; s.m *= 1 - .85 * m; s.r = s.r * (1 - m) + .78 * m
    def save(s, n, strength=1.0):
        g = fbm(s.w, s.h, 240, 40); d = noise(s.w, s.h, 3, 44); sc = noise(s.w, s.h // 1, 90, 45); s.r += (g - .5) * .16 + (d - .5) * .05; s.a *= (.90 + .20 * g)[..., None]; grime = np.clip((fbm(s.w, s.h, 90, 47) - .55) * 2.0, 0, 1) * .12; s.a = s.a * (1 - grime[..., None]) + np.array((.03, .04, .05), np.float32) * grime[..., None]; s.r += grime * .3
        z = cv2.GaussianBlur(s.z, (0, 0), .75) + (fbm(s.w, s.h, 130, 60) - .5) * 5.5 * s.bare # slight oil-canning of thin sheet
        gx = cv2.Sobel(z, cv2.CV_32F, 1, 0) * .125 * 1.7 * strength; gy = cv2.Sobel(z, cv2.CV_32F, 0, 1) * .125 * 1.7 * strength; l = np.sqrt(gx ** 2 + gy ** 2 + 1); cv2.imwrite(f'{G}/{n}_n.png', np.dstack([.5 + .5 / l, .5 + gy / l * .5, .5 - gx / l * .5]).__mul__(255).round().astype(np.uint8)); cv2.imwrite(f'{G}/{n}_a.png', np.clip(srgb(s.a) * 255, 0, 255).astype(np.uint8)); ao = np.clip(1 + np.minimum(cv2.GaussianBlur(s.z, (0, 0), 2), 0) * .35, .5, 1); cv2.imwrite(f'{G}/{n}_o.png', np.clip(np.dstack([s.m, np.clip(s.r, .08, 1), ao]) * 255, 0, 255).astype(np.uint8)); print(n)
ALU, LACQ = (.80, .80, .79), (.60, .605, .60); OD, YEL, WHT, BLK, RED = (.040, .042, .024), (.60, .36, .018), (.60, .60, .58), (.012, .012, .013), (.36, .02, .018)
# ================= wings and tail =================
s = Sheet(WS, WS, WPX, LACQ[::-1], .78, .43); cho = lambda e: (wing(1, e)['le'], wing(1, e)['te']); X = lambda e: e * HALF; at = lambda e, c: (X(e), lerp(*cho(e), c))
for up in (1, -1):
    for sd in (1, -1):
        s.ox, s.oy, s.fx = 5.75, 1.25 + (0 if up > 0 else 2.92), sd; V = rng.normal(0, .035, (9, 6)); C = [0, .13, .30, .46, .62, .77, 1.0]; E = [.07, .18, .29, .37, .46, .57, .68, .79, .90, 1.0]
        for i in range(9):
            for j in range(6): m = s.poly([at(E[i], C[j]), at(E[i + 1], C[j]), at(E[i + 1], C[j + 1]), at(E[i], C[j + 1])]).astype(np.float32) / 255 * V[i, j]; s.a *= (1 + m)[..., None]; s.r -= m * 1.2
        sp = [[at(e, c) for e in np.linspace(.06, 1, 12)] for c in (.13, .46, .62)]; rb = [[at(e, c) for c in (.0, .77)] for e in E[1:-1]]; s.lines(sp + rb, .9); s.rivets(sp + rb + [[at(e, c) for c in (.13, .62)] for e in (.125, .235, .33, .415, .515, .625, .735, .845, .95)], .030)
        s.lines([[at(e, .772) for e in np.linspace(.095, .976, 10)]], 1.6, 4); s.lines([[at(e, c) for c in (.772, 1)] for e in (.095, .602, .976)], 1.5, 3); s.rivets([[at(e, c) for e in np.linspace(.1, .595, 6)] for c in (.81, .96)] + [[at(e, c) for e in np.linspace(.61, .97, 6)] for c in (.80, .95)], .026)
        s.lines([[at(a, .905), at(b, .905), at(b, .995)] for a, b in ((.60, .74),)], 1.2) if up > 0 else None
        if up > 0: # gun bay and ammunition doors, filler cap, walkway
            s.lines([[at(.345, .17), at(.463, .17), at(.463, .44), at(.345, .44), at(.345, .17)], [at(.345, .30), at(.463, .30)], [at(.474, .19), at(.565, .19), at(.565, .42), at(.474, .42), at(.474, .19)]], 1.2, 3); t = np.linspace(0, 6.283, 24); c = at(.205, .36); s.lines([[(c[0] + .075 * np.cos(a), c[1] + .075 * np.sin(a)) for a in t]], 1.2, 3); s.paint(s.poly([(c[0] + .05 * np.cos(a), c[1] + .05 * np.sin(a)) for a in t]), RED, .5, 0, .2)
            s.paint(s.poly([at(.062, .16), at(.115, .14), at(.115, .74), at(.062, .76)]), (.02, .02, .021), .85, 0, .16)
            for e in (.36, .40, .44, .50, .54):
                for q in (.185, .425): c = at(e, q); s.lines([[(c[0] + .012 * np.cos(a), c[1] + .012 * np.sin(a)) for a in t[::3]]], .9, 1)
        else: # identification stripes on the lower surface only, as worn from late summer 1944
            for i in range(5): a = .295 + i * .0555; s.paint(s.poly([at(a, -.02), at(a + .0555, -.02), at(a + .0555, 1.0), at(a, 1.0)]), WHT if i % 2 == 0 else BLK, .6, 0, .13, 20 + i)
            s.lines(sp + rb, .5); s.lines([[at(.055, .20), at(.165, .20), at(.165, .60), at(.055, .60)], [at(.165, .20), at(.335, .20), at(.335, .42), at(.165, .42)]], 1.3, 3)
        if (up > 0) == (sd < 0): s.star(at(.735, .42), .43, rot=0)
        g = [(X(e), cho(e)[0] + .02, 1.7 if up > 0 else 1.0, .030, .55, 1) for e in GUNS]; s.streaks(g, (.045, .042, .040), 3 + up)
        s.streaks([(X(.205) + .03, at(.205, .38)[1], .9, .03, .28, 1)] if up > 0 else [(X(e), at(e, .60)[1], .8, .03, .3, 1) for e in (.11, .16, .25)], (.05, .045, .035), 9)
for up in (0, 1):
    s.ox, s.oy, s.fx = 2.15 + 4.35 * up, 5.90 - 4.5, 1; ht = lambda e, c: (e * 2.0, lerp(htail(1, abs(e))['le'], htail(1, abs(e))['te'], c)); L = [[ht(e, c) for e in np.linspace(-1, 1, 14)] for c in (.12, .40)] + [[ht(e * q, c) for c in (0, .65)] for e in (.2, .42, .63, .82) for q in (1, -1)]; s.lines(L, .9); s.rivets(L, .030); s.lines([[ht(e, .66) for e in np.linspace(-1, 1, 14)]], 1.6, 4); s.lines([[ht(q * a, .88), ht(q * b, .88), ht(q * b, 1)] for q in (1, -1) for a, b in ((.08, .52),)], 1.2); m = s.poly([ht(e, .665) for e in np.linspace(-1, 1, 14)] + [ht(e, 1.0) for e in np.linspace(1, -1, 14)]); s.paint(m, (.50, .505, .50), .62, .15, .0)
for sd in (0, 1):
    s.ox, s.oy, s.fx = -2.7 + 3.95 * sd, 7.60 + 1.95, 1; F = lambda e, c: (lerp(fin(e)['le'], fin(e)['te'], c), -fin(e)['h']); L = [[F(e, c) for e in np.linspace(0, 1, 6)] for c in (.16, .42)] + [[F(e, c) for c in (0, .6)] for e in (.18, .42, .66, .86)]; s.lines(L, .9); s.rivets(L, .030); s.lines([[F(e, .605) for e in np.linspace(-.1, 1, 6)]], 1.6, 4); s.paint(s.poly([F(e, .615) for e in np.linspace(-.15, 1, 6)] + [F(e, 1) for e in np.linspace(1, -.15, 6)]), RED if False else (.52, .32, .018), .58, 0, .06); s.lines([[F(.05, .88), F(.42, .88), F(.42, 1)]], 1.0); s.text('413906', (5.42, -.86), .17, BLK, flip=sd == 0, wear=0, sx=.80)
s.save('p51_wing')
# ================= fuselage =================
s = Sheet(FW, FH, FPX, ALU[::-1], 1.0, .27); Zs = [Zs_(f) for f in (-7.25, 1, 41.6, 89.75, 97.7, 127.9, 148, 168, 184, 200, 216, 232, 248, 264, 281, 300, 327)]; CF, CB = Zs[0], Zs[3]; arcs = [0, .16, .34, .56, .80, 1.06, 1.36, 1.72, 2.2]
for sd in (0, 1):
    s.ox, s.oy, s.fx = 3.35, .03 + 2.30 * sd, 1
    for i in range(len(Zs) - 1):
        for j in range(len(arcs) - 1): v = rng.normal(0, .055); m = s.poly([(Zs[i], arcs[j]), (Zs[i + 1], arcs[j]), (Zs[i + 1], arcs[j + 1]), (Zs[i], arcs[j + 1])]).astype(np.float32) / 255; s.a *= (1 + m * v)[..., None]; s.r += m * rng.normal(.02, .055)
    cow = [[(z, 0), (z, 2.2)] for z in (Zs[1], CB, Zs[4])] + [[(CF, a), (CB, a)] for a in (.34, .62, .86, 1.20)] + [[(Zs[2], .34), (Zs[2], 1.6)]]; aft = [[(z, 0), (z, 2.2)] for z in Zs[5:-1]] + [[(Zs[4], a), (Zs[-1], a * .55 if a > .5 else a)] for a in (.18, .56, 1.06, 1.36)]; s.lines(cow, 1.4, 3); s.lines(aft, .9); s.rivets(aft, .026); s.rivets(cow, .075, .02, .9)
    s.lines([[(-2.5, 1.12), (-1.95, 1.12), (-1.95, 1.32), (-2.5, 1.32), (-2.5, 1.12)], [(1.35, .52), (1.72, .52), (1.72, .86), (1.35, .86), (1.35, .52)], [(3.2, .55), (3.5, .55), (3.5, .78), (3.2, .78), (3.2, .55)]], 1.2)
    dots = s.mask(); [cv2.circle(dots, s.p(x, y), int(2.6 * 16), 255, -1, cv2.LINE_AA, 4) for x in np.arange(-2.47, -1.98, .026) for y in np.arange(1.145, 1.31, .026)]; s.paint(dots, (.01, .01, .01), .9, 0); s.z -= dots / 255. * 1.
    s.paint(s.poly([(CF, -.03), (Zs[4], -.03), (Zs[4], .30), (-1.2, .27), (CF, .20)]), OD, .82, 0, .10, 31); s.paint(s.poly([(Zs_(148), -.03), (Zs_(200), -.03), (Zs_(194), .10), (Zs_(148), .16)]), OD, .8, 0, .1, 32)
    s.paint(s.poly([(CF - .01, -.03), (CF + .30, -.03), (CF + .30, 2.3), (CF - .01, 2.3)]), YEL, .5, 0, .10, 33)
    for i in range(5): a = Zs_(206) + i * .235; s.paint(s.poly([(a, .93 - i * .03), (a + .235, .93 - i * .03 - .03), (a + .235, 2.3), (a, 2.3)]), WHT if i % 2 == 0 else BLK, .6, 0, .13, 34 + i)
    s.lines(aft, .5); s.lines(cow, .7); fl = sd == 1; yy = .60
    s.star((Zs_(215), yy), .285); [s.text(t, (z, yy - .01), .52, BLK, flip=sd == 0, wear=.02, sx=.92) for t, z in ((('TQ', Zs_(176)), ('M', Zs_(251))) if sd == 1 else (('M', Zs_(178)), ('TQ', Zs_(253))))]
    s.text('Second Dawn', (-1.45, .40), .115, YEL, font='DejaVuSans-BoldOblique.ttf', wear=0) if sd == 1 else None
    s.streaks([(Zs_(13) + i * .188 + .09, .58, 2.4 - i * .15, .050, .85, 0) for i in range(6)], (.085, .070, .058), 50 + sd); s.streaks([(rng.uniform(-2.2, -.7), rng.uniform(.9, 1.5), rng.uniform(.4, 1.6), .012, rng.uniform(.15, .4), 0) for _ in range(16)], (.030, .024, .018), 55 + sd)
    s.streaks([(rng.uniform(-.4, 4.8), rng.uniform(.2, 1.2), rng.uniform(.15, .5), .008, rng.uniform(.05, .16), 0) for _ in range(40)], (.10, .10, .10), 60 + sd)
# scoop: 0 at the middle of its belly (row 5.92 m), up the side to 1.1 m. Joints at the drawing's stations, access doors to the coolers, spill from their drains
s.ox, s.oy, s.fx = 3.35, 5.92, 1; J = [[(Zs_(f), 0), (Zs_(f), -1.12)] for f in (160, 170, 184, 200, 205)] + [[(Zs_(132), -a), (Zs_(232), -a)] for a in (.42, .80)]; s.lines(J, 1.0); s.rivets(J, .026)
D = [[(Zs_(186), -.10), (Zs_(199), -.10), (Zs_(199), -.38), (Zs_(186), -.38), (Zs_(186), -.10)], [(Zs_(161), -.05), (Zs_(169), -.05), (Zs_(169), -.34), (Zs_(161), -.34), (Zs_(161), -.05)]]; s.lines(D, 1.3, 3); s.rivets(D, .05, .018, .8)
s.streaks([(Zs_(170), -.12, 1.3, .03, .5, 0), (Zs_(166), -.30, 1.0, .015, .35, 0), (Zs_(188), -.22, .9, .02, .3, 0)] + [(rng.uniform(1.2, 2.6), -rng.uniform(.05, .9), rng.uniform(.2, .6), .008, rng.uniform(.08, .22), 0) for _ in range(14)], (.05, .04, .03), 71)
s.save('p51_fus')
# rubber, blade, hub are plain materials set in the game
a = [cv2.imread(f'{G}/{n}_a.png') for n in ('p51_wing', 'p51_fus')]; cv2.imwrite('/tmp/p.jpg', np.vstack([cv2.resize(a[0], (1400, 1400), interpolation=3), cv2.resize(a[1], (1400, 700), interpolation=3)]))
