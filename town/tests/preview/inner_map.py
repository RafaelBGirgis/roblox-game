#!/usr/bin/env python3
"""Draws what a golem is made of inside from the JSON of inner_map.luau: rock, layers, hidden places.

    python3 tests/preview/inner_map.py inner.json out.png [font.ttf]
"""
import json
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

data = json.load(open(sys.argv[1]))
OUT = sys.argv[2]
FONT = sys.argv[3] if len(sys.argv) > 3 else None
S = 22  # pixels a cell
W, H = 2680, 2130
BG = (24, 20, 28)
random.seed(data["TownId"])


def font(size):
    return ImageFont.truetype(FONT, size) if FONT else ImageFont.load_default(size)


rock_by_order = {rock["Order"]: rock for rock in data["Rocks"].values()}
PLACE_COLORS = {
    "OldChamber": (236, 214, 160),
    "CrystalPocket": (150, 230, 255),
    "Spring": (90, 170, 255),
    "FossilBed": (240, 236, 220),
    "EmberVein": (255, 140, 50),
    "GlowGarden": (140, 255, 170),
    "RootHall": (200, 160, 90),
    "HeartShard": (255, 90, 120),
}
# Where each cave's bottom left corner is drawn: laid out like the body seen from the front
chest = data["Caves"]["Chest"]
cx = 980
TOP = 230
ORIGIN = {
    "Skull": (cx - 22 * S // 2, TOP),
    "Chest": (cx - 40 * S // 2, TOP + 20 * S + 90),
    "LeftArm": (cx - 40 * S // 2 - 18 * S - 70, TOP + 20 * S + 90 + 230),
    "RightArm": (cx + 40 * S // 2 + 70, TOP + 20 * S + 90 + 230),
    "LeftLeg": (cx - 18 * S - 40, TOP + 20 * S + 90 + 40 * S + 90),
    "RightLeg": (cx + 40, TOP + 20 * S + 90 + 40 * S + 90),
}

img = Image.new("RGB", (W, H), BG)
glow = Image.new("RGB", (W, H), (0, 0, 0))
draw = ImageDraw.Draw(img)
gdraw = ImageDraw.Draw(glow)


def shade(color, amount):
    return tuple(max(0, min(255, int(c * (1 - amount)))) for c in color)


def cell_box(cave, origin, column, row):
    x = origin[0] + (column - 1) * S
    y = origin[1] + (cave["Rows"] - row) * S
    return x, y


# The body behind the caves: rough boulders
for name, origin in ORIGIN.items():
    cave = data["Caves"][name]
    w, h = cave["Columns"] * S, cave["Rows"] * S
    for _ in range(46):
        bx = origin[0] + random.uniform(-30, w + 30)
        by = origin[1] + random.uniform(-30, h + 30)
        edge = min(bx - origin[0], origin[0] + w - bx, by - origin[1], origin[1] + h - by)
        if edge > 60:
            continue
        r = random.uniform(38, 74)
        tone = random.randint(52, 70)
        draw.rounded_rectangle([bx - r, by - r * 0.8, bx + r, by + r * 0.8], radius=18, fill=(tone, tone - 4, tone + 4))
    draw.rounded_rectangle([origin[0] - 26, origin[1] - 26, origin[0] + w + 26, origin[1] + h + 26], radius=30, fill=(58, 54, 62))

for name, origin in ORIGIN.items():
    cave = data["Caves"][name]
    columns, rows = cave["Columns"], cave["Rows"]
    for row in range(1, rows + 1):
        for column in range(1, columns + 1):
            cell = (row - 1) * columns + column
            x, y = cell_box(cave, origin, column, row)
            rock = rock_by_order[cave["Rocks"][cell - 1]]
            layer = cave["Layers"][cell - 1]
            color = shade(rock["Color"], data["Layers"][layer - 1]["Shade"] + random.uniform(-0.05, 0.05))
            if cave["Start"][cell - 1] != "0":
                color = (46, 30, 30)
            draw.rounded_rectangle([x, y, x + S - 1, y + S - 1], radius=5, fill=color)
            if rock["Glow"] > 0 and cave["Start"][cell - 1] == "0":
                gdraw.ellipse([x - 4, y - 4, x + S + 4, y + S + 4], fill=shade(rock["Color"], 1 - rock["Glow"] * 0.6))
    # Where a layer ends: a light line between cells of different layers
    for row in range(1, rows + 1):
        for column in range(1, columns + 1):
            cell = (row - 1) * columns + column
            x, y = cell_box(cave, origin, column, row)
            here = cave["Layers"][cell - 1]
            if column < columns and cave["Layers"][cell] != here:
                draw.line([x + S, y, x + S, y + S], fill=(250, 240, 220), width=2)
            if row < rows and cave["Layers"][cell - 1 + columns] != here:
                draw.line([x, y, x + S, y], fill=(250, 240, 220), width=2)

# The heart
heart = data["Heart"]
ho = ORIGIN["Chest"]
hx0, hy0 = cell_box(chest, ho, heart["Left"], heart["Top"])
hx1, hy1 = cell_box(chest, ho, heart["Right"], heart["Bottom"])
hcx, hcy = (hx0 + hx1 + S) / 2, (hy0 + hy1 + S) / 2
for r, c in ((150, (70, 22, 14)), (100, (130, 40, 20)), (60, (220, 80, 30))):
    gdraw.ellipse([hcx - r, hcy - r, hcx + r, hcy + r], fill=c)
draw.ellipse([hcx - 42, hcy - 42, hcx + 42, hcy + 42], fill=(255, 120, 60))
draw.ellipse([hcx - 24, hcy - 28, hcx + 18, hcy + 12], fill=(255, 200, 130))

# Hidden places
labels = []
for name, origin in ORIGIN.items():
    cave = data["Caves"][name]
    for spot in cave["Spots"]:
        color = PLACE_COLORS[spot["Id"]]
        x0, y0 = cell_box(cave, origin, spot["Left"], spot["Top"])
        x1, y1 = cell_box(cave, origin, spot["Right"], spot["Bottom"])
        box = [x0 + 1, y0 + 1, x1 + S - 2, y1 + S - 2]
        gdraw.rounded_rectangle([box[0] - 10, box[1] - 10, box[2] + 10, box[3] + 10], radius=14, fill=shade(color, 0.45))
        draw.rounded_rectangle(box, radius=9, fill=shade(color, 0.72), outline=color, width=4)
        mx, my = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        kind = spot["Id"]
        if kind == "CrystalPocket":
            for dx in (-16, 0, 16):
                tall = 26 if dx == 0 else 18
                draw.polygon([(mx + dx - 7, my + 16), (mx + dx, my + 16 - tall * 1.5), (mx + dx + 7, my + 16)], fill=color)
        elif kind == "Spring":
            draw.polygon([(mx, my - 16), (mx - 11, my + 4), (mx + 11, my + 4)], fill=color)
            draw.ellipse([mx - 11, my - 6, mx + 11, my + 14], fill=color)
        elif kind == "HeartShard":
            draw.polygon([(mx, my - 15), (mx + 12, my), (mx, my + 15), (mx - 12, my)], fill=color)
        elif kind == "EmberVein":
            draw.line([(box[0] + 8, my + 8), (mx - 10, my - 8), (mx + 8, my + 8), (box[2] - 8, my - 8)], fill=color, width=6)
        elif kind == "FossilBed":
            draw.line([(box[0] + 12, my), (box[2] - 12, my)], fill=color, width=5)
            for k in range(6):
                bx = box[0] + 22 + k * (box[2] - box[0] - 44) / 5
                draw.line([(bx, my - 12), (bx, my + 12)], fill=color, width=4)
        elif kind == "GlowGarden":
            for dx in (-24, 0, 24):
                draw.rectangle([mx + dx - 3, my, mx + dx + 3, my + 18], fill=(230, 240, 220))
                draw.pieslice([mx + dx - 14, my - 14, mx + dx + 14, my + 14], 180, 360, fill=color)
        elif kind == "RootHall":
            for dx in (-26, -8, 10, 28):
                draw.line([(mx + dx, box[1] + 4), (mx + dx - 6, my), (mx + dx + 4, box[3] - 4)], fill=color, width=7)
        elif kind == "OldChamber":
            draw.rectangle([mx - 34, my + 4, mx + 34, my + 22], fill=color)
            draw.pieslice([mx - 16, my - 26, mx + 16, my + 34], 180, 360, fill=(46, 30, 30))
            draw.rectangle([mx - 16, my + 4, mx + 16, my + 22], fill=(46, 30, 30))
            for dx in (-48, 48):
                draw.rectangle([mx + dx - 5, my - 22, mx + dx + 5, my + 22], fill=color)

img = Image.composite(img, img, Image.new("L", (W, H), 255))
glow = glow.filter(ImageFilter.GaussianBlur(16))
img = Image.fromarray(
    __import__("numpy").clip(
        __import__("numpy").asarray(img, dtype="int16") + __import__("numpy").asarray(glow, dtype="int16") // 2, 0, 255
    ).astype("uint8")
)
draw = ImageDraw.Draw(img)

# Words
WHITE, SOFT = (250, 244, 232), (196, 188, 180)
draw.text((60, 36), "Inside your golem", font=font(72), fill=WHITE)
draw.text((64, 122), "Every part of the body is made of different rock, and hides different things.", font=font(30), fill=SOFT)
for name, origin in ORIGIN.items():
    cave = data["Caves"][name]
    y = origin[1] - 62 if name != "Chest" else origin[1] - 62
    title = cave["Name"]
    tw = draw.textlength(title, font=font(34))
    x = origin[0] + cave["Columns"] * S / 2 - tw / 2
    draw.rounded_rectangle([x - 14, y - 2, x + tw + 14, y + 42], radius=12, fill=(24, 20, 28))
    draw.text((x, y), title, font=font(34), fill=WHITE)

lx = 1960
y = 210
draw.text((lx, y), "Rock", font=font(44), fill=WHITE)
y += 66
for rock in sorted(data["Rocks"].values(), key=lambda r: r["Order"]):
    draw.rounded_rectangle([lx, y, lx + 44, y + 44], radius=9, fill=tuple(rock["Color"]))
    draw.text((lx + 60, y - 6), rock["Name"], font=font(28), fill=WHITE)
    draw.text((lx + 60, y + 24), rock["Says"], font=font(19), fill=SOFT)
    y += 62
y += 24
draw.text((lx, y), "Layers", font=font(44), fill=WHITE)
y += 62
for index, text in enumerate(("Warm rock: beside the door, quick to dig", "Old rock: harder, gives half as much again", "Deep rock: hardest, gives more than double")):
    tone = int(170 * (1 - data["Layers"][index]["Shade"] * 1.6))
    draw.rounded_rectangle([lx, y, lx + 44, y + 34], radius=8, fill=(tone, tone, tone), outline=(250, 240, 220), width=2)
    draw.text((lx + 60, y + 2), text, font=font(22), fill=SOFT)
    y += 46
y += 24
draw.text((lx, y), "Hidden places", font=font(44), fill=WHITE)
y += 66
ORDER = ["OldChamber", "CrystalPocket", "Spring", "FossilBed", "EmberVein", "GlowGarden", "RootHall", "HeartShard"]
for kind in ORDER:
    place = data["Places"][kind]
    color = PLACE_COLORS[kind]
    draw.rounded_rectangle([lx, y, lx + 44, y + 44], radius=9, fill=shade(color, 0.72), outline=color, width=4)
    draw.text((lx + 60, y - 6), place["Name"], font=font(28), fill=WHITE)
    words, line, lines = place["Says"].split(), "", []
    for word in words:
        if draw.textlength(line + " " + word, font=font(19)) > 600:
            lines.append(line)
            line = word
        else:
            line = (line + " " + word).strip()
    lines.append(line)
    for k, text in enumerate(lines):
        draw.text((lx + 60, y + 24 + k * 22), text, font=font(19), fill=SOFT)
    y += 62 + (len(lines) - 1) * 22
draw.text((64, H - 60), "Every golem's rock is different. The places stay hidden until your people dig into them; the wall gives small hints.", font=font(24), fill=SOFT)
img.save(OUT)
print(OUT)
