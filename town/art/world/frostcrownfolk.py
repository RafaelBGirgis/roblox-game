"""Mittens and its people: huts in knitted hats, the Great Mitten, bobble hats and scarves, and the animals of the snow."""
# set: WorldFrostcrownFolk
from model import *

STONE = "MittenHut MittenSquare".split()  # rough stone in the game (Plaster), the rest is smooth

SLATE, SLATE_TOP, SLATE_LOW = "#b3bfd2", "#dde5ef", "#8593ae"
SNOW, SNOW_LOW = "#fbfdff", "#cfe0f4"
RED, RED_LOW, TEAL, GOLD, BLUE = "#e8503f", "#b8342c", "#40a8b0", "#f2b83c", "#4a9ddb"
WOOL, WOOL_LOW = "#ffffff", "#c9c4c4"  # to be tinted
WARM, INK, SKIN = "#ffd070", "#33303a", "#fbd6b4"
WOOD, WOOD_LOW = BARK, BARK_LOW


def snow(m, at, r, seed=0, tris=40):
    """A soft heap of snow, flat underneath"""
    b = ball(detail=2)
    b.V[:, 2] = np.where(b.V[:, 2] < 0, b.V[:, 2] * 0.3, b.V[:, 2])
    m.add(rough_(b, 0.6, 0.1, seed).moved(at, size=r), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=tris)


def knit(profile, sides=18, deep=0.05):
    """A knitted tube: every second line of stitches stands out"""
    k = lathe(profile, sides=sides)
    out = np.arctan2(k.V[:, 1], k.V[:, 0]) / (2 * math.pi) * sides
    k.V[:, :2] *= np.where(np.round(out).astype(int) % 2 == 0, 1 + deep, 1 - deep)[:, None]
    return k


def ribs(mesh, dark=0.84):
    """Darkens the inner lines of a painted knit"""
    r = np.hypot(mesh.V[:, 0], mesh.V[:, 1])
    for z in np.unique(np.round(mesh.V[:, 2], 3)):
        ring = np.abs(mesh.V[:, 2] - z) < 0.002
        mesh.C[ring & (r < r[ring].mean() - 1e-4)] *= dark
    return mesh


def fitted(corners, rng, seat):
    """One flat stone over a darker ground, from four corners"""
    P = np.asarray(corners, float)
    P = P + (P.mean(0) - P) * rng.uniform(0.08, 0.17, (4, 1))
    return paint(Mesh(P, [(0, 1, 2), (0, 2, 3)]), seat, patchy=0, sharp=20)


STONES = (SLATE, "#c6d1e1", "#d3dce9", "#a9b7ce")


def window(m, at, r, turn):
    """A round warm window in a wall; turn is the way it looks"""
    m.add(drum((0, 0, 0), r * 1.3, 0.22, sides=8, turn=(-90, 0, 0)).moved(at, (0, 0, turn)), WOOD, low=WOOD_LOW)
    m.glow(drum((0, 0.05, 0), r, 0.25, sides=8, turn=(-90, 0, 0)).moved(at, (0, 0, turn)), WARM)


# ---------------------------------------------------------------- Mittens


