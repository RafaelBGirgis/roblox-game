"""The shape of the land: rock faces and ledges that sit in steep slopes, banks, river stones and crest rocks."""
# set: WorldLand
from model import *

BEIGE = dict(colour="#b0957a", top="#dcc7a2", low="#836c59", moss="#86ad3e", crack="#5b4636", mossy=0.6)
SLATE = dict(colour="#6f7a8a", top="#96a2b1", low="#485261", moss="#f5f8fc", crack="#333b48", mossy=0.66)
RED = dict(colour="#b4583c", top="#d98a5c", low="#7e3a2c", moss="#c2a650", crack="#5a2a22", mossy=0.86)
TILT = 5.0
CORAL = dict(colour="#ead9c8", top="#fff4e4", low="#d99f98", moss="#86cdb4", crack="#b77f7c", mossy=0.7)


def face(blocks, seed, stone=7.5, voxel=0.62):
    """Rocks grown together and broken into fitted boulders. Front is +Y, the back lies in the hill."""
    rng = np.random.default_rng(seed)
    parts = []
    for at, size, s in blocks:
        turn = (rng.uniform(-TILT, TILT), rng.uniform(-TILT, TILT), rng.uniform(-2.5, 2.5) * TILT)
        parts.append(box(at, np.array(size) * 0.9, bevel=min(size) * 0.16, turn=turn, segments=2))
        parts.append(rock(at, np.array(size) * (0.8, 1.0, 0.86), s, cuts=22))
    m = fused(parts, voxel, 1)
    m = rough_(m, 10, 0.5, seed)
    return stones(m, stone, crack=0.2, bulge=0.08, seed=seed)


def banded(mesh, pale="#e6b98c", dark="#8c3f30"):
    """Layers of the Red Steps, slightly wavy"""
    z = mesh.V[:, 2] + 0.7 * np.sin(mesh.V[:, 0] * 0.23 + mesh.V[:, 1] * 0.31)
    wave = np.sin(z * 0.85) * 0.5 + 0.5
    out = mesh.copy()
    out.C = out.C + (linear(pale) - out.C) * np.clip((wave - 0.55) * 4, 0, 0.75)[:, None]
    out.C = out.C + (linear(dark) - out.C) * np.clip((0.3 - wave) * 4, 0, 0.6)[:, None]
    return out


WALL = [((0, -1, 8), (30, 15, 19), 1), ((-13, 0, 5.5), (15, 13, 13), 2), ((13, 1, 6), (14, 14, 15), 3), ((3, 3.5, 2.5), (16, 12, 7), 4), ((-5, -2, 15), (14, 11, 7), 5)]
PROW = [((0, 0, 12), (17, 15, 27), 11), ((-8, -1, 6), (13, 13, 15), 12), ((7, 2, 4.5), (12, 12, 11), 13), ((1.5, 5, 2), (10, 8, 6), 14), ((2, -2, 23.5), (11, 10, 7), 15)]
STEPS = [((-8, -4, 9), (24, 12, 20), 21), ((6, 1, 5), (26, 14, 12), 22), ((-2, 6, 2), (22, 10, 6.5), 23), ((14, -3, 11), (12, 11, 12), 24)]
BAND = [((0, 0, 4), (26, 13, 10), 31), ((-17, 1, 3), (16, 12, 8.5), 32), ((17, -1, 4.5), (17, 12, 11), 33), ((7, 4, 1.5), (13, 8, 4.5), 34)]
TEETH = [((-6, 0, 9), (12, 11, 21), 41), ((5, 1, 6.5), (11, 11, 15), 42), ((12, -1, 3.5), (9, 9, 9), 43), ((-13, 2, 3), (9, 9, 8), 44), ((0, 4, 1.5), (14, 8, 5), 45)]


def piece(m, blocks, seed, look, tris=470, lean=0.0, bands=False):
    mesh, joint = face(blocks, seed)
    if lean:
        mesh = bent(mesh, lean, 20)
    mesh = paint(mesh, joint=joint, seed=seed, sharp=40, **look)
    m.add(banded(mesh) if bands else mesh)
    m.tris = tris
    m.reach = 7


def CliffWall(m):
    piece(m, WALL, 1, BEIGE, 500)


def CliffProw(m):
    piece(m, PROW, 2, BEIGE, 480, lean=1.6)


def CliffSteps(m):
    piece(m, STEPS, 3, BEIGE, 480)


def CliffBand(m):
    piece(m, BAND, 4, BEIGE, 400)


def CliffTeeth(m):
    piece(m, TEETH, 5, BEIGE, 460, lean=-1.8)


def FrostWall(m):
    piece(m, WALL, 6, SLATE, 480)


def FrostProw(m):
    piece(m, PROW, 7, SLATE, 470, lean=1.6)


def FrostTeeth(m):
    piece(m, TEETH, 8, SLATE, 440, lean=-1.8)


def RedWall(m):
    piece(m, WALL, 9, RED, 480, bands=True)


