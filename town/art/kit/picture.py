"""Pictures with Blender's Cycles. sheet: models side by side. As a program: a piece of the world.

    lune run tests/preview/world_view.luau /tmp/a.json X Z RADIUS Home
    python3 art/kit/picture.py /tmp/a.json /tmp/a.jpg "eyeX,+55,eyeZ,lookX,+15,lookZ[,fov]" ["..."] [--size 1280x720] [--samples 24] [--haze 1500] [--golem X,Z,SCALE,TURN]

Coordinates are the game's; a height with a plus counts from the ground.
"""
import base64, glob, json, math, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector

import model as K

WITHOUT, HAZE = [], [0]
TOWN = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def vertex_material(name, glow=0.0, colour=None, alpha=1.0, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    s = m.node_tree.nodes["Principled BSDF"]
    s.inputs["Roughness"].default_value = rough
    s.inputs["Specular IOR Level"].default_value = 0.2
    s.inputs["Alpha"].default_value = alpha
    if colour is None:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        # Tint: the part's colour, as MeshPart.Color does it
        o = m.node_tree.nodes.new("ShaderNodeObjectInfo")
        x = m.node_tree.nodes.new("ShaderNodeMixRGB")
        x.blend_type, x.inputs[0].default_value = "MULTIPLY", 1
        m.node_tree.links.new(a.outputs[0], x.inputs[1])
        m.node_tree.links.new(o.outputs["Color"], x.inputs[2])
        m.node_tree.links.new(x.outputs[0], s.inputs["Base Color"])
        if glow:
            m.node_tree.links.new(x.outputs[0], s.inputs["Emission Color"])
    else:
        s.inputs["Base Color"].default_value = (*colour, 1)
        s.inputs["Emission Color"].default_value = (*colour, 1)
    s.inputs["Emission Strength"].default_value = glow
    if HAZE[0]:  # the air between the eye and the thing
        n, new = m.node_tree, m.node_tree.nodes.new
        eye, share, air, mixed = new("ShaderNodeCameraData"), new("ShaderNodeMapRange"), new("ShaderNodeEmission"), new("ShaderNodeMixShader")
        share.inputs["From Min"].default_value, share.inputs["From Max"].default_value = HAZE[0] * 0.08, HAZE[0]
        share.inputs["To Max"].default_value = 0.9
        air.inputs["Color"].default_value = (*K.linear(SUN["air"]), 1)
        n.links.new(eye.outputs["View Distance"], share.inputs["Value"])
        n.links.new(share.outputs[0], mixed.inputs[0])
        n.links.new(s.outputs[0], mixed.inputs[1])
        n.links.new(air.outputs[0], mixed.inputs[2])
        n.links.new(mixed.outputs[0], n.nodes["Material Output"].inputs[0])
    return m


def data(name, V, T, C, mat, N=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.asarray(V).tolist(), [], np.asarray(T).tolist())
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.c_[C, np.ones(len(C))].astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    if N is not None:
        me.normals_split_custom_set_from_vertices(np.asarray(N).tolist())
    me.materials.append(mat)
    return me


def place(me, frame=None, tint=(1, 1, 1)):
    o = bpy.data.objects.new("o", me)
    bpy.context.collection.objects.link(o)
    if frame is not None:
        o.matrix_world = frame
    o.color = (*tint, 1)
    return o


SUN = {"angle": (46, 6, -42), "colour": (1, 0.94, 0.82), "power": 3.4, "sky": ("#cdeaf8", "#4aa3ec"), "air": "#d8e6ea"}


def light(size, samples):
    sky = SUN["sky"]
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples, s.cycles.use_denoising, s.cycles.max_bounces = samples, True, 4
    s.cycles.use_adaptive_sampling = True
    s.render.resolution_x, s.render.resolution_y = size
    s.view_settings.view_transform = "Standard"
    s.view_settings.exposure = 0
    s.render.image_settings.file_format = "JPEG"
    s.render.image_settings.quality = 92
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    n = w.node_tree
    back = n.nodes["Background"]
    at, split, ramp = n.nodes.new("ShaderNodeTexCoord"), n.nodes.new("ShaderNodeSeparateXYZ"), n.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*K.linear(sky[0]), 1)
    ramp.color_ramp.elements[1].color = (*K.linear(sky[1]), 1)
    ramp.color_ramp.elements[1].position = 0.4
    n.links.new(at.outputs["Generated"], split.inputs[0])
    n.links.new(split.outputs[2], ramp.inputs[0])
    n.links.new(ramp.outputs[0], back.inputs[0])
    back.inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = SUN["power"], math.radians(2), SUN["colour"]
    sun.rotation_euler = [math.radians(v) for v in SUN["angle"]]
    bpy.context.collection.objects.link(sun)


