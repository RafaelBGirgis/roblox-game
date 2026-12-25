"""Landmarks: the waystone, the mouth of the mine, ruins of the small people, what giants left lying about, Old Moss's things."""
# set: WorldMarks
from model import *

ROUGH = "Waystone GateStone MineMouth GiantsTable StoneHand LakeFace SpringStone SeatStone ListenStone1 ListenStone2 ListenStone3 Castle Arch Pillar Stub Menhir WakingRing MossSeat".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
from nature import chisel, fitted
import rest  # the sleepers' heads and hands: made there, used here too

RUNE = "#7fe6f2"

STONE, LIGHT, FOOT = ROCK, ROCK_TOP, ROCK_LOW
WOOD, WOODLOW, ROOF, ROOFTOP = "#8a5f3c", "#553a28", "#c9553f", "#e68a5c"


def stony(m, parts, voxel, size, seed=0, tris=None, colour=STONE, mossy=0.7, gap=0.055, bulge=0.07, soft=2, crack="#857a66"):
    """Shapes grown together and broken into fitted boulders, painted like the golem"""
    done, skin = fitted(fused(parts, voxel, soft), size, seed, tris or 400, gap, bulge, crack, colour=colour, mossy=mossy)
    m.add(done)
    return skin


def block(m, at, size, turn=(0, 0, 0), seed=0, mossy=0.72, narrow=0.0):
    """One hewn stone of a small wall or arch, 28 triangles: soft corners, a little crooked; narrow: how much slimmer its top is"""
    rng = np.random.default_rng(seed)
    w, d, h = np.asarray(size) / 2
    cut = 0.22 * min(w, d)
    rim = [(w, d - cut), (w - cut, d), (cut - w, d), (-w, d - cut), (-w, cut - d), (cut - w, -d), (w - cut, -d), (w, cut - d)]
    V = [(x * k, y * k, z) for z, k in ((-h, 0.94), (h, 0.94 - narrow)) for x, y in rim]
    T = [(8, 8 + i, 9 + i) for i in range(1, 7)] + [(0, 1 + i, i) for i in range(1, 7)]
    T += [t for i in range(8) for t in ((i, (i + 1) % 8, (i + 1) % 8 + 8), (i, (i + 1) % 8 + 8, i + 8))]
    b = Mesh(np.array(V) + rng.normal(size=(16, 3)) * min(size) * 0.035, T)
    m.add(b.moved(at, turn), STONE, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=mossy, sharp=30, patchy=0.1, seed=seed)


def front(mesh, x, z, r):
    """How far to +Y the skin reaches near x, z"""
    near = np.hypot(mesh.V[:, 0] - x, mesh.V[:, 2] - z) < r
    return mesh.V[near, 1].max() if near.any() else 0.0


def wobbly(mesh, amount, waves=5, seed=0):
    """A lathe that was thrown by hand"""
    out = mesh.copy()
    a = np.arctan2(out.V[:, 1], out.V[:, 0])
    out.V[:, :2] *= (1 + amount * np.sin(a * waves + seed) + amount * 0.5 * np.sin(a * 2 + seed * 3))[:, None]
    return out


