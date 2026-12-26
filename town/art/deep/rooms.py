"""What stands in the special rooms of the mine, on every level: the coffer and its lid, the standing rune stone, and the
plate in the floor that strikes whoever stays on it.

    python3 art/deep/rooms.py [folder for pictures]     (from the town folder; writes the set DeepRoom)

All of it is cut from pale stone: the game tints it with the level's rock. The runes that glow are the game's own Neon
strokes, laid into the grooves cut here (client/Deep/Areas/Rooms.luau has the same numbers).
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, merge, mix, rgb, sm

os.environ["SCULPT_SOURCE"] = "art/deep/rooms.py"

PALE, WORN, DEEP = rgb(214, 210, 200), rgb(242, 238, 226), rgb(92, 90, 88)
BRONZE = rgb(206, 158, 88)


def cut_stone(c, bronze=None):
    """Dressed stone: lighter where hands wore the edges, dark in what was carved"""
    y = c.P[:, 1]
    C = np.broadcast_to(PALE, (len(y), 3)) * (0.94 + 0.12 * c.w)[:, None]
    C = mix(C, WORN, sm(0.55, 0.95, c.up) * 0.7)
    C = mix(C, DEEP, 1 - sm(0.25, 0.7, c.ao))
    if bronze is not None:
        C = mix(C, BRONZE * (0.85 + 0.25 * c.w)[:, None], bronze)
    return C


def coffer():
    """14 wide, 9 deep and 7.6 high, open above; a rune's groove in the middle of its front (z = -4.5)"""
    s = Sculpt((-8, -0.3, -5.4), (8, 8, 5.4), vox=0.24, seed=21)
    s.box((0, 0.8, 0), (7.6, 0.9, 5.1), r=0.35, k=0.1)
    s.box((0, 4, 0), (6.8, 3.4, 4.3), r=0.4, k=0.35)
    s.box((0, 7, 0), (7.2, 0.7, 4.7), r=0.3, k=0.2)
    for x in (-1, 1):
        for z in (-1, 1):
            s.box((x * 6.5, 4, z * 4.05), (0.85, 3.4, 0.75), r=0.3, k=0.15)
    # Hollow, for the glow that comes out when it is opened
    s.box((0, 5.6, 0), (5.7, 3.4, 3.3), r=0.3, k=0.2, cut=True)
    # The rune: a stave with two arms, and a small field on either side
    s.box((0, 3.9, -4.4), (0.34, 2.1, 0.45), r=0.1, k=0.1, cut=True)
    for y in (4.9, 3.3):
        s.box((0.8, y, -4.4), (0.3, 1.1, 0.45), r=0.1, k=0.1, cut=True, rot=(0, 0, -45))
    for x in (-1, 1):
        s.box((x * 3.8, 3.9, -4.6), (1.4, 1.7, 0.5), r=0.2, k=0.15, cut=True)
    s.lumps(0.12, 2.2)
    s.ell((7.4, 7.6, -4.6), (1.3, 0.9, 1.2), k=0.2, cut=True)
    s.ell((-7.6, 1.4, 5), (1, 1.2, 1), k=0.2, cut=True)
    s.cut_below(0)
    return s.mesh(tris=640, paint=lambda c: cut_stone(c), ao=0.6)


def lid():
    """15 wide and 10 deep, 2.8 high along its ridge; it lies on y = 0. Bands of bronze across it"""
    s = Sculpt((-8, -0.2, -5.6), (8, 3.2, 5.6), vox=0.24, seed=22)
    s.box((0, 0.7, 0), (7.6, 0.7, 5), r=0.3, k=0.1)
    s.box((0, 1.3, 0), (6.9, 0.85, 3.9), r=0.4, k=0.5)
    s.box((0, 1.9, 0), (6.1, 0.75, 1.9), r=0.4, k=0.7)
    for x in (-1, 1):
        s.box((x * 4.4, 0.95, 0), (0.6, 0.62, 5.25), r=0.2, k=0.1)
        s.box((x * 4.4, 1.55, 0), (0.6, 0.85, 4.1), r=0.25, k=0.2)
        s.box((x * 4.4, 2.15, 0), (0.6, 0.72, 2.1), r=0.25, k=0.2)
    s.lumps(0.1, 2.2)
    s.ell((-7.6, 1.2, 4.8), (1.1, 0.8, 1.3), k=0.2, cut=True)
    s.cut_below(0)

    def paint(c):
        x = np.abs(np.abs(c.P[:, 0]) - 4.4)
        return cut_stone(c, 1 - sm(0.55, 0.75, x))

    return s.mesh(tris=420, paint=paint, ao=0.5)


