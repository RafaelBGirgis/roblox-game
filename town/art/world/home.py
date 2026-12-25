"""The Waking Meadow: cottages with red roofs, the mill, the wind-bell, and what the tiny people left in the flowers."""
# set: WorldHome
from model import *

STONE = "Sundial HourStone".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
from nature import chisel

WALL, WALL_LOW = "#f0e3c6", "#b7a487"
ROOF, ROOF_TOP, ROOF_LOW = "#c9503c", "#ee8158", "#8c3329"
BEAM = "#6b4630"
STONE, STONE_TOP, STONE_LOW = ROCK, ROCK_TOP, ROCK_LOW
WOOD, WOOD_TOP, WOOD_LOW = "#a67c4e", "#cfa972", "#6d4c30"
SUNNY, DEEP = LEAF_TOP, LEAF_LOW
LAMP = "#ffd98a"


def roof(w, d, h, z, over=0.8, sag=0.3, thick=0.4, steps=4):
    """A gable roof with hollow slopes and a ridge that hangs through; the ridge runs along Y"""
    P, F = [], []
    for j in range(steps + 1):
        t = j / steps
        y = (t - 0.5) * (d + 2 * over)
        dip = -sag * math.sin(math.pi * t) + 0.3 * abs(t - 0.5)
        for x, up, share in ((-w / 2 - over, -0.35, 0), (-w * 0.27, h * 0.4, 0.5), (0, h, 1), (w * 0.27, h * 0.4, 0.5), (w / 2 + over, -0.35, 0)):
            P.append((x, y, z + up + dip * share))
    for j in range(steps):
        for s in range(4):
            a = j * 5 + s
            F.append((a, a + 1, a + 6, a + 5))
    return sheet(P, F, thick)


def gable(w, d, h, z):
    """What fills the wall under a roof()"""
    side = [(-w / 2, 0), (-w * 0.27, h * 0.4 - 0.25), (0, h - 0.4), (w * 0.27, h * 0.4 - 0.25), (w / 2, 0)]
    V = [(x, y, z + up) for y in (-d / 2, d / 2) for x, up in side]
    T = [(0, 1, 4), (1, 3, 4), (1, 2, 3), (9, 6, 5), (9, 8, 6), (8, 7, 6)]
    return Mesh(V, T)


def window(m, at, turn=0, w=0.9, h=1.2, shutters="#4f8f8a"):
    """A lit pane with shutters, on a wall that looks along +Y before it is turned"""
    at = np.asarray(at, float)
    r = rotation(0, 0, turn)
    m.glow(box(at, (w, 0.16, h), 0, (0, 0, turn)), LAMP)
    if shutters:
        for s in (-1, 1):
            m.add(box(at + r @ (s * (w * 0.5 + 0.28), 0.02, 0), (0.45, 0.14, h + 0.15), 0, (0, 0, turn)), shutters, patchy=0)
    m.add(box(at + r @ (0, 0.04, -h / 2 - 0.12), (w + 0.5, 0.3, 0.2), 0, (0, 0, turn)), BEAM)


def door(m, at, turn=0, colour="#3f7f8c", w=1.3, h=2.3):
    at = np.asarray(at, float)
    leaf = lathe([(0, 0), (w / 2, 0), (w / 2, h - w / 2), (w * 0.35, h - w * 0.15), (0, h)], sides=8)
    leaf.V[:, 1] *= 0.22
    m.add(leaf.moved(at, (0, 0, turn)), colour, low=BEAM, patchy=0, sharp=30)
    m.add(box(at + rotation(0, 0, turn) @ (0, 0.5, 0.1), (w + 0.9, 1.1, 0.25), 0.08, (0, 0, turn)), STONE, top=STONE_TOP)


def chimney(m, at, h=2.6):
    x, y, z = at
    stack = box((x, y, z + h / 2), (1.0, 1.0, h), 0.12)
    stack.V[:, 0] += 0.1 * (stack.V[:, 2] - z) / h
    m.add(stack, STONE, top=STONE_TOP, low=STONE_LOW)
    m.add(box((x + 0.1, y, z + h + 0.1), (1.35, 1.35, 0.35), 0.1), STONE_LOW, top=STONE)


def walls(m, w, d, h, bulge=0.08, colour=WALL):
    body = box((0, 0, h / 2 - 0.2), (w, d, h + 0.4), 0.2)
    body.V[:, :2] *= (1 + bulge * (1 - body.V[:, 2] / h))[:, None]
    m.add(body, colour, low=WALL_LOW, sharp=30)
    m.add(box((0, 0, 0.3), (w + 0.5, d + 0.5, 1.2), 0.3), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.8)


def beams(m, w, y, h, z0=1.0, cross=True):
    """Dark timber on the wall at depth y"""
    for x in (-w / 2 + 0.2, w / 2 - 0.2):
        m.add(box((x, y, (z0 + h) / 2), (0.32, 0.2, h - z0), 0), BEAM)
    m.add(box((0, y, h - 0.1), (w, 0.2, 0.34), 0), BEAM)
    if cross:
        m.add(box((w * 0.27, y, (z0 + h) / 2), (0.26, 0.18, (h - z0) * 1.12), 0, (0, 24, 0)), BEAM)


def lump(m, at, r, seed=0, colour=LEAF):
    m.add(rough_(ball(at, r, 1), 1.2, 0.25, seed), colour, top=SUNNY, low=DEEP, sharp=88)


def lean(m, amount, tall):
    for p in m.parts + m.lights:
        p.V[:, 0] += amount * (np.clip(p.V[:, 2] / tall, 0, None) ** 1.6)


def turned(m, at=(0, 0, 0), turn=0, size=1):
    for group in (m.parts, m.lights):
        group[:] = [p.moved(at, (0, 0, turn), size) for p in group]


def Cottage(m):
    """The plain one: its gable and door look to the front"""
    w, d, h, r = 6.6, 6.0, 3.5, 4.4
    walls(m, w, d, h)
    m.add(gable(w, d, r, h), WALL, sharp=30)
    m.add(roof(w, d, r, h), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=50)
    beams(m, w, d / 2 + 0.04, h)
    m.add(box((0, d / 2 + 0.05, h + 1.6), (0.3, 0.18, 2.6), 0), BEAM)
    door(m, (-1.2, d / 2, 0.5))
    window(m, (1.5, d / 2 + 0.03, 2.2))
    window(m, (0, d / 2 + 0.03, h + 1.7), w=0.8, h=0.9, shutters=None)
    window(m, (w / 2 + 0.05, -0.6, 2.2), -90, shutters="#d9a441")
    chimney(m, (-1.8, -1.6, h + 1.4), 3.2)
    lump(m, (3.4, 2.6, 0.7), (1.5, 1.3, 1.2), 3)
    lean(m, 0.35, 8)
    m.tris = 470


def CottageTall(m):
    """Two floors, the upper one sticks out, and a roof like a pointed hat that leans"""
    w, d, h = 5.0, 5.0, 3.2
    walls(m, w, d, h)
    upper = box((0, 0.3, h + 1.5), (w + 0.9, d + 0.9, 3.0), 0.2)
    m.add(upper, "#f3e9d2", low=WALL_LOW, sharp=30)
    m.add(box((0, 0.3, h + 0.05), (w + 1.1, d + 1.1, 0.35), 0), BEAM)
    top, r = h + 3.0, 5.6
    m.add(gable(w + 0.9, d + 0.9, r, top).moved((0, 0.3, 0)), "#f3e9d2", sharp=30)
    m.add(roof(w + 0.9, d + 0.9, r, top, over=0.7, sag=0.5).moved((0, 0.3, 0)), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=50)
    for x in (-w / 2 - 0.3, w / 2 + 0.3):
        m.add(box((x, d / 2 + 0.78, h + 1.5), (0.3, 0.2, 3.0), 0), BEAM)
    m.add(box((0.2, d / 2 + 0.78, h + 1.5), (0.26, 0.18, 4.6), 0, (0, 50, 0)), BEAM)
    m.add(box((-0.2, d / 2 + 0.78, h + 1.5), (0.26, 0.18, 4.6), 0, (0, -50, 0)), BEAM)
    door(m, (0, d / 2, 0.5), colour="#b5483a")
    window(m, (-1.3, d / 2 + 0.8, h + 1.7), w=0.8, shutters=None)
    window(m, (1.3, d / 2 + 0.8, h + 1.7), w=0.8, shutters=None)
    window(m, (0, d / 2 + 0.8, top + 2.0), w=0.7, h=0.9, shutters=None)
    window(m, (-w / 2 - 0.5, 0, h + 1.6), 90)
    chimney(m, (1.6, -1.2, top + 2.0), 3.6)
    lump(m, (-3.0, 2.4, 0.6), (1.3, 1.2, 1.1), 5)
    lean(m, -0.7, 11)
    m.tris = 500


