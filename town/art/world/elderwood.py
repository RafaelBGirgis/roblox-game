"""Elderwood: the Rooted One, whom the forest grew through, the trees as thick as towers round him, and the foresters' work."""
# set: WorldElderwood
from model import *
from model import _noise
import rest
from downs import dig, ellipsoid, limb, melt, skin_of, thinned
from rest import finger, fitted

ROUGH = ["RootedBody", "RootedHead", "RootedHand"]  # rough stone in the game (Plaster), the rest is smooth

# The moss of deep woods, on him and on everything here
MOSS, MOSS_TOP, MOSS_LOW = "#548a2d", "#86ad42", "#3b6a26"
TIMBER, TIMBER_TOP, TIMBER_LOW = "#6d5038", "#8a6a4a", "#3d2c20"
WOOD, WOOD_TOP, WOOD_LOW, GROOVE = "#735a41", "#94785a", "#4a3a2b", "#33271d"
CUT = "#d8b077"
WHITE = "#ffffff"


def mix(a, b, t):
    return a + (np.asarray(b) - a) * np.asarray(t)[..., None]


# ---- the Rooted One: he sits, 0, 0, 0 is the ground under his hips, about 150 to the crown of his head. All his pieces have
# this same foot. His right hand lies on the raised knee, the left one lies open on the ground.

NECK = dict(at=(0, 15, 120), turn=(-10, 5, 6), size=1.25)
WRIST, POINTS = (-95, 50, 21), 14  # the open hand: where it begins, and how far its fingers are turned to his left


def limb_(a, b, wa, wb, seed, n=3):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    long = np.linalg.norm(d)
    tilt = (math.degrees(math.acos(d[2] / long)), 0, math.degrees(math.atan2(d[0], -d[1])))
    out = []
    for i in range(n):
        t = (i + 0.5) / n
        w = wa + (wb - wa) * t
        out.append(rock((0, 0, 0), (w, w, long / n * 1.6), seed + i, cuts=14).moved(a + d * t, tilt))
    return out


def body(feet=True):
    parts = [
        rock((0, 0, 10), (98, 68, 56), 1), rock((0, 0, 40), (86, 60, 52), 2), rock((0, -5, 72), (106, 60, 58), 3, cuts=20),
        rock((0, -4, 98), (56, 44, 24), 4),
    ]
    for s in (-1, 1):
        parts += [rock((s * 56, -5, 84), (46, 48, 44), 6 + s), rock((s * 24, 20, 74), (46, 18, 36), 9 + s)]
    parts += limb_((60, -2, 80), (82, 22, 48), 36, 31, 20) + limb_((82, 22, 48), (52, 66, 58), 32, 25, 24) + [rock((82, 22, 47), (33, 34, 32), 28)]
    parts += limb_((-60, -2, 80), (-86, 12, 40), 36, 32, 30) + limb_((-86, 12, 40), WRIST, 33, 25, 34) + [rock((-86, 12, 40), (34, 34, 32), 38)]
    parts += limb_((26, 8, 22), (42, 66, 44), 44, 38, 40) + limb_((42, 66, 46), (46, 98, 6), 37, 34, 44) + [rock((42, 67, 45), (39, 38, 34), 48)]
    parts += limb_((-28, 8, 20), (-46, 62, 36), 44, 38, 50) + limb_((-46, 62, 36), (-52, 100, 6), 36, 33, 54) + [rock((-46, 63, 35), (39, 39, 33), 58)]
    if feet:
        parts += [rock((46, 112, 3), (35, 46, 26), 49), rock((-53, 111, 3), (35, 44, 24), 59)]
    # what the moss of a thousand years has filled between his legs and under his arms
    parts += [rock((0, 26, -2), (60, 60, 20), 100), rock((-70, 22, -2), (50, 60, 22), 101), rock((66, 18, 0), (50, 56, 40), 102)]
    return parts


def body_skin():
    if not hasattr(body_skin, "known"):
        skin = fused(body(), 2.4, 2)
        body_skin.known = skin, BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    return body_skin.known


def mossy():
    rest.MOSS, rest.MOSS_TOP, rest.MOSS_LOW = MOSS, MOSS_TOP, MOSS_LOW


def boulder(m, at, size, seed, tris=26, turn=(0, 0, 0), mossy=0.62, sharp=66):
    m.add(rock((0, 0, 0), size, seed, cuts=13, detail=2, rough=0.03).moved(at, turn), ROCK, tris=tris, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=mossy, sharp=sharp, seed=seed)


