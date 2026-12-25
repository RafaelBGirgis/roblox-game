# set: WorldFrostcrown
"""The Frostcrown: slate under snow, blue ice that glows a little, snow-laden firs and what giants left in the cold."""
from model import *

ROUGH = "Shelf Ribs Cave Needle Beacon Yawn Chair Cairn Boulder".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise

SLATE, SLATE_TOP, SLATE_LOW = "#b3bfd2", "#dde5ef", "#8593ae"
SNOW, SNOW_LOW = "#fbfdff", "#cfe0f4"
ICE, ICE_TOP, ICE_LOW = "#6cd6e8", "#d6faff", "#35a9d4"
FIR, FIR_LOW = "#4fb56c", "#2f8c68"
WARM, FLAME = "#ffc468", "#ff8a3e"
RED, CREAM, BLUE, GOLD = "#dc4a38", "#fbeecb", "#4a9ddb", "#f2b83c"
WOOD, WOOD_LOW = BARK, BARK_LOW
GLINT = "#8ff0ff"


def slate(m, parts, voxel, size, tris, seed=0, snowy=0.5):
    skin, joint = stones(fine(fused(parts, voxel), voxel * 0.75), size, seed=seed)
    m.add(skin, SLATE, top=SLATE_TOP, low=SLATE_LOW, moss=SNOW, mossy=snowy, joint=joint, sharp=50, tris=tris)


def block(w, d, h, rng):
    """One hewn stone of a wall, a little askew: 12 triangles. Its middle is at 0, its face to +Y"""
    b = box((0, 0, 0), (w, d, h), 0)
    b.V *= 1 + rng.uniform(-0.09, 0.05, b.V.shape)
    b.V[b.V[:, 1] > 0] *= (0.86, 1, 0.84)
    return b


def tower(m, rings, seed=0, open_=0.9):
    """Rings of fitted stones round a dark core. rings: (height of its foot, height, radius, how many stones, x)"""
    rng = np.random.default_rng(seed)
    for k, (z, h, r, count, x) in enumerate(rings):
        m.add(lathe([(r - 1.0, z - 0.2), (r - 1.0, z + h + 0.2)], (x, 0, 0), count), "#7f8aa6", patchy=0)
        for i in range(count):
            a = (i + k % 2 * 0.5 + rng.uniform(-0.07, 0.07)) * 360 / count
            w = 2 * math.pi * r / count * rng.uniform(0.93, 1.03)
            b = block(w, 3.2, h * rng.uniform(0.92, 1.0), rng).moved((0, r - 0.9 + rng.uniform(-0.25, 0.4), 0)).moved((x, 0, z + h / 2), (0, 0, a))
            m.add(b, (SLATE, "#c3cede", "#a7b5cc")[int(rng.integers(3))], top=SLATE_TOP, low=SLATE_LOW, sharp=28)


def snow(m, at, r, seed=0, tris=None, detail=2):
    """A soft cap or heap of snow, flat underneath"""
    b = ball(detail=detail)
    b.V[:, 2] = np.where(b.V[:, 2] < 0, b.V[:, 2] * 0.3, b.V[:, 2])
    b = rough_(b, 0.6, 0.12, seed).moved(at, (0, 0, seed * 40 if abs(r[0] - r[1]) < 0.2 * r[0] else 0), r)
    m.add(b, SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=tris)


def ice(m, mesh, tris=None, sharp=20):
    m.add(mesh, ICE, top=ICE_TOP, low=ICE_LOW, sharp=sharp, patchy=0.1, tris=tris)


def wood(m, mesh, colour=WOOD, tris=None):
    m.add(mesh, colour, low=WOOD_LOW, sharp=30, tris=tris)


def shard(at, r, h, turn=(0, 0, 0), sides=5):
    return lathe([(0, 0), (r * 0.8, 0), (r, h * 0.3), (r * 0.8, h * 0.78), (0, h)], sides=sides).moved(at, turn)


def icicle(at, r, long, sides=5):
    return lathe([(0, -long), (r * 0.45, -long * 0.5), (r, 0), (0, 0.1)], at, sides)


def pole(a, b, r, sides=5):
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = (a + b) / 2 + np.array((0.03, 0.02, 0)) * np.linalg.norm(b - a)
    return tube([a, mid, b], [r, r * 0.92, r * 0.85], sides)


def tent(w, h, l):
    V = [(-w, -l, 0), (w, -l, 0), (0, -l, h), (-w, l, 0), (w, l, 0), (0, l, h)]
    return Mesh(V, [(0, 1, 2), (3, 5, 4), (0, 2, 5), (0, 5, 3), (1, 4, 5), (1, 5, 2), (0, 3, 4), (0, 4, 1)])


def tier(z0, h, r, seed, lobes=5, sides=10, white=1.0):
    t = lathe([(0, z0 + h * 0.3), (r * 0.86, z0 + h * 0.04), (r, z0 + h * 0.13), (r * 0.5, z0 + h * 0.58), (0, z0 + h)], sides=sides)
    a = np.arctan2(t.V[:, 1], t.V[:, 0])
    out = np.hypot(t.V[:, 0], t.V[:, 1]) / r
    wave = np.cos(lobes * a + seed * 1.7)
    t.V[:, :2] *= (1 + 0.17 * wave * out)[:, None]
    t.V[:, 2] -= (0.12 * wave + 0.1) * h * out**2
    t = paint(t, FIR, low=FIR_LOW, sharp=75, patchy=0.1, seed=seed)
    N = t.normals()
    share = np.where(out < 0.75, 1.0, np.clip(0.4 + 0.65 * np.cos(lobes * a + seed * 1.7), 0, 1)) * (N[:, 2] > -0.25) * white
    t.C = t.C + (linear(SNOW) - t.C) * share[:, None]
    under = np.clip(-N[:, 2] * 1.5, 0, 0.6)
    t.C = t.C * (1 - 0.45 * under)[:, None]
    return t


# ---- firs


def FirSnowy(m):
    """Broad and heavy, 30 tall"""
    wood(m, tube([(0, 0, -3), (0.2, 0, 4), (0.5, 0.1, 9)], [1.3, 1.1, 0.8], 6))
    for i, (z, h, r) in enumerate([(5.5, 9, 8.2), (11.5, 8.5, 6.4), (17, 7.5, 4.7), (22, 6, 3.1), (25.6, 4.6, 1.7)]):
        m.add(tier(z, h, r, i + 3).moved((0.12 * i * i * 0.4, 0.1 * i, 0), (0, 0, i * 37)))
    snow(m, (0.9, 0.4, 29.6), (1.3, 1.2, 1.1), 2, detail=1)
    m.tris = 224


def FirSlim(m):
    """Tall and thin with a nodding top, 36 tall"""
    wood(m, tube([(0, 0, -3), (-0.2, 0, 5), (0, 0.2, 11)], [1.0, 0.85, 0.6], 6))
    for i in range(6):
        z, r = 7 + i * 4.6, 4.6 - i * 0.62
        m.add(tier(z, 6.4, r, i + 11, lobes=4, sides=8).moved((0.05 * i * i, 0, 0), (0, 0, i * 53)))
    wood(m, tube([(1.2, 0, 33.5), (1.9, 0, 35.6), (2.9, 0, 35.9)], [0.35, 0.25, 0.15], 4), FIR_LOW)
    snow(m, (3.1, 0, 35.2), (1.2, 1.1, 1.0), 5, detail=1)
    m.tris = 190


# ---- ice


