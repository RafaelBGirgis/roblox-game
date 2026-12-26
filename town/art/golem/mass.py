"""The rock that players pack onto their golem (MassConfig): more boulders over arms, legs, belly, back and head, as meshes of their own
that sit over the body of sculpt.py. The game makes them grow out of it, level by level (Shared/GolemMass).

    python3 art/golem/mass.py make body.json out/ Fieldstone       models them as big as they get, and exports them,
                                                                   with a light set for phones
    python3 art/golem/mass.py thin out/ body.json Fieldstone       only that light set again
    python3 art/golem/mass.py wear out/ base/ worn/ LeftArm=8,Head=3   the body in base/ (the light/ of export.py) with rock
                                                                   at these levels, for render.py

body.json comes from tests/preview/body_dump.luau. The shapes below are in the axes that sculpt.py draws in.
"""
import json, os, re, shutil, sys
from multiprocessing import Pool
import numpy as np
from scipy import ndimage as ND

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sculpt as S

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")


def upper_arm(f, d, s):
    f.join(f.box((s * 1.99, 0.1, 0), (1.56, 1.05, 1.52), 0.48), 0.02)


def lower_arm(f, d, s):
    f.join(f.box((s * 2.17, -0.55, -0.05), (1.98, 1.34, 1.84), 0.55), 0.02)
    f.join(f.ell((s * 2.44, -0.7, 0.05), (0.82, 0.72, 0.98)), 0.2)
    f.join(f.ell((s * 2.32, 0.0, -0.1), (1.08, 0.24, 1.14)), 0.08)  # the ledge at the elbow, for moss


def hand(f, d, s):
    f.join(f.box((s * 2.2, -1.44, -0.06), (1.96, 0.92, 1.8), 0.4), 0.02)
    fingers = np.full(f.n, 9, np.float32)
    for i in range(4):
        x, long = s * (1.5 + i * 0.46), (0.0, 0.07, 0.05, -0.05)[i]
        fingers = np.minimum(fingers, f.cap((x, -1.45, -0.76), (x, -1.86 - long, -0.86), 0.28, 0.265))
        fingers = np.minimum(fingers, f.cap((x, -1.86 - long, -0.86), (x, -2.14 - long, -0.74), 0.265, 0.23))
    f.join(fingers, 0.025)
    f.calm = np.maximum(f.calm, 0.45 * (1 - S.smooth(-0.05, 0.06, fingers)))


def upper_leg(f, d, s):
    f.join(f.ell((s * 0.78, -1.78, 0.24), (0.7, 0.48, 0.62)), 0.02)


def lower_leg(f, d, s):
    f.join(f.box((s * 0.86, -2.33, -0.03), (1.58, 0.94, 1.68), 0.42), 0.02)
    f.join(f.ell((s * 1.0, -2.6, 0.0), (0.72, 0.38, 0.8)), 0.2)
    f.join(f.ell((s * 0.86, -1.9, -0.3), (0.86, 0.17, 0.78)), 0.08)  # the ledge at the knee
    f.cut(f.X * s + 0.09, 0.02)  # not into the other leg


def foot(f, d, s):
    f.join(f.box((s * 0.88, -2.82, -0.14), (1.68, 0.46, 1.9), 0.2), 0.02)
    for i in range(4):
        f.join(f.ell((s * (0.26 + i * 0.4), -2.83, -1.12), (0.21, 0.2, 0.28)), 0.03)
    f.cut(f.X * s + 0.09, 0.02)


def belly(f, d):
    f.join(f.ell((0, -1.16, -0.5), (1.42, 0.56, 1.3)), 0.02)
    f.join(f.ell((0, -1.34, -0.3), (1.3, 0.54, 1.22)), 0.25)
    for s in (-1, 1):
        f.join(f.ell((s * 0.92, -0.62, -0.45), (0.38, 0.62, 0.86)), 0.25)


def back(f, d):
    """Below the town behind his shoulders, down to the hips; steep, so that ledges find room"""
    f.join(f.ell((0, -0.1, 0.72), (1.42, 0.88, 0.98)), 0.02)
    f.join(f.ell((-0.72, 0.08, 0.96), (0.76, 0.74, 0.76)), 0.2)
    f.join(f.ell((0.76, -0.06, 0.98), (0.72, 0.8, 0.76)), 0.2)
    f.join(f.ell((0.06, -0.78, 0.74), (1.2, 0.52, 0.84)), 0.25)


def head(f, d):
    y = 1.6
    f.Y, f.Z = f.Y - S.HEAD_Y, f.Z - S.HEAD_Z
    f.join(f.box((0, y - 0.7, -1.12), (1.3, 0.46, 0.86), 0.18), 0.02)  # a jaw
    for s in (-1, 1):
        f.join(f.ell((s * 0.74, y - 0.34, -0.95), (0.28, 0.42, 0.5)), 0.15)
        f.join(f.box((s * 0.44, y + 0.44, -1.2), (1.1, 0.36, 0.8), 0.13, S.turn(8, -s * 10, -s * 6)), 0.08)  # a brow
        f.cut(f.ell((s * 0.32, y + 0.09, -1.5), (0.3, 0.21, 0.7)), 0.05)
    for (x0, y0, r0), (x1, y1, r1) in zip(S.MOUTH[:-1], S.MOUTH[1:]):
        for z in np.arange(-1.9, -1.0, 0.06):
            f.cut(f.cap((x0, y0, z), (x1, y1, z), r0 * 1.5, r1 * 1.5), 0.015)
    f.Y, f.Z = f.Y + S.HEAD_Y, f.Z + S.HEAD_Z


