"""The icons. One picture for each name of Ui/Icons that stands for a thing; signs (arrows, a cross) stay drawn frames."""
import math

from kit import at, ball, box, curve, cyl, lathe, picture, ring, rock, slab, tube

OAK, OAK_DARK, OAK_PALE = "#a8703c", "#6f4526", "#d9a566"
STONE, STONE_DARK, STONE_PALE = "#a39b8c", "#6d675e", "#cdc5b4"
IRON, BRASS, GOLD = "#8b929c", "#d9a441", "#f2b632"
RED, LEAF, LEAF_PALE, WATER = "#c9472f", "#5f9a38", "#8cc152", "#3b9bdc"
LINEN, LEATHER, CREAM = "#ece0c4", "#8a5230", "#f3e6c8"


def log(loc, long=1.5, r=0.3, **k):
    with at(loc, **k):
        cyl(r, long, c="#8a5a34", kind="wood", ry=90, bevel=0.03)
        for side in (-1, 1):
            cyl(r * 0.86, 0.04, (side * long / 2, 0, 0), "#e6bd84", ry=90)
            cyl(r * 0.5, 0.05, (side * long / 2, 0, 0), "#c8935a", ry=90)
            cyl(r * 0.28, 0.06, (side * long / 2, 0, 0), "#e6bd84", ry=90)


def coin(loc, **k):
    with at(loc, **k):
        lathe([(0.5, -0.07), (0.54, -0.03), (0.54, 0.05), (0.5, 0.08), (0.42, 0.08), (0.4, 0.045), (0.01, 0.045)], c=GOLD, kind="metal")
        box((0.2, 0.2, 0.1), (0, 0, 0.05), GOLD, "metal", 0.03, rz=45)


with picture("Coins", high=2.4, tilt=38):
    for i in range(3):
        coin((-0.42, 0.25, -0.55 + i * 0.16), rz=i * 30)
    for i in range(5):
        coin((0.45 + (i % 2) * 0.04, 0.3, -0.55 + i * 0.16), rz=i * 20)
    coin((-0.05, -0.55, -0.3), rx=52, rz=-14)

with picture("Water", high=2.3, tilt=8):
    lathe(
        [(0.01, -0.86), (0.3, -0.82), (0.55, -0.66), (0.7, -0.4), (0.72, -0.12), (0.62, 0.16), (0.44, 0.42), (0.26, 0.66), (0.12, 0.86), (0.03, 1.0), (0.01, 1.02)],
        c=WATER, kind="wet", ry=6,
    )
    ball(0.13, (-0.36, -0.58, 0.02), "#d8f1ff", "wet", (0.8, 0.5, 1.7), ry=18)

with picture("Wood", high=2.3, tilt=24, turn=28):
    log((0, -0.32, -0.42), rz=3)
    log((0, 0.34, -0.42), rz=-4)
    log((0, 0.0, 0.12), rz=5)

with picture("Mushrooms", high=2.35, tilt=16):
    def mushroom(loc, s, lean=0):
        with at(loc, ry=lean, s=s):
            lathe([(0.2, -0.7), (0.25, -0.6), (0.18, -0.2), (0.19, 0.1)], c=CREAM)
            lathe([(0.16, 0.0), (0.62, -0.02), (0.68, 0.08), (0.6, 0.34), (0.4, 0.56), (0.16, 0.66), (0.01, 0.68)], c=RED)
            for x, y, z, r in ((-0.3, -0.42, 0.34, 0.12), (0.16, -0.5, 0.28, 0.1), (0.02, -0.24, 0.6, 0.1), (0.42, -0.3, 0.38, 0.08)):
                ball(r, (x, y, z), "#fbf3df", s=(1, 0.6, 1))
    mushroom((-0.28, 0, 0.05), 1.15, -5)
    mushroom((0.55, -0.3, -0.42), 0.72, 10)

with picture("Fish", high=2.5, tilt=10):
    with at(ry=-14):
        ball(0.62, (-0.12, 0, 0), "#5c9fb8", "wet", (1.35, 0.55, 0.72))
        ball(0.56, (-0.14, -0.09, -0.12), "#dcebe6", "wet", (1.28, 0.5, 0.52))
        slab(curve([(0.62, 0.0), (1.08, 0.46), (0.98, 0.02), (1.08, -0.44)]), 0.12, "#3f7f9b")
        slab(curve([(-0.4, 0.36), (-0.1, 0.72), (0.36, 0.34), (0, 0.3)]), 0.1, "#3f7f9b")
        slab(curve([(-0.2, -0.05), (0.18, -0.3), (0.22, 0.02)]), 0.06, "#3f7f9b", loc=(0, -0.38, 0))
        ball(0.11, (-0.66, -0.26, 0.12), "#fff8e8")
        ball(0.06, (-0.68, -0.35, 0.12), "#20242c", "wet")

with picture("Planks", high=2.3, tilt=26, turn=24):
    for i, (x, turn) in enumerate(((0, 2), (0.04, -3), (-0.03, 5))):
        for y in (-0.33, 0.33):
            box((1.75, 0.58, 0.24), (x, y, -0.36 + i * 0.27), ("#d29a58", "#c98f4e", "#dba964")[i], "wood", 0.04, rz=turn, seed=i, wobble=0.015)

with picture("Bricks", high=2.2, tilt=24, turn=24):
    for x, y, z, t in ((-0.46, -0.1, -0.42, 2), (0.46, 0, -0.42, -4), (0.0, -0.05, 0.02, 5), (0.05, 0, 0.45, 26)):
        box((0.86, 0.62, 0.4), (x, y, z), ("#b9553a", "#a94a33", "#c4644a")[int(abs(x * 10)) % 3], "stone", 0.06, rz=t, wobble=0.02)

with picture("Bread", high=2.05, tilt=26):
    with at(rz=-22):
        ball(0.62, (0, 0, 0), "#cf8a3f", "matt", (1.42, 0.86, 0.72), bumps=0.03)
        for i in range(4):
            tube([(-0.62 + i * 0.4, -0.36, 0.28), (-0.5 + i * 0.4, -0.02, 0.45), (-0.36 + i * 0.4, 0.34, 0.3)], 0.07, "#f2cf90")

