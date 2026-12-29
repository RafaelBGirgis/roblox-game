"""Draws the numbers of world_map.luau as a map.   python3 world_map.py /tmp/world.txt map.png [scale] [labels]"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

COLORS = dict(g=(140, 190, 92), l=(96, 160, 84), d=(206, 196, 104), f=(74, 122, 66), m=(120, 118, 84), s=(240, 216, 158),
              r=(214, 132, 84), k=(168, 88, 62), o=(142, 134, 132), w=(246, 250, 255), p=(226, 196, 140), b=(58, 132, 158), c=(204, 200, 172))
path, out, scale = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 3
lines = open(path).read().split("\n")
x0, z0, step, w, h = (int(float(v)) for v in lines[0].split())
heights = np.zeros((h, w), np.float32); ground = np.zeros((h, w, 3), np.float32)
for r, line in enumerate(lines[1:h + 1]):
    for c, cell in enumerate(line.split(" ")):
        heights[r, c] = float(cell[:-2]) / 10; ground[r, c] = COLORS[cell[-2]]
size = (w * scale, h * scale)
def up(a): return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize(size, Image.BICUBIC))
H = up(heights); C = np.stack([up(ground[..., i]) for i in range(3)], -1)
gy, gx = np.gradient(H, step / scale)
light = np.clip(0.80 + (-(gx + gy) * -0.0 + (gx + gy)) * 0.55, 0.42, 1.35)[..., None]
img = np.clip(C * light, 0, 255)
depth = np.clip((-6 - H) / 38, 0, 1)[..., None]
sea = np.array([112, 206, 214]) * (1 - depth) + np.array([42, 120, 168]) * depth
img = np.where(H[..., None] < -6, sea * 0.88 + img * 0.12, img)
im = Image.fromarray(img.astype(np.uint8)); d = ImageDraw.Draw(im, "RGBA")
def px(x, z): return ((x - x0) / step * scale, (z - z0) / step * scale)
f = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(s * scale / 3))
def text(x, z, s, size, fill=(255, 255, 255)):
    d.text(px(x, z), s, font=f(size), fill=fill, anchor="mm", stroke_width=max(2, scale), stroke_fill=(34, 44, 58))
if "labels" in sys.argv:
    for name, x, z in [("Waking Meadow", 0, -190), ("Weeping Fen", -1230, 130), ("Frostcrown", 1290, -190), ("Windy Downs", -1330, 1180),
                       ("Giants' Rest", 250, 1210), ("Elderwood", 1450, 1350), ("Red Steps", -930, 2190), ("Coral Shallows", 690, 2830)]:
        text(x, z, name, 42)
    a, b = px(-480, -480), px(480, 480); d.ellipse([*a, *b], outline=(255, 255, 255, 230), width=scale)
    text(0, 395, "the whole old island", 23)
    a, b = px(0, 0); d.ellipse([a - 3 * scale, b - 3 * scale, a + 3 * scale, b + 3 * scale], fill=(255, 220, 90), outline=(34, 44, 58), width=scale // 2)
    text(0, 62, "you start here", 22, (255, 226, 120))
im.save(out)
