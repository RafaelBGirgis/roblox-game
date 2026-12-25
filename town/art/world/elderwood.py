# set: WorldElderwood
"""Elderwood: ancient trees with buttress roots, the burning mother tree, and what tiny people built between them."""
from model import *
from model import _noise
from world.nature import puff, leaf, arc, mix, toadstool

DUSK = BARK_LOW
WOOD, WOOD_TOP = BARK, "#c79561"
GREEN = (LEAF, LEAF_TOP, LEAF_LOW)
SOFT = ("#7cbb3e", "#cfe968", "#3f8a3c")
DEEP = ("#4bb065", "#a4e272", "#3d9d5c")
FIRE = ("#ffa03a", "#ffd85a", "#f27428")
EMBER = ("#ffb648", "#ffec84", "#f58c34")
CUT, CUT_RING = "#f0cf98", "#c99763"
PLANK, PLANK_LOW = "#dcb07a", "#a87a4c"
ROOF, ROOF_TOP, ROOF_LOW = "#d8573a", "#f2835c", "#a03c2c"
WALL = "#fbeed2"
LAMP = "#ffd98a"
CREAM = "#fbf0d8"


def g(angle, out, high):
    """The game's cos, height, sin as a point here"""
    return (math.cos(angle) * out, -math.sin(angle) * out, high)


def bark(m, mesh, tris=None, mossy=0.8, colour=WOOD):
    m.add(mesh, colour, top=WOOD_TOP, low=DUSK, moss=MOSS, mossy=mossy, sharp=60, tris=tris)


def bole(m, points, radii, sides=10, count=9, colour=WOOD, seed=0):
    """A trunk that is wide at the foot, with slow bumps"""
    P = curve(points, count)
    t = np.linspace(0, 1, count)
    R = np.interp(t, np.linspace(0, 1, len(radii)), radii)
    bark(m, rough_(tube(P, R, sides), R[0] * 1.6, R[0] * 0.12, seed), colour=colour, mossy=0.9)


def buttress(m, angle, r, out, high, thick, seed=0, sides=5, colour=WOOD, ground=-1.5):
    """A root like a wall: it leaves the trunk `high` up and reaches the ground `out` away"""
    d = np.array((math.cos(angle), math.sin(angle), 0))
    side = np.array((-d[1], d[0], 0))
    wob = math.sin(seed * 2.1) * thick
    P = [d * r * 0.3 + (0, 0, high), d * (r + out * 0.18) + side * wob + (0, 0, high * 0.5), d * (r + out * 0.55) - side * wob + (0, 0, high * 0.16), d * (r + out) + (0, 0, ground)]
    P = curve(P, 5)
    t = tube(P, np.array([1.5, 1.25, 0.95, 0.7, 0.3]) * thick, sides)
    # taller than wide
    mid = np.repeat(P, sides, 0)
    core = t.V[: len(mid)]
    core[:, 2] = mid[:, 2] + (core[:, 2] - mid[:, 2]) * np.repeat(np.array([2.4, 2.3, 1.9, 1.4, 1.0]), sides)
    bark(m, t, colour=colour, mossy=0.72)


def bough(m, points, r0, r1, sides=5, count=4, colour=WOOD):
    m.add(tube(curve(points, count), np.linspace(r0, r1, count), sides), colour, low=DUSK)


def hollow(m, at, r, yaw):
    """A dark knot hole with a lip, on a trunk; yaw: where it looks, degrees from +X"""
    ring = lathe([(r * 1.15, -0.3 * r), (r * 1.2, 0.12 * r), (r * 0.85, 0.2 * r), (r * 0.7, -0.1 * r), (0, -0.25 * r)], sides=7)
    ring = paint(ring, WOOD_TOP, patchy=0.05, sharp=60)
    ring.C = mix(ring.C, linear("#1c130f"), (np.hypot(ring.V[:, 0], ring.V[:, 1]) < r * 0.8) * 1.0)
    ring.V[:, 1] *= 1.35
    m.add(ring.moved(at, (0, 90, yaw)))


def shelf(m, at, r, yaw, colour=CREAM):
    """A bracket mushroom on a trunk"""
    s = lathe([(0, -0.25 * r), (r * 0.9, -0.1 * r), (r, 0.05 * r), (r * 0.6, 0.3 * r), (0, 0.36 * r)], sides=7)
    s = paint(s, colour, top="#fff3d6", low="#d8b888", sharp=70, patchy=0.05)
    m.add(s.moved(at, (0, 0, yaw)))


def lamp(m, at, r=1.0, hang=0.0):
    """A round lantern with a little hat; hang: the cord above it"""
    m.glow(lathe([(0, -r), (r * 0.8, -r * 0.6), (r, 0.1 * r), (r * 0.6, r * 0.8), (0, r)], at, 6), LAMP)
    m.add(lathe([(r * 0.75, r * 0.7), (r * 0.9, r * 0.8), (r * 0.3, r * 1.3), (0, r * 1.35)], at, 6), ROOF, top=ROOF_TOP, patchy=0)
    if hang:
        m.add(tube([np.add(at, (0, 0, r)), np.add(at, (0, 0, r + hang))], r * 0.12, 3), PLANK_LOW)


def bead(m, at, r):
    m.glow(lathe([(0, -r), (r, -0.2 * r), (r * 0.7, 0.7 * r), (0, r)], at, 6), LAMP)


def window(m, at, wide, tall, yaw, sill=True):
    """A lit window that looks along `yaw` (degrees from +X)"""
    m.glow(box(at, (0.5, wide, tall), 0, (0, 0, yaw)), LAMP)
    a = math.radians(yaw)
    if sill:
        m.add(box(np.add(at, (math.cos(a) * 0.25, math.sin(a) * 0.25, -tall * 0.6)), (1.4, wide * 1.3, tall * 0.16), 0.1, (0, 0, yaw)), PLANK, low=PLANK_LOW, patchy=0.04)


def door(m, at, wide, tall, yaw, colour=ROOF):
    """A plank door with a round top and a pale frame, looking along yaw"""
    for scale, deep, c in ((1.22, 0.0, PLANK), (1.0, 0.3, colour)):
        a = math.radians(yaw)
        w, h = wide * scale, tall * (scale * 0.5 + 0.5)
        pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.7), (w * 0.3, h * 0.94), (0, h), (-w * 0.3, h * 0.94), (-w / 2, h * 0.7)]
        s = sheet([(0, x, z) for x, z in pts], [list(range(7))], 0.6)
        m.add(s.moved(np.add(at, (math.cos(a) * deep, math.sin(a) * deep, 0)), (0, 0, yaw)), c, low=PLANK_LOW if scale > 1 else ROOF_LOW, sharp=30, patchy=0.05)


