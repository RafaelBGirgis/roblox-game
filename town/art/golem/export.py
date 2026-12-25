"""Makes the sculpted golem light enough for phones and writes it for Roblox.

    python3 art/golem/export.py out/ body.json Fieldstone [light/] [golem.fbx]

Writes src/server/Sculpture/Golem<kind> (the shapes) and src/shared/Config/GolemMeshData/<kind>.luau (where each belongs). light/ is
for render.py; in the FBX every mesh is an object of its own, in body units, its origin at its middle.
"""
import glob, json, os, sys
import bpy
import numpy as np
from scipy.spatial import cKDTree

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import pack

SHARE = 0.06  # of the sculpted triangles
MOST = {"UpperTorso": 14000, "Head": 8000}
LEAST = 260


def main(folder, body, kind, light=None, fbx=None, set="Golem", more={}, most=MOST):
    """`set` and `more`: for art/golem/mass.py, another set of meshes, words to add to the line of each, and its most triangles."""
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
    luau = f"{root}/src/shared/Config/{set}MeshData/{kind}.luau"
    texts = pack.start(set + kind)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    rest = json.load(open(body))["Poses"]["Rest"]
    mat = bpy.data.materials.new("Golem")
    lines, total = [], 0
    if light:
        os.makedirs(light, exist_ok=True)
    os.makedirs(os.path.dirname(luau), exist_ok=True)
    for path in sorted(glob.glob(f"{folder}/*.npz")):
        key = os.path.basename(path)[:-4]
        d = np.load(path)
        V, T, C, on = d["V"], d["T"], d["C"], str(d["On"])
        me = bpy.data.meshes.new(key)
        # Y up and -Z forward to Blender's Z up and Y forward
        me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1).tolist(), [], T.tolist())
        o = bpy.data.objects.new(key, me)
        bpy.context.collection.objects.link(o)
        want = min(max(len(T) * SHARE, LEAST), most.get(key, 4000))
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
        lines.append(f'\t{key} = {{ On = "{on}", At = v({f(at)}), Size = v({f(size)}){more.get(key, "")} }}, -- {count} triangles')
        t = np.empty(count * 3, np.int32)
        thin.loops.foreach_get("vertex_index", t)
        t = t.reshape(-1, 3)
        if light:
            np.savez(f"{light}/{key}.npz", V=G, T=t, C=colour.astype(np.float32), On=on)
        pack.write(texts, key, G, t, colour)
    if fbx:
        bpy.ops.export_scene.fbx(
            filepath=os.path.abspath(fbx), object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y",
            colors_type="SRGB", mesh_smooth_type="OFF", bake_anim=False, add_leaf_bones=False,
        )
    open(luau, "w").write(
        f"--!strict\n-- Written by art/golem/export.py: where the meshes of a sculpted {kind} golem belong, in body units from the\n"
        "-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.\n"
        "local v = Vector3.new\n\nreturn table.freeze({\n" + "\n".join(lines) + "\n})\n"
    )
    print(len(lines), "meshes", total, "triangles")


if __name__ == "__main__":
    main(*(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]))
