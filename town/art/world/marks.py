"""Landmarks: the waystone, the mouth of the mine, ruins of the small people, what giants left lying about, Old Moss's things."""
# set: WorldMarks
from model import *

ROUGH = "Waystone GateStone MineMouth GiantsTable StoneHand LakeFace SpringStone SeatStone ListenStone1 ListenStone2 ListenStone3 Castle Arch Pillar Stub Menhir Menhir2 MenhirBroken WakingRing MossSeat ListenRune1 ListenRune2 ListenRune3 MossRune1 MossRune2 MossFace".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise, cKDTree
from nature import chisel, fitted
from downs import melt, skin_of, thinned
import rest  # the sleepers' heads and hands: made there, used here too

RUNE = "#7fe6f2"

STONE, LIGHT, FOOT = ROCK, ROCK_TOP, ROCK_LOW
WOOD, WOODLOW, ROOF, ROOFTOP = "#8a5f3c", "#553a28", "#84523f", "#a0755a"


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
        rest.mossed(m, skin, 0.55, 0.34, 34, seed)
        m.tris = 230
        return
    stone = built({1: ListenStone1, 2: ListenStone2, 3: ListenStone3}[seed])
    m.add(engraved(stone, rune, (0, 0, 0), (0, -1, 0), (1, 0, 0), (0, 0, 1), 0.5), "#ffffff", patchy=0, sharp=80)
    m.shaded = 0
    m.tris = 999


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


MINE, MINE_TOP, MINE_LOW, NIGHT = "#8f8878", "#a69f8c", "#645e52", "#0c0a0e"


def mine_field(X):
    """How far each place is from the skin of the head over the mine: the eldest face of Giants' Rest from the crown to the upper lip, and
    below it his open mouth, 26 wide and 30 high, that goes back into the dark"""
    F = (X - (0, -9.5, 42.6)) / (1.32, 1.05, 0.86)
    d = rest.face_field(F) * 0.92
    M = X * (1, 1, 1)
    M[..., 0] = np.abs(M[..., 0])
    d = np.maximum(d, 27 - X[..., 2])
    d = melt(d, rest.ellipsoid(X, (0, -17, 34), (28, 17, 22)), 8)  # the skull behind
    d = melt(d, rest.limb(M, (20.5, -5, 33), (21.0, -2.0, 6), 8.5, 9.5), 6)  # the corners of his mouth, the jaw
    d = melt(d, rest.limb(M, (24, -14, 26), (25, -13, 0), 13, 14), 7)
    d = melt(d, rest.limb(X, (-15, 2.5, 33.5), (15, 2.5, 33.5), 4.0, 4.0), 4)  # the upper lip
    d = melt(d, rest.ellipsoid(X, (0, -27, 14), (30, 7, 26)), 6)  # what the mouth goes back into
    high = np.where(X[..., 2] > 18, np.hypot(X[..., 0], (X[..., 2] - 18) * 1.08), np.abs(X[..., 0]))  # an arch
    way = np.maximum(high - (13.2 - 0.12 * np.maximum(2 - X[..., 1], 0)), -23.5 - X[..., 1])
    d = rest.dig(d, way, 1.6)
    ground = np.maximum(rest.limb(M, (27, -9, -3), (22, 6, -4), 9, 7), high * -1 + 14)  # the earth has come up round him
    return np.maximum(melt(d, ground, 4), -2.5 - X[..., 2])


