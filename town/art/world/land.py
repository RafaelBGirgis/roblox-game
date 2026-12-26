"""The shape of the land: rock faces and ledges that sit in steep slopes, banks, river stones and crest rocks."""
# set: WorldLand
from model import *

ROUGH = "CliffWall CliffProw CliffSteps CliffBand CliffTeeth FrostWall FrostProw FrostTeeth RedWall RedSteps RedBand Ledge Crest RiverStones StepStone StoneSpan BridgeHead IsleFloorIn IsleFloorOut IsleCover IsleRoot".split()  # rough stone in the game (Plaster), the rest is smooth
from nature import fitted

BEIGE = dict(colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, crack="#857a66", mossy=0.7)
SLATE = dict(colour="#94a5bd", top="#c3d2e4", low="#6d7f9b", moss="#f5f8fc", crack="#5f7190", mossy=0.62)
RED = dict(colour="#dd7447", top="#f7aa70", low="#b0513a", moss="#cfc456", crack="#9a4430", mossy=0.86)
TILT = 5.0


def face(blocks, seed, look, tris, stone=9.0, voxel=0.62, lean=0.0):
    """Rocks grown together and broken into fitted boulders. Front is +Y, the back lies in the hill."""
    rng = np.random.default_rng(seed)
    parts = []
    for at, size, s in blocks:
        turn = (rng.uniform(-TILT, TILT), rng.uniform(-TILT, TILT), rng.uniform(-2.5, 2.5) * TILT)
        parts.append(box(at, np.array(size) * 0.9, bevel=min(size) * 0.16, turn=turn, segments=2))
        parts.append(rock(at, np.array(size) * (0.8, 1.0, 0.86), s, cuts=22))
    m = fused(parts, voxel, 1)
    m = rough_(m, 10, 0.5, seed)
    if lean:
        m = bent(m, lean, 20)
    return fitted(m, stone, seed, tris, **look)[0]


def banded(mesh, pale="#e6b98c", dark="#8c3f30"):
    """Layers of the Red Steps, slightly wavy"""
    z = mesh.V[:, 2] + 0.7 * np.sin(mesh.V[:, 0] * 0.23 + mesh.V[:, 1] * 0.31)
    wave = np.sin(z * 0.85) * 0.5 + 0.5
    out = mesh.copy()
    out.C = out.C + (linear(pale) - out.C) * np.clip((wave - 0.55) * 4, 0, 0.75)[:, None]
    out.C = out.C + (linear(dark) - out.C) * np.clip((0.3 - wave) * 4, 0, 0.6)[:, None]
    return out


WALL = [((0, -1, 8), (30, 15, 19), 1), ((-13, 0, 5.5), (15, 13, 13), 2), ((13, 1, 6), (14, 14, 15), 3), ((3, 3.5, 2.5), (16, 12, 7), 4), ((-5, -2, 15), (14, 11, 7), 5)]
PROW = [((0, 0, 12), (17, 15, 27), 11), ((-8, -1, 6), (13, 13, 15), 12), ((7, 2, 4.5), (12, 12, 11), 13), ((1.5, 5, 2), (10, 8, 6), 14), ((2, -2, 23.5), (11, 10, 7), 15)]
STEPS = [((-8, -4, 9), (24, 12, 20), 21), ((6, 1, 5), (26, 14, 12), 22), ((-2, 6, 2), (22, 10, 6.5), 23), ((14, -3, 11), (12, 11, 12), 24)]
BAND = [((0, 0, 4), (26, 13, 10), 31), ((-17, 1, 3), (16, 12, 8.5), 32), ((17, -1, 4.5), (17, 12, 11), 33), ((7, 4, 1.5), (13, 8, 4.5), 34)]
TEETH = [((-6, 0, 9), (12, 11, 21), 41), ((5, 1, 6.5), (11, 11, 15), 42), ((12, -1, 3.5), (9, 9, 9), 43), ((-13, 2, 3), (9, 9, 8), 44), ((0, 4, 1.5), (14, 8, 5), 45)]


def piece(m, blocks, seed, look, tris=470, lean=0.0, bands=False):
    mesh = face(blocks, seed, look, tris, lean=lean)
    m.add(banded(mesh) if bands else mesh)
    m.tris = tris + 60
    m.reach = 7


def CliffWall(m):
    piece(m, WALL, 1, BEIGE, 500)


def CliffProw(m):
    piece(m, PROW, 2, BEIGE, 480, lean=1.6)


