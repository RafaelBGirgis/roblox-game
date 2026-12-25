"""Low Tide and its people: boat houses, snail houses, the shell lighthouse, hats; the sea's small life; the Old Whale."""
# set: WorldShallowsFolk
from model import *
from shallows import fan, mix

CREAM, WOOD, DARK, DRIFT, WHITE = "#fff0d4", "#a8744a", "#5e402c", "#dccdb2", "#fffdf8"
RED, PINK, GOLD, TEAL, LILAC, BLUE = "#f0604e", "#ff96a4", "#ffcf55", "#3fcfc4", "#b48cf2", "#46a8e8"
INK = "#2c2a3c"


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


def swimmer(rows, sides, square=1.0):
    """A body along Y, nose first in `rows`: (y, half width, top, bottom)"""
    rings = []
    for y, w, top, low in rows:
        a = np.arange(sides) * 2 * math.pi / sides + math.pi / 2
        z = np.sin(a)
        x = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** square
        rings.append(np.stack([x * w, np.full(sides, y), (top + low) / 2 + z * (top - low) / 2], -1))
    out = loft(rings)
    return Mesh(out.V, out.T[:, ::-1]) if volume(out) < 0 else out


def volume(mesh):
    a, b, c = (mesh.V[mesh.T[:, i]] for i in range(3))
    return np.einsum("ij,ij->i", a, np.cross(b, c)).sum()


def eye(m, at, way, r, sides=7):
    """A white dome with a dark one on it and a glint, looking along `way`"""
    way = np.array(way, float) / np.linalg.norm(way)
    turn = (math.degrees(math.asin(-way[2])) - 90, 0, math.degrees(math.atan2(-way[0], way[1])))
    at = np.array(at, float)
    m.add(lathe([(r, -r * 0.3), (r * 0.8, r * 0.35), (0, r * 0.55)], at, sides, turn), WHITE, patchy=0, sharp=85)
    m.add(lathe([(r * 0.62, r * 0.36), (r * 0.42, r * 0.66), (0, r * 0.74)], at, sides, turn), INK, patchy=0, sharp=85)
    m.add(drum(at + way * r * 0.72 + np.array((0, 0, r * 0.24)), r * 0.2, r * 0.12, sides=4, turn=turn), "#ffffff", patchy=0)


def slab(outline, y, thick):
    """A board seen from the front: corners in X and Z, its back at y left open"""
    n = len(outline)
    V = [(x, y, z) for x, z in outline] + [(x, y + thick, z) for x, z in outline]
    T = [t for k in range(n) for t in ((k, (k + 1) % n + n, (k + 1) % n), (k, k + n, (k + 1) % n + n))]
    return Mesh(V, T + [(n, n + i + 1, n + i) for i in range(1, n - 1)])


def arch(wide, tall, foot=0.0):
    """A door's outline, turning left when seen from the front (+Y)"""
    w, b = wide / 2, foot + tall - wide * 0.45
    return [(w, foot), (w, b), (w * 0.62, b + wide * 0.36), (0, foot + tall), (-w * 0.62, b + wide * 0.36), (-w, b), (-w, foot)][::-1]


# ---------------------------------------------------------------- Low Tide


def hull(y):
    """Half width, height of the keel and of the rim of the upturned boat at y (front 4.2, bow -5)"""
    t = (4.2 - y) / 9.2
    return 2.35 * (1 - t**3.2) ** 0.7 * (0.93 + 0.12 * math.sin(t * 3)), 3.25 + 0.3 * math.sin(t * 2.6) - 1.5 * t**5, 0.95 - 0.55 * t**2


def BoatHouse(m):
    """The lower half: a wall of driftwood boards, the stern with its door and a life ring"""
    ring = [4.0, 2, 0, -2, -3.7, -4.5]
    side = [(hull(y)[0] - 0.22, y) for y in ring]
    line = side + [(-x, y) for x, y in side[::-1]]
    m.add(loft([[(x, y, -0.3) for x, y in line[::-1]], [(x * 0.98, y, hull(y)[2] + 0.35) for x, y in line[::-1]]], False), DRIFT, low="#a58c6c", sharp=40)
    m.add(slab(arch(1.6, 2.35, -0.1), 4.1, 0.28), CREAM, sharp=30)
    m.add(slab(arch(1.14, 2.05, 0), 4.3, 0.16), TEAL, low="#2f9c94", patchy=0.03, sharp=30)
    m.add(ball((0.34, 4.5, 1.0), 0.1, 1), GOLD, tris=8)
    m.add(box((0, 4.9, 0.08), (1.9, 1.1, 0.26), 0), "#e8dcc6", low="#b9a78f")
    life = lathe([(0.25, 0), (0.5, 0), (0.4, 0.17), (0.25, 0)], (-1.45, 4.24, 1.5), 8, (-90, 0, 0))
    life = paint(life, WHITE, patchy=0, sharp=80)
    a = np.floor((np.arctan2(life.V[:, 2] - 1.5, life.V[:, 0] + 1.45) + 0.1) / (math.pi / 2)) % 2 == 0
    life.C[a] = linear(RED)
    m.add(life)
    m.shaded = 0.35
    m.tris = 190


