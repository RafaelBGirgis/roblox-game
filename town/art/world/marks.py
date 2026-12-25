"""Landmarks: the waystone, the mouth of the mine, ruins of the small people, what giants left lying about, Old Moss's things."""
# set: WorldMarks
from model import *

ROUGH = "Waystone GateStone MineMouth GiantsTable StoneHand LakeFace SpringStone SeatStone ListenStone1 ListenStone2 ListenStone3 Castle Arch Pillar Stub Menhir Menhir2 MenhirBroken WakingRing MossSeat".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise, cKDTree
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
        rock((-23, -14, 15), (19, 32, 38), 1), rock((23, -14, 14), (19, 32, 36), 2), rock((0, -28, 18), (48, 14, 42), 4),  # jaws, back
        rock((0, -14, 42), (60, 34, 24), 3, cuts=20), rock((0, -15, 53), (50, 32, 22), 5, cuts=20),  # temples, crown
        rock((-32, -17, 5), (20, 26, 17), 6), rock((33, -18, 5), (20, 26, 18), 7),  # the ground has come up round him
        rock((0, 0.5, 36), (46, 13, 9), 21), rock((-22, 0, 24), (17, 16, 27), 22), rock((22, 0, 24), (17, 16, 27), 23),  # lip, cheeks
        rock((-21, 1, 6), (15.5, 16, 16), 24), rock((21, 1, 6), (15.5, 16, 16), 25),  # the chin, left and right of the way in
        rock((-31, -9, 38), (9, 16, 22), 12), rock((31, -9, 38), (9, 16, 22), 13),  # ears
    ]
    done, _ = fitted(fine(fused(skull, 1.2, 2), 0.8), 8.6, 5, 1750, 0.04, 0.06, "#7a6d58", mossy=0.66)
    m.add(done)
    brow = [rock((s * 15.5, 4.2, 53.0 - 0.4 * s), (31, 12, 9.5), 7 + s, cuts=18).moved((0, 0, 0)) for s in (-1, 1)]
    brow = [r.moved((-s * 15.5, 0, -53)).moved((s * 15.5, 0, 52.4), (4, s * 13, -s * 7)) for s, r in zip((-1, 1), brow)]
    nose = [rock((0, 5.0, 46), (9.5, 13, 21), 31), rock((0, 8.4, 38.6), (15, 13, 8.5), 32)]
    for shapes, seed, tris, size in ((brow, 3, 420, 8.5), (nose, 6, 250, 7.0)):
        done, _ = fitted(fine(fused(shapes, 0.8, 2), 0.55), size, seed, tris, 0.04, 0.05, CRACK, mossy=0.72)
        m.add(done)
    for s in (-1, 1):
        m.add(ball((s * 16, 1.6, 43.0), (9.6, 7.0, 6.6), 3), "#cbb68c", tris=110, low=ROCK_LOW, sharp=88, patchy=0.1)  # lid
        rest.lump(m, (s * 17, 3.6, 34.6), (17, 9, 5.6), 27 + s, 60, (-10, s * 9, s * 6), mossy=2)  # what hangs under it
        a = np.radians(np.linspace(200, 340, 9))
        c, h = np.cos(a), np.sin(a)
        lash = np.stack([s * 16 + 9.4 * c, 2.3 + 7.0 * np.sqrt(np.maximum(1 - (c * 0.95) ** 2 - (h * 0.5) ** 2, 0.02)), 42.4 + 3.6 * h], -1)
        m.add(tube(lash, [0.4, 0.9, 1.1, 1.2, 1.2, 1.2, 1.1, 0.9, 0.4], 5), CRACK, tris=70, patchy=0, sharp=88)
        # moss hangs from his brows, and from his lip down both sides of the way in: it hides the corners of his mouth
        hanging(m, [lock([(s * (7 + i * 4.6), 9.6 - i * 0.9, 56.5 - i * 1.2), (s * (8.6 + i * 4.8), 10.8 - i * 1.0, 52.4 - i * 1.3), (s * (10 + i * 5.0), 9.8 - i * 1.0, 49.4 - i * 1.6 - i % 2 * 2.4)], 2.4, i + 3) for i in range(5)], 150, 3, 0.8)
        hanging(m, [lock([(s * (9 + i * 3.1), 7.4 - i * 0.5, 36.5 - i * 0.9), (s * (11.6 + i * 3.1), 8.9 - i * 0.6, 31.5 - i), (s * (14 + i * 2.8), 8.0 - i * 0.6, 26 - i * 1.2 + i % 2 * 3.4)], 1.9, i + 13) for i in range(5)], 170, 4, 0.7)
    for at, r, seed, tris in (((-1, -14, 61.6), (23, 14, 3.4), 4, 120), ((16, -4, 59.6), (11, 8, 2.6), 6, 60), ((-19, -6, 58.8), (10, 8, 2.6), 7, 60), ((-33, -12, 12), (9, 11, 3), 8, 50), ((34, -13, 12.6), (9, 11, 3), 9, 50)):
        rest.cushion(m, at, r, seed, tris=tris)
    m.add(ball((0, -17.5, 15), (17, 2.5, 21), 2), "#15121c", patchy=0, tris=60)  # the dark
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
    m.reach = 6
    m.shaded = 0.32
    m.tris = 4300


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


