"""Small things modelled in Blender for the screens: icons and the pieces that frames are made of.

    with picture("Bread"):
        ball(...)            # Z is up, the eye looks from the front (-Y), a little from above and from the right

Every picture is lit from the upper left, like the buildings on the golem's shoulders, and gets a thin dark contour, so that
it reads on grass, sky and cloth alike. Materials are matt with a little unevenness: nothing is plain plastic.
"""
import math, os, random
from contextlib import contextmanager

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

_mats, _made, _stack = {}, [], [Matrix.Identity(4)]
PICTURES = {}


def linear(c):
    c = tuple(int(c[i : i + 2], 16) / 255 for i in (1, 3, 5))
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(c, kind="matt"):
    """kind: matt, wood (grain along the longest side), stone, cloth, leather, metal, glow, wet"""
    key = (c, kind)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(f"{c}{kind}")
    m.use_nodes = True
    t, new = m.node_tree, m.node_tree.nodes.new
    s = t.nodes["Principled BSDF"]
    rgb = linear(c)
    s.inputs["Roughness"].default_value = {"metal": 0.34, "wet": 0.16}.get(kind, 0.78)
    s.inputs["Metallic"].default_value = 0.75 if kind == "metal" else 0
    s.inputs["Specular IOR Level"].default_value = 0.6 if kind == "wet" else 0.25
    if kind == "glow":
        s.inputs["Emission Color"].default_value = (*rgb, 1)
        s.inputs["Emission Strength"].default_value = 2.2
    where, noise, ramp = new("ShaderNodeTexCoord"), new("ShaderNodeTexNoise"), new("ShaderNodeMapRange")
    stretch = new("ShaderNodeMapping")
    size, scale, depth = {
        "wood": (3.2, (0.5, 5, 5), 0.42),
        "stone": (3.0, (1, 1, 1), 0.34),
        "cloth": (5.0, (1, 1, 1), 0.2),
        "leather": (2.4, (1, 1, 1), 0.3),
    }.get(kind, (2.2, (1, 1, 1), 0.16))
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = size, 4
    stretch.inputs["Scale"].default_value = scale
    t.links.new(where.outputs["Object"], stretch.inputs["Vector"])
    t.links.new(stretch.outputs[0], noise.inputs["Vector"])
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = 0.3, 0.7
    ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = 1 - depth, 1 + depth
    t.links.new(noise.outputs[0], ramp.inputs["Value"])
    times = new("ShaderNodeVectorMath")
    times.operation = "SCALE"
    times.inputs[0].default_value = rgb
    t.links.new(ramp.outputs[0], times.inputs["Scale"])
    t.links.new(times.outputs[0], s.inputs["Base Color"])
    if kind in ("wood", "stone", "metal"):
        bump = new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = {"wood": 0.35, "stone": 0.45, "metal": 0.12}[kind]
        bump.inputs["Distance"].default_value = 0.06
        t.links.new(noise.outputs[0], bump.inputs["Height"])
        t.links.new(bump.outputs[0], s.inputs["Normal"])
    _mats[key] = m
    return m


@contextmanager
def at(loc=(0, 0, 0), rx=0, ry=0, rz=0, s=1):
    sc = Matrix.Diagonal((*((s, s, s) if not hasattr(s, "__len__") else s), 1))
    turn = [Matrix.Rotation(math.radians(a), 4, x) for a, x in ((rz, "Z"), (ry, "Y"), (rx, "X"))]
    _stack.append(_stack[-1] @ Matrix.Translation(loc) @ turn[0] @ turn[1] @ turn[2] @ sc)
    try:
        yield
    finally:
        _stack.pop()


def _object(bm, c, kind, bevel=0.0, smooth=True, loc=(0, 0, 0), rx=0, ry=0, rz=0, soft=0):
    me = bpy.data.meshes.new("m")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("o", me)
    bpy.context.scene.collection.objects.link(o)
    with at(loc, rx, ry, rz):
        o.matrix_world = _stack[-1]
    me.materials.append(material(c, kind))
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, 3, "ANGLE", math.radians(35)
    if soft:
        sub = o.modifiers.new("s", "SUBSURF")
        sub.levels = sub.render_levels = soft
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
        w = o.modifiers.new("w", "WEIGHTED_NORMAL")
        w.keep_sharp = True
    _made.append(o)
    return o