def BoatRoof(m):
    """The hull, keel up: white, to be tinted; pale and dark strakes"""
    n, rings = 7, []
    for y in (4.2, 2.2, 0, -2, -3.7, -4.7, -5.0):
        w, top, rim = hull(max(y, -4.93))
        a = np.linspace(0, math.pi, n)
        x, z = np.cos(a), np.sin(a) ** 0.8
        lap = 1 + 0.035 * (np.arange(n) % 2)
        rings.append(np.stack([w * x * lap, np.full(n, y), rim + (top - rim) * z * lap], -1))
    skin = loft(rings)
    if volume(skin) < 0:
        skin.T = skin.T[:, ::-1]
    skin = paint(skin, "#f4f0ea", low="#c4bcb2", top="#ffffff", sharp=28, patchy=0.05)
    row = np.arange(len(skin.V) - 2) % n
    rim = np.r_[(row == 0) | (row == n - 1), False, False]
    skin.C[rim] = linear("#fffdf6")
    skin.C[np.r_[(row == 1) | (row == n - 2), False, False]] *= 0.72
    m.add(skin)
    keel = [(0, y, hull(y)[1] + 0.08) for y in (4.5, 2, -0.5, -3, -4.5)] + [(0, -5.25, 1.2)]
    m.add(tube(keel, [0.2, 0.2, 0.2, 0.22, 0.24, 0.16], 4), "#b9ab9c", low="#8a7c6e", patchy=0)
    m.shaded = 0.3
    m.tris = 170


def ShellHouse(m):
    """A sea snail's house, 7 wide and 8 high, its round mouth is the front door; pale, to be tinted"""
    z, r, sides = -0.5, 3.35, 12
    for k in range(4):  # whorl on whorl, each a little turned and tipped, so that they seem to climb
        rows = [(r * 0.8, z), (r, z + r * 0.42), (r * 0.64, z + r * 0.98)] if k < 3 else [(r * 0.8, z), (r, z + r * 0.5), (0, z + r * 2.3)]
        whorl = lathe(rows, sides=sides - 2 * k)
        groove = np.arange(len(whorl.V)) % 2 == 1
        whorl.V[groove, :2] *= 0.93
        whorl = paint(whorl, "#ffffff" if k % 2 == 0 else "#ecc8bc", low=None, sharp=60, patchy=0.05)
        whorl.C[groove] *= 0.8
        whorl.C[whorl.V[:, 2] < z + 0.01] *= 0.75
        m.add(whorl.moved((-0.12 * k, -0.22 * k, 0), (3, 5 if k else 0, 0)))
        z, r = z + r * 0.76, r * 0.67
    at = np.array((0.0, 2.55, 1.75))  # the mouth: a rolled lip, a cream wall, a round door
    m.add(lathe([(2.0, -1.2), (2.35, 0.45), (1.75, 0.6), (1.6, 0.3)], at, 10, (-84, 0, 0)), "#fffdf8", patchy=0, sharp=70)
    m.add(lathe([(1.7, 0.32), (0, 0.32)], at, 10, (-84, 0, 0)), "#fff3df", patchy=0)
    m.add(lathe([(1.12, 0.3), (1.0, 0.62), (0, 0.62)], at + (0, 0.03, -0.55), 9, (-88, 0, 0)), "#a8744a", low="#8a6040", sharp=30)
    m.add(ball(at + (0.55, 0.72, -0.5), 0.13, 1), GOLD, tris=8)
    m.add(box(at + (0, 1.1, -1.72), (2.2, 1.6, 0.26), 0), "#f4e6d0", low="#c9b69c")
    m.shaded = 0.35
    m.tris = 270


