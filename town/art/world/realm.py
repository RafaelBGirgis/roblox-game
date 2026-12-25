"""The seven little kingdoms: one kit of ring wall, towers, gate, keep, hall and houses; roofs, banners and the odd piece for each of them."""
# set: WorldRealm
from model import *

ROUGH = ["Wall", "WallShort", "Tower", "Gatehouse", "Keep", "Square", "Well"]  # rough stone in the game (Plaster)

STONES = (ROCK, "#c4b494", "#a89878", ROCK_TOP, "#b0a184", "#bfae8c")
JOINT = "#6f6049"
WALL, WALL_LOW = "#efe3c8", "#b7a487"
BEAM, TIMBER, TIMBER_TOP, TIMBER_LOW = "#6b4630", "#94704a", "#bf9a68", "#5d432d"
LAMP, RUNE = "#ffd98a", "#5cc6d6"
SNOW = "#f3f8fc"


# ---- masonry: every stone a pillow of four triangles in front of the dark joint


def masonry(m, place, wide, low, high, course, long, seed=0, keep=None, around=False, moss=0.12, gap=0.13, puff=0.24):
    """place(s, z, out) is the point of the skin at s along it and z up. keep(s, z) says where stones are"""
    rng = np.random.default_rng(seed)
    V, T, C = [], [], []
    rows = max(1, round((high - low) / course))
    tall = (high - low) / rows
    for r in range(rows):
        count = max(1, round(wide / long))
        cuts = np.linspace(0, wide, count + 1)
        cuts[1:-1] += rng.uniform(-0.2, 0.2, count - 1) * long
        if r % 2:
            if around:
                cuts = cuts + long * 0.5
            elif count > 1:
                cuts = np.r_[0, (cuts[:-1] + cuts[1:]) / 2, wide]
        z0, z1 = low + r * tall + gap, low + (r + 1) * tall - gap
        for a, b in zip(cuts, cuts[1:]):
            a, b = a + gap, b - gap
            mid = (a + b) / 2, (z0 + z1) / 2
            if b - a < 0.4 or keep and not keep(*mid):
                continue
            j = rng.uniform(-0.09, 0.09, (4, 2))
            n = len(V)
            lift = rng.uniform(0.05, 0.16)
            V += [place(s + ds, z + dz, 0.06 + lift * 0.4) for (s, z), (ds, dz) in zip(((a, z0), (b, z0), (b, z1), (a, z1)), j)]
            V.append(place(*mid, puff + lift))
            T += [(n, n + 1, n + 4), (n + 1, n + 2, n + 4), (n + 2, n + 3, n + 4), (n + 3, n, n + 4)]
            colour = linear(STONES[rng.integers(len(STONES))]) * rng.uniform(0.92, 1.08) * (0.8 + 0.2 * min(1, max(0, z0) / 4))
            if rng.random() < moss * (2.2 if r in (0, rows - 1) else 0.7):
                colour = colour * 0.7 + linear(MOSS_LOW) * 0.45
            C += [colour * 0.84] * 4 + [colour * 1.06]
    if V:
        m.add(Mesh(V, T, np.clip(C, 0, 1), np.full(len(V), 80.0)))


def flat(at, u, thick=0.0):
    """A plane for masonry: from `at` along u (a turn in degrees about Z); looks to the right hand of u"""
    a = math.radians(u)
    way, out = np.array((math.cos(a), math.sin(a), 0)), np.array((math.sin(a), -math.cos(a), 0))
    return lambda s, z, o: np.asarray(at, float) + way * s + out * (thick + o) + (0, 0, z)


def round_wall(at, r, batter=0.0, tall=1.0):
    """The skin of a round tower; s runs round it"""
    def place(s, z, o):
        a, q = s / r, r + batter * max(0, 1 - z / tall) ** 2 + o
        return np.array((at[0] + q * math.cos(a), at[1] + q * math.sin(a), at[2] + z))
    return place


def cap(m, at, size, turn=0, colour=ROCK, top=ROCK_TOP, mossy=0.9):
    b = box(at, size, 0, (0, 0, turn))
    b = Mesh(b.V, [t for t, n in zip(b.T, np.cross(b.V[b.T[:, 1]] - b.V[b.T[:, 0]], b.V[b.T[:, 2]] - b.V[b.T[:, 0]])) if n[2] > -1e-6])
    m.add(b, colour, top=top, low=ROCK_LOW, moss=MOSS, mossy=mossy, sharp=25)


def stretch(m, long, seed):
    """A stretch of ring wall along X, its outside to the front: the parapet at 14, the wall walk behind it at 11"""
    h = long / 2
    m.add(box((0, 0, 3.6), (long, 3.2, 14.8), 0), JOINT, patchy=0, sharp=25)
    masonry(m, flat((h, 0, 0), 180, 1.6), long, -0.9, 11, 2.9, 5.2, seed)
    masonry(m, flat((-h, 0, 0), 0, 1.6), long, -0.9, 11, 4.0, 7.8, seed + 1)
    cap(m, (0, -0.1, 11.25), (long, 3.9, 0.6), colour=ROCK_LOW, top="#c4b494", mossy=0.99)
    n = max(3, round(long / 5.8))
    for i in range(n):
        x = -h + (i + 0.5) * long / n
        cap(m, (x, 1.45, 12.75), (long / n * 0.62, 1.1, 2.5 + 0.2 * math.sin(i * 2.7)), colour=STONES[i % 3], mossy=0.8 if i % 3 else 2)
    m.shaded, m.reach, m.tris = 0.35, 5, 900


def Wall(m):
    """46 long"""
    stretch(m, 46, 1)


def WallShort(m):
    """18 long, for either side of a gate"""
    stretch(m, 18, 5)


def tower(m, at, r, tall, seed, course=3.1, long=4.7, sides=8, merlons=6):
    m.add(lathe([(0, -4.5), (r + 0.3, -4.5), (r - 0.62, tall * 0.4), (r - 0.62, tall), (0, tall)], at, sides), JOINT, patchy=0, sharp=50)
    masonry(m, round_wall(at, r, 0.7, tall * 0.4), math.tau * r, -0.9, tall - 1.6, course, long, seed, around=True)
    m.add(lathe([(r + 0.1, tall - 1.7), (r + 1.0, tall - 0.6), (r + 1.0, tall + 0.4), (r - 0.4, tall + 0.4), (0, tall + 0.4)], at, sides), ROCK, top="#c4b494", low=ROCK_LOW, sharp=35)
    for i in range(merlons):
        a = math.tau * (i + 0.5) / merlons
        cap(m, (at[0] + (r + 0.4) * math.cos(a), at[1] + (r + 0.4) * math.sin(a), at[2] + tall + 1.4), (1.1, r * 0.62, 2.1), math.degrees(a), colour=STONES[i % 3], mossy=0.85 if i % 2 else 2)


