"""The modelling kit of the city: buildings, walls, trees, props and people, made in Blender and written for Roblox.

Everything is in cells (one cell of the building grid = 1). Z is up, the front of a model looks to -Y, its footprint is
centred on the origin and stands on z = 0. An asset is a handful of *pieces*, each one MeshPart in the game:

    Wall   tinted in the game (plaster colours); give a shade from 0 to 1 instead of a colour
    Roof   tinted in the game (roof colours); a shade as well
    Trim   everything with fixed colours: timber, stone, doors, plants (names from CityStyle.Colors, or "#rrggbb")
    Glass  window panes; they light up at night (its colour does not matter, but Glow, GlowHot and GlowTeal make lamps and fires)
    any other name   a piece of its own with fixed colours, for parts that turn or sway (see spin / sway)

    with asset("House", level=2, variant=1, fit=(2, 2, 3), tints={"Wall": "Plaster", "Roof": "RoofRed"}):
        box((1.6, 1.4, 1.0), (0, 0, 0.5), piece="Wall")
        gable(1.8, 1.6, 0.8, (0, 0, 1.0))
        ...

`build.py` runs the modules, makes the pictures and writes the game's files. Budgets: see BUDGET in this file.
"""
import base64, math, os, random, re
from contextlib import contextmanager

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

HERE = os.path.dirname(os.path.abspath(__file__))
STYLE = os.path.join(HERE, "..", "..", "src", "shared", "Config", "CityStyle.luau")

# Triangles of one asset, all pieces together. Agreed for the whole game: the city's meshes together stay under 150,000
# triangles and 3 MB of text; a home is copied hundreds of times, so it is the lightest.
BUDGET = {"Homes": 1000, "Small": 300, "Raw": 1200, "Workshops": 1400, "Services": 2200, "Defence": 1800, "Kingdom": 4000,
          "Walls": 500, "Nature": 350, "Props": 250, "People": 400, "Hero": 2500}

TINTED = ("Wall", "Roof")
GLOWS = ("Glow", "GlowHot", "GlowTeal")  # put these colours into the piece "Glass": lamps and fires, lit day and night


def _palette():
    out = {}
    for name, r, g, b in re.findall(r"(\w+) = rgb\((\d+), (\d+), (\d+)\)", open(STYLE).read()):
        out[name] = (int(r) / 255, int(g) / 255, int(b) / 255)
    return out


PALETTE = _palette()


def colour(c):
    """sRGB from 0 to 1: a name from CityStyle, "#rrggbb", a shade (number) or a triple."""
    if isinstance(c, str):
        if c.startswith("#"):
            return tuple(int(c[i : i + 2], 16) / 255 for i in (1, 3, 5))
        return PALETTE[c]
    if isinstance(c, (int, float)):
        return (c, c, c)
    return tuple(c)[:3]


# ---- assets ---------------------------------------------------------------------------------------------------------


class Asset:
    def __init__(self, kind, level, variant, fit, group, tints, place):
        self.kind, self.level, self.variant, self.fit, self.group, self.place = kind, level, variant, fit, group, place
        self.key = f"{kind}_{level}_{variant}"
        self.tints = dict(tints or {})
        self.raw = {}  # piece -> [(V, faces, colours per face)]
        self.moves = {}  # piece -> ("Spin" | "Sway", axis, amount, pivot)
        self.smoke, self.marks = [], {}
        self.rnd = random.Random(f"{self.key}")
        self.meshes = {}  # piece -> dict(V, N, C, T) once finished


ASSETS = {}
_cur = None
_stack = [Matrix.Identity(4)]
_group = "Homes"


def group(name):
    """Every asset after this belongs to the group (the name of the game's files and of the budget)."""
    global _group
    _group = name


@contextmanager
def asset(kind, level=1, variant=1, fit=(1, 1, 1), tints=None, lean=0.03, ao=0.42, place="Deck"):
    """`lean`: how crooked the model stands, in cells. `ao`: how dark the corners get (0 = not at all)."""
    global _cur
    assert _cur is None, "an asset inside an asset"
    _cur = Asset(kind, level, variant, fit, _group, tints, place)
    _stack[:] = [Matrix.Identity(4)]
    try:
        yield _cur
        _finish(_cur, lean, ao)
        ASSETS[_cur.key] = _cur
    finally:
        _cur = None


