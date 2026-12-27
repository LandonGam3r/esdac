#!/usr/bin/env python3
"""The moving intro for Discord: tools/intro.py frames_folder out.gif
The frames come from the real model: tools/logo.sh does both steps. 320 x 320, 20 pictures a second, the last one held.
Beats: the aircraft rolls in, five rounds put the letters down, a red line, the words, a sweep of light."""
import sys, math, random, glob, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1:3]; S, K, DT, HOLD = 320, 3, 50, 2600; N = S * K; FPS = 60; random.seed(51)
FONT = next(iter(glob.glob("/usr/share/fonts/**/Montserrat[[]wght[]].ttf", recursive=True)), None) or sys.exit("The Montserrat font is needed")
BG = (7, 11, 20); INK = (240, 245, 250); RED = (232, 38, 32); BLUE = (74, 158, 255); ACCENT = (76, 199, 230)
def font(px, w): f = ImageFont.truetype(FONT, round(px * K)); f.set_variation_by_axes([w]); return f
ease = lambda t: 1 - (1 - min(max(t, 0), 1)) ** 3
mix = lambda a, b, t: tuple(round(x + (y - x) * t) for x, y in zip(a, b))
planes = [cv2.resize(cv2.cvtColor(cv2.imread(p), cv2.COLOR_BGR2RGB), (N, N), interpolation=cv2.INTER_CUBIC) for p in sorted(glob.glob(src + "/f*.png"))]
F1, F2, F3 = font(57, 900), font(25, 800), font(13.5, 600); BASE = 243 * K
def spread(text, f, gap, cx): # x of every letter, centred
    w = [f.getlength(c) for c in text]; x = cx - (sum(w) + gap * K * (len(text) - 1)) / 2; o = []
    for c, q in zip(text, w): o.append(x); x += q + gap * K
    return o