def MittenHut(m):
    """A round hut 6 wide with walls 3.7 tall, snow at its foot, on its brim and on the top of its hat, a bobble over all"""
    rng = np.random.default_rng(4)
    m.add(lathe([(2.95, -0.8), (2.95, 0.6), (2.75, 3.9)], sides=12), "#8794b0", low="#7482a0", patchy=0)
    levels = [(-0.1, 3.12), (1.2, 3.07), (2.4, 2.98), (3.6, 2.9)]
    for k, ((z0, r0), (z1, r1)) in enumerate(zip(levels, levels[1:])):
        for i in range(12):
            a, b = ((i + k % 2 * 0.5 + d) * math.pi / 6 for d in (0, 1))
            if math.sin((a + b) / 2) > 0.97 and k < 2:
                continue  # the door
            ring = [(r0 * math.cos(a), r0 * math.sin(a), z0), (r0 * math.cos(b), r0 * math.sin(b), z0), (r1 * math.cos(b), r1 * math.sin(b), z1), (r1 * math.cos(a), r1 * math.sin(a), z1)]
            m.add(fitted(ring, rng, STONES[int(rng.integers(4))]))
    m.add(box((0, 2.95, 1.15), (1.7, 0.4, 2.3), 0.1), WOOD, low=WOOD_LOW)
    m.add(drum((0, 2.76, 2.2), 0.85, 0.4, sides=8, turn=(-90, 0, 0)), WOOD)
    m.add(ball((0.45, 3.2, 1.2), 0.13, 1), GOLD, tris=10)
    window(m, (-2.8, 0.6, 2.1), 0.55, 78)
    window(m, (2.8, 0.6, 2.1), 0.55, -78)
    brim = lathe([(2.7, 3.35), (3.5, 3.4), (3.65, 3.85), (3.0, 4.3)], sides=12)
    m.add(rough_(brim, 1.2, 0.18, 4), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    for x, y, w in ((-2.2, 2.1, 1.1), (2.3, 2.0, 1.0), (1.4, -2.7, 1.5), (-1.9, -2.4, 1.3)):
        snow(m, (x, y, -0.1), (w * 1.1, w * 0.8, w * 0.75), int(w * 10), 18)
    for a in (0.95, 2.3):
        m.add(drum((3.4 * math.cos(a), 3.4 * math.sin(a), 3.5), 0.16, -0.9, 0, 4), "#bdf0fb", patchy=0)
    snow(m, (0.55, 0, 7.2), (1.55, 1.5, 0.95), 2, 40)
    m.add(rough_(ball((0.75, 0, 8.75), 1.05, 2), 0.5, 0.14, 2), SNOW, sharp=85, low=SNOW_LOW, tris=50)
    m.tris = 340


def MittenHat(m):
    """The knitted hat of MittenHut, to be tinted; stands at the hut's foot"""
    hat = knit([(3.2, 3.8), (3.3, 4.4), (3.15, 5.2), (2.75, 6.2), (1.9, 7.2), (0.7, 7.8)], 18)
    hat.V[:, 0] += 0.045 * np.clip(hat.V[:, 2] - 4, 0, None) ** 2
    m.add(ribs(paint(hat, WOOL, low=WOOL_LOW, patchy=0.05, sharp=40)))
    m.shaded = 0.2
    m.tris = 150


def GreatMitten(m):
    """The mitten that waves at the mountain, 63 tall: its palm to +Y, its thumb to +X, the lantern goes to 0, 3.9, 51.8"""
    base, joint = stones(fine(lathe([(0, -2), (5.2, -2), (5.0, 1.4), (3.6, 3.4), (2.6, 5.4), (0, 5.6)], sides=16), 0.5), 2.7, seed=5)
    m.add(base, SLATE, top=SLATE_TOP, low=SLATE_LOW, moss=SNOW, mossy=0.6, joint=joint, sharp=50, tris=100)
    m.add(tube(curve([(0, 0, 4), (0.5, 0, 16), (-0.3, 0, 28), (0, 0, 40)], 6), [1.35, 1.25, 1.15, 1.1, 1.1, 1.1], 7), WOOD, low=WOOD_LOW)
    cuff = knit([(0, 37.4), (6.0, 37.4), (6.7, 38.3), (6.8, 41.5), (6.2, 42.6)], 12, 0.04)
    cuff.V[:, 1] *= 0.56
    m.add(ribs(paint(cuff, SNOW, low=SNOW_LOW, patchy=0.03, sharp=50)))
    band = lathe([(6.6, 39.0), (7.3, 39.3), (7.3, 40.5), (6.6, 40.8)], sides=12)
    band.V[:, 1] *= 0.57
    m.add(band, TEAL)
    hand = fused([ball((0, 0, 47.5), (7.3, 3.2, 7)), ball((0, 0, 54.5), (7.4, 3.2, 8)), ball((7.0, 0, 47.5), (3.6, 2.6, 3.6)), ball((9.6, 0, 50.6), (2.9, 2.5, 3.8)), ball((11.0, 0, 53.2), (2.5, 2.3, 3.0))], 0.7, 3)
    m.add(rough_(hand, 4, 0.15, 1), RED, top="#ff7a62", low=RED_LOW, sharp=85, patchy=0.05, tris=200)
    for side in (1, -1):
        for turn in range(3):
            m.add(box((0, 0, 0), (9.4, 0.7, 0.95), 0).moved((0, side * 3.1, 51.8), (0, turn * 60, 0)), SNOW, patchy=0)
        for i in range(6 if side > 0 else 0):
            a = i * math.pi / 3
            m.add(box((0, 0, 0), (2.4, 0.6, 0.7), 0).moved((3.4 * math.cos(a), side * 3.1, 51.8 + 3.4 * math.sin(a)), (0, 90 - math.degrees(a), 0)), SNOW, patchy=0)
    snow(m, (-0.4, 0, 61.6), (4.4, 2.3, 1.5), 3, 40)
    snow(m, (11.1, 0, 55.6), (1.9, 1.7, 0.9), 4, 24)
    m.reach = 5
    m.tris = 645


def MittenSquare(m):
    """The paved round square, 15 wide; people walk at 0 and it goes 2.4 down"""
    rng = np.random.default_rng(6)
    m.add(lathe([(7.7, -2.4), (7.6, -0.3), (7.3, -0.1), (0, -0.1)], sides=16), "#8d9ab6", patchy=0)
    for count, r0, r1 in ((8, 1.2, 3.3), (12, 3.3, 5.3), (16, 5.3, 7.4)):
        for i in range(count):
            a, b = ((i + d) * 2 * math.pi / count for d in (0, 1))
            ring = [(r0 * math.cos(a), r0 * math.sin(a), 0), (r1 * math.cos(a), r1 * math.sin(a), 0), (r1 * math.cos(b), r1 * math.sin(b), 0), (r0 * math.cos(b), r0 * math.sin(b), 0)]
            m.add(fitted(ring, rng, STONES[int(rng.integers(4))]))
    for i in range(5):
        a = i * 1.3 + 0.4
        snow(m, (7.0 * math.cos(a), 7.0 * math.sin(a), -0.15), (1.7, 1.2, 0.5), i, 16)
    m.shaded = 0.3
    m.tris = 230


def Mitten(m):
    """Hangs from 0 on a line along X, 1.7 tall; to be tinted"""
    hand = fused([ball((0, 0, -1.0), (0.5, 0.2, 0.62)), ball((0.5, 0, -0.85), (0.2, 0.16, 0.34))], 0.08, 1)
    m.add(hand, WOOL, low=WOOL_LOW, sharp=85, patchy=0.03, tris=44)
    m.add(box((0, 0, -0.24), (0.92, 0.42, 0.42), 0.08), "#fff6e6", patchy=0)
    m.add(box((0, 0, 0.02), (0.14, 0.2, 0.34), 0), WOOD, patchy=0)
    m.shaded = 0.15
    m.tris = 80


def Yarn(m):
    """A ball of wool 2 wide on the ground with its loose end; to be tinted"""
    b = ball((0, 0, 0.95), 1, 2)
    b = paint(b, WOOL, low=WOOL_LOW, patchy=0.02, sharp=60)
    b.C *= np.where(np.sin((b.V[:, 2] * 0.8 + b.V[:, 0] * 0.6) * 8) > 0, 1, 0.8)[:, None]
    m.add(b, tris=70)
    m.add(tube([(0.7, 0.5, 0.2), (1.5, 0.9, 0.1), (1.7, 1.7, 0.1), (2.5, 1.8, 0.08)], 0.09, 3, False), WOOL)
    m.shaded = 0.25
    m.tris = 70


def WoolWheel(m):
    """Turns about X, 5 across: a spinning wheel with yarn on it, its middle at 0"""
    way = [(0, 2.3 * math.cos(a), 2.3 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)]
    m.add(tube(way, 0.2, 4, False), WOOD, low=WOOD_LOW)
    for k in range(3):
        m.add(box((0, 0, 0), (0.2, 4.5, 0.24), 0, (k * 60, 0, 0)), WOOD)
    for k, colour in enumerate((RED, GOLD, TEAL)):
        for turn in (0, math.pi):
            a = k * math.pi / 3 + math.pi / 6 + turn
            m.add(box((0, 0, 0), (0.62, 1.0, 0.62), 0.1).moved((0, 2.3 * math.cos(a), 2.3 * math.sin(a)), (math.degrees(a) + 90, 0, 0)), colour, tris=24)
    m.add(ball((0, 0, 0), 0.42, 1), GOLD, tris=20)
    m.shaded = 0.15
    m.tris = 200


def Woolly(m):
    """A bobble hat and a scarf for Head of WorldHomeFolk (its middle at 0, it looks to +Y), to be tinted"""
    hat = knit([(0.37, 0.06), (0.4, 0.2), (0.35, 0.36), (0.2, 0.52), (0, 0.56)], 8, 0.03)
    m.add(hat, WOOL, patchy=0.03, sharp=70)
    m.add(lathe([(0.37, 0.05), (0.44, 0.08), (0.44, 0.2), (0.37, 0.23)], sides=8), "#fff2e0", patchy=0)
    m.add(ball((0, 0, 0.66), 0.17, 1), "#ffffff", sharp=85, tris=20)
    m.add(lathe([(0.2, -0.44), (0.33, -0.4), (0.33, -0.27), (0.2, -0.22)], sides=8), WOOL, low=WOOL_LOW)
    m.add(box((0.15, 0.32, -0.56), (0.17, 0.09, 0.5), 0, (8, 6, 0)), WOOL, low=WOOL_LOW, patchy=0)
    m.shaded = 0.2
    m.tris = 130


def WoolSled(m):
    """A sled 5 long along Y, full of wool"""
    for side in (-1, 1):
        m.add(tube(curve([(side * 1.0, -2.3, 0.12), (side * 1.0, 1.4, 0.12), (side * 1.0, 2.5, 0.5), (side * 1.0, 2.6, 1.2)], 5), 0.13, 4), RED, low=RED_LOW)
    for y in (-1.6, -0.5, 0.6, 1.7):
        m.add(box((0, y, 0.62), (2.5, 0.85, 0.18), 0), WOOD, low=WOOD_LOW, top="#c08a58")
    for x, y, r, colour in ((-0.35, -1.0, 0.95, GOLD), (0.45, 0.45, 0.8, "#ec7896"), (-0.45, 1.3, 0.6, TEAL)):
        b = paint(ball((x, y, 0.65 + r * 0.9), r, 2), colour, patchy=0.02, sharp=70)
        b.C *= np.where(np.sin((b.V[:, 2] * 0.8 + b.V[:, 0] * 0.6) * 9) > 0, 1, 0.82)[:, None]
        m.add(b, tris=44)
    m.tris = 190


# ---------------------------------------------------------------- the animals of the snow, and the lost


def SnowDog(m):
    """A sled dog, 3.4 long and 2.9 tall, sitting; its feet at 0"""
    grey, white = "#8fa3c4", "#fbfcff"
    skin = fused([ball((0, -0.45, 0.85), (0.72, 0.85, 0.85), 2), ball((0, 0.2, 1.35), (0.62, 0.6, 0.85), 2), ball((0, 0.5, 2.25), (0.68, 0.62, 0.6), 2), ball((0, 1.1, 2.08), (0.3, 0.42, 0.27), 2), ball((0.32, 0.55, 0.5), (0.2, 0.24, 0.6), 2), ball((-0.32, 0.55, 0.5), (0.2, 0.24, 0.6), 2)], 0.14, 1)
    skin = paint(skin, grey, top="#a9bbd8", sharp=85, patchy=0.05)
    V = skin.V
    pale = (V[:, 1] > 0.45) & (V[:, 2] < 1.8) | (V[:, 1] > 0.82) & (np.abs(V[:, 0]) > 0.12) | (V[:, 1] > 1.0) | (V[:, 2] < 0.35)
    skin.C[pale] = linear(white)
    m.add(skin, tris=110)
    for side in (-1, 1):
        m.add(drum((side * 0.4, 0.35, 2.62), 0.24, 0.62, 0, 4, turn=(0, side * 12, 0)), grey, top=grey)
        m.add(box((side * 0.28, 1.06, 2.44), (0.16, 0.14, 0.22), 0), INK, patchy=0)
    m.add(ball((0, 1.52, 2.2), 0.13, 1), INK, tris=10, patchy=0)
    m.add(tube(curve([(0, -1.1, 0.6), (0, -1.75, 1.1), (0, -1.6, 1.9), (0, -1.05, 1.9)], 6), [0.22, 0.34, 0.38, 0.34, 0.26, 0.1], 4), white, low="#b9c8e2", sharp=85)
    m.add(lathe([(0.55, 0), (0.74, 0.06), (0.74, 0.28), (0.55, 0.34)], (0, 0.33, 1.55), 8, (-14, 0, 0)), RED, low=RED_LOW)
    m.tris = 240


def SnowHare(m):
    """3.2 long and 4.6 tall, looking to +Y; its feet at 0"""
    fur, blue = "#fbfdff", "#b4cbe8"
    skin = fused([ball((0, -0.5, 1.15), (1.15, 1.4, 1.15), 2), ball((0, 0.85, 2.15), (0.95, 0.95, 0.9), 2), ball((0, 0.4, 1.0), (0.85, 1.0, 0.95), 2)], 0.2)
    m.add(skin, fur, low=blue, sharp=85, patchy=0.03, tris=130)
    for side in (-1, 1):
        ear = paint(limb([(side * 0.36, 0.7, 2.8), (side * 0.52, 0.5, 3.7), (side * 0.72, 0.1, 4.6)], [0.2, 0.33, 0.1], 5, 4), fur, sharp=85, patchy=0)
        ear.C[ear.V[:, 2] > 4.1] = linear("#6f8fbe")
        m.add(ear)
        m.add(ball((side * 0.5, 1.6, 2.35), 0.16, 1), INK, tris=12, patchy=0)
        m.add(ball((side * 0.6, 0.9, 0.2), (0.32, 0.62, 0.22), 1), fur, tris=16)
    m.add(ball((0, 1.8, 2.1), 0.14, 1), "#f58f9c", tris=10, patchy=0)
    m.add(ball((0, -1.95, 1.2), 0.5, 1), "#ffffff", tris=20, sharp=85)
    m.tris = 220


def limb(points, radii, sides=8, count=9):
    return tube(curve(points, count), np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii), sides)