def beam(a, b, r, seed=0, sides=6):
    """A hewn timber, a little crooked"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = (a + b) / 2 + np.random.default_rng(abs(int(seed))).normal(size=3) * r * 0.35
    return tube(curve([a, mid, b], 4), [r * 1.08, r, r * 0.96, r * 1.05], sides)


def toadstool(m, at, tall, cap="#d6523f", glow=False):
    x, y, z = at
    m.add(tube([(x, y, z - 0.1), (x + tall * 0.08, y, z + tall * 0.5), (x, y, z + tall * 0.85)], [tall * 0.17, tall * 0.11, tall * 0.13], 5), "#ece0cc", low="#b9a78c")
    hat = wobbly(lathe([(0, 0.55), (0.42, 0.62), (0.6, 0.48), (0.5, 0.78), (0.24, 1.0), (0, 1.06)], sides=8), 0.06, 3, x).moved((x, y, z + tall * 0.3), size=tall)
    if glow:
        m.glow(hat, cap)
    else:
        m.add(hat, cap, top="#ef8a63", sharp=80)


# ---- the waystone


def Waystone(m):
    """46 tall, leaning to +X, on a few flat stones; its one rune, a spiral over a stroke, looks to the front"""
    body = [rock((0, 0, 20), (13.5, 8.6, 54), 4, cuts=20), rock((-1.2, 0, 9), (15.5, 10.4, 26), 7), rock((0.6, 0.2, 36), (10.8, 7.2, 19), 9)]
    skin = bent(fine(fused(body, 1.0, 3), 0.75), 5.5, 46)
    done, _ = fitted(skin, 9.5, 3, 620, 0.05, 0.035, mossy=0.75)
    m.add(done)
    cx, cz = 2.0, 26
    turns = np.linspace(0, 1, 13) ** 0.8  # a spiral, and a stroke below it like the ground
    carve(m, skin, [(cx + (0.7 + t * 4.2) * math.cos(1.2 + t * 10.2), cz + (0.7 + t * 4.2) * math.sin(1.2 + t * 10.2)) for t in turns], 0.6, 26)
    carve(m, skin, [(cx - 0.9 + x, 17.6 + 0.35 * x * (abs(x) > 3)) for x in (-4.6, -2, 2, 4.6)], 0.6, 6)
    for at, r, seed in (((5.4, 0, 45.4), (4.3, 3.2, 1.5), 1), ((-7.0, 2.6, 1.6), (5.0, 4.2, 2.2), 2), ((7.2, -1.5, 1.4), (4.4, 4.4, 1.9), 3)):
        m.add(crown(at, r, seed, lumps=8, voxel=0.16), MOSS, tris=60, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    for i in range(7):  # the flat stones it stands on
        a = i * math.tau / 7 + 0.25
        r = 9.6 + 1.3 * math.sin(i * 2.4)
        flat = rock((r * math.cos(a), r * math.sin(a), 0), (9.6 + math.sin(i), 8.2, 2.0), 40 + i, cuts=10, detail=2)
        m.add(flat, STONE, tris=30, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=0.97, sharp=45, seed=i)
    m.reach = 9
    m.tris = 1050


def carve(m, skin, points, r, count=10, back=False):
    """A stroke of a rune that glows, laid into the front of the skin; points are x and z. back: into the other side, turned round"""
    s = -1 if back else 1
    turned_ = skin.moved(turn=(0, 0, 180)) if back else skin
    P = [(x * s, s * (front(turned_, x, z, r * 3) - r * 0.15), z) for x, z in points]
    m.glow(tube(curve(P, count), r, 5), RUNE)


def GateStone(m):
    """One of a pair at a gate: 24 tall, leaning to +X, a rune in front and behind, so that its twin is the same stone turned round"""
    body = [rock((0, 0, 7), (9.6, 6.0, 26), 2, cuts=14), rock((0.3, 0, 17), (7.6, 5.2, 15), 5), rock((0, 0, 0), (11.4, 7.6, 7), 8)]
    skin = bent(fine(fused(body, 0.6, 2), 0.45), 2.6, 24)
    done, _ = fitted(skin, 7.5, 3, 420, 0.05, 0.05, mossy=0.75)
    m.add(done)
    for back in (False, True):
        s = -1 if back else 1  # the same rune, read from either side
        lean = lambda z: 2.6 * (z / 24) ** 2 * s
        carve(m, skin, [(lean(14 + 2.4 * math.sin(a)) + 2.2 * math.cos(a), 14 + 2.4 * math.sin(a)) for a in np.linspace(-1.1, 4.25, 9)], 0.36, 12, back)
        carve(m, skin, [(lean(z), z) for z in (14.4, 11.5, 8.4)], 0.36, 4, back)
    m.add(crown((2.7, 0, 24.0), (3.3, 2.5, 1.1), 3, lumps=7, voxel=0.16), MOSS, tris=60, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    m.add(crown((-4.4, 1.6, 0.4), (3.2, 2.8, 1.3), 5, lumps=7, voxel=0.16), MOSS, tris=50, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    m.reach = 5
    m.tris = 560


# ---- stones at the deeds of the meadow (World/Deeds/Home)


def SpringStone(m):
    """The old stone at the heel, 11 high, with the hole the spring comes out of; it looks to the front"""
    skin = fine(fused([rock((0, 0, 4.4), (12.5, 9, 14), 5, cuts=18), rock((-5.4, 0.6, 1.4), (8, 7.4, 7.6), 8), rock((5.6, 0.4, 1.0), (7.4, 7, 6.4), 9)], 0.5, 2), 0.4)
    done, _ = fitted(skin, 5.4, 4, 380, 0.05, 0.05, mossy=0.7)
    m.add(done)
    m.add(ball((0, 4.3, 3.9), (1.9, 1.0, 1.5), 2), "#3f362b", patchy=0, tris=50, sharp=88)
    m.add(rock((0, 5.2, 2.2), (4.6, 2.6, 1.2), 3, detail=2), STONE, top=LIGHT, low=FOOT, tris=30, sharp=50)
    rest.cushion(m, (0.4, -0.4, 11.0), (4.4, 3.4, 1.2), 2, tris=60)
    rest.cushion(m, (-6.0, 1.0, 4.9), (3.4, 3.0, 0.9), 3, tris=40)
    m.tris = 430


def SeatStone(m):
    """A low broad boulder 30 wide to sit down on, 3 high, moss where it is soft; it goes 5 into the ground for a slope"""
    skin = fine(fused([rock((0, 0, -1.6), (30, 25, 9.6), 6, cuts=16), rock((-7, 3, -2), (15, 15, 9), 8), rock((9, -4, -2.4), (14, 14, 8), 9)], 0.9, 2), 0.7)
    done, _ = fitted(skin, 10, 2, 420, 0.045, 0.02, mossy=2)
    m.add(done)
    for at, r, seed in (((-2, 1, 2.5), (8.6, 7.0, 1.0), 1), ((9.5, -4.5, 1.6), (5.0, 5.4, 0.9), 2), ((-12, -5, 0.6), (3.6, 4.4, 1.4), 3)):
        rest.cushion(m, at, r, seed, tris=80)
    m.tris = 440


def listener(m, seed, tall, wide, rune=None):
    """One of the old standing stones, `tall` high, its rune at the front. rune: draw only that, white"""
    skin = fine(fused([rock((0, 0, tall * 0.4), (wide, wide * 0.62, tall * 1.2), seed, cuts=14), rock((0.1, 0, tall * 0.1), (wide * 1.18, wide * 0.8, tall * 0.5), seed + 4)], 0.45, 2), 0.35)
    skin = bent(skin, 0.09 * tall * (-1) ** seed, tall)
    if rune is None:
        done, _ = fitted(skin, 5.0, seed, 200, 0.05, 0.05, mossy=0.7)
        m.add(done)
        top = skin.V[skin.V[:, 2].argmax()]
        rest.cushion(m, (top[0], top[1], top[2] - 0.2), (wide * 0.32, wide * 0.24, 0.6), seed, tris=36)
        rest.cushion(m, (wide * 0.45 * (-1) ** seed, 1.4, 0.2), (2.0, 1.8, 0.8), seed + 1, tris=30)
        m.tris = 230
        return
    for line in rune:
        P = []
        for x, z in line:
            near = np.hypot(skin.V[:, 0] - x, skin.V[:, 2] - z) < 0.8
            P.append((x, skin.V[near, 1].max() + 0.12, z))
        m.add(tube(curve(P, max(4, len(P) * 2)), 0.32, 3), "#ffffff", patchy=0, sharp=80)
    m.shaded = 0
    m.tris = 130


def ring_(x, z, r, a0, a1, n=8):
    return [(x + r * math.cos(a), z + r * math.sin(a)) for a in np.linspace(a0, a1, n)]


LISTEN = {
    1: (11, 5.2, [ring_(-0.2, 6.8, 1.4, 0, math.tau), [(-1.8, 4.2), (-0.2, 3.9), (1.4, 4.2)], [(-1.2, 2.9), (-0.2, 2.7), (0.9, 2.9)]]),
    2: (13, 5.6, [ring_(0.2, 7.6, 1.6, math.pi, math.tau), [(0.2, 9.0), (0.2, 6.0), (0.2, 3.8)]]),
    3: (15, 5.4, [ring_(-0.2, 8.6, 1.5, 0, math.pi), ring_(-0.2, 6.0, 1.5, math.pi, math.tau), [(-0.2, 8.4), (-0.2, 7.3), (-0.2, 6.2)]]),
}


def ListenStone1(m):
    listener(m, 1, *LISTEN[1][:2])


def ListenStone2(m):
    listener(m, 2, *LISTEN[2][:2])


def ListenStone3(m):
    listener(m, 3, *LISTEN[3][:2])


def ListenRune1(m):
    listener(m, 1, *LISTEN[1])


def ListenRune2(m):
    listener(m, 2, *LISTEN[2])


def ListenRune3(m):
    listener(m, 3, *LISTEN[3])


# ---- the mouth of the mine


def MineMouth(m):
    """A sleeping giant's head up to the chin in the ground, 64 tall; its open mouth is the mine. The opening is 26 wide and 30 high,
    between x = -13 and 13; the dark goes back to y = -21"""
    skull = [
        rock((-22, -14, 15), (18, 32, 38), 1), rock((22, -14, 14), (18, 32, 36), 2), rock((0, -28, 18), (48, 14, 42), 4),  # jaws, back
        rock((0, -14, 42), (60, 34, 24), 3, cuts=20), rock((0, -15, 53), (50, 32, 22), 5, cuts=20),  # temples, crown
        rock((-31, -17, 4), (18, 26, 15), 6), rock((32, -18, 4), (18, 26, 16), 7),  # the ground has come up round him
    ]
    rest.fitted(m, skull, 1.1, 14, each=19, core=170, seed=5, mossy=0.62, top="#c9b78f")
    face = fused([
        rock((0, 0, 35.5), (44, 13, 10), 21), rock((-22, 0, 25), (16, 15, 26), 22), rock((22, 0, 25), (16, 15, 26), 23),  # lip, cheeks
        ball((-21, 3, 31), (8.4, 6, 7), 2), ball((21, 3, 31), (8.4, 6, 7), 2),
        rock((-20.5, 2, 6), (15, 15, 15), 24), rock((20.5, 2, 6), (15, 15, 15), 25),  # the chin, left and right of the way in
    ], 0.9, 3)
    look = dict(top="#c9b78f", low=ROCK_LOW, moss=MOSS_TOP, sharp=62)
    m.add(face, ROCK, tris=460, mossy=0.93, **look)
    m.add(fused([rock((0, 5.5, 45), (11, 13, 17), 31), ball((0, 9.6, 37.2), (6.6, 6.6, 5.0), 2), ball((-5.4, 6.4, 36.6), (3.6, 4.2, 3.4), 2), ball((5.4, 6.4, 36.6), (3.6, 4.2, 3.4), 2)], 0.7, 3), ROCK, tris=150, mossy=2, **look)  # nose
    for s in (-1, 1):
        rest.lump(m, (s * 16.5, 3.4, 53.2), (28, 13, 8.5), 7 + s, 70, (5, s * 8, -s * 6), mossy=2)  # brow
        m.add(ball((s * 16, 1.2, 43.6), (9.6, 6.6, 6.6), 3), "#cbb992", tris=90, low=ROCK, sharp=88, patchy=0.05)  # lid
        a = np.radians(np.linspace(202, 338, 9))
        c, h = np.cos(a), np.sin(a)
        lash = np.stack([s * 16 + 9.3 * c, 1.9 + 6.6 * np.sqrt(np.maximum(1 - (c * 0.95) ** 2 - (h * 0.42) ** 2, 0.02)), 43.2 + 4.4 * h], -1)
        m.add(tube(lash, [0.4, 0.8, 1.0, 1.1, 1.15, 1.1, 1.0, 0.8, 0.4], 5), CRACK, tris=70, patchy=0, sharp=88)
        rest.lump(m, (s * 31, -10, 38), (8, 15, 20), 11 + s, 50, mossy=0.8)  # ear
    # moss where hair would be, down over one temple
    for at, r, seed, tris in (((-1, -14, 62.4), (23, 14, 4.4), 4, 130), ((17, -6, 59.4), (12, 9, 3.8), 6, 70), ((-20, -8, 58.6), (10, 9, 3.6), 7, 60), ((-31, -12, 11), (9, 12, 3.4), 8, 50), ((32, -13, 11.4), (9, 12, 3.4), 9, 50), ((-27, -1, 51), (5, 6, 5.5), 10, 40)):
        rest.cushion(m, at, r, seed, tris=tris)
    m.add(ball((0, -20, 15), (18, 2.5, 21), 2), "#15121c", patchy=0, tris=60)  # the dark
    m.add(box((0, -9, 34.8), (32, 18, 7), 1), "#5d5140", patchy=0.1)  # the roof of his mouth
    # steps that sink in, each a worn slab
    for i in range(6):
        slab = rock((0, 1.4 - i * 3.6, 0.55 - i * 0.2), (25.5 - i * 0.6, 3.5, 1.5), 50 + i, cuts=8, detail=2)
        m.add(slab, STONE, tris=40, top=STONE, low=FOOT, moss=MOSS_TOP, mossy=0.9)  # in the shade: no light tops
    # timber props: two leaning posts, a sagging lintel, braces, and a lantern on each post
    y = 7.4
    for side in (-1, 1):
        m.add(beam((side * 14.0, y + 0.8, -0.5), (side * 12.8, y, 30), 1.7, side + 2), WOOD, low=WOODLOW, top="#b08455", sharp=30)
        m.add(beam((side * 13.2, y + 0.2, 21), (side * 7, y + 0.4, 29.4), 1.0, side + 5, 5), WOOD, low=WOODLOW, sharp=30)
        m.add(beam((side * 13.4, y, 26.4), (side * 13.4, y + 5, 27.4), 0.45, 1, 4), "#626876")
        lamp = (side * 13.4, y + 4.8, 0)
        m.add(lathe([(0, 19.6), (1.6, 20.0), (1.75, 20.5), (0.5, 20.7), (0.5, 24.6), (1.9, 24.9), (0.4, 26.2), (0, 27.2)], lamp, 6), "#5a5f6c", top="#8a8fa0")
        m.glow(lathe([(0, 20.6), (1.35, 20.9), (1.5, 22.8), (1.2, 24.6), (0, 24.8)], lamp, 6), "#ffcc70")
    m.add(tube(curve([(-17.5, y, 30.4), (-6, y, 29.5), (6, y + 0.2, 29.2), (17.8, y, 30.6)], 6), [1.8, 1.8, 1.7, 1.7, 1.8, 1.85], 6), "#946a44", low=WOODLOW, top="#b98d5c", sharp=30)
    # rails out of the mouth, with an ore cart beside them
    for side in (-1, 1):
        m.add(tube(curve([(side * 3.6, -16, 0.3), (side * 3.6, 4, 1.0), (side * 3.6 + 1.5, 22, 0.75), (side * 3.6 + 5, 38, 0.5)], 7), 0.42, 4), "#5d6270", top="#9499a8")
    for i in range(7):
        at = 6 + i * 4.9
        x = 0.016 * (at - 4) ** 1.65
        m.add(box((x, at, 0.35), (11.5, 1.5, 0.8), 0.15, (0, 0, -8 - i * 2.2 + 9 * math.sin(i * 1.7))), "#7a5334", low=WOODLOW, top="#a57c52", sharp=30)
    cart = box((0, 0, 3.4), (6.4, 8.4, 4.6), 0.5)
    cart.V[:, :2] *= (0.8 + 0.2 * (cart.V[:, 2] - 1.1) / 4.6)[:, None]
    cart = merged(cart, *[drum((sx * 3.5, sy * 2.6, 1.5), 1.5, 0.8, sides=8, turn=(0, 90, 0)).moved((sx * -0.4, 0, 0)) for sx in (-1, 1) for sy in (-1, 1)])
    m.add(cart.moved((-21.5, 19, 0.2), (0, 0, 24)), "#6c5a4a", top="#9a8168", low="#3f342c", sharp=30)
    for i in range(5):
        m.add(rock((-21.5 + (i % 2) * 2.2 - 1, 16.5 + i * 1.3, 6.0 + (i % 3) * 0.4), (2.8, 2.6, 2.2), 60 + i, detail=1), ("#8fa3ac", "#b9a487", "#8d7f6c")[i % 3], top=LIGHT)
    m.reach = 9
    m.tris = 3500


# ---- ruins of the small people


def tower(x, y, tall, r=2.1, seed=0):
    t = wobbly(lathe([(0, -0.3), (r * 1.2, -0.3), (r * 1.02, 1.2), (r * 0.9, tall * 0.7), (r * 0.94, tall - 0.5), (r * 1.3, tall), (r * 1.3, tall + 0.9), (0, tall + 0.9)], sides=10), 0.05, 4, seed)
    return bent(t, 0.35 * math.sin(seed * 2.2), tall).moved((x, y, 0), (0, 0, seed * 40))


def hat(m, x, y, z, r, tall, seed=0, tris=None):
    """A red cone roof that bends at the tip"""
    cone = lathe([(0, -0.1), (r * 0.9, -0.1), (r * 1.08, -0.35), (r * 0.78, tall * 0.22), (r * 0.36, tall * 0.62), (r * 0.1, tall * 0.92), (0, tall)], sides=9)
    cone = bent(wobbly(cone, 0.05, 5, seed), 0.6 * math.cos(seed * 1.9), tall)
    m.add(cone.moved((x, y, z), (0, 0, seed * 70)), ROOF, tris=tris, top=ROOFTOP, low="#8d3a30", sharp=50, seed=seed)


def Castle(m):
    """A castle that comes up to a giant's knee: 18 wide, 14 deep, one corner fallen"""
    corners = ((-9, 7, 8.2), (9, 7, 4.2), (9, -7, 9.6), (-9, -7, 9.0))  # the front is +Y
    parts = [tower(x, y, tall, 2.1, i + 1) for i, (x, y, tall) in enumerate(corners)]
    for (ax, ay, _), (bx, by, _), high in ((corners[0], corners[1], 3.5), (corners[2], corners[3], 3.9), (corners[3], corners[0], 3.6)):
        long = math.hypot(bx - ax, by - ay)
        wall = box(((ax + bx) / 2, (ay + by) / 2, high / 2 - 0.2), (long, 1.3, high), 0.2, (0, 0, math.degrees(math.atan2(by - ay, bx - ax))))
        parts.append(wall)
        for k in range(1, int(long / 2.4)):
            t = k / int(long / 2.4)
            parts.append(box((ax + (bx - ax) * t, ay + (by - ay) * t, high + 0.25), (1.0, 1.4, 0.9), 0.12))
    parts.append(box((0, 7, 3.2), (4.6, 1.9, 6.4), 0.3))  # gatehouse
    parts.append(box((0.3, -2, 2.9), (6.4, 5, 6.2), 0.4, (0, 0, 4)))  # keep
    parts.append(tower(2.4, -3, 10.4, 1.5, 7))
    for i in range(6):  # what fell out of the east wall
        parts.append(rock((10.6 + i * 0.7 + (i % 2), 5 - i * 2.1, 0.4), (1.7, 1.5, 1.3), 80 + i, detail=1).moved(turn=(0, 0, i * 50)))
    stony(m, parts, 0.3, 3.6, 8, tris=480, gap=0.05, bulge=0.04, mossy=0.75, soft=1, crack=ROCK_LOW)
    hat(m, -9, 7, 9.0, 2.7, 4.6, 1, 60)
    hat(m, 9, -7, 10.4, 2.7, 5.2, 2, 60)
    hat(m, 2.4, -3, 11.2, 2.0, 4.4, 3, 50)
    roof = sheet([(-3.9, -3.4, 0), (3.9, -3.4, 0), (4.2, 0, 2.7), (-4.2, 0, 3.0), (-3.9, 3.4, 0), (3.9, 3.4, 0)], [(0, 1, 2, 3), (3, 2, 5, 4)], 0.45)
    m.add(roof.moved((0.3, -2, 5.9), (0, 0, 4)), ROOF, top=ROOFTOP, low="#8d3a30", sharp=30)
    m.add(box((0, 8.0, 1.5), (2.0, 0.5, 3.0), 0.5), "#6b4630", low="#3f2a1e")  # the ankle-high door
    for x, y, z in ((-9, 9.05, 5.6), (0, 8.0, 4.9), (9, -4.9, 6.6), (-11.05, -7, 6.2), (-1.4, 0.55, 3.4), (1.9, 0.5, 3.4)):
        m.glow(box((x, y, z), (0.75, 0.5, 1.05) if abs(x) < 10 else (0.5, 0.75, 1.05), 0.2), "#ffd98a")
    flag = sheet([(0, 0, 0), (1.9, 0, -0.35), (0, 0, -1.1)], [(0, 1, 2)], 0.08)
    m.add(tube([(2.6, -3, 15.2), (2.75, -3, 17.6)], 0.09, 4), "#6b4630")
    m.add(flag.moved((2.75, -3, 17.5)), "#f2c14e")
    m.reach = 3
    m.tris = 1200