def ShellLighthouse(m):
    """The pride of Low Tide, 51 high: pink and cream, its lamp at 41, a whelk for a roof"""
    rose = "#ff8a9e"
    foot, joint = stones(fine(lathe([(0, -1), (7.6, -1), (7.2, 0.9), (5.6, 2.2), (0, 2.4)], sides=14), 0.5), 3.4, seed=3)
    m.add(foot, "#e6d6c2", top="#fff4e2", low="#b8a28a", joint=joint, moss=MOSS_TOP, mossy=0.85, tris=44)
    sides = 8
    for k in range(5):  # its bands, each a ring of its own so that the colours stay clean
        low, high = (4.45 - 0.55 * i + 0.35 * (1 - i / 4) ** 3 for i in (k, k + 0.96))
        band = lathe([(low + 0.12, 1.6 + 7.2 * k), (low, 3.4 + 7.2 * k), (high, 8.8 + 7.2 * k)], sides=sides)
        m.add(band, CREAM if k % 2 else rose, patchy=0.05, sharp=60)
    m.add(lathe([(1.9, 37.2), (3.7, 38.4), (3.8, 39.1), (0, 39.1)], sides=sides), "#b98a5c", low="#8a6040", sharp=40)
    m.glow(lathe([(1.75, 39.1), (1.95, 41), (1.6, 42.9)], sides=6), "#ffe08a")
    m.add(lathe([(3.35, 40.4), (3.7, 40.4), (3.7, 40.75), (3.35, 40.75)], sides=sides), WHITE, patchy=0)
    for i in range(0, sides, 2):
        a = (i + 0.5) * 2 * math.pi / sides
        m.add(tube([(math.cos(a) * 3.4, math.sin(a) * 3.4, 38.9), (math.cos(a) * 3.4, math.sin(a) * 3.4, 40.5)], 0.13, 3, False), WHITE, patchy=0)
    z, r = 42.6, 3.3
    for k in range(4):  # whorl on whorl
        whorl = lathe([(r * 0.74, z), (r, z + r * 0.42), (r * 0.62, z + r * 0.95)] if k < 3 else [(r * 0.74, z), (r, z + r * 0.42), (0, z + r * 2.4)], sides=8)
        m.add(whorl.moved((0.12 * k, 0, 0)), CREAM if k % 2 else rose, top=None, sharp=80, patchy=0)
        z, r = z + r * 0.78, r * 0.66
    m.add(slab(arch(2.7, 4.2, 1.6), 4.3, 0.7), CREAM, sharp=30)
    m.add(slab(arch(1.9, 3.5, 1.8), 4.8, 0.5), TEAL, low="#2f9c94", sharp=30)
    m.add(fan(2.4, (GOLD, WHITE), 4).moved((0, 4.6, 5.7)))
    m.add(box((0, 6.0, 1.9), (3.0, 2.0, 0.5), 0), "#fff4e2", low="#c9b69c")
    for turn, z in ((-26, 14), (18, 25)):
        a, r = math.radians(90 + turn), 4.85 - z * 0.077
        at = (math.cos(a) * r, math.sin(a) * r)
        m.glow(box((at[0] * 0.95, at[1] * 0.95, z), (1.1, 0.4, 1.9), 0, (0, 0, turn)), "#ffde8c")
        m.add(fan(1.6, (TEAL, WHITE), 3).moved((*at, z + 0.8), (0, 0, turn)))
    m.reach = 5
    m.tris = 620


def Stilts(m):
    """What carries the ship: 2 to the keel, crossed props of driftwood, a ladder at the side"""
    for y in (-3.2, 3.2):
        for s in (-1, 1):
            m.add(tube([(s * 2.6, y, -0.4), (-s * 0.9, y + 0.15 * s, 3.0)], [0.3, 0.24], 4), DRIFT, low="#a58c6c")
    for s in (-0.55, 0.55):
        m.add(tube([(4.6, s - 1, -0.2), (2.2, s - 1, 5.0)], 0.13, 3, False), WOOD)
    for i in range(4):
        x, z = 4.6 - 2.4 * (i + 0.7) / 4.4, 5.2 * (i + 0.7) / 4.4 - 0.2
        m.add(tube([(x, -1.6, z), (x, -0.4, z)], 0.1, 3, False), WOOD)
    m.shaded = 0.25
    m.tris = 170


