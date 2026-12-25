"""Little Yawn and its people, the hamlets' kit, the meadow's small life, kites and the paper dragon, gathering places."""
# set: WorldHomeFolk
from model import *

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


def diamond(wide, up, down, thick=0.15, belly=0.0):
    """A kite's sail in the X-Z plane, its cross at 0"""
    pts = [(0, belly, 0), (0, 0, up), (wide / 2, 0, 0), (0, 0, -down), (-wide / 2, 0, 0)]
    return sheet(pts, [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1)], thick)


def bow(at, size, turn=0):
    s = size
    return sheet([(0, 0, 0), (s, 0, s * 0.45), (s, 0, -s * 0.45), (-s, 0, s * 0.45), (-s, 0, -s * 0.45)], [(0, 2, 1), (0, 3, 4)], 0.06).moved(at, (0, turn, 0))


def nightcap(m, at, r, colour, reach=1.0, pompom=True, sides=10):
    x, y, z = at
    pts = [(x, y, z), (x, y, z + r * 0.5), (x + r * 0.2 * reach, y, z + r * 1.0), (x + r * 0.62 * reach, y, z + r * 1.32), (x + r * 1.08 * reach, y, z + r * 1.26), (x + r * 1.3 * reach, y, z + r * 0.92)]
    m.add(limb(pts, [r, r * 0.9, r * 0.62, r * 0.4, r * 0.25, r * 0.15], sides), colour, sharp=80, top=None, low=None, patchy=0.06)
    if pompom:
        m.add(rough_(ball((x + r * 1.34 * reach, y, z + r * 0.72), r * 0.3, 1), 0.3, 0.05), WHITE, sharp=85)


# ---------------------------------------------------------------- Little Yawn


def YawnHouse(m):
    body = lathe([(0, 0), (2.75, 0), (2.8, 0.55), (2.5, 1.3), (2.42, 3.3), (2.65, 4.1), (0, 4.1)], sides=14)
    m.add(bent(rough_(body, 2.2, 0.12, 3), 0.25, 4), CREAM, low="#c9b48d", top=None)
    m.add(box((0, 2.38, 1.2), (1.5, 0.5, 2.4), 0.2), WOOD, low=DARK)
    m.add(ball((0, 2.36, 2.35), (0.78, 0.26, 0.7), 1), WOOD)
    m.add(ball((0.42, 2.66, 1.25), 0.13, 1), GOLD)
    m.add(box((0, 2.9, 0.12), (2.1, 1.1, 0.3), 0.1), STONE, low="#8d8171")
    band = lathe([(2.6, 3.85), (3.12, 3.95), (3.2, 4.5), (2.75, 4.85)], (0.25, 0, 0), 14)
    m.add(rough_(band, 0.8, 0.1, 5), WHITE, sharp=85, low="#d9d2c0")
    m.add(rough_(ball((4.2, 0, 5.9), 0.95, 2), 0.5, 0.1, 2), WHITE, sharp=85, tris=90)
    m.tris = 330


def YawnCap(m):
    nightcap(m, (0.25, 0, 4.5), 2.95, WHITE, pompom=False, sides=12)
    m.tris = 130


def YawnWindow(m):
    m.add(drum((0, -0.12, 0), 0.62, 0.3, sides=8, turn=(-90, 0, 0)), "#ffe08a", patchy=0)
    m.add(box((0, 0.2, 0), (0.12, 0.1, 1.3), 0), WOOD)
    m.add(box((0, 0.2, 0), (1.3, 0.1, 0.12), 0), WOOD)
    m.shaded = 0.2
    m.tris = 60


