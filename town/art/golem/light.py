"""Writes a second, lighter set of meshes for a sculpted golem: what phones show, and everybody from far away.

    python3 art/golem/light.py Fieldstone [Clay ...]      without a name: all kinds

Reads src/server/Sculpture/Golem<kind> as export.py wrote it, so run it after every export. Writes Golem<kind>Light with the
same names and boxes: the game changes the mesh of a part and nothing else (GolemController). Corners keep the colour and
the normal of the full mesh, so the stones still look round.
"""
import base64, glob, os, re, sys
import bpy
import numpy as np
from scipy.spatial import cKDTree

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import pack

SHARE = 0.4  # of the triangles of the full mesh
DOOR = 0.5  # at least this much of the stones over the chest, which fit edge to edge
LEAST = 60


def read(folder, key):
    text = ""
    for part in range(1, 1 + len(glob.glob(f"{folder}/{key}_[0-9]*.luau"))):
        text += re.search(r'return "([^"]*)"', open(f"{folder}/{key}_{part}.luau").read())[1]
    data = base64.b64decode(text)
    corners, triangles = np.frombuffer(data, "<u4", 2)
    size = np.frombuffer(data, "<f4", 3, 8)
    corner = np.frombuffer(data, np.dtype([("at", "<u2", 3), ("normal", "i1", 3), ("colour", "u1", 3)]), corners, 20)
    T = np.frombuffer(data, "<u2", triangles * 3, 20 + corners * 12).reshape(-1, 3).astype(int)
    c = corner["colour"] / 255
    return (corner["at"] / 65535 - 0.5) * size, T, np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4), corner["normal"] / 127, size


def main(kind):
    source = f"{pack.ROOT}/src/server/Sculpture/Golem{kind}"
    out = pack.start(f"Golem{kind}Light")
    before = after = 0
    for path in sorted(glob.glob(f"{source}/*_1.luau")):
        key = os.path.basename(path)[: -len("_1.luau")]
        V, T, C, N, size = read(source, key)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mesh = bpy.data.meshes.new(key)
        mesh.from_pydata(V.tolist(), [], T.tolist())
        thing = bpy.data.objects.new(key, mesh)
        bpy.context.collection.objects.link(thing)
        less = thing.modifiers.new("less", "DECIMATE")
        keep = max(SHARE, DOOR if key.startswith("Door") else 0)
        less.ratio = min(1, max(len(T) * keep, LEAST) / len(T))
        bpy.context.view_layer.update()
        thin = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        thin.calc_loop_triangles()
        P = np.array([v.co[:] for v in thin.vertices])
        t = np.array([x.vertices[:] for x in thin.loop_triangles])
        # The same box as the full mesh, because the part keeps its size
        low, high = P.min(0), P.max(0)
        P = (P - (low + high) / 2) / np.maximum(high - low, 1e-6) * size
        near, index = cKDTree(V).query(P)
        # A normal of the full mesh, unless it looks away from the face it would light (the other side of a thin edge)
        face = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]])
        own = np.zeros_like(P)
        for i in range(3):
            np.add.at(own, t[:, i], face)
        own /= np.maximum(np.linalg.norm(own, axis=1), 1e-9)[:, None]
        normal = np.where(((N[index] * own).sum(1) > 0.2)[:, None], N[index], own)
        pack.write(out, key, P, t, C[index], normal)
        before, after = before + len(T), after + len(t)
    print(f"{kind}: {before} triangles, light {after}")


if __name__ == "__main__":
    for kind in sys.argv[1:] or ["Fieldstone", "Clay", "Slate", "Ember", "Crystal"]:
        main(kind)
