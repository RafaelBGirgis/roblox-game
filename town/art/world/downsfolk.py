"""Hatsoff and its people: houses and mills in thatched hats, the Great Hatstand, hats of every kind, kites with tails, fluffy
sheep, hares, thistledown and what the Long Gust carries. White things are tinted in the game."""
# set: WorldDownsFolk
from model import *

WALL, WALL_LOW = "#fff6e2", "#dcc79c"
WOOD, WOOD_TOP, WOOD_LOW = "#b07e50", "#d8a874", "#7a5434"
STRAW, STRAW_TOP, STRAW_LOW = "#f2c858", "#ffeaa0", "#c8923a"
RED, BLUE, GOLD, GREEN, PURPLE = "#ee5f50", "#4a9ad8", "#ffc648", "#66bd78", "#a274dc"
WHITE, SHADE = "#ffffff", "#d4d0c8"
LIT = "#ffde8c"


def limb(points, radii, sides=6, count=6):
    return tube(curve(points, count), np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii), sides)


def wood(m, mesh, **how):
    m.add(mesh, WOOD, **{**dict(top=WOOD_TOP, low=WOOD_LOW, sharp=35), **how})


def curled(mesh, rim, amount, turn=0.0):
    """Lifts a hat's brim at two sides and lets it hang before and behind"""
    out = mesh.copy()
    x, y = out.V[:, 0], out.V[:, 1]
    r = np.hypot(x, y)
    out.V[:, 2] += amount * np.clip((r / rim - 0.5) * 2, 0, None) ** 1.5 * np.cos(2 * (np.arctan2(y, x) - turn))
    return out


def straws(mesh, seed=0, amount=0.16, many=9):
    """Streaks from the middle outwards, as straw lies"""
    a = np.arctan2(mesh.V[:, 1], mesh.V[:, 0])
    mesh.C = np.clip(mesh.C * (1 + amount * np.sin(a * many + seed + np.hypot(mesh.V[:, 0], mesh.V[:, 1]) * 0.6))[:, None], 0, 1)
    return mesh


def double(points, faces, thick=0.1):
    """Like sheet, but only its two sides: half the triangles"""
    P = np.asarray(points, float)
    T = [(f[0], f[i], f[i + 1]) for f in faces for i in range(1, len(f) - 1)]
    one = Mesh(P, T)
    N = one.normals() * thick / 2
    return merged(Mesh(P + N, T), Mesh(P - N, [t[::-1] for t in T]))


def ribbon(points, half, thick=0.08, across=(0, 0, 1)):
    """A band through the points, `half` wide to both sides of them"""
    P, H = np.asarray(points, float), np.broadcast_to(np.asarray(half, float), len(points))
    A = np.asarray(across, float)
    V = np.concatenate([[p + A * h, p - A * h] for p, h in zip(P, H)])
    return double(V, [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) for i in range(len(P) - 1)], thick)


# ---------------------------------------------------------------- houses


def door(m, y, s=1.0):
    """A round-headed door in a wooden frame; `y` is where the wall is"""
    wood(m, box((0, y, 1.25 * s), (2.1 * s, 0.5, 2.5 * s), 0))
    wood(m, drum((0, y - 0.25, 2.4 * s), 1.05 * s, 0.5, sides=8, turn=(-90, 0, 0)))
    m.add(box((0, y + 0.2, 1.2 * s), (1.5 * s, 0.3, 2.4 * s), 0), BLUE, top="#8cc8f4", low="#3474ac")
    m.add(drum((0, y + 0.02, 2.35 * s), 0.75 * s, 0.34, sides=8, turn=(-90, 0, 0)), BLUE, top="#8cc8f4")
    m.add(ball((0.45 * s, y + 0.42, 1.3 * s), 0.15, 1), GOLD, tris=10, patchy=0)


