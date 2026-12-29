"""The Waking Meadow: cottages with red roofs, the mill, and what stands at the deeds of the meadow."""
# set: WorldHome
from model import *

ROUGH = ["PathStone", "WheatField", "YoungWheat"]  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
import downs

WALL, WALL_LOW = "#f0dab0", "#ac956c"
ROOF, ROOF_TOP, ROOF_LOW = "#84523f", "#9e745a", "#593628"
TILES = (ROOF, "#744737", "#8f5e49")  # rows of clay that weathered each in its own way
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


def tiled(m, w, d, h, z, over=0.8, sag=0.3, rows=(3, 4), turn=0, at=(0, 0, 0), thick=0.3):
    """A roof() of clay tiles: every row lies on the one below it, its lower edge a dark line"""
    long, half = d + 2 * over, w / 2 + over
    line = [(half, -0.35, 0), (w * 0.27, h * 0.4, 0.5), (0, h, 1)]
    ys = (-long / 2, 0, long / 2)

    def at_(x, up, share):
        return [(x, y, z + up + (0.15 if y else -sag) * share) for y in ys]

    k = 0
    for (x0, z0, s0), (x1, z1, s1), n in zip(line, line[1:], rows):
        for i in range(n):
            a, b = i / n, (i + 1) / n
            mix = lambda t, lift: at_(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t + lift, s0 + (s1 - s0) * t)
            foot, low, high = mix(a, -0.02 if k else -thick), mix(a, 0.17), mix(b, 0)
            for s in (-1, 1):
                P = [(s * x, y, zz) for row in (foot, low, high) for x, y, zz in row]
                lip = [(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4)]
                top = [(q[0] + 3, q[1] + 3, q[2] + 3) for q in lip]
                flip = (lambda T: T) if s > 0 else (lambda T: [t[::-1] for t in T])
                m.add(Mesh(P, flip(top)).moved(at, (0, 0, turn)), TILES[(k * 2 + (s > 0)) % 3], top=ROOF_TOP, patchy=0.2, seed=k, sharp=20)
                m.add(Mesh(P[:6], flip(lip)).moved(at, (0, 0, turn)), ROOF_LOW, patchy=0.1, sharp=20)
            k += 1
    # The two ends, and the ridge tiles over it all
    for y in (-long / 2, long / 2):
        side = [(x, zz + 0.12, sh) for x, zz, sh in line] + [(-x, zz + 0.12, sh) for x, zz, sh in line[-2::-1]]
        P = [(x, y, z + up + 0.15 * sh) for x, up, sh in side] + [(x, y, z + up - thick - 0.15 + 0.15 * sh) for x, up, sh in side]
        T = []
        for i in range(4):
            q = (i, i + 1, i + 6, i + 5)
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])] if y > 0 else [(q[2], q[1], q[0]), (q[3], q[2], q[0])]
        m.add(Mesh(P, T).moved(at, (0, 0, turn)), BEAM, sharp=20)
    ridge = tube([(0, y, z + h + (0.2 if y else 0.05 - sag)) for y in ys], 0.24, 4, False)
    m.add(ridge.moved(at, (0, 0, turn)), "#b0704f", patchy=0.15)


def gable(w, d, h, z):
    """What fills the wall under a roof()"""
    side = [(-w / 2, 0), (-w * 0.27, h * 0.4 - 0.25), (0, h - 0.4), (w * 0.27, h * 0.4 - 0.25), (w / 2, 0)]
    V = [(x, y, z + up) for y in (-d / 2, d / 2) for x, up in side]
    T = [(0, 1, 4), (1, 3, 4), (1, 2, 3), (9, 6, 5), (9, 8, 6), (8, 7, 6)]
    return Mesh(V, T)


