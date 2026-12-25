"""Runs the city's Blender models: pictures, and the files the game reads.

    python3 art/city/build.py sheet homes out/homes.png            a picture of every asset of a module (or: homes:House_2)
    python3 art/city/build.py export homes                         writes the set CityHomes and src/shared/Config/CityMeshes/Homes.luau
    python3 art/city/build.py count homes                          triangles of every asset against its budget

Options by environment: SAMPLES (48), PCT (100, size of the picture in percent), COLS (assets in a row), NIGHT=1, TOP=1.
"""
import glob, importlib, math, os, sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = os.path.join(kit.HERE, "..", "..", "src", "shared", "Config", "CityMeshes")


def load(spec):
    name, _, only = spec.partition(":")
    kit.ASSETS.clear()
    importlib.import_module(name)
    return [a for k, a in kit.ASSETS.items() if k.startswith(only)]


def count(assets):
    total, bad = 0, 0
    for a in assets:
        limit = kit.BUDGET.get(a.group, 1500)
        total += a.triangles
        flag = "" if a.triangles <= limit else f"   OVER {limit}"
        bad += bool(flag)
        print(f"{a.key:28s} {a.triangles:5d} triangles  {len(a.meshes)} pieces{flag}")
    print(len(assets), "assets", total, "triangles", "-", bad, "over budget")
    return bad


def sheet(assets, path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cols = int(os.environ.get("COLS", max(1, math.ceil(math.sqrt(len(assets) * 1.8)))))
    night = os.environ.get("NIGHT") == "1"
    gap = max(max(a.fit[0], a.fit[1]) for a in assets) + 1.2
    rows = math.ceil(len(assets) / cols)
    roofs = ["RoofRed", "RoofOrange", "RoofBlue", "RoofTeal", "RoofPlum", "RoofGreen"]
    plaster = ["Plaster", "PlasterWarm", "PlasterRose", "PlasterMint"]
    for i, a in enumerate(assets):
        x, y = (i % cols - (cols - 1) / 2) * gap, (rows - 1 - i // cols) * gap * 1.05
        tints = dict(a.tints)
        if os.environ.get("MIX") == "1":
            tints = {"Roof": roofs[i % len(roofs)], "Wall": plaster[i % len(plaster)]}
        kit.to_blender(a, (x, y, 0), rz=float(os.environ.get("TURN", -28)), tints=tints)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = int(os.environ.get("SAMPLES", 48))
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 4
    s.view_settings.view_transform = "Standard"
    w = min(2400, 520 * cols + 200)
    s.render.resolution_x, s.render.resolution_y = w, int(w * min(1.1, max(0.5, (rows * 0.8 + 0.5) / cols)))
    s.render.resolution_percentage = int(os.environ.get("PCT", 100))
    # ground
    me = bpy.data.meshes.new("ground")
    g = 400
    me.from_pydata([(-g, -g, 0), (g, -g, 0), (g, g, 0), (-g, g, 0)], [], [(0, 1, 2, 3)])
    m = bpy.data.materials.new("grass")
    m.use_nodes = True
    c = kit.colour("Grass")
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    me.materials.append(m)
    bpy.context.collection.objects.link(bpy.data.objects.new("ground", me))
    # light
    W = bpy.data.worlds.new("w")
    s.world = W
    W.use_nodes = True
    bg = W.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.02, 0.03, 0.09, 1) if night else (0.55, 0.72, 1.0, 1)
    bg.inputs[1].default_value = 0.25 if night else 0.9
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 0.25 if night else 3.4
    sun.angle = math.radians(3)
    sun.color = (0.6, 0.7, 1) if night else (1, 0.93, 0.8)
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(52), 0, math.radians(-38))
    bpy.context.collection.objects.link(so)
    if night:
        bpy.data.materials["CityGlass"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 14
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam)
    top = os.environ.get("TOP") == "1"
    from mathutils import Vector
    mid = Vector((0, (rows - 1) * gap * 1.05 / 2 + 0.2, max(a.fit[2] for a in assets) * 0.4))
    d = Vector((0, -1, 2.2 if top else 0.62)).normalized()
    co.location = mid + d * 80
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam.ortho_scale = max(cols * gap * 1.02, (rows * gap * 0.95 + max(a.fit[2] for a in assets) * 0.6) * s.render.resolution_x / s.render.resolution_y)
    bpy.context.collection.objects.link(co)
    s.camera = co
    s.render.filepath = os.path.abspath(path)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("wrote", path)


