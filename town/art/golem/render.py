"""Pictures of the sculpted golem. python3 art/golem/render.py out/ picture.png [view] [samples]; views: quarter, front, side, back, head, open"""
import glob, json, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

# The mountains that the land builds on the decks: height, half width and half depth of each terrace, the last two in cells
CELL = 0.046
SHOULDER = ((0.07, 12.8, 15.8), (0.14, 11.2, 13.9), (0.21, 9.6, 12.1), (0.28, 8, 10.2), (0.35, 6.4, 8.3), (0.42, 4.8, 6.5), (0.49, 3.2, 4.6))
TERRACES = {
    "LeftShoulder": SHOULDER,
    "RightShoulder": SHOULDER,
    "Crown": tuple((h, w, w) for h, w in ((0.08, 15.8), (0.16, 14.8), (0.24, 13.8), (0.32, 12.8), (0.4, 9.6), (0.48, 8.1), (0.56, 6.6))),
}


def mountain(id, x, z, middle):
    if id != "Crown":
        middle = middle - np.sign(middle[0]) * np.array([CELL, 0])  # a cell towards the neck
    x, z = (x - middle[0]) / CELL, (z - middle[1]) / CELL
    turn = np.arctan2(z, x)
    up = np.zeros(np.broadcast(x, z).shape)
    for i, (height, wide, deep) in enumerate(TERRACES[id]):
        wobble = 1 + 0.05 * np.sin(turn * 5 + i * 2) + 0.03 * np.sin(turn * 9 + i)
        inside = np.abs(x / wide) ** 2.5 + np.abs(z / deep) ** 2.5 < wobble
        up = np.where(inside, height, up)
    return up


def material(name, colour=None, glow=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    s = m.node_tree.nodes["Principled BSDF"]
    s.inputs["Roughness"].default_value = 0.9
    if colour is None:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        m.node_tree.links.new(a.outputs[0], s.inputs["Base Color"])
    else:
        s.inputs["Base Color"].default_value = (*colour, 1)
        s.inputs["Emission Color"].default_value = (*colour, 1)
        s.inputs["Emission Strength"].default_value = glow
    return m


def flip(V):  # the game's Y up to Blender's Z up
    return np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1)


def add(key, V, T, C, mat):
    me = bpy.data.meshes.new(key)
    me.from_pydata(flip(V).tolist(), [], T.tolist())
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.c_[C, np.ones(len(C))].astype(np.float32).ravel())
    me.materials.append(mat)
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    o = bpy.data.objects.new(key, me)
    bpy.context.collection.objects.link(o)
    return o


def slab(at, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0], -at[2], at[1]))
    o = bpy.context.object
    o.scale = (size[0], size[2], size[1])
    o.data.materials.append(mat)
    return o


def shapes():
    """Unit shapes of Roblox's parts: corners and faces, in the game's axes."""
    a = np.linspace(0, 2 * np.pi, 13)[:-1]
    drum = np.r_[np.c_[np.full(12, -0.5), np.cos(a) / 2, np.sin(a) / 2], np.c_[np.full(12, 0.5), np.cos(a) / 2, np.sin(a) / 2]]
    faces = [(i, (i + 1) % 12, 12 + (i + 1) % 12, 12 + i) for i in range(12)] + [tuple(range(11, -1, -1)), tuple(range(12, 24))]
    cube = np.array([(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)])
    sides = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    wedge = np.array([(x, y, z) for x in (-0.5, 0.5) for y, z in ((-0.5, -0.5), (-0.5, 0.5), (0.5, 0.5))])
    slope = [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)]
    b, c = np.linspace(0, np.pi, 8)[1:-1], np.linspace(0, 2 * np.pi, 13)[:-1]
    ring = np.array([(np.sin(u) * np.cos(w), np.cos(u), np.sin(u) * np.sin(w)) for u in b for w in c]) / 2
    globe = np.r_[ring, [(0, 0.5, 0), (0, -0.5, 0)]]
    skin = [(i * 12 + j, i * 12 + (j + 1) % 12, i * 12 + 12 + (j + 1) % 12, i * 12 + 12 + j) for i in range(5) for j in range(12)]
    skin += [(72, (j + 1) % 12, j) for j in range(12)] + [(73, 60 + j, 60 + (j + 1) % 12) for j in range(12)]
    return {"Block": (cube, sides), "Wedge": (wedge, slope), "Cylinder": (drum, faces), "Ball": (globe, skin), "Ellipsoid": (globe, skin)}


