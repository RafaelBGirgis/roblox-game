"""Little Yawn beside Old Moss, the hamlets' kit and its people, the meadow's small life, runes for his song, gathering places."""
# set: WorldHomeFolk
from model import *
from home import BEAM, ROOF, ROOF_LOW, ROOF_TOP, WALL, beams, door, gable, tiled, walls, window

CREAM, WOOD, DARK, STONE, WHITE = "#f6ecd2", "#96683f", "#5a3d28", "#b9ad9c", "#fbf8f0"
PALE, GREY = "#f4f0e8", "#b9b2a6"
RED, BLUE, GOLD, GREEN, PURPLE = "#e85f58", "#5a96e8", "#ffc448", "#78c482", "#be82e2"
CAPS = (RED, BLUE, GOLD, GREEN, PURPLE)


def limb(points, radii, sides=8, count=9):
    return tube(curve(points, count), np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii), sides)


def prism(profile, ys, sag=0.0):
    """A closed outline in X and Z pulled along Y; sags in the middle"""
    P, n, V, T = np.asarray(profile, float), len(profile), [], []
    for k, y in enumerate(ys):
        drop = sag * math.sin(math.pi * k / (len(ys) - 1))
        V += [(x, y, z - drop * (z > 0.01)) for x, z in P]
    for k in range(len(ys) - 1):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            T += [(a, b + n, b), (a, a + n, b + n)]
    last = (len(ys) - 1) * n
    for i in range(1, n - 1):
        T += [(0, i, i + 1), (last, last + i + 1, last + i)]
    return Mesh(V, T)


def nightcap(m, at, r, colour, reach=1.0, pompom=True, sides=10):
    x, y, z = at
    pts = [(x, y, z), (x, y, z + r * 0.5), (x + r * 0.2 * reach, y, z + r * 1.0), (x + r * 0.62 * reach, y, z + r * 1.32), (x + r * 1.08 * reach, y, z + r * 1.26), (x + r * 1.3 * reach, y, z + r * 0.92)]
    m.add(limb(pts, [r, r * 0.9, r * 0.62, r * 0.4, r * 0.25, r * 0.15], sides), colour, sharp=80, top=None, low=None, patchy=0.06)
    if pompom:
        m.add(rough_(ball((x + r * 1.34 * reach, y, z + r * 0.72), r * 0.3, 1), 0.3, 0.05), WHITE, sharp=85)


# ---------------------------------------------------------------- Little Yawn


def YawnHall(m):
    """The village hall, its gable to the front: a stone foot, timber, a red roof, and a turret with a bell. 28 tall"""
    w, d, h, r = 11.0, 14.0, 5.6, 7.0
    walls(m, w, d, h, bulge=0.04)
    m.add(gable(w, d, r, h), WALL, sharp=30)
    tiled(m, w, d, r, h, over=1.1, sag=0.45, rows=(4, 5))
    front = d / 2 + 0.05
    beams(m, w, front, h, cross=False)
    for s in (-1, 1):
        m.add(box((s * 1.75, front, 3.2), (0.32, 0.2, 4.4), 0), BEAM)
        m.add(box((s * 2.3, front, h + 1.7), (0.3, 0.18, 3.9), 0, (0, s * -36, 0)), BEAM)
        window(m, (s * 3.5, front, 3.1), w=1.2, h=1.7)
        for y in (-4.4, 0, 4.4):
            window(m, (s * (w / 2 + 0.06), y, 3.1), -90 * s, w=1.2, h=1.7, shutters=None)
            m.add(box((s * (w / 2 + 0.05), y + 2.2, 3.2), (0.2, 0.32, 4.6), 0), BEAM)
    m.add(box((0, front, h + 3.2), (0.32, 0.2, 5.6), 0), BEAM)
    door(m, (0, d / 2, 0.5), colour="#7d5a3a", w=2.4, h=3.9)
    m.add(box((0, d / 2 + 1.3, 0.1), (4.6, 1.6, 0.4), 0.1), ROCK, top=ROCK_TOP)
    # The turret rides on the ridge near the front
    y, foot = 3.2, h + r - 2.4
    m.add(box((0, y, foot + 2.4), (3.6, 3.6, 4.8), 0.1), WALL, low="#b7a487", sharp=30)
    for x in (-1.75, 1.75):
        for dy in (-1.75, 1.75):
            m.add(box((x, y + dy, foot + 4.6), (0.4, 0.4, 9.0), 0), BEAM)
    for z in (foot + 2.4, foot + 4.9, foot + 8.9):
        m.add(box((0, y, z), (4.1, 4.1, 0.36), 0), BEAM)
    m.add(lathe([(0, 0), (0.95, 0), (0.75, 0.5), (0.6, 1.3), (0.3, 1.75), (0, 1.8)], (0, y, foot + 5.9), 8), "#b58a45", top="#dcb469", low="#6f5227", sharp=60)
    m.add(tube([(-1.7, y, foot + 7.9), (1.7, y, foot + 7.9)], 0.18, 4), BEAM)
    spire = lathe([(0, 0.1), (3.3, 0), (2.0, 1.9), (1.0, 4.3), (0, 7.4)], (0, 0, 0), 4).moved((0, y, foot + 9.0), (0, 0, 45))
    m.add(spire, ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=25)
    m.reach = 5
    m.tris = 870


