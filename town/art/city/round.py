"""A round thing for small far models (client/City/Models/Ctx, Ball at Block): 80 triangles. Roblox' own sphere has about 340.
Needs only numpy: python3 art/city/round.py"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import pack

g = (1 + 5**0.5) / 2
V = [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]
T = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8)]
T += [(3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
V = [np.array(v, float) / np.linalg.norm(v) for v in V]
halves = {}


def half(a, b):
    key = (min(a, b), max(a, b))
    if key not in halves:
        middle = V[a] + V[b]
        halves[key] = len(V)
        V.append(middle / np.linalg.norm(middle))
    return halves[key]


fine = []
for a, b, c in T:
    ab, bc, ca = half(a, b), half(b, c), half(c, a)
    fine += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
V = np.array(V)
pack.write(pack.start("CityRound"), "Ball", V, fine, np.ones_like(V), V)
print(len(V), "corners,", len(fine), "triangles")
