"""Emberfoot at the Ember's feet: houses of clay on a foot of red field stone, stairs between the terraces, bricks that dry, what
its people wear, and the goats and the hawk of the Red Steps."""
# set: WorldRedStepsFolk
from model import *
from model import _noise

ROUGH = "ClayLow ClayTwo ClayDome ClayTower Stairs".split()  # rough stone in the game (Plaster), the rest is smooth

CREAM, CREAM_TOP, CREAM_LOW = "#ecd9b4", "#faecd0", "#c49a70"
STONE, STONE_TOP, STONE_LOW = "#a9543c", "#d98a58", "#7a3b2c"
SHADOW, WARM, WOOD = "#3a2620", "#ffc061", "#7a5233"
GOAT = ("#e9dcc4", "#6e4a33")


# ---- houses: front +Y, their floor 1.6 over the ground; the stone under them reaches 12 down for a slope


def opening(m, at, wide, high, turn=0, lit=False):
    """A door or window with a round top in a wall that looks to +Y before it is turned"""
    w = wide / 2
    pts = [(-w, 0, 0), (w, 0, 0), (w, 0, high * 0.7), (w * 0.6, 0, high * 0.94), (0, 0, high), (-w * 0.6, 0, high * 0.94), (-w, 0, high * 0.7)]
    hole = Mesh([(x, 0.14, z) for x, _, z in pts], [(0, i + 1, i) for i in range(1, 6)])
    hole = hole.moved(at, (0, 0, turn))
    if lit:
        m.glow(hole, WARM)
    else:
        m.add(hole, SHADOW, patchy=0)


def _wall(at, size, side, off, up):
    (x, y, z), (w, d, h) = at, size
    lean = 1 - 0.05 * up / h
    return {"f": ((x + off, y + d / 2 * lean, z + up), 0), "r": ((x + w / 2 * lean, y + off, z + up), -90), "l": ((x - w / 2 * lean, y + off, z + up), 90)}[side]


def room(m, at, size, seed, dome=False, doors=(), windows=(), beams=3):
    """One clay room: `at` the middle of its floor; walls lean in a little, a parapet round the flat roof"""
    (x, y, z), (w, d, h) = at, size
    b = box((0, 0, h / 2), (w, d, h), 0.5)
    b.V[:, :2] *= (1 - 0.05 * b.V[:, 2] / h)[:, None]
    m.add(b.moved(at), CREAM, top=CREAM_TOP, low=CREAM_LOW, sharp=50, seed=seed, patchy=0.1)
    if dome:
        r = min(w, d) * 0.43
        m.add(lathe([(r, 0), (r * 0.97, r * 0.35), (r * 0.74, r * 0.74), (r * 0.36, r * 0.97), (0, r * 1.04)], (x, y, z + h - 0.1), 10), CREAM, top=CREAM_TOP, low="#d9b98c", sharp=80)
    else:
        m.add(Mesh([(x + a * w * 0.45, y + b_ * d * 0.45, z + h + 0.12) for a, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2), (0, 2, 3)]), "#b98f66", patchy=0)
        for s in (-1, 1):
            m.add(box((x, y + s * (d * 0.45), z + h + 0.35), (w * 0.95, 0.8, 1.0), 0), CREAM, top=CREAM_TOP)
            m.add(box((x + s * (w * 0.45), y, z + h + 0.35), (0.8, d * 0.95, 1.0), 0), CREAM, top=CREAM_TOP)
        for i in range(beams):
            m.add(box((x + ((i + 0.5) / beams - 0.5) * w * 0.86, y + d * 0.47, z + h - 1.0), (0.42, 1.5, 0.42), 0), "#63432b", patchy=0)
    for side, off, wide, high in doors:
        p, t = _wall(at, size, side, off, 0)
        opening(m, p, wide, high, t)
    for side, off, up, lit in windows:
        p, t = _wall(at, size, side, off, up)
        opening(m, p, 1.15, 1.6, t, lit)