def Rack(m):
    """Fish to dry: 5 wide, 2.4 high"""
    for s in (-1, 1):
        m.add(tube([(s * 2.6, 0.5 * s, -0.2), (s * 2.45, 0, 2.7)], [0.18, 0.14], 3), DRIFT, low="#a58c6c")
    m.add(tube([(-2.6, 0, 2.4), (0, 0, 2.22), (2.6, 0, 2.4)], 0.07, 3, False), WOOD)
    for i, c in enumerate(("#ffae70", "#9fd4e6", "#ff96a4")):
        fish = swimmer([(0.5, 0.03, 0.05, -0.05), (0.2, 0.12, 0.27, -0.27), (-0.35, 0.05, 0.08, -0.08), (-0.62, 0.03, 0.26, -0.26)], 4)
        m.add(fish.moved((0, 0, 0), (90, 0, 0)).moved((0, 0, 0), (0, 0, 90)).moved((-1.6 + i * 1.6, 0, 1.62 - 0.05 * (i % 2)), (0, (-6, 5, -3, 7)[i], 0)), c, top="#ffffff", patchy=0, sharp=70)
    m.shaded = 0.2
    m.tris = 112


def Pennants(m):
    """A line 10 long to the front, both ends at 0, sagging by 1: little fans of every colour. No posts."""
    drop = lambda t: -4 * t * (1 - t)
    m.add(tube([(0, t * 10, drop(t)) for t in np.linspace(0, 1, 6)], 0.05, 3, False), "#f4e6c8", patchy=0)
    for i, c in enumerate((RED, WHITE, TEAL, GOLD, PINK, BLUE)):
        t = (i + 1) / 7
        y, z = t * 10, drop(t)
        P = [(0, y - 0.42, z), (0, y + 0.42, z), (0, y + 0.2, z - 0.75), (0, y - 0.2, z - 0.75)]
        for s in (-0.02, 0.02):
            flag = Mesh([(s, b, d) for _, b, d in P], [(0, 1, 2), (0, 2, 3)] if s < 0 else [(0, 2, 1), (0, 3, 2)])
            m.add(flag, c, patchy=0)
    m.shaded = 0.0
    m.tris = 60


def StrawHat(m):
    """For Head of WorldHomeFolk, whose middle is at 0"""
    m.add(lathe([(0.3, 0.14), (0.76, 0.06), (0.33, 0.21)], sides=8), "#ffdc84", low="#eebc58", sharp=60, patchy=0.05)
    m.add(lathe([(0.37, 0.18), (0.355, 0.31)], sides=7), RED, patchy=0)
    m.add(lathe([(0.34, 0.3), (0.27, 0.47), (0, 0.53)], sides=7), "#ffdc84", top="#fff0b4", patchy=0.05, sharp=60)
    for p in m.parts:
        p.V = p.moved((0, 0, 0), (6, 4, 0)).V
    m.shaded = 0.0
    m.tris = 72


def ShellHat(m):
    """A little snail shell worn point up; pale, to be tinted"""
    z, r = 0.08, 0.45
    for k in range(3):
        whorl = lathe([(r * 0.8, z), (r, z + r * 0.35), (r * 0.6, z + r * 0.8)] if k < 2 else [(r * 0.8, z), (r, z + r * 0.35), (0, z + r * 1.9)], sides=6)
        m.add(whorl.moved((0.05 * k, 0, 0)), "#ffffff" if k % 2 == 0 else "#d8b4b0", sharp=80, patchy=0)
        z, r = z + r * 0.66, r * 0.64
    m.shaded = 0.0
    m.tris = 80


# ---------------------------------------------------------------- small life, looking to +Y


def Crab(m):
    """9 wide, feet at 0, one claw bigger than the other"""
    shell = lathe([(1.4, 0.7), (2.7, 1.5), (2.2, 2.4), (0, 2.85)], sides=10).moved(size=(1.08, 0.82, 1))
    shell = paint(shell, "#ff6a4e", top="#ff9a74", low="#ffd9b0", sharp=85, patchy=0.05)
    m.add(shell)
    for s in (-1, 1):
        for i in (-1, 0, 1):
            m.add(tube([(s * 2.0, i * 0.9 - 0.2, 1.4), (s * 3.5, i * 1.4 - 0.3, 1.9), (s * 4.1, i * 1.7 - 0.4, 0)], [0.3, 0.26, 0.1], 3, False), "#f0583e", patchy=0)
        big = 1.25 if s > 0 else 0.9
        m.add(tube([(s * 2.0, 1.2, 1.7), (s * 3.3, 2.1, 1.9)], 0.36, 4, False), "#f0583e", patchy=0)
        at = np.array((s * 3.5, 2.8, 2.2))
        for lean, long, r in ((-0.36 * s, 1.75, 0.62), (0.42 * s, 1.35, 0.42)):  # both halves of the claw
            tip = at + np.array((lean * 1.0, long, 0.55)) * big
            m.add(tube([at - (0, 0.6 * big, 0.2), at + np.array((lean * 1.5, long * 0.4, 0.2)) * big, tip], [0.4 * big, r * big, 0.08], 5), "#ff7c58", top="#ffc09a", patchy=0, sharp=85)
        m.add(tube([(s * 0.75, 1.5, 2.2), (s * 0.85, 1.75, 3.3)], 0.17, 3, False), "#f0583e", patchy=0)
        eye(m, (s * 0.85, 1.8, 3.6), (s * 0.12, 1, 0.1), 0.52, 6)
    m.add(tube([(-0.55, 2.1, 1.75), (0, 2.26, 1.55), (0.55, 2.1, 1.75)], 0.08, 3, False), INK, patchy=0)
    m.shaded = 0.3
    m.tris = 200


