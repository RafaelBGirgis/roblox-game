"""Puddleby and its people under their umbrellas, the frogs of the choir, and the fen's small life."""
# set: WorldFenFolk
from model import *

CLAY, CLAY_TOP, CLAY_LOW = "#f29a68", "#ffc08e", "#c9693f"
WOOD, WOOD_LOW, PLANK, PLANK_TOP = "#b27a46", "#7d5633", "#e0b476", "#f8d9a2"
CREAM, CREAM_LOW, GOLD, DARK = "#fff3d6", "#e2cf9e", "#ffd257", "#3a3440"
PINK, PINK_LOW, WATER, TEAL = "#ff7f95", "#d9536f", "#7fd4f2", "#2fb0a2"
TAU = 2 * math.pi


def ring(i, n, r, z=0.0, turn=0.0):
    a = i * TAU / n + turn
    return np.array((r * math.cos(a), r * math.sin(a), z))


def panels(R, H, n, at=(0, 0, 0), rings=(0.42, 0.76, 1.0), under=(0.6, 1.0)):
    """The cloth of an umbrella, one mesh for each panel: domed, sagging between its ribs, its rim cut in arches. The rim is at 0"""
    def p(rho, i, half, down=0.0):
        k = 1.0 if half == 1 else 0.0
        a = (i + half / 2) * TAU / n
        r = R * rho * (1 - 0.07 * k * rho**2)
        z = H * (1 - rho**2.1) + R * k * (0.085 * rho**4 - 0.10 * rho * (1 - rho)) - down
        return np.array((r * math.cos(a), r * math.sin(a), z)) + at

    out = []
    for i in range(n):
        V, T = [p(0, i, 0)], []
        for rho in rings:
            V += [p(rho, i, h) for h in (0, 1, 2)]
        T += [(0, 1, 2), (0, 2, 3)]
        for k in range(len(rings) - 1):
            for h in (0, 1):
                a = 1 + k * 3 + h
                T += [(a, a + 3, a + 4), (a, a + 4, a + 1)]
        top = Mesh(V, T)
        V, T = [p(0, i, 0, R * 0.05)], []
        for rho in under:
            V += [p(rho, i, h, R * 0.05 * (1 - rho)) for h in (0, 1, 2)]
        T += [(0, 2, 1), (0, 3, 2)]
        for k in range(len(under) - 1):
            for h in (0, 1):
                a = 1 + k * 3 + h
                T += [(a, a + 4, a + 3), (a, a + 1, a + 4)]
        out.append((top, Mesh(V, T)))
    return out


# ---------------------------------------------------------------- umbrellas


def BrollyCloth(m):
    """Every other panel of an umbrella 12 across, white, to be tinted; the rim is at 0. BrollyCream is the rest of it"""
    for i, (top, low) in enumerate(panels(6, 3.1, 8)):
        if i % 2 == 0:
            m.add(top, "#ffffff", low="#e4e4e4", sharp=70, patchy=0.03)
            m.add(low, "#c4c4c4", sharp=70, patchy=0)
    m.shaded = 0.1
    m.tris = 400


def BrollyCream(m):
    """The cream panels, the knob and the ends of the ribs"""
    for i, (top, low) in enumerate(panels(6, 3.1, 8)):
        if i % 2 == 1:
            m.add(top, CREAM, low="#f0dcae", sharp=70, patchy=0.03)
            m.add(low, "#d6c190", sharp=70, patchy=0)
        m.add(lathe([(0, -0.34), (0.24, 0), (0, 0.24)], ring(i, 8, 6.0, 0), 3), GOLD, patchy=0)
    m.add(lathe([(0.42, 2.95), (0.22, 3.3), (0.36, 3.7), (0, 4.3)], sides=6), GOLD, low="#e0a030", patchy=0)
    m.shaded = 0.1
    m.tris = 400