@contextmanager
def at(loc=(0, 0, 0), rz=0, rx=0, ry=0, s=1):
    """Everything inside is moved, turned (degrees) and scaled. rz=90 turns the front to +X (the right), 180 to the back."""
    sc = Matrix.Diagonal((*((s, s, s) if not hasattr(s, "__len__") else s), 1))
    m = Matrix.Translation(loc) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X") @ sc
    _stack.append(_stack[-1] @ m)
    try:
        yield
    finally:
        _stack.pop()


def rnd():
    return _cur.rnd


def smoke(loc):
    """Where smoke leaves a chimney."""
    _cur.smoke.append(tuple(_stack[-1] @ Vector(loc)))


def mark(name, loc):
    """A named place the game may want (a door, a flag pole's top, a hand)."""
    _cur.marks[name] = tuple(_stack[-1] @ Vector(loc))


def spin(piece, axis=(0, 1, 0), pace=1.0, pivot=(0, 0, 0)):
    """The piece turns round `axis` through `pivot` (sails, water wheels)."""
    _cur.moves[piece] = ("Spin", tuple(_stack[-1].to_3x3() @ Vector(axis)), pace, tuple(_stack[-1] @ Vector(pivot)))


def sway(piece, axis=(0, 1, 0), degrees=6, pivot=(0, 0, 0)):
    """The piece rocks round `axis` through `pivot` (signs, flags, treetops)."""
    _cur.moves[piece] = ("Sway", tuple(_stack[-1].to_3x3() @ Vector(axis)), degrees, tuple(_stack[-1] @ Vector(pivot)))


def _add(bm, c, piece, vary=0.0, flat=False):
    """Takes a bmesh into the current asset. `vary`: every face a little lighter or darker (stones, tiles)."""
    if piece is None:
        piece = "Trim"
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.ensure_lookup_table()
    m = _stack[-1]
    V = np.array([tuple(m @ v.co) for v in bm.verts], np.float64).reshape(-1, 3)
    faces = [[v.index for v in f.verts] for f in bm.faces]
    if m.determinant() < 0:
        faces = [f[::-1] for f in faces]
    base = np.array(colour(c if c is not None else 1.0))
    r = _cur.rnd
    cols = [np.clip(base * (1 + r.uniform(-vary, vary)), 0, 1) if vary else base for _ in faces]
    _cur.raw.setdefault(piece, []).append((V, faces, cols, flat))
    bm.free()


def _default(piece, c):
    if c is None:
        return 1.0 if piece in TINTED else "Stone"
    return c


# ---- shapes ---------------------------------------------------------------------------------------------------------


def box(size, loc=(0, 0, 0), c=None, piece="Trim", rz=0, rx=0, ry=0, bevel=0.0, taper=1.0, vary=0.0):
    """A block, its middle at `loc`. `taper` narrows the top (0.8 = a fifth narrower). `bevel` rounds the edges once."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        k = taper if v.co.z > 0 else 1
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.45), segments=1, affect="EDGES")
    with at(loc, rz, rx, ry):
        _add(bm, _default(piece, c), piece, vary)


def lathe(profile, n=8, loc=(0, 0, 0), c=None, piece="Trim", turn=0.0, vary=0.0, squash=(1, 1), rz=0, rx=0, ry=0):
    """Turns a profile [(radius, z), ...] round Z with `n` sides: towers, barrels, wells, domes, trunks, cones.
    A radius of 0 at an end closes it to a point; otherwise the ends get lids. n=4 with turn=45 is a square."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * squash[0] * math.cos(math.radians(turn) + 2 * math.pi * i / n), r * squash[1] * math.sin(math.radians(turn) + 2 * math.pi * i / n), z)) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[i], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    if len(rings[0]) > 1:
        bm.faces.new(rings[0][::-1])
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    with at(loc, rz, rx, ry):
        _add(bm, _default(piece, c), piece, vary)


def cyl(r, h, loc=(0, 0, 0), c=None, piece="Trim", n=8, r2=None, **k):
    """An upright post or drum standing on `loc`; r2 is the radius at the top."""
    lathe([(r, 0), (r if r2 is None else r2, h)], n, loc, c, piece, **k)


def rod(a, b, r, c=None, piece="Trim", n=5):
    """A round bar from a to b: ropes, poles, branches."""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    _stack.append(_stack[-1] @ Matrix.Translation(a) @ q)
    try:
        lathe([(r, 0), (r, d.length)], n, (0, 0, 0), c, piece)
    finally:
        _stack.pop()


