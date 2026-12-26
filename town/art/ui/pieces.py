"""What frames are made of, twice as large as on screen. Those marked `stretch` are cut into nine; see Ui/Skin.luau.

One world unit is 100 pixels. All of it could have been made by the townspeople: oak, iron, leather, cloth, parchment, wax, stone.
"""
import math, random

from kit import at, ball, box, curve, cyl, lathe, picture, ring, rock, sheet_of, slab, tube

OAK, OAK_DARK, OAK_PALE = "#8a5a33", "#5c3a24", "#c08a52"
IRON, BRASS = "#5b5f66", "#d9a441"
LEATHER, WELT, PARCHMENT = "#4b2c21", "#a8743f", "#efdcb0"


def rough(points, by, seed):
    r = random.Random(seed)
    return [(x + r.uniform(-by, by), z + r.uniform(-by, by)) for x, z in points]


def outline(w, h, step=0.24, corner=0.08, by=0.012, seed=1):
    """A rectangle cut out by hand, its corners taken off."""
    a, b = w / 2, h / 2
    pts = []
    for (x0, z0), (x1, z1) in (((-a + corner, -b), (a - corner, -b)), ((a, -b + corner), (a, b - corner)),
                               ((a - corner, b), (-a + corner, b)), ((-a, b - corner), (-a, -b + corner))):
        n = max(1, round(math.hypot(x1 - x0, z1 - z0) / step))
        pts += [(x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n) for i in range(n + 1)]
    return rough(pts, by, seed)


def welt(a, r=0.012, y=0.0):
    """A cord sewn in along the edge of a square of leather. Without stitches: it is stretched with the frame."""
    corner = 0.12
    tube([(-a + corner, y, -a), (a - corner, y, -a), (a, y, -a + corner), (a, y, a - corner), (a - corner, y, a), (-a + corner, y, a),
          (-a, y, a - corner), (-a, y, -a + corner)], r, WELT, "cloth", closed=True)


def nail(x, z, r=0.055, y=-0.12, c=IRON):
    ball(r, (x, y, z), c, "metal", (1, 0.6, 1))


flat = dict(tilt=0, contour=1.6)

# One wide oak plank with iron at both ends: the goods hang on it
with picture("Beam", size=(400, 112), high=1.12, **flat):
    box((3.84, 0.2, 0.92), c=OAK, kind="wood", bevel=0.07, wobble=0.012)
    for side in (-1, 1):
        box((0.2, 0.26, 0.98), (side * 1.62, 0, 0), IRON, "metal", 0.03)
        for z in (-0.33, 0.33):
            nail(side * 1.62, z, 0.05, -0.14, "#8d939c")

# Parchment, for what somebody writes to you
with picture("Note", size=(200, 120), high=1.2, contour=1.2, tilt=0):
    slab(outline(1.88, 1.08, 0.12, 0.03, 0.016, 7), 0.05, "#caa468", "cloth", 0.02)
    slab(outline(1.8, 1.0, 0.1, 0.05, 0.02, 8), 0.05, PARCHMENT, "cloth", 0.02, loc=(0, -0.03, 0))

# The same leather in a thin oak edge: everything smaller than a page
with picture("Panel", size=(160, 160), high=1.6, **flat):
    slab(outline(1.5, 1.5, 0.5, 0.1, 0.006, 6), 0.2, OAK, "wood", 0.045)
    slab(outline(1.34, 1.34, 0.5, 0.07, 0, 6), 0.2, "#2f1a13", "cloth", 0.0, loc=(0, -0.004, 0))
    slab(outline(1.3, 1.3, 0.5, 0.07, 0, 6), 0.2, LEATHER, "leather", 0.02, loc=(0, -0.02, 0))

