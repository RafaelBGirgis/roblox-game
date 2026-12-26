"""The cliff villages in the rock that players pack onto their golem (CliffConfig): ledges, what stands on them, stairs.

    python3 art/golem/cliffs.py town                        homes, garden, quarry, stairs and ladder, for every kind of golem
    python3 art/golem/cliffs.py ledges body.json Fieldstone  the ledges of one kind, and where they are at every level

Both write a full and a light set (phones, and everybody from far away). Run the first after a change of art/city, the second
after a change of the body or of mass.py; body.json comes from tests/preview/body_dump.luau.

A ledge has its origin where it leaves the rock, at the height people walk on; it looks to -Z, in body units. Every ledge has the
same room, so that everything fits on each.
"""
import glob, json, os, re, sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import light  # so that art/pack.py is found as well
import mass
import pack
import sculpt as S

CELL = 0.046
WIDE, DEEP = 0.5, 0.27  # the room of a ledge; DEEP from the rock to the lip
VARIANTS = 4
FINE = 0.02  # of the distance fields
LEDGE, LEDGE_LIGHT = 480, 170  # triangles
HOMES = 1500

# Where the ledges are, from the first that opens on: degrees (0 = front, 90 = outside, 180 = back), height in body units, and
# the ledge that its stairs come from. They are moved a little to where the rock suits them. No row lies level.
ARM = [(34, -0.98, 0), (74, -0.86, 1), (16, -0.52, 1), (112, -0.97, 2), (55, -0.46, 3), (-4, -0.92, 1), (94, -0.5, 5), (134, -0.55, 4)]
LEG = [(6, -2.0, 0), (38, -2.36, 1), (172, -2.05, 0), (140, -2.38, 3)]
BELLY = [(18, -1.0, 0), (-20, -0.88, 1), (52, -1.06, 1), (-54, -1.08, 2)]
LIMBS = {
    "LeftArm": ("LeftLowerArm", (-2.3, -0.05), -1, ARM),
    "RightArm": ("RightLowerArm", (2.3, -0.05), 1, ARM),
    "LeftLeg": ("LeftLowerLeg", (-0.88, 0), -1, LEG),
    "RightLeg": ("RightLowerLeg", (0.88, 0), 1, LEG),
    "Belly": ("LowerTorso", (0, -0.2), 1, BELLY),
}
STONE, WOOD, DARK, PALE = "#b8a48a", "#96623a", "#68422a", "#c4925c"