def FrostFinch(m):
    """A round little bird in a scarf, 6 across its wings, its middle near 0"""
    body = paint(rough_(ball((0, 0, 0), (1.05, 1.35, 1.0), 2), 1, 0.04), "#58b0ee", sharp=85, patchy=0.05)
    body.C[(body.V[:, 2] < -0.15) | (body.V[:, 1] > 0.95)] = linear("#fdf8ee")
    m.add(body, tris=80)
    for side in (-1, 1):
        wing = [(side * 0.7, 0.6, 0.25), (side * 1.9, 0.7, 0.75), (side * 3.0, -0.1, 1.05), (side * 1.9, -0.7, 0.7), (side * 0.7, -0.7, 0.25)]
        m.add(sheet(wing, [(0, 1, 3, 4), (1, 2, 3)], 0.12), "#3f8fdc", top="#7cc4f6")
        m.add(ball((side * 0.45, 1.12, 0.3), 0.15, 1), INK, tris=10, patchy=0)
    m.add(sheet([(0, -1.1, 0.1), (0.55, -2.4, 0.35), (-0.55, -2.4, 0.35)], [(0, 1, 2)], 0.12), "#3f8fdc")
    m.add(drum((0, 1.25, 0.08), 0.2, 0.55, 0, 4, turn=(-90, 0, 0)), "#ffa93c")
    m.add(lathe([(0.8, 0), (0.98, 0.05), (0.98, 0.3), (0.8, 0.35)], (0, 0.45, -0.02), 8, (-90, 0, 0)), RED, low=RED_LOW)
    m.add(sheet([(0.5, 0.5, -0.8), (0.85, 0.4, -0.7), (0.95, -1.1, -0.95), (0.55, -1.0, -1.05)], [(0, 1, 2, 3)], 0.1), RED)
    m.shaded = 0.25
    m.tris = 170