def slit(m, at, turn, h=2.2):
    """A dark slit; the stones reach a little out, so it stands before them"""
    a = math.radians(turn)
    board(m, np.asarray(at, float) + (-0.35 * math.sin(a), 0.35 * math.cos(a), 0), 0.8, h, turn, colour="#3a3028")


def Tower(m):
    """A corner tower, its merlons at 23"""
    tower(m, (0, 0, 0), 4.4, 20, 3)
    for a, z in ((0, 12), (125, 9), (235, 13)):
        w = math.radians(a)
        slit(m, (-4.5 * math.sin(w), 4.5 * math.cos(w), z), a)
    m.shaded, m.reach, m.tris = 0.35, 6, 500


def runestone(m, at, size, seed=4):
    """The old giants' stone, a rune on its front"""
    stone = lighter(rock(at, size, seed, cuts=14, detail=3), 64)
    m.add(stone, "#a99a7e", top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, sharp=55)
    x, y, z = at
    k, y = min(size[0], size[2]) * 0.3, y + size[1] * 0.5
    line = lambda pts: m.glow(tube([(x + a * k, y - 0.12 * (a * a + b * b) + 0.02, z + b * k) for a, b in pts], 0.17, 3, False), RUNE)
    line([(0.75 * math.cos(a), 0.35 + 0.75 * math.sin(a)) for a in np.linspace(-1.0, 4.14, 6)])
    line([(0, 0.35), (0, -1.15)])
    line([(-0.5, -0.8), (0, -0.45), (0.5, -0.8)])


def torch(m, at):
    m.add(tube([np.asarray(at) - (0, 0.9, 1.4), at], 0.18, 3, False), BEAM)
    m.glow(lathe([(0, 0), (0.45, 0.5), (0, 1.5)], at, 4), "#ffbd5c")


def Gatehouse(m):
    """Along X, its outside to the front. The way through is 16.4 wide and 16 high; two towers of 24; 27 from end to end"""
    for s in (-1, 1):
        tower(m, (s * 13.0, 0, 0), 4.4, 21, 8 + s, course=3.4, long=5.6, sides=8, merlons=5)
        slit(m, (s * 13.0, 4.5, 14), 0)
        slit(m, (s * 13.0, 4.5, 8), 0)
        torch(m, (s * 9.4, 4.6, 8.4))
        # a leaf of the gate, folded back against the inside
        m.add(box((s * 8.9, -6.4, 5.6), (0.6, 7.0, 11.6), 0), TIMBER, low=TIMBER_LOW, sharp=25)
        for z in (2.5, 8.6):
            m.add(box((s * 8.55, -6.4, z), (0.2, 7.1, 0.5), 0), "#4b4a4c")
    r, foot, top = 8.2, 7.8, 21
    arch = [(r * math.cos(a), foot + r * math.sin(a)) for a in np.linspace(0, math.pi, 7)]
    V, T = [], []
    for y in (3, -3):
        for x, z in arch:
            V += [(x, y, z), (x, y, top)]
    n = len(arch) * 2
    for i in range(len(arch) - 1):
        a = i * 2
        T += [(a, a + 1, a + 3), (a, a + 3, a + 2), (n + a, n + a + 3, n + a + 1), (n + a, n + a + 2, n + a + 3), (a, a + 2, n + a + 2), (a, n + a + 2, n + a)]
    m.add(Mesh(V, T), JOINT, patchy=0, sharp=30)
    over = lambda s, z: math.hypot(s - r, z - foot) > r + 2.0 and abs(s - r) < r - 1
    masonry(m, flat((r, 0, 0), 180, 3), r * 2, 10.5, top - 0.5, 2.5, 3.6, 11, lambda s, z: over(s, z) and abs(s - r) > 2.6)
    masonry(m, flat((-r, 0, 0), 0, 3), r * 2, 10.5, top - 0.5, 2.5, 3.6, 12, over)
    for side in (1, -1):  # the ring of the arch
        for i in range(7):
            a, b = math.pi * (i + 0.04) / 7, math.pi * (i + 0.96) / 7
            if side > 0 and i == 3:
                continue
            P = [(q * math.cos(t) * side, side * 3.25, foot + q * math.sin(t)) for q, t in ((r - 0.1, a), (r + 1.9, a), (r + 1.9, b), (r - 0.1, b))]
            P.append(np.mean(P, 0) + (0, side * 0.35, 0))
            m.add(Mesh(P, [(1, 0, 4), (2, 1, 4), (3, 2, 4), (0, 3, 4)]), STONES[(i * 2 + 1) % 6], top=ROCK_TOP, sharp=75)
    cap(m, (0, 0, top + 0.2), (17.5, 6.8, 0.8), colour=ROCK, top="#c4b494", mossy=0.99)
    for x in (-6.4, 6.4):
        cap(m, (x, 2.8, top + 1.6), (2.5, 1.1, 2.2), colour=STONES[int(x) % 3], mossy=0.85)
    runestone(m, (0, 3.2, 18.0), (5.6, 3.0, 6.4))
    m.shaded, m.reach, m.tris = 0.35, 5, 1400


def post(m, x, y, z0, z1, r=0.55, point=True, seed=0, sides=5):
    lean = 0.12 * math.sin(seed * 2.4)
    V = [(x + (r * math.cos(a)) + lean * k, y + r * math.sin(a), z) for k, z in ((0, z0), (1, z1)) for a in np.arange(sides) * math.tau / sides + seed]
    V.append((x + lean, y, z1 + (r * 1.9 if point else 0.05)))
    T = [t for i in range(sides) for t in ((i, (i + 1) % sides, (i + 1) % sides + sides), (i, (i + 1) % sides + sides, i + sides), (i + sides, (i + 1) % sides + sides, sides * 2))]
    m.add(Mesh(V, T), ("#94704a", "#87643f", "#a07c54")[seed % 3], top=TIMBER_TOP, low=TIMBER_LOW, moss=None, sharp=50, seed=seed)


