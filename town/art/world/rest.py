"""Giants' Rest: golems who lay down a thousand years ago, in pieces that Places/RestGiants puts together, and what lies about them."""
# set: WorldRest
from model import *

U = 20  # studs of one body unit of a sleeper as he is modelled; the game scales by its own unit / 20
CHALK, CHALK_TOP, CHALK_LOW = "#cfcabb", "#e6e2d4", "#8f8a7c"
STRAW, STRAW_LOW = "#c2a468", "#7d6238"
WAX, FLAME = "#efe6cf", "#ffd98a"
CLAY, CLAY_LOW = "#b4775a", "#6d4534"


def stony(m, parts, voxel, size, seed=0, tris=None, mossy=0.6, crack=0.14, bulge=0.07, soft=2, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, dark=CRACK, moss=MOSS_TOP):
    """Shapes grown together and broken into fitted boulders, painted like the golem"""
    skin, joint = stones(fused(parts, voxel, soft), size, crack, bulge, seed)
    m.add(skin, colour, tris=tris, top=top, low=low, moss=moss, joint=joint, crack=dark, mossy=mossy, sharp=55, seed=seed)
    return skin


def reach(skin, a, b, axis, r):
    """How far along `axis` the skin reaches near the two other coordinates a, b"""
    i, j = [k for k in range(3) if k != axis]
    near = np.hypot(skin.V[:, i] - a, skin.V[:, j] - b) < r
    return skin.V[near, axis].max() if near.any() else 0.0


def drawn(m, skin, points, r, axis=1, colour=CRACK):
    """A dark line carved into the skin: closed eyes, a mouth. points: the two coordinates that are not `axis`"""
    P = []
    for a, b in points:
        p = [a, b]
        p.insert(axis, reach(skin, a, b, axis, r * 2.5) - r * 0.45)
        P.append(p)
    m.add(tube(curve(P, 9), [r * 0.5] + [r] * 7 + [r * 0.5], 5), colour, patchy=0, sharp=80)


def cushion(m, at, r, seed=0, tris=70, lumps=7):
    m.add(crown(at, r, seed, lumps=lumps, voxel=0.16), MOSS, tris=tris, top=MOSS_TOP, low=MOSS_LOW, sharp=88)


def candle(m, at, tall, r=0.45):
    m.add(drum(at, r, tall, r * 0.85, sides=6), WAX, low="#b9ab8c", sharp=80)
    m.glow(ball((at[0], at[1], at[2] + tall + r * 0.9), (r * 0.8, r * 0.8, r * 1.3), 1), FLAME)


# ---- the sleepers. Every piece has its middle where the pose has its joint.


def Head(m):
    """Asleep: heavy brow, closed eyes, a quiet mouth. 0,0,0 is the middle of the head, the face looks to the front"""
    parts = [
        rock((0, 0, 2), (29, 27, 27), 1, cuts=20),
        rock((0, 0, 10), (31, 30, 10), 2),  # the ground of the crown
        rock((0, 11, -4), (26, 13, 17), 3),  # muzzle
        rock((0, 14, -11), (18, 10, 8), 4),  # chin
        rock((0, 16.5, 3.5), (5.6, 7, 10.5), 5, detail=2).moved(turn=(-10, 0, 0)),  # nose
        ball((0, 18.3, -0.6), (4.4, 2.6, 2.6), 1),
        rock((0, -1, -15), (17, 16, 10), 6),  # neck
    ]
    for s in (-1, 1):
        parts.append(rock((s * 7.6, 14, 9.2), (16, 9, 6.4), 7 + s, detail=2).moved(turn=(4, 0, -s * 5)))  # brow
        parts.append(ball((s * 7.4, 13.6, 4.4), (4.6, 3.2, 3.2), 2))  # the closed lid
        parts.append(rock((s * 11.6, 11.5, -2.4), (7, 6, 6), 9 + s, detail=2))  # cheek
        parts.append(rock((s * 15, -1, 0.5), (3.6, 9, 11), 11 + s, detail=2))  # ear
    skin = stony(m, parts, 0.55, 9.5, 3, tris=1060, crack=0.11, bulge=0.05, mossy=0.62)
    for s in (-1, 1):
        drawn(m, skin, [(s * 3.6, 3.2), (s * 5.6, 2.3), (s * 8.2, 2.1), (s * 10.6, 2.9)], 0.62)
    drawn(m, skin, [(-5.2, -7.6), (-2.5, -8.3), (1, -8.4), (4, -8.0), (5.8, -7.2)], 0.6)
    # moss where hair would be, and a tuft over one ear
    cushion(m, (-1, -2, 15.4), (13.5, 12.5, 3.4), 4, tris=90, lumps=9)
    cushion(m, (12.5, -3, 12.4), (5, 6, 3), 6, tris=40, lumps=5)
    m.tris = 1280