def MineMouth(m):
    """A sleeping giant's head up to the chin in the ground, 66 tall; its open mouth is the mine. The opening is 26 wide and 30 high,
    between x = -13 and 13; it goes back to y = -23 and gets darker till one sees nothing"""
    skin = skin_of(mine_field, (-46, -38, -4), (46, 24, 74), 1.0)
    V = skin.V
    inside = (np.abs(V[:, 0]) < 14) & (V[:, 2] < 32) & (V[:, 1] < 1)
    front = np.clip((V[:, 1] + 2) / 5, 0, 1) * np.clip((20 - np.abs(V[:, 0])) / 5, 0, 1) * np.clip((62 - V[:, 2]) / 4, 0, 1)
    laid, joint = stones(skin, 15, 0.07, 0.03, 6)
    calm = np.where(inside, 1, front)
    skin = Mesh(V + (laid.V - V) * (1 - calm)[:, None], skin.T)
    head = paint(skin, MINE, top=MINE_TOP, low=MINE_LOW, joint=joint * (1 - 0.8 * calm), crack="#4a4438", patchy=0.22, sharp=38, seed=3)
    F = np.abs((V - (0, -9.5, 42.6)) / (1.32, 1.05, 0.86)) * (1, 0, 0) + (V - (0, -9.5, 42.6)) / (1.32, 1.05, 0.86) * (0, 1, 1)
    dark = np.zeros(len(V))
    for at, r, much in (((9.4, 16, 6.6), (9.6, 8, 4.6), 0.6), ((3.2, 23, -9.4), (3.4, 5, 2), 0.4)):  # sockets, nostrils
        dark = np.maximum(dark, much * np.clip(1.5 - 1.5 * np.linalg.norm((F - at) / r, axis=1), 0, 1))
    head.C *= (1 - dark)[:, None]
    m.parts.append(thinned(head, 1750, np.where(inside, 0.8, 0.05 + 0.95 * np.clip((-6 - V[:, 1]) / 8, 0, 1))))
    tree = BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    for k in (-1, 1):  # the lids meet in one dark line
        line = []
        for x in np.linspace(-6.6, 6.6, 7):
            line.append(np.array(tree.ray_cast(Vector(((k * 9.4 + x) * 1.32, 60, (0.5 - 1.5 * (1 - (x / 6.6) ** 2)) * 0.86 + 42.6)), Vector((0, -1, 0)))[0]))
        m.add(tube(line, [0.2, 0.6, 0.75, 0.8, 0.75, 0.6, 0.2], 3, False), "#3b352c", patchy=0, sharp=88)
    over = Mesh(skin.V, skin.T[(skin.V[skin.T][:, :, 2] > 50).all(1)])
    rest.mossed(m, over, 0.72, 0.9, 170, 3, 0.4, 0.8)
    # the floor: worn slabs, one behind the other
    for i in range(6):
        slab = rock((0, 1.4 - i * 3.9, 0.5 - i * 0.05), (26.4, 4.3, 1.5), 50 + i, cuts=5, detail=2)
        m.add(slab, MINE, tris=34, top=MINE_TOP, low=MINE_LOW)
    # timber: two leaning posts, a sagging lintel, braces; further in a second, narrower frame that is almost lost in the dark
    for y, r, k in ((7.6, 1.6, 0.98), (-8.5, 1.2, 0.86)):
        for side in (-1, 1):
            m.add(beam((side * 13.4 * k, y + 0.8, -0.5), (side * 12.4 * k, y, 28.5 * k), r, side + 2), WOOD, low=WOODLOW, top=WOOD, sharp=30)
            if k == 1:
                m.add(beam((side * 12.8, y + 0.2, 20), (side * 6.6, y + 0.4, 28.2), 0.9, side + 5, 5), WOOD, low=WOODLOW, sharp=30)
        m.add(tube(curve([(-14.6 * k, y, 29.2 * k), (-5, y, 28.4 * k), (5, y, 28.2 * k), (14.8 * k, y, 29.3 * k)], 5), [r * 1.1, r, r, r, r * 1.1], 6), WOOD, low=WOODLOW, top="#94704a", sharp=30)
    for x, y, z in ((-8.6, 3.6, 20.4), (6.4, -10.5, 17.0)):  # two small lamps, the second far in
        m.add(merged(tube([(x, y, z + 2), (x, y, 28 if y > 0 else 24.5)], 0.12, 3), drum((x, y, z + 1.5), 0.95, 0.8, 0.2, 5), drum((x, y, z - 0.3), 0.8, 0.35, sides=5)), "#4a4640", patchy=0)
        m.glow(drum((x, y, z), 0.6, 1.5, 0.5, 5), "#d99a4a" if y > 0 else "#a8672a")
    # rails out of the mouth, with an ore cart beside them
    for side in (-1, 1):
        m.add(tube(curve([(side * 3.6, -16, 0.3), (side * 3.6, 4, 1.0), (side * 3.6 + 1.5, 22, 0.75), (side * 3.6 + 5, 38, 0.5)], 7), 0.36, 3), "#54575c", top="#777a80")
    for i in range(7):
        at = 6 + i * 4.9
        x = 0.016 * (at - 4) ** 1.65
        m.add(box((x, at, 0.35), (11.5, 1.5, 0.8), 0, (0, 0, -8 - i * 2.2 + 9 * math.sin(i * 1.7))), "#6d4f37", low=WOODLOW, top="#8a6a4a", sharp=30)
    cart = box((0, 0, 3.4), (6.4, 8.4, 4.6), 0.5)
    cart.V[:, :2] *= (0.8 + 0.2 * (cart.V[:, 2] - 1.1) / 4.6)[:, None]
    cart = merged(cart, *[drum((sx * 3.5, sy * 2.6, 1.5), 1.5, 0.8, sides=8, turn=(0, 90, 0)).moved((sx * -0.4, 0, 0)) for sx in (-1, 1) for sy in (-1, 1)])
    m.add(cart.moved((-21.5, 19, 0.2), (0, 0, 24)), "#64564a", top="#86735f", low="#3f342c", sharp=30)
    for i in range(5):
        m.add(rock((-21.5 + (i % 2) * 2.2 - 1, 16.5 + i * 1.3, 6.0 + (i % 3) * 0.4), (2.8, 2.6, 2.2), 60 + i, detail=1), ("#7f8a8e", "#8f8878", "#6f6a60")[i % 3], tris=30)
    for part in m.parts:  # nobody has seen the end of it
        way = np.clip((3.0 - part.V[:, 1]) / 15, 0, 1) * (np.abs(part.V[:, 0]) < 14.5) * (part.V[:, 2] < 31.5)
        part.C = part.C * (1 - way[:, None]) ** 2.2 + linear(NIGHT) * way[:, None]
    m.reach = 6
    m.shaded = 0.32
    m.tris = 3600