def GreatUmbrella(m):
    """One umbrella for everybody: 62 across, its rim 50 high, its handle a hook as it should be"""
    for i, (top, low) in enumerate(panels(31, 13, 12, (0, 0, 50), (0.4, 0.74, 1.0), (1.0,))):
        pink = i % 2 == 0
        m.add(top, PINK if pink else CREAM, top="#ff9dab" if pink else "#fffaea", low=PINK_LOW if pink else CREAM_LOW, sharp=70, patchy=0.05)
        m.add(low, PINK_LOW if pink else "#ecd9a8", sharp=70, patchy=0)
        m.add(lathe([(0, -1.6), (0.9, 0), (0, 1.0)], ring(i, 12, 31, 50), 3), GOLD, low="#e0a030", patchy=0)
        if i % 2 == 0:
            m.add(tube([(0, 0, 41), ring(i, 12, 19, 55)], [0.5, 0.3], 3, False), WOOD, low=WOOD_LOW, patchy=0)
    # a hat on the hat, and the tip that carries the pinwheel
    m.add(lathe([(6.4, 61.2), (3.6, 63.4), (1.2, 64.8), (0, 66.8)], sides=8), PINK, top="#ff9dab", low=PINK_LOW, sharp=60)
    m.add(lathe([(1.4, 40), (2.4, 40.4), (1.4, 42.4)], sides=7), GOLD, low="#e0a030")
    mast = curve([(0.4, 0, 62), (0, 0, 44), (-0.5, 0, 24), (0, 0, 9), (0.4, 0, 3.4), (3.4, 0, 0.4), (6.8, 0, 2.6), (7.2, 0, 7.6)], 11)
    m.add(tube(mast, np.interp(np.linspace(0, 1, 11), [0, 0.5, 0.8, 1], [0.9, 1.4, 1.9, 1.8]), 6), WOOD, top="#d59c62", low=WOOD_LOW, patchy=0.1)
    m.add(lathe([(1.9, -1.4), (2.3, -0.8), (2.2, 0.9), (0, 1.7)], (7.2, 0, 7.6), 6), GOLD, low="#e0a030")
    # who looks after it lives halfway up
    m.add(lathe([(1.4, 23.6), (4.2, 24.6), (4.2, 25.2), (1.4, 25.2)], (-0.5, 0, 0), 8), PLANK, top=PLANK_TOP, low=WOOD)
    m.add(lathe([(2.7, 25), (2.9, 29.6), (0, 29.6)], (-0.5, 0, 0), 7), CLAY, top=CLAY_TOP, low=CLAY_LOW)
    for i, (top, low) in enumerate(panels(4.6, 2.2, 6, (-0.5, 0, 29.2), (0.7, 1.0), (1.0,))):
        m.add(top, TEAL if i % 2 else CREAM, sharp=70, patchy=0)
        m.add(low, "#217a78" if i % 2 else CREAM_LOW, patchy=0)
    m.glow(drum((-0.5, 2.75, 27.5), 0.95, 0.3, sides=7, turn=(-90, 0, 0)), GOLD)
    for i in range(4):
        p = ring(i, 4, 17, 0, 0.7)
        m.add(tube([p + (0, 0, 57), p + (0, 0, 46)], 0.14, 3, False), WOOD_LOW, patchy=0)
        m.add(lathe([(2.0, 45.4), (0, 47)], p, 5), WOOD, low=WOOD_LOW, patchy=0)
        m.glow(lathe([(0, 42.2), (1.5, 43.2), (1.4, 45.6)], p, 5), GOLD)
    m.shaded = 0.25
    m.tris = 900


def Drop(m):
    """A fat raindrop, its middle at 0"""
    m.add(lathe([(0, -1.2), (0.85, -0.9), (1.05, -0.2), (0.6, 0.8), (0, 2.1)], sides=5), WATER, top="#d8f5ff", low="#4ab4e4", sharp=85, patchy=0)
    m.shaded = 0
    m.tris = 60


# ---------------------------------------------------------------- houses


