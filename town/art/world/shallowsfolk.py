"""Waderslee, the fishing village at the Wader's side: houses of driftwood under reed, boats, nets, and who lives by the water."""
# set: WorldShallowsFolk
from model import *

GREY, WOOD, DARK, PLANK = "#b3a58c", "#9d7f5e", "#574433", "#a8916f"
REED, REED_TOP, REED_LOW = "#bf9d62", "#e0c68c", "#8f754a"
STONES = ("#a99c84", "#b5a88e", "#978b74")
LAMP = "#ffc46a"
TWINE = "#b9a47c"


def loft(rings, close=True):
    """A skin over rings of equally many corners, turning left about the way they go"""
    n = len(rings[0])
    V = [tuple(p) for ring in rings for p in ring]
    T = []
    for i in range(len(rings) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            T += [(a, b, b + n), (a, b + n, a + n)]
    if close:
        for i, back in ((0, True), (len(rings) - 1, False)):
            V.append(tuple(np.mean(rings[i], axis=0)))
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                T.append((len(V) - 1, b, a) if back else (len(V) - 1, a, b))
    return Mesh(V, T)


def quad(*P):
    return Mesh(P, [(0, 1, 2), (0, 2, 3)])


def beam(m, a, b, r, colour=WOOD, low=None):
    """A straight timber of three sides"""
    m.add(tube([a, b], r, 4, False), colour, low=low, patchy=0.1, sharp=30)


def boards(m, a, b, z0, z1, rng, out, wide=1.15):
    """Upright boards from a to b (x, y); z1: their height, or a function of the way along (0..1). One face each"""
    a, b, out = np.array(a, float), np.array(b, float), np.array((*out, 0), float)
    n = max(3, int(np.linalg.norm(b - a) / wide))
    turned = np.cross((*(b - a), 0), (0, 0, 1)) @ out < 0
    for i in range(n):
        p, q = i / n, (i + 1) / n
        high = [z1(t) if callable(z1) else z1 for t in (p, q)]
        lift = out * rng.uniform(0, 0.16)
        V = [np.array((*(a + (b - a) * t), z)) + lift for t, z in ((p, z0), (q, z0), (q, high[1]), (p, high[0]))]
        k = paint(quad(*(V[::-1] if turned else V)), GREY if rng.random() < 0.65 else WOOD, low="#776a55", patchy=0, sharp=25)
        k.C = k.C * rng.uniform(0.76, 1.1) * np.array((0.8, 0.8, 1, 1))[:, None]
        m.parts.append(k)


def stone(m, at, size, turn, rng):
    """A stone laid in the foot of a wall: only the front, the ends and the top are seen (front: +Y before it is turned)"""
    x, y, z = np.array(size) / 2
    V = np.array([(-x, y, -z), (x, y, -z), (x, y, z * 0.9), (-x, y, z * 0.9), (-x, -y, z), (x, -y, z), (-x, -y, -z), (x, -y, -z)]) + rng.normal(size=(8, 3)) * 0.07
    T = [(1, 0, 3), (1, 3, 2), (2, 3, 4), (2, 4, 5), (0, 6, 4), (0, 4, 3), (7, 1, 2), (7, 2, 5)]
    m.add(Mesh(V, T).moved(at, (0, 0, turn)), STONES[rng.integers(3)], top="#c8bb9d", low="#7c725c", patchy=0.05, sharp=30)


def thatch(m, long, half, rise, wall, seed, courses=4, along=6):
    """A reed roof: courses that lie over one another with ragged edges, the ridge along X"""
    rng = np.random.default_rng(seed)
    down = np.array((half + 1.5, -(rise * (half + 1.5) / half)))
    slope = np.linalg.norm(down)
    way, out = down / slope, np.array((-down[1], down[0])) / slope
    x = np.linspace(-long / 2, long / 2, along + 1)
    sag = -0.6 * (1 - (2 * x / long) ** 2)
    for side in (0, 180):
        for c in range(courses):
            t0, t1 = c / courses * slope, (c + 1.14) / courses * slope
            rag = rng.uniform(-0.35, 0.35, along + 1)
            V, T = [], []
            for i in range(along + 1):
                for t, h in ((t0, 0.3), (t1 + rag[i], 0.75), (t1 + rag[i] * 0.5, 0.0)):
                    p = way * t + out * h
                    V.append((x[i], p[0], wall + rise + p[1] + sag[i]))
            for i in range(along):
                for k in (0, 1):
                    a, b = i * 3 + k, i * 3 + k + 1
                    T += [(a, b, b + 3), (a, b + 3, a + 3)]
            e = along * 3
            T += [(0, 2, 1), (e, e + 1, e + 2)]
            k = paint(Mesh(V, T), REED, top=REED_TOP, low=REED_LOW, patchy=0.3, seed=seed + c, sharp=35)
            k.C *= rng.uniform(0.9, 1.08) * (0.86 + 0.06 * c)
            m.parts.append(k.moved((0, 0, 0), (0, 0, side)))
    ridge = [(u * (long / 2 + 0.15), 0, wall + rise + 0.42 - 0.6 * (1 - u * u)) for u in np.linspace(-1, 1, 5)]
    m.add(tube(ridge, 0.62, 5), REED_LOW, top=REED, patchy=0.3)


def window(m, at, turn, size=1.0):
    """A lit pane in a dark frame, on a wall that looks along +Y before it is turned"""
    r, at = rotation(0, 0, turn), np.array(at, float)
    m.add(box(at, (1.75 * size, 0.5, 1.9 * size), 0, (0, 0, turn)), DARK, patchy=0.1)
    w, h = 0.6 * size, 0.68 * size
    m.glow(quad(*[at + r @ np.array(p) for p in ((w, 0.27, -h), (-w, 0.27, -h), (-w, 0.27, h), (w, 0.27, h))]), LAMP)
    for a, b in ((0.09, h), (w, 0.09)):
        m.add(quad(*[at + r @ np.array(p) for p in ((a, 0.31, -b), (-a, 0.31, -b), (-a, 0.31, b), (a, 0.31, b))]), DARK, patchy=0)


def cottage(m, long, deep, wall, rise, seed, prows=False):
    """Stone foot, driftwood boards, a steep reed roof. The door looks to +Y; 2.5 is a villager, 3 the door"""
    rng = np.random.default_rng(seed)
    x, y, foot = long / 2, deep / 2, 1.7
    for a, b, turn in (((-x, y), (x, y), 0), ((x, y), (x, -y), -90), ((x, -y), (-x, -y), 180), ((-x, -y), (-x, y), 90)):
        a, b = np.array(a), np.array(b)
        n = round(np.linalg.norm(b - a) / (long / 5))
        for i in range(n):
            p = a + (b - a) * (i + 0.5) / n
            stone(m, (*p, 0.5), (np.linalg.norm(b - a) / n * 0.97, 1.1, 2.6 + rng.uniform(-0.3, 0.3)), turn + rng.uniform(-3, 3), rng)
    boards(m, (-x, y), (x, y), foot - 0.4, wall, rng, (0, 1), long / 10)
    boards(m, (-x, -y), (x, -y), foot - 0.4, wall, rng, (0, -1), long / 9)
    for s in (-1, 1):
        boards(m, (s * x, -y), (s * x, y), foot - 0.4, lambda t: wall + rise * (1 - abs(2 * t - 1)) * 0.95, rng, (s, 0))
        for t in (-1, 1):
            beam(m, (s * x, t * y, foot - 0.4), (s * x, t * y, wall + 0.2), 0.42, DARK)
            top = (s * (x + 1.0), 0, wall + rise + 0.1)
            beam(m, (s * (x + 1.0), t * (y + 1.2), wall - 1.2), top, 0.34)
        beam(m, (s * (x + 0.2), -y, wall), (s * (x + 0.2), y, wall), 0.3)
        if prows:  # the stem of an old boat on each gable
            m.add(tube(curve([(s * (x + 0.6), 0, wall + rise - 0.6), (s * (x + 2.4), 0, wall + rise + 1.0), (s * (x + 2.8), 0, wall + rise + 3.0), (s * (x + 1.9), 0, wall + rise + 3.9)], 4), [0.55, 0.48, 0.4, 0.22], 4), WOOD, low=DARK)
        window(m, (s * (x + 0.1), rng.uniform(-0.8, 0.8), wall - 1.9), -90 * s)
        window(m, (s * (x + 0.1), 0, wall + rise * 0.36), -90 * s, 0.75)
    thatch(m, long + 2.4, y, rise, wall + 0.1, seed, courses=3 if prows else 4)
    dx = (-0.2, 0.2)[seed % 2] * long
    m.add(box((dx, y + 0.1, 1.9), (3.0, 0.7, 3.9), 0), DARK, patchy=0.1)
    m.add(quad(*[(dx + u, y + 0.5, z) for u, z in ((0.98, 0.3), (-0.98, 0.3), (-0.98, 3.35), (0.98, 3.35))]), "#7d6247", low="#5f4a34", patchy=0.2)
    m.add(box((dx, y + 1.2, 0.05), (2.8, 1.7, 0.6), 0), "#b5a88c", top="#c8bb9d")
    for u in (dx + 0.42 * long, dx - 0.42 * long):
        if abs(u) < x - 1:
            window(m, (u, y + 0.1, wall - 1.8), 0)
    cx = -np.sign(dx) * long * 0.26  # the chimney of beach stones
    for i, (w, h) in enumerate(((2.0, 2.4), (1.85, 1.8), (2.2, 0.6))):
        z = wall + rise * 0.5 + (0, 2.4, 4.2)[i]
        m.add(box((cx, -0.4, z + h / 2), (w, w, h), 0, (0, 0, (3, -4, 0)[i])), STONES[i], top="#c8bb9d", patchy=0.2, sharp=30)
    m.tris, m.shaded = 9999, 0.45


def House(m):
    """13 by 9, 12 to its ridge; the smoke rises at 3.4, 13.2, -0.4 (its foot is at 0)"""
    cottage(m, 13, 9, 5.2, 6.6, 1)


def LongHouse(m):
    """16 by 9.6 with the stems of two old boats on its gables; smoke at 4.2, 13.9, -0.4"""
    cottage(m, 16, 9.6, 5.4, 7.2, 3, True)


def Shed(m):
    """A boat shed 9 wide and 12 deep, open to the front: posts, a roof of reed down to the ground, the bow of a boat inside"""
    rng = np.random.default_rng(6)
    s = Model("s")
    thatch(s, 12.5, 4.4, 6.4, 1.8, 4, courses=4, along=4)
    for sx in (-1, 1):
        for t in (-1, 1):
            beam(s, (sx * 5.4, t * 5.2, -0.6), (sx * 5.4, 0, 8.4), 0.4, DARK)
        beam(s, (sx * 5.4, -3.2, 4.0), (sx * 5.4, 3.2, 4.0), 0.3)
    boards(s, (-5.3, -4.8), (-5.3, 4.8), 0, lambda t: 1 + 7 * (1 - abs(2 * t - 1)), rng, (-1, 0))
    m.parts += [p.moved(turn=(0, 0, 90)) for p in s.parts]
    m.tris = 9999


# ---- on the water


def _side(u, t):
    """A point of the hull: u along it (-1..1), t up its side (0..1)"""
    wide = 2.6 * max(0.0, 1 - abs(u) ** 2.4) ** 0.8
    up = 2.3 + 1.5 * abs(u) ** 2.6
    return np.array((wide * math.sin(t * math.pi / 2) ** 0.7, u * (6.6 + 0.9 * t), 0.1 + up * t**1.5 + 0.7 * abs(u) ** 4 * (1 - t)))


def Boat(m):
    """A clinker-built boat, 15 from stem to stern: strakes that lie over one another. The water at 0.9"""
    ys, rows = np.linspace(-1, 1, 8), (0, 0.45, 0.76, 1.0)
    for side in (-1, 1):
        for k in range(3):
            for inside in (0, 1):
                V, T = [], []
                for u in ys:
                    a, b = _side(u, rows[k]), _side(u, rows[k + 1])
                    grow = -0.16 if inside else 0.0
                    V += [a + (grow, 0, 0), b + ((0.0 if inside else 0.14) + grow, 0, 0.06 if k < 2 else 0)]
                for i in range(len(ys) - 1):
                    q = [(i * 2, i * 2 + 2, i * 2 + 3), (i * 2, i * 2 + 3, i * 2 + 1)]
                    T += [t[::-1] for t in q] if (side > 0) == bool(inside) else q
                V = np.array(V)
                V[:, 0] = np.maximum(V[:, 0], 0) * side
                mesh = Mesh(V, T)
                board = paint(mesh, "#66523d" if inside else ("#8c6a48", "#96734f", "#4d7079")[k], patchy=0.1, seed=k, sharp=30)
                m.parts.append(board)
    for s in (-1, 1):
        m.add(tube([(0, s * 5.8, 0.2), (0, s * 7.3, 2.2), (0, s * 7.75, 5.2)], [0.28, 0.32, 0.22], 4), DARK)
    for y in (-3.4, 0, 3.2):
        m.add(quad((-2.2, y - 0.5, 1.8), (2.2, y - 0.5, 1.8), (2.2, y + 0.5, 1.8), (-2.2, y + 0.5, 1.8)), PLANK, patchy=0.2)
    m.add(quad((-1.5, -4.6, 0.7), (1.5, -4.6, 0.7), (1.5, 4.6, 0.7), (-1.5, 4.6, 0.7)), "#5b4330", patchy=0.1)
    m.shaded = 0.35
    m.tris = 9999


def Mast(m):
    """For the Boat, at the same foot: 13 high, its sail rolled up on the yard"""
    m.add(tube([(0, 0.6, 0.6), (0, 0.4, 13)], [0.28, 0.15], 5), WOOD)
    a, b = np.array((-4.4, 0.75, 9.6)), np.array((4.2, 0.75, 11.4))
    m.add(tube([a - (0.7, 0, 0.15), b + (0.7, 0, 0.15)], 0.16, 4), WOOD)
    m.add(tube(curve([a + (0, 0, -0.35), (a + b) / 2 + (0, 0.2, -0.75), b + (0, 0, -0.35)], 7), [0.2, 0.5, 0.4, 0.62, 0.42, 0.5, 0.2], 5), "#cdbb94", low="#a08a66", patchy=0.2)
    for y in (7.4, -7.4):
        m.add(tube([(0, 0.4, 12.6), (0, y, 4.4)], 0.06, 3, False), DARK, patchy=0)
    m.shaded = 0.15
    m.tris = 9999


# ---- on land


def NetRack(m):
    """Poles and rails to hang nets on: 26 long along X, 9.6 high; two of the set's Net hang from it at -6.5 and 6.5, 9.2"""
    for x in (-13, 0, 13):
        m.add(tube([(x, 0, -0.8), (x + 0.2, 0, 10.2)], [0.34, 0.24], 5), GREY, low=DARK)
        beam(m, (x, 3.2, -0.4), (x, 0, 8), 0.2, GREY)
    m.add(tube([(-14, 0, 9.5), (0, 0, 9.3), (14, 0, 9.5)], 0.2, 4), GREY)
    m.tris = 200


def FishRack(m):
    """Split fish drying in the wind, 10 long"""
    for x in (-4.4, 4.4):
        for s in (-1, 1):
            beam(m, (x, s * 1.7, -0.4), (x, -s * 0.3, 5.0), 0.2, GREY)
    for z, y in ((4.4, 0), (2.8, 0.75)):
        beam(m, (-5.2, y, z), (5.2, y, z), 0.14, GREY)
        for i in range(9):
            x = -4 + i
            w, tip = 0.34, z - 1.7 + 0.15 * (i % 2)
            V = [(x, y + 0.05, z), (x + w, y + 0.12, z - 0.5), (x, y + 0.05, tip), (x - w, y + 0.12, z - 0.5), (x, y - 0.12, z - 0.6)]
            m.add(Mesh(V, [(0, 2, 1), (0, 3, 2), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]), "#c3bca8", low="#8b8c86", patchy=0.2, seed=i)
    m.shaded = 0.2
    m.tris = 240


def Creels(m):
    """Three baskets and a coil of rope"""
    for x, y, r, h in ((0, 0, 0.95, 1.4), (2.0, 0.5, 0.8, 1.15), (0.7, 1.8, 0.85, 1.3)):
        m.add(lathe([(r * 0.8, -0.1), (r, h * 0.6), (r * 0.9, h), (0, h * 0.78)], (x, y, 0), 7), "#97774a", top="#c0a06a", low="#6d5130", patchy=0.3)
    m.add(lathe([(1.0, -0.1), (1.05, 0.4), (0.85, 0.75), (0.5, 0.7), (0.4, 0.2), (0, 0.15)], (-2, 0.6, 0), 8), TWINE, low="#8d7a55", patchy=0.25)
    m.tris = 180


# ---- who lives there


def Gull(m):
    """Gliding, 9 across its wings, its middle at 0"""
    body = lathe([(0, -1.75), (0.4, -0.7), (0.47, 0.3), (0.3, 1.0), (0.31, 1.4), (0, 1.75)], sides=6, turn=(-90, 0, 0))
    m.add(body, "#efece4", low="#c9cdcc", patchy=0, sharp=85)
    m.add(Mesh([(0, -1.2, 0.1), (0.5, -2.3, 0), (-0.5, -2.3, 0), (0, -1.2, -0.1)], [(0, 2, 1), (3, 1, 2)]), "#efece4", patchy=0)
    m.add(drum((0, 1.65, -0.04), 0.1, 0.55, 0.02, 4, turn=(-100, 0, 0)), "#d29a3e", patchy=0)
    for s in (-1, 1):
        line = [(0.2, 0.25, 0.1, 1.0), (1.7, 0.55, 0.85, 0.9), (3.3, 0.1, 0.65, 0.62), (4.6, -0.75, 0.6, 0.08)]
        V = [(s * x, y + (0.5 if k else -0.5) * w, z) for x, y, z, w in line for k in (1, 0)]
        T = []
        for i in range(3):
            a = i * 2
            T += [(a, a + 1, a + 3), (a, a + 3, a + 2)]
        up = Mesh(V, [t if s > 0 else t[::-1] for t in T])
        if up.normals()[2][2] < 0:
            up.T = up.T[:, ::-1]
        for mesh, colour in ((up, "#a3adb3"), (Mesh(up.V - (0, 0, 0.06), up.T[:, ::-1]), "#e8e6df")):
            k = paint(mesh, colour, patchy=0, sharp=60)
            k.C[np.abs(k.V[:, 0]) > 4] = linear("#2f3236")
            m.parts.append(k)
    m.shaded = 0.1


def GullSits(m):
    """1.9 high, on a post or a stone"""
    m.add(lathe([(0, -1.5), (0.5, -0.4), (0.5, 0.35), (0, 0.85)], (0, 0, 1.0), 6, (-68, 0, 0)), "#efece4", low="#d2d3cf", patchy=0, sharp=85)
    m.add(tube([(0, 0.45, 1.2), (0, 0.72, 1.6), (0, 0.8, 1.9)], [0.34, 0.26, 0.2], 6), "#efece4", patchy=0, sharp=85)
    for s in (-1, 1):
        m.add(lathe([(0, -1.4), (0.24, -0.2), (0, 0.7)], (s * 0.36, -0.35, 1.05), 4, (-75, 0, 0)), "#a3adb3", patchy=0)
        m.add(tube([(s * 0.17, 0.05, 0), (s * 0.17, 0.05, 0.6)], 0.05, 3, False), "#d29a3e", patchy=0)
    m.add(drum((0, 0.98, 1.85), 0.08, 0.42, 0.02, 4, turn=(-100, 0, 0)), "#d29a3e", patchy=0)
    m.shaded = 0.15


def Seal(m):
    """A grey seal at rest, 4.6 long, its head up to the front"""
    rows = [(-2.4, 0.12, 0.18), (-1.7, 0.42, 0.42), (-0.6, 0.78, 0.68), (0.5, 0.82, 0.76), (1.3, 0.6, 0.98), (1.75, 0.42, 1.36), (2.2, 0.36, 1.5), (2.6, 0.17, 1.42)]
    rings = []
    for y, r, z in rows:
        a = -np.arange(8) * 2 * math.pi / 8
        rings.append(np.stack([np.cos(a) * r, np.full(8, y), z + np.sin(a) * r * 0.86], -1))
    body = loft(rings)
    if (body.normals()[:, 2] * (body.V[:, 2] - 0.7)).sum() < 0:
        body.T = body.T[:, ::-1]
    m.add(body, "#7f7c74", top="#94918a", low="#b8b2a2", patchy=0.35, sharp=85)
    for s in (-1, 1):
        m.add(lathe([(0, 0), (0.24, 0.5), (0, 1.1)], (s * 0.62, 0.7, 0.35), 4, (0, s * 118, -s * 25)), "#5f5c55", patchy=0)
        m.add(lathe([(0, 0), (0.24, 0.5), (0, 0.9)], (s * 0.1, -2.2, 0.2), 4, (90, 0, s * 24)), "#5f5c55", patchy=0)
        m.add(ball((s * 0.24, 2.36, 1.62), 0.07, 1), "#22211f", patchy=0, tris=16)
    m.add(ball((0, 2.72, 1.44), 0.11, 1), "#22211f", patchy=0, tris=16)
    m.shaded = 0.25