# ---- ruins of the small people


def tower(x, y, tall, r=2.1, seed=0):
    t = wobbly(lathe([(0, -0.3), (r * 1.2, -0.3), (r * 1.02, 1.2), (r * 0.9, tall * 0.7), (r * 0.94, tall - 0.5), (r * 1.3, tall), (r * 1.3, tall + 0.9), (0, tall + 0.9)], sides=10), 0.05, 4, seed)
    return bent(t, 0.35 * math.sin(seed * 2.2), tall).moved((x, y, 0), (0, 0, seed * 40))


def hat(m, x, y, z, r, tall, seed=0, tris=None):
    """A red cone roof that bends at the tip"""
    cone = lathe([(0, -0.1), (r * 0.9, -0.1), (r * 1.08, -0.35), (r * 0.78, tall * 0.22), (r * 0.36, tall * 0.62), (r * 0.1, tall * 0.92), (0, tall)], sides=9)
    cone = bent(wobbly(cone, 0.05, 5, seed), 0.6 * math.cos(seed * 1.9), tall)
    m.add(cone.moved((x, y, z), (0, 0, seed * 70)), ROOF, tris=tris, top=ROOFTOP, low="#593628", sharp=50, seed=seed)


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
    m.add(roof.moved((0.3, -2, 5.9), (0, 0, 4)), ROOF, top=ROOFTOP, low="#593628", sharp=30)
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
        m.cut(RINGS[which], (wide * 0.03 * (-1) ** which, 0, tall * 0.56), (0, -1, 0), (1, 0, 0), (0, 0, 1), 0.3, lift=0.03, size=wide)
    rest.mossed(m, skin, 0.62, 0.12, 44, seed)
    m.tris = 260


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
    """Where giants wake up: the floor of an old circle, about 24 in radius. Worn flags of all shapes, some broken, sunk or long gone, the
    ground itself between them; it lies on the ground, which is at 0"""
    rng = np.random.default_rng(11)
    seeds = [np.zeros(2)]
    for r, count in ((7.0, 6), (13.2, 11), (19.4, 16), (25.6, 21), (32, 24)):
        for i in range(count):
            a = (i + rng.uniform(-0.24, 0.24)) * math.tau / count + r
            seeds.append((r + rng.uniform(-1.1, 1.1)) * np.array((math.cos(a), math.sin(a))))
    seeds = np.array(seeds)
    gone = {5, 11, 16, 21, 22, 27, 30, 33, 36, 37, 42, 43, 47, 50, 51, 54}
    for k, c in enumerate(seeds):
        far = np.hypot(*c)
        if far > 28 or k in gone or (k and rng.random() < (0.0 if far < 17 else 0.1)):
            continue
        rim = [c + 9 * np.array((math.cos(a), math.sin(a))) for a in np.arange(16) * math.tau / 16]
        cuts = [((c + o) / 2, o - c, rng.uniform(0.28, 0.62)) for i, o in enumerate(seeds) if i != k and np.hypot(*(o - c)) < 16]
        if far > 17:  # the outermost are broken off
            way = c / far
            a = rng.uniform(-0.7, 0.7)
            cuts.append((c + way * rng.uniform(0.4, 2.6), np.array((way[0] * math.cos(a) - way[1] * math.sin(a), way[0] * math.sin(a) + way[1] * math.cos(a))), 0))
        elif k % 5 == 2:  # one corner has gone
            a = rng.uniform(0, math.tau)
            way = np.array((math.cos(a), math.sin(a)))
            cuts.append((c + way * 1.6, way, 0))
        for middle, way, gap in cuts:
            way = way / np.linalg.norm(way)
            d = [(p - middle) @ way + gap for p in rim]
            out = []
            for i, p in enumerate(rim):
                q, e = rim[(i + 1) % len(rim)], d[(i + 1) % len(rim)]
                if d[i] <= 0:
                    out.append(p)
                if (d[i] <= 0) != (e <= 0):
                    out.append(p + (q - p) * d[i] / (d[i] - e))
            rim = out
        rim = [p for i, p in enumerate(rim) if np.hypot(*(p - rim[i - 1])) > 0.7]
        if len(rim) < 3:
            continue
        rim = np.array(rim) + rng.normal(size=(len(rim), 2)) * 0.12
        mid, n = rim.mean(0), len(rim)
        high = rng.uniform(0.16, 0.42)
        tip = rng.normal(size=2) * (0.022 if far < 17 else 0.045)
        top = [(*(mid + (p - mid) * 0.9), high + (p - mid) @ tip) for p in rim]
        V = [(*mid, high + 0.03)] + top + [(*p, -0.5) for p in rim]
        T = []
        for i in range(n):
            b = (i + 1) % n
            T += [(0, 1 + i, 1 + b), (1 + i, 1 + n + i, 1 + n + b), (1 + i, 1 + n + b, 1 + b)]
        slab = Mesh(V, T)
        done = paint(slab, ("#978e7a", "#8c8472", "#a0957e", "#90866f")[k % 4], sharp=30, patchy=0.35, seed=k)
        done.C *= rng.uniform(0.86, 1.08)
        done.C[1 + n :] = linear("#565238")  # its foot stands in earth
        for i in range(n):
            if rng.random() < 0.16:  # a corner that the moss has taken
                done.C[1 + i] = linear(MOSS) * 0.6 + done.C[1 + i] * 0.4
        m.add(done)
    m.cut([ring_(0, 0, 2.5, 0.3, 5.6, 9), [(0, 1.5), (0, -1.5)], [(-0.9, 0.5), (0, 1.5), (0.9, 0.5)]], (0, 0, 0), (0, 0, -1), (1, 0, 0), (0, 1, 0), 0.45, lift=0.03)
    m.shaded = 0.25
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