def stilts(m, r, z, n=4):
    for i in range(n):
        m.add(tube([ring(i, n, r * 1.14, -1.6, 0.3), ring(i, n, r, z, 0.3)], [0.45, 0.36], 4, False), WOOD, low=WOOD_LOW)


def clay(profile, seed):
    return rough_(lathe(profile, sides=9), 2.4, 0.16, seed)


def door(m, y, z):
    m.add(box((0, y, z + 1.25), (1.9, 0.5, 2.5), 0), TEAL, low="#217a78", patchy=0.04)
    m.add(drum((0, y - 0.25, z + 2.5), 0.95, 0.5, sides=7, turn=(-90, 0, 0)), TEAL, patchy=0.04)
    m.add(ball((0.6, y + 0.3, z + 1.4), 0.17, 0), GOLD, patchy=0)


def porthole(m, a, r, z, wide=0.8):
    o = np.array((math.sin(a), math.cos(a), 0))
    turn = (-90, 0, -math.degrees(a))
    m.add(drum(o * (r - 0.25) + (0, 0, z), wide * 1.35, 0.5, sides=6, turn=turn), CREAM, low=CREAM_LOW, patchy=0)
    m.glow(drum(o * (r - 0.1) + (0, 0, z), wide, 0.5, sides=6, turn=turn), GOLD)


def ladder(m, y, z):
    for s in (-0.75, 0.75):
        m.add(tube([(s, y + 2.2, -0.5), (s, y, z + 0.2)], 0.15, 3, False), WOOD_LOW, patchy=0)
    for i in range(2):
        k = (i + 0.8) / 2.4
        m.add(box((0, y + 2.2 * (1 - k), k * z), (1.6, 0.5, 0.2), 0), PLANK, patchy=0)


def deck(m, r, z, sides=10):
    m.add(lathe([(0, z - 0.6), (r, z - 0.6), (r + 0.1, z), (0, z)], sides=sides), PLANK, top=PLANK_TOP, low=WOOD, sharp=40)


def rail(m, r, z, start, n=4):
    pts = [np.array((math.sin(a) * r, math.cos(a) * r, z + 1.25)) for a in np.linspace(start, TAU - start, n + 1)]
    m.add(tube(pts, 0.13, 3, False), CREAM, patchy=0)
    for p in pts:
        m.add(tube([p - (0, 0, 1.3), p + (0, 0, 0.15)], 0.15, 3, False), WOOD, patchy=0)


def PuddleHouse(m):
    """A round clay house on stilts, its door to +Y. The umbrella for its roof goes on at 8"""
    stilts(m, 4.2, 2.4)
    deck(m, 5.3, 2.6)
    m.add(clay([(0, 2.4), (3.7, 2.5), (4.05, 3.6), (3.9, 5.6), (3.4, 8.3), (0, 8.5)], 1), CLAY, top=CLAY_TOP, low=CLAY_LOW, patchy=0.08, sharp=70)
    door(m, 4.0, 2.6)
    porthole(m, 0.95, 3.95, 5.6)
    porthole(m, -1.5, 3.95, 5.4)
    ladder(m, 5.2, 2.6)
    rail(m, 5.0, 2.6, 0.5)
    m.shaded = 0.4
    m.tris = 330


def PuddleUpper(m):
    """A second floor with a balcony all round for PuddleHouse, at the same foot. The umbrella goes on at 11.5 then"""
    m.add(clay([(3.5, 7.0), (3.5, 9.5), (3.1, 11.9), (0, 12.1)], 3), CLAY, top=CLAY_TOP, low="#ea8c5a", patchy=0.08, sharp=70)
    deck(m, 4.9, 7.2)
    rail(m, 4.6, 7.2, 0.0, 5)
    porthole(m, -0.4, 3.5, 9.4)
    porthole(m, 2.2, 3.5, 9.4)
    m.shaded = 0.3
    m.tris = 380


# ---------------------------------------------------------------- the square and what stands on it


