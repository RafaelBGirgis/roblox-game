"""Paints the map of the world on parchment, from the land as the game measures it.

    lune run tests/preview/map_land.luau /tmp/ui/land.json && python3 art/ui/map.py /tmp/ui     (needs numpy, scipy, Pillow)

To be run again whenever the land, its roads or its rivers change. pack.py takes the picture along as a sheet of its own.
"""
import json, math, random, sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

folder = sys.argv[1]
land = json.load(open(f"{folder}/land.json"))
WIDE = 720
HIGH = round(WIDE / land["Ratio"])
OVER = 2  # drawn larger, for smooth ink
W, H = WIDE * OVER, HIGH * OVER
rng, dice = np.random.default_rng(5), random.Random(5)
INK = np.array((74, 47, 28), float)

GROUNDS = ["Sea", "Shoal", "Grass", "Fen", "Rest", "Dry", "Forest", "Mud", "Sand", "Red", "Rock", "Snow"]
WASH = dict(
    Sea=(150, 184, 176), Shoal=(178, 204, 188), Grass=(176, 190, 112), Fen=(144, 170, 122), Rest=(198, 200, 138), Dry=(222, 198, 118),
    Forest=(124, 152, 92), Mud=(158, 150, 104), Sand=(236, 212, 158), Red=(212, 142, 96), Rock=(182, 168, 148), Snow=(240, 234, 220),
)


def clouds(size, seed, octaves=3):
    """Soft noise between -1 and 1; `size` is that of its largest spots."""
    r, out = np.random.default_rng(seed), np.zeros((H, W))
    for k in range(octaves):
        cell = max(2, size / 2**k)
        grid = r.uniform(-1, 1, (int(H / cell) + 3, int(W / cell) + 3))
        out += nd.zoom(grid, (H / (grid.shape[0] - 1), W / (grid.shape[1] - 1)), order=1)[:H, :W] * 0.55**k
    return out / 1.8


# The squares of the land, then their edges softened and shaken as a hand would draw them
kind = np.zeros((land["Rows"], land["Columns"]), int)
light = np.zeros_like(kind, float)
for t in land["Tiles"]:
    where = np.s_[t["Y"] : t["Y"] + t["H"], t["X"] : t["X"] + t["W"]]
    kind[where] = GROUNDS.index(t["Ground"])
    light[where] = 2 - t["Shade"]
yy, xx = np.mgrid[0:H, 0:W].astype(float)
cell = W / land["Columns"]
at = [(yy / (H / land["Rows"])) - 0.5 + clouds(60, 1) * 0.9, (xx / cell) - 0.5 + clouds(60, 2) * 0.9]
share = np.stack([nd.map_coordinates(nd.gaussian_filter((kind == g).astype(float), 0.75), at, order=1, mode="nearest") for g in range(len(GROUNDS))])
ground = share.argmax(0)
hill = nd.map_coordinates(nd.gaussian_filter(light, 1.1), at, order=1, mode="nearest")
wet = ground <= 1

wash = np.array([WASH[g] for g in GROUNDS], float)
flat = wash[ground]
soft = np.stack([nd.gaussian_filter(flat[..., c], 5) for c in range(3)], -1)
page = np.where(wet[..., None], soft, flat * 0.7 + soft * 0.3)
# Colour gathers where a wash ends
for g in range(2, len(GROUNDS)):
    inside = ground == g
    if inside.any():
        far = nd.distance_transform_edt(inside)
        page -= (np.exp(-far / 7) * inside)[..., None] * np.array((26, 28, 26))
page += (hill * 16 * ~wet)[..., None]
page += (clouds(150, 3) * 11)[..., None] + (clouds(14, 4, 2) * 5)[..., None]


def ink(mask, strength=1.0):
    global page
    a = np.clip(mask, 0, 1)[..., None] * strength
    page = page * (1 - a) + INK * a


# Lines that follow the coast out to sea, fainter and fainter
off = nd.distance_transform_edt(wet)
for far, strength in ((9, 0.42), (19, 0.28), (31, 0.18), (45, 0.1)):
    ink(np.exp(-(((off - far - clouds(50, 7) * 2) / 1.1) ** 2)) * wet, strength)

draw_on = Image.new("L", (W, H), 0)
pen = ImageDraw.Draw(draw_on)
colour = Image.new("RGBA", (W, H), (0, 0, 0, 0))
brush = ImageDraw.Draw(colour)


def ends(line):
    x, y, turn = line["X"] * W, line["Y"] * H, math.radians(line["Turn"])
    dx, dy = math.cos(turn) * line["Long"] * W / 2, math.sin(turn) * line["Long"] * W / 2
    return (x - dx, y - dy), (x + dx, y + dy)


ways = Image.new("L", (W, H), 0)
way = ImageDraw.Draw(ways)
for line in land["Rivers"]:
    way.line(ends(line), 255, 22)