with picture("Castle", high=2.95, tilt=14, turn=18):
    box((1.15, 0.9, 0.8), (0, 0, -0.5), STONE_PALE, "stone", 0.03)
    for x in (-0.45, -0.15, 0.15, 0.45):
        box((0.17, 0.14, 0.17), (x, -0.4, -0.02), STONE_PALE, "stone", 0.02)
    slab(curve([(-0.2, -0.9), (-0.2, -0.55), (0, -0.36), (0.2, -0.55), (0.2, -0.9)], 5), 0.08, "#4a2f20", "wood", 0.01, loc=(0, -0.46, 0))
    for x, y, h in ((-0.66, -0.35, 1.15), (0.66, -0.35, 1.15), (0.05, 0.3, 1.75)):
        cyl(0.26, h, (x, y, -0.9 + h / 2), STONE_PALE, "stone")
        cyl(0.31, 0.12, (x, y, -0.9 + h), STONE, "stone")
        lathe([(0.37, 0), (0.24, 0.3), (0.01, 0.72)], (x, y, -0.84 + h), "#3f6fa3")
    tube([(0.05, 0.3, 1.5), (0.05, 0.3, 1.72)], 0.025, OAK_DARK)

with picture("Book", high=2.25, tilt=30, turn=-20):
    with at(rz=8, rx=0):
        box((1.3, 1.6, 0.1), (0, 0, -0.26), LEATHER, "matt", 0.04)
        box((1.2, 1.5, 0.36), (0.03, 0, -0.03), CREAM, "cloth", 0.03)
        box((1.3, 1.6, 0.1), (0, 0, 0.2), LEATHER, "matt", 0.04)
        cyl(0.24, 1.6, (-0.64, 0, -0.03), LEATHER, rx=90)
        for x, y in ((-0.45, -0.66), (0.52, -0.66), (0.52, 0.66), (-0.45, 0.66)):
            box((0.26, 0.26, 0.06), (x, y, 0.25), BRASS, "metal", 0.03)
        lathe([(0.3, 0), (0.3, 0.07), (0.22, 0.1), (0.01, 0.1)], (0.03, 0, 0.23), BRASS, "metal")
        box((0.16, 0.3, 0.5), (0.7, 0, -0.03), BRASS, "metal", 0.03)

with picture("Gear", high=2.3, tilt=14):
    pts = []
    for i in range(9):
        a = i / 9 * math.tau
        for da, r in ((-0.2, 0.68), (-0.15, 0.93), (0.15, 0.93), (0.2, 0.68)):
            pts.append((r * math.cos(a + da), r * math.sin(a + da)))
    slab(pts, 0.34, IRON, "metal", 0.05)
    cyl(0.46, 0.42, (0, 0, 0), "#6d747e", "metal", rx=90)
    cyl(0.24, 0.5, (0, 0, 0), "#33302e", rx=90)

with picture("Map", high=2.1, tilt=30, turn=-14):
    for i in range(4):
        x = -0.69 + i * 0.46
        box((0.48, 1.25, 0.05), (x, 0, 0), "#ecd6a4", "cloth", 0.015, ry=16 if i % 2 else -16)
    ball(0.26, (-0.6, 0.22, 0.05), "#7fae5a", s=(1, 1, 0.3))
    ball(0.3, (0.42, -0.25, 0.06), "#6fb3cf", s=(1, 0.8, 0.26))
    tube([(-0.72, -0.42, 0.1), (-0.3, -0.2, 0.12), (0.1, 0.1, 0.12), (0.42, 0.3, 0.12)], 0.035, "#a03a28")
    for a in (45, -45):
        box((0.4, 0.1, 0.07), (0.52, 0.36, 0.14), "#a03a28", rz=a, bevel=0.02)

with picture("Caves", high=2.4, tilt=6):  # the golem's chest: a mouth in the rock with a lit house in it
    for i in range(11):
        a = math.radians(-32 + i * 24.5)
        rock(0.37, (0.78 * math.cos(a), 0, 0.74 * math.sin(a) + 0.02), (STONE, "#948b7c", "#b0a796")[i % 3], seed=i + 3)
    cyl(0.74, 0.1, (0, 0.3, 0), "#43261a", rx=90)
    ball(0.5, (0, 0.24, 0.1), "#ff9a2e", "glow", (1, 0.1, 0.8))
    box((1.2, 0.5, 0.26), (0, -0.05, -0.6), "#7a5236", "stone", 0.08)
    box((0.52, 0.4, 0.4), (0, -0.12, -0.3), "#f0dfba", bevel=0.02)
    slab([(-0.4, 0), (0.4, 0), (0, 0.42)], 0.56, RED, bevel=0.03, loc=(0, -0.12, -0.12))
    box((0.16, 0.05, 0.24), (0, -0.33, -0.38), OAK_DARK, bevel=0.01)
    ball(0.2, (-0.62, -0.28, 0.78), LEAF, s=(1.3, 0.8, 0.45), bumps=0.1)
    ball(0.16, (0.5, -0.3, 0.9), LEAF_PALE, s=(1.4, 0.8, 0.45), bumps=0.1)

with picture("Shoulder", high=2.3, tilt=14, turn=10):  # a village on a mossy boulder
    rock(0.82, (0, 0, -0.52), STONE, s=(1.18, 0.9, 0.62), cuts=16, seed=5)
    ball(0.8, (0, 0.02, -0.16), LEAF, s=(1.12, 0.85, 0.26), bumps=0.05)
    for x, y, s, roof in ((-0.4, -0.15, 1, RED), (0.36, 0.1, 1.25, "#d4633f")):
        with at((x, y, 0.02), s=s, rz=-8):
            box((0.44, 0.4, 0.4), (0, 0, 0.14), "#f3e3c0", bevel=0.02)
            slab([(-0.34, 0), (0.34, 0), (0, 0.4)], 0.52, roof, bevel=0.03, loc=(0, 0, 0.32))
            box((0.13, 0.05, 0.2), (0, -0.2, 0.05), OAK_DARK, bevel=0.01)
    ball(0.21, (-0.02, 0.35, 0.36), "#4f8a30", bumps=0.12)
    ball(0.17, (0.78, -0.2, 0.05), LEAF_PALE, bumps=0.12)

with picture("Deep", high=2.25, tilt=12, turn=16):  # a mine's mouth
    rock(0.95, (0, 0.35, -0.1), STONE_DARK, s=(1.05, 0.6, 0.95), cuts=16, seed=9)
    box((0.95, 0.3, 1.2), (0, -0.08, -0.28), "#1d1512", bevel=0.02)
    for x in (-0.52, 0.52):
        box((0.22, 0.3, 1.36), (x, -0.22, -0.24), OAK, "wood", 0.04, ry=-4 if x < 0 else 4)
    box((1.42, 0.34, 0.24), (0, -0.24, 0.48), OAK, "wood", 0.04, ry=2)
    ball(0.13, (0.0, -0.36, 0.16), "#ffc14d", "glow")
    box((0.9, 0.3, 0.1), (0, -0.35, -0.86), STONE, "stone", 0.03)