def StoneWall(m):
    """A low dry wall of field stones, 8 long along X, 1.8 high, moss on its top"""
    rng = np.random.default_rng(5)
    for row, (z, count, deep) in enumerate(((0.35, 5, 1.5), (1.05, 6, 1.2), (1.6, 5, 0.95))):
        long = 8 / count
        for i in range(count):
            x = -4 + (i + 0.5) * long + (0.25 if row == 1 else 0) * (0 if i in (0, count - 1) else 1)
            size = (long * rng.uniform(1.0, 1.15), deep * rng.uniform(0.9, 1.1), rng.uniform(0.75, 0.95))
            stone = rock((x, rng.uniform(-0.08, 0.08), z), size, i + row * 9, cuts=9, detail=1, rough=0.02)
            m.add(stone, ROCK, tris=22, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS if row == 2 else None, mossy=0.6, seed=i + row * 7)
    m.shaded = 0.35
    m.tris = 300


def KitchenGarden(m):
    """Three beds of turned earth, 9 along X and 7 deep: cabbages, leeks and beans on their sticks"""
    rng = np.random.default_rng(8)
    for k, y in enumerate((-2.4, 0, 2.4)):
        bed = tube([(x, y + 0.08 * math.sin(x * 2 + k), 0.05) for x in np.linspace(-4.4, 4.4, 5)], [0.7, 0.95, 0.9, 0.95, 0.7], 6)
        bed.V[:, 2] *= 0.55
        m.add(bed, "#86613f", low="#5e432c", sharp=70)
    for i in range(6):  # cabbages
        at = (-3.8 + i * 1.5, 2.4 + rng.uniform(-0.1, 0.1), 0.72)
        m.add(ball(at, (0.55, 0.55, 0.42), 1), "#7fae5a", top="#c3d98a", low="#4d7a3c", sharp=30, tris=30)
    for i in range(8):  # leeks
        x = -4 + i * 1.12
        for s in (-1, 1):
            m.add(sheet([(x - 0.08, 0, 0.4), (x + 0.08, 0, 0.4), (x + s * 0.45, rng.uniform(-0.3, 0.3), 1.75)], [(0, 1, 2)], 0.07), "#5f9a55", top="#9cc56a")
    for i in range(4):  # beans
        x = -3.4 + i * 2.25
        m.add(tube([(x, -2.4, 0.3), (x + 0.1, -2.4, 3.1)], 0.07, 3, False), "#a67c4e")
        m.add(rough_(lathe([(0, 0.5), (0.5, 0.7), (0.38, 1.8), (0, 2.8)], (x, -2.4, 0), 5), 0.8, 0.15, i), LEAF, top=LEAF_TOP, low=LEAF_LOW, sharp=80)
    m.shaded = 0.35
    m.tris = 335


def Firewood(m):
    """Split wood stacked against a wall that stands behind it (at -Y): 5 long, under a little board"""
    for row in range(3):
        for i in range(6):
            x = -2.1 + i * 0.84 + (0.2 if row % 2 else 0)
            turn = (i * 37 + row * 61) % 60
            piece = paint(drum((0, 0, 0), 0.46, 1.5, sides=5), BARK, low=BARK_LOW, patchy=0.1, sharp=30)
            piece.C[:] = piece.C * (0.9 + 0.2 * ((i * 3 + row) % 4) / 3)
            m.add(piece.moved((x, 0, 0.45 + row * 0.78), (-90, turn, 0)))
            m.add(drum((x, 1.5, 0.45 + row * 0.78), 0.38, 0.05, sides=5, turn=(-90, turn, 0)), "#e2c590", patchy=0.1)
    for x in (-2.75, 2.75):
        m.add(box((x, 0.75, 1.4), (0.22, 1.1, 2.8), 0), BARK_LOW)
    m.add(box((0, 0.75, 2.95), (6.2, 2.1, 0.2), 0, (-8, 0, 0)), "#a67c4e", top="#cfa972", low="#6d4c30")
    m.shaded = 0.3
    m.tris = 430


def Bench(m):
    """A split log on two stones, 5 long along X"""
    m.add(box((0, 0, 0.95), (5.0, 1.1, 0.35), 0.1), "#a67c4e", top="#cfa972", low="#6d4c30")
    for x in (-1.7, 1.7):
        m.add(rock((x, 0, 0.35), (0.9, 1.0, 0.95), int(x + 5), 7, 1), ROCK, top=ROCK_TOP, low=ROCK_LOW, tris=30)
    m.tris = 110


def FolkHat(m):
    """A plain round hat with a brim for Head, straw or felt: the head's middle is at 0; white, to be tinted"""
    m.add(lathe([(0, 0.13), (0.6, 0.08), (0.62, 0.13), (0.33, 0.2), (0.29, 0.44), (0.16, 0.5), (0, 0.5)], sides=9), "#ffffff", low="#d2ccc0", sharp=50, patchy=0.05)
    m.add(lathe([(0.34, 0.19), (0.345, 0.27), (0.3, 0.28)], sides=9), "#8d7f70", patchy=0)
    m.shaded = 0.2
    m.tris = 90


