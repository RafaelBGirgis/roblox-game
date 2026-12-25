"""Knothole and its people in leaf hats: toadstool, acorn and leaf houses, the Hollow Tower, and the small life of Elderwood."""
# set: WorldElderwoodFolk
from model import *
from world.elderwood import CUT, CUT_RING, PLANK, PLANK_LOW, WOOD, WOOD_TOP, DUSK, SOFT, bead, cushions, door, mix
from world.nature import arc, leaf

CREAM, CREAM_LOW, WHITE = "#fbf0d8", "#d9bf94", "#fffaf0"
RED, RED_TOP, RED_LOW = "#ea5a40", "#ff9068", "#c0402f"
NUT, NUT_TOP, NUT_LOW = "#f2b25a", "#ffd994", "#cf8a42"
CUP, CUP_TOP, CUP_LOW = "#c98c4c", "#efbd78", "#9c6a3a"
GOLD, INK = "#ffc64e", "#2c2422"
GLOW = "#ffde8c"


def pane(m, at, r, yaw):
    """A round lit window with a frame, looking along yaw (degrees from +X)"""
    m.add(lathe([(r * 1.35, -0.2), (r * 1.2, 0.16)], at, 6, (0, 90, yaw)), PLANK, low=PLANK_LOW, patchy=0)
    m.glow(lathe([(r, 0.2), (0, 0.28)], at, 6, (0, 90, yaw)), GLOW)


def smooth(points, sides=12, at=(0, 0, 0), turn=(0, 0, 0)):
    return lathe(points, at, sides, turn)


# ---- the houses, the walls about 4.5 in radius; doors to the front


def MushHouse(m):
    """A fat stem with a door, gills and dots; its cap is MushCap, in many colours"""
    stem = smooth([(4.9, -1.5), (4.7, 0.6), (3.8, 3.4), (4.0, 6.6), (6.4, 7.4)], 10)
    m.add(rough_(stem, 4, 0.2, 2), CREAM, low=CREAM_LOW, sharp=80, patchy=0.05)
    door(m, (0, 4.2, 0), 2.3, 4.2, 90)
    for a, out, r in ((70, 5.0, 1.25), (150, 4.6, 1.0), (265, 5.1, 1.2), (330, 3.0, 0.9), (205, 2.0, 1.0)):
        c = math.radians(a)
        high = 7.6 + 4.7 * math.sqrt(1 - (out / 7.5) ** 2)
        m.add(smooth([(r, -0.25), (r * 0.7, 0.22), (0, 0.32)], 6).moved((math.cos(c) * out, math.sin(c) * out, high), (-math.sin(c) * out * 7.5, math.cos(c) * out * 7.5, 0)), WHITE, sharp=80, patchy=0)
    m.tris = 186
    m.shaded = 0.3


def MushCap(m):
    """White, to be tinted"""
    m.add(rough_(smooth([(6.3, 7.35), (7.4, 7.2), (7.5, 8.3), (6.3, 10.4), (3.6, 12.0), (0, 12.5)], 12), 5, 0.25, 4), "#ffffff", low="#cfc4c4", sharp=85, patchy=0.05)
    m.tris = 90
    m.shaded = 0.15


def AcornHouse(m):
    """An acorn that stands on its point, with its cup for a hat and a stalk that smokes"""
    m.add(smooth([(3.0, -1.2), (4.0, 0.8), (4.7, 3.4), (4.5, 6.4)], 12), NUT, top=NUT_TOP, low=NUT_LOW, sharp=85, patchy=0.08)
    cup = smooth([(4.4, 6.0), (5.5, 6.0), (5.7, 7.0), (4.7, 8.9), (2.6, 10.2), (0, 10.6)], 12)
    a = np.arctan2(cup.V[:, 1], cup.V[:, 0])
    cup.V[:, :2] *= (1 + 0.03 * np.cos(a * 6 + cup.V[:, 2] * 3))[:, None]
    m.add(cup, CUP, top=CUP_TOP, low=CUP_LOW, sharp=50, patchy=0.15)
    m.add(tube(curve([(0, 0, 10), (0.3, 0, 11.6), (1.3, 0, 12.8)], 4), [0.9, 0.65, 0.6, 0.75], 6), CUP, top=CUP_TOP, low=CUP_LOW)
    door(m, (0, 4.15, 0), 2.3, 4.2, 90)
    m.add(leaf(arc((0.2, 0.6, 10.4), 2.2, 3.4, 1.2, 1.2, 4), [0.2, 1.2, 1.0, 0.05], 0.4, 0.12), SOFT[0], top=SOFT[1], low=SOFT[2])
    m.tris = 186
    m.shaded = 0.3