def fence_wall(m, long):
    """Pointed trunks 13 high on a low bank of field stones, a rail inside"""
    h, n = long / 2, round(long / 1.92)
    for i in range(n):
        post(m, -h + (i + 0.5) * long / n, 0.12 * math.sin(i * 1.9), 0.4, 11.7 + 0.55 * math.sin(i * 2.3) + 0.3 * math.sin(i * 0.9), 1.02, seed=i, sides=4)
    for y, z in ((0.95, 3.7), (0.95, 9.2), (-0.95, 8.0)):
        m.add(box((0, y, z), (long, 0.4, 0.7), 0), BEAM, top=TIMBER_TOP)
    k = max(2, round(long / 6.6))
    for i in range(k):
        m.add(lighter(rock((-h + (i + 0.5) * long / k, 0.2, 0.4), (long / k * 1.12, 4.4, 3.3 + 0.6 * math.sin(i * 2.1)), i, cuts=9, detail=1), 20), STONES[i % 6], top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, sharp=50)
    m.shaded, m.reach, m.tris = 0.35, 5, 900


def Palisade(m):
    """46 long"""
    fence_wall(m, 46)


def PalisadeShort(m):
    fence_wall(m, 18)


def watch(m, x, y, w, tall):
    """A timber watch tower: four posts, crossed braces, a fenced platform"""
    for a in (-1, 1):
        for b in (-1, 1):
            m.add(box((x + a * w / 2, y + b * w / 2, tall / 2 + 1.0), (0.95, 0.95, tall + 5), 0), TIMBER, low=TIMBER_LOW, top=TIMBER_TOP, sharp=25)
    m.add(box((x, y, tall * 0.37), (w - 0.3, w - 0.3, tall * 0.74 + 1), 0), "#87643f", low=TIMBER_LOW, sharp=25)
    m.add(box((x, y, tall), (w + 2.2, w + 2.2, 0.6), 0), TIMBER, top=TIMBER_TOP, sharp=25)
    tilt = math.degrees(math.atan2(tall * 0.62, w))
    for turn in (0, 90, 180, 270):
        r = rotation(0, 0, turn)
        at = np.array((x, y, 0))
        for s in (-1, 1):
            board(m, at + r @ (0, w / 2 + 0.2 + 0.05 * s, tall * 0.42), math.hypot(tall * 0.62, w), 0.7, turn, s * tilt)
        m.add(box((0, w / 2 + 0.9, tall + 1.5), (w + 2.0, 0.35, 2.0), 0).moved(at, (0, 0, turn)), "#a07c54", top=TIMBER_TOP, sharp=25)


def TimberTower(m):
    """A watch tower, its posts end at 21.5: a roof goes there"""
    watch(m, 0, 0, 6.2, 16)
    m.add(lighter(rock((0, 0, 0.5), (10.5, 10.5, 4.2), 3, detail=2), 60), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.75, sharp=50)
    m.shaded, m.reach, m.tris = 0.35, 6, 420


def TimberGate(m):
    """As Gatehouse, of trunks: the way through is 16.4 wide and 15 high; the giants' stone stands beside it"""
    for s in (-1, 1):
        watch(m, s * 12.4, 0, 6.2, 16)
        torch(m, (s * 9.0, 4.6, 8.4))
        m.add(box((s * 8.7, -6.8, 5.4), (0.6, 7.2, 10.8), 0), "#87643f", low=TIMBER_LOW, sharp=25)
        m.add(box((0, 0, 0), (6.4, 0.7, 0.9), 0, (0, s * 45, 0)).moved((s * 7.2, 3.4, 13.6)), BEAM)
    for y in (3.4, -3.4):
        m.add(box((0, y, 16.2), (24, 1.3, 1.6), 0), TIMBER, top=TIMBER_TOP, low=TIMBER_LOW)
    m.add(box((0, 0, 17.2), (19, 7.4, 0.5), 0), TIMBER, top=TIMBER_TOP)
    m.add(box((0, 3.5, 18.6), (19, 0.4, 2.0), 0), "#a07c54", top=TIMBER_TOP)
    runestone(m, (12.4, 5.2, 4.4), (7.4, 5.0, 12.0), 7)
    m.add(lighter(rock((-12.4, 3.0, 1.0), (9.5, 6.5, 4.4), 9, detail=2), 40), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, sharp=50)
    m.shaded, m.reach, m.tris = 0.35, 6, 900


# ---- roofs. Gables are 10 wide, 12 long along Y and 6 high, their eaves at 0; cones fit a tower; white ones take the area's colour


def gable_roof(kind):
    """Rows of the slope from eave to ridge, for one side"""
    hang = {"tile": 0.9, "thatch": 1.2, "snow": 1.0}[kind]
    line = {"tile": [(5 + hang, -0.9), (2.7, 2.35), (0, 6)], "thatch": [(5 + hang, -1.2), (4.6, 1.5), (2.4, 4.4), (0, 6.3)], "snow": [(5 + hang, -0.9), (2.6, 2.7), (0, 6.2)]}[kind]
    return hang, line


