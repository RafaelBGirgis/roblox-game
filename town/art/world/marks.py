"""Landmarks: the waystone, the mouth of the mine, ruins of the small people, what giants left lying about, Old Moss's things."""
# set: WorldMarks
from model import *

ROUGH = "Waystone MineMouth Castle Arch Pillar Stub Menhir WakingRing MossSeat".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
from nature import chisel, fitted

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
    """86 tall, leaning; the rune looks to the front"""
    body = [rock((0, 0, 40), (25, 15, 96), 4, cuts=22), rock((-5, -1, 16), (26, 17, 40), 7), rock((4, 1, 70), (20, 13, 34), 9), rock((2, 0, 2), (38, 26, 12), 12)]
    skin = fine(fused(body, 1.5, 3), 0.9)
    skin = bent(skin, 9, 86)
    skin.V[:, 1] += 3.5 * (np.clip(skin.V[:, 2], 0, None) / 86) ** 2
    # the carved band: a groove all round, above and below the rune
    for z in (30, 66):
        skin.V -= skin.normals() * (1.3 * np.exp(-((skin.V[:, 2] - z) / 1.6) ** 2))[:, None]
    body, _ = fitted(skin, 13, 3, 1050, 0.055, 0.04, mossy=0.7)
    m.add(body)
    # the rune: a spiral with a stroke through it and three dots
    def carved(points, r):
        P = [(x, front(skin, x, z, 2.6) + 1.0, z) for x, z in points]
        m.glow(tube(curve(P, 14), r, 5), "#7fe6f2")
    cx, cz = 2.6, 48
    carved([(cx + (1.2 + t * 4.6) * math.cos(t * 7.6), cz + (1.2 + t * 4.6) * math.sin(t * 7.6)) for t in np.linspace(0, 1, 9)], 0.75)
    carved([(cx - 5.5, cz - 12), (cx - 0.5, cz - 8.5), (cx + 5, cz - 12.5)], 0.7)
    for dx, dz in ((-4.5, 12), (0.3, 13.6), (5, 11.4)):
        m.glow(ball((cx + dx, front(skin, cx + dx, cz + dz, 2.6) + 0.9, cz + dz), 0.9, 1), "#7fe6f2")
    # moss cushions and a bird's nest of a cap
    for at, r, seed in (((10.5, 3.5, 88), (8.5, 6, 3.2), 1), ((-9, 4, 26), (6, 4, 2.4), 2), ((9, -2, 9), (9, 7, 3), 3), ((-12, 6, 6), (7, 6, 2.6), 4)):
        m.add(crown(at, r, seed, lumps=8, voxel=0.16), MOSS, tris=60, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    # the plinth and the ring of small stones, one for each region
    plinth = wobbly(lathe([(0, -3), (30, -3), (30.5, -0.2), (27, 0.7), (25.5, 1.2), (0, 1.3)], sides=22), 0.025, 7)
    paving, _ = fitted(fine(rough_(plinth, 9, 0.5, 5), 0.9), 11, 6, 330, 0.07, 0.02, mossy=0.99)
    m.add(paving)
    for i in range(8):
        a = i * math.pi / 4 + 0.2
        tall = 7 + 3 * ((i * 5) % 4) / 3
        small = rock((0, 0, tall / 2 - 0.4), (4.4, 3.4, tall + 1), 20 + i, detail=2).moved((27 * math.cos(a), 27 * math.sin(a), 1), (8 * math.sin(i * 2.1), 7 * math.cos(i * 1.3), math.degrees(a)))
        m.add(small, STONE, tris=44, top=LIGHT, low=FOOT, moss=MOSS_TOP, mossy=0.7)
    m.reach = 14
    m.tris = 2450


# ---- the mouth of the mine


def MineMouth(m):
    """The opening is 26 wide and 30 high, between x = -13 and 13; the dark goes back to y = -21"""
    parts = [
        rock((-22, -13, 15), (19, 34, 38), 1), rock((22, -13, 14), (19, 33, 36), 2),  # cheeks
        rock((0, -13, 41), (62, 36, 24), 3, cuts=20), rock((0, -27, 17), (48, 14, 40), 4),  # brow, back
        rock((-3, -17, 50), (44, 30, 14), 5), rock((-33, -15, 7), (16, 26, 18), 6), rock((34, -17, 8), (17, 28, 20), 7),
        rock((-15, -2.5, 39), (15, 9, 8.5), 8), rock((15, -2.5, 38.6), (15, 9, 8.5), 9),  # heavy brows over the eyes
        rock((0, 1.2, 34.5), (11, 9, 9), 10),  # the nose hangs over the gate
        rock((-28, -34, 8), (20, 16, 18), 11), rock((26, -35, 7), (22, 16, 16), 12), rock((0, -38, 9), (30, 14, 20), 13),
    ]
    # teeth: blunt stones down from the lip and up from the jaw
    for i, x in enumerate((-10.6, -6.4, 6.4, 10.6)):
        parts.append(rock((x, -1.5, 28.6 - abs(x) * 0.12), (3.6, 4.4, 5.6 + (i % 2)), 30 + i, detail=2))
    for i, x in enumerate((-12.6, 12.6)):
        parts.append(rock((x, 0, 2.2), (4.2, 5, 6.5), 40 + i, detail=2))
    skin = stony(m, parts, 0.8, 10.5, 5, tris=1650, mossy=0.72)  # painted as Boulder is
    m.add(ball((0, -19.5, 15), (13.5, 2.5, 15.5), 2), "#15121c", patchy=0, tris=60)  # the dark
    # sleepy eyes under the brows
    for side in (-1, 1):
        x = side * 15
        y = front(skin, x, 33, 3.5)
        m.add(ball((x, y - 1.4, 33.2), (4.2, 2.2, 2.6), 2), "#4a3a2e", tris=60)
        m.glow(ball((x, y - 0.9, 32.7), (3.2, 2.0, 1.5), 2), "#ffd27a")
    # crystals and a glimmer far inside
    for i in range(5):
        tint = "#78e6ff" if i % 2 == 0 else "#be82ff"
        m.glow(lathe([(0, 0), (1.3, 1.6), (1.0, 5.4), (0, 7)], (i * 5 - 10, -17.5 + (i % 2) * 2.2, 0.6 + (i % 3) * 1.2), 5, (18 * math.sin(i * 2), 14 * math.cos(i * 3), 0)), tint)
    # steps that sink in, each a worn slab
    for i in range(6):
        slab = rock((0, 1.4 - i * 3.6, 0.55 - i * 0.2), (25.5 - i * 0.6, 3.5, 1.5), 50 + i, cuts=8, detail=2)
        m.add(slab, STONE, tris=44, top=STONE, low=FOOT, moss=MOSS_TOP, mossy=0.9)  # in the shade: no light tops
    # timber props: two leaning posts, a sagging lintel, braces, a signboard with crossed picks
    for side in (-1, 1):
        m.add(beam((side * 14.6, 3.2, -0.5), (side * 13.2, 2.4, 30), 1.75, side + 2), WOOD, low=WOODLOW, top="#b08455", sharp=30)
        m.add(beam((side * 13.6, 2.6, 21), (side * 7, 2.8, 29.4), 1.0, side + 5, 5), WOOD, low=WOODLOW, sharp=30)
        m.add(beam((side * 13.4, 2.6, 26.4), (side * 13.4, 7.6, 27.4), 0.45, 1, 4), "#626876")
        # the lantern: a cage with a warm light
        m.add(lathe([(0, 19.6), (1.6, 20.0), (1.75, 20.5), (0.5, 20.7), (0.5, 24.6), (1.9, 24.9), (0.4, 26.2), (0, 27.2)], (side * 13.4, 7.4, 0), 6), "#5a5f6c", top="#8a8fa0")
        m.glow(lathe([(0, 20.6), (1.35, 20.9), (1.5, 22.8), (1.2, 24.6), (0, 24.8)], (side * 13.4, 7.4, 0), 6), "#ffcc70")
        a = np.array((side * 5.2, 4.4, 26.2))
        b = np.array((side * -4.6, 4.4, 36))
        m.add(beam(a, b, 0.5, 3, 5), "#b08455", low=WOODLOW)
        head = tube(curve([b + (side * 3.6, 0, 1.6), b + (0, 0, 0.6), b + (side * -1.6, 0, -3.4)], 5), [0.2, 0.6, 0.75, 0.6, 0.15], 5)
        m.add(head, "#6c7282", top="#a9afbf")
    m.add(tube(curve([(-17.5, 2.6, 30.4), (-6, 2.5, 29.5), (6, 2.7, 29.2), (17.8, 2.4, 30.6)], 6), [2.0, 1.9, 1.8, 1.8, 1.9, 2.05], 6), "#946a44", low=WOODLOW, top="#b98d5c", sharp=30)
    # rails out of the mouth, with a tipped ore cart beside them
    for side in (-1, 1):
        m.add(tube(curve([(side * 3.6, -16, 0.3), (side * 3.6, 4, 1.0), (side * 3.6 + 1.5, 22, 0.75), (side * 3.6 + 5, 38, 0.5)], 7), 0.42, 4), "#5d6270", top="#9499a8")
    for i in range(7):
        y = 6 + i * 4.9
        x = 0.016 * (y - 4) ** 1.65
        m.add(box((x, y, 0.35), (11.5, 1.5, 0.8), 0.15, (0, 0, -8 - i * 2.2 + 9 * math.sin(i * 1.7))), "#7a5334", low=WOODLOW, top="#a57c52", sharp=30)
    cart = box((0, 0, 3.4), (6.4, 8.4, 4.6), 0.5)
    cart.V[:, :2] *= (0.8 + 0.2 * (cart.V[:, 2] - 1.1) / 4.6)[:, None]
    cart = merged(cart, *[drum((sx * 3.5, sy * 2.6, 1.5), 1.5, 0.8, sides=8, turn=(0, 90, 0)).moved((sx * -0.4, 0, 0)) for sx in (-1, 1) for sy in (-1, 1)])
    m.add(cart.moved((-21.5, 15, 0.6), (0, -24, 24)), "#6c5a4a", top="#9a8168", low="#3f342c", sharp=30)
    for i in range(5):
        m.add(rock((-26.5 - (i % 2) * 2.4, 12.5 + i * 1.5, 0.8 + (i % 3) * 0.5), (2.6, 2.4, 2.0), 60 + i, detail=1), ("#8fb6c9", "#b9a487", "#d6a85a")[i % 3], top=LIGHT)
    m.reach = 9
    m.tris = 3700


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


def HatStump(m):
    """A stump 9 wide and 8.5 high that wears a hat; its face looks to the front"""
    stump = wobbly(lathe([(0, -1), (10.2, -1), (9.4, 1.2), (8.6, 4), (8.5, 7.6), (9.0, 8.5), (0, 8.6)], sides=18), 0.04, 6)
    parts = [stump]
    for i in range(7):
        a = i * 0.9 + 0.35 - math.pi / 2
        out = np.array((math.cos(a), math.sin(a), 0))
        parts.append(tube(curve([out * 7.6 + (0, 0, 5.6), out * 10.4 + (0, 0, 2.2), out * 14.2 + (0, 0, -0.5)], 5), [1.7, 1.6, 1.3, 0.9, 0.35], 6))
    parts.append(ball((0, 8.9, 4.4), (1.3, 1.3, 1.0), 1))  # a knot of a nose
    for side in (-1, 1):
        parts.append(tube(curve([(side * 3.6, 8.5, 6.9), (side * 2.6, 9.0, 7.5), (side * 1.3, 9.0, 7.0)], 4), 0.42, 5))  # brows
    bark = rough_(fused(parts, 0.5, 2), 1.4, 0.3, 4)
    a = np.arctan2(bark.V[:, 1], bark.V[:, 0])
    side = np.clip((7.9 - bark.V[:, 2]) / 0.8, 0, 1)
    bark.V[:, :2] *= (1 + 0.035 * np.sin(a * 22 + bark.V[:, 2] * 0.3) * side)[:, None]  # furrows
    bark = paint(bark, "#8a6040", top="#d9bb86", low="#4c3324", moss=None, sharp=60)
    flat = (bark.V[:, 2] > 8.2) & (np.hypot(bark.V[:, 0], bark.V[:, 1]) < 8.6)
    ring = np.hypot(bark.V[:, 0] + 0.6, bark.V[:, 1] - 0.4)
    bark.C[flat] = np.where((np.sin(ring[flat] * 2.6) > 0.25)[:, None], linear("#b9925e"), linear("#e2c690"))
    m.add(bark, tris=900)
    for side in (-1, 1):  # eyes shut with pleasure, and a smile
        y = 8.75
        m.add(tube(curve([(side * 2.6 - 1.1, y, 5.7), (side * 2.6, y + 0.2, 6.3), (side * 2.6 + 1.1, y, 5.7)], 5), 0.26, 4), "#3a2a20")
    m.add(tube(curve([(-2.7, 8.6, 3.2), (-1.2, 9.2, 2.3), (1.4, 9.2, 2.2), (3.0, 8.5, 3.4)], 6), 0.3, 4), "#3a2a20")
    # the hat, tipped over one eye
    felt = lathe([(0, 0.5), (11.5, 0.2), (11.9, 0.75), (11.2, 1.25), (7.3, 1.5), (6.6, 2.2), (6.4, 5.4), (6.0, 8.2), (5.0, 9.6), (2.4, 10.1), (0, 9.7)], sides=16)
    a = np.arctan2(felt.V[:, 1], felt.V[:, 0])
    r = np.hypot(felt.V[:, 0], felt.V[:, 1])
    felt.V[:, 2] += np.clip((r - 6.6) / 5, 0, 1) ** 2 * (1.0 * np.sin(a * 2 + 0.6) + 0.45 * np.sin(a * 5))  # a floppy brim
    felt.V[:, 0] += 0.9 * np.clip((felt.V[:, 2] - 2) / 8, 0, 1) ** 2  # the crown slumps
    felt = paint(rough_(felt, 3, 0.18, 2), "#7054a8", top="#9a80cc", low="#4a3878", sharp=70)
    band = lathe([(6.72, 2.1), (6.95, 2.3), (6.85, 4.0), (6.6, 4.15)], sides=16)
    band = paint(band, "#ffc448", low="#d99632", patchy=0.05)
    buckle = paint(box((-2, 6.95, 3.1), (2.5, 0.5, 2.5), 0.2), "#d6a048", top="#f2cf7a")
    quill = tube(curve([(6.3, 0, 3), (8.4, 1.2, 8), (9.2, 3.2, 13), (8.4, 5.6, 16.5)], 6), [0.2, 0.16, 0.12, 0.09, 0.06, 0.03], 4)
    vane = sheet([(6.7, 0.2, 4.5), (9.9, 0.3, 7), (11.2, 2.4, 12), (9.7, 5.3, 16.6), (8.4, 5.6, 16.9), (7.2, 3.0, 12.5), (6.6, 1.2, 8)], [(0, 1, 6), (1, 2, 5, 6), (2, 3, 4, 5)], 0.12)
    vane = paint(vane, "#f6f1e6", top="#e0604a", sharp=30)
    for piece in (felt, band, buckle, paint(quill, "#f6f1e6"), vane):
        m.add(piece.moved((1.2, -0.8, 8.4), (-6, 9, 0)))
    for i in range(4):
        a = i * 1.7
        toadstool(m, (15 * math.cos(a), 15 * math.sin(a), 0), 2.4 + i * 0.5, ("#e9a0b8", "#c592e8", "#f0c05a")[i % 3])
    m.reach = 6
    m.tris = 1450


def cup(m, at, turn, colour, tipped=False):
    body = wobbly(lathe([(0, 0.5), (1.5, 0.5), (1.65, 1.0), (2.35, 3.4), (2.45, 3.75), (2.1, 3.7), (1.9, 3.25), (0, 3.2)], sides=10), 0.03, 3)
    ear = tube(curve([(2.1, 0, 3.0), (3.5, 0, 2.9), (3.5, 0, 1.6), (1.9, 0, 1.4)], 6), 0.28, 4, False)
    one = merged(paint(body, colour, top="#ffffff", low="#b9b4a8", sharp=70), paint(ear, colour))
    if tipped:
        one = one.moved((0, 0, 2.3), (0, 96, 0)).moved((1.8, 0, 0))
        m.add(wobbly(lathe([(0, 0.02), (2.9, 0.02), (2.6, 0.14), (0, 0.16)], sides=9), 0.18, 3).moved((5.6, 0.4, 0)).moved(at, (0, 0, turn)), "#925028", patchy=0.05)
    else:
        saucer = wobbly(lathe([(0, 0), (1.9, 0), (3.3, 0.5), (3.2, 0.62), (1.7, 0.45), (0, 0.45)], sides=11), 0.03, 4)
        tea = lathe([(0, 3.36), (1.95, 3.36)], sides=10)
        one = merged(one, paint(saucer, colour, top="#ffffff", low="#b9b4a8", sharp=70), paint(tea, "#a8602c", patchy=0.03))
    m.add(one.moved(at, (0, 0, turn)))


def TeaTable(m):
    """A slab on three stones, 7 high, with four seats 18.5 away and tea that went cold"""
    top = 7
    slab = wobbly(lathe([(0, top - 2.3), (9.5, top - 2.3), (11.6, top - 1.5), (12.0, top - 0.7), (11.5, top - 0.05), (0, top)], sides=20), 0.04, 5)
    parts = [slab]
    for i in range(1, 4):
        a = i * 2.1 + math.pi / 2
        parts.append(rock((7 * math.cos(a), 7 * math.sin(a), 2.3), (5.2, 4.4, 6.4), i, detail=2))
    skin, joint = stones(fused(parts, 0.5, 1), 6.5, 0.1, 0.05, 6)
    skin.V[:, 2] = np.minimum(skin.V[:, 2], top)
    m.add(skin, STONE, tris=560, top=LIGHT, low=FOOT, moss=MOSS, joint=joint, mossy=0.985, sharp=55)
    # a runner with fringes hangs over both ends
    P, F, n = [], [], 9
    for k in range(n):
        y = -12.6 + 25.2 * k / (n - 1)
        over = max(abs(y) - 11.2, 0)
        z = top + 0.14 - over * 2.2 + (0.08 if abs(y) < 11 else 0)
        P += [(-3.1 + 0.15 * math.sin(k), y * (1 - over * 0.02), z), (3.1 + 0.15 * math.cos(k * 2), y * (1 - over * 0.02), z)]
        if k:
            F.append((2 * k - 2, 2 * k - 1, 2 * k + 1, 2 * k))
    cloth = paint(sheet(P, F, 0.14), "#f6a8a0", sharp=40, patchy=0.06)
    stripe = np.abs(np.abs(cloth.V[:, 1]) - 9.4) < 1.2
    cloth.C[stripe] = linear("#faf8f0")
    m.add(cloth)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        x, y = 18.5 * math.sin(a), 18.5 * math.cos(a)
        m.add(rock((x, y, 1.0), (10.4, 9.6, 3.6), 20 + i, detail=2), STONE, tris=70, top=LIGHT, low=FOOT, moss=MOSS, mossy=0.9)
        pad = rough_(ball((x, y, 2.9), (4.4, 4.2, 0.8), 2), 2, 0.12, i)
        m.add(pad, ("#78b0dc", "#faa8a0", "#96ceaa", "#faf8f0")[i], tris=60, top="#ffffff", sharp=88)
        cx, cy = 7.4 * math.sin(a), 7.4 * math.cos(a)
        cup(m, (cx, cy, top + 0.1), i * 57, ("#78b0dc", "#faa8a0", "#96ceaa", "#faf8f0")[(i + 1) % 4], tipped=i == 3)
    # the pot: fat, pleased with itself, with a bent spout
    pot = wobbly(lathe([(0, 0), (2.5, 0), (2.7, 0.5), (3.9, 2.4), (4.1, 4.0), (3.4, 6.0), (2.2, 6.9), (2.1, 7.3), (0, 7.3)], sides=14), 0.025, 4)
    lid = lathe([(2.3, 7.2), (2.2, 7.6), (0.7, 8.1), (0.45, 8.3), (0.85, 8.9), (0, 9.3)], sides=10)
    spout = tube(curve([(3.2, 0, 2.6), (5.2, 0, 3.4), (5.9, 0, 5.4), (7.0, 0, 7.0)], 6), [1.15, 0.95, 0.75, 0.6, 0.5, 0.55], 6)
    ear = tube(curve([(-3.4, 0, 5.8), (-5.9, 0, 6.2), (-6.3, 0, 3.6), (-3.8, 0, 2.2)], 7), 0.5, 5, False)
    china = paint(merged(pot, spout, ear), "#faf8f0", top="#ffffff", low="#c4beb0", sharp=70, patchy=0.04)
    waist = (china.V[:, 2] > 2.9) & (china.V[:, 2] < 4.3) & (np.hypot(china.V[:, 0], china.V[:, 1]) < 4.3) & (np.hypot(china.V[:, 0], china.V[:, 1]) > 3.3)
    china.C[waist] = linear("#78b0dc")
    for piece in (china, paint(lid, "#78b0dc", top="#a9d2f0", sharp=70)):
        m.add(piece.moved((0, 0, top + 0.12), (0, 0, -40)))
    m.add(tube(curve([(0.6, -0.6, top + 9.6), (0.9, -0.9, top + 11.2), (0.3, -1.2, top + 12.6)], 5), [0.3, 0.42, 0.3, 0.16, 0.03], 4), "#f4f1ea", patchy=0)  # cold steam? a cobweb
    for i in range(3):
        m.add(box((-6 + i * 1.3, -0.6 - (i % 2) * 1.1, top + 0.6), (1.1, 1.1, 1.1), 0.18, (0, 0, i * 57)), "#ffffff", low="#d8d4cc")
    biscuit = wobbly(lathe([(0, 0), (1.9, 0), (2.05, 0.35), (1.85, 0.7), (0, 0.75)], sides=10), 0.04, 7)
    biscuit.V[:, 0] = np.minimum(biscuit.V[:, 0], 1.15 + 0.25 * np.sin(biscuit.V[:, 1] * 4))  # the bite
    m.add(biscuit.moved((7.2, 0.4, top + 0.05)), "#d9a860", top="#ecc888", low="#a87838")
    spoon = merged(tube([(0, -2.2, 0.15), (0, 1.2, 0.2)], 0.14, 4), ball((0, 1.9, 0.18), (0.6, 0.85, 0.16), 1))
    m.add(spoon.moved((-4.6, -5.2, top + 0.05), (0, 0, -30)), "#d6a048", top="#f2cf7a")
    m.reach = 5
    m.tris = 2050


def Bell(m):
    """The drowned bell, on its side in the mud, with the beam it hung from: 17 across"""
    bell = lathe([(0, 15.4), (2.2, 15.2), (5.2, 13.6), (6.3, 10.5), (6.7, 6), (7.4, 2.6), (8.9, 0.7), (9.1, 0), (8.3, 0.1), (6.6, 2.4), (5.9, 8), (0, 12.5)], sides=16)
    bell = paint(rough_(bell, 3, 0.12, 1), "#d6a048", top="#f0cc7a", low="#9a6a32", sharp=70)
    green = _noise(bell.V, 3.2, 8) + 0.25 * np.sin(bell.V[:, 2] * 0.9)
    bell.C[green > 0.12] = linear("#58b29c") * (0.8 + 0.3 * np.clip(green[green > 0.12], 0, 1))[:, None]
    for z in (2.9, 9.6):
        hoop = np.abs(bell.V[:, 2] - z) < 0.5
        bell.C[hoop] *= 0.62
    loop = tube(curve([(-1.7, 0, 14.6), (-1.9, 0, 17.4), (0, 0, 18.4), (1.9, 0, 17.4), (1.7, 0, 14.6)], 7), 0.62, 5, False)
    clapper = merged(tube([(0, 0, 11), (0.6, 0, 3.2)], 0.3, 4), ball((0.7, 0, 2.2), 1.5, 1))
    whole = merged(bell, paint(loop, "#c8963f", low="#58b29c"), paint(clapper, "#7a6a4a"))
    m.add(whole.moved((0, 0, -1.2), (-17, 7, -29)), tris=560)
    for a, b, r in (((-10, -9, 0.4), (-3, -13, 5), 0.8), ((10, -9, 0.4), (11, -13, 5), 0.8), ((-13, -11, 3), (14, -13, 6.4), 0.95)):
        m.add(beam(a, b, r, int(a[0])), "#857a66", low="#4f4a40", top="#a8a088", moss="#5c8a5a", mossy=0.75, sharp=40)
    m.add(rough_(ball((0, -1, -0.4), (13, 11, 1.3), 2), 4, 0.4, 3), "#8a8266", tris=70, top="#a8a280", sharp=88)  # the mud it sank into
    m.reach = 6
    m.tris = 860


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


def JarStand(m):
    """What holds the firefly jar: a slice of trunk, the cloth and lid, a tiny ladder. The glass is JarGlass."""
    foot = wobbly(lathe([(0, -0.4), (5.6, -0.4), (5.4, 1.0), (5.0, 1.2), (0, 1.25)], sides=12), 0.05, 5)
    m.add(rough_(foot, 2, 0.15, 2), "#8a6040", top="#d9bb86", low="#4c3324", sharp=50)
    m.add(crown((0, 0, 1.6), (3.5, 3.5, 0.7), 5, lumps=7, voxel=0.2), "#6f9a3c", tris=60, top="#a9cf5a", sharp=88)
    cloth = wobbly(lathe([(3.1, 8.3), (3.7, 8.5), (3.6, 9.1), (3.9, 8.0), (3.75, 7.6)], sides=12), 0.07, 6)
    m.add(cloth, "#f4ead2", low="#cdbf9e", sharp=60)
    lid = wobbly(lathe([(0, 9.0), (3.45, 9.0), (3.55, 10.0), (3.2, 10.3), (0.9, 10.45), (0.6, 11.0), (0, 11.05)], sides=12), 0.02, 3)
    m.add(lid, "#d6a048", top="#f2cf7a", low="#9a6a32", sharp=60)
    for side in (-1, 1):
        m.add(tube([(side * 0.6, 6.4, 0.9), (side * 0.6 + 0.1, 4.2, 8.9)], 0.13, 4), "#c79d68")
    for i in range(1, 6):
        m.add(box((0.05, 6.4 - i * 0.37, 0.9 + i * 1.35), (1.4, 0.2, 0.2), 0, (0, 0, 4 * (-1) ** i)), "#c79d68")
    m.tris = 420


def JarGlass(m):
    glass = wobbly(lathe([(0, 1.2), (3.7, 1.2), (4.0, 1.8), (4.0, 6.6), (3.6, 7.6), (3.1, 8.0), (3.1, 8.6), (0, 8.6)], sides=12), 0.015, 4)
    m.add(glass, "#bfe3ea", top="#f2fbfc", low="#9cc9d4", sharp=80, patchy=0.03)
    m.shaded = 0.1
    m.tris = 130


def GlowCap(m):
    """A mushroom that shines at night, 3.5 tall"""
    toadstool(m, (0, 0, 0), 3.5, "#9ff0c8", glow=True)
    toadstool(m, (1.1, 0.7, 0), 1.7, "#c8a8ff", glow=True)
    m.shaded = 0.3
    m.tris = 110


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
    """What grows on his back and shoulders after a hundred years: cushions of moss, ferns and toadstools; 2.4 wide"""
    for at, r, seed in (((0, 0, 0.08), (1.2, 0.8, 0.2), 1), ((-0.7, 0.3, 0.1), (0.6, 0.5, 0.18), 2), ((0.8, -0.2, 0.1), (0.55, 0.5, 0.2), 3)):
        m.add(crown(at, r, seed, lumps=7, voxel=0.14), "#6f9a3c", tris=70, top="#a9cf5a", low="#4c7a33", sharp=88)
    toadstool(m, (0.5, 0.35, 0.1), 0.42)
    toadstool(m, (0.72, 0.2, 0.1), 0.26)
    toadstool(m, (-0.85, -0.1, 0.12), 0.3, "#e9b04a")
    m.shaded = 0.4
    m.tris = 330


def Toadstools(m):
    """Two, where nobody has moved for years; the big one is 0.26 tall"""
    toadstool(m, (0, 0, 0), 0.26)
    toadstool(m, (0.17, -0.1, 0), 0.16)
    m.shaded = 0.3
    m.tris = 110
