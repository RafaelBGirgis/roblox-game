"""The Red Steps: wind-worn arches, hoodoos and buttes of banded red rock, and what the tiny people built between them."""
# set: WorldRedSteps
from model import *

STONE = "ArchA ArchB HoodooA HoodooB HoodooC Balanced Butte Bridge Painted Doorway Cairn Stairs Ramp Shelf Kiln".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise

RED = dict(colour="#e2683c", top="#f39a58", low="#c44c30", moss=MOSS_TOP, crack="#7c2c20", mossy=0.86)
PALE = dict(colour="#e2dccf", top="#fbf6ea", low="#b8b0a2", moss=MOSS_TOP, crack="#6d655a", mossy=0.85)
CLAY, CLAY_LOW, CLAY_TOP = "#e8915a", "#c4643e", "#ffc48a"
CREAM, TEAL, OCHRE, RUST, SOOT = "#fff0d2", "#2fb3ae", "#ffc648", "#ee5a48", "#4a3a42"
EMBER, WARM = "#ff7030", "#ffbe5c"
CACTUS, CACTUS_TOP, CACTUS_LOW = "#4fae58", "#a4dc62", "#2f8450"


def layers(V, period):
    """Where the layers of the Red Steps lie, slightly wavy: 1 in a pale band, -1 in a dark one, 0 between"""
    k = 2 * math.pi / period
    z = (V[:, 2] + 0.08 * period * np.sin(V[:, 0] * k * 0.27 + V[:, 1] * k * 0.36)) * k
    wave = 0.7 * np.sin(z) + 0.4 * np.sin(z * 0.43 + 1)
    return np.clip((wave - 0.28) * 5, 0, 1) - np.clip((-0.42 - wave) * 5, 0, 1)


def banded(mesh, period, pale="#ffe0a8", dark="#c23c30", at=None):
    """Cream and deep red bands over the orange rock; period: studs from one pale band to the next"""
    band = layers(mesh.V if at is None else at, period)
    out = mesh.copy()
    out.C = out.C + (linear(pale) - out.C) * np.clip(band, 0, 0.8)[:, None]
    out.C = out.C + (linear(dark) - out.C) * np.clip(-band, 0, 0.75)[:, None]
    return out


def worn(parts, voxel, stone, seed, joints=0.55, bump=(9, 0.7), look=RED, period=None, soft=2, ledge=1.0):
    """Rock grown together: fitted boulders at the foot, worn smooth and round further up"""
    base = rough_(fused(parts, voxel, soft), bump[0], bump[1], seed)
    cut, joint = stones(base, stone, crack=0.26, bulge=0.1, seed=seed)
    z = base.V[:, 2]
    tall = max(np.ptp(z), 1e-6)
    w = np.clip(1.2 - (z - z.min()) / (tall * joints), 0.1, 1)
    out = base.copy()
    out.V = base.V + (cut.V - base.V) * w[:, None]
    if look is not RED:
        return paint(out, joint=joint * w, seed=seed, sharp=62, **look)
    # Hard layers stand out, soft ones are worn in
    period = period or tall / 5.5
    N, at = out.normals(), out.V.copy()
    N[:, 2] = 0
    out.V = out.V + N * (layers(at, period) * 0.075 * period * ledge)[:, None]
    mesh = banded(paint(out, seed=seed, sharp=62, **{**RED, "moss": None}), period, at=at)
    crack = np.clip(joint * w * 1.15, 0, 1)[:, None]
    mesh.C += (linear(RED["crack"]) - mesh.C) * crack
    flat = np.clip((out.normals()[:, 2] - RED["mossy"]) * 7, 0, 0.9)[:, None]
    mesh.C += (linear(MOSS_TOP) - mesh.C) * flat
    return mesh


def lump(profile, at=(0, 0, 0), seed=0, squash=(1, 1), sides=14):
    m = lathe(profile, sides=sides)
    m.V[:, 0] *= squash[0]
    m.V[:, 1] *= squash[1]
    return m.moved(at, (0, 0, seed * 47))


def flag(at, long, high, turn=0):
    x, y, z = at
    return sheet([(0, 0, 0), (long * 0.5, 0.25, -0.1 * high), (long, 0, 0.1 * high), (long, 0, high * 0.8), (long * 0.5, 0.25, high * 0.95), (0, 0, high)], [(0, 1, 4, 5), (1, 2, 3, 4)], 0.12).moved(at, (0, 0, turn))


def pot(at, r, tall, sides=7):
    return lathe([(0, 0), (r * 0.6, 0), (r, tall * 0.4), (r * 0.8, tall * 0.8), (r * 0.5, tall * 0.9), (r * 0.6, tall), (0, tall * 0.95)], at, sides)


def collar(m, at, r, count, high, seed):
    """Fitted boulders round a foot, as on the golem: each its own crisp stone with moss on what lies flat"""
    for i in range(count):
        a = (i + 0.3 * math.sin(i * 2.7 + seed)) * 2 * math.pi / count
        tall = high * (1 + 0.35 * math.sin(i * 2.3 + seed))
        size = (r * 0.62, 2 * math.pi * r / count * 1.06, tall + 7)
        st = rock((0, 0, 0), size, 200 + seed * 10 + i, cuts=14, detail=2, rough=0.02).moved((at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, tall / 2 - 3.5), (0, 0, math.degrees(a)))
        colour, top = (("#e2683c", "#ffa45e"), ("#f6b06c", "#ffdca0"), ("#cc4c34", "#f08a54"))[(i * 2 + seed) % 3]
        m.add(st, colour, top=top, low="#a83c28", moss=MOSS_TOP, mossy=0.82, sharp=38, tris=22)


def arch(m, pts, radii, extra, seed, tris, feet):
    spine = tube(curve(pts, 26), np.interp(np.linspace(0, 1, 26), np.linspace(0, 1, len(radii)), radii), 10)
    spine.V[:, 1] *= 1.15
    m.add(worn([spine] + extra, 1.3, 14, seed, joints=0.5, bump=(12, 1.2), period=11), tris=tris)
    for side in (-1, 1):
        collar(m, (feet[0] if side < 0 else feet[1], 0), feet[2] if side < 0 else feet[3], 7 if side < 0 or feet[3] > 9 else 5, 10, seed + side + 1)
    m.tris = 900
    m.reach = 14