def LeafHouse(m):
    """A stump with three big leaves for a roof"""
    s = smooth([(5.4, -1.5), (4.7, 0.6), (4.2, 2.4), (4.1, 6.6), (0, 6.8)], 10)
    m.add(rough_(s, 4, 0.25, 6), WOOD, top=WOOD_TOP, low=DUSK, sharp=60)
    for i in range(3):
        a = 0.5 + i * 2.094
        m.add(tube([(math.cos(a) * 3.6, math.sin(a) * 3.6, 1.6), (math.cos(a) * 6.6, math.sin(a) * 6.6, -0.6)], [1.3, 0.4], 5), WOOD, low=DUSK)
    door(m, (0, 4.1, 0), 2.3, 4.2, 90, GOLD)
    for i in range(4):
        P = curve([(0, 0, 10.4), (2.6, 0, 9.6), (5.2, 0, 7.7), (7.6, 0, 5.4)], 5)
        m.add(leaf(P, [0.4, 3.3, 4.1, 2.8, 0.1], 0.28, 0.25).moved((0, 0, 0), (0, 0, i * 90 + 45)), SOFT[0] if i % 2 else "#5fb548", top=SOFT[1], low="#4a9a40", sharp=50, patchy=0.05)
    m.add(tube([(0, 0, 9.8), (0.5, 0, 12)], [0.5, 0.25], 5), SOFT[0])
    m.tris = 184
    m.shaded = 0.3


def HollowTower(m):
    """A hollow trunk 58 high in three storeys under a toadstool, with walks round it and windows that wind up"""
    trunk = smooth([(12.4, -2), (9.6, 2), (8.6, 8), (8.0, 21), (7.0, 41), (5.8, 57)], 10)
    m.add(rough_(trunk, 9, 0.7, 3), WOOD, top=WOOD_TOP, low=DUSK, moss=SOFT[0], mossy=0.75, sharp=70)
    for i in range(5):
        a = i * 1.257 + 0.95
        d = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube(curve([d * 7.6 + (0, 0, 9), d * 11 + (0, 0, 3.4), d * 16 + (0, 0, -1.5)], 4), [1.6, 1.9, 1.5, 0.4], 4), WOOD, low=DUSK)
    for z, r in ((21.5, 10.6), (41.5, 9.0)):
        m.add(smooth([(r - 3, z - 1.8), (r, z - 0.2), (r - 4, z + 0.4)], 10), PLANK, low=PLANK_LOW, top="#f0cb94", sharp=30, patchy=0.08)
        rail = [(math.cos(k * math.pi / 4) * (r - 0.3), math.sin(k * math.pi / 4) * (r - 0.3), z + 2.4) for k in range(9)]
        m.add(tube(rail, 0.26, 3, False), "#f0dcb0")
    door(m, (0, 9.3, 0), 4.4, 7.4, 90)
    for i, z in enumerate((13, 18, 27, 32, 37, 47, 52)):
        yaw = 90 + 62 * math.sin(i * 1.5 + 0.4)
        r = np.interp(z, (8, 21, 41, 57), (8.6, 8.0, 7.0, 5.8)) + 0.35
        a = math.radians(yaw)
        pane(m, (math.cos(a) * r, math.sin(a) * r, z), 1.15, yaw)
    m.add(smooth([(5.6, 55.5), (11.6, 58)], 12), "#fff3dc", low="#e6c9a0", sharp=80, patchy=0)
    m.add(rough_(smooth([(11.3, 57.8), (12.6, 57.6), (12.4, 60), (9.6, 63.8), (0, 66.8)], 12), 8, 0.4, 4), RED, top=RED_TOP, low=RED_LOW, sharp=85, patchy=0.05)
    for a, out, r in ((75, 8.6, 2.1), (138, 7.6, 1.7), (15, 8.0, 1.9), (265, 8.2, 2.1), (200, 8.0, 1.8)):
        c = math.radians(a)
        m.add(smooth([(r, -0.2), (0, 0.7)], 6).moved((math.cos(c) * out, math.sin(c) * out, 58 + 8.4 * math.sqrt(1 - (out / 12.7) ** 2)), (-math.sin(c) * out * 4.5, math.cos(c) * out * 4.5, 0)), WHITE, sharp=80, patchy=0)
    m.glow(smooth([(0, 66), (2.0, 68), (1.4, 70.4), (0, 71.6)], 6), GLOW)
    # a living arm with leaves and a swing
    m.add(tube(curve([(6, 0, 27), (12, -1, 30), (17, -1.5, 34)], 3), [1.7, 1.2, 0.7], 4), WOOD, low=DUSK)
    cushions(m, [((17.5, -1.5, 36), (5, 4.6, 3.8), 2)], SOFT, 5)
    m.add(tube([(0, 6.4, 50), (0, 9.4, 50)], 0.8, 5), DUSK)
    m.tris = 600
    m.shaded, m.reach = 0.3, 7