def stele():
    """A standing stone 21 high, its front dressed flat at z = -1.7, with three runes cut into it, on a step of stones"""
    s = Sculpt((-6.4, -0.3, -5.4), (6.4, 21.6, 5.4), vox=0.32, seed=23)
    s.ell((0, 0.4, 0), (6, 1.7, 5), k=0.3)
    for index in range(7):
        a = index / 7 * math.tau + 0.3
        s.ell((math.cos(a) * 4.7, 0.8, math.sin(a) * 3.9), (1.6, 1.5, 1.4), k=0.3)
    s.box((0, 10, 0.4), (3.7, 10, 2.2), r=1, k=0.6, rot=(0, 0, 1.5))
    s.ell((0.5, 19.4, 0.4), (3.3, 1.9, 2.1), k=0.9)
    s.box((3.6, 20.6, 0.4), (2.2, 1.9, 4), r=0.3, k=0.3, cut=True, rot=(0, 0, -32))
    s.lumps(0.4, 4.5)
    # Dressed flat in front, and a frame round the runes
    s.box((0, 11, -4.7), (6, 7.8, 3), r=0.2, k=0.3, cut=True)
    for y in (15.6, 6.8):
        s.box((0, y, -1.7), (0.3, 1.7, 0.5), r=0.1, k=0.1, cut=True)
    s.box((0.8, 16.2, -1.7), (0.28, 1.1, 0.5), r=0.1, k=0.1, cut=True, rot=(0, 0, -45))
    for x, y in ((-0.85, 0.85), (0.85, -0.85)):  # a diamond
        s.box((x, 11.2 + y, -1.7), (0.28, 1.35, 0.5), r=0.1, k=0.1, cut=True, rot=(0, 0, -45))
        s.box((x, 11.2 - y, -1.7), (0.28, 1.35, 0.5), r=0.1, k=0.1, cut=True, rot=(0, 0, 45))
    s.box((-0.8, 6.2, -1.7), (0.28, 1.1, 0.5), r=0.1, k=0.1, cut=True, rot=(0, 0, 45))
    s.cut_below(0)
    return s.mesh(tris=760, paint=lambda c: cut_stone(c), ao=0.6)


def plate():
    """A round plate in the floor, 19 across and 1 high, with a ring and a diamond cut into it"""
    s = Sculpt((-10, -0.2, -10), (10, 1.4, 10), vox=0.26, seed=24)
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    far = np.sqrt(X * X + Z * Z)
    s._join(q, (np.maximum(far - 9.3, np.abs(Y - 0.4) - 0.6) + 0 * X).astype(np.float32), 0.1, False)
    s._join(q, np.maximum(np.abs(far - 7) - 0.4, np.abs(Y - 1.1) - 0.45).astype(np.float32), 0.1, True)
    for x in (-1, 1):
        for z in (-1, 1):
            s.box((x * 2, 1.1, z * 2), (0.38, 0.45, 3.1), r=0.1, k=0.1, cut=True, rot=(0, -45 * x * z, 0))
    s.lumps(0.08, 2.6)
    s.ell((8.8, 1, 3), (1.6, 1, 1.4), k=0.2, cut=True)
    s.cut_below(0)
    return s.mesh(tris=460, paint=lambda c: cut_stone(c), ao=0.6)


MAKERS = {"RoomCoffer": coffer, "RoomLid": lid, "RoomStele": stele, "RoomPlate": plate}

if __name__ == "__main__":
    made = {name: make() for name, make in MAKERS.items()}
    if len(sys.argv) > 1:
        for name, mesh in made.items():
            print(name, len(mesh.T))
        shut = merge(made["RoomCoffer"], made["RoomLid"].moved((0, 7.7, 0)))
        row = [shut, made["RoomStele"].moved((20, 0, 0)), made["RoomPlate"].moved((-22, 0, 0))]
        look(f"{sys.argv[1]}/rooms.png", *row, eye=(-0.25, 0.45, -1), size=1100)
    if len(sys.argv) < 3:
        for name, mesh in made.items():
            export(name, mesh)
