"""Which side of a face is seen: the game draws only the front of a triangle, Blender's pictures draw both.

    turned, thin = facing(V, T)      # T with every piece whose back is what one sees turned round;
                                     # thin: sheets that are seen from both sides are left (Data.Sheet, MeshPart.DoubleSided)
    T = T[~hidden(V, T, thin)]       # without the triangles nobody can see from anywhere: inside other parts, behind boards
As a program it looks through what is exported already (all sets, or those named), repairs it and says so:
    python3 art/kit/facing.py [--dry] [WorldFen ...]
"""
import base64, glob, math, os, re, sys

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.dirname(os.path.dirname(os.path.abspath(__file__)))]
import bpy  # mathutils comes with it
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

RAYS = 44  # along each side of a view
SHEET = 0.04  # share of what is seen that may be a back before a model counts as thin sheets
TOWN = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def pieces(V, T):
    """A number for each triangle: joined by edges that both run through in turn, so that they look to one side"""
    _, at = np.unique(np.round(V, 3), axis=0, return_inverse=True)
    T = at.reshape(-1)[T]
    over = {}
    for f, t in enumerate(T):
        for k in range(3):
            over.setdefault((t[k], t[(k + 1) % 3]), []).append(f)
    root = list(range(len(T)))

    def find(a):
        while root[a] != a:
            root[a] = root[root[a]]
            a = root[a]
        return a

    for (a, b), here in over.items():
        for f in here:
            for g in over.get((b, a), ()):
                root[find(f)] = find(g)
    return np.array([find(f) for f in range(len(T))])


def seen(V, T):
    """How often rays from all round, a little from above, meet the front and the back of each triangle first"""
    P = V[T]
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    tree = BVHTree.FromPolygons(V.tolist(), T.tolist())
    front, back = np.zeros(len(T)), np.zeros(len(T))
    far = np.linalg.norm(V, axis=1).max() * 2.2
    for a, e in [(a, e) for e in (6, 32) for a in range(0, 360, 45)] + [(20, 80)]:
        a, e = np.radians(a + 7), np.radians(e)
        d = -np.array([np.cos(e) * np.cos(a), np.sin(e), np.cos(e) * np.sin(a)])  # the game's axes: Y is up
        x = np.cross(d, (0, 1, 0))
        x /= np.linalg.norm(x)
        y = np.cross(x, d)
        u, w = V @ x, V @ y
        for i in np.linspace(u.min(), u.max(), RAYS):
            for j in np.linspace(w.min(), w.max(), RAYS):
                f = tree.ray_cast(Vector(x * i + y * j - d * far), Vector(d))[2]
                if f is not None:
                    (back if n[f] @ d > 0 else front)[f] += 1
    return front, back


def facing(V, T, neon=False):
    """V in the game's axes. Returns T, whether it is made of thin sheets, and which triangles were turned"""
    V, T = np.asarray(V, float), np.asarray(T, int).copy()
    front, back = seen(V, T)
    group = pieces(V, T)
    many = group.max() + 1
    f, b = np.bincount(group, front, many), np.bincount(group, back, many)
    wrong = ((b > f * 1.5) & (b >= 3))[group]
    # What glows is mostly panes on a wall: only what nobody could ever see is wrong there
    wrong = ((b >= 3) & (f == 0))[group] if neon else wrong
    T[wrong] = T[wrong][:, ::-1]
    front, back = np.where(wrong, back, front), np.where(wrong, front, back)
    thin = not neon and back.sum() > SHEET * (front.sum() + back.sum())
    return T, bool(thin), wrong


def hidden(V, T, thin=False):
    """Which triangles no straight line from outside reaches, tried from seven points of each in 48 directions"""
    P = V[T]
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    tree, off = BVHTree.FromPolygons(V.tolist(), T.tolist()), np.ptp(V, axis=0).max() * 2e-4
    k = np.arange(48) + 0.5
    z, turn = 1 - k / 24, k * math.pi * (1 + 5**0.5)
    ways = np.stack([np.sqrt(1 - z * z) * np.cos(turn), z, np.sqrt(1 - z * z) * np.sin(turn)], -1)
    spots = np.array([(1, 1, 1), (2.4, 0.3, 0.3), (0.3, 2.4, 0.3), (0.3, 0.3, 2.4), (1.35, 1.35, 0.3), (1.35, 0.3, 1.35), (0.3, 1.35, 1.35)]) / 3

    def out(f):
        for side in (n[f], -n[f]) if thin else (n[f],):
            open_ = ways[ways @ side > 0.03]
            for spot in spots @ P[f] + side * off:
                if any(tree.ray_cast(Vector(spot), Vector(d))[2] is None for d in open_):
                    return True
        return False

    return np.array([not out(f) for f in range(len(T))], bool)