# ---------------------------------------------------------------- Old Moss's song: runes that lie on the ground, 7 wide


def rune(m, *strokes):
    for points in strokes:
        line = tube([(x, y, 0) for x, y in points], 0.3, 4)
        line.V[:, 2] *= 0.6
        m.glow(line, "#7fe6f2")


def turn_of(r, start, end, count=10, at=(0, 0)):
    a = np.radians(np.linspace(start, end, count))
    return [(at[0] + r * math.cos(t), at[1] + r * math.sin(t)) for t in a]


def RuneSleep(m):
    """An open eye's ring, and the closed lid in it"""
    rune(m, turn_of(3.2, 120, 420, 13), turn_of(1.6, 200, 340, 6), [(0, -1.9), (0, -4.2)])


def RuneSong(m):
    """A staff with three notes that rise from it, each longer than the one below"""
    rune(m, [(-1.6, -3.8), (-1.6, 3.8)], [(-1.6, 1.6), (2.6, 3.8)], [(-1.6, -0.6), (1.6, 1.1)], [(-1.6, -2.8), (0.6, -1.6)])


def RuneHill(m):
    """Two hills and the sun between them"""
    rune(m, [(-3.6, -2.6), (-1.3, 1.6), (0, -0.6), (1.3, 1.6), (3.6, -2.6)], turn_of(0.9, 0, 360, 8, (0, 2.9)))


# ---------------------------------------------------------------- what other villages and deeds use as well


def Well(m):
    ring, joint = stones(fine(lathe([(0, 0), (2.35, 0), (2.45, 1.5), (2.2, 1.95), (1.65, 1.95), (1.6, 1.3), (0, 1.3)], sides=14), 0.3), 1.2, seed=2)
    m.add(ring, STONE, joint=joint, top="#d6c7a8", low="#8a7d6c", moss=MOSS_TOP, mossy=0.8, tris=200)
    m.add(lathe([(0, 1.62), (1.7, 1.6)], sides=10), "#6ebee8", patchy=0.05)
    for side in (-1, 1):
        m.add(tube(curve([(side * 2.0, 0, 0.5), (side * 2.1, 0, 2.6), (side * 1.9, 0, 4.6)], 4), 0.2, 5), WOOD, low=DARK)
    m.add(tube([(-2.3, 0, 3.5), (2.5, 0, 3.5)], 0.14, 5), DARK)
    m.add(tube([(2.5, 0, 3.5), (2.9, 0, 3.1), (2.9, 0.4, 3.1)], 0.07, 3, False), DARK)
    m.add(tube([(0.2, 0, 3.5), (0.2, 0, 2.5)], 0.04, 3, False), WHITE)
    m.add(drum((0.2, 0, 2.0), 0.32, 0.55, 0.4, 7), WOOD, low=DARK)
    roof = prism([(-2.9, 4.3), (0, 5.9), (2.9, 4.3), (0, 4.6)], [-1.5, 0, 1.5], 0.2).moved((0, 0, 0), (0, 0, 0))
    m.add(roof, BLUE, top="#8fbcf5", low="#3f6fb8")
    nightcap(m, (0, 0, 5.4), 0.9, BLUE, sides=7)
    m.tris = 380


def Fire(m):
    for i in range(7):
        a = i * 0.9
        m.add(rock((math.cos(a) * 1.5, math.sin(a) * 1.5, 0.2), (0.8, 0.7, 0.55), i, 6, 1), STONE, low="#8a7d6c")
    for i in range(3):
        a = i * 2.1 + 0.4
        m.add(tube([(math.cos(a) * 1.2, math.sin(a) * 1.2, 0.2), (-math.cos(a) * 0.5, -math.sin(a) * 0.5, 0.75)], 0.3, 5), WOOD, low="#3a2a20")
    flame = lathe([(0, 0.3), (0.65, 0.75), (0.5, 1.4), (0.22, 1.9), (0, 2.5)], sides=6)
    m.glow(bent(flame, 0.3, 2.5), "#ffaa46")
    m.glow(lathe([(0, 0.4), (0.3, 0.7), (0, 1.4)], (0.1, 0.1, 0), 5), "#ffe28a")
    m.tris = 230


def Stall(m):
    m.add(box((0, 0, 1.0), (4.6, 2.0, 2.0), 0.15), WOOD, low=DARK, top="#b98a58")
    for x in (-2.2, 2.2):
        for y in (-1.0, 1.0):
            m.add(tube([(x, y, 0), (x * 1.02, y, 3.4 + 0.5 * (y < 0))], 0.12, 4), DARK)
    for i in range(6):
        x = -2.75 + i * 0.92
        strip = sheet([(x, -1.7, 3.45), (x + 0.92, -1.7, 3.45), (x + 0.92, 1.5, 4.15), (x, 1.5, 4.15)], [(0, 1, 2, 3)], 0.1)
        m.add(strip, RED if i % 2 == 0 else WHITE, patchy=0.03)
        m.add(ball((x + 0.46, 1.5, 3.95), (0.46, 0.08, 0.3), 1).moved(), RED if i % 2 == 0 else WHITE, tris=16)
    for i, c in enumerate((GOLD, GREEN, RED, PURPLE)):
        m.add(ball((-1.5 + i * 1.0, 0.3, 2.25), 0.36, 1), c, tris=30)
    m.tris = 330