def Chest(m):
    """Chest and shoulders as a mound; 0,0,0 is the middle of the ribs, shoulders at 1.42 units to the sides"""
    parts = [
        rock((0, 0, 2), (52, 33, 31), 1, cuts=22),
        rock((0, -9, 4), (42, 18, 26), 2),  # back
        rock((0, 1, 17.5), (21, 19, 12), 3),  # neck
        rock((0, 0, -14), (38, 28, 22), 4),  # belly
        rock((0, 2, -27), (36, 26, 16), 5),
    ]
    for s in (-1, 1):
        parts.append(rock((s * 28.4, 0, 8.4), (27, 27, 26), 6 + s, cuts=18))  # shoulder
        parts.append(rock((s * 14, -1, 15), (22, 23, 11), 8 + s))
        parts.append(rock((s * 12.6, 15.5, 4.4), (23, 7.5, 19), 10 + s, detail=2).moved(turn=(0, 0, -s * 5)))  # breast plate
    stony(m, parts, 0.9, 12.5, 5, tris=1150, crack=0.11, bulge=0.055, mossy=0.6)
    cushion(m, (-27, -1, 21), (11, 11, 3.6), 3, tris=80, lumps=8)
    cushion(m, (25, -5, 20.6), (8, 9, 3), 5, tris=50, lumps=6)
    cushion(m, (0, -13, 17.6), (12, 6, 2.8), 7, tris=50, lumps=6)
    m.tris = 1320


def Hips(m):
    """What he sits on; 0,0,0 is between the hips"""
    parts = [rock((0, 0, -1), (42, 28, 21), 1), rock((0, 1, 8), (37, 28, 14), 2)]
    for s in (-1, 1):
        parts.append(rock((s * 12.6, 3, -3), (20, 22, 19), 3 + s))
    stony(m, parts, 0.9, 12, 2, tris=400, crack=0.11, bulge=0.055, mossy=0.66)
    m.tris = 400


def Forearm(m):
    """One length of arm or leg: from 0,0,0 up to 0,0,28 and 16 thick. Stretched to fit between two joints."""
    parts = [rock((0, 0, 4.5), (17.5, 17, 14), 1), rock((0.6, -0.4, 14), (15, 15.5, 14), 2), rock((-0.3, 0.3, 23.5), (17.5, 17, 14), 3)]
    skin, joint = stones(fused(parts, 0.7, 2), 9.5, 0.12, 0.06, 4)
    # Nobody knows which side of it will be up: the moss sits in the joints
    m.add(skin, ROCK, top=ROCK_TOP, joint=joint, crack=MOSS_LOW, sharp=55, seed=3)
    m.tris = 230


def Knee(m):
    """A knee, an elbow or a shoulder that looks out of the grass with moss on it; 23 thick, 0,0,0 is its middle"""
    stony(m, [rock((0, 0, 0), (23, 23, 22), 5, cuts=18), rock((3, 2, -5), (17, 17, 12), 6)], 0.8, 10, 6, tris=170, crack=0.12, bulge=0.06, mossy=0.7)
    cushion(m, (-1, 0, 10.2), (8.5, 8, 2.8), 2, tris=50, lumps=6)
    m.tris = 220


def Hand(m):
    """An open hand, palm up, fingers to the front and a little curled; 0,0,0 is the wrist"""
    parts = [
        rock((0, 10, 0), (23, 21, 9.5), 1, cuts=18),
        rock((0, 2, 1.2), (19, 9, 9), 2),  # heel
        rock((8.5, 7, 2.6), (8, 13, 7), 3, detail=2),  # ball of the thumb
        rock((0, -3, 0.5), (15.5, 10, 11), 4),  # wrist
    ]
    for i, x in enumerate((-8.5, -2.9, 2.8, 8.4)):
        long = (5.5, 9, 10, 7)[i]
        way = [(x, 18, 0.6), (x * 1.06, 24 + long * 0.5, 1.2), (x * 1.1, 28 + long * 0.9, 4.4), (x * 1.08, 29 + long, 8.6)]
        parts.append(tube(curve(way, 7), [3.1, 3.2, 3.0, 2.9, 2.8, 2.7, 2.2], 7))
    parts.append(tube(curve([(10, 5, 1.5), (16, 11, 2.5), (19.5, 18, 5.5), (19, 23, 9)], 6), [3.4, 3.5, 3.3, 3.1, 2.9, 2.4], 7))
    skin = stony(m, parts, 0.5, 6.6, 7, tris=560, crack=0.1, bulge=0.045, mossy=0.72)
    # the lines of his palm
    drawn(m, skin, [(-8, 14.5), (-2, 13.2), (4, 14.6), (8, 17.5)], 0.34, axis=2)
    drawn(m, skin, [(-7, 9.5), (-1, 9), (4.5, 11.2)], 0.3, axis=2)
    cushion(m, (-4, 6, 4.9), (5, 4.4, 1.5), 3, tris=36, lumps=5)
    m.tris = 640