with picture("Expedition", high=2.3, tilt=12):  # a bundle on a stick
    tube([(-0.95, 0, -0.85), (0.0, 0.05, 0.0), (0.72, 0, 0.75)], 0.075, OAK, "wood")
    ball(0.52, (0.42, -0.1, -0.02), "#b8432f", "cloth", (1, 0.85, 0.95), bumps=0.05)
    ball(0.17, (0.48, -0.1, 0.52), "#b8432f", "cloth")
    slab(curve([(0.4, 0.5), (0.1, 0.86), (0.36, 0.78)]), 0.12, "#a03a28", loc=(0, -0.12, 0))
    slab(curve([(0.56, 0.52), (1.0, 0.66), (0.86, 0.44)]), 0.12, "#a03a28", loc=(0, -0.12, 0))
    for x, z in ((0.2, 0.1), (0.55, 0.12), (0.36, -0.2), (0.72, -0.18), (0.2, -0.36)):
        ball(0.075, (x, -0.55, z), CREAM, s=(1, 0.4, 1))

with picture("Swords", high=2.35, tilt=6):
    for side in (-1, 1):
        with at((0, side * 0.09, 0), ry=side * 42):
            slab([(-0.11, -0.4), (0.11, -0.4), (0.11, 0.92), (0, 1.12), (-0.11, 0.92)], 0.1, "#c3ccd6", "metal", 0.035)
            box((0.62, 0.17, 0.13), (0, 0, -0.44), BRASS, "metal", 0.04)
            cyl(0.07, 0.42, (0, 0, -0.7), LEATHER)
            ball(0.12, (0, 0, -0.96), BRASS, "metal")

with picture("Boarding", high=2.45, tilt=10):  # a helmet with a crest: soldiers
    lathe([(0.68, -0.55), (0.7, -0.2), (0.66, 0.14), (0.5, 0.46), (0.26, 0.64), (0.01, 0.7)], c=IRON, kind="metal")
    lathe([(0.71, -0.62), (0.76, -0.54), (0.76, -0.42), (0.71, -0.36)], c=BRASS, kind="metal")
    box((0.86, 0.3, 0.15), (0, -0.6, -0.06), "#1c1a1c", bevel=0.05)
    box((0.13, 0.24, 0.86), (0, -0.66, -0.2), BRASS, "metal", 0.04)
    slab(curve([(-0.3, 0.6), (-0.42, 0.98), (0.1, 1.08), (0.66, 0.78), (0.86, 0.2), (0.6, 0.32), (0.3, 0.56)]), 0.24, RED, bevel=0.07)

# ---- goods ----

with picture("Food", high=2.2, tilt=12):
    ball(0.74, (0, 0, -0.12), "#d3402f", "wet", (1.06, 1, 0.92), bumps=0.03)
    ball(0.2, (0, -0.1, 0.58), "#8f2a20", s=(1, 1, 0.3))
    tube([(0, 0, 0.5), (0.04, 0, 0.74), (0.14, 0, 0.92)], 0.055, OAK_DARK, "wood")
    slab(curve([(0.08, 0.7), (0.36, 0.98), (0.74, 0.9), (0.44, 0.64)]), 0.08, LEAF_PALE, bevel=0.03)

with picture("Ore", high=2.2, tilt=16):
    rock(0.82, (0, 0, -0.08), "#7f8794", s=(1.1, 0.9, 0.95), seed=12, cuts=14)
    for x, y, z, r, i in ((-0.4, -0.62, 0.1, 0.2, 1), (0.2, -0.72, -0.2, 0.24, 2), (0.42, -0.5, 0.36, 0.17, 3), (-0.12, -0.5, 0.5, 0.16, 4)):
        rock(r, (x, y, z), "#e79a4c", "metal", seed=i, cuts=8, bevel=0.02)

with picture("Grain", high=2.35, tilt=8):
    for lean, x in ((-20, -0.1), (0, 0), (20, 0.1)):
        with at((x, abs(lean) / 200, -0.95), ry=lean):
            tube([(0, 0, 0), (0, 0, 1.1)], 0.045, "#c99a34")
            for i in range(5):
                for side in (-1, 1):
                    ball(0.13, (side * 0.13, -0.03, 0.92 + i * 0.2), "#f0be45", s=(0.8, 0.7, 1.35), ry=side * 24, detail=3)
            ball(0.13, (0, 0, 1.95), "#f0be45", s=(0.7, 0.7, 1.4), detail=3)
    tube([(-0.2, -0.14, -0.42), (0, -0.2, -0.45), (0.2, -0.14, -0.42)], 0.09, RED)

with picture("Herbs", high=2.2, tilt=14):
    leaf = curve([(0, 0), (0.3, 0.4), (0.24, 0.9), (0, 1.2), (-0.24, 0.9), (-0.3, 0.4)])
    for lean, y, c, s in ((-58, 0.05, "#4f8a36", 0.9), (58, 0.05, "#4f8a36", 0.9), (-28, 0, "#66a540", 1.05), (30, -0.02, "#66a540", 1.05), (0, -0.1, "#86c450", 1.2)):
        with at((0, y, -0.72), ry=lean, s=s):
            slab(leaf, 0.09, c, bevel=0.04)
            tube([(0, -0.06, 0.08), (0, -0.06, 1.0)], 0.028, "#c5e592")
    tube([(0, -0.1, -0.7), (0.03, -0.1, -1.0)], 0.07, "#4f8a36")

with picture("Wool", high=2.15, tilt=14):
    for i, (x, y, z, r) in enumerate(((0, 0, 0, 0.55), (-0.42, 0, -0.14, 0.42), (0.44, 0, -0.12, 0.42), (-0.24, -0.1, 0.34, 0.38), (0.26, -0.1, 0.34, 0.38), (0, -0.3, -0.34, 0.38), (-0.6, -0.2, -0.36, 0.24), (0.6, -0.2, -0.36, 0.24))):
        ball(r, (x, y, z), "#f6ecd8", "cloth", bumps=0.09, seed=i)

with picture("Clay", high=2.15, tilt=20):
    ball(0.78, (0, 0, -0.3), "#b9653f", "matt", (1.1, 0.95, 0.72), bumps=0.05, seed=4)
    ball(0.45, (-0.12, 0, 0.26), "#c8744a", "matt", (1.1, 1, 0.75), bumps=0.06, seed=6)
    ball(0.3, (0.62, -0.5, -0.5), "#c8744a", "matt", (1.1, 1, 0.8), bumps=0.06, seed=8)