OLD, OLD_TOP, OLD_LOW = "#5d7038", "#748344", "#3f5029"  # moss that has hung for a hundred years


def MossFace(m):
    """What time made of Old Moss's face, laid over the sculpted golem's: a heavy brow, lids that have not opened for a hundred years, a
    long worn nose, a quiet mouth, and a beard of moss that hangs down on his chest. The middle of his head is 4 above the model's
    foot, his face looks to the front"""
    size, ahead, up = (0.0435, 0.041, 0.041), 0.83, 4.0  # the face of the eldest of Giants' Rest, as wide as his head
    put = lambda mesh: mesh.moved((0, ahead, up), size=size)

    def field(X):  # only the front of it: his own head is behind
        d = np.maximum(rest.face_field(X), -6 - X[..., 1])
        return -melt(-d, 18.5 - X[..., 2], 7)

    skin = skin_of(field, (-30, -9, -34), (30, 38, 24), 0.8)
    V, X = skin.V, np.abs(skin.V) * (1, 0, 0) + skin.V * (0, 1, 1)
    face = paint(skin, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=OLD, mossy=0.7, patchy=0.18, sharp=38, seed=5)
    dark = np.zeros(len(V))
    for at, r, much in (((9.4, 16, 6.6), (9.6, 8, 4.6), 0.62), ((3.2, 23, -9.4), (3.4, 5, 2), 0.5), ((14, 14, -13), (4.5, 7, 7), 0.3)):
        dark = np.maximum(dark, much * np.clip(1.5 - 1.5 * np.linalg.norm((X - at) / r, axis=1), 0, 1))
    face.C *= (1 - dark)[:, None]
    m.parts.append(put(thinned(face, 800, 0.05 + 0.95 * np.clip((9 - V[:, 1]) / 7, 0, 1))))
    tree = BVHTree.FromPolygons(V.tolist(), skin.T.tolist())
    onto = lambda x, z: np.array(tree.ray_cast(Vector((x, 60, z)), Vector((0, -1, 0)))[0])
    lines = [[onto(k * 9.4 + x, 0.5 - 1.5 * (1 - (x / 6.6) ** 2)) for x in np.linspace(-6.6, 6.6, 6)] for k in (-1, 1)]
    lines += [[onto(x, -15.6 - 0.006 * x * x) + (0, 0.3, 0) for x in np.linspace(-7.4, 7.4, 6)]]
    for line in lines:
        m.add(put(tube(line, [0.2, 0.7, 0.85, 0.85, 0.7, 0.2], 3, False)), CRACK, patchy=0, sharp=88)
    rng = np.random.default_rng(5)
    for row, (count, wide, long) in enumerate(((17, 20, 21), (14, 17, 18), (9, 11, 13))):
        for i in range(count):
            x = wide * (2 * (i + 0.5) / count - 1) + rng.uniform(-0.6, 0.6)
            y, z = 10 + 4.5 * row - 0.022 * x * x, -20.5 - 1.5 * row + 0.045 * x * x
            fall = long * rng.uniform(0.85, 1.15) * (1 - 0.5 * abs(x) / 20) + 4
            strand = tube([(x, y - 2, z + 2.5), (x * 0.97, y + 1.5, z - fall * 0.5), (x * 0.86, y - 0.5, z - fall)], [1.7, 2.1, 0.1], 3, False)
            m.add(put(strand), OLD_LOW if (i + row) % 3 == 0 else OLD, top=OLD_TOP, low=OLD_LOW, sharp=88)
    m.shaded, m.reach, m.tris = 0.5, 0.5, 1500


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
    return Mesh(V, T)