def export(assets):
    """Meshes go through art/pack.py into the sets City<Group> (DESIGN.md "Meshes"); what belongs to an asset is written to
    src/shared/Config/CityMeshes/<Group>.luau."""
    sys.path.insert(0, os.path.join(kit.HERE, ".."))
    import pack

    f = lambda v: ", ".join(f"{x:.4f}".rstrip("0").rstrip(".") or "0" for x in v)
    linear = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    groups = {}
    for a in assets:
        groups.setdefault(a.group, []).append(a)
    os.makedirs(OUT, exist_ok=True)
    for name, items in groups.items():
        folder = pack.start("City" + name)
        lines, triangles = [], 0
        for a in items:
            triangles += a.triangles
            pieces = []
            for piece, m in a.meshes.items():
                middle = pack.write(folder, f"{a.key}_{piece}", kit.game(m["V"]), m["T"], linear(m["C"]), kit.game(m["N"]))
                G = kit.game(m["V"])
                size = np.maximum(G.max(0) - G.min(0), 1e-6)
                more = ""
                if piece in kit.TINTED:
                    more += f', Tint = "{piece}"'
                if piece == "Glass":
                    more += ", Glass = true"
                if piece in kit.GLOWS:
                    more += ", Glow = true"
                if piece in a.moves:
                    how, axis, amount, pivot = a.moves[piece]
                    more += f", {how} = v({f(kit.game(axis))}), Amount = {amount:g}, Pivot = v({f(kit.game(pivot))})"
                pieces.append(f'\t\t\t{{ Name = "{piece}", Mesh = "{a.key}_{piece}", At = v({f(middle)}), Size = v({f(size)}){more} }},')
            smoke = ", ".join(f"v({f(kit.game(p))})" for p in a.smoke)
            marks = ", ".join(f"{k} = v({f(kit.game(p))})" for k, p in a.marks.items())
            tints = ", ".join(f'{k} = "{v}"' for k, v in a.tints.items() if isinstance(v, str) and not v.startswith("#"))
            lines.append(
                f'\t{a.key} = {{\n\t\tKind = "{a.kind}",\n\t\tLevel = {a.level},\n\t\tVariant = {a.variant},\n\t\tTriangles = {a.triangles},\n'
                f"\t\tTints = {{ {tints} }},\n\t\tSmoke = {{ {smoke} }},\n\t\tMarks = {{ {marks} }},\n\t\tPieces = {{\n" + "\n".join(pieces) + "\n\t\t},\n\t},"
            )
        with open(os.path.join(OUT, name + ".luau"), "w") as out:
            out.write(
                "--!strict\n-- Written by art/city/build.py: the " + name + " made in Blender (art/city). Everything is in cells from the middle of the\n"
                '-- footprint on the ground; the front looks to -Z. The meshes are the set "City' + name + '" (Shared/Meshes). Types: CityMeshes/Types.\n'
                "local v = Vector3.new\n\nreturn table.freeze({\n" + "\n".join(lines) + "\n})\n"
            )
        print(f"{name}: {len(items)} assets, {triangles} triangles")


if __name__ == "__main__":
    what, spec = sys.argv[1], sys.argv[2]
    found = load(spec)
    assert found, "no assets"
    if what == "sheet":
        count(found)
        sheet(found, sys.argv[3])
    elif what == "count":
        sys.exit(1 if count(found) else 0)
    elif what == "export":
        count(found)
        export(found)
