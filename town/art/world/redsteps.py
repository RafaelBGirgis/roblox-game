"""The Red Steps: the Ember, a giant of dark red rock who sat down with a fire still in his chest; the banded cliffs, the smelter
and the bridge over the gorge, cypresses and olives, and what the giants left: a hearth and a gate."""
# set: WorldRedSteps
from model import *

ROUGH = "EmberBody EmberArms EmberHead CliffA CliffB Smelter CoalKiln Hearth GiantGate FireBowl SmokeHole".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
from nature import foliage
from rest import fitted

GIANT = dict(colour="#8a4636", top="#c06c4e", low="#5a2a26", joint="#43191a")
SKIN = dict(top="#ad5a42", low="#652f29")
STRATA = ("#8f3f2c", "#b9563a", "#c8693f", "#a5472f", "#efc895", "#bd5c3b")  # from the foot up
SHADOW, WARM, EMBER, RUNE, WHITE = "#3a2620", "#ffc061", "#ff7a26", "#7fe6f2", "#ffffff"
SEAT = 26  # studs from his soles to where he sits


# ---- the Ember: 175 tall, sitting; 0, 0, 0 lies between his soles. All his pieces stand in the same frame


def mixed(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def lump(m, at, size, seed, tris=24, turn=(0, 0, 0), colour=GIANT["colour"]):
    m.add(rock((0, 0, 0), size, seed, cuts=12, detail=2, rough=0.03).moved(at, turn), colour, tris=tris, top=GIANT["top"], low=GIANT["low"], sharp=48, seed=seed)


def stoned(m, parts, voxel, size, each=16, core=60, apart=None, **how):
    """rest.fitted in dark red stone. apart: near this place, so far, the stones stand apart, and his fire is seen between them"""
    at = len(m.parts)
    skin = fitted(m, parts, voxel, size, each=each, core=core, mossy=2, **{**GIANT, **how})
    m.parts[at] = paint(m.parts[at], GIANT["joint"], sharp=80)
    if apart:
        heart, far = np.array(apart[0], float), apart[1]
        m.parts[at].V = m.parts[at].V - m.parts[at].normals() * 4.5  # his fire lies between it and the stones
        for s in m.parts[at + 1 :]:
            c = s.V.mean(0)
            s.V = c + (s.V - c) * (1 - 0.15 * np.clip(1.25 - np.linalg.norm(c - heart) / far, 0, 1))
    return skin


HEART, FAR = (0, 28, 92), 38


def trunk():
    parts = [rock((0, -10, 48), (82, 58, 44), 1, cuts=20), rock((0, -14, 80), (88, 62, 62), 2), rock((0, -10, 108), (112, 66, 56), 3, cuts=22), rock((0, -22, 132), (74, 50, 34), 4)]
    for s in (-1, 1):
        parts += [rock((s * 58, -10, 120), (56, 56, 50), 5 + s, cuts=18), rock((s * 26, 16, 108), (48, 22, 40), 8 + s)]
    return parts


def EmberBody(m):
    """Trunk, legs, feet, and the rock he sits on"""
    stoned(m, trunk(), 3.2, 28, 20, 150, (HEART, FAR), seed=5, deep=0.09, gap=0.05)
    for s in (-1, 1):
        thigh = [rock((s * 24, 6, 46), (40, 48, 36), 20 + s), rock((s * 34, 34, 47), (36, 48, 32), 24 + s), rock((s * 41, 57, 45), (36, 34, 36), 28 + s, cuts=20)]
        shin = [rock((s * 42, 60, 26), (31, 31, 42), 32 + s), rock((s * 43, 63, 9), (32, 36, 24), 36 + s)]
        stoned(m, thigh + shin, 2.8, 23, 15, 60, seed=11 + s, gap=0.04)
        stoned(m, [rock((s * 44, 78, 5), (36, 48, 20), 40 + s, cuts=20)], 2.4, 20, 13, 24, seed=14 + s)
        for i in range(4):
            lump(m, (s * 44 + (i - 1.5) * 8.6, 101 - abs(i - 1.4) * 1.6, 3), (8.4, 15, 12), 50 + i, 18)
    m.add(rock((0, -14, 10), (104, 62, 48), 77, cuts=22), STRATA[0], tris=60, top=STRATA[1], low="#6d2f24", sharp=40)
    m.tris, m.shaded, m.reach = 1750, 0.42, 40


def EmberArms(m):
    """From the shoulders down and forward, the hands laid over the knees"""
    for s in (-1, 1):
        upper = [rock((s * 70, -4, 112), (46, 48, 48), 60 + s, cuts=20), rock((s * 76, 4, 92), (37, 38, 44), 63 + s), rock((s * 77, 14, 74), (36, 38, 30), 66 + s)]
        fore = [rock((s * 74, 26, 71), (35, 38, 31), 70 + s), rock((s * 64, 46, 71), (34, 40, 30), 73 + s), rock((s * 53, 60, 70), (28, 28, 24), 76 + s)]
        stoned(m, upper + fore, 2.8, 23, 15, 50, seed=20 + s, gap=0.04)
        stoned(m, [rock((s * 45, 72, 67), (35, 30, 17), 80 + s, cuts=18)], 2.0, 17, 14, 20, seed=24 + s)
        for i in range(4):  # each finger one bent stone, hanging over the knee
            x, back = s * 45 + (i - 1.5) * 8.6, abs(i - 1.5) * 1.3
            joints = [rock((x, 85 - back, 66), (9.4, 17, 10.5), 90 + i, cuts=10), rock((x, 93.5 - back, 60), (9.0, 11, 13), 95 + i, cuts=10), rock((x, 95 - back, 53 + back), (8.4, 9, 13), 99 + i, cuts=10)]
            m.add(fused(joints, 1.1, 2), GIANT["colour"], tris=38, top=GIANT["top"], low="#652f29", sharp=50, seed=i)
        lump(m, (s * 25, 76, 62), (9, 20, 10), 110 + s, 22, (-24, 0, s * 24))
    m.tris, m.shaded, m.reach = 1250, 0.4, 30


HEAD = dict(at=(0, 14, 147), turn=(-13, 3, 0), size=1.16)


def EmberHead(m):
    """Asleep, bowed: a long heavy face, brow, closed lids, a level mouth"""
    stoned(m, [rock((0, -4, 4), (50, 46, 46), 1, cuts=22), rock((0, -4, 20), (46, 44, 20), 2), rock((0, 7, -19), (42, 38, 28), 6, cuts=22)], 2.2, 19, 15, 50, seed=33, gap=0.035)
    face = fused([rock((0, 14, -4), (42, 20, 32), 3), rock((0, 17, -20), (36, 24, 26), 4, cuts=20), rock((-15, 18, -7), (15, 11, 13), 7), rock((15, 18, -7), (15, 11, 13), 8)], 1.4, 2)
    m.add(face, GIANT["colour"], tris=330, sharp=52, **SKIN)
    for s in (-1, 1):
        ridge = fused([rock((s * 9, 19.5, 11), (19, 13, 9.5), 9 + s, cuts=18), rock((s * 18, 16, 9.5), (13, 13, 9), 13 + s, cuts=18)], 1.1, 1)
        m.add(ridge, "#8a4633", tris=64, sharp=40, **SKIN)  # brow
        m.add(ball((s * 11.6, 19.4, 2.2), (7.8, 5.4, 5.0), 2), "#b0644b", tris=52, top="#c87e60", low="#6c3028", sharp=88, patchy=0.05)  # lid
        a = np.radians(np.linspace(196, 344, 6))
        lash = np.stack([s * 11.6 + 7.8 * np.cos(a), 24.2 - 3.6 * np.cos(a) ** 2, 1.8 + 3.4 * np.sin(a)], -1)
        m.add(tube(lash, [0.4, 1.0, 1.2, 1.2, 1.0, 0.4], 3, False), "#241010", patchy=0, sharp=88)
        lump(m, (s * 23.5, -2, 0), (8, 17, 20), 11 + s, 26)
    nose = box((0, 0, 0), (1, 1, 1), 0.16)  # a straight ridge, wide at the foot
    t = 0.5 - nose.V[:, 2]
    nose.V = np.stack([nose.V[:, 0] * (6.5 + 6.5 * t**1.6), 20 + (nose.V[:, 1] + 0.5) * (6 + 7.5 * t), 10.5 - 19.5 * t], -1)
    m.add(nose, "#8a4633", sharp=30, **SKIN)
    m.add(rock((0, 23.5, -31), (24, 12, 10), 14, cuts=18, detail=2), "#74382e", tris=36, sharp=44, **SKIN)  # chin
    line = []
    for x, z in ((-11, -18.4), (-6, -17.4), (0, -17), (6, -17.4), (11, -18.8)):
        near = np.hypot(face.V[:, 0] - x, face.V[:, 2] - z) < 2.8
        line.append((x, face.V[near, 1].max() - 0.2, z))
    m.add(tube(curve(line, 6), [0.6, 1.1, 1.3, 1.3, 1.1, 0.6], 3, False), "#2c1212", patchy=0, sharp=88)
    lump(m, (0, 25, -21.6), (18, 10, 6), 14, 26, colour="#94503c")  # lower lip
    m.parts = [p.moved((0, 0, 0), HEAD["turn"], HEAD["size"]).moved(HEAD["at"]) for p in m.parts]
    m.tris, m.shaded, m.reach = 1150, 0.42, 22


def EmberHeart(m):
    """His fire, just under the stones of his chest: only seen where they stand apart. Its own colour is its heat"""
    skin = fused(trunk(), 3.2, 2)
    fire = skin.copy()
    fire.V = skin.V - skin.normals() * 5
    out = np.linalg.norm(fire.V - np.array(HEART), axis=1) / FAR + 0.3 * _noise(fire.V, FAR * 0.4, 3)
    n = len(out)
    hot, warm, dark = (np.tile(linear(c), (n, 1)) for c in ("#ffb43c", "#ff5512", "#3a0f0a"))
    fire.C, fire.S = mixed(mixed(hot, warm, out * 1.9), dark, out * 2.1 - 0.9), np.full(n, 80.0)
    near = (np.linalg.norm(fire.V - np.array(HEART), axis=1) < FAR * 1.3)[fire.T].any(1) & (fire.normals()[:, 1][fire.T].mean(1) > 0.05)
    used, back = np.unique(fire.T[near], return_inverse=True)
    m.lights.append(lighter(Mesh(fire.V[used], back.reshape(-1, 3), fire.C[used], fire.S[used]), 260))


def EmberRunes(m):
    """Three signs, cut into his brow and his right arm. White: the game gives them their colour"""
    arm, brow = built(EmberArms), built(EmberHead)
    signs = (
        (arm, (-79, 101), 6.5, 0.8, [[(0, -1.1), (0, 1.1)], [(0, 0.9), (-0.7, 0.3), (0, -0.2)], [(0, -0.2), (0.7, -0.8)]]),
        (arm, (-79, 84), 6, 0.8, [[(-0.6, 0.9), (0, 0.2), (0.6, 0.9)], [(0, 0.2), (0, -0.9)]]),
        (brow, (0.5, 176), 5, 0.7, [[(-0.55, -0.7), (0, 0.8), (0.55, -0.7)], [(0, 0.15), (0, -0.9)]]),
    )
    for skin, at, size, r, strokes in signs:
        m.glow(engraved(skin, strokes, (at[0], 0, at[1]), (0, -1, 0), (1, 0, 0), (0, 0, 1), r * 2, 0.12, size=size), WHITE)


# ---- the land


def cliff(m, seed, wide=40, tall=34):
    """One length of a red step, 40 wide and 34 tall: beds of rock broken into blocks, the harder ones standing out. Front +Y"""
    rng = np.random.default_rng(seed)
    z = -7.0
    beds = np.array([1.9, 1.3, 1.45, 0.55, 1.0]) * rng.uniform(0.85, 1.15, 5)
    beds *= (tall + 7) / beds.sum()
    tint = (0, 1, 2, 4, 5)
    for i, high in enumerate(beds):
        front = 9 - 12 * (i / 4) ** 0.8 + (2.6 if i == 3 else rng.uniform(-1.4, 1.4))
        x = -wide / 2 - rng.uniform(0, 5)
        while x < wide / 2:
            w = rng.uniform(11, 21)
            y = front + rng.uniform(-1.8, 1.8) - 2.2 * (abs(x + w / 2) / (wide / 2)) ** 2
            b = box((0, 0, 0), (w * 1.02, 24, high * 1.04), min(1.6, high * 0.3))
            b.V += rng.normal(0, 0.5, b.V.shape) * (1, 1, 0.5)
            b = b.moved((x + w / 2, y - 12, z + high / 2), (0, 0, rng.uniform(-7, 7)))
            n = np.cross(b.V[b.T[:, 1]] - b.V[b.T[:, 0]], b.V[b.T[:, 2]] - b.V[b.T[:, 0]])
            n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
            b = Mesh(b.V, b.T[n[:, 2] > -0.8])  # nobody sees its foot
            b = paint(b, STRATA[tint[i]], top="#e8a26c" if i == 4 else "#d98a58", sharp=30, patchy=0.1, seed=seed + i)
            b.C = np.clip(b.C * rng.uniform(0.88, 1.1), 0, 1)
            m.add(b)
            x += w
        z += high
    m.tris, m.shaded, m.reach = 480, 0.4, 14


def CliffA(m):
    cliff(m, 1)


def CliffB(m):
    cliff(m, 4)


def Cypress(m):
    """A dark flame, 26 high"""
    m.add(tube([(0, 0, -1), (0, 0, 4)], 0.6, 5, False), BARK_LOW)
    foliage(m, [((0, 0, 7), (2.7, 2.7, 5), 22), ((0.2, 0.1, 13), (2.5, 2.5, 6), 24), ((0, 0, 19), (1.8, 1.8, 6), 18)], ("#5a7a45", "#94a55c", "#31502f"), 3)
    m.tris = 400


def Olive(m):
    """Old and twisted, silver green, 13 high"""
    for pts, r in (([(0, 0, -1), (0.8, 0.2, 2), (-0.3, 0, 4.6), (1.2, 0, 7)], 1.2), ([(-0.1, 0, 4), (-2, 0.4, 6), (-3.4, 0.4, 8)], 0.6), ([(0.4, 0, 5), (2.8, -0.6, 6.6), (4.2, -0.8, 8)], 0.55)):
        m.add(tube(curve(pts, 5), np.linspace(r, r * 0.45, 5), 5, False), "#86735c", low="#54463a")
    foliage(m, [((0.8, 0, 10), (4.2, 4, 2.9), 30), ((-3.6, 0.5, 9), (3, 2.8, 2.1), 17), ((4.4, -0.8, 8.8), (2.9, 2.7, 2), 17)], ("#87935c", "#bcc086", "#55643f"), 7)
    m.tris = 420


def ThornBush(m):
    """Bare crooked twigs with a haze of small leaves, 5 high"""
    rng = np.random.default_rng(3)
    for i in range(8):
        a, lean = i * 2.4, rng.uniform(1.6, 4)
        tip = np.array((math.cos(a) * lean, math.sin(a) * lean, rng.uniform(2.6, 5)))
        mid = tip * (0.5, 0.5, 0.45) + rng.uniform(-0.5, 0.5, 3)
        m.add(tube([(0, 0, -0.4), mid, tip], [0.24, 0.17, 0.04], 3, False), "#7a5642", patchy=0)
        for k in range(6):
            c = mid + (tip - mid) * rng.uniform(0.1, 1.1) + rng.uniform(-0.6, 0.6, 3)
            u, v = rng.normal(size=3) * 0.62, rng.normal(size=3) * 0.62
            m.add(Mesh([c, c + u, c + v], [(0, 1, 2), (0, 2, 1)]), ("#8a8a4a", "#c9b768", "#565a34")[rng.integers(3)], patchy=0)
    m.tris, m.shaded = 240, 0.15


def DryGrass(m):
    """A tussock, 3 high; tinted green at the water"""
    rng = np.random.default_rng(8)
    for i in range(22):
        a, out, h = rng.uniform(0, 6.3), rng.uniform(0.8, 2.6), rng.uniform(1.4, 3.2)
        b, w = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0)) * 0.24
        p, q, t = b * 0.3, b * out * 0.5 + (0, 0, h * 0.75), b * out + (0, 0, h)
        m.add(Mesh([p - w, p + w, q, t], [(0, 1, 2), (0, 2, 1), (0, 2, 3), (0, 3, 2)]), "#d8b46a", top="#f0d894", low="#a47c48", patchy=0)
    m.shaded = 0.1