def foot_field(X):
    """A left foot: its heel at 0, 0, 0 under the shin, the toes to +Y, the great toe on the +X side"""
    d = ellipsoid(X, (0, 0, 2), (15.5, 15, 12))
    d = melt(d, limb(X, (0, 6, 5.5), (2, 26, 3.5), 11.5, 8.5), 6)
    d = melt(d, ellipsoid(X, (0, 27, 1.5), (17.5, 14, 8.5)), 6)
    for x, y, r in TOES:
        d = np.minimum(d, melt(limb(X, (x * 0.9, 31, 3.5), (x, y - r, 5.4 * r / 5), r, r * 1.04), limb(X, (x, y - r, 5.4 * r / 5), (x, y, 1.5), r, r * 0.95), 1))
    return np.maximum(d, -X[..., 2] - 9)


TOES = ((11.8, 47, 5.6), (3.2, 45.5, 4.2), (-4.4, 43, 3.9), (-11, 39.5, 3.7), (-16.4, 35, 3.4))


def foot(m, at, side, seed, turn):
    skin = skin_of(foot_field, (-24, -20, -12), (24, 58, 34), 0.9)
    skin.T = skin.T[(skin.V[skin.T][:, :, 2] > -4).any(1)]  # nobody sees his soles
    hewn, joint = stones(skin, 14, crack=0.07, bulge=0.04, seed=seed)
    toes = np.clip((skin.V[:, 1] - 26) / 5, 0, 1)
    hewn.V = skin.V + (hewn.V - skin.V) * (1 - toes)[:, None]
    skin = hewn.moved(at, (0, 0, turn), (side, 1, 1))
    foot_ = paint(skin, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint * (1 - toes), mossy=0.8, sharp=48, seed=seed, patchy=0.18)
    m.parts.append(thinned(foot_, 210, 0.05 + 0.95 * (1 - toes)))


def RootedBody(m):
    mossy()
    m_ = Model("skin")
    fitted(m_, body(False), 2.4, 35, each=19, core=290, deep=0.1, gap=0.04, seed=4, mossy=0.62, joint=MOSS_LOW)
    m.parts += m_.parts
    # the fingers of his right hand over the knee, his toes in the grass
    for i in range(4):
        x, long = 33.0 + 8.4 * i, (0.86, 1.02, 1.0, 0.84)[i]
        finger(m, [(x * 0.8 + 9.2, 80, 67), (x, 91, 66.5), (x, 97.5, 63 - 5 * long), (x, 97.5, 63 - 17 * long)], 4.7, 62 + i)
    boulder(m, (46, 79, 64), (33, 27, 14), 60, 40)
    foot(m, (46, 97, 0), -1, 5, 0)
    foot(m, (-53, 96, 0), 1, 7, 0)
    m.tris, m.shaded, m.reach = 2420, 0.55, 34


def RootedHand(m):
    """His left hand, palm up, a glade in it: four fingers that curl up, the thumb behind"""
    mossy()
    m_ = Model("palm")
    fitted(m_, [rock((0, 21, 2), (43, 42, 17), 70, cuts=16), rock((0, 2, 0), (28, 26, 22), 71), rock((-16, 12, 4), (18, 26, 17), 72), rock((0, 20, -10), (50, 46, 24), 73)], 1.3, 17.5, each=15, core=60, deep=0.12, gap=0.05, seed=3, mossy=0.6)
    m.parts += m_.parts
    for i, x in enumerate((-15.6, -5.2, 5.2, 15.2)):
        long, out = (0.9, 1.06, 1.0, 0.8)[i], x * 0.1
        finger(m, [(x * 0.94, 33, 1.5), (x + out, 40.5 + 8 * long, 3.5), (x + out * 2, 41 + 17 * long, 11.5), (x + out * 2, 41 + 18.5 * long, 25 * long)], 5.4, 74 + i)
    finger(m, [(-17, 6, 4), (-27, 18, 9.5), (-33, 29, 14), (-33.5, 34, 23)], 6.6, 90)
    dome = rough_(ball(r=1, detail=2), 0.6, 0.14, 2)
    dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.4)
    m.add(dome.moved((0, 20, 8.2), size=(16.5, 15.5, 6)), "#6b9c37", top="#9cbf4e", low=MOSS_LOW, tris=54, sharp=88)
    # with the forearm's end: from the wrist to where it lies
    for group in (m.parts,):
        group[:] = [p.moved(WRIST, (0, 0, POINTS)) for p in group]
    m.tris, m.shaded, m.reach = 800, 0.45, 14