SPIRAL = [((0.035 + t * 0.25) * math.cos(1.2 + t * 10.2), 0.1 + (0.035 + t * 0.25) * math.sin(1.2 + t * 10.2)) for t in np.linspace(0, 1, 15)]
SIGNS = {
    1: ("RightUpperArm", (0.34, 0.04), [SPIRAL, [(-0.3, -0.3), (-0.1, -0.33), (0.1, -0.33), (0.3, -0.3)]]),
    2: ("LeftUpperArm", (-0.34, 0.04), [[(0.26 * math.cos(a), 0.12 + 0.26 * math.sin(a)) for a in np.linspace(math.pi, 0, 9)], [(0, 0.38), (0, 0.1), (0, -0.36)], [(-0.2, -0.18), (0, -0.02), (0.2, -0.18)]]),
}


def sign(m, which, lit):
    name, (cx, cz), lines = SIGNS[which]
    side = 1 if name.startswith("Right") else -1
    # as World/Moss holds his arms: where the stones of his shoulders hang over them, the runes go on in those
    skin = merged(limbskin(name), limbskin("UpperTorso", (-1.8 * side, 0.04, -0.2), (7, 0, 0)))
    smooth = [curve(np.array(line) * 1.35, len(line) if len(line) > 3 else len(line) * 2) for line in lines]
    cutting = engraved(skin, smooth, (cx, 0, cz), (0, -1, 0), (1, 0, 0), (0, 0, 1), 0.1, 0.022 if lit else 0.012).moved((0, 0, 4))
    m.glow(cutting, RUNE) if lit else m.add(cutting, "#776d5b", patchy=0, sharp=80)
    m.shaded = 0
    m.tris = 999


