"""Draws a district as the game puts it together, from what tests/city_street.luau writes.

    lune run tests/city_street.luau /tmp/street LeftShoulder
    python3 art/city/town.py /tmp/street/scene.json out/town.png [ZOOM, 1 = the whole district] [X Z of the middle, studs]

Options by environment: SAMPLES (48), PCT (100).
"""
import json, os, sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build, kit

scene = json.load(open(sys.argv[1]))
zoom = float(sys.argv[3]) if len(sys.argv) > 3 else 1
off = [float(x) for x in sys.argv[4:6]] or [0, 0]
bpy.ops.wm.read_factory_settings(use_empty=True)

# Every mesh around its own middle, one unit wide each way, in the game's axes
META = {}
for name in ("homes", "raw", "workshops", "services", "kingdom", "props", "people"):
    for a in build.load(name):
        for piece, m in a.meshes.items():
            G, N = kit.game(m["V"]), kit.game(m["N"])
            low, high = G.min(0), G.max(0)
            META[f"{a.key}_{piece}"] = ((G - (low + high) / 2) / np.maximum(high - low, 1e-6), m["T"], m["C"], N)

# x, y, z of the game to Blender's x, -z, y
AXES = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
lin = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def primitive(shape):
    import bmesh

    bm = bmesh.new()
    if shape in ("Ball", "Ellipsoid"):
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.5)
    elif shape == "Cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.5, radius2=0.5, depth=1,
                              matrix=Matrix.Rotation(np.pi / 2, 4, "Y"))
    else:
        bmesh.ops.create_cube(bm, size=1)
        if shape == "Wedge":  # the slope falls to -Z
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0 and v.co.z < 0], context="VERTS")
            bmesh.ops.contextual_create(bm, geom=bm.verts)
            bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    V = np.array([v.co for v in bm.verts])
    T = np.array([[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return V, T, np.ones((len(V), 3)), None


cache = {}
for i, p in enumerate(scene["parts"]):
    if p["clear"] > 0.95:
        continue
    key = p.get("mesh") or p["shape"]
    if key not in META:
        META[key] = primitive(p["shape"])
    V, T, C, N = META[key]
    look = (key, tuple(round(x, 3) for x in p["color"]), p["glow"])
    me = cache.get(look)
    if me is None:
        me = cache[look] = bpy.data.meshes.new(str(look))
        me.from_pydata(V.tolist(), [], T.tolist())
        att = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        att.data.foreach_set("color", np.c_[lin(C * np.array(p["color"])), np.ones(len(V))].astype(np.float32).ravel())
        me.materials.append(kit._material(p["glow"]))
    o = bpy.data.objects.new(f"p{i}", me)
    x, y, z, *r = p["cf"]
    M = Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))
    o.matrix_world = AXES @ M @ Matrix.Diagonal((*p["size"], 1))
    bpy.context.collection.objects.link(o)

s = bpy.context.scene
s.render.engine = "CYCLES"
s.cycles.samples = int(os.environ.get("SAMPLES", 48))
s.cycles.use_denoising = True
s.cycles.max_bounces = 4
s.view_settings.view_transform = "Standard"
s.render.resolution_x, s.render.resolution_y = 1800, 1100
s.render.resolution_percentage = int(os.environ.get("PCT", 100))
s.world = bpy.data.worlds.new("w")
s.world.use_nodes = True
s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.72, 1.0, 1)
s.world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.lights.new("sun", "SUN")
sun.energy, sun.angle, sun.color = 3.4, 0.05, (1, 0.93, 0.8)
so = bpy.data.objects.new("sun", sun)
so.rotation_euler = (0.9, 0, -0.66)
bpy.context.collection.objects.link(so)
cam = bpy.data.cameras.new("c")
co = bpy.data.objects.new("c", cam)
x, y, z = scene["middle"]
mid = AXES @ Vector((x + off[0], y, z + off[-1]))
d = Vector((0.35, 1, 0.85)).normalized()  # the front of the golem is -Z, Blender's +Y
cam.lens = 60
co.location = mid + d * 26 / zoom
co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
bpy.context.collection.objects.link(co)
s.camera = co
s.render.filepath = os.path.abspath(sys.argv[2])
bpy.ops.render.render(write_still=True)