def window(m, at, turn=0, w=0.9, h=1.2, shutters="#5d7a70"):
    """A lit pane with shutters, on a wall that looks along +Y before it is turned"""
    at = np.asarray(at, float)
    r = rotation(0, 0, turn)
    m.glow(box(at, (w, 0.16, h), 0, (0, 0, turn)), LAMP)
    if shutters:
        for s in (-1, 1):
            m.add(box(at + r @ (s * (w * 0.5 + 0.28), 0.02, 0), (0.45, 0.14, h + 0.15), 0, (0, 0, turn)), shutters, patchy=0)
    m.add(box(at + r @ (0, 0.04, -h / 2 - 0.12), (w + 0.5, 0.3, 0.2), 0, (0, 0, turn)), BEAM)


def door(m, at, turn=0, colour="#5d7a70", w=1.3, h=2.3):
    at = np.asarray(at, float)
    r = rotation(0, 0, turn)
    m.add(box(at + r @ (0, 0.03, h / 2), (w, 0.2, h), 0, (0, 0, turn)), colour, low=BEAM, patchy=0.05, sharp=30)
    m.add(box(at + r @ (0, 0.06, h + 0.1), (w + 0.6, 0.26, 0.3), 0, (0, 0, turn)), BEAM, sharp=30)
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
    tiled(m, w, d, r, h)
    beams(m, w, d / 2 + 0.04, h)
    for s in (-1, 1):
        for y in (-d / 2 + 0.2, 1.2 * s):
            m.add(box((s * (w / 2 + 0.05), y, 2.2), (0.2, 0.32, 2.7), 0), BEAM)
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
    m.add(upper, "#f2dfb8", low=WALL_LOW, sharp=30)
    m.add(box((0, 0.3, h + 0.05), (w + 1.1, d + 1.1, 0.35), 0), BEAM)
    top, r = h + 3.0, 5.6
    m.add(gable(w + 0.9, d + 0.9, r, top).moved((0, 0.3, 0)), "#f2dfb8", sharp=30)
    tiled(m, w + 0.9, d + 0.9, r, top, over=0.7, sag=0.5, at=(0, 0.3, 0))
    for x in (-w / 2 - 0.3, w / 2 + 0.3):
        m.add(box((x, d / 2 + 0.78, h + 1.5), (0.3, 0.2, 3.0), 0), BEAM)
    for x in (-w / 2 - 0.3, w / 2 + 0.3):  # the back
        m.add(box((x, -d / 2 - 0.17, h + 1.5), (0.3, 0.2, 3.0), 0), BEAM)
    m.add(box((0, -d / 2 - 0.17, top - 0.1), (w + 0.9, 0.2, 0.32), 0), BEAM)
    m.add(box((0.2, d / 2 + 0.78, h + 1.5), (0.26, 0.18, 4.6), 0, (0, 50, 0)), BEAM)
    m.add(box((-0.2, d / 2 + 0.78, h + 1.5), (0.26, 0.18, 4.6), 0, (0, -50, 0)), BEAM)
    door(m, (0, d / 2, 0.5), colour="#8a4c3a")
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
    tiled(m, w, d, r, h, sag=0.55)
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
    """The oldest kind of house: a round wall and a plain cone of thatch that comes far down"""
    wall = lathe([(0, -0.3), (3.5, -0.3), (3.4, 1.0), (3.25, 4.2), (0, 4.2)], sides=11)
    m.add(rough_(wall, 3, 0.12, 2), WALL, low=WALL_LOW, sharp=60)
    m.add(lathe([(3.75, -0.3), (3.75, 0.8), (3.4, 1.15), (0, 1.15)], sides=11), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.8)
    thatch = lathe([(0, 4.1), (3.5, 3.9), (4.55, 3.15), (4.7, 3.55), (3.2, 5.6), (1.5, 8.2), (0.45, 9.8), (0, 10.0)], sides=14)
    m.add(rough_(thatch, 1.2, 0.12, 4), "#c39a52", top="#dcb96c", low="#8c6a36", sharp=50, patchy=0.25)
    m.add(lathe([(0.95, 8.75), (1.2, 8.8), (0.62, 10.0), (0.2, 10.35), (0, 10.35)], sides=9), "#a57c3e", top="#c79c54", low="#7d5c2e", sharp=60)  # the bound tip
    for z, r in ((5.9, 3.12), (7.5, 2.06)):  # ropes that hold it down
        m.add(tube([(r * math.cos(a), r * math.sin(a), z) for a in np.linspace(0, math.tau, 13)], 0.09, 3, False), "#7d5c2e", patchy=0)
    door(m, (0, 3.25, 0.5), colour="#7d5a3c")
    window(m, (2.3, 2.3, 2.3), -45, w=0.8, h=1.0, shutters=None)
    window(m, (-2.3, 2.3, 2.3), 45, w=0.8, h=1.0, shutters=None)
    lump(m, (3.6, 1.4, 0.6), (1.2, 1.2, 1.0), 9)
    lump(m, (-3.7, 1.2, 0.5), (1.0, 1.0, 0.9), 10)
    m.tris = 480