def sweep(profile, stations, c=None, piece="Trim", axis="x", vary=0.0, loc=(0, 0, 0), rz=0):
    """Pushes a closed outline [(u, z), ...] along an axis. stations: [(place along the axis, lift, scale), ...].
    axis "x": the outline lies in the YZ plane (u = y); axis "y": in the XZ plane (u = x)."""
    bm = bmesh.new()
    rings = []
    for s, lift, k in stations:
        ring = []
        for u, z in profile:
            p = (s, u * k, z * k + lift) if axis == "x" else (u * k, s, z * k + lift)
            ring.append(bm.verts.new(p))
        rings.append(ring)
    n = len(profile)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for ring in (rings[0], rings[-1]):
        for tri in tessellate_polygon([[Vector((u, z, 0)) for u, z in profile]]):
            try:
                bm.faces.new([ring[i] for i in tri])
            except ValueError:
                pass
    with at(loc, rz):
        _add(bm, _default(piece, c), piece, vary)


def _slope(half, rise, over, thick, courses, lip):
    """Outline of a pitched roof seen from its end: stepped courses of tiles outside, a plain underside."""
    run = half + over
    drop = rise * over / half  # the eaves hang lower than the wall top
    pts = []
    for side in (-1, 1):
        line = []
        for i in range(courses):
            u0, u1 = run * (1 - i / courses), run * (1 - (i + 1) / courses)
            z0, z1 = -drop + (rise + drop) * i / courses, -drop + (rise + drop) * (i + 1) / courses
            line += [(side * u0, z0 + thick + (lip if courses > 1 else 0)), (side * u1, z1 + thick)]
        pts.append(line)
    left, right = pts[0], pts[1][::-1]
    outer = left + right[1:] if abs(left[-1][0] - right[0][0]) < 1e-9 and abs(left[-1][1] - right[0][1]) < 1e-9 else left + right
    return outer + [(run, -drop), (0, rise - thick * 0.2), (-run, -drop)]


def gable(w, d, rise, loc=(0, 0, 0), ridge="x", over=0.14, thick=0.07, courses=3, sag=0.04, c=None, wall=None, piece="Roof",
          wallpiece="Wall", vary=0.07, ends=0.1, lip=0.035):
    """A pitched roof sitting on wall tops at `loc` (middle of the walls, at their top). The walls are w (X) by d (Y).
    ridge "x": the ridge runs left to right and the slopes face front and back; "y": the gable faces the front.
    `courses` rows of tiles step down each slope, `sag` lets the ridge hang, `ends` is the overhang past the gable walls.
    `wall` (a shade or colour) fills the two gable triangles in `wallpiece`; None leaves them open."""
    length, span = (w, d) if ridge == "x" else (d, w)
    prof = _slope(span / 2, rise, over, thick, courses, lip)
    half = length / 2 + ends
    stations = [(-half, sag * 0.6, 1), (0, -sag, 1), (half, sag * 0.6, 1)] if sag else [(-half, 0, 1), (half, 0, 1)]
    with at(loc):
        sweep(prof, stations, c, piece, axis=ridge, vary=vary)
        if wall is not None:
            tri = [(-span / 2, 0), (span / 2, 0), (0, rise)]
            t = 0.04
            for side in (-1, 1):
                s = side * (length / 2 - t)
                sweep(tri, [(s - t, 0, 1), (s + t, 0, 1)], wall, wallpiece, axis=ridge)


def spire(r, h, loc=(0, 0, 0), n=8, courses=3, flare=0.18, c=None, piece="Roof", turn=0.0, vary=0.07, tip=0.0, squash=(1, 1)):
    """A pointed roof on a tower or a square house (n=4, turn=45): stepped courses, flaring out at the eaves.
    `r` is the radius of the wall it sits on; `tip` > 0 leaves a flat top of that radius (for a knob or a flag)."""
    prof = [(r * 0.9, -0.02)]
    for i in range(courses):
        t0, t1 = i / courses, (i + 1) / courses
        r0 = (r + flare) * (1 - t0) ** 1.25 + tip * t0
        r1 = (r + flare) * (1 - t1) ** 1.25 + tip * t1
        prof += [(r0 + (0.03 if i else 0), h * t0 - (0.02 if i else 0.06)), (max(r1, tip) + 0.03 if i + 1 < courses else tip, h * t1)]
    lathe(prof, n, loc, c, piece, turn=turn, vary=vary, squash=squash)