# ---------------------------------------------------------------- the kit of all hamlets (white: tinted in the game)


def Wall(m):
    w = box((0, 0, 2.02), (5, 6, 4.04), 0.22, segments=2)
    w.V[:, :2] *= (1.05 - 0.05 * w.V[:, 2:3] / 4)
    m.add(rough_(w, 3, 0.06, 1), PALE, low=GREY, top=None, patchy=0.07)
    for x in (-2.45, 2.45):
        m.add(box((x, 3.0, 2.1), (0.34, 0.22, 3.9), 0.05), "#a99a88")
    m.add(box((0, 3.0, 3.75), (5.1, 0.22, 0.34), 0.05), "#a99a88")
    m.add(box((0, 0, 0.3), (5.5, 6.5, 0.6), 0.2), "#bdb5a8", low="#8d867b")
    m.tris = 150


def RoundWall(m):
    w = lathe([(0, 0), (2.7, 0), (2.75, 0.5), (2.5, 0.7), (2.42, 3.2), (2.55, 4.0), (0, 4.0)], sides=12)
    m.add(rough_(w, 3, 0.06, 1), PALE, low=GREY, top=None, patchy=0.07)
    m.tris = 130


def roofskin(profile, ys, sag):
    return rough_(prism(profile, ys, sag), 3, 0.05, 2)


def RoofGable(m):
    half = [(2.95, -0.25), (2.1, 0.75), (1.1, 1.75), (0, 2.55)]
    profile = [(-x, z) for x, z in half[:-1]] + half[::-1][:1] + half[::-1][1:]
    profile = [(-2.95, -0.25), (-2.1, 0.75), (-1.1, 1.75), (0, 2.55), (1.1, 1.75), (2.1, 0.75), (2.95, -0.25), (0, 0.0)]
    m.add(roofskin(profile, [-3.4, -1.2, 1.2, 3.4], 0.22), "#f1ece4", top="#ffffff", low="#b5aca0", sharp=30)
    m.add(tube([(0, -3.6, 2.45), (0, 0, 2.3), (0, 3.6, 2.5)], 0.17, 4), "#9a9082")
    m.tris = 90


def RoofLean(m):
    profile = [(-3.4, 2.5), (3.4, -0.2), (3.4, 0.0), (-3.4, 0.0)]
    r = prism(profile, [-2.9, 0, 2.9], 0.0).moved((0, 0, 0), (0, 0, 90))
    m.add(r, "#f1ece4", top="#ffffff", low="#b5aca0", sharp=30)
    m.tris = 40


def RoofFlat(m):
    m.add(box((0, 0, 0.2), (5.8, 6.8, 0.4), 0.12), "#f1ece4", low="#b5aca0")
    m.add(box((0, 0, 0.42), (5.0, 6.0, 0.16), 0.05), "#cfc8bc")
    m.tris = 60


def RoofDisc(m):
    m.add(lathe([(0, 0), (2.9, 0), (3.0, 0.25), (2.6, 0.4), (0, 0.5)], sides=12), "#f1ece4", low="#b5aca0")
    m.tris = 60


def RoofCone(m):
    r = lathe([(0, 0), (2.85, -0.1), (3.0, 0.12), (2.0, 0.85), (1.05, 1.6), (0.36, 2.2), (0, 2.5)], sides=12)
    m.add(bent(rough_(r, 2, 0.05, 1), 0.3, 2.5), "#f1ece4", top="#ffffff", low="#b5aca0", sharp=60)
    m.tris = 110


def RoofDome(m):
    r = lathe([(0, 0), (2.9, 0), (3.0, 0.3), (2.7, 1.25), (1.85, 2.0), (0.8, 2.36), (0, 2.42)], sides=12)
    m.add(rough_(r, 2, 0.05, 1), "#f1ece4", top="#ffffff", low="#b5aca0", sharp=80)
    m.add(ball((0, 0, 2.42), 0.2, 1), "#d8d0c4", tris=20)
    m.tris = 120


def Door(m):
    m.add(box((0, 0, 1.0), (1.2, 0.2, 2.0), 0.06), "#efe6d8", low="#b8ad9c")
    m.add(drum((0, -0.1, 1.95), 0.6, 0.2, sides=8, turn=(-90, 0, 0)), "#efe6d8")
    m.add(ball((0.32, 0.12, 1.05), 0.09, 1), "#5a4a3a", tris=12)
    m.shaded = 0.25
    m.tris = 60