with picture("Stone", high=2.2, tilt=18):
    rock(0.6, (-0.3, 0.1, -0.12), "#a9a397", seed=21, s=(1.05, 1, 1.05), cuts=14)
    rock(0.46, (0.5, 0, -0.3), "#938d82", seed=22, cuts=13)
    rock(0.32, (0.02, -0.6, -0.52), "#bdb6a7", seed=23, cuts=12)

with picture("Coal", high=2.2, tilt=18):
    for x, y, z, r, i in ((-0.34, 0.1, -0.2, 0.56, 31), (0.45, 0.05, -0.28, 0.5, 32), (0.05, 0, 0.32, 0.46, 33), (0.05, -0.55, -0.5, 0.34, 34)):
        rock(r, (x, y, z), "#3b3d47", "wet", seed=i, cuts=15, bevel=0.03)


def crystal(loc, r, h, c, **k):
    with at(loc, **k):
        lathe([(r * 0.7, 0), (r, h * 0.2), (r, h * 0.68), (0.01, h)], c=c, kind="wet", n=6, bevel=0.02)


with picture("Gems", high=2.2, tilt=12):
    crystal((0, 0.05, -0.85), 0.36, 1.75, "#a45be0", rz=12)
    crystal((-0.2, -0.05, -0.8), 0.26, 1.25, "#7f49c9", ry=-32, rz=20)
    crystal((0.2, -0.05, -0.8), 0.27, 1.3, "#c78af2", ry=32)
    rock(0.36, (0, -0.2, -0.82), STONE_DARK, seed=3, s=(1.8, 1, 0.6))

with picture("Flour", high=2.25, tilt=14):
    lathe([(0.5, -0.86), (0.68, -0.66), (0.7, -0.2), (0.56, 0.2), (0.32, 0.42), (0.28, 0.5), (0.4, 0.72), (0.36, 0.76), (0.01, 0.7)], c=LINEN, kind="cloth", bumps=0.05)
    lathe([(0.33, 0.4), (0.37, 0.46), (0.33, 0.52)], c=RED)
    for lean in (-26, 0, 26):
        ball(0.12, (0.12 * lean / 13, -0.68, -0.28 - abs(lean) / 300), "#d9a02f", s=(0.6, 0.4, 1.6), ry=lean)

with picture("Ale", high=2.2, tilt=14):
    with at((-0.12, 0, 0)):
        lathe([(0.6, -0.8), (0.62, -0.7), (0.56, 0.0), (0.6, 0.5)], c="#e0982c", kind="wood")
        for z in (-0.62, 0.28):
            lathe([(0.63, z - 0.07), (0.64, z), (0.63, z + 0.07)], c=IRON, kind="metal")
        for i, (x, y, z, r) in enumerate(((0, 0, 0.52, 0.55), (-0.34, -0.2, 0.62, 0.26), (0.3, -0.24, 0.64, 0.3), (0, -0.32, 0.72, 0.26), (-0.36, -0.44, 0.42, 0.17))):
            ball(r, (x, y, z), "#fff6de", s=(1, 1, 0.62), seed=i)
        tube([(0.52, 0, 0.3), (0.95, 0, 0.3), (0.98, 0, -0.38), (0.54, 0, -0.45)], 0.1, "#b9762a", "wood")

with picture("Cloth", high=2.15, tilt=22, turn=20):
    for i, c in enumerate(("#3f7fa6", "#e8c25a", "#c5533d")):
        box((1.5, 1.05, 0.3), (0.02 * i, 0, -0.5 + i * 0.32), c, "cloth", 0.13, rz=(i - 1) * 4)
        box((1.42, 0.05, 0.05), (0.02 * i, -0.52, -0.5 + i * 0.32), "#f7ecd2", "cloth", 0.02, rz=(i - 1) * 4)

with picture("Soap", high=2.15, tilt=26):
    box((1.35, 0.85, 0.44), (0, 0, -0.32), "#7ec8b4", "wet", 0.17, rz=14)
    for x, y, z, r in ((-0.38, -0.2, 0.1, 0.27), (0.1, -0.1, 0.24, 0.33), (0.48, -0.2, 0.06, 0.2), (0.0, -0.1, 0.7, 0.16), (0.42, 0, 0.6, 0.12)):
        ball(r, (x, y, z), "#eaf8ff", "wet")

with picture("Stew", high=2.15, tilt=26):
    lathe([(0.32, -0.62), (0.62, -0.42), (0.78, -0.06), (0.78, 0.1), (0.68, 0.1), (0.64, 0.02), (0.01, 0.02)], c="#a8622f", kind="wood")
    ball(0.66, (0, 0, -0.04), "#d9752c", "wet", (1, 1, 0.17))
    for x, y, c in ((-0.25, -0.1, "#f0b23c"), (0.2, 0.15, "#cf4a2c"), (0.15, -0.3, "#8cc152"), (-0.15, 0.32, "#f3e6c8")):
        ball(0.13, (x, y, 0.08), c, s=(1, 1, 0.7))
    tube([(0.2, 0.1, 0.05), (0.62, 0.2, 0.55), (0.82, 0.22, 0.9)], 0.07, OAK_PALE, "wood")

with picture("Iron", high=2.15, tilt=24, turn=24):
    for x, y, z in ((-0.42, 0, -0.42), (0.42, 0, -0.42), (0, 0, 0.02)):
        box((0.76, 1.2, 0.42), (x, y, z), "#9aa4b2", "metal", 0.05, taper=0.76)

with picture("Tools", high=2.2, tilt=10):
    with at(ry=38):
        cyl(0.09, 1.8, (0, 0, -0.1), OAK, "wood")
        box((0.86, 0.34, 0.36), (0, 0, 0.72), IRON, "metal", 0.06)
    with at((0, 0.2, 0), ry=-38):
        cyl(0.08, 0.7, (0, 0, -0.72), RED)
        slab([(-0.09, -0.4), (0.09, -0.4), (0.09, 0.8), (0.3, 1.0), (0.2, 1.1), (0, 0.95), (-0.2, 1.1), (-0.3, 1.0), (-0.09, 0.8)], 0.14, "#aab3bf", "metal", 0.03)