def RedSteps(m):
    piece(m, STEPS, 10, RED, 470, bands=True)


def RedBand(m):
    piece(m, BAND, 11, RED, 380, bands=True)


def CoralWall(m):
    mesh, joint = face([((0, 0, 6), (22, 13, 15), 51), ((-10, 1, 4), (12, 11, 10), 52), ((9, 2, 3), (12, 10, 8), 53), ((3, -1, 12), (10, 9, 6), 54)], 12, stone=4.5)
    m.add(paint(rough_(mesh, 2.2, 0.35, 4), joint=joint * 0.6, seed=12, sharp=70, **CORAL))
    m.tris = 420
    m.reach = 6


def Ledge(m):
    """A shelf that sticks out of a slope, mossy on top"""
    mesh, joint = face([((0, 0, 1.5), (18, 11, 4.6), 61), ((-5, 2.5, -1.2), (10, 7, 4), 62), ((6, 1.5, -0.8), (8, 7, 3.4), 63)], 13, stone=4.5, voxel=0.5)
    m.add(paint(mesh, joint=joint, seed=13, sharp=40, **{**BEIGE, "mossy": 0.5}))
    m.tris = 300
    m.reach = 4


def Crest(m):
    """Rounded rocks for the top of a hill"""
    parts = [ball((0, 0, 2.2), (6.5, 5.5, 4.6), 3), ball((5.5, 1.5, 1.2), (4.2, 3.8, 3.2), 3), ball((-5.2, -1, 1.4), (4.4, 4, 3.4), 3), ball((1, 4.4, 0.8), (3.2, 2.8, 2.2), 2), ball((-1.5, -4.2, 0.7), (3, 2.6, 2), 2)]
    mesh, joint = stones(rough_(fused(parts, 0.42, 2), 4, 0.35, 7), 4.4, crack=0.1, bulge=0.05, seed=14)
    m.add(paint(mesh, joint=joint, seed=14, sharp=75, **{**BEIGE, "mossy": 0.5}))
    m.tris = 300
    m.reach = 4


def BankLip(m):
    """A grassy lip that hangs over the water (+Y), earth and roots under it. Its foot is the water line."""
    turf = fused([ball((x, 0.6 + 0.5 * math.sin(i * 2.1), 1.9 + 0.25 * math.cos(i * 1.7)), (2.9, 3.3 + 0.5 * math.sin(i), 1.0), 2) for i, x in enumerate((-6, -3.2, -0.4, 2.6, 5.6))], 0.3, 2)
    m.add(rough_(turf, 2, 0.15, 2), "#6fa23c", top="#a9d05c", low="#4f7f33", sharp=85, tris=130)
    earth = fused([rock((x, -1.0, 0.4), (5.2, 4.2, 3.4), 70 + i) for i, x in enumerate((-5.2, -1.6, 2.0, 5.4))], 0.34, 1)
    m.add(earth, "#8a6a4c", top="#a98a62", low="#4d3a2c", tris=110)
    for i, x in enumerate((-5.4, -2.2, 1.0, 4.4)):
        m.add(tube(curve([(x, 3.0, 1.9), (x + 0.3, 3.9, 1.3), (x + 0.1, 4.0, 0.3 - 0.3 * (i % 2))], 4), [0.34, 0.28, 0.08, 0.05], 4), "#86b848", low="#5c8f36")
    m.tris = 280
    m.reach = 2.5


def RiverStones(m):
    """Smooth stones in the shallows, wet and dark at the water line"""
    for i, (at, size) in enumerate((((0, 0, 0.7), (5.2, 4.2, 2.6)), ((4.2, 1.4, 0.3), (3.2, 2.8, 1.7)), ((-3.8, 1.8, 0.25), (3.0, 2.4, 1.5)), ((1.2, -3.4, 0.2), (2.6, 2.2, 1.3)), ((-2.6, -2.4, 0.1), (1.8, 1.6, 1.0)), ((6.4, -1.6, 0.1), (1.7, 1.5, 0.9)))):
        m.add(rough_(ball(at, (size[0] / 2, size[1] / 2, size[2] / 2), 2), 2, 0.12, i), "#9a9488", top="#d1c8b4", low="#4f5650", moss="#86ad3e", mossy=0.93, sharp=80, patchy=0.2, seed=i)
    m.tris = 230
    m.reach = 2


def StepStone(m):
    """One stepping stone: a flat top just over the water and a foot that goes down to the bed"""
    top = rock((0, 0, 0.1), (7.4, 6.6, 2.2), 81, cuts=20)
    foot = lathe([(0, -15), (2.6, -15), (2.9, -6), (3.2, -0.8), (0, -0.6)], sides=7)
    m.add(top, "#a79a86", top="#dccdb0", low="#565c55", moss="#86ad3e", mossy=0.9, tris=110)
    m.add(rough_(foot, 3, 0.3, 2), "#5d625a", low="#3c4644")
    m.tris = 150
    m.reach = 2
