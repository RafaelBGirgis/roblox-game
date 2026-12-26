"""The shelves in the rock that players pack onto their golem (GridConfig, `Pack`): land for towns on the cliffs of arms and back.

    python3 art/golem/shelves.py plan body.json              where their land is: src/shared/Config/ShelfData.luau
    python3 art/golem/shelves.py rock body.json Fieldstone   the rock that carries it, for one kind of golem, with a light set

Run `plan` after a change of mass.py or of the body, then art/land/mountains.py for the turf, then `rock` for all five kinds.
body.json comes from tests/preview/body_dump.luau. A shelf runs round its limb, further out than the rock of every kind of golem
at its last level, so that its land is the same on all of them. Lengths are body units, angles go from the front (0) outwards.
"""
import json, os, re, sys
import bpy
import numpy as np
from scipy import ndimage as ND
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import light  # so that art/pack.py is found as well
import mass
import pack
import sculpt as S

CELL = 0.046
KINDS = ("Fieldstone", "Clay", "Slate", "Ember", "Crystal")
ROOM = 0.24  # above the ground, where houses stand: no rock may be there
# Limb: the part that carries its shelves, the axis they run round (x, z), and each from the first that opens on: the angle
# of its middle, its height, half its length along the rock and its depth
ARM = [(42, -0.26, 1.00, 0.50), (66, -0.82, 0.98, 0.46), (34, -1.38, 1.06, 0.48)]
BACK = [(167, 0.29, 1.00, 0.46), (193, -0.25, 1.04, 0.50), (167, -0.79, 1.00, 0.50)]
LIMBS = {"LeftArm": ("LeftLowerArm", (-2.3, -0.05), ARM), "Back": ("UpperTorso", (0.0, 0.1), BACK)}
SLOPE = 0.075  # the ground climbs this much from the lip to the rock
DATA = f"{pack.ROOT}/src/shared/Config"


def poses(body):
    return {k: np.array(v[:3]) for k, v in json.load(open(body))["Poses"]["Rest"].items()}


def tree(kind, rest, own, rock=True):
    """The body of a kind with all of its rock, for casting rays; `own` picks the meshes"""
    P, F, n = [], [], 0
    for set in ("Golem", "Mass") if rock else ("Golem",):
        text = open(f"{DATA}/{set}MeshData/{kind}.luau").read()
        for name, on, at in re.findall(r'\t(\w+) = \{\s*On = "(\w+)",\s*At = v\((.*?)\)', text, re.S):
            if own(name):
                V, T, *_ = light.read(f"{pack.ROOT}/src/server/Sculpture/{set}{kind}", name)
                P.append(V + [float(x) for x in at.split(",")] + rest[on])
                F.append(T + n)
                n += len(V)
    return BVHTree.FromPolygons(np.vstack(P).tolist(), np.vstack(F).tolist())


def mine(limb):
    if limb == "Back":
        return lambda name: name in ("UpperTorso", "LowerTorso", "MassBack1")
    return lambda name: "LeftArm" in name or name in ("LeftUpperArm", "LeftLowerArm", "LeftHand")


def far(trees, axis, a, y):
    """How far the rock of any of them stands out at an angle (radians) and a height"""
    o = np.array([-np.sin(a), 0, -np.cos(a)])
    p = np.array([axis[0], y, axis[1]])
    most = 0
    for t in trees:
        hit = t.ray_cast(Vector(p + o * 4), Vector(-o))[0]
        if hit is not None:
            most = max(most, (np.array(hit) - p) @ o)
    return most


def lip(limb, index, t):
    """How deep a shelf is at a share of its half length, -1..1: uneven, and it runs out at both ends"""
    s = index * 1.7 + (4 if limb == "Back" else 0)
    wave = 0.09 * np.sin(5.1 * t + s) + 0.06 * np.sin(11.3 * t + 2.1 * s)
    return np.clip(1 - np.abs(t) ** 4, 0, 1) ** 0.5 * (1 + wave)