def head_field(X):
    """How far each place is from the skin of his head. Its middle is 0, 0, 0, the face looks to +Y: long and narrow, a straight brow over
    deep sockets, and the lids closed in their shadow"""
    M = X * (1, 1, 1)
    M[..., 0] = np.abs(M[..., 0])
    d = ellipsoid(X, (0, -4, 6), (22.5, 22, 22.5))
    d = melt(d, ellipsoid(X, (0, 1, -8), (18.5, 17, 22)), 9)
    d = melt(d, ellipsoid(X, (0, 5, 16), (18, 14, 11.5)), 6)  # the forehead
    d = melt(d, limb(M, (0, 8, -25), (15.5, 1, -13), 5.5, 5), 6)  # the jaw
    d = melt(d, limb(M, (0, 20.2, 10.8), (13, 18.6, 10.4), 3.6, 3.7), 2.4)  # the brow
    d = melt(d, limb(M, (13, 18.6, 10.4), (20.8, 8, 7.0), 3.7, 2.6), 3)
    d = dig(d, ellipsoid(M, (9.4, 21, 3.6), (7.8, 9.5, 5.4)), 2.5)
    d = melt(d, ellipsoid(M, (9.6, 10.6, 2.8), (7.4, 5.6, 4.4)), 0.6)  # the lids
    d = melt(d, limb(M, (4.5, 15, -3.4), (16.5, 8.5, -3.2), 3.0, 3.8), 5)  # the cheekbone
    d = dig(d, ellipsoid(M, (14.5, 17, -14), (5, 8, 7.5)), 7)
    d = melt(d, limb(X, (0, 19.5, 11), (0, 26.6, -6.4), 2.5, 3.3), 2.2)  # the nose
    d = melt(d, ellipsoid(M, (3.4, 21.6, -7.4), (2.7, 4, 2.3)), 1.5)
    d = melt(d, ellipsoid(X, (0, 11.5, -16.5), (9.5, 8, 7)), 6)
    d = melt(d, limb(M, (0, 19.4, -14.2), (7.8, 15.8, -16.0), 2.5, 1.2), 0.9)  # the mouth
    d = melt(d, limb(M, (0, 18.8, -19.6), (6.4, 15.8, -18.4), 2.7, 1.3), 0.9)
    d = dig(d, ellipsoid(X, (0, 21.5, -23.4), (6, 5, 1.8)), 1.5)
    d = melt(d, ellipsoid(X, (0, 12.5, -27.5), (8, 6.5, 4.6)), 2)
    return melt(d, ellipsoid(M, (22.6, -3, 0), (3.2, 6.5, 9.5)), 2)


def head_skin():
    if not hasattr(head_skin, "known"):
        skin = skin_of(head_field, (-30, -30, -36), (30, 34, 32), 0.8)
        head_skin.known = skin, BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    return head_skin.known


def RootedHead(m):
    """Asleep, his brow heavy, his beard moss"""
    skin, tree = head_skin()
    V = skin.V
    hewn, joint = stones(skin, 17, crack=0.06, bulge=0.03, seed=6)
    front = np.clip((V[:, 1] - 8) / 6, 0, 1) * np.clip((18 - np.abs(V[:, 0])) / 4, 0, 1) * np.clip((15 - V[:, 2]) / 3, 0, 1)
    hewn.V = V + (hewn.V - V) * (1 - front)[:, None]
    face = paint(hewn, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, joint=joint * (1 - 0.8 * front), mossy=0.72, sharp=36, patchy=0.16)
    # Roblox puts no shade of its own into the sockets
    X = np.abs(V) * (1, 0, 0) + V * (0, 1, 1)
    socket = np.clip(1.5 - 1.5 * np.linalg.norm((X - (9.5, 15, 6.2)) / (9.5, 7, 4.2), axis=1), 0, 1)
    face.C *= (1 - 0.62 * socket)[:, None]
    # moss has come over his left brow, that cheek and his jaw
    grown = _noise(V, 9, 3) * 0.9 + np.clip((-V[:, 0] - 8) / 14, -0.9, 0.5) + np.clip((-19 - V[:, 2]) / 9, -0.5, 0.9)
    face.C = mix(face.C, linear(MOSS_LOW) * 1.1, np.clip((grown + 0.05) * 2.2, 0, 0.9) * (1 - 0.6 * front))
    m.parts.append(thinned(face, 730, 0.05 + 0.95 * np.clip((11 - V[:, 1]) / 6, 0, 1)))
    ahead = Vector((0, -1, 0))
    for s in (-1, 1):  # the line where the lids meet
        pts = [np.array(tree.ray_cast(Vector((s * 9.6 + x, 40, 0.6 - 1.5 * (1 - (x / 6.6) ** 2))), ahead)[0]) for x in np.linspace(-6.6, 6.6, 6)]
        m.add(tube(pts, [0.2, 0.7, 0.85, 0.85, 0.7, 0.2], 3, False), CRACK, patchy=0, sharp=88)
    pts = [np.array(tree.ray_cast(Vector((x, 40, -16.7 - 0.004 * x * x)), ahead)[0]) + (0, 0.35, 0) for x in np.linspace(-7.6, 7.6, 6)]
    m.add(tube(pts, [0.2, 0.6, 0.75, 0.75, 0.6, 0.2], 3, False), CRACK, patchy=0, sharp=88)
    for crack in [((15, -4), (12.5, -9.5), (15.5, -15), (12, -21))]:  # old joints in the one stone of his face
        pts = [np.array(tree.ray_cast(Vector((x, 40, z)), ahead)[0]) for x, z in crack]
        m.add(tube(pts, [0.1] + [0.5] * (len(pts) - 2) + [0.1], 3, False), CRACK, patchy=0, sharp=88)
    rng = np.random.default_rng(5)
    for i in range(22):  # moss hangs from his jaw
        x = -19 + 38 * (i + 0.5) / 22 + rng.uniform(-0.6, 0.6)
        back = i % 2 * 4.5
        y = 19 - 0.041 * x * x - back
        z = -26 + abs(x) * 0.5 + back * 0.4
        long = rng.uniform(8, 13) * (1 - abs(x) / 34) + back
        m.add(tube([(x, y - 1.5, z + 2), (x * 0.97, y + 1.0, z - long * 0.5), (x * 0.92, y - 1, z - long)], [1.7, 2.0, 0.1], 3, False), MOSS_LOW if i % 3 else MOSS, top=MOSS, low="#33601f", sharp=88)
    m.parts[:] = [p.moved(**NECK) for p in m.parts]
    m.tris, m.shaded, m.reach = 1140, 0.6, 16