# ---- what people built


def Smelter(m):
    """The furnace: a stone stack 20 high with its mouth at the front, a timber lean-to beside it, ore and coal"""
    skin = fused([drum((0, 0, -4), 6.6, 13, 5.4, 12), drum((0, 0, 7), 4.4, 13, 2.9, 12)], 0.5, 1)
    s, joint = stones(fine(skin, 0.45), 3.0, crack=0.12, bulge=0.07, seed=2)
    m.add(s, "#9a6650", top="#cc9670", low="#6a4034", joint=joint, crack="#3a211c", tris=300, sharp=45)
    m.add(lathe([(3.2, 19.3), (3.5, 20.6), (2.2, 20.7), (1.8, 19.4), (0, 19.2)], sides=10), "#4a3430")
    m.glow(sheet([(-1.7, 6.3, 0.4), (1.7, 6.3, 0.4), (1.7, 6.0, 2.8), (0.9, 5.9, 3.9), (-0.9, 5.9, 3.9), (-1.7, 6.0, 2.8)], [(5, 4, 3, 2, 1, 0)], 0.6), EMBER)
    for x in (7.5, 16):
        for y in (4.6, -4):
            m.add(box((x, y, 2.3 if y > 0 else 3.3), (0.7, 0.7, 10.6 if y > 0 else 12.6), 0), BARK)
    m.add(box((11.4, 0.4, 9.2), (12, 11.6, 0.5), 0, (-12.5, 0, 0)), "#86603c", top="#b0835a")
    for i in range(5):
        a = i * 2.4
        m.add(rock((11.5 + math.cos(a) * i * 0.7, 0.5 + math.sin(a) * i * 0.7, 1.3 - i * 0.12), (3.2, 3, 2.6), i, detail=1), "#3a3436", tris=20)
    m.tris = 480