def pillar(tall, seed=0):
    p = wobbly(lathe([(0, -0.3), (1.05, -0.3), (0.95, 0.7), (0.7, 1.0), (0.62, tall - 0.8), (0.9, tall - 0.4), (0.9, tall), (0, tall)], sides=8), 0.06, 3, seed)
    return bent(p, 0.3 * math.sin(seed * 3), tall)


def stack(m, tall, seed, x=0.0):
    """A pillar of hewn stones on a broad foot"""
    rng = np.random.default_rng(seed)
    block(m, (x, 0, 0.35), (2.3, 2.3, 1.3), (0, 0, rng.uniform(-8, 8)), seed, narrow=0.06)
    z = 0.95
    count = max(1, round((tall - 1.6) / 1.75))
    high = (tall - 1.6) / count
    for i in range(count):
        block(m, (x + rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07), z + high / 2), (1.45, 1.45, high * 1.0), (0, 0, rng.uniform(-14, 14)), seed * 9 + i, mossy=2)
        z += high
    block(m, (x, 0, tall - 0.35), (1.95, 1.9, 0.7), (0, 0, rng.uniform(-6, 6)), seed + 50)


def Arch(m):
    """A pillar of hewn stones and the arch of wedges that springs from it to the next one, 7.5 away along +X"""
    stack(m, 6.6, 1)
    n = 7
    for i in range(n):
        a = math.pi * (1 - (i + 0.5) / n)
        key = i == n // 2
        r = 3.35 + (0.3 if key else 0)
        block(m, (3.735 + r * math.cos(a), 0, 6.55 + r * 0.84 * math.sin(a)), (1.36, 1.6 + (0.3 if key else 0), 1.45 + (0.6 if key else 0)), (0, 90 - math.degrees(a), 0), 30 + i, mossy=0.8, narrow=-0.1)
    m.shaded = 0.4
    m.reach = 2.5
    m.tris = 400