class Heap:
    """Triangles with corners of their own, so that every edge is hard. A plain one is for the light set: its houses are boxes
    with a roof, because nothing can thin out the real ones."""

    def __init__(self, seed, plain=False):
        self.plain, self.dice, self.V, self.C = plain, np.random.default_rng(seed), [], []

    def put(self, V, T, C):
        self.V.append(V[T].reshape(-1, 3))
        self.C.append(np.repeat(np.broadcast_to(C, V.shape)[T].mean(1), 3, 0))

    def beam(self, a, b, wide, high, colour, up=(0, 1, 0)):
        a, b = np.array(a, float), np.array(b, float)
        long = np.linalg.norm(b - a)
        z = (b - a) / long
        x = np.cross(up, z)
        if np.linalg.norm(x) < 1e-3:
            x = np.array([1.0, 0, 0])
        x /= np.linalg.norm(x)
        y = np.cross(z, x)
        P = np.array([(i, j, k) for i in (-0.5, 0.5) for j in (-0.5, 0.5) for k in (0, 1)])
        V = a + P[:, :1] * wide * x + P[:, 1:2] * high * y + P[:, 2:] * long * z
        T = np.array([t for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)) for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))])
        self.put(V, T, S.linear(colour) * self.dice.uniform(0.85, 1.12))

    def lump(self, at, r, colour, flat=1.0):
        """A bush, a boulder"""
        if self.plain:
            return self.beam(np.array(at) - [0, r * flat * 0.8, 0], np.array(at) + [0, r * flat * 0.8, 0], r * 1.6, r * 1.6, colour, (1, 0, 0))
        g = (1 + 5**0.5) / 2
        V = np.array([(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]) / 1.9
        T = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
        V = V * self.dice.uniform(0.85, 1.15, (12, 1)) * r * [1, flat, 1] + at
        self.put(V, T, S.linear(colour) * self.dice.uniform(0.88, 1.1))

    def house(self, name, at, turned, size, wall, roof):
        root = pack.ROOT
        text = open(f"{root}/src/shared/Config/CityMeshes/Homes.luau").read()
        style = {n: "#%02x%02x%02x" % tuple(int(x) for x in v.split(",")) for n, v in re.findall(r"(\w+) = rgb\((.*?)\)", open(f"{root}/src/shared/Config/CityStyle.luau").read())}
        c, s = np.cos(turned), np.sin(turned)
        R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
        if self.plain:
            a, high, over = 0.95, 1.5 if name[6] == "2" else 0.9, 1.25  # cells: half as wide, up to the eaves, the roof
            box = np.array([(x, y, z) for x in (-a, a) for y in (-0.1, high) for z in (-a, a)])
            sides = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
            top = np.array([(-over, high - 0.15, -over), (over, high - 0.15, -over), (over, high - 0.15, over), (-over, high - 0.15, over), (0, high + 1.35, -over), (0, high + 1.35, over)])
            gable = [(0, 4, 1), (2, 5, 3), (0, 3, 5), (0, 5, 4), (1, 4, 5), (1, 5, 2), (0, 1, 2), (0, 2, 3)]
            pane = np.array([(x, y, -a - 0.02) for x in (-0.55, -0.15, 0.2, 0.6) for y in (0.45, 0.95)])
            place = lambda V: (V * size) @ R.T + at
            self.put(place(box), np.array([t for q in sides for t in (q[:3], (q[0], q[2], q[3]))]), S.linear(style[wall]))
            self.put(place(top), np.array(gable), S.linear("#d9ab5e" if name[6] == "1" else style[roof]))
            self.put(place(pane), np.array([(0, 1, 3), (0, 3, 2), (4, 5, 7), (4, 7, 6)]), S.linear("#7a4a2c"))
            return
        for line in re.search(rf"\t{name} = \{{(.*?)\n\t\}},", text, re.S)[1].splitlines():
            piece = re.search(r'Mesh = "(\w+)", At = v\((.*?)\)', line)
            if piece is None:
                continue
            V, T, C, *_ = light.read(f"{root}/src/server/Sculpture/CityHomes", piece[1])
            tint = re.search(r'Tint = "(\w+)"', line)
            if tint:
                C = C * S.linear(style[wall if tint[1] == "Wall" else roof])
            if "Glass = true" in line:
                C = np.broadcast_to([1, 0.62, 0.2], C.shape)
            self.put(((V + [float(x) for x in piece[2].split(",")]) * size) @ R.T + at, T, C)

    def fence(self):
        """The rail along the lip, and the timber that holds the ledge up"""
        lip = lambda x: np.array([x, 0, -DEEP * 0.93 + 0.5 * x * x])
        posts = np.linspace(-0.44, 0.44, 3 if self.plain else 7) * WIDE
        for x in posts:
            self.beam(lip(x) - [0, 0.03, 0], lip(x) + [0, 0.05, 0], 0.01, 0.01, DARK, (1, 0, 0))
        for a, b in zip(posts[:-1], posts[1:]) if self.plain else zip(posts[:-1:2], posts[2::2]):
            self.beam(lip(a) + [0, 0.043, 0], lip(b) + [0, 0.043, 0], 0.008, 0.01, WOOD)
        self.beam([-WIDE * 0.4, -0.1, -DEEP * 0.8], [WIDE * 0.4, -0.1, -DEEP * 0.8], 0.024, 0.024, WOOD)
        for x in (-WIDE * 0.34, WIDE * 0.34):
            self.beam([x, -0.08, -DEEP * 0.84], [x * 0.85, -0.38, 0.03], 0.024, 0.024, DARK)

    def made(self):
        V = np.vstack(self.V)
        return V, np.arange(len(V)).reshape(-1, 3), np.vstack(self.C)


def homes(i, plain=False):
    h = Heap(20 + i, plain)
    h.fence()
    looks = (("House_2_1", "PlasterWarm", "RoofRed"), ("House_2_2", "Plaster", "RoofBlue"), ("House_2_3", "PlasterRose", "RoofOrange"),
             ("House_2_3", "PlasterWarm", "RoofTeal"), ("House_2_1", "Plaster", "RoofOrange"), ("House_2_2", "PlasterMint", "RoofRed"))
    for n, x in enumerate((-0.16, 0.0, 0.16)):
        name, wall, roof = looks[(i * 2 + n * (1 + i % 2)) % 6]
        up = (0.075, 0.02, 0.05)[i] if n == 1 else (0.0, 0.045)[(i + n // 2) % 2]
        at = np.array([x, up, -DEEP * 0.46 + (0.035 if n == 1 else 0)])
        if up > 0.01:  # higher houses stand on a stone foot
            h.beam(at - [0, 0.05, 0], at + [0, 0.004, 0], 0.145, 0.145, STONE)
        h.house(name, at, h.dice.uniform(-0.22, 0.22), CELL * h.dice.uniform(1.1, 1.2), wall, roof)
    for x in (-0.085, 0.09):
        h.lump([x, 0.015, -DEEP * 0.8], 0.024, "#4f8a2a")
    return h.made() if plain else less(*h.made(), HOMES, True)


def garden(_, plain=False):
    h = Heap(31, plain)
    h.fence()
    for n, x in enumerate((-0.17, -0.085, 0.0, 0.085)):  # beds with mushrooms
        h.beam([x, 0.006, -DEEP * 0.8], [x, 0.006, -DEEP * 0.1], 0.062, 0.026, "#5d3f28")
        for z in np.linspace(0.18, 0.72, 2 if plain else 4):
            at = np.array([x + h.dice.uniform(-0.01, 0.01), 0.02, -DEEP * z])
            if not plain:
                h.beam(at, at + [0, 0.03, 0], 0.012, 0.012, "#f0e2c8", (1, 0, 0))
            h.lump(at + [0, 0.036, 0], 0.021, ("#d8543c", "#e28a3c", "#c06aa8", "#d8543c")[n], 0.6)
    h.house("House_1_2", np.array([0.18, 0, -DEEP * 0.42]), 0.25, CELL * 0.95, "PlasterWarm", "RoofRed")
    return h.made()


def quarry(_, plain=False):
    h = Heap(32, plain)
    h.fence()
    for x, z, r in ((-0.19, 0.2, 0.05), (-0.13, 0.12, 0.062), (-0.2, 0.5, 0.034), (0.2, 0.75, 0.026)):
        h.lump([x, r * 0.5, -DEEP * z], r, "#cbb496", 0.85)
    for x, y, z in ((-0.06, 0.02, 0.66), (0.0, 0.02, 0.66), (-0.03, 0.055, 0.66), (0.06, 0.02, 0.68)):  # cut blocks
        h.beam([x, y, -DEEP * z - 0.02], [x, y, -DEEP * z + 0.03], 0.05, 0.036, "#dcc8a8")
    foot = np.array([0.0, 0, -DEEP * 0.4])  # a crane over the edge
    h.beam(foot, foot + [0, 0.2, 0], 0.022, 0.022, DARK, (1, 0, 0))
    h.beam(foot + [0, 0.13, 0.05], foot + [0, 0.22, -DEEP * 0.85], 0.018, 0.018, WOOD)
    h.beam(foot + [0, 0.215, -DEEP * 0.82], foot + [0, 0.07, -DEEP * 0.82], 0.005, 0.005, PALE, (1, 0, 0))
    h.beam(foot + [0, 0.07, -DEEP * 0.82], foot + [0, 0.03, -DEEP * 0.82], 0.045, 0.045, "#dcc8a8", (1, 0, 0))
    h.house("House_1_3", np.array([0.16, 0, -DEEP * 0.4]), -0.2, CELL * 0.95, "Plaster", "RoofRed")
    return h.made()


def stairs(_, plain=False):
    """From (-0.5, -0.5) up to (0.5, 0.5): the game stretches them between two ledges"""
    h, n = Heap(33), 5 if plain else 9
    for i in range(n):
        t = (i + 0.5) / n - 0.5
        h.beam([t, t, -0.5], [t, t, 0.5], 0.9 / n, 0.07, PALE)
    for z in (-0.42, 0.42):
        h.beam([-0.5, -0.56, z], [0.5, 0.44, z], 0.1, 0.09, WOOD)
        h.beam([-0.5, -0.1, z], [0.5, 0.9, z], 0.07, 0.05, DARK)
        for t in () if plain else (-0.46, 0, 0.46):
            h.beam([t, t, z], [t, t + 0.4, z], 0.03, 0.07, DARK, (1, 0, 0))
    return h.made()


def ladder(_, plain=False):
    """Upright, 1 high and 1 wide"""
    h = Heap(34)
    for x in (-0.42, 0.42):
        h.beam([x, -0.5, 0], [x, 0.5, 0], 0.16, 1, DARK, (0, 0, 1))
    for y in np.linspace(-0.42, 0.42, 5 if plain else 8):
        h.beam([-0.42, y, 0], [0.42, y, 0], 0.7, 0.045, PALE)
    return h.made()


def less(V, T, C, count, hard):
    """Fewer triangles in the same box: gives corners, triangles, colours and normals"""
    from scipy.spatial import cKDTree

    if hard:
        P, back = np.unique(V.round(5), axis=0, return_inverse=True)
        t = back.reshape(-1)[T]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    else:
        P, t = V, T
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new("less")
    mesh.from_pydata(P.tolist(), [], t.tolist())
    thing = bpy.data.objects.new("less", mesh)
    bpy.context.collection.objects.link(thing)
    thing.modifiers.new("less", "DECIMATE").ratio = min(1, count / len(t))
    bpy.context.view_layer.update()
    made = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    made.calc_loop_triangles()
    P = np.array([v.co[:] for v in made.vertices])
    t = np.array([x.vertices[:] for x in made.loop_triangles])
    low, high = V.min(0), V.max(0)
    P = (P - P.min(0)) / np.maximum(np.ptp(P, 0), 1e-6) * (high - low) + low
    if hard:  # each triangle has the colour of the one that was nearest
        middle = P[t].mean(1)
        P, colour = P[t].reshape(-1, 3), np.repeat(C[T].mean(1)[cKDTree(V[T].mean(1)).query(middle)[1]], 3, 0)
        return P, np.arange(len(P)).reshape(-1, 3), colour
    near, index = cKDTree(V).query(P, k=3)
    weight = 1 / (near + 0.001)
    return P, t, (C[index] * weight[..., None]).sum(1) / weight.sum(1)[:, None]


def write(set, shapes):
    """The full and the light set, of shapes by name: (full mesh, light mesh). Gives the line of each for the game."""
    lines = []
    full, thin = pack.start(set), pack.start(set + "Light")
    f = lambda v: ", ".join(f"{x:.4f}".rstrip("0").rstrip(".") for x in v)
    for key, ((V, T, C), (v, t, c)) in shapes.items():
        middle = pack.write(full, key, V, T, C)
        v = (v - v.min(0)) / np.maximum(np.ptp(v, 0), 1e-6) * np.ptp(V, 0) + V.min(0)  # the part keeps its size
        pack.write(thin, key, v, t, c)
        lines.append(f"\t{key} = {{ At = v({f(middle)}), Size = v({f(np.ptp(V, 0))}) }}, -- {len(T)} triangles, light {len(t)}\n")
    return lines


HEAD = "--!strict\n-- Written by art/golem/cliffs.py: {}\nlocal v = Vector3.new\n\nreturn table.freeze({{\n"
DATA = f"{pack.ROOT}/src/shared/Config/CliffMeshData"


def town():
    makers = {f"Homes{i + 1}": (homes, i) for i in range(3)}
    makers.update(Garden1=(garden, 0), Quarry1=(quarry, 0), Stairs=(stairs, 0), Ladder=(ladder, 0))
    lines = write("CliffTown", {key: (make(i), make(i, True)) for key, (make, i) in makers.items()})
    os.makedirs(DATA, exist_ok=True)
    with open(f"{DATA}/Town.luau", "w") as out:
        out.write(HEAD.format("what stands on the ledges of a cliff village.") + "".join(lines) + "})\n")
    print("".join(lines))


def ledge(i):
    """A shelf of a few boulders that tapers off into the rock below"""
    dice = np.random.default_rng(50 + i)
    keep, S.VOX = S.VOX, FINE
    f = S.Field((-0.42, -0.62, -0.48), (0.42, 0.14, 0.34))
    f.join(f.box((0, -0.05, -DEEP * 0.36), (WIDE, 0.11, DEEP * 1.3), 0.05), 0.02)
    for n in range(4):
        x = (n / 3 - 0.5) * WIDE * 0.82
        size = (WIDE * 0.37, 0.2 * dice.uniform(0.8, 1.3), DEEP * 1.05 * dice.uniform(0.8, 1.15))
        f.join(f.box((x, -0.13 - 0.025 * (n % 2), -DEEP * 0.32 + dice.uniform(-0.04, 0.03)), size, 0.06, S.turn(dice.uniform(-12, 12), dice.uniform(-15, 15), dice.uniform(-10, 10))), 0.03)
    f.join(f.cap((dice.uniform(-0.08, 0.08), -0.2, -DEEP * 0.25), (dice.uniform(-0.08, 0.08), -0.48, 0.1), DEEP * 0.45, 0.07), 0.07)
    f.join(f.box((0, -0.1, 0.12), (WIDE * 0.95, 0.24, 0.3), 0.08), 0.05)  # its root in the rock
    move = np.array([dice.uniform(-1, 1), dice.uniform(-1, 1), 0])  # other boulders for each
    I = np.argwhere(np.abs(f.d) < 0.1)
    P = f.low + I * FINE
    gap, stand, _ = S.boulders(P * 1.7 + move)
    top = np.clip((P[:, 1] + 0.05) / 0.03, 0, 1)
    f.d[tuple(I.T)] += ((0.04 * np.exp(-gap / 0.03) - 0.022 * np.clip(stand, -2, 1.5)) * (1 - 0.85 * top)).astype(np.float32)
    V, T, N = S.surface(S.largest(f.d), f.low)
    S.VOX = keep
    gap, stand, slow = S.boulders(V * 1.7 + move)
    rock, pale, joint, moss, grass, bright = [S.linear(c) for c in S.STYLE.colours]
    C = S.mix(np.broadcast_to(rock, V.shape), pale, 0.5 + 0.5 * np.clip(stand, -1, 1))
    C = S.mix(C, joint, 0.75 * np.exp(-gap / 0.035))
    C = S.mix(C, S.mix(np.broadcast_to(grass, V.shape), bright, 0.5 + 0.4 * slow), S.smooth(0.72, 0.88, N[:, 1] + 0.08 * slow))
    C = C * (1 - 0.35 * S.smooth(0.2, 0.95, -N[:, 1]))[:, None] * (1 - 0.3 * S.smooth(0.1, 0.5, -V[:, 1]))[:, None]
    V, T, C, _ = mass.solid(V, T, C, N)
    return less(V, T, C, LEDGE, False)


def ledges(body, kind="Fieldstone"):
    S.scatter(kind)
    rest = {k: np.array(v[:3]) for k, v in json.load(open(body))["Poses"]["Rest"].items()}
    most, least = mass.config()
    every = {k: int(n) for k, n in re.findall(r"(\w+) = (\d),", open(f"{pack.ROOT}/src/shared/Config/CliffConfig.luau").read())}

    def meshes(set):
        text = open(f"{pack.ROOT}/src/shared/Config/{set}MeshData/{kind}.luau").read()
        for name, on, at, more in re.findall(r'\t(\w+) = \{\s+On = "(\w+)",\s+At = v\((.*?)\),\s+Size = v\(.*?\)(.*?)\}', text, re.S):
            V, T, *_ = light.read(f"{pack.ROOT}/src/server/Sculpture/{set}{kind}", name)
            at = np.array([float(x) for x in at.split(",")])
            to = re.search(r"From = v\((.*?)\)", more)
            yield name, V + at, T, np.array([float(x) for x in to[1].split(",")]) if to else None, rest[on]

    bodies, rocks = list(meshes("Golem")), list(meshes("Mass"))
    lines = write("Cliff" + kind, {f"Ledge{i + 1}": (m, less(*m, LEDGE_LIGHT, False)) for i, m in enumerate(map(ledge, range(VARIANTS)))})
    out = HEAD.format(f"the ledges in the rock of a {kind} golem. Ledges: from the first on,\n-- From: the ledge its stairs come from (0: none), Out: where it looks, in degrees from the front round to the golem's\n-- right, At: where it is from the middle of the R15 part, by levels from the one that opens it on.")
    out += "\tShapes = {\n" + "".join("\t" + line for line in lines) + "\t},\n\tLimbs = {\n"
    for part, (on, axis, sign, sites) in LIMBS.items():
        trees = []
        own = [m for m in bodies if part == "Belly" and "Torso" in m[0] or part != "Belly" and m[0].startswith(part[:-3]) and part[-3:] in ("Arm", "Leg") and re.search("Arm|Hand" if part.endswith("Arm") else "Leg|Foot", m[0])]
        for level in range(1, most + 1):
            size, P, F, n = least + (1 - least) * level / most, [], [], 0
            for _, V, T, _, at in own:
                P.append(V + at), F.append(T + n)
                n += len(V)
            for name, V, T, to, at in rocks:
                if name[4:-1] == part:
                    P.append(to + (V - to) * size + at), F.append(T + n)
                    n += len(V)
            trees.append(BVHTree.FromPolygons(np.vstack(P).tolist(), np.vstack(F).tolist()))

        def reach(tree, a, y):
            """How far out the rock stands here: where the houses are, and under them"""
            o, side = np.array([np.sin(a), 0, -np.cos(a)]), np.array([np.cos(a), 0, np.sin(a)])
            far = []
            for x in np.linspace(-0.42, 0.42, 5) * WIDE:
                for up in (-0.2, -0.08, 0.03, 0.12, 0.2):
                    p = np.array([axis[0], y + up, axis[1]]) + side * x
                    hit = tree.ray_cast(Vector(p + o * 3), Vector(-o))[0]
                    far.append((np.array(hit) - p) @ o if hit else -1)
            far = np.array(far).reshape(5, 5)
            return far[:, 2:].max(), far[:, :2].min(1).mean(), far[:, 1].max(), o

        out += f'\t\t{part} = {{\n\t\t\tOn = "{on}",\n\t\t\tLedges = {{\n'
        for i, (degrees, y, link) in enumerate(sites):
            opens = (i + 1) * every[part]
            best = None
            for da in (-8, -4, 0, 4, 8):
                for dy in (-0.08, -0.04, 0, 0.04, 0.08):
                    a = np.radians((degrees + da) * sign)
                    cost = 0.002 * abs(da) + 0.3 * abs(dy)
                    for level in range(opens, most + 1):
                        wall, under, *_ = reach(trees[level - 1], a, y + dy)
                        cost += max(0, wall - under - 0.12) / (most + 1 - opens)
                    if best is None or cost < best[0]:
                        best = cost, a, y + dy
            cost, a, y = best
            places, before = [], -9
            for level in range(opens, most + 1):
                wall, under, foot, o = reach(trees[level - 1], a, y)
                before = max(before, min(wall - 0.05, under + 0.2), foot - DEEP * 0.5)  # its lip clear of rock that swells below; never back in
                places.append(np.array([axis[0], y, axis[1]]) + o * before - rest[on])
            f = lambda p: "v(" + ", ".join(f"{x:.3f}" for x in p) + ")"
            print(kind, part, i + 1, round(np.degrees(a)), round(y, 2), f"cost {cost:.3f}")
            out += f"\t\t\t\t{{ From = {link}, Out = {np.degrees(a):.0f}, At = {{ {', '.join(map(f, places))} }} }},\n"
        out += "\t\t\t},\n\t\t},\n"
    with open(f"{DATA}/{kind}.luau", "w") as file:
        file.write(out + "\t},\n})\n")


if __name__ == "__main__":
    {"town": town, "ledges": ledges}[sys.argv[1]](*sys.argv[2:])