def CoalKiln(m):
    """A clay kiln like a beehive, 9 high, wood being burnt to coal; embers show at its foot"""
    m.add(lathe([(5.4, -3), (5.2, 2), (4.3, 5.2), (2.4, 7.7), (1.1, 8.6), (0.8, 8.0), (0, 7.9)], sides=12), "#b0755a", top="#d8a47c", low="#6a4334", sharp=60)
    for i in range(9):
        a = i * math.tau / 9 + 0.2
        m.add(box((math.cos(a) * 5.3, math.sin(a) * 5.3, 0.2), (1.4, 3.2, 2.1), 0, (0, 0, math.degrees(a))), "#7e4636", top="#b87850")
    m.glow(sheet([(-1.0, 5.75, 0.3), (1.0, 5.75, 0.3), (0.8, 5.5, 2.3), (-0.8, 5.5, 2.3)], [(3, 2, 1, 0)], 0.8), EMBER)
    m.tris = 230


def Hearth(m):
    """A giant's fireplace, 62 across: a ring of boulders round a bowl of ash, two standing stones for his pot, a rune on one"""
    for i in range(10):
        a = i * math.tau / 10 + 0.2
        lump(m, (math.cos(a) * 26, math.sin(a) * 26, 2.5), (15 + 3 * math.sin(i * 2.7), 12, 13 + 3 * math.sin(i * 1.9)), 30 + i, 24, (0, 0, math.degrees(a) + 90), ROCK)
        m.parts[-1] = paint(m.parts[-1], ROCK, top=ROCK_TOP, low="#86604c", moss=MOSS_TOP, mossy=0.86, sharp=44)
    m.add(lathe([(24, 1.4), (15, 0.6), (6, 2.4), (0, 3)], sides=14), "#6a5650", top="#a08a7c", low="#4a3834", sharp=70)
    for s in (-1, 1):
        m.add(rock((s * 27, -6, 16), (12, 11, 46), 60 + s, cuts=16), ROCK, tris=70, top=ROCK_TOP, low="#86604c", moss=MOSS_TOP, mossy=0.8, sharp=44)
    m.tris = 440
    for (a, b), (c, d) in (((0, 16), (0, 27)), ((0, 26), (-3, 21)), ((0, 26), (3, 21))):
        m.glow(tube([(-27 + a, 0.3, b), (-27 + c, 0.3, d)], 0.6, 4), RUNE)


