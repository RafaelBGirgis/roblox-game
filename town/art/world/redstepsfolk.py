"""Cinderstep and its people: clay houses with painted doors, the Fifth Step, sun hats, lizards and sunkites, steam pipes."""
# set: WorldRedStepsFolk
from model import *

ROUGH = "ClayHouse ClayTall FifthStep StepBegun Square".split()  # rough stone in the game (Plaster), the rest is smooth

CLAY, CLAY_LOW, CLAY_TOP = "#f8a066", "#dc7646", "#ffcd96"
CREAM, TEAL, OCHRE, RUST, SOOT = "#fff0d2", "#2fb3ae", "#ffc648", "#ee5a48", "#4a3038"
EMBER, WARM = "#ff7030", "#ffc668"
WOOD, DARK, WHITE = "#9a683e", "#63432b", "#fffaf0"
CLOTHES = (RUST, TEAL, OCHRE)


def limb(points, radii, sides=6, count=6):
    return tube(curve(points, count), np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii), sides)


def arch(at, wide, high, thick, turn=0):
    """A door or window with a round top; at: the middle of its foot"""
    r = wide / 2
    pts = [(-r, 0, 0), (r, 0, 0)] + [(r * math.cos(a), 0, high - r + r * math.sin(a)) for a in np.linspace(0, math.pi, 5)]
    return sheet(pts, [tuple(range(len(pts)))], thick).moved(at, (0, 0, turn))


def awning(m, odd, colour):
    """Strips of cloth over the door; the house has the cream ones, ClayTrim the ones between"""
    for i in range(odd, 5, 2):
        x = -2.0 + i * 0.8
        z = 0.1 * math.sin(i * 2)
        strip = sheet([(x, 2.7, 4.15), (x + 0.8, 2.7, 4.15), (x + 0.8, 4.2, 3.75 + z), (x, 4.2, 3.75 + z), (x + 0.8, 5.0, 3.25 + z), (x + 0.4, 5.05, 2.85 + z), (x, 5.0, 3.25 + z)], [(0, 1, 2, 3), (3, 2, 4, 5, 6)], 0.1)
        m.add(strip, colour, patchy=0.03, sharp=30)


def ground_floor(m, profile, seed, sides=11):
    """The step it stands on, the clay body, the porch round the door and the cream half of the awning"""
    step = rough_(lathe([(0, -1.6), (4.9, -1.6), (4.8, 0.3), (4.45, 0.65), (0, 0.65)], sides=10), 2.2, 0.35, seed)
    m.add(step, "#f6b478", top="#ffdca8", low="#cf6e48", sharp=35)
    wall = paint(rough_(lathe(profile, sides=sides), 3, 0.14, seed), CLAY, top=CLAY_TOP, low=CLAY_LOW, sharp=80)
    m.add(wall)
    m.add(arch((0, 3.05, 0.6), 2.3, 3.0, 0.75), CREAM, low="#e8c89c", sharp=40)
    for x in (-1.95, 1.95):
        m.add(tube([(x, 4.75, 0.2), (x * 1.02, 4.8, 3.3)], 0.1, 4, False), WOOD)
    awning(m, 0, WHITE)


def ClayHouse(m):
    """7 wide, 7 tall, a beehive with a chimney pot; its door is ClayTrim"""
    ground_floor(m, [(0, 0.4), (3.3, 0.4), (3.42, 1.8), (3.15, 3.4), (2.45, 4.8), (1.4, 5.7), (0.62, 6.1), (0.85, 6.8), (0.8, 7.2), (0, 6.9)], 1)
    for a in (125, 180, 235):
        x, y = math.cos(math.radians(a + 90)), math.sin(math.radians(a + 90))
        m.add(tube([(x * 2.3, y * 2.3, 4.2), (x * 3.5, y * 3.5, 4.3)], 0.16, 4), WOOD, low=DARK)
    m.glow(lathe([(0, 6.95), (0.5, 7.12), (0.28, 7.6), (0, 7.95)], sides=5), EMBER)
    m.tris = 215