def climb(parts, decks):
    """Moves a town from its nearly level deck onto the mountain that the sculptor made of it.

    A picture of what is planned: in the game the land itself does this (Grid.Rise). Whatever touches moves together and
    gets a stone foot; roads and water follow the slope. Gives the parts, and flat pieces as (corners, faces, colour).
    """
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    left, drapes = [], []
    P = np.array([p["cf"][:3] for p in parts]) / 4 + [0, 0.825, 0]
    E = np.array([np.abs(np.array(p["cf"][3:]).reshape(3, 3)) @ p["size"] for p in parts]) / 8
    done = np.zeros(len(parts), bool)
    for id, (low, high, rest) in decks.items():
        middle, half = (low[[0, 2]] + high[[0, 2]]) / 2, (high[[0, 2]] - low[[0, 2]]) / 2
        ground = low[1]
        rise = lambda x, z: mountain(id, x, z, middle)
        on = np.all(np.abs(P[:, [0, 2]] - middle) < half + 0.12, 1) & (P[:, 1] > ground - 0.3) & (P[:, 1] < ground + 0.7) & ~done
        done |= on
        n = 260
        X, Z = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n), indexing="ij")
        inside = np.clip(1 - (np.abs(X) ** 8 + np.abs(Z) ** 8), 0, 1) > 0.02
        x, z = middle[0] + X * half[0], middle[1] + Z * half[1]
        wave = 0.5 + 0.5 * np.sin(x * 9 + 2 * np.sin(z * 7)) * np.cos(z * 11)
        colour = np.array([0.40, 0.60, 0.27]) + wave[..., None] * [0.10, 0.10, 0.05]
        top = rise(x, z)
        steep = np.maximum(np.abs(np.gradient(top, axis=0)), np.abs(np.gradient(top, axis=1))) > 0.01
        stone = 0.75 + 0.25 * np.sign(np.sin(x * 40 + np.sin(z * 23)) * np.cos(z * 37))
        colour = np.where(steep[..., None], stone[..., None] * [0.72, 0.6, 0.45], colour)
        grid = np.arange(n * n).reshape(n, n)
        q = np.stack([grid[:-1, :-1], grid[:-1, 1:], grid[1:, 1:], grid[1:, :-1]], -1).reshape(-1, 4)
        q = q[inside.ravel()[q].all(1)]
        drapes.append((np.stack([x, ground + rise(x, z), z], -1).reshape(-1, 3), q, colour.reshape(-1, 3)))
        flat, stands = [], []
        for i in np.flatnonzero(on):
            c = np.array(parts[i]["color"])
            wide = max(E[i, 0], E[i, 2])
            grass = c[1] > c[0] * 1.15 and c[1] > c[2] * 1.3
            water = c[2] > 0.6 and c[2] > c[0] * 1.4 and E[i, 1] > 0.06
            if water or P[i, 1] + E[i, 1] < ground - 0.03 or wide > 0.45 or grass and wide > 0.09 and P[i, 1] - E[i, 1] < ground + 0.02:
                continue  # the deck and its old hills
            (flat if E[i, 1] < 0.012 and P[i, 1] < ground + 0.17 and wide > 0.03 else stands).append(i)
        for i in flat:
            if P[i, 1] > ground + 0.03:
                if max(E[i, 0], E[i, 2]) < 0.06:
                    stands.append(i)
                    continue
            R = np.array(parts[i]["cf"][3:]).reshape(3, 3)
            size = np.array(parts[i]["size"]) / 4
            up = np.abs(R[1]).argmax()
            a, b = [k for k in range(3) if k != up]
            na, nb = max(2, int(size[a] / 0.03) + 2), max(2, int(size[b] / 0.03) + 2)
            U, W = np.meshgrid(np.linspace(-0.5, 0.5, na), np.linspace(-0.5, 0.5, nb), indexing="ij")
            local = np.zeros((na * nb, 3))
            local[:, a], local[:, b] = U.ravel() * size[a], W.ravel() * size[b]
            V = local @ R.T + P[i]
            V[:, 1] += rise(V[:, 0], V[:, 2]) + 0.012
            grid = np.arange(na * nb).reshape(na, nb)
            q = np.stack([grid[:-1, :-1], grid[:-1, 1:], grid[1:, 1:], grid[1:, :-1]], -1).reshape(-1, 4)
            drapes.append((V, q, np.broadcast_to(parts[i]["color"], V.shape)))
        s = np.array(sorted(stands))
        if not len(s):
            continue
        core = E[s] * 0.96
        hit = np.all(np.abs(P[s][:, None] - P[s][None]) < core[:, None] + core[None], -1)
        _, label = connected_components(coo_matrix(hit))
        for k in range(label.max() + 1):
            own = s[label == k]
            a, b = (P[own] - E[own]).min(0), (P[own] + E[own]).max(0)
            if max(b[0] - a[0], b[2] - a[2]) > 0.6:  # a long wall: piece by piece
                groups = [[i] for i in own]
            else:
                groups = [own]
            for own in groups:
                a, b = (P[own] - E[own]).min(0), (P[own] + E[own]).max(0)
                m = (a + b) / 2
                up = rise(m[0], m[2])
                foot = min(rise(x, z) for x in (a[0], b[0]) for z in (a[2], b[2]))
                base = min(a[1], ground + 0.15) if len(groups) == 1 else ground
                for i in own:
                    p = dict(parts[i])
                    p["cf"] = [p["cf"][0], p["cf"][1] + 4 * (up + ground - base), *p["cf"][2:]]
                    left.append(p)
                if len(groups) == 1 and b[0] - a[0] > 0.1:
                    tall = up - foot + 0.03
                    left.append({
                        "shape": "Block", "material": "SmoothPlastic", "transparency": 0, "color": [0.72, 0.62, 0.48],
                        "size": [4 * (b[0] - a[0]) * 0.96, 4 * tall, 4 * (b[2] - a[2]) * 0.96],
                        "cf": [4 * m[0], 4 * (ground + foot - 0.02 + tall / 2 - 0.825), 4 * m[2], 1, 0, 0, 0, 1, 0, 0, 0, 1],
                    })
    return left + [p for p, moved in zip(parts, done) if not moved], drapes