def ArchA(m):
    """A great round arch: the opening is 40 wide and 50 high, along X"""
    pts = [(-29, 0, -12), (-27, 0, 8), (-25, 1, 30), (-15, 0, 49), (2, -1, 57), (18, 0, 49), (25.5, 0, 30), (27, 1, 8), (30, 0, -12)]
    arch(m, pts, [10, 8.6, 7, 6, 5, 6.2, 7.4, 9, 10.5], [], 1, 370, (-28, 28.5, 10, 10.5))


def ArchB(m):
    """A leaning arch: a fat tower and a thin arm that reaches down to a low foot. Opening 40 wide, 50 high"""
    pts = [(-31, 0, -12), (-29, 0, 16), (-26, 1, 38), (-12, 0, 53), (6, -1, 55), (19, 0, 44), (24, 1, 24), (25, 0, 6), (27, 0, -12)]
    extra = [lump([(0, -12), (15, -12), (13, 14), (10, 36), (12, 50), (14, 58), (9, 64), (0, 65)], (-34, 0, 0), 3, (1, 0.9)), rock((-38, 3, 4), (22, 20, 20), 5, cuts=20), rock((30, 0, -2), (16, 16, 12), 6), rock((-36, 0, 66), (15, 13, 6), 7)]
    arch(m, pts, [11, 9.5, 8, 6, 4.6, 4.4, 5, 6.2, 7.4], extra[:1], 2, 370, (-33, 26, 14, 7.5))


def hoodoo(m, shapes, seed, tris, foot=0):
    m.add(worn(shapes, 0.9, 11, seed, joints=0.5, bump=(8, 0.9), period=9.5), tris=tris)
    collar(m, (foot, 0), 11 if foot else 9.6, 7, 8.5, seed)
    m.tris = 600
    m.reach = 10


def HoodooA(m):
    """Tall and thin under a wide, tilted mushroom head. 60 tall, 10 across the foot"""
    stem = lump([(0, -10), (12, -10), (10.5, 3), (7.6, 14), (5.4, 27), (4.6, 38), (5.6, 45), (0, 46)], seed=1)
    head = lump([(0, 43), (6, 43.5), (11.5, 47), (12.6, 51), (10.5, 56), (5.5, 59.6), (0, 60)], seed=2, squash=(1.08, 0.92)).moved((0.8, 0, 0), (0, 7, 0))
    hoodoo(m, [bent(stem, 2.2, 60), head.moved((2.2, 0, -0.4))], 11, 215)


def HoodooB(m):
    """Two that lean on each other, the small one with a cap of its own"""
    big = lump([(0, -10), (11, -10), (9.5, 4), (7.4, 16), (6.4, 30), (5.2, 41), (6.2, 47), (0, 48)], (-2, 0, 0), 3)
    head = lump([(0, 46), (7, 46.5), (10.4, 50), (10.8, 54.5), (7.5, 59), (0, 60)], (-2.6, 0.6, 0), 4, (1.15, 0.95))
    small = lump([(0, -10), (7.5, -10), (6, 6), (4.2, 16), (3.4, 25), (4.4, 28.5), (7.2, 31), (7, 34.5), (3.6, 37.4), (0, 38)], (8.6, -2.4, 0), 5)
    hoodoo(m, [big, head, small, rock((3, 5, 0), (14, 12, 10), 8)], 12, 250, 1.5)


def HoodooC(m):
    """Squat and fat, three shelves and a flat hat that sits askew"""
    body = lump([(0, -10), (13, -10), (11.5, 4), (9, 12), (10.6, 17), (8, 23), (6.6, 31), (8.8, 36), (6, 41), (5, 46), (0, 47)], seed=6, squash=(1, 0.88))
    hat = lump([(0, 45), (8, 45.6), (13.4, 49), (13.6, 53.4), (9, 58.4), (3, 60), (0, 60)], (-1.6, 0.8, 0), 7, (1, 0.86)).moved((0, 0, 3), (5, -6, 0))
    hoodoo(m, [body, hat], 13, 215)


def Balanced(m):
    """A boulder that only just stays up there. 10 across"""
    parts = [rock((0, 0, 3.4), (12.4, 10, 5.6), 21, cuts=22), rock((0.6, 0.4, 6.6), (9.6, 8.6, 4), 22), rock((-0.6, 0, 1.2), (7, 6.4, 2.8), 23)]
    m.add(worn(parts, 0.42, 4.2, 3, joints=1.6, bump=(3, 0.25), period=3.2).moved(turn=(0, 7, 0)))
    m.tris = 185
    m.reach = 3


def Butte(m):
    """A table mountain in steps, 40 in radius and 74 high, with somebody's hut and flag on top"""
    parts = [lump([(0, -16), (50, -16), (47, 4), (41, 20), (42.5, 26), (36, 44), (37, 50), (32, 66), (31, 72), (24, 74.6), (0, 74)], seed=1, squash=(1, 0.93), sides=18)]
    for i, (a, r, z, s) in enumerate(((0.4, 40, 2, 22), (2.3, 42, 0, 26), (4.1, 39, 4, 20), (5.4, 36, 24, 15), (1.4, 35, 26, 14), (3.2, 30, 50, 12))):
        parts.append(rock((math.cos(a) * r, math.sin(a) * r, z), (s * 1.3, s * 1.3, s * 1.5), 30 + i, cuts=20))
    m.add(worn(parts, 1.7, 21, 4, joints=0.6, bump=(18, 1.6), period=12.5), tris=380)
    collar(m, (0, 0), 45, 9, 19, 3)
    m.add(lathe([(0, 73.5), (4.6, 73.5), (4.4, 78), (0, 78)], (6, 4, 0), 8), CREAM, low="#e2c89a")
    m.add(lathe([(5.8, 77.6), (4.6, 80.6), (2, 82.8), (0, 83.4)], (6, 4, 0), 8), RUST, top="#ff8a70", sharp=80)
    m.add(box((6, 8.4, 75.4), (1.6, 0.5, 2.8), 0.1), SOOT)
    m.add(tube([(15, 6, 73), (15.2, 6, 87)], 0.45, 4), BARK)
    m.add(flag((15.2, 6, 82.6), 6, 3.8, 20), OCHRE)
    m.tris = 900
    m.reach = 16