def Horn(m):
    """One horn of the crown, 80 tall: leans out to the front and bends up again"""
    way = curve([(0, 0, -7), (0, 8, 13), (0, 17, 33), (0, 21, 52), (0, 19, 68), (0, 14, 81)], 9)
    r = np.array([10.4, 10.2, 9.6, 8.8, 7.6, 6.2, 4.6, 2.7, 0.3])
    horn = tube(way, r, 5)
    twist = horn.V[:, 2] * 0.012
    c, s = np.cos(twist), np.sin(twist)
    off = horn.V[:, :2] - np.interp(horn.V[:, 2], way[:, 2], way[:, 1])[:, None] * np.array((0, 1))
    horn.V[:, 0], horn.V[:, 1] = c * off[:, 0] - s * off[:, 1], s * off[:, 0] + c * off[:, 1] + (horn.V[:, 1] - off[:, 1])
    ice(m, horn)
    ice(m, shard((8.5, 4, -4), 4.6, 31, (12, 22, 0)))
    ice(m, shard((-8, 6, -4), 4.0, 24, (-18, -20, 0)))
    ice(m, shard((1, -8, -4), 3.4, 17, (-24, 6, 0), 4))
    snow(m, (0, 1, 0), (11, 10, 4), 4, detail=1)
    m.glow(shard((0, 13.2, 80.5), 1.7, 8, (-22, 0, 0), 4), GLINT)
    m.tris = 170


def Crystals(m):
    """A stand of ice, 30 tall"""
    ice(m, shard((0, 0, -2), 3.3, 32, (4, -5, 20)))
    ice(m, shard((3.5, 1.5, -2), 2.4, 22, (-8, 28, 0)))
    ice(m, shard((-3.6, 0.6, -2), 2.2, 18, (6, -30, 50)))
    ice(m, shard((0.6, -3.8, -2), 1.9, 14, (32, 6, 0), 4))
    ice(m, shard((-1, 3.8, -2), 1.6, 11, (-36, -8, 0), 4))
    snow(m, (0, 0, -0.4), (7.5, 7, 2.2), 1, detail=1)
    m.glow(shard((-7.6, 3.6, 0), 1.5, 4.4, (20, -30, 10), 4), "#c9b6ff")
    m.glow(shard((9.6, 3.2, 14.6), 0.9, 5.5, (-8, 28, 0), 4), GLINT)
    m.tris = 125