def Gull(m):
    """18 across its wings, its middle near 0"""
    body = swimmer([(4.7, 0.3, 1.2, 0.5), (4.2, 0.95, 1.85, -0.1), (3.0, 1.15, 1.95, -0.6), (0.8, 1.5, 1.4, -1.35), (-1.8, 1.15, 1.0, -0.9), (-4.0, 0.35, 0.6, 0.1)], 8)
    m.add(body, WHITE, low="#e2e8f0", sharp=85, patchy=0)
    m.add(sheet([(0, -3.2, 0.4), (1.3, -5.4, 0.5), (0, -5.1, 0.4), (-1.3, -5.4, 0.5)], [(0, 1, 2), (0, 2, 3)], 0.15), WHITE, patchy=0)
    m.add(tube([(0, 4.5, 0.85), (0, 5.5, 0.8), (0, 6.0, 0.35)], [0.42, 0.3, 0.05], 4), "#ffb838", patchy=0)
    for s in (-1, 1):
        P = [(s * 0.9, 1.8, 0.9), (s * 4.6, 2.5, 2.5), (s * 7.6, 0.7, 2.2), (s * 9.4, -1.7, 1.3), (s * 6.6, -1.2, 1.9), (s * 3.8, -0.7, 2.2), (s * 0.9, -1.5, 0.8)]
        wing = paint(sheet(P, [(0, 1, 5, 6), (1, 2, 4, 5), (2, 3, 4)], 0.22), "#c6d6ea", top="#e4eefa", patchy=0, sharp=60)
        wing.C[np.abs(wing.V[:, 0]) > 7.2] = linear("#4a5068")
        m.add(wing)
        m.add(ball((s * 0.84, 4.0, 1.25), 0.24, 1), INK, tris=10, patchy=0)
    m.shaded = 0.15
    m.tris = 114