def held(m, tree, runs, count=6, sides=4):
    """Roots that hold on to him: each run is (points, thick, thin), pressed onto his skin"""
    for k, (points, r0, r1) in enumerate(runs):
        way = curve(points, count)
        way = way + np.stack([_noise(way, 13, k * 3 + j) for j in range(3)], -1) * 4
        laid = []
        R = np.linspace(r0, r1, len(way))
        for q, r in zip(way, R):
            at, n, _, _ = tree.find_nearest(Vector(q))
            laid.append(np.array(at + n * r * 0.55))
        m.add(tube(laid, R, sides, False), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=70, seed=k)


def RootedRoots(m):
    """The roots of the trees on his shoulders: over his chest, down both arms and over the crown of his head"""
    held(m, head_skin()[1], [
        ([(16, -8, 30), (21, 10, 22), (24, 14, 8), (21, 17, -8), (17, 14, -26)], 2.2, 0.5),
        ([(12, -6, 32), (7, 14, 27), (2, 24, 18)], 1.8, 0.4),
        ([(-12, -8, 30), (-20, 10, 20), (-26, 6, 2), (-22, 6, -18)], 2.0, 0.5),
    ], 6)
    m.parts[:] = [p.moved(**NECK) for p in m.parts]
    held(m, body_skin()[1], [
        ([(-52, 4, 108), (-62, 20, 92), (-74, 26, 66), (-92, 34, 44), (-98, 46, 28)], 5.0, 1.0), ([(-50, 8, 106), (-44, 26, 88), (-34, 32, 66), (-30, 34, 44)], 4.4, 0.8),
        ([(-60, 0, 106), (-82, 6, 84), (-98, 6, 56), (-104, 20, 36)], 4.4, 0.9), ([(-46, 6, 106), (-26, 24, 90), (-16, 32, 78), (-19, 34, 58)], 3.0, 0.6),
        ([(56, 4, 108), (70, 18, 90), (84, 30, 64), (78, 48, 58), (60, 72, 64)], 5.0, 1.0), ([(50, 8, 106), (42, 28, 84), (40, 34, 62), (30, 34, 40)], 4.4, 0.8),
        ([(43, 38, 50), (44, 58, 64), (52, 84, 46), (52, 104, 22)], 3.8, 0.9), ([(34, 34, 48), (0, 34, 42), (-38, 52, 42), (-52, 90, 32)], 3.6, 0.8),
    ], 7)
    m.tris, m.shaded = 500, 0.3


# Signs in a plane: u to the side, v up
SLEEP = [[(math.cos(a), math.sin(a)) for a in np.linspace(0, math.tau, 13)], [(-0.55, 0.2), (-0.3, -0.08), (0, -0.18), (0.3, -0.08), (0.55, 0.2)], [(0, -0.2), (0, -0.7)]]
GROW = [[(0, -1), (0, 0), (0, 1)], [(0, 0.1), (0.3, 0.42), (0.6, 0.75)], [(0, -0.35), (-0.3, -0.02), (-0.6, 0.3)]]
RISE = [[(-0.7, -0.5), (0, 0.1), (0.7, -0.5)], [(-0.7, 0.1), (0, 0.7), (0.7, 0.1)], [(0, -0.9), (0, -0.4)]]