def BlownSnow(m):
    """Soft lumps and two big flakes on the wind, 12 across, the middle at 0"""
    for i, (x, y, z, r) in enumerate([(0, 0, 0, 0.62), (4, 2, 1.5, 0.42), (-3, -3, -1, 0.5), (6, -2, -2, 0.55), (-5, 4, 2, 0.4)]):
        m.add(ball((x, y, z), (r * 1.25, r, r * 0.9), 1), SNOW, low=SNOW_LOW, sharp=85, patchy=0, tris=20)
    for x, y, z, tilt in ((1, -5, 3, 20), (-1.5, 1.5, 2.6, 65)):
        for k in range(3):
            m.add(box((0, 0, 0), (2.0, 0.2, 0.26), 0).moved((0, 0, 0), (0, k * 60, 0)).moved((x, y, z), (tilt, 0, tilt)), "#eaf7ff", patchy=0)
    m.shaded = 0.05
    m.tris = 120


def LostClimber(m):
    """One of the lost expedition with a flag, 5 tall, looking to +Y; the feet at 0"""
    m.add(lathe([(0, 0.35), (0.62, 0.35), (0.72, 0.8), (0.55, 1.55), (0.3, 1.9), (0, 1.95)], sides=8), RED, low=RED_LOW, sharp=70)
    for side in (-1, 1):
        m.add(box((side * 0.28, 0.1, 0.2), (0.4, 0.62, 0.42), 0.08), "#5a4452", tris=20)
    m.add(tube([(0.45, 0.1, 1.55), (0.85, 0.3, 1.5), (1.0, 0.35, 1.95)], [0.2, 0.18, 0.16], 5), RED)
    m.add(tube([(-0.45, 0.1, 1.5), (-0.85, 0.2, 1.1), (-0.8, 0.4, 0.8)], [0.2, 0.18, 0.16], 5), RED)
    m.add(ball((0, 0.05, 2.35), (0.62, 0.58, 0.58), 2), SKIN, sharp=85, patchy=0.02, tris=36)
    m.add(ball((0, 0.64, 2.28), 0.11, 1), "#f2a58c", tris=8, patchy=0)
    for side in (-1, 1):
        m.add(box((side * 0.22, 0.59, 2.42), (0.1, 0.08, 0.15), 0), INK, patchy=0)
    m.add(lathe([(0.45, 1.78), (0.66, 1.84), (0.64, 2.05), (0.45, 2.1)], sides=6), TEAL)
    m.add(knit([(0.63, 2.55), (0.68, 2.75), (0.55, 3.05), (0.28, 3.3), (0, 3.36)], 8, 0.02), GOLD, sharp=70, patchy=0.04)
    m.add(ball((0, 0, 3.5), 0.25, 1), SNOW, tris=20, sharp=85)
    m.add(box((0, -0.75, 1.3), (0.95, 0.6, 1.15), 0.15), WOOD, low=WOOD_LOW, tris=30)
    m.add(tube([(-0.65, -0.75, 1.98), (0.65, -0.75, 1.98)], 0.2, 5), BLUE)
    m.add(tube([(1.02, 0.38, 0.2), (1.05, 0.36, 5.0)], 0.07, 4), WOOD_LOW)
    m.add(sheet([(1.05, 0.36, 4.9), (1.7, 0.5, 4.75), (2.5, 0.3, 4.6), (1.7, 0.5, 3.95), (1.05, 0.36, 3.9)], [(0, 1, 3, 4), (1, 2, 3)], 0.08), BLUE, patchy=0)
    m.shaded = 0.3
    m.tris = 300


def GemGlint(m):
    """A bright gem with three sparks round it, its middle at 0"""
    m.add(lathe([(0, -1.4), (1.0, 0.25), (0.65, 0.85), (0, 0.95)], sides=6), "#c48cff", top="#eed8ff", low="#9a5cf0", sharp=15, patchy=0)
    for i in range(3):
        a = i * 2.1
        m.glow(lathe([(0, -0.5), (0.22, 0), (0, 0.5)], (2.4 * math.cos(a), 2.4 * math.sin(a), 0.5 * i - 0.5), 4), "#8cecff")
    m.shaded = 0.1
    m.tris = 40