def SeedWheel(m):
    """Turns about X: two great winged seeds crossed, 21 across"""
    for i in range(4):
        P = [(0, -0.4, 0), (0.4, -1.7, 5), (0.2, -1.2, 9.4), (0, 0.6, 10.5), (0.2, 1.9, 8.0), (0.4, 1.2, 4)]
        m.add(sheet(P, [(0, 1, 5), (1, 4, 5), (1, 2, 4), (2, 3, 4)], 0.35).moved((0, 0, 0), (i * 90, 0, 0)), GOLD if i % 2 else "#fff0bc", patchy=0.05)
    m.add(ball((0, 0, 0), 1.4, 1), "#f0903a", top="#ffc070", sharp=85, tris=30)
    m.tris = 130
    m.shaded = 0.1


# ---- the village's things


def KnotSign(m):
    """A slice of trunk between two twigs, with a knothole; the front is free for the name"""
    for s in (-1, 1):
        m.add(tube(curve([(s * 4.4, 0, -0.5), (s * 4.7, 0, 3), (s * 4.3, 0, 6.6)], 4), [0.5, 0.42, 0.36, 0.25], 5), WOOD, low=DUSK)
    m.add(box((0, 0, 4.6), (10.4, 0.7, 3.4), 0.4), CUT, low="#d9b078", top="#fbe3b4", sharp=40, patchy=0.05)
    for z in (2.9, 6.3):
        m.add(tube([(-5.4, 0, z), (0, 0, z + 0.12), (5.4, 0, z)], 0.36, 5), WOOD, top=WOOD_TOP)
    m.add(leaf(arc((4.3, 0.2, 6.4), 0.4, 2.6, 1.4, 1.0, 4), [0.1, 0.8, 0.7, 0.05], 0.4, 0.1), SOFT[0], top=SOFT[1])
    m.tris = 110
    m.shaded = 0.25


def HollowLog(m):
    """Their first house: 15 long along X, 3.4 thick, a lamp inside, moss on top"""
    t = tube([(-7.5, 0, 2.7), (-2, 0.3, 2.8), (3, -0.2, 2.7), (7.5, 0, 2.6)], [3.6, 3.3, 3.4, 3.2], 9, False)
    m.add(rough_(t, 5, 0.25, 3), WOOD, top=WOOD_TOP, low=DUSK, moss=SOFT[0], mossy=0.75, sharp=70)
    for s, r in ((-1, 3.6), (1, 3.2)):
        m.add(smooth([(r, -0.1), (r * 0.95, 0.25), (r * 0.72, 0.2), (r * 0.68, -1.6), (0, -1.6)], 10, (s * 7.4, 0, 2.7), (0, s * 90, 0)), CUT, low=CUT_RING, sharp=40, patchy=0.05)
        m.add(smooth([(r * 0.7, 0), (0, 0.02)], 8, (s * 6.4, 0, 2.7), (0, s * 90, 0)), "#4a3022", patchy=0)
        m.glow(smooth([(0, -0.7), (0.7, 0), (0, 0.7)], 5, (s * 6.9, 0, 3.4)), GLOW)
    m.tris = 122
    m.shaded = 0.25