def GiantGate(m):
    """Two piers of great blocks and the stone laid over them, 92 high; the way through is 46 wide and 70 high"""
    rng = np.random.default_rng(5)
    for s in (-1, 1):
        z = -6
        for i in range(5):
            high = (19, 17, 16, 14, 13)[i]
            w = 24 - i * 1.4
            b = box((0, 0, 0), (w, 21 - i, high * 1.05), 2.6)
            b.V += rng.normal(0, 0.7, b.V.shape)
            b = b.moved((s * (34 + rng.uniform(-1.2, 1.2)), rng.uniform(-1, 1), z + high / 2), (0, 0, rng.uniform(-6, 6)))
            m.add(b, ROCK, tris=44, top=ROCK_TOP, low="#9a7058", moss=MOSS_TOP, mossy=0.84, sharp=30, seed=i)
            z += high - 0.4
    beam = box((0, 0, 0), (100, 22, 18), 3)
    beam.V += np.random.default_rng(3).normal(0, 0.8, beam.V.shape)
    m.add(beam.moved((1, 0, 79)), ROCK, tris=100, top=ROCK_TOP, low="#9a7058", moss=MOSS_TOP, mossy=0.7, sharp=40)
    m.tris = 520
    for x, lines in ((-15, (((0, -4), (0, 4)), ((0, 4), (4, 1)))), (0, (((-3, -4), (0, 4)), ((0, 4), (3, -4)))), (15, (((0, -4), (0, 4)), ((0, 0), (-4, 3))))):
        for (a, b), (c, d) in lines:
            for s in (-1, 1):
                m.glow(tube([(x + a, s * 10.6, 79 + b), (x + c, s * 10.6, 79 + d)], 0.7, 3), RUNE)