def dome(r, h, loc=(0, 0, 0), n=10, rings=4, c=None, piece="Roof", vary=0.05, squash=(1, 1)):
    """Half an egg standing on `loc`."""
    prof = [(r * math.cos(math.pi / 2 * i / rings), h * math.sin(math.pi / 2 * i / rings)) for i in range(rings)] + [(0, h)]
    lathe(prof, n, loc, c, piece, vary=vary, squash=squash)


def blob(r, loc=(0, 0, 0), c="Leaf", piece="Trim", s=(1, 1, 1), bumps=0.18, detail=1, vary=0.06, seed=None):
    """A lumpy ball: treetops, bushes, boulders, heaps, thatch. detail 0 = 20 triangles, 1 = 80, 2 = 320."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    q = random.Random(seed if seed is not None else _cur.rnd.random())
    ph = [q.uniform(0, 6.28) for _ in range(6)]
    for v in bm.verts:
        d = v.co.normalized()
        k = 1 + bumps * (math.sin(d.x * 4.1 + ph[0]) * math.sin(d.y * 3.7 + ph[1]) + 0.6 * math.sin(d.z * 5.3 + ph[2] + d.x * 2)) * 0.7 + bumps * q.uniform(-0.35, 0.35)
        v.co = Vector((d.x * r * k * s[0], d.y * r * k * s[1], d.z * r * k * s[2]))
    with at(loc):
        _add(bm, c, piece, vary)


def plate(points, z0, z1, c=None, piece="Trim", vary=0.0):
    """A flat shape with an outline [(x, y), ...] (counterclockwise from above) between two heights: floors, ponds, paths."""
    bm = bmesh.new()
    low = [bm.verts.new((x, y, z0)) for x, y in points]
    top = [bm.verts.new((x, y, z1)) for x, y in points]
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[i], low[j], top[j], top[i]))
    for tri in tessellate_polygon([[Vector((x, y, 0)) for x, y in points]]):
        bm.faces.new([top[i] for i in tri])
        bm.faces.new([low[i] for i in tri][::-1])
    _add(bm, _default(piece, c), piece, vary)


# ---- the things houses are made of ----------------------------------------------------------------------------------


def walls(w, d, h, loc=(0, 0, 0), c=None, piece="Wall", taper=1.0, jetty=0.0, foot=None, footh=0.12):
    """A storey standing on `loc` (the middle of its floor). `foot`: a stone footing of that colour underneath it
    (the walls then start above it). Returns the height of the wall top."""
    z = loc[2]
    if foot:
        box((w + 0.1, d + 0.1, footh), (loc[0], loc[1], z + footh / 2), foot, "Trim", bevel=0.02, vary=0.06)
        z += footh
        h -= footh
    box((w + jetty * 2, d + jetty * 2, h), (loc[0], loc[1], z + h / 2), c, piece, taper=taper)
    return z + h


def frame(w, h, c="Beam", t=0.07, out=0.025, brace="x", posts=0, rail=True):
    """Timber framing on a wall w wide and h high. Use it inside `at(...)`: it lies in the XZ plane at y = 0 and looks
    to -Y, its bottom middle at the origin. brace: "x", "/", "\\", "v" or None. `posts` more uprights in between."""
    y = -out / 2
    for x in (-w / 2 + t / 2, w / 2 - t / 2):
        box((t, out, h), (x, y, h / 2), c)
    for i in range(posts):
        box((t * 0.85, out, h), (-w / 2 + w * (i + 1) / (posts + 1), y, h / 2), c)
    for z in ((t / 2, h - t / 2) if rail else (h - t / 2,)):
        box((w, out, t), (0, y, z), c)
    span = w / (posts + 1)
    a = math.degrees(math.atan2(h - 2 * t, span - t))
    ln = math.hypot(h - 2 * t, span - t)
    for i in range(posts + 1):
        x = -w / 2 + span * (i + 0.5)
        if brace in ("x", "/") or (brace == "v" and i % 2 == 0):
            box((ln, out * 0.9, t * 0.8), (x, y, h / 2), c, ry=-a)
        if brace in ("x", "\\") or (brace == "v" and i % 2 == 1):
            box((ln, out * 0.9, t * 0.8), (x, y, h / 2), c, ry=a)


def window(w=0.26, h=0.34, c="Beam", shutters=None, sill=True, bars=False, depth=0.04, arch=False, box_=None):
    """A window looking to -Y, its middle at the origin of the current `at`. The pane goes to the Glass piece.
    shutters: a colour, or None. box_: the colour of a flower box under it, or None. bars cost 24 triangles."""
    t = 0.035
    box((w + 2 * t, depth, h + 2 * t), (0, -depth / 2 + 0.004, 0), c)
    box((w, 0.02, h), (0, -depth, 0), "#ffe9a8", "Glass")
    if arch:
        lathe([(w / 2 + t, 0), (w / 2 + t, depth)], 8, (0, 0.004, h / 2), c, rx=90, squash=(1, 0.8))
        lathe([(w / 2, 0), (w / 2, 0.02)], 8, (0, -depth + 0.01, h / 2), "#ffe9a8", "Glass", rx=90, squash=(1, 0.8))
    if bars:
        box((t * 0.6, 0.016, h), (0, -depth - 0.012, 0), c)
        box((w, 0.016, t * 0.6), (0, -depth - 0.012, 0), c)
    if sill:
        box((w + 0.12, depth * 2, t), (0, -depth, -h / 2 - t * 1.5), c)
    if shutters:
        for x in (-1, 1):
            box((w * 0.46, 0.02, h + t), (x * (w / 2 + w * 0.25 + t), -0.012, 0), shutters, vary=0.05)
    if box_:
        box((w + 0.08, 0.09, 0.07), (0, -0.07, -h / 2 - 0.09), box_)
        for i in range(3):
            blob(0.045, ((i - 1) * w * 0.33, -0.075, -h / 2 - 0.035), _cur.rnd.choice(["Pink", "Yellow", "Red", "White"]), detail=0, bumps=0.1)


def door(w=0.3, h=0.5, c="Wood", framec="BeamDark", arch=False, depth=0.05, step="Stone", knob=True):
    """A door looking to -Y, its bottom middle at the origin of the current `at`."""
    t = 0.04
    box((w, depth * 0.6, h), (0, -depth * 0.3, h / 2), c, vary=0.04)
    for x in (-w / 2 - t / 2, w / 2 + t / 2):
        box((t, depth, h + t), (x, -depth / 2, (h + t) / 2), framec)
    box((w + 2 * t, depth, t), (0, -depth / 2, h + t / 2), framec)
    if arch:
        lathe([(w / 2 + t, 0), (w / 2 + t, depth)], 8, (0, 0, h), framec, rx=90, squash=(1, 0.7))
        lathe([(w / 2, -0.004), (w / 2, depth * 0.62)], 8, (0, 0, h), c, rx=90, squash=(1, 0.7))
    if knob:
        blob(0.022, (w * 0.3, -depth * 0.75, h * 0.48), "Gold", detail=0, bumps=0)
    if step:
        box((w + 0.16, 0.16, 0.05), (0, -0.09, 0.025), step, bevel=0.012)


def chimney(h, loc=(0, 0, 0), w=0.16, c="Brick", pot="StoneDark", smokes=True):
    """A chimney standing on `loc`; smoke leaves its top."""
    box((w, w, h), (loc[0], loc[1], loc[2] + h / 2), c, taper=0.86, vary=0.08)
    box((w * 1.15, w * 1.15, 0.05), (loc[0], loc[1], loc[2] + h), pot)
    if smokes:
        smoke((loc[0], loc[1], loc[2] + h + 0.06))


def stones(w, d, h, loc=(0, 0, 0), c="Stone", n=6, piece="Trim", seed=None):
    """A rough course of boulders filling a box w by d by h standing on `loc`: footings, garden walls, rubble."""
    q = random.Random(seed if seed is not None else _cur.rnd.random())
    for i in range(n):
        x = (i + 0.5) / n - 0.5
        s = q.uniform(0.8, 1.15)
        blob(h * 0.62 * s, (loc[0] + x * w, loc[1] + q.uniform(-0.1, 0.1) * d, loc[2] + h * 0.45), c, piece, s=(max(w / n / h, 0.8), max(d / h * 0.6, 0.7), 1), detail=0, bumps=0.2, vary=0.1, seed=q.random())


def tree(h=1.6, r=0.5, loc=(0, 0, 0), leaf="Leaf", bark="Bark", kind="round", piece="Trim", crown=None):
    """round: a leafy crown of three lumps. pine: stacked cones. `crown`: a piece name for the top, to let it sway."""
    q = _cur.rnd
    top = crown or piece
    with at(loc):
        if kind == "pine":
            cyl(r * 0.14, h * 0.3, (0, 0, 0), bark, piece, n=5, r2=r * 0.09)
            for i in range(3):
                k = 1 - i * 0.27
                lathe([(r * k, 0), (r * k * 0.55, h * 0.16), (0.0, h * 0.42)], 6, (0, 0, h * (0.2 + i * 0.22)), leaf, top, turn=i * 25, vary=0.1)
        else:
            lathe([(r * 0.2, 0), (r * 0.12, h * 0.3), (r * 0.1, h * 0.55)], 5, (0, 0, 0), bark, piece)
            blob(r, (0, 0, h * 0.72), leaf, top, s=(1, 1, 0.85), vary=0.1)
            blob(r * 0.62, (r * 0.55, q.uniform(-0.2, 0.2) * r, h * 0.55), leaf, top, vary=0.1, detail=0)
            blob(r * 0.55, (-r * 0.5, q.uniform(-0.3, 0.3) * r, h * 0.6), leaf, top, vary=0.1, detail=0)


# ---- finishing: lean, normals, shade in the corners -------------------------------------------------------------------


def _finish(a, lean, ao):
    # the game colours panes by day and night, so they are white here; what always burns is a piece named after its light
    for V, faces, cols, flat in a.raw.pop("Glass", []):
        light = next((g for g in GLOWS if np.abs(np.array(PALETTE[g]) - cols[0]).max() < 0.12), "Glass")
        a.raw.setdefault(light, []).append((V, faces, [np.ones(3)] * len(faces), flat))
    if "Glass" in a.moves and "Glass" not in a.raw:  # a lamp that swings
        move = a.moves.pop("Glass")
        for piece in GLOWS:
            if piece in a.raw:
                a.moves[piece] = move
    q = a.rnd
    ph = [q.uniform(0, 6.28) for _ in range(4)]
    H = max(a.fit[2], 1)

    def warp(V):
        z = V[:, 2:3]
        k = (np.clip(z, 0, None) / H) ** 1.3 * lean * H * 0.5
        dx = np.sin(z * 1.3 + ph[0]) * k + np.sin(V[:, 1:2] * 2.1 + ph[1]) * lean * 0.25 * np.clip(z, 0, 1)
        dy = np.sin(z * 1.1 + ph[2]) * k + np.sin(V[:, 0:1] * 2.3 + ph[3]) * lean * 0.25 * np.clip(z, 0, 1)
        return V + np.concatenate([dx, dy, np.zeros_like(dx)], 1)

    allV, allT = [], []
    base = 0
    built = {}
    for piece, parts in a.raw.items():
        P, Nf, C, T, key = [], [], [], [], []
        for V, faces, cols, flat in parts:
            V = warp(V) if (lean and piece not in a.moves) else V
            for f, col in zip(faces, cols):
                p = V[f]
                n = np.zeros(3)
                for i in range(len(f)):  # Newell
                    u, w = p[i], p[(i + 1) % len(f)]
                    n += np.cross(u, w)
                area = np.linalg.norm(n)
                if area < 1e-10:
                    continue
                n /= area
                for i in range(1, len(f) - 1):
                    start = len(P)
                    for j in (0, i, i + 1):
                        P.append(p[j]); Nf.append(n * area); C.append(col)
                    T.append((start, start + 1, start + 2))
        if not T:
            continue
        P, Nf, C = np.array(P), np.array(Nf), np.array(C, np.float64)
        # corners at one place share a normal when their faces turn less than 38 degrees from each other
        unit = Nf / np.linalg.norm(Nf, axis=1, keepdims=True)
        where = {}
        for i, p in enumerate(np.round(P, 4)):
            where.setdefault(tuple(p), []).append(i)
        N = unit.copy()
        for ids in where.values():
            if len(ids) > 1:
                ids = np.array(ids)
                close = unit[ids] @ unit[ids].T > math.cos(math.radians(38))
                s = close.astype(float) @ Nf[ids]
                N[ids] = s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-12)
        built[piece] = [P, N, C, np.array(T)]
        allV.append(P)
        allT.append(np.array(T) + base)
        base += len(P)
    if ao and allV:
        V = np.concatenate(allV)
        T = np.concatenate(allT)
        g = 40.0
        ground = np.array([[-g, -g, 0], [g, -g, 0], [g, g, 0], [-g, g, 0]], float)
        tree_ = BVHTree.FromPolygons([tuple(v) for v in np.concatenate([V, ground])], [tuple(int(i) for i in t) for t in T] + [(len(V), len(V) + 1, len(V) + 2, len(V) + 3)])
        dirs = []
        qd = random.Random(7)
        while len(dirs) < 20:
            d = Vector((qd.gauss(0, 1), qd.gauss(0, 1), qd.gauss(0, 1)))
            if d.length > 1e-3:
                dirs.append(d.normalized())
        reach = 0.55
        for piece, (P, N, C, _) in built.items():
            if piece == "Glass" or piece in GLOWS:
                continue
            shade = np.ones(len(P))
            cache = {}
            for i in range(len(P)):
                k = (tuple(np.round(P[i], 3)), tuple(np.round(N[i], 2)))
                if k not in cache:
                    n = Vector(N[i]); o = Vector(P[i]) + n * 0.012
                    hit = 0.0
                    for d in dirs:
                        dd = d if d.dot(n) > 0 else -d
                        dd = (dd + n * 0.6).normalized()
                        r = tree_.ray_cast(o, dd, reach)
                        if r[0] is not None and r[1].dot(dd) < 0:  # not the inside of a block it is sunk into
                            hit += 1 - r[3] / reach
                    cache[k] = 1 - ao * min(1.0, hit / len(dirs) * 1.9)
                shade[i] = cache[k]
            C *= shade[:, None]
    for piece, (P, N, C, T) in built.items():
        # weld corners that agree in place, normal and colour
        keyed, index, order = {}, np.empty(len(P), np.int64), []
        for i in range(len(P)):
            k = (tuple(np.round(P[i], 4)), tuple(np.round(N[i], 2)), tuple(np.round(C[i] * 255)))
            if k not in keyed:
                keyed[k] = len(order); order.append(i)
            index[i] = keyed[k]
        order = np.array(order)
        a.meshes[piece] = dict(V=P[order], N=N[order], C=np.clip(C[order], 0, 1), T=index[T])
    a.triangles = sum(len(m["T"]) for m in a.meshes.values())
    a.raw = None


# ---- Blender and Roblox ----------------------------------------------------------------------------------------------

_GAME = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # (x, y, z) here -> (-x, z, y) in the game: front to -Z, Y up


def game(p):
    return np.asarray(p, float) @ _GAME.T


def tint_of(a, piece):
    if piece in GLOWS:
        return colour(piece)
    if piece == "Glass":
        return colour("#ffe9a8")
    t = a.tints.get(piece)
    return colour(t) if t is not None else (1, 1, 1)


def to_blender(a, loc=(0, 0, 0), rz=0, tints=None):
    """Puts a finished asset into the Blender scene for a picture, coloured as in the game. Returns the objects."""
    out = []
    for piece, m in a.meshes.items():
        me = bpy.data.meshes.new(f"{a.key}_{piece}")
        me.from_pydata(m["V"].tolist(), [], m["T"].tolist())
        tint = np.array(colour((tints or {}).get(piece)) if (tints or {}).get(piece) is not None else tint_of(a, piece))
        col = m["C"] * tint
        lin = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
        att = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        att.data.foreach_set("color", np.c_[lin, np.ones(len(lin))].astype(np.float32).ravel())
        loops = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", loops)
        me.normals_split_custom_set_from_vertices(m["N"].tolist())
        me.materials.append(_material(piece == "Glass" or piece in GLOWS))
        o = bpy.data.objects.new(me.name, me)
        o.location = loc
        o.rotation_euler = (0, 0, math.radians(rz))
        bpy.context.collection.objects.link(o)
        out.append(o)
    return out


def _material(glass):
    name = "CityGlass" if glass else "City"
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    a = m.node_tree.nodes.new("ShaderNodeAttribute")
    a.attribute_name = "Col"
    m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    if glass:
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 0.6
    return m