def town(path, rock, decks=None, name="town"):
    """The kingdom of tests/preview/land.luau, as one mesh and its lights as another."""

    kinds = shapes()
    parts, drapes = json.load(open(path))[name]["parts"], []
    if decks:
        parts, drapes = climb([p for p in parts if p["transparency"] < 0.9], decks)
    for glow in (False, True):
        V, F, C, n = [], [], [], 0
        for part in parts:
            x, y, z = np.array(part["cf"][:3]) / 4 + [0, 0.825, 0]
            if y < -1.1 or abs(x) > 1.05 and y < 1.1 or y > 1.15 and y < 2.05 and z > -0.5 and abs(x) < 0.68:
                continue  # limbs and skull are shut
            if part["transparency"] > 0.9 or (part["material"] == "Neon") != glow:
                continue
            v, f = kinds[part["shape"]]
            m = np.array(part["cf"])
            size = np.array(part["size"]) * (1 if part["shape"] != "Ball" else [1, 1, 1])
            V.append(((v * size) @ m[3:].reshape(3, 3).T + m[:3]) / 4 + [0, 0.825, 0])
            F += [tuple(i + n for i in face) for face in f]
            c = np.array(part["color"])
            C.append(np.broadcast_to(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4), v.shape))
            n += len(v)
        for v, f, c in [] if glow else drapes:
            V.append(v)
            F += (f + n).tolist()
            C.append(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4))
            n += len(v)
        me = bpy.data.meshes.new(name)
        me.from_pydata(flip(np.vstack(V)).tolist(), [], F)
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[np.vstack(C), np.ones(n)].astype(np.float32).ravel())
        mat = rock
        if glow:
            mat = material("lights")
            s = mat.node_tree.nodes["Principled BSDF"]
            mat.node_tree.links.new(s.inputs["Base Color"].links[0].from_socket, s.inputs["Emission Color"])
            s.inputs["Emission Strength"].default_value = 3
        me.materials.append(mat)
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)