with picture("Weapons", high=2.3, tilt=6):
    with at(ry=40):
        cyl(0.07, 2.0, (0, 0, -0.05), OAK, "wood")
        slab([(-0.2, 0.86), (0, 0.74), (0.2, 0.86), (0, 1.3)], 0.1, "#c3ccd6", "metal", 0.03)
    with at((0.1, -0.2, -0.1)):
        cyl(0.62, 0.14, (0, 0, 0), RED, rx=90)
        lathe([(0.66, -0.09), (0.66, 0.09), (0.55, 0.11), (0.55, 0.06)], c=IRON, kind="metal", rx=90)
        ball(0.17, (0, -0.1, 0), BRASS, "metal")

with picture("Jewels", high=2.2, tilt=14):
    lathe([(0.5, -0.09), (0.62, 0), (0.5, 0.09), (0.44, 0)], (0, 0, -0.32), GOLD, "metal", rx=90)
    with at((0, 0, 0.42), ry=0):
        lathe([(0.01, -0.5), (0.5, 0.02), (0.36, 0.24), (0.01, 0.26)], c="#4fc6e8", kind="wet", n=8, bevel=0.02)

# ---- the town ----


def house(roof=RED, wall="#f3e3c0", s=1.0):
    with at(s=s):
        box((1.0, 0.9, 0.8), (0, 0, -0.35), wall, bevel=0.03)
        for side in (-1, 1):
            with at((side * 0.36, 0, 0.3), ry=side * 42):
                box((1.02, 1.16, 0.13), c=roof, bevel=0.04)
        slab([(-0.5, 0.03), (0.5, 0.03), (0, 0.5)], 0.88, wall, bevel=0.01)
        box((0.28, 0.08, 0.46), (-0.18, -0.45, -0.5), OAK_DARK, "wood", 0.02)
        box((0.24, 0.08, 0.24), (0.24, -0.45, -0.32), "#ffd36b", bevel=0.02)


with picture("House", high=2.15, tilt=14, turn=20):
    house()
    box((0.2, 0.2, 0.5), (0.36, 0.2, 0.55), STONE, "stone", 0.03)

with picture("Workshop", high=2.6, tilt=14, turn=20):
    house("#4e7fa8", "#d9a566")
    box((0.26, 0.26, 0.95), (0.4, 0.2, 0.55), STONE_DARK, "stone", 0.03)
    for i, r in enumerate((0.13, 0.17)):
        ball(r, (0.42 + i * 0.12, 0.2, 1.1 + i * 0.0), "#efe9de", bumps=0.1)

with picture("Service", high=2.2, tilt=14, turn=14):
    for x in (-0.72, 0.72):
        cyl(0.06, 1.3, (x, -0.35, -0.3), OAK, "wood")
    box((1.6, 0.7, 0.5), (0, -0.1, -0.62), OAK, "wood", 0.04)
    for i in range(5):
        box((0.36, 1.0, 0.1), (-0.72 + i * 0.36, -0.12, 0.42), RED if i % 2 == 0 else CREAM, "cloth", 0.03, rx=24)
    for x, c in ((-0.45, "#8cc152"), (-0.12, "#f2b632"), (0.22, "#d3402f"), (0.5, "#f2b632")):
        ball(0.17, (x, -0.35, -0.3), c)

with picture("Raw", high=2.3, tilt=12):  # a tree, for what is gathered
    cyl(0.15, 0.8, (0, 0, -0.62), OAK, "wood", r2=0.11)
    for i, (x, z, r, c) in enumerate(((-0.34, 0.08, 0.46, "#4f8a30"), (0.36, 0.08, 0.46, "#5c9a37"), (0, 0.42, 0.56, "#74b340"))):
        ball(r, (x, -i * 0.08, z), c, bumps=0.09, seed=i)

with picture("Decor", high=2.25, tilt=16):
    lathe([(0.3, -0.92), (0.48, -0.3), (0.55, -0.28), (0.55, -0.16), (0.45, -0.16), (0.01, -0.2)], c="#bf6440")
    ball(0.42, (0, 0, 0.0), LEAF, bumps=0.12)
    for x, y, z, c in ((-0.34, -0.2, 0.28, "#ef8fb0"), (0.32, -0.2, 0.3, "#f2b632"), (0, -0.25, 0.6, "#e8584a"), (0.02, -0.42, 0.12, "#ef8fb0")):
        for k in range(5):
            a = k / 5 * math.tau
            ball(0.12, (x + 0.14 * math.cos(a), y, z + 0.14 * math.sin(a)), c, s=(1, 0.5, 1), detail=2)
        ball(0.09, (x, y - 0.08, z), "#fff2b8", detail=2)

with picture("Road", high=2.35, tilt=40):
    for i, (x, y, r) in enumerate(((-0.55, -0.45, 0.4), (0.2, -0.55, 0.42), (-0.15, 0.1, 0.42), (0.62, 0.1, 0.36), (-0.72, 0.3, 0.34), (0.25, 0.68, 0.38), (-0.35, 0.78, 0.32))):
        rock(r, (x, y, 0), ("#c2b193", "#a99a80", "#d3c4a6")[i % 3], seed=40 + i, s=(1, 1, 0.42))

with picture("River", high=2.2, tilt=36):
    ball(0.95, (0, 0, -0.1), "#8a7a60", "stone", (1, 1, 0.2), bumps=0.05)
    ball(0.84, (0, 0, -0.02), WATER, "wet", (1, 1, 0.18))
    for y, w in ((-0.35, 0.4), (0.05, 0.5), (0.42, 0.32)):
        tube([(-w, y, 0.18), (-w / 2, y + 0.1, 0.19), (0, y, 0.2), (w / 2, y + 0.1, 0.19), (w, y, 0.18)], 0.045, "#d8f1ff")

with picture("Wall", high=2.2, tilt=14, turn=16):
    box((1.7, 0.5, 1.0), (0, 0, -0.3), STONE, "stone", 0.03)
    for i in range(3):
        box((0.36, 0.52, 0.34), (-0.66 + i * 0.66, 0, 0.36), STONE_PALE, "stone", 0.04)
    for x, z in ((-0.5, -0.05), (0.1, -0.1), (0.55, -0.4), (-0.2, -0.48), (-0.62, -0.62)):
        box((0.36, 0.06, 0.2), (x, -0.26, z), STONE_PALE, "stone", 0.03)

with picture("Clear", high=2.3, tilt=8):  # a broom
    with at(ry=35):
        cyl(0.075, 1.4, (0, 0, 0.42), OAK, "wood")
        lathe([(0.46, -1.0), (0.42, -0.8), (0.24, -0.34), (0.13, -0.18)], c="#e0b04a", kind="wood", bumps=0.06)
        lathe([(0.24, -0.4), (0.27, -0.34), (0.22, -0.26)], c=RED)

