"""Hush, the village among the sleeping giants: houses and the Night Light in stones that fit like the giants' own, under
quilts; its people's hoods, the animals of Giants' Rest and what glows when the sleepers hum."""
# set: WorldRestFolk
from model import *

ROUGH = "HushHouse HushHall".split()  # rough stone in the game (Plaster), the rest is smooth
from rest import cushion, fitted, lump

WOOD, DARK = "#a8764a", "#5a3d28"
WHITE, SOFT, PALE = "#ffffff", "#d2cade", "#fbf6ea"
LIGHT = dict(colour=ROCK_TOP, top="#fbf5e8", low=ROCK)  # the giants' stone, scrubbed by tidy people
BRASS, BRASS_LOW = "#f2c65c", "#bd8a34"
FUR, FUR_TOP, FUR_LOW = "#e6cfa6", "#f8ecd2", "#bb9c70"
PINK, EYE = "#f2a7a0", "#33292c"


def quilted(at, across, down, puff=0.14, one=WHITE, two=SOFT, seam=0.92):
    """A quilt: at(u, v) in 0..1 gives a place and the way out of the cloth. Every patch is a puffed square of its own colour"""
    V, T, C = [], [], []
    for i in range(across):
        for k in range(down):
            u, v, du, dv = i / across, k / down, 1 / across, 1 / down
            n = len(V)
            V += [at(u, v)[0], at(u + du, v)[0], at(u + du, v + dv)[0], at(u, v + dv)[0]]
            P, N = at(u + du / 2, v + dv / 2)
            V.append(np.asarray(P, float) + np.asarray(N, float) * puff)
            ring = [n, n + 1, n + 2, n + 3]
            face = np.cross(np.subtract(V[n + 1], V[n]), np.subtract(V[n + 3], V[n]))
            if face @ np.asarray(N, float) < 0:
                ring = ring[::-1]
            T += [(ring[j], ring[(j + 1) % 4], n + 4) for j in range(4)]
            c = linear(one if (i + k) % 2 == 0 else two)
            C += [c * seam] * 4 + [c]
    return Mesh(V, T, np.clip(np.array(C), 0, 1), np.full(len(V), 80.0))


def dome(r, high, z, across=10, down=3, hem=0.32, seed=0):
    """A round quilt thrown over a roof; its hem hangs lower here and there"""

    def at(u, v):
        a = u * math.tau
        w = 0.03 + 0.97 * v
        rr = r * math.sin(w * math.pi / 2) ** 0.85 * (1 + 0.03 * v * math.sin(a * 5 + seed))
        zz = z + high * math.cos(w * math.pi / 2) - hem * max(0, v - 0.6) * (1.6 + math.sin(a * 3 + seed) + 0.5 * math.sin(a * 5))
        N = np.array([math.cos(a) * (0.3 + v), math.sin(a) * (0.3 + v), 1.1 - v])
        return (rr * math.cos(a), rr * math.sin(a), zz), N / np.linalg.norm(N)

    return quilted(at, across, down, 0.16)


# ---------------------------------------------------------------- houses


def door(m, y, wide, tall):
    m.add(box((0, y, tall / 2), (wide, 0.4, tall), 0.1), WOOD, low=DARK)
    m.add(ball((0, y - 0.02, tall), (wide / 2, 0.2, wide * 0.42), 1), WOOD, tris=24)
    m.add(ball((wide * 0.28, y + 0.24, tall * 0.55), 0.11, 1), BRASS, tris=8, patchy=0)


def HushHouse(m):
    """A round house 5 wide of boulders that fit; the quilt is HushQuilt. One heavy brow over the door, like the sleepers'"""
    fitted(m, [lathe([(0, -0.5), (2.75, -0.5), (2.8, 0.6), (2.5, 2.4), (2.35, 3.5), (0, 3.9)], sides=16)], 0.28, 1.75, each=13, core=40, seed=3, mossy=0.75, deep=0.12, **LIGHT)
    door(m, 2.72, 1.3, 1.75)
    lump(m, (0, 2.75, 2.75), (2.7, 1.3, 0.9), 4, 34, (0, 5, 0), mossy=0.8)
    lump(m, (0, 3.5, 0.0), (2.0, 1.5, 0.5), 6, 14, mossy=0.97)
    for x, y, r, s in ((-2.5, 1.5, 0.95, 1), (2.7, -0.9, 0.8, 2)):
        cushion(m, (x, y, 0.1), (r, r, r * 0.6), s, tris=18)
    m.shaded = 0.3
    m.tris = 340


