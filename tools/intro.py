#!/usr/bin/env python3
"""The moving intro for Discord: tools/intro.py frames_folder out.gif
The frames and phases.json come from game/tools/intro.gd; tools/logo.sh does both steps. This adds the drawing's border and the name. 320 x 320."""
import sys, math, random, glob, json, os, subprocess, tempfile, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1:3]; S, K, FPS, HOLD = 320, 3, 15, 3200; N = S * K; random.seed(51); ph = json.load(open(src + "/phases.json")); A, FR = ph["at"], ph["total"]
FONT = next(iter(glob.glob("/usr/share/fonts/**/Montserrat[[]wght[]].ttf", recursive=True)), None) or sys.exit("The Montserrat font is needed")
BG = (7, 11, 20); INK = (240, 245, 250); RED = (232, 38, 32); ACCENT = (76, 199, 230)
f = ImageFont.truetype(FONT, 57 * K); f.set_variation_by_axes([900]); ease = lambda t: 1 - (1 - min(max(t, 0), 1)) ** 3; mix = lambda a, b, t: tuple(round(x + (y - x) * t) for x, y in zip(a, b))
BASE = 292 * K; L = "ESDAC"; DOT = 5.4 * K; w = [f.getlength(c) for c in L]; gap = 13.5 * K; x0 = (N - sum(w) - gap * 5 + 3 * K) / 2; LX = []
for q in w: LX.append(x0); x0 += q + gap
DX = [x + q + 5.6 * K for x, q in zip(LX, w)]; DY = BASE - DOT; HIT = [A["name"] + 2 + 2 * k for k in range(5)]
sparks = [[(random.uniform(-math.pi, 0), random.uniform(3, 11)) for _ in range(11)] for _ in L]
def frame(i):
    p = cv2.cvtColor(cv2.imread(f"{src}/f{i:03d}.png"), cv2.COLOR_BGR2RGB); p = cv2.resize(p, (N, N), interpolation=cv2.INTER_CUBIC); hit = next((2 - (i - h) for h in HIT if 0 <= i - h < 2), 0)
    if hit: p = np.roll(p, (hit * (-1) ** i * K, hit * K), (0, 1))
    a = 255 - cv2.multiply(255 - p, 255 - np.full_like(p, BG), scale=1 / 255); im = Image.fromarray(a); d = ImageDraw.Draw(im)
    t = ease((i + 1) / 9); m = 8 * K; r = N - m; q = (N / 2 - m) * t; d.line([(N / 2 - q, m), (N / 2 + q, m)], ACCENT, 2 * K); d.line([(N / 2 - q, r), (N / 2 + q, r)], ACCENT, 2 * K) # frame of a drawing, with stations
    if t > .55: z = (t - .55) / .45 * (r - m) / 2; [d.line([(x, N / 2 - z), (x, N / 2 + z)], ACCENT, 2 * K) for x in (m, r)]
    for k in range(21):
        x = m + (r - m) * k / 20
        if abs(x - N / 2) < q: d.line([(x, m), (x, m + (8 if k % 5 == 0 else 4) * K)], ACCENT, K)
    for n, h in enumerate(HIT):
        k = i - h
        if k < 0: continue
        z = [1.55, 1.18, .95, 1.0][min(k, 3)]; ly = Image.new("RGBA", (int(w[n]) + 12 * K, 90 * K), (0, 0, 0, 0)); ImageDraw.Draw(ly).text((6 * K, 74 * K), L[n], font=f, fill=(INK if k > 1 else (255, 255, 255)) + (255,), anchor="ls")
        if z != 1: ly = ly.resize((int(ly.width * z), int(ly.height * z)), Image.BICUBIC)
        if k == 0: ly.putalpha(ly.getchannel("A").point(lambda v: v * .7))
        cx = LX[n] + w[n] / 2; im.paste(ly, (round(cx - ly.width / 2), round(BASE - 20 * K - 54 * K * z)), ly); d = ImageDraw.Draw(im); rr = DOT * [2.3, 1.7, 1.2, 1][min(k, 3)]; d.ellipse([DX[n] - rr, DY - rr, DX[n] + rr, DY + rr], fill=[(255, 240, 200), (255, 150, 70), RED, RED][min(k, 3)])
        if k < 5:
            for an, v in sparks[n]: x, y = DX[n] + math.cos(an) * v * k * K, DY + (math.sin(an) * v * k + .9 * k * k) * K; d.line([(x, y), (x + math.cos(an) * v * .7 * K, y + math.sin(an) * v * .7 * K)], mix((255, 220, 140), BG, k / 5), K + 1)
    a = cv2.resize(np.asarray(im), (S, S), interpolation=cv2.INTER_AREA); u = i - A["name"] # the round passes the camera: a flash
    if -1 <= u < 3: a = cv2.addWeighted(a, 1, np.full_like(a, (255, 236, 205)), [.22, .45, .22, .08][u + 1], 0)
    return a
T = tempfile.mkdtemp(); fr = [i for i in range(FR) if os.path.exists(f"{src}/f{i:03d}.png")]
for j, i in enumerate(fr): cv2.imwrite(f"{T}/{j:03d}.png", cv2.cvtColor(frame(i), cv2.COLOR_RGB2BGR))
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", T + "/%03d.png", "-filter_complex", "split[a][b];[a]palettegen=max_colors=200:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle", "-final_delay", str(HOLD // 10), "-loop", "0", out], check=True)
subprocess.run(["rm", "-r", T]); print("intro", out, len(fr), "pictures,", os.path.getsize(out) // 1024, "KB")