# A page: tanned leather in an oak frame with brass corners
with picture("Sheet", size=(360, 360), high=3.6, **flat):
    box((3.3, 0.04, 3.3), (0, 0.1, 0), LEATHER, "leather", 0)
    welt(1.42, 0.014, 0.07)
    for z, s in ((1.62, 1), (-1.62, 2)):
        box((3.5, 0.24, 0.24), (0, 0, z), OAK, "wood", 0.05, seed=s, wobble=0.008)
    for x, s in ((1.62, 3), (-1.62, 4)):
        with at((x, 0.01, 0), ry=90):
            box((3.4, 0.22, 0.24), c=OAK, kind="wood", bevel=0.05, seed=s, wobble=0.008)
    for x in (-1, 1):
        for z in (-1, 1):
            with at((x * 1.62, -0.14, z * 1.62), s=(x, 1, z)):
                slab([(-0.42, -0.1), (-0.36, 0.13), (0.13, 0.13), (0.13, -0.36), (-0.1, -0.42), (-0.12, -0.12)], 0.06, BRASS, "metal", 0.02)
                for a, b in ((0, 0), (-0.27, 0.01), (0.01, -0.27)):
                    nail(a, b, 0.04, -0.05, "#8a5f22")

# A key. Pale, so that the game can give it any colour
with picture("Key", size=(120, 120), high=1.2, **flat):
    slab(outline(1.1, 1.02, 0.3, 0.12, 0.008, 3), 0.3, "#7c7c7c", "stone", 0.05, loc=(0, 0.1, -0.03))
    slab(outline(1.08, 0.98, 0.3, 0.14, 0.01, 5), 0.2, "#d4d4d4", "wood", 0.09, loc=(0, -0.05, 0.03))

# Where something lies in the wood: bars, empty places
with picture("Well", size=(80, 48), high=0.48, contour=0, tilt=0):
    slab(outline(0.78, 0.46, 0.3, 0.09, 0, 1), 0.1, "#c08a52", "wood", 0.03)
    slab(outline(0.7, 0.38, 0.3, 0.07, 0, 1), 0.1, "#2b1c14", "matt", 0.02, loc=(0, -0.02, 0))

# A slice of a trunk: what the keys at the foot of the screen stand on
with picture("Slice", size=(200, 200), high=2.0, tilt=0, contour=2):
    r = random.Random(6)
    n = 34
    edge = [1 + r.uniform(-0.018, 0.018) + 0.02 * math.sin(3 * i / n * math.tau) for i in range(n)]
    def round_(k):
        return [(0.93 * k * e * math.cos(i / n * math.tau), 0.93 * k * e * math.sin(i / n * math.tau)) for i, e in enumerate(edge)]
    slab(round_(1), 0.34, "#5a3a26", "stone", 0.05)
    slab(round_(0.88), 0.34, "#dfb27a", "matt", 0.03, loc=(0, -0.05, 0))
    for k, c in ((0.74, "#c99659"), (0.7, "#e3b981"), (0.54, "#cf9d61"), (0.5, "#e6be88"), (0.32, "#cf9d61"), (0.28, "#e6be88"), (0.1, "#c08a4e")):
        slab(round_(k), 0.34, c, "matt", 0.0, loc=(0, -0.05 - (1 - k) * 0.02, 0))

# A carved round of the golem's own stone, moss on it: into the golem, and onto it
with picture("Round", size=(240, 240), high=2.4, tilt=0, contour=2):
    for i in range(14):
        a = i / 14 * math.tau
        rock(0.25, (0.97 * math.cos(a), 0.02, 0.97 * math.sin(a)), ("#b3a78f", "#a2967f", "#c1b59c")[i % 3], seed=i + 2, s=(1, 0.7, 1), ry=-math.degrees(a), cuts=9, bevel=0.04)
    cyl(0.93, 0.2, (0, 0, 0), "#8f836e", "stone", rx=90)
    lathe([(0.84, 0), (0.84, 0.05), (0.78, 0.05), (0.76, 0.02), (0.01, 0.02)], (0, -0.12, 0), "#d5c7a8", "stone", rx=90)
    for a, s in ((118, 1.1), (98, 0.8), (140, 0.7), (40, 0.75), (-60, 0.5)):
        a = math.radians(a)
        ball(0.2 * s, (1.0 * math.cos(a), -0.16, 1.03 * math.sin(a)), "#77ad3c", "cloth", (1.25, 0.6, 0.55), bumps=0.16, seed=int(s * 9), ry=90 - math.degrees(a))