def ClayTall(m):
    """The same with a roof to sit on, a room on top and steps up the side"""
    ground_floor(m, [(0, 0.4), (3.35, 0.4), (3.42, 1.8), (3.25, 4.7), (2.85, 4.75), (2.8, 4.3), (0, 4.3)], 2)
    top = lathe([(0, 4.0), (2.05, 4.0), (1.95, 6.3), (2.15, 6.35), (1.6, 7.6), (0.5, 8.45), (0.6, 9.15), (0, 9.1)], (-0.7, -0.7, 0), 9)
    top = paint(rough_(top, 2, 0.1, 4), CREAM, top="#fffaf0", low="#efb27c", sharp=50)
    top.C[top.V[:, 2] > 6.33 + 0.02] = linear(TEAL)
    m.add(top)
    m.add(arch((0.55, 1.1, 4.3), 1.0, 1.7, 0.4, -35), SOOT, patchy=0)
    for i in range(5):
        a = math.radians(-60 + i * 17)
        z = 1.0 + i * 0.8
        m.add(box((math.cos(a) * 3.75, math.sin(a) * 3.75, z / 2), (1.5, 1.05, z), 0, (0, 0, math.degrees(a))), "#f6b478", top="#ffdca8", low=CLAY_LOW, sharp=30)
    m.add(lathe([(0, 4.3), (0.4, 4.5), (0.5, 5.0), (0.25, 5.4), (0.35, 5.6), (0, 5.55)], (1.7, 1.2, 0), 6), TEAL)
    m.glow(lathe([(0, 9.0), (0.4, 9.15), (0.2, 9.6), (0, 9.9)], (-0.7, -0.7, 0), 5), EMBER)
    m.tris = 300


def ClayTrim(m):
    """The painted door of both houses and the coloured strips of the awning; white, to be tinted"""
    m.add(arch((0, 3.4, 0.62), 1.55, 2.45, 0.35), "#ffffff", low="#d8d4cc", patchy=0.03)
    m.add(ball((0.45, 3.62, 1.7), 0.13, 1), "#6a4a3a", tris=8)
    awning(m, 1, "#ffffff")
    m.shaded = 0.15
    m.tris = 90


# ---------------------------------------------------------------- the Fifth Step

TURNS, LOW, HIGH = 4.25, 1.0, 46.0


def girth(z):
    return float(np.interp(z, [-3, 0, 4, 10, 18, 28, 38, 46, 49, 52], [13.4, 12.4, 10.9, 9.6, 8.3, 6.9, 5.7, 5.0, 5.3, 6.6]))


def lean(z):
    return 1.6 * math.sin(max(z, 0) / 52 * math.pi * 0.9)