def camera(eye, look, fov):
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    c.data.angle, c.data.clip_end = math.radians(fov), 9000
    c.location = eye
    c.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(c)
    bpy.context.scene.camera = c


def shoot(path):
    bpy.context.scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def split(mesh):
    """V, T, C with corners of their own at sharp edges; their normals are in split.N"""
    from export import corners
    V, split.N, C, T = corners(mesh)
    return V, T, C


def sheet(models, path, across=None):
    """Models in rows, each as big as its cell, beside a grey tiny person (2 studs) for size"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    solid, neon = vertex_material("solid"), vertex_material("neon", 3.0)
    ground = vertex_material("ground", colour=K.linear("#8fae5a"))
    across = across or min(6, max(1, math.ceil(math.sqrt(len(models) * 1.6))))
    down = math.ceil(len(models) / across)
    for i, (name, pieces, _) in enumerate(models):
        V = np.concatenate([p[1].V for p in pieces])
        low, high = V.min(0), V.max(0)
        size = 1.7 / max(high[2] - min(low[2], 0), np.hypot(*(high - low)[:2]) * 0.85, 0.01)
        x, y = (i % across) * 2.3, -(i // across) * 3.1
        frame = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(155), 4, "Z") @ Matrix.Scale(size, 4) @ Matrix.Translation((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, 0))
        for part, mesh, glows in pieces:
            place(data(part, *split(mesh), neon if glows else solid, split.N), frame)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=12, ring_count=8, location=(x + 0.98, y - 0.7, size))
        bpy.context.object.scale = (0.45 * size, 0.45 * size, size)
        bpy.ops.object.text_add(location=(x - 1.0, y - 1.15, 0.02))
        t = bpy.context.object
        t.data.body, t.data.size = f"{name}  {sum(len(p[1].T) for p in pieces)}", 0.17
        t.data.materials.append(vertex_material("ink", colour=(0.02, 0.02, 0.03)))
    bpy.ops.mesh.primitive_plane_add(size=400)
    bpy.context.object.data.materials.append(ground)
    wide, deep = across * 2.3, down * 3.1
    light((min(1800, 320 * across), int(min(1800, 320 * across) * (deep * 0.86 + 0.9) / wide)), 10)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    c.data.type, c.data.ortho_scale = "ORTHO", max(wide, deep * 0.86 + 0.9) if wide >= deep * 0.86 + 0.9 else deep * 0.86 + 0.9
    look = Vector(((across - 1) * 1.15, -(down - 1) * 1.55, 0.45))
    c.location = look + Vector((0, -30, 24))
    c.rotation_euler = (look - c.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(c)
    bpy.context.scene.camera = c
    shoot(path)


def flip(V):  # the game's axes to Blender's
    V = np.asarray(V, float).reshape(-1, 3)
    return np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1)


def stored(set_, name):
    """A model as the game has it, in the box -0.5 .. 0.5"""
    text = ""
    for i in range(1, 99):
        path = f"{TOWN}/src/server/Sculpture/{set_}/{name}_{i}.luau"
        if not os.path.exists(path):
            break
        text += re.search(r'return "([^"]*)"', open(path).read()).group(1)
    raw = base64.b64decode(text)
    corners, tris = np.frombuffer(raw, "<u4", 2)
    a = np.frombuffer(raw, np.dtype([("at", "<u2", 3), ("normal", "i1", 3), ("colour", "u1", 3)]), corners, 20)
    c = a["colour"] / 255
    return a["at"] / 65535 - 0.5, np.frombuffer(raw, "<u2", tris * 3, 20 + corners * 12).reshape(-1, 3), np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4), a["normal"] / 127


def basic():
    """Unit shapes of Roblox's parts in the game's axes"""
    box_ = K.box((0, 0, 0), (1, 1, 1), 0)
    drum_ = K.drum((-0.5, 0, 0), 0.5, 1, sides=20, turn=(0, 90, 0))
    wedge = K.Mesh([(x, y, z) for x in (-0.5, 0.5) for y, z in ((-0.5, -0.5), (-0.5, 0.5), (0.5, 0.5))], [(0, 1, 2), (3, 5, 4), (0, 3, 4), (0, 4, 1), (1, 4, 5), (1, 5, 2), (0, 2, 5), (0, 5, 3)])
    return {"Block": box_, "Cylinder": drum_, "Ball": K.ball(r=0.5, detail=3), "Wedge": wedge}


def flat(key, shape, mat):
    V, T, C = split(K.paint(shape, "#ffffff", patchy=0))
    return data(key, V, T, C, mat, split.N)


def golem(x, y, z, scale, turn_, solid, pose="Rest"):
    """A sculpted Fieldstone golem standing at x, y, z, looking along turn_ degrees; /tmp/body.json is from tests/preview/body_dump.luau"""
    rest = json.load(open("/tmp/body.json"))["Poses"][pose]
    rows = re.findall(r'(\w+) = \{ On = "(\w+)", At = v\(([^)]*)\), Size = v\(([^)]*)\)', open(f"{TOWN}/src/shared/Config/GolemMeshData/Fieldstone.luau").read())
    put, low = [], 9.0
    for name, on, at, size in rows:
        at, size = (np.array([float(v) for v in t.split(",")]) for t in (at, size))
        V, T, C, N = stored("GolemFieldstone", name)
        spun = np.array(rest[on][3:12]).reshape(3, 3)
        V = (V * size + at) @ spun.T + np.array(rest[on][:3])
        N = N @ spun.T
        low = min(low, V[:, 1].min())
        put.append((name, V, T, C, N))
    r = math.radians(turn_)
    spin = np.array(((math.cos(r), 0, math.sin(r)), (0, 1, 0), (-math.sin(r), 0, math.cos(r))))
    for name, V, T, C, N in put:
        place(data(name, flip((V - (0, low, 0)) @ spin.T * scale + (x, y, z)), T, C, solid, flip(N @ spin.T)))
    for side in (-0.36, 0.36):  # his eyes glow in the sockets
        at = (np.array(rest["Head"][:3]) + np.array(rest["Head"][3:12]).reshape(3, 3) @ (side, 0.15, -0.76) - (0, low, 0)) @ spin.T * scale + (x, y, z)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=flip(at[None])[0], rotation=(0, 0, r))
        eye = bpy.context.object
        eye.scale = np.array((0.13, 0.1, 0.11)) * scale
        eye.data.materials.append(vertex_material("eye", 3.0, (1.0, 0.72, 0.25)))


def world(path, out, views, size, samples, golems=()):
    s = json.load(open(path))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    solid, neon = vertex_material("solid"), vertex_material("neon", 2.5)
    side, step = s["side"], s["step"]
    H = np.array(s["heights"]).reshape(side, side)
    i, k = np.meshgrid(np.arange(side), np.arange(side))
    V = np.stack([s["x"] + i * step, H, s["z"] + k * step], -1).reshape(-1, 3)
    c = np.array(s["colors"]).reshape(-1, 3) / 255
    a = (np.arange(side - 1) + np.arange(side - 1)[:, None] * side).ravel()
    T = np.r_[np.c_[a, a + side, a + 1], np.c_[a + 1, a + side, a + side + 1]]
    place(data("ground", flip(V), T, np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4), solid))
    bpy.ops.mesh.primitive_plane_add(size=side * step, location=(s["x"] + side * step / 2, -(s["z"] + side * step / 2), -6))
    bpy.context.object.data.materials.append(vertex_material("sea", colour=K.linear("#40b4d4"), alpha=0.72, rough=0.12))
    shapes, known, glass = basic(), {}, {}
    turn = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    for p in s["parts"]:
        if p.get("g") in WITHOUT:
            continue
        f, z = p["f"], p["z"]
        frame = Matrix(((*f[3:6], f[0]), (*f[6:9], f[1]), (*f[9:12], f[2]), (0, 0, 0, 1)))
        see = 1 - p["t"]
        key = p.get("m") or p["s"]
        kind = (key, bool(p["n"]), round(see, 1) if see < 0.95 else 1)
        if kind not in known:
            mat = neon if p["n"] else solid
            if kind[2] < 1:
                mat = vertex_material("glass", 2.5 if p["n"] else 0, alpha=max(kind[2], 0.05))
            if p.get("m"):
                v, t, col, n = stored(*p["m"].split("/"))
                known[kind] = data(key, v, t, col, mat, n)
            else:
                known[kind] = flat(key, shapes[key], mat)
        if p["s"] == "Ball" and not p.get("m"):
            z = [min(z)] * 3
        tint = np.array(p["c"])
        place(known[kind], turn @ frame @ Matrix.Diagonal((*z, 1)), np.where(tint <= 0.04045, tint / 12.92, ((tint + 0.055) / 1.055) ** 2.4))
    light(size, samples)

    def ground(x, z):
        return H[int(np.clip(round((z - s["z"]) / step), 0, side - 1)), int(np.clip(round((x - s["x"]) / step), 0, side - 1))]

    for x, z, scale, turned, *pose in golems:
        golem(x, ground(x, z), z, scale, turned, solid, "Sit" if pose else "Rest")
    for n, view in enumerate(views):
        w = view.split(",")
        at = [float(v) for v in w]
        for o in (0, 3):
            if w[o + 1].startswith("+"):
                at[o + 1] += max(ground(at[o], at[o + 2]), -6)
        camera(flip(at[:3])[0], flip(at[3:6])[0], at[6] if len(at) > 6 else 60)
        shoot(out if len(views) == 1 else re.sub(r"(\.\w+)$", rf"-{n + 1}\1", out))


if __name__ == "__main__":
    args, views, golems, size, samples = sys.argv[1:], [], [], (1280, 720), 24
    path, out = args.pop(0), args.pop(0)
    while args:
        a = args.pop(0)
        if a == "--size":
            size = tuple(int(v) for v in args.pop(0).split("x"))
        elif a == "--samples":
            samples = int(args.pop(0))
        elif a == "--golem":  # X,Z,SCALE,TURN
            golems.append([float(v) for v in args.pop(0).split(",")])
        elif a == "--sun":  # heightFromTop,_,turn,colour,power,skyLow,skyHigh,air
            v = args.pop(0).split(",")
            SUN.update(angle=tuple(float(q) for q in v[:3]), colour=tuple(K.linear(v[3])), power=float(v[4]), sky=(v[5], v[6]), air=v[7])
        elif a == "--without":  # names of groups of world_view.luau
            WITHOUT.append(args.pop(0))
        elif a == "--haze":
            HAZE[0] = float(args.pop(0))
        else:
            views.append(a)
    world(path, out, views, size, samples, golems)