def Bridge(m):
    """Rock that grew over the gorge: 157 long along X, the road 36 wide, thin in the middle. Its foot is the road's ends"""
    long, parts = 157.3, []
    for i in range(13):
        s = (i / 12) * 2 - 1
        thick = 10 + 30 * abs(s) ** 2.4
        parts.append(rock((s * long / 2, 0, 3.0 * (1 - s * s) - thick / 2 - 0.6), (long / 12 + 9, 42 + 3 * math.sin(i * 2.2), thick), 40 + i, cuts=18))
    # The road itself: level from edge to edge, so that nobody walks on air
    for i in range(13):
        s = (i / 12) * 2 - 1
        parts.append(box((s * long * 0.49, 0, 3.4 * (1 - s * s) - 3.2), (long / 12 + 4, 39, 7.6), 1))
    for side in (-1, 1):
        parts.append(rock((side * long * 0.47, 0, -26), (30, 44, 44), 60 + side, cuts=22))
    under = worn(parts, 1.5, 12, 5, joints=3, bump=(14, 0.8), period=10)
    flat = under.V[:, 2] > 3.4 * (1 - (under.V[:, 0] / (long / 2)) ** 2) + 0.2
    under.V[flat, 2] = (3.4 * (1 - (under.V[:, 0] / (long / 2)) ** 2) + 0.2)[flat]
    m.add(under, tris=640)
    for side in (-1, 1):
        for i in range(7):
            s = i / 3 - 1
            high = 4.2 + 1.6 * math.sin(i * 1.9 + side)
            at = (s * long * 0.47, side * 17.2, 3.4 * (1 - s * s))
            m.add(rock((at[0], at[1], at[2] + high / 2 - 1.2), (4.4, 3.8, high + 2.4), 70 + i + side, cuts=12, detail=2), "#ffcb92", top="#ffe8bc", low="#d98050", tris=30)
            if i % 3 == 0:
                m.add(tube([(at[0], at[1], at[2] + high - 0.2), (at[0], at[1], at[2] + high + 1.2)], 0.4, 4), BARK)
                m.glow(lump([(0, 0), (1.1, 0.5), (1.3, 1.6), (0.7, 2.7), (0, 3)], (at[0], at[1], at[2] + high + 1), sides=4), WARM)
    m.tris = 450
    m.reach = 12



def Charcoal(m):
    """A charcoal heap that burns slowly under its crust. 12 across"""
    heap = rough_(fused([lump([(0, -0.5), (6.2, -0.5), (5.6, 1.6), (3.6, 4), (1.4, 5), (0, 5.1)], seed=1, sides=10), ball((3.4, 1, 0.4), 2.2, 1), ball((-2.6, -2.6, 0.2), 2, 1)], 0.4, 2), 2, 0.3, 4)
    mesh, joint = stones(heap, 2.6, crack=0.12, bulge=0.1, seed=3)
    m.add(mesh, "#6a5662", top="#8f7a80", low="#4c3a44", joint=joint, crack="#e0502a", sharp=60)
    for a, z, r in ((0.5, 1.2, 0.9), (2.6, 2.6, 0.7), (4.4, 1.8, 0.6)):
        w = 5.4 - z * 0.75
        m.glow(ball((math.cos(a) * w, math.sin(a) * w, z), (r, r, r * 0.6), 1), EMBER if z != 2.6 else WARM)
    m.tris = 90
    m.reach = 3