def LeafTent(m):
    """One big leaf bent over a twig"""
    for s in (-1, 1):
        P = [(0, -4.2, 4.1), (0, -1.6, 4.4), (0, 1.8, 4.4), (0, 4.4, 4.0)]
        pts = [p for p in P] + [(s * w, y, z) for w, y, z in ((1.6, -4.0, 1.4), (3.6, -1.6, 0.1), (3.7, 1.8, 0.1), (1.8, 4.3, 1.3))]
        m.add(sheet(pts, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], 0.25), SOFT[0] if s > 0 else "#68b846", top=SOFT[1], low="#4a9a40", sharp=50, patchy=0.08)
    m.add(tube([(0, -4.8, 4.0), (0, 0, 4.4), (0, 5.4, 4.3)], 0.22, 4), "#e6f0a0")
    m.add(tube([(0, 3.8, -0.3), (0, 3.9, 4.2)], 0.2, 4), WOOD)
    m.tris = 80
    m.shaded = 0.25


def Slice(m):
    """The square: a slice of a great tree, 26 wide and half a stud high"""
    m.add(smooth([(13.6, -1.6), (13.2, 0.4), (12.4, 0.55)], 14), WOOD, top=WOOD_TOP, low=DUSK, sharp=60)
    for r0, r1, c in ((12.4, 9.0, CUT), (9.0, 8.2, CUT_RING), (8.2, 0, CUT)):
        m.add(smooth([(r0, 0.55), (r1, 0.56)] if r1 else [(r0, 0.55), (0, 0.56)], 14), c, patchy=0.03)
    m.tris = 190
    m.shaded = 0


def ToadStall(m):
    """A stall under one big toadstool, its table to the front"""
    m.add(smooth([(1.1, -0.3), (0.7, 1.6), (0.7, 4.4)], 7), CREAM, low=CREAM_LOW, sharp=80)
    m.add(smooth([(0.7, 4.0), (3.9, 4.6)], 10), "#fff3dc", patchy=0)
    m.add(smooth([(3.8, 4.5), (4.1, 4.5), (3.5, 6), (1.8, 7), (0, 7.2)], 10), GOLD, top="#ffe08a", low="#eb9a34", sharp=85, patchy=0.05)
    m.add(box((0, 2.7, 1.4), (5.4, 2.1, 0.4), 0.1), PLANK, top="#f0cb94", low=PLANK_LOW)
    for x in (-2.2, 2.2):
        m.add(smooth([(0.6, 0), (0.5, 1.3)], 5, (x, 2.7, 0)), WOOD, low=DUSK)
    for i, c in enumerate((RED, NUT, "#58b060", "#5a9ce0")):
        m.add(ball((-1.8 + i * 1.2, 2.7, 2.0), 0.5, 1), c, top=WHITE, sharp=85, tris=20)
    m.tris = 175
    m.shaded = 0.25


def TwigBridge(m):
    """20 long along X, its ends at 0 high; hangs 1.4 lower in the middle"""
    on = lambda x, y=0, z=0: (x, y, z - 1.4 * (1 - (x / 10) ** 2))
    for i in range(7):
        x = -8.7 + i * 2.9
        m.add(box(on(x), (2.4, 2.0, 0.28), 0, (0, -math.degrees(math.atan(0.028 * x)), (i % 3 - 1) * 5)), PLANK if i % 2 else "#cda06a", patchy=0.08)
    for s in (-1, 1):
        m.add(tube([on(x, s * 1.0, 1.3) for x in np.linspace(-10, 10, 5)], 0.12, 3, False), "#f0dcb0")
    m.tris = 138
    m.shaded = 0.15