def YawnTower(m):
    base, joint = stones(fine(lathe([(0, 0), (7.4, 0), (7.6, 1.4), (7.0, 4.8), (6.3, 6.2), (0, 6.2)], sides=18), 0.5), 3.0, seed=4)
    m.add(base, STONE, joint=joint, top="#d6c7a8", low="#8a7d6c", moss="#7da23f", mossy=0.7, tris=520)
    shaft = lathe([(5.5, 5.6), (5.05, 14), (4.9, 30), (5.3, 37), (6.9, 39.6), (0, 39.6)], sides=14)
    m.add(rough_(shaft, 7, 0.3, 2), CREAM, low="#cdb98f", top=None)
    for z in (13, 22):
        m.add(lathe([(4.9, z - 0.8), (5.5, z - 0.5), (5.5, z + 0.5), (4.9, z + 0.8)], sides=14), BLUE, low="#3f6fb8")
    m.add(box((0, 6.9, 2.3), (2.8, 0.8, 4.6), 0.3), WOOD, low=DARK)
    m.add(ball((0, 6.9, 4.5), (1.45, 0.42, 1.3), 1), WOOD)
    m.add(lathe([(3.4, 0), (4.1, 0.25), (4.1, 0.8), (3.4, 0.95)], (0, 4.55, 32), 12, (-90, 0, 0)), WOOD, low=DARK)
    m.glow(drum((0, 4.7, 32), 3.5, 0.5, sides=12, turn=(-90, 0, 0)), "#ffde8c")
    m.add(box((0, 5.35, 33.3), (0.5, 0.2, 2.9), 0.05), DARK)
    m.add(box((1.0, 5.35, 32.2), (2.3, 0.2, 0.5), 0.05, (0, -12, 0)), DARK)
    for a in (-1.2, 1.2):
        at = (math.sin(a) * 4.95, math.cos(a) * 4.95, 17.5)
        m.glow(box(at, (1.7, 0.5, 2.6), 0.3, (0, 0, -math.degrees(a))), "#ffde8c")
        m.add(box((at[0] * 1.03, at[1] * 1.03, 16.0), (2.3, 0.6, 0.4), 0.1, (0, 0, -math.degrees(a))), WOOD)
    gallery = lathe([(5.2, 38.8), (7.3, 39.4), (7.3, 40.3), (5.2, 40.3)], sides=14)
    m.add(gallery, WOOD, low=DARK)
    m.add(rough_(lathe([(6.6, 40.2), (7.7, 40.5), (7.8, 42.3), (6.8, 42.9)], sides=14), 2, 0.25, 1), WHITE, sharp=85, low="#d9d2c0")
    pts = [(0, 0, 42), (0, 0, 46.5), (1.6, 0, 51.5), (5.4, 0, 54.6), (9.6, 0, 53.6), (11.6, 0, 50.4)]
    m.add(limb(pts, [6.9, 6.3, 4.6, 3.1, 2.0, 1.2], 12, 11), RED, sharp=80, top="#ff8e7c", low="#b3403f", patchy=0.08)
    m.add(rough_(ball((11.8, 0, 48.6), 2.3, 2), 1.2, 0.25, 3), WHITE, sharp=85, tris=120)
    for p in m.parts:
        p.V = bent(p, 1.3, 55).V
    for p in m.lights:
        p.V = bent(p, 1.3, 55).V
    m.reach = 6
    m.tris = 1900


def TowerKite(m):
    sail = np.array((-18.4, -5.0, 13.0))
    m.add(tube([(0, 0, 0), sail * 0.5 + (0, 0, -1.4), sail], 0.13, 3, False), WHITE)
    m.add(diamond(8.4, 5.2, 6.6, 0.25, 0.9).moved(sail, (25, 0, 12)), GOLD, top="#ffe08a", patchy=0.04)
    m.add(diamond(4.0, 2.5, 3.1, 0.6, 0.9).moved(sail, (25, 0, 12)), BLUE, patchy=0)
    for i in range(3):
        m.add(bow(sail + (0.9 * (-1) ** i, 1.2 + i * 0.7, -8.6 - i * 2.5), 1.3, 20 * (-1) ** i), CAPS[i % 3], patchy=0)
    m.add(tube([sail + (0, 0.4, -6), sail + (0.9, 1.2, -8.6), sail + (-0.9, 1.9, -11.1), sail + (0.9, 2.6, -13.6)], 0.08, 3, False), WHITE)
    m.shaded = 0.15
    m.tris = 110