def slope(m, kind, colour, top, low, rows, along, thick, sag, seed, sharp):
    hang, line = gable_roof(kind)
    rng = np.random.default_rng(seed)
    P = [(x, z) for x, z in line] + [(-x, z) for x, z in line[-2::-1]]
    if rows:
        pass
    V, T, n = [], [], len(P)
    for under in (0, 1):
        for j in range(along + 1):
            t = j / along
            y = (t - 0.5) * (12 + 2 * hang)
            for x, z in P:
                edge = 1 if abs(x) > 5 else 0
                V.append((x * (1 - 0.0 * under), y + (0 if 0 < j < along else 0), z - sag * math.sin(math.pi * t) - under * thick * (1 if edge else 1.3) + rng.uniform(-0.12, 0.12) * (kind != "tile") + (0.35 * abs(2 * t - 1) ** 3 if abs(x) < 0.1 else 0)))
    size = (along + 1) * n
    for j in range(along):
        for i in range(n - 1):
            a = j * n + i
            T += [(a, a + 1, a + n + 1), (a, a + n + 1, a + n)]
            if kind != "snow":
                b = a + size
                T += [(b, b + n + 1, b + 1), (b, b + n, b + n + 1)]
        for i, flip in ((0, 1), (n - 1, 0)):
            a = j * n + i
            q = (a, a + n, a + n + size, a + size)
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])] if flip else [(q[2], q[1], q[0]), (q[3], q[2], q[0])]
    for j, flip in ((0, 0), (along, 1)):
        for i in range(n - 1):
            a = j * n + i
            q = (a, a + 1, a + 1 + size, a + size)
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])] if flip else [(q[2], q[1], q[0]), (q[3], q[2], q[0])]
    out = Mesh(V, T)
    # Outward for certain
    N = out.normals()
    if N[n // 2][2] < 0:
        out.T = out.T[:, ::-1]
    m.add(out, colour, top=top, low=low, sharp=sharp, patchy=0.22, seed=seed)


def courses(m, colour, step=1.35):
    """The lower edge of each row of tiles, a thin dark line that catches the light"""
    hang, line = gable_roof("tile")
    long = 12 + 2 * hang
    for s in (-1, 1):
        for (x0, z0), (x1, z1) in zip(line, line[1:]):
            n = round(math.hypot(x1 - x0, z1 - z0) / step)
            for i in range(n):
                t = i / n
                x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
                u = min(1, t + 0.42 / n)
                x2, z2 = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u
                strip = [(s * x, y, z + 0.17 - 0.2 * math.sin(math.pi * (y / long + 0.5))) for y in (-long / 2, 0, long / 2)] + [(s * x2, y, z2 + 0.04 - 0.2 * math.sin(math.pi * (y / long + 0.5))) for y in (-long / 2, 0, long / 2)]
                T = [(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4)]
                m.add(Mesh(strip, T if s > 0 else [t[::-1] for t in T]), colour, patchy=0.2, seed=i, sharp=20)


def gable_ends(m):
    """What shows under the roof of a keep; on a house it is behind the wall"""
    m.add(Mesh([(-4.7, 5.5, -0.3), (4.7, 5.5, -0.3), (0, 5.5, 5.4), (-4.7, -5.5, -0.3), (4.7, -5.5, -0.3), (0, -5.5, 5.4)], [(1, 0, 2), (3, 4, 5)]), "#a08c78", patchy=0.05)


def RoofTile(m):
    slope(m, "tile", "#e9e2da", "#ffffff", "#a89c94", 0, 2, 0.45, 0.2, 1, 40)
    courses(m, "#ffffff")
    gable_ends(m)
    m.add(tube([(0, -6.9, 6.35), (0, 0, 5.98), (0, 6.9, 6.35)], 0.34, 5, False), "#c4b8b0", patchy=0.1)
    m.shaded, m.tris = 0.15, 260


def RoofThatch(m):
    slope(m, "thatch", "#eee3cb", "#ffffff", "#ad9c7e", 0, 5, 1.0, 0.35, 3, 85)
    ridge = tube([(0, y, 6.35 - 0.35 * math.cos(y * 0.23)) for y in np.linspace(-7.2, 7.2, 5)], [0.75, 0.62, 0.6, 0.62, 0.75], 5)
    m.add(ridge, "#c9b896", low="#96866a", sharp=70)
    m.shaded, m.tris = 0.25, 260


def RoofSnow(m):
    """Slate at the eaves, a thick quilt of snow above it"""
    slope(m, "tile", "#5f7186", "#8496a8", "#414f62", 0, 1, 0.5, 0.2, 1, 40)
    P, T = [], []
    gable_ends(m)
    ys = np.linspace(-6.7, 6.7, 7)
    line = [(4.9, 0.0), (4.7, 0.75), (2.4, 3.45), (0, 6.75), (-2.4, 3.45), (-4.7, 0.75), (-4.9, 0.0)]
    for j, y in enumerate(ys):
        for i, (x, z) in enumerate(line):
            low = 0.9 * math.sin(j * 2.1 + (i > 3) * 1.7) if i in (0, 1, 5, 6) else 0
            P.append((x - np.sign(x) * low * 0.62, y, z + low * 0.86 - (0.35 if i in (0, 6) else 0)))
    n = len(line)
    for j in range(len(ys) - 1):
        for i in range(n - 1):
            a = j * n + i
            T += [(a, a + n + 1, a + 1), (a, a + n, a + n + 1)]
    for j, flip in ((0, 0), (len(ys) - 1, 1)):
        for i in (1, 2, 3, 4):
            t = (j * n, j * n + i, j * n + i + 1)
            T.append(t if flip else t[::-1])
    mesh = Mesh(P, T)
    if mesh.normals()[3][2] < 0:
        mesh.T = mesh.T[:, ::-1]
    m.add(mesh, SNOW, low="#c6d8e8", sharp=85, patchy=0.03)
    m.shaded, m.tris = 0.15, 220


def ConeTile(m):
    """For a tower: 6.4 wide from the middle, 11 high, its eave at 0. White"""
    m.add(lathe([(4.6, 0.5), (6.2, -0.5), (6.3, 0.0), (3.6, 4.0), (1.5, 8.2), (0, 11)], sides=10), "#eee6de", top="#ffffff", low="#b3a69d", sharp=44, patchy=0.2)
    for z, r in ((1.75, 5.12), (3.7, 3.84), (6.0, 2.62)):
        m.add(lathe([(r + 0.2, z - 0.32), (r + 0.02, z + 0.2)], sides=10), "#c9bdb4", sharp=60)
    m.add(ball((0, 0, 11), 0.42, 1), "#b59a62", patchy=0, tris=20)
    m.shaded, m.tris = 0.15, 170


def ConeThatch(m):
    cone = lathe([(4.4, 0.2), (6.3, -1.0), (6.7, -0.4), (5.3, 2.4), (3.2, 6.0), (1.1, 9.0), (0, 9.6)], sides=10)
    m.add(rough_(cone, 1.7, 0.3, 2), "#eee3cb", top="#ffffff", low="#a59474", sharp=85, patchy=0.25)
    m.add(lathe([(1.7, 7.7), (2.0, 8.1), (1.3, 8.9)], sides=8), "#b09c78", sharp=60)
    m.add(tube([(0, 0, 9.3), (0.1, 0, 11.2)], 0.2, 4), "#8f7a58")
    m.shaded, m.tris = 0.25, 180


def ConeSnow(m):
    m.add(lathe([(4.6, 0.5), (6.2, -0.5), (6.3, 0.0), (4.6, 2.5)], sides=10), "#5f7186", top="#8496a8", low="#414f62", sharp=44)
    quilt = lathe([(5.1, 1.2), (5.2, 2.0), (3.3, 5.6), (1.4, 10.2), (0, 13)], sides=10)
    a = np.arctan2(quilt.V[:, 1], quilt.V[:, 0])
    down = np.where(quilt.V[:, 2] < 2.5, 0.75 * np.sin(a * 5 + 1), 0)
    quilt.V[:, 2] += down
    quilt.V[:, :2] *= (1 - 0.1 * down)[:, None]
    m.add(quilt, SNOW, low="#c6d8e8", sharp=85, patchy=0.03)
    m.shaded, m.tris = 0.15, 140


# ---- buildings without their roofs: the front with the door is +Y


def board(m, at, w, h, turn=0, tilt=0, colour=BEAM, glow=False):
    """A flat piece on a wall that looks along +Y before it is turned; only its face"""
    face = Mesh([(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)], [(1, 0, 3), (1, 3, 2)]).moved(turn=(0, tilt, 0)).moved(at, (0, 0, turn))
    if glow:
        m.glow(face, colour)
    else:
        m.add(face, colour, patchy=0.08)


def pane(m, at, turn=0, w=1.1, h=1.5, lit=False):
    r = rotation(0, 0, turn)
    board(m, np.asarray(at, float) + r @ (0, 0.12, 0), w + 0.6, h + 0.6, turn, colour="#5b3b27")
    board(m, np.asarray(at, float) + r @ (0, 0.22, 0), w, h, turn, colour=LAMP if lit else "#ffd07a", glow=lit)


def leaf(m, at, turn=0, w=1.8, h=3.1, colour="#7d5a3a"):
    out = Mesh([(x, y, z) for y in (0, 0.25) for x, z in ((-w / 2, 0), (w / 2, 0), (w / 2, h * 0.72), (0, h), (-w / 2, h * 0.72))], [(5, 7, 6), (5, 8, 7), (5, 9, 8), (0, 1, 6), (0, 6, 5), (1, 2, 7), (1, 7, 6), (2, 3, 8), (2, 8, 7), (3, 4, 9), (3, 9, 8), (4, 0, 5), (4, 5, 9)])
    m.add(out.moved(at, (0, 0, turn)), colour, low=BEAM, patchy=0, sharp=30)


def stack(m, x, y, z0, z1, w=1.5):
    m.add(box((x, y, (z0 + z1) / 2), (w, w, z1 - z0), 0), ROCK, top=ROCK_TOP, low=ROCK_LOW, sharp=25)
    m.add(box((x, y, z1), (w + 0.5, w + 0.5, 0.5), 0), ROCK_LOW, top=ROCK, sharp=25)


def shell(m, w, d, h, rise, stone=1.5, colour=WALL):
    """Walls on a stone foot, with the gables that go under a roof `rise` high"""
    body = Mesh([(x, y, z) for y in (-d / 2, d / 2) for x, z in ((-w / 2, -0.6), (w / 2, -0.6), (w / 2, h), (0, h + rise - 0.55), (-w / 2, h))],
                [(5, 7, 6), (5, 8, 7), (5, 9, 8), (0, 1, 2), (0, 2, 3), (0, 3, 4), (1, 6, 7), (1, 7, 2), (0, 9, 5), (0, 4, 9)])
    m.add(body, colour, low=WALL_LOW, sharp=25)
    b = box((0, 0, stone / 2 - 0.5), (w + 0.6, d + 0.6, stone + 1), 0.25)
    m.add(b, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.85, sharp=25)


def frame(m, w, d, h, rise, stone=1.5, bays=2, brace=True):
    """Dark timber on all four walls"""
    for s, turn in ((1, 0), (-1, 180)):
        y = s * (d / 2 + 0.1)
        board(m, (0, y, h), w, 0.5, turn)
        board(m, (0, y, h + rise * 0.42), 0.42, rise * 0.76, turn)
        for x in (-w / 2 + 0.25, w / 2 - 0.25):
            board(m, (x, y, (stone + h) / 2), 0.5, h - stone, turn)
        if brace:
            for q in (-1, 1):
                board(m, (q * w * 0.23, y, h + rise * 0.24), 0.38, rise * 0.6, turn, q * s * 38)
        for i in range(bays + 1):
            board(m, (s * (w / 2 + 0.1), -d / 2 + 0.25 + (d - 0.5) * i / bays, (stone + h) / 2), 0.5, h - stone, -90 * s)


def House(m):
    """8 wide, 10 deep, walls 5 high; its roof is 0.8 x 0.83 x 0.8 of a gable and lies at 5"""
    shell(m, 8, 10, 5, 4.8)
    frame(m, 8, 10, 5, 4.8)
    leaf(m, (-1.7, 5.05, 0.5))
    pane(m, (1.7, 5.05, 3.1))
    pane(m, (0, 5.05, 7.2), w=0.9, h=1.1)
    for y in (-2.4, 2.4):
        pane(m, (4.05, y, 3.1), -90)
        pane(m, (-4.05, y, 3.1), 90)
    stack(m, 1.9, -2.6, 5, 11.4)
    m.shaded, m.reach, m.tris = 0.35, 4, 420


def HouseLong(m):
    """9 wide, 16 deep, walls 6 high, stone below and a jutting loft; the door is in the long side (+X). Roof 0.94 x 1.33 x 0.95 at 6"""
    shell(m, 9, 16, 6, 5.7, stone=3.2)
    frame(m, 9, 16, 6, 5.7, stone=3.2, bays=3)
    leaf(m, (4.75, 0.3, 0.2), -90, w=2.6, h=4.0, colour="#6b5a3c")
    for y in (-5.2, 5.2):
        pane(m, (4.6, y, 4.4), -90, w=1.6, h=1.3)
        pane(m, (-4.6, y, 4.4), 90, w=1.6, h=1.3)
    pane(m, (0, 8.1, 8.2), w=1.0, h=1.3)
    pane(m, (-2.2, 8.1, 4.5))
    pane(m, (2.2, 8.1, 4.5))
    stack(m, -1.6, 4.6, 7, 13.8, 1.7)
    m.shaded, m.reach, m.tris = 0.35, 4, 420


def Hall(m):
    """The great hall, 13 wide and 28 deep, walls 8 high. Roof 1.35 x 2.33 x 1.4 at 8"""
    w, d, h, rise = 13, 28, 8, 8.4
    shell(m, w, d, h, rise, stone=2.4)
    frame(m, w, d, h, rise, stone=2.4, bays=4)
    leaf(m, (0, d / 2 + 0.05, 0.2), w=4.0, h=5.6, colour="#6b4a30")
    m.add(box((0, d / 2 + 1.6, 0.2), (6.4, 3.2, 0.7), 0), ROCK, top=ROCK_TOP, sharp=25)
    for x in (-3.6, 3.6):
        pane(m, (x, d / 2 + 0.05, 4.9), w=1.5, h=2.4, lit=True)
    pane(m, (0, d / 2 + 0.05, 11.2), w=1.6, h=2.0, lit=True)
    for y in (-9.8, -3.3, 3.3, 9.8):
        for s in (-1, 1):
            pane(m, (s * (w / 2 + 0.05), y, 5.2), -90 * s, w=1.5, h=2.4, lit=True)
            m.add(box((0, 0, 0), (0.5, 0.7, 6.0), 0, (0, s * 14, 0)).moved((s * (w / 2 + 0.9), y + 3.2, 3.6)), TIMBER, low=TIMBER_LOW)
    stack(m, 2.6, -8, 10, 18.6, 2.0)
    m.shaded, m.reach, m.tris = 0.35, 6, 700


def Keep(m):
    """The keep, 16 square: its parapet at 27, a round stair tower at a back corner (6.6, -6.6) that ends at 32"""
    w, tall = 16, 24
    m.add(box((0, 0, tall / 2 - 0.8), (w, w, tall + 1.6), 0), JOINT, patchy=0, sharp=25)
    h = w / 2
    for i, turn in enumerate((180, 270, 0, 90)):
        r = rotation(0, 0, turn)
        keep = (lambda s, z: not (abs(s - h) < 2.6 and z < 6.6)) if turn == 180 else None
        masonry(m, flat(r @ (-h, 0, 0) + 0, turn, h), w, -0.8, tall, 3.6, 5.4, 20 + i, keep, moss=0.08)
        front = r @ (0, -h - 0.15, 0)
        for x, z in ((-3.6, 11), (3.6, 11), (0, 18)) if turn != 90 else ((0, 18),):
            at = front + r @ (x, 0, z)
            board(m, at + r @ (0, -0.35, 0), 2.2, 3.6, turn + 180, colour="#5a4d3a")
            board(m, at + r @ (0, -0.45, 0), 1.2, 2.6, turn + 180, colour=LAMP, glow=True)
        for x in (-6.4, 0, 6.4):
            cap(m, r @ (x, -h - 0.3, tall + 2.0), (3.4, 1.2, 2.2), turn, colour=STONES[int(x + 7) % 3], mossy=0.85)
    m.add(box((0, 0, tall + 0.4), (w + 1.8, w + 1.8, 1.0), 0), ROCK, top="#c4b494", low=ROCK_LOW, sharp=25)
    leaf(m, (0, h + 0.1, 0.8), w=3.4, h=5.0, colour="#6b4a30")
    for i in range(2):
        m.add(box((0, h + 1.0 + i * 0.9, 0.9 - i * 0.55), (5.2, 1.0 + 0.2 * i, 1.4), 0), ROCK, top=ROCK_TOP, sharp=25)
    at = (6.6, -6.6, 0)
    m.add(lathe([(3.0, -1), (2.65, 8), (2.65, 30), (4.0, 31), (4.0, 32), (0, 32)], at, 9), JOINT, top=ROCK, patchy=0, sharp=50)
    masonry(m, round_wall(at, 3.2, 0.4, 8), math.tau * 3.2, 0, 30, 3.7, 4.1, 31, lambda s, z: z > 24 or abs((s / 3.2) % math.tau - 5.5) < 1.75, around=True)
    m.shaded, m.reach, m.tris = 0.35, 6, 1000


def ClayHouse(m):
    """Rustgate builds of clay, with a flat roof and a stair to it: 10 wide, 10 deep, 8 high, and an upper room"""
    clay, low, top = "#d8b484", "#a8764e", "#e8cda0"
    for at, size in (((0, 0, 3.4), (10, 10, 8.0)), ((-1.9, -1.6, 9.6), (5.6, 6.2, 5.0))):
        b = box(at, size, 0)
        b.V[:, :2] = at[0:2] + (b.V[:, :2] - at[0:2]) * (1 - 0.05 * (b.V[:, 2:] - at[2]) / size[2])
        m.add(b, clay, low=low, top=top, sharp=30)
        x, y, z = at[0], at[1], at[2] + size[2] / 2 + 0.3  # the rim
        for s in (-1, 1):
            m.add(box((x, y + s * size[1] * 0.45, z), (size[0] * 0.95, 0.7, 0.9), 0), clay, top=top, sharp=25)
            m.add(box((x + s * size[0] * 0.45, y, z), (0.7, size[1] * 0.95, 0.9), 0), clay, top=top, sharp=25)
    for x in (-3.3, 0, 3.3):
        m.add(box((x, 0, 6.3), (0.5, 11.4, 0.5), 0), BEAM)
    leaf(m, (-1.8, 4.9, 0.2), colour="#8a4a34", w=2.0, h=3.4)
    pane(m, (2.2, 4.9, 3.8), w=1.0, h=1.6)
    pane(m, (-2, 1.5, 9.4), w=1.0, h=1.5)
    pane(m, (4.95, -1, 4.0), -90, w=1.0, h=1.6)
    pane(m, (-4.95, 1, 4.0), 90, w=1.0, h=1.6)
    for i in range(4):
        m.add(box((5.6, 4.0 - i * 2.1, (i + 1) * 0.9), (1.8, 2.2, (i + 1) * 1.8), 0), clay, top=top, low=low, sharp=25)
    m.shaded, m.reach, m.tris = 0.35, 4, 460


def Dome(m):
    """A dome of glazed clay for a keep or a tower of radius 8, 10 high, with a gold tip. White"""
    m.add(lathe([(8.4, -0.4), (8.4, 0.5), (7.7, 0.8), (7.5, 3.6), (6.2, 6.4), (3.7, 8.6), (1.0, 9.8), (0, 10.4)], sides=12), "#f0e8dc", top="#ffffff", low="#b8a898", sharp=60, patchy=0.1)
    for i in range(6):
        a = math.tau * (i + 0.5) / 6
        m.add(tube([(q * math.cos(a), q * math.sin(a), z) for q, z in ((7.6, 1), (6.9, 5.2), (3.75, 8.7))], 0.25, 3, False), "#c8b8a4", patchy=0)
    m.add(tube([(0, 0, 10), (0, 0, 13)], [0.3, 0.08], 5), "#d8a840", patchy=0)
    m.shaded, m.tris = 0.15, 400


def Beacon(m):
    """The fire basket on Saltmere's tower, 9 high under a little roof on posts"""
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        m.add(tube([(4.2 * math.cos(a), 4.2 * math.sin(a), 0), (3.6 * math.cos(a), 3.6 * math.sin(a), 7.4)], 0.36, 4, False), "#a99b88", low="#7d7060")
    m.add(lathe([(1.0, 0), (1.3, 1.0), (2.7, 2.4), (2.4, 2.6), (0, 1.6)], sides=8), "#5c5650", top="#857b70", sharp=40)
    m.add(lathe([(3.4, 7.6), (5.4, 6.8), (5.4, 7.3), (2.4, 9.4), (0, 11)], sides=8), "#8fa3a0", top="#b8c8c2", low="#6d807e", sharp=40)
    m.glow(rough_(lathe([(0, 1.8), (1.9, 2.4), (1.5, 3.8), (0.7, 5.2), (0, 6.2)], sides=7), 1.0, 0.4, 1), "#ffb04a")
    m.tris = 200


# ---- the yard


def Square(m):
    """Trodden earth and worn flags: a round of 15 about 0, 0 and the way to the gate, 14 wide and 42 long to the front. 0.35 high"""
    rng = np.random.default_rng(4)
    n = 18
    rim = [(q * math.cos(a), q * math.sin(a)) for a, q in ((math.tau * i / n, 15.6 + 0.9 * math.sin(i * 2.7)) for i in range(n))]
    V = [(0, 0, 0.35)] + [(x, y, 0.35) for x, y in rim] + [(x * 1.07, y * 1.07, -0.7) for x, y in rim]
    T = [t for i in range(n) for t in ((0, 1 + i, 1 + (i + 1) % n), (1 + i, 1 + n + i, 1 + n + (i + 1) % n), (1 + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n))]
    m.add(Mesh(V, T), "#b69c6e", patchy=0.12, sharp=30)
    V, T = [], []
    for k, (y, w, z) in enumerate(((11, 7.0, 0.3), (20, 6.7, 0.33), (30, 7.2, 0.33), (41, 6.6, 0.33), (47, 6.4, -0.5))):
        V += [(-w - 1, y, -0.7), (-w, y, z), (w, y, z), (w + 1, y, -0.7)]
        if k:
            T += [t for i in range(3) for q in [k * 4 - 4 + i] for t in ((q, q + 1, q + 5), (q, q + 5, q + 4))]
    m.add(Mesh(V, T), "#b69c6e", patchy=0.12, sharp=30)
    for i in range(46):  # flags
        if i < 28:
            a, q = i * 2.39996, 2.6 * math.sqrt(i + 0.6)
            x, y = q * math.cos(a), q * math.sin(a)
        else:
            x, y = rng.uniform(-5.4, 5.4), 16 + (i - 28) * 1.45
        s, turn, k = rng.uniform(1.0, 1.5), rng.uniform(0, 6), 5
        P = [(x + s * math.cos(turn + t * math.tau / k), y + s * math.sin(turn + t * math.tau / k), 0.46) for t in range(k)]
        m.add(Mesh(P, [(0, 1, 2), (0, 2, 3), (0, 3, 4)]), STONES[i % 6], patchy=0.1, seed=i)
    m.shaded, m.tris = 0.1, 400


def Well(m):
    """On the square's edge: a stone ring, a windlass under a small roof"""
    masonry(m, round_wall((0, 0, 0), 2.0), math.tau * 2, -0.3, 2.0, 1.15, 2.6, 2, around=True, puff=0.12)
    m.add(lathe([(2.0, -0.3), (2.0, 2.0), (1.5, 2.0), (1.4, 1.0)], sides=9), JOINT, top=ROCK_TOP, patchy=0, sharp=40)
    m.add(lathe([(1.45, 1.2), (0, 1.2)], sides=9), "#4f8fa4", patchy=0)
    for x in (-1.8, 1.8):
        m.add(box((x, 0, 3.4), (0.34, 0.34, 4.4), 0), BEAM)
    m.add(tube([(-1.8, 0, 4.0), (1.8, 0, 4.0)], 0.24, 5, False), TIMBER)
    for s in (-1, 1):
        m.add(sheet([(-2.6, 0, 6.9), (2.6, 0, 6.9), (2.6, s * 1.9, 5.3), (-2.6, s * 1.9, 5.3)], [(0, 1, 2, 3)], 0.25), "#8a6a48", top=TIMBER_TOP, sharp=25)
    m.tris = 160


def Stall(m):
    """A market stall, 7 wide, 4.5 deep: a cloth on poles, a table of goods. The cloth's stripes are white: tint it"""
    for x in (-3.3, 3.3):
        for y, z in ((-2, 5.6), (2, 4.6)):
            m.add(box((x, y, z / 2), (0.28, 0.28, z), 0), "#8d7a68")
    for i in range(6):
        x0, x1 = -3.9 + i * 1.3, -2.6 + i * 1.3
        P = [(x, y, z) for x in (x0, x1) for y, z in ((-2.5, 5.7), (2.8, 4.4), (2.9, 3.7))]
        T = [t for k in range(2) for t in ((k, k + 3, k + 4), (k, k + 4, k + 1))]
        T += [t[::-1] for t in T]
        m.add(Mesh(P, T), "#ffffff" if i % 2 else "#cdbfae", patchy=0.03, sharp=30)
    m.add(box((0, 1.4, 1.9), (6.4, 2.0, 0.3), 0), "#c0a88a", low="#8d7a68")
    m.add(box((0, 1.4, 0.9), (5.8, 1.6, 1.8), 0), "#a08c74", low="#77675a")
    for i in range(5):
        m.add(lathe([(0.6, 0), (0.45, 0.5), (0, 0.7)], (-2.4 + i * 1.2, 1.4, 2.0), 5), ("#e8a23c", "#c9553f", "#9cbf5a")[i % 3], patchy=0, sharp=85)
    m.shaded, m.tris = 0.25, 260


def folk(m, coat, hood, seed=0):
    """A townsman 2.5 tall, in a long coat"""
    m.add(lathe([(0, 0), (0.62, 0), (0.5, 0.9), (0.42, 1.55), (0.2, 1.8), (0, 1.8)], sides=7), coat, low=BEAM, sharp=70, patchy=0.05)
    m.add(ball((0, 0.05, 2.1), (0.33, 0.33, 0.38), 1), "#e2b48c", patchy=0, tris=24, sharp=85)
    m.add(lathe([(0.44, 1.75), (0.42, 2.2), (0.2, 2.55), (0, 2.6)], (0, -0.1, 0), 6), hood, patchy=0, sharp=70)
    for s in (-1, 1):
        m.add(tube([(s * 0.4, 0, 1.6), (s * 0.55, 0.15, 1.1), (s * 0.35, 0.5, 0.95 + 0.25 * seed)], 0.14, 4, False), coat, patchy=0)
    m.shaded, m.tris = 0.25, 120


def TownsMan(m):
    folk(m, "#7d5a42", "#5f6f52", 0)
    m.add(tube([(0.5, 0.55, 0), (0.42, 0.5, 2.9)], 0.06, 3, False), TIMBER)


def TownsWoman(m):
    folk(m, "#8f5048", "#e0d2b8", 1)
    m.add(lathe([(0, 0.7), (0.42, 0.75), (0.5, 1.15), (0, 1.1)], (0, 0.62, 0), 6), "#b98f58", patchy=0)


def Moat(m):
    """A stretch of ditch along X, 46 long and 7 wide, with still water, soft banks and reeds; it lies on the ground"""
    xs = np.r_[-23, np.linspace(-20.5, 20.5, 5), 23]
    across = [(-4.2, -0.8), (-3.2, 0.55), (-2.3, 0.2), (2.3, 0.2), (3.2, 0.6), (4.4, -0.8)]
    rows = ["#7f8a4c", "#8d9455", "#3f8088", "#3f8088", "#8d9455", "#7f8a4c"]
    V, C, T = [], [], []
    for j, x in enumerate(xs):
        for i, (y, z) in enumerate(across):
            V.append((x, y + 0.35 * math.sin(j * 2 + i) * (0 < i < 5), z - 1.6 * (j in (0, 6))))
            C.append(linear(rows[i]))
    n = len(across)
    for j in range(len(xs) - 1):
        for i in range(n - 1):
            a = j * n + i
            T += [(a, a + n, a + n + 1), (a, a + n + 1, a + 1)]
    m.add(Mesh(V, T, np.array(C), np.full(len(V), 30.0)))
    rng = np.random.default_rng(6)
    for i in range(12):
        x, s = rng.uniform(-22, 22), (-1) ** i
        for k in range(3):
            q = x + rng.uniform(-0.8, 0.8)
            tall = rng.uniform(2.2, 4.2)
            P = [(q - 0.2, s * 2.7, 0.3), (q + 0.2, s * 2.7, 0.3), (q + rng.uniform(-0.6, 0.6), s * (2.7 + rng.uniform(-0.3, 0.6)), tall)]
            m.add(Mesh(P, [(0, 1, 2), (2, 1, 0)]), "#8f9c4e", top="#c9bf72", patchy=0.1, seed=i)
    m.shaded, m.tris = 0.1, 200


# ---- banners: a pole of 11 behind it, the cloth from 10 down to 3, the emblem on both sides


def banner(m, cloth, sign, ink):
    m.add(tube([(0, 0, -1), (0, 0, 11)], 0.22, 3, False), "#6b4630")
    m.add(lathe([(0, 10.8), (0.4, 11.3), (0, 12)], sides=4), "#d8a840", patchy=0)
    m.add(tube([(-2.2, 0.2, 10.2), (2.2, 0.2, 10.2)], 0.18, 3, False), "#6b4630")
    P = [(-1.9, 0.3, 10.1), (1.9, 0.3, 10.1), (-1.9, 0.62, 6.5), (1.9, 0.62, 6.5), (-1.9, 0.35, 3.2), (0, 0.4, 4.3), (1.9, 0.35, 3.2)]
    T = [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4), (3, 6, 5)]
    for s in (0, 1):
        m.add(Mesh(np.array(P) + (0, 0.05 * (1 - 2 * s), 0), [t if s else t[::-1] for t in T]), cloth, patchy=0.05, sharp=80)
    for side in (1, -1):
        for shape in sign:
            Q = [(x, 0.62 + side * 0.1 - 0.02 * abs(z), 7.3 + z) for x, z in shape]
            T = [(0, i, i + 1) for i in range(1, len(Q) - 1)]
            piece = Mesh(Q, T)
            if piece.normals()[0][1] * side < 0:
                piece.T = piece.T[:, ::-1]
            m.add(piece, ink, patchy=0)
    m.shaded, m.tris = 0.12, 160