def CliffSteps(m):
    piece(m, STEPS, 3, BEIGE, 480)


def CliffBand(m):
    piece(m, BAND, 4, BEIGE, 400)


def CliffTeeth(m):
    piece(m, TEETH, 5, BEIGE, 460, lean=-1.8)


def FrostWall(m):
    piece(m, WALL, 6, SLATE, 480)


def FrostProw(m):
    piece(m, PROW, 7, SLATE, 470, lean=1.6)


def FrostTeeth(m):
    piece(m, TEETH, 8, SLATE, 440, lean=-1.8)


def RedWall(m):
    piece(m, WALL, 9, RED, 480, bands=True)


def RedSteps(m):
    piece(m, STEPS, 10, RED, 470, bands=True)


def RedBand(m):
    piece(m, BAND, 11, RED, 380, bands=True)


def Ledge(m):
    """A shelf that sticks out of a slope, mossy on top"""
    m.add(face([((0, 0, 1.5), (18, 11, 4.6), 61), ((-5, 2.5, -1.2), (10, 7, 4), 62), ((6, 1.5, -0.8), (8, 7, 3.4), 63)], 13, BEIGE, 290, stone=6.0, voxel=0.5))
    m.tris = 300
    m.reach = 4


def Crest(m):
    """Rounded rocks for the top of a hill"""
    parts = [ball((0, 0, 2.2), (6.5, 5.5, 4.6), 3), ball((5.5, 1.5, 1.2), (4.2, 3.8, 3.2), 3), ball((-5.2, -1, 1.4), (4.4, 4, 3.4), 3), ball((1, 4.4, 0.8), (3.2, 2.8, 2.2), 2), ball((-1.5, -4.2, 0.7), (3, 2.6, 2), 2)]
    m.add(fitted(rough_(fused(parts, 0.42, 2), 4, 0.35, 7), 5.4, 14, 300, **BEIGE)[0])
    m.tris = 340
    m.reach = 4


def BankLip(m):
    """A grassy lip that hangs over the water (+Y), earth and roots under it. Its foot is the water line."""
    turf = fused([ball((x, 0.6 + 0.5 * math.sin(i * 2.1), 1.9 + 0.25 * math.cos(i * 1.7)), (2.9, 3.3 + 0.5 * math.sin(i), 1.0), 2) for i, x in enumerate((-6, -3.2, -0.4, 2.6, 5.6))], 0.3, 2)
    m.add(rough_(turf, 2, 0.15, 2), "#64793c", top="#85944c", low="#4a6030", sharp=85, tris=130)
    earth = fused([rock((x, -1.0, 0.4), (5.2, 4.2, 3.4), 70 + i) for i, x in enumerate((-5.2, -1.6, 2.0, 5.4))], 0.34, 1)
    m.add(earth, "#8a6a4c", top="#a98a62", low="#4d3a2c", tris=110)
    for i, x in enumerate((-5.4, -2.2, 1.0, 4.4)):
        m.add(tube(curve([(x, 3.0, 1.9), (x + 0.3, 3.9, 1.3), (x + 0.1, 4.0, 0.3 - 0.3 * (i % 2))], 4), [0.34, 0.28, 0.08, 0.05], 4), "#86b848", low="#5c8f36")
    m.tris = 280
    m.reach = 2.5


def RiverStones(m):
    """Smooth stones in the shallows, wet and dark at the water line"""
    for i, (at, size) in enumerate((((0, 0, 0.7), (5.2, 4.2, 2.6)), ((4.2, 1.4, 0.3), (3.2, 2.8, 1.7)), ((-3.8, 1.8, 0.25), (3.0, 2.4, 1.5)), ((1.2, -3.4, 0.2), (2.6, 2.2, 1.3)), ((-2.6, -2.4, 0.1), (1.8, 1.6, 1.0)), ((6.4, -1.6, 0.1), (1.7, 1.5, 0.9)))):
        m.add(rough_(ball(at, (size[0] / 2, size[1] / 2, size[2] / 2), 2), 2, 0.12, i), ROCK, top=ROCK_TOP, low="#7f8d86", moss=MOSS, mossy=0.93, sharp=80, patchy=0.2, seed=i)
    m.tris = 230
    m.reach = 2


