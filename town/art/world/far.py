"""Writes WorldFar: the same trees and boulders with about a third of the triangles, for those that stand far from the camera.

    python3 art/world/far.py          again after every export of a set named in DetailConfig.FarShapes

Reads src/server/Sculpture/<Set>/<Name>; the light one is called <Set>_<Name> and has the same box, because the game changes the
mesh of a part and nothing else (client/Controllers/FarShapeController).
"""
import itertools, os, re, sys
import bpy
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull, cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path += [os.path.join(HERE, ".."), os.path.join(HERE, "../golem")]
import pack
from light import read

SHARE = {"Pine": 0.5, "WillowYoung": 0.5, "WillowOld": 0.4}  # thinner than this and one sees the sky through them
# Leaved trees are built of a ball for each part of the crown and of leaves with three triangles. Every leaf stays, as one
# triangle of the same area and colour, so the light tips and the rough outline are still there; balls, bark and fruit are
# thinned. A boulder's stones are thinned one by one, so that the dark cracks stay. All others (needles and hanging branches)
# are simply thinned.
LEAVED = {"Oak", "Oak2", "Apple", "Birch", "Yew", "Olive", "SeaPine", "Poplar", "Cypress"}
BALL = 18  # triangles at most, of a ball in the crown
FRUIT = 6
STONE = 10
BARK = 0.45


def less(P, F, share):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new("thing")
    mesh.from_pydata(P.tolist(), [], F.tolist())
    thing = bpy.data.objects.new("thing", mesh)
    bpy.context.collection.objects.link(thing)
    thing.modifiers.new("less", "DECIMATE").ratio = min(1, share)
    bpy.context.view_layer.update()
    out = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    out.calc_loop_triangles()
    return np.array([v.co[:] for v in out.vertices]), np.array([x.vertices[:] for x in out.loop_triangles])


def lump(P, most):
    hull = ConvexHull(P)
    F = hull.simplices.copy()
    out = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    turn = (out * hull.equations[:, :3]).sum(1) < 0
    F[turn] = F[turn][:, ::-1]
    used, F = np.unique(F, return_inverse=True)
    p, t = less(P[used], F.reshape(-1, 3), most / len(hull.simplices))
    # As big as it was: thinning cuts corners off
    low, high = p.min(0), p.max(0)
    return (p - (low + high) / 2) / np.maximum(high - low, 1e-6) * np.ptp(P, 0) + (P.min(0) + P.max(0)) / 2, t


def join(pieces):
    P, F, at = [], [], 0
    for p, f in pieces:
        P.append(p)
        F.append(f + at)
        at += len(p)
    return np.concatenate(P), np.concatenate(F)


def leaf(P, F):
    """One triangle for a leaf: the largest between its corners, with the area of the whole leaf."""
    at = P[np.unique(F)]
    area = lambda c: np.linalg.norm(np.cross(c[1] - c[0], c[2] - c[0])) / 2
    best = max((at[list(c)] for c in itertools.combinations(range(len(at)), 3)), key=area)
    whole = sum(area(P[f]) for f in F)
    middle = best.mean(0)
    best = middle + (best - middle) * min(1.35, (whole / max(area(best), 1e-9)) ** 0.5)
    up = sum(np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]) for f in F)
    if np.cross(best[1] - best[0], best[2] - best[0]) @ up < 0:
        best = best[::-1]
    return best, np.array([[0, 1, 2]])


def things(P, F, paint, key):
    """Triangles by the thing they belong to, each thing made simpler; also the colour of every new triangle."""
    links = coo_matrix((np.ones(2 * len(F)), (F[:, :2].ravel(), F[:, 1:].ravel())), shape=(len(P), len(P)))
    of = connected_components(links, directed=False)[1][F[:, 0]]
    pieces, colours = [], []
    for one in np.unique(of):
        mine = of == one
        f, c = F[mine], paint[mine]
        red, green = c.mean(0)[:2]
        if key == "Boulder":
            p, t = lump(P[f].reshape(-1, 3), STONE) if len(f) < 60 else less(P, f, 0.4)  # the dark rock behind them
        elif len(f) <= 3:
            p, t = leaf(P, f)
        elif green > red:
            p, t = lump(P[f].reshape(-1, 3), BALL)
        elif red > 3 * green:
            p, t = lump(P[f].reshape(-1, 3), FRUIT)
        else:
            p, t = less(P, f, 0.85 if key == "Yew" else BARK)
        if len(t) == 0:
            continue
        pieces.append((p, t))
        colours.append(near(p, t, P, f, c))
    return *join(pieces), np.concatenate(colours)


def faces(P, F):
    out = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    return out / np.maximum(np.linalg.norm(out, axis=1), 1e-9)[:, None]


def near(p, t, P, F, paint, reach=None):
    """The colour of the full triangles next to each new one that look the same way."""
    if len(F) <= 3:
        return np.repeat(paint.mean(0)[None], len(t), 0)
    reach = reach or np.ptp(P[F].reshape(-1, 3), 0).max() * 0.3
    many = min(4, len(F))
    full = np.hstack([P[F].mean(1), faces(P, F) * reach])
    _, index = cKDTree(full).query(np.hstack([p[t].mean(1), faces(p, t) * reach]), k=many)
    return paint[index].mean(1)


def thin(folder, key):
    V, T, C, N, size = read(folder, key)
    # Corners were split for hard edges and colours; whole again, or every face would shrink by itself
    _, first, back = np.unique(V.round(3), axis=0, return_index=True, return_inverse=True)
    F = back.reshape(-1)[T]
    keep = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
    whole, F, paint = V[first], F[keep], C[T].mean(1)[keep]
    if key == "Boulder" or key in LEAVED:
        P, t, colour = things(whole, F, paint, key)
    else:
        P, t = less(whole, F, SHARE[key])
        colour = near(P, t, whole, F, paint, size.max() * 0.15)
    low, high = P[t].reshape(-1, 3).min(0), P[t].reshape(-1, 3).max(0)
    P = (P - (low + high) / 2) / np.maximum(high - low, 1e-6) * size
    # Flat faces like the full ones: every face has corners of its own
    return P[t].reshape(-1, 3), np.arange(len(t) * 3).reshape(-1, 3), np.repeat(colour, 3, 0), np.repeat(faces(P, t), 3, 0), len(T)


if __name__ == "__main__":
    config = open(f"{pack.ROOT}/src/shared/Config/DetailConfig.luau").read()
    names = re.findall(r'\["(\w+)/(\w+)"\]', re.search(r"FarShapes = \{(.*?)\n\t\}", config, re.S)[1])
    out = pack.start("WorldFar")
    for folder, key in names:
        P, t, C, N, before = thin(f"{pack.ROOT}/src/server/Sculpture/{folder}", key)
        pack.write(out, f"{folder}_{key}", P, t, C, N)
        print(f"{folder}/{key}: {before} -> {len(t)}")