def SunOven(m):
    """The Sun Oven: a clay dome 50 tall behind its mouth (front, +Y), rays of the sun round the mouth, chimney, the
    loaf on its shovel, sacks and a table"""
    plinth = lump([(0, -4), (37, -4), (36, 2), (33, 3.4), (32.5, 5.6), (0, 5.6)], (0, -12, 0), sides=20)
    dome = lump([(0, 3), (30.5, 3), (31, 14), (27, 30), (18, 41), (8, 45.6), (0, 46)], (0, -12, 0), 1, sides=20)
    belt = lump([(0, 13), (31.4, 13), (31.8, 16.6), (0, 17)], (0, -12, 0), sides=20)
    porch = box((0, 13, 14), (27, 13, 23), 4, segments=3)
    brow = ball((0, 17, 26), (15, 7, 6), 2)
    chimney = lump([(0, 38), (5.4, 38), (4.8, 51), (6.2, 52), (6, 54), (0, 54)], (5, -20, 0), sides=10)
    skin = rough_(fused([plinth, dome, belt, porch, brow, chimney], 1.1, 2), 9, 0.6, 3)
    hollow = skin.V
    inside = (np.abs(hollow[:, 0]) < 10.5 * np.sqrt(np.clip(1 - ((hollow[:, 2] - 5) / 19) ** 2, 0, 1))) & (hollow[:, 1] > 16) & (hollow[:, 2] > 5)
    skin.V[inside, 1] -= 5
    mesh = paint(skin, CLAY, top=CLAY_TOP, low=CLAY_LOW, moss=MOSS_TOP, mossy=0.9, sharp=70)
    mesh.C[inside] = linear(SOOT)
    m.add(mesh, tris=900)
    for i in range(9):
        a = math.pi * i / 8
        m.add(rock((math.cos(a) * 12.6, 19.6, 12 + math.sin(a) * 12.6), (5.6, 4.6, 5.6), 80 + i, cuts=12, detail=2).moved(), CREAM if i % 2 == 0 else CLAY_LOW, top="#f6ecd4" if i % 2 == 0 else CLAY, tris=28)
        if 0 < i < 8:
            long = 10 if i % 2 == 0 else 6.5
            ray = lathe([(0, 0), (1.9, 0.3), (1.2, long * 0.6), (0, long)], sides=5)
            ray.V[:, 1] *= 0.6
            m.add(ray.moved((math.cos(a) * 16.5, 17.6 - abs(math.cos(a)) * 5, 12.5 + math.sin(a) * 16.5), (0, 90 - math.degrees(a), 0)), OCHRE, top="#f4d27a", sharp=30)
    m.glow(ball((0, 17, 6.6), (9, 2.4, 1.8), 1), EMBER)
    for i in range(6):
        m.glow(lathe([(0, 0), (1.5, 0.6), (1.1, 2.4), (0, 4.4 + i % 2 * 1.6)], (-8 + i * 3.2, 17.5, 7), 5, (0, (i - 2.5) * 6, 0)), WARM if i % 2 == 0 else EMBER)
    for i in range(3):
        m.add(tube([(-9 + i * 2, 20, 6.2), (4 + i * 2, 19.5, 8.6 + i)], 0.9, 5), BARK_LOW)
    # the loaf on its shovel
    turn = (0, 0, -28)
    peel = merged(box((0, 0, 0.6), (34, 19, 1.5), 0.5), box((-25, 0, 0.8), (18, 3.4, 1.5), 0.5)).moved((-27, 25, 0), turn)
    m.add(peel, BARK, top="#c8945c", low=BARK_LOW, tris=60)
    loaf = rough_(fused([ball((0, 0, 6.6), (17, 8, 7), 3)], 0.8, 2), 4, 0.4, 2)
    crust = paint(loaf, "#eaa044", top="#ffc66a", low="#c4702e", sharp=85)
    for cut in (-1, 0, 1):
        d = np.abs((crust.V[:, 0] - cut * 6.6) * 0.9 + crust.V[:, 1] * 0.45)
        crust.C += (linear("#f6dca0") - crust.C) * (np.clip(1 - d / 1.3, 0, 1) * (crust.V[:, 2] > 9.5))[:, None]
    m.add(crust.moved((-27, 25, 0), turn), tris=220)
    for i in range(5):
        s = 2.8 + 1.2 * abs(math.sin(i * 1.7))
        sack = lump([(0, 0), (s * 0.9, 0.2), (s, s * 0.7), (s * 0.55, s * 1.35), (s * 0.25, s * 1.5), (s * 0.4, s * 1.75), (0, s * 1.65)], (27 + i % 3 * 5, 22 - (i + 1) * 5, 0), i, sides=7)
        m.add(sack, CREAM, top="#f8f0dc", low="#b5a583", tris=40)
    m.add(merged(box((23, 30, 4), (15, 8, 1.2), 0.3), box((17, 30, 1.8), (1.4, 6, 4), 0.2), box((29, 30, 1.8), (1.4, 6, 4), 0.2)), BARK, top="#c8945c", low=BARK_LOW)
    for i in range(3):
        m.add(ball((18.6 + i * 4.4, 30, 5.6), (2, 2, 1.4), 1), "#f0dcae", low="#cfae74", tris=30)
    m.tris = 700
    m.reach = 10


def Vent(m):
    """A hole that breathes: a rim of dark stones round a glow. 10 across"""
    for i in range(7):
        a = i * 0.9 + 0.2 * math.sin(i * 3)
        s = 3.4 + 1.2 * math.sin(i * 2.1)
        m.add(rock((math.cos(a) * 4.1, math.sin(a) * 4.1, 0.5 + 0.2 * s), (s * 1.2, s, s * 0.8 + 0.6), 90 + i, cuts=12, detail=2).moved(turn=(0, 0, math.degrees(a))), "#d2583a", top="#f79a5c", low="#a03c2a", moss="#ffd850", mossy=0.9, tris=30)
    m.glow(lathe([(0, 1.0), (3.4, 1.0), (2.6, 0.2), (0, 0)], sides=8), EMBER)
    m.tris = 165
    m.reach = 3


def Puff(m):
    """Steam or smoke, 4 across; made see-through in the game"""
    m.add(crown((0, 0, 0), (2, 2, 1.7), seed=4, lumps=7, lump=0.5, voxel=0.2), "#f4ece6", top="#ffffff", low="#d8ccc6", sharp=85, patchy=0.03)
    m.tris = 80
    m.shaded = 0.2


def cactus(m, limbs, flowers, tris):
    parts = []
    for pts, r in limbs:
        parts.append(tube(curve(pts, 7), r, 8))
        parts.append(ball(pts[-1], r * 1.02, 1))
    skin = fused(parts, 0.3, 2)
    a = np.arctan2(skin.V[:, 1], skin.V[:, 0])
    mesh = paint(skin, CACTUS, top=CACTUS_TOP, low=CACTUS_LOW, sharp=80)
    m.add(mesh, tris=tris)
    for i, (at, r) in enumerate(flowers):
        m.add(lathe([(0, 0), (r, r * 0.5), (r * 1.2, r * 1.1), (0, r * 0.7)], at, 6), ("#ff7aa2", "#ffd24a", "#f6ece2")[i % 3], patchy=0)


def Cactus(m):
    """24 tall, two arms that wave"""
    cactus(m, [([(0, 0, -1.5), (0.3, 0, 8), (-0.2, 0, 16), (0.4, 0, 24)], 2.0), ([(0, 0, 9.5), (4.4, 0.4, 9.2), (6, 0.6, 12), (5.8, 0.4, 17.6)], 1.45), ([(0, 0, 13), (-3.8, -0.5, 13), (-5.2, -0.6, 15.6), (-5.6, -0.4, 19.4)], 1.3)], [((5.8, 0.4, 19), 0.9), ((0.4, 0, 25.6), 1.0), ((-5.6, -0.4, 20.6), 0.7)], 200)
    m.tris = 170



def Shadecap(m):
    """Our own plant: a pale bent stalk with a wide flat cap. 22 tall; white to be tinted"""
    stalk = tube(curve([(0, 0, -1.5), (0.6, 0, 6), (2.6, 0.4, 13), (3.4, 0.6, 20.6)], 7), [1.7, 1.4, 1.2, 1.05, 1.0, 1.1, 1.3], 7)
    m.add(stalk, "#eee2c8", low="#b9a98a", sharp=80)
    cap = lathe([(0, 20.2), (6, 19.6), (10.2, 19.4), (10.6, 20.4), (8, 22.2), (4, 23.4), (0, 23.8)], sides=11)
    cap = rough_(cap, 5, 0.5, 2).moved((3.4, 0.6, 0)).moved(turn=(0, 7, 0))
    m.add(cap, "#efe6d4", top="#ffffff", low="#b5a58d", sharp=80)
    m.tris = 125
    m.reach = 6