def Pillar(m):
    stack(m, 7, 2)
    m.tris = 200


def Stub(m):
    """A pillar that broke, and the stones beside it"""
    block(m, (0, 0, 0.35), (2.3, 2.3, 1.3), (0, 0, 5), 3, narrow=0.06)
    block(m, (0.05, 0, 1.8), (1.45, 1.45, 1.7), (0, 0, -9), 4, mossy=2)
    block(m, (0.1, 0.05, 3.1), (1.4, 1.4, 1.0), (8, 12, 14), 5, mossy=0.6)
    block(m, (2.3, 0.7, 0.5), (1.5, 1.45, 1.6), (84, 10, 30), 6, mossy=0.6)
    m.tris = 160


def Hut(m):
    """A house for somebody a thumb high: 2.6 wide, the door to the front"""
    body = box((0, 0, 1.1), (2.6, 2.2, 2.3), 0.22)
    body.V[:, :2] *= (1.06 - 0.05 * body.V[:, 2])[:, None]
    m.add(body, "#eadfc6", low="#a58c6c", sharp=40)
    roof = sheet([(-1.75, -1.5, 0), (1.75, -1.5, 0.1), (1.6, 0, 1.55), (0, 0.05, 1.35), (-1.6, 0, 1.6), (-1.75, 1.5, 0.05), (1.75, 1.5, 0), (0, -1.55, -0.08), (0, 1.55, -0.08)], [(0, 7, 3, 4), (7, 1, 2, 3), (4, 3, 8, 5), (3, 2, 6, 8)], 0.3)
    m.add(roof.moved((0, 0, 2.05)), ROOF, top=ROOFTOP, low="#8d3a30", sharp=30)
    for side in (-1, 1):
        m.add(Mesh([(side * 1.22, -1.1, 2.1), (side * 1.22, 1.1, 2.1), (side * 1.22, 0, 3.5)], [(0, 1, 2) if side > 0 else (0, 2, 1)]), "#d9c9a8")
    m.add(box((0.75, -0.5, 3.3), (0.45, 0.45, 1.1), 0.08), "#9a8168", top=LIGHT)
    m.add(box((-0.5, 1.12, 0.6), (0.6, 0.12, 1.15), 0.05), "#6b4630")
    m.shaded = 0.45
    m.tris = 150