def HatHouse(m):
    """A round whitewashed house, 6.4 wide and 4.8 high to where its hat sits"""
    wall = lathe([(3.35, 0), (3.3, 1.2), (3.05, 3.4), (3.2, 5.0)], sides=12)
    m.add(rough_(wall, 2.4, 0.14, 3), WALL, low=WALL_LOW, top=None, patchy=0.05, sharp=60)
    m.add(rough_(lathe([(3.75, -0.8), (3.8, 0.35), (3.2, 0.85)], sides=12), 1.1, 0.25, 5), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.75, sharp=30)
    door(m, 3.15)
    m.add(box((0, 3.95, 0.05), (2.4, 1.3, 0.4), 0), ROCK_TOP, low=ROCK_LOW)
    for a in (-1.9, 1.9):  # shuttered windows where no light is hung
        turn = dict(turn=(0, 0, -math.degrees(a)))
        m.add(box((0, 2.98, 3.0), (2.4, 0.4, 1.35), 0).moved(**turn), BLUE, low="#3474ac")
        m.add(box((0, 3.1, 3.0), (1.1, 0.4, 1.15), 0).moved(**turn), "#ffe9b4", patchy=0)
    m.tris = 270


def HatRoof(m):
    """A thatched straw hat, 11 across; its foot lies on the wall. A little crooked, with a dent in the crown"""
    n = 16
    hat = lathe([(3.0, -0.35), (5.2, -1.0), (5.5, -0.62), (4.4, 0.1), (3.2, 0.62), (2.9, 2.6), (2.1, 3.6), (0, 3.2)], sides=n)
    r = np.hypot(hat.V[:, 0], hat.V[:, 1])
    k = np.round(np.arctan2(hat.V[:, 1], hat.V[:, 0]) / (2 * math.pi / n)).astype(int)
    rim = r > 5
    hat.V[rim, :2] *= (1 + 0.075 * np.where(k[rim] % 2 == 0, 1, -1))[:, None]
    hat.V[rim, 2] -= 0.16 * np.where(k[rim] % 2 == 0, 1, -1)
    hat = curled(hat, 5.5, 0.42, 0.4)
    m.add(straws(paint(bent(rough_(hat, 2.0, 0.16, 4), 0.35, 3.6), STRAW, top=STRAW_TOP, low=STRAW_LOW, sharp=45, patchy=0.12), 1, 0.17))
    m.shaded = 0.3
    m.tris = 236


def HatBand(m):
    """The ribbon of HatRoof with its bow and a feather; white"""
    m.add(lathe([(3.38, 0.6), (3.2, 1.5), (2.9, 1.52)], (0.03, 0, 0), 14), WHITE, low=SHADE, patchy=0.03, sharp=60)
    side = np.array((3.2, 0.5, 1.0))
    for k in (-1, 1):
        m.add(ribbon([side, side + (0.35, k * 0.9, 0.35), side + (0.2, k * 1.7, 0.1)], [0.12, 0.55, 0.5], 0.14), WHITE, patchy=0)
        m.add(ribbon([side, side + (1.2, k * 0.5, -0.9), side + (2.2, k * 0.8, -1.0), side + (3.0, k * 1.0, -2.1)], [0.16, 0.3, 0.34, 0.42], 0.1, (0, 1, 0)), WHITE, low=SHADE, patchy=0)
    m.shaded = 0.15
    m.tris = 110


def MillHouse(m):
    """A small mill that is somebody's home: 8.6 to where its hat sits, the axle's end at (0, 4.8, 7)"""
    foot, joint = stones(fine(lathe([(0, -0.8), (3.75, -0.8), (3.7, 0.6), (3.3, 2.0), (0, 2.0)], sides=16), 0.4), 1.5, seed=3)
    m.add(foot, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=70)
    wall = lathe([(3.1, 1.6), (2.65, 4.6), (2.35, 8.8)], sides=12)
    m.add(rough_(wall, 2.6, 0.12, 6), WALL, low=WALL_LOW, top=None, patchy=0.05, sharp=60)
    door(m, 3.25)
    wood(m, lathe([(2.6, 4.4), (3.2, 4.85), (2.5, 5.05)], sides=12))
    wood(m, tube([(0, 1.0, 7.0), (0, 4.8, 7.0)], 0.4, 5))
    for a in (-1.5, 1.5):
        turn = dict(turn=(0, 0, -math.degrees(a)))
        wood(m, box((0, 2.52, 6.4), (1.25, 0.3, 1.35), 0).moved(**turn))
        m.add(box((0, 2.66, 6.4), (0.85, 0.2, 0.95), 0).moved(**turn), "#ffe9b4", patchy=0)
    m.tris = 325