def Window(m):
    m.add(box((0, 0, 0), (1.0, 0.14, 0.9), 0.05), "#fff6dc", patchy=0)
    m.add(box((0, 0.06, 0), (0.1, 0.1, 0.9), 0), "#8a7a66")
    m.add(box((0, 0.06, 0), (1.0, 0.1, 0.1), 0), "#8a7a66")
    m.add(box((0, 0.05, -0.5), (1.2, 0.24, 0.12), 0.03), "#8a7a66")
    m.shaded = 0.15
    m.tris = 60


def Chimney(m):
    c = box((0, 0, 1.3), (0.7, 0.7, 2.6), 0.08)
    m.add(c, "#e6ddd0", low="#a89d8e")
    m.add(box((0, 0, 2.7), (0.95, 0.95, 0.3), 0.08), "#cfc4b4")
    m.tris = 50


def LampPost(m):
    m.add(limb([(0, 0, -0.2), (0.06, 0, 1.5), (-0.04, 0, 3.0), (0, 0, 4.0)], [0.17, 0.12, 0.1, 0.1], 5, 5), "#efe8dc", low="#aaa090")
    m.add(lathe([(0.22, 0), (0.26, 0.12), (0.12, 0.3)], sides=6), "#cfc6b8")
    m.add(lathe([(0.1, 3.85), (0.34, 3.95), (0.1, 4.05)], sides=6), "#cfc6b8")
    m.tris = 70


def LampHead(m):
    m.add(lathe([(0, -0.4), (0.3, -0.34), (0.42, 0), (0.3, 0.3), (0, 0.34)], sides=7), "#fffdf2", patchy=0)
    m.add(lathe([(0.34, 0.26), (0.1, 0.46), (0, 0.56)], sides=7), "#7a6a58")
    m.shaded = 0.1
    m.tris = 60


def FenceRail(m):
    """One stretch along +X, 4 long and 1.2 high, with its first post"""
    m.add(tube([(0, 0, -0.15), (0.05, 0.02, 1.25)], [0.13, 0.1], 4), PALE, low=GREY)
    m.add(tube([(0, 0.02, 0.86), (2, 0, 0.8), (4, 0.02, 0.86)], 0.075, 4, False), PALE)
    m.add(tube([(0, -0.02, 0.42), (2, 0, 0.47), (4, -0.02, 0.4)], 0.065, 4, False), PALE, low=GREY)
    m.shaded = 0.2
    m.tris = 50


def FencePost(m):
    m.add(tube([(0, 0, -0.15), (-0.04, 0.02, 1.25)], [0.13, 0.1], 4), PALE, low=GREY)
    m.tris = 14


def Pole(m):
    m.add(limb([(0, 0, -0.2), (0.05, 0, 3), (-0.03, 0, 6), (0, 0, 8)], [0.11, 0.09, 0.08, 0.07], 5, 5), "#efe8dc", low="#aaa090")
    m.add(ball((0, 0, 8.08), 0.16, 1), "#fff0b8", tris=20)
    m.tris = 50


def Cloth(m):
    """A flag 2.56 wide, its middle at 0, flying to +X"""
    n, pts, faces = 6, [], []
    for i in range(n):
        x = -1.28 + 2.56 * i / (n - 1)
        y = 0.16 * math.sin(i * 1.5) * i / (n - 1)
        notch = 0.3 if i == n - 1 else 0
        pts += [(x, y, 0.77), (x - notch, y, 0), (x, y, -0.77)]
    for i in range(n - 1):
        faces += [(i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4)]
    m.add(sheet(pts, faces, 0.06), "#ffffff", low="#d0d0d0", patchy=0.03)
    m.shaded = 0.2
    m.tris = 44


def Sign(m):
    """The board's middle is 2.9 high; the post goes 3 into the ground"""
    m.add(tube([(0, 0.05, -3), (0.04, 0.05, 2.2)], 0.17, 5), "#a08a70", low="#6a5a48")
    m.add(box((0, 0, 2.9), (5.0, 0.24, 1.8), 0.1), "#fbf6ec", low="#d8cfbf")
    m.add(box((0, 0, 3.86), (5.2, 0.34, 0.16), 0.04), "#a08a70")
    m.add(box((0, 0, 1.94), (5.2, 0.34, 0.16), 0.04), "#a08a70")
    for s in (-1, 1):  # carved: a line under and over the name, and a rune's strokes at its sides
        y = s * 0.123
        cuts = [((-2.3, 3.62), (2.3, 3.62), 0.035), ((-2.3, 2.18), (2.3, 2.18), 0.035)]
        cuts += [((e * 2.3, 2.5), (e * 2.3, 3.3), 0.03) for e in (-1, 1)] + [((e * 2.3, 3.3), (e * 2.1, 3.05), 0.03) for e in (-1, 1)]
        for (x0, z0), (x1, z1), half in cuts:
            along = np.array((x1 - x0, z1 - z0)) / math.hypot(x1 - x0, z1 - z0)
            ox, oz = -along[1] * half, along[0] * half
            P = [(x0 + ox, y, z0 + oz), (x0 - ox, y, z0 - oz), (x1 - ox, y, z1 - oz), (x1 + ox, y, z1 + oz)]
            T = [(0, 1, 2), (0, 2, 3)]
            cut = Mesh(P, T)
            m.add(cut if cut.normals()[0][1] * s > 0 else Mesh(P, [t[::-1] for t in T]), "#6a5a48", patchy=0)
    m.tris = 104