def LeafHat(m):
    """For the people's Head (its middle at 0): one leaf folded to a point, the stalk up. White-green, to be tinted a little"""
    m.add(smooth([(0.5, 0.06), (0.46, 0.16), (0.27, 0.42), (0.0, 0.66)], 8), "#8fcf48", top="#d6f07a", low="#5fae3e", sharp=70, patchy=0.05)
    m.add(leaf([(0, -0.1, 0.24), (0, 0.4, 0.2), (0, 0.72, 0.02), (0, 0.9, -0.04)], [0.36, 0.42, 0.22, 0.02], 0.2, 0.05), "#7fc440", top="#d6f07a", low="#5fae3e", sharp=60)
    m.add(tube([(0, 0, 0.58), (0.04, -0.06, 0.82), (0.16, -0.12, 0.95)], [0.06, 0.05, 0.05], 4), "#b98a4a")
    m.tris = 60
    m.shaded = 0.15


# ---- small life (looking to +Y, feet at 0)


def eyes(m, x, y, z, r):
    for s in (-1, 1):
        m.add(smooth([(r * 1.1, -r), (r * 0.9, r * 0.5), (0, r * 0.9)], 6, (s * x, y, z), (-90, 0, -s * 40)), INK, sharp=85, patchy=0)


def Squirrel(m):
    """Red, with a tail as big as itself, and an acorn held up in front"""
    fur, light, low = "#e2743a", "#ffa866", "#b9552c"
    skin = fused([ball((0, -0.1, 1.2), (1.05, 1.15, 1.25), 2), ball((0, 0.75, 2.75), (0.92, 0.95, 0.85), 2), ball((-0.7, 0.4, 0.5), (0.5, 0.95, 0.5), 2), ball((0.7, 0.4, 0.5), (0.5, 0.95, 0.5), 2)], 0.2)
    m.add(skin, fur, top=light, low=low, sharp=85, tris=110, patchy=0.05)
    m.add(ball((0, 0.62, 1.35), (0.66, 0.62, 0.85), 1), "#ffeccb", sharp=85, tris=30)
    P = curve([(0, -0.9, 0.6), (0, -2.2, 1.4), (0, -2.2, 3.2), (0, -1.5, 4.4), (0, -2.5, 4.9)], 6)
    m.add(tube(P, [0.35, 0.8, 1.15, 1.2, 0.85, 0.15], 7), fur, top="#ffc088", low=low, sharp=85, patchy=0.05)
    for s in (-1, 1):
        m.add(drum((s * 0.52, 0.55, 3.35), 0.3, 0.75, 0, 4), fur, top=light)
        m.add(tube([(s * 0.65, 0.6, 1.8), (s * 0.3, 1.5, 1.75)], [0.25, 0.2], 4), fur)
    eyes(m, 0.47, 1.45, 2.95, 0.17)
    m.add(ball((0, 1.72, 2.6), 0.13, 1), INK, tris=8)
    m.add(smooth([(0, 1.2), (0.45, 1.55), (0.45, 1.95), (0, 2.0)], 6, (0, 1.75, 0)), NUT, top=NUT_TOP)
    m.add(smooth([(0.55, 1.9), (0.4, 2.2), (0, 2.3)], 6, (0, 1.75, 0)), CUP, top=CUP_TOP)
    m.tris = 203
    m.shaded = 0.25


