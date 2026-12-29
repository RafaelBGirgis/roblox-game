"""Who lives on the Windy Downs: the flock and its dog, the people of Breathlee, and the breath of the sleeper that one can see."""
# set: WorldDownsFolk
from model import *

WOOL, WOOL_TOP, WOOL_LOW = "#cfc2a6", "#e6dbc1", "#8c7e66"
DARK = "#4b4038"
TIMBER = "#7d5a3c"
SKIN = "#d8a883"


def limb_mesh(a, b, r0, r1, sides=6):
    a, b = np.array(a, float), np.array(b, float)
    way = (b - a) / np.linalg.norm(b - a)
    return tube([a - way * r0 * 0.6, a, (a + b) / 2, b, b + way * r1 * 0.7], [r0 * 0.6, r0, (r0 + r1) / 2 * 0.95, r1, r1 * 0.5], sides)


def sheep(m, grazing, seed):
    """4 long: a broad fleece, a dark face and thin dark legs"""
    neck, nose = ((0, 1.75, 1.75), (0, 2.45, 0.75)) if grazing else ((0, 1.7, 3.15), (0, 2.6, 3.1))
    parts = [ball((0, -0.5, 2.25), (0.98, 1.65, 0.98), 3), ball((0, 0.75, 2.35), (0.85, 0.8, 0.9), 2), ball((0, -1.7, 2.3), (0.75, 0.6, 0.8), 2)]
    parts.append(limb_mesh((0, 1.0, 2.5), neck, 0.68, 0.45))
    m.add(rough_(fused(parts, 0.17, 2), 0.42, 0.13, seed), WOOL, top=WOOL_TOP, low=WOOL_LOW, tris=130, sharp=80, patchy=0.12)
    m.add(limb_mesh(neck, nose, 0.4, 0.25, 5), DARK, sharp=80)
    for x in (-1, 1):
        ear = np.array(neck) + (x * 0.35, 0.1, 0.12)
        m.add(tube([ear, ear + (x * 0.6, -0.05, -0.12)], [0.17, 0.04], 3, False), DARK, sharp=80)
        for y in (-1.55, 0.75):
            m.add(tube([(x * 0.5, y, 1.7), (x * 0.5, y, -0.05)], [0.24, 0.14], 4, False), DARK, sharp=80)
    m.tris, m.shaded = 230, 0.35


def Sheep(m):
    sheep(m, False, 1)


def SheepGrazing(m):
    sheep(m, True, 2)


def SheepDog(m):
    """2.6 long, black and white, low on its legs, watching"""
    body = [ball((0, -0.3, 1.0), (0.42, 0.95, 0.42), 2), ball((0, 0.55, 1.08), (0.45, 0.45, 0.48), 2), limb_mesh((0, 0.7, 1.15), (0, 1.15, 1.6), 0.36, 0.3), ball((0, 1.3, 1.72), (0.32, 0.36, 0.3), 2), limb_mesh((0, 1.4, 1.66), (0, 1.85, 1.56), 0.2, 0.13)]
    coat = rough_(fused(body, 0.11, 1), 0.3, 0.05, 2)
    out = paint(coat, "#3a332e", top="#57493d", low="#2a2420", sharp=80)
    white = (coat.V[:, 1] > 0.45) & (coat.V[:, 2] < 1.3) | (np.abs(coat.V[:, 0]) < 0.12) & (coat.V[:, 1] > 1.2)
    out.C[white] = linear("#e2d8c4")
    m.add(out, tris=110)
    m.add(tube([(0, -1.1, 1.1), (0, -1.7, 0.75), (0, -2.1, 0.85)], [0.14, 0.2, 0.05], 4), "#3a332e", sharp=80)
    for x in (-1, 1):
        m.add(tube([(x * 0.17, 1.15, 1.9), (x * 0.26, 1.1, 2.2)], [0.13, 0.02], 3), "#2a2420")
        for y, c in ((-0.9, "#3a332e"), (0.55, "#e2d8c4")):
            m.add(tube([(x * 0.24, y, 0.9), (x * 0.24, y, -0.04)], [0.17, 0.1], 4), c, sharp=80)
    m.tris, m.shaded = 180, 0.3