def worn(rows, closed):
    """A skin over the ground from rows of points (inner edge, inner, outer, outer edge): its edges and ends lie under the grass"""
    n, V, T = len(rows), [p for row in rows for p in row], []
    for j in range(n if closed else n - 1):
        for i in range(3):
            a, b = j * 4 + i, ((j + 1) % n) * 4 + i
            T += [(a, a + 1, b + 1), (a, b + 1, b)]
    out = Mesh(V, T)
    if out.normals()[1][2] < 0:
        out.T = out.T[:, ::-1]
    return out


def trodden(m, skin):
    """Pale and hard in the middle, dark and grassy towards the edge. White: tinted in the game"""
    skin = paint(skin, "#ffffff", patchy=0.14, sharp=85)
    edge = np.arange(len(skin.V)) % 4
    skin.C[(edge == 0) | (edge == 3)] *= 0.7
    m.parts.append(skin)


def TrodPath(m):
    """A path of worn earth 4 wide and 8 long along Y, its edge never straight; its middle 0.16 over the ground"""
    rng = np.random.default_rng(4)
    rows = []
    for j, y in enumerate(np.linspace(-4, 4, 10)):
        end = j in (0, 9)
        left, right = rng.uniform(1.1, 2.6, 2) * (0.62 if end else 1)
        mid = 0.35 * math.sin(y * 1.1)
        z = -0.3 if end else 0.16 if j % 4 != 2 else -0.06
        rows.append([(mid - left, y, -0.3), (mid - left * 0.62, y, z), (mid + right * 0.62, y, z), (mid + right, y, -0.3)])
    trodden(m, worn(rows, False))
    m.shaded, m.tris = 0, 60


def TrodRing(m):
    """The same round a green, 9.5 from its middle; grass has closed over it here and there"""
    rng = np.random.default_rng(6)
    rows = []
    for j in range(20):
        a = j / 20 * math.tau
        inner, outer = 7.8 + rng.uniform(-1.3, 0.8), 11.2 + rng.uniform(-1.2, 1.5)
        high = -0.35 if j in (3, 4, 9, 15) else 0.02 if j % 5 == 1 else 0.16  # grass has grown over it here and there
        rows.append([(r * math.cos(a), r * math.sin(a), z) for r, z in ((inner, -0.35), (inner + 0.8, high), (outer - 0.9, high), (outer, -0.35))])
    trodden(m, worn(rows, True))
    m.shaded, m.tris = 0, 120


def body(m, profile, legs=True):
    m.add(lathe(profile, sides=7), "#f6f4f0", low="#c6c2ba", top=None, patchy=0.05, sharp=70)
    if legs:
        for x in (-0.12, 0.12):
            m.add(box((x, 0.03, 0.06), (0.16, 0.26, 0.12), 0.03), "#4a3a30")


def arm(m, side, to, r=0.06):
    m.add(tube([(side * 0.2, 0, 0.82), to], [r, r * 0.8], 4), "#f6f4f0", low="#c6c2ba")


def FolkA(m):
    body(m, [(0, 0.02), (0.36, 0.02), (0.37, 0.1), (0.27, 0.52), (0.2, 0.84), (0.14, 0.97), (0, 0.99)], False)
    arm(m, -1, (-0.36, 0.05, 0.45))
    arm(m, 1, (0.36, 0.05, 0.45))
    m.tris = 80


def FolkB(m):
    body(m, [(0, 0.14), (0.26, 0.14), (0.4, 0.42), (0.36, 0.72), (0.2, 0.96), (0, 0.99)])
    m.add(lathe([(0.39, 0.36), (0.42, 0.42), (0.39, 0.48)], sides=7), "#5a4a3a")
    arm(m, -1, (-0.44, 0.1, 0.5), 0.07)
    arm(m, 1, (0.44, 0.1, 0.5), 0.07)
    m.tris = 100


def FolkC(m):
    body(m, [(0, 0.2), (0.2, 0.2), (0.25, 0.5), (0.21, 0.85), (0.13, 0.97), (0, 0.99)])
    arm(m, -1, (-0.36, 0, 1.3))
    arm(m, 1, (0.34, 0.1, 0.42))
    m.tris = 90


def FolkD(m):
    body(m, [(0, 0.04), (0.33, 0.04), (0.3, 0.45), (0.21, 0.6), (0.2, 0.86), (0.13, 0.97), (0, 0.99)], False)
    m.add(box((0, 0.24, 0.42), (0.3, 0.06, 0.44), 0.02), "#ffffff", patchy=0)
    arm(m, -1, (-0.34, 0.12, 0.44))
    arm(m, 1, (0.36, 0.14, 0.5))
    m.add(drum((0.42, 0.16, 0.3), 0.13, 0.17, 0.16, 6), "#8a6a48")
    m.tris = 100