L = "ESDAC"; DOT = 5.4 * K; w = [F1.getlength(c) for c in L]; gap = 13.5 * K; x0 = (N - sum(w) - gap * 5 + 3 * K) / 2; LX = []
for q in w: LX.append(x0); x0 += q + gap
DX = [x + q + 5.6 * K for x, q in zip(LX, w)]; DY = BASE - DOT
HIT = [18, 21, 24, 27, 30]; T2, X2 = "AI RESEARCH", None; X2 = spread(T2, F2, 2.0, N / 2); T3 = "APPLICATION"; X3 = spread(T3, F3, 5.2, N / 2)
sparks = [[(random.uniform(-math.pi, 0), random.uniform(3, 11)) for _ in range(11)] for _ in L]; GUN = [(88, 131), (206, 143)]
def frame(i):
    im = Image.new("RGB", (N, N), BG); d = ImageDraw.Draw(im); t = ease(i / 14) # frame of a drawing, with stations
    m = 8 * K; r = N - m; q = (N / 2 - m) * t; d.line([(N / 2 - q, m), (N / 2 + q, m)], ACCENT, 2 * K); d.line([(N / 2 - q, r), (N / 2 + q, r)], ACCENT, 2 * K)
    if t > .55: z = (t - .55) / .45 * (r - m) / 2; [d.line([(x, N / 2 - z), (x, N / 2 + z)], ACCENT, 2 * K) for x in (m, r)]
    for k in range(21):
        x = m + (r - m) * k / 20
        if abs(x - N / 2) < q: d.line([(x, m), (x, m + (8 if k % 5 == 0 else 4) * K)], ACCENT, K)
    if 1 <= i < 17: # rushing air
        random.seed(i // 2)
        for _ in range(26):
            a = random.uniform(0, 2 * math.pi); r0 = random.uniform(40, 150) + i * 3; l = 10 + i * 2.2; c = mix(BG, (90, 130, 170), .55 * math.sin(math.pi * i / 17)); cx, cy = N / 2, 115 * K
            d.line([(cx + math.cos(a) * r0 * K, cy + math.sin(a) * r0 * K), (cx + math.cos(a) * (r0 + l) * K, cy + math.sin(a) * (r0 + l) * K)], c, K)
    a = np.asarray(im).copy(); hit = next((3 - (i - h) for h in HIT if 0 <= i - h < 3), 0); p = np.roll(planes[min(i, len(planes) - 1)], ((-38 + hit * (-1) ** i) * K, (-6 + hit) * K), (0, 1)).copy(); p[-60 * K:] = 0 # every hit shakes the picture
    if SWEEP <= i < SWEEP + 12: # light runs over aircraft and letters
        x = (i - SWEEP + .5) / 12 * (N * 1.5) - N * .25; xx = np.arange(N, dtype=np.float32)[None] - (np.arange(N, dtype=np.float32)[::-1, None] - N / 2) * .35; glow = 1 + 1.1 * np.exp(-((xx - x) / (22 * K)) ** 2); p = cv2.convertScaleAbs(p * glow[..., None])
    a = 255 - cv2.multiply(255 - a, 255 - p, scale=1 / 255)
    if 15 <= i < 19: k = i - 15; ov = np.zeros_like(a); cv2.circle(ov, (N // 2, 112 * K), int((30 + 62 * k) * K), (150, 205, 235), int((9 - 2 * k) * K), cv2.LINE_AA); a = cv2.addWeighted(a, 1, ov, .9 - .22 * k, 0)
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    for n, h in enumerate(HIT):
        k = i - h
        if -2 <= k < 0: # the round on its way
            g = GUN[n % 2]; s0, s1 = [(0, .45), (.4, 1)][k + 2]; e = (DX[n], DY); q = lambda s: (g[0] * K + (e[0] - g[0] * K) * s, g[1] * K + (e[1] - g[1] * K) * s); d.line([q(s0), q(s1)], (255, 190, 90), 3 * K); d.line([q((s0 + s1) / 2), q(s1)], (255, 245, 215), 2 * K)
            f = g; rr = 7 * K; d.ellipse([f[0] * K - rr, f[1] * K - rr, f[0] * K + rr, f[1] * K + rr], fill=(255, 226, 150))
        if k < 0: continue
        z = [1.55, 1.18, .95, 1.0][min(k, 3)]; ly = Image.new("RGBA", (int(w[n]) + 12 * K, 90 * K), (0, 0, 0, 0)); ImageDraw.Draw(ly).text((6 * K, 74 * K), L[n], font=F1, fill=(INK if k > 1 else (255, 255, 255)) + (255,), anchor="ls")
        if z != 1: ly = ly.resize((int(ly.width * z), int(ly.height * z)), Image.BICUBIC)
        if k == 0: ly.putalpha(ly.getchannel("A").point(lambda v: v * .7))
        cx = LX[n] + w[n] / 2; im.paste(ly, (round(cx - ly.width / 2), round(BASE - 20 * K - (74 - 20) * K * z)), ly); d = ImageDraw.Draw(im)
        rr = DOT * [2.3, 1.7, 1.2, 1][min(k, 3)]; d.ellipse([DX[n] - rr, DY - rr, DX[n] + rr, DY + rr], fill=[(255, 240, 200), (255, 150, 70), RED, RED][min(k, 3)])
        if k < 5:
            for an, v in sparks[n]: x, y = DX[n] + math.cos(an) * v * k * K, DY + (math.sin(an) * v * k + .9 * k * k) * K; d.line([(x, y), (x + math.cos(an) * v * .7 * K, y + math.sin(an) * v * .7 * K)], mix((255, 220, 140), BG, k / 5), K + 1)
    t = ease((i - 32) / 6); q = 139 * K * t
    if t: d.rectangle([N / 2 - q, 254 * K, N / 2 + q, 257.4 * K], fill=RED)
    for n, c in enumerate(T2):
        t = ease((i - 34 - n * .7) / 5)
        if t: d.text((X2[n], (285 + 14 * (1 - t)) * K), c, font=F2, fill=mix(BG, mix(BLUE, INK, max(0, t * 2 - 1)), min(1, t * 1.6)), anchor="ls")
    t = min(1, max(0, (i - 44) / 5))
    if t: [d.text((x, 303 * K), c, font=F3, fill=mix(BG, BLUE, t), anchor="ls") for x, c in zip(X3, T3)]
    if SWEEP <= i < SWEEP + 12:
        a = np.asarray(im).copy(); y0 = 190 * K; b = a[y0:252 * K]; mask = (b.min(2) > 200)[..., None]; g = np.exp(-((xx[y0:252 * K] - x) / (15 * K)) ** 2)[..., None]; b[:] = np.where(mask, b * (1 - g) + np.array(BLUE) * g, b).astype(np.uint8); im = Image.fromarray(a)
    return Image.fromarray(cv2.resize(np.asarray(im), (S, S), interpolation=cv2.INTER_AREA))
SWEEP = 47; fr = [frame(i) for i in range(FPS)]
pal = Image.new("RGB", (S * 4, S * 3)); [pal.paste(fr[k], (S * (j % 4), S * (j // 4))) for j, k in enumerate([6, 12, 16, 18, 21, 25, 31, 36, 42, 50, 54, 59])]
pal = pal.quantize(255, Image.MEDIANCUT, dither=Image.NONE); q = [f.quantize(palette=pal, dither=Image.NONE) for f in fr]
q[0].save(out, save_all=True, append_images=q[1:], duration=[DT] * (FPS - 1) + [HOLD], loop=0, optimize=False, disposal=1)
fr[-1].save(out.replace(".gif", "-last.png")) if len(sys.argv) > 3 else None
import os; print("intro", out, FPS, "pictures,", os.path.getsize(out) // 1024, "KB")