# ---- for the deeds


def FireBowl(m):
    """A stone bowl on a foot, 9 high and 12 across, coal in it: a signal fire. Dark until it is lit (Flame)"""
    m.add(lathe([(3.6, -2), (3.2, 1), (1.9, 2.4), (2.2, 4), (5.6, 6.4), (6.2, 8.6), (5.2, 8.8), (4.4, 7.4), (0, 7.2)], sides=10), ROCK, top=ROCK_TOP, low="#86604c", sharp=36)
    for i in range(4):
        m.add(rock((math.cos(i * 1.7) * 2, math.sin(i * 1.7) * 2, 7.8), (3.2, 3, 2.4), i, detail=1), "#3a3436", tris=12)
    m.tris = 200


def Flame(m):
    """A fire, 8 high; only a glow"""
    for i, (x, y, r, h) in enumerate(((-1.5, 0.3, 1.5, 5.4), (0.2, -0.3, 1.9, 8), (1.6, 0.4, 1.3, 5))):
        m.glow(lathe([(0, 0), (r, h * 0.22), (r * 0.62, h * 0.55), (0, h)], (x, y, 0), 5, (0, (i - 1) * 9, 0)), WARM if i == 1 else EMBER)


def SmokeHole(m):
    """A smoke hole of the Ember: a collar of cracked rock round a shaft, 24 across"""
    for i in range(7):
        a = i * math.tau / 7
        s = 8 + 2 * math.sin(i * 2.3)
        m.add(rock((math.cos(a) * 9.5, math.sin(a) * 9.5, 1), (s, s * 0.9, 6 + math.sin(i * 1.7) * 2), 40 + i, detail=2), STRATA[i % 3], tris=18, top="#d98a58", low="#6d2f24", sharp=40)
    m.add(lathe([(8, 1.6), (6, 0.5), (0, 0.4)], sides=8), "#2a1412")
    m.tris = 170