def hut(m, at, size, yaw, roof=ROOF):
    """A tiny house: plaster box, a gabled roof that hangs over, door and a lit window"""
    w, d, h = size
    m.add(box(np.add(at, (0, 0, h / 2)), (w, d, h), 0.3, (0, 0, yaw)), WALL, low="#dcc498", sharp=30, patchy=0.05)
    pts = [(-w * 0.62, -d * 0.66, h * 0.92), (-w * 0.62, 0, h * 1.62), (-w * 0.62, d * 0.66, h * 0.92), (w * 0.62, -d * 0.66, h * 0.92), (w * 0.62, 0, h * 1.66), (w * 0.62, d * 0.66, h * 0.92)]
    top = sheet(pts, [(0, 1, 4, 3), (1, 2, 5, 4)], 0.7)
    top.V[:, 2] -= 0.05 * np.abs(top.V[:, 0]) / w * h
    m.add(top.moved(at, (0, 0, yaw)), roof, top=ROOF_TOP, low=ROOF_LOW, sharp=30, patchy=0.1)
    a = math.radians(yaw - 90)
    f = np.array((math.cos(a), math.sin(a), 0))
    s = np.array((-f[1], f[0], 0))
    door(m, np.add(at, f * (d / 2) - s * w * 0.2), w * 0.26, h * 0.62, yaw - 90, PLANK_LOW)
    window(m, np.add(at, f * (d / 2 + 0.1) + s * w * 0.22 + (0, 0, h * 0.55)), w * 0.24, h * 0.3, yaw - 90)


def cushions(m, pads, colours, seed=0, belly=0.66):
    """Leaves as round cushions grown into each other: [(middle, radii, lumps)]. Light on top, never dark below."""
    rng = np.random.default_rng(seed)
    balls = []
    for at, r, lumps in pads:
        at, r = np.array(at, float), np.array(r, float)
        balls.append((at + (0, 0, r[2] * 0.12), r * (0.74, 0.74, 0.92)))
        turn = rng.uniform(0, 6.28)
        for i in range(lumps):
            a = turn + i * 2 * math.pi / lumps + rng.uniform(-0.2, 0.2)
            k = rng.uniform(0.5, 0.62)
            out = 1.02 - k
            balls.append((at + r * (math.cos(a) * out, math.sin(a) * out, rng.uniform(-0.22, 0.1)), r * (k, k, k * 1.08)))
    centres, radii = np.array([b[0] for b in balls]), np.array([b[1] for b in balls])
    low, high = (centres - radii)[:, 2].min(), (centres + radii)[:, 2].max()
    leaf_, sunny, deep = (linear(c) for c in colours)
    for i, (at, r) in enumerate(balls):
        b = ball((0, 0, 0), 1.0, 1).moved(turn=(0, 0, i * 47))
        up = b.V[:, 2].copy()
        b.V[:, 2] = np.where(up < -belly, -belly + (up + belly) * 0.55, up)
        b.V = b.V * r + at
        deepness = np.min(np.where(np.arange(len(balls)) == i, 9, np.linalg.norm((b.V[:, None] - centres) / radii, axis=2)), axis=1)
        # Away with what is hidden: a triangle that lies whole in one other ball, whose underside is flat too
        u = (b.V[:, None] - centres) / (radii * 0.93)
        under = -np.sqrt(np.clip(1 - u[:, :, 0] ** 2 - u[:, :, 1] ** 2, 0, 1))
        under = np.where(under < -belly, -belly + (under + belly) * 0.55, under)
        within = (np.linalg.norm(u, axis=2) < 1) & (u[:, :, 2] > under)
        within[:, i] = False
        b.T = b.T[~within[b.T].all(1).any(1)]
        used = np.unique(b.T)
        if len(used) == 0:
            continue
        new = np.zeros(len(b.V), int)
        new[used] = np.arange(len(used))
        b.V, b.T, up, deepness = b.V[used], new[b.T], up[used], deepness[used]
        tall = (b.V[:, 2] - low) / (high - low)
        C = np.tile(leaf_, (len(b.V), 1))
        C = mix(C, sunny, np.clip(-up, 0, 1) * 0.2)  # seen from below most of the time
        C = mix(C, sunny, np.clip(up * 0.9 + 0.35, 0, 1) * (0.6 + 0.4 * tall))
        C = mix(C, sunny * 1.15, np.clip(up - 0.6, 0, 1) * 2 * tall)
        C = mix(C, deep, np.clip((1.12 - deepness) / 0.3, 0, 1) * 0.6)  # the folds between two cushions
        b.C, b.S = np.clip(C, 0, 1), np.full(len(b.V), 180.0)
        m.add(b)


def skirt(m, at, r, tall, colours, lobes=6, turn=0.0):
    """A soft ruffled skirt of needles, sunlit on its shoulders"""
    s = lathe([(0, -0.1 * tall), (r * 0.8, -0.34 * tall), (r, -0.12 * tall), (r * 0.84, 0.3 * tall), (r * 0.42, 0.74 * tall), (0, tall)], sides=lobes * 2)
    a, out = np.arctan2(s.V[:, 1], s.V[:, 0]), np.hypot(s.V[:, 0], s.V[:, 1]) / r
    s.V[:, :2] *= (1 + 0.11 * np.cos(a * lobes) * np.clip(out * 1.4, 0, 1))[:, None]
    s.V[:, 2] -= 0.12 * tall * np.cos(a * lobes) * out**2
    N = s.normals()[:, 2]
    leaf_, sunny, deep = (linear(c) for c in colours)
    C = mix(np.tile(leaf_, (len(s.V), 1)), sunny, np.clip(N * 1.3, 0, 1) * (0.45 + 0.55 * np.clip(out * 1.2, 0, 1)))
    s.C, s.S = mix(C, sunny, np.clip(-N, 0, 1) * 0.35), np.full(len(s.V), 180.0)
    m.add(s.moved(at, (0, 0, turn)))


def roots(m, count, r, out, high, thick, turn=0.3, colour=WOOD):
    for i in range(count):
        a = turn + i * 2 * math.pi / count + 0.25 * math.sin(i * 1.7)
        buttress(m, a, r, out * (0.8 + 0.35 * (i % 3) / 2), high * (0.75 + 0.4 * ((i * 2) % 3) / 2), thick, seed=i, colour=colour)


# ---- the elder trees, 130 tall; the trunk stays within 2 studs of the middle up to 100