def RedGrass(m):
    """A low patch of red grass, 12 across, with tussocks and pale seed plumes"""
    mound = rough_(ball((0, 0, -0.3), (6, 5.6, 0.9), 2), 3, 0.25, 1)
    m.add(mound, "#e8403c", top="#ff7c64", low="#c22c38", sharp=85, tris=50)
    rng = np.random.default_rng(5)
    for i in range(13):
        a, r = i * 2.4, 1 + 3.6 * ((i * 0.37) % 1)
        lean = rng.uniform(-18, 18, 2)
        h = rng.uniform(1.8, 3.2)
        blade = lathe([(0.55, 0), (0.3, h * 0.6), (0, h)], sides=3).moved((math.cos(a) * r, math.sin(a) * r, 0.2), (lean[0], lean[1], i * 50))
        m.add(blade, "#f04a42", top="#ff9c84", low="#c22c38")
        if i % 4 == 0:
            tip = np.array((math.cos(a) * r, math.sin(a) * r, 0.2))
            m.add(tube([tip, tip + (lean[1] * 0.03, -lean[0] * 0.03, h + 1.6)], 0.08, 3, False), "#d98a8c")
            m.add(ball(tip + (lean[1] * 0.03, -lean[0] * 0.03, h + 1.9), (0.32, 0.32, 0.6), 1), "#f6e4bc", tris=12, patchy=0)
    m.tris = 120
    m.reach = 2


def Cushion(m):
    """A round green cushion in bloom, half in the ground. 12 across"""
    c = rough_(fused([ball((0, 0, 0.5), (6, 5.6, 3.6), 2), ball((3.6, 2, 0.2), 2.8, 1), ball((-3.4, -2.4, 0), 2.6, 1)], 0.5, 2), 2.5, 0.3, 3)
    mesh = paint(c, "#52b884", top="#a2e08e", low="#36875c", sharp=85)
    spots = _noise(mesh.V, 1.1, 9)
    mesh.C += (linear("#f8e6ea") - mesh.C) * np.clip((spots + 0.12) * 6, 0, 0.95)[:, None] * np.clip(mesh.V[:, 2:3] / 2.5, 0, 1)
    m.add(mesh)
    m.tris = 100
    m.reach = 3


def Hanging(m):
    """A garden on a ledge that sticks out of the gorge's wall: front (+Y) hangs over the gorge. Foot = top of the ledge"""
    ledge = worn([rock((0, 2, -1.6), (24, 20, 5), 50, cuts=20), rock((1, -4, -4.6), (17, 15, 5), 51)], 0.6, 6, 6, joints=3, bump=(4, 0.3), period=3.4)
    m.add(ledge, tris=130)
    c = rough_(fused([ball((0, 4, 1), (6.4, 5.6, 3.6), 2), ball((-5, 1, 0.6), 3, 1), ball((5, 2, 0.4), 2.6, 1)], 0.5, 2), 2.5, 0.3, 3)
    m.add(c, "#52b884", top="#a8e28a", low="#36875c", sharp=85, tris=70)
    for i, (x, y, long) in enumerate(((-8, 7, 14), (0.6, 11, 19), (8.4, 6, 12), (-3.6, 10.4, 9))):
        pts = [(x, y - 1.5, 0.4), (x * 1.04, y + 0.6, -1), (x * 1.06, y + 0.9, -long * 0.5), (x * 1.02 + 0.5, y + 0.5, -long)]
        m.add(tube(curve(pts, 5), [0.6, 0.55, 0.45, 0.4, 0.2], 4), LEAF, top=LEAF_TOP, low=LEAF_LOW)
        for k in range(3):
            p = curve(pts, 9)[3 + k * 2]
            m.add(ball(p + (0.3, 0.5, 0), (0.9, 0.5, 0.8), 1), LEAF_TOP, tris=10)
        if i != 1:
            m.add(ball((pts[-1][0], pts[-1][1], pts[-1][2] - 0.6), 1.2, 1), ("#ff7aa2", "#ffd24a", "#f6ece2")[i % 3], tris=16, patchy=0)
    m.add(ball((0, -7.2, 3), (2.4, 1.2, 3.2), 1), SOOT, tris=20, patchy=0)
    m.add(tube([(7, -3, 0), (7.1, -3, 3.4)], 0.25, 4), BARK)
    m.glow(ball((7.1, -3, 4.2), 1.0, 1).moved(), WARM)
    m.tris = 235
    m.reach = 5


def Painted(m):
    """A boulder the tiny people painted in rings, the pot it came out of and a small one that got the rest. 12 across"""
    b = rough_(ball((0, 0, 4.4), (6, 5.6, 5.2), 3), 5, 0.5, 2)
    mesh = paint(b, "#f6b476", top="#ffd9a4", low="#d07848", sharp=80)
    for z, w, c in ((2.4, 0.9, TEAL), (5.4, 0.8, OCHRE), (7.6, 0.5, RUST)):
        zz = mesh.V[:, 2] + 0.3 * np.sin(np.arctan2(mesh.V[:, 1], mesh.V[:, 0]) * 3)
        mesh.C += (linear(c) - mesh.C) * np.clip((w - np.abs(zz - z)) * 4, 0, 0.95)[:, None]
    m.add(mesh, tris=200)
    small = paint(ball((8.4, 3, 1.4), (2.4, 2.2, 2), 2), "#f6b476", low="#d07848", sharp=80)
    small.C += (linear(TEAL) - small.C) * np.clip((small.V[:, 2:3] - 1.5) * 3, 0, 0.95)
    m.add(small, tris=40)
    m.add(pot((-7.6, 4, 0), 1.5, 2.4), SOOT, top="#7a6670")
    m.add(lathe([(0, 2.3), (0.9, 2.35), (0, 2.45)], (-7.6, 4, 0), 6), TEAL, patchy=0)
    m.tris = 170
    m.reach = 4