def Pier(m):
    """Planks out over the water: from y = -2 to 30, the deck at height 0, posts down to -9"""
    rng = np.random.default_rng(3)
    for i in range(14):
        y = -1.2 + i * 2.3
        plank = box((rng.uniform(-0.2, 0.2), y, -0.25 + rng.uniform(-0.06, 0.06)), (4.3 + rng.uniform(-0.3, 0.3), 2.15, 0.5), 0, (0, rng.uniform(-2, 2), rng.uniform(-3, 3)))
        m.add(plank, ("#b08a5c", "#a57c52", "#bb9666")[i % 3], low="#7a5a3c", sharp=30)
    for i in range(5):
        for side in (-1, 1):
            x, y = side * 2.1, i * 7.0
            lean = rng.uniform(-0.35, 0.35)
            m.add(tube([(x + lean, y, -9), (x, y, -3), (x - lean * 0.3, y, 1.5 + rng.uniform(0, 0.7))], [0.42, 0.36, 0.33], 5), "#6f4c33", low="#3b2c24", top="#93704a")
    m.add(tube(curve([(2.1, 28, 1.6), (2.5, 29.3, 0.5), (3.2, 30.6, -1.0), (3.4, 31.4, -1.8)], 5), 0.09, 3, False), "#d8c8a0")  # a mooring rope
    m.shaded = 0.4
    m.tris = 620