def ElderRound(m):
    """A cloud of leaves on heavy arms"""
    bole(m, [(0, 0, -4), (1.2, 0.4, 30), (-1.2, 0.2, 62), (0.6, -0.6, 92)], [12, 8.6, 7.6, 6.4, 5.0], seed=1)
    roots(m, 6, 7, 20, 20, 2.6)
    bough(m, [(0, 0, 60), (16, 3, 72), (27, 5, 84)], 4.0, 1.8)
    bough(m, [(-1, 0, 66), (-17, -4, 76), (-26, -7, 88)], 3.8, 1.8)
    bough(m, [(0, 0, 70), (3, 16, 82), (5, 23, 92)], 3.2, 1.6)
    hollow(m, (7.6, -2.6, 34), 3.6, -18)
    cushions(m, [((1, 0, 107), (30, 28, 24), 6), ((29, 6, 91), (21, 19, 15), 3), ((-29, -8, 95), (22, 20, 16), 3), ((5, 26, 97), (19, 18, 14), 3), ((-3, -27, 90), (20, 18, 14), 3)], GREEN, 61)
    m.add(puff((-8.5, 2, 44), (5, 3.6, 3), 70, SOFT, tris=40))
    m.tris = 1040
    m.shaded, m.reach = 0.3, 14


def ElderLayered(m):
    """Broad pads of leaves, one over the other, with sky between"""
    bole(m, [(0, 0, -4), (-1.5, 0.6, 28), (1.5, -0.4, 60), (0, 0.6, 98)], [11, 8, 7, 5.6, 4.0], seed=2)
    roots(m, 5, 6.5, 24, 24, 2.5, 1.1)
    tiers = [((22, 4, 64), (25, 23, 12), 4), ((-20, -10, 77), (26, 23, 12), 4), ((6, 22, 88), (23, 21, 11), 4), ((-4, -14, 101), (26, 24, 12.5), 4), ((2, 2, 117), (21, 20, 15), 4)]
    for at, _, _ in tiers[:3]:
        bough(m, [(0, 0, at[2] - 14), (at[0] * 0.5, at[1] * 0.5, at[2] - 7), (at[0] * 0.9, at[1] * 0.9, at[2] - 2)], 3.4, 1.4)
    cushions(m, tiers, SOFT, 31)
    hollow(m, (-7.4, 2.8, 40), 3.2, 160)
    shelf(m, (6.8, 4.5, 24), 4.2, 30)
    shelf(m, (5.4, 6.0, 30), 3.2, 50)
    m.tris = 1060
    m.shaded, m.reach = 0.3, 14


def ElderSpire(m):
    """Straight as a mast, with skirts of dark needles"""
    bole(m, [(0, 0, -4), (0.6, 0, 40), (-0.6, 0.4, 84), (1.5, 0, 122)], [10, 7, 6, 4.4, 1.6], seed=3, sides=9)
    roots(m, 5, 6, 17, 17, 2.3, 0.7)
    for i in range(6):
        z = 54 + i * 13.5
        r = 25 - i * 3.7
        skirt(m, (math.sin(i * 2.3) * 2, math.cos(i * 1.7) * 2, z), r, 17 - i * 0.9, DEEP, turn=i * 37)
    hollow(m, (0.5, -7.0, 30), 2.8, -90)
    m.tris = 690
    m.shaded, m.reach = 0.3, 12


def ElderYoung(m):
    """Half grown, 70 tall: still taller than most golems"""
    bole(m, [(0, 0, -2), (2, 0, 20), (-1, 1, 38), (3, 0, 52)], [3.6, 2.6, 2.2, 1.6], sides=7, count=6, seed=4)
    roots(m, 4, 2.2, 6, 6, 0.9)
    cushions(m, [((3, 0, 58), (14, 13, 12), 4), ((-8, 3, 47), (10, 9, 7.5), 2), ((10, -4, 46), (9, 8, 7), 2)], GREEN, 81)
    m.tris = 450
    m.shaded, m.reach = 0.3, 8


def Elder(m):
    """The mother tree, 240 tall and burning orange. Her six roots are arches that small golems walk under."""
    wood = "#a87650"
    bole(m, [(0, 0, -14), g(0.4, 3, 70), g(2.4, 6, 132), g(4, 4, 196)], [25, 19, 16.5, 15, 12, 9.5, 7], sides=11, count=9, colour=wood, seed=5)
    for i in range(1, 7):
        a = i * math.pi / 3
        P = curve([g(a, 10, 63), g(a - 0.05, 40, 51), g(a + 0.04, 62, 34), g(a + 0.12, 78, -8)], 6)
        bark(m, rough_(tube(P, [9.5, 7.4, 6.6, 6.0, 5.4, 4.4], 6), 14, 0.9, i), colour=wood, mossy=0.7)
    crown = []
    for i in range(1, 8):
        a = i * math.pi * 2 / 7
        y, out = 122 + (i % 3) * 21, 62 - (i % 3) * 9
        at = g(a, out, y + 26)
        bough(m, [g(a, 6, y - 12), g(a, out * 0.55, y + 4), at], 5.6, 2.4, colour=wood)
        crown.append(((at[0], at[1], at[2] + 5), (31, 29, 19), 3))
    for i in range(1, 5):
        at = g(i * math.pi / 2 + 0.5, 27, 190 + i * 3)
        crown.append((at, (26, 25, 21), 3))
    crown.append(((0, 0, 214), (31, 30, 28), 5))
    for i, pad in enumerate(crown):
        cushions(m, [pad], EMBER if i % 3 == 1 else FIRE, 100 + i)
    for i in range(1, 4):
        shelf(m, g(3.6 + i * 0.42, 17.5, 60 + i * 13), 11 - i, -math.degrees(3.6 + i * 0.42))
    hollow(m, g(1.5, 16.2, 84), 8, -math.degrees(1.5))
    bead(m, g(1.5, 16.5, 82), 3.2)
    for i in (1, 2):
        lamp(m, g(i * 2.4, 48, 118 + i * 6), 3, 22)
    m.add(puff(g(5.0, 20, 40), (9, 6, 5), 77, SOFT, tris=40))
    m.tris = 2030
    m.shaded, m.reach = 0.3, 22


# ---- what lies and stands between them