def Square(m):
    """A round of boards 28 across, its top at 0.5"""
    n = 9
    for i in range(n):
        y = -14 + 28 * (i + 0.5) / n
        long = 2 * math.sqrt(14.2**2 - y * y) + (0.5 if i % 2 else -0.4)
        m.add(box((0.2 * (-1) ** i, y, -0.5), (long, 28 / n - 0.14, 2.0 + 0.1 * (i % 3)), 0), PLANK if i % 2 else "#d3a263", top=PLANK_TOP if i % 2 else "#eec68a", low=WOOD, patchy=0.08)
    m.shaded = 0.3
    m.tris = 110


def MillStand(m):
    """The rain mill without its wheel: two trestles, a gutter from the back that tips the rain on the wheel, a tub"""
    for s in (-1, 1):
        for y in (-1.9, 1.9):
            m.add(tube([(s * 2.1, y, -0.6), (s * 1.7, 0, 7.2)], [0.38, 0.3], 4), WOOD, low=WOOD_LOW)
        m.add(tube([(s * 1.4, -7.8, -0.6), (s * 0.7, -7.6, 13)], [0.32, 0.26], 4), WOOD, low=WOOD_LOW)
    m.add(tube([(-2.3, 0, 6.5), (2.3, 0, 6.5)], 0.3, 5), DARK, patchy=0)
    m.add(sheet([(-0.95, -9, 13.9), (0, -9, 12.9), (0.95, -9, 13.9), (-0.95, 0.4, 12.5), (0, 0.4, 11.5), (0.95, 0.4, 12.5)], [(0, 1, 4, 3), (1, 2, 5, 4)], 0.24), PLANK, top=PLANK_TOP, low=WOOD, patchy=0.05)
    m.add(sheet([(-0.5, -8.8, 13.45), (0.5, -8.8, 13.45), (0.5, 0.4, 12.0), (-0.5, 0.4, 12.0), (-0.45, 1.3, 10.9), (0.45, 1.3, 10.9)], [(0, 1, 2, 3), (3, 2, 5, 4)], 0.1), WATER, patchy=0)
    m.shaded = 0.3
    m.tris = 130


def MillWheel(m):
    """Turns about X, its middle at 0: a wheel 9 across with bright boards"""
    m.add(lathe([(3.6, -0.3), (4.0, -0.3), (4.0, 0.3), (3.6, 0.3), (3.6, -0.3)], sides=8, turn=(0, 90, 0)), WOOD, top="#d59c62", low=WOOD_LOW, sharp=30)
    for i in range(2):
        m.add(box((0, 0, 0), (0.4, 0.5, 7.4), 0, (45 + i * 90, 0, 0)), WOOD_LOW, patchy=0)
    for i, c in enumerate((PINK, GOLD, "#a883f0", "#ff9a50", "#62c8f4", "#5ed09a")):
        a = i * TAU / 6
        m.add(box((0, 0, 0), (2.1, 0.3, 1.7), 0).moved((0, math.cos(a) * 3.9, math.sin(a) * 3.9), (math.degrees(a) - 90, 0, 0)), c, patchy=0)
    m.shaded = 0.2
    m.tris = 210


def Barrel(m):
    """A rain barrel full to the brim, 3.4 across and 3.2 tall"""
    b = lathe([(0, -0.6), (1.25, -0.6), (1.65, 1.2), (1.3, 3.1), (1.12, 2.85)], sides=7)
    m.add(b, WOOD, top="#d59c62", low=WOOD_LOW, sharp=40)
    m.add(lathe([(1.12, 2.85), (0, 2.95)], sides=7), WATER, top="#c8f0ff", patchy=0)
    m.add(lathe([(1.55, 0.8), (1.8, 1.2), (1.55, 1.6)], sides=7), GOLD, low="#e0a030", patchy=0)
    m.shaded = 0.3
    m.tris = 150