def Songbird(m):
    """Round and blue, with a yellow breast; its middle about 0"""
    b = tube(curve([(0, -1.5, 0.1), (0, -0.7, 0), (0, 0.2, 0), (0, 0.9, 0.35), (0, 1.35, 0.4)], 6), [0.15, 0.7, 1.0, 1.0, 0.8, 0.25], 8)
    skin = paint(b, "#56a8ee", top="#93d0ff", low="#ffd460", sharp=85, patchy=0.04)
    skin.C = mix(skin.C, linear("#ffd65e"), np.clip(-b.normals()[:, 2] * 1.6 + 0.2, 0, 1))
    m.add(skin)
    for s in (-1, 1):
        w = [(s * 0.6, 0.6, 0.3), (s * 1.9, 0.5, 0.7), (s * 2.9, -0.4, 0.8), (s * 1.6, -0.8, 0.5), (s * 0.6, -0.8, 0.3)]
        m.add(sheet(w, [(0, 1, 3, 4), (1, 2, 3)], 0.1), "#3f8adc", top="#7fc0ff", patchy=0.03)
    m.add(sheet([(0, -1.2, 0.15), (0.6, -2.6, 0.45), (0, -2.3, 0.3), (-0.6, -2.6, 0.45)], [(0, 1, 2), (0, 2, 3)], 0.1), "#3f8adc")
    m.add(drum((0, 1.25, 0.4), 0.2, 0.6, 0, 4, turn=(-90, 0, 0)), "#ff9a3c", patchy=0)
    eyes(m, 0.55, 0.95, 0.75, 0.16)
    m.tris = 110
    m.shaded = 0.2


def Owl(m):
    """Round, with a pale heart of a face; its eyes shine. 4.6 high on a stub of a branch"""
    body = smooth([(0, 0), (1.2, 0.2), (1.8, 1.4), (1.75, 2.8), (1.6, 3.6), (1.1, 4.4), (0, 4.6)], 10)
    skin = paint(body, "#c08a58", top="#e2b27c", low="#8f6040", sharp=85, patchy=0.1)
    skin.C = mix(skin.C, linear("#fbe6c0"), np.clip(body.normals()[:, 1] * 2.2 - 0.9, 0, 1) * (body.V[:, 2] < 2.9))
    m.add(skin)
    for s in (-1, 1):
        m.add(smooth([(1.02, -0.2), (0.95, 0.15), (0.0, 0.25)], 8, (s * 0.72, 1.38, 3.35), (-90, 0, -s * 16)), "#fff0d2", patchy=0)
        m.glow(smooth([(0.56, 0), (0.45, 0.2), (0, 0.26)], 7, (s * 0.74, 1.6, 3.4), (-90, 0, -s * 16)), "#ffd84a")
        m.add(smooth([(0.24, 0), (0, 0.12)], 5, (s * 0.72, 1.86, 3.4), (-90, 0, -s * 16)), INK, patchy=0)
        m.add(drum((s * 1.0, 0.3, 4.0), 0.45, 1.3, 0, 4, turn=(0, s * 24, 0)), "#a87048", low="#8f6040")
        wing = [(s * 1.55, 0.6, 3.0), (s * 2.1, -0.3, 2.6), (s * 1.9, -0.7, 0.7), (s * 1.6, 0.5, 1.2)]
        m.add(sheet(wing, [(0, 1, 2, 3)], 0.25), "#a06a44", top="#c08a58")
    m.add(drum((0, 1.7, 3.1), 0.24, 0.6, 0, 4, turn=(-120, 0, 0)), "#ff9f3c", patchy=0)
    m.add(tube([(-3.0, 0.2, -0.5), (0, 0.1, -0.3), (3.4, 0, -0.1)], [0.35, 0.5, 0.3], 5), WOOD, top=WOOD_TOP, low=DUSK)
    m.add(leaf(arc((3.2, 0, 0), 0.3, 1.8, 0.8, 0.8, 3), [0.1, 0.7, 0.05], 0.4, 0.1), SOFT[0], top=SOFT[1])
    m.tris = 172
    m.shaded = 0.25


