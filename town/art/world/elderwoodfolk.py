"""Rootfold, the foresters' village in Elderwood: timber on low stone walls under steep shingle roofs; red deer, jays, leaves."""
# set: WorldElderwoodFolk
from model import *
from world.elderwood import CUT, MOSS, MOSS_LOW, MOSS_TOP, TIMBER, TIMBER_LOW, TIMBER_TOP, mix
from world.nature import leaf

SHINGLES = ("#7a6248", "#6c5846", "#87694a", "#5f5142")
CLAY, CLAY_LOW = "#cdb88f", "#9b8762"
LAMP = "#ffc66b"


def shingles(m, w, d, h, z, seed, rows=4, across=4, over=1.1, eave=1.2, at=(0, 0, 0), turn=0):
    """A steep roof in courses, no two lengths of a course quite alike; the ridge runs along Y and sags a little"""
    rng = np.random.default_rng(seed)
    slope = math.hypot(w / 2, h)
    sag = lambda y: -0.4 * math.cos(y / (d + 2) * math.pi)
    for s in (-1, 1):
        pt = lambda u, y, up: (s * (w / 2 * u / slope + h / slope * up), y, z + h - h * u / slope + w / 2 / slope * up + sag(y) + 0.4 * max(0, u - slope * 0.78))
        for i in range(rows):
            for k in range(across):
                y0, y1 = ((k + e) / across - 0.5 for e in (0, 1))
                y0, y1 = y0 * (d + 2 * over), y1 * (d + 2 * over)
                u0, u1 = i * (slope + eave) / rows - 0.2, (i + 1) * (slope + eave) / rows + rng.uniform(0.05, 0.4)
                V = [pt(u0, y0, 0.1), pt(u0, y1, 0.1), pt(u1, y1, 0.5), pt(u1, y0, 0.5), pt(u1, y1, -0.05), pt(u1, y0, -0.05)]
                T = np.array([(0, 3, 2), (0, 2, 1), (3, 5, 4), (3, 4, 2)])
                c = SHINGLES[rng.integers(4)] if rng.random() > 0.2 else "#506b33"
                m.add(Mesh(V, T if s < 0 else T[:, ::-1]).moved(at, (0, 0, turn)), c, patchy=0, sharp=20)
    ridge = [(0, -d / 2 - over, z + h + 0.5), (0, 0, z + h + 0.1), (0, d / 2 + over, z + h + 0.5)]
    m.add(tube(ridge, 0.4, 4).moved(at, (0, 0, turn)), TIMBER_LOW, patchy=0)
    under = Mesh([(-w / 2 - 0.7, y, z - 0.9) for y in (-d / 2 - over, d / 2 + over)] + [(w / 2 + 0.7, y, z - 0.9) for y in (-d / 2 - over, d / 2 + over)] + [(0, y, z + h - 0.1) for y in (-d / 2 - over, d / 2 + over)], [(0, 5, 1), (0, 4, 5), (2, 3, 5), (2, 5, 4)])
    m.add(under.moved(at, (0, 0, turn)), TIMBER_LOW, patchy=0, sharp=20)
    for s in (-1, 1):
        for e in (-1, 1):  # barge boards that cross at the ridge
            a, b = np.array((-s * 0.8, e * (d / 2 + over), z + h + 1.3)), np.array((s * (w / 2 + 0.9), e * (d / 2 + over), z - 0.9))
            m.add(tube([a, b], 0.3, 3, False).moved(at, (0, 0, turn)), TIMBER_LOW, patchy=0)


def gable(m, w, d, h, z, colour=TIMBER, ends=(-1, 1), at=(0, 0, 0), turn=0):
    """Upright boards under the roof"""
    for s in ends:
        n = 5
        for i in range(n):
            x0, x1 = (i / n - 0.5) * w, ((i + 1) / n - 0.5) * w
            high = lambda x: h * (1 - abs(x) / (w / 2))
            V = [(x0, s * d / 2, z), (x1, s * d / 2, z), (x1, s * d / 2, z + high(x1)), (x0, s * d / 2, z + high(x0))]
            if i == n // 2:
                V.append((0, s * d / 2, z + h))
                T = np.array([(0, 1, 2), (0, 2, 3), (3, 2, 4)])
            else:
                T = np.array([(0, 1, 2), (0, 2, 3)])
            m.add(Mesh(V, T if s < 0 else T[:, ::-1]).moved(at, (0, 0, turn)), (colour, TIMBER_TOP, "#5f4631")[i % 3], patchy=0, sharp=10)