def PaperBoat(m):
    """Folded from paper, 3 long, floating at 0"""
    m.add(sheet([(0, 1.7, 1.0), (0.75, 0, 0.7), (0, -1.7, 1.0), (0, 0.9, -0.2), (0, -0.9, -0.2)], [(0, 3, 1), (3, 4, 1), (4, 2, 1)], 0.05), CREAM, patchy=0)
    m.add(sheet([(0, 1.7, 1.0), (-0.75, 0, 0.7), (0, -1.7, 1.0), (0, 0.9, -0.2), (0, -0.9, -0.2)], [(0, 1, 3), (3, 1, 4), (4, 1, 2)], 0.05), "#ffffff", patchy=0)
    m.add(lathe([(0.8, 0.3), (0, 2.0)], sides=4).moved(size=(0.55, 1.1, 1)), PINK, patchy=0)
    m.shaded = 0.1
    m.tris = 80


def Garland(m):
    """Five pennants on a line that hangs through, 24 long along X from end to end at 0"""
    z = lambda x: float(np.interp(x, [-12, -4, 4, 12], [0, -2, -2, 0]))
    m.add(tube([(x, 0, z(x)) for x in np.linspace(-12, 12, 4)], 0.09, 3, False), CREAM, patchy=0)
    for i, c in enumerate((GOLD, "#62c8f4", PINK, "#5ed09a", "#a883f0")):
        x = -8 + i * 4
        m.add(sheet([(x - 1, 0, z(x - 1)), (x + 1, 0, z(x + 1)), (x, 0.3, z(x) - 2.6)], [(0, 1, 2)], 0.08), c, patchy=0)
    m.shaded = 0
    m.tris = 90


def RainHat(m):
    """For Head of WorldHomeFolk, whose middle is at 0: a rain hat with a long brim over the neck; white, to be tinted"""
    h = lathe([(0.3, 0.0), (0.62, 0.02), (0.6, 0.1), (0.35, 0.19), (0.3, 0.42), (0, 0.54)], sides=8)
    back = np.clip(-h.V[:, 1] / 0.6, 0, 1) * (np.hypot(h.V[:, 0], h.V[:, 1]) > 0.45)
    h.V[:, 1] -= 0.2 * back
    h.V[:, 2] -= 0.2 * back
    m.add(h, "#ffffff", low="#dcdcdc", sharp=50, patchy=0)
    m.shaded = 0.15
    m.tris = 80


# ---------------------------------------------------------------- frogs, on the pad at 0, 10 across, looking to +Y


def FrogSkin(m):
    """White, to be tinted. FrogFace belongs on it, and the throat is a ball of its own at (0, 3.6, 3.4)"""
    parts = [ball((0, -0.8, 3.7), (4.3, 4.7, 3.8), 3), ball((0, 1.6, 5.7), (4.5, 3.7, 2.7), 3)]
    for s in (-1, 1):
        parts += [
            ball((s * 2.5, 2.0, 8.0), 1.45, 2),
            ball((s * 4.1, -1.7, 2.3), (1.8, 3.4, 2.4), 2),
            ball((s * 5.1, 1.7, 0.5), (1.6, 2.4, 0.6), 2),
            limb([(s * 3.0, 2.4, 3.6), (s * 3.7, 3.5, 2.0), (s * 3.2, 4.3, 0.5)], [1.1, 0.85, 0.75]),
            ball((s * 3.3, 5.0, 0.42), (1.35, 1.3, 0.45), 2),
        ]
    skin = paint(lighter(fused(parts, 0.3, 2), 190), "#e2ecd4", top="#ffffff", low="#fffbe8", sharp=85, patchy=0.05)
    m.add(skin)
    m.shaded = 0.3
    m.tris = 230


def limb(points, radii, sides=8, count=6):
    return tube(curve(points, count), np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii), sides)