def HatSails(m):
    """Turns about X, which is the way it looks: four sails of patched cloth, 5 long"""
    m.add(lathe([(0, -0.5), (0.5, -0.45), (0.55, 0.3), (0, 0.85)], sides=6, turn=(0, 90, 0)), RED, top="#ff9478", patchy=0)
    for i in range(4):
        turn = dict(turn=(i * 90, 0, 0))
        wood(m, tube([(0.1, 0, 0), (0.1, 0, 5.0)], [0.17, 0.1], 3).moved(**turn))
        cloth = [(0.15, 0.1, 1.2), (0.5, 1.5, 1.4), (0.5, 1.75, 4.6), (0.15, 0.1, 4.9), (-0.25, 0.95, 3.0)]
        m.add(double(cloth, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.1).moved(**turn), RED if i % 2 else "#fff8e6", low=None, patchy=0.06, sharp=70)
        for z in (4.75,):
            wood(m, box((0.22, 0.85, z), (0.14, 1.8, 0.16), 0, (0, 0, 0)).moved(**turn))
    m.shaded = 0.2
    m.tris = 150


# ---------------------------------------------------------------- hats


def FeltHat(m):
    """2 across, the brim's underside at 0; white, its band darker"""
    hat = lathe([(0, 0), (1.0, 0.08), (0.62, 0.17), (0.51, 0.62), (0.36, 0.78), (0, 0.66)], sides=10)
    m.add(curled(hat, 1.0, 0.14), WHITE, low=SHADE, patchy=0.04, sharp=50)
    m.add(lathe([(0.65, 0.17), (0.59, 0.36)], sides=10), "#8a7f86", patchy=0)
    m.shaded = 0.25
    m.tris = 112


def StrawHat(m):
    """For the Head of WorldHomeFolk, whose middle is at 0: a broad straw hat with a red band to be seen from afar"""
    hat = lathe([(0, 0.12), (0.78, 0.05), (0.4, 0.2), (0.34, 0.42), (0, 0.55)], sides=10)
    m.add(straws(paint(curled(hat, 0.78, 0.07, 0.5), STRAW, top=STRAW_TOP, low=STRAW_LOW, sharp=50), 0, 0.1))
    m.add(lathe([(0.45, 0.2), (0.4, 0.33)], sides=10), RED, patchy=0)
    m.shaded = 0.2
    m.tris = 84


def MayorHat(m):
    """The biggest hat: 20 across, its brim's underside at 0, plum with a golden band and a feather"""
    hat = lathe([(0, 0), (9.6, 0.2), (10, 0.9), (5.8, 1.3), (5.3, 6.6), (5.7, 9.0), (4.8, 10.0), (0, 9.2)], sides=14)
    m.add(bent(rough_(curled(hat, 10, 1.1, 0.3), 5, 0.4, 2), 1.4, 10), PURPLE, top="#c8a0f4", low="#7c50b4", sharp=55, patchy=0.06)
    m.add(bent(lathe([(6.25, 1.3), (6.0, 3.5), (5.3, 3.6)], sides=14), 1.4, 10), GOLD, top="#ffe48e", low="#e0a030", patchy=0)
    m.add(box((0.1, 5.95, 2.4), (2.4, 0.5, 2.2), 0.15), "#fff2c0", patchy=0)
    quill = curve([(-5.4, 1.5, 2.2), (-7.0, 1.0, 6.5), (-7.6, -0.6, 10.5), (-10.4, -2.0, 13.4)], 6)
    m.add(ribbon(quill, [0.2, 1.1, 1.5, 1.5, 1.1, 0.1], 0.25, (0, 1, 0)), "#fffaf0", low="#ffd0a0", patchy=0.03, sharp=70)
    m.shaded = 0.3
    m.tris = 230


# ---------------------------------------------------------------- the square


def tips():
    """Where the hats hang on the Great Hatstand, as in client/Hamlets/Downs: (level, start, tip)"""
    for level in (1, 2, 3):
        high, reach = 56 * (0.3 + 0.62 * level / 3.6), 56 * (0.3 - 0.045 * level)
        for peg in (1, 2, 3):
            a = (peg + level * 0.5) * math.pi * 2 / 3
            yield level, np.array((0, 0, high)), np.array((math.cos(a) * reach, -math.sin(a) * reach, high + reach * 0.35))