def Foot(m):
    """A foot flat on the ground, three toes to the front; 0,0,0 is the ankle, the sole lies 7.6 below"""
    parts = [rock((0, 5.6, -2.2), (21, 32, 11), 1, cuts=18), rock((0, -2, 3), (16, 16, 13), 2), rock((0, 9, 1.2), (15, 15, 7), 3)]
    for i, x in enumerate((-7, 0, 7)):
        parts.append(rock((x, 20.5 - abs(x) * 0.2, -3.8), (7.6, 11, 7.6), 4 + i, detail=2))
    stony(m, parts, 0.6, 8.5, 9, tris=360, crack=0.11, bulge=0.05, mossy=0.7)
    m.tris = 360


def Ribs(m):
    """One pair of the Eldest's ribs with its piece of spine: 96 high, 92 wide inside, the spine runs to front and back"""
    high, wide = 96, 46
    parts = []
    for s in (-1, 1):
        way = [(s * wide * 0.98, 0, -8), (s * wide * 1.1, 0, high * 0.36), (s * wide * 0.94, 0, high * 0.7), (s * wide * 0.52, 0, high * 0.93), (0, 0, high)]
        P = curve(way, 12)
        P[:, 1] += 1.6 * np.sin(np.arange(12) * 1.3 + s)
        parts.append(tube(P, np.linspace(5.6, 3.9, 12), 8))
        parts.append(rock((s * wide * 1.0, 0, -1), (15, 14, 12), 3 + s))  # earth and stone it stands in
    parts.append(rock((0, 0, high + 2), (19, 17, 17), 1, cuts=18))  # a bone of the back
    S = curve([(0.8, -25, high - 2.5), (-0.6, -8, high - 1.2), (0.7, 9, high - 2.2), (-0.4, 25, high - 1.5)], 8)
    parts.append(tube(S, [5.2, 5.8, 5.4, 5.9, 5.5, 5.9, 5.4, 5.2], 8))
    stony(m, parts, 1.0, 12.5, 4, tris=980, crack=0.1, bulge=0.05, mossy=0.7)
    # moss hangs from the ridge, high over everybody's head
    for x, y, long, seed in ((1.5, -15, 15, 1), (-2, 4, 21, 2), (2.5, 17, 11, 3)):
        strand = tube(curve([(x, y, high - 5), (x * 1.3, y + 0.6, high - 5 - long * 0.6), (x * 0.8, y - 0.4, high - 5 - long)], 5), [1.5, 1.7, 1.5, 1.2, 0.5], 5)
        m.add(strand, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    cushion(m, (0, 6, high + 4.6), (5.5, 15, 2.4), 5, tris=60, lumps=8)
    m.shaded = 0.4
    m.tris = 1180


def Face(m):
    """The Eldest's face in the grass, 66 wide and 84 long, the chin towards the back, low enough to walk up on"""
    parts = [
        rock((0, 4, -9), (66, 84, 31), 1, cuts=24),
        rock((0, 20, 5.5), (62, 12, 8.5), 2).moved(turn=(-5, 0, 0)),  # brow
        rock((0, 4, 7.5), (13, 29, 14), 3).moved(turn=(-9, 0, 0)),  # nose
        ball((0, -9, 8.8), (9, 6, 5), 2),
        rock((0, -31, 1.5), (40, 15, 11), 4),  # chin
        rock((0, -18.5, 3.2), (30, 8, 7), 5),  # lips
    ]
    for s in (-1, 1):
        parts.append(ball((s * 19, 9, 3.6), (10, 6.4, 4.4), 2))  # lid
        parts.append(rock((s * 22, -12, 2.6), (19, 21, 9), 6 + s))  # cheek
    skin = stony(m, parts, 1.3, 19, 8, tris=1000, crack=0.075, bulge=0.035, mossy=0.86)
    keep = skin  # the lines follow the stone
    for s in (-1, 1):
        drawn(m, keep, [(s * 10, 5.6), (s * 15, 3.4), (s * 22, 3.0), (s * 28, 5.2)], 1.15, axis=2)
    drawn(m, keep, [(-13, -21.6), (-6, -23), (2, -23.2), (9, -22.4), (13.5, -20.6)], 1.1, axis=2)
    # moss for hair and for a beard
    cushion(m, (-18, 35, 5.4), (15, 11, 3.6), 1, tris=70, lumps=8)
    cushion(m, (9, 38, 5.6), (17, 10, 3.8), 2, tris=70, lumps=8)
    cushion(m, (27, 28, 4.6), (8, 9, 3), 3, tris=40, lumps=5)
    cushion(m, (-6, -39, 2.2), (15, 6, 3), 4, tris=50, lumps=6)
    m.shaded = 0.45
    m.tris = 1330


# ---- stones


def Menhir(m):
    """A standing stone 18 tall, deep in the ground, a little crooked, with moss on its head"""
    body = [rock((0, 0, 5), (6.4, 3.8, 20), 2, cuts=14), rock((0.4, 0, 13.5), (5, 3.2, 10), 5), rock((0, 0, -1), (7.6, 4.8, 6), 8)]
    skin = bent(fused(body, 0.32, 2), 1.1, 18)
    skin, joint = stones(skin, 4.6, 0.1, 0.05, 3)
    m.add(skin, ROCK, tris=220, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint, mossy=0.62, sharp=55, seed=2)
    cushion(m, (1.1, 0, 18.2), (2.3, 1.5, 0.8), 3, tris=36, lumps=5)
    m.tris = 260


def Cairn(m):
    """Flat stones on each other, 9 wide, and a candle that somebody still lights"""
    z = -0.6
    for i, (wide, tall) in enumerate(((9, 3.1), (7.2, 2.7), (5.3, 3.0), (3.4, 2.4))):
        colour = (ROCK, CHALK, ROCK_TOP, CHALK)[i]
        slab = rock((0.3 * math.sin(i * 2.1), 0.3 * math.cos(i * 1.7), z + tall / 2), (wide, wide * 0.82, tall * 1.12), i + 3, cuts=12, detail=2).moved(turn=(3 * math.sin(i), 4 * math.cos(i * 2), i * 50))
        m.add(slab, colour, top=ROCK_TOP if i % 2 == 0 else CHALK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.8, sharp=50, seed=i)
        z += tall * 0.93
    cushion(m, (0.2, 0.2, z + 0.1), (1.4, 1.2, 0.5), 2, tris=24, lumps=4)
    candle(m, (7.0, -4.2, -0.2), 1.9, 0.5)
    m.tris = 210


def Chalk(m):
    """Smooth pale boulders that lie together like sheep; the biggest is 16 wide"""
    spots = (((0, 0, 2.2), (16, 13.5, 11), 1), ((12.5, 5, 0.8), (9.5, 8.5, 6.6), 2), ((-6, 11.5, 0.6), (8, 7, 5.6), 3), ((-12.5, -5.5, 0.2), (6, 5.4, 4.2), 4))
    for at, size, seed in spots:
        stone = rock(at, size, seed + 20, cuts=9, rough=0.03)
        m.add(stone, CHALK, tris=64, top=CHALK_TOP, low=CHALK_LOW, moss=MOSS_TOP, mossy=0.9, sharp=70, seed=seed)
    cushion(m, (-1.5, 1, 7.6), (4.2, 3.4, 1.0), 5, tris=30, lumps=5)
    m.tris = 280


# ---- what grows, nests and is brought


def MossBank(m):
    """Where the land has come up round a sleeper: a soft bank of moss, 40 wide and 7 high"""
    bank = crown((0, 0, 0.6), (20, 17, 6.6), 3, lumps=11, lump=0.5, voxel=0.11)
    bank.V[:, 2] = np.maximum(bank.V[:, 2], -1.5)
    m.add(bank, MOSS, tris=130, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    m.shaded = 0.35
    m.tris = 130


def Nest(m):
    """A nest of straw, 5 wide, a white bird asleep in it and two eggs beside her"""
    ring = lathe([(0, 0), (2.1, 0), (2.7, 0.9), (2.4, 1.8), (1.7, 1.5), (1.3, 0.9), (0, 0.8)], sides=9)
    m.add(rough_(ring, 0.6, 0.16, 2), STRAW, top="#dcc287", low=STRAW_LOW, sharp=60)
    bird = fused([ball((0, -0.3, 1.9), (1.25, 1.6, 1.1), 2), ball((0, 0.9, 2.7), 0.72, 2), ball((0, -1.7, 2.1), (0.7, 0.9, 0.35), 1)], 0.16, 1)
    m.add(bird, "#f4f1e8", tris=90, top="#ffffff", low="#c9c4b6", sharp=88)
    m.add(drum((0, 1.5, 2.6), 0.2, 0.55, 0, sides=5, turn=(-80, 0, 0)), "#e79a4a", patchy=0)
    for x in (-1.1, 1.2):
        m.add(ball((x, 0.5, 1.25), (0.42, 0.42, 0.55), 1), "#b3d3e0", patchy=0, sharp=88)
    m.shaded = 0.4
    m.tris = 200


def Offering(m):
    """What the tiny people bring a sleeper: a flat stone 7 wide, candles, a bowl of berries, a ladder far too short"""
    m.add(rock((0, 0, 0.3), (7, 4.6, 1.0), 4, cuts=10, detail=2), ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.93, sharp=45)
    candle(m, (-2.2, -0.2, 0.7), 1.3)
    candle(m, (2.2, 0.9, 0.7), 2.2)
    m.add(lathe([(0, 0.7), (0.8, 0.7), (1.15, 1.25), (0.9, 1.2), (0, 1.0)], sides=8), CLAY, low=CLAY_LOW, sharp=60)
    for i in range(4):
        m.add(ball((0.4 * math.cos(i * 1.7), 0.4 * math.sin(i * 1.7), 1.25 + 0.12 * (i % 2)), 0.34, 1), "#b8475a", patchy=0, sharp=88)
    ladder(m, (4.6, 0, 0), 6.8, 22)
    m.tris = 230


def ladder(m, at, tall, lean):
    for x in (-0.55, 0.55):
        m.add(box((x, 0, tall / 2), (0.2, 0.2, tall), 0.04), "#9b7a4d", low="#5f4427", sharp=30)
    for i in range(int(tall / 1.1)):
        m.add(box((0, 0, 0.8 + i * 1.1), (1.1, 0.16, 0.16), 0), "#a88656", sharp=30)
    for part in m.parts[-(2 + int(tall / 1.1)) :]:
        part.V = part.V @ rotation(-lean, 0, 0).T + np.asarray(at, float)


def Ladder(m):
    """The tiny people's way up a giant's cheek: 8 long, leaning to the front"""
    ladder(m, (0, 0, 0), 8.6, 30)
    m.tris = 120


def Candles(m):
    """Five candles in a row 11 long, as the tiny people set them"""
    for i in range(5):
        candle(m, (i * 2.6 - 5.2, ((i * 5) % 4) * 0.5 - 0.7, 0), 1.3 + (i % 3) * 0.6, 0.5)
    m.tris = 150


def Urn(m):
    """A giant's garden urn, fallen over and half in the ground, 15 long, dark soil in its mouth to +X"""
    pot = lathe([(0, -7.5), (4.2, -7.5), (6.6, -4), (7.2, 0.5), (6, 4.6), (5.2, 6), (6.6, 7.4), (6.6, 8), (5.2, 8)], sides=12)
    inside = lathe([(5.2, 8), (4.6, 6.6), (0, 6.2)], sides=12)
    turned = lambda s: s.moved((0, 0, 3.4), (0, 83, 0))
    m.add(rough_(turned(pot), 4, 0.25, 1), CLAY, top="#cf987a", low=CLAY_LOW, moss=MOSS_TOP, mossy=0.9, sharp=50)
    m.add(turned(inside), "#4a3930", patchy=0.05, sharp=60)
    cushion(m, (11, 0, 0.6), (4.5, 5, 1.6), 2, tris=40, lumps=5)
    m.tris = 230


def Mist(m):
    """Flowers so fine and pale that a hollow full of them looks like mist, 36 wide; their hearts glow at night"""
    haze = crown((0, 0, 1.0), (18, 16, 1.7), 7, lumps=12, lump=0.46, voxel=0.12)
    haze.V[:, 2] = np.maximum(haze.V[:, 2], 0.1)
    m.add(haze, "#d6e0f4", tris=120, top="#eef2ff", low="#a9b8d6", sharp=88, patchy=0.05)
    for x, y, r in ((-6, 3, 0.9), (5, -5, 1.1), (9, 6, 0.8), (-2, -8, 0.7)):
        m.glow(ball((x, y, 2.9), r, 1), "#e6eeff")
    m.shaded = 0.2
    m.tris = 120
