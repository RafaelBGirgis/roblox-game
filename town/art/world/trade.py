"""The trade caravans: a covered ox wagon, those who walk with it, and the mark of a kingdom's market (TRADE.md)."""
# set: WorldTrade
from model import *

OAK, OAK_LOW, IRON, LINEN, LINEN_LOW = "#9a6c42", "#5c3d26", "#5a5550", "#efe4cb", "#bfae8c"
HIDE, HIDE_LOW, HORN = "#8a5a3a", "#5a3826", "#e6d9bb"
SKIN, WOOL, WOOL_LOW, BOOT = "#d9a57c", "#7a6a52", "#54483a", "#3d2f26"


def plank(at, size, turn=(0, 0, 0)):
    return box(at, size, 0.05, turn)


def Wagon(m):
    """The bed of the wagon with its load; 5.4 long, stands on wheels of radius 0.85 that are models of their own"""
    m.add(plank((0, 0, 1.15), (2.1, 5.2, 0.22)), OAK, low=OAK_LOW)
    for side in (-1, 1):
        for k in range(2):
            m.add(plank((side * 1.12, 0, 1.45 + k * 0.42), (0.13, 5.3, 0.36), (0, side * 7, 0)), OAK, low=OAK_LOW, seed=k)
        for y in (-2.3, 0, 2.3):
            m.add(plank((side * 1.2, y, 1.6), (0.14, 0.2, 1.1), (0, side * 7, 0)), OAK_LOW)
    for y in (-2.62, 2.62):
        m.add(plank((0, y, 1.6), (2.2, 0.13, 0.8)), OAK, low=OAK_LOW)
    # The pole between the oxen
    m.add(tube([(0, 2.4, 1.1), (0, 4.2, 1.2), (0, 6.3, 1.65)], 0.09, 5), OAK_LOW)
    m.add(plank((0, 6.2, 1.86), (2.5, 0.2, 0.18)), OAK)
    # What looks out at the back
    m.add(drum((-0.55, -2.0, 1.3), 0.42, 0.95, 0.38, 9, 0.05), "#8a5c38", low=OAK_LOW)
    m.add(ball((0.45, -2.05, 1.65), (0.5, 0.42, 0.48), 1), "#cbb084", low="#94794f")
    m.add(box((0.5, 2.0, 1.65), (0.8, 0.7, 0.7), 0.08, (0, 0, 8)), "#a87848", low=OAK_LOW)
    m.tris = 420


def Cover(m):
    """The linen over the hoops; white, so that the game can dye it"""
    V, T, rows, n = [], [], 9, 9
    for r in range(rows):
        y = -2.5 + 5.0 * r / (rows - 1)
        sag = 0.09 * (r % 2)
        out = 1.0 + (0.05 if r in (0, rows - 1) else 0)
        for i in range(n):
            a = math.pi * i / (n - 1)
            V.append(((1.2 - sag) * out * math.cos(a), y * (1 + 0.05 * math.sin(a)), 1.95 + (1.75 - sag) * math.sin(a) ** 0.8))
    for r in range(rows - 1):
        for i in range(n - 1):
            a = r * n + i
            T.append((a, a + n, a + n + 1, a + 1))
    m.add(sheet(V, T, 0.08), LINEN, low=LINEN_LOW, sharp=70, patchy=0.05)
    m.tris = 330


def Wheels(m):
    """An axle with its two wheels, the middle of the axle at 0"""
    m.add(tube([(-1.35, 0, 0), (1.35, 0, 0)], 0.11, 6), OAK_LOW)
    for side in (-1, 1):
        ring = [(side * 1.38, 0.76 * math.cos(a), 0.76 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)]
        m.add(tube(ring, 0.11, 5, close=False), OAK, low=None, patchy=0.05)
        m.add(ball((side * 1.4, 0, 0), (0.17, 0.2, 0.2), 1), IRON)
        for k in range(4):
            a = math.pi * k / 4
            m.add(plank((side * 1.38, 0, 0), (0.08, 1.5, 0.1), (math.degrees(a), 0, 0)), OAK_LOW)
    m.tris = 420


