#!/usr/bin/env python3
"""216 pictures of the aircraft against the horizon, for the 'live' Discord picture: 24 banks x 9 pitches.
Own drawing. Usage: tools/attitudes.py out_folder. Names must match Presence.attitude()."""
import sys, os, math, numpy as np, cv2
out = sys.argv[1]; os.makedirs(out, exist_ok=True); S = 512; K = 2; N = S * K; AA = cv2.LINE_AA
def poly(im, pts, col): cv2.fillPoly(im, [np.round(np.array(pts) * 16).astype(np.int32)], col, AA, 4)
def lathe(r, n=20): return [(r * math.cos(a), r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, n)]
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); xx = (xx - N / 2) / N; yy = (yy - N / 2) / N
for b in range(24):
    bank = math.radians(b * 15); c, s = math.cos(bank), math.sin(bank)
    for p in range(9):
        up = (p - 4) * 20 / 50.0 * .62                                   # how far the horizon has dropped
        d = yy - up; t = np.clip(np.abs(d) / .9, 0, 1)[..., None]; sky = np.array([200, 160, 110.]) * (1 - t) + np.array([120, 70, 34.]) * t; land = np.array([120, 150, 120.]) * (1 - t) + np.array([50, 80, 62.]) * t
        im = np.where(d[..., None] < 0, sky, land).astype(np.uint8); y0 = int((up + .5) * N)
        if 0 < y0 < N: cv2.line(im, (0, y0), (N, y0), (225, 215, 200), 3, AA)
        for k in (1, 2, 3, 5, 8, 13): # fields in perspective
            y = int(y0 + 13 * k * k * K / 2)
            if 0 < y < N and y0 < N: cv2.line(im, (0, y), (N, y), (92, 118, 96), 2, AA)
        k = N * .40; P = lambda L: [(N / 2 + (x * c - y * s) * k, N / 2 + (x * s + y * c) * k) for x, y in L] # seen from behind; y down
        for q in (-1, 1): poly(im, P([(q * .10, .10), (q * 1.02, .005), (q * 1.02, .028), (q * .10, .165)]), (222, 224, 226)); poly(im, P([(q * .10, .140), (q * 1.02, .021), (q * 1.02, .028), (q * .10, .165)]), (140, 146, 150)); poly(im, P([(q * .04, -.055), (q * .36, -.058), (q * .36, -.044), (q * .04, -.030)]), (206, 208, 212))
        poly(im, P([(x * .125, y * .17 + .02) for x, y in lathe(1)]), (196, 199, 204)); poly(im, P([(x * .085, y * .11 - .115) for x, y in lathe(1)]), (150, 120, 84)); poly(im, P([(x * .09, y * .075 + .175) for x, y in lathe(1)]), (92, 96, 102)); poly(im, P([(-.014, -.02), (-.012, -.42), (.012, -.42), (.014, -.02)]), (236, 238, 240)); poly(im, P([(-.012, -.36), (-.012, -.42), (.012, -.42), (.012, -.36)]), (40, 180, 240))

        cv2.imwrite(f"{out}/b{b:02d}_p{p}.png", cv2.resize(im, (S, S), interpolation=cv2.INTER_AREA))