def HushHall(m):
    """Two floors, 5 wide and 6.6 high, a sleeping face over the door: a nose, and brows that hang over the windows"""
    body = lathe([(0, -0.5), (2.85, -0.5), (2.9, 0.7), (2.5, 2.6), (2.65, 3.4), (2.4, 5.2), (2.2, 6.4), (0, 6.8)], sides=16)
    fitted(m, [body], 0.32, 2.15, each=13, core=46, seed=8, mossy=0.75, deep=0.11, **LIGHT)
    door(m, 2.8, 1.35, 1.8)
    lump(m, (0, 2.8, 3.75), (0.95, 1.1, 1.5), 5, 26, (-8, 0, 0), mossy=2)
    for s in (-1, 1):
        lump(m, (s * 1.15, 2.4, 5.35), (1.75, 1.2, 0.65), 7 + s, 26, (0, s * 10, -s * 20), mossy=0.8)
    m.add(tube(curve([(-0.8, 2.85, 2.72), (0, 3.0, 2.5), (0.8, 2.85, 2.72)], 5), 0.09, 4), CRACK, patchy=0)
    cushion(m, (-2.6, 1.4, 0.1), (1.0, 1.0, 0.6), 1, tris=18)
    m.shaded = 0.3
    m.tris = 390


def HushQuilt(m):
    """The quilt over a round roof, 6.2 wide, its hem at 0; white, to be tinted"""
    m.add(dome(3.15, 2.0, 0.15))
    m.add(ball((0, 0, 2.2), 0.3, 1), PALE, tris=14, sharp=85)
    m.shaded = 0.25
    m.tris = 140


# ---------------------------------------------------------------- the Night Light


def NightLight(m):
    """The arm of a giant who holds up the moon: 38 to the wrist, the hand open above it, quilts wound round its joints"""
    arm = lathe([(0, -2), (6.2, -2), (5.6, 3), (4.3, 9), (4.6, 17), (4.0, 25), (3.3, 32), (3.7, 38), (0, 39)], sides=18)
    arm.V[:, 0] += 0.7 * np.sin(arm.V[:, 2] / 38 * math.pi * 1.5)
    palm = rock((0, -0.4, 40.5), (9.4, 7.6, 6), 2, cuts=16)
    fitted(m, [arm, palm], 0.8, 5.0, each=11, core=60, seed=5, mossy=0.7, deep=0.13, **LIGHT)
    for i, a in enumerate((-62, -22, 18, 58, 205)):  # four fingers behind the moon and a thumb before it
        x, y = math.sin(math.radians(a)), -math.cos(math.radians(a))
        lump(m, (x * 4.6, y * 3.6, 44.0), (3.7, 3.5, 5.6), 10 + i, 26, (-y * 22, x * 26, 0), mossy=2)
        lump(m, (x * 5.9, y * 4.8, 48.2), (3.3, 3.1, 4.4), 20 + i, 24, (y * 6, -x * 8, 0), mossy=0.8)
    for z, r, c, d, s in ((11, 4.9, "#c3aef2", "#a68fe4", 0), (21.5, 4.95, "#ffb4c2", "#f294a8", 1), (32, 4.0, "#a5d6f5", "#7fbce8", 2)):
        lean = 0.7 * math.sin(z / 38 * math.pi * 1.5)

        def at(u, v, z=z, r=r, s=s, lean=lean):
            a = u * math.tau
            return (lean + r * (1 + 0.05 * v) * math.cos(a), r * (1 + 0.05 * v) * math.sin(a), z + 1.3 - 2.6 * v + 0.35 * math.sin(a * 2 + s)), (math.cos(a), math.sin(a), 0.1)

        m.add(quilted(at, 10, 1, 0.4, c, d))
    door(m, 6.0, 2.4, 3.4)
    lump(m, (0, 5.9, 5.0), (4.4, 2.0, 1.4), 31, 26, (0, -4, 0), mossy=0.8)
    for a, z in ((12, 16.5), (-20, 27)):
        t = math.radians(a)
        lean = 0.7 * math.sin(z / 38 * math.pi * 1.5)
        r = 4.5 if z < 20 else 3.75
        m.glow(ball((lean + math.sin(t) * r, math.cos(t) * r, z), (0.85, 0.5, 1.1), 1), "#ffde8c")
        lump(m, (lean + math.sin(t) * (r + 0.2), math.cos(t) * (r + 0.2), z + 1.35), (2.6, 1.4, 0.9), 33 + a, 16, (0, 6, -a), mossy=0.8)
    for x, y, r in ((-5.4, 2.4, 2.4), (5.2, -2.6, 2.8), (3.8, 4.4, 1.5)):
        cushion(m, (x, y, 0.2), (r, r, r * 0.6), int(r * 3), tris=22)
    m.add(tube([(0, 2.5, 38.2), (0, 5.6, 37.6)], 0.28, 4), WOOD, low=DARK)  # the bell hangs from it
    m.add(tube([(0, 5.4, 37.6), (0, 5.4, 35.5)], 0.07, 3, False), PALE)
    m.reach = 6
    m.shaded = 0.3
    m.tris = 850


