"""Writes the models of a set for the game, and a picture of them.

    python3 art/kit/export.py art/world/nature.py [--only Oak,Pine] [--sheet /tmp/nature.jpg] [--dry]

The file holds functions with a capital letter that take a Model (see model.py). It becomes
    src/server/Sculpture/<Set>/<Name>_<n>.luau    the mesh as text (art/pack.py)
    src/shared/Config/ModelData/<Set>.luau        its size, middle, weight and mean colour, for Shared/Models
<Set> is the file's name with a capital letter; `# set: Name` in its first lines says otherwise. With --only, the others stay.
"""
import argparse, glob, importlib.util, json, os, re, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
import bpy
import numpy as np
import model as K
import pack
from facing import facing, hidden

TOWN = os.path.dirname(os.path.dirname(HERE))


def corners(mesh):
    """Corners with a normal each; one that lies on a sharp edge becomes several"""
    V, T = mesh.V, mesh.T
    a, b, c = (V[T[:, i]] for i in range(3))
    face = np.cross(b - a, c - a)
    unit = face / np.maximum(np.linalg.norm(face, axis=1), 1e-12)[:, None]
    round_ = np.cos(np.radians(mesh.S))
    at = [[] for _ in V]
    for f, t in enumerate(T):
        for k in t:
            at[k].append(f)
    P, N, C, new = [], [], [], {}
    for k, faces in enumerate(at):
        groups = []
        for f in faces:
            fits = [g for g in groups if any(unit[f] @ unit[o] > round_[k] for o in g)]
            groups = [g for g in groups if g not in fits] + [[f] + sum(fits, [])]
        for g in groups:
            n = face[g].sum(0)
            size = np.linalg.norm(n)
            for f in g:
                new[f, k] = len(P)
            P.append(V[k])
            N.append(n / size if size > 1e-12 else (0, 0, 1))
            C.append(mesh.C[k])
    return np.array(P), np.array(N), np.array(C), np.array([[new[f, k] for k in t] for f, t in enumerate(T)])


def game(P):
    """Blender's Z up and +Y ahead to the game's Y up and -Z ahead"""
    return np.stack([P[:, 0], P[:, 2], -P[:, 1]], -1)


def ready(mesh, neon=False):
    """V, N, C, T in the game's axes, and whether it is of thin sheets that are seen from both sides"""
    T = mesh.T
    a, b, c = (mesh.V[T[:, i]] for i in range(3))
    T = T[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9]
    T, thin, _ = facing(game(mesh.V), T, neon)
    T = T[~hidden(game(mesh.V), T, thin)]
    P, N, C, T = corners(K.Mesh(mesh.V, T, mesh.C, mesh.S))
    return game(P), game(N), C, T, thin


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("file")
    ask.add_argument("--only")
    ask.add_argument("--sheet")
    ask.add_argument("--dry", action="store_true", help="only the picture")
    given = ask.parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    text = open(given.file).read()
    named = re.search(r"^# set: (\w+)", text, re.M)
    base = os.path.basename(given.file)[:-3]
    name = named.group(1) if named else base[0].upper() + base[1:]
    spec = importlib.util.spec_from_file_location(base, given.file)
    source = importlib.util.module_from_spec(spec)
    sys.path.insert(0, os.path.dirname(os.path.abspath(given.file)))
    spec.loader.exec_module(source)
    makers = [
        (key, value) for key, value in vars(source).items()
        if key[0].isupper() and callable(value) and getattr(value, "__module__", "") == base and not isinstance(value, type)
    ]
    only = set(given.only.split(",")) if given.only else None
    folder, index = f"{TOWN}/src/server/Sculpture/{name}", f"{TOWN}/src/shared/Config/ModelData/{name}.luau"
    rows = {}
    if only and os.path.exists(index):
        # Over several lines too, as StyLua writes long rows
        for key, inside in re.findall(r"^\t(\w+) = \{(.*?)\},$", open(index).read(), re.M | re.S):
            rows[key] = f"\t{key} = {{ {' '.join(inside.split()).rstrip(',')} }},\n"
    if not given.dry:
        os.makedirs(folder, exist_ok=True)
    stone = getattr(source, "ROUGH", ())
    made = []
    for key, maker in makers:
        if only and key not in only:
            continue
        started = time.time()
        m = K.Model(key)
        maker(m)
        pieces = m.finished()
        for part, mesh, neon in pieces:
            V, N, C, T, thin = ready(mesh, neon or "Rune" in part)  # a rune lies on its stone: its back is never seen
            low, high = V.min(0), V.max(0)
            size, middle = high - low, (low + high) / 2
            f = lambda v: ", ".join(f"{x:.3f}".rstrip("0").rstrip(".") for x in v)
            mean = ", ".join(str(int(x)) for x in (K.srgb(C.mean(0)) * 255).round())
            rows[part] = f"\t{part} = {{ Size = v({f(size)}), At = v({f(middle)}), Tris = {len(T)}, Color = c({mean}){', Neon = true' if neon else ''}{', Stone = true' if part in stone else ''}{', Sheet = true' if thin else ''} }},\n"
            if not given.dry:
                for old in glob.glob(f"{folder}/{part}_[0-9]*.luau"):
                    os.remove(old)
                pack.write(folder, part, V, T, C, N)
        made.append((key, pieces))
        print(f"{key}: {sum(len(p[1].T) for p in pieces)} triangles, {time.time() - started:.1f} s", flush=True)
    if not given.dry:
        if not only:
            keep = set(rows)
            for old in glob.glob(f"{folder}/*.luau"):
                if re.sub(r"_\d+\.luau$", "", os.path.basename(old)) not in keep:
                    os.remove(old)
        with open(index, "w") as out:
            out.write(
                f"--!strict\n-- Written by art/kit/export.py from {os.path.relpath(given.file, TOWN)}; Shared/Models reads it.\nlocal v, c = Vector3.new, Color3.fromRGB\n\nreturn table.freeze({{\n"
                + "".join(rows[k] for k in sorted(rows)) + "})\n"
            )
        if shutil.which("stylua"):
            subprocess.run(["stylua", index], cwd=os.path.dirname(TOWN), check=True)
    if given.sheet:
        import picture
        picture.sheet([(key, pieces, 0) for key, pieces in made], given.sheet)


if __name__ == "__main__":
    main()