def outline(limb, index, trees):
    """Angles, and for each how far out the rock and the lip of a shelf are; its middle, and how far from the axis that is"""
    _, axis, shelves = LIMBS[limb]
    middle, y, half, deep = shelves[index - 1]
    middle = np.radians(middle)
    A = middle + np.linspace(-1.4, 1.4, 113)
    wall = np.array([max(far(trees, axis, a, y + h) for h in np.linspace(0.0, ROOM, 6)) for a in A])
    wall = ND.gaussian_filter1d(ND.maximum_filter1d(wall, 5), 2.5)
    arc = np.interp(middle, A, wall) + deep / 2
    rim = wall + deep * np.array([lip(limb, index, (a - middle) * arc / half) for a in A])
    return A, wall, np.where(np.abs(A - middle) * arc < half, rim, 0), middle, arc


def round_axis(x, z, axis, middle):
    """Distance and angle of places from the axis of a limb"""
    dx, dz = x - axis[0], z - axis[1]
    turn = np.arctan2(-dx, -dz)
    turn = np.where(turn < middle - np.pi, turn + 2 * np.pi, np.where(turn > middle + np.pi, turn - 2 * np.pi, turn))
    return np.hypot(dx, dz), turn


def plan(body):
    rest = poses(body)
    lines = []
    for limb, (on, axis, shelves) in LIMBS.items():
        trees = [tree(kind, rest, mine(limb)) for kind in KINDS]
        for index, (_, y, half, deep) in enumerate(shelves, 1):
            A, wall, rim, middle, arc = outline(limb, index, trees)
            # Cells: a box around it, lined up so that the back is the same on both sides
            most = 60
            x = axis[0] + (np.arange(-most, most) + 0.5) * CELL
            z = axis[1] + (np.arange(-most, most) + 0.5) * CELL
            gx, gz = np.meshgrid(x, z)
            r, turn = round_axis(gx, gz, axis, middle)
            land = (r > np.interp(turn, A, wall) + 0.012) & (r < np.interp(turn, A, rim) - 0.01) & (np.abs(turn - middle) * arc < half)
            # One run of cells in each row, the longest; and what hangs together
            for _ in range(2):
                for row in land:
                    runs, n = ND.label(row)
                    if n > 1:
                        row &= runs == 1 + np.argmax(ND.sum(row, runs, range(1, n + 1)))
                parts, n = ND.label(land)
                land &= parts == 1 + np.argmax(ND.sum(land, parts, range(1, n + 1)))
                land = ND.binary_opening(land, np.ones((2, 2))) & land
            R, C = np.nonzero(land)
            r0, r1, c0, c1 = R.min(), R.max(), C.min(), C.max()
            land = land[r0 : r1 + 1, c0 : c1 + 1]
            rows, columns = land.shape
            centre = np.array([(x[c0] + x[c1]) / 2, y, (z[r0] + z[r1]) / 2]) - rest[on]
            spans = [(int(np.argmax(row)) + 1, columns - int(np.argmax(row[::-1]))) for row in land]
            # Where the steps from the shelf above arrive, and where those to the next one leave: at one end, then at the other
            side = 1 if index % 2 else -1
            y1, x1 = np.nonzero(land)
            wx, wz = x[c0] + x1 * CELL - axis[0], z[r0] + y1 * CELL - axis[1]
            t = (turn[r0 : r1 + 1, c0 : c1 + 1][land] - middle) * arc / half
            free = ND.binary_erosion(land)[land]

            def cell(share, out):
                """The land nearest to this share of the half length, this far between rock and lip"""
                a = middle + share * half / arc
                rad = np.interp(a, A, wall) * (1 - out) + np.interp(a, A, rim) * out
                far = np.hypot(wx + np.sin(a) * rad, wz + np.cos(a) * rad) + np.where(free, 0, 1)
                i = np.argmin(far)
                return int(x1[i]) + 1, int(y1[i]) + 1

            down = cell(side * 0.84, 0.5) if index < len(shelves) else None
            up = cell(-side * 0.8, 0.5) if index > 1 else cell(-0.55 if limb == "Back" else 0.0, 0.2)
            fall = None
            if limb == "Back":
                at0 = int(round((axis[0] - x[c0]) / CELL)) + 1
                fall = (at0 - 1, at0 + 1)
            level = [np.interp(middle, A, rim), np.interp(middle, A, wall)]
            at = ((axis[0] - x[c0]) / CELL + 1, (axis[1] - z[r0]) / CELL + 1)
            print(f"{limb}{index}: {columns} x {rows}, {land.sum()} cells")
            print("\n".join("".join(".#"[int(v)] for v in row) for row in land))
            for name, mirror in ((limb, False), *(((limb.replace("Left", "Right")), True),) * (limb != "Back")):
                s = [(columns + 1 - b, columns + 1 - a) for a, b in spans] if mirror else spans
                c = centre * [-1 if mirror else 1, 1, 1]
                f = lambda v: f"{v:.4f}".rstrip("0").rstrip(".")
                lines.append(
                    f"\t{name}{index} = {{\n\t\tCenter = v({', '.join(map(f, c))}),\n\t\tColumns = {columns},\n\t\tRows = {rows},\n"
                    f"\t\tAxis = {{ Column = {f(columns + 1 - at[0] if mirror else at[0])}, Row = {f(at[1])} }},\n"
                    f"\t\tLip = {f(level[0] / CELL)},\n\t\tWall = {f(level[1] / CELL)},\n"
                    f"\t\tLand = {{ {', '.join(f'{{ {a}, {b} }}' for a, b in s)} }},\n"
                    + "".join(f"\t\t{k} = {{ Column = {columns + 1 - e[0] if mirror else e[0]}, Row = {e[1]} }},\n" for k, e in (("Up", up), ("Down", down)) if e)
                    + (f"\t\tFall = {{ {fall[0]}, {fall[1]} }},\n" if fall else "")
                    + "\t},\n"
                )
    with open(f"{DATA}/ShelfData.luau", "w") as out:
        out.write(
            "--!strict\n-- Written by art/golem/shelves.py: the land of the shelves in a golem's packed rock (GridConfig). Center from the middle of\n"
            "-- the R15 part, Land the first and last column of each row. Axis: the middle of the limb they run round, in cells; Lip and\n"
            "-- Wall: how far from there the shelf ends and the rock begins, in its middle.\nlocal v = Vector3.new\n\n"
            "export type Shelf = {\n\tCenter: Vector3,\n\tColumns: number,\n\tRows: number,\n\tAxis: { Column: number, Row: number },\n"
            "\tLip: number,\n\tWall: number,\n\tLand: { { number } },\n\tUp: { Column: number, Row: number }, -- where one arrives from above\n"
            "\tDown: { Column: number, Row: number }?, -- where the steps to the next shelf leave\n\tFall: { number }?, -- first and last column of the water that falls from shelf to shelf\n}\n\nlocal ShelfData: { [string]: Shelf } = {\n" + "".join(lines) + "}\n\nreturn table.freeze(ShelfData)\n"
        )