def hills(rock):
    """Smooth mountains with a stand-in town, as high as the land's own (heights_dump.luau)."""
    dice = np.random.default_rng(4)
    V, F, C, n = [], [], [], 0

    def put(v, f, colour):
        nonlocal n
        V.append(v), C.append(np.broadcast_to(np.array(colour, float), v.shape))
        F.extend(tuple(i + n for i in face) for face in f)
        n += len(v)

    for x0, y0, z0, wide, long, top in ((-1.44, 1.63, 0, 0.74, 0.83, 0.42), (1.44, 1.63, 0, 0.74, 0.83, 0.42), (0, 2.06, -0.5, 0.83, 0.83, 0.46)):
        def height(u, v):
            r = np.clip(np.sqrt(u * u + v * v), 0, 1)
            return top * (0.5 + 0.5 * np.cos(np.pi * r)) * (1 + 0.1 * np.sin(5 * u + 3 * v)) - 0.25 * np.clip(np.sqrt(u * u + v * v) - 0.95, 0, 1)
        g = np.linspace(-1.08, 1.08, 40)
        u, v = [m.ravel() for m in np.meshgrid(g, g, indexing="ij")]
        k = np.maximum(1, np.sqrt(u * u + v * v) / 1.18)
        u, v = u / k, v / k
        p = np.c_[x0 + u * wide, y0 + height(u, v), z0 + v * long]
        put(p, [(i * 40 + j, i * 40 + j + 1, i * 40 + 41 + j, i * 40 + 40 + j) for i in range(39) for j in range(39)], (0.2, 0.42, 0.04))
        for i in range(150):
            r, a = np.sqrt(dice.uniform(0.0, 0.8)), dice.uniform(0, 2 * np.pi)
            u, v, t = r * np.cos(a), r * np.sin(a), dice.uniform(0, np.pi)
            at = np.array([x0 + u * wide, y0 + height(u, v), z0 + v * long])
            c, q = np.cos(t), np.sin(t)
            spin = np.array([[c, 0, q], [0, 1, 0], [-q, 0, c]])
            if i % 3:
                a, b, h = 0.036, 0.026, dice.uniform(0.045, 0.075)
                box = np.array([(x, y, z) for x in (-a, a) for y in (-0.03, h) for z in (-b, b)])
                put(box @ spin.T + at, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], (0.8, 0.66, 0.46))
                a, b = a * 1.2, b * 1.3
                roof = np.array([(-a, h, -b), (-a, h, b), (a, h, -b), (a, h, b), (-a, h + 0.045, 0), (a, h + 0.045, 0)])
                put(roof @ spin.T + at, [(0, 1, 4), (2, 5, 3), (0, 4, 5, 2), (1, 3, 5, 4), (0, 2, 3, 1)], (0.62, 0.1, 0.05))
            else:
                w = np.linspace(0, 2 * np.pi, 8)[:-1]
                cone = np.vstack([np.c_[np.cos(w) * 0.03, np.full(7, 0.015), np.sin(w) * 0.03], [(0, 0.12, 0)]])
                put(cone + at, [(j, (j + 1) % 7, 7) for j in range(7)], (0.05, 0.2, 0.04))
    me = bpy.data.meshes.new("hills")
    me.from_pydata(flip(np.vstack(V)).tolist(), [], F)
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.c_[np.vstack(C), np.ones(n)].astype(np.float32).ravel())
    me.materials.append(rock)
    bpy.context.collection.objects.link(bpy.data.objects.new("hills", me))


def ball(at, r, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(at[0], -at[2], at[1]), segments=32, ring_count=16)
    o = bpy.context.object
    o.scale = (r[0], r[2], r[1])
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()


def lamp(at, power, colour, size=0.2):
    l = bpy.data.lights.new("p", "POINT")
    l.energy, l.color, l.shadow_soft_size = power, colour, size
    o = bpy.data.objects.new("p", l)
    o.location = (at[0], -at[2], at[1])
    bpy.context.collection.objects.link(o)