RINGS = {  # signs on the stones of the waking ring; x and z are shares of a stone's width and height
    1: [ring_(0, 0, 0.26, 0, math.tau, 12), [(0, 0.26), (0, -0.55)]],
    2: [[(-0.26, 0.1), (0, 0.34), (0.26, 0.1)], [(0, 0.34), (0, -0.5)], [(-0.2, -0.24), (0.2, -0.24)]],
}


def ringstone(m, which, tall, wide, broken=False):
    """An old standing stone, broad and worn, sunk into the turf; a sign of the giants in its front"""
    seed = which * 5 + 2
    body = [rock((0, 0, tall * 0.42), (wide, wide * 0.6, tall * 1.18), seed, cuts=18, rough=0.04), rock((wide * 0.1, 0.1, 0.3), (wide * 1.2, wide * 0.78, tall * 0.42), seed + 1)]
    skin = bent(fine(fused(body, 0.22, 2), 0.18), wide * 0.1 * (-1) ** which, tall)
    if broken:  # its head has come off along a slope
        skin.V[:, 2] = np.minimum(skin.V[:, 2], tall * 0.74 + skin.V[:, 0] * 0.42)
    m.add(skin, STONE, tris=190, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=0.74, sharp=34, patchy=0.3, seed=seed)
    if not broken:
        for line in RINGS[which]:
            P = [(x * wide + wide * 0.1 * (-1) ** which * 0.3, z * wide + tall * 0.56) for x, z in line]
            P = [(x, front(skin, x, z, 0.3) + 0.02, z) for x, z in P]
            m.add(tube(curve(P, max(4, len(P))), 0.13, 4), CRACK, patchy=0, sharp=80)
        top = skin.V[skin.V[:, 2].argmax()]
        rest.cushion(m, (top[0], top[1], top[2] - 0.12), (wide * 0.3, wide * 0.24, 0.36), seed, tris=30)
    rest.cushion(m, (wide * 0.5 * (-1) ** which, 0.9, 0.1), (1.3, 1.0, 0.5), seed + 1, tris=30)
    m.tris = 330


def Menhir(m):
    """A standing stone of the waking ring, 5 tall"""
    ringstone(m, 1, 5, 4.2)


def Menhir2(m):
    ringstone(m, 2, 5, 3.6)


def MenhirBroken(m):
    """What is left of one"""
    ringstone(m, 2, 3.4, 4.0, True)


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


# ---- Old Moss's things, in body units (he is 14 times as big)


OLD, OLD_TOP, OLD_LOW = "#6f9440", "#9dbb58", "#4a6b2f"  # moss that has hung for a hundred years


def lock(points, wide, seed=0, flat=0.6):
    """One hanging lock of moss: thick in the middle, thin at its end, waving a little"""
    rng = np.random.default_rng(seed)
    P = curve(points, 7)
    P[1:, 0] += np.sin(np.linspace(0, 3.4, 6) + rng.uniform(0, 6)) * wide * 0.28
    skin = tube(P, wide * np.array((0.62, 0.95, 1.05, 0.98, 0.8, 0.52, 0.12)), 7)
    mid = P[:, 1].mean()
    skin.V[:, 1] = mid + (skin.V[:, 1] - mid) * 1.0
    return skin


def hanging(m, locks, tris, seed=0, voxel=0.045):
    """Locks grown together at their roots; what lies behind is darker, so that every lock is seen by itself"""
    skin = rough_(fused(locks, voxel, 1), voxel * 2.7, voxel * 0.55, seed)
    done = paint(skin, OLD, top=OLD_TOP, low=OLD_LOW, sharp=80, patchy=0.2, seed=seed)
    around = cKDTree(skin.V).query(skin.V, k=40)[1]
    crest = skin.V[:, 1] - skin.V[around, 1].mean(1)  # how far it stands out of what is round it
    done.C = np.clip(done.C * (1 + np.clip(crest / voxel / 0.8, -1, 1) * 0.35)[:, None], 0, 1)
    m.add(done, tris=tris)