def Kite(m):
    m.add(tube([(0, 0, -0.3), (0.15, 0, 6), (0, 0.3, 11.4)], 0.13, 4, False), WOOD)
    top = (0, 0.4, 12.6)
    m.add(diamond(4.4, 2.7, 3.5, 0.15, 0.5).moved(top, (28, 0, 8)), WHITE, patchy=0.04)
    m.add(diamond(2.0, 1.25, 1.6, 0.4, 0.5).moved(top, (28, 0, 8)), "#fff2c0", patchy=0)
    for i in range(3):
        m.add(bow((0.35 * (-1) ** i, -1.6 - i * 0.25, 8.0 - i * 1.3), 0.6, 25 * (-1) ** i), GOLD if i % 2 else WHITE, patchy=0)
    m.shaded = 0.15
    m.tris = 80


def PinPole(m):
    m.add(tube(curve([(0, 0, -0.3), (0.12, 0, 4), (-0.08, 0, 8), (0, 0, 12)], 6), [0.36, 0.33, 0.3, 0.28, 0.26, 0.24], 6), WHITE, low="#bdb6a6")
    for i in range(4):
        m.add(lathe([(0.34, 0), (0.4, 0.3), (0.34, 0.6)], (0, 0, 1.6 + i * 2.6), 6), RED)
    m.add(box((0, 0.35, 12), (0.3, 1.0, 0.3), 0.05), DARK)
    m.tris = 90


def PinHead(m):
    """Turns about X: the wheel stands in the Y-Z plane"""
    for k in range(4):
        blade = sheet([(0, 0, 0), (0.4, 0, 5.4), (-2.9, 0.7, 2.9), (-0.6, 1.0, 1.2)], [(0, 1, 2), (0, 2, 3)], 0.12)
        m.add(blade.moved((0, 0, 0), (0, k * 90, 0)).moved((0, 0, 0), (0, 0, 90)), RED if k % 2 == 0 else GOLD, patchy=0.03)
    m.add(ball((0.6, 0, 0), 0.5, 1), WHITE)
    m.shaded = 0.2
    m.tris = 70


def Bunting(m):
    for side in (-1, 1):
        m.add(tube(curve([(side * 12, 0, -0.3), (side * 12.15, 0.1, 3), (side * 11.9, 0, 6.4)], 5), np.linspace(0.3, 0.2, 5), 5), WOOD, low=DARK)
        m.add(ball((side * 11.9, 0, 6.5), 0.32, 1), GOLD)
    xs = np.linspace(-11.9, 11.9, 9)
    rope = [(x, 0, 6.2 - 1.7 * math.sin((x + 12) / 24 * math.pi)) for x in xs]
    m.add(tube(rope, 0.07, 3, False), WHITE)
    for i in range(7):
        x = -12 + 24 * (i + 1) / 8
        z = 6.2 - 1.7 * math.sin((x + 12) / 24 * math.pi)
        flag = sheet([(-0.65, 0, 0), (0.65, 0, 0), (0.1 * (-1) ** i, 0.15, -1.5)], [(0, 1, 2)], 0.07)
        m.add(flag.moved((x, 0, z)), CAPS[i % 5], patchy=0)
    m.shaded = 0.2
    m.tris = 170


def Well(m):
    ring, joint = stones(fine(lathe([(0, 0), (2.35, 0), (2.45, 1.5), (2.2, 1.95), (1.65, 1.95), (1.6, 1.3), (0, 1.3)], sides=14), 0.3), 1.2, seed=2)
    m.add(ring, STONE, joint=joint, top="#d6c7a8", low="#8a7d6c", moss="#7da23f", mossy=0.8, tris=200)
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


def Tent(m):
    side = [(-2.6, 0), (0, 3.7), (2.6, 0)]
    cloth = prism(side + [(0, 0.05)], [-1.9, 0, 1.9], 0.25)
    m.add(cloth, WHITE, low="#cfc8b8", patchy=0.06)
    m.add(sheet([(-1.0, 1.95, 0), (0, 1.95, 2.5), (1.0, 1.95, 0)], [(0, 1, 2)], 0.1), "#4a3b30", patchy=0)
    m.add(tube([(0, -2.3, 3.45), (0, 2.4, 3.6)], 0.12, 4), WOOD)
    for x, y in ((-3.2, 1.9), (3.2, 1.9), (-3.2, -1.9), (3.2, -1.9)):
        m.add(tube([(x * 0.8, y, 0.1), (x, y * 1.15, -0.1)], 0.05, 3, False), "#d8d0c0")
    m.tris = 90