with picture("Dig", high=2.35, tilt=6):  # a pickaxe
    with at(ry=38):
        cyl(0.09, 1.9, (0, 0, -0.1), OAK, "wood")
        slab(curve([(-1.0, 0.34), (-0.5, 0.74), (0, 0.86), (0.5, 0.74), (1.0, 0.34), (0.5, 0.52), (0, 0.6), (-0.5, 0.52)]), 0.24, "#99a3b0", "metal", 0.05)
        box((0.26, 0.32, 0.36), (0, 0, 0.72), IRON, "metal", 0.04)

with picture("Hammer", high=2.25, tilt=10):
    with at(ry=36):
        cyl(0.1, 1.75, (0, 0, -0.18), OAK, "wood")
        box((1.0, 0.42, 0.44), (0, 0, 0.66), "#99a3b0", "metal", 0.07)

with picture("Fill", high=2.2, tilt=20):
    for i, (x, y, z) in enumerate(((-0.5, 0, -0.5), (0.05, -0.15, -0.5), (0.58, 0, -0.5), (-0.22, 0, -0.06), (0.33, 0, -0.08), (0.05, 0, 0.36))):
        rock(0.36, (x, y, z), ("#a99a80", "#bfae90", "#95866e")[i % 3], seed=60 + i)

with picture("Floor", high=2.4, tilt=16, turn=18):
    box((1.8, 1.0, 0.16), (0, 0, -0.5), OAK_PALE, "wood", 0.03)
    for x in (-0.7, 0.7):
        cyl(0.09, 0.5, (x, -0.3, -0.8), OAK, "wood")
    with at((0, 0, 0.16)):
        house(s=0.82)

with picture("Raise", high=2.3, tilt=8):
    for i in range(5):
        rock(0.32, (-0.8 + i * 0.4, 0, 0.72), ("#a99a80", "#95866e")[i % 2], seed=70 + i)
    slab([(-0.18, -0.95), (0.18, -0.95), (0.18, -0.3), (0.5, -0.3), (0, 0.3), (-0.5, -0.3), (-0.18, -0.3)], 0.2, "#f2b632", bevel=0.05)

with picture("Tunnel", high=2.2, tilt=8):
    for i in range(9):
        a = math.radians(-5 + i * 23.7)
        rock(0.3, (0.74 * math.cos(a), 0, 0.8 * math.sin(a) - 0.35), (STONE, "#b0a796")[i % 2], seed=80 + i)
    slab(curve([(-0.6, -0.8), (-0.6, 0), (0, 0.4), (0.6, 0), (0.6, -0.8)]), 0.1, "#241812", loc=(0, 0.2, 0))

with picture("Stairs", high=2.2, tilt=16, turn=24):
    for i in range(4):
        box((1.1, 0.42, 0.4 * (i + 1)), (0, -0.6 + i * 0.42, -0.8 + 0.2 * (i + 1)), ("#b3a78f", "#c2b69d")[i % 2], "stone", 0.04)

with picture("Bridge", high=2.2, tilt=16):
    for x in (-0.86, 0.86):
        cyl(0.1, 1.2, (x, -0.3, -0.1), OAK, "wood")
        cyl(0.1, 1.2, (x, 0.35, -0.1), OAK_DARK, "wood")
    for i in range(7):
        x = -0.75 + i * 0.25
        box((0.2, 0.7, 0.09), (x, 0, -0.55 + 0.5 * x * x), OAK_PALE, "wood", 0.02)
    tube([(-0.86, -0.36, 0.42), (0, -0.4, -0.02), (0.86, -0.36, 0.42)], 0.05, LINEN)

# ---- people and signs ----


def head(x, z, skin, hat, s=1.0, y=0.0):
    with at((x, y, z), s=s):
        lathe([(0.52, -0.95), (0.46, -0.55), (0.24, -0.32)], c=hat)
        ball(0.42, (0, 0, 0), skin)
        ball(0.445, (0, 0.05, 0.09), "#6b4226", s=(1, 1, 0.92))
        ball(0.37, (0, -0.12, -0.05), skin)
        for side in (-1, 1):
            ball(0.05, (side * 0.14, -0.46, 0.0), "#2a1a14", detail=2)


with picture("Person", high=2.0, tilt=6):
    head(0, 0.22, "#f1c49a", "#3f7fa6", 1.2)

with picture("People", high=2.05, tilt=6):
    head(-0.42, 0.22, "#c98a5e", "#5f9a38", 1.0, 0.3)
    head(0.36, 0.05, "#f1c49a", RED, 1.12, -0.2)


def face(c, mouth, brow=0):
    ball(0.88, (0, 0, 0), c, s=(1, 0.8, 1))
    for side in (-1, 1):
        ball(0.11, (side * 0.3, -0.66, 0.18), "#3a2318", "wet", (0.85, 0.5, 1.35))
        ball(0.12, (side * 0.56, -0.5, -0.12), "#ec8a5a", s=(1.1, 0.4, 0.7))
    tube(mouth, 0.06, "#3a2318")


with picture("Happy", high=2.0, tilt=0):
    face("#f7c948", [(-0.36, -0.62, -0.16), (-0.2, -0.68, -0.38), (0, -0.7, -0.46), (0.2, -0.68, -0.38), (0.36, -0.62, -0.16)])
with picture("Fine", high=2.0, tilt=0):
    face("#f0d9a0", [(-0.26, -0.66, -0.3), (0, -0.7, -0.33), (0.26, -0.66, -0.3)])
with picture("Sad", high=2.0, tilt=0):
    face("#9db8cf", [(-0.3, -0.62, -0.46), (-0.15, -0.68, -0.32), (0, -0.7, -0.28), (0.15, -0.68, -0.32), (0.3, -0.62, -0.46)])

with picture("Lock", high=2.2, tilt=10):
    tube([(-0.36, 0, 0.0), (-0.36, 0, 0.45), (0, 0, 0.84), (0.36, 0, 0.45), (0.36, 0, 0.0)], 0.11, "#aab3bf", "metal")
    box((1.2, 0.46, 0.95), (0, 0, -0.36), BRASS, "metal", 0.1)
    ball(0.14, (0, -0.2, -0.26), "#3a2318", s=(1, 0.5, 1))
    box((0.12, 0.1, 0.34), (0, -0.22, -0.46), "#3a2318", bevel=0.03)