def ramp(m, until, sides=10):
    """One path that winds up round the tower from the door, with a cream edge"""
    count = int(TURNS * sides * (until - LOW) / (HIGH - LOW))
    V, T, C = [], [], []
    colours = [linear(c) for c in ("#e07c48", "#ffe2b4", CREAM, "#fff8e4", "#ffcf98")]
    for i in range(count + 1):
        s = i / (TURNS * sides)
        z = LOW + (HIGH - LOW) * s
        a = math.pi * 0.72 + s * TURNS * 2 * math.pi
        wide = 2.7 - 1.3 * s
        r = girth(z)
        for (out, up), c in zip(((-0.5, -3.0 + s), (wide, -0.7), (wide + 0.3, 0.9), (wide - 0.75, 1.0), (-0.6, 0.1)), colours):
            V.append((lean(z + up) + math.cos(a) * (r + out), math.sin(a) * (r + out), z + up))
            C.append(c)
    for i in range(count):
        for k in range(4):
            a, b = i * 5 + k, i * 5 + k + 1
            T += [(a, a + 5, b), (b, a + 5, b + 5)]
    for i, flip in ((0, True), (count, False)):
        for k in (1, 2, 3):
            t = (i * 5, i * 5 + k, i * 5 + k + 1)
            T.append(t if flip else t[::-1])
    out = Mesh(V, T, np.array(C), np.full(len(V), 45.0))
    n = out.normals()
    if (n[5 * (count // 2) + 1] @ np.array(V[5 * (count // 2) + 1])) < 0:
        out.T = out.T[:, ::-1]
    m.add(out)


def trunk(m, heights, sides=12, closed=True):
    prof = [(0, heights[0])] + [(girth(z), z) for z in heights] + ([(0, heights[-1])] if closed else [])
    w = rough_(lathe(prof, sides=sides), 8, 0.45, 3)
    w = paint(w, CLAY, top=CLAY_TOP, low=CLAY_LOW, sharp=80, patchy=0.14)
    w.V[:, 0] += [lean(z) for z in w.V[:, 2]]
    m.add(w)


def gate(m):
    m.add(arch((0.1, 11.6, -0.5), 7.4, 8.6, 3.0), CREAM, low="#e8c89c", sharp=40)
    m.add(arch((0.1, 12.9, -0.5), 4.6, 6.9, 0.9), TEAL, low="#1f8c8a", sharp=40)
    m.add(ball((0.1, 13.2, 7.35), (0.9, 0.3, 0.9), 1), OCHRE, tris=20)
    m.add(box((0.1, 13.4, 3), (0.2, 0.2, 6.2), 0), "#1f8c8a")
    for x in (-3.1, 3.3):
        m.add(ball((x, 13.0, 0.7), (0.9, 0.9, 1.1), 1), RUST, tris=24)


def FifthStep(m):
    """The tower of Cinderstep: one tall clay cone with one path winding up it, horns and a bowl of fire on top"""
    trunk(m, [-3, 1, 7, 16, 27, 38, 47, 52])
    ramp(m, HIGH)
    gate(m)
    for z, a in ((13.5, 60), (14.5, 122), (23.5, 78), (42, 95), (28, 215)):
        r = girth(z)
        t = math.radians(a)
        at = (lean(z) + math.cos(t) * (r + 0.05), math.sin(t) * (r + 0.05), z)
        wide = 2.5 - z * 0.022
        m.add(arch((at[0], at[1], at[2] - 0.45), wide + 1.0, wide * 1.6 + 0.95, 0.9, a - 90), CREAM, sharp=40)
        m.glow(arch((at[0] + math.cos(t) * 0.4, at[1] + math.sin(t) * 0.4, at[2]), wide, wide * 1.6, 0.4, a - 90), WARM)
    x = lean(52)
    m.add(lathe([(5.6, 48.6), (6.6, 49.0), (6.6, 50.2)], (lean(49), 0, 0), 12), TEAL, low="#1f8c8a")
    for i in range(6):
        a = (i + 0.5) * 2 * math.pi / 6
        c, s = math.cos(a), math.sin(a)
        m.add(limb([(x + c * 6.0, s * 6.0, 51), (x + c * 6.9, s * 6.9, 53.5), (x + c * 6.3, s * 6.3, 56.2)], [1.6, 1.25, 0.3], 4, 3), CREAM, low="#f0a468", sharp=80)
    m.add(lathe([(0, 51), (1.8, 51.5), (1.5, 52.8), (4.0, 54.6), (4.3, 55.6), (0, 55.0)], (x, 0, 0), 8), "#7a6078", top="#b8a0b4", low=SOOT)
    m.glow(lathe([(0, 54.7), (3.4, 55.5), (2.0, 56.4), (0, 56.8)], (x, 0, 0), 8), EMBER)
    m.reach = 3.5
    m.tris = 735


def StepBegun(m):
    """The first turn of it, open on top at 13, with a scaffold and a crane whose arm ends 9.5 to the left and 28 up"""
    trunk(m, [-3, 0, 5, 9, 13])
    ramp(m, 9.5, 11)
    gate(m)
    for i in range(4):
        a = i * 1.5 + 0.5
        m.add(rock((math.cos(a) * 7.6, math.sin(a) * 7.6, 13.3 + 0.4 * (i % 2)), (4.2, 3.4, 2.4), i, 6, 1), "#f6b478", top="#ffdca8", low=CLAY_LOW, tris=26)
    poles = [((-9.5, 8, 0), (-9.3, 6.5, 21)), ((9.5, 8, 0), (9.2, 6.5, 21.6)), ((-10.2, 6.9, 12.6), (10.2, 6.9, 12.2)), ((4, -3, 11), (4.3, -3, 29.5)), ((9.5, -3, 26.2), (-10.2, -3, 28.6)), ((4.1, -3, 21), (-2.5, -3, 27.4))]
    for a, b in poles:
        m.add(tube([a, b], 0.36, 4, False), WOOD, low=DARK)
    m.add(tube([(-9.5, -3, 28.5), (-9.5, -3, 20.6)], 0.1, 3, False), WHITE)
    m.reach = 4
    m.tris = 365


def Square(m):
    """The trodden round of the hamlet, 34 across, a sun laid into it"""
    n, rings = 16, (17, 15.6, 9.5)
    V, C = [(0, 0, 0.42)], [linear("#ffe4b0")]
    for k, r in enumerate(rings):
        for i in range(n):
            a = 2 * math.pi * i / n
            out = r * (1 + 0.02 * math.sin(i * 2.3 + k)) + (2.2 if k == 2 and i % 2 == 0 else 0)
            V.append((out * math.cos(a), out * math.sin(a), (0.12, 0.38, 0.4)[k]))
            C.append(linear(("#d9764a", "#f7bb84", "#ffcf7c")[k]))
    base = len(V)
    for i in range(n):
        a = 2 * math.pi * i / n
        V.append((17.4 * math.cos(a), 17.4 * math.sin(a), -2))
        C.append(linear("#c4643e"))
    T = []
    for i in range(n):
        j = (i + 1) % n
        T.append((0, 1 + 2 * n + i, 1 + 2 * n + j))
        for lo, hi in ((base, 1), (1, 1 + n), (1 + n, 1 + 2 * n)):
            T += [(lo + i, lo + j, hi + j), (lo + i, hi + j, hi + i)]
    m.add(Mesh(V, T, np.array(C), np.full(len(V), 30.0)))
    m.shaded = 0
    m.tris = 180


# ---------------------------------------------------------------- hats (for WorldHomeFolk's Head, its middle at 0)


def SunHat(m):
    m.add(lathe([(0, 0.12), (0.72, 0.03), (0.78, 0.1), (0.36, 0.24), (0.3, 0.5), (0.12, 0.62), (0, 0.6)], sides=7), "#ffe28e", top="#fff0b4", low="#e0a848", sharp=50)
    m.add(lathe([(0.37, 0.2), (0.36, 0.34)], sides=7), RUST, patchy=0)
    m.shaded = 0.2
    m.tris = 74


def HeadScarf(m):
    """White, to be tinted"""
    m.add(ball((0, -0.05, 0.12), (0.4, 0.37, 0.32), 1), "#ffffff", low="#dcd6cc", sharp=80, tris=50)
    m.add(tube([(-0.36, 0.1, 0.12), (0, 0.38, 0.22), (0.36, 0.1, 0.12)], 0.09, 4, False), "#e8e0d4")
    m.add(sheet([(0.1, -0.34, 0.15), (0.34, -0.3, 0.05), (0.36, -0.55, -0.55), (0.12, -0.5, -0.45)], [(0, 1, 2, 3)], 0.06), "#ffffff")
    m.shaded = 0.2
    m.tris = 80


# ---------------------------------------------------------------- small life (looking to +Y)


def SunLizard(m):
    """8 long, big head up, a curled tail, sun spots on its back"""
    teal, dark, belly = "#35c4b4", "#1f9296", "#ffe8b0"
    spine = limb([(0.9, -4.6, 0.9), (0.2, -4.7, 0.45), (-0.55, -3.4, 0.45), (0, -1.7, 0.75), (0, 0, 0.95), (0, 1.3, 1.1), (0, 2.0, 1.45)], [0.1, 0.22, 0.42, 0.75, 1.0, 0.85, 0.6], 6, 9)
    m.add(spine, teal, top="#7ce6c4", low=belly, sharp=85, patchy=0.05)
    head = ball((0, 2.7, 1.75), (0.98, 1.25, 0.8), 2)
    head.V[:, 0] *= 1 - 0.22 * np.clip(head.V[:, 1] - 2.7, 0, 2)
    m.add(head, teal, top="#7ce6c4", low=belly, sharp=85, patchy=0.05, tris=48)
    for side in (-1, 1):
        m.add(ball((side * 0.72, 2.95, 2.25), 0.4, 1), WHITE, sharp=85, tris=14)
        m.add(ball((side * 0.88, 3.2, 2.32), 0.2, 1), "#2a2226", tris=8)
        for y, ahead in ((1.1, 0.7), (-1.2, -0.5)):
            m.add(tube([(side * 0.6, y, 0.8), (side * 1.55, y + ahead * 0.4, 0.75), (side * 1.9, y + ahead, 0.08)], [0.34, 0.27, 0.32], 3, False), dark)
    for i in range(3):
        m.add(ball((0, 1.0 - i * 0.95, 1.86 - i * i * 0.07), (0.34 - i * 0.03, 0.42, 0.24), 1), OCHRE, tris=10)
    m.shaded = 0.25
    m.tris = 246


def CoalBeetle(m):
    """A round blue beetle with a gold seam and its lump of coal before it, 8 long"""
    m.add(ball((0, 0, 1.35), (1.45, 1.6, 1.25), 2), "#4a62c8", top="#8ea4ff", low="#2f3c88", sharp=85, tris=56, patchy=0.04)
    m.add(tube(curve([(0, 1.5, 1.6), (0, 0.7, 2.55), (0, -0.7, 2.5), (0, -1.55, 1.4)], 5), 0.13, 3, False), OCHRE)
    m.add(ball((0, 1.75, 1.15), (0.85, 0.7, 0.75), 1), SOOT, top="#7a6070", sharp=85, tris=22)
    for side in (-1, 1):
        m.add(ball((side * 0.5, 2.15, 1.55), 0.28, 1), WHITE, tris=12)
        m.add(ball((side * 0.52, 2.38, 1.6), 0.14, 1), "#201c24", tris=8)
        for y in (1.0, 0, -1.0):
            m.add(tube([(side * 1.2, y, 1.1), (side * 2.1, y * 1.4, 0)], 0.15, 3, False), SOOT)
    m.add(rock((0, 4.0, 1.6), (3.3, 3.1, 3.2), 5, 10, 2), "#6a5a74", top="#a898b8", low="#3e3048", sharp=30, tris=36)
    m.tris = 240
    m.shaded = 0.3


def Sunkite(m):
    """A big friendly vulture, 19 from tip to tip, its middle at 0"""
    m.add(limb([(0, -2.6, 0), (0, -1.0, 0.05), (0, 0.9, 0), (0, 2.1, 0.2)], [0.45, 1.0, 1.05, 0.6], 7, 5), CREAM, top="#fffaf0", low="#f2b27a", sharp=85)
    m.add(lathe([(0.5, 0), (1.0, 0.35), (0.6, 0.7)], (0, 1.7, 0.15), 7, (-80, 0, 0)), WHITE, sharp=80)
    m.add(ball((0, 3.0, 0.5), (0.85, 1.0, 0.82), 1), RUST, top="#ff8a70", sharp=85, tris=40)
    m.add(tube([(0, 3.6, 0.5), (0, 4.3, 0.4), (0, 4.5, -0.15)], [0.3, 0.2, 0.04], 5), OCHRE)
    for side in (-1, 1):
        m.add(ball((side * 0.62, 3.4, 0.9), 0.24, 1), "#2a2226", tris=8)
        inner = [(side * 0.6, 1.4, 0.2), (side * 3.6, 2.3, 0.9), (side * 6.6, 1.6, 1.7), (side * 6.3, -1.9, 1.5), (side * 3.4, -2.7, 0.7), (side * 0.6, -1.9, 0.1)]
        m.add(sheet(inner, [(0, 1, 4, 5), (1, 2, 3, 4)], 0.22), CREAM, top="#fffaf0", low="#f6c890", patchy=0.04)
        for k in range(4):
            y = 1.2 - k * 0.9
            m.add(sheet([(side * 6.3, y + 0.5, 1.6), (side * (9.5 - k * 0.55), y + 0.35 - k * 0.45, 2.5 - k * 0.12), (side * 6.2, y - 0.5, 1.5)], [(0, 1, 2)], 0.14), RUST, patchy=0)
    m.add(sheet([(0, -2.0, 0), (1.7, -4.7, 0.1), (0.6, -4.4, 0.05), (0, -5.1, 0.05), (-0.6, -4.4, 0.05), (-1.7, -4.7, 0.1)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)], 0.16), RUST, patchy=0.03)
    m.shaded = 0.2
    m.tris = 195


def DustWhirl(m):
    """A ribbon of dust that winds upward, 14 tall; see-through in the game"""
    n = 18
    V, F = [], []
    for i in range(n):
        s = i / (n - 1)
        a, z = s * 3.4 * 2 * math.pi, 14 * s
        r = 0.8 + 3.6 * s ** 0.8
        c, d = math.cos(a), math.sin(a)
        x = 0.8 * math.sin(s * 5)
        w = 1.5 * math.sin(math.pi * min(1, s * 0.86 + 0.14)) + 0.15
        V += [(x + c * r, d * r, z), (x + c * (r + 0.45), d * (r + 0.45), z + w * 1.5)]
        if i:
            F.append((2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1))
    m.add(sheet(V, F, 0.3), "#ffd9a4", top="#fff0d0", low="#f0a870", sharp=85, patchy=0.05)
    m.shaded = 0.1
    m.tris = 175


def Emberfly(m):
    m.add(ball((0, 0.75, 0.1), (0.5, 0.5, 0.48), 1), SOOT, sharp=85, tris=30)
    for side in (-1, 1):
        m.add(sheet([(side * 0.2, 0.5, 0.4), (side * 1.9, 0.9, 1.3), (side * 2.1, -0.2, 1.2), (side * 0.3, -0.2, 0.4)], [(0, 1, 2, 3)], 0.06), CREAM, patchy=0)
    m.glow(lathe([(0, -1.5), (0.55, -1.0), (0.7, -0.3), (0, 0.5)], sides=6, turn=(-90, 0, 0)), "#ffa040")
    m.shaded = 0.1
    m.tris = 60


# ---------------------------------------------------------------- Steam Hour


def SteamPipe(m):
    """A pipe of the organ in the rock, 14 across and 20 tall, its mouth of bronze"""
    p = rough_(lathe([(0, -4), (7.0, -4), (6.4, 1), (5.4, 6), (5.0, 11), (5.3, 16.4), (0, 16.4)], sides=12), 5, 0.5, 2)
    m.add(p, "#f08a50", top=CLAY_TOP, low="#c44c30", sharp=70)
    m.add(lathe([(5.0, 15.6), (6.3, 16.6), (6.9, 19.2), (6.7, 20), (5.4, 20), (4.9, 18), (0, 18)], sides=12), "#f4b23c", top="#ffe07a", low="#c4842c", sharp=40)
    m.add(arch((0, 5.3, 6.2), 3.6, 2.6, 1.2), SOOT, patchy=0)
    m.tris = 125


def SteamJet(m):
    """A column of steam, 10 across and 10 tall, stretched in the game"""
    m.add(rough_(lathe([(0, 0), (2.6, 0), (3.6, 1.5), (3.2, 3), (4.4, 4.8), (3.9, 6.4), (4.9, 8.2), (3.4, 9.7), (0, 10)], sides=8), 3, 0.7, 5), "#fffaf4", low="#f0e4da", sharp=85, patchy=0.03)
    m.shaded = 0.1
    m.tris = 84