def MossFace(m):
    """What time made of Old Moss's face, laid over the sculpted golem's: a heavy stone brow, lids that have not opened for a hundred
    years, a long worn nose, and a beard of moss that hides his mouth and hangs down on his chest. The middle of his head is 4 above
    the model's foot, his face looks to the front"""
    up = 4.0
    at = lambda x, y, z: (x, y, z + up)
    for s in (-1, 1):
        rest.lump(m, at(s * 0.43, 1.2, 0.54), (0.86, 0.6, 0.32), 7 + s, 80, (6, s * 13, -s * 9), mossy=0.72)  # brow, sinking outwards
        lid = ball(at(s * 0.37, 1.1, 0.13), (0.3, 0.36, 0.25), 3)
        m.add(lid, "#d9c7a0", tris=100, low=ROCK_LOW, sharp=88, patchy=0.06)
        rest.lump(m, at(s * 0.4, 1.12, -0.16), (0.62, 0.42, 0.24), 17 + s, 50, (-14, s * 8, s * 5), mossy=2)  # what hangs under his eyes
        a = np.radians(np.linspace(196, 344, 9))
        c, h = np.cos(a), np.sin(a)
        skin = lambda x, z: 1.1 + 0.36 * np.sqrt(np.maximum(1 - (x / 0.3) ** 2 - (z / 0.25) ** 2, 0.03))
        x, z = 0.285 * c, 0.135 * h - 0.015
        lash = np.stack([s * 0.37 + x, skin(x, z) + 0.006, z + 0.13 + up], -1)
        m.add(tube(lash, np.array((0.3, 0.7, 0.95, 1, 1, 1, 0.95, 0.7, 0.3)) * 0.042, 5), "#3d3226", patchy=0, sharp=88)
    # one long worn stone for a nose
    nose = fused([rock(at(0, 1.4, 0.2), (0.3, 0.36, 0.7), 5), rock(at(0, 1.5, -0.04), (0.42, 0.44, 0.44), 6, cuts=10), rock(at(0, 1.42, -0.12), (0.62, 0.32, 0.24), 8)], 0.03, 3)
    m.add(nose, ROCK, tris=130, top=ROCK_TOP, low=ROCK_LOW, sharp=60, seed=5)
    # moss for eyebrows, hanging over the outer corners
    for s in (-1, 1):
        hanging(m, [lock([at(s * (0.2 + i * 0.13), 1.42 - i * 0.03, 0.66 - i * 0.035), at(s * (0.3 + i * 0.14), 1.53 - i * 0.03, 0.56 - i * 0.05), at(s * (0.42 + i * 0.15), 1.47 - i * 0.05, 0.42 - i * 0.08)], 0.09, i + 3) for i in range(4)], 100, 3)
    # the beard: from ear to ear, longest in the middle
    locks = []
    for row, (y, top, long, count, reach) in enumerate(((1.1, -0.34, 1.0, 9, 0.84), (1.28, -0.36, 1.12, 7, 0.6), (1.42, -0.44, 0.82, 5, 0.36))):
        for i in range(count):
            t = (i / (count - 1) * 2 - 1) if count > 1 else 0
            x = t * reach
            drop = long * (1 - 0.62 * abs(t) ** 1.7) * (1 + 0.12 * math.sin(i * 2.6 + row))
            back = 0.3 * abs(t) ** 2
            z0 = top + 0.24 * abs(t) ** 2
            locks.append(lock([at(x, y - back - 0.12, z0 + 0.06), at(x * 1.04, y - back + 0.03, z0 - drop * 0.45), at(x * 0.78, y - back - 0.05, z0 - drop)], 0.155 - 0.02 * row, i + row * 10))
    # and a moustache, parted under the nose
    for s in (-1, 1):
        for i in range(3):
            locks.append(lock([at(s * 0.05, 1.5, -0.3 - i * 0.05), at(s * (0.3 + 0.05 * i), 1.55 - 0.03 * i, -0.36 - i * 0.12), at(s * (0.68 - 0.13 * i), 1.3 + 0.05 * i, -0.62 - i * 0.16)], 0.105, i + 40 + s))
    hanging(m, locks, 760, 5)
    m.shaded = 0.5
    m.reach = 0.5
    m.tris = 1500