def disc(x, z, r, n=8, a0=0.0, a1=math.tau):
    return [(x + r * math.cos(a), z + r * math.sin(a)) for a in np.linspace(a0, a1, n + 1)[: n + (a1 - a0 < 6)]]


def BannerHarrowmead(m):
    """An ear of wheat"""
    grain = lambda x, z, s: [(x, z), (x + s * 0.75, z + 0.35), (x + s * 0.85, z + 1.0), (x + s * 0.2, z + 0.6)]
    banner(m, "#b23a30", [[(-0.09, -2), (0.09, -2), (0.09, 1.2), (-0.09, 1.2)], [(0, 0.9), (0.32, 1.4), (0, 2.1), (-0.32, 1.4)]] + [grain(0, z, s) for z in (-0.9, 0, 0.8) for s in (-1, 1)], "#f2c758")


def BannerSallowmere(m):
    """A drop over still water"""
    banner(m, "#2f7f80", [[(0, 2.0), (-0.95, 0.3), (-0.7, -0.45), (0, -0.75), (0.7, -0.45), (0.95, 0.3)], [(-1.4, -1.1), (1.4, -1.1), (1.4, -1.4), (-1.4, -1.4)], [(-0.9, -1.8), (0.9, -1.8), (0.9, -2.1), (-0.9, -2.1)]], "#e6f0dc")