def Fallen(m):
    """A giant that fell long ago: 100 long along X, 8.5 thick, hollow at one end. Golems walk along it."""
    r, z = 8.5, 8.5 * 0.62
    P = curve([(-50, 0, z), (-18, 0.6, z + 0.5), (16, -0.5, z - 0.3), (50, 0.3, z - 1)], 8)
    body = rough_(tube(P, [r * 1.08, r, r * 0.97, r, r * 0.95, r * 0.93, r * 0.9, r * 0.88], 10, False), 14, 0.9, 7)
    m.add(body, WOOD, top=WOOD_TOP, low=DUSK, moss=MOSS_TOP, mossy=0.62, sharp=60)
    for x, turn, k, deep in ((-50, -90, 1.08, 9), (50, 90, 0.88, 1.2)):
        end = lathe([(r * k, -0.4), (r * k * 0.96, 0.5), (r * k * 0.62, 0.6), (r * k * 0.5, -deep), (0, -deep)], sides=10)
        cut = paint(end, CUT, patchy=0.06, sharp=30)
        ring = np.hypot(end.V[:, 0], end.V[:, 1]) / (r * k)
        cut.C = mix(cut.C, linear(CUT_RING), (ring > 0.94) * 1.0)
        cut.C = mix(cut.C, linear("#20150f"), (end.V[:, 2] < -0.1) * 1.0)
        m.add(cut.moved((x, 0, z if x < 0 else z - 1), (0, turn, 0)))
    for i, (x, a) in enumerate(((-52, 2.2), (-51, 0.9), (-53, 4.0))):
        bough(m, [(x + 3, 0, z), (x - 4, math.cos(a) * r * 1.2, z + math.sin(a) * r * 1.3), (x - 9, math.cos(a) * r * 2.0, z + math.sin(a) * r * 1.9 + 2)], 2.2, 0.5)
    bough(m, [(14, 0, z + 4), (17, 6, z + 15), (15, 9, z + 22)], 2.4, 1.1)
    m.add(puff((-20, 2.5, z + r * 0.95), (11, 5.5, 2.6), 9, SOFT, lumps=7, tris=45))
    m.add(puff((28, -2, z + r * 0.9), (9, 5, 2.2), 10, SOFT, lumps=7, tris=40))
    shelf(m, (0, -r * 0.92, z + 2), 3.4, -90)
    shelf(m, (4, -r * 0.95, z - 0.5), 2.4, -90)
    toadstool(m, (38, 1.5, z + r * 0.86), 4.4, 4.6, (0, 0, 40), dots=3, sides=7, seed=4)
    m.tris = 300


def HollowTree(m):
    """The library in a hollow trunk, about 100 studs to its broken rim. Front (+Y): door, balcony, the big window."""
    trunk = lathe([(0, -3), (30, -3), (27, 3), (24.6, 16), (24, 29), (23.6, 44), (23.2, 76), (24, 95), (21, 96), (20, 84), (0, 82)], sides=16)
    a = np.arctan2(trunk.V[:, 1], trunk.V[:, 0])
    up = trunk.V[:, 2] > 83
    trunk.V[:, 2] += up * (6 * np.sin(a * 3 + 1) + 4 * np.sin(a * 5))
    trunk = rough_(trunk, 22, 1.2, 3)
    skin = paint(trunk, WOOD, top=WOOD_TOP, low=DUSK, moss=MOSS, mossy=0.8, sharp=60)
    inside = (np.hypot(trunk.V[:, 0], trunk.V[:, 1]) < 21.6) & (trunk.V[:, 2] > 70)
    skin.C = mix(skin.C, linear("#20150f"), inside * 1.0)
    skin = lighter(skin, 190)
    flat = (skin.V[:, 2] > 26) & (skin.V[:, 2] < 90)
    skin.V[:, 1] = np.where(flat, np.minimum(skin.V[:, 1], 20.6), skin.V[:, 1])  # so that the window lies free
    m.add(skin)
    for i in range(7):
        an = i * math.pi * 2 / 7 + 0.45
        buttress(m, math.pi / 2 - an, 21, 22, 20, 3.4, seed=i, ground=-4, sides=4)
    # the door, its step and lamps
    door(m, (0, 25.6, 0), 10.5, 19, 90)
    bead(m, (0, 26.2, 13.8), 1.5)
    m.add(rock((0, 30, 0.3), (17, 8, 2.4), 3, detail=2), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, sharp=40, tris=24)
    for s in (-1, 1):
        bough(m, [(s * 9.4, 23.6, 14), (s * 9.6, 27.5, 14.4)], 0.4, 0.4, 4, 2)
        lamp(m, (s * 9.6, 27.4, 11.8), 1.5, 1.4)
    # the big window with the library behind it
    m.glow(box((0, 21.3, 52), (34, 3.0, 41), 0), "#ffcf86")
    frame = PLANK
    for x in (-17, -5.6, 5.6, 17):
        m.add(box((x, 23.5, 52), (1.6 if abs(x) > 10 else 0.9, 2.2, 42), 0), frame, low=PLANK_LOW, patchy=0.04, sharp=30)
    for z in (31.5, 73):
        m.add(box((0, 23.6, z), (36, 2.6, 1.8), 0), frame, low=PLANK_LOW, patchy=0.04, sharp=30)
    books = ["#d8573a", "#3f98d0", "#ffc64e", "#58b060", "#a878c8", "#fbeed2"]
    rng = np.random.default_rng(4)
    for level in range(4):
        z = 34.5 + level * 9.6
        m.add(box((0, 23.0, z), (33, 1.4, 0.8), 0), WOOD, patchy=0.04, sharp=30)
        x = -15.5
        k = 0
        while x < 13:
            wide, tall = rng.uniform(4.5, 8), rng.uniform(4.6, 7.2)
            m.add(box((x + wide / 2, 23.0, z + 0.4 + tall / 2), (wide - 0.4, 1.2, tall), 0, (0, 8 if k == 2 else 0, 0)), books[(level * 2 + k) % 6], patchy=0.05, sharp=30)
            x += wide
            k += 1
    # the balcony
    m.add(box((0, 29, 25.4), (25, 11, 1.4), 0), PLANK, low=PLANK_LOW, patchy=0.08, sharp=30)
    m.add(tube([(-12, 34, 30.6), (0, 34.3, 30.2), (12, 34, 30.6)], 0.5, 4), PLANK)
    for x in (-12, -4, 4, 12):
        m.add(tube([(x, 34, 26), (x, 34, 30.8)], 0.4, 4), PLANK, low=PLANK_LOW)
    for s in (-1, 1):
        bough(m, [(s * 9, 23, 16), (s * 10, 33, 24.6)], 0.8, 0.7, 4, 2)
    # somebody is up on every floor
    for i in range(9):
        an = 1.2 + i * 0.62 + (i % 2) * 0.2
        z = 20 + (i * 37 % 60)
        yaw = math.degrees(math.pi / 2 - an)
        d = (math.sin(an) * 23.9, math.cos(an) * 23.9, z)
        if i % 3 == 0:
            m.glow(lathe([(0, -0.3), (2.6, -0.3), (2.6, 0.3), (0, 0.4)], d, 6, (0, 90, yaw)), LAMP)
        else:
            window(m, d, 3.8, 5.4, yaw, sill=i % 2 == 0)
    # still alive: three arms with leaves, and a chimney
    for i, (an, r) in enumerate(((0.7, 17), (2.7, 15), (4.5, 19))):
        o = np.array((math.sin(an), math.cos(an), 0))
        at = o * 40 + (0, 0, 112 + i * 4)
        bough(m, [o * 21 + (0, 0, 78), o * 33 + (0, 0, 98), at], 4.0, 1.8)
        m.add(puff(at + (0, 0, 4), (r * 1.15, r * 1.05, r * 0.62), 50 + i, GREEN if i != 1 else SOFT, tris=70))
    skin, joint = stones(fine(box((-8, -6, 104), (6.5, 6.5, 30), 0.8), 0.9), 3.2, seed=2)
    m.add(skin, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=50)
    m.add(box((-8, -6, 119.6), (8.4, 8.4, 2), 0), ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, sharp=40)
    m.add(puff((14, 20, 2), (7, 5, 3.5), 12, SOFT, tris=24))
    m.tris = 880
    m.shaded = 0.5
    m.reach = 14