def Doorway(m):
    """A doorway carved in a cliff, 17 tall; front (+Y) looks away from the rock, which is part of it"""
    h = 17
    mass = worn([rock((0, -0.4 * h, 0.42 * h), (0.98 * h, 0.9 * h, 1.3 * h), 61, cuts=24), rock((-0.3 * h, -0.3 * h, 0.2 * h), (0.6 * h, 0.7 * h, 0.7 * h), 62), rock((0.34 * h, -0.34 * h, 0.16 * h), (0.5 * h, 0.7 * h, 0.6 * h), 63)], 0.55, 5.5, 7, joints=3, bump=(5, 0.3), period=4.5)
    m.add(mass, tris=230)
    carved = dict(colour="#ffcb92", top="#ffe8bc", low="#d98050", sharp=30)
    for side in (-1, 1):
        m.add(box((side * 0.25 * h, 0.07 * h, 0.38 * h), (0.12 * h, 0.14 * h, 0.8 * h), 0.5, (0, side * 2, 0), 2), **carved)
        m.glow(lump([(0, 0), (0.05 * h, 0.03 * h), (0.05 * h, 0.13 * h), (0, 0.17 * h)], (side * 0.37 * h, 0.05 * h, 0.54 * h), sides=4, squash=(1, 0.5)), WARM)
    arc = tube(curve([(-0.3 * h, 0.08 * h, 0.76 * h), (-0.16 * h, 0.08 * h, 0.9 * h), (0, 0.08 * h, 0.95 * h), (0.16 * h, 0.08 * h, 0.9 * h), (0.3 * h, 0.08 * h, 0.76 * h)], 7), 0.07 * h, 6)
    m.add(arc, **carved)
    m.add(ball((0, 0.045 * h, 0.4 * h), (0.19 * h, 0.03 * h, 0.44 * h), 2), "#6a3238", patchy=0, tris=40)
    m.glow(ball((0, 0.13 * h, 0.7 * h), 0.05 * h, 1), WARM)
    for step in range(3):
        m.add(box((0, (0.2 + step * 0.13) * h, (-0.03 - step * 0.05) * h), ((0.6 + step * 0.14) * h, 0.17 * h, 0.1 * h), 0.3, segments=2), **carved)
    m.add(flag((0.5 * h, 0.1 * h, 0.34 * h), 0.16 * h, 0.4 * h), TEAL)
    m.tris = 250
    m.reach = 5


def Camp(m):
    """Where the tiny people cook: a striped awning (behind), a pot over the fire (front), jars and a flag"""
    cols = (TEAL, CREAM)
    for i in range(5):
        x = (i - 2.5) * 2.8
        strip = sheet([(x, -9.4, 7.2), (x + 2.8, -9.4, 7.2), (x + 2.8, -5, 8.2 - 0.5 * math.sin(i)), (x + 2.8, -0.6, 8.9), (x, -0.6, 8.9), (x, -5, 8.2 - 0.5 * math.sin(i + 1))], [(0, 1, 2, 5), (5, 2, 3, 4)], 0.15)
        m.add(strip, cols[i % 2], low="#1f8c8a" if i % 2 == 0 else "#e0c89c", patchy=0.04)
    for sx in (-6.6, 6.6):
        for y, top in ((-1, 9), (-9, 7.3)):
            m.add(tube([(sx, y, -1), (sx * 0.98, y, top)], 0.3, 4), BARK, low=BARK_LOW)
    m.add(lathe([(0, 1.6), (2.2, 1.6), (2.9, 3.2), (2.7, 5), (2.2, 5.9), (2.5, 6.1), (2.2, 6.3), (0, 6)], (0, 5, 0), 9), SOOT, top="#7a6670", sharp=70)
    m.add(lathe([(0, 6.1), (2.1, 6.2), (0, 6.5)], (0, 5, 0), 7), "#e2b25a", patchy=0)
    for i in range(3):
        a = i * 2.1
        m.add(tube([(math.cos(a) * 3.6, 5 + math.sin(a) * 3.6, 0), (-math.cos(a) * 0.5, 5 - math.sin(a) * 0.5, 7.6)], 0.2, 4), BARK_LOW)
    m.glow(lathe([(0, 0), (1.7, 0.3), (1.1, 1.3), (0, 2.2)], (0, 5, 0), 6), EMBER)
    for i in range(3):
        s = 1.3 + 0.35 * i
        m.add(pot((-7 + (i + 1) * 2.6, -7, 0), s, s * 1.8), CLAY, top=CLAY_TOP, low=CLAY_LOW, seed=i)
    m.add(tube([(9, 2, -1), (9.2, 2, 14)], 0.3, 4), BARK)
    m.add(flag((9.2, 2, 10.8), 5, 3), OCHRE)
    m.tris = 255
    m.reach = 4


def Cairn(m):
    """A heap of three stones with a lamp on a post and a little flag, 20 tall. Pale: tinted to its land"""
    z = -1.5
    for i in range(3):
        s = 8.4 - i * 2.1
        high = s * 0.62
        st = rock((0.4 * math.sin(i * 2), 0.4 * math.cos(i * 3), z + high / 2), (s, s * 0.88, high + 0.5), 20 + i, cuts=16, detail=2).moved(turn=(0, 0, i * 50))
        m.add(st, PALE["colour"], top=PALE["top"], low=PALE["low"], moss=MOSS_TOP, mossy=0.85, tris=60)
        z += high - 0.2
    m.add(tube([(0, 0, z - 0.5), (0.2, 0, z + 9)], 0.35, 4), BARK, low=BARK_LOW)
    m.add(flag((0.2, 0, z + 6.2), 4.8, 2.6, 12), RUST)
    m.glow(lump([(0, 0), (1.2, 0.5), (1.4, 1.8), (0.8, 3), (0, 3.3)], (0.1, 0, z + 2.8), sides=4), WARM)
    m.tris = 160
    m.reach = 4