def frame(m, w, d, wall, z, seed=0, boards=False):
    """The low wall of field stones, clay between dark posts"""
    rng = np.random.default_rng(seed)
    m.add(box((0, 0, 0.3), (w + 0.7, d + 0.7, 2.8), 0), ROCK_LOW, top=ROCK)
    round_ = 2 * (w + d)
    n = 12
    for i in range(n):
        a = (i + 0.5) / n * round_
        x, y = (a - w / 2, d / 2) if a < w else (w / 2, d / 2 - (a - w)) if a < w + d else (w / 2 - (a - w - d), -d / 2) if a < 2 * w + d else (-w / 2, -d / 2 + (a - 2 * w - d))
        if abs(x) < 1.4 and y > 0:
            continue
        m.add(rock((x * 1.04, y * 1.04, rng.uniform(0.3, 0.9)), (rng.uniform(1.8, 2.6), rng.uniform(1.8, 2.6), rng.uniform(1.3, 1.9)), i + seed, cuts=8, detail=1), ROCK, tris=14, low=ROCK_LOW, top=ROCK_TOP, moss=MOSS, mossy=0.85, sharp=40)
    m.add(box((0, 0, z + wall / 2), (w - 0.3, d - 0.3, wall), 0), TIMBER if boards else CLAY, low=TIMBER_LOW if boards else CLAY_LOW, patchy=0.1)
    top = z + wall
    for s in (-1, 1):
        for x in (-w / 2, w / 2):
            m.add(box((x, s * d / 2, z + wall / 2), (0.65, 0.65, wall), 0), TIMBER_LOW, patchy=0)
        for x in (-w * 0.2, w * 0.2):
            m.add(box((x, s * d / 2, z + wall / 2), (0.5, 0.4, wall), 0), TIMBER_LOW, patchy=0)
        m.add(box((0, s * (d / 2 + 0.05), top), (w + 0.7, 0.6, 0.6), 0), TIMBER_LOW, patchy=0)
        for y in (-d / 6, d / 6):
            m.add(box((s * w / 2, y, z + wall / 2), (0.4, 0.5, wall), 0), TIMBER_LOW, patchy=0)
    return top


def pane(m, at, turn=0, w=1.1, h=1.3):
    """A lit window with a bar, on a wall that looks along +Y before it is turned"""
    r = rotation(0, 0, turn)
    m.glow(box(at, (w, 0.24, h), 0, (0, 0, turn)), LAMP)
    m.add(box(np.asarray(at, float) + r @ (0, 0.1, 0), (0.16, 0.2, h), 0, (0, 0, turn)), TIMBER_LOW, patchy=0)


def doorway(m, at, turn=0, w=1.9, h=3.2):
    r = rotation(0, 0, turn)
    m.add(box(np.asarray(at, float) + (0, 0, h / 2), (w, 0.36, h), 0, (0, 0, turn)), "#4b3423", patchy=0)
    m.add(box(np.asarray(at, float) + r @ (0, 0.1, h + 0.2), (w + 0.8, 0.5, 0.5), 0, (0, 0, turn)), TIMBER_LOW, patchy=0)
    m.add(box(np.asarray(at, float) + r @ (0, 0.8, -0.5), (w + 0.9, 1.7, 0.9), 0, (0, 0, turn)), ROCK, top=ROCK_TOP)


def stack(m, x, y, z, h, seed=0):
    """A chimney of field stones"""
    for i in range(3):
        q = h / 3
        m.add(box((x, y, z + q * (i + 0.5)), (2.3 - 0.25 * i, 2.3 - 0.25 * i, q * 1.02), 0, (0, 0, (i + seed) % 3 * 7 - 7)), (ROCK, ROCK_LOW, ROCK)[i], top=ROCK_TOP, patchy=0.1)
    m.add(box((x, y, z + h + 0.1), (2.2, 2.2, 0.35), 0), ROCK_LOW, top=ROCK, patchy=0)