def person(m, tunic, hood, tool, stride=0.12, skirt=False):
    """2.5 tall: hose, a belted tunic, a hood; tool: crook, scythe, basket or none"""
    if not skirt:
        for x, s in ((-0.17, stride), (0.17, -stride)):
            m.add(tube([(x, 0, 1.0), (x, s * 1.6, 0.0)], [0.16, 0.12], 4), "#5a4836", sharp=70)
    m.add(lathe([(0, 0.0 if skirt else 0.7), (0.5 if skirt else 0.42, 0.02 if skirt else 0.72), (0.31, 1.25), (0.38, 1.72), (0.18, 1.98)], sides=7), tunic, sharp=70, low="#4a3c2c")
    m.add(lathe([(0.33, 1.2), (0.36, 1.27), (0.33, 1.34)], sides=7), "#3e2c1e")
    m.add(ball((0, 0.09, 2.2), (0.21, 0.21, 0.25), 1), SKIN, tris=24, sharp=80)
    m.add(ball((0, -0.05, 2.25), (0.27, 0.26, 0.3), 1), hood, tris=30, sharp=80)
    m.add(tube([(0, -0.04, 2.02), (0, -0.06, 1.8)], [0.3, 0.45], 6, False), hood, sharp=80)
    hands = ((-0.32, 0.5, 1.3), (0.32, 0.5, 1.3)) if tool == "basket" else ((-0.42, 0.42, 1.35), (0.5, 0.35, 1.45))
    for x, h in zip((-0.36, 0.36), hands):
        m.add(tube([(x, 0, 1.78), h], [0.14, 0.09], 4), tunic, sharp=70)
    if tool == "crook":
        m.add(tube(curve([(0.55, 0.38, 0), (0.52, 0.38, 2.2), (0.5, 0.42, 2.9), (0.5, 0.75, 3.05), (0.5, 0.85, 2.75)], 7), 0.06, 3), TIMBER)
    if tool == "scythe":
        m.add(tube([(0.55, -0.3, 2.3), (0.3, 1.0, 0.8), (0.25, 1.5, 0.15)], 0.06, 3), TIMBER)
        m.add(tube(curve([(0.25, 1.5, 0.15), (-0.5, 1.75, 0.15), (-1.2, 1.5, 0.15)], 5), [0.1, 0.1, 0.08, 0.06, 0.02], 3), "#9aa0a0")
    if tool == "basket":
        m.add(lathe([(0, 1.0), (0.36, 1.0), (0.48, 1.38), (0.2, 1.52), (0, 1.55)], (0, 0.62, 0), 7), "#b8935a", top="#ead9b4", low="#7a5c34")
    m.tris, m.shaded = 190, 0.3


def Shepherd(m):
    person(m, "#a9764a", "#d2bd90", "crook")


def Reaper(m):
    person(m, "#5f7286", "#b9a27a", "scythe")


def Weaver(m):
    person(m, "#8a4f3c", "#dccfae", "basket", skirt=True)


def Miller(m):
    person(m, "#77804a", "#6e4636", None)


def BreathStreak(m):
    """A streak of his breath, 40 long to the front, low and thin. Shown almost clear"""
    for i, (x, z, long) in enumerate(((-2.4, 0.4, 34), (0.6, 1.8, 40), (3.0, 0.0, 28))):
        t = np.linspace(0, 1, 8)
        y = (t - 0.5) * long + i * 2
        up = z + 0.9 * np.sin(t * 5.2 + i)
        side = x + 0.8 * np.sin(t * 4 + i * 2)
        wide = 0.75 * np.sin(np.pi * t) ** 0.7
        V = np.r_[np.c_[side - wide, y, up], np.c_[side + wide, y, up + 0.25]]
        T = [q for k in range(7) for q in ((k, k + 1, k + 9), (k, k + 9, k + 8), (k, k + 9, k + 1), (k, k + 8, k + 9))]
        m.parts.append(Mesh(V, T, np.tile(linear("#fffdf2"), (16, 1)), np.full(16, 80.0)))
    m.tris, m.shaded = 100, 0