LEVELS = (2, 5, 8)  # GridConfig.SHELF_LEVELS
FULL, LIGHT = 2600, 720  # triangles of one shelf


def solid(limb, index, d, trees):
    """The rock of a shelf: as high as its ground, thin at the lip and thicker towards the limb, and rooted deep in it, for
    at the first levels the packed rock behind it is still small"""
    _, axis, shelves = LIMBS[limb]
    _, y, half, deep = shelves[index - 1]
    A, wall, rim, middle, arc = outline(limb, index, trees)
    a = middle + np.linspace(-1, 1, 41) * (half / arc + 0.12)
    out = np.interp(a, A, np.maximum(rim, wall)) + 0.2
    x, z = axis[0] - np.sin(a) * out, axis[1] - np.cos(a) * out
    ix, iz = axis[0] - np.sin(a) * (np.interp(a, A, wall) - 0.6), axis[1] - np.cos(a) * (np.interp(a, A, wall) - 0.6)
    f = S.Field((min(x.min(), ix.min()), y - 0.75, min(z.min(), iz.min())), (max(x.max(), ix.max()), y + 0.2, max(z.max(), iz.max())))
    r, turn = round_axis(f.X, f.Z, axis, middle)
    W, L = np.interp(turn, A, wall), np.interp(turn, A, np.maximum(rim, wall + 0.02))
    t = (turn - middle) * arc / half
    top, off = S.slope(f, d, limb.replace("Arm", "") + "Cliff" + str(index))
    behind = np.maximum((np.abs(t) - 0.93) * half, r - W - 0.04)  # between the land and the limb
    off = np.minimum(off, behind)
    beyond = np.maximum(off, 0)
    ground = top - 0.045 - 0.4 * beyond - 3 * beyond**2
    share = np.clip((L - r) / np.maximum(L - W, 0.05), -0.5, 2)
    wave = 0.03 * np.sin(7 * t + index) + 0.02 * np.sin(17 * t + 2 * index)
    under = y - 0.17 - wave - 0.12 * np.maximum(share, 0) ** 1.3
    f.join(np.maximum(np.maximum(f.Y - ground, off - 0.13), np.maximum(under - f.Y, W - 0.5 - r)), 0.02)
    S.rock(f)
    f.cut(np.maximum(top - 0.03 - f.Y, off - 0.02), 0.001)  # the turf lies on it
    return S.largest(f.d), f.low