def Cabin(m):
    """The plain house, 8 by 11 and 13 high; the gable with the door looks to the front"""
    w, d, h = 8, 11, 6.3
    top = frame(m, w, d, 4.0, 1.6, 1)
    gable(m, w, d - 0.1, h, top)
    shingles(m, w, d, h, top + 0.3, 2)
    doorway(m, (0, d / 2 + 0.05, 1.3))
    pane(m, (0, d / 2 + 0.05, top + h * 0.36))
    pane(m, (w * 0.34, d / 2 + 0.05, 3.9), w=1.0)
    for s in (-1, 1):
        for y in (-3.6, 0, 3.6)[:: 2 if s < 0 else 1]:
            pane(m, (s * (w / 2 - 0.02), y, 4.0), -90 * s)
    stack(m, -w * 0.25, -d * 0.24, top + 1.5, 7)
    m.tris, m.shaded = 606, 0.35


def Longhouse(m):
    """A house with its door in the long side, 14 wide and 12 high; the roof comes down over a porch, firewood under it"""
    w, d, h = 8.6, 14, 6
    top = frame(m, w, d, 3.8, 1.5, 3)
    gable(m, w, d - 0.1, h, top)
    shingles(m, w, d, h, top + 0.3, 5)
    doorway(m, (w / 2 + 0.05, 1.2, 1.2), -90)
    for y in (-4.6, 4.8):
        pane(m, (w / 2 - 0.02, y, 3.8), -90)
    pane(m, (-w / 2 + 0.02, 0, 3.8), 90)
    for s in (-1, 1):
        pane(m, (0, s * (d / 2 + 0.05), top + h * 0.36), 0 if s > 0 else 180)
    for i in range(5):  # firewood
        m.add(drum((w / 2 + 0.5 + 0.0 * i, -2.6 - 0.62 * (i % 3), 0.9 + 0.62 * (i // 3) * 1.2), 0.36, 1.6, sides=5, turn=(0, 90, 0)), TIMBER_TOP, patchy=0.2, sharp=50)
    stack(m, 1.6, -d * 0.2, top + 2.2, 6, 1)
    m.parts[:] = [p.moved((0, 0, 0), (0, 0, 90)) for p in m.parts]
    m.lights[:] = [p.moved((0, 0, 0), (0, 0, 90)) for p in m.lights]
    m.tris, m.shaded = 606, 0.35


def Moothall(m):
    """Where they meet: 13 wide and 24 high, two roofs one over the other, its posts whole trunks; its door looks to the front"""
    w, d = 13, 16
    top = frame(m, w, d, 4.6, 2.0, 5)
    shingles(m, w + 3, d + 1, 6.6, top + 0.2, 7, rows=3, across=4)
    m.add(box((0, 0, top + 5.2), (w * 0.52, d * 0.62, 5.2), 0), TIMBER, low=TIMBER_LOW, patchy=0.1)
    z = top + 7.6
    gable(m, w * 0.52, d * 0.62, 7.4, z)
    shingles(m, w * 0.52, d * 0.62, 7.4, z + 0.2, 9, rows=3, across=3)
    gable(m, w + 2.4, d - 0.1, 5.6, top)
    for s in (-1, 1):
        for y in (-2.4, 2.4):
            pane(m, (s * w * 0.26, y, top + 6.2), -90 * s, 1.3, 1.5)
        m.add(tube([(s * 4.6, d / 2 + 2.4, -0.5), (s * 4.6, d / 2 + 2.2, top + 3.4)], [0.8, 0.6], 6, False), TIMBER, top=TIMBER_TOP, low=TIMBER_LOW)
        pane(m, (s * w * 0.33, d / 2 + 0.05, 4.4), w=1.4, h=1.7)
        for y in (-5, 0, 5):
            pane(m, (s * (w / 2 - 0.02), y, 4.3), -90 * s)
    doorway(m, (0, d / 2 + 0.05, 1.5), 0, 2.8, 4.2)
    pane(m, (0, d * 0.31 + 0.1, z + 2.6), w=1.3, h=1.6)
    stack(m, -w * 0.3, -d * 0.3, top + 2, 8, 2)
    m.tris, m.shaded = 800, 0.35


# ---- small life (looking to the front, feet at 0)


def deer(m, stag, tris):
    """2.0 at the shoulder"""
    fur, back, pale = "#8f5231", "#a8683f", "#d8b48c"
    head, k = np.array((0, 1.95, 2.95)), 1.25 if stag else 1
    neck = [(0, 0.9, 1.8), (0, 1.4, 2.25), (0, 1.75, 2.85)]
    skin = fused([ball((0, 0.55, 1.62), (0.4, 0.62, 0.5)), ball((0, -0.2, 1.6), (0.37, 0.85, 0.42)), ball((0, -0.85, 1.66), (0.38, 0.52, 0.47)), tube(curve(neck, 6), np.linspace(0.36 * k, 0.21 * k, 6), 8), ball(head, (0.19, 0.3, 0.21)), ball(head + (0, 0.38, -0.1), (0.11, 0.26, 0.12))], 0.07)
    body_ = paint(skin, fur, top=back, low="#8a4524", sharp=85, patchy=0.08)
    rump = np.clip((-skin.V[:, 1] - 1.08) * 6, 0, 1)
    body_.C = mix(body_.C, linear(pale), np.clip(rump + np.clip(-skin.normals()[:, 2] - 0.55, 0, 1), 0, 1))
    m.add(body_, tris=tris)
    for s in (-1, 1):
        for y, bend in ((0.72, 0.06), (-0.98, -0.2)):
            m.add(tube([(s * 0.22, y, 1.5), (s * 0.22, y + bend, 0.75), (s * 0.22, y, 0)], [0.22, 0.095, 0.085], 3, False), fur, low="#3a261b", sharp=80)
        ear = [head + (s * 0.12, -0.12, 0.1), head + (s * 0.42, -0.1, 0.36), head + (s * 0.5, -0.24, 0.27), head + (s * 0.28, -0.24, 0.1)]
        m.add(Mesh(ear, [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)]), back, patchy=0)
        if stag:
            beam = np.array([head + (s * 0.1, -0.1, 0.16), head + (s * 0.45, -0.42, 0.75), head + (s * 0.75, -0.32, 1.25), head + (s * 0.6, 0.0, 1.75)])
            m.add(tube(beam, [0.09, 0.075, 0.06, 0.02], 3, False), "#c9ad84", low="#7b6146")
            for i, tip in ((0, (0.2, 0.55, 0.45)), (1, (0.14, 0.5, 0.25)), (2, (0.32, 0.2, 0.35))):
                m.add(tube([beam[i], beam[i] + np.array(tip) * (s, 1, 1)], [0.06, 0.015], 3, False), "#d8c09a")
    m.shaded = 0.25


def Stag(m):
    deer(m, True, 120)
    m.tris = 230


def Hind(m):
    deer(m, False, 120)
    m.tris = 170


def Jay(m):
    """A jay, wings out, 1.6 across; its middle about 0"""
    b = tube([(0, -0.95, 0.02), (0, -0.5, 0), (0, 0.05, 0), (0, 0.42, 0.1), (0, 0.68, 0.1)], [0.1, 0.16, 0.24, 0.17, 0.02], 5)
    m.add(b, "#b98a72", low="#d8bfae", top="#a77860", sharp=85, patchy=0)
    for s in (-1, 1):
        w = [(s * 0.15, 0.25, 0.08), (s * 0.75, 0.3, 0.22), (s * 1.15, -0.15, 0.2), (s * 0.6, -0.3, 0.12), (s * 0.15, -0.3, 0.06)]
        F = [(0, 1, 3), (0, 3, 4), (1, 2, 3)]
        m.add(Mesh(w, F + [f[::-1] for f in F]), "#5f86b4", patchy=0, sharp=10)
        tip = [(s * 1.15, -0.15, 0.21), (s * 0.75, 0.3, 0.23), (s * 1.0, 0.24, 0.24)]
        m.add(Mesh(tip, [(0, 1, 2), (0, 2, 1)]), "#2f2c2a", patchy=0)
    m.tris, m.shaded = 70, 0


def Leaf(m):
    """One falling leaf, 1 long, amber"""
    V = [(0, -0.5, 0), (0.24, -0.05, 0.09), (0, 0.5, 0.02), (-0.24, -0.05, 0.09), (0, -0.05, -0.02)]
    F = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    m.add(Mesh(V, F + [f[::-1] for f in F]), "#d9a441", patchy=0.1, top="#ecc868")
    m.tris, m.shaded = 8, 0