def ReefFish(m):
    """6 long, tall and flat, with pale bands; to be tinted"""
    rows = [(2.75, 0.01, 0.0, -0.03), (1.9, 0.6, 1.0, -0.85), (0.9, 0.8, 1.6, -1.35), (-0.5, 0.66, 1.3, -1.1), (-2.0, 0.16, 0.4, -0.4)]
    for i, pale in enumerate((False, True, False, True)):  # each stretch a ring of its own: clean borders
        ring = swimmer(rows[i : i + 2], 6)
        ring.T = ring.T[:24 // 2]  # without the lids
        m.add(ring, "#ffffff" if pale else "#c9b8b0", low=None, sharp=85, patchy=0)
    m.add(sheet([(0, -1.8, 0), (0, -3.4, 1.35), (0, -2.8, 0), (0, -3.4, -1.35)], [(0, 1, 2), (0, 2, 3)], 0.16), "#ffffff", patchy=0)
    m.add(sheet([(0, 1.2, 1.3), (0, -0.4, 2.4), (0, -1.0, 1.0)], [(0, 1, 2)], 0.16), "#c9b8b0", patchy=0)
    for s in (-1, 1):
        m.add(drum((s * 0.5, 1.75, 0.35), 0.3, 0.2, sides=5, turn=(0, s * 90, 0)), INK, patchy=0)
    m.shaded = 0.0
    m.tris = 120


def Turtle(m):
    """12 long, its middle at 0; a shell of plates"""
    sides = 10
    shell = lathe([(3.6, -1.0), (4.3, -0.35), (3.5, 1.1), (2.0, 2.2), (0, 2.6)], sides=sides).moved(size=(0.92, 1.08, 1))
    shell = paint(shell, "#3fb488", top="#7fe0a8", low="#2c8c74", sharp=30, patchy=0.05)
    ring = np.arange(len(shell.V))
    shell.C[(ring < 2 * sides) & (ring >= sides)] = linear("#ffe6a4")
    shell.C[(ring >= 2 * sides) & (ring < 4 * sides) & (ring % 2 == 0)] *= 0.6
    m.add(shell)
    m.add(swimmer([(7.6, 0.5, 0.9, 0.1), (7.0, 1.15, 1.6, -0.35), (5.6, 1.25, 1.75, -0.4), (3.6, 0.8, 0.8, -0.6)], 7), "#b4e07c", low="#f2f0b0", sharp=85, patchy=0.05)
    for s in (-1, 1):
        eye(m, (s * 0.98, 6.6, 1.0), (s, 0.55, 0.25), 0.4, 5)
        for P in ([(2.8, 2.9, -0.5), (6.2, 3.3, -0.4), (8.0, 0.4, -0.9), (5.4, 1.0, -0.6), (3.2, 1.0, -0.6)], [(2.4, -2.8, -0.6), (4.8, -4.0, -0.8), (4.4, -5.6, -1.0), (1.8, -4.0, -0.7)]):
            flat = [(s * x, y, z) for x, y, z in P]
            faces = [(0, 1, 3, 4), (1, 2, 3)] if len(P) == 5 else [(0, 1, 2, 3)]
            m.add(sheet(flat, faces, 0.4), "#a4d870", top="#d0f090", patchy=0.05)
    m.shaded = 0.25
    m.tris = 150


def Dolphin(m):
    """13 long, its middle at 0, always amused"""
    rows = [(6.9, 0.25, 0.25, -0.25), (5.7, 0.5, 0.45, -0.55), (5.2, 0.95, 1.15, -0.8), (4.0, 1.4, 1.75, -1.2), (1.2, 1.7, 1.95, -1.65), (-2.0, 1.25, 1.5, -1.2), (-4.6, 0.5, 0.7, -0.4), (-6.0, 0.25, 0.3, -0.2)]
    sides = 8
    body = paint(swimmer(rows, sides), "#5aa6dc", top="#7cc4f0", sharp=85, patchy=0.03)
    k = np.arange(len(body.V) - 2) % sides
    body.C[np.r_[(k >= 3) & (k <= 5), False, False]] = linear("#f6fbff")
    m.add(body)
    m.add(sheet([(0, 1.0, 1.7), (0, -0.9, 3.5), (0, -1.0, 1.6)], [(0, 1, 2)], 0.3), "#4a92cc", patchy=0)
    m.add(sheet([(0, -5.4, 0.1), (2.5, -7.4, 0.2), (0, -6.7, 0.1), (-2.5, -7.4, 0.2)], [(0, 1, 2), (0, 2, 3)], 0.3), "#4a92cc", patchy=0)
    for s in (-1, 1):
        m.add(sheet([(s * 1.4, 2.4, -0.6), (s * 3.2, 0.5, -1.7), (s * 1.4, 1.0, -0.9)], [(0, 1, 2)], 0.25), "#4a92cc", patchy=0)
        m.add(ball((s * 1.2, 4.2, 0.65), 0.24, 1), INK, tris=12, patchy=0)
        m.add(tube([(s * 0.28, 6.7, -0.02), (s * 0.62, 5.5, -0.12), (s * 1.3, 4.5, 0.12)], 0.07, 3, False), INK, patchy=0)
    m.shaded = 0.2
    m.tris = 146


def Jelly(m):
    """The bell 5 wide, its middle at 0, five arms that wave; shines, to be tinted"""
    bell = lathe([(1.7, -0.9), (2.5, -0.4), (2.2, 1.1), (0, 2.4)], sides=8)
    m.add(bell, "#ffffff", low="#dcdcf4", sharp=85, patchy=0)
    for i in range(4):
        a = i * math.pi / 2 + 0.3
        x, y = math.cos(a), math.sin(a)
        m.add(tube([(x * 1.4, y * 1.4, 0), (x * 1.0, y * 1.8, -2.0), (x * 1.6, y * 1.2, -5.0 + (i % 2))], [0.45, 0.35, 0.08], 3, False), "#f0ecff", patchy=0)
    m.shaded = 0.0
    m.tris = 140


# ---------------------------------------------------------------- the Old Whale: 92 long without its tail, the middle of the body at 0


SKIN, SKIN_TOP, BELLY, GROOVE = "#4f93d8", "#7dbcf2", "#fff2d8", "#e2c8ae"


def WhaleBody(m):
    rows = [(47, 5.0, 4.5, -5.0), (44.5, 9.5, 9.5, -9.5), (39, 13.2, 13.0, -13.0), (30, 15.6, 15.4, -15.4), (18, 17.2, 17.0, -16.8), (3, 17.0, 17.0, -16.6), (-14, 14.4, 14.8, -13.0), (-31, 9.0, 10.0, -7.2), (-46, 4.4, 5.4, -3.2)]
    sides = 14
    skin = paint(swimmer(rows, sides), SKIN, top=SKIN_TOP, sharp=85, patchy=0.07)
    n = len(skin.V) - 2
    k, row = np.arange(n) % sides, np.arange(n) // sides
    down = np.minimum(np.abs(k - 7), 14 - np.abs(k - 7))  # 0 at the belly's middle
    pale = np.r_[(down <= 3) & (row <= 5) | (down <= 2) & (row <= 7), False, False]
    skin.C[pale] = linear(BELLY)
    skin.C[np.r_[(down <= 3) & (row <= 5) & (row >= 1) & (k % 2 == 1), False, False]] = linear(GROOVE)
    skin.C[-2] = linear(SKIN)
    m.add(skin)
    tree = BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())

    def on(x, y, z, out=0.0):
        """The skin seen from the middle of the head towards (x, y, z)"""
        way = Vector((x, y, z)).normalized()
        p, normal, _, _ = tree.ray_cast(Vector((0, 28, 0)), way)
        return np.array(p) + np.array(normal) * out, np.array(normal)

    for s in (-1, 1):
        at, normal = on(s * 0.86, 0.6, 0.42)
        eye(m, at, normal + np.array((0, 0.35, 0)), 3.3, 7)
        brow = [on(s * 0.72, 0.84, 0.62, 0.2)[0], on(s * 0.8, 0.62, 0.68, 0.5)[0], on(s * 0.95, 0.36, 0.56, 0.2)[0]]
        m.add(tube(brow, [0.3, 0.8, 0.3], 4, False), "#3f7ec4", patchy=0)
        smile = [on(s * x, y, z, 0.35)[0] for x, y, z in ((0.0, 1, -0.02), (0.22, 1, -0.04), (0.42, 0.9, -0.055), (0.66, 0.75, -0.06), (0.9, 0.42, 0.0), (1.0, 0.16, 0.16))]
        m.add(tube(smile, [0.6, 0.65, 0.65, 0.65, 0.6, 0.3], 3, False), INK, patchy=0)
        cheek, normal = on(s * 1.0, 0.16, 0.34, 0.25)
        turn = (math.degrees(math.asin(-normal[2])) - 90, 0, math.degrees(math.atan2(-normal[0], normal[1])))
        m.add(lathe([(2.3, -0.5), (0, 0.25)], cheek, 8, turn), "#ff9db0", patchy=0, sharp=85)
    for x, y, r in ((9.5, 20, 1.5), (-7, 36, 1.3), (-10, -4, 1.5)):  # barnacles
        p, normal, _, _ = tree.ray_cast(Vector((x, y, 40)), Vector((0, 0, -1)))
        turn = (math.degrees(math.asin(-normal[2])) - 90, 0, math.degrees(math.atan2(-normal[0], normal[1])))
        cup = paint(lathe([(r * 1.3, -0.6), (r * 0.7, r * 0.9), (0, r * 0.4)], np.array(p), 6, turn), "#fff4de", patchy=0, sharp=40)
        cup.C[-1] = linear("#a08a80")
        m.add(cup)
    m.add(lathe([(2.0, 16.3), (1.1, 17.4), (0, 16.6)], (0, 19, 0), 6), INK, patchy=0, sharp=80)
    m.add(swimmer([(-19, 0.3, 14.4, 10), (-25, 1.1, 17.4, 9), (-29, 0.3, 17.0, 8)], 4), "#3f7ec4", patchy=0, sharp=80)
    m.shaded = 0.25
    m.reach = 12
    m.tris = 540


