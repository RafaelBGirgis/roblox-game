"""Writes meshes as text in ModuleScripts, from which server/Sculpture makes them in the game. Nothing is uploaded.

    import pack
    out = pack.start("Trees")                         # empties src/server/Sculpture/Trees
    pack.write(out, "Oak", V, T, C)                   # corners (n, 3) in studs or any unit, triangles (m, 3) from 0,
                                                      # colours (n, 3) from 0 to 1, linear like Blender's
    pack.write_object(out, "Oak", bpy_object)         # the same from Blender: modifiers applied, its colour attribute or one colour

Axes are the game's: Y up, the front towards -Z. write_object turns Blender's (Z up, front towards +Y) into them. The mesh's own
middle is the middle of its box; write gives that middle back, for whoever has to put it somewhere. DESIGN.md, "Meshes".
"""
import base64, glob, os
import numpy as np

SCRIPT = 180000  # letters in one ModuleScript; Studio takes no more than 200,000
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def start(name):
    folder = f"{ROOT}/src/server/Sculpture/{name}"
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(f"{folder}/*.luau"):
        os.remove(old)
    return folder


def srgb(c):
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 0.0031308) ** (1 / 2.4) - 0.055)


def write(folder, key, V, T, C, N=None):
    """`N`: normals of the corners; without them they are smooth. For a hard edge give both sides corners of their own."""
    V, T, C = np.asarray(V, float), np.asarray(T, int), np.asarray(C, float)
    assert len(T) <= 20000 and len(V) <= 60000, f"{key}: {len(T)} triangles, {len(V)} corners"
    if N is None:
        face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        N = np.zeros_like(V)
        for i in range(3):
            np.add.at(N, T[:, i], face)
    N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    low, high = V.min(0), V.max(0)
    middle, size = (low + high) / 2, np.maximum(high - low, 1e-6)
    corner = np.empty(len(V), np.dtype([("at", "<u2", 3), ("normal", "i1", 3), ("colour", "u1", 3)]))
    corner["at"] = np.clip(((V - middle) / size + 0.5) * 65535, 0, 65535).round()
    corner["normal"] = (N * 127).round()
    corner["colour"] = (srgb(np.clip(C, 0, 1)) * 255).round()
    head = np.array([len(V), len(T)], "<u4").tobytes() + size.astype("<f4").tobytes()
    text = base64.b64encode(head + corner.tobytes() + T.astype("<u2").tobytes()).decode()
    for i in range(0, len(text), SCRIPT):
        with open(f"{folder}/{key}_{i // SCRIPT + 1}.luau", "w") as out:
            out.write(f'--!strict\n-- Written by art/pack.py\nreturn "{text[i : i + SCRIPT]}"\n')
    return middle


def write_object(folder, key, thing, colour=(0.8, 0.8, 0.8)):
    import bpy

    mesh = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    mesh.transform(thing.matrix_world)
    mesh.calc_loop_triangles()
    place = {}
    V, N, C, T = [], [], [], []
    paint = mesh.color_attributes.active_color
    normals = mesh.corner_normals
    for triangle in mesh.loop_triangles:
        ids = []
        for loop in triangle.loops:
            vertex = mesh.loops[loop].vertex_index
            n = tuple(round(x, 3) for x in normals[loop].vector)
            if paint is None:
                c = tuple(colour)
            else:
                c = tuple(round(x, 4) for x in paint.data[loop if paint.domain == "CORNER" else vertex].color[:3])
            if (vertex, n, c) not in place:
                place[(vertex, n, c)] = len(V)
                V.append(mesh.vertices[vertex].co[:])
                N.append(n)
                C.append(c)
            ids.append(place[(vertex, n, c)])
        T.append(ids)
    turn = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], -1)
    thing.to_mesh_clear() if hasattr(thing, "to_mesh_clear") else None
    return write(folder, key, turn(np.array(V, float)), T, C, turn(np.array(N, float)))