def DanceStump(m):
    """The one tree a giant ever cut here: 27 wide across, 9 high. The axe is still in it; tiny people live inside and dance on the rings."""
    r = 27
    body = lathe([(r * 1.14, -4), (r * 1.02, 2.5), (r * 0.99, 6), (r * 1.01, 8.6), (r * 0.95, 9)], sides=18)
    a = np.arctan2(body.V[:, 1], body.V[:, 0])
    body.V[:, :2] *= (1 + 0.035 * np.sin(a * 6))[:, None]
    m.add(body, WOOD, top=WOOD_TOP, low=DUSK, sharp=60)
    for k, high, c in ((0.97, 8.95, CUT), (0.8, 9.05, CUT_RING), (0.74, 9.12, CUT), (0.5, 9.19, CUT_RING), (0.44, 9.26, CUT)):
        m.add(lathe([(r * k, high - 0.1), (r * k, high), (0, high)], sides=16 if k > 0.6 else 10), c, patchy=0.03, sharp=30)
    for i in range(6):
        a = 0.45 + i * math.pi / 3
        d = np.array((math.cos(a), math.sin(a), 0))
        bark(m, tube(curve([d * r * 0.93 + (0, 0, 5), d * r * 1.2 + (0, 0, 2.6), d * r * 1.55 - (0, 0, 1.5)], 4), [3.4, 3.2, 2.4, 0.8], 5), mossy=0.7)
    # the axe of a giant
    bite, grip = np.array(g(0.4, 17, 11)), np.array(g(0.4, 51, 55))
    way = (grip - bite) / np.linalg.norm(grip - bite)
    m.add(tube(curve([bite - way * 3, (bite + grip) / 2 + (0, 0, 1.2), grip], 5), [2.0, 2.2, 2.1, 2.4, 2.9], 6), PLANK, low=PLANK_LOW, sharp=60)
    across = np.cross(way, (math.sin(0.4), math.cos(0.4), 0))
    head = [bite + way * 2 + across * 2, bite + way * 10 + across * 2, bite + way * 12.5 - across * 13, bite - way * 1.5 - across * 13]
    blade = sheet(head, [(0, 1, 2, 3)], 3.0)
    m.add(blade, "#b4bec6", top="#e2e9ec", low="#8a949c", moss=MOSS_TOP, mossy=0.7, sharp=25, patchy=0.1)
    # their door and windows in the bark, poles with flags and lamps, the band's stage
    door(m, (0, r * 1.03, 0), 3.4, 6.2, 90)
    window(m, (5.6, r * 1.0, 4.6), 2.2, 2.2, 78)
    window(m, (-6.4, r * 0.99, 4.2), 2.0, 2.4, 104, sill=False)
    posts = []
    for i in range(1, 6):
        p = np.array(g(1.6 + i * 0.95, 21, 9))
        posts.append(p + (0, 0, 6))
        m.add(tube([p, p + (0, 0, 6)], 0.32, 4), PLANK, low=PLANK_LOW)
        bead(m, p + (0, 0, 6.4), 1.0)
    flags = ["#d8573a", "#ffc64e", "#3f98d0", "#fbeed2"]
    for i in range(4):
        a, b = posts[i], posts[i + 1]
        for t in (0.25, 0.5, 0.75):
            p = a + (b - a) * t - (0, 0, 0.6 + 1.2 * math.sin(t * math.pi))
            d = (b - a) / np.linalg.norm(b - a)
            m.add(sheet([p - d * 0.9, p + d * 0.9, p - (0, 0, 2.2)], [(0, 1, 2)], 0.15), flags[(i + int(t * 4)) % 4], patchy=0)
    m.add(lathe([(0, 9), (3.4, 9), (3.2, 10.4), (0, 10.6)], sides=8), ROOF, top=ROOF_TOP, patchy=0.05)
    m.add(puff((-14, -22, 9.6), (7, 5, 2.2), 5, SOFT, lumps=6, tris=40))
    m.tris = 470


def TreeHouse(m):
    """A deck 14 wide round a trunk (its middle at 0, 0, the planks at 0 high) and a house that leans on the trunk"""
    deck = lathe([(5, -5.5), (9, -5.2), (10.4, -1.9), (14.2, -1.6), (14.2, -0.2), (5, -0.2)], sides=12)
    m.add(deck, PLANK, low=PLANK_LOW, top="#f0cb94", patchy=0.1, sharp=30)
    for i in range(6):
        a = i * math.pi / 3 + 0.3
        m.add(tube([g(a, 13.6, -0.4), g(a, 13.8, 3.2)], 0.35, 4), PLANK, low=PLANK_LOW)
        if i not in (1, 4):
            b = a + math.pi / 3
            m.add(tube([g(a, 13.8, 3.0), g((a + b) / 2, 13.2, 2.5), g(b, 13.8, 3.0)], 0.22, 3), "#f0dcb0")
        m.add(tube([g(a, 6.5, -12), g(a, 12.4, -2)], 0.5, 4), PLANK_LOW)
    hut(m, (-6.6, 5.4, -0.2), (9, 8, 7.4), 23)
    lamp(m, g(4.2, 13.8, 4.4), 1.1)
    lamp(m, g(1.0, 13.8, 4.4), 1.1)
    m.add(puff((7.5, -6, 1.2), (3, 2.6, 1.6), 3, SOFT, lumps=5, tris=30))
    m.tris = 300