def Stairs(m):
    """Steps cut for tiny people: from the foot up 20 and 27 forward (+Y), with three lamps"""
    for i in range(9):
        y, z = (i + 0.5) * 3, (i + 0.5) * 20 / 9
        w = 6 + 1.2 * math.sin(i * 2.3)
        st = box((0.3 * math.sin(i * 1.7), y, z - 3.2), (w, 3.7, 7.4), 0.5, (0, 0, 3 * math.sin(i * 3.1)), 2)
        m.add(st, "#ffcb92" if i % 2 == 0 else "#f5ae74", top="#ffe8bc", low="#d98050", sharp=35, tris=28)
        if i % 4 == 0:
            m.add(tube([(3.2, y, z), (3.25, y, z + 4)], 0.25, 4), BARK)
            m.glow(lump([(0, 0), (0.7, 0.3), (0.8, 1.1), (0, 1.8)], (3.25, y, z + 3.8), sides=4), WARM)
    m.tris = 170
    m.reach = 3



def Ramp(m):
    """A road of slabs, 36 wide and 60 long along +Y, on a bed of rock; boulders along its edges. Pale: tinted"""
    deck = box((0, 30, -2.4), (36, 60, 6), 1.2, segments=2)
    bed = box((0, 30, -6.6), (31, 57, 5), 1.5, segments=2)
    skin = rough_(fine(merged(deck, bed), 1.5), 7, 0.25, 2)
    skin.V[:, 2] = np.minimum(skin.V[:, 2], 0.6)
    mesh = paint(skin, PALE["colour"], top=PALE["top"], low=PALE["low"], sharp=40)
    gap = np.abs(((mesh.V[:, 1] + 3 * np.sin(mesh.V[:, 0] * 0.2)) % 12) - 6) < 0.8
    mesh.C[gap & (mesh.V[:, 2] > 0.3)] *= 0.72
    m.add(mesh, tris=230)
    for side in (-1, 1):
        for i in range(4):
            s = 3 + 1.6 * abs(math.sin(i * 2.4 + side))
            m.add(rock((side * 17.2, 5 + i * 15 + 4 * math.sin(i * 1.3 + side), s * 0.25), (s, s * 1.2, s), 70 + i * 2 + side, cuts=12, detail=2), PALE["low"], top=PALE["colour"], low="#857d70", moss=MOSS_TOP, mossy=0.85, tris=26)
    m.tris = 215
    m.reach = 4


def Pier(m):
    """A pier of fitted stones under a ramp: 27 wide, 9 deep, 30 high. Pale: tinted"""
    body = box((0, 0, 15), (27, 9, 31), 1.5, segments=2)
    body.V[:, :2] *= (1.22 - 0.22 * np.clip(body.V[:, 2:3] / 30, 0, 1))
    mesh, joint = stones(rough_(fine(body, 0.9), 6, 0.4, 3), 6.5, seed=4)
    m.add(mesh, PALE["colour"], top=PALE["top"], low=PALE["low"], moss=MOSS_TOP, joint=joint, crack=PALE["crack"], sharp=50)
    m.tris = 140
    m.reach = 6


def Shelf(m):
    """Low layered rock the ground lost a bit of: three shelves, 24 across"""
    parts = [lump([(0, -2), (12.5, -2), (12, 1.2), (10.6, 1.7), (0, 1.7)], seed=1, squash=(1, 0.84), sides=11), lump([(0, 1), (8.6, 1.2), (8.2, 3.4), (7, 3.9), (0, 3.9)], (2.2, -1.2, 0), 2, (1, 0.8), 10), lump([(0, 3), (5, 3.4), (4.6, 5.4), (3.4, 5.8), (0, 5.8)], (4, -2.6, 0), 3, (1, 0.8), 8)]
    m.add(worn(parts, 0.55, 5.5, 8, joints=3, bump=(5, 0.3), period=2.3, soft=1))
    m.tris = 145
    m.reach = 4


def Track(m):
    """Rails on sleepers, 10 long along +Y"""
    for i in range(4):
        m.add(box((0.1 * math.sin(i * 2), 1.25 + i * 2.5, 0.3), (3.6, 0.9, 0.6), 0.12, (0, 0, 4 * math.sin(i * 3))), BARK, low=BARK_LOW, top="#8a6a4c")
    for sx in (-1.1, 1.1):
        m.add(box((sx, 5, 0.75), (0.3, 10.2, 0.35), 0.06), "#6f7078", top="#a0a2ac")
    m.tris = 90
    m.shaded = 0.3


def Kiln(m):
    """A beehive kiln, 12 across and 10.5 tall with its chimney; the mouth looks to the front. The fire is Embers"""
    r = 6
    dome = lump([(0, -1), (r * 1.02, -1), (r * 1.04, r * 0.35), (r * 0.86, r * 0.9), (r * 0.5, r * 1.24), (r * 0.3, r * 1.34), (r * 0.34, r * 1.72), (r * 0.2, r * 1.74), (0, r * 1.6)], seed=2, sides=14)
    belt = lathe([(0, 2.6), (r * 1.09, 2.6), (r * 1.06, 3.5), (0, 3.6)], sides=14)
    skin = rough_(fused([dome, belt, ball((0, r * 0.86, r * 0.3), (r * 0.52, r * 0.4, r * 0.54), 2)], 0.4, 2), 3, 0.35, 1)
    mesh = paint(skin, CLAY, top=CLAY_TOP, low=CLAY_LOW, sharp=75)
    ring = np.clip(1 - np.abs(mesh.V[:, 2] - 3.1) * 1.4, 0, 0.9)[:, None]
    mesh.C += (linear(CREAM) - mesh.C) * ring
    m.add(mesh, tris=170)
    m.add(ball((0, r * 1.19, r * 0.3), (r * 0.32, r * 0.14, r * 0.38), 1), SOOT, patchy=0, tris=30)
    m.add(lathe([(0, r * 1.6), (r * 0.36, r * 1.68), (r * 0.38, r * 1.8), (0, r * 1.77)], sides=8), RUST)
    m.tris = 165
    m.reach = 5