def Boat(m):
    """Moored, bow to the front, 5.4 long"""
    hull = ball((0, 0, 0), (1.25, 2.9, 1.25), 2)
    hull.V[:, 2] = np.minimum(hull.V[:, 2], 0.42 + 0.14 * (hull.V[:, 1] / 2.9) ** 2)
    hull.V[:, 0] *= 1 - 0.3 * np.clip(hull.V[:, 1] / 2.9, 0, 1) ** 2
    m.add(hull.moved((0, 0, 0.55)), "#8a5f3c", tris=110, low="#4c3324", top="#c79d68", sharp=60)
    m.add(tube([(0, 0.3, 0.6), (0.05, 0.3, 3.4), (0, 0.35, 6.3)], [0.16, 0.13, 0.09], 4), "#a57c52")
    sail = sheet([(0, 0, 0), (0.55, -1.3, 0.1), (0, -2.6, 0), (0.35, -1.1, 2.0), (0, 0, 4.2)], [(0, 1, 3), (1, 2, 3), (0, 3, 4)], 0.07)
    m.add(sail.moved((0, 0.15, 1.7)), "#f4efe2", low="#d8cdb6")
    m.shaded = 0.4
    m.tris = 190


def Menhir(m):
    """A small standing stone of the waking ring, 5 tall"""
    stone = bent(chisel((0, 0, 2.3), (2.7, 1.9, 5.8), 8, 10, 3), 0.45, 5)
    m.add(stone, STONE, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=0.6, sharp=26, tris=84)
    m.add(crown((0.25, 0, 5.05), (1.3, 1.0, 0.45), 3, lumps=5, voxel=0.2), MOSS, tris=40, top=MOSS_TOP, sharp=88)
    m.tris = 120


# ---- what giants left lying about


def WakingRing(m):
    """Where giants wake up: a low worn circle of paving stones, 24 in radius, grass between them. The ground is at 0.5."""
    rng = np.random.default_rng(7)
    turf = wobbly(lathe([(0, -1.5), (24.6, -1.5), (24.2, 0.3), (21, 0.52), (0, 0.6)], sides=20), 0.02, 5)
    m.add(turf, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=80, patchy=0.2)
    rings = ((0, 3.8, 1), (4.25, 9.6, 7), (10.05, 15.9, 11), (16.35, 22.9, 17))
    for k, (r0, r1, count) in enumerate(rings):
        for i in range(count):
            if k == 3 and i in (4, 5, 12):
                continue  # two are gone; grass grew over the gap
            a0 = (i + 0.035 + rng.uniform(-0.02, 0.05)) * 2 * math.pi / count + k * 0.37
            a1 = (i + 0.965 + rng.uniform(-0.05, 0.02)) * 2 * math.pi / count + k * 0.37
            lo, hi = r0 + rng.uniform(-0.1, 0.25), r1 + rng.uniform(-0.7, 0.1)
            rim = []
            if count == 1:
                rim = [(hi * (1 + 0.06 * math.sin(j * 2.2)) * math.cos(j * math.pi / 4), hi * (1 + 0.06 * math.sin(j * 2.2)) * math.sin(j * math.pi / 4)) for j in range(8)]
            else:
                cut = 0.5 / max(lo, 1)  # corners are worn round
                for r, angles in ((hi, (a0 + 0.012, a0 + 0.03 + cut * 0.1, (a0 + a1) / 2, a1 - 0.03 - cut * 0.1, a1 - 0.012)), (lo, (a1 - cut * 0.2, (a0 + a1) / 2, a0 + cut * 0.2))):
                    for j, a in enumerate(angles):
                        worn = 0.4 if j in (0, len(angles) - 1) else 0.0
                        rim.append(((r - worn * (1 if r == hi else -1)) * math.cos(a), (r - worn * (1 if r == hi else -1)) * math.sin(a)))
            rim = np.array(rim)
            mid = rim.mean(0)
            high = 0.78 + rng.uniform(-0.06, 0.1)
            tip = np.array((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))
            n = len(rim)
            V = [(mid[0], mid[1], high + 0.07)]
            V += [(mid[0] + (x - mid[0]) * 0.86, mid[1] + (y - mid[1]) * 0.86, high + (np.array((x, y)) - mid) @ tip) for x, y in rim]
            V += [(x, y, 0.35) for x, y in rim]
            T = []
            for j in range(n):
                b = (j + 1) % n
                T += [(0, 1 + j, 1 + b), (1 + j, 1 + n + j, 1 + n + b), (1 + j, 1 + n + b, 1 + b)]
            slab = Mesh(V, T)
            if slab.normals()[0][2] < 0:
                slab.T = slab.T[:, ::-1]
            shadeof = rng.uniform(0.86, 1.1)
            done = paint(slab, ("#c9bfac", "#bdb5a4", "#d6c8ac")[(i * 2 + k) % 3], sharp=35, patchy=0.25, seed=i + k * 20)
            if (i + k) % 4 == 1:
                done.C[1 + i % n] = linear(MOSS_TOP)  # a corner that the grass has taken
            done.C = np.clip(done.C * shadeof, 0, 1)
            done.C[1 + n :] = linear(MOSS_LOW)  # the foot stands in the grass
            m.add(done)
    m.shaded = 0.3
    m.reach = 2
    m.tris = 1100


def loaf(m, at, long=1.5, turn=0, colour="#c98f4c"):
    bread = ball((0, 0, 0.35), (long * 0.5, long * 0.3, 0.42), 1)
    m.add(bread.moved(at, (0, 0, turn)), colour, top="#e6b878", low="#8f5f30", patchy=0.1, sharp=85, tris=36)