def Mill(m):
    """The windmill without its sails: a fat leaning tower of pale stone under a red cap. MillSails turn at 0.58, 6.2, 16.6"""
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
    for i, (x, y) in enumerate(((6.4, 3.4), (7.2, 1.2), (-6.9, 2.6))):
        m.add(rough_(ball((x, y, 0.9), (1.0, 1.0, 1.1), 1), 1, 0.12, i), "#e7dcc0", low="#b7a487", sharp=80)
    lump(m, (-5.2, 4.6, 0.8), (1.8, 1.6, 1.4), 2)
    lean(m, 1.0, 23)
    m.tris = 600


def MillSails(m):
    """Four sails 24 across about 0, 0, 0, their axle to the front; all alike, so that a quarter turn looks like none"""
    m.add(ball((0, 0.1, 0), 0.95, 1), WOOD, top=WOOD_TOP, patchy=0)
    for i in range(4):
        spar = box((0, 0, 6.0), (0.42, 0.3, 12), 0)
        cloth = sheet([(0.3, 0, 2.6), (3.2, 0.25, 2.9), (3.0, 0.1, 11.4), (0.3, 0, 11.6)], [(0, 1, 2, 3)], 0.12)
        m.add(spar.moved(turn=(0, i * 90, 0)), BEAM, patchy=0)
        m.add(cloth.moved(turn=(0, i * 90, 0)), "#f6eedc", patchy=0)
        for z in (2.9, 7.2, 11.4):
            m.add(box((1.7, 0.05, z), (2.9, 0.16, 0.2), 0).moved(turn=(0, i * 90, 0)), BEAM, patchy=0)
    m.shaded = 0.15
    m.tris = 220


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
    """A strip of turned earth 8 wide and 16 long, four uneven ridges with torn ends, nearly white: tint it"""
    rng = np.random.default_rng(5)
    V, w, n = [], 9, 8
    for j in range(n):
        for i in range(w):
            edge = i in (0, w - 1) or j in (0, n - 1)
            x = -4 + i + rng.uniform(-0.18, 0.18) + 0.25 * math.sin(j * 1.1)
            y = (-8 + 16 * j / (n - 1)) * (1 if 0 < j < n - 1 else rng.uniform(0.88, 1.03)) + rng.uniform(-0.3, 0.3)
            V.append((x, y, -0.6 if edge else rng.uniform(0.75, 1.3) if i % 2 else rng.uniform(0.0, 0.3)))
    T = [t for j in range(n - 1) for i in range(w - 1) for t in ((j * w + i, j * w + i + 1, (j + 1) * w + i + 1), (j * w + i, (j + 1) * w + i + 1, (j + 1) * w + i))]
    m.add(Mesh(V, T), "#efe8da", top="#ffffff", low="#aca38e", sharp=55, patchy=0.35)
    m.tris = 170


