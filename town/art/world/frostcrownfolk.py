"""Who lives at the Frostcrown and what stands about in the village under the hand: miners, ibex, hares, the miners' hall."""
# set: WorldFrostcrownFolk
from model import *
import frostcrown as F
from frostcrown import SNOW, SNOW_LOW, TIMBER, TIMBER_LOW, WARM

INK = "#15110e"


def folk(m, coat, tool=False, load=False):
    """2.5 tall, in a long coat with a hood"""
    for s in (-1, 1):
        m.add(box((s * 0.2, 0.05, 0.3), (0.26, 0.4, 0.75), 0), TIMBER_LOW, patchy=0)
    m.add(lathe([(0.54, 0.5), (0.42, 1.2), (0.28, 1.8), (0, 1.9)], sides=6), coat, sharp=60)
    m.add(ball((0, 0.04, 2.1), (0.33, 0.35, 0.38), 1), coat, sharp=88)
    m.add(ball((0, 0.2, 2.07), (0.21, 0.21, 0.25), 1), "#d9a786", tris=14, patchy=0, sharp=88)
    m.add(tube([(-0.36, 0, 1.6), (-0.3, 0.55, 1.15)], 0.13, 4, False), coat)
    m.add(tube([(0.36, 0, 1.6), (0.35, 0.6, 1.4)], 0.13, 4, False), coat)
    if tool:
        m.add(tube([(0.36, 0.62, 0.7), (0.36, 0.5, 2.5)], 0.06, 3, False), "#8f6a45", patchy=0)
        m.add(tube([(0.36, -0.1, 2.25), (0.36, 0.5, 2.5), (0.36, 1.1, 2.25)], [0.03, 0.1, 0.03], 4, False), "#5b6068", patchy=0)
    if load:
        m.add(lathe([(0.35, 0.9), (0.45, 1.9), (0, 1.9)], (0, -0.6, 0), 6), "#a5814f", sharp=40)
    m.tris = 130


def Miner(m):
    folk(m, "#5d6a74", tool=True)


def Porter(m):
    folk(m, "#8c4a37", load=True)


def Woman(m):
    folk(m, "#7a6a4c")


def ibex(m, down):
    """4 to the shoulder with horns bent back; it looks to the front, its feet at 0"""
    coat, belly, dark = "#85705a", "#b5a389", "#4a3b2f"
    head = np.array((0, 3.55, 1.2 if down else 5.35))
    body = [ball((0, 0, 3.25), (0.9, 1.95, 1.0), 2), ball((0, 1.25, 3.45), (0.84, 0.95, 1.12), 2), ball((0, -1.35, 3.35), (0.84, 0.95, 1.02), 2)]
    neck = tube([(0, 1.5, 3.8), (0, 2.5, head[2] * 0.5 + 2), head - (0, 0.2, 0.05)], [0.8, 0.58, 0.42], 8)
    skull = [ball(head, (0.4, 0.55, 0.42), 2), ball(head + (0, 0.62, -0.2), (0.27, 0.48, 0.28), 2)]
    m.add(fused(body + [neck] + skull, 0.16, 2), coat, tris=84, low=belly, top="#947d63", sharp=88)
    for s in (-1, 1):
        for y, back in ((1.35, 0.1), (-1.5, -0.3)):
            m.add(tube([(s * 0.45, y, 3.0), (s * 0.5, y + back, 1.6), (s * 0.48, y - back * 0.4, 0)], [0.42, 0.22, 0.17], 4, False), dark, top=coat, sharp=80)
        t = np.linspace(0, 1, 5)
        arch = np.stack([s * (0.2 + 0.32 * t), head[1] + 0.12 - 2.5 * t**0.9, head[2] + 0.3 + 1.9 * np.sin(0.05 + 2.7 * t)], -1)
        m.add(tube(arch, np.linspace(0.3, 0.06, 5), 4, False), "#6a5a49", patchy=0.05, sharp=25)
    m.add(lathe([(0, -0.9), (0.2, 0)], head + (0, 0.45, -0.35), 4), dark, patchy=0)
    m.shaded = 0.25
    m.tris = 250


def Ibex(m):
    ibex(m, False)


def IbexGrazing(m):
    ibex(m, True)


def SnowHare(m):
    """3.2 long and 4.6 tall, looking to +Y; its feet at 0"""
    fur, shade_ = "#eceff2", "#a9b4c2"
    skin = fused([ball((0, -0.5, 1.15), (1.05, 1.5, 1.1), 2), ball((0, 0.95, 2.1), (0.72, 0.85, 0.74), 2), ball((0, 0.4, 1.0), (0.8, 1.0, 0.95), 2)], 0.2)
    m.add(skin, fur, low=shade_, sharp=85, patchy=0.05, tris=60)
    for side in (-1, 1):
        ear = paint(tube([(side * 0.3, 0.75, 2.6), (side * 0.42, 0.4, 3.6), (side * 0.5, 0.0, 4.4)], [0.2, 0.3, 0.06], 4), fur, sharp=85, patchy=0)
        ear.C[ear.V[:, 2] > 4.0] = linear("#4a4a50")
        m.add(ear)
        m.add(ball((side * 0.55, 1.45, 2.3), 0.13, 1), INK, tris=8, patchy=0)
        m.add(ball((side * 0.5, 0.9, 0.2), (0.28, 0.6, 0.22), 1), fur, tris=12)
    m.tris = 170