def carved(m, tree, strokes, at, u, v, size, r, frame=None, lift=0.0):
    """Strokes laid on the skin, which glow. White: the place gives them their colour"""
    u, v = Vector(u).normalized(), Vector(v).normalized()
    n = u.cross(v)
    for stroke in strokes:
        pts = []
        for a in stroke:
            q = Vector(at) + u * size * a[0] + v * size * a[1]
            hits = [h[0] for h in (tree.ray_cast(q + n * 40, -n), tree.ray_cast(q - n * 40, n)) if h[0]]
            pts.append(np.array(min(hits, key=lambda h: (h - q).length) + n * (r * 0.6 + lift) if hits else q))
        line = tube(pts, r, 3)
        m.glow(line.moved(**frame) if frame else line, WHITE)


def RuneSleep(m):
    """On his chest: the closed eye in its ring"""
    carved(m, body_skin()[1], SLEEP, (-2, 27, 68), (-1, 0, 0), (0, 0, 1), 11.5, 1.0, None, 0.9)


def RuneGrow(m):
    """On both upper arms"""
    carved(m, body_skin()[1], GROW, (-70, 14, 66), (-1, 0.2, 0), (0, 0, 1), 8, 0.75)
    carved(m, body_skin()[1], GROW, (69, 14, 70), (-1, -0.2, 0), (0, 0, 1), 8, 0.75)


def RuneShin(m):
    """On the shin that stands by the village"""
    carved(m, body_skin()[1], RISE, (-50, 104, 24), (-1, 0, 0), (0, 0, 1), 6, 0.6)


def RuneBrow(m):
    """On his forehead"""
    carved(m, head_skin()[1], GROW, (0, 20, 19.5), (-1, 0, 0), (0, -0.2, 1), 3.8, 0.5, NECK)


# ---- the trees. The trunk and its crowns have the same foot, so that they are put in the same frame


def lean(z, tall=190):
    h = z / tall
    return np.array((6 * math.sin(h * 3 + 1) * h, 6 * math.cos(h * 2.4 + 1) * h, 0))