def GreatStand(m):
    """A hatstand 56 tall with nine arms and rooms in its trunk"""
    foot, joint = stones(fine(lathe([(0, -1.5), (6.3, -1.5), (6.1, 0.9), (4.9, 2.2), (3.8, 2.9), (0, 2.9)], sides=18), 0.8), 3.0, seed=2)
    m.add(foot, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=110)
    trunk = lathe([(4.4, 2.4), (3.3, 6), (2.7, 14.6), (2.3, 27), (1.9, 37), (1.4, 47), (0.9, 57), (0, 57.5)], sides=8)
    m.add(rough_(trunk, 4, 0.2, 2), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=45, patchy=0.15)
    for z, r, c in ((14.6, 3.1, RED), (26, 2.75, BLUE), (36, 2.35, GOLD), (46, 1.9, GREEN)):
        m.add(lathe([(r, z - 0.8), (r - 0.1, z + 0.8)], sides=8), c, patchy=0)
    for level, start, tip in tips():
        out = tip - start
        flat = np.array((out[0], out[1], 0))
        m.add(limb([start, start + flat * 0.5 + (0, 0, -0.6), start + flat * 0.93 + (0, 0, out[2] * 0.45), tip + (0, 0, 0.6)], [1.15, 0.9, 0.7, 0.5], 4, 5), WOOD, top=WOOD_TOP, low=None, sharp=60)
    m.add(drum((0, 2.9, 5.0), 1.15, 0.9, sides=8, turn=(-90, 0, 0)), WOOD_LOW)
    m.add(box((0, 3.5, 3.9), (2.3, 1.0, 2.6), 0.1), RED, top="#ff9478")
    for a, z, r in ((0.5, 10, 2.45), (-0.6, 19, 1.95), (2.7, 11, 2.45), (3.5, 22, 2.1)):
        m.glow(drum((math.sin(a) * r, math.cos(a) * r, z), 0.8, 0.5, sides=6, turn=(-90, 0, -math.degrees(a))), LIT)
    m.reach = 6
    m.tris = 530


def Windbreak(m):
    """A wicker hurdle 13 wide and 2.4 high along X with straw piled behind it (-Y)"""
    for i in range(5):
        x = -6.2 + i * 3.1
        wood(m, tube([(x, 0, -0.6), (x + 0.1 * (-1) ** i, 0, 2.7 + 0.2 * (i % 2))], [0.24, 0.17], 3))
    for k in range(4):
        pts = [(-6.6 + 13.2 * i / 6, 0.22 * (-1) ** (i + k), 0.45 + k * 0.58 + 0.05 * math.sin(i * 2 + k)) for i in range(7)]
        m.add(ribbon(pts, 0.25, 0.16), "#d8a45c" if k % 2 else "#eac07c", low=None, patchy=0.1)
    pile = lathe([(0, -0.3), (1.7, -0.3), (1.4, 0.7), (0.7, 1.5), (0, 1.8)], sides=8)
    for x, s in ((-2.0, 1.2),):
        m.add(straws(paint(rough_(pile, 0.8, 0.2, int(x)).moved((x, -1.3, 0), size=(1.5 * s, 0.8, s)), STRAW, top=STRAW_TOP, low=STRAW_LOW, sharp=40), 0, 0.1))
    m.shaded = 0.3
    m.tris = 170


# ---------------------------------------------------------------- kites


def KiteSail(m):
    """7 wide and 9.6 high, its cross at 0, face to +Y: four bowed panels, two of them deeper in colour; white"""
    up, down, wide = 4.0, 5.6, 3.5

    def at(u, v, sx, sz):
        # u goes out along the cross spar, v along the spine; the edge between them is drawn in by the wind
        long = up if sz > 0 else down
        x, z = u * wide, v * long
        pull = 1 - 0.32 * u * v
        return (sx * x * pull, 1.0 * (1 - u * u) * (1 - 0.55 * v * v) - 0.2 + 0.25 * math.sin(math.pi * v) * u, sz * z * pull)

    for sx in (-1, 1):
        for sz in (-1, 1):
            ids, pts, faces = {}, [], []
            for i in range(4):
                for j in range(4 - i):
                    ids[i, j] = len(pts)
                    pts.append(at(i / 3, j / 3, sx, sz))
            for i in range(3):
                for j in range(3 - i):
                    faces.append((ids[i, j], ids[i + 1, j], ids[i, j + 1]))
                    if i + j < 2:
                        faces.append((ids[i + 1, j], ids[i + 1, j + 1], ids[i, j + 1]))
            m.add(double(pts, faces if sx == sz else [f[::-1] for f in faces], 0.1), WHITE if sx == sz else "#e2cfa8", patchy=0.02, sharp=80)
    m.add(tube([(0, 0.1, up), (0, 0.88, 0), (0, 0.1, -down)], 0.09, 3, False), "#7a5434", patchy=0)
    m.shaded = 0.1
    m.tris = 190