def RopeBridge(m):
    """100 long along X, its ends at 0 high, hanging 7 lower in the middle, with two lamps under it"""
    on = lambda x: (x, 0, -7 * 4 * (x / 100 + 0.5) * (0.5 - x / 100))
    n = 14
    for i in range(n):
        x0, x1 = -50 + i * 100 / n, -50 + (i + 1) * 100 / n
        a, b = np.array(on(x0)), np.array(on(x1))
        slope = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
        m.add(box((a + b) / 2, (100 / n - 1.1, 4.6 - (i % 3) * 0.3, 0.5), 0, (0, -slope, (i % 2) * 6 - 3)), PLANK if i % 2 else "#cda06a", patchy=0.1, sharp=30)
    for s in (-1, 1):
        P = [np.add(on(x), (0, s * 2.4, 3.4 - 1.2 * math.sin((x + 50) / 100 * math.pi))) for x in np.linspace(-50, 50, 9)]
        m.add(tube(P, 0.22, 3), "#f0dcb0")
        for x in (-50, -25, 0, 25, 50):
            p = np.add(on(x), (0, s * 2.4, 0))
            m.add(tube([p, p + (0, 0, 3.5 - 1.2 * math.sin((x + 50) / 100 * math.pi))], 0.16 if abs(x) < 50 else 0.4, 3), PLANK_LOW)
    for x in (-20, 20):
        lamp(m, np.add(on(x), (0, 0, -6)), 1.3, 4.4)
    m.tris = 210
    m.shaded = 0.3


def MushroomFamily(m):
    """One as tall as a golem's hip (30) with a door and a lit window in its foot, and the children round it"""
    toadstool(m, (0, 0, 0), 30, 27, (0, 0, 0), cap="#e8522f", dots=7, sides=12, seed=5)
    toadstool(m, (13, 4, 0), 16, 14, (0, 5, 110), cap="#f06a34", dots=4, sides=9, seed=6)
    toadstool(m, (-10, 9, 0), 11, 10, (4, 0, 230), cap="#e8522f", dots=3, sides=8, seed=7)
    toadstool(m, (4, 15, 0), 6.5, 6.5, (0, 6, 30), cap="#f28a3e", dots=2, sides=7, seed=8)
    door(m, (0.6, 6.4, 0), 2.6, 4.6, 90)
    window(m, (3.6, 4.6, 7), 1.7, 1.7, 60)
    bead(m, (-3.0, 4.6, 11), 0.8)
    m.add(tube([(-2, -3, 20), (-6, -5, 23), (-6.4, -5.2, 27)], 0.8, 4), ROCK, low=ROCK_LOW)
    m.add(puff((-7, -6, 1.2), (6, 4.6, 2.4), 8, SOFT, lumps=6, tris=40))
    m.tris = 350


def mooncap(k=1.0, sides=11):
    cap = lathe([(0, -0.5), (8, -1.4), (15.2, -2.6), (16.2, -0.6), (14, 2.6), (10.5, 5.4), (6.4, 7.6), (0, 8.6)], sides=sides)
    return rough_(cap, 12, 0.7, 2).moved(size=k)


def MoonCap(m):
    """A tall pale mushroom, 40 high, that bows to the front; what glows under its cap is the game's own light"""
    stem = tube(curve([(0, 0, -1), (0, -2.6, 16), (0, -0.6, 30), (0, 2.0, 32)], 6), [4.4, 3.6, 3.2, 3.3, 3.6, 2.0], 7)
    m.add(stem, "#e6e4ee", low="#a9a8c0", sharp=70, patchy=0.05)
    m.add(lathe([(3.4, 0), (4.6, -0.8), (5.2, -2.2), (3.6, -1.8)], (0, -1.8, 21), 7), "#d3d2e4", patchy=0)
    cap = mooncap()
    N = cap.normals()[:, 2]
    skin = paint(cap, "#dfe1f2", top="#f6f5ff", low="#a7abd0", sharp=70, patchy=0.06)
    skin.C = mix(skin.C, linear("#8fb4d8"), (N < -0.3) * 0.8)
    m.add(skin.moved((0, 2.0, 31.2), (-8, 0, 0)))
    for i in range(5):
        a, r = i * 2.4, 5 + 2.3 * (i % 3)
        dot = lathe([(0, -0.1), (1.5, 0), (0, 0.7)], sides=5)
        m.add(dot.moved((math.cos(a) * r, 2 + math.sin(a) * r, 39.4 - 0.022 * r * r), (-math.sin(a) * 28 - 8, math.cos(a) * 28, 0)), "#b9c4ea", patchy=0)
    m.tris = 180


def LitCap(m):
    """The same mushroom while it shines: the cap is white light, to be coloured by the game"""
    m.add(lathe([(0, 0), (4.8, 0), (3.7, 14), (3.9, 29), (0, 30)], sides=6), "#fdfbff", low="#c9d8f0", patchy=0)
    m.glow(mooncap(1.05, 7).moved((0, 2.0, 31.2), (-8, 0, 0)), "#ffffff")
    m.tris = 40


def MossMound(m):
    """A soft hump 40 wide of moss cushions grown into each other, with a few big leaves"""
    lumps = [((0, 0, -2), (19, 17, 8.4)), ((11, 6, -2), (10, 9, 6.2)), ((-11, -5, -2), (11, 9, 6.6)), ((-5, 11, -2), (9, 8, 5.4)), ((7, -10, -2), (9, 8, 5.2))]
    hump = fused([ball(at, r, 2) for at, r in lumps], 1.6, 1)
    hump.T = hump.T[(hump.V[hump.T][:, :, 2] > -1.2).any(1)]
    m.add(hump, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=85, patchy=0.2, tris=110)
    for i in range(3):
        P = arc(g(i * 2.2, 8, 5.2), i * 2.2 + 0.5, 7, 5.5, 3.0, 4)
        m.add(leaf(P, [0.3, 1.7, 1.4, 0.1], 0.4, 0.12), LEAF, top=LEAF_TOP, low=LEAF_LOW, sharp=40)
    m.tris = 120
    m.shaded = 0.35


