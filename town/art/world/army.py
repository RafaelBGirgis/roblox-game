"""The soldiers of a battle seen from high up (WAR.md, "Seen from above"): few, big shapes that can be told apart when they are thirty
pixels tall. Every man is two models on one foot: what is steel, wood and skin, and his Cloth in white, which the game dyes in the
colour of his side."""
# set: WorldArmy
from model import *

SKIN, STEEL, STEEL_LOW, IRON = "#f0bd92", "#dfe5ec", "#98a2ae", "#6b727c"
WOOD, WOOD_LOW, BOOT, HOSE, ROPE = "#b07a45", "#7c5230", "#5a4232", "#8d7a62", "#dcc07e"
WHITE, SHADE = "#ffffff", "#c4c4c8"


def legs(m, stride=0.16):
    for x, y in ((-0.24, stride), (0.24, -stride)):
        m.add(tube([(x, 0, 0.75), (x, y, 0.2)], [0.2, 0.18], 6), HOSE)
        m.add(box((x, y + 0.08, 0.13), (0.34, 0.52, 0.26), 0.08), BOOT)


def head(m):
    m.add(ball((0, 0.05, 2.12), (0.4, 0.4, 0.42), 2), SKIN, patchy=0)


def hand(m, x, y, z):
    m.add(ball((x, y, z), 0.15, 1), SKIN, patchy=0)


def coat(m, wide=0.56):
    """Tunic, shoulders and sleeves"""
    m.add(lathe([(0, 0.52), (wide + 0.06, 0.52), (wide - 0.06, 1.05), (wide, 1.5), (wide * 0.62, 1.78), (0, 1.8)], sides=10), WHITE, low=SHADE, sharp=70, patchy=0)
    for side in (-1, 1):
        m.add(ball((side * wide * 0.95, 0, 1.5), (0.26, 0.27, 0.25), 1), WHITE, patchy=0)


def sleeves(m, right, left):
    for side, to in ((1, right), (-1, left)):
        m.add(tube([(side * 0.55, 0, 1.46), to], [0.18, 0.15], 6), WHITE, low=SHADE, patchy=0)


def spear(m, tall, x=0.72, y=0.34):
    m.add(tube([(x, y, 0.15), (x, y, tall)], 0.065, 5), WOOD, low=WOOD_LOW)
    m.add(lathe([(0, 0), (0.17, 0.12), (0, 0.62)], (x, y, tall), 4), STEEL, patchy=0)


def Spears(m):
    legs(m)
    head(m)
    m.add(lathe([(0.52, 0), (0.44, 0.1), (0.4, 0.34), (0.2, 0.56), (0, 0.62)], (0, 0.02, 2.2), 10), STEEL, low=STEEL_LOW, sharp=60, patchy=0)
    hand(m, 0.72, 0.34, 1.35)
    spear(m, 3.5)
    m.add(ball((-0.5, 0.66, 1.25), 0.17, 1), STEEL, patchy=0)
    m.add(lathe([(0.62, 0), (0.62, 0.1), (0.54, 0.12), (0.54, 0)], (-0.5, 0.48, 1.25), 12, (-90, 0, 0)), STEEL, patchy=0)
    m.tris = 420


def SpearsCloth(m):
    coat(m)
    sleeves(m, (0.72, 0.32, 1.35), (-0.55, 0.4, 1.25))
    m.add(drum((-0.5, 0.5, 1.25), 0.56, 0.1, 0.5, 12, 0, (-90, 0, 0)), WHITE, patchy=0)
    m.add(ball((0, -0.05, 2.88), (0.1, 0.34, 0.2), 1), WHITE, patchy=0)
    m.tris = 260


def Archers(m):
    legs(m)
    head(m)
    hand(m, -0.62, 0.66, 1.5)
    hand(m, 0.34, 0.5, 1.5)
    bow = curve([(-0.62, 0.3, 0.45), (-0.62, 0.78, 0.95), (-0.62, 0.86, 1.5), (-0.62, 0.78, 2.05), (-0.62, 0.3, 2.55)], 9)
    m.add(tube(bow, 0.075, 5), WOOD, low=WOOD_LOW)
    m.add(tube([(-0.62, 0.3, 0.45), (-0.62, 0.3, 2.55)], 0.025, 3), "#fff6df", patchy=0)
    m.add(drum((0.28, -0.52, 1.5), 0.19, 1.0, sides=7, turn=(0, 18, 0)), WOOD, low=WOOD_LOW)
    for x in (0.38, 0.52):
        m.add(ball((x, -0.52, 2.08), (0.08, 0.08, 0.16), 1), "#fff6df", patchy=0)
    m.tris = 380