with picture("Places", high=2.3, tilt=10):  # a signpost
    cyl(0.1, 1.9, (0, 0, -0.05), OAK_DARK, "wood")
    slab([(-0.62, 0.3), (0.5, 0.3), (0.82, 0.53), (0.5, 0.76), (-0.62, 0.76)], 0.14, OAK_PALE, "wood", 0.03, loc=(0, -0.14, 0))
    slab([(0.58, -0.3), (-0.5, -0.3), (-0.8, -0.08), (-0.5, 0.14), (0.58, 0.14)], 0.14, OAK, "wood", 0.03, loc=(0, -0.14, 0))

with picture("Wonder", high=2.1, tilt=16):  # a crown
    lathe([(0.7, -0.5), (0.74, -0.42), (0.72, -0.16), (0.64, -0.16), (0.64, -0.4)], c=GOLD, kind="metal")
    for i in range(8):
        a = i / 8 * math.tau + 0.39
        with at((0.68 * math.cos(a), 0.68 * math.sin(a), -0.18), rz=math.degrees(a) + 90):
            slab([(-0.25, 0), (0.25, 0), (0, 0.62)], 0.08, GOLD, "metal", 0.02)
            ball(0.09, (0, 0, 0.66), "#f7e2a0", "metal", detail=3)
    for i, c in enumerate((RED, "#3f9bd6", RED)):
        a = math.radians(-90 + (i - 1) * 42)
        ball(0.11, (0.74 * math.cos(a), 0.74 * math.sin(a), -0.33), c, "wet", detail=3)

with picture("Star", high=2.15, tilt=0):
    pts = [(r * math.sin(i / 10 * math.tau), r * math.cos(i / 10 * math.tau)) for i, r in enumerate((0.95, 0.45) * 5)]
    slab(pts, 0.36, GOLD, "metal", 0.1)

with picture("Whole", high=2.2, tilt=6):  # a looking glass
    with at((-0.18, 0, 0.22)):
        cyl(0.54, 0.1, c="#bfe6f5", kind="wet", rx=90)
        lathe([(0.68, -0.1), (0.68, 0.1), (0.54, 0.1), (0.54, -0.1)], c=BRASS, kind="metal", rx=90, bevel=0.03)
    with at((0.5, 0, -0.52), ry=-45):
        cyl(0.12, 0.85, c=OAK, kind="wood")

with picture("Inside", high=2.2, tilt=6):  # a little door
    slab(curve([(-0.62, -0.9), (-0.62, 0.2), (0, 0.9), (0.62, 0.2), (0.62, -0.9)], 6), 0.2, STONE, "stone", 0.05)
    slab(curve([(-0.42, -0.86), (-0.42, 0.12), (0, 0.64), (0.42, 0.12), (0.42, -0.86)], 6), 0.2, OAK, "wood", 0.03, loc=(0, -0.08, 0))
    ball(0.08, (0.24, -0.22, -0.2), BRASS, "metal")

with picture("Outside", high=2.2, tilt=0):  # the sun
    for i in range(10):
        a = i / 10 * 360
        with at(ry=a):
            slab([(-0.15, 0.7), (0.15, 0.7), (0, 1.02)], 0.16, "#f29a2e", bevel=0.03)
    ball(0.62, (0, 0, 0), "#f9cf45", s=(1, 0.6, 1))


def golem(chest=True):
    for i, (x, z, r, sx, sz) in enumerate(((0, -0.05, 0.56, 1.15, 0.95), (-0.72, 0.0, 0.3, 0.95, 1.0), (0.72, 0.0, 0.3, 0.95, 1.0), (-0.78, -0.42, 0.26, 0.95, 1.1), (0.78, -0.42, 0.26, 0.95, 1.1), (-0.3, -0.75, 0.28, 1, 1), (0.3, -0.75, 0.28, 1, 1))):
        rock(r, (x, 0, z), ("#b3a285", "#a3937a", "#bcab8e")[i % 3], seed=90 + i, s=(sx, 0.85, sz))
    rock(0.36, (0, -0.12, 0.6), "#c0b092", seed=99, s=(1.1, 0.9, 0.9))
    for x in (-0.13, 0.13):
        ball(0.06, (x, -0.42, 0.62), "#ffd94a", "glow", detail=2)
    for x, z, s in ((0, 0.86, 0.34), (-0.66, 0.3, 0.32), (0.66, 0.3, 0.32)):
        ball(s, (x, 0, z), LEAF_PALE, s=(1.1, 0.9, 0.45), bumps=0.12)
    if chest:
        ball(0.2, (0, -0.42, 0.02), "#ff9a2e", "glow", (1.1, 0.5, 1))


with picture("Golem", high=2.15, tilt=6):
    golem(False)
with picture("Chest", high=2.15, tilt=6):
    golem()

with picture("Crystal", high=2.2, tilt=10):
    crystal((0, 0, -0.95), 0.42, 1.9, "#56d3e6", rz=10)
    crystal((0.42, -0.1, -0.9), 0.22, 0.95, "#8fe8f2", ry=20)

with picture("Fossil", high=2.1, tilt=6):
    rock(0.92, (0, 0.2, 0), STONE, seed=14, s=(1, 0.5, 0.95), cuts=16)
    tube([(0.62 * (1 - k / 22) * math.cos(k * 0.62), -0.34, 0.62 * (1 - k / 22) * math.sin(k * 0.62)) for k in range(21)], 0.13, "#eadfc6", "stone", 0.05)

with picture("Shield", high=2.2, tilt=6):
    pts = curve([(-0.72, 0.72), (0, 0.86), (0.72, 0.72), (0.68, -0.1), (0, -0.95), (-0.68, -0.1)], 6)
    slab(pts, 0.18, IRON, "metal", 0.05)
    slab([(x * 0.84, z * 0.84) for x, z in pts], 0.18, "#3f7fa6", "matt", 0.05, loc=(0, -0.05, 0))
    slab([(-0.1, -0.76), (0.1, -0.76), (0.1, 0.68), (-0.1, 0.68)], 0.18, "#f0d9a0", bevel=0.02, loc=(0, -0.08, 0))

with picture("Caravan", high=2.25, tilt=12, turn=14):
    box((1.5, 0.8, 0.3), (0, 0, -0.35), OAK, "wood", 0.04)
    cyl(0.52, 1.4, (0, 0, -0.08), LINEN, "cloth", ry=90)
    for x in (-0.5, 0, 0.5):
        lathe([(0.55, -0.04), (0.55, 0.04)], (x, 0, -0.08), "#c9b88f", "cloth", ry=90)
    for x in (-0.5, 0.5):
        lathe([(0.34, -0.06), (0.34, 0.06), (0.24, 0.06), (0.24, -0.06)], (x, -0.46, -0.62), OAK_DARK, "wood", rx=90)
        ball(0.1, (x, -0.48, -0.62), BRASS, "metal", detail=3)
        box((0.5, 0.06, 0.06), (x, -0.46, -0.62), OAK_DARK)
        box((0.06, 0.06, 0.5), (x, -0.46, -0.62), OAK_DARK)