def Moon(m):
    """A crescent 13 high that faces front and back, asleep; 0,0,0 is its middle. White, to be tinted"""
    n = 9
    V, T = [], []
    for i in range(n):
        s = i / (n - 1)
        a = math.radians(50 + 260 * s)
        fat = 2.5 * math.sin(s * math.pi) ** 0.8 + 0.05
        mid = np.array([math.cos(a), math.sin(a)]) * (6.5 - fat)
        way = np.array([math.cos(a), math.sin(a)])
        for r, y in ((fat, 0), (0, fat * 0.62), (-fat, 0), (0, -fat * 0.62)):
            p = mid + way * r
            V.append((p[0], y, p[1]))
    for i in range(n - 1):
        for k in range(4):
            a, b = i * 4 + k, i * 4 + (k + 1) % 4
            T += [(a, b, b + 4), (a, b + 4, a + 4)]
    body = Mesh(V, T)
    if (body.normals()[17] @ np.array([0, 1, 0])) < 0:
        body.T = body.T[:, ::-1]
    m.add(body, WHITE, patchy=0, sharp=88)
    m.shaded = 0
    m.tris = 70


def Star(m):
    """A fat star 2 wide, white"""
    P = [(0, 0.45, 0), (0, -0.45, 0)]
    for i in range(10):
        a = i * math.pi / 5 + math.pi / 2
        r = 1.05 if i % 2 == 0 else 0.5
        P.append((r * math.cos(a), 0, r * math.sin(a)))
    T = []
    for i in range(10):
        a, b = 2 + i, 2 + (i + 1) % 10
        T += [(0, b, a), (1, a, b)]
    m.add(Mesh(P, T), WHITE, patchy=0, sharp=20)
    m.shaded = 0
    m.tris = 20


def HushBell(m):
    """The bell in its blanket, tied with a ribbon: 2.6 wide, 0,0,0 is its middle"""

    def at(u, v):
        a = u * math.tau
        r = np.interp(v, (0, 0.25, 0.6, 1), (0.3, 0.8, 1.05, 1.5))
        return (r * math.cos(a), r * math.sin(a), 1.2 - 2.3 * v + 0.12 * math.sin(a * 4) * v), (math.cos(a), math.sin(a), 0.3)

    m.add(quilted(at, 7, 2, 0.13, "#ffe08a", "#ffc95e"))
    m.add(lathe([(0, -1.0), (1.35, -1.05)], sides=7), BRASS_LOW)
    m.add(ball((0, 0, -1.2), 0.34, 1), BRASS, tris=12)
    for s in (-1, 1):
        m.add(ball((s * 0.42, 0.1, 1.4), (0.42, 0.16, 0.28), 1), "#f294a8", tris=10, patchy=0)
    m.tris = 100


# ---------------------------------------------------------------- what the people of Hush use