def lines_of(kind):
    """The data of this kind's rock without the lines of the shelves"""
    path = f"{DATA}/MassMeshData/{kind}.luau"
    text = open(path).read()
    return path, re.sub(r"\tMass\w+ = \{[^{}]*Level = [^{}]*\},[^\n]*\n", "", text)


def rock(body, kind, only=None):
    import bpy
    from scipy.spatial import cKDTree

    d, rest = json.load(open(body)), poses(body)
    S.KINDS[kind].stone *= 1.2
    S.scatter(kind)
    folders = [f"{pack.ROOT}/src/server/Sculpture/Mass{kind}{more}" for more in ("", "Light")]
    made, total = [], [0, 0]
    for limb, (on, axis, shelves) in LIMBS.items():
        trees = [tree(k, rest, mine(limb)) for k in KINDS]
        for index in range(1, len(shelves) + 1):
            field, low = solid(limb, index, d, trees)
            V, T, N = S.surface(field, low)
            C = S.colours(V, N * [1, 0.79, 1]) * (1 - 0.4 * S.smooth(0.2, 0.95, -N[:, 1]))[:, None]
            near = cKDTree(V)
            size = None
            for which, most in enumerate((FULL, LIGHT)):
                bpy.ops.wm.read_factory_settings(use_empty=True)
                mesh = bpy.data.meshes.new("shelf")
                mesh.from_pydata(V.tolist(), [], T.tolist())
                thing = bpy.data.objects.new("shelf", mesh)
                bpy.context.collection.objects.link(thing)
                thing.modifiers.new("less", "DECIMATE").ratio = min(1, most / len(T))
                bpy.context.view_layer.update()
                thin = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
                thin.calc_loop_triangles()
                P = np.array([v.co[:] for v in thin.vertices])
                t = np.array([x.vertices[:] for x in thin.loop_triangles])
                if size is None:
                    size = P.min(0), P.max(0)
                else:  # the same box, because the part keeps its size
                    P = (P - P.min(0)) / np.ptp(P, 0) * (size[1] - size[0]) + size[0]
                colour = C[near.query(P)[1]]
                for mirror in (False, True) if limb != "Back" else (False,):
                    name = f"Mass{limb.replace('Left', 'Right') if mirror else limb}{index + (1 if limb == 'Back' else 3)}"
                    turn = [-1 if mirror else 1, 1, 1]
                    for old in __import__("glob").glob(f"{folders[which]}/{name}_*.luau"):
                        os.remove(old)
                    pack.write(folders[which], name, P * turn, t[:, ::-1] if mirror else t, colour)
                    total[which] += len(t)
                    if which == 0:
                        at = ((size[0] + size[1]) / 2 - rest[on]) * turn
                        f = lambda v: ", ".join(f"{x:.4f}".rstrip("0").rstrip(".") for x in v)
                        made.append(
                            f'\t{name} = {{ On = "{on.replace("Left", "Right") if mirror else on}", At = v({f(at)}), Size = v({f(size[1] - size[0])}), '
                            f"From = v({f(at)}), Level = {LEVELS[index - 1]} }}, -- {len(t)} triangles\n"
                        )
    path, text = lines_of(kind)
    end = text.rindex("})")
    open(path, "w").write(text[:end] + "".join(sorted(made)) + text[end:])
    print(f"{kind}: shelves {total[0]} triangles, light {total[1]}")


if __name__ == "__main__":
    {"plan": plan, "rock": rock}[sys.argv[1]](*sys.argv[2:])