def Hammock(m):
    for side in (-1, 1):
        m.add(tube(curve([(side * 3.0, 0, -0.3), (side * 3.2, 0, 2), (side * 3.5, 0, 3.8)], 4), 0.24, 5), WOOD, low=DARK)
    n = 7
    pts, faces = [], []
    for i in range(n):
        x = -3.3 + 6.6 * i / (n - 1)
        sag = 1.5 * math.sin(math.pi * i / (n - 1)) ** 0.8
        w = 0.15 + 0.85 * math.sin(math.pi * i / (n - 1)) ** 0.5
        pts += [(x, -w, 3.5 - sag + 0.25), (x, 0, 3.5 - sag - 0.15), (x, w, 3.5 - sag + 0.25)]
    for i in range(n - 1):
        faces += [(i * 3, i * 3 + 3, i * 3 + 4, i * 3 + 1), (i * 3 + 1, i * 3 + 4, i * 3 + 5, i * 3 + 2)]
    cloth = paint(sheet(pts, faces, 0.12), BLUE, patchy=0.03)
    stripe = (np.floor(cloth.V[:, 0] * 1.1) % 2 == 0)
    cloth.C[stripe] = linear(WHITE)
    m.add(cloth)
    m.add(ball((0.2, 0, 2.55), (1.5, 0.7, 0.62), 1), GOLD, low="#d59a30")
    m.add(ball((1.75, 0, 2.95), 0.5, 1), "#f0c8a0", sharp=85)
    nightcap(m, (1.95, 0, 3.15), 0.42, RED, sides=6)
    m.add(tube([(-1.2, 0, 2.5), (-1.6, 0.9, 2.0)], [0.14, 0.11], 4), "#f0c8a0")
    m.tris = 330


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


def YawnSign(m):
    for side in (-1, 1):
        m.add(tube(curve([(side * 6, 0, -0.3), (side * 6.1, 0, 3), (side * 5.95, 0, 5.6)], 4), 0.32, 6), WOOD, low=DARK)
    m.add(box((0, 0, 4.4), (13.6, 0.5, 2.6), 0.25), CREAM, low="#d9c79c")
    m.add(box((0, 0, 5.75), (14.0, 0.7, 0.3), 0.1), WOOD)
    m.add(box((0, 0, 3.05), (14.0, 0.7, 0.3), 0.1), WOOD)
    nightcap(m, (-6, 0, 5.5), 0.75, RED, sides=7)
    m.tris = 230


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
    m.tris = 80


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


def Butterfly(m):
    m.add(limb([(0, -1.3, 0), (0, 0, 0.05), (0, 1.3, 0)], [0.1, 0.26, 0.2], 5, 4), "#54424a")
    for side in (-1, 1):
        up = [(0, 0.1, 0), (side * 1.6, 1.9, 0.9), (side * 3.2, 1.3, 1.9), (side * 2.6, -0.2, 1.5)]
        low = [(0, 0, 0), (side * 2.3, -0.3, 1.3), (side * 2.0, -1.7, 1.2), (side * 0.6, -1.3, 0.3)]
        m.add(sheet(up, [(0, 1, 2, 3)], 0.06), "#ffffff", patchy=0.03)
        m.add(sheet(low, [(0, 1, 2, 3)], 0.06), "#f2f0ff", patchy=0.03)
        m.add(ball((side * 2.3, 1.0, 1.42), (0.4, 0.4, 0.1), 1), "#54424a", tris=12)
        m.add(tube([(side * 0.08, 1.2, 0.05), (side * 0.4, 1.9, 0.5)], 0.03, 3, False), "#54424a")
    m.shaded = 0.15
    m.tris = 80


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