def CottageLong(m):
    """A long low farmhouse; the ridge runs across and a porch with its own little roof stands before the door"""
    w, d, h, r = 6.0, 10.5, 3.2, 3.9
    walls(m, w, d, h)
    m.add(gable(w, d, r, h), WALL, sharp=30)
    m.add(roof(w, d, r, h, sag=0.55, steps=5), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=50)
    for y in (-3.2, 0, 3.2):
        m.add(box((w / 2 + 0.04, y + 1.6, 2.0), (0.2, 0.3, h - 1.0), 0), BEAM)
    m.add(box((w / 2 + 0.04, 0, h - 0.15), (0.2, d, 0.32), 0), BEAM)
    door(m, (w / 2, 0, 0.5), -90, colour="#5f8f4a")
    m.add(roof(2.6, 1.6, 1.5, 3.0, over=0.35, sag=0.1, thick=0.3, steps=2).moved((w / 2 + 0.9, 0, 0), (0, 0, 90)), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=50)
    for y in (-1.1, 1.1):
        m.add(box((w / 2 + 1.5, y, 1.8), (0.25, 0.25, 2.8), 0), BEAM)
    window(m, (w / 2 + 0.05, -3.2, 2.2), -90)
    window(m, (w / 2 + 0.05, 3.3, 2.2), -90, shutters="#d9a441")
    window(m, (0, d / 2 + 0.05, h + 1.3), w=0.8, h=0.9, shutters=None)
    chimney(m, (-0.8, 3.4, h + 2.0), 3.0)
    chimney(m, (0.6, -3.8, h + 2.2), 2.2)
    lump(m, (3.6, -4.6, 0.7), (1.5, 1.4, 1.2), 7)
    m.add(drum((3.9, 4.4, 0), 0.75, 1.5, 0.65, 8, 0.1), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    turned(m, turn=90)
    lean(m, 0.25, 7)
    m.tris = 540


def CottageRound(m):
    """A round house under a witch's hat"""
    wall = lathe([(0, -0.3), (3.5, -0.3), (3.3, 1.0), (3.0, 3.6), (3.15, 4.6), (0, 4.6)], sides=11)
    m.add(rough_(wall, 3, 0.12, 2), WALL, low=WALL_LOW, sharp=60)
    m.add(lathe([(3.7, -0.3), (3.75, 0.7), (3.3, 1.1), (0, 1.1)], sides=11), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.8)
    hat = lathe([(0, 4.6), (3.6, 4.3), (4.3, 3.9), (4.1, 4.5), (2.5, 6.6), (1.3, 9.2), (0.5, 11.6), (0, 12.6)], sides=11)
    hat.V[:, 0] += 1.1 * np.clip((hat.V[:, 2] - 7) / 5.6, 0, None) ** 2
    hat.V[:, 1] -= 0.5 * np.clip((hat.V[:, 2] - 8) / 4.6, 0, None) ** 2
    m.add(hat, ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=60)
    m.add(ball((1.15, -0.5, 12.7), 0.4, 1), "#f0c64c", patchy=0)
    door(m, (0, 3.2, 0.5), colour="#d9a441")
    window(m, (2.25, 2.2, 2.6), -46, w=0.8, shutters=None)
    window(m, (-2.3, 2.15, 2.6), 46, w=0.8, shutters=None)
    window(m, (0, 2.5, 6.4), w=0.7, h=0.8, shutters=None)
    m.add(roof(1.6, 0.9, 0.9, 6.9, over=0.25, sag=0, thick=0.25, steps=1).moved((0, 2.3, 0), (0, 0, 90)), ROOF_LOW, top=ROOF)
    chimney(m, (-1.9, -1.2, 5.4), 2.4)
    lump(m, (3.4, 1.6, 0.6), (1.2, 1.2, 1.0), 9)
    lump(m, (-3.5, 1.2, 0.5), (1.0, 1.0, 0.9), 10)
    m.tris = 500


def Mill(m):
    """The windmill: a fat leaning tower of pale stone under a red cap, with four patched sails to the front"""
    tower = lathe([(0, -1), (6.4, -1), (6.2, 0.6), (5.3, 2.4), (4.5, 9), (3.9, 15.4), (0, 15.4)], sides=12)
    m.add(rough_(tower, 5, 0.25, 1), "#e6d6b4", low="#a8957a", top="#f3e7c8", moss=MOSS, mossy=0.86, sharp=70)
    m.add(lathe([(7.4, -1), (7.3, 0.9), (6.0, 1.5), (0, 1.5)], sides=12), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.75)
    cap = lathe([(0, 15.2), (4.4, 15.0), (5.1, 14.6), (4.9, 15.3), (3.6, 17.6), (2.0, 20.2), (0.8, 22.2), (0, 23.2)], sides=12)
    cap.V[:, 1] -= 1.3 * np.clip((cap.V[:, 2] - 16) / 7, 0, None) ** 2
    m.add(cap, ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=60)
    m.add(ball((0, -1.35, 23.4), 0.5, 1), "#f0c64c", patchy=0)
    m.add(tube([(-5.6, 0, 11.2), (0, 5.2, 11.2), (5.6, 0, 11.2)], 0.22, 4), BEAM)
    m.add(lathe([(4.9, 10.3), (5.5, 10.5), (5.5, 10.8), (4.2, 10.8)], sides=12), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    door(m, (0, 5.5, 0.9), colour="#3f7f8c", w=1.8, h=3.2)
    window(m, (0, 4.25, 7.6), w=1.1, h=1.5)
    window(m, (-4.3, 1.0, 5.4), 77, w=0.9, shutters=None)
    hub = np.array((0, 5.0, 16.4))
    m.add(tube([hub - (0, 2.2, 0.4), hub + (0, 1.3, 0.2)], 0.55, 6), BEAM)
    m.add(ball(hub + (0, 1.3, 0.2), 0.8, 1), WOOD, top=WOOD_TOP)
    for i in range(4):
        spar = box((0, 0, 6.0), (0.42, 0.3, 12), 0)
        cloth = sheet([(0.3, 0, 2.6), (3.2, 0.25, 2.9), (3.0, 0.1, 11.4), (0.3, 0, 11.6)], [(0, 1, 2, 3)], 0.12)
        bars = [box((1.7, 0.05, z), (2.9, 0.16, 0.2), 0) for z in (2.9, 7.2, 11.4)]
        how = dict(at=hub + (0, 1.2, 0.2), turn=(8, 24 + i * 90, 0))
        m.add(spar.moved(**how), BEAM)
        m.add(cloth.moved(**how), "#f6eedc" if i != 2 else "#e9c9a4", patchy=0.2, seed=i)
        for b in bars:
            m.add(b.moved(**how), BEAM)
    for i, (x, y) in enumerate(((6.4, 3.4), (7.2, 1.2), (-6.9, 2.6))):
        m.add(rough_(ball((x, y, 0.9), (1.0, 1.0, 1.1), 1), 1, 0.12, i), "#e7dcc0", low="#b7a487", sharp=80)
    lump(m, (-5.2, 4.6, 0.8), (1.8, 1.6, 1.4), 2)
    lean(m, 1.0, 23)
    m.tris = 760


def Well(m):
    m.add(rough_(lathe([(0, -0.4), (2.0, -0.4), (2.1, 1.6), (1.9, 2.0), (1.45, 2.0), (1.4, 1.3), (0, 1.3)], sides=10), 1, 0.08), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.85, sharp=60)
    m.add(drum((0, 0, 1.25), 1.42, 0.2, sides=10), "#5fb4d8", patchy=0)
    for x in (-1.7, 1.7):
        m.add(box((x, 0, 3.0), (0.32, 0.32, 3.6), 0.05), BEAM)
    m.add(tube([(-1.7, 0, 3.9), (1.7, 0, 3.9)], 0.2, 5), WOOD)
    m.add(roof(3.4, 2.4, 1.5, 4.7, over=0.45, sag=0.15, thick=0.3, steps=2), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=50)
    m.add(drum((2.6, 0.9, 0), 0.5, 0.9, 0.62, 7), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    lean(m, 0.3, 6)
    m.tris = 230


def Crops(m):
    """A strip of field 8 wide and 16 long, nearly white: tint it"""
    for i in range(4):
        x = -3 + i * 2
        row = tube([(x + 0.3 * math.sin(i + y), y, -0.3 + 0.2 * math.cos(y * 0.7 + i)) for y in np.linspace(-8, 8, 6)], [0.9, 1.25, 1.15, 1.3, 1.2, 0.9], 6)
        row.V[:, 2] = row.V[:, 2] * 1.25 + 0.1
        m.add(rough_(row, 1.5, 0.2, i), "#f4efdc", top="#ffffff", low="#b9b296", sharp=80)
    m.tris = 170


def Jetty(m):
    """A landing stage that runs 14 out to the front; the water stands 1.2 below its boards"""
    rng = np.random.default_rng(3)
    for i in range(7):
        m.add(box((rng.uniform(-0.15, 0.15), 1 + i * 2, 0), (rng.uniform(3.7, 4.4), 1.8, 0.35), 0.05, (0, rng.uniform(-3, 3), rng.uniform(-4, 4))), WOOD, top=WOOD_TOP, low=WOOD_LOW, seed=i)
    for i, y in enumerate((1.5, 7, 12.6)):
        for x in (-1.8, 1.8):
            tall = 1.6 if (i + (x > 0)) % 2 else 0.5
            m.add(drum((x, y, -4.5), 0.36, 4.5 + tall, 0.3, 6, turn=(rng.uniform(-4, 4), rng.uniform(-4, 4), 0)), BEAM, low="#3f5a4a")
    m.add(tube(curve([(1.8, 7, 1.3), (1.9, 9.8, 0.6), (1.8, 12.6, 1.4)], 5), 0.09, 3), "#e8dcc0")
    m.add(drum((-1.0, 11.6, 0.18), 0.6, 1.0, 0.5, 7), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    m.glow(ball((1.8, 1.5, 2.0), 0.4, 1), LAMP)
    m.tris = 240


def Boat(m):
    """A fat little sailing boat with a patched red sail; the water line is at 0"""
    hull = ball((0, 0, 0), (1.5, 3.3, 1.5), 2)
    hull.V[:, 0] *= 1 - 0.45 * np.abs(hull.V[:, 1] / 3.3) ** 2
    hull.V[:, 2] = np.minimum(hull.V[:, 2], 0.55 + 0.5 * (hull.V[:, 1] / 3.3) ** 2)
    inside = hull.V[:, 2] > 0.5
    m.add(hull.moved((0, 0, 0.1)), "#4f7fb8", top="#e9dcc0", low="#2f4f7a", tris=150, sharp=60)
    m.add(box((0, -0.6, 0.75), (2.2, 0.5, 0.16), 0), WOOD)
    m.add(tube([(0, 0.5, 0.3), (0.1, 0.55, 6.4)], 0.13, 4), BEAM)
    m.add(sheet([(0.05, 0.3, 1.6), (0.5, -2.6, 1.9), (0.1, 0.45, 6.1)], [(0, 1, 2)], 0.08), ROOF, top=ROOF_TOP, patchy=0.25)
    m.add(sheet([(0.05, 0.75, 1.9), (0.3, 2.9, 1.0), (0.1, 0.6, 5.2)], [(0, 1, 2)], 0.08), "#f6eedc")
    m.add(sheet([(0.1, 0.5, 6.3), (0.1, -0.5, 6.55), (0.1, 0.5, 6.8)], [(0, 1, 2)], 0.06), "#f0c64c", patchy=0)
    m.tris = 220


def Duck(m):
    """White; tint it yellow and make it small for a duckling. Swims at 0"""
    body = ball((0, 0, 0.55), (0.95, 1.5, 0.85), 2)
    body.V[:, 2] += 0.55 * np.clip(-body.V[:, 1] - 0.6, 0, None) ** 1.5
    m.add(body, "#fbf6ea", low="#cfc6b4", tris=70, sharp=85, patchy=0)
    m.add(tube([(0, 0.9, 0.9), (0, 1.25, 2.3)], [0.42, 0.3], 5), "#fbf6ea", patchy=0, sharp=85)
    m.add(ball((0, 1.4, 2.6), 0.58, 1), "#fbf6ea", patchy=0, sharp=85, tris=40)
    m.add(lathe([(0.2, 0), (0.14, 0.3), (0, 0.5)], (0, 1.85, 2.5), 4, (-90, 0, 0)), "#f08a2c", patchy=0)
    m.shaded = 0.35
    m.tris = 150


def GiantDaisy(m):
    """A daisy for giants, 30 tall, that nods to the front. White petals: tint it"""
    m.add(tube(curve([(0, 0, -1.5), (0.9, -0.6, 9), (-0.4, 0.6, 19), (0.2, 3.2, 27.6)], 8), np.linspace(0.95, 0.55, 8), 6), "#5c9440", low="#3f6f33", top="#8fc04f", sharp=85)
    for i, (z, a, long) in enumerate(((7.5, 200, 7.5), (13, 20, 6.2))):
        leaf = sheet([(0, 0, 0), (1.9, 2.6, 1.9), (0.3, long, 1.2), (-1.9, 2.6, 1.9), (0, 3.2, 0.9)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.2)
        m.add(leaf.moved((0.5 - i, 0, z), (0, 0, a)), "#6aa544", top="#a6cb52", low="#3f6f33", sharp=60)
    head = []
    rng = np.random.default_rng(1)
    for i in range(13):
        droop, long, wide = rng.uniform(-0.2, 1.3), rng.uniform(7.4, 8.8), rng.uniform(1.35, 1.7)
        petal = sheet([(1.6, 0, 0.5), (4.6, wide, 0.9 - droop * 0.2), (long, 0, 0.2 - droop), (4.6, -wide, 0.9 - droop * 0.2), (4.6, 0, 0.55 - droop * 0.2)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.22)
        head.append(paint(petal.moved(turn=(0, 0, i * 360 / 13 + rng.uniform(-5, 5))), "#fffdf6", low="#e6dccb", patchy=0.05, sharp=50))
    heart = rough_(ball((0, 0, 0.9), (2.7, 2.7, 1.5), 2), 0.8, 0.12)
    head.append(lighter(paint(heart, "#f2b632", top="#ffe27a", low="#b9741f", sharp=85), 90))
    m.add(merged(*head).moved((0.2, 3.5, 28.2), (-52, 0, 0)))
    m.reach = 4
    m.tris = 300


def Topiary(m):
    """The proud end of a hedge: a clipped ball with a smaller one on top and a bloom as a knob (white: the hedge's tint goes over it)"""
    m.add(rough_(ball((0, 0, 3.0), (4.4, 4.2, 3.9), 2), 2.2, 0.5, 3), LEAF, tris=150, sharp=88, top=SUNNY, low=DEEP)
    m.add(tube([(0, 0, 6), (0.2, 0, 8.4)], 0.4, 5), "#7b5236")
    m.add(rough_(ball((0.3, 0, 9.6), (2.3, 2.3, 2.1), 1), 1.5, 0.25, 4), LEAF, sharp=88, top=SUNNY, low=DEEP)
    m.add(rough_(ball((0.4, 0, 12.3), (1.0, 1.0, 0.9), 1), 0.5, 0.1), "#ff9ec0", top="#ffd0e0", sharp=85, patchy=0)
    m.tris = 250


def Fence(m):
    """One crooked post at 0 and two rails that run 13 to the front"""
    post = drum((0, 0, -0.8), 0.42, 4.6, 0.3, 5, turn=(4, 7, 0))
    m.add(post, WOOD, top=WOOD_TOP, low=WOOD_LOW)
    for z, sag, r in ((2.9, 0.35, 0.2), (1.6, 0.2, 0.22)):
        m.add(tube([(0.1, 0, z), (0.25, 4.5, z - sag), (-0.1, 9, z - sag * 0.6), (0.1, 13, z + 0.1)], r, 4), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    m.shaded = 0.3
    m.tris = 90


def FencePost(m):
    m.add(drum((0, 0, -0.8), 0.42, 4.5, 0.3, 5, turn=(-5, -4, 0)), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    m.shaded = 0.3
    m.tris = 30


def Signpost(m):
    """The post, with a little roof for the bird that lives on it. Boards: SignBoard"""
    m.add(tube(curve([(0, 0, -1), (0.25, 0.1, 4), (0.1, -0.1, 8), (0.35, 0.15, 10.6)], 6), np.linspace(0.5, 0.36, 6), 6), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    m.add(roof(2.2, 1.6, 0.9, 10.5, over=0.3, sag=0.05, thick=0.22, steps=1).moved((0.35, 0.15, 0)), ROOF, top=ROOF_TOP, low=ROOF_LOW)
    bird = merged(ball((0, 0, 0), (0.42, 0.6, 0.42), 1), ball((0, 0.45, 0.38), 0.3, 1), lathe([(0.1, 0), (0, 0.3)], (0, 0.7, 0.36), 4, (-90, 0, 0)), sheet([(0, -0.4, 0), (0.2, -1.1, 0.3), (-0.2, -1.1, 0.3)], [(0, 1, 2)], 0.06))
    m.add(lighter(paint(bird.moved((0.4, 0.1, 11.9), (0, 0, 40)), "#5f9ad6", top="#bfe0f6", low="#f0a24c", patchy=0, sharp=85), 70))
    stones_ = [rock((0.9, 0.5, 0.3), (1.9, 1.6, 1.3), 1, detail=2), rock((-0.8, 0.7, 0.2), (1.5, 1.4, 1.0), 2, detail=2), rock((-0.2, -1.0, 0.25), (1.7, 1.4, 1.1), 3, detail=2)]
    for s in stones_:
        m.add(s, STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.75, tris=40)
    m.add(sheet([(0, 0, 0), (0.25, 0.9, 0.5), (0, 1.7, 0.25), (-0.25, 0.9, 0.5)], [(0, 1, 2, 3)], 0.05).moved((1.3, -0.6, 0), (0, 0, -120)), "#6aa544")
    m.tris = 330


def SignBoard(m):
    """A board that points to the front, cut to an arrow; the post goes through its tail"""
    side = [(-1.3, -0.7), (3.9, -0.82), (5.3, 0.05), (3.9, 0.85), (-1.3, 0.75), (-0.9, 0.0)]
    board = sheet([(0, y, z) for y, z in side], [(5, 0, 1), (5, 1, 3), (1, 2, 3), (5, 3, 4)], 0.36)
    m.add(board.moved(turn=(0, -4, 3)), "#d9b77c", low="#a67c4e", patchy=0.2, sharp=30)
    m.add(box((0.22, 1.9, 0.02), (0.1, 3.0, 0.18), 0), BEAM)
    m.add(box((-0.22, 1.9, 0.02), (0.1, 3.0, 0.18), 0), BEAM)
    m.shaded = 0.3
    m.tris = 60


def Cart(m):
    """A two-wheeled farm cart, its shaft on the ground to the front, loaded higher than is wise"""
    tray = box((0, 0, 2.5), (4.4, 6.8, 1.7), 0.15)
    tray.V[:, :2] *= (1 + 0.12 * (tray.V[:, 2] - 1.7))[:, None]
    m.add(tray, "#5f9ad6", top="#9cc4ea", low="#3f6fa8", sharp=30)
    for z in (2.1, 2.9):
        m.add(box((0, 0, z), (4.75, 7.1, 0.16), 0), "#3f6fa8")
    for s in (-1, 1):
        m.add(drum((s * 2.45 - 0.25, 0.5, 1.75), 1.75, 0.5, sides=10, turn=(0, 90, 0)).moved((0, 0, 0), (0, s * 5, 0)), WOOD, top=WOOD_TOP, low=WOOD_LOW)
        m.add(ball((s * 2.8, 0.5, 1.75), 0.45, 1), BEAM, tris=30)
        m.add(tube([(s * 1.2, 3.3, 1.9), (s * 0.9, 6.5, 1.0), (s * 0.7, 9.2, 0.15)], 0.2, 4), WOOD, low=WOOD_LOW)
    m.add(tube([(-0.9, 8.4, 0.4), (0.9, 8.4, 0.4)], 0.16, 4), WOOD)
    hay = rough_(ball((0, -0.3, 3.9), (2.2, 3.2, 1.7), 2), 1.2, 0.35, 4)
    m.add(hay, "#ecc85a", top="#fbe592", low="#b88f38", tris=110, sharp=85)
    for i, (x, y, z, r) in enumerate(((-1.0, 2.2, 4.3, 0.95), (0.9, 1.4, 4.9, 0.8), (0.2, -2.6, 5.0, 1.0))):
        m.add(ball((x, y, z), (r, r, r * 0.8), 1), "#f08a2c", top="#ffb35c", low="#b85a1c", tris=44, sharp=85)
        m.add(tube([(x, y, z + r * 0.7), (x + 0.15, y, z + r * 1.1)], 0.1, 3, False), "#5c9440")
    m.add(drum((-2.6, -4.6, 0), 0.9, 0.9, 1.0, 7), "#f08a2c", top="#ffb35c", low="#b85a1c")
    lean(m, 0.3, 5)
    m.tris = 320


def Burrow(m):
    """The rabbits' mound: round doors, a crooked chimney, a carrot bed, and somebody listening at the door"""
    mound = lathe([(8.3, -0.8), (7.6, 0.9), (6.0, 3.0), (3.6, 4.4), (1.4, 4.95), (0, 5.05)], sides=12)
    mound.V[:, 0] *= 1.08
    m.add(rough_(mound, 4, 0.45, 3), "#6fae45", top="#b4d660", low="#4f8a35", sharp=85)
    for i, a in enumerate((90, 215, 330)):
        way = np.array((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        at = way * 6.95 + (0, 0, 1.55)
        ring = ball(at, (1.95, 0.8, 2.0), 1).moved(at * 0, (0, 0, 0))
        ring = ball((0, 0, 0), (1.95, 0.8, 2.0), 1).moved(at, (-18, 0, a - 90))
        hole = ball((0, 0.25, -0.05), (1.5, 0.75, 1.6), 1).moved(at, (-18, 0, a - 90))
        m.add(ring, STONE, top=STONE_TOP, low=STONE_LOW, tris=50, sharp=85)
        m.add(hole, "#33241d", patchy=0, tris=50, sharp=85)
        if i == 0:
            leaf = lathe([(0, 0), (1.5, 0.05), (1.5, 0.3), (0, 0.35)], sides=9).moved((0, 0, 0), (90, 0, 0))
            m.add(leaf.moved(at + (1.9, 1.0, 0), (0, 0, -55)), "#d9523c", top="#f08a6a", low="#8c3329", patchy=0, sharp=40)
            m.add(ball(at + (2.5, 1.5, 0), 0.2, 1), "#f0c64c", patchy=0, tris=20)
            for s in (-0.3, 0.3):
                m.add(tube([at + (s, 0.3, 0.2), at + (s * 1.6, 0.9, 1.3), at + (s * 2.2, 1.0, 2.2)], [0.2, 0.3, 0.1], 4), "#e9ddd0", top="#ffc8d0", patchy=0)
        else:
            side = np.array((-way[1], way[0], 0))
            for k in range(-1, 2):
                p = way * 11.4 + side * k * 1.5
                m.add(lathe([(0, -0.3), (0.5, 0.25), (0.35, 0.55), (0, 0.6)], p, 5), "#f08a2c", patchy=0)
                for t in range(3):
                    m.add(sheet([(0, 0, 0.5), (0.3, 0.2, 1.2), (0, 0.5, 1.9), (-0.3, 0.2, 1.2)], [(0, 1, 2, 3)], 0.05).moved(p, (0, 0, t * 120 + k * 30)), "#6aa544")
            m.add(box(way * 11.4 + (0, 0, -0.1), (5.2, 2.2, 0.5), 0.15, (0, 0, a - 90)), "#8a6a48", top="#a8875c")
    m.add(tube(curve([(-1.6, -1.0, 4.2), (-1.8, -1.1, 6.0), (-1.3, -1.0, 7.2)], 4), 0.42, 5), STONE, low=STONE_LOW)
    m.add(lathe([(0.7, 0), (0.1, 0.7), (0, 0.72)], (-1.3, -1.0, 7.1), 6), ROOF, top=ROOF_TOP)
    m.tris = 420


def basin(circles, cell, floor, rim, colours, wide=3.0, blend=2.5):
    """Flat ground pressed in by round things: a low floor, a raised soft bank, and a skirt that goes into the ground"""
    C = np.asarray(circles, float)
    low, high = (C[:, :2] - C[:, 2:] - wide - cell).min(0), (C[:, :2] + C[:, 2:] + wide + cell).max(0)
    xs, ys = np.arange(low[0], high[0] + cell, cell), np.arange(low[1], high[1] + cell, cell)
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    X = X + (np.arange(len(ys)) % 2) * cell * 0.5
    D = np.stack([np.hypot(X - x, Y - y) - r for x, y, r in C], -1)
    d = -blend * np.log(np.exp(-D / blend).sum(-1))
    t_in = np.clip((d + 2.0) / 2.0, 0, 1)
    t_out = np.clip(d / wide, 0, 1)
    Z = np.where(d < 0, floor + (rim - floor) * t_in**2, rim + (-0.7 - rim) * (3 * t_out**2 - 2 * t_out**3))
    keep = d < wide + cell * 0.9
    index = -np.ones(X.shape, int)
    index[keep] = np.arange(keep.sum())
    T = []
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            q = (index[i, j], index[i + 1, j], index[i + 1, j + 1], index[i, j + 1])
            if min(q) >= 0:
                T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    V = np.stack([X[keep], Y[keep], Z[keep]], -1)
    inner, bank, edge, deep = (linear(c) for c in colours)
    dk = d[keep]
    col = np.where((dk < -6)[:, None], deep, np.where((dk < -1.0)[:, None], inner, np.where((dk < wide * 0.6)[:, None], bank, edge)))
    mix = np.clip((dk + 9) / 6, 0, 1)[:, None]
    col = np.where((dk < -3)[:, None], deep + (inner - deep) * mix, col)
    out = Mesh(V, T, col * (1 + 0.08 * _noise(V, 6, 2))[:, None], np.full(len(V), 80.0))
    return out


def Footprint(m):
    """Where a giant stepped: toes to the front, 26 long"""
    circles = [(0, -5, 4.6), (0.4, 2.5, 5.6), (-0.3, -1, 4.2)] + [((i - 2) * 3.3 + 0.5, 11.6 - abs(i - 1.4) * 1.0, 1.4 if i else 1.9) for i in range(5)]
    m.add(basin(circles, 1.0, 0.12, 0.75, ("#b99f68", "#d8c48a", "#9cc057", "#a08552"), wide=2.2, blend=0.35))
    m.shaded = 0.25
    m.tris = 220


def Pond(m):
    """The footprint that filled with water, 100 long, toes to the front. Painted water at 0.5"""
    circles = [(0, 0, 21), (0, -24, 14), (0, -12, 15)] + [((t - 3) * 9.4, 25 + (3 if t == 1 else 0) - abs(t - 2) * 1.6, 6.4 if t == 1 else 4.6) for t in range(1, 6)]
    m.add(basin(circles, 2.4, 0.5, 1.5, ("#6cc0de", "#ead9a4", "#8fbf52", "#3f8fc4"), wide=5.0, blend=1.6))
    rng = np.random.default_rng(5)
    for i in range(9):
        a = i * 0.7 + rng.uniform(-0.2, 0.2)
        far = 23 if abs(math.sin(a)) < 0.6 else 0
        x, y = (math.cos(a) * 23, math.sin(a) * 23) if far else (math.cos(a) * 16, -24 + math.sin(a) * 16 if math.sin(a) < 0 else 30)
        if far:
            m.add(rock((x, y, 1.5), rng.uniform(2.4, 4.2, 3) * (1, 1, 0.7), i, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.75, tris=36)
    m.shaded = 0.2
    m.tris = 440


def Basket(m):
    m.add(lathe([(0, 0), (1.1, 0), (1.5, 0.8), (1.6, 1.4), (1.35, 1.4), (1.2, 1.0), (0, 1.0)], sides=9), "#d8b878", top="#f0d8a0", low="#9a7848", sharp=60)
    m.add(tube(curve([(-1.45, 0, 1.3), (0, 0, 2.9), (1.45, 0, 1.3)], 6), 0.13, 4), "#b08a58")
    for i, (x, y, z) in enumerate(((0, 0, 1.6), (0.7, 0.4, 1.4), (-0.7, 0.3, 1.45), (0.1, -0.7, 1.4), (-0.3, 0.6, 1.9))):
        m.add(ball((x, y, z), 0.55, 1), "#e8483e", top="#ff8a6a", low="#a82a2a", tris=30, sharp=85, patchy=0)
    m.tris = 150


def Apples(m):
    """Three that rolled away"""
    for i, (x, y, r) in enumerate(((0, 0, 1.2), (2.6, 0.9, 1.0), (1.0, -2.3, 1.1))):
        m.add(ball((x, y, r * 0.85), (r, r, r * 0.92), 1), "#e8483e", top="#ff8a6a", low="#a82a2a", sharp=85, patchy=0, tris=50)
        m.add(tube([(x, y, r * 1.6), (x + 0.2, y + 0.1, r * 2.0)], 0.09, 3, False), BEAM)
        m.add(sheet([(0, 0, 0), (0.3, 0.4, 0.1), (0, 0.9, 0), (-0.3, 0.4, 0.1)], [(0, 1, 2, 3)], 0.05).moved((x + 0.2, y + 0.1, r * 1.95), (0, 0, i * 100)), "#6aa544")
    m.tris = 200


def Bridge(m):
    """Planks in a bow, 40 long to the front and 10 wide, on piles, with a lamp at each corner. Stretch it along its length"""
    rng = np.random.default_rng(2)

    def deck(t):
        return np.array((0, t * 40, 0.6 + math.sin(t * math.pi) * 4))

    for i in range(11):
        a, b = deck(i / 11), deck((i + 1) / 11)
        tilt = math.degrees(math.atan2(b[2] - a[2], b[1] - a[1]))
        m.add(box((a + b) / 2, (rng.uniform(9.6, 10.8), 3.5, 0.6), 0.08, (tilt, 0, rng.uniform(-2.5, 2.5))), "#c9a26a", top="#e3c48c", low="#8a6a44", seed=i, sharp=30)
    for s in (-1, 1):
        m.add(tube([deck(t) + (s * 4.4, 0, -0.7) for t in np.linspace(0, 1, 7)], 0.5, 4), BEAM)
        tops = []
        for i in range(6):
            t = i / 5
            foot = deck(t) + (s * 5, 0, -2 if i in (0, 5) else -9)
            top = deck(t) + (s * 5 + rng.uniform(-0.2, 0.2), rng.uniform(-0.3, 0.3), 3.3 if i not in (0, 5) else 4.6)
            m.add(tube([foot, top], [0.5, 0.38], 5), BEAM, low="#3f5a4a")
            tops.append(top - (0, 0, 0.5 if i not in (0, 5) else 1.8))
            if i in (0, 5):
                m.glow(ball(top + (0, 0, 0.8), 0.85, 1), LAMP)
                m.add(lathe([(1.0, 0), (0.3, 0.5), (0, 0.55)], top + (0, 0, 1.4), 6), ROOF, top=ROOF_TOP)
        m.add(tube(tops, 0.3, 4), WOOD, top=WOOD_TOP)
    m.tris = 430


def WindBell(m):
    """An old giant's staff, 120 long, stuck in the hill and leaning to +X ever since, with the bronze bell the wind rings"""
    def along(d, out=0.0):
        return np.array((math.sin(0.3) * d + out, 0, math.cos(0.3) * d))

    pts = [along(-4), along(20) + (0.8, 0.6, 0), along(50) + (-1, -0.5, 0), along(80) + (0.6, 0.4, 0), along(104), along(116) + (1.5, 0, 1)]
    staff = tube(curve(pts, 12), np.r_[np.linspace(5.6, 3.1, 10), 3.3, 3.0], 9)
    m.add(rough_(staff, 9, 0.9, 1), "#8a5f3c", top="#b98a58", low="#5a3d28", sharp=80, patchy=0.25)
    for i, (d, colour) in enumerate(((30, ROOF), (60, "#f6eedc"), (90, "#e8b84a"))):
        band = lathe([(5.4 - i * 0.75, -1.6), (6.0 - i * 0.75, -1.2), (6.0 - i * 0.75, 1.2), (5.2 - i * 0.75, 1.6)], sides=9)
        m.add(band.moved(along(d), (0, math.degrees(0.3), 0)), colour, patchy=0.1, sharp=50)
    tip = along(118) + (1.5, 0, 1)
    hook = tip + (27, 0, -3)
    crook = tube(curve([tip - (2, 0, 6), tip + (4, 0, 7), tip + (17, 0, 9), hook + (0.5, 0, 1.5), hook + (-3.5, 0, -4), hook + (-8, 0, -1)], 12), np.linspace(3.1, 1.3, 12), 8)
    m.add(rough_(crook, 6, 0.5, 2), "#8a5f3c", top="#b98a58", low="#6b4630", sharp=80)
    top = hook[2] - 10
    m.add(tube([hook + (0.5, 0, 0.5), (hook[0], 0, top)], 0.5, 4), "#e8dcc0")
    bell = lathe([(0, top + 2.6), (1.6, top + 2.4), (2.2, top + 0.6), (4.6, top - 0.6), (6.6, top - 4), (7.5, top - 11), (9.4, top - 17.5), (12.6, top - 22.5), (12.9, top - 24), (11.2, top - 24.2), (8.5, top - 19), (0, top - 17)], (hook[0], 0, 0), 14)
    bell.V[:, 0] += 0.05 * (bell.V[:, 2] - top)
    m.add(bell, "#dba63e", top="#f6d77a", low="#5fa58f", sharp=70, patchy=0.2)
    sail = np.array((hook[0] - 1.2, 0, top - 41))
    m.add(tube([(hook[0], 0, top - 17), sail + (0, 0, 8)], 0.4, 4), "#e8dcc0")
    m.add(ball((hook[0] - 0.3, 0, top - 25.5), 2.2, 1), "#8f6a2c", top="#dba63e", tris=40, sharp=85)
    cloth = sheet([(0, -7.5, 8.5), (0.8, 0, 8.2), (0, 7.5, 8.5), (0.6, 6.6, 0), (-0.6, 7.0, -8.5), (0.2, 0, -5.5), (-0.6, -7.0, -8.5), (0.6, -6.6, 0)], [(0, 1, 7), (1, 2, 3), (1, 3, 7), (7, 3, 5), (3, 4, 5), (7, 5, 6)], 0.5)
    m.add(cloth.moved(sail, (0, 0, 28)), ROOF, top=ROOF_TOP, low=ROOF_LOW, patchy=0.2)
    m.add(box(sail + (0, 0, 2.5), (1.1, 15.4, 3.6), 0, (0, 0, 28)), "#f6eedc")
    rest = along(56)
    for s in (-1, 1):
        foot = np.array((46, s * 24, -6))
        m.add(tube(curve([foot, (foot + rest) / 2 + (0, s * 1.5, -2), rest], 5), [1.5, 1.3, 1.2, 1.1, 1.0], 6), WOOD, top=WOOD_TOP, low=WOOD_LOW)
        m.add(rock(foot * (1, 1, 0) + (1, 0, 1.2), (8, 7, 5), 4 + s, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.7, tris=60)
    m.add(tube([rest + (-1.5, -3.5, 0), rest + (-1.5, 3.5, 0)], 1.0, 5), WOOD_LOW)
    peg, high = np.array((-62.0, 0, -1)), along(96)
    line = [peg + (high - peg) * t - (0, 0, 9 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 9)]
    m.add(tube(line, 0.3, 3), "#e8dcc0")
    for i, p in enumerate(line[1:-1]):
        flag = sheet([(-1.9, 0, 0), (1.9, 0, 0), (0.3, 0.4, -5.2)], [(0, 1, 2)], 0.2)
        m.add(flag.moved(p, (0, 0, 14 * (-1) ** i)), ("#ff9ec0", "#f6eedc", "#f0c64c", "#8fc8f0", ROOF, "#b79cf0", "#f6eedc")[i], patchy=0)
    m.add(rock(peg * (1, 1, 0) + (0, 0, 0.8), (5, 4.4, 3.6), 9, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, tris=50)
    for i in range(7):
        a = i * 0.9 + 0.3
        size = 5.0 + (i % 3) * 1.6
        m.add(rock((math.cos(a) * 10.5 + 0.5, math.sin(a) * 10.5, size * 0.22), (size * 1.2, size, size * 0.8), 20 + i, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.7, tris=56)
    keeper = Model("keeper")
    CottageRound(keeper)
    turned(keeper, (30, -3, -0.6), -80, 0.85)
    for p in keeper.parts:
        m.add(p)
    m.lights += keeper.lights
    m.reach = 14
    m.tris = 880


# ---- the deeds of the meadow


def Drum(m):
    """A drum 24 in radius sunk into the ground, its rim at 0.6: red staves, a brass hoop, white lacing. The skin is DrumSkin"""
    shell = lathe([(20.9, 0.9), (22.0, 1.5), (23.6, 1.5), (24.3, 0.7), (23.9, 0.1), (24.6, -0.4), (24.2, -3)], sides=24)
    red = paint(shell, "#e04c3c", top="#ff8a62", low="#a8332c", sharp=50, patchy=0.08)
    red.C[np.hypot(shell.V[:, 0], shell.V[:, 1]) < 22.2] = linear("#ffd257")
    m.add(red)
    for i in range(8):
        a = i * math.pi / 4 + 0.13
        at = np.array((math.cos(a), math.sin(a), 0))
        m.add(ball(at * 22.8 + (0, 0, 1.7), (1.5, 1.5, 0.95), 1), "#f6b52e", top="#ffe58a", low="#c47f22", patchy=0, tris=20, sharp=85)
    m.shaded = 0.25
    m.tris = 340


def DrumSkin(m):
    """The skin inside the rim, 21.2 in radius, a little hollow where giants land. Nearly white: the game gives it its colour"""
    skin = lathe([(21.2, 1.08), (12, 1.06), (8, 1.0), (0, 0.98)], sides=20)
    done = paint(skin, "#ffffff", patchy=0.03, sharp=80)
    r = np.hypot(skin.V[:, 0], skin.V[:, 1])
    done.C[r < 9] = linear("#efe0c4")  # worn by feet
    m.add(done)
    m.shaded = 0.0
    m.tris = 170


def MossCushion(m):
    """To sit on: a fat round cushion of moss, 20 in radius and 0.9 high, piped with cream and buttoned"""
    pad = lathe([(20.4, -1.5), (20.6, 0.1), (19.2, 0.75), (13, 1.05), (6, 0.95), (0, 0.6)], sides=20)
    a = np.arctan2(pad.V[:, 1], pad.V[:, 0])
    r = np.hypot(pad.V[:, 0], pad.V[:, 1])
    pad.V[:, 2] -= 0.35 * (np.cos(a * 10) > 0.5) * (r > 4) * (r < 19.5)  # pulled in along the seams
    skin = paint(pad, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=80, patchy=0.15)
    skin.C[(np.cos(a * 10) > 0.5) & (r > 4) & (r < 19.5)] *= 0.86
    m.add(skin)
    rim = [(20.6 * math.cos(t), 20.6 * math.sin(t), 0.15) for t in np.linspace(0, 2 * math.pi, 15)]
    m.add(tube(rim, 0.5, 3, False), "#fff2cf", patchy=0, sharp=80)
    m.add(lathe([(1.7, 0.5), (1.5, 1.05), (0, 1.3)], sides=8), "#ff9d8a", top="#ffd0c0", patchy=0)
    m.shaded = 0.2
    m.tris = 250


def WashPole(m):
    """A pole with a forked top for the line, 11 high; a small bird house for a head"""
    m.add(tube(curve([(0, 0, -1), (0.35, 0.1, 4), (-0.1, 0, 10.2)], 4), [0.75, 0.6, 0.55, 0.5], 5), WOOD, top=WOOD_TOP, low=WOOD_LOW)
    m.add(box((0, 0, 9.8), (0.5, 2.6, 0.45), 0), WOOD, top=WOOD_TOP)
    hat = lathe([(0, 10.2), (1.15, 10.0), (0.45, 11.3), (0, 12.2)], sides=7)
    m.add(bent(hat, 0.3, 12), ROOF, top=ROOF_TOP, low=ROOF_LOW, patchy=0)
    m.tris = 74


def WashLine(m):
    """A line that hangs through, 10 long to the front, with the pegs still on it"""
    m.add(tube([(0, y, -0.9 * math.sin(math.pi * y / 10)) for y in np.linspace(0, 10, 6)], 0.14, 3, False), "#fff2cf", patchy=0)
    for i, y in enumerate((1.8, 5.2, 8.6)):
        m.add(box((0, y, -0.9 * math.sin(math.pi * y / 10) + 0.05), (0.32, 0.16, 0.75), 0, (0, 0, i * 9)), "#f2b24a", patchy=0)
    m.shaded = 0
    m.tris = 90


def garment(m, side, faces, belly=0.35):
    """A cloth that hangs from 0 down in the plane of X, blown out a little to the front"""
    P = [(x, belly * math.sin(-z * 0.9 + x * 0.6) * min(1, -z / 2), z) for x, z in side]
    m.add(sheet(P, faces, 0.16), "#ffffff", low="#d9d6cf", patchy=0.03, sharp=50)
    m.shaded = 0.15


def Shirt(m):
    """White, to be tinted: hung up by its hem's friends the shoulders, arms down. 4 wide"""
    garment(m, [(-0.6, 0), (0, -0.45), (0.6, 0), (1.2, -0.1), (2.3, -1.9), (1.6, -2.4), (1.05, -1.5), (1.25, -4.2), (0, -4.0), (-1.25, -4.3), (-1.05, -1.5), (-1.6, -2.4), (-2.3, -1.9), (-1.2, -0.1)],
            [(1, 2, 3, 6), (3, 4, 5, 6), (1, 6, 7, 8), (1, 8, 9, 10), (1, 10, 13, 0), (13, 10, 11, 12)])
    m.tris = 70


def Sock(m):
    """A giant's sock with a darker heel and toe"""
    garment(m, [(-0.75, 0), (0.75, 0), (0.7, -1.1), (0.7, -2.6), (2.2, -3.6), (2.0, -4.6), (0.9, -4.75), (-0.6, -4.2), (-0.8, -2.9), (-0.75, -1.1)], [(0, 9, 2, 1), (9, 8, 3, 2), (8, 7, 3), (7, 6, 3), (6, 5, 4, 3)])
    sock = m.parts[0]
    z, x = sock.V[:, 2], sock.V[:, 0]
    sock.C[(x > 1.9) | ((x < -0.5) & (z < -2.8)) | (z > -0.1)] = linear("#ff9a86")
    m.tris = 50


def Towel(m):
    """A long cloth with fringed ends and a stripe"""
    P = []
    for z in (0, -0.7, -1.5, -3.3, -4.6):
        P += [(-1.4, z), (0, z - 0.15), (1.4, z)]
    F = [(3 * j + i, 3 * j + i + 3, 3 * j + i + 4, 3 * j + i + 1) for j in range(4) for i in range(2)]
    garment(m, P, F, 0.5)
    z = m.parts[0].V[:, 2]
    m.parts[0].C[(z < -0.6) & (z > -1.8)] *= np.array((1.0, 0.62, 0.55))
    m.tris = 50


def PinPole(m):
    """What a pinwheel turns on: a bent pole whose brass button sits at 25 high, 2.6 to the front, with two leaves at its foot"""
    m.add(tube(curve([(0, 0, -1.5), (0.7, 0, 8), (-0.5, 0, 17), (0, 0, 25.4)], 6), np.linspace(1.15, 0.7, 6), 6), "#f8ecd0", top="#fffaf0", low="#c9a874", patchy=0.06, sharp=70)
    m.add(tube([(0, -0.8, 25), (0, 2.6, 25)], 0.42, 5), "#d89a34", patchy=0)
    m.add(ball((0, 2.7, 25), (1.7, 0.9, 1.7), 1), "#ffc93c", top="#fff0a8", low="#e09a28", patchy=0, sharp=85, tris=40)
    for i, (a, long) in enumerate(((30, 6.5), (205, 5.2))):
        leaf = sheet([(0, 0, 0), (1.3, long * 0.45, 2.2), (0, long, 1.6), (-1.3, long * 0.45, 2.2), (0, long * 0.5, 1.5)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.2)
        m.add(leaf.moved((0, 0, -0.3), (0, 0, a)), LEAF, top=LEAF_TOP, low=LEAF_LOW, sharp=60, patchy=0)
    m.shaded = 0.25
    m.tris = 122


def Pinwheel(m):
    """Folded from one sheet: four sails that curl to the pin, 21 across, about 0, 0, 0. White and pale: tint it"""
    pin, R = np.array((0.0, 1.7, 0.0)), 11.0
    for k in range(4):
        P, F = [], []
        S, U = np.linspace(0.06, 1, 4), np.linspace(0, 1, 5)
        a, b = np.array((0.0, 0, R)), np.array((R * 0.98, 0, 0.0))  # the flat edge runs to a, the corner b is folded in
        for s in S:
            c = b * (0.3 + 1.05 * s) + a * (0.3 + 0.75 * s) + (0, 2.6 * (0.4 + 0.6 * s), 0)
            for u in U:
                P.append((1 - u) ** 2 * a * s + 2 * u * (1 - u) * c + u**2 * (pin + (0, 0.12 * s, 0)))
        for i in range(3):
            for j in range(4):
                n = i * 5 + j
                F.append((n, n + 5, n + 6, n + 1))
        P = np.array(P)
        T = [t for f in F for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))]
        sail = Mesh(np.r_[P, P - (0, 0.18, 0)], np.r_[np.array(T), np.array(T)[:, ::-1] + len(P)])
        sail = paint(sail, "#ffffff" if k % 2 == 0 else "#ffe9b8", patchy=0, sharp=70)
        u = np.tile(np.tile(U, 4), 2)
        sail.C *= (1 - 0.22 * u**1.5)[:, None]
        sail.C[len(P) :] *= 0.8
        m.add(sail.moved(turn=(0, k * 90, 0)))
    m.shaded = 0.2
    m.tris = 200


def Pennant(m):
    """Goes up when a deed is done: a pole 14 high with a swallow-tailed flag to +X. White cloth, to be tinted"""
    m.add(tube([(0, 0, -0.5), (0, 0, 14)], [0.32, 0.22], 4), "#fff4d8", patchy=0)
    m.add(ball((0, 0, 14.2), 0.6, 1), "#ffd95a", patchy=0, tris=20)
    flag = sheet([(0.1, 0, 13.5), (3.2, 0.6, 13.0), (6.2, -0.5, 13.3), (4.8, 0, 11.6), (6.0, -0.4, 9.9), (3.0, 0.6, 9.7), (0.1, 0, 9.4)], [(0, 6, 5, 1), (1, 5, 3), (1, 3, 2), (3, 5, 4)], 0.16)
    m.add(flag, "#ffffff", low="#ececec", patchy=0)
    m.shaded = 0
    m.tris = 70


def BellPost(m):
    """A tree trunk 40 high that waits for its beam in the fork on top; stones wedge its foot, a rope is wound round it"""
    m.add(tube(curve([(0, 0, -3), (0.9, 0.3, 11), (-0.5, -0.3, 25), (0, 0, 37)], 6), [2.9, 2.45, 2.3, 2.2, 2.1, 2.3], 7), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=60)
    for s in (-1, 1):
        m.add(tube([(0, s * 0.8, 35.5), (0, s * 2.7, 38.4), (0, s * 3.0, 41.6)], [1.5, 1.2, 0.85], 5), WOOD, top=WOOD_TOP, sharp=60)
    for i, z in enumerate((29.6, 30.9)):
        m.add(lathe([(2.2, -0.6), (2.85, 0), (2.2, 0.6)], (-0.4, -0.2, z), 7, (0, 7 * (-1) ** i, 0)), "#fff2cf", patchy=0)
    for i in range(4):
        a = i * math.pi / 2 + 0.5
        m.add(rock((3.1 * math.cos(a), 3.1 * math.sin(a), 1.0), (4.2, 3.6, 3.6 + (i % 2) * 1.4), 40 + i, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS_TOP, mossy=0.7, tris=28)
    m.tris = 210


def ShiftBell(m):
    """The beam, 46 long along X, and the miners' bell on it: about the middle of the beam"""
    m.add(tube(curve([(-23, 0, 0), (-8, 0.3, 0.5), (8, -0.2, 0.4), (23, 0, 0)], 6), [1.9, 2.1, 2.0, 2.05, 2.0, 1.8], 7), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=60)
    for x in (-19, 19, -1.6, 1.6):
        m.add(lathe([(2.0, -0.7), (2.6, 0), (2.0, 0.7)], (x, 0, 0.2), 6, (0, 90, 0)), "#fff2cf", patchy=0)
    m.add(tube([(0, 0, -1.5), (0, 0, -5)], 0.55, 5), "#fff2cf", patchy=0)
    bell = lathe([(0, -4.4), (1.6, -4.6), (3.4, -5.8), (4.3, -8.4), (4.8, -12), (6.0, -14.4), (7.4, -15.8), (7.3, -16.7), (6.0, -16.4), (0, -13)], sides=14)
    gold = paint(bell, "#efb23c", top="#ffe48c", low="#b9752a", sharp=60, patchy=0.05)
    gold.C[np.abs(bell.V[:, 2] + 12) < 0.3] = linear("#fff0b0")
    m.add(gold)
    m.glow(ball((0, 0, -17.0), 1.6, 1), LAMP)
    m.tris = 210


def Sundial(m):
    """A dial for a golem to stand on: 23 in radius, 0.45 high, pale fitted slabs round a brass sun"""
    disc = lathe([(23.4, -2), (23.2, 0.1), (22.4, 0.45), (0, 0.5)], sides=24)
    m.add(paint(disc, ROCK, low=STONE_LOW, sharp=40, patchy=0.05))
    for i in range(12):
        a0, a1 = (i + 0.04) * math.pi / 6 + math.pi / 12, (i + 0.96) * math.pi / 6 + math.pi / 12
        am = (a0 + a1) / 2
        rim = [(8.2, a0), (21.7, a0), (22.3, am), (21.7, a1), (8.2, a1)]
        V = [(r * math.cos(a), r * math.sin(a), 0.85 + 0.12 * math.sin(i * 2.7)) for r, a in rim] + [((r + (0.25 if 0 < k < 4 else -0.25)) * math.cos(a), (r + (0.25 if 0 < k < 4 else -0.25)) * math.sin(a), 0.4) for k, (r, a) in enumerate(rim)]
        T = [(0, 1, 2), (0, 2, 4), (4, 2, 3)] + [t for k in range(5) for t in ((k, k + 5, (k + 1) % 5 + 5), (k, (k + 1) % 5 + 5, (k + 1) % 5))]
        slab = paint(Mesh(V, T), "#f3dfb8" if i % 2 else "#e6cb98", sharp=30, patchy=0)
        slab.C *= 1 - 0.05 * (i % 3 == 0)
        m.add(slab)
        out = np.array((math.cos(am), math.sin(am), 0))  # the hour's mark, long at the quarters
        big = i % 3 == 2
        far, wide = 14.5 if big else 17.5, 0.75 if big else 0.5
        mark = Mesh([(far, 0, 1.15), (20.6, -wide, 1.15), (20.6, wide, 1.15)], [(0, 1, 2)])
        m.add(mark.moved(turn=(0, 0, math.degrees(am))), "#e8a030", patchy=0)
    m.add(lathe([(5.2, 0.4), (4.9, 1.15), (0, 1.35)], sides=12), "#ffc93c", top="#ffe48c", patchy=0, sharp=60)
    for i in range(12):
        a, r = i * math.pi / 6, 7.6 if i % 2 else 6.9
        ray = [(4.7 * math.cos(a - 0.2), 4.7 * math.sin(a - 0.2), 0.95), (r * math.cos(a), r * math.sin(a), 0.7), (4.7 * math.cos(a + 0.2), 4.7 * math.sin(a + 0.2), 0.95)]
        m.add(Mesh(ray, [(0, 1, 2)]), "#f0a830", patchy=0)
    m.shaded = 0.2
    m.tris = 560


def HourStone(m):
    """One of the twelve, 2.2 wide and 3 high, nearly white: it lights up in its own colour"""
    m.add(bent(chisel((0, 0, 1.2), (2.4, 1.7, 3.8), 9, 11, 3), 0.3, 3), "#e6dac2", top="#fff6e2", low="#b3a489", sharp=26, tris=50)
    m.tris = 50