def Deer(m):
    """A young stag as tall as a cottage, 9 to the tips; dots on its back and moss-green buds on its antlers"""
    fur, light, low = "#d58a4c", "#f4bd7c", "#a8643a"
    skin = fused([ball((0, -0.4, 4.0), (1.15, 2.3, 1.2), 2), ball((0, 1.0, 4.3), (1.0, 1.1, 1.15), 2), tube(curve([(0, 1.2, 4.6), (0, 1.9, 5.8), (0, 2.2, 6.9)], 5), [0.9, 0.75, 0.65, 0.6, 0.6], 8), ball((0, 2.5, 7.1), (0.78, 0.95, 0.75), 2), ball((0, 3.4, 6.8), (0.45, 0.65, 0.42), 2)], 0.2)
    painted = paint(skin, fur, top=light, low=light, sharp=85, patchy=0.05)
    painted.C = mix(painted.C, linear("#fff0d4"), np.clip(-skin.normals()[:, 2] * 1.6 - 0.3, 0, 1))
    m.add(painted, tris=150)
    for s in (-1, 1):
        for y, lean in ((1.1, 0.15), (-1.8, -0.3)):
            m.add(tube([(s * 0.62, y, 3.7), (s * 0.66, y + lean, 1.8), (s * 0.66, y, 0)], [0.48, 0.24, 0.27], 5), fur, low=DUSK)
        m.add(leaf([(s * 0.5, 2.1, 7.5), (s * 1.2, 1.9, 7.8), (s * 1.8, 1.7, 7.7)], [0.15, 0.36, 0.03], 0.3, 0.12), fur, top=light)
        m.add(tube([(s * 0.35, 2.1, 7.6), (s * 0.9, 1.6, 8.6), (s * 0.95, 1.8, 9.8)], [0.17, 0.14, 0.05], 4), "#f2dcb0")
        m.add(tube([(s * 0.85, 1.65, 8.5), (s * 1.6, 1.9, 9.4)], [0.12, 0.05], 4), "#f2dcb0")
        for k in range(3):
            m.add(box((s * (0.62 - 0.05 * k), 0.3 - k * 0.85, 4.98 - 0.02 * k), (0.3, 0.34, 0.16), 0, (0, s * 32, 20)), "#fff4dc", patchy=0)
    eyes(m, 0.62, 2.95, 7.3, 0.17)
    m.add(ball((0, 4.0, 6.95), 0.18, 1), INK, tris=10)
    m.add(ball((0, -2.7, 4.5), (0.35, 0.4, 0.55), 1), "#fff4dc", tris=20, sharp=85)
    m.tris = 262
    m.shaded = 0.25


def SeedLight(m):
    """A glowing seed that hangs under two wings of fluff; its middle about 0"""
    for i in range(2):
        for s in (-1, 1):
            P = [(0, 0, 0.5), (s * 0.9, 0, 1.3), (s * 1.8, 0, 1.4)]
            m.add(leaf(P, [0.08, 0.42, 0.05], 0.3, 0.06).moved((0, 0, 0), (0, 0, i * 90)), "#f2ffe6", top="#ffffff", patchy=0)
    m.glow(smooth([(0, -0.9), (0.6, 0), (0, 0.7)], 6), "#b8ffbe")
    m.tris = 48
    m.shaded = 0


def Fireflies(m):
    """Four of them, 7 across"""
    for i in range(4):
        a, r = i * 2.4, 0.8 + i * 0.7
        at = np.array((math.cos(a) * r, math.sin(a) * r, math.sin(i * 2.1) * 1.8))
        m.add(sheet([at + (0, 0.2, 0.1), at + (0.6, 0, 0.5), at + (0, -0.1, 0.12), at + (-0.6, 0, 0.5)], [(0, 1, 2), (0, 2, 3)], 0.05), "#fffbe6", patchy=0)
        m.glow(smooth([(0, -0.35), (0.32, 0), (0, 0.35)], 5, at), "#ffee7a")
    m.tris = 60
    m.shaded = 0


def WingBlade(m):
    """The wing of a great falling seed: 1 long along X, from the seed at -0.5"""
    P = [(-0.5, 0, 0), (-0.2, 0.05, 0.02), (0.2, 0.08, 0.03), (0.5, 0, 0)]
    m.add(leaf(P, [0.05, 0.15, 0.19, 0.03], 0.12, 0.03), "#ffeeb8", top="#fffbe8", low="#f8cc70", sharp=60, patchy=0)
    m.tris = 24
    m.shaded = 0