def WhaleTail(m):
    """Hangs on the body at 0; reaches 29 back, 50 across"""
    m.add(swimmer([(5, 4.2, 4.9, -2.8), (-6, 3.0, 3.6, -2.0), (-16, 2.2, 1.9, -1.4)], 8), SKIN, top=SKIN_TOP, sharp=85, patchy=0.05)
    half = [(9, -12.5, 0.3), (19, -17, 0.9), (26, -27, 2.0), (17, -25.5, 1.0), (8, -25, 0.4)]
    P = [(0, -10, 0), (0, -21, 0)] + half + [(-x, y, z) for x, y, z in half]
    F = []
    for a in (2, 7):
        F += [(0, a, a + 4, 1), (a, a + 1, a + 3, a + 4), (a + 1, a + 2, a + 3)]
    fluke = paint(sheet(P, [f if min(f[1:3]) < 7 else f[::-1] for f in F], 1.7), "#3f84cc", top="#6cb0ec", low=None, patchy=0.05, sharp=70)
    under = fluke.normals()[:, 2] < -0.3
    fluke.C[under] = mix(fluke.C, linear(BELLY), np.full(len(fluke.V), 0.75))[under]  # pale below: seen when it dives
    m.add(fluke)
    m.shaded = 0.15
    m.tris = 112