def Horn(m):
    """The horn that listens to the ground: 2 long at scale 1, its wide mouth down, somebody's ear at the narrow end"""
    way = curve([(0, 0.5, 0.25), (0, 0.3, 0.75), (0, -0.15, 1.25), (0, -0.75, 1.5)], 6)
    m.add(tube(way, [0.62, 0.34, 0.24, 0.18, 0.13, 0.17], 8), BRASS, top="#ffe08e", low=BRASS_LOW, sharp=80)
    m.add(lathe([(0.55, 0.0), (0.74, -0.04), (0.6, 0.16)], (0, 0.55, 0.2), 9, (28, 0, 0)), "#ffe08e", low=BRASS)
    for s in (-1, 1):
        m.add(tube([(s * 0.34, -0.3, 0), (0, -0.25, 1.2)], 0.05, 3, False), WOOD, low=DARK)
    m.tris = 100


def DusterWheel(m):
    """Four feather dusters on an axle, 11 across; turns about X. White, to be tinted"""
    for k in range(4):
        a = k * math.pi / 2
        way = lambda r, x=0.0: (x, math.cos(a) * r, math.sin(a) * r)
        m.add(tube([way(0.2), way(3.2)], 0.13, 4, False), WOOD)
        tuft = rough_(ball((0, 0, 0), (0.75, 1.0, 1.75), 2), 0.5, 0.3, k).moved(way(4.1), (math.degrees(a) - 90, 0, 0))
        m.add(tuft, WHITE if k % 2 == 0 else "#fff0c8", tris=22, sharp=85)
    m.add(ball((0, 0, 0), 0.5, 1), BRASS, tris=14)
    m.shaded = 0.2
    m.tris = 110


def Duster(m):
    """A feather duster 5 tall, stuck in the ground a little askew; white, to be tinted"""
    m.add(tube([(0, 0, -0.3), (0.35, 0, 1.8), (0.8, 0, 3.7)], [0.13, 0.11, 0.1], 5), WOOD, low=DARK)
    m.add(rough_(ball(r=1, detail=2), 0.45, 0.35, 3).moved((1.0, 0, 4.4), (0, 13, 0), (0.75, 0.75, 1.05)), WHITE, tris=44, sharp=85)
    m.tris = 64


def Washing(m):
    """Three quilts out to air between two poles, 8.6 long"""
    for s in (-1, 1):
        m.add(tube([(s * 4.3, 0, -0.4), (s * 4.45, 0, 3.4)], [0.16, 0.12], 4, False), WOOD, low=DARK)
    m.add(tube([(-4.4, 0, 3.2), (0, 0, 2.95), (4.4, 0, 3.2)], 0.05, 3, False), PALE)
    for i, (one, two) in enumerate((("#c3aef2", "#e6dcff"), ("#ffa9ba", "#ffd9df"), ("#93ccf2", "#d3ecfb"))):
        for side in (-1, 1):

            def at(u, v, x=-2.75 + i * 2.75, side=side):
                return (x + (u - 0.5) * 2.2, side * 0.06 + 0.14 * math.sin(u * 5 + i) * v, 3.05 - 2.0 * v), (0, side, 0)

            m.add(quilted(at, 2, 1, 0.1, one if side > 0 else two, two if side > 0 else one))
    m.shaded = 0.2
    m.tris = 112


def Cushion(m):
    """A cushion 1.6 wide with a button; white, to be tinted"""
    P = lathe([(0, 0.0), (0.62, 0.08), (0.84, 0.36), (0.62, 0.66), (0, 0.6)], sides=8)
    P.V[:, :2] *= 1 + 0.12 * np.cos(np.arctan2(P.V[:, 1], P.V[:, 0]) * 4)[:, None] * -1
    m.add(P, WHITE, low="#cfc6d8", sharp=80)
    m.shaded = 0.25
    m.tris = 44