def box(size, loc=(0, 0, 0), c="#888888", kind="matt", bevel=0.05, rx=0, ry=0, rz=0, taper=1.0, wobble=0.0, seed=1):
    """Its middle at `loc`. `taper` narrows the top; `wobble` pushes the corners about, as if cut by hand."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    r = random.Random(seed)
    for v in bm.verts:
        k = taper if v.co.z > 0 else 1
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        v.co += Vector([r.uniform(-wobble, wobble) for _ in range(3)])
    return _object(bm, c, kind, bevel, True, loc, rx, ry, rz)


def lathe(profile, loc=(0, 0, 0), c="#888888", kind="matt", n=40, bevel=0.0, rx=0, ry=0, rz=0, bumps=0.0, seed=1):
    """Turns [(radius, z), ...] round Z."""
    bm = bmesh.new()
    r = random.Random(seed)
    phase = [r.uniform(0, 6.3) for _ in range(3)]
    rings = []
    for radius, z in profile:
        ring = []
        for i in range(n):
            a = i / n * math.tau
            k = 1 + bumps * (math.sin(3 * a + phase[0]) + 0.6 * math.sin(5 * a + phase[1])) / 1.6
            ring.append(bm.verts.new((radius * k * math.cos(a), radius * k * math.sin(a), z)))
        rings.append(ring)
    for low, high in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((low[i], low[j], high[j], high[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(bm, c, kind, bevel, True, loc, rx, ry, rz)


def cyl(r, h, loc=(0, 0, 0), c="#888888", kind="matt", bevel=0.04, r2=None, **k):
    """A drum, its middle at `loc`."""
    return lathe([(r, -h / 2), (r if r2 is None else r2, h / 2)], loc, c, kind, bevel=bevel, **k)


def ball(r, loc=(0, 0, 0), c="#888888", kind="matt", s=(1, 1, 1), bumps=0.0, seed=1, rx=0, ry=0, rz=0, detail=4):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    rn = random.Random(seed)
    waves = [(Vector([rn.uniform(-1, 1) for _ in range(3)]).normalized() * rn.uniform(2, 5), rn.uniform(0, 6)) for _ in range(6)]
    for v in bm.verts:
        k = 1 + bumps * sum(math.sin(v.co.dot(w) + p) for w, p in waves) / 3
        v.co = Vector((v.co.x * r * s[0] * k, v.co.y * r * s[1] * k, v.co.z * r * s[2] * k))
    return _object(bm, c, kind, 0, True, loc, rx, ry, rz)


def rock(r, loc=(0, 0, 0), c="#8f8a80", kind="stone", s=(1, 1, 1), cuts=11, seed=1, bevel=0.06, rx=0, ry=0, rz=0):
    """A ball with flat sides cut into it: stones, ore, gems without order."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
    rn = random.Random(seed)
    for _ in range(cuts):
        n = Vector([rn.gauss(0, 1) for _ in range(3)]).normalized()
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=n * r * rn.uniform(0.66, 0.86), plane_no=n, clear_outer=True)
        edges = [e for e in bm.edges if e.is_boundary]
        if edges:
            bmesh.ops.holes_fill(bm, edges=edges)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=bm.verts, edges=bm.edges)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    return _object(bm, c, kind, bevel, True, loc, rx, ry, rz)


def tube(points, r, c="#888888", kind="matt", r2=None, n=14, loc=(0, 0, 0), rx=0, ry=0, rz=0, closed=False):
    """A round bar along points (smoothed): ropes, handles, stalks."""
    P = [Vector(p) for p in points]
    line = []
    count = len(P)
    for i in range(count if closed else count - 1):
        a, b, cc, d = (
            (P[(i - 1) % count], P[i], P[(i + 1) % count], P[(i + 2) % count])
            if closed
            else (P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, count - 1)])
        )
        for k in range(8):
            t = k / 8
            line.append(0.5 * ((2 * b) + (cc - a) * t + (2 * a - 5 * b + 4 * cc - d) * t * t + (3 * b - a - 3 * cc + d) * t ** 3))
    if not closed:
        line.append(P[-1])
    bm = bmesh.new()
    rings, up = [], Vector((0.13, 0.2, 1)).normalized()
    for i, p in enumerate(line):
        ahead = line[(i + 1) % len(line)] if closed or i + 1 < len(line) else p
        behind = line[i - 1] if closed or i else p
        way = (ahead - behind).normalized()
        side = way.cross(up).normalized()
        top = side.cross(way)
        radius = r + ((r2 if r2 is not None else r) - r) * i / (len(line) - 1)
        rings.append([bm.verts.new(p + side * math.cos(a) * radius + top * math.sin(a) * radius) for a in [k / n * math.tau for k in range(n)]])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for low, high in pairs:
        for i in range(n):
            bm.faces.new((low[i], low[(i + 1) % n], high[(i + 1) % n], high[i]))
    if not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(bm, c, kind, 0, True, loc, rx, ry, rz)