def WhaleFin(m):
    """The right flipper to +X, 21 long; the same from below, so that it is the left one too when rolled over"""
    P = [(-2, 4.5, 0), (8, 3.6, 0), (17, -1.5, 0), (21, -7.5, 0), (15, -7.5, 0), (7, -5.5, 0), (-2, -4.5, 0)]
    fin = paint(sheet(P, [(0, 1, 5, 6), (1, 2, 4, 5), (2, 3, 4)], 1.8), "#4488d0", patchy=0.05, sharp=70)
    fin.C[fin.V[:, 0] > 16.2] = linear("#a8d8f8")
    m.add(fin)
    m.shaded = 0.0
    m.tris = 40


def WhaleVillage(m):
    """What the whale carries, as we do: a hut under a shell, a mast with a lantern, three who wave. The back is at 0."""
    ground = lathe([(8.4, -3.4), (7.2, -0.6), (4.5, 0.35), (0, 0.5)], sides=10).moved(size=(0.8, 1.15, 1))
    m.add(rough_(ground, 3, 0.4, 2), MOSS_TOP, top="#a8da62", low="#f0dca8", sharp=80)
    m.add(lathe([(1.9, 0), (1.75, 2.9)], (0, -3, 0), 8), CREAM, low="#d9c29a", sharp=80)
    z, r = 2.6, 2.6
    for k in range(3):
        whorl = lathe([(r, z), (r * 0.55, z + r * 0.6)] if k < 2 else [(r, z), (0, z + r * 1.9)], sides=8)
        m.add(whorl.moved((0, -3, 0)), CREAM if k % 2 else "#ff7a6a", patchy=0, sharp=80)
        z, r = z + r * 0.5, r * 0.68
    m.add(box((0, -1.2, 1.2), (1.1, 0.3, 1.8), 0), WOOD, low=DARK)
    m.add(tube([(0, 3, 0), (0.15, 3, 5), (0, 3, 9.6)], [0.3, 0.24, 0.18], 4), WOOD, low=DARK)
    m.add(sheet([(0, 2.8, 8.4), (0.4, 0.2, 8.0), (0, 2.8, 6.4)], [(0, 1, 2)], 0.15), RED, patchy=0)
    m.glow(lathe([(0, 9.0), (0.75, 9.5), (0.6, 10.4), (0, 10.6)], (0, 3, 0), 6), "#ffd878")
    for x, y, c in ((-3.4, 1.2, GOLD), (3.5, -0.4, TEAL), (-2.9, -5.6, WHITE)):
        z = 0.15
        s = 1 if x > 0 else -1
        m.add(lathe([(0.55, z - 0.3), (0.5, z + 0.7), (0.22, z + 1.6)], (x, y, 0), 5), c, patchy=0, sharp=80)
        m.add(lathe([(0.36, z + 1.4), (0.46, z + 2.15)], (x, y, 0), 5), "#f6cfa4", patchy=0, sharp=85)
        m.add(lathe([(0.95, z + 2.1), (0.4, z + 2.3), (0, z + 2.8)], (x, y, 0), 6), "#ffdc84", patchy=0)
        m.add(tube([(x + s * 0.3, y, z + 1.3), (x + s * 1.1, y + 0.2, z + 2.4)], 0.13, 3, False), c, patchy=0)
    m.shaded = 0.3
    m.reach = 4
    m.tris = 190


def Puff(m):
    """A cloud of spray 1 across, its middle at 0"""
    parts = [ball((0, 0, 0), 0.34, 2)] + [ball((math.cos(i * 1.26) * 0.27, math.sin(i * 1.26) * 0.27, 0.12 * (-1) ** i), 0.23, 2) for i in range(5)] + [ball((0.05, 0, 0.27), 0.22, 2)]
    skin = fused(parts, 0.05, 2)
    skin.V = (skin.V - (skin.V.min(0) + skin.V.max(0)) / 2) / np.ptp(skin.V, axis=0)
    m.add(skin, "#ffffff", low="#d8f0fa", sharp=88, patchy=0)
    m.shaded = 0.0
    m.tris = 44