def Pots(m):
    """What came out of the kiln: five pots in a row along X, 15 long, no two alike"""
    for p, (x, y, tall, c) in enumerate(((-6.4, 0.5, 4.2, CLAY), (-3.4, -0.8, 2.8, TEAL), (-0.4, 0.6, 3.6, CREAM), (2.8, -0.5, 2.4, OCHRE), (6, 0.4, 4.6, CLAY))):
        m.add(pot((x, y, -0.1), tall * 0.44, tall, 7), c, top=CLAY_TOP if c == CLAY else None, low=CLAY_LOW if c in (CLAY, CREAM) else None, seed=p, tris=40)
    m.tris = 110
    m.reach = 2


def Embers(m):
    """A bed of coals and the flames on it, 4 across"""
    m.add(rough_(ball((0, 0, 0.1), (2.1, 1.7, 0.7), 1), 1, 0.2, 2), "#7a3a34", low="#4c2a30")
    for i, (x, y, h) in enumerate(((-1, 0.1, 2.2), (0.1, -0.2, 3.4), (1.1, 0.2, 2.5))):
        m.glow(lathe([(0, 0.2), (0.75, 0.7), (0.5, h * 0.55), (0, h)], (x, y, 0), 5, (0, (i - 1) * 9, 0)), WARM if i == 1 else EMBER)
    m.tris = 60


def Patch(m):
    """A flat patch of sand or ash with ripples, 24 across and white: tint it"""
    p = rough_(lathe([(0, -1.6), (12, -1.6), (11.6, 0), (9, 0.5), (5, 0.6), (0, 0.65)], sides=16), 6, 0.9, 3)
    p.V[:, 2] = np.minimum(p.V[:, 2], 0.7)
    m.add(p, "#f4ecdc", top="#ffffff", low="#d8ccb8", sharp=80)
    m.tris = 90
    m.shaded = 0.15


def Lid(m):
    """The iron lid of a vent, 20 across and lying flat, with a fat knob"""
    m.add(lathe([(0, 0), (9.6, 0), (10, 0.9), (8.6, 1.7), (1.4, 2.5), (2.4, 4.2), (2, 5.6), (0, 6)], sides=10), "#a094b0", top="#d6c8dc", low="#74688a", sharp=45)
    m.tris = 130
    m.reach = 4


def Bellows(m):
    """The board of a giant's bellows, 24 across and 1.6 thick, lies below and on top of the bag"""
    m.add(rough_(lathe([(0, 0), (11.6, 0), (12, 0.8), (11.6, 1.6), (0, 1.7)], sides=16), 5, 0.3, 1), "#c08a54", top="#e0ae74", low="#94603a", sharp=40)
    m.tris = 110


def Bag(m):
    """The leather between the boards, in three folds: 21 across, 6 high"""
    m.add(rough_(lathe([(0, 0), (9.4, 0), (10.6, 1), (9.2, 2), (10.6, 3), (9.2, 4), (10.6, 5), (9.4, 6), (0, 6)], sides=14), 5, 0.4, 2), "#e08050", top="#f4a470", low="#b85c3c", sharp=70)
    m.tris = 130


def Gong(m):
    """A bronze gong for a golem's heel, lying in a ring of stone: 32 across, its top at 1.5"""
    m.add(rough_(lathe([(0, -1), (16.4, -1), (16, 0.9), (14, 1.1), (13.6, 0.6), (0, 0.5)], sides=18), 5, 0.4, 1), "#e2683c", top="#ffcb92", low="#c44c30", sharp=40)
    m.add(lathe([(0, 0.2), (13.2, 0.2), (13, 1.3), (10.4, 1.5), (9.8, 1.1), (6, 1.1), (5.4, 1.6), (3, 2.1), (0, 2.2)], sides=18), "#f4b23c", top="#ffe07a", low="#c4842c", sharp=35)
    m.tris = 140


def SunPost(m):
    """A sun with a face on a tall crooked post, 58 tall: it is hot here"""
    m.add(rock((0, 0, 0), (11, 10, 4), 4, cuts=12, detail=2), "#f0a060", top="#ffd9a4", low="#c46a40", tris=50)
    m.add(tube(curve([(0, 0, 0), (0.7, 0, 14), (-0.6, 0, 28), (0, 0, 41)], 6), [1.3, 1.1, 1.0, 1.0, 0.9, 0.9], 6), BARK, top="#c8945c", low=BARK_LOW)
    m.glow(lathe([(0, -1.6), (5.6, -1.5), (7, 0), (5.6, 1.5), (0, 1.8)], (0, 0, 46), 14, (-90, 0, 0)), "#ffd04a")
    for i in range(10):
        a = i * math.pi / 5
        long = 5.4 if i % 2 == 0 else 3.8
        m.add(lathe([(0, 0), (1.7, 0.1), (0, long)], sides=4).moved((math.cos(a) * 7.4, 0, 46 + math.sin(a) * 7.4), (0, 90 - math.degrees(a), 0)), "#ff9a38", top="#ffc04a", tris=12)
    for x in (-2.4, 2.4):
        m.add(ball((x, 1.7, 47.6), (0.8, 0.5, 1.1), 1), "#a8482c", tris=20, patchy=0)
    m.add(tube(curve([(-3, 1.6, 44.6), (0, 2.1, 42.9), (3, 1.6, 44.6)], 6), 0.5, 4), "#a8482c", patchy=0)
    m.tris = 185


def Flag(m):
    """A pennant for a tall pole, white: 15 long to the front, 9 high, its middle at the pole"""
    V, F = [], []
    for i in range(6):
        y = i * 3
        x = 0.9 * math.sin(i * 1.3) * (i / 5)
        half = 4.5 - i * 0.35
        V += [(x, y, -half), (x, y - (2.4 if i == 5 else 0), 0), (x, y, half)]
        if i:
            a, b = (i - 1) * 3, i * 3
            F += [(a, b, b + 1, a + 1), (a + 1, b + 1, b + 2, a + 2)]
    m.add(sheet(V, F, 0.5), "#ffffff", low="#e4dccc", sharp=60)
    m.tris = 70
    m.shaded = 0.15