# Mesh: (what makes it, the part that carries it, how far the space round that part is widened, where it shrinks to, in body
# units, or nothing for the middle of the body's own mesh)
MESHES = {
    "MassBelly1": (belly, "LowerTorso", ((0.5, 0.5, 1.0), (0.5, 0.7, 0.5)), (0, -1.0, -0.25)),
    "MassBack1": (back, "UpperTorso", ((0, 0.3, 0), (0, 0, 0)), (0, -0.2, 0.6)),
    "MassHead1": (head, "Head", ((0.1, 0.2, 0.3), (0.1, 0, 0)), (0, 1.4, -1.15)),
}
for side, sign in (("Left", -1), ("Right", 1)):
    for limb, pieces in (("Arm", (upper_arm, lower_arm, hand)), ("Leg", (upper_leg, lower_leg, foot))):
        for i, make in enumerate(pieces):
            part = side + make.__name__.title().replace("_", "")
            wide = ((0.1, 0.6 if make is hand else 0.1, 0.8), (1.0, 0.1, 0.8))
            if sign < 0:
                wide = ((1.0, *wide[0][1:]), (0.1, *wide[1][1:]))
            MESHES[f"Mass{side}{limb}{i + 1}"] = (make, part, wide, None)


SCATTERED = set()
LIGHT = (450, 1000, 1200)  # triangles of the light meshes: upper limbs, other limbs, belly, back and head