def GiantsTable(m):
    """A flat slab on two boulders, 9 high and 27 wide, and four worn seats. What the village brings lies on its front edge: bread,
    flowers, and the ladder it was carried up on. The game makes it half as big again"""
    rest.fitted(m, [rock((0, 0, 7.3), (27, 17, 3.6), 15, cuts=20, rough=0.02)], 0.7, 8.6, each=22, core=70, deep=0.07, gap=0.035, bulge=0.01, seed=4, mossy=2)
    for s in (-1, 1):
        rest.lump(m, (s * 7.6, 0.4 * s, 2.4), (8.6, 12.5, 8.6), 3 + s, 80, mossy=2)
    for i, (x, y) in enumerate(((-7.4, 14.6), (7.2, 15.2), (7.8, -14.8), (-7.0, -15.4))):
        seat = rock((x, y, 0.9), (9.2, 7.6, 5.2), 20 + i, cuts=16)
        worn = np.hypot((seat.V[:, 0] - x) / 4.4, (seat.V[:, 1] - y) / 3.4)
        seat.V[:, 2] -= 0.7 * np.clip(1 - worn, 0, 1) * (seat.V[:, 2] > 1)  # somebody sat here for a long time
        m.add(seat, STONE, tris=90, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=0.985, sharp=60, seed=i)
        rest.cushion(m, (x + 3.6 * (-1) ** i, y - 1.6, 0.2), (2.6, 2.4, 1.1), i, tris=36)
    rest.cushion(m, (-6.4, -3.6, 8.75), (3.4, 2.6, 0.55), 2, tris=50)
    rest.cushion(m, (7.6, -3.8, 8.75), (2.4, 2.1, 0.5), 3, tris=40)
    top = 9.0
    board = box((0.2, 3.6, top + 0.12), (6.4, 3.6, 0.3), 0.08)
    m.add(board, WOOD, top="#b98d5c", low=WOODLOW, sharp=30)
    for i, (x, y, z, turn) in enumerate(((-1.8, 3.0, 0, 20), (0.1, 2.8, 0, -8), (2.0, 3.1, 0, 14), (-0.9, 4.3, 0, -25), (1.1, 4.4, 0, 30), (0, 3.4, 0.62, 80))):
        loaf(m, (x, y, top + 0.25 + z), 2.0, turn)
    for s in (-1, 1):  # two bunches of meadow flowers
        for i in range(8):
            a, r = i * 2.39996, 0.42 * math.sqrt(i)
            head = np.array((s * 5.4 + r * math.cos(a) * 1.3, 4.0 + r * math.sin(a) * 1.3, top + 0.75 + 0.2 * math.sin(i * 2.3)))
            flower = ball(head, (0.5, 0.5, 0.26), 1)
            m.add(flower, "#fffdf2" if i % 3 else "#f6c93c", patchy=0, sharp=88, tris=20)
        m.add(ball((s * 5.4, 4.0, top + 0.25), (1.7, 1.6, 0.5), 1), LEAF, low=LEAF_LOW, tris=40, sharp=88)
    rest.ladder(m, (3.4, 10.6, 0), 9.6, 12)
    m.reach = 6
    m.tris = 1250


def StoneHand(m):
    """A giant's open right hand that reaches out of the hill, palm to the front, 24 tall, moss on it and a nest where its thumb begins.
    The game makes it half as big again"""
    hand = Model("hand")
    rest.Hand(hand)
    size, turn = 0.6, (56, 0, 180)
    base = np.array((0, -1.0, 5.2))
    where = lambda p: base + rotation(*turn) @ (np.array(p, float) * size)
    for part in hand.parts:
        m.parts.append(part.moved(base, turn, size))
    wrist = [rock((0, -0.6, 2.2), (11.5, 10.5, 12), 5, cuts=16), rock((0.4, -1.8, -0.4), (15, 13, 6), 9)]
    rest.fitted(m, wrist, 0.7, 6.4, each=17, core=36, seed=3, mossy=0.72)
    rest.cushion(m, (-6.6, 2.0, 0.8), (5.2, 4.6, 1.9), 3, tris=56)
    rest.cushion(m, (6.4, 1.0, 0.6), (4.4, 4.4, 1.6), 4, tris=50)
    nest = Model("nest")
    rest.Nest(nest)
    at = where((3.6, 6.0, 6.6))
    for part in nest.parts:
        m.parts.append(part.moved(at, (0, 0, 25), 0.95))
    m.reach = 7
    m.tris = 900


def LakeFace(m):
    """A sleeping giant's face, up out of the bed of the lake, chin to the front; 31 wide, brow and nose about 22 high. Under its lids
    it is not quite dark. The game makes it half as big again"""
    head = Model("head")
    rest.Head(head)
    turn, base = (66, 0, 0), np.array((0, 0, 2.6))
    m.parts += [part.moved(base, turn) for part in head.parts]
    for s in (-1, 1):  # along the lashes of rest.Head
        a = np.radians(np.linspace(212, 328, 9))
        line = np.stack([s * 7.6 + 4.8 * np.cos(a), 14.1 + 3.4 * np.sqrt(np.maximum(1 - (np.cos(a) * 0.9) ** 2 - 0.12, 0)) + 0.55, 4.0 + 2.9 * np.sin(a)], -1)
        m.glow(tube(line, [0.12, 0.22, 0.28, 0.3, 0.32, 0.3, 0.28, 0.22, 0.12], 5).moved(base, turn), RUNE)
    for i in range(7):  # the bed has closed round his neck and ears
        a = i * math.tau / 7 + 0.4
        rest.lump(m, (17 * math.cos(a), 14 * math.sin(a) - 1, 0.4), (9 + i % 3 * 2, 8, 6), 30 + i, 30, (0, 0, math.degrees(a)), mossy=0.8)
    m.reach = 8
    m.tris = 1350