def KiteTail(m):
    """A waving tail that streams away to -Y from 0, 10 long, with four bows; white"""
    way = lambda t: np.array((0.7 * math.sin(t * 8.5) * t ** 0.5, -10 * t, 0.55 * math.sin(t * 6.3 + 0.4) - 0.2))
    m.add(tube([way(t) for t in np.linspace(0, 1, 9)], 0.08, 3, False), "#fff4d8", patchy=0)
    for i, t in enumerate((0.25, 0.48, 0.71, 0.95)):
        s, p = 0.95 - 0.12 * i, way(t)
        for k in (-1, 1):
            m.add(ribbon([p, p + (k * s * 0.6, 0.15, 0.25), p + (k * s, -0.1, 0.05)], [0.08, s * 0.5, s * 0.42], 0.08, (0, 0.7, 0.7)), WHITE if i % 2 else "#e2cfa8", patchy=0)
    m.shaded = 0.1
    m.tris = 190


def KiteLine(m):
    """A string from 0 to (0, 10, 10) that sags"""
    m.add(tube([(0, 10 * t, 10 * t - 4.4 * t * (1 - t)) for t in np.linspace(0, 1, 6)], 0.07, 3, False), "#fffaf0", patchy=0)
    m.shaded = 0
    m.tris = 36


# ---------------------------------------------------------------- animals


def FluffySheep(m):
    """A cloud on legs, 7 long and 6 high, looking to +Y; white wool, to be tinted a little"""
    rng = np.random.default_rng(4)
    puffs = [ball((0, -0.5, 3.4), (1.75, 2.35, 1.6), 2)]
    for i in range(15):
        z = 1 - 2 * (i + 0.5) / 15
        a, w = i * 2.39996, math.sqrt(1 - z * z)
        puffs.append(ball((1.6 * w * math.cos(a), -0.5 + 2.2 * w * math.sin(a), 3.4 + 1.35 * z), rng.uniform(0.8, 1.0), 2))
    puffs += [ball((0, -3.2, 3.9), 0.6, 1)]
    m.add(fused(puffs, 0.24, 1), "#fffcf4", top=WHITE, low="#e4d8c4", sharp=85, tris=90, patchy=0.04)
    face, pale = "#5c4a4c", "#7c686a"
    head = fused([ball((0, 2.6, 4.3), (0.85, 0.95, 0.95), 2), ball((0, 3.4, 3.85), (0.62, 0.75, 0.6), 2)], 0.2)
    m.add(head, face, top=pale, sharp=85, tris=36)
    m.add(rough_(ball((0, 2.35, 5.15), (0.95, 0.8, 0.65), 1), 0.5, 0.15, 1), WHITE, low="#efe6d6", sharp=85, tris=22)
    for x in (-1, 1):
        ear = [(x * 0.7, 2.4, 4.75), (x * 1.4, 2.5, 4.7), (x * 1.95, 2.55, 4.1)]
        m.add(ribbon(ear, [0.2, 0.36, 0.1], 0.14, (0, 0.9, 0.35)), face, top=pale, patchy=0)
        look = dict(turn=(-90, 0, -x * 38))
        m.add(drum((x * 0.5, 3.12, 4.68), 0.32, 0.22, sides=5, **look), WHITE, patchy=0)
        m.add(drum((x * 0.62, 3.3, 4.66), 0.16, 0.1, sides=4, **look), "#2a2226", patchy=0)
        for y in (-1.7, 0.9):
            m.add(tube([(x * 0.85, y, 0), (x * 0.8, y, 2.4)], [0.4, 0.3], 4, False), face, low="#3e3236")
    m.shaded = 0.3
    m.tris = 280