def Slab(m):
    """The stone that fell on it, 17 across, flat"""
    m.add(rock((0, 0, 1.4), (17, 15.5, 4.4), 3, cuts=18, detail=2), STRATA[2], tris=44, top="#d98a58", low="#8f3f2c", sharp=36)


def Shard(m):
    """A third of it, once a golem has stamped"""
    m.add(rock((0, 0, 1.2), (9, 6, 4), 8, cuts=14, detail=1), STRATA[2], tris=20, top="#d98a58", low="#8f3f2c", sharp=36)


def Bellows(m):
    """A board of the great bellows, 24 across and 1.6 thick, lies below and on top of the bag"""
    m.add(rough_(lathe([(0, 0), (11.6, 0), (12, 0.8), (11.6, 1.6), (0, 1.7)], sides=14), 5, 0.3, 1), "#8a6242", top="#b0865c", low="#63432b", sharp=40)


def Bag(m):
    """The leather between the boards, in two folds: 21 across, 6 high"""
    m.add(rough_(lathe([(9.4, 0), (10.6, 1.5), (9.0, 3), (10.6, 4.5), (9.4, 6)], sides=12), 5, 0.4, 2), "#96583c", top="#b87850", low="#6a3a2a", sharp=70)


# ---- used all over the world (server/World/Gather)