def FernBed(m):
    """A thick bed of ferns on its own dark hump, 36 wide: fronds as long as a golem's leg"""
    hump = lathe([(18, -1), (14, 2.2), (7, 4.4), (0, 5)], sides=9)
    m.add(rough_(hump, 9, 1.0, 3), MOSS_LOW, top=MOSS, low=LEAF_LOW, sharp=85, patchy=0.2)
    for i in range(11):
        big = i % 2 == 0
        a = i * 2.39996
        out = 2 + (i % 4) * 2.6
        P = arc((math.cos(a) * out, math.sin(a) * out, 3.2), a + 0.2 * math.sin(i), 17 if big else 11, 10 if big else 13, 9 if big else 3, 5)
        m.add(leaf(P, [0.5, 3.4, 3.2, 1.8, 0.1] if big else [0.4, 2.3, 2.2, 1.2, 0.1], 0.5, 0.15), LEAF if i % 3 else "#45a35c", top=LEAF_TOP, low=LEAF_LOW, sharp=40)
    m.tris = 205
    m.shaded = 0.35


def BrookLeaves(m):
    """What likes wet feet: round leaves as big as shields on bent stalks"""
    for i in range(4):
        a = i * 1.9 + 0.4
        out, high, r = 3 + i * 1.4, 4 + i * 2.2, 5.6 + (i % 2) * 1.6
        top = np.array((math.cos(a) * out, math.sin(a) * out, high))
        m.add(tube(curve([(math.cos(a) * 0.8, math.sin(a) * 0.8, -1), top * (0.5, 0.5, 0.6), top], 4), 0.34, 4), MOSS, low=LEAF_LOW)
        pad = lathe([(0, 0), (r * 0.6, 0.7), (r, 1.1), (r * 0.98, 1.5), (r * 0.5, 0.6), (0, 0.4)], sides=9)
        pad.T = pad.T[~((pad.V[pad.T][:, :, 1] > 0).all(1) & (np.abs(pad.V[pad.T][:, :, 0]) < r * 0.3).all(1))]
        m.add(pad.moved(top, (math.sin(a) * 22, -math.cos(a) * 22, math.degrees(a) - 90)), "#55b052", top="#b8e468", low=LEAF_LOW, sharp=60, patchy=0.1)
    m.tris = 160
    m.shaded = 0.3


def BrookRoot(m):
    """A root that steps over the brook: 30 from foot to foot along X, 9 high"""
    P = curve([(-17, 0, -3), (-12, 0.6, 4.5), (-2, -0.8, 8.6), (8, 0.6, 7), (14, 0, 1.5), (17, -0.4, -3)], 8)
    bark(m, rough_(tube(P, [2.6, 2.2, 1.9, 1.8, 1.8, 1.9, 2.3, 2.7], 6), 5, 0.4, 2), mossy=0.6)
    bough(m, [(-3, 0, 8), (-5, 3, 3), (-4, 5, -2)], 0.9, 0.5, 4, 3)
    m.add(puff((1, -0.2, 9.9), (5, 2.2, 1.2), 4, SOFT, lumps=5, tris=30))
    toadstool(m, (9, 0.4, 7.4), 3.0, 3.2, (0, 0, 80), dots=2, sides=6, seed=3)
    m.tris = 130


def Lantern(m):
    """A post 14 high with a lantern, at the roadside"""
    m.add(tube(curve([(0, 0, -1), (0.3, 0, 7), (-0.1, 0, 12.2), (0, 1.6, 14.4), (0, 2.6, 13.6)], 7), [0.6, 0.5, 0.45, 0.4, 0.34, 0.3, 0.25], 5), PLANK, low=PLANK_LOW, sharp=60)
    lamp(m, (0, 2.6, 11.4), 1.25, 1.2)
    m.add(rock((0, 0, 0.3), (2.6, 2.4, 1.6), 3, detail=1), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, sharp=40)
    m.tris = 95


def TinyLanterns(m):
    """A string of the tiny people's lanterns between two twigs: 20 long along X, 4 high"""
    for x in (-10, 10):
        m.add(tube([(x, 0, -0.8), (x * 1.02, 0.2, 2), (x, 0, 4.2)], 0.28, 4), PLANK_LOW)
    P = [(x, 0, 3.9 - 0.7 * math.sin((x + 10) / 20 * math.pi)) for x in np.linspace(-10, 10, 6)]
    m.add(tube(P, 0.09, 3), "#7a5a40")
    for i in range(4):
        x = -7.5 + i * 5
        m.glow(lathe([(0, -0.9), (0.7, -0.4), (0.8, 0.2), (0, 0.8)], (x, 0, 3.0 - 0.7 * math.sin((x + 10) / 20 * math.pi)), 5), LAMP)
    m.tris = 85
    m.shaded = 0.2


def Hoard(m):
    """What a squirrel family put aside for the winter: acorns as big as barrels, in a heap"""
    places = [(0, 0, 0), (8.5, 1, 0), (-4, 7.5, 0), (-6, -6, 0), (1.5, 1, 6.5), (5, -8, 0)]
    for i, (x, y, z) in enumerate(places):
        r = 4.4 + (i % 3) * 0.45
        turn = (75 + (i * 37) % 40, 0, i * 77)
        nut = lathe([(0, -r * 1.25), (r * 0.5, -r * 0.95), (r * 0.94, -r * 0.2), (r, r * 0.35)], sides=8)
        cup = lathe([(r * 1.08, r * 0.2), (r * 1.12, r * 0.55), (r * 0.7, r * 1.0), (r * 0.16, r * 1.12), (r * 0.14, r * 1.5), (0, r * 1.5)], sides=8)
        at = (x, y, z + r * 0.9)
        m.add(nut.moved(at, turn), "#d99a4c", top="#f6c672", low="#a8683a", sharp=70, patchy=0.06)
        m.add(rough_(cup, 1.5, 0.12, i).moved(at, turn), "#94683f", top="#8c6a4a", low="#63432b", sharp=50, patchy=0.15)
    m.add(leaf(arc((9, -6, 0.3), -0.6, 8, 1.6, 0.6, 4), [0.3, 2.4, 2.0, 0.1], 0.3, 0.15), "#e0852e", top="#ffc052", sharp=40)
    m.tris = 230