def ArchersCloth(m):
    coat(m, 0.5)
    sleeves(m, (0.34, 0.46, 1.5), (-0.6, 0.6, 1.5))
    # A hood with a point behind; the face looks out
    hood = lathe([(0.5, -0.36), (0.5, 0.0), (0.38, 0.34), (0.12, 0.66), (0, 0.72)], (0, -0.1, 2.14), 10, (14, 0, 0))
    m.add(hood, WHITE, low=SHADE, sharp=70, patchy=0)
    m.tris = 260


def Climbers(m):
    legs(m, 0.26)
    head(m)
    m.add(ball((0, -0.03, 2.3), (0.43, 0.43, 0.33), 2), "#7a4b2a", patchy=0.05)
    hand(m, 0.7, 0.4, 1.6)
    hand(m, -0.7, 0.4, 1.3)
    # Two hatchets and a coil of rope
    for x, z in ((0.7, 1.6), (-0.7, 1.3)):
        m.add(tube([(x, 0.4, z - 0.4), (x, 0.5, z + 0.85)], 0.07, 5), WOOD, low=WOOD_LOW)
        m.add(box((x, 0.72, z + 0.66), (0.12, 0.52, 0.42), 0.04), STEEL, patchy=0)
    ring = [(0.42 * math.cos(a), -0.52, 1.3 + 0.42 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)]
    m.add(tube(ring, 0.14, 5, close=False), ROPE, patchy=0)
    m.tris = 400


def ClimbersCloth(m):
    coat(m, 0.52)
    sleeves(m, (0.7, 0.36, 1.55), (-0.7, 0.36, 1.28))
    band = [(0.44 * math.cos(a), 0.44 * math.sin(a), 2.24) for a in np.linspace(0, 2 * math.pi, 11)]
    m.add(tube(band, 0.09, 4, close=False), WHITE, patchy=0)
    m.tris = 230


def Shield(m):
    legs(m)
    head(m)
    m.add(lathe([(0.5, -0.4), (0.5, 0.15), (0.36, 0.42), (0, 0.5)], (0, 0, 2.2), 10), STEEL, low=STEEL_LOW, sharp=50, patchy=0)
    m.add(box((0, 0.47, 2.2), (0.6, 0.12, 0.12), 0.02), "#33373d", patchy=0)
    spear(m, 2.9)
    hand(m, 0.72, 0.34, 1.35)
    m.add(box((-0.3, 0.72, 1.25), (1.24, 0.1, 1.86), 0.04), STEEL, patchy=0)
    m.tris = 360


def ShieldCloth(m):
    coat(m, 0.62)
    m.add(box((-0.3, 0.8, 1.25), (1.02, 0.12, 1.64), 0.04), WHITE, patchy=0)
    m.tris = 200


def Hammer(m):
    legs(m)
    head(m)
    m.add(ball((0, 0.26, 1.92), (0.32, 0.24, 0.32), 1), "#c06a2f", patchy=0.05)
    hand(m, 0.62, 0.42, 1.35)
    m.add(tube([(0.62, 0.42, 0.5), (0.66, 0.42, 2.9)], 0.08, 5), WOOD, low=WOOD_LOW)
    m.add(box((0.67, 0.42, 2.95), (0.5, 1.1, 0.56), 0.08), IRON, patchy=0)
    m.tris = 330


def HammerCloth(m):
    coat(m, 0.64)
    sleeves(m, (0.62, 0.38, 1.35), (-0.66, 0.25, 1.05))
    m.add(lathe([(0.44, 0), (0.4, 0.26), (0, 0.38)], (0, -0.03, 2.3), 9), WHITE, low=SHADE, patchy=0)
    m.tris = 220


def Flag(m):
    """A squad's colours; white. Its pole stands at 0"""
    V, T, n = [], [], 6
    for i in range(n):
        y = -1.0 * i / (n - 1) * 1.7
        w = 0.1 * math.sin(i * 1.5)
        V += [(w, y, 0.0 + 0.04 * i), (w, y, -1.1 - 0.0 * i)]
    for i in range(n - 1):
        a = i * 2
        T.append((a, a + 1, a + 3, a + 2))
    V[-2:] = [(V[-2][0], -1.7, 0.1), (V[-1][0], -1.7, -1.0)]
    m.add(sheet(V, T, 0.08), WHITE, patchy=0, sharp=80)
    m.tris = 60