def StepStone(m):
    """One stepping stone: a flat top just over the water and a foot that goes down to the bed"""
    top = rock((0, 0, 0.1), (7.4, 6.6, 2.2), 81, cuts=20)
    foot = lathe([(0, -15), (2.6, -15), (2.9, -6), (3.2, -0.8), (0, -0.6)], sides=7)
    m.add(top, ROCK, top=ROCK_TOP, low="#7f8d86", moss=MOSS, mossy=0.9, tris=110)
    m.add(rough_(foot, 3, 0.3, 2), ROCK_LOW, low="#65736c")
    m.tris = 150
    m.reach = 2


# ---- bridges: spans of 20 studs, laid end to end along +Y (the front). 0 is the way on top; the feet go down to the bed


def arched(deck, spring, crown_, wide, span=20.0, pier=2.2, count=8):
    """A bridge's body: straight on top, one round arch under it, half a pier at each end"""
    y = np.r_[0.0, np.linspace(pier, span - pier, count + 1), span]
    t = (y - span / 2) / (span / 2 - pier)
    under = np.where(np.abs(t) <= 1.0001, spring + (crown_ - spring) * np.sqrt(np.clip(1 - t * t, 0, 1)), spring)
    V, T = [], []
    for k in range(len(y)):
        V += [(-wide, y[k], under[k]), (wide, y[k], under[k]), (wide, y[k], deck), (-wide, y[k], deck)]
    for k in range(len(y) - 1):
        a, b = k * 4, k * 4 + 4
        for q in range(4):
            r = (q + 1) % 4
            T += [(a + q, b + r, a + r), (a + q, b + q, b + r)]
    T += [(0, 1, 2), (0, 2, 3)] + [(len(V) - 4, len(V) - 2, len(V) - 3), (len(V) - 4, len(V) - 1, len(V) - 2)]
    m = Mesh(V, T)
    if (np.cross(m.V[m.T[:, 1]] - m.V[m.T[:, 0]], m.V[m.T[:, 2]] - m.V[m.T[:, 0]]) * (m.V[m.T].mean(1) - (0, span / 2, deck - 1))).sum() < 0:
        m.T = m.T[:, ::-1]
    return m


def StoneSpan(m):
    """Warm old stone, moss on the parapet, a cutwater at the pier"""
    rng = np.random.default_rng(6)
    m.add(arched(0.15, -5.2, -1.7, 6.0), "#a3947a", top="#c2b294", low="#7d705a", sharp=25)
    # voussoirs: the ring of the arch, a little proud of the wall
    for s in (-1, 1):
        for k in range(9):
            a = math.pi * (k + 0.5) / 9
            at = (s * 5.95, 10 - math.cos(a) * 8.2, -5.0 + math.sin(a) * 3.7)
            m.add(box(at, (0.7, 2.4, 1.5), 0, (math.degrees(math.atan2(3.7 * math.cos(a), 8.2 * math.sin(a))), 0, 0)), ROCK, top=ROCK_TOP, seed=k)
        y = 0.0
        while y < 19.5:  # the parapet, stone by stone
            long = min(rng.uniform(2.4, 3.8), 20 - y)
            m.add(box((s * 5.6, y + long / 2, 0.9 + rng.uniform(-0.1, 0.12)), (1.15, long * 0.97, 1.75), 0.14, (0, 0, rng.uniform(-1.5, 1.5))), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.86, seed=int(y * 7))
            y += long
    m.add(box((0, 0, -13), (11.4, 4.2, 16), 0.3), ROCK_LOW, top="#a3947a", low="#5c6a5c")
    m.add(box((0, 0, -13.4), (6.6, 6.6, 15), 0.3, (0, 0, 45)).moved(size=(1.5, 0.62, 1)), ROCK_LOW, low="#5c6a5c")
    m.tris = 490


def TimberSpan(m):
    """Broad planks on beams and piles, a rail on each side"""
    rng = np.random.default_rng(8)
    for i in range(10):
        m.add(box((rng.uniform(-0.2, 0.2), i * 2 + 1, 0.0), (rng.uniform(11.4, 12.4), 1.86, 0.5), 0, (rng.uniform(-0.6, 0.6), 0, rng.uniform(-1.2, 1.2))), "#8d7250", top="#b0946a", low="#6b5439", seed=i, sharp=30)
    for s in (-1, 1):
        m.add(box((s * 4.2, 10, -0.75), (0.8, 20, 1.0), 0), BARK_LOW)
        for y in (0, 10):
            foot = (s * 5.9, y, -21)
            m.add(tube([foot, (s * 5.7 + rng.uniform(-0.1, 0.1), y, 3.4 + rng.uniform(-0.2, 0.3))], [0.62, 0.46], 6), "#75583c", low="#4c5442", top="#8f7452")
        m.add(tube([(s * 5.72, 0, 2.7), (s * 5.72, 5, 2.5), (s * 5.72, 10, 2.7), (s * 5.72, 15, 2.5), (s * 5.72, 20, 2.7)], 0.24, 4), "#8d7250")
        m.add(tube([(s * 5.72, 0, 1.4), (s * 5.72, 20, 1.4)], 0.16, 4), "#8d7250")
    m.add(box((0, 0, -1.6), (13, 0.8, 0.9), 0), BARK_LOW)
    m.add(tube([(-5.8, 0, -9), (5.8, 0, -2)], 0.3, 4), BARK_LOW)
    m.tris = 420


