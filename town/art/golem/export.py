"""Makes the sculpted golem light enough for phones and writes it for Roblox.

    python3 art/golem/export.py out/ body.json golem.fbx src/shared/Config/GolemMeshData.luau src/server/Sculpture/Fieldstone

One FBX: every mesh is an object of its own, in body units, its origin at its middle. The Luau file says where each belongs.
"""
import base64, glob, json, os, sys
import bpy
import numpy as np
from scipy.spatial import cKDTree

SHARE = 0.06  # of the sculpted triangles
MOST = {"UpperTorso": 14000, "Head": 8000}
LEAST = 260
SCRIPT = 180000  # letters in one ModuleScript; Studio takes no more than 200,000


def srgb(c):
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 0.0031308) ** (1 / 2.4) - 0.055)


def pack(folder, key, middle, size, G, T, C):
    """The mesh as text in ModuleScripts, for src/server/Sculpture.luau, which says how it is laid out."""
    face = np.cross(G[T[:, 1]] - G[T[:, 0]], G[T[:, 2]] - G[T[:, 0]])
    N = np.zeros_like(G)
    for i in range(3):
        np.add.at(N, T[:, i], face)
    N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    corner = np.empty(len(G), np.dtype([("at", "<u2", 3), ("normal", "i1", 3), ("colour", "u1", 3)]))
    corner["at"] = np.clip(((G - middle) / size + 0.5) * 65535, 0, 65535).round()
    corner["normal"] = (N * 127).round()
    corner["colour"] = (srgb(np.clip(C, 0, 1)) * 255).round()
    text = base64.b64encode(np.array([len(G), len(T)], "<u4").tobytes() + corner.tobytes() + T.astype("<u2").tobytes()).decode()
    for i in range(0, len(text), SCRIPT):
        with open(f"{folder}/{key}_{i // SCRIPT + 1}.luau", "w") as out:
            out.write(f'--!strict\n-- Written by art/golem/export.py\nreturn "{text[i : i + SCRIPT]}"\n')


def main(folder, body, fbx, luau, texts=None, light=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rest = json.load(open(body))["Poses"]["Rest"]
    mat = bpy.data.materials.new("Golem")
    lines, total = [], 0
    if light:
        os.makedirs(light, exist_ok=True)
    if texts:
        os.makedirs(texts, exist_ok=True)
        for old in glob.glob(f"{texts}/*.luau"):
            os.remove(old)
    for path in sorted(glob.glob(f"{folder}/*.npz")):
        key = os.path.basename(path)[:-4]
        d = np.load(path)
        V, T, C, on = d["V"], d["T"], d["C"], str(d["On"])
        me = bpy.data.meshes.new(key)
        # Y up and -Z forward to Blender's Z up and Y forward
        me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1).tolist(), [], T.tolist())
        o = bpy.data.objects.new(key, me)
        bpy.context.collection.objects.link(o)
        want = min(max(len(T) * SHARE, LEAST), MOST.get(key, 4000))
        m = o.modifiers.new("light", "DECIMATE")
        m.ratio = min(1, want / len(T))
        bpy.context.view_layer.update()
        thin = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        o.modifiers.clear()
        o.data = thin
        thin.name = key
        P = np.empty(len(thin.vertices) * 3, np.float32)
        thin.vertices.foreach_get("co", P)
        P = P.reshape(-1, 3)
        G = np.stack([P[:, 0], P[:, 2], -P[:, 1]], -1)  # back in the game's axes
        near, index = cKDTree(V).query(G, k=2)
        weight = 1 / (near + 0.001)
        colour = (C[index] * weight[..., None]).sum(1) / weight.sum(1)[:, None]
        a = thin.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        corner = np.empty(len(thin.loops), np.int32)
        thin.loops.foreach_get("vertex_index", corner)
        a.data.foreach_set("color", np.c_[colour[corner], np.ones(len(corner))].astype(np.float32).ravel())
        thin.polygons.foreach_set("use_smooth", np.ones(len(thin.polygons), bool))
        thin.materials.clear()
        thin.materials.append(mat)
        low, high = G.min(0), G.max(0)
        middle, size = (low + high) / 2, high - low
        co = P - [middle[0], -middle[2], middle[1]]
        thin.vertices.foreach_set("co", co.astype(np.float32).ravel())
        o.location = (middle[0], -middle[2], middle[1])
        thin.update()
        at = middle - np.array(rest[on][:3])
        count = len(thin.polygons)
        total += count
        f = lambda v: ", ".join(f"{x:.4f}".rstrip("0").rstrip(".") for x in v)
        lines.append(f'\t{key} = {{ On = "{on}", At = v({f(at)}), Size = v({f(size)}) }}, -- {count} triangles')
        t = np.empty(count * 3, np.int32)
        thin.loops.foreach_get("vertex_index", t)
        t = t.reshape(-1, 3)
        if light:
            np.savez(f"{light}/{key}.npz", V=G, T=t, C=colour.astype(np.float32), On=on)
        if texts:
            pack(texts, key, middle, size, G, t, colour)
    bpy.ops.export_scene.fbx(
        filepath=os.path.abspath(fbx), object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y",
        colors_type="SRGB", mesh_smooth_type="OFF", bake_anim=False, add_leaf_bones=False,
    )
    open(luau, "w").write(
        "--!strict\n-- Written by art/golem/export.py: where the meshes of the golem's sculpted body belong, in body units from the middle of\n"
        "-- the R15 part that carries them. server/Sculpture makes the meshes, by the same names.\n"
        "export type Mesh = { On: string, At: Vector3, Size: Vector3 }\n\nlocal v = Vector3.new\n\nlocal GolemMeshData: { [string]: Mesh } = {\n"
        + "\n".join(lines) + "\n}\n\nreturn table.freeze(GolemMeshData)\n"
    )
    print(len(lines), "meshes", total, "triangles", os.path.getsize(fbx) // 1024, "KB")


if __name__ == "__main__":
    main(*(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]))