with picture("Drain", high=2.35, tilt=0):  # a wave
    slab(curve([(-0.95, -0.7), (-0.8, 0.0), (-0.2, 0.68), (0.5, 0.6), (0.8, 0.2), (0.42, 0.3), (0.2, 0.02), (0.36, -0.36), (0.95, -0.45), (0.95, -0.75)]), 0.3, WATER, "wet", 0.07)
    tube([(-0.62, -0.18, 0.04), (-0.12, -0.18, 0.56), (0.45, -0.18, 0.5), (0.74, -0.18, 0.24)], 0.09, "#eaf8ff")

with picture("Music", high=2.1, tilt=0):
    for x in (-0.42, 0.5):
        ball(0.27, (x - 0.12, 0, -0.55), "#f2b632", s=(1.2, 0.6, 0.9), ry=-15)
        box((0.12, 0.14, 1.15), (x + 0.12, 0, 0.0), "#f2b632", bevel=0.03)
    box((1.05, 0.15, 0.26), (0.17, 0, 0.55), "#f2b632", bevel=0.04, ry=-6)

with picture("Snow", high=2.1, tilt=0):
    for a in (0, 60, 120):
        with at(ry=a):
            box((0.16, 0.16, 1.7), c="#d5efff", bevel=0.05)
            for side in (-1, 1):
                for lean in (-1, 1):
                    box((0.12, 0.14, 0.42), (lean * 0.15, 0, side * 0.6), "#d5efff", bevel=0.04, ry=lean * side * 45)


def bend(side):
    """An arrow that comes back, its head to the left (-1) or to the right (1)."""
    arc = [math.radians(90 - k * 10) for k in range(19)]
    pts = [(-0.95, 0.36), (-0.32, 0.92), (-0.32, 0.54), (0.3, 0.54)]
    pts += [(0.32 + 0.64 * math.cos(a), -0.1 + 0.64 * math.sin(a)) for a in arc]
    pts += [(-0.5, -0.74), (-0.5, -0.38)]
    pts += [(0.32 + 0.28 * math.cos(a), -0.1 + 0.28 * math.sin(a)) for a in reversed(arc)]
    pts += [(0.3, 0.18), (-0.32, 0.18), (-0.32, -0.2)]
    pts = [(-side * x, z) for x, z in pts]
    slab(pts if side < 0 else pts[::-1], 0.3, "#7a3f1d", "wood", 0.05)


with picture("Undo", high=2.1, tilt=0, contour=3):
    bend(-1)

with picture("Redo", high=2.1, tilt=0, contour=3):
    bend(1)


with picture("Heart", high=2.15, tilt=0):
    pts = curve([(0, -0.88), (-0.62, -0.3), (-0.9, 0.22), (-0.72, 0.68), (-0.34, 0.74), (0, 0.42), (0.34, 0.74), (0.72, 0.68), (0.9, 0.22), (0.62, -0.3)], 5)
    slab(pts, 0.4, "#d03a34", "wet", 0.14)

with picture("Shove", high=2.2, tilt=0):  # an open hand of stone
    rock(0.55, (0.02, 0, -0.35), STONE, seed=31, s=(1.05, 0.7, 1.0))
    for i, (x, z, turn, long) in enumerate(((-0.46, 0.28, -14, 0.62), (-0.16, 0.48, -4, 0.74), (0.16, 0.46, 5, 0.72), (0.45, 0.28, 15, 0.6))):
        with at((x, 0, z), ry=turn):
            rock(0.2, (0, 0, -0.14), "#b8a88c", seed=40 + i, s=(0.85, 0.85, long * 1.9))
    with at((0.66, -0.06, -0.3), ry=52):
        rock(0.2, (0, 0, 0.1), "#b8a88c", seed=47, s=(0.9, 0.85, 1.5))

with picture("Stomp", high=2.2, tilt=0):  # a stone foot, and the ground gives way
    rock(0.4, (-0.12, 0, 0.5), STONE, seed=51, s=(0.95, 0.8, 1.15))
    rock(0.44, (0.1, 0, -0.12), "#b8a88c", seed=52, s=(1.5, 0.8, 0.8))
    for x, turn in ((-0.72, 24), (0.02, 0), (0.76, -24)):
        with at((x, -0.1, -0.68), ry=turn):
            box((0.52, 0.2, 0.17), c="#e8862e", bevel=0.06)

with picture("Volley", high=2.2, tilt=0):  # thrown stones with their trails
    for x, z, r, seed in ((0.42, 0.5, 0.4, 61), (-0.2, -0.02, 0.29, 62), (0.52, -0.5, 0.25, 63)):
        for k in (-0.5, 0.5):
            with at((x - r * 1.15, 0.12, z - r * 1.15 + k * r * 0.4), ry=-45):
                box((r * 1.7, 0.1, r * 0.26), c="#f7cf5a", bevel=0.03)
        rock(r, (x, 0, z), STONE, seed=seed, s=(1, 0.9, 1))

with picture("Dash", high=2.2, tilt=0):
    for x, c in ((-0.52, "#f2b43c"), (0.24, "#f7d880")):
        pts = [(-0.34, 0.82), (0.02, 0.82), (0.62, 0), (0.02, -0.82), (-0.34, -0.82), (0.2, 0)]
        slab([(a + x, b) for a, b in pts], 0.3, c, "wood", 0.06)

with picture("Leave", high=2.2, tilt=0):  # out of the door
    slab([(-0.9, -0.9), (0.2, -0.9), (0.2, 0.9), (-0.9, 0.9)], 0.16, OAK, "wood", 0.04)
    slab([(-0.72, -0.86), (0.02, -0.86), (0.02, 0.72), (-0.72, 0.72)], 0.1, "#2b1c14", bevel=0.01, loc=(0, -0.08, 0))
    slab([(-0.36, -0.16), (0.36, -0.16), (0.36, -0.42), (0.98, 0), (0.36, 0.42), (0.36, 0.16), (-0.36, 0.16)], 0.2, "#f7cf5a", "wood", 0.05, loc=(0, -0.24, 0))