def FrogFace(m):
    """Eyes, nostrils and the wide smile"""
    for s in (-1, 1):
        at = np.array((s * 2.65, 2.75, 8.25))
        m.add(ball(at, 1.12, 1), "#ffe04e", top="#fff09a", tris=32, sharp=85, patchy=0)
        m.add(ball(at + (s * 0.25, 0.92, 0.05), (0.62, 0.3, 0.72), 1), "#2e2a34", tris=16, sharp=85, patchy=0)
        m.add(ball(at + (s * 0.02, 1.2, 0.4), 0.17, 0), "#ffffff", tris=8, patchy=0)
        m.add(ball((s * 0.6, 5.1, 6.7), 0.15, 0), "#4a6b48", tris=8, patchy=0)
    pts = []
    for a in np.linspace(-1.15, 1.15, 6):
        z = 4.75 + 1.5 * (a / 1.15) ** 2
        c = math.sqrt(max(0, 1 - ((z - 5.7) / 2.7) ** 2))
        pts.append((4.55 * c * math.sin(a), 1.6 + 3.75 * c * math.cos(a), z))
    m.add(tube(pts, 0.17, 3, False), "#4a6b48", patchy=0)
    m.shaded = 0
    m.tris = 200


def Pad(m):
    """A lily pad 10 across with a cut in it and a turned-up rim, and one flower"""
    n, V, T = 10, [(0, 0, 0.1)], []
    for i in range(n + 1):
        a = math.radians(105) + math.radians(330) * i / n
        for r, z in ((4.0, 0.12), (5.0, 0.5 + 0.12 * math.sin(i * 2.1))):
            V.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(n):
        p = 1 + i * 2
        T += [(0, p, p + 2), (p, p + 1, p + 3), (p, p + 3, p + 2)]
    m.add(Mesh(V, T), "#5ccb72", top="#8fe07c", low="#38a86c", sharp=60, patchy=0.1)
    for k, (r, z, c) in enumerate(((1.0, 0.75, "#ff9fc4"), (0.6, 1.0, "#ffe3ee"))):
        m.add(lathe([(0.1, 0.35), (r, z + 0.2), (r * 0.6, z - 0.1), (0, 0.6)], (3.3, -2.9, 0), 4), c, patchy=0)
    m.shaded = 0
    m.tris = 90


# ---------------------------------------------------------------- small life, looking to +Y


def Heron(m):
    """10 tall from its toes to its crest, wings held open"""
    pale, blue = "#eef6ff", "#7ea6d8"
    m.add(limb([(0, -2.7, 4.4), (0, -1.4, 4.9), (0, 0.6, 5.1), (0, 1.9, 5.7)], [0.25, 1.0, 1.15, 0.5], 6, 6), pale, low="#c3d8ee", sharp=85)
    m.add(limb([(0, 1.6, 5.4), (0, 2.9, 6.3), (0, 2.3, 7.8), (0, 2.6, 9.0), (0, 3.2, 9.3)], [0.62, 0.42, 0.34, 0.36, 0.5], 5, 6), pale, sharp=85)
    m.add(ball((0, 3.1, 9.3), (0.62, 0.95, 0.6), 1), pale, tris=34, sharp=85)
    m.add(lathe([(0.34, 0), (0.2, 1.3), (0, 3.0)], (0, 3.7, 9.2), 5, (-95, 0, 0)), "#ffb042", low="#f08a2a", patchy=0)
    m.add(sheet([(0, 3.6, 9.75), (0.4, 2.6, 9.7), (0, 0.6, 10.0), (-0.4, 2.6, 9.7)], [(0, 1, 2), (0, 2, 3)], 0.14), "#33436a", patchy=0)
    for s in (-1, 1):
        m.add(ball((s * 0.55, 3.5, 9.42), 0.15, 0), "#262230", patchy=0)
        wing = [(s * 0.5, 1.5, 5.6), (s * 0.5, -1.5, 5.4), (s * 3.0, 1.7, 6.9), (s * 3.1, -1.6, 6.5), (s * 5.8, 0.7, 7.1), (s * 5.2, -2.4, 6.5), (s * 6.9, -1.4, 6.7)]
        faces = [(0, 2, 3, 1), (2, 4, 5, 3), (4, 6, 5)]
        w = paint(sheet(wing, faces, 0.16), pale, patchy=0.03)
        tip = (np.abs(w.V[:, 0]) > 4.5) | ((np.abs(w.V[:, 0]) > 2) & (w.V[:, 1] < -1))
        w.C[tip] = linear(blue)
        m.add(w)
        m.add(tube([(s * 0.42, -0.3, 4.4), (s * 0.45, -0.7, 2.2), (s * 0.45, -0.3, 0.12)], 0.13, 3, False), "#ff9f3a", patchy=0)
        m.add(sheet([(s * 0.45, -0.5, 0.1), (s * 0.1, 0.8, 0.05), (s * 0.45, 0.6, 0.05), (s * 0.85, 0.8, 0.05)], [(0, 1, 2), (0, 2, 3)], 0.1), "#ff9f3a", patchy=0)
    m.shaded = 0.15
    m.tris = 270