river = Image.new("L", (W, H), 0)
stroke = ImageDraw.Draw(river)
for line in land["Rivers"]:
    a, b = ends(line)
    stroke.line((a, b), 255, 13)
    for p in (a, b):
        stroke.ellipse((p[0] - 6.5, p[1] - 6.5, p[0] + 6.5, p[1] + 6.5), 255)
flow = nd.gaussian_filter(np.asarray(river, float) / 255, 3)
body = np.clip((flow - 0.4) * 6, 0, 1) * ~wet
rim = np.clip(1 - np.abs(flow - 0.42) * 7, 0, 1) * ~wet
page = page * (1 - body[..., None]) + np.array((150, 188, 180.0)) * body[..., None]
ink(rim, 0.5)

# Roads: a pale track with ink dashes
track = Image.new("L", (W, H), 0)
stroke = ImageDraw.Draw(track)
for line in land["Roads"]:
    a, b = ends(line)
    stroke.line((a, b), 255, 8)
    way.line((a, b), 255, 22)
road = nd.gaussian_filter(np.asarray(track, float) / 255, 2)
page += np.clip(road * 1.4, 0, 1)[..., None] * (np.array((247, 230, 188.0)) - page) * 0.85
dashes = Image.new("L", (W, H), 0)
stroke = ImageDraw.Draw(dashes)
for line in land["Roads"]:
    a, b = ends(line)
    long = math.dist(a, b)
    for k in range(int(long // 15) + 1):
        s, e = k * 15 / max(long, 1), min(1, (k * 15 + 8) / max(long, 1))
        if s < 1:
            stroke.line((a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * s, a[0] + (b[0] - a[0]) * e, a[1] + (b[1] - a[1]) * e), 255, 4)
ink(np.asarray(dashes.filter(ImageFilter.GaussianBlur(0.8)), float) / 255, 0.7)

# The coast itself
dry = nd.gaussian_filter((~wet).astype(float), 1.6)
ink(np.clip(1 - np.abs(dry - 0.5) * 2.4, 0, 1), 0.92)

taken = np.asarray(ways) > 0
inland = nd.distance_transform_edt(~wet)


def shaky(points, thick=3):
    pen.line([(x + dice.uniform(-0.7, 0.7), y + dice.uniform(-0.7, 0.7)) for x, y in points], 255, thick, joint="curve")


def tree(x, y, s):
    brush.ellipse((x - s * 0.5, y - s * 1.25, x + s * 0.5, y - s * 0.25), (98, 128, 72, 230))
    brush.pieslice((x - s * 0.5, y - s * 1.25, x + s * 0.5, y - s * 0.25), -70, 110, (76, 104, 58, 230))
    pen.arc((x - s * 0.5, y - s * 1.25, x + s * 0.5, y - s * 0.25), 0, 360, 235, 3)
    shaky([(x, y - s * 0.25), (x, y + s * 0.08)], 4)


def pine(x, y, s):
    pts = [(x, y - s * 1.4), (x + s * 0.42, y - s * 0.1), (x - s * 0.42, y - s * 0.1)]
    brush.polygon(pts, (82, 112, 66, 235))
    brush.polygon([pts[0], pts[1], (x, y - s * 0.1)], (62, 90, 54, 235))
    shaky(pts + pts[:1])
    shaky([(x, y - s * 0.1), (x, y + s * 0.1)], 4)


def peak(x, y, s, snow, rock):
    a, b, c = (x - s, y), (x + dice.uniform(-0.15, 0.1) * s, y - s * 1.35), (x + s * 0.95, y)
    mid = (x + s * 0.12, y)
    brush.polygon((a, b, c), rock + (255,))
    brush.polygon((b, c, mid), tuple(int(v * 0.76) for v in rock) + (255,))
    if snow:
        brush.polygon((b, (b[0] - s * 0.4, b[1] + s * 0.56), (b[0] - s * 0.1, b[1] + s * 0.42), (b[0] + s * 0.1, b[1] + s * 0.6), (b[0] + s * 0.4, b[1] + s * 0.58)), (252, 249, 240, 255))
    shaky([a, b, c], 4)
    for k in range(3):
        t = 0.42 + k * 0.2
        shaky([(b[0] + (c[0] - b[0]) * t, b[1] + (c[1] - b[1]) * t), (b[0] + (c[0] - b[0]) * t - s * 0.24, b[1] + (c[1] - b[1]) * t + s * 0.2)], 2)


def mesa(x, y, s):
    pts = [(x - s, y), (x - s * 0.72, y - s * 0.85), (x + s * 0.6, y - s * 0.9), (x + s * 0.95, y)]
    brush.polygon(pts, (216, 138, 90, 255))
    brush.polygon([(x + s * 0.2, y), (x + s * 0.25, y - s * 0.88), pts[2], pts[3]], (174, 100, 64, 255))
    shaky(pts, 4)
    shaky([(x - s * 0.82, y - s * 0.52), (x + s * 0.72, y - s * 0.55)], 2)


def tuft(x, y, s):
    for d in (-0.4, 0, 0.4):
        shaky([(x + d * s * 0.5, y), (x + d * s, y - s * (0.75 - abs(d) * 0.5))], 3)


def reed(x, y, s):
    for d in (-0.35, 0.05, 0.4):
        shaky([(x + d * s, y), (x + d * s * 1.2, y - s * (1 - abs(d) * 0.6))], 3)
    shaky([(x - s * 0.8, y + 3), (x + s * 0.8, y + 3)], 2)


def dune(x, y, s):
    pen.arc((x - s, y - s * 0.6, x + s, y + s * 0.6), 200, 335, 190, 3)


def hillock(x, y, s):
    pen.arc((x - s, y - s * 0.75, x + s, y + s * 0.75), 190, 350, 200, 3)


SIGNS = dict(
    Forest=(28, 26, lambda x, y: (pine if dice.random() < 0.6 else tree)(x, y, dice.uniform(23, 30))),
    Snow=(66, 52, lambda x, y: peak(x, y, dice.uniform(24, 38), True, (190, 182, 172))),
    Rock=(62, 48, lambda x, y: peak(x, y, dice.uniform(20, 28), False, (176, 160, 138))),
    Red=(70, 54, lambda x, y: mesa(x, y, dice.uniform(20, 32))),
    Fen=(54, 34, lambda x, y: reed(x, y, dice.uniform(15, 20)) if dice.random() < 0.75 else tree(x, y, 24)),
    Dry=(60, 34, lambda x, y: tuft(x, y, dice.uniform(13, 18)) if dice.random() < 0.7 else dune(x, y, 24)),
    Grass=(78, 40, lambda x, y: tree(x, y, dice.uniform(22, 27)) if dice.random() < 0.45 else tuft(x, y, 14)),
    Rest=(84, 44, lambda x, y: hillock(x, y, dice.uniform(18, 28)) if dice.random() < 0.6 else tuft(x, y, 14)),
)
stands = []
for name, (near, room, sign) in SIGNS.items():
    g = GROUNDS.index(name)
    for _ in range(5000):
        x, y = dice.uniform(0, W - 1), dice.uniform(0, H - 1)
        iy, ix = int(y), int(x)
        if ground[iy, ix] != g or inland[iy, ix] < 24:
            continue
        r = near * 0.42
        if taken[max(0, int(y - r * 1.4)) : int(y + 6), max(0, int(x - r)) : int(x + r)].any():
            continue
        if all(abs(x - a) > (near + n) / 2 or abs(y - b) > (room + m) / 2 for a, b, n, m, _ in stands):
            stands.append((x, y, near, room, sign))
for x, y, _, _, sign in sorted(stands, key=lambda s: s[1]):
    sign(x, y)

over = np.asarray(colour, float)
a = over[..., 3:] / 255 * 0.86
page = page * (1 - a) + over[..., :3] * a
ink(np.asarray(draw_on.filter(ImageFilter.GaussianBlur(0.7)), float) / 255, 0.85)

# Small waves far from every shore
waves = Image.new("L", (W, H), 0)
stroke = ImageDraw.Draw(waves)
placed = []
for _ in range(4000):
    x, y = dice.uniform(40, W - 40), dice.uniform(40, H - 40)
    if off[int(y), int(x)] > 66 and all(abs(x - a) > 80 or abs(y - b) > 44 for a, b in placed):
        placed.append((x, y))
        for k in (-1, 0):
            stroke.arc((x + k * 18, y - 6, x + k * 18 + 18, y + 8), 200, 340, 255, 3)
ink(np.asarray(waves.filter(ImageFilter.GaussianBlur(0.6)), float) / 255, 0.4)

# Old paper: fibres, two folds, and edges gone brown
page += rng.normal(0, 2.4, (H, W))[..., None]
for fold in (W / 3, W * 2 / 3):
    page += (np.exp(-(((xx - fold - 2) / 2.2) ** 2)) * 13 - np.exp(-(((xx - fold + 3) / 3.5) ** 2)) * 15)[..., None]
page += (np.exp(-(((yy - H / 2 - 2) / 2.2) ** 2)) * 13 - np.exp(-(((yy - H / 2 + 3) / 3.5) ** 2)) * 15)[..., None]
edge = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)) + clouds(70, 9) * 16
page = page * (1 - (np.exp(-np.clip(edge, 0, None) / 34) * 0.5)[..., None]) + np.array((150, 100, 52.0)) * (np.exp(-np.clip(edge, 0, None) / 34) * 0.5)[..., None]
page = page * np.array((1.02, 0.985, 0.93))

out = Image.fromarray(np.clip(page, 0, 255).astype("uint8")).resize((WIDE, HIGH), Image.LANCZOS)
out.convert("RGBA").save(f"{folder}/map_World.png")
print("map", out.size, len(stands), "signs")