# ---------------------------------------------------------------- Kite Morning


def BigKite(m):
    """30 wide, the cross of its spars at 0; white, to be tinted"""
    m.add(diamond(30, 17, 23, 0.5, 4), "#ffffff", low="#dcdcdc", patchy=0.04)
    m.add(diamond(13, 7.4, 10, 1.4, 4.4), "#fff0b0", patchy=0)
    m.add(tube([(0, 0.6, 17), (0, 4.4, 0), (0, 0.6, -23)], 0.3, 3, False), "#6a5038")
    m.add(tube([(-15, 0.6, 0), (0, 4.4, 0), (15, 0.6, 0)], 0.3, 3, False), "#6a5038")
    m.shaded = 0.15
    m.tris = 60


def KiteBow(m):
    m.add(bow((0, 0, 0), 4.5), "#ffffff", patchy=0.03)
    m.add(ball((0, 0, 0), 0.7, 1), "#fff0b0", tris=10)
    m.shaded = 0.1
    m.tris = 22


def DragonHead(m):
    """22 wide, its middle at 0, looking to +Y"""
    skin = fused([ball((0, 0, 0), (9.5, 10, 8), 2), ball((0, 10, -1.5), (6.8, 8, 5), 2), ball((-5, 4, 6.5), 3.6, 2), ball((5, 4, 6.5), 3.6, 2)], 1.3)
    m.add(skin, RED, top="#ff9a7c", low="#b3403f", sharp=85, tris=330, patchy=0.06)
    for side in (-1, 1):
        m.add(ball((side * 5.2, 6.3, 7.3), 2.4, 1), WHITE, sharp=85, tris=40)
        m.add(ball((side * 5.4, 8.2, 7.7), 1.0, 1), "#2a2226", tris=14)
        m.add(limb([(side * 4, -3, 6), (side * 6.5, -7, 11), (side * 5.5, -11, 15)], [1.5, 1.0, 0.25], 5, 5), GOLD, low="#d59a30")
        m.add(limb([(side * 6, 14, -1), (side * 12, 17, 1), (side * 15, 13, -4), (side * 19, 15, -7)], [0.7, 0.5, 0.35, 0.15], 4, 6), GOLD)
        m.add(ball((side * 2.6, 17.6, 0.5), (0.9, 0.5, 0.6), 1), "#2a2226", tris=12)
        for k in range(3):
            m.add(drum((side * (2 + k * 1.7), 14.5 - k * 2.4, -4.6), 0.7, -1.7, 0, 4), WHITE)
    m.add(ball((0, 12, -4.0), (5.6, 6.4, 0.7), 1), "#4a1e24", tris=30)
    for k in range(4):
        fin = sheet([(0, -2 - k * 2.6, 6), (0, -4.6 - k * 2.6, 11.5 - k), (0, -5.4 - k * 2.6, 5.4 - k * 0.6)], [(0, 1, 2)], 0.5)
        m.add(fin, GOLD, patchy=0.03)
    m.tris = 620


def DragonSegment(m):
    """14 wide, its middle at 0, looking to +Y; white, to be tinted"""
    barrel = lathe([(0, -6.2), (4.6, -6.0), (6.6, -3), (7.0, 0), (6.6, 3), (4.6, 6.0), (0, 6.2)], sides=10, turn=(-90, 0, 0))
    barrel = paint(barrel, "#ffffff", low="#cfcfcf", sharp=60, patchy=0.04)
    rib = np.abs(np.abs(barrel.V[:, 1]) - 3) < 0.3
    barrel.C[rib] *= 0.72
    m.add(barrel)
    m.add(sheet([(0, 4, 6), (0, -1, 12), (0, -5, 5.6)], [(0, 1, 2)], 0.5), "#fff0b0", patchy=0.03)
    m.shaded = 0.3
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
        m.add(rock((-0.6 + 0.6 * (i % 3), -1.3 + i * 0.65, 2.5 + 0.2 * (i % 2)), (1.3, 1.2, 1.0), i, 6, 1), "#8a8290", top="#c8c0d0")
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