def TwigCamp(m):
    """Where the tiny woodcutters work: stacks of twigs, their hut, a saw and the fire they cook on. Front +Y."""
    for stack in range(2):
        x = -9 + stack * 15
        for i in range(3):
            side, high = (0, 3.1) if i == 2 else (i * 2.4 - 1.2, 1.1)
            log = tube([(x + side, -6, high), (x + side + 0.2, 0, high + 0.1), (x + side, 6, high)], 1.2, 6)
            skin = paint(log, WOOD if stack else "#a87650", top=WOOD_TOP, sharp=60)
            skin.C = mix(skin.C, linear(CUT), (np.abs(log.V[:, 1]) > 5.99) * (np.hypot(log.V[:, 0] - x - side, log.V[:, 2] - high) < 0.5) * 1.0)
            m.add(skin)
    hut(m, (-1.5, 15, 0), (7, 5.5, 4), 180)
    saw = sheet([(3.4, 13, 0.6), (10.4, 15.6, 3.6), (10.2, 15.7, 4.8), (3.2, 13.1, 1.6)], [(0, 1, 2, 3)], 0.2)
    m.add(saw, "#b8c2ca", top="#c4cace", sharp=25, patchy=0.05)
    for i in range(6):
        a = i * math.pi / 3
        m.add(rock((-1 + math.cos(a) * 1.7, -13 + math.sin(a) * 1.7, 0.3), (1.3, 1.2, 0.9), i, detail=1), ROCK, top=ROCK_TOP, low=ROCK_LOW, sharp=40, tris=16)
    m.glow(lathe([(0, 0.2), (0.9, 0.5), (0.6, 1.4), (0, 2.6)], (-1, -13, 0), 5), "#ffb054")
    m.tris = 265


# ---- the deeds


def Sawmill(m):
    """A bench as long as a golem's log (along X) and the sawyers' hut beside it, as high as a golem's ankle"""
    for s in (-1, 1):
        m.add(box((s * 9, 0, 2.5), (2.4, 9, 5), 0.3), WOOD, top=WOOD_TOP, low=DUSK, sharp=30)
    m.add(box((0, 0, 5.4), (26, 8, 1), 0.2), PLANK, top="#f0cb94", low=PLANK_LOW, sharp=30, patchy=0.1)
    m.add(box((0, 1, 6.2), (1.6, 3.6, 2.2), 0.2), ROOF, low=ROOF_LOW, sharp=30)
    hut(m, (-21, 3, 0), (11, 9, 8), 180)
    m.add(tube([(-18, 4, 11), (-18, 4.2, 15.5)], 1.0, 5), ROCK, top=ROCK_TOP, low=ROCK_LOW)
    m.tris = 200


def SawBlade(m):
    """Turns about X: 13 across, its middle at 0, 0, 0"""
    blade = lathe([(0, -0.3), (5.6, -0.3), (6.5, 0), (5.6, 0.3), (0, 0.3)], sides=14)
    r = np.hypot(blade.V[:, 0], blade.V[:, 1])
    a = np.arctan2(blade.V[:, 1], blade.V[:, 0])
    blade.V[:, :2] *= (1 - (r > 6) * 0.1 * (np.round(a / (2 * math.pi / 14)) % 2))[:, None]
    m.add(blade.moved(turn=(0, 90, 0)), "#aab1b8", top="#d2d8dc", sharp=25, patchy=0.05)
    m.add(lathe([(0, -0.6), (1.7, -0.6), (1.7, 0.6), (0, 0.6)], sides=7, turn=(0, 90, 0)), ROOF, patchy=0)
    m.tris = 70
    m.shaded = 0.2


def Cone(m):
    """A cone of the Elderwood pine, 5 high, its middle at 0, 0, 0"""
    cone = lathe([(0, -2.5), (1.2, -2.0), (1.7, -1.0), (1.3, -0.9), (1.6, 0.1), (1.15, 0.2), (1.3, 1.1), (0.8, 1.2), (0.7, 2.0), (0, 2.5)], sides=6)
    m.add(cone, "#c08044", top="#e2a45c", low="#8a5630", sharp=40, patchy=0.05)
    m.tris = 70
    m.shaded = 0.4


def Shy(m):
    """Who lives in the burrows: round, glowing, with two eyes that look to the front (+Y)"""
    m.glow(lathe([(0, -2.4), (1.8, -1.9), (2.5, -0.2), (2.0, 1.6), (0.9, 2.6), (0.5, 3.6), (0, 4.2)], (0, 0, 2.4), 8), "#ffffff")
    for s in (-1, 1):
        m.add(lathe([(0, -0.6), (0.5, 0), (0, 0.6)], (s * 0.9, 2.1, 3.0), 6), "#1c1a22", patchy=0)
        m.add(lathe([(0, 0), (0.5, 0.1), (0.3, 0.7), (0, 1.5)], (s * 1.1, 0, 4.2), 4, (0, s * 25, 0)), MOSS_TOP)
    m.tris = 130
    m.shaded = 0.2


def Burrow(m):
    """A mound of old leaves, 12 wide, with a dark door at the front"""
    mound = rough_(lathe([(6.4, -1), (5.6, 1.4), (3.4, 3.4), (0, 4)], sides=9), 4, 0.5, 2)
    m.add(mound, "#b08a48", top="#d0ac5c", low="#7a5a34", moss=MOSS, mossy=0.86, sharp=85, patchy=0.25)
    hollow(m, (0, 4.9, 1.5), 1.9, 90)
    m.add(lathe([(1.7, -0.2), (1.7, 0.3), (0, 0.35)], (0, 5.0, 1.5), 8, (-90, 0, 0)), "#3a2a20", patchy=0)
    m.add(leaf(arc((2, -1, 3.2), 0.4, 3.4, 1.0, 1.2, 4), [0.2, 1.1, 0.9, 0.05], 0.4, 0.1), "#e0852e", top="#ffc052", sharp=40)
    m.tris = 90


def Planks(m):
    """A stack of sawn planks, 9 across and 5 high"""
    for layer in range(3):
        for row in range(3):
            across = (0, 0, 90 * (layer % 2) + row * 2 - 2)
            at = (0, (row - 1) * 3.1, 0) if layer % 2 == 0 else ((row - 1) * 3.1, 0, 0)
            m.add(box(np.add(at, (0, 0, 0.8 + layer * 1.6)), (9.4 - row * 0.4, 2.7, 1.3), 0, across), PLANK if (row + layer) % 2 else "#cda06a", low=PLANK_LOW, top="#f0cb94", sharp=30)
    m.tris = 108
    m.shaded = 0.4


def SawFlag(m):
    """The sawyer's flag, 45 high, so that the pile is found from afar"""
    m.add(tube(curve([(0, 0, -1), (0.5, 0, 16), (-0.3, 0, 32), (0.2, 0, 44)], 5), np.linspace(1.0, 0.5, 5), 5), PLANK, low=PLANK_LOW, sharp=60)
    P = [(0.2, 0, 43), (4, 1.0, 42.4), (8, -0.8, 42.6), (13, 0.8, 41), (0.0, 0, 35), (4, 1.0, 34.6), (8, -0.8, 35.4), (13, 0.8, 34)]
    m.add(sheet(P, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], 0.4), ROOF, top=ROOF_TOP, sharp=60)
    lamp(m, (0.2, 0, 46), 1.6)
    m.tris = 70