def Fish(m):
    """Has been waiting for somebody to ring; 4.5 long, looks to the front"""
    body = ball((0, 0, 0), (1.25, 2.1, 1.6), 2)
    body.V[:, 0] *= 1 - 0.55 * np.clip(-body.V[:, 1] / 2.1, 0, 1) ** 1.5
    m.add(body, "#f08a4a", tris=90, top="#f6b85c", low="#f7e2c0", sharp=88)
    tail = sheet([(0, -1.6, 0), (0, -3.4, 1.5), (0, -2.8, 0), (0, -3.4, -1.4)], [(0, 1, 2), (0, 2, 3)], 0.12)
    fin = sheet([(0, 0.6, 1.4), (0, -0.2, 2.5), (0, -1.2, 1.2)], [(0, 1, 2)], 0.1)
    m.add(merged(tail, fin), "#d6523f")
    for side in (-1, 1):
        m.add(ball((side * 0.82, 1.15, 0.5), 0.5, 1), "#ffffff", patchy=0)
        m.add(ball((side * 1.05, 1.4, 0.5), 0.25, 1), "#1c1a22", patchy=0)
    m.shaded = 0.3
    m.tris = 220


def Buoy(m):
    """Floats above the bell; the water line is at height 0"""
    float_ = wobbly(lathe([(0, -1.6), (1.8, -1.2), (2.7, -0.2), (2.6, 0.7), (1.9, 1.5), (1.5, 2.2), (0, 2.3)], sides=10), 0.04, 3)
    float_ = paint(float_, "#d6523f", top="#ef8a63", low="#7a3a30", sharp=70)
    float_.C[np.abs(float_.V[:, 2] - 0.9) < 0.5] = linear("#f6f1e6")
    m.add(float_)
    for i in range(3):
        a = i * 2.1
        m.add(tube([(1.5 * math.cos(a), 1.5 * math.sin(a), 2.0), (0.15 * math.cos(a), 0.15 * math.sin(a), 6.9)], 0.16, 4), "#a57c52")
    m.add(lathe([(0, 3.1), (1.05, 3.2), (0.85, 4.7), (0.3, 5.0), (0, 5.0)], sides=7), "#d6a048", top="#f2cf7a")  # a little bell of its own
    m.glow(ball((0, 0, 7.4), 0.75, 1), "#ffe9a8")
    m.tris = 260


# ---- Old Moss's things, in body units (he is 8 times as big)


def MossSeat(m):
    """The boulder he sat down on, 3.9 wide; the top is at 0.66"""
    parts = [rock((0, -0.4, 0.3), (3.8, 2.6, 0.8), 1), rock((0.2, -0.3, 0.1), (3.3, 3.3, 0.6), 2), rock((-1.5, -0.9, 0.1), (1.4, 1.2, 0.7), 3), rock((1.6, -1.1, 0.05), (1.2, 1.3, 0.5), 4)]
    stony(m, parts, 0.07, 1.25, 2, tris=300, mossy=0.86)
    m.tris = 400


def MossBeard(m):
    """A forked beard of moss in fat curling locks, 1.9 wide: long at both sides, short in the middle so that his heart can look out"""
    locks = []
    for i, (x, long, wide, y) in enumerate(((-0.86, 0.62, 0.2, -0.05), (0.86, 0.68, 0.2, -0.05), (-0.62, 1.12, 0.25, 0.03), (0.62, 1.02, 0.25, 0.03), (-0.34, 0.78, 0.23, 0.08), (0.34, 0.86, 0.23, 0.08), (0.02, 0.46, 0.25, 0.1))):
        lock = lathe([(0, -long), (wide * 0.7, -long * 0.78), (wide * 1.05, -long * 0.35), (wide * 0.85, 0.02), (0, 0.13)], sides=6)
        down = np.clip(-lock.V[:, 2] / long, 0, 1)
        lock.V[:, 1] *= 0.62
        lock.V[:, 0] += (0.14 if x >= 0 else -0.14) * down**3 + x  # the tips curl out
        lock.V[:, 1] += y + 0.05 * down
        locks.append(lock)
    for x, z, r in ((-0.55, 0.0, 0.26), (0.0, 0.02, 0.25), (0.5, 0.0, 0.27), (-0.75, -0.28, 0.2), (0.72, -0.3, 0.21), (-0.5, -0.5, 0.21), (0.46, -0.55, 0.22)):
        locks.append(ball((x, 0.12, z), (r, r * 0.75, r), 1))
    beard = rough_(fused(locks, 0.04, 1), 0.16, 0.05, 3)
    done = paint(beard, MOSS, top="#a6d65c", low="#5a9a3c", sharp=85, patchy=0.2)
    done.C *= (0.86 + 0.5 * np.clip(_noise(beard.V, 0.13, 6), -0.3, 0.4))[:, None]
    m.add(done)
    m.shaded = 0.5
    m.tris = 300


def MossTuft(m):
    """A brow or half a moustache: 0.6 wide, thick at one end"""
    tuft = fused([tube(curve([(-0.3, 0, 0), (0, 0.03, 0.05), (0.33, 0, -0.06)], 4), [0.12, 0.13, 0.1, 0.03], 5), ball((-0.16, 0.02, 0.03), (0.17, 0.12, 0.12), 1)], 0.03, 1)
    m.add(tuft, "#7dae4c", top="#b4d86a", low="#4d7a38", sharp=88)
    m.tris = 60


def MossGarden(m):
    """What grows on his back and shoulders after a hundred years: cushions of moss; 2.4 wide"""
    for at, r, seed in (((0, 0, 0.08), (1.2, 0.8, 0.2), 1), ((-0.7, 0.3, 0.1), (0.6, 0.5, 0.18), 2), ((0.8, -0.2, 0.1), (0.55, 0.5, 0.2), 3)):
        m.add(crown(at, r, seed, lumps=7, voxel=0.14), "#6f9a3c", tris=70, top="#a9cf5a", low="#4c7a33", sharp=88)
    m.shaded = 0.4
    m.tris = 210


def Toadstools(m):
    """Two, where nobody has moved for years; the big one is 0.26 tall"""
    toadstool(m, (0, 0, 0), 0.26)
    toadstool(m, (0.17, -0.1, 0), 0.16)
    m.shaded = 0.3
    m.tris = 110