def BridgeHead(m):
    """Where a bridge begins: a sill of stones with a low pillar on each side"""
    m.add(box((0, -1.2, -2.6), (13.4, 4.6, 5.4), 0.3), "#a3947a", top="#c2b294", low=ROCK_LOW)
    for s in (-1, 1):
        m.add(rock((s * 6.7, -1.0, 1.6), (2.9, 3.1, 6.4), 90 + s, cuts=20, detail=2), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, tris=70)
        m.add(rock((s * 8.3, 1.4, -1.0), (3.2, 4.4, 3.6), 94 + s, detail=2), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, tris=50)
    m.tris = 200


# ---- Battle Isle: the giants' old ring. Made in the isle's small studs; the middle is at 0, a sector lies to the front (+Y)

LIGHT = "#7fe6f2"
SIGNS = (
    [((-0.6, -1), (-0.6, 1)), ((-0.6, 1), (0.6, 0.3)), ((0.6, 0.3), (-0.6, -0.2))],
    [((0, -1), (0, 1)), ((0, 1), (-0.7, 0.3)), ((0, 1), (0.7, 0.3))],
    [((-0.6, -1), (-0.6, 1)), ((-0.6, 1), (0.6, 0.2)), ((0.6, 0.2), (0.6, -1))],
    [((-0.6, 1), (0.6, -1)), ((0.6, 1), (-0.6, -1))],
    [((0, 1), (0.7, 0)), ((0.7, 0), (0, -1)), ((0, -1), (-0.7, 0)), ((-0.7, 0), (0, 1))],
    [((0, -1), (0, 1)), ((0, 0.1), (0.7, 0.8)), ((0, 0.1), (-0.7, 0.8))],
)


def flags(m, inner, outer, wide, rows, seed, gap=1.5, tall=0.2):
    """Broad worn flagstones in a sector `wide` degrees wide: no two alike, none quite straight, moss grown wide between them and over some"""
    rng = np.random.default_rng(seed)
    edge = np.linspace(inner, outer, rows + 1)
    for row in range(rows):
        r0, r1 = edge[row], edge[row + 1]
        count = max(2, round(math.radians(wide) * (r0 + r1) / 2 / (r1 - r0) / 1.35))
        cuts = np.linspace(-wide / 2, wide / 2, count + 1) + (row % 2) * wide / count / 2
        cuts[1:-1] += rng.uniform(-0.2, 0.2, count - 1) * wide / count
        for k in range(count):
            a0, a1 = math.radians(cuts[k]), math.radians(cuts[k + 1])
            half, mid = (a1 - a0) * (r0 + r1) / 4, (a0 + a1) / 2
            deep, turn = (r1 - r0) / 2, rng.uniform(-0.05, 0.05)
            # Six corners round its middle, each worn away by a different amount
            rim = [(-1, -1), (rng.uniform(-0.3, 0.3), -1.02), (1, -1), (1, 1), (rng.uniform(-0.3, 0.3), 1.03), (-1, 1)]
            rim = [(x * (half - gap / 2) - rng.uniform(0, 0.9) * np.sign(x), y * (deep - gap / 2) - rng.uniform(0, 0.8) * np.sign(y)) for x, y in rim]
            h, tip = tall * rng.uniform(0.55, 1.0), rng.uniform(-0.05, 0.05, 2)
            V = []
            for down, inset in ((True, 1.0), (False, 0.95)):
                for x, y in rim:
                    x, y = x * inset, y * inset
                    x, y = x * math.cos(turn) - y * math.sin(turn), y * math.cos(turn) + x * math.sin(turn)
                    r = (r0 + r1) / 2 + y
                    V.append((r * math.sin(mid) + x * math.cos(mid), r * math.cos(mid) - x * math.sin(mid), -0.3 if down else h + tip[0] * x / half + tip[1] * y / deep))
            T = [(6, 6 + q, 7 + q) for q in range(1, 5)]
            for q in range(6):
                n = (q + 1) % 6
                T += [(q, n, n + 6), (q, n + 6, q + 6)]
            tone = rng.random()
            m.add(Mesh(V, T), "#a99c80" if tone < 0.42 else "#b7a98b" if tone < 0.86 else "#959a72", patchy=0.2, seed=seed * 9 + k, sharp=25)
    m.shaded = 0.15