def Trunk(m):
    """190 tall and as thick as a tower, furrowed, its foot spread into walls of root"""
    tall, r, sides, rings, feet, seed = 190, 8.2, 21, 9, 7, 1
    V, D = [], []
    for z in np.linspace(0, 1, rings) ** 2.3 * tall - 5:
        h = max(z, 0) / tall
        for i in range(sides):
            a = i * math.tau / sides
            foot = math.exp(-max(z, 0) / (r * 1.5))
            wall = 1.0 if i % 3 == 0 else 0.0
            R = r * (1 - 0.62 * h) * (1 + foot * (0.2 + 1.35 * wall)) * (0.9 + 0.17 * wall)
            V.append((R * math.cos(a) + lean(z)[0], R * math.sin(a) + lean(z)[1], z))
            D.append(max((1 - wall) * 0.75, foot * (1 - wall)))
    T = []
    for i in range(rings - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            T += [(a, b, b + sides), (a, b + sides, a + sides)]
    mesh = paint(Mesh(V, T), WOOD, top=WOOD_TOP, sharp=50, patchy=0.25, seed=seed)
    z = np.array(V)[:, 2]
    mesh.C = mix(mesh.C, linear(GROOVE), np.array(D) * 0.7)
    mesh.C = mix(mesh.C, linear(MOSS_LOW), np.clip((np.clip(1 - z / 34, 0, 1) * 0.9 + _noise(np.array(V), 8, seed) * 0.8 - 0.25) * 1.6, 0, 0.9))
    m.add(mesh)
    m.tris, m.shaded = 340, 0


CANOPY = ("#3f7a34", "#85a745", "#1d4629")


def bough(rng, at, r, thick, points=13):
    """The leaves of one bough: a flat cloud with a ragged rim, light above and dark below"""
    inner = points // 2
    V, C = [(0, 0, thick)], [1.0]
    turn = rng.uniform(0, 6)
    for i in range(inner):
        a = turn + i * math.tau / inner
        q = rng.uniform(0.42, 0.6)
        V.append((q * r * math.cos(a), q * r * math.sin(a), thick * rng.uniform(0.62, 1.0)))
        C.append(rng.uniform(0.6, 0.95))
    for i in range(points):
        a = turn + i * math.tau / points
        q = rng.uniform(0.92, 1.12) if i % 2 else rng.uniform(0.66, 0.8)
        V.append((q * r * math.cos(a), q * r * math.sin(a), thick * rng.uniform(-0.35, 0.05)))
        C.append(rng.uniform(0.3, 0.55) if i % 2 else rng.uniform(0.15, 0.35))
    V.append((0, 0, -thick * 0.45))
    C.append(0.0)
    V = np.array(V)
    T = [(0, 1 + i, 1 + (i + 1) % inner) for i in range(inner)]
    o = 1 + inner
    k = 0
    for i in range(points):
        near = lambda j: 1 + int(round(j * inner / points)) % inner
        T.append((near(i), o + i, o + (i + 1) % points))
        if near(i) != near(i + 1):
            T.append((near(i), o + (i + 1) % points, near(i + 1)))
        T.append((len(V) - 1, o + (i + 1) % points, o + i))
    base, sunny, deep = (linear(c) for c in CANOPY)
    C = np.array(C)[:, None]
    colour = np.where(C < 0.5, deep + (base - deep) * C * 2, base + (sunny - base) * (C - 0.5) * 2)
    return Mesh(V + np.asarray(at), T, colour * rng.uniform(0.9, 1.08), np.full(len(V), 34.0))


def crown_(m, seed, rows):
    """rows: (height, how far out, width, how many)"""
    rng = np.random.default_rng(seed)
    turn = rng.uniform(0, 6)
    for z, out, r, count in rows:
        for i in range(count):
            turn += math.tau / max(count, 1) + rng.uniform(-0.25, 0.25) if count > 1 else 1.3
            up = z + rng.uniform(-5, 5)
            way = np.array((math.cos(turn), math.sin(turn), 0))
            at = lean(up) + way * out * rng.uniform(0.85, 1.12) + (0, 0, up)
            if out > 3:
                root = lean(up - 12) + (0, 0, up - 13)
                m.add(tube([root, (root + at) / 2 + (0, 0, 1), at], [2.4, 1.7, 0.7], 3, False), WOOD, low=WOOD_LOW)
            q = r * rng.uniform(0.9, 1.1)
            m.add(bough(rng, at, q, q * 0.32))
            m.add(bough(rng, at + way * rng.uniform(-6, 6) + (rng.uniform(-5, 5), rng.uniform(-5, 5), q * 0.3), q * 0.62, q * 0.28, 9))
        turn += 0.7
    m.tris, m.shaded = 1000, 0


def CrownWide(m):
    """Boughs in flat clouds from 105 up, 100 across"""
    crown_(m, 3, [(108, 36, 25, 3), (138, 30, 27, 3), (166, 20, 25, 3), (190, 0, 24, 1)])


def CrownTall(m):
    """Narrower, and begins further down: for the edge of the woods and the young ones"""
    crown_(m, 8, [(84, 26, 19, 2), (108, 25, 22, 3), (136, 20, 21, 2), (162, 13, 20, 2), (188, 0, 18, 1)])


def Root(m):
    """A root that steps out of the ground and back into it, 40 long along Y"""
    m.add(rough_(tube(curve([(0, -21, -4), (1.5, -11, 6.5), (-1, 1, 8.5), (1, 12, 4.5), (0, 21, -4)], 8), [2.2, 3.4, 3.8, 3.6, 3.2, 2.8, 2.2, 1.4], 6, False), 6, 0.5, 2), WOOD, top=WOOD_TOP, low=WOOD_LOW, moss=MOSS, mossy=0.7, sharp=60)
    m.add(tube([(0.5, -2, 8), (6, 3, 5), (10, 6, -2)], [2.2, 1.6, 0.8], 5, False), WOOD, top=WOOD_TOP, low=WOOD_LOW, moss=MOSS, mossy=0.7, sharp=60)
    m.tris = 110


def Shelves(m):
    """Shelf mushrooms up the side of a trunk that looks to the front, each two or three across"""
    rng = np.random.default_rng(4)
    for i in range(6):
        w = rng.uniform(1.1, 2.0)
        half = [(math.cos(a) * w, math.sin(a) * w * 0.9, 0) for a in np.linspace(0, math.pi, 6)]
        V = [(0, -0.6, 0.55 * w)] + half + [(0, -0.6, -0.25)]
        T = [(0, k + 1, k + 2) for k in range(5)] + [(7, k + 2, k + 1) for k in range(5)]
        cap = Mesh(V, T).moved((rng.uniform(-2, 2), 0, i * 1.7 + rng.uniform(-0.3, 0.3)))
        m.add(cap, "#c98a4c", top="#e0b06c", low="#c98a4c", sharp=60, patchy=0.05)
    m.tris, m.shaded = 70, 0


def Caps(m):
    """A family of forest mushrooms, the tallest 3 high, white: tint them brown, or leave them pale"""
    rng = np.random.default_rng(7)
    for i in range(6):
        a, out = i * 2.4, 0.7 + 0.42 * i
        tall = (3.0, 2.3, 1.9, 1.5, 1.3, 1.0)[i]
        at = np.array((math.cos(a) * out, math.sin(a) * out, 0)) if i else np.zeros(3)
        m.add(tube([at - (0, 0, 0.2), at + (0.08 * tall, 0, tall * 0.8)], [tall * 0.13, tall * 0.1], 4, False), "#efe6d6", low="#b9ac96", patchy=0)
        cap = lathe([(tall * 0.1, tall * 0.72), (tall * 0.42, tall * 0.66), (tall * 0.3, tall * 0.88), (0, tall)], (at[0] + 0.08 * tall, at[1], 0), 6, (rng.uniform(-6, 6), 0, 0))
        m.add(cap, WHITE, low="#d8cfc0", sharp=75, patchy=0.05)
    m.tris, m.shaded = 230, 0.3


# ---- the foresters' work


def log(m, at, r, long, turn=0, seed=0, sides=7):
    """Lies along Y, sawn at both ends"""
    ring = [(math.cos(a) * r, math.sin(a) * r) for a in np.arange(sides) * math.tau / sides + 0.2 * seed]
    V = [(x, -long / 2, z) for x, z in ring] + [(x * 0.94, long / 2, z * 0.94) for x, z in ring]
    side = Mesh(V, [t for i in range(sides) for t in ((i, (i + 1) % sides + sides, (i + 1) % sides), (i, i + sides, (i + 1) % sides + sides))])
    m.add(side.moved(at, (0, 0, turn)), WOOD, low=WOOD_LOW, top=WOOD_TOP, sharp=60, seed=seed)
    ends = Mesh(V, [(0, i, i + 1) for i in range(1, sides - 1)] + [(sides, sides + i + 1, sides + i) for i in range(1, sides - 1)])
    m.add(ends.moved(at, (0, 0, turn)), CUT, patchy=0.1)


def LogPile(m):
    """Nine trunks, 17 long along Y, between stakes"""
    k = 0
    for row, n in enumerate((4, 3, 2)):
        for i in range(n):
            log(m, ((i - (n - 1) / 2) * 3.2, (k * 37 % 5 - 2) * 0.35, 1.45 + row * 2.75), 1.58 - 0.08 * (k % 3), 17, seed=k)
            k += 1
    for s in (-1, 1):
        for y in (-5, 5):
            m.add(tube([(s * 7, y, -0.8), (s * 6.8, y, 4)], 0.35, 3, False), TIMBER)
    m.tris, m.shaded = 250, 0.4


def SawPit(m):
    """The trunk lies on trestles over the pit, along Y; one man saws from above, one below. Boards are stacked beside it"""
    m.add(box((0, 0, 0.1), (6, 15, 0.3), 0), "#2c2119", patchy=0)
    for s in (-1, 1):
        m.add(box((s * 3.2, 0, 0.35), (0.8, 16, 0.9), 0), TIMBER, top=TIMBER_TOP)
        for x in (-1, 1):
            m.add(tube([(x * 3.3, s * 6, -0.4), (x * 1.0, s * 6, 4.6)], 0.42, 4, False), TIMBER)
        m.add(box((0, s * 6, 4.2), (5.2, 0.8, 0.7), 0), TIMBER_LOW)
    m.add(box((0, 1.5, 5.6), (0.14, 1.0, 6.5), 0), "#a9b0b0", patchy=0)
    for z in (2.4, 8.9):
        m.add(box((0, 1.5, z), (2.0, 0.35, 0.35), 0), TIMBER_TOP)
    for i in range(4):
        m.add(box((6.6, 0, 0.4 + i * 0.62), (3.0 - 0.3 * (i % 2), 13, 0.5), 0, (0, 0, (i % 3 - 1) * 2)), CUT if i % 2 else "#c89f68", top="#e8c78f")
    m.tris, m.shaded = 250, 0.4


def SawLog(m):
    """The trunk on the trestles of the SawPit, in its frame"""
    log(m, (0, 0, 5.8), 1.5, 18, sides=8)
    m.tris = 40


def Kiln(m):
    """A charcoal burner's mound of turf, 13 wide"""
    dome = rough_(ball(r=(6.5, 6.5, 6), detail=2), 1.8, 0.5, 3)
    dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.6)
    m.add(dome, "#4a3d30", top="#5c4e3a", low="#2c241d", moss=MOSS_LOW, mossy=0.8, tris=110, sharp=50)
    for i in range(8):
        a = i * math.tau / 8 + 0.4
        m.add(tube([(7.1 * math.cos(a), 7.1 * math.sin(a), -0.3), (4.4 * math.cos(a), 4.4 * math.sin(a), 4.9)], 0.3, 3, False), TIMBER)
    m.glow(ball((0, 6.0, 0.9), (0.9, 0.6, 0.7), 1), "#ff8a3c")
    m.tris = 170