def WheatField(m):
    """24 by 12 of ripe wheat, the same as on the Downs, here so that their set needn't be loaded"""
    downs.GrainField(m)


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
    m.add(hay, "#bd9f56", top="#d0b775", low="#8d7238", tris=110, sharp=85)
    for i, (x, y, z, r) in enumerate(((-1.0, 2.2, 4.3, 0.95), (0.9, 1.4, 4.9, 0.8), (0.2, -2.6, 5.0, 1.0))):
        m.add(ball((x, y, z), (r, r, r * 0.8), 1), "#f08a2c", top="#ffb35c", low="#b85a1c", tris=44, sharp=85)
        m.add(tube([(x, y, z + r * 0.7), (x + 0.15, y, z + r * 1.1)], 0.1, 3, False), "#5c9440")
    m.add(drum((-2.6, -4.6, 0), 0.9, 0.9, 1.0, 7), "#f08a2c", top="#ffb35c", low="#b85a1c")
    lean(m, 0.3, 5)
    m.tris = 320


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


def Basket(m):
    m.add(lathe([(0, 0), (1.1, 0), (1.5, 0.8), (1.6, 1.4), (1.35, 1.4), (1.2, 1.0), (0, 1.0)], sides=9), "#d8b878", top="#f0d8a0", low="#9a7848", sharp=60)
    m.add(tube(curve([(-1.45, 0, 1.3), (0, 0, 2.9), (1.45, 0, 1.3)], 6), 0.13, 4), "#b08a58")
    for i, (x, y, z) in enumerate(((0, 0, 1.6), (0.7, 0.4, 1.4), (-0.7, 0.3, 1.45), (0.1, -0.7, 1.4), (-0.3, 0.6, 1.9))):
        m.add(ball((x, y, z), 0.55, 1), "#e8483e", top="#ff8a6a", low="#a82a2a", tris=30, sharp=85, patchy=0)
    m.tris = 150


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


# ---- the deeds of the meadow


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


# ---- what stands at the deeds of the meadow (World/Deeds/Home)


FOOT = [(0, -17, 9.5), (0.8, 3.5, 11.5), (-0.6, -6, 8.6)] + [((i - 2) * 7.4 + 1, 23.4 - abs(i - 1.4) * 2.0, 2.7 if i else 3.8) for i in range(5)]


def DrySpring(m):
    """A giant's footprint 54 long, toes to the front, its bed dry and cracked. SpringWater rises in it"""
    m.add(basin(FOOT, 1.35, 0.15, 1.5, ("#c4ab7c", "#6c803c", "#5a7034", "#ab9064"), wide=4.5, blend=0.35))
    rng = np.random.default_rng(4)

    def crack(x, y, way, long, wide):
        """A dark tapering line on the bed that wanders and forks"""
        P = [(x, y)]
        for _ in range(4):
            way += rng.uniform(-0.6, 0.6)
            P.append((P[-1][0] + math.cos(way) * long / 4, P[-1][1] + math.sin(way) * long / 4))
        P = [p for p in P if min(math.hypot(p[0] - cx, p[1] - cy) - r for cx, cy, r in FOOT[:3]) < -2.2]
        if len(P) < 3:
            return
        V, n = [], len(P)
        for i, (px, py) in enumerate(P):
            w = wide * (1 - i / (n - 1)) + 0.05
            V += [(px - math.sin(way) * w, py + math.cos(way) * w, 0.27), (px + math.sin(way) * w, py - math.cos(way) * w, 0.27)]
        m.add(Mesh(V, [t for i in range(n - 1) for t in ((2 * i, 2 * i + 1, 2 * i + 3), (2 * i, 2 * i + 3, 2 * i + 2))]), "#6f5a3c", patchy=0)
        if long > 7:
            crack(*P[2], way + rng.choice((-1.1, 1.1)), long * 0.55, wide * 0.7)

    for i in range(19):
        a = i * 2.39996
        cx, cy = ((0.8, 3.5), (0, -17), (0.4, -6))[i % 3]
        r = (1.5, 5.0)[i % 4 > 0]
        crack(cx + r * math.cos(a), cy + r * math.sin(a), a + rng.uniform(-0.5, 0.5), 10.5, 0.5)
    for part in m.parts[1:]:  # their faces look up
        if part.normals()[0][2] < 0:
            part.T = part.T[:, ::-1]
    m.shaded = 0.15
    m.tris = 820