def IsleFloorIn(m):
    """30 degrees of the paved ring round the middle"""
    flags(m, 42, 61.5, 30, 2, 5)
    m.tris = 260


def IsleFloorOut(m):
    """22.5 degrees of the outer one"""
    flags(m, 100, 117.5, 22.5, 1, 7)
    m.tris = 200


def IsleRunes(m):
    """45 degrees of the rune circle: three rings of smooth stone; what glows lies down in the two grooves between them, and three signs
    are cut into the broad one"""
    for r0, r1, top in ((62.2, 63.3, 0.17), (63.9, 71.1, 0.14), (71.7, 72.8, 0.17)):
        a = np.radians(np.linspace(-22.5, 22.5, 7))
        V = [(r * math.sin(x), r * math.cos(x), z) for x in a for r, z in ((r0, -0.3), (r0, top), (r1, top), (r1, -0.3))]
        T = []
        for k in range(6):
            for q in range(3):
                b = k * 4 + q
                T += [(b, b + 5, b + 1), (b, b + 4, b + 5)]
        m.add(Mesh(V, T), "#8e8268", patchy=0.15, sharp=20)
    for r0, r1 in ((63.2, 64.0), (71.0, 71.8)):  # the bottom of a groove, just over the floor
        a = np.radians(np.linspace(-22.5, 22.5, 7))
        V = [(r * math.sin(x), r * math.cos(x), 0.05) for x in a for r in (r0, r1)]
        T = [t for k in range(6) for t in ((k * 2, k * 2 + 1, k * 2 + 3), (k * 2, k * 2 + 3, k * 2 + 2))]
        m.glow(Mesh(V, T), LIGHT)
    for k, angle in enumerate((-15, 0, 15)):
        t = math.radians(angle)
        at, right, up = (67.5 * math.sin(t), 67.5 * math.cos(t), 0.14), (math.cos(t), -math.sin(t), 0), (math.sin(t), math.cos(t), 0)
        lines = SIGNS[k * 2 + (k == 1)]
        m.cut(lines, at, (0, 0, -1), right, up, 0.95, lift=0.03, size=2.5)  # the dark sides of the cut
        m.cut(lines, at, (0, 0, -1), right, up, 0.5, LIGHT, lift=0.08, size=2.5)
    m.shaded = 0
    m.tris = 160


def IsleCover(m):
    """Three blocks of a fallen gate, to hide behind; just as big as the solid boxes in World/Isle"""
    how = dict(top=ROCK_TOP, low=ROCK_LOW, moss="#76934a", mossy=0.8, sharp=30)
    for at, size, turn, seed in (((0, 0, 7.2), (17, 9, 18.6), (0, -2.9, 6.9), 1), ((10.5, -1, 3.9), (9, 8, 12.4), (0, 9.2, 28.6), 2), ((-9.5, 1, 1.6), (7, 7, 7), (-5.7, -5.7, -22.9), 3)):
        skin = fine(box((0, 0, 0), size, 0.9, segments=2), 0.55)
        m.add(rough_(rough_(skin, 5, 0.7, seed), 1.6, 0.16, seed + 9).moved(at, turn), ROCK, tris=150, seed=seed, **how)
    m.tris = 440


def IsleRoot(m):
    """What hangs under the isle: a crag that runs down to a point, moss on its shoulders"""
    parts = [rock((0, 0, -8), (62, 46, 34), 71, cuts=22), rock((-9, 3, -30), (38, 32, 40), 72, cuts=20), rock((8, -3, -44), (24, 22, 44), 73, cuts=20), rock((3, 0, -66), (12, 12, 34), 74, cuts=18)]
    skin = rough_(fused(parts, 1.7, 1), 11, 1.6, 7)
    m.add(skin, "#8f8068", top="#b3a486", low="#5f5546", moss="#76934a", mossy=0.6, sharp=24, tris=380)
    m.tris = 380