def Planks(m):
    """A stack of sawn planks, 9 across and 5 high"""
    for layer in range(3):
        for row in range(3):
            across = (0, 0, 90 * (layer % 2) + row * 2 - 2)
            at = (0, (row - 1) * 3.1, 0) if layer % 2 == 0 else ((row - 1) * 3.1, 0, 0)
            m.add(box(np.add(at, (0, 0, 0.8 + layer * 1.6)), (9.4 - row * 0.4, 2.7, 1.3), 0, across), CUT if (row + layer) % 2 else "#c89f68", low="#a37d50", top="#e8c78f", sharp=30)
    m.tris, m.shaded = 108, 0.4


def FirstTree(m):
    """The stump of the first of all these trees, 56 across at the ground and 44 high, broken and hollow, open to the front"""
    sides = 22
    rng = np.random.default_rng(6)
    rim = [30 + 15 * math.sin(i * 1.3) * math.sin(i * 0.41) + (9 if i % 2 else 0) for i in range(sides)]
    rows = [(-4, 1.5), (3, 1.16), (12, 0.98), (24, 0.9)]
    V, T, D = [], [], []
    gate = {4, 5, 6}  # open there
    ang = lambda i: i * math.tau / sides
    for inside in (0, 1):
        for z, q in rows + [(None, 0.88)]:
            for i in range(sides):
                wall = 1 if i % 3 == 0 and not inside else 0
                R = 22 * (q * (0.96 + 0.08 * wall) + (0.3 * wall if z is not None and z < 5 else 0)) if not inside else 22 * (0.7 if z is None or z > 5 else 0.72)
                h = z if z is not None else rim[i] - (2 if inside else 0)
                V.append((R * math.cos(ang(i)), R * math.sin(ang(i)), h))
                D.append(0.85 if inside else (0 if wall else 0.55))
    ring = lambda k, i: k * sides + i % sides
    for k in range(4):
        for i in range(sides):
            if i in gate and k < 3:
                continue
            T += [(ring(k, i), ring(k, i + 1), ring(k + 1, i + 1)), (ring(k, i), ring(k + 1, i + 1), ring(k + 1, i))]
            if k > 0:
                T += [(ring(k + 5, i), ring(k + 6, i + 1), ring(k + 5, i + 1)), (ring(k + 5, i), ring(k + 6, i), ring(k + 6, i + 1))]
    for i in range(sides):
        T += [(ring(4, i), ring(4, i + 1), ring(9, i + 1)), (ring(4, i), ring(9, i + 1), ring(9, i))]
    for i in (min(gate), max(gate) + 1):  # the cheeks of the opening
        s = 1 if i == min(gate) else -1
        for k in range(3):
            q = (ring(k, i), ring(k + 1, i), ring(k + 6, i), ring(k + 5, i))
            T += [(q[0], q[1], q[2])[::s], (q[0], q[2], q[3])[::s]]
    T += [(ring(3, 4 + j), ring(8, 4 + j), ring(8, 5 + j))[::1] for j in range(3)] + [(ring(3, 4 + j), ring(8, 5 + j), ring(3, 5 + j)) for j in range(3)]
    mesh = paint(Mesh(V, T), WOOD, top=WOOD_TOP, low=WOOD_LOW, moss=MOSS, mossy=0.6, sharp=50, patchy=0.25)
    mesh.C = mix(mesh.C, linear(GROOVE), np.array(D) * 0.7)
    z = np.array(V)[:, 2]
    mesh.C = mix(mesh.C, linear(MOSS_LOW), np.clip((0.7 - z / 30 + _noise(np.array(V), 9, 2)) * 1.3, 0, 0.9) * (np.array(D) < 0.8))
    m.add(mesh)
    for i in range(7):
        a = ang(3 * i) if i != 2 else None
        if a is None or abs(a - ang(5)) < 0.5:
            continue
        d = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([d * 27 + (0, 0, 5), d * 38 + (0, 0, 3.5), d * 52 + (0, 0, -3)], [5, 3.6, 1.2], 5, False), WOOD, top=WOOD_TOP, low=WOOD_LOW, moss=MOSS, mossy=0.6, sharp=60)
    m.tris, m.shaded = 500, 0.3


def Cone(m):
    """A seed cone of the great trees, 5 high"""
    rows = [(0, -2.5), (1.3, -2.0), (1.9, -0.8), (1.7, 0.7), (1.0, 2.0), (0, 2.8)]
    cone = lathe(rows, sides=8)
    a = np.arctan2(cone.V[:, 1], cone.V[:, 0])
    cone.V[:, :2] *= (1 + 0.16 * np.sign(np.cos(a * 4 + cone.V[:, 2] * 2.2)))[:, None]
    m.add(cone, "#8a5f3a", top="#c08f56", low="#5b3b24", sharp=20)
    m.tris = 60


def Shaft(m):
    """Sunlight that falls through the crowns: two thin cones, one in the other, 1 long to the front, 1 wide"""
    for r in (0.5, 0.28):
        m.add(tube([(0, 0, 0), (0, 1, 0)], [r, r * 0.72], 9, False), "#ffe9b0", patchy=0)
    m.tris = 40