def Chick(m):
    """A marsh chick, 3.9 tall with the leaf it wears against the rain"""
    down = fused([ball((0, -0.2, 1.45), (1.25, 1.4, 1.15), 2), ball((0, 0.6, 2.75), (0.92, 0.9, 0.88), 2), ball((0, -1.5, 1.95), (0.5, 0.6, 0.4), 2)], 0.16)
    m.add(down, "#ffdc5e", top="#fff0a0", low="#ffc040", sharp=85, tris=76)
    m.add(lathe([(0.34, 0), (0, 0.75)], (0, 1.35, 2.62), 4, (-90, 0, 0)).moved(size=(1, 1, 1)), "#ff8f34", patchy=0)
    for s in (-1, 1):
        m.add(ball((s * 0.45, 1.36, 2.95), 0.16, 0), "#2e2a34", patchy=0)
        m.add(ball((s * 1.15, -0.3, 1.55), (0.3, 0.85, 0.55), 1), "#ffc548", tris=12, sharp=85, patchy=0)
        m.add(sheet([(s * 0.45, -0.1, 0.35), (s * 0.15, 0.9, 0.02), (s * 0.85, 0.9, 0.02)], [(0, 1, 2)], 0.12), "#ff8f34", patchy=0)
    leaf = lathe([(1.25, 3.3), (0.7, 3.62), (0, 3.7)], (0, 0.5, 0), 7)
    leaf.V[:, 2] += 0.1 * np.sin(np.arctan2(leaf.V[:, 1] - 0.5, leaf.V[:, 0]) * 3)
    m.add(leaf, "#5ccb72", top="#8fe07c", low="#38a86c", patchy=0.05)
    m.add(tube([(0, 0.5, 3.6), (0.2, 0.3, 4.05)], 0.07, 3, False), "#38a86c", patchy=0)
    m.shaded = 0.15
    m.tris = 230


def Dragonfly(m):
    """5 long, its middle at 0; white, to be tinted. DragonflyWings belong on it"""
    m.add(limb([(0, 1.6, 0), (0, 0.9, 0.1), (0, 0, 0), (0, -1.6, 0), (0, -3.0, 0.15)], [0.35, 0.5, 0.26, 0.17, 0.2], 5, 6), "#ffffff", low="#d4d4d4", sharp=85, patchy=0)
    for s in (-1, 1):
        m.add(ball((s * 0.36, 1.85, 0.12), 0.42, 1), "#ffffff", top="#ffffff", low="#8a8a8a", tris=14, sharp=85, patchy=0)
    m.shaded = 0
    m.tris = 130


def DragonflyWings(m):
    for s in (-1, 1):
        for y, out, back in ((0.8, 3.3, 0.7), (0.1, 2.9, -1.1)):
            m.add(sheet([(s * 0.2, y, 0.4), (s * out * 0.65, y + back * 0.3 + 0.5, 0.85), (s * out, y + back, 0.95), (s * out * 0.7, y + back - 0.55, 0.8)], [(0, 1, 2), (0, 2, 3)], 0.06), "#e8fbff", top="#ffffff", patchy=0)
    m.shaded = 0
    m.tris = 60