def solid(V, T, *more):
    """Without the walls of the little hollows inside the rock and other crumbs, which nobody sees and nothing can thin out"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    links = np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]]
    _, piece = connected_components(coo_matrix((np.ones(len(T) * 2), links), shape=(len(V), len(V))), directed=False)
    count = np.bincount(piece[T[:, 0]], minlength=piece.max() + 1)
    T = T[count[piece[T[:, 0]]] > len(T) * 0.02]
    used, back = np.unique(T, return_inverse=True)
    return V[used], back.reshape(-1, 3), *(m[used] for m in more)


def one(job):
    """A mesh of the rock, or a part of the body that shades it"""
    key, body, kind = job
    d = json.load(open(body))
    if key in MESHES and kind not in SCATTERED:
        SCATTERED.add(kind)
        S.KINDS[kind].stone *= 1.35  # bigger boulders than his own: they read as weight, and need fewer triangles
    S.scatter(kind)
    if key not in MESHES:
        made, _ = S.build(key, d)
        return [(None, key, field[::3, ::3, ::3], low) for field, low in made.values()]
    make, name, wide, _ = MESHES[key]
    _, low, high, sign = S.PARTS[name]
    S.PARTS[name] = (make, tuple(np.array(low) - wide[0]), tuple(np.array(high) + wide[1]), sign)
    S.OPENS = {}  # a closed heap: it is out of sight while one looks into the cave behind it
    made, f = S.build(name, d)
    field, low = made[name]
    field = S.largest(field)
    V, T, N = S.surface(field, low)
    V, T, N = solid(V, T, N)
    calm = ND.map_coordinates(f.calm, ((V - f.low) / S.VOX).T, order=1, mode="nearest")
    return [(key, name, (V, T, N, S.colours(V, N, None, calm)), low)]


def make(body, folder, kind="Fieldstone"):
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(folder)
    with Pool(4, maxtasksperchild=1) as pool:
        done = [r for rows in pool.imap_unordered(one, [(key, body, kind) for key in [*S.PARTS, *MESHES]]) for r in rows]
    shade = S.Shade()
    for key, _, field, low in done:
        if key is None:
            J = np.floor((low + np.argwhere(field < 0) * 3 * S.VOX - shade.LOW) / shade.STEP).astype(int)
            J = J[np.all((J >= 0) & (J < shade.full.shape), 1)]
            shade.full[tuple(J.T)] = 1
    shade.ready()
    for key, on, mesh, _ in done:
        if key:
            V, T, N, C = mesh
            C = C * shade.light(V, N)[:, None]
            np.savez(f"{folder}/{key}.npz", On=on, V=V.astype(np.float32), T=T.astype(np.int32), C=C.astype(np.float32))
    import export

    rest = json.load(open(body))["Poses"]["Rest"]
    text = open(f"{ROOT}/src/shared/Config/GolemMeshData/{kind}.luau").read()
    more = {}
    for key, (_, name, _, to) in MESHES.items():
        if to:
            at = np.array(to) - np.array(rest[name][:3])
        else:
            at = [float(v) for v in re.search(rf"\t{name} = .*?At = v\((.*?)\)", text, re.S).group(1).split(",")]
        more[key] = ", From = v(" + ", ".join(f"{v:.3f}" for v in at) + ")"
    export.main(folder, body, kind, folder + "/light", set="Mass", more=more, most={key: 4200 if to else 1800 if key.endswith("1") else 3000 for key, (*_, to) in MESHES.items()})
    thin(folder, body, kind)


def inside(kind, on, V):
    """Which corners (from the middle of the R15 part) lie so deep in that part of the body that nobody can see them"""
    import light
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    P, F, count = [], [], 0
    text = open(f"{ROOT}/src/shared/Config/GolemMeshData/{kind}.luau").read()
    for name, part, at in re.findall(r'\t(\w+) = \{\s+On = "(\w+)",\s+At = v\((.*?)\)', text, re.S):
        if part == on and not name.startswith("Door"):
            v, t, *_ = light.read(f"{ROOT}/src/server/Sculpture/Golem{kind}", name)
            P.append(v + [float(x) for x in at.split(",")])
            F.append(t + count)
            count += len(v)
    tree = BVHTree.FromPolygons(np.concatenate(P).tolist(), np.concatenate(F).tolist())
    step = np.arange(48) + 0.5
    down, round_ = np.arccos(1 - step / 24), np.pi * (1 + 5**0.5) * step
    ways = [Vector(w) for w in np.c_[np.cos(round_) * np.sin(down), np.sin(round_) * np.sin(down), np.cos(down)]]
    return np.array([all(tree.ray_cast(Vector(v), way)[0] is not None for way in ways) for v in V])


def thin(folder, body, kind="Fieldstone"):
    """The light set, Mass<kind>Light: what phones show and everybody from far away (see light.py). Same names and boxes."""
    import bpy
    import light  # so that art/pack.py is found as well
    import pack
    from scipy.spatial import cKDTree

    rest = json.load(open(body))["Poses"]["Rest"]
    out = pack.start(f"Mass{kind}Light")
    total = 0
    for key, (*_, to) in MESHES.items():
        m = np.load(f"{folder}/{key}.npz")
        on = str(m["On"])
        V, T, C = m["V"] - np.array(rest[on][:3]), m["T"], m["C"]
        low, high = V.min(0), V.max(0)
        most = LIGHT[2 if to else 0 if key.endswith("1") else 1]

        def less(V, T, count):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            mesh = bpy.data.meshes.new(key)
            mesh.from_pydata(V.tolist(), [], T.tolist())
            thing = bpy.data.objects.new(key, mesh)
            bpy.context.collection.objects.link(thing)
            thing.modifiers.new("less", "DECIMATE").ratio = min(1, count / len(T))
            bpy.context.view_layer.update()
            made = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            made.calc_loop_triangles()
            return np.array([v.co[:] for v in made.vertices]), np.array([t.vertices[:] for t in made.loop_triangles])

        # What is hidden in the body goes first, found on a mesh that is still fine enough
        P, t = less(V, T, 6000)
        P, t = solid(P, t[~inside(kind, on, P)[t].all(1)])
        P, t = less(P, t, most)
        P = (P - P.min(0)) / np.maximum(np.ptp(P, 0), 1e-6) * (high - low) + low
        face = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]])
        own = np.zeros_like(P)
        for i in range(3):
            np.add.at(own, t[:, i], face)
        used, back = np.unique(t, return_inverse=True)
        pack.write(out, key, P[used], back.reshape(-1, 3), C[cKDTree(V).query(P[used])[1]], own[used])
        total += len(t)
    print(f"{kind}: light {total} triangles")


def config():
    """The last level, and the size at none"""
    text = open(f"{ROOT}/src/shared/Config/MassConfig.luau").read()
    return int(re.search(r"MostLevel = (\d+)", text)[1]), float(re.search(r"SizeAtNone = ([\d.]+)", text)[1])


def wear(folder, base, worn, levels, kind="Fieldstone", body="/tmp/body.json"):
    """As Shared/GolemMass puts it on"""
    shutil.rmtree(worn, ignore_errors=True)
    shutil.copytree(base, worn)
    rest = json.load(open(body))["Poses"]["Rest"]
    text = open(f"{ROOT}/src/shared/Config/MassMeshData/{kind}.luau").read()
    most, least = config()
    for part, level in (row.split("=") for row in levels.split(",") if row):
        size = least + (1 - least) * int(level) / most
        for key in MESHES:
            if key[:-1] == "Mass" + part and int(level) > 0:
                m = dict(np.load(f"{folder}/light/{key}.npz"))
                to = [float(v) for v in re.search(rf"\t{key} = .*?From = v\((.*?)\)", text, re.S).group(1).split(",")]
                to = np.array(to) + np.array(rest[str(m["On"])][:3])
                m["V"] = to + (m["V"] - to) * size
                np.savez(f"{worn}/{key}.npz", **m)


if __name__ == "__main__":
    {"make": make, "thin": thin, "wear": wear}[sys.argv[1]](*sys.argv[2:])