def Head(m):
    """0.7 wide, its middle at 0"""
    m.add(ball((0, 0, 0), (0.35, 0.33, 0.34), 2), "#fff6ee", sharp=85, low="#e2d2c4", tris=70)
    m.add(ball((0, 0.34, -0.04), 0.07, 1), "#ffe6da", tris=10)
    for x in (-0.13, 0.13):
        m.add(box((x, 0.31, 0.06), (0.06, 0.05, 0.09), 0), "#3a3030")
    m.shaded = 0.2
    m.tris = 110


def Hat(m):
    """A nightcap for Head: the head's middle is at 0"""
    nightcap(m, (0, -0.02, 0.1), 0.36, "#ffffff", sides=6)
    m.shaded = 0.25
    m.tris = 90


# ---------------------------------------------------------------- small life (middle at 0, looking to +Y)


def Rabbit(m):
    fur = "#fbf8f2"
    skin = fused([ball((0, -0.2, 1.4), (1.3, 1.75, 1.35), 2), ball((0, 1.35, 2.5), (0.95, 1.0, 0.95), 2), ball((0, -1.1, 1.2), (1.35, 1.1, 1.2), 2)], 0.22)
    m.add(skin, fur, low="#cfc6b8", top="#ffffff", sharp=85, tris=170)
    for side in (-1, 1):
        m.add(limb([(side * 0.4, 1.2, 3.2), (side * 0.55, 0.9, 4.2), (side * 0.75, 0.3, 4.9)], [0.2, 0.3, 0.12], 5, 4), fur, sharp=85)
        m.add(ball((side * 0.5, 2.1, 2.7), 0.12, 1), "#2e2626", tris=10)
        m.add(ball((side * 0.7, 0.9, 0.2), (0.35, 0.6, 0.22), 1), fur, tris=20)
    m.add(ball((0, 2.33, 2.4), 0.13, 1), "#f09a9a", tris=10)
    m.add(ball((0, -2.25, 1.3), 0.55, 1), "#ffffff", tris=30, sharp=85)
    m.tris = 280


def Lark(m):
    brown, pale = "#b0865c", "#faf0dc"
    m.add(limb([(0, -1.9, 0.1), (0, -0.9, 0), (0, 0.2, 0), (0, 0.95, 0.25), (0, 1.35, 0.3)], [0.12, 0.6, 0.85, 0.6, 0.2], 7, 6), brown, low=pale, sharp=85)
    for side in (-1, 1):
        wing = [(side * 0.5, 0.6, 0.2), (side * 2.0, 0.5, 0.5), (side * 3.1, -0.3, 0.6), (side * 1.8, -0.5, 0.4), (side * 0.5, -0.7, 0.2)]
        m.add(sheet(wing, [(0, 1, 3, 4), (1, 2, 3)], 0.07), "#cea87c", top="#e2c296")
    m.add(sheet([(0, -1.5, 0.1), (0.6, -2.9, 0.2), (0, -2.5, 0.15), (-0.6, -2.9, 0.2)], [(0, 1, 2), (0, 2, 3)], 0.06), brown)
    m.add(drum((0, 1.4, 0.3), 0.13, 0.5, 0, 4, turn=(-90, 0, 0)), GOLD)
    m.add(sheet([(0, 0.7, 0.75), (0, 0.9, 1.25), (0, 1.1, 0.75)], [(0, 1, 2)], 0.08), brown)
    m.shaded = 0.25
    m.tris = 130


# ---------------------------------------------------------------- gathering places


def log(at, long, r, turn=0, seed=0, colour="#8a5f3e"):
    core = lathe([(0, 0), (r * 0.86, 0), (r, 0.3), (r * 0.97, long - 0.3), (r * 0.84, long), (0, long)], sides=8, turn=(0, 90, 0))
    core = paint(rough_(core, 2.5, 0.1, seed), colour, patchy=0.1, sharp=50)
    ends = np.abs(np.abs(core.V[:, 0] - long / 2) - long / 2) < 0.05
    core.C[ends] = linear("#f0d6a4")
    return core.moved((at[0] - long / 2, at[1], at[2])).moved((0, 0, 0), (0, 0, turn))


def LogPile(m):
    """Six logs lying along X, 11 long and 6 high, kept by four stakes"""
    rng = np.random.default_rng(3)
    for i, (y, z) in enumerate(((-2.1, 1.0), (0, 1.0), (2.1, 1.0), (-1.05, 2.8), (1.05, 2.8), (0, 4.55))):
        m.add(log((rng.uniform(-0.5, 0.5), y, z), rng.uniform(9, 11), rng.uniform(0.95, 1.08), 0, i, ("#8a5f3e", "#7a5236", "#96683f")[i % 3]))
    for x in (-3, 3):
        for y in (-3.3, 3.3):
            m.add(tube([(x, y, -0.2), (x, y * 0.97, 2.6)], [0.25, 0.18], 5), DARK)
    m.add(tube([(-1.5, -3.2, 1.8), (-1.5, -1.2, 3.9), (-1.5, 0, 5.6), (-1.5, 1.2, 3.9), (-1.5, 3.2, 1.8)], 0.09, 3, False), "#f4e2b4")
    m.add(tube([(4.2, -2.0, 0), (5.0, -2.6, 3.2)], 0.11, 4), "#c9a070")
    m.add(box((5.1, -2.65, 3.2), (0.16, 1.1, 0.8), 0.03, (0, 0, 35)), "#aab0b8")
    m.tris = 440