def load(folder, name):
    files = glob.glob(f"{folder}/{name}_[0-9]*.luau")
    files.sort(key=lambda f: int(re.search(r"_(\d+)\.luau$", f)[1]))
    data = base64.b64decode("".join(re.search(r'return "(.*)"', open(f).read())[1] for f in files))
    nv, nt = np.frombuffer(data[:8], "<u4")
    size = np.frombuffer(data[8:20], "<f4").astype(float)
    corner = np.frombuffer(data[20 : 20 + 12 * nv], np.dtype([("at", "<u2", 3), ("normal", "i1", 3), ("colour", "u1", 3)]))
    T = np.frombuffer(data[20 + 12 * nv :], "<u2").reshape(-1, 3).astype(int)
    return files, data, size, corner, T


def rewrite(folder, name, files, data, corner, T, wrong, gone):
    """The same file with the wrong triangles turned and the hidden ones gone; a corner that both kinds use becomes two"""
    corner = corner.copy()
    used, other = np.zeros(len(corner), bool), np.zeros(len(corner), bool)
    used[T[wrong].ravel()] = True
    other[T[~wrong].ravel()] = True
    both = np.nonzero(used & other)[0]
    twin = np.arange(len(corner))
    twin[both] = len(corner) + np.arange(len(both))
    T = T.copy()
    T[wrong] = twin[T[wrong]]
    corner = np.concatenate([corner, corner[both]])
    flip = np.unique(T[wrong])
    corner["normal"][flip] = -corner["normal"][flip]
    kept, T = np.unique(T[~gone], return_inverse=True)
    corner, T = corner[kept], T.reshape(-1, 3)
    import pack

    head = np.array([len(corner), len(T)], "<u4").tobytes() + data[8:20]
    text = base64.b64encode(head + corner.tobytes() + T.astype("<u2").tobytes()).decode()
    for old in files:
        os.remove(old)
    for i in range(0, len(text), pack.SCRIPT):
        with open(f"{folder}/{name}_{i // pack.SCRIPT + 1}.luau", "w") as out:
            out.write(f'--!strict\n-- Written by art/pack.py\nreturn "{text[i : i + pack.SCRIPT]}"\n')


def main():
    dry = "--dry" in sys.argv
    root = f"{TOWN}/src/server/Sculpture"
    for name in [a for a in sys.argv[1:] if a[0] != "-"] or sorted(os.path.basename(d) for d in glob.glob(f"{root}/World*")):
        folder, index = f"{root}/{name}", f"{TOWN}/src/shared/Config/ModelData/{name}.luau"
        text = open(index).read()
        for key in sorted({re.sub(r"_\d+\.luau$", "", os.path.basename(f)) for f in glob.glob(f"{folder}/*.luau")}):
            files, data, size, corner, T = load(folder, key)
            V = (corner["at"] / 65535 - 0.5) * size
            turned, thin, wrong = facing(V, T, key.endswith("_glow") or "Rune" in key)
            gone = hidden(V, turned, thin)
            row = re.search(rf"^\t{key} = \{{(.*?)\}},$", text, re.M | re.S)
            had = row is not None and "Sheet = true" in row[1]
            if wrong.any() or gone.any() or thin != had:
                print(f"{name}/{key}: of {len(T)} triangles {wrong.sum()} turned, {gone.sum()} hidden{', thin sheets' if thin else ''}", flush=True)
            if dry:
                continue
            if wrong.any() or gone.any():
                rewrite(folder, key, files, data, corner, turned, wrong, gone)
            if row and (thin != had or gone.any()):
                inside = re.sub(r",?\s*Sheet = true", "", row[1]).strip().rstrip(",") + (", Sheet = true" if thin else "")
                inside = re.sub(r"Tris = \d+", f"Tris = {(~gone).sum()}", inside)
                text = text.replace(row[0], f"\t{key} = {{ {inside} }},")
        if not dry and text != open(index).read():
            open(index, "w").write(text)


if __name__ == "__main__":
    main()