def Hood(m):
    """What the people of Hush wear: a soft pointed hood round the face and over the shoulders. 0,0,0 is the middle of the head"""
    pts = [(0, -0.03, -0.42), (0, -0.05, -0.16), (0, -0.06, 0.12), (0, -0.1, 0.36), (0, -0.24, 0.56), (0, -0.44, 0.56)]
    hood = tube(np.array(pts), [0.5, 0.42, 0.43, 0.29, 0.13, 0.05], 8)
    front = (hood.V[:, 1] > 0.12) & (hood.V[:, 2] < 0.3) & (hood.V[:, 2] > -0.3)
    hood.V[front, 1] = 0.16  # open at the face
    m.add(hood, WHITE, low="#d3cbd9", sharp=80, patchy=0.04)
    m.add(ball((0, -0.5, 0.5), 0.12, 1), PALE, tris=12, sharp=85)
    m.shaded = 0.2
    m.tris = 90


# ---------------------------------------------------------------- small life; the foot is at 0


def eyes(m, x, y, z, r):
    for s in (-1, 1):
        m.add(ball((s * x, y, z), r, 1), EYE, tris=8, patchy=0)


def Wren(m):
    """A round white wren with stubby grey wings and its tail straight up, 2.8 high"""
    skin = fused([ball((0, -0.1, 1.45), (1.2, 1.35, 1.15), 2), ball((0, 0.75, 2.35), (0.85, 0.85, 0.8), 2)], 0.2)
    m.add(skin, "#fdfaf2", low="#ddd2bc", sharp=88, tris=72)
    m.add(drum((0, 1.5, 2.3), 0.22, 0.75, 0, 5, turn=(-90, 0, 0)), "#ffa23f", patchy=0)
    eyes(m, 0.45, 1.42, 2.62, 0.2)
    for s in (-1, 1):
        wing = [(s * 0.9, 0.6, 2.0), (s * 2.4, 0.1, 2.5), (s * 2.5, -0.9, 2.3), (s * 1.0, -0.9, 1.6)]
        m.add(sheet(wing, [(0, 1, 2, 3)], 0.16), "#b9c0cc", top="#d5dbe4", patchy=0.04)
    m.add(sheet([(-0.3, -1.1, 1.7), (0.3, -1.1, 1.7), (0.45, -1.9, 3.1), (-0.45, -1.9, 3.1)], [(0, 1, 2, 3)], 0.16), "#b9c0cc", patchy=0.04)
    for s in (-1, 1):
        m.add(tube([(s * 0.4, 0, 0.5), (s * 0.45, 0.15, 0)], 0.09, 3), "#ffa23f", patchy=0)
    m.shaded = 0.25
    m.tris = 135


def Mouse(m):
    """A pebble with ears: 2.2 high, moss on its back; tucked in, it is a stone"""
    m.add(rock((0, -0.2, 0.95), (2.3, 2.7, 2.2), 6, cuts=8, detail=3, rough=0.02), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.86, tris=60, sharp=70)
    m.add(ball((0, 1.15, 0.85), (0.68, 0.8, 0.62), 2), ROCK_TOP, low=ROCK, tris=36, sharp=88)
    m.add(ball((0, 1.95, 0.85), 0.16, 1), PINK, tris=8, patchy=0)
    eyes(m, 0.4, 1.68, 1.12, 0.17)
    for s in (-1, 1):
        m.add(ball((s * 0.62, 0.72, 1.65), (0.48, 0.14, 0.5), 1), PINK, low="#d98a86", tris=16, sharp=88)
    m.add(tube(curve([(0, -1.4, 0.4), (0.3, -2.2, 0.25), (-0.2, -2.9, 0.5)], 4), [0.13, 0.1, 0.08, 0.04], 4), PINK)
    m.tris = 130