def ChopStump(m):
    s = lathe([(0, 0), (1.5, 0), (1.15, 0.5), (1.0, 1.4), (0.95, 1.5), (0, 1.5)], sides=9)
    s = paint(rough_(s, 1.2, 0.12, 2), "#8a5f3e", low="#5a3d28", sharp=50)
    s.C[s.V[:, 2] > 1.45] = linear("#f0d6a4")
    m.add(s)
    m.add(tube([(0.1, 0, 1.6), (1.3, 0.2, 3.3)], 0.09, 4), "#c9a070")
    m.add(box((0.2, 0.03, 1.75), (0.9, 0.14, 0.6), 0.03, (0, -35, 0)), "#aab0b8")
    for i in range(4):
        m.add(box((1.6 * math.cos(i * 1.9), 1.7 * math.sin(i * 1.9), 0.08), (0.5, 0.3, 0.1), 0.02, (10, 0, i * 50)), "#f0d6a4")
    m.tris = 160


def MineDoor(m):
    """A timber mouth 6 wide in a rock, rails 18 long to the front"""
    m.add(box((0, -0.4, 2.3), (4.0, 1.6, 4.5), 0.1), "#2a2630", patchy=0)
    for side in (-1, 1):
        m.add(tube([(side * 2.5, 0.4, -0.2), (side * 2.25, 0.4, 4.8)], [0.5, 0.42], 6), WOOD, low=DARK)
        m.add(tube([(side * 1.1, 0.4, 0.5), (side * 1.1, 18, 0.5)], 0.14, 4), "#6a6470")
    m.add(tube([(-3.2, 0.4, 4.9), (0, 0.5, 5.15), (3.3, 0.4, 4.8)], 0.5, 6), WOOD, low=DARK)
    for i in range(7):
        m.add(box((0, 1.6 + i * 2.6, 0.22), (3.2, 0.6, 0.28), 0.05, (0, 0, (i % 3 - 1) * 4)), DARK)
    m.add(tube([(2.9, 0.9, 4.4), (2.9, 1.0, 3.6)], 0.04, 3, False), DARK)
    m.glow(lathe([(0, 2.9), (0.3, 3.1), (0.3, 3.5), (0, 3.7)], (2.9, 1.0, 0), 5), "#ffd98a")
    m.tris = 330


def OreCart(m):
    tub = prism([(-1.4, 2.6), (-1.75, 2.6), (-1.3, 0.8), (1.3, 0.8), (1.75, 2.6), (1.4, 2.6), (1.1, 1.1), (-1.1, 1.1)], [-2.3, 2.3])
    m.add(tub, WOOD, low=DARK, top="#b98a58", sharp=30)
    for y in (-2.3, 2.3):
        m.add(box((0, y, 1.75), (3.1, 0.2, 1.8), 0.04), WOOD, low=DARK)
    for x in (-1.25, 1.25):
        for y in (-1.4, 1.4):
            m.add(drum((x - 0.14 * np.sign(x), y, 0.55), 0.55, 0.28, sides=8, turn=(0, 90 * np.sign(x), 0)).moved((0, 0, 0)), "#5a5560")
    for i in range(5):
        m.add(rock((-0.6 + 0.6 * (i % 3), -1.3 + i * 0.65, 2.5 + 0.2 * (i % 2)), (1.3, 1.2, 1.0), i, 6, 1), "#5f584f", top="#8a7355")
    m.tris = 300


def Fish(m):
    """As long as 1 times its scale: 6 long here, its middle at 0, nose to +Y; white, to be tinted"""
    b = limb([(0, -2.0, 0), (0, -1.0, 0), (0, 0.6, 0), (0, 2.2, 0), (0, 3.0, 0)], [0.25, 0.75, 1.15, 0.8, 0.2], 7, 7)
    b.V[:, 0] *= 0.62
    m.add(b, "#ffffff", low="#d8d8d8", sharp=85, patchy=0.05)
    m.add(sheet([(0, -1.8, 0), (0, -3.0, 1.3), (0, -2.6, 0), (0, -3.0, -1.3)], [(0, 1, 2), (0, 2, 3)], 0.1), "#a8a8a8")
    m.add(sheet([(0, 1.2, 1.0), (0, -0.2, 2.0), (0, -0.9, 0.85)], [(0, 1, 2)], 0.1), "#a8a8a8")
    for side in (-1, 1):
        m.add(ball((side * 0.5, 2.1, 0.3), 0.17, 1), "#30303c", tris=10)
        m.add(sheet([(side * 0.6, 0.9, -0.4), (side * 1.4, 0.1, -0.9), (side * 0.6, 0.2, -0.5)], [(0, 1, 2)], 0.06), "#a8a8a8")
    m.shaded = 0.25
    m.tris = 130