# ---- the village


def Hall(m):
    """The miners' hall, 24 deep and 27 high with its lantern: a long roof over stone, and a lantern on the ridge that is seen from
    the road"""
    w, l, wall, ridge = 13, 22, 4.6, 17
    F.masonry(m, w, l, wall, 7, 6.6)
    steep, half = (ridge - wall) / (w / 2), w / 2 + 1.8
    for y in (l / 2 + 0.3, -l / 2 - 0.3):
        m.add(Mesh([(-w / 2 - 0.3, y, wall), (w / 2 + 0.3, y, wall), (0, y, ridge)], [(0, 2, 1) if y > 0 else (0, 1, 2)]), "#8a6547", low=TIMBER_LOW, sharp=20)
    for x in (-1, 1):
        m.add(F.plank((x * (w / 2 + 1.6), l / 2 + 1.7, wall - 1.6 * steep), (-x * 0.9, l / 2 + 1.7, ridge + 1.9), 0.8, 0.5), TIMBER, low=TIMBER_LOW, sharp=30)
    for k in (0.0, 0.34, 0.64):
        m.add(F.plank((-w / 2 * (1 - k) - 0.3, l / 2 + 0.45, wall + (ridge - wall) * k), (w / 2 * (1 - k) + 0.3, l / 2 + 0.45, wall + (ridge - wall) * k), 0.6), TIMBER, low=TIMBER_LOW, sharp=30)
    m.add(F.slab(half, ridge - steep * half, ridge, l + 3.6, 0.6), F.SLATE, low=F.SLATE_LOW, sharp=25, patchy=0.2)
    m.add(F.slab(half * 0.93, ridge + 0.55 - steep * half * 0.93, ridge + 0.55, l + 3.2, 1.3, 2, 4, 5), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    m.add(box((0, l / 2 + 0.3, 2.6), (4.6, 0.6, 5.4), 0), TIMBER_LOW, patchy=0)
    for s in (-1, 1):
        m.add(box((s * 0.95, l / 2 + 0.55, 2.3), (1.75, 0.3, 4.4), 0), "#80583a", low=TIMBER_LOW, sharp=30)
        F.window(m, (s * 4.5, l / 2 + 0.3, 2.7))
        F.window(m, (s * 1.7, l / 2 + 0.4, wall + 2.4), 0, 1.6, 2.2)
        for y in (-6, 6):
            F.window(m, (s * (w / 2 + 0.25), y, 2.8), -s * 90)
    m.add(box((0, l / 2 + 1.4, 0.1), (6, 2.4, 0.7), 0), F.WALL_TOP, sharp=30)
    # the lantern
    m.add(box((0, 0, ridge + 1.5), (3.4, 3.4, 4), 0), TIMBER, low=TIMBER_LOW, sharp=30)
    for x, y in ((-1.4, -1.4), (1.4, -1.4), (1.4, 1.4), (-1.4, 1.4)):
        m.add(box((x, y, ridge + 5), (0.4, 0.4, 3.4), 0), TIMBER, low=TIMBER_LOW, sharp=30)
    m.glow(box((0, 0, ridge + 5), (1.9, 1.9, 2.4), 0), WARM)
    m.add(lathe([(3.1, ridge + 6.4), (1.0, ridge + 8.8), (0, ridge + 10.4)], sides=4, turn=(0, 0, 45)), SNOW, low=SNOW_LOW, sharp=30)
    m.tris = 690


def Woodpile(m):
    for i in range(9):
        r, k = divmod(i, 3) if i < 3 else (1 + (i - 3) // 3, (i - 3) % 3)
        m.add(tube([(k * 1.5 - 1.5 + 0.4 * (r % 2), -1.4, 0.7 + r * 1.15), (k * 1.5 - 1.5 + 0.4 * (r % 2), 1.4, 0.7 + r * 1.15)], 0.7, 5), "#a07a52", low=TIMBER_LOW, sharp=40)
    m.add(ball((0, 0, 3.9), (2.6, 1.7, 0.6), 1), SNOW, sharp=88)
    m.tris = 140


def Fence(m):
    """6 long along X"""
    for x in (-2.8, 2.8):
        m.add(box((x, 0, 1.1), (0.4, 0.4, 2.8), 0, (x, 0, 4)), TIMBER, low=TIMBER_LOW, sharp=30)
    for z in (0.9, 1.8):
        m.add(box((0, 0.2, z), (6.2, 0.16, 0.32), 0, (0, 1.5, 0)), "#7f5c40", top=SNOW, sharp=30)
    m.tris = 60


def Snowflake(m):
    """Lumps of dry snow on the wind, 10 across, the middle at 0"""
    for i, (x, y, z, r) in enumerate([(0, 0, 0, 0.4), (4, 2, 1.5, 0.28), (-3, -3, -1, 0.34), (5, -2, -2, 0.36), (-5, 4, 2, 0.26)]):
        m.add(ball((x, y, z), (r * 1.25, r, r * 0.9), 1), SNOW, low=SNOW_LOW, sharp=85, patchy=0, tris=10)
    m.shaded = 0
    m.tris = 60