def Hare(m):
    """Sits 3.4 high, its ears to 5.6; looks to +Y"""
    fur, pale, dark = "#cf9c66", "#f0c894", "#a87444"
    skin = fused([ball((0, -0.45, 1.25), (1.0, 1.35, 1.15), 2), ball((0, 0.6, 1.75), (0.72, 0.75, 1.0), 2), ball((0, 0.95, 2.85), (0.66, 0.78, 0.66), 2), ball((-0.75, -0.6, 0.85), (0.5, 0.95, 0.85), 2), ball((0.75, -0.6, 0.85), (0.5, 0.95, 0.85), 2), ball((-0.75, 0.2, 0.25), (0.34, 1.0, 0.27), 2), ball((0.75, 0.2, 0.25), (0.34, 1.0, 0.27), 2)], 0.16)
    m.add(skin, fur, top=pale, low=dark, sharp=85, tris=100)
    m.add(ball((0, 1.12, 1.7), (0.42, 0.35, 0.7), 1), "#fff0d8", sharp=85, tris=20)
    for x in (-1, 1):
        ear = [(x * 0.28, 0.65, 3.2), (x * 0.45, 0.4, 4.4), (x * 0.68, -0.05, 5.2), (x * 0.82, -0.4, 5.8)]
        m.add(limb(ear, [0.16, 0.34, 0.26, 0.04], 4, 4), fur, top="#5a4030", low=pale, sharp=80)
        m.add(drum((x * 0.5, 1.28, 3.02), 0.18, 0.16, sides=5, turn=(-90, 0, -x * 55)), "#2a2226", patchy=0)
        m.add(tube([(x * 0.36, 1.0, 1.4), (x * 0.36, 1.3, 0.1)], [0.24, 0.22], 4, False), fur, low=pale)
    m.add(ball((0, 1.72, 2.8), 0.13, 1), "#f08a8a", tris=8, patchy=0)
    m.add(ball((0, -1.85, 1.2), 0.48, 1), WHITE, sharp=85, tris=24)
    m.shaded = 0.25
    m.tris = 270


def Thistledown(m):
    """A seed 1.6 long under a parasol of silk 2 across; its middle at 0"""
    m.add(lathe([(0, -1.5), (0.14, -1.2), (0.04, -0.6), (0.04, 0)], sides=4), "#c09a50", patchy=0)
    for i in range(9):
        a = i * 2 * math.pi / 9
        out = np.array((math.cos(a), math.sin(a), 0))
        side = np.array((-out[1], out[0], 0)) * 0.24
        m.add(double([(0, 0, 0), out * 0.9 + side + (0, 0, 0.55), out * 1.15 + (0, 0, 0.75 + 0.15 * (i % 2)), out * 0.9 - side + (0, 0, 0.55)], [(0, 1, 2, 3)], 0.05), "#fffdf6", patchy=0)
    m.shaded = 0
    m.tris = 130


# ---------------------------------------------------------------- the Long Gust


def Leaf(m):
    """10 long along X, bowed; white"""
    pts = [(-5, 0, 0), (-1.8, 2.5, 0.9), (2.4, 2.2, 0.8), (5, 0, -0.4), (2.4, -2.2, 0.8), (-1.8, -2.5, 0.9), (-1.8, 0, -0.1), (2.4, 0, -0.1)]
    m.add(sheet(pts, [(0, 6, 1), (1, 6, 7, 2), (2, 7, 3), (3, 7, 4), (4, 7, 6, 5), (5, 6, 0)], 0.3), WHITE, low=SHADE, patchy=0.08, sharp=20)
    m.shaded = 0
    m.tris = 40


def Gust(m):
    """A drawn line of wind, 100 wide along X, that ends in a curl and lies along the ground; glows"""
    for y0, z0, long, half in ((0, 0, 50, 0.8), (-5, 3.2, 34, 0.55)):
        pts = [(-long + 1.75 * long * t, y0 + 2.2 * math.sin(t * 7), z0 + 1.0 * math.sin(t * 5)) for t in np.linspace(0, 1, 7)]
        x, y, z = pts[-1]
        r = long * 0.075
        pts += [(x + r * math.sin(a) * (1 - a / 9), y, z + r - r * math.cos(a) * (1 - a / 9)) for a in (1.1, 2.2, 3.3, 4.4)]
        n = len(pts)
        m.glow(tube(pts, half * np.sin(np.linspace(0.08, 2.4, n)) ** 0.6, 3), WHITE)
