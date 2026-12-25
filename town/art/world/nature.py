"""Trees, bushes, rocks and flowers that every region uses."""
# set: WorldNature
from model import *

BARK, LEAF, SUNNY, DEEP = "#7b5236", "#4f8a35", "#a6cb52", "#2f5f33"


def trunk(m, points, r, tris=70, colour=BARK, roots=4, spread=1.0):
    m.add(tube(curve(points, 6), np.linspace(r, r * 0.55, 6), 7), colour, tris=tris, low="#4c3324", top=None)
    for i in range(roots):
        a = i * 2 * math.pi / roots + 0.4
        out = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([out * r * 0.4 + (0, 0, r * 1.3), out * r * 1.25 + (0, 0, r * 0.45), out * r * 2.1 * spread + (0, 0, -0.1)], [r * 0.5, r * 0.38, r * 0.1], 5), colour, low="#4c3324")


def Oak(m):
    trunk(m, [(0, 0, -0.5), (0.3, 0.1, 4), (0.1, 0.2, 9), (0.2, 0, 13)], 1.35)
    m.add(tube(curve([(0.2, 0.1, 6), (2.2, 0.5, 8.4), (3.6, 0.8, 11)], 5), np.linspace(0.6, 0.35, 5), 6), BARK)
    m.add(tube(curve([(0.1, 0.1, 7), (-2.0, -0.6, 9), (-3.2, -1.0, 12)], 5), np.linspace(0.55, 0.3, 5), 6), BARK)
    for at, r, seed in (((0.2, 0, 16.6), (6.2, 5.9, 4.9), 1), ((4.6, 0.9, 13.2), (3.9, 3.7, 3.0), 2), ((-4.4, -1.1, 13.8), (4.1, 3.9, 3.2), 3), ((0.6, 3.9, 13.4), (3.5, 3.2, 2.6), 4), ((0.2, -4.0, 13.0), (3.6, 3.2, 2.6), 5)):
        m.add(crown(at, r, seed), LEAF, tris=190 if seed == 1 else 110, sharp=88, top=SUNNY, low=DEEP)
    m.tris = 1000


def Pine(m):
    trunk(m, [(0, 0, -0.5), (0.1, 0, 5), (0, 0, 12)], 1.0, tris=50, roots=3)
    for i in range(5):
        z, r = 4.2 + i * 3.7, 5.4 - i * 0.98
        skirt = lathe([(0, 0.6), (r * 0.72, -0.15), (r, -1.0), (r * 0.93, -0.4), (r * 0.5, 2.0), (r * 0.16, 4.7), (0, 5.0)], (0.12 * (-1) ** i, 0.1, z), 14)
        a = np.arctan2(skirt.V[:, 1], skirt.V[:, 0])
        out = np.hypot(skirt.V[:, 0], skirt.V[:, 1]) / r
        skirt.V[:, 2] -= 0.55 * np.cos(a * 7 + i) * np.clip(out, 0, 1) ** 2
        m.add(rough_(skirt, 2.0, 0.25, i), "#2f6b45", sharp=60, top="#7fae58", low="#1f4a38")
    m.tris = 760


def Birch(m):
    m.add(tube(curve([(0, 0, -0.5), (0.5, 0.2, 5), (0.1, 0, 11), (0.6, 0.1, 17)], 8), np.linspace(0.75, 0.3, 8), 7), "#ece4d4", low="#a5957f")
    for i, z in enumerate((2.2, 4.4, 6.9, 9.0)):
        m.add(ball((0.45 * math.cos(i * 2) + 0.3, 0.6 * math.sin(i * 2 + 1), z), (0.42, 0.22, 0.2), 1), "#5b4c42")
    for at, r, seed in (((0.6, 0, 18.5), (3.3, 3.2, 4.4), 1), ((2.0, 0.9, 14.6), (2.6, 2.4, 2.6), 2), ((-1.7, -0.8, 14.0), (2.7, 2.5, 2.8), 3)):
        m.add(crown(at, r, seed + 10), "#86b840", tris=170, sharp=88, top="#d3dd62", low="#5b8b38")
    m.tris = 640


def Bush(m):
    m.add(crown((0, 0, 1.5), (2.4, 2.1, 1.9), 21), LEAF, tris=150, sharp=88, top=SUNNY, low=DEEP)
    m.add(crown((1.8, 0.7, 1.0), (1.5, 1.4, 1.2), 22), LEAF, tris=80, sharp=88, top=SUNNY, low=DEEP)
    m.tris = 230


def BigRock(m):
    a = fused([rock((0, 0, 2.6), (9, 7.4, 7.6), 3), rock((4.2, 1.2, 1.2), (5, 4.6, 4), 5), rock((-3.6, -1.6, 0.9), (4.4, 4, 3.2), 6)], 0.22, 1)
    m.add(a, "#a08e78", top="#cdbb9c", low="#6f6052", moss="#7da23f", mossy=0.72)
    m.tris = 420


def Rock(m):
    m.add(rock((0, 0, 0.7), (3.2, 2.6, 2.2), 8), "#a08e78", top="#cdbb9c", low="#6f6052", moss="#7da23f", mossy=0.8)
    m.tris = 130


def Flowers(m):
    rng = np.random.default_rng(4)
    for i in range(11):
        a, r = i * 2.4, 0.42 * math.sqrt(i) * 1.5
        x, y, h = r * math.cos(a), r * math.sin(a), rng.uniform(0.9, 1.7)
        m.add(tube([(x, y, -0.1), (x + 0.1, y, h)], 0.06, 3, False), "#5c9440")
        m.add(lathe([(0, h), (0.42, h + 0.22), (0.3, h + 0.05), (0, h + 0.12)], (x + 0.1, y, 0), 6), "#ffffff", patchy=0)
    for i in range(9):
        a = i * 0.7
        m.add(sheet([(0, 0, 0), (0.25, 0.9, 0.5), (0, 1.7, 0.25), (-0.25, 0.9, 0.5)], [(0, 1, 2, 3)], 0.05).moved((math.cos(a), math.sin(a), 0), (0, 0, i * 77)), "#6aa544")
    m.tris = 420


def Tuft(m):
    rng = np.random.default_rng(9)
    for i in range(9):
        lean, tall = rng.uniform(0.3, 1.0), rng.uniform(1.5, 2.8)
        blade = Mesh([(-0.16, 0, 0), (0.16, 0, 0), (0.12, lean * 0.4, tall * 0.6), (-0.12, lean * 0.4, tall * 0.6), (0, lean, tall)], [(0, 1, 2), (0, 2, 3), (3, 2, 4), (2, 1, 0), (3, 2, 0), (4, 2, 3)])
        m.add(blade.moved((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0), (0, 0, i * 40)), "#6fa33c", top="#b9d158", low="#46772f")
    m.shaded = 0.2
    m.tris = 80