# The town's cloth on a rod, two tails: how many live here
with picture("Banner", size=(200, 200), high=2.0, tilt=0, contour=2):
    def tails(u, v):
        low = -0.86 + 0.24 * (1 - abs(u))
        return u * 0.78, low + (v + 1) / 2 * (0.8 - low)
    sheet_of(1, 1, "#b23a2c", lambda x, z: 0.045 * math.sin(x * 9 + 0.6) * (0.9 - z) * 0.8, outline=tails)
    def hem(u, v):
        x, z = tails(u, v)
        return x * 0.86, z * 0.93 + 0.0
    sheet_of(1, 1, "#e0a93c", lambda x, z: 0.03 + 0.045 * math.sin(x * 9 + 0.6) * (0.9 - z) * 0.8, outline=hem)
    def field(u, v):
        x, z = tails(u, v)
        return x * 0.8, z * 0.89 + 0.0
    sheet_of(1, 1, "#c4432f", lambda x, z: 0.05 + 0.045 * math.sin(x * 9 + 0.6) * (0.9 - z) * 0.8, outline=field)
    cyl(0.06, 1.8, (0, -0.06, 0.82), OAK, "wood", ry=90)
    for x in (-1, 1):
        ball(0.1, (x * 0.88, -0.06, 0.82), BRASS, "metal")

# A tab of a page: cloth that hangs over the edge. Pale, for any colour
with picture("Tab", size=(160, 88), high=0.88, contour=1.4, tilt=0):
    pts = [(-0.76, -0.36), (0.62, -0.36), (0.76, 0), (0.62, 0.36), (-0.76, 0.36)]
    slab(pts, 0.1, "#a8a8a8", "cloth", 0.03)
    slab([(-0.72, -0.3), (0.59, -0.3), (0.7, 0), (0.59, 0.3), (-0.72, 0.3)], 0.1, "#d8d8d8", "cloth", 0.02, loc=(0, -0.02, 0))

# Wax
with picture("Seal", size=(112, 112), high=1.12, tilt=0, contour=1.6):
    r = random.Random(3)
    pts = curve([(0.46 * r.uniform(0.92, 1.1) * math.cos(i / 11 * math.tau), 0.46 * r.uniform(0.92, 1.1) * math.sin(i / 11 * math.tau)) for i in range(11)], 5)
    slab(pts, 0.16, "#b32a24", "wet", 0.07)
    lathe([(0.34, 0), (0.32, 0.05), (0.28, 0.05), (0.26, 0.0), (0.01, 0.0)], (0, -0.07, 0), "#c2342b", "wet", rx=90)

# The compass. The game turns all of it, so what points north is part of it: a red seal with its letter
with picture("Dial", size=(160, 160), high=2.1, tilt=0, contour=2):
    lathe([(0.96, 0.1), (0.96, -0.06), (0.9, -0.14), (0.8, -0.14), (0.76, -0.04), (0.76, 0.1)], c=BRASS, kind="metal", rx=90)
    cyl(0.8, 0.1, (0, -0.06, 0), PARCHMENT, "cloth", rx=90)
    for k in range(4):
        with at((0, -0.12, 0), ry=k * 90):
            for half, c in ((-1, "#8a5a33"), (1, "#5c3a24")):
                pts = [(0, 0), (half * 0.15, 0.15), (0, 0.56)]
                slab(pts if half < 0 else pts[::-1], 0.06, c, "matt", 0.01)
            if k:
                ball(0.075, (0, -0.1, 0.87), "#8a5f22", "metal", (1, 0.6, 1))
    ball(0.1, (0, -0.17, 0), BRASS, "metal", (1, 0.6, 1))
    cyl(0.33, 0.12, (0, -0.2, 0.62), "#c2342b", "matt", 0.03, rx=90)
    w, h, t, k = 0.14, 0.18, 0.085, 0.12
    slab([(-w, -h), (-w + t, -h), (-w + t, h - k - 0.05), (w - t, -h), (w, -h), (w, h), (w - t, h), (w - t, -h + k + 0.05), (-w + t, h), (-w, h)],
         0.05, "#fff3d2", "matt", 0.0, loc=(0, -0.28, 0.62))