def BannerHoarhold(m):
    """A white peak under a star"""
    star = [(0, 2.2), (0.18, 1.6), (0.7, 1.4), (0.18, 1.2), (0, 0.6), (-0.18, 1.2), (-0.7, 1.4), (-0.18, 1.6)]
    banner(m, "#35528c", [star, [(-1.5, -1.6), (0, 0.4), (1.5, -1.6)]], "#f0f6ff")


def BannerLarkmoor(m):
    """A lark going up"""
    banner(m, "#d8a83a", [[(-1.6, 1.3), (-0.1, 0.1), (0.1, -0.6)], [(1.6, 1.3), (0.1, -0.6), (0.1, 0.1)], [(0, 0.9), (0.35, 0.3), (0, -1.5), (-0.35, 0.3)], [(0, -1.1), (0.5, -2.0), (-0.5, -2.0)]], "#55422c")


def BannerThornhallow(m):
    """A tree"""
    banner(m, "#2f5a3a", [[(-0.16, -2), (0.16, -2), (0.16, 0), (-0.16, 0)], [(-1.4, -0.7), (1.4, -0.7), (0, 0.8)], [(-1.05, 0.3), (1.05, 0.3), (0, 2.1)]], "#e0a448")


def BannerRustgate(m):
    """The sun behind the red steps"""
    banner(m, "#a8492c", [disc(0, 0, 0.95, 6, 0, math.pi)] + [[(q0 * math.cos(a - 0.12), q0 * math.sin(a - 0.12)), (q0 * math.cos(a + 0.12), q0 * math.sin(a + 0.12)), (1.75 * math.cos(a), 1.75 * math.sin(a))] for q0 in (1.15,) for a in np.linspace(0.3, math.pi - 0.3, 5)] + [[(-w, z), (w, z), (w, z - 0.45), (-w, z - 0.45)] for w, z in ((0.8, -0.25), (1.2, -0.85), (1.55, -1.45))], "#f6e2b4")


def BannerSaltmere(m):
    """A fish over a wave"""
    banner(m, "#eadfc6", [[(-1.3, 0.5), (-0.4, 1.1), (0.5, 0.8), (0.9, 0.5), (0.5, 0.2), (-0.4, -0.1)], [(0.7, 0.5), (1.5, 1.15), (1.5, -0.15)]] + [[(x, -1.2), (x + 0.45, -0.75), (x + 0.9, -1.2), (x + 0.45, -1.45)] for x in (-1.35, -0.45, 0.45)], "#2f7f96")