def MossRune1(m):
    sign(m, 1, False)


def MossRune2(m):
    sign(m, 2, False)


def MossLit1(m):
    sign(m, 1, True)


def MossLit2(m):
    sign(m, 2, True)


def MossCave(m):
    """What lies behind the opening of Old Moss's chest, in the axes of his torso, 4 above the model's foot: a cave that runs back into the
    dark, and in it, on two ledges, a few houses with a light in the window. 1 is 14 studs"""
    rng = np.random.default_rng(4)
    sides, rings = 14, ((0.97, 1.03, 1.06), (0.84, 1.05, 0.98), (0.62, 0.99, 0.9), (0.36, 0.84, 0.76), (0.12, 0.62, 0.56), (0.02, 0.3, 0.3))
    V, C = [], []
    stone = linear("#8a806c")
    for k, (y, wide, high) in enumerate(rings):
        for i in range(sides):
            a = i * math.tau / sides
            r = 1 + rng.uniform(-0.07, 0.05) * (k > 0)
            x, z = wide * r * np.sign(math.cos(a)) * abs(math.cos(a)) ** 0.8, high * r * np.sign(math.sin(a)) * abs(math.sin(a)) ** 0.8
            V.append((x, y, max(z, (-1.02, -0.86, -0.76, -0.64, -0.53, -0.42)[k]) - 0.2))
            C.append(stone * (0.42, 0.26, 0.13, 0.06, 0.02, 0.01)[k] * rng.uniform(0.85, 1.15) + linear("#0a090c") * 0.6)
    n = len(V)
    V += [(x * 1.03, y - 0.05 * (y < 0.95), z * 1.03) for x, y, z in V]  # the back of the shell, which nobody sees
    C += C[:n]
    T = []
    for k in range(len(rings) - 1):
        for i in range(sides):
            a, b = k * sides + i, k * sides + (i + 1) % sides
            T += [(a, b, b + sides), (a, b + sides, a + sides), (n + a, n + b + sides, n + b), (n + a, n + a + sides, n + b + sides)]
    last = (len(rings) - 1) * sides
    for i in range(sides):
        j = (i + 1) % sides
        T += [(i, n + j, j), (i, n + i, n + j)]
        T += [(last, last + i, last + j), (n + last, n + last + j, n + last + i)] if 0 < i < sides - 1 else []
    shell = Mesh(V, T, np.array(C), np.full(len(V), 30.0))
    if np.einsum("ij,ij->", *(lambda a, b, c: (a, np.cross(b, c)))(*(shell.V[shell.T[:, i]] for i in range(3)))) < 0:
        shell.T = shell.T[:, ::-1]
    m.add(shell)
    dim = lambda y: 0.1 + 0.55 * max(y - 0.1, 0)  # how much of the day comes so far in
    for at, size, seed in (((-0.42, 0.42, -0.86), (0.95, 0.55, 0.34), 3), ((0.5, 0.34, -0.72), (0.8, 0.5, 0.6), 5), ((0.1, 0.72, -1.06), (1.6, 0.5, 0.2), 8)):
        ledge = paint(rock(at, size, seed, cuts=16, detail=2), "#8a806c", sharp=35)
        ledge.C *= dim(at[1])
        m.add(ledge, tris=44)
    houses = ((-0.62, 0.5, -0.7, 0.24, 18), (-0.3, 0.38, -0.71, 0.2, -8), (0.3, 0.42, -0.44, 0.22, 10), (0.62, 0.3, -0.45, 0.19, -20), (0.12, 0.74, -0.97, 0.21, -14), (-0.02, 0.2, -0.62, 0.17, 5))
    for i, (x, y, z, w, turn) in enumerate(houses):
        wall = box((0, 0, w * 0.35), (w, w * 0.8, w * 0.75), 0)
        roof = Mesh([(-w * 0.6, -w * 0.52, w * 0.68), (w * 0.6, -w * 0.52, w * 0.68), (w * 0.6, w * 0.52, w * 0.68), (-w * 0.6, w * 0.52, w * 0.68), (-w * 0.6, 0, w * 1.3), (w * 0.6, 0, w * 1.3)],
                    [(0, 1, 5), (0, 5, 4), (2, 3, 4), (2, 4, 5), (1, 2, 5), (3, 0, 4), (0, 2, 1), (0, 3, 2)])
        for shape, colour in ((wall, "#a39a86"), (roof, "#6d4636")):
            part = paint(shape.moved((x, y, z), (0, 0, turn)), colour, sharp=20, patchy=0)
            part.C *= dim(y) + 0.04
            m.add(part)
        for sx in (-0.22, 0.22) if i % 2 == 0 else (0.0,):
            m.glow(box((sx * w, w * 0.41, w * 0.36), (w * 0.2, 0.012, w * 0.24), 0).moved((x, y, z), (0, 0, turn)), "#d9a050" if y > 0.35 else "#a06a30")
    for x, y, z in ((-0.86, 0.66, -0.2), (0.8, 0.5, 0.12), (0.02, 0.3, -0.1)):  # lamps on a chain
        m.add(tube([(x, y, z), (x, y, z + 0.5)], 0.006, 3), "#26221e", patchy=0)
        m.glow(ball((x, y, z), 0.028, 1).moved(), "#e0a24c")
    m.parts, m.lights = [[p.moved((0, 0, 4)) for p in some] for some in (m.parts, m.lights)]
    m.shaded = 0
    m.tris = 999


def MossSeat(m):
    """The boulder he sat down on, 3.9 wide; the top is at 0.66"""
    parts = [rock((0, -0.4, 0.3), (3.8, 2.6, 0.8), 1), rock((0.2, -0.3, 0.1), (3.3, 3.3, 0.6), 2), rock((-1.5, -0.9, 0.1), (1.4, 1.2, 0.7), 3), rock((1.6, -1.1, 0.05), (1.2, 1.3, 0.5), 4)]
    stony(m, parts, 0.07, 1.25, 2, tris=300, mossy=0.86)
    m.tris = 400