# The golem from the front, broad enough for signs on every part of him: the page behind the golem key (Ui/CityFloorsView)
with picture("Body", size=(560, 420), high=4.2, tilt=4, contour=2.4):
    tones = ("#b3a285", "#a3937a", "#bcab8e", "#a89880")
    r = random.Random(12)

    def lump(x, z, size, sx=1.0, sz=1.0, y=0.0, c=None):
        rock(size, (x, y, z), c or r.choice(tones), seed=r.randrange(999), s=(sx, 0.7, sz), cuts=14)

    def moss(x, z, s, y=-0.12):
        ball(s, (x, y, z), r.choice(("#7fb244", "#6fa33c", "#8cbd4d")), "cloth", (1.35, 0.8, 0.42), bumps=0.14, seed=r.randrange(999))

    for side in (-1, 1):
        lump(side * 0.72, -1.55, 0.44, 1.15, 0.95)
        lump(side * 0.92, -1.78, 0.36, 1.35, 0.6, -0.1)
        lump(side * 0.62, -1.02, 0.42, 1.0, 0.95, 0.1)
        lump(side * 1.82, 0.62, 0.62, 1.1, 0.95, 0.1)
        lump(side * 1.38, 0.72, 0.46, 1.0, 0.9, 0.05)
        lump(side * 2.02, -0.05, 0.48, 0.95, 1.05)
        lump(side * 2.06, -0.72, 0.5, 0.95, 1.1, -0.05)
        lump(side * 1.98, -1.26, 0.42, 1.15, 0.8, -0.12)
        for x, z, s in ((1.82, 1.18, 0.5), (1.38, 1.12, 0.34), (2.18, 0.98, 0.32), (2.2, 0.24, 0.2)):
            moss(side * x, z, s)
        for x, z in ((1.7, 1.42), (2.05, 1.32)):
            ball(0.17, (side * x, -0.1, z + 0.08), "#4f8f3a", "cloth", (1, 0.9, 1.15), bumps=0.2, seed=int(x * 9))
    lump(0, -0.1, 1.12, 1.22, 0.92, 0.25)
    lump(-0.72, 0.28, 0.6, 1.1, 1, 0.05)
    lump(0.72, 0.28, 0.6, 1.1, 1, 0.05)
    lump(-0.55, -0.62, 0.55, 1.1, 0.9, 0.05)
    lump(0.55, -0.62, 0.55, 1.1, 0.9, 0.05)
    lump(0, 1.02, 0.66, 1.15, 0.95, -0.15, "#c0b092")
    lump(0, 0.62, 0.42, 1.5, 0.6, -0.4, "#b3a285")
    lump(0, 1.3, 0.42, 1.55, 0.42, -0.45, "#c9b999")
    for x, z, s in ((0, 1.64, 0.5), (-0.42, 1.5, 0.26), (0.42, 1.5, 0.26), (-0.9, 0.82, 0.24), (0.9, 0.82, 0.24)):
        moss(x, z, s)
    for side in (-1, 1):
        ball(0.1, (side * 0.25, -0.72, 1.1), "#ffd94a", "glow", (1.35, 0.6, 0.8))
    # The light of his heart falls out of the cave in his chest
    slab(curve([(-0.52, -0.55), (-0.52, 0.05), (0, 0.4), (0.52, 0.05), (0.52, -0.55)], 6), 0.1, "#3a2318", "matt", 0.02, loc=(0, -0.62, 0))
    ball(0.3, (0, -0.62, -0.2), "#ff9a2e", "glow", (1.1, 0.3, 1))