def Shelf(m):
    """Three slabs of ice like steps out of a wall, 46 wide; the wall is behind (-Y)"""
    rng = np.random.default_rng(5)
    for step in range(3):
        w, d, z = 23 * (1 - step * 0.2), 18 - step * 3, step * 8
        a = np.arange(9) * 2 * math.pi / 9 + rng.uniform(-0.18, 0.18, 9)
        k = rng.uniform(0.86, 1.08, 9)
        ring = lambda much, up: [(math.cos(b) * w * q * much, math.sin(b) * d * q * much, up) for b, q in zip(a, k)]
        V = ring(0.72, -1.5) + ring(1, 2.2) + ring(0.95, 5.4) + [(0, 0, -1.5), (0, 0, 5.8)]
        T = [(27, (i + 1) % 9, i) for i in range(9)] + [(28, 18 + i, 18 + (i + 1) % 9) for i in range(9)]
        for r in (0, 9):
            for i in range(9):
                j = (i + 1) % 9
                T += [(r + i, r + j, r + 9 + j), (r + i, r + 9 + j, r + 9 + i)]
        at = ((step - 1) * 7, -5 - step * 7, z)
        ice(m, Mesh(V, T).moved(at, (0, 0, -(step - 1) * 9)), sharp=25)
        cap = lathe([(0, 5.2), (0.86, 5.2), (0.7, 6.6), (0, 7.2)], sides=8).moved(size=(w, d, 1))
        m.add(cap.moved((at[0], at[1] - 2, z)), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
        for i in range(3 - step):
            ice(m, icicle((at[0] - w * 0.6 + i * w * 0.55, at[1] + d * 0.72, z + 1), 1.4, 9 - i * 2 + step))
    m.glow(shard((-20, 6, 3), 1.3, 7, (-20, -25, 0), 4), GLINT)
    m.reach = 5
    m.tris = 200


def Fall(m):
    """A frozen waterfall lying down its slope: 48 long along Y (the bottom is at +Y), 26 wide"""
    rng = np.random.default_rng(2)
    for i in range(8):
        x = -10.5 + i * 3
        long = 24 + rng.uniform(-9, 2) + (3 if 1 < i < 6 else 0)
        up = 2.6 + (i % 2) * 1.6
        way = [(x * 0.8, -27, up + 1), (x, -14, up + 1.4), (x * 1.04, long * 0.35, up + 0.6), (x * 1.08, long, 0.4)]
        ice(m, tube(way, [2.6, 3.0, 2.7, 0.5], 5).moved(size=(1, 1, 1.15)), sharp=30)
    ice(m, box((0, -2, 0.6), (22, 46, 3.4), 1.2))
    snow(m, (0, -27, 1.5), (15, 6, 6.4), 0, detail=2, tris=60)
    for i, x in enumerate([-9, 1, 10]):
        ice(m, rock((x, 27 + i % 2 * 2, 1.5), (9, 8, 6), i + 5, detail=1), tris=26)
    m.glow(shard((5, 20, 3), 1.1, 5, (30, 0, 0), 4), GLINT)
    m.tris = 200


def Ribs(m):
    """The rib cage of an old giant, turned to crystal: the spine 88 long along Y, 44 tall"""
    spine = tube(curve([(0, -44, 0), (0, -20, 1.5), (0, 0, 2), (0, 22, 1.5), (0, 44, -1)], 7), 3.6, 5)
    ice(m, spine)
    for i in range(-2, 3):
        y, s = i * 17.0, 1 - abs(i) * 0.13
        snow(m, (0, y, 2), (6 * s, 6 * s, 5 * s), i + 3, detail=1)
        for side in (-1, 1):
            lean = math.sin(i * 2.1 + side) * 3
            way = curve([(side * 25 * s, y, -5), (side * 31 * s, y + lean * 0.5, 12 * s), (side * 28 * s, y + lean, 27 * s), (side * 18 * s, y + lean * 1.6, 39 * s), (side * 10 * s, y + lean * 2, 44 * s)], 5)
            ice(m, tube(way, np.array([3.9, 3.5, 3.0, 2.2, 0.5]) * s, 4))
            if i == 0:
                m.glow(shard((side * 10 * s, y + lean * 2, 41 * s), 1.8, 6, (0, -side * 50, 0), 4), "#c9b6ff")
    m.tris = 190
    m.reach = 8


def Cave(m):
    """The mouth of an ice cave, 56 wide and 40 tall; it looks out to +Y"""
    for side in (-1, 1):
        ice(m, shard((side * 19, 0, -20), 8.5, 60, (0, side * 8, side * 20), 5), sharp=20)
        ice(m, shard((side * 27, 3, -8), 4.5, 30, (10, side * 22, 0), 4))
    lintel = rock((0, -1, 31), (58, 19, 12), seed=7, cuts=22, detail=2, rough=0.02)
    ice(m, lintel.moved(turn=(0, 3, 0)))
    snow(m, (-2, -1, 35.5), (25, 9.5, 4.5), 3)
    m.add(box((0, -7, 12), (30, 3, 40), 0.5), "#232b47", low="#151a30", patchy=0.05)
    for i, (x, long) in enumerate([(-9, 11), (-3, 7), (2, 12), (8, 8), (13, 5)]):
        ice(m, icicle((x, 2 + i % 2, 26), 1.5, long))
    wood(m, pole((-11, 14, -1), (-11, 14, 3.4), 0.4, 4))
    wood(m, pole((-6, 3, -1), (-5, 3, 4.2), 0.3, 4))
    m.glow(ball((-5, 3, 5.2), 1.4, 1), WARM)
    m.glow(shard((2, 0, 1), 1.3, 4.4, (20, 30, 0), 4), "#c9b6ff")
    m.glow(shard((8, 0, 2), 1.6, 5.4, (-15, -20, 0), 4), GLINT)
    m.tris = 210
    m.reach = 10


# ---- stone


def Needle(m):
    """Three leaning blades of slate with snow on their heads, 60 tall"""
    rng = np.random.default_rng(3)
    for i, (x, y, h, lx, ly) in enumerate([(0, 0, 60, 3, -3), (10, 5, 42, 7, 4), (-9, -6, 30, -6, -4)]):
        r = h * 0.1 + 4.6
        blade = lathe([(r * 1.1, -8), (r, h * 0.22), (r * 1.04, h * 0.27), (r * 0.8, h * 0.55), (r * 0.86, h * 0.6), (r * 0.56, h * 0.92), (0, h)], sides=6)
        blade.V[:, :2] *= 1 + rng.uniform(-0.13, 0.13, (len(blade.V), 1))
        lean = np.clip(blade.V[:, 2] / h, 0, 1) ** 1.5
        blade.V[:, 0] += lx * lean + x
        blade.V[:, 1] += ly * lean + y
        m.add(blade, (SLATE, "#c3cede", "#a7b5cc")[i], top=SLATE_TOP, low=SLATE_LOW, sharp=24)
        snow(m, (x + lx * 0.95, y + ly * 0.95, h * 0.93), (r * 0.72, r * 0.68, r * 0.62), i, detail=1, tris=30)
        snow(m, (x + r * 0.7, y + r * 0.6, -0.5), (r * 0.9, r * 0.8, r * 0.45), i, detail=1, tris=24)
    m.tris = 215


def Beacon(m):
    """The fire on the roof of the world, 96 tall"""
    rings = []
    z = -13.0
    for k, (h, r) in enumerate([(13, 14.6), (9, 12.6), (8.6, 11.2), (8.4, 10.4), (8.2, 9.8), (8, 9.4), (8, 9.2), (7.6, 9.4)]):
        rings.append((z, h, r, 8 - k // 3, 2.0 * math.sin(max(z, 0) / 60 * math.pi) - 0.4))
        z += h
    tower(m, rings, 4)
    for z, r in [(17.4, 11.6), (42.6, 10.4)]:
        m.add(lathe([(r - 2, z - 1), (r, z - 0.6), (r + 0.3, z + 0.7), (r - 2, z + 1.4)], (1.6, 0, 0), 10), SNOW, low=SNOW_LOW, sharp=60, patchy=0.03)
    for i in range(5):
        a = i * 1.257 + 0.9
        snow(m, (math.cos(a) * 14, math.sin(a) * 14, 0), (7, 6, 4.5), i, detail=1)
    wood(m, drum((0, 0, 58), 11.4, 2.2, 10.6, sides=10, bevel=0.4), WOOD_LOW)
    m.add(lathe([(0, 60), (5.8, 60), (8.6, 66), (8.2, 67.4), (0, 66.4)], sides=10), SLATE_LOW, top=SLATE, sharp=40)
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        wood(m, pole((math.cos(a) * 9.8, math.sin(a) * 9.8, 60), (math.cos(a) * 8.4, math.sin(a) * 8.4, 84), 0.8))
    roof = lathe([(0, 82.4), (11.6, 82.6), (12.6, 83.6), (8.2, 87.5), (4.8, 91.5), (1.6, 95), (0, 97.5)], sides=12)
    roof.V[:, 0] += 1.5 * np.clip((roof.V[:, 2] - 86) / 10, 0, 1) ** 2
    roof = paint(roof, RED, low="#b03430", sharp=60)
    stripe = np.sin(roof.V[:, 2] * 0.9) > 0.3
    roof.C[stripe] = linear(SNOW) * 0.97
    m.add(roof)
    snow(m, (1.6, 0, 96.2), (1.6, 1.6, 1.8), 2, detail=1)
    for i in range(6):
        a, z = i * 1.05, 14 + i * 8
        r = 11.9 - z * 0.035
        m.glow(box((math.sin(a) * r + 1.5 * math.sin(z / 60 * math.pi), math.cos(a) * r, z), (2.0, 1.1, 3.4), 0, (0, 0, -math.degrees(a))), WARM)
    m.glow(lathe([(0, 66.6), (4.2, 67.5), (4.6, 70), (3.2, 73.5), (2.4, 76), (0.9, 80), (0, 82)], sides=6), FLAME)
    m.glow(lathe([(0, 67.6), (2.4, 69), (1.8, 73), (0, 77)], (0.6, 0.3, 0.5), 4), "#ffe27a")
    m.tris = 830
    m.reach = 10


def Yawn(m):
    """The face of an old giant asleep in his nightcap, his mouth a cave 50 wide and 56 high. 105 wide, 135 tall"""
    # boulders fitted to each other like the golem's, round a darker core
    core = "#8795b2"
    m.add(box((0, -34, 28), (70, 8, 62), 0), ICE_LOW, low="#2a7fae", patchy=0.05)
    m.add(box((0, -13, 77), (74, 32, 30), 0), core, patchy=0)
    for side in (-1, 1):
        m.add(box((side * 38, -11, 28), (14, 38, 66), 0), core, patchy=0)
    stones_ = [((0, 2, 71), (37, 54, 32), 11), ((-17, -4, 91), (38, 46, 20), 12), ((18, -4, 91), (38, 46, 21), 13), ((0, 29.5, 78), (13, 15, 19), 14), ((0, 33, 67.5), (18, 16, 15), 15)]
    for i, side in enumerate((-1, 1)):
        stones_ += [((side * 39, -5, 5), (32, 54, 29), 20 + i), ((side * 40, -6, 27), (29, 55, 29), 22 + i), ((side * 38, -4, 49), (30, 57, 28), 24 + i), ((side * 32, 0, 72), (36, 55, 31), 26 + i), ((side * 47.5, -8, 66), (10, 17, 20), 28 + i), ((side * 21, 23, 77), (18, 14, 14), 30 + i)]
    for at, size, seed in stones_:
        r = rock(at, size, seed, cuts=18, detail=2, rough=0.03)
        m.add(r, (SLATE, "#c3cede", "#a7b5cc")[seed % 3], top=SLATE_TOP, low=SLATE_LOW, moss=SNOW, mossy=0.82, sharp=38, tris=28 if seed < 28 else 20)
    lip = "#b9a6d8"
    m.add(tube(curve([(-27, 19, 44), (-25, 20, 55), (-12, 21, 60), (12, 21, 60), (25, 20, 54), (27, 19, 43)], 7), 4.4, 5), lip, low="#8f7cba", sharp=80)
    m.add(tube(curve([(-27, 21, -1), (-10, 22, -2), (10, 22, -1), (27, 21, 0)], 5), 4.8, 5), lip, low="#8f7cba", sharp=80)
    for i, x in enumerate([-17, -6, 7, 18]):
        ice(m, box((x, 14, 52.5 - i % 2), (8.5, 5, 9 + i % 3), 0, (0, (i - 1.5) * 4, 0)))
    for i, x in enumerate([-14, 11]):
        ice(m, box((x, 14, 4.5), (8, 5, 7), 0, (0, 5 - i * 9, 0)))
    tongue = ball((0, -6, 0.2), (17, 23, 2.6))
    m.add(rough_(tongue, 8, 0.3), "#f29aaa", low="#cf6f8c", sharp=85, tris=70)
    for i in range(8):
        ice(m, icicle((-24 + i * 6.4 + (i % 3 - 1), -2 - i % 3 * 8, 60), 1.9, 9 + (i * 7) % 11, 4))
    ice(m, icicle((1, 35, 60.5), 1.5, 12))
    for side in (-1, 1):
        m.add(tube(curve([(side * 13, 29.6, 77), (side * 21, 31, 74.4), (side * 29, 28.4, 77.4)], 5), 1.1, 4), "#3c4a78", sharp=60)
        snow(m, (side * 21, 25, 87 - side), (11, 5, 3.6), 2 + side, detail=1, tris=28)
        ice(m, icicle((side * 28, 27, 85), 1.2, 7, 4))
        m.glow(ball((side * 30, 25.5, 71), 2.2, 1), GLINT)
        for i in range(3):
            ice(m, shard((side * (19 + i % 2 * 2), -16 + i * 11, 1), 2.4 - i * 0.3, 16 - i * 3, (0, side * (8 + i * 5), i * 30), 4))
    snow(m, (0, 32, 79.5), (5.6, 3.2, 3.4), 1, detail=1, tris=28)
    way = curve([(0, -4, 96), (4, -5, 112), (14, -6, 124), (30, -6, 127), (42, -4, 117), (47, -2, 100)], 12)
    r = np.array([36, 32, 27, 22, 18, 15, 12.5, 10.5, 9, 7.6, 6.4, 5.2]) * 0.86
    cap, sides = tube(way, r, 8), 8
    for k, (lo, hi) in enumerate([(0, 3), (3, 5), (5, 7), (7, 9), (9, 11)]):  # stripes, each a piece of its own
        faces = cap.T[lo * sides * 2 : hi * sides * 2]
        used, index = np.unique(faces, return_inverse=True)
        m.add(Mesh(cap.V[used], index.reshape(-1, 3)), (RED, CREAM)[k % 2], low=("#c23a34", "#f0dcae")[k % 2], sharp=75, patchy=0.05)
    m.add(rough_(tube(curve([(-39, -4, 95), (-20, 12, 97), (0, 17, 97), (20, 12, 97), (39, -4, 95), (20, -22, 96), (0, -26, 96), (-20, -22, 96), (-39, -4, 95)], 11), 7.5, 5), 5, 0.6), SNOW, low=SNOW_LOW, sharp=85)
    snow(m, (48, -2, 86), (7.5, 7.5, 9), 3, detail=1, tris=28)
    for i in range(6):
        side = -1 if i % 2 == 0 else 1
        snow(m, (side * (44 + i % 3 * 3), -22 + i * 8, -4), (13, 12, 8 + i % 3 * 2), i, detail=1, tris=18)
    for i in range(3):
        m.add(tent(2.6, 3.6, 3).moved((28 + i * 5, 30 + i * 6, 0), (0, 0, i * 57)), (RED, GOLD, BLUE)[i], sharp=20)
        m.glow(box((31.4 + i * 5, 33 + i * 6, 1.4), (0.9, 0.9, 1.5), 0), WARM)
    m.glow(ball((0, -25, 34), 6, 1), GLINT)
    m.add(lathe([(0, 0.35), (48, 0.35), (58, -4)], sides=16), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    m.tris = 3000
    m.reach = 16


# ---- what the tiny people built


def Hut(m):
    """A house of the tiny people under a load of snow, 11 tall; the door looks to +Y"""
    slate(m, [box((0, 0, -1.6), (8.4, 7, 5.2), 0.6)], 0.5, 2.4, 60, seed=2)
    m.add(box((0, 0, 3.4), (7.2, 5.8, 4.8), 0.25, (0, 0, 1.5)), "#e0b27c", low="#a9774c", sharp=30)
    for x in (-3.5, 3.5):
        wood(m, box((x, 2.9, 3.4), (0.5, 0.4, 4.8), 0.1), WOOD_LOW)
    roof = merged(*[box((0, side * 1.9, 7.2), (9.2, 4.9, 1.5), 0.6, (-side * 40, 0, 0), 2) for side in (-1, 1)])
    m.add(rough_(roof, 2.5, 0.22, 1), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    m.add(box((0, 3.05, 2.4), (1.5, 0.35, 2.8), 0.15), RED, low="#a8322c", sharp=30)
    m.add(box((2.1, -1.2, 9.2), (1.4, 1.4, 3.6), 0.2), SLATE_LOW, top=SLATE, sharp=30)
    snow(m, (2.1, -1.2, 10.9), (1.1, 1.1, 0.7), 1, detail=1)
    for x in (-2.2, 2.2):
        m.glow(box((x, 2.95, 3.7), (1.3, 0.3, 1.6), 0), WARM)
    m.tris = 170


def LiftHouse(m):
    """An end of the rope lift, 22 tall: the ropes leave along Y at 15"""
    slate(m, [box((0, 0, 2), (17, 17, 10), 1.5)], 1.0, 5, 110, seed=1, snowy=0.75)
    m.add(box((0, 0, 10.5), (13, 13, 8.6), 0.4, (0, 0, 2)), "#c98f5c", low="#946240", sharp=30)
    for x in (-6.4, 6.4):
        for y in (-6.4, 6.4):
            wood(m, pole((x, y, 6.5), (x * 0.98, y, 15.4), 0.6, 4), WOOD_LOW)
    roof = merged(*[box((side * 4.5, 0, 19.2), (11.8, 18.4, 2.0), 0.8, (0, side * 34, 0), 2) for side in (-1, 1)])
    m.add(rough_(roof, 4, 0.3, 2), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    m.add(box((0, 0, 14.5), (6, 13.7, 4), 0.3), "#2b2f44", patchy=0.04)
    for side in (-1, 1):
        m.glow(box((side * 6.55, 0, 10.5), (0.3, 6, 3.2), 0), WARM)
    m.tris = 155


def Cabin(m):
    """A cabin of the lift, hanging: its hook is at 0, 0, 0 and it hangs 9 down. To be tinted"""
    c = lathe([(0, -9.4), (2.3, -9.3), (3.1, -8), (3.2, -5.6), (2.6, -4.6), (0, -4.4)], sides=4, turn=(0, 0, 45))
    c.V[:, 1] *= 1.3
    m.add(c, "#e9e2d6", low="#a9a093", sharp=30)
    snow(m, (0, 0, -4.7), (2.8, 3.6, 1.0), 1, detail=1)
    wood(m, pole((0, 0, -4.5), (0, 0, 0.3), 0.3, 4), "#4f4540")
    m.glow(box((0, 0, -6.4), (4.7, 5.0, 1.5), 0), WARM)
    m.tris = 150


def Post(m):
    """A pole 10 tall, a little bent: posts, rails and ropes"""
    wood(m, tube([(0, 0, 0), (0.06, 0.03, 3.4), (0, -0.04, 6.8), (0.03, 0, 10)], [0.5, 0.47, 0.44, 0.4], 5))
    m.tris = 40
    m.shaded = 0.2


def Bunting(m):
    """Small flags on a sagging string, 30 long along Y; its ends are at height 0"""
    way = [(0, y, -3.6 * (1 - (y / 15) ** 2)) for y in np.linspace(-15, 15, 7)]
    m.add(tube(way, 0.15, 3), "#58493f", sharp=60)
    for i, y in enumerate(np.linspace(-12.5, 12.5, 6)):
        z = -3.6 * (1 - (y / 15) ** 2)
        flag = sheet([(0, y - 1.2, z), (0, y + 1.2, z), (0.3 * (i % 2 * 2 - 1), y + 0.2 * (i % 3 - 1), z - 3)], [(0, 1, 2)], 0.12)
        m.add(flag, (RED, GOLD, BLUE, "#58b56a", CREAM)[i % 5], sharp=20, patchy=0)
    m.tris = 70
    m.shaded = 0.15


def Lamp(m):
    """A lamp for the cold, 13 tall"""
    wood(m, tube([(0, 0, -3), (0.25, 0, 5), (0.1, 0, 9.4), (0.9, 0, 11.2), (1.9, 0, 11.3)], [0.55, 0.48, 0.4, 0.3, 0.22], 5), WOOD_LOW)
    m.add(lathe([(0, 11.2), (1.7, 11.0), (1.2, 11.9), (0, 12.6)], (2.1, 0, 0), 6), RED, low="#a8322c", sharp=40)
    snow(m, (2.1, 0, 12.1), (1.3, 1.3, 0.8), 1, detail=1)
    m.glow(lathe([(0, 8.6), (0.9, 9.2), (1.1, 10.2), (0.6, 11.0), (0, 11.1)], (2.1, 0, 0), 6), WARM)
    m.tris = 110


def Camp(m):
    """The camp of a lost expedition: four tents round a fire that still burns, a flag, a sled. 26 across"""
    for i in range(4):
        a = 0.7 + i * 1.45
        sunk = -1.8 if i == 3 else 0
        t = tent(2.5, 4.2, 3.2).moved((math.cos(a) * 8, math.sin(a) * 8, sunk), (0, 0, math.degrees(a) + 90 + i * 9))
        m.add(t, (GOLD, BLUE, "#58b56a", RED)[i], low="#6a5a50", sharp=20)
        snow(m, (math.cos(a) * 8, math.sin(a) * 8, 2.6 + sunk), (1.6, 2.6, 1.6) if i < 3 else (3.2, 3.4, 2.2), i, detail=1)
    for i in range(5):
        a = i * 1.257
        m.add(rock((math.cos(a) * 1.7, math.sin(a) * 1.7, 0.3), (1.2, 1.1, 0.9), i, detail=1), SLATE, low=SLATE_LOW, sharp=30)
    m.glow(lathe([(0, 0.2), (1.0, 0.6), (0.7, 1.6), (0, 2.8)], sides=5), FLAME)
    wood(m, pole((3.4, 0.6, -1), (3.6, 0.6, 11), 0.25, 4), WOOD_LOW)
    m.add(sheet([(3.6, 0.6, 10.7), (6.8, 0.9, 10.2), (6.6, 0.5, 8.4), (3.6, 0.6, 8.6)], [(0, 1, 2, 3)], 0.12), RED, sharp=20)
    for y in (-0.9, 0.9):
        wood(m, tube([(-14.5, y - 4, 0.25), (-10, y - 4, 0.2), (-9.2, y - 4, 1.1)], 0.18, 4))
    wood(m, box((-12, -4, 0.55), (4.6, 2.2, 0.3), 0.08))
    snow(m, (-11.6, -4, 0.7), (1.4, 1.0, 1.1), 7, detail=1)
    m.tris = 150


# ---- what giants left


def Chair(m):
    """The giant's chair on the summit, 20 tall, with snow, a blanket and a mug; it looks to +Y"""
    for side in (-1, 1):
        wood(m, tube([(side * 5.2, 3.8, -0.5), (side * 5.0, 3.6, 4.5), (side * 5.1, 3.6, 8.6)], 0.85, 5), WOOD_LOW)
        wood(m, tube([(side * 5.3, -4.3, -0.5), (side * 5.0, -4.0, 8), (side * 5.1, -4.4, 15), (side * 5.4, -4.9, 19.2)], [0.9, 0.85, 0.75, 0.65], 5), WOOD_LOW)
        wood(m, box((side * 5.1, 0, 8.9), (2.2, 9.2, 0.9), 0.3, (side * 2, 0, side * 2)))
        m.add(ball((side * 5.4, -4.9, 19.8), 1.2, 1), "#b08a4a", sharp=85)
    wood(m, box((0, 0, 4.4), (10, 8.6, 1.1), 0.35, (2, 0, 0)))
    m.add(rough_(box((0, 0.3, 5.3), (8.4, 7.6, 1.0), 0.45, segments=2), 3, 0.15), "#c9cfdd", low="#8d95aa", sharp=80)
    for i in (-1, 0, 1):
        wood(m, box((i * 2.8, -4.4, 11.4), (2.1, 0.7, 12), 0.2, (0, i * 2, 0)))
    wood(m, box((0, -4.6, 17.4), (10.4, 1.1, 2.4), 0.3, (0, 2, 0)), WOOD_LOW)
    for dx in (-0.36, 0.36):
        m.add(ball((dx, -3.95, 17.75), (0.48, 0.2, 0.48), 1), RED, patchy=0)
    m.add(lathe([(0, -0.95), (0.74, 0), (0, 0.1)], (0, -3.95, 17.6), 4, (0, 0, 45)).moved(size=(1, 0.3, 1)).moved((0, -2.76, 0)), RED, patchy=0)
    snow(m, (1, -4.6, 18.5), (3.6, 0.9, 0.9), 1, detail=1)
    snow(m, (-5.1, -1.6, 9.3), (1.2, 2.3, 0.7), 2, detail=1)
    blanket = sheet([(3.9, -3.4, 9.5), (6.3, -3.4, 9.5), (6.45, -3.4, 5.0), (3.9, 1.6, 9.5), (6.3, 1.6, 9.5), (6.45, 1.8, 4.6)], [(0, 1, 4, 3), (1, 2, 5, 4)], 0.3)
    blanket = paint(blanket, "#9a72cf", low="#7853ad", sharp=50)
    blanket.C[np.sin(blanket.V[:, 1] * 3.6) > 0.55] = linear(SNOW) * 0.95
    m.add(blanket)
    m.add(lathe([(0, 9.3), (0.8, 9.3), (0.95, 10.2), (0.9, 11.0), (0.7, 11.0), (0.7, 10.9), (0, 10.9)], (-5.1, 3, 0), 7), "#e6ddcf", low="#a89f93", sharp=50)
    snow(m, (3, 5.6, 0), (1.7, 1.7, 1.6), 3, detail=1)
    m.tris = 190
    m.shaded = 0.45


def Sledge(m):
    """A giant's sledge with firewood and a lamp at its nose: 54 long along Y, 22 tall"""
    for side in (-1, 1):
        run = tube(curve([(side * 8, -22, 0.2), (side * 8, 0, 0), (side * 8, 20, 0.2), (side * 8, 26, 2.4), (side * 8, 28.5, 6.5), (side * 7.6, 27, 9.4)], 9), [1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.4, 1.2, 0.9], 5)
        run.V[:, 2] = np.where(run.V[:, 2] < 3, run.V[:, 2] * 2 + 1.2, run.V[:, 2] + 2)
        m.add(run, RED, low="#a8322c", sharp=40)
        for y in (-16, -4, 8):
            wood(m, box((side * 8, y, 6.6), (1.7, 2.2, 6.6), 0.3, (0, side * 3, 0)), WOOD_LOW)
    wood(m, box((0, -4, 10.2), (21, 36, 1.8), 0.5))
    for i in range(3):
        log = drum((0, 0, 0), 2.7 - (i == 1) * 0.3, 24, sides=7, bevel=0.4, turn=(90, 0, 0)).moved(((i - 1) * 5.6, 6 - i * 1.5, 13.8 + (4.3 if i == 1 else 0)), (0, 0, (i - 1) * 4))
        wood(m, log, WOOD if i == 1 else "#7d5638")
    snow(m, (0, -6, 19.8), (7.5, 10, 2.4), 2)
    wood(m, pole((0, 13, 10), (0, 19.6, 21.6), 0.55), WOOD_LOW)
    m.add(tube(curve([(-8, 27, 5), (-11, 36, 1.2), (-14, 46, 0.3)], 4), 0.35, 4), "#58493f")
    m.glow(lathe([(0, -3.6), (1.5, -3), (1.9, -1.6), (1.1, -0.3), (0, 0)], (0, 19.6, 21.4), 6), WARM)
    m.tris = 180


def Snowman(m):
    """As tall as a golem: 49 tall, with a scarf, a lamp, and the ladder the tiny people built him with"""
    body = fused([ball((0, 0, 8), (13.5, 13, 12.5)), ball((0.5, 0, 25), 9.6), ball((0.2, 0.6, 38), 6.8)], 1.4, 3)
    m.add(rough_(body, 6, 0.5), SNOW, low=SNOW_LOW, sharp=85, patchy=0.04, tris=170)
    m.add(tube([(7.2 * math.cos(a) + 0.3, 7.2 * math.sin(a), 31.6 + 0.5 * math.sin(a * 2)) for a in np.linspace(0, 2 * math.pi, 9)], 1.5, 5), RED, low="#a8322c", sharp=70)
    m.add(box((4.6, 6.6, 26), (3, 1.2, 9), 0.4, (0, 12, 0)), RED, low="#a8322c", sharp=40)
    m.add(lathe([(0, 0), (1.4, 0), (1.0, 3.4), (0, 7)], (0, 5.6, 38), 5, (-85, 0, 0)), "#e08a3c", sharp=50)
    for x in (-2.4, 2.4):
        m.add(ball((x, 5.9, 40.4), 0.9, 1), "#2f2d39", patchy=0)
    for i in range(5):
        a = -0.6 + i * 0.3
        m.add(ball((math.sin(a) * 3.8, 5.6 + math.cos(a) * 0.6, 37.2 - math.cos(a) * 1.6), 0.5, 1), "#2f2d39", patchy=0)
    hat = lathe([(0, 43.2), (6.2, 43.2), (6.2, 44), (4.4, 44.2), (4.9, 49), (0, 49.4)], sides=8).moved((0, 0, -43.2)).moved((0.6, 0.6, 43.2), (0, 9, 0))
    m.add(hat, SLATE_LOW, top=SLATE, sharp=40)
    wood(m, tube([(-8, 0, 27), (-14, 1.5, 30.6), (-19, 3, 33), (-21.5, 2, 36)], [0.8, 0.7, 0.55, 0.3], 4), WOOD_LOW)
    wood(m, pole((-17, 2.4, 32), (-19.6, 5, 30.4), 0.35, 4), WOOD_LOW)
    wood(m, tube([(8, 0, 27), (13, 3, 26), (18, 6, 24.4)], [0.8, 0.7, 0.5], 4), WOOD_LOW)
    for x in (-8, -6):
        wood(m, pole((x - 0.6, 14.4, -0.5), (x + 0.3, 9.3, 11.6), 0.2, 4))
    for i in range(5):
        wood(m, pole((-8.5 + i * 0.15, 13.6 - i * 1.06, 1.5 + i * 2.5), (-6.3 + i * 0.15, 13.6 - i * 1.06, 1.5 + i * 2.5), 0.15, 3))
    m.glow(lathe([(0, -3.4), (1.4, -2.8), (1.8, -1.5), (1.0, -0.3), (0, 0)], (18, 6, 24), 6), WARM)
    m.tris = 215


def SkiHeap(m):
    """Where the giant's ski run ended: a heap of snow, two skis, a hat and one pole. 60 across, 45 tall"""
    heap = fused([ball((0, 0, -6), (18, 17, 17)), ball((11, -6, -5), (11, 10, 10)), ball((-9, 7, -4), (8, 9, 7))], 1.6, 3)
    m.add(rough_(heap, 7, 0.6), SNOW, low=SNOW_LOW, sharp=85, patchy=0.04, tris=130)
    for side in (-1, 1):
        way = curve([(0, -26, 0), (0, 0, 0), (0, 20, 0.3), (0, 25, 1.8), (0, 28, 4.4)], 7)
        ski = tube(way, 2.3, 4)
        ski = ski.moved(size=(1, 1, 0.35))
        ski = paint(ski, RED, low="#a8322c", sharp=30)
        ski.C[ski.V[:, 1] > 25] = linear(GOLD)
        m.add(ski.moved((side * 6, -5, 19), (66 - side * 9, side * 16, -side * 10), (1.25, 1, 1.5)))
    m.add(lathe([(0, 9), (6.9, 9), (7.0, 11), (6.2, 11.3), (5.8, 15.5), (0, 16.4)], (-2, 4, 0), 8), BLUE, low="#2f78b4", sharp=60)
    m.add(lathe([(6.4, 8.8), (7.3, 9.2), (7.3, 11), (6.3, 11.4)], (-2, 4, 0), 8), CREAM, sharp=60)
    snow(m, (-2, 4, 16), (2.9, 2.9, 3.4), 2, detail=1)
    wood(m, pole((-24, -10, -2), (-36, -17, 35), 0.6, 4), WOOD_LOW)
    m.add(drum((0, 0, 0), 3.4, 0.6, sides=7, turn=(-10, 17, 0)).moved((-25.6, -11, 5)), GOLD, sharp=30)
    m.tris = 180


def Skate(m):
    """The skate a giant forgot on the lake: 26 long along Y, 16 tall"""
    blade = tube(curve([(0, -12, 1.0), (0, 0, 0.8), (0, 10, 1.0), (0, 13, 2.6), (0, 13.6, 4.4)], 6), 0.6, 4)
    blade.V[:, 2] = np.where(blade.V[:, 2] < 2, blade.V[:, 2] * 1.5, blade.V[:, 2])
    m.add(blade, "#c5ccd8", top="#eef2f7", low="#8a93a6", sharp=25)
    for y in (-7, 5):
        m.add(box((0, y, 2.2), (1, 2.2, 1.6), 0.2), "#aab2c0", sharp=25)
    boot = fused([ball((0, 0, 5.4), (3.6, 10.5, 2.9)), ball((0, -5.4, 10), (3.5, 4.2, 5.6)), ball((0, 6.5, 5.2), (3.3, 4.6, 2.6))], 0.9, 2)
    m.add(boot, RED, top="#cf6a55", low="#a8322c", sharp=85, tris=110)
    m.add(lathe([(3.4, 13.6), (4.3, 14), (4.3, 15.6), (3.3, 16)], (0, -5.4, 0), 7), CREAM, sharp=70)
    snow(m, (0, -5.4, 15.2), (3.4, 3.8, 1.6), 1, detail=1)
    m.tris = 125


def Drift(m):
    """Snow that the wind heaped up, 20 wide and 5 tall, with a tail to +X"""
    d = fused([ball((0, 0, -1), (9, 8, 6)), ball((8, 2.5, -1.4), (6, 5, 4.2)), ball((13, 3.4, -1.2), (3.5, 3, 2.6))], 1.2, 3)
    m.add(rough_(d, 4, 0.3), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=80)
    m.tris = 60
    m.shaded = 0.3


def Bowl(m):
    """A tall fire bowl on a stone foot, 28 tall; to be stretched upwards"""
    tower(m, [(-3, 8, 8.6, 6, 0), (5, 9.4, 6, 4, 0), (14.4, 9.4, 5.8, 4, 0)], 5)
    m.add(lathe([(0, 23), (5, 23), (9.6, 25.4), (10.4, 28), (9.2, 28), (8, 26.6), (0, 26.2)], sides=8), RED, low="#a8322c", sharp=50)
    for i in range(2):
        a = i * 3.14 + 1.6
        m.glow(shard((math.cos(a) * 5.4, math.sin(a) * 6.2, 9 + i * 5), 0.7, 2.4, (0, 0, 0), 4), GLINT)
    m.tris = 380


# ---- the way up


def Ramp(m):
    """A stretch of the way up: 34 wide, 40 long along Y, its middle at 0,0,0; people walk at 0.6"""
    slate(m, [box((0, 0, -4.2), (32, 41, 8.4), 1.6)], 1.5, 8, 90, seed=8, snowy=2)
    top = fused([box((0, 0, -0.9), (30, 41.5, 3), 1.2)], 1.6, 2)
    m.add(rough_(top, 6, 0.35), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=30)
    for i in range(6):
        side = i % 2 * 2 - 1
        m.add(rock((side * 15.6, -17 + i * 6.8, 0.6), (4.4 + i % 3, 5 + i % 2 * 2, 4 + i % 3 * 0.8), i, detail=1), SLATE, top=SNOW, low=SLATE_LOW, sharp=30, tris=22)
    rng = np.random.default_rng(1)
    for i in range(3):
        m.add(block(24 - i % 2 * 3, 2.6, 1.3, rng).moved((rng.uniform(-1, 1), -13.3 + i * 13.3, 0.7), (0, 0, rng.uniform(-3, 3))), SLATE_TOP, low=SLATE, sharp=30)
    m.tris = 180


def Pier(m):
    """What carries the way up: 28 wide, 11 deep, 30 high, its foot at 0; to be stretched upwards"""
    rng = np.random.default_rng(3)
    m.add(box((0, 0, 14), (23, 7, 31), 0), "#7f8aa6", patchy=0)
    for k in range(4):
        wide, deep = (29, 13) if k == 0 else (25, 9.6)
        edge = [0, 0.36 + k % 2 * 0.12, 0.7 - k % 2 * 0.08, 1] if k % 2 == 0 else [0, 0.52, 1]
        for lo, hi in zip(edge, edge[1:]):
            b = block((hi - lo) * wide, deep, 7.5, rng)
            b.V[:, 1] = np.where(b.V[:, 1] < 0, -np.abs(b.V[:, 1]), b.V[:, 1])
            m.add(b.moved((((lo + hi) / 2 - 0.5) * wide, 0, 2 + k * 7.6)), (SLATE, "#c3cede", "#a7b5cc")[int(rng.integers(3))], top=SLATE_TOP, low=SLATE_LOW, sharp=28)
    m.tris = 150


def Cairn(m):
    """Stones on stones with a lamp and a flag, 20 tall: they show the way"""
    for i, (z, s) in enumerate([(1.2, 8.2), (5.0, 6.2), (8.2, 4.4)]):
        m.add(rock((0.3 * (i % 2), 0.2 * i, z), (s, s * 0.9, s * 0.66), i + 2, detail=2, rough=0.03), SLATE, top=SLATE_TOP, low=SLATE_LOW, moss=SNOW, mossy=0.75, sharp=40, tris=36)
    snow(m, (0.2, 0.3, 9.6), (2.2, 2.0, 1.0), 2, detail=1)
    wood(m, tube([(0, 0, 9), (0.15, 0, 14), (0, 0, 19.6)], [0.42, 0.36, 0.28], 4), WOOD_LOW)
    m.add(sheet([(0, 0, 19.2), (4.6, 0.4, 18.3), (4.0, -0.2, 17.2), (4.9, 0.3, 15.9), (0, 0, 16.4)], [(0, 1, 2), (0, 2, 4), (2, 3, 4)], 0.15), RED, sharp=20)
    m.add(lathe([(0, 15.4), (1.9, 15.0), (0, 16.6)], sides=5), RED, low="#a8322c", sharp=30)
    m.glow(lathe([(0, 11.6), (1.1, 12), (1.35, 13.8), (0.9, 15.1), (0, 15.2)], sides=5), WARM)
    m.tris = 114


def Rope(m):
    """10 long along Y, hanging a little; its ends are at 0. To be stretched"""
    m.add(tube([(0, y, -0.9 * (1 - (y / 5) ** 2)) for y in (-5, -2.5, 0, 2.5, 5)], 0.25, 3, close=False), "#a07a55", sharp=70, patchy=0)
    m.tris = 24
    m.shaded = 0


def Lake(m):
    """A frozen lake, 100 across with its shore of snow; people walk on the ice at 0"""
    n = 26
    way = np.arange(n) * 2 * math.pi / n
    r = 47 + 2.5 * np.sin(way * 3 + 1) + 2 * np.sin(way * 5)
    V = [(0, 0, 0)] + [(math.cos(a) * s * k, math.sin(a) * s * k, 0) for k in (0.36, 0.72, 1) for a, s in zip(way, r)]
    V += [(math.cos(a) * s, math.sin(a) * s, -8) for a, s in zip(way, r)]
    T = []
    for i in range(n):
        j = (i + 1) % n
        T.append((0, 1 + i, 1 + j))
        for k in range(3):
            a, b = 1 + k * n, 1 + (k + 1) * n
            T += [(a + i, b + i, b + j), (a + i, b + j, a + j)]
    ice_ = paint(Mesh(V, T), ICE, sharp=40, patchy=0.05)
    ice_.C[: 1 + n] = linear("#c9f7fd")
    ice_.C[1 + n : 1 + 2 * n] = linear("#8fe6f1")
    m.add(ice_)
    for i, (a, k) in enumerate([(0.4, 1), (2.5, 0.8), (4.4, 0.9)]):
        P = [(math.cos(a + w) * d * k, math.sin(a + w) * d * k) for d, w in ((3, 0), (15, 0.25), (25, -0.05), (40, 0.12))]
        m.add(sheet([(x, y, 0.16) for x, y in P] + [(x + 1.3 * (1 - i_ * 0.3), y + 1.1 * (1 - i_ * 0.3), 0.16) for i_, (x, y) in enumerate(P)], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], 0.12), "#ffffff", patchy=0)
    for i in range(11):
        a = i * 0.571 + 0.2
        s = 9 + (i * 5) % 7
        snow(m, (math.cos(a) * 49, math.sin(a) * 49, -1.2), (s * 1.35, s * 0.8, 3 + i % 3 * 1.3), 0, detail=1)
    m.tris = 205
    m.shaded = 0.25
    m.reach = 8


def Track(m):
    """What two skis pressed into the snow: 24 long along Y, 16 wide; to be stretched"""
    for side in (-1, 1):
        x = side * 6
        g = sheet([(x - 2.3, -12.6, 0.2), (x + 2.3, -12.6, 0.2), (x + 2.0, 0, 0.35), (x - 2.0, 0, 0.35), (x + 2.3, 12.6, 0.2), (x - 2.3, 12.6, 0.2)], [(0, 1, 2, 3), (3, 2, 4, 5)], 0.9)
        m.add(g, "#a9cdf0", sharp=60, patchy=0.04)
    m.tris = 48
    m.shaded = 0


# ---- the deeds


def Flame(m):
    """Fire, 14 tall, its middle at 7"""
    m.glow(lathe([(0, 0), (3.6, 1.2), (4.6, 4), (3.4, 7.6), (1.7, 10.4), (0.6, 13), (0, 14)], sides=6), "#ff9a3c")


def Heart(m):
    """The bright middle of a fire, 9 tall"""
    m.glow(lathe([(0, 0), (2.5, 1), (2.9, 3), (1.5, 6), (0, 9)], sides=6), "#ffe27a")


def Gem(m):
    """Five gems on one foot, 29 tall; white, to be tinted"""
    for i, (x, y, r, h, tx, ty) in enumerate([(0, 0, 3.3, 29, 3, -4), (7, 2, 2.4, 13, -8, 20), (-6, 4, 2.3, 12, -14, -20), (-3, -7, 2.2, 14, 20, -8), (4, -6, 2.0, 10, 22, 14)]):
        m.add(shard((x, y, -1), r, h, (tx, ty, i * 25)), "#f4f4ff", top="#ffffff", low="#b9bfe6", sharp=20)
    m.tris = 78


def Heap(m):
    """A round heap of snow, 34 across and 24 tall"""
    d = fused([ball((0, 0, 7), (15.5, 15.5, 16)), ball((9, -8, 3), 9), ball((-9, 6, 2), (9, 9, 8)), ball((-4, -9, 1), 8)], 2, 3)
    m.add(rough_(d, 6, 0.7), "#e3f1ff", top=SNOW, low="#b5d5f6", sharp=85, patchy=0.03, tris=110)
    m.tris = 80


def FirePit(m):
    """A ring of stones with embers, and a kettle on three poles over it: 26 across, 31 tall"""
    for i in range(7):
        a = i * 0.898
        m.add(rock((math.cos(a) * 8.6, math.sin(a) * 8.6, 1), (6.4, 5.4, 4.6 + i % 3), i, detail=1), SLATE, top=SNOW, low=SLATE_LOW, sharp=35, tris=24)
    m.add(drum((0, 0, -2), 8, 3.4, 6.5, sides=8), "#6b5a55", patchy=0.2)
    for i in range(3):
        a = i * 2.094 + 0.5
        wood(m, pole((math.cos(a) * 13, math.sin(a) * 13, -1), (-math.cos(a) * 1.4, -math.sin(a) * 1.4, 32), 0.75, 5))
        wood(m, pole((math.cos(a + 0.6) * 6, math.sin(a + 0.6) * 6, 1.6), (-math.cos(a + 0.6) * 3, -math.sin(a + 0.6) * 3, 4.6), 1.1, 5), WOOD_LOW)
    m.add(lathe([(0, 11), (3.6, 11.8), (5, 14.4), (4.4, 17.6), (4.9, 18.4), (3, 18.6), (0, 19.6)], sides=9), RED, low="#a8322c", sharp=50)
    wood(m, pole((0, 0, 19), (0, 0, 29), 0.25, 3), WOOD_LOW)
    m.glow(lathe([(0, 1), (4.6, 1.6), (3.8, 4.2), (0, 6.4)], sides=7), "#ff9a3c")
    m.tris = 170


def IceBlock(m):
    """The block of ice that a house froze in: 34 across, 34 tall. To be seen through"""
    b = rock((0, 0, 14.5), (34, 33, 38), 12, cuts=26, detail=2, rough=0.02)
    m.add(b, "#a5ecf6", top="#e6fcff", low="#5cc6e6", sharp=20, tris=110)
    m.tris = 64


def Puff(m):
    """Smoke, 6 across; its middle is at 0"""
    m.add(crown((0, 0, 0), (3, 2.7, 2.4), 4, 7, 0.55, 0.16), "#fbfdff", low="#dbe6f2", sharp=85, patchy=0, tris=90)
    m.tris = 60
    m.shaded = 0.2


def Stand(m):
    """Where the sculptors work: a round stone foot, a ladder and a flag. 30 across; people work towards +Y"""
    slate(m, [drum((0, 0, -3), 14.4, 5, 13.4, 14)], 1.0, 6, 100, seed=6, snowy=0.8)
    for y in (-2.2, 2.2):
        wood(m, pole((-14.5, y - 7, 0), (-8.6, y - 6, 25), 0.55, 4))
    for i in range(6):
        x, z = -13.6 + i * 0.95, 3.4 + i * 4
        wood(m, pole((x, -9.6, z), (x, -4, z), 0.35, 3))
    wood(m, tube([(13.5, 8, 0), (13.8, 8, 16), (13.5, 8, 31)], [0.7, 0.6, 0.45], 5), WOOD_LOW)
    m.add(sheet([(13.5, 8, 30.4), (13.9, 1.5, 29.4), (13.2, 2.4, 27.2), (13.8, 1, 24.8), (13.5, 8, 25.2)], [(0, 1, 2), (0, 2, 4), (2, 3, 4)], 0.25), RED, sharp=20)
    m.tris = 110


def SnowLegs(m):
    """The feet and legs of a golem of snow, 21 tall"""
    b = fused([ball((s * 6, 0.6, 8.5), (5.4, 6.2, 9)) for s in (-1, 1)] + [ball((s * 6.4, 2.6, 2), (6, 8, 4)) for s in (-1, 1)] + [ball((0, 0, 16), (9.5, 7.5, 5))], 1.3, 2)
    m.add(b, SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=100)
    m.tris = 80


def SnowBelly(m):
    """Its belly and arms; its middle is at 0"""
    b = fused([ball((0, 0, 0), (10.6, 8.4, 9.4))] + [ball((s * 11, 0, 4), (5, 5, 4.6)) for s in (-1, 1)] + [ball((s * 14, 1, -3), (3.8, 4.2, 7)) for s in (-1, 1)] + [ball((s * 14.4, 2.4, -9.5), 4.4) for s in (-1, 1)], 1.3, 2)
    m.add(b, SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=130)
    m.tris = 84


def SnowHead(m):
    """Its head with two coal eyes and a smile; its middle is at 0"""
    b = fused([ball((0, 0, 0), (7.4, 6.6, 6.4)), ball((0, 3, 2.8), (6.4, 4.2, 2.2)), ball((0, 3, -3.4), (5.4, 4.2, 2.8))], 1.0, 2)
    m.add(b, SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=84)
    for i, (x, z) in enumerate([(-2.8, 0.6), (2.8, 0.6), (-3, -2.6), (-1, -3.4), (1, -3.4), (3, -2.6)]):
        s = 1.15 if i < 2 else 0.6
        m.add(ball((x, 6.6 if i < 2 else 7.0, z), s, 1), "#3a3a4c", patchy=0, tris=20)
    m.tris = 90


def SnowDress(m):
    """Its scarf, stone nose and hat; the scarf is at 0, the head's middle at 6.5"""
    m.add(tube([(7.6 * math.cos(a), 6.8 * math.sin(a), 0.5 * math.sin(a * 2)) for a in np.linspace(0, 2 * math.pi, 9)], 1.6, 5), RED, low="#a8322c", sharp=70)
    m.add(box((4.4, 7.4, -5), (3.2, 1.2, 9), 0.4, (0, 10, 0)), RED, low="#a8322c", sharp=40)
    m.add(rock((0, 7.6, 6.2), (3.4, 3.6, 3.6), 3, detail=1), SLATE, top=SLATE_TOP, sharp=35, tris=30)
    m.add(lathe([(0, 11.6), (7, 11.6), (7, 12.5), (4.9, 12.7), (5.4, 18), (0, 18.5)], (0.5, 0, 0), 9, (0, 6, 0)), "#4a5a86", top="#6f82b4", sharp=40)
    m.add(lathe([(5.05, 12.6), (5.6, 12.8), (5.7, 14.4), (5.1, 14.5)], (0.5, 0, 0), 9, (0, 6, 0)), GOLD, sharp=50)
    m.tris = 90


# ---- small things


def Boulder(m):
    """A boulder of the mountain with snow on its back, 22 across and 16 tall"""
    slate(m, [rock((0, 0, 6), (21, 17, 17), 21, cuts=14)], 1.2, 9, 120, seed=2, snowy=0.55)
    m.tris = 84


def Trestle(m):
    """Carries the ropes of the lift, 30 tall; the ropes cross it along Y"""
    for side in (-1, 1):
        wood(m, pole((side * 6, 0, -5), (side * 1.6, 0, 30), 0.95, 5))
    wood(m, box((0, 0, 29.6), (11.5, 1.9, 1.5), 0.2, (0, 2, 0)), WOOD_LOW)
    wood(m, box((0, 0, 14), (9.4, 1.0, 1.1), 0, (0, 14, 0)), WOOD_LOW)
    snow(m, (0.4, 0, 30.3), (4.6, 1.1, 0.8), 1, detail=1)
    m.tris = 80


def Fishing(m):
    """A hole in the ice, a red stool and a rod: somebody fishes here. 8 across, 5 tall"""
    m.add(lathe([(0, 0.05), (1.5, 0.05), (1.9, 0.45), (2.5, 0)], sides=8), "#e9fbff", patchy=0, sharp=60)
    m.add(drum((0, 0, 0.02), 1.5, 0.1, sides=8), "#2b7fb0", patchy=0)
    m.add(drum((-4, 0, 0), 1.0, 1.9, 1.25, 7), RED, low="#a8322c", sharp=40)
    wood(m, pole((-3.4, 0, 1.6), (0.2, 0, 4.6), 0.16, 3))
    m.add(tube([(0.2, 0, 4.6), (0.1, 0, 0.1)], 0.05, 3), CREAM, patchy=0)
    m.tris = 76
    m.shaded = 0.2


def Embers(m):
    """What lies in a fire bowl: pale logs and coal, 17 across, to be tinted"""
    for i in range(3):
        a = i * 1.05 + 0.3
        wood(m, pole((math.cos(a) * 7.4, math.sin(a) * 7.4, 0.4), (-math.cos(a) * 5, -math.sin(a) * 5, 3.4), 1.3, 5), "#f0e8e0")
    m.add(lathe([(0, -1), (8, -0.6), (5, 1.2), (0, 2)], sides=8), "#ffffff", low="#c9c0bc", sharp=30)
    m.tris = 54


def Coal(m):
    """A glowing coal for a golem's hand, 1.2 across; its middle is at 0"""
    for i, (x, y, z) in enumerate([(0.32, 0.1, -0.24), (-0.32, -0.15, -0.2), (0.02, 0.34, -0.1), (0, -0.34, 0.1)]):
        m.add(rock((x, y, z), (0.62, 0.6, 0.5), i, detail=1), "#6b5a5c", top="#8f7a78", sharp=30, tris=20)
    m.glow(ball((0, 0, 0.04), 0.5, 1), "#ffab45")
    m.tris = 60