def Puff(m):
    """Steam or smoke, 4 across; made see-through in the game"""
    m.add(crown((0, 0, 0), (2, 2, 1.7), seed=4, lumps=7, lump=0.5, voxel=0.2), "#f4ece6", top="#ffffff", low="#d8ccc6", sharp=85, patchy=0.03)
    m.tris = 80
    m.shaded = 0.2


def Patch(m):
    """Bare earth, sand or ash where many have trodden: a dozen low spots with torn edges inside a round of 24, the ground itself between
    them. White: tint it"""
    rng = np.random.default_rng(8)
    spots = [(0.4, -0.3, 4.6)] + [(r * math.cos(a), r * math.sin(a), w) for a, r, w in ((0.3, 5.9, 3.0), (1.5, 6.4, 2.7), (2.5, 5.6, 3.3), (3.7, 6.6, 2.5), (4.6, 5.4, 3.1), (5.6, 7.2, 2.3), (0.9, 9.6, 1.7), (3.1, 9.9, 1.6), (4.2, 10.2, 1.3), (2.0, 10.0, 1.2))]
    for k, (x, y, w) in enumerate(spots):
        n = 9 if k == 0 else 8
        a = (np.arange(n) + rng.uniform(-0.3, 0.3, n)) * math.tau / n
        r = w * rng.uniform(0.62, 1.25, n)
        turn = rng.uniform(0.6, 1.0)
        V = [(x, y, 0.42)] + [(x + p * math.cos(q), y + p * math.sin(q) * turn, -0.42) for p, q in zip(r, a)]
        m.add(Mesh(V, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]), "#e8e0d2", top="#f6f0e4", low="#b8ad9a", patchy=0.3, sharp=80, seed=k)
    m.tris = 95
    m.shaded = 0


def Pots(m):
    """What came out of the kiln: five pots of red clay in a row along X, 15 long, no two alike"""
    for p, (x, y, tall, c) in enumerate(((-6.4, 0.5, 4.2, "#c07850"), (-3.4, -0.8, 2.8, "#d8b48a"), (-0.4, 0.6, 3.6, "#a85c3e"), (2.8, -0.5, 2.4, "#c89a5c"), (6, 0.4, 4.6, "#b86a48"))):
        r = tall * 0.44
        m.add(lathe([(0, 0), (r * 0.6, 0), (r, tall * 0.42), (r * 0.5, tall * 0.8), (r * 0.62, tall), (0, tall * 0.94)], (x, y, -0.1), 7), c, top="#e0b088", low="#84503a", seed=p, tris=40, sharp=70)
    m.tris = 110
    m.reach = 2