def MossGarden(m):
    """What grows where nothing has moved for a hundred years: soft cushions of moss, 2.4 wide"""
    for at, r, seed in (((0, 0, 0.02), (1.15, 0.78, 0.2), 1), ((-0.7, 0.3, 0.02), (0.62, 0.52, 0.27), 2), ((0.75, -0.2, 0.02), (0.6, 0.55, 0.3), 3), ((0.1, -0.5, 0.0), (0.5, 0.4, 0.24), 4)):
        dome = rough_(ball(r=1, detail=3), 0.5, 0.25, seed)
        dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.4)
        m.add(dome.moved(at, size=r), OLD, tris=70, top=OLD_TOP, low=OLD_LOW, sharp=88)
    m.shaded = 0.4
    m.tris = 270


# His runes. They lie on the skin of the sculpted golem (art/golem, set GolemFieldstone), so they are laid out on that: each is made in
# the axes of the limb that carries it, 4 above the model's foot like his face. MossRuneN are dark strokes, MossLitN the same awake.


def limbskin(name, at_=(0, 0, 0), turn=(0, 0, 0)):
    """The skin of one limb; at_, turn: where that limb is and how it is turned, seen from the one the runes are made for"""
    import re as _re
    import picture
    row = _re.search(rf'\t{name} = {{ On = "\w+", At = v\(([^)]*)\), Size = v\(([^)]*)\)', open(f"{picture.TOWN}/src/shared/Config/GolemMeshData/Fieldstone.luau").read())
    at, size = (np.array([float(v) for v in t.split(",")]) for t in row.groups())
    V, T, _, _ = picture.stored("GolemFieldstone", name)
    V = V * size + at
    V = np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1) @ rotation(*turn).T + at_
    return BVHTree.FromPolygons(V.tolist(), T.tolist())


SPIRAL = [((0.035 + t * 0.25) * math.cos(1.2 + t * 10.2), 0.1 + (0.035 + t * 0.25) * math.sin(1.2 + t * 10.2)) for t in np.linspace(0, 1, 16)]
SIGNS = {
    1: ("RightUpperArm", (0.34, 0.04), [SPIRAL, [(-0.3, -0.3), (-0.1, -0.33), (0.1, -0.33), (0.3, -0.3)]]),
    2: ("LeftUpperArm", (-0.34, 0.04), [[(0.26 * math.cos(a), 0.12 + 0.26 * math.sin(a)) for a in np.linspace(math.pi, 0, 9)], [(0, 0.38), (0, 0.1), (0, -0.36)], [(-0.2, -0.18), (0, -0.02), (0.2, -0.18)]]),
}


def sign(m, which, lit):
    name, (cx, cz), lines = SIGNS[which]
    side = 1 if name.startswith("Right") else -1
    # as World/Moss holds his arms: the stones of his shoulders hang over the runes
    trees = (limbskin(name), limbskin("UpperTorso", (-1.8 * side, 0.04, -0.2), (7, 0, 0)))
    for line in lines:
        P = []
        smooth_ = curve(np.array(line) * 1.35, max(8, len(line) * 2))
        for x, z in smooth_[:, :2] if smooth_.shape[1] == 2 else smooth_[:, (0, 1)]:
            hits = [tree.ray_cast(Vector((cx + x + dx, 5, cz + z + dz)), Vector((0, -1, 0)))[0] for tree in trees for dx, dz in ((0, 0), (0.05, 0), (-0.05, 0), (0, 0.05), (0, -0.05))]
            P.append((cx + x, max(h[1] for h in hits if h), cz + z + 4))
        P = np.array(P)
        for _ in range(12):  # a stroke bridges the joints between his stones
            P[1:-1, 1] = np.maximum(P[1:-1, 1], (P[:-2, 1] + P[2:, 1]) / 2)
        stroke = tube(P, 0.05 if lit else 0.045, 4)
        stroke.V[:, 1] += 0.035 if lit else 0.02
        m.glow(stroke, RUNE) if lit else m.add(stroke, "#42382c", patchy=0, sharp=80)
    m.shaded = 0
    m.tris = 400


def MossRune1(m):
    sign(m, 1, False)


def MossRune2(m):
    sign(m, 2, False)


def MossLit1(m):
    sign(m, 1, True)


def MossLit2(m):
    sign(m, 2, True)


def MossSeat(m):
    """The boulder he sat down on, 3.9 wide; the top is at 0.66"""
    parts = [rock((0, -0.4, 0.3), (3.8, 2.6, 0.8), 1), rock((0.2, -0.3, 0.1), (3.3, 3.3, 0.6), 2), rock((-1.5, -0.9, 0.1), (1.4, 1.2, 0.7), 3), rock((1.6, -1.1, 0.05), (1.2, 1.3, 0.5), 4)]
    stony(m, parts, 0.07, 1.25, 2, tris=300, mossy=0.86)
    m.tris = 400