BODY = "/tmp/body.json"  # of tests/preview/body_dump.luau
AJAR = ()
VIEWS = {
    "picked": ((-2.6, 3.4, -12.6), (0, -0.15, 0), 32),
    "quarter": ((-4.2, 3.4, -11.5), (0, 0.05, 0), 34),
    "front": ((0, 0.6, -13), (0, -0.4, 0), 30),
    "side": ((-13, 1.2, -1), (0, -0.4, 0.2), 30),
    "back": ((4.5, 3.6, 11), (0, -0.4, 0.3), 32),
    "arm": ((1.78, 0.2, -5.2), (1.78, -0.25, 0), 30),
    "leg": ((0.58, -1.5, -5.2), (0.58, -2.1, 0), 30),
    "feet": ((-3.4, -1.7, -6.5), (0, -2.4, 0), 30),
    "head": ((-1.7, 1.9, -5.4), (0, 1.45, -0.4), 32),
}


def main(folder, picture, view="quarter", samples=48, wide=1100, scenes=None):
    """`scenes` is what land.luau wrote: with it he carries a kingdom, and his chest stands ajar."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    rock, grass = material("rock"), material("grass", (0.14, 0.30, 0.05))
    for path in sorted(glob.glob(f"{folder}/*.npz")):
        key = os.path.basename(path)[:-4]
        if view in ("open", "arm", "leg") and key.startswith(("Lid", "Door")):
            continue
        if scenes and key in AJAR:
            continue
        d = np.load(path)
        add(key, d["V"], d["T"], d["C"], rock)
    if scenes == "hills":
        hills(rock)
    elif scenes:
        decks = {}
        body = json.load(open(BODY))
        for id in TERRACES:
            grid = body["Grids"][id]
            rest = np.array(body["Poses"]["Rest"][grid["Part"]][:3])
            decks[id] = (np.array(grid["Steps"][0]["Low"]) + rest, np.array(grid["Steps"][0]["High"]) + rest, rest)
        town(scenes, rock, decks)
    for x in () if scenes else (-1.44, 1.44):
        slab((x, 1.27, 0), (1.38, 0.05, 1.56), grass)
    if not scenes:
        slab((0, 2.25, 0), (1.5, 0.05, 1.5), grass)
    for y, z in () if scenes else ((0.55, 0.73), (-0.05, 1.19), (-0.65, 1.65)):
        slab((0, y - 0.02, z), (1.93, 0.05, 0.46), grass)
    eye = material("eye", (1, 0.5, 0.06), 5)
    for x in (-0.34, 0.34):
        ball((x * 0.94, 1.51, -1.48), (0.12, 0.1, 0.1), eye)
        lamp((x * 0.94, 1.51, -1.7), 2, (1, 0.6, 0.2), 0.05)
    lamp((0, 0.4, -0.3), 45, (1, 0.55, 0.2))
    ball((0, 0.56, -0.05), (0.13, 0.16, 0.1), material("heart", (1, 0.6, 0.15), 12))
    slab((0, -3.05, 0), (200, 0.1, 200), material("ground", (0.42, 0.5, 0.2)))
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy, sun.color, sun.angle = 6.0, (1, 0.8, 0.56), 0.03
    o = bpy.data.objects.new("sun", sun)
    o.rotation_euler = (np.radians(56), 0, np.radians(-46 if view != "back" else 150))
    bpy.context.collection.objects.link(o)
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.36, 0.58, 0.9, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    eyeat, look, fov = VIEWS["quarter" if view == "open" else view]
    cam = bpy.data.cameras.new("c")
    cam.angle = np.radians(fov)
    c = bpy.data.objects.new("c", cam)
    a, b = Vector((eyeat[0], -eyeat[2], eyeat[1])), Vector((look[0], -look[2], look[1]))
    c.location = a
    c.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(c)
    s.camera = c
    s.render.engine = "CYCLES"
    s.cycles.samples = int(samples)
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 4
    s.render.resolution_x = s.render.resolution_y = int(wide)
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.render.filepath = os.path.abspath(picture)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(*args)