def Hare(m):
    """A long hare who sits up: 6.4 high with its ears, one of them bent"""
    skin = fused([ball((0, -0.5, 1.3), (1.4, 1.6, 1.35), 2), ball((0, 0.3, 2.3), (1.0, 1.05, 1.5), 2), ball((0, 0.8, 3.7), (0.92, 1.05, 0.9), 2)], 0.22)
    m.add(skin, FUR, top=FUR_TOP, low=FUR_LOW, sharp=88, tris=104)
    m.add(ball((0, 1.05, 2.3), (0.66, 0.5, 1.0), 1), PALE, tris=20, sharp=88)
    m.add(ball((0, 1.72, 3.5), (0.42, 0.34, 0.32), 1), PALE, tris=14, sharp=88)
    m.add(ball((0, 2.03, 3.65), 0.13, 1), PINK, tris=8, patchy=0)
    eyes(m, 0.6, 1.55, 3.98, 0.23)
    ears = ([(-0.4, 0.6, 4.3), (-0.6, 0.4, 5.3), (-0.75, 0.1, 6.4)], [(0.4, 0.6, 4.3), (0.62, 0.5, 5.4), (1.4, 0.9, 5.7)])
    for P in ears:
        ear = tube(curve(P, 4), [0.2, 0.36, 0.36, 0.1], 5)
        m.add(ear, FUR, top=FUR_TOP, sharp=85)
    for s in (-1, 1):
        m.add(ball((s * 0.75, 0.75, 0.22), (0.42, 0.95, 0.26), 1), FUR_TOP, tris=14, sharp=88)
        m.add(ball((s * 0.5, 1.25, 1.75), (0.24, 0.3, 0.5), 1), FUR, tris=10, sharp=88)
    m.add(ball((0, -1.95, 1.1), 0.6, 1), PALE, tris=18, sharp=88)
    m.tris = 220


def Moth(m):
    """A pale moth 4 wide, its body glows; 0,0,0 is its middle"""
    m.glow(ball((0, 0, 0), (0.32, 0.95, 0.34), 1), "#e2d6ff")
    for s in (-1, 1):
        up = [(s * 0.2, 0.5, 0.1), (s * 1.5, 1.5, 0.8), (s * 2.3, 0.7, 1.1), (s * 1.5, -0.2, 0.7), (s * 0.2, -0.3, 0.1)]
        m.add(sheet(up, [(0, 1, 2, 3, 4)], 0.07), "#f3eeff", patchy=0.03)
        low = [(s * 0.2, -0.1, 0.05), (s * 1.6, -0.5, 0.6), (s * 1.1, -1.5, 0.45), (s * 0.2, -0.8, 0.05)]
        m.add(sheet(low, [(0, 1, 2, 3)], 0.07), "#cfc2f5", patchy=0.03)
        m.add(tube([(s * 0.1, 0.85, 0.15), (s * 0.55, 1.5, 0.5)], 0.05, 3, False), "#cfc2f5")
    m.shaded = 0.1
    m.tris = 72


# ---------------------------------------------------------------- the Hum


def Vein(m):
    """A crack that glows right through a stone: a jagged round 10 wide and 1 thick, across X. Only its rim looks out"""
    n = 16
    V, T = [], []
    for k in range(n):
        a = k * math.tau / n
        r = 5 * (0.9 + 0.1 * math.sin(k * 2.4))
        x = (0.42 if k % 2 else -0.42) * (0.6 + 0.4 * math.sin(k * 1.9))
        for dx in (-0.13, 0.13):
            V.append((x + dx, r * math.cos(a), r * math.sin(a)))
    V += [(-0.13, 0, 0), (0.13, 0, 0)]
    for k in range(n):
        a, b = k * 2, (k + 1) % n * 2
        T += [(a, b, b + 1), (a, b + 1, a + 1), (n * 2, b, a), (n * 2 + 1, a + 1, b + 1)]
    m.glow(Mesh(V, T), WHITE)


def Wave(m):
    """The ring of a hum: 10 wide, flat, thin; its foot is its middle"""
    n = 20
    V, T = [], []
    for k in range(n):
        a = k * math.tau / n
        for r in (4.3, 5):
            V.append((r * math.cos(a), r * math.sin(a), 0.1 if r < 5 else 0))
    for k in range(n):
        a, b = k * 2, (k + 1) % n * 2
        T += [(a, a + 1, b + 1), (a, b + 1, b)]
    m.glow(Mesh(V, T), WHITE)


def Petal(m):
    """One petal, 2.2 long and a little cupped; white, to be tinted"""
    P = [(0, -1.1, 0.3), (0.65, 0.1, 0.25), (0, 1.1, 0.35), (-0.65, 0.1, 0.25), (0, 0, -0.05)]
    m.add(sheet(P, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.07), WHITE, patchy=0.03, sharp=80)
    m.shaded = 0
    m.tris = 16
