"""Writes WorldFar: the same trees and boulders with a third of the triangles, for those that stand far from the camera.

    python3 art/world/far.py          again after every export of a set named in DetailConfig.FarShapes

Reads src/server/Sculpture/<Set>/<Name>; the light one is called <Set>_<Name> and has the same box, because the game changes the
mesh of a part and nothing else (client/Controllers/FarShapeController).
"""
import os, re, sys
import bpy
import numpy as np
from scipy.cluster.vq import kmeans2
from scipy.spatial import ConvexHull, cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path += [os.path.join(HERE, ".."), os.path.join(HERE, "../golem")]
import pack
from light import read

SHARE = 0.33
# Crowns of many small leaves fall apart when they are thinned out. They become so many lumps, each the hull of its leaves; the
# trunk is thinned less. A boulder is one lump. All others (needles and hanging branches) are simply thinned.
LUMPS = {"Oak": 5, "Oak2": 6, "Apple": 4, "Birch": 4, "Yew": 6, "Olive": 5, "SeaPine": 3, "Poplar": 2, "Cypress": 2}
LUMP = 40  # triangles of one at most
TRUNK = 0.55
STONE = 110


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
    return less(P[used], F.reshape(-1, 3), most / len(hull.simplices))


def join(pieces):
    P, F, at = [], [], 0
    for p, f in pieces:
        P.append(p)
        F.append(f + at)
        at += len(p)
    return np.concatenate(P), np.concatenate(F)


def thin(folder, key):
    V, T, C, N, size = read(folder, key)
    # Corners were split for hard edges and colours; whole again, or every face would shrink by itself
    _, first, back = np.unique(V.round(3), axis=0, return_index=True, return_inverse=True)
    F = back.reshape(-1)[T]
    keep = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
    whole = V[first]
    paint, crown = C[T].mean(1), 0
    if key == "Boulder":
        P, t = lump(whole, STONE)
    elif key in LUMPS:
        # What is redder than green is bark (apples too: they are left out with the small things)
        green = paint[:, 1] > paint[:, 0]
        leaves = V[T[green]].mean(1)
        np.random.seed(3)
        _, which = kmeans2(leaves / size, LUMPS[key], seed=3, minit="++")
        pieces = [lump(V[T[green][which == i]].reshape(-1, 3), LUMP) for i in range(LUMPS[key]) if (which == i).sum() > 3]
        wood = F[keep & ~green]
        low = whole[wood].mean(1)[:, 1] < leaves[:, 1].mean() if key == "Apple" else np.ones(len(wood), bool)
        crown = sum(len(f) for _, f in pieces)
        pieces.append(less(whole, wood[low], 0.9 if key == "Yew" else TRUNK))
        P, t = join(pieces)
    else:
        P, t = less(whole, F[keep], SHARE)
    low, high = P[t].reshape(-1, 3).min(0), P[t].reshape(-1, 3).max(0)
    P = (P - (low + high) / 2) / np.maximum(high - low, 1e-6) * size
    # Flat faces like the full ones: every face has corners of its own, with the colour of the full faces next to it
    middle, full = P[t].mean(1), V[T].mean(1)
    face = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]])
    face /= np.maximum(np.linalg.norm(face, axis=1), 1e-9)[:, None]
    flat = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    flat /= np.maximum(np.linalg.norm(flat, axis=1), 1e-9)[:, None]
    reach = size.max() * 0.15
    many = 6 if key in LUMPS or key == "Boulder" else 1
    _, near = cKDTree(np.hstack([full, flat * reach])).query(np.hstack([middle, face * reach]), k=many)
    colour = paint[near] if many == 1 else np.median(paint[near], 1)
    if crown:  # no bark and no apples on it
        leaf = np.flatnonzero(green)
        _, near = cKDTree(np.hstack([full, flat * reach])[leaf]).query(np.hstack([middle, face * reach])[:crown], k=many)
        colour[:crown] = np.median(paint[leaf][near], 1)
    return P[t].reshape(-1, 3), np.arange(len(t) * 3).reshape(-1, 3), np.repeat(colour, 3, 0), np.repeat(face, 3, 0), len(T)


if __name__ == "__main__":
    config = open(f"{pack.ROOT}/src/shared/Config/DetailConfig.luau").read()
    names = re.findall(r'\["(\w+)/(\w+)"\]', re.search(r"FarShapes = \{(.*?)\n\t\}", config, re.S)[1])
    out = pack.start("WorldFar")
    for folder, key in names:
        P, t, C, N, before = thin(f"{pack.ROOT}/src/server/Sculpture/{folder}", key)
        pack.write(out, f"{folder}_{key}", P, t, C, N)
        print(f"{folder}/{key}: {before} -> {len(t)}")