def footing(m, w, d, deep=12):
    """Red field stones under a house, deep enough for a slope"""
    rng = np.random.default_rng(int(w * 10 + d))
    b = box((0, 0, 1.6 - deep / 2), (w, d, deep), 0.5)
    b.V[:, :2] *= (1 + 0.012 * (1.6 - b.V[:, 2]))[:, None]
    m.add(b, STONE, top=STONE_TOP, low=STONE_LOW, sharp=40, patchy=0.2)
    for i in range(9):  # some stand out of it, and a step before the door
        s = i % 3
        long, turn = ((w, 0), (d, -90), (d, 90))[s]
        q, z = rng.uniform(-0.42, 0.42) * long, 0.3 - (i // 3) * 2.6 - rng.uniform(0, 1)
        p = np.array((q, (d if s == 0 else w) / 2, 0)) @ rotation(0, 0, turn).T
        m.add(box((p[0], p[1], z), (rng.uniform(2.4, 3.6), 1.2, 1.9), 0, (0, 0, turn + rng.uniform(-4, 4))), ("#b9563a", "#c8693f", "#8f3f2c")[i % 3], top=STONE_TOP)


def ladder(m, foot, top, wide=1.8):
    foot, top = np.array(foot, float), np.array(top, float)
    long = np.linalg.norm(top - foot)
    lean = math.degrees(math.atan2(foot[1] - top[1], top[2] - foot[2]))
    for s in (-1, 1):
        m.add(box((foot + top) / 2 + (s * wide / 2, 0, 0), (0.36, 0.3, long), 0, (lean, 0, 0)), WOOD, patchy=0)
    for t in np.linspace(0.14, 0.9, 5):
        m.add(box(foot + (top - foot) * t, (wide, 0.24, 0.26), 0), "#8f6740", patchy=0)


def ClayLow(m):
    """One room, 11 x 9 and 9 high, with a ladder to its roof"""
    footing(m, 11.8, 9.8)
    room(m, (0, 0, 1.6), (11, 9, 7), 1, doors=[("f", -2, 2.0, 3.2)], windows=[("f", 2.4, 3, True), ("r", 0, 3.4, False), ("l", 1, 3.4, True)])
    ladder(m, (4.4, 6.6, 0), (4.4, 4.2, 10.4))
    m.tris = 440


def ClayTwo(m):
    """Two rooms, the upper set back, 14 high"""
    footing(m, 13.8, 11.8)
    room(m, (0, 0, 1.6), (13, 11, 6.6), 2, doors=[("f", 2.4, 2.0, 3.2)], windows=[("f", -3.4, 3, True), ("r", 1, 3.2, True), ("l", 0, 3.2, False)])
    room(m, (-2.2, -1.8, 8.2), (8, 7, 5.6), 3, beams=2, doors=[("f", 1.4, 1.8, 3.0)], windows=[("f", -2, 2.4, True), ("r", 0, 2.6, False), ("l", 0, 2.6, True)])
    ladder(m, (5.2, 8.0, 0), (5.2, 5.2, 9.8))
    m.tris = 590


def ClayDome(m):
    """A room under a dome with a low one beside it, 13 high"""
    footing(m, 15.4, 10.8)
    room(m, (-2.2, 0, 1.6), (9.8, 9.8, 7), 4, dome=True, doors=[("f", 0, 2.0, 3.3)], windows=[("l", 0, 3.6, True), ("f", 3.1, 3.6, True), ("r", 2.6, 4.6, False)])
    room(m, (5, -0.6, 1.6), (5.4, 8, 5), 5, beams=2, windows=[("f", 0, 2.2, False), ("r", 0, 2.4, True)])
    m.tris = 420


def ClayTower(m):
    """Three rooms on each other, 21 high: the store house, that has a dome and a rune over its door"""
    footing(m, 11.2, 11.2)
    room(m, (0, 0, 1.6), (10.4, 10.4, 7), 6, doors=[("f", 0, 2.4, 3.6)], windows=[("r", 0, 3.8, False), ("l", 0, 3.8, False)])
    room(m, (-0.6, -0.8, 8.6), (8, 8, 5.4), 7, beams=2, windows=[("f", 1.6, 2.2, True), ("r", 0.6, 2.4, True), ("l", 0, 2.4, True)])
    room(m, (-1.2, -1.2, 14), (5.4, 5.4, 4.2), 8, dome=True, windows=[("f", 0, 1.4, True), ("r", 0, 1.4, False)])
    m.tris = 560


def Stairs(m):
    """Red stone steps from one terrace to the next: 16 up and 12 forward (+Y), 5 wide"""
    for i in range(8):
        m.add(box((0.15 * math.sin(i * 2.1), (i + 0.5) * 1.5, (i + 1) * 2 - 3), (5 + 0.4 * math.sin(i * 1.7), 1.8, 6), 0), ("#b9563a", "#c8693f", "#bd5c3b")[i % 3], top="#e0a070")


def Bricks(m):
    """Fresh bricks set up to dry, 8 long, in two courses with air between"""
    for row in range(2):
        for i in range(5):
            m.add(box((-3.2 + i * 1.6 + row * 0.3, 0, 0.5 + row * 0.95), (0.95, 2.4 - row * 0.3, 0.9), 0, (0, 0, (i * 5) % 7 - 3)), "#c47a50", top="#dc9a6c", low="#94523a")


def HeadScarf(m):
    """White, to be tinted; for the Head of WorldHomeFolk, whose middle is at 0"""
    m.add(ball((0, -0.05, 0.12), (0.4, 0.37, 0.32), 1), "#ffffff", low="#dcd6cc", sharp=80, tris=50)
    m.add(sheet([(0.1, -0.34, 0.15), (0.34, -0.3, 0.05), (0.36, -0.55, -0.55), (0.12, -0.5, -0.45)], [(0, 1, 2, 3)], 0.06), "#ffffff")
    m.shaded = 0.2
    m.tris = 60


# ---- small life (looking to +Y)


def goat(m, head_down=False):
    """3.2 at the shoulder: beard, swept horns, short tail"""
    coat, dark = GOAT
    body = [ball((0, -1.0, 2.75), (0.82, 1.25, 0.88), 2), ball((0, 0.55, 2.85), (0.78, 1.1, 0.92), 2), ball((0, 1.2, 3.1), (0.55, 0.7, 0.75), 2)]
    nose = np.array((0, 3.1, 1.5) if head_down else (0, 2.75, 4.35))
    back = np.array((0, 2.3, 2.3) if head_down else (0, 2.0, 4.75))
    body += [tube(curve([(0, 1.1, 3.1), (0, 1.8, 2.9) if head_down else (0, 1.6, 3.9), back], 5), [0.55, 0.46, 0.4, 0.36, 0.34], 8), ball(back, (0.4, 0.5, 0.42), 2), tube([back, nose], [0.4, 0.24], 8), ball(nose, 0.25, 1)]
    p = paint(fused(body, 0.17, 2), coat, top=coat, low=dark, sharp=80, patchy=0.1)
    patch = np.clip(_noise(p.V, 1.2, 4) * 6 + 0.2, 0, 1)[:, None]
    p.C = p.C + (linear(dark) - p.C) * patch * 0.8
    m.add(p, tris=130)
    for x in (-0.45, 0.45):
        for y, bend in ((-1.6, -0.25), (1.0, 0.12)):
            m.add(tube([(x, y, 2.6), (x * 1.05, y + bend, 1.35), (x, y - 0.05, -0.05)], [0.36, 0.2, 0.17], 4, False), coat, low="#3b2c27")
    way = (nose - back) / np.linalg.norm(nose - back)
    up = np.array((0, -way[2], way[1]))
    up = up if up[2] > 0 else -up
    for s in (-1, 1):
        r0 = back + up * 0.3 + (s * 0.17, 0, 0)
        m.add(tube([r0, r0 + up * 0.85 - way * 0.35 + (s * 0.14, 0, 0), r0 + up * 0.9 - way * 1.1 + (s * 0.38, 0, 0), r0 + up * 0.5 - way * 1.6 + (s * 0.55, 0, 0)], [0.18, 0.15, 0.1, 0.03], 3, False), "#8b7a62", low="#5d4e40")
    m.add(tube([nose - up * 0.15 - way * 0.15, nose - up * 0.95 - way * 0.2], [0.17, 0.02], 3, False), coat)
    m.add(tube([(0, -2.1, 3.2), (0, -2.55, 3.65)], [0.2, 0.05], 3, False), dark)
    m.tris, m.shaded = 245, 0.3


def Goat(m):
    goat(m)


def GoatGrazing(m):
    goat(m, True)


def Hawk(m):
    """A hawk on the warm wind, 7 from tip to tip, its middle at 0"""
    m.add(lathe([(0, -1.5), (0.34, -0.7), (0.42, 0.2), (0.26, 0.9), (0, 1.3)], sides=6, turn=(-90, 0, 0)), "#8a5c3e", top="#6e4630", low="#d9b48a", sharp=80)
    for s in (-1, 1):
        w = [(0.2 * s, 0.6, 0.1), (1.7 * s, 0.95, 0.35), (3.5 * s, 0.1, 0.6), (2.9 * s, -0.5, 0.5), (1.6 * s, -0.55, 0.3), (0.2 * s, -0.7, 0.1)]
        m.add(Mesh(w, [t for a, b in ((1, 2), (2, 3), (3, 4), (4, 5)) for t in ((0, a, b), (0, b, a))]), "#94643f", low="#6e4630", patchy=0)
    m.add(Mesh([(0, -1.0, 0), (-0.7, -2.3, 0.05), (0.7, -2.3, 0.05)], [(0, 1, 2), (0, 2, 1)]), "#a4552f", patchy=0)
    m.shaded = 0.1