def SpringWater(m):
    """The water of the footprint, flat at 0, white and pale blue: tint it"""
    deep = lambda x, y: min(math.hypot(x - cx, y - cy) - r for cx, cy, r in FOOT)
    V, T = [], []
    ys = np.linspace(-27.2, 15.8, 19)
    for j, y in enumerate(ys):  # the sole in rows from shore to shore, a little under the bank
        wet = [x for x in np.arange(-16, 16, 0.25) if min(math.hypot(x - cx, y - cy) - r for cx, cy, r in FOOT[:3]) < 0.9]
        V += [(x, y) for x in np.linspace(wet[0], wet[-1], 5)]
        if j:
            T += [t for i in range(4) for k in [(j - 1) * 5 + i] for t in ((k, k + 1, k + 6), (k, k + 6, k + 5))]
    for cx, cy, r in FOOT[3:]:
        k = len(V)
        V += [(cx, cy)] + [(cx + (r + 0.6) * math.cos(i * math.tau / 9), cy + (r + 0.6) * math.sin(i * math.tau / 9)) for i in range(9)]
        T += [(k, k + 1 + i, k + 1 + (i + 1) % 9) for i in range(9)]
    pale, blue = linear("#b6ecf6"), linear("#74cbe8")
    share = np.array([min(max(-deep(x, y) / 6, 0), 1) for x, y in V])
    m.add(Mesh([(x, y, 0.2 * k) for (x, y), k in zip(V, share)], T, pale + (blue - pale) * share[:, None], np.full(len(V), 85.0)))
    m.shaded = 0
    m.tris = len(T)


def SpringRill(m):
    """What runs out of the SpringStone"""
    P = curve([(0, 4.8, 3.7), (0.1, 6.4, 3.3), (0, 7.6, 1.6), (0, 8.6, 0.4)], 7)
    V = [(x + s * (1.0 + 0.1 * i), y, z) for i, (x, y, z) in enumerate(P) for s in (-1, 0, 1)]
    V = [(x, y + (0.35 if k % 3 == 1 else 0), z) for k, (x, y, z) in enumerate(V)]
    F = [f for i in range(6) for f in ((i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4))]
    m.add(sheet(V, F, 0.2), "#a9e2f0", top="#eefbff", low="#6cc4de", sharp=80)
    m.shaded = 0
    m.tris = 90


def YoungWheat(m):
    """A row of young wheat, 12 long and 3.6 high, thin to front and back, nearly white: tint it green. It turns about its foot"""
    rng = np.random.default_rng(6)
    V, T, C = [], [], []
    low, tip = linear("#c2c8a8"), linear("#ffffff")
    for i in range(92):  # seen from both sides (Data.Sheet)
        x, y = -6 + 12 * (i + rng.uniform(0, 1)) / 92, rng.uniform(-0.9, 0.9)
        h, r, slip = rng.uniform(2.5, 3.7), rng.uniform(0.1, 0.17), rng.uniform(-0.45, 0.45)
        k = len(V)
        V += [(x - r, y, -0.5), (x + r, y, -0.5), (x + slip + r * 0.9, y + 0.2, h * 0.62), (x + slip - r * 0.9, y + 0.2, h * 0.62), (x + slip * 1.7, y + 0.55, h)]
        T += [(k, k + 1, k + 2), (k, k + 2, k + 3), (k + 3, k + 2, k + 4)]
        C += [low, low, (low + tip) / 2, (low + tip) / 2, tip]
    m.add(Mesh(V, T, np.array(C), np.full(len(V), 60.0)))
    m.shaded = 0
    m.tris = len(T)