def slab(points, thick, c="#888888", kind="matt", bevel=0.04, loc=(0, 0, 0), rx=0, ry=0, rz=0, puff=0.0):
    """A flat shape standing up: outline [(x, z), ...], its thickness along Y. The front looks at the eye."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -thick / 2, z)) for x, z in points]
    back = [bm.verts.new((x, thick / 2, z)) for x, z in points]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(points)):
        j = (i + 1) % len(points)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(bm, c, kind, bevel, True, loc, rx, ry, rz)


def ring(n, r, start=0.0):
    return [(r * math.cos(start + i / n * math.tau), r * math.sin(start + i / n * math.tau)) for i in range(n)]


def curve(points, steps=8):
    """A smooth closed outline through points, for `slab`."""
    P, out, n = [Vector(p) for p in points], [], len(points)
    for i in range(n):
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % n], P[(i + 2) % n]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


# ---- pictures -------------------------------------------------------------------------------------------------------


@contextmanager
def picture(name, size=(128, 128), high=2.3, tilt=20, turn=0, contour=2.2, centre=(0, 0, 0)):
    """`high`: how much of the world fits in the picture's height. `tilt`: degrees from above; 0 for what lies flat."""
    _made.clear()
    _stack[:] = [Matrix.Identity(4)]
    yield
    PICTURES[name] = dict(objects=list(_made), size=size, high=high, tilt=tilt, turn=turn, contour=contour, centre=centre)
    for o in _made:
        o.hide_render = True
    _made.clear()


def stage(samples):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples, s.cycles.use_denoising, s.cycles.max_bounces = samples, True, 4
    s.render.film_transparent = True
    s.render.image_settings.file_format, s.render.image_settings.color_mode = "PNG", "RGBA"
    s.view_settings.view_transform, s.view_settings.look = "Standard", "None"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.74, 0.95, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.62
    for name, turn, power, colour, wide in (
        ("key", (48, 0, -38), 3.4, (1, 0.93, 0.8), 0.25),
        ("rim", (-58, 0, -28), 1.7, (1, 0.8, 0.55), 0.4),
    ):
        o = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        o.data.energy, o.data.color, o.data.angle = power, colour, wide
        o.rotation_euler = [math.radians(a) for a in turn]
        s.collection.objects.link(o)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    s.collection.objects.link(cam)
    s.camera = cam


def shoot(name, folder, over=2):
    from PIL import Image, ImageFilter

    p, s = PICTURES[name], bpy.context.scene
    for o in p["objects"]:
        o.hide_render = False
    w, h = p["size"]
    s.render.resolution_x, s.render.resolution_y = w * over, h * over
    tilt, turn = math.radians(p["tilt"]), math.radians(p["turn"])
    way = Vector((math.sin(turn) * math.cos(tilt), -math.cos(turn) * math.cos(tilt), math.sin(tilt)))
    cam = s.camera
    cam.data.ortho_scale = p["high"] * max(1, w / h)
    cam.location = Vector(p["centre"]) + way * 20
    cam.rotation_euler = (-way).to_track_quat("-Z", "Y").to_euler()
    path = os.path.join(folder, f"{name}.png")
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in p["objects"]:
        o.hide_render = True
    image = Image.open(path).convert("RGBA")
    if p["contour"]:
        a = np.asarray(image.getchannel("A"), float) / 255
        wide = p["contour"] * over
        r = int(wide + 1)
        y, x = np.mgrid[-r : r + 1, -r : r + 1]
        a = np.pad(a, r)
        edge = np.zeros_like(a)
        for dy, dx in zip(*np.where(np.hypot(x, y) <= wide)):
            edge = np.maximum(edge, np.roll(a, (dy - r, dx - r), (0, 1)))
        edge = edge[r:-r, r:-r]
        dark = Image.new("RGBA", image.size, (38, 26, 22, 255))
        dark.putalpha(Image.fromarray((edge * 235).astype("uint8")).filter(ImageFilter.GaussianBlur(0.5 * over)))
        image = Image.alpha_composite(dark, image)
    image.resize((w, h), Image.LANCZOS).save(path)


def sheet_of(wide, high, c, wave, kind="cloth", loc=(0, 0, 0), outline=None, steps=60, thick=0.03):
    """Cloth or parchment hanging before the eye. wave(x, z) pushes it towards the eye; outline(u, v) -> (x, z) shapes it
    from u, v between -1 and 1."""
    bm = bmesh.new()
    grid = []
    for j in range(steps + 1):
        row = []
        for i in range(steps + 1):
            u, v = i / steps * 2 - 1, j / steps * 2 - 1
            x, z = outline(u, v) if outline else (u * wide / 2, v * high / 2)
            row.append(bm.verts.new((x, -wave(x, z), z)))
        grid.append(row)
    for j in range(steps):
        for i in range(steps):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    o = _object(bm, c, kind, 0, True, loc)
    s = o.modifiers.new("t", "SOLIDIFY")
    s.thickness, s.offset = thick, -1
    return o
