#!/usr/bin/env python3
"""The app icon: tools/icon.py drawing.png  (drawing by game/tools/icon.gd). Writes game/icon.png, game/icon.ico and media/icon.png.
Small sizes get plain shapes, because ribs and rivets turn to mush below 64 pixels."""
import sys, io, struct, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
R = Image.open(sys.argv[1]).convert("RGBA"); N = 1024; CY = (76, 199, 230); RED = (232, 38, 32); M = 936; H = M // 2
def plate():
    y, x = np.mgrid[0:N, 0:N] / N; t = np.clip(np.hypot(x - .5, y - .42) / .75, 0, 1)[..., None]; a = np.array([30, 58, 92.]) * (1 - t) + np.array([7, 12, 24.]) * t; im = Image.fromarray(a.astype(np.uint8)).convert("RGBA")
    m = Image.new("L", (N * 2, N * 2)); ImageDraw.Draw(m).rounded_rectangle([8, 8, N * 2 - 9, N * 2 - 9], 400, fill=255); im.putalpha(m.resize((N, N), Image.LANCZOS)); return im
def rim(im, w): d = Image.new("RGBA", (N * 2, N * 2)); ImageDraw.Draw(d).rounded_rectangle([8 + w, 8 + w, N * 2 - 9 - w, N * 2 - 9 - w], 400 - w, outline=CY + (255,), width=w * 2); im.alpha_composite(d.resize((N, N), Image.LANCZOS)); return im
al = np.asarray(R.getchannel("A")); rgb = np.asarray(R.convert("RGB")).astype(np.float32); k = np.array(Image.fromarray(al).resize((M, M), Image.LANCZOS)); at = (N - M) // 2
def half(cut=45): # the finished side, mirrored: a clean shape of the whole aircraft
    q = cv2.morphologyEx((k > cut).astype(np.uint8) * 255, cv2.MORPH_CLOSE, np.ones((25, 25), np.uint8)); q[:, H + 2:] = 0; return cv2.bitwise_or(q, q[:, ::-1])
def full():
    im = plate(); c, _ = cv2.findContours(half(120), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); ln = np.zeros((M, M), np.uint8); cv2.drawContours(ln, c, -1, 255, 5, cv2.LINE_AA); ln[:, :H + 4] = 0; im.paste(CY, (at, at), Image.fromarray(ln).point(lambda v: int(v * .75))); P = R.resize((M, M), Image.LANCZOS); b = np.asarray(P).copy(); b[..., :3] = np.clip(b[..., :3] * 1.12 + 6, 0, 255); P = Image.fromarray(b); g = Image.new("RGBA", (N, N)); g.paste(Image.new("RGBA", P.size, CY + (255,)), (at, at), P.getchannel("A").point(lambda v: int(v * .55))); im.alpha_composite(g.filter(ImageFilter.GaussianBlur(20))); im.alpha_composite(P, (at, at)); a = plate().getchannel("A"); im.putalpha(a); return rim(im, 11)
def plain(px):
    both = half()
    both = cv2.dilate(both, np.ones((max(3, 520 // px),) * 2, np.uint8)); im = plate(); m = Image.fromarray(both); L = Image.new("L", m.size); L.paste(m.crop((0, 0, H, M)), (0, 0)); Q = Image.new("L", m.size); Q.paste(m.crop((H, 0, M, M)), (H, 0))
    im.paste((240, 245, 250), (at, at), L); im.paste(CY, (at, at), Q); d = ImageDraw.Draw(im); w = 34 if px > 20 else 0
    if w: d.ellipse([N / 2 - w, 95 - w * .2, N / 2 + w, 95 + w * 1.8], fill=RED)
    return rim(im, 11 if px > 24 else 0) if px > 24 else im
big = full(); big.resize((512, 512), Image.LANCZOS).save("media/icon.png"); big.resize((256, 256), Image.LANCZOS).save("game/icon.png"); out = []
for s in (256, 128, 64, 48, 32, 24, 16): out.append((s, (big if s >= 64 else plain(s)).resize((s, s), Image.LANCZOS)))
data = []; # an .ico is a small index with one PNG for each size
for s, im in out: b = io.BytesIO(); im.save(b, "PNG"); data.append(b.getvalue())
o = 6 + 16 * len(out); h = struct.pack("<HHH", 0, 1, len(out))
for (s, _), b in zip(out, data): h += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(b), o); o += len(b)
open("game/icon.ico", "wb").write(h + b"".join(data)); S = Image.new("RGB", (900, 300), (58, 60, 66)); x = 10
for s, im in out: S.paste(im, (x, 20), im); x += s + 14
S.save("/tmp/icons.png"); print("icon", [s for s, _ in out])