def PathStone(m):
    """A flat stone trodden into the grass, 6 wide"""
    m.add(rock((0, 0, -0.35), (6.2, 4.8, 1.6), 4, cuts=10, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.99, sharp=45, tris=40)
    m.shaded = 0.2
    m.tris = 40


def FlourSacks(m):
    """Seven full sacks, 8 wide"""
    for i, (x, y, z, turn) in enumerate(((-2.4, 0, 0, 5), (0, 0.3, 0, -8), (2.4, -0.1, 0, 12), (-1.3, -1.8, 0, 0), (1.3, -1.7, 0, 20), (-1.1, -0.5, 2.0, 8), (1.2, -0.6, 2.0, -10))):
        sack = lathe([(0, 0), (1.05, 0.05), (1.25, 0.8), (1.0, 1.8), (0.42, 2.25), (0.62, 2.7), (0, 2.6)], sides=7)
        sack.V[:, 1] *= 0.8
        m.add(sack.moved((x, y, z), (4 * math.sin(i * 2), 5 * math.cos(i), turn)), "#e6d3a8", top="#f8edd0", low="#b59c6e", sharp=85, patchy=0.05)
        m.add(tube([(x - 0.5, y, z + 2.25), (x + 0.5, y, z + 2.25)], 0.16, 4), "#8a5f3c", patchy=0)
    m.tris = 260


def Beam(m):
    """A squared timber, 24 long along X and 2.2 thick; 0, 0, 0 is its middle"""
    m.add(box((0, 0, 0), (24, 2.2, 2.2), 0.22), WOOD, top=WOOD_TOP, low=WOOD_LOW, patchy=0.15, sharp=30)
    for s in (-1, 1):
        m.add(box((s * 12.02, 0, 0), (0.1, 1.9, 1.9), 0), "#e0c08c", patchy=0.1)
        m.add(box((s * 8, 0, 0), (0.7, 2.34, 2.34), 0), "#5d6270", patchy=0)  # an iron band
    m.shaded = 0.2
    m.tris = 80


def Trestles(m):
    """Two trestles 13 apart that carry beams along X at 5 high, an axe, and the chips of the work"""
    for x in (-6.5, 6.5):
        m.add(box((x, 0, 4.6), (1.0, 8.6, 0.9), 0.08), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=30)
        for s in (-1, 1):
            for t in (-1, 1):
                m.add(tube([(x + t * 1.7, s * 3.7, -0.4), (x + t * 0.1, s * 2.9, 4.5)], 0.36, 4), BEAM, low=WOOD_LOW)
        m.add(box((x, 0, 1.6), (0.35, 7.0, 0.4), 0), BEAM)
    rng = np.random.default_rng(3)
    for i in range(12):
        m.add(box((rng.uniform(-9, 9), rng.uniform(-7, 7), 0.12), (1.0, 0.45, 0.14), 0, (0, 0, rng.uniform(0, 180))), "#e0c08c", patchy=0)
    m.add(lathe([(2.0, -0.4), (2.1, 1.8), (1.8, 2.0), (0, 2.0)], (-13.4, 3.4, 0), 9), BARK, top="#e0c08c", low=BARK_LOW, sharp=50)
    m.add(tube([(-13.2, 3.4, 2.3), (-11.2, 4.4, 4.6)], 0.16, 4), WOOD_TOP)
    m.add(sheet([(-13.5, 3.1, 2.0), (-13.9, 3.2, 3.0), (-12.7, 3.6, 3.1), (-12.9, 3.7, 2.4)], [(0, 1, 2, 3)], 0.25), "#8a92a3", patchy=0)
    m.tris = 250


def wheel(m, at, r, turn=(0, 0, 0)):
    """A wooden wheel with a groove for the rope; its axle runs along Y"""
    rim = lathe([(r * 0.78, -0.4), (r, -0.45), (r * 0.9, 0), (r, 0.45), (r * 0.78, 0.4), (r * 0.78, -0.4)], sides=12, turn=(90, 0, 0))
    m.add(rim.moved(at, turn), WOOD, top=WOOD_TOP, low=WOOD_LOW, patchy=0, sharp=40)
    for a in (0, 60, 120):
        m.add(box((0, 0, 0), (r * 1.7, 0.3, 0.42), 0, (0, a, 0)).moved(at, turn), BEAM, patchy=0)
    m.add(ball((0, 0, 0), 0.6, 1).moved(at, turn), "#5d6270", patchy=0, tris=30)


def bucket(m, at, turn=(0, 0, 0)):
    m.add(lathe([(0, 0), (1.25, 0), (1.6, 2.4), (1.35, 2.4), (1.1, 0.5), (0, 0.5)], sides=9).moved(at, turn), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=50)
    m.add(lathe([(1.5, 1.5), (1.64, 1.6), (1.6, 1.95)], sides=9).moved(at, turn), "#5d6270", patchy=0)
    m.add(tube(curve([(-1.5, 0, 2.3), (0, 0, 4.2), (1.5, 0, 2.3)], 5), 0.12, 3).moved(at, turn), "#5d6270", patchy=0)


def Hoist(m):
    """The miners' hoist without its top: two A-frames 18 apart along X and 25 high, and the shaft between them in a ring of stones"""
    for s in (-1, 1):
        for t in (-1, 1):
            m.add(tube([(s * 9.4, t * 6.6, -1), (s * 9, t * 0.1, 25.6)], [0.85, 0.7], 5), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=60)
            m.add(rock((s * 9.6, t * 6.8, 0.4), (3.4, 3.0, 2.4), 40 + s * 2 + t, detail=2), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.75, tris=30)
        m.add(box((s * 9.3, 0, 8.4), (0.8, 9.6, 0.9), 0), BEAM)
        m.add(lathe([(1.1, -0.8), (1.45, 0), (1.1, 0.8)], (s * 9, 0, 23.4), 7), "#cdb485", patchy=0)  # the rope that ties them
    for i in range(9):
        a = i * math.tau / 9
        m.add(rock((4.9 * math.cos(a), 4.9 * math.sin(a), 0.6), (2.6, 3.6, 2.6 + 0.4 * math.sin(i * 2)), 50 + i, detail=2).moved(), STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS, mossy=0.85, tris=26)
    m.add(lathe([(4.6, 0.7), (0, 0.6)], sides=9), "#1c1720", patchy=0)
    for i in range(6):  # what has come up already
        m.add(rock((-13.5 + (i % 3) * 2.1, 9 + (i // 3) * 2.0, 0.6), (2.6, 2.3, 2.0), 60 + i, detail=1), ("#8fa3ac", STONE)[i % 2], top=STONE_TOP, tris=20)
    m.tris = 480


def HoistGear(m):
    """What waits on the ground for the beam: the wheel leans on a frame, a coil of rope, the bucket"""
    wheel(m, (11.8, 1.5, 2.8), 3.0, (0, 0, 78))
    for i in range(3):
        m.add(lathe([(1.5, -0.25), (2.05, 0), (1.5, 0.25), (1.2, 0)], (5.6, 9.2, 0.35 + i * 0.42), 9), "#e8dcc0", low="#b7a487", patchy=0.05)
    bucket(m, (1.4, 9.4, 0), (0, 0, 20))
    m.tris = 270


def HoistTop(m):
    """What the beam makes of it: the beam across, the wheel under it, the rope and the first bucket"""
    m.add(box((0, 0, 26.2), (24, 2.2, 2.2), 0.22), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=30)
    for x in (-9, 9, -1.6, 1.6):
        m.add(box((x, 0, 26.2), (0.8, 2.4, 2.4), 0), "#e8dcc0" if abs(x) > 5 else "#5d6270", patchy=0)
    for t in (-1, 1):
        m.add(box((0, t * 0.8, 23.0), (0.7, 0.25, 5.4), 0), BEAM, patchy=0)
    wheel(m, (0, 0, 21.6), 2.8)
    m.add(tube([(2.6, 0, 21.8), (2.6, 0, 9.0)], 0.18, 4), "#e8dcc0", patchy=0)
    m.add(tube([(-2.4, 0, 22.4), (-8.9, 1.2, 9.2)], 0.18, 4), "#e8dcc0", patchy=0)
    bucket(m, (2.6, 0, 4.9))
    for i in range(4):
        m.add(ball((2.6 + 0.6 * math.cos(i * 1.6), 0.6 * math.sin(i * 1.6), 7.2), 0.6, 1), "#8fa3ac", top="#c3d2d8", tris=20, patchy=0)
    m.tris = 340