def Ox(m):
    legs = [tube([(x, y, 1.0), (x, y + 0.05, 0.5), (x, y, 0)], [0.21, 0.13, 0.15], 6) for x in (-0.36, 0.36) for y in (-0.85, 0.75)]
    body = fused([
        ball((0, -0.1, 1.5), (0.62, 1.3, 0.66), 3), ball((0, 0.75, 1.72), (0.52, 0.6, 0.62), 3), ball((0, 1.45, 1.75), (0.34, 0.5, 0.42), 3),
        ball((0, 1.95, 1.6), (0.27, 0.42, 0.3), 3), *legs], 0.075)
    m.add(body, HIDE, low=HIDE_LOW, top="#a57048", sharp=80, seed=3)
    m.add(ball((0, 2.3, 1.5), (0.2, 0.14, 0.17), 1), "#d9b398")
    for side in (-1, 1):
        m.add(tube(curve([(side * 0.2, 1.8, 1.92), (side * 0.6, 1.85, 2.0), (side * 0.72, 2.05, 2.4)], 5), np.linspace(0.09, 0.02, 5), 5), HORN)
        m.add(ball((side * 0.4, 1.62, 1.82), (0.2, 0.07, 0.1), 1), HIDE_LOW)
        m.add(ball((side * 0.23, 2.08, 1.72), 0.05, 1), "#1d1512")
    m.add(tube([(0, -1.35, 1.85), (0.05, -1.55, 1.4), (0, -1.5, 0.75)], [0.05, 0.04, 0.09], 4), HIDE_LOW)
    m.add(tube(curve([(-0.5, 1.05, 1.6), (0, 1.1, 1.05), (0.5, 1.05, 1.6), (0.35, 1.0, 2.25), (-0.35, 1.0, 2.25), (-0.5, 1.05, 1.6)], 12), 0.07, 5), OAK_LOW)
    m.tris = 620


def walker(m, coat, coat_low, hood):
    """2.2 tall, on the way with a long stride"""
    for x, y in ((-0.17, 0.2), (0.17, -0.22)):
        m.add(tube([(x, 0, 0.85), (x, y * 0.7, 0.42), (x, y, 0.05)], [0.15, 0.12, 0.11], 6), WOOL_LOW)
        m.add(box((x, y + 0.08, 0.08), (0.2, 0.36, 0.17), 0.05), BOOT)
    m.add(lathe([(0, 0.62), (0.4, 0.62), (0.33, 1.1), (0.3, 1.5), (0.12, 1.68), (0, 1.68)], sides=9), coat, low=coat_low, sharp=75)
    m.add(lathe([(0.35, 1.03), (0.36, 1.12), (0, 1.12)], sides=9), BOOT)
    m.add(ball((0, 0.03, 1.87), (0.22, 0.23, 0.25), 2), SKIN)
    m.add(ball((0, -0.05, 1.93), (0.27, 0.26, 0.29), 2), hood, low=coat_low, sharp=80)
    m.add(ball((0, 0.12, 1.86), (0.17, 0.16, 0.19), 1), SKIN)


def Drover(m):
    """Leads the oxen with a goad"""
    walker(m, WOOL, WOOL_LOW, "#8d5a3c")
    m.add(tube([(0.32, 0, 1.45), (0.46, 0.15, 1.15), (0.42, 0.42, 1.2)], 0.09, 5), WOOL)
    m.add(tube([(-0.32, 0, 1.45), (-0.44, -0.1, 1.1), (-0.4, 0.05, 0.85)], 0.09, 5), WOOL)
    m.add(tube([(0.44, 0.44, 0.1), (0.42, 0.42, 2.7)], 0.04, 4), OAK_LOW)
    m.tris = 330


def Guard(m):
    """Walks behind with a spear and a round shield"""
    walker(m, "#6d7078", "#45474e", "#8b8f98")
    m.add(tube([(0.32, 0, 1.45), (0.46, 0.1, 1.2), (0.42, 0.35, 1.25)], 0.09, 5), "#6d7078")
    m.add(tube([(0.44, 0.38, 0.05), (0.43, 0.36, 3.0)], 0.04, 4), OAK_LOW)
    m.add(lathe([(0, 0), (0.11, 0.05), (0, 0.42)], (0.43, 0.36, 3.0), 4), "#c9ccd2")
    m.add(drum((-0.5, 0.05, 1.2), 0.42, 0.08, sides=10, turn=(0, -90, 0)), OAK, low=OAK_LOW)
    m.add(ball((-0.6, 0.05, 1.2), 0.12, 1), IRON)
    m.tris = 340


def Pennant(m):
    """Flies over the wagon; white, so that it wears the colour of the kingdom it goes to"""
    m.add(sheet([(0, 0, 0), (0, -0.7, 0.05), (0, -1.5, -0.15), (0, -2.2, -0.35), (0, -1.5, -0.6), (0, -0.7, -0.8), (0, 0, -0.95)], [(0, 1, 5, 6), (1, 2, 4, 5), (2, 3, 4)], 0.07), "#ffffff", patchy=0)
    m.tris = 60


def Pole(m):
    m.add(tube([(0, 0, 0), (0, 0, 4.3)], 0.07, 5), OAK_LOW)
    m.add(ball((0, 0, 4.35), 0.14, 1), "#e2b64c")
    m.tris = 60


def Raft(m):
    """What carries a wagon and its oxen over water without a bridge; its deck lies at 0, 13 long, the wagon at its middle"""
    for k in range(5):
        m.add(tube([(-2.2 + k * 1.1, -4.4, -0.45), (-2.2 + k * 1.1, 8.4, -0.45)], 0.5, 6), "#86633f", low=OAK_LOW, seed=k)
    for y in (-3.6, 2, 7.6):
        m.add(plank((0, y, 0), (5.6, 0.7, 0.16)), OAK, low=OAK_LOW)
