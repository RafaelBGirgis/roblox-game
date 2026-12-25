"""Small things: the buildable decorations of the group "Small" (CityConfig, `small(...)`: W wide, 1 deep, H high), and
the props the game scatters to bring a town to life (set "Props", not buildable).

Everything is one fixed look, so nearly all of it is in Trim. Glass: what gives light (lamp panes, a candle, the golem's
heart). Moving pieces: Lamp (CaveLamp), Crown (Tree), Cloth (Banner, StreetBanner, Bunting, Flag), Seat (Swing).
A key is used once in a module, so the props that share a name with a Small kind are called Street<Kind>.
"""
import kit
from kit import *

PANE = "#ffe9a8"


# ---- helpers ---------------------------------------------------------------------------------------------------------


def J(a):
    return rnd().uniform(-a, a)


def faces(verts, fs, c="Wood", piece="Trim", vary=0.0, both=False, cols=None):
    """Faces with a winding of my own (counterclockwise seen from outside). both: seen from both sides (cloth, leaves).
    cols: a colour for every face."""
    m = kit._stack[-1]
    V = np.array([tuple(m @ Vector(v)) for v in verts], np.float64).reshape(-1, 3)
    fs = [list(f) for f in fs]
    if m.determinant() < 0:
        fs = [f[::-1] for f in fs]
    r = rnd()
    cl = []
    for i in range(len(fs)):
        base = np.array(colour(cols[i] if cols else c))
        cl.append(np.clip(base * (1 + (r.uniform(-vary, vary) if vary else 0)), 0, 1))
    if both:
        fs = fs + [f[::-1] for f in fs]
        cl = cl + cl
    kit._cur.raw.setdefault(piece, []).append((V, fs, cl, False))


def tube(profile, n=8, loc=(0, 0, 0), c="Wood", piece="Trim", vary=0.0, turn=0.0, squash=(1, 1), top=None, bottom=None,
         wob=0.0, rz=0, rx=0, ry=0):
    """A lathe without lids: profile [(radius, z), ...] from the bottom outside, up, and (if wanted) over the rim and down
    the inside. top / bottom: a colour for a lid on the last / first ring. wob: how uneven the rings are."""
    V, rings = [], []
    for r_, z in profile:
        if r_ <= 1e-6:
            rings.append([len(V)])
            V.append((0, 0, z))
        else:
            ids = []
            for i in range(n):
                a = math.radians(turn) + 2 * math.pi * i / n
                k = 1 + (J(wob) if wob else 0)
                ids.append(len(V))
                V.append((r_ * k * squash[0] * math.cos(a), r_ * k * squash[1] * math.sin(a), z + (J(wob * r_ * 0.5) if wob else 0)))
            rings.append(ids)
    F = []
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                F.append((a[0], b[j], b[i]))
            elif len(b) == 1:
                F.append((a[i], a[j], b[0]))
            else:
                F.append((a[i], a[j], b[j], b[i]))
    with at(loc, rz, rx, ry):
        faces(V, F, c, piece, vary)
        if top is not None and len(rings[-1]) > 1:
            faces(V, [rings[-1]], top, piece)
        if bottom is not None and len(rings[0]) > 1:
            faces(V, [rings[0][::-1]], bottom, piece)


def along(a, b):
    a, b = Vector(a), Vector(b)
    d = b - a
    return kit._stack[-1] @ Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4(), d.length


def bar(a, b, w, t=None, c="Wood", piece="Trim", vary=0.05, taper=1.0):
    """A sawn timber from a to b: w wide (level), t thick (upright)."""
    m, ln = along(a, b)
    kit._stack.append(m)
    try:
        box((w, w if t is None else t, ln), (0, 0, ln / 2), c, piece, taper=taper, vary=vary)
    finally:
        kit._stack.pop()


def pole(a, b, r, c="Wood", piece="Trim", n=3, r2=None, top=None, bottom=None, turn=0.0):
    """A round stick from a to b, open at the ends unless a colour is given for them."""
    m, ln = along(a, b)
    kit._stack.append(m)
    try:
        tube([(r, 0), (r if r2 is None else r2, ln)], n, c=c, piece=piece, top=top, bottom=bottom, turn=turn, vary=0.04)
    finally:
        kit._stack.pop()


def log(a, b, r, bark="Bark", end="WoodLight", n=6):
    pole(a, b, r * (1 + J(0.08)), bark, n=n, r2=r * (1 + J(0.12)), top=end, bottom=end, turn=J(30))


def cloth(grid, c="Red", piece="Trim", vary=0.03, cols=None):
    """A sheet through a grid of points (rows of the same length), seen from both sides. cols: a colour per cell."""
    V = [p for row in grid for p in row]
    w = len(grid[0])
    F = []
    for r_ in range(len(grid) - 1):
        for i in range(w - 1):
            F.append((r_ * w + i, r_ * w + i + 1, (r_ + 1) * w + i + 1, (r_ + 1) * w + i))
    faces(V, F, c, piece, vary, both=True, cols=cols)


def oval(a, b, n=10, jit=0.05, turn=0.0):
    out = []
    for i in range(n):
        t = turn + 2 * math.pi * i / n
        k = 1 + J(jit)
        out.append((a * k * math.cos(t), b * k * math.sin(t)))
    return out


def slab(points, z0, z1, c="Stone", piece="Trim", vary=0.06, grow=1.0, top=None, loc=(0, 0, 0), sides=True):
    """A flat cake with a counterclockwise outline: sides and a top (a fan round its middle), no underside."""
    n = len(points)
    V = [(x, y, z0) for x, y in points] + [(x * grow, y * grow, z1) for x, y in points] + [(0, 0, z1)]
    with at(loc):
        if sides:
            faces(V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], c, piece, vary)
        faces(V, [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)], top or c, piece, vary * 0.5)


def bloom(loc, r=0.05, c="Pink", piece="Trim", n=5):
    """A flower head, an apple, a knob: 2n triangles."""
    tube([(0, 0), (r, r * 0.55), (0, r * 1.05)], n, loc, c, piece, turn=J(40))


def flowers(spots, colours, r=0.055, stem=0.0):
    for i, (x, y, z) in enumerate(spots):
        bloom((x, y, z), r * (1 + J(0.2)), colours[i % len(colours)])


def wheel(loc, r, w=0.05, n=8, rz=0, rim="BeamDark", a="Wood", b="WoodLight"):
    """Stands on `loc`, its axle along Y. The sides are wedges of two woods, which read as spokes."""
    V = []
    for y in (-w / 2, w / 2):
        for i in range(n):
            t = 2 * math.pi * i / n
            V.append((r * math.cos(t), y, r + r * math.sin(t)))
    V += [(0, -w / 2 - 0.012, r), (0, w / 2 + 0.012, r)]
    F, C = [], []
    for i in range(n):
        j = (i + 1) % n
        F.append((i, n + i, n + j, j)); C.append(rim)  # noqa: E702
        F.append((i, j, 2 * n)); C.append(a if i % 2 else b)  # noqa: E702
        F.append((n + j, n + i, 2 * n + 1)); C.append(a if i % 2 else b)  # noqa: E702
    with at(loc, rz):
        faces(V, F, cols=C, vary=0.04)


def barrel(loc=(0, 0, 0), r=0.15, h=0.36, c="Wood", hoop="IronDark", n=8, rz=0, rx=0, ry=0, lid="WoodLight"):
    with at(loc, rz, rx, ry):
        tube([(r * 0.8, 0), (r, h * 0.3), (r, h * 0.7), (r * 0.8, h)], n, c=c, vary=0.09, bottom=c)
        faces([(r * 0.72 * math.cos(6.283 * i / n), r * 0.72 * math.sin(6.283 * i / n), h * 0.96) for i in range(n)], [list(range(n))], lid)
        tube([(r * 0.8, h * 0.96), (r * 0.72, h * 0.96)], n, c=c)
        for z in (0.2, 0.72):
            k = r * (0.94 if z < 0.5 else 0.955) + 0.012
            tube([(k, h * z), (k, h * (z + 0.09))], n, c=hoop)


def sack(loc=(0, 0, 0), r=0.13, h=0.3, c="Sand", n=6, rz=0, rx=0, ry=0, grain=None):
    with at(loc, rz, rx, ry):
        if grain:
            tube([(r * 0.7, 0), (r, h * 0.3), (r * 0.9, h * 0.7), (r * 0.8, h * 0.82), (r * 0.7, h * 0.76)], n, c=c, vary=0.06, wob=0.05, top=grain)
        else:
            tube([(r * 0.7, 0), (r, h * 0.28), (r * 0.92, h * 0.62), (r * 0.3, h * 0.84), (r * 0.48, h)], n, c=c, vary=0.06, wob=0.05, top="Path")
            tube([(r * 0.34, h * 0.8), (r * 0.34, h * 0.87)], n, c="Beam")


def crate(size=0.3, loc=(0, 0, 0), rz=0, c="WoodLight", edge="Wood", full=True, h=None):
    h = h or size
    with at(loc, rz):
        box((size, size, h), (0, 0, h / 2), c, vary=0.08)
        if full:
            e = size * 0.14
            for sx in (-1, 1):
                for sy in (-1, 1):
                    box((e, e, h + 0.012), (sx * (size / 2 - e / 2 + 0.008), sy * (size / 2 - e / 2 + 0.008), h / 2 + 0.004), edge)
            bar((-size / 2 + e, -size / 2 - 0.006, e), (size / 2 - e, -size / 2 - 0.006, h - e), e * 0.8, 0.012, edge)
        else:
            for z in (0.2, 0.8):
                box((size + 0.014, size + 0.014, h * 0.14), (0, 0, h * z), edge)


def pumpkin(loc, r=0.09, c="Pumpkin"):
    blob(r, (loc[0], loc[1], loc[2] + r * 0.72), c, s=(1, 1, 0.75), bumps=0.08, detail=0)
    bloom((loc[0], loc[1], loc[2] + r * 1.3), r * 0.3, "LeafDark", n=4)


def stone(loc, r=0.1, c="Stone", s=(1, 1, 0.7)):
    blob(r, (loc[0], loc[1], loc[2] + r * s[2] * 0.6), c, s=s, bumps=0.2, detail=0, vary=0.08)


def tuft(loc, r=0.1, c="Leaf", s=(1, 1, 0.7)):
    blob(r, (loc[0], loc[1], loc[2] + r * 0.3), c, s=s, bumps=0.25, detail=0, vary=0.1)


def ladder(h, w=0.26, rungs=5, c="WoodLight", r=0.02, n=3):
    """Stands at the origin of the current `at`, upright along Z, in the XZ plane."""
    for sx in (-1, 1):
        pole((sx * w / 2 * 1.08, 0, 0), (sx * w / 2 * 0.92, J(0.01), h), r * 1.25, "Wood", n=n)
    for i in range(rungs):
        z = h * (i + 0.6) / (rungs + 0.4)
        pole((-w / 2, 0, z + J(0.012)), (w / 2, 0, z + J(0.012)), r, c, n=n)


def lantern(loc, s=0.1, hat="IronDark", piece="Trim", glass="Glass"):
    """A box lantern hanging from `loc` (its top)."""
    x, y, z = loc
    tube([(s * 0.95, z - s * 0.55), (s * 0.25, z - s * 0.05), (0, z)], 4, (x, y, 0), hat, piece, turn=45)
    box((s, s, s * 1.15), (x, y, z - s * 1.1), PANE, glass)
    box((s * 1.25, s * 1.25, s * 0.2), (x, y, z - s * 1.75), hat, piece)


def banner_cloth(w, top, bottom, y=0.0, c="Red", hem="Yellow", piece="Cloth", emblem="Yellow", tails=True, cols_n=4):
    """A hanging cloth in the XZ plane, looking to -Y, with a hem and (tails) a swallow tail."""
    zs = [top, top - (top - bottom) * 0.36, top - (top - bottom) * 0.68, top - (top - bottom) * 0.84]
    grid = []
    for z in zs:
        grid.append([((i / cols_n - 0.5) * w * (1 - 0.04 * (top - z)), y + 0.035 * math.sin(z * 5 + i * 0.9) * min(1, (top - z) * 3), z) for i in range(cols_n + 1)])
    low = []
    for i in range(cols_n + 1):
        k = abs(i / cols_n - 0.5) * 2  # 0 in the middle, 1 at the edges
        z = bottom + ((1 - k) * (top - bottom) * 0.16 if tails else -k * 0 + (k) * (top - bottom) * 0.1)
        low.append(((i / cols_n - 0.5) * w * 0.94, y + 0.03 * math.sin(i * 1.3), z))
    grid.append(low)
    cells = [c] * (cols_n * 2) + [hem] * cols_n + [c] * cols_n
    cloth(grid, piece=piece, cols=cells)
    if emblem:
        zc = top - (top - bottom) * 0.36
        ring = [(0.3 * w * math.cos(6.283 * i / 8), 0, 0.3 * w * math.sin(6.283 * i / 8)) for i in range(8)]
        faces([(x, y - 0.045, zc + z) for x, _, z in ring], [list(range(8))[::-1]], emblem, piece)
        faces([(x, y + 0.045, zc + z) for x, _, z in ring], [list(range(8))], emblem, piece)


# =====================================================================================================================
group("Small")
# =====================================================================================================================


def cave_lamp(variant, hat, n):
    """Hangs from the ceiling at z = 1. The lamp sways; its light is the Glass piece, which sways with it."""
    with asset("CaveLamp", 1, variant, fit=(1, 1, 1), lean=0, place="Cave"):
        box((0.16, 0.16, 0.04), (0, 0, 0.98), "IronDark", bevel=0.01)
        pole((0, 0, 0.97), (0, 0, 0.72), 0.016, "IronDark", "Lamp")
        tube([(0.24, 0.55), (0.28, 0.58), (0.13, 0.7), (0.04, 0.73), (0, 0.76)], n, c=hat, piece="Lamp", vary=0.08)
        tube([(0.17, 0.57), (0.21, 0.42), (0.17, 0.27), (0.1, 0.22)], n, c="Glow", piece="Glass")
        tube([(0.11, 0.23), (0.13, 0.2), (0.05, 0.15), (0, 0.12)], n, c="IronDark", piece="Lamp")
        for i in range(4):
            a = math.radians(45 + 90 * i)
            pole((0.18 * math.cos(a), 0.18 * math.sin(a), 0.57), (0.225 * math.cos(a), 0.225 * math.sin(a), 0.42), 0.014, "IronDark", "Lamp")
            pole((0.225 * math.cos(a), 0.225 * math.sin(a), 0.42), (0.12 * math.cos(a), 0.12 * math.sin(a), 0.22), 0.014, "IronDark", "Lamp")
        sway("Lamp", (0, 1, 0), 7, (0, 0, 1))
        sway("Glass", (0, 1, 0), 7, (0, 0, 1))
        mark("Light", (0, 0, 0.4))


cave_lamp(1, "RoofRed", 7)
cave_lamp(2, "RoofTeal", 5)


def mushroom(loc, h, w, tilt=0, rz=0, spots=2, c="GlowTeal"):
    with at(loc, rz, rx=tilt):
        tube([(w * 0.2, 0), (w * 0.13, h * 0.86)], 6, c="MushroomStem", wob=0.05)
        tube([(w * 0.3, h * 0.84), (w * 0.52, h * 0.8), (w * 0.5, h * 0.92), (w * 0.3, h * 1.12), (0, h * 1.2)], 6, c=c, vary=0.07, wob=0.04)
        for i in range(spots):
            a = 2.4 * i + rz
            with at((w * 0.3 * math.cos(a), w * 0.3 * math.sin(a), h * 1.06), rx=-28 * math.sin(a), ry=28 * math.cos(a)):
                bloom((0, 0, 0), w * 0.09, "White", n=4)


def glow_caps(variant, caps):
    with asset("GlowCaps", 1, variant, fit=(1, 1, 1), lean=0.02, place="Cave"):
        slab(oval(0.42, 0.4, 8, 0.1), 0, 0.05, "Moss", grow=0.75, vary=0.1)
        for x, y, h, w, tilt, rz in caps:
            mushroom((x, y, 0.02), h, w, tilt, rz, spots=2 if w > 0.45 else (1 if w > 0.3 else 0))
        stone((0.3, 0.26, 0), 0.07, "StoneDark")
        mark("Light", (0, 0, 0.5))


glow_caps(1, [(-0.1, 0.06, 0.56, 0.6, 6, 20), (0.24, -0.2, 0.36, 0.4, -9, 80), (-0.27, -0.27, 0.24, 0.27, 12, 200)])
glow_caps(2, [(0.12, 0.1, 0.46, 0.5, -7, 40), (-0.24, 0.12, 0.34, 0.34, 10, 130), (-0.1, -0.24, 0.26, 0.3, 4, 10), (0.27, -0.22, 0.2, 0.24, -12, 250)])


def bunk(variant, colours, sleeper):
    with asset("Bunk", 1, variant, fit=(1, 1, 2), lean=0.035, place="Cave"):
        for sx in (-1, 1):
            bar((sx * 0.41, 0.37, 0), (sx * 0.41 + J(0.01), 0.37, 1.86), 0.09, c="Beam")
            bar((sx * 0.41, -0.37, 0), (sx * 0.41 + J(0.01), -0.37, 1.52), 0.09, c="Beam")
            bloom((sx * 0.41, 0.37, 1.85), 0.07, "BeamDark", n=4)
        for i, col in enumerate(colours):
            z = 0.3 + i * 0.86
            box((0.9, 0.82, 0.1), (0, 0, z), "Wood", rx=J(1.5), vary=0.06)
            blob(0.3, (-0.12, 0, z + 0.07), col, s=(1.0, 1.3, 0.42), detail=0, bumps=0.08, vary=0.05)
            blob(0.11, (0.3, 0.02, z + 0.13), "White", s=(1, 1.9, 0.6), detail=0, bumps=0.1)
            bar((-0.42, -0.4, z + 0.13), (0.42, -0.4, z + 0.13 + J(0.015)), 0.04, 0.1, "WoodLight")
        if sleeper:
            blob(0.1, (0.28, -0.05, 1.38), "Skin", detail=0, bumps=0.04)
            blob(0.075, (0.34, -0.03, 1.43), "Beam", s=(1.1, 1.3, 0.8), detail=0, bumps=0.1)
        with at((0.2, -0.47, 0), rx=-6):
            ladder(1.2, 0.22, 4, r=0.018)


bunk(1, ["Blue", "Coral"], True)
bunk(2, ["RoofGreen", "Yellow"], False)


def bookshelf(variant, palette):
    with asset("Bookshelf", 1, variant, fit=(1, 1, 2), lean=0.04, place="Cave"):
        box((0.8, 0.04, 1.7), (0, 0.42, 0.87), "BeamDark")
        for sx in (-1, 1):
            box((0.07, 0.4, 1.74), (sx * 0.39, 0.24, 0.87), "Beam", taper=0.96)
        shelves = (0.05, 0.6, 1.14)
        for z in shelves:
            box((0.74, 0.38, 0.06), (0, 0.24, z), "Wood", rx=J(1.2), vary=0.05)
        box((0.9, 0.46, 0.07), (0, 0.23, 1.73), "Wood", rz=J(1))
        k = 0
        for row, z in enumerate(shelves):
            x = -0.33
            lean_at = rnd().randrange(1, 4)
            for i in range(4):
                w = rnd().uniform(0.11, 0.18)
                h = rnd().uniform(0.3, 0.44)
                col = palette[k % len(palette)]
                k += 1
                if i == lean_at:
                    box((0.08, 0.27, h * 0.9), (x + 0.09, 0.2, z + 0.03 + h * 0.43), col, ry=-16, vary=0.05)
                    x += 0.17
                else:
                    box((w, 0.28 + J(0.02), h), (x + w / 2, 0.2 + J(0.015), z + 0.03 + h / 2), col, vary=0.05)
                    x += w + 0.008
        # a small stone golem keeps the place
        blob(0.11, (-0.14, 0.2, 1.86), "Stone", s=(1.1, 1, 0.95), detail=0, bumps=0.14)
        blob(0.08, (-0.14, 0.2, 1.955), "Moss", s=(1.1, 1.1, 0.45), detail=0, bumps=0.2)
        bar((0.2, 0.2, 1.77), (0.2, 0.2, 1.9), 0.05, c="White")
        bloom((0.2, 0.2, 1.9), 0.035, "Glow", "Glass", n=4)


bookshelf(1, ["Red", "RoofTeal", "Yellow", "Blue", "Purple", "Coral", "RoofGreen"])
bookshelf(2, ["RoofPlum", "Sand", "RoofBlue", "Coral", "RoofGreenDark", "Red", "White"])


def long_table(variant, runner):
    with asset("LongTable", 1, variant, fit=(3, 1, 1), lean=0.02, place="Cave"):
        for sx in (-1, 1):
            box((1.38, 0.54, 0.07), (sx * 0.68, 0.06 + J(0.012), 0.52 + J(0.008)), "WoodLight", rz=J(1.2), ry=sx * 0.8, vary=0.06)
            for sy in (-1, 1):
                bar((sx * 1.05, 0.06 + sy * 0.26, 0), (sx * 1.02, 0.06 + sy * 0.08, 0.49), 0.07, c="Beam")
        bar((-1.04, 0.06, 0.2), (1.04, 0.06, 0.22), 0.05, 0.07, "Beam")
        box((1.9, 0.24, 0.02), (0, 0.06, 0.565), runner, rz=0.6)
        # the bench in front
        bar((-1.2, -0.36, 0.27), (1.2, -0.36, 0.285), 0.2, 0.055, "Wood")
        for x in (-0.95, 0.95):
            box((0.07, 0.18, 0.25), (x, -0.36, 0.125), "Beam", taper=0.8)
        # supper
        tube([(0.17, 0.57), (0.18, 0.62), (0.12, 0.67)], 7, (0.32, 0.04, 0), "Bread", top="Bread", vary=0.06)
        pumpkin((-0.42, 0.1, 0.56), 0.13)
        for x, y in ((0.95, -0.04), (-1.02, -0.02)):
            tube([(0.06, 0.56), (0.07, 0.72)], 6, (x, y, 0), "Yellow", top="Foam")
        tube([(0.07, 0.565), (0.1, 0.585)], 6, (-0.78, 0.12, 0), "White", top="Plaster")
        bloom((-0.78, 0.12, 0.585), 0.05, "Red")
        blob(0.09, (0.62, 0.12, 0.62), "Bread", s=(1.5, 0.9, 0.7), detail=0, bumps=0.1)
        tube([(0.035, 0.56), (0.03, 0.76)], 5, (-0.02, 0.12, 0), "White")
        tube([(0.01, 0.76), (0.03, 0.8), (0, 0.88)], 4, (-0.02, 0.12, 0), "Glow", "Glass")
        mark("Light", (-0.02, 0.12, 0.85))


long_table(1, "Red")
long_table(2, "RoofBlue")


def pond(variant, duck):
    with asset("Pond", 1, variant, fit=(3, 1, 1), lean=0, ao=0.3):
        shape = oval(1.42, 0.455, 14, 0.035)
        slab(shape, 0, 0.07, "Sand", grow=0.93, vary=0.07)
        slab([(x * 0.86, y * 0.8) for x, y in shape], 0.07, 0.085, "Water", sides=False, vary=0.03)
        slab([(x * 0.55 - 0.1, y * 0.45) for x, y in shape], 0.085, 0.092, "WaterDeep", sides=False, vary=0.03)
        for x, y, r_, c in ((-0.52, 0.05, 0.17, "LeafLight"), (0.08, -0.16, 0.12, "Leaf"), (-0.2, 0.17, 0.1, "Leaf")):
            pts = oval(r_, r_ * 0.9, 6, 0.06, turn=J(3))
            faces([(x + px, y + py, 0.1) for px, py in pts[:5]] + [(x, y, 0.1)], [(0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 4, 5)], c)
        bloom((-0.52, 0.05, 0.1), 0.07, "Pink")
        bloom((-0.52, 0.05, 0.13), 0.04, "White", n=4)
        stone((1.08, -0.12, 0.02), 0.2, "Stone", s=(1.1, 0.9, 0.9))
        stone((1.25, 0.14, 0.02), 0.13, "StoneDark")
        # a frog on the bigger rock
        blob(0.085, (1.06, -0.14, 0.33), "Leaf", s=(1.1, 1.2, 0.8), detail=0, bumps=0.08)
        for sx in (-1, 1):
            bloom((1.06 + sx * 0.04, -0.2, 0.37), 0.025, "White", n=4)
        for x, y, h in ((-1.26, 0.12, 0.62), (-1.14, 0.2, 0.5), (-1.2, -0.06, 0.42)):
            top = (x - 0.04 + J(0.03), y + J(0.02), h)
            pole((x, y, 0.03), top, 0.014, "LeafDark")
            tube([(0.012, -0.12), (0.03, -0.09), (0.03, 0), (0, 0.03)], 4, top, "Beam")
        if duck:
            blob(0.1, (0.5, 0.1, 0.15), "White", s=(1.4, 1, 0.8), detail=0, bumps=0.06)
            blob(0.06, (0.62, 0.1, 0.26), "White", detail=0, bumps=0.03)
            with at((0.68, 0.1, 0.25), ry=90):
                tube([(0.022, 0), (0, 0.05)], 4, c="Pumpkin")
        else:
            tuft((0.55, 0.3, 0.04), 0.1, "LeafLight")
            flowers([(0.5, 0.3, 0.12), (0.62, 0.28, 0.1)], ["Yellow", "White"], 0.04)


pond(1, True)
pond(2, False)


def frond(ang, ln, rise, wide, c, piece="Trim", lift=0.0, fold=0.03):
    ca, sa = math.cos(ang), math.sin(ang)
    V = []
    for t, w in ((0.04, 0.012), (0.34, wide), (0.68, wide * 0.78)):
        z = lift + rise * (1 - ((t - 0.55) / 0.55) ** 2)
        d = ln * t
        for side in (-1, 0, 1):
            V.append((ca * d - sa * w * side, sa * d + ca * w * side, z + (fold if side else 0)))
    V.append((ca * ln, sa * ln, lift + rise * 0.33))
    F = [(0, 1, 4, 3), (1, 2, 5, 4), (3, 4, 7, 6), (4, 5, 8, 7), (6, 7, 9), (7, 8, 9)]
    faces(V, F, c, piece, vary=0.1, both=True)


def fern(variant, n, big):
    with asset("Fern", 1, variant, fit=(1, 1, 1), lean=0):
        tones = ["Leaf", "LeafLight", "LeafDark", "Leaf", "Moss"]
        for i in range(n):
            a = 0.35 + 6.283 * i / n + J(0.15)
            frond(a, big * (0.9 + J(0.1)), 0.3 + J(0.06), 0.085, tones[i % len(tones)], lift=0.03)
        for i in range(3):
            a = 1.0 + 2.1 * i
            frond(a, 0.2, 0.52, 0.05, "LeafLight", lift=0.04)
        stone((0.2, -0.26, 0), 0.07, "Stone")
        stone((-0.26, 0.18, 0), 0.05, "StoneDark")


fern(1, 7, 0.46)
fern(2, 5, 0.42)


def small_tree(variant, leaf, light, fruit, h=1.0):
    with asset("Tree", 1, variant, fit=(1, 1, 3), lean=0.04):
        tube([(0.24, 0), (0.15, 0.16), (0.12, 0.6), (0.1, 1.0), (0.13, 1.3 * h)], 6, (0.02, 0, 0), "Bark", vary=0.08, wob=0.07, ry=4)
        pole((0.05, 0, 0.8), (0.3, 0.05, 1.25), 0.05, "Bark", r2=0.03)
        blob(0.22, (0, 0, 0.02), "MossDark", s=(1.3, 1.2, 0.35), detail=0, bumps=0.25)
        blob(0.41, (0, 0, 1.6 * h), leaf, "Crown", s=(1, 1, 1.0), vary=0.1, bumps=0.14, seed=variant)
        blob(0.33, (-0.05, 0.03, 2.22 * h), light, "Crown", s=(1, 1, 1.05), vary=0.1, bumps=0.14, seed=variant + 10)
        blob(0.2, (0.24, -0.22, 2.0 * h), light, "Crown", detail=0, vary=0.1)
        blob(0.2, (-0.26, 0.1, 1.95 * h), leaf, "Crown", detail=0, vary=0.1)
        for x, y, z in ((-0.3, -0.3, 1.5), (0.14, -0.41, 1.42), (-0.12, -0.32, 2.2), (0.37, 0.1, 1.55)):
            bloom((x, y, z * h), 0.065, fruit, "Crown")
        sway("Crown", (0, 1, 0), 2, (0, 0, 1.2))


small_tree(1, "Leaf", "LeafLight", "Red")
small_tree(2, "Pink", "White", "White", 0.96)
small_tree(3, "Moss", "LeafLight", "Yellow", 1.03)


def bench_parts(back=True, foot="Stone", w=0.92):
    for i, y in enumerate((-0.09, 0.08)):
        bar((-w / 2, y, 0.34 + J(0.008)), (w / 2, y + J(0.01), 0.34 + J(0.008)), 0.16, 0.05, "Wood")
    if back:
        for z in (0.52, 0.68):
            bar((-w / 2, 0.2 + (z - 0.5) * 0.25, z), (w / 2, 0.2 + (z - 0.5) * 0.25 + J(0.012), z + J(0.012)), 0.035, 0.13, "WoodLight")
        for sx in (-1, 1):
            bar((sx * 0.34, 0.17, 0.3), (sx * 0.34, 0.26, 0.74), 0.05, c="Beam")
    for sx in (-1, 1):
        if foot:
            blob(0.17, (sx * 0.32, 0.02, 0.15), foot, s=(0.7, 1.15, 1.0), detail=0, bumps=0.15, vary=0.08)
        else:
            box((0.07, 0.3, 0.32), (sx * 0.34, 0, 0.16), "Beam", taper=0.8)


def cat(loc, c="Pumpkin", rz=0):
    with at(loc, rz):
        blob(0.11, (0, 0, 0.08), c, s=(1.5, 0.95, 0.8), detail=0, bumps=0.08)
        blob(0.075, (-0.17, -0.03, 0.14), c, detail=0, bumps=0.04)
        for sy in (-1, 1):
            tube([(0.025, 0), (0, 0.055)], 3, (-0.17, -0.03 + sy * 0.04, 0.195), c)
        pole((0.14, 0, 0.06), (0.2, -0.08, 0.04), 0.022, c)
        pole((0.2, -0.08, 0.04), (0.12, -0.14, 0.035), 0.018, c)


def small_bench(variant):
    with asset("Bench", 1, variant, fit=(1, 1, 1), lean=0.025):
        bench_parts()
        if variant == 1:
            blob(0.11, (0.26, 0, 0.42), "Coral", s=(1.3, 1.1, 0.55), detail=0, bumps=0.1)
            cat((-0.16, -0.01, 0.37))
        else:
            # somebody left a basket of apples and a book
            tube([(0.09, 0.37), (0.12, 0.47), (0.1, 0.47), (0.09, 0.42)], 6, (-0.22, 0, 0), "Thatch", top="ThatchDark", vary=0.08)
            flowers([(-0.25, 0.02, 0.43), (-0.18, -0.03, 0.44), (-0.21, 0.05, 0.45)], ["Red", "Coral", "LeafLight"], 0.045)
            box((0.16, 0.12, 0.035), (0.24, -0.02, 0.385), "RoofBlue", rz=20)
            tuft((0.4, 0.3, 0), 0.09, "LeafLight")


small_bench(1)
small_bench(2)


def flowerbed(variant, tones):
    with asset("Flowerbed", 1, variant, fit=(1, 1, 1), lean=0.02):
        e = 0.43
        corners = [(-e, -e), (e, -e), (e, e), (-e, e)]
        for i in range(4):
            (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
            bar((x0, y0, 0.07 + J(0.012)), (x1, y1, 0.08 + J(0.012)), 0.05, 0.15 + J(0.015), "Beam" if i % 2 else "Wood")
            tube([(0.04, 0), (0.035, 0.21 + J(0.02))], 4, (x0, y0, 0), "BeamDark", top="Wood", turn=45)
        box((0.82, 0.82, 0.1), (0, 0, 0.06), "Soil")
        for x, y, r_ in ((-0.16, 0.14, 0.22), (0.18, -0.08, 0.2), (-0.12, -0.2, 0.15)):
            blob(r_, (x, y, 0.12), "Leaf" if r_ > 0.16 else "LeafLight", s=(1.1, 1.1, 0.6), detail=0, bumps=0.2, vary=0.1)
        spots = [(-0.24, -0.22, 0.2), (0.2, 0.0, 0.26), (-0.06, 0.26, 0.26), (0.26, -0.28, 0.19), (-0.3, 0.1, 0.25), (0.02, -0.1, 0.24),
                 (0.3, 0.26, 0.15), (-0.08, -0.33, 0.16), (-0.28, 0.32, 0.17)]
        flowers(spots, tones, 0.07)


flowerbed(1, ["Pink", "Yellow", "Purple", "White", "Red"])
flowerbed(2, ["White", "Blue", "Coral", "Yellow"])


def small_banner(variant, tails):
    with asset("Banner", 1, variant, fit=(1, 1, 2), lean=0.03):
        stone((0, 0.08, 0), 0.19, "Stone", s=(1.1, 1, 0.8))
        tube([(0.05, 0.05), (0.042, 1.0), (0.034, 1.88)], 5, (0, 0.08, 0), "WoodLight", vary=0.06)
        bloom((0, 0.08, 1.86), 0.075, "Gold")
        bar((-0.4, 0.02, 1.79), (0.4, 0.02, 1.775), 0.055, c="Beam")
        for sx in (-1, 1):
            bloom((sx * 0.41, 0.02, 1.75), 0.04, "Gold", n=4)
        banner_cloth(0.64, 1.76, 0.6, y=-0.03, tails=tails)
        sway("Cloth", (1, 0, 0), 7, (0, -0.03, 1.76))
        mark("Top", (0, 0.08, 1.95))


small_banner(1, True)
small_banner(2, False)


def swing(variant):
    """Hangs from the ceiling at z = 3; ropes and seat are the piece Seat."""
    with asset("Swing", 1, variant, fit=(1, 1, 3), lean=0, place="Cave"):
        bar((-0.46, 0, 2.92), (0.46, 0.01, 2.92), 0.26, 0.14, "Beam")
        for sx in (-1, 1):
            box((0.1, 0.3, 0.05), (sx * 0.36, 0, 2.84), "IronDark")
        if variant == 1:
            box((0.84, 0.36, 0.07), (0, 0, 0.6), "WoodLight", "Seat", bevel=0.015, vary=0.06)
            for sx in (-1, 1):
                pole((sx * 0.36, 0, 2.84), (sx * 0.36, 0, 0.56), 0.022, "Path", "Seat")
                bloom((sx * 0.36, 0, 0.53), 0.04, "Path", "Seat", n=4)
                for k, (z, c) in enumerate(((1.9 + sx * 0.3, "Pink"), (1.25 - sx * 0.2, "Yellow"), (2.45, "White"))):
                    bloom((sx * 0.36, -0.035, z), 0.06, c, "Seat")
                    with at((sx * 0.36, 0, z - 0.12), rz=90 + k * 50):
                        frond(0, 0.11, 0.03, 0.035, "Leaf", "Seat", fold=0.012)
        else:
            # a round of a log on one rope
            tube([(0.26, 0.56), (0.27, 0.64)], 8, c="Bark", piece="Seat", top="WoodLight", bottom="Wood", wob=0.04)
            pole((0, 0, 2.84), (0, 0, 0.5), 0.026, "Path", "Seat")
            bloom((0, 0, 0.46), 0.05, "Path", "Seat", n=4)
            for z, c in ((1.5, "Pink"), (2.2, "Yellow")):
                bloom((0, -0.04, z), 0.06, c, "Seat")
        sway("Seat", (1, 0, 0), 9, (0, 0, 2.85))
        mark("Seat", (0, 0, 0.66))


swing(1)
swing(2)


def golem_statue(variant):
    """The golem himself, in small: moss on his shoulders, one hand on his heart (the heart is the Glass piece)."""
    with asset("Statue", 1, variant, fit=(1, 1, 3), lean=0.03):
        box((0.84, 0.84, 0.5), (0, 0, 0.25), "StoneDark", taper=0.92, vary=0.07)
        box((0.92, 0.92, 0.1), (0, 0, 0.55), "Stone", rz=1.5, vary=0.05)
        box((0.5, 0.34, 0.66), (0, 0, 0.92), "Stone", taper=0.8, vary=0.05)
        blob(0.36, (0, 0, 1.62), "Stone", s=(1, 0.78, 1.2), bumps=0.1, vary=0.06, seed=3)
        blob(0.23, (0, -0.02, 2.3), "StoneLight", s=(1, 0.95, 0.95), detail=0, bumps=0.1, vary=0.05, seed=5)
        blob(0.2, (0.38, -0.02, 1.5), "StoneLight", s=(0.6, 0.7, 2.2), detail=0, bumps=0.12, seed=1)
        if variant == 1:
            with at((-0.3, -0.16, 1.62), rx=40, ry=-20):
                blob(0.2, (0, 0, 0), "StoneLight", s=(0.6, 0.65, 1.6), detail=0, bumps=0.12, seed=2)
        else:
            # he waves
            with at((-0.34, -0.02, 2.05), ry=-14):
                blob(0.2, (0, 0, 0), "StoneLight", s=(0.6, 0.65, 1.9), detail=0, bumps=0.12, seed=2)
        blob(0.085, (0.04, -0.275, 1.68), "Glow", "Glass", s=(1, 0.5, 1), detail=0, bumps=0.05)
        for sx in (-1, 1):
            box((0.045, 0.04, 0.055), (sx * 0.09, -0.215, 2.33), "Dark")
        blob(0.19, (0.25, 0, 1.99), "Moss", s=(1, 1.1, 0.45), detail=0, bumps=0.2)
        blob(0.18, (0, 0, 2.5), "Moss", s=(1.1, 1, 0.42), detail=0, bumps=0.2)
        box((0.46, 0.04, 0.2), (0, -0.4, 0.3), "Gold", rx=-4)
        # someone always brings flowers
        flowers([(0.3, -0.36, 0.6), (0.17, -0.39, 0.6)], ["Pink", "Yellow"], 0.075)
        mark("Light", (0, -0.3, 1.68))


golem_statue(1)
golem_statue(2)


def water_arc(pts, w=0.07, c="Water", piece="Trim"):
    """Falling water through the points (x, z) at y = 0."""
    cloth([[(x, -w, z), (x, w, z)] for x, z in pts], c, piece, vary=0.04)


def long_fountain(variant):
    """A long trough for a tiny square: water leaps from the middle bowl into both ends."""
    with asset("Fountain", 1, variant, fit=(3, 1, 3), lean=0.015):
        shape = [(1.45 * x, 0.47 * y) for x, y in ((-1, -0.55), (-0.9, -1), (0, -1), (0.9, -1), (1, -0.55), (1, 0.55), (0.9, 1), (0, 1), (-0.9, 1), (-1, 0.55))]
        slab(shape, 0, 0.4, "Stone", grow=0.97, vary=0.08)
        slab([(x * 0.9, y * 0.72) for x, y in shape], 0.4, 0.412, "Water", sides=False, vary=0.03)
        for sx in (-1, 1):
            blob(0.2, (sx * 1.3, 0, 0.28), "StoneDark", s=(0.7, 1.85, 1.25), detail=0, bumps=0.1, vary=0.07)
        tube([(0.19, 0.4), (0.13, 0.62), (0.14, 1.2)], 5, c="StoneLight", vary=0.06, wob=0.03)
        tube([(0.13, 1.14), (0.43, 1.4), (0.47, 1.5), (0.38, 1.48)], 7, c="Stone", vary=0.08, top="Water")
        tube([(0.07, 1.45), (0.16, 1.92), (0.11, 2.14), (0, 2.26)], 5, c="Foam", vary=0.04)
        for sx in (-1, 1):
            with at(s=(sx, 1, 1)):
                water_arc([(0.36, 1.49), (0.6, 1.6), (0.8, 1.52), (0.94, 1.2), (1.0, 0.42)], 0.05)
                tube([(0.17, 0.41), (0.1, 0.5), (0, 0.6)], 5, (1.0, 0, 0), "Foam")
        blob(0.14, (-0.7, -0.36, 0.4), "Moss", s=(1.9, 0.6, 0.45), detail=0, bumps=0.2)
        bloom((0.4, -0.16, 0.415), 0.05, "Gold")
        # a bird drinks at one end
        if variant == 1:
            blob(0.1, (1.3, -0.1, 0.6), "Blue", s=(1.2, 0.9, 0.85), detail=0, bumps=0.05)
        if variant == 1:
            bloom((1.21, -0.12, 0.66), 0.065, "Blue")
        else:
            flowers([(-1.3, -0.2, 0.52), (-1.25, 0.15, 0.52)], ["Pink", "Yellow"], 0.06)


long_fountain(1)
long_fountain(2)


# =====================================================================================================================
group("Props")
# =====================================================================================================================

with asset("Barrel", fit=(1, 1, 1)):
    barrel((0, 0, 0), 0.17, 0.4)
    tube([(0.03, 0), (0.03, 0.05)], 4, (0.05, -0.04, 0.39), "Beam", top="Beam")

with asset("Barrel", variant=2, fit=(1, 1, 1)):
    barrel((-0.14, 0.1, 0), 0.17, 0.4, rz=20)
    with at((0.2, -0.14, 0.125), rz=28):
        barrel((0, -0.16, 0), 0.125, 0.32, c="WoodLight", n=7, rx=-90, lid="Wood")
    for sx in (-1, 1):
        box((0.06, 0.12, 0.05), (0.2 + sx * 0.1, -0.14 - sx * 0.05, 0.025), "Beam", rz=28)

with asset("Crate", fit=(1, 1, 1)):
    crate(0.36, (-0.04, 0.04, 0), rz=8)
    crate(0.24, (-0.08, 0.02, 0.36), rz=-18, full=False, c="Wood", edge="Beam")
    tuft((0.24, -0.2, 0), 0.08, "LeafLight")

with asset("Crate", variant=2, fit=(1, 1, 1)):
    # open, full of apples
    s, h, t = 0.4, 0.26, 0.03
    with at((0, 0, 0), rz=-10):
        box((s, s, t), (0, 0, t / 2), "Wood")
        for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            box((t if sx else s, t if sy else s, h), (sx * (s / 2 - t / 2), sy * (s / 2 - t / 2), h / 2), "WoodLight", vary=0.08, taper=1.04)
        for z in (0.07, 0.2):
            box((s + 0.02, 0.012, 0.045), (0, -s / 2, z), "Wood")
        box((s - 0.05, s - 0.05, 0.02), (0, 0, h - 0.07), "Red")
        for x, y, c in ((-0.09, -0.08, "Red"), (0.08, -0.06, "Coral"), (0.0, 0.08, "Red"), (-0.1, 0.09, "LeafLight"), (0.1, 0.1, "Red"), (0.0, -0.02, "Yellow")):
            bloom((x, y, h - 0.07 + J(0.01)), 0.075, c)
    bloom((0.3, -0.24, 0), 0.07, "Red")

with asset("Sacks", fit=(1, 1, 1)):
    sack((-0.14, 0.12, 0), 0.17, 0.4, rz=10)
    sack((0.18, 0.06, 0), 0.15, 0.34, c="Path", rz=50, grain="Straw")
    with at((0.02, -0.2, 0.11), rz=12):
        sack((-0.16, 0, 0), 0.12, 0.34, c="PlasterWarm", ry=82)

with asset("Sacks", variant=2, fit=(1, 1, 1)):
    sack((0, 0.1, 0), 0.19, 0.44, c="PlasterWarm", grain="Bread")
    sack((-0.2, -0.16, 0), 0.13, 0.3, rz=40)
    sack((0.22, -0.14, 0), 0.12, 0.28, c="Path", rz=80)


def hand_cart(variant):
    with asset("Cart", 1, variant, fit=(1, 1, 1), lean=0.02):
        with at((0, 0, 0), rz=0):
            for sy in (-1, 1):
                wheel((0.1, sy * 0.27, 0), 0.19, 0.05, n=7)
                bar((-0.49, sy * 0.19, 0.31), (0.36, sy * 0.19, 0.25), 0.04, 0.045, "Beam")
                box((0.045, 0.045, 0.24), (-0.22, sy * 0.19, 0.13), "Beam", ry=8)
                bar((-0.26, sy * 0.21, 0.36), (0.36, sy * 0.21, 0.33 + J(0.01)), 0.03, 0.13, "WoodLight", vary=0.08)
            pole((0.1, -0.27, 0.19), (0.1, 0.27, 0.19), 0.025, "BeamDark")
            box((0.64, 0.4, 0.04), (0.05, 0, 0.275), "Wood", ry=2.5)
            bar((0.36, -0.2, 0.33), (0.36, 0.2, 0.33), 0.03, 0.13, "WoodLight")
            if variant == 1:
                sack((0.16, 0.04, 0.29), 0.12, 0.28, n=5, rz=20)
                pumpkin((-0.1, -0.06, 0.29), 0.1)
                bloom((-0.08, 0.1, 0.3), 0.09, "Yellow")
            else:
                blob(0.2, (0.06, 0, 0.42), "Straw", s=(1.5, 0.9, 0.7), detail=0, bumps=0.2, vary=0.08)
                blob(0.13, (-0.12, 0.04, 0.45), "Thatch", s=(1.2, 1, 0.7), detail=0, bumps=0.2)
                pole((-0.2, -0.1, 0.34), (0.3, 0.12, 0.66), 0.014, "Beam")


hand_cart(1)
hand_cart(2)


def wagon(variant):
    with asset("Wagon", 1, variant, fit=(1, 1, 1), lean=0.02):
        for sx in (-1, 1):
            for sy in (-1, 1):
                wheel((sx * 0.27 - 0.06, sy * 0.3, 0), 0.15 if sx < 0 else 0.13, 0.05, n=6)
        box((0.78, 0.46, 0.05), (-0.06, 0, 0.27), "Wood", ry=-1.5, vary=0.06)
        for sy in (-1, 1):
            bar((-0.45, sy * 0.24, 0.37), (0.33, sy * 0.25, 0.36 + J(0.01)), 0.03, 0.17, "WoodLight", vary=0.08)
        for x in (-0.45, 0.33):
            bar((x, -0.24, 0.36), (x, 0.24, 0.36), 0.03, 0.15, "Wood")
        bar((0.33, 0, 0.26), (0.48, 0, 0.1), 0.04, c="Beam")
        if variant == 1:
            blob(0.26, (-0.06, 0, 0.5), "Straw", s=(1.35, 0.85, 0.75), detail=0, bumps=0.22, vary=0.08)
            blob(0.17, (0.1, 0.04, 0.64), "Thatch", s=(1.3, 1, 0.7), detail=0, bumps=0.22, vary=0.08)
            pole((-0.3, -0.05, 0.5), (-0.12, 0.02, 0.92), 0.014, "Beam")
        else:
            tube([(0.1, 0.3), (0.125, 0.4), (0.125, 0.5), (0.1, 0.6)], 6, (-0.24, 0.02, 0), "Wood", vary=0.08, top="WoodLight")
            box((0.24, 0.24, 0.2), (0.14, -0.05, 0.4), "WoodLight", rz=12, vary=0.08)
            bloom((0.12, 0.12, 0.5), 0.09, "Pumpkin")


wagon(1)
wagon(2)


def market_stall(variant, a, b, goods):
    with asset("MarketStall", 1, variant, fit=(1, 1, 1), lean=0.03):
        for sx in (-1, 1):
            pole((sx * 0.42, 0.3, 0), (sx * 0.43, 0.32, 0.98), 0.028, "Beam", n=4)
            pole((sx * 0.42, -0.26, 0), (sx * 0.44, -0.3, 0.8), 0.028, "Beam", n=4)
        box((0.86, 0.36, 0.05), (0, -0.1, 0.34), "WoodLight", rz=1, vary=0.06)
        box((0.8, 0.03, 0.3), (0, -0.26, 0.16), "Wood", vary=0.06)
        # the awning: stripes that sag, and a scalloped edge
        n = 6
        rows = []
        for y, z, sag in ((0.38, 0.99, 0.0), (-0.02, 0.9, 0.035), (-0.42, 0.78, 0.02)):
            rows.append([((i / n - 0.5) * 0.97, y, z - sag * math.sin(math.pi * i / n) + (0.012 if i % 2 else 0)) for i in range(n + 1)])
        rows.append([((i / n - 0.5) * 0.97, -0.445, 0.69 + (0.035 if i % 2 == 0 else -0.01)) for i in range(n + 1)])
        cloth(rows, cols=[(a if i % 2 else b) for _ in range(3) for i in range(n)], vary=0.03)
        if goods == "harvest":
            pumpkin((-0.26, -0.1, 0.365), 0.1)
            bloom((-0.08, -0.04, 0.365), 0.08, "Yellow")
            box((0.24, 0.2, 0.1), (0.22, -0.1, 0.415), "Wood", rz=-8)
            flowers([(0.16, -0.12, 0.45), (0.24, -0.08, 0.45), (0.28, -0.14, 0.45), (0.2, -0.05, 0.46)], ["Red", "LeafLight", "Coral", "Red"], 0.06)
        else:
            for i, c in enumerate(("Bread", "Sand", "Bread")):
                blob(0.07, (-0.28 + i * 0.13, -0.08 + J(0.03), 0.4), c, s=(1.6, 0.9, 0.7), detail=0, bumps=0.08)
            tube([(0.09, 0.365), (0.11, 0.45)], 6, (0.24, -0.08, 0), "Thatch", top="White", vary=0.08)


market_stall(1, "Red", "White", "harvest")
market_stall(2, "RoofBlue", "Plaster", "bread")

with asset("StreetBench", fit=(1, 1, 1), lean=0.02):
    # half a log on two stumps
    with at((-0.44, 0, 0.27), ry=90, rz=2):
        tube([(0.16, 0), (0.15, 0.88)], 6, c="Bark", squash=(0.55, 1), top="WoodLight", bottom="WoodLight", vary=0.07)
    box((0.86, 0.27, 0.02), (0, 0, 0.352), "WoodLight", rz=2, vary=0.05)
    for sx in (-1, 1):
        tube([(0.11, 0), (0.09, 0.26)], 6, (sx * 0.3, 0.01, 0), "Bark", vary=0.08, wob=0.06)
    tuft((0.36, 0.2, 0), 0.08, "LeafLight")
    mark("Seat", (0, 0, 0.37))

with asset("StreetBench", variant=2, fit=(1, 1, 1), lean=0.025):
    bench_parts(foot=None)
    mark("Seat", (0, 0, 0.37))

with asset("WellSmall", fit=(1, 1, 1.3), lean=0.035):
    tube([(0.33, 0), (0.34, 0.3), (0.31, 0.34), (0.24, 0.34), (0.24, 0.2)], 8, c="Stone", vary=0.12, wob=0.03, top="WaterDeep")
    for sx in (-1, 1):
        bar((sx * 0.31, 0, 0.28), (sx * 0.3, 0, 0.98), 0.06, c="Beam")
    pole((-0.36, 0, 0.74), (0.3, 0, 0.74), 0.03, "Wood", n=4)
    pole((-0.36, 0, 0.74), (-0.36, -0.08, 0.66), 0.016, "IronDark")
    gable(0.66, 0.4, 0.2, (0, 0, 0.98), ridge="x", over=0.1, courses=2, sag=0.03, c="RoofRed", piece="Trim", ends=0.08)
    pole((0.08, 0, 0.74), (0.1, 0, 0.5), 0.012, "Path")
    tube([(0.06, 0.38), (0.075, 0.5)], 6, (0.1, 0.0, 0), "Wood", top="WaterDeep", bottom="Wood", vary=0.08)
    blob(0.1, (-0.26, -0.22, 0.06), "Moss", s=(1.3, 1, 0.5), detail=0, bumps=0.2)

with asset("Woodpile", fit=(1, 1, 1), lean=0.015):
    r = 0.075
    for row, count in enumerate((4, 3, 2)):
        for i in range(count):
            x = (i - (count - 1) / 2) * r * 2.05 - 0.1
            y0 = -0.24 + J(0.03)
            log((x, y0, r + row * r * 1.72), (x + J(0.015), y0 + 0.5 + J(0.04), r + row * r * 1.72), r)
    for sx in (-1, 1):
        pole((-0.1 + sx * 0.34, 0, 0), (-0.1 + sx * 0.36, 0, 0.42), 0.022, "Beam", n=4, top="Wood")
    tube([(0.11, 0), (0.1, 0.16)], 6, (0.36, -0.26, 0), "Bark", top="WoodLight", wob=0.05)
    pole((0.36, -0.26, 0.2), (0.47, -0.4, 0.4), 0.014, "Wood", n=3, top="Wood")
    box((0.035, 0.11, 0.09), (0.365, -0.27, 0.18), "Iron", rz=-38, rx=-28)

with asset("HayStack", fit=(1, 1, 1.1), lean=0.04):
    tube([(0.38, 0), (0.43, 0.14), (0.38, 0.32), (0.41, 0.33), (0.31, 0.54), (0.33, 0.55), (0.17, 0.76), (0, 0.88)], 8, c="Straw", vary=0.1, wob=0.05)
    pole((0, 0, 0.8), (0.02, 0, 1.02), 0.016, "Beam", top="Beam")
    pole((0.3, -0.42, 0), (0.2, -0.24, 0.7), 0.014, "Wood")
    for dx in (-0.05, 0, 0.05):
        pole((0.2 + dx, -0.24, 0.69), (0.17 + dx * 1.5, -0.19, 0.84), 0.009, "Iron")

with asset("HayStack", variant=2, fit=(1, 1, 1), lean=0.02):
    for (x, y, z, rz) in ((-0.18, 0.08, 0, 6), (0.22, -0.06, 0, -80), (-0.06, 0.04, 0.26, 24)):
        with at((x, y, z), rz=rz):
            box((0.5, 0.3, 0.26), (0, 0, 0.13), "Straw", bevel=0.03, vary=0.08)
            for sx in (-1, 1):
                box((0.02, 0.31, 0.27), (sx * 0.13, 0, 0.133), "ThatchDark")


def fence(variant):
    """One cell along X; the rails end at (-0.5 and 0.5, 0, 0.17 and 0.34), so that pieces join."""
    with asset("Fence", 1, variant, fit=(1, 1, 1), lean=0):
        for x in (-0.3, 0.26):
            dx, dy = J(0.03), J(0.03)
            bar((x, 0, 0), (x + dx, dy, 0.44 + J(0.04)), 0.07, c="Beam", taper=0.8)
        for i, z in enumerate((0.17, 0.34)):
            mid = (J(0.05), -0.035 + J(0.012), z + J(0.03))
            if variant == 2 and i == 1:
                # the top rail has come down at one end
                bar((-0.5, -0.03, z), mid, 0.035, 0.06, "Wood")
                bar(mid, (0.46, -0.1, 0.03), 0.035, 0.06, "WoodLight")
            else:
                bar((-0.5, -0.03, z), mid, 0.035, 0.06, "Wood" if i else "WoodLight")
                bar(mid, (0.5, -0.03, z), 0.035, 0.06, "WoodLight" if i else "Wood")
        tuft((0.3, 0.07, 0), 0.07, "LeafLight")
        if variant == 1:
            bloom((-0.34, -0.08, 0.03), 0.04, "Yellow")


fence(1)
fence(2)

with asset("FenceCorner", fit=(1, 1, 1), lean=0):
    # joins a fence to its left (-X) with one behind it (+Y)
    bar((0, 0, 0), (J(0.02), J(0.02), 0.5), 0.085, c="Beam", taper=0.8)
    bar((-0.3, 0, 0), (-0.3 + J(0.03), J(0.03), 0.43), 0.07, c="Beam", taper=0.8)
    bar((0, 0.3, 0), (J(0.03), 0.3 + J(0.03), 0.45), 0.07, c="Beam", taper=0.8)
    for i, z in enumerate((0.17, 0.34)):
        bar((-0.5, -0.03, z), (0.02, -0.03, z + J(0.025)), 0.035, 0.06, "Wood" if i else "WoodLight")
        with at(rz=90):
            bar((0, -0.03, z + J(0.025)), (0.5, -0.03, z), 0.035, 0.06, "WoodLight" if i else "Wood")
    bloom((0, 0, 0.5), 0.055, "BeamDark", n=4)
    tuft((0.12, -0.1, 0), 0.08, "Leaf")


def board(ln, h, t, c, point=True):
    """A sign board in the XZ plane from x = 0 to ln, pointed at its far end."""
    pts = [(0, -h / 2), (ln - h * 0.5, -h / 2), (ln, 0), (ln - h * 0.5, h / 2), (0, h / 2)] if point else [(0, -h / 2), (ln, -h / 2), (ln, h / 2), (0, h / 2)]
    with at(rx=90):
        plate(pts, -t / 2, t / 2, c, vary=0.06)


with asset("Signpost", fit=(1, 1, 1.2), lean=0.04):
    tube([(0.055, 0), (0.045, 0.6), (0.04, 1.12)], 5, c="Beam", vary=0.07, ry=3, top="Wood")
    for z, rz, ln, c in ((0.98, 12, 0.4, "WoodLight"), (0.8, 200, 0.36, "Wood"), (0.63, 95, 0.3, "WoodLight")):
        with at((0.04, 0, z), rz=rz, ry=J(5)):
            with at((-0.08, -0.05, 0)):
                board(ln, 0.13, 0.03, c)
    stone((0.1, -0.08, 0), 0.1)
    stone((-0.1, 0.06, 0), 0.08, "StoneDark")
    tuft((-0.06, -0.13, 0), 0.07, "LeafLight")


def lamp_post(variant):
    with asset("LampPost", 1, variant, fit=(1, 1, 1.4), lean=0.03):
        tube([(0.13, 0), (0.1, 0.1), (0.06, 0.14)], 6, c="StoneDark", vary=0.08, wob=0.04)
        tube([(0.05, 0.12), (0.035, 0.7), (0.03, 1.22)], 5, c="BeamDark", vary=0.06, top="BeamDark")
        for sx in ((1,) if variant == 1 else (1, -1)):
            with at(s=(sx, 1, 1)):
                bar((0, 0, 1.12), (0.22, 0, 1.2), 0.035, c="IronDark")
                bar((0, 0, 0.96), (0.14, 0, 1.15), 0.025, c="IronDark")
                pole((0.2, 0, 1.19), (0.2, 0, 1.1), 0.01, "IronDark")
                lantern((0.2, 0, 1.1), 0.1)
                mark("Light" if sx == 1 else "Light2", (0.2, 0, 0.98))
        if variant == 1:
            bloom((0, 0, 1.22), 0.05, "IronDark", n=4)
        else:
            bloom((0, 0, 1.22), 0.06, "Gold")


lamp_post(1)
lamp_post(2)

with asset("StreetBanner", fit=(1, 1, 1.6), lean=0.03):
    # a guild's banner on a leaning pole with a side arm
    stone((-0.26, 0.02, 0), 0.12)
    tube([(0.045, 0), (0.038, 0.8), (0.03, 1.5)], 5, (-0.26, 0, 0), "WoodLight", vary=0.06)
    bloom((-0.26, 0, 1.49), 0.06, "Gold")
    bar((-0.3, 0, 1.36), (0.38, 0, 1.4), 0.04, c="Beam")
    bar((-0.26, 0, 1.12), (-0.02, 0, 1.36), 0.03, c="Beam")
    with at((0.08, 0, 0), ry=-2.5):
        banner_cloth(0.5, 1.36, 0.56, y=-0.03, c="RoofBlue", hem="Gold", emblem="Gold")
    sway("Cloth", (1, 0, 0), 7, (0.08, -0.03, 1.38))

with asset("Bunting", fit=(1, 1, 1.2), lean=0):
    # a line of pennants from x = -0.5 to 0.5 at z = 1.1; hang it between houses or the two short posts of a neighbour
    n = 7
    pts = [(-0.5 + i / n, 0, 1.1 - 0.12 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for a, b in zip(pts, pts[1:]):
        pole(a, b, 0.008, "Path", "Cloth")
    cols = ["Red", "Yellow", "Blue", "White", "Coral", "RoofGreen", "Purple"]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        mx, mz = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2
        faces([(a[0] + 0.012, 0, a[2]), (b[0] - 0.012, 0, b[2]), (mx + J(0.01), 0.02 * math.sin(i * 2.0), mz - 0.17)], [(0, 1, 2)], cols[i], "Cloth", both=True)
    sway("Cloth", (1, 0, 0), 9, (0, 0, 1.1))
    mark("Left", (-0.5, 0, 1.1))
    mark("Right", (0.5, 0, 1.1))


def flower_bed(variant, tones):
    with asset("FlowerBed", 1, variant, fit=(1, 1, 1), lean=0):
        tube([(0.44, 0), (0.45, 0.09), (0.4, 0.13), (0.34, 0.1)], 9, c="Stone", vary=0.14, wob=0.05, top="Soil")
        blob(0.2, (-0.06, 0.06, 0.13), "Leaf", s=(1.2, 1.1, 0.6), detail=0, bumps=0.2, vary=0.1)
        blob(0.15, (0.14, -0.1, 0.12), "LeafLight", s=(1.1, 1.1, 0.6), detail=0, bumps=0.2, vary=0.1)
        spots = [(-0.18, -0.14, 0.2), (0.16, -0.1, 0.2), (-0.04, 0.2, 0.22), (0.22, 0.12, 0.13), (-0.24, 0.1, 0.2), (0.02, -0.02, 0.25),
                 (0.0, -0.26, 0.13), (-0.14, 0.26, 0.14)]
        flowers(spots, tones, 0.065)


flower_bed(1, ["Red", "Yellow", "White", "Pink"])
flower_bed(2, ["Purple", "White", "Blue", "Coral"])

with asset("StreetFountain", fit=(1, 1, 1), lean=0.02):
    tube([(0.44, 0), (0.46, 0.17), (0.42, 0.21), (0.35, 0.21), (0.35, 0.15)], 8, c="Stone", vary=0.12, wob=0.025, top="Water")
    tube([(0.11, 0.15), (0.07, 0.3), (0.08, 0.5)], 6, c="StoneLight", vary=0.06)
    tube([(0.07, 0.46), (0.2, 0.56), (0.24, 0.63), (0.19, 0.63), (0.17, 0.6)], 7, c="StoneDark", vary=0.1, top="Water")
    tube([(0.045, 0.6), (0.05, 0.74), (0, 0.9)], 5, c="Foam")
    for i in range(3):
        with at(rz=20 + 120 * i):
            water_arc([(0.2, 0.63), (0.27, 0.6), (0.29, 0.17)], 0.035)
    blob(0.1, (0.3, -0.3, 0.19), "Moss", s=(1.5, 0.8, 0.4), detail=0, bumps=0.2)

with asset("StreetStatue", fit=(1, 1, 1.7), lean=0.03):
    # the first settler, with her lantern staff; a pigeon likes her hat
    box((0.6, 0.6, 0.34), (0, 0, 0.17), "StoneDark", taper=0.9, vary=0.07)
    box((0.66, 0.66, 0.07), (0, 0, 0.375), "Stone", rz=2)
    tube([(0.2, 0.41), (0.14, 0.8), (0.16, 0.98), (0.11, 1.1), (0.05, 1.12)], 6, c="StoneLight", vary=0.07, wob=0.04)
    blob(0.11, (0, -0.01, 1.2), "StoneLight", detail=0, bumps=0.05)
    tube([(0.2, 1.24), (0.1, 1.28), (0.07, 1.4), (0, 1.43)], 6, c="Stone", vary=0.06)
    bar((0.12, -0.02, 1.02), (0.25, -0.12, 0.86), 0.06, c="StoneLight")
    bar((-0.12, -0.02, 1.02), (-0.2, -0.1, 0.8), 0.06, c="StoneLight")
    pole((0.26, -0.14, 0.41), (0.27, -0.14, 1.5), 0.016, "StoneDark", top="StoneDark")
    bloom((0.27, -0.14, 1.48), 0.06, "Gold")
    blob(0.055, (-0.03, 0.02, 1.47), "White", s=(1.4, 1, 0.9), detail=0, bumps=0.05)
    bloom((-0.1, 0.02, 1.49), 0.035, "White", n=4)
    blob(0.11, (-0.2, 0.2, 0.41), "Moss", s=(1.3, 1.2, 0.4), detail=0, bumps=0.2)
    box((0.3, 0.03, 0.13), (0, -0.285, 0.2), "Gold", rx=-5)

with asset("Trough", fit=(1, 1, 1), lean=0.02):
    prof = [(-0.15, 0), (0.15, 0), (0.2, 0.2), (0.155, 0.2), (0.12, 0.05), (-0.12, 0.05), (-0.155, 0.2), (-0.2, 0.2)]
    sweep(prof, [(-0.44, 0.09, 1), (0, 0.07, 1.04), (0.44, 0.1, 1)], "Wood", vary=0.08)
    faces([(-0.43, -0.14, 0.24), (0.43, -0.14, 0.25), (0.43, 0.14, 0.25), (-0.43, 0.14, 0.24)], [(0, 1, 2, 3)], "Water")
    for sx in (-1, 1):
        box((0.08, 0.36, 0.1), (sx * 0.3, 0, 0.05), "Beam", rz=J(4))
    tube([(0.07, 0), (0.09, 0.15)], 6, (0.3, -0.34, 0), "WoodLight", top="Water", vary=0.08)
    tuft((-0.36, -0.3, 0), 0.08, "LeafLight")

with asset("Ladder", fit=(1, 1, 1.4), lean=0):
    # leans back (+Y): put it in front of a wall
    with at((0, -0.16, 0), rx=-14):
        ladder(1.35, 0.3, 6, n=4, r=0.022)

with asset("Scaffold", fit=(3, 3, 2.5), lean=0.02):
    # round a building that is going up; the middle is free
    e = 1.38
    posts = [(-e, -e), (0.1, -e), (e, -e), (e, 0), (e, e), (0, e), (-e, e), (-e, 0.1)]
    tops = {}
    for x, y in posts:
        tops[(x, y)] = 2.44 + J(0.06)
        pole((x + J(0.02), y + J(0.02), 0), (x + J(0.03), y + J(0.03), tops[(x, y)]), 0.045, "WoodLight", n=4)
    corners = [(-e, -e), (e, -e), (e, e), (-e, e)]
    for z in (1.08, 2.14):
        for i in range(4):
            (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
            pole((x0, y0, z + J(0.03)), (x1, y1, z + J(0.03)), 0.035, "Wood")
    for (x0, y0, x1, y1, z0, z1) in ((-e, -e, 0.1, -e, 0, 1.08), (e, -e, e, 0, 1.08, 2.14), (e, e, 0, e, 0, 1.08), (-e, e, -e, 0.1, 1.08, 2.14)):
        pole((x0, y0, z0), (x1, y1, z1), 0.028, "Beam")
    box((2.7, 0.3, 0.04), (0, -e + 0.1, 1.13), "WoodLight", rz=0.6, vary=0.08)
    box((1.5, 0.3, 0.04), (0.6, -e + 0.1, 2.19), "Wood", rz=-0.8, vary=0.08)
    box((0.3, 2.6, 0.04), (e - 0.1, 0, 2.19), "WoodLight", rz=0.7, vary=0.08)
    box((0.3, 1.5, 0.04), (-e + 0.1, 0.5, 1.13), "Wood", rz=-0.8, vary=0.08)
    with at((-0.75, -e - 0.04, 0), rx=-4):
        ladder(1.3, 0.3, 4, r=0.024)
    pole((0.9, -e, 2.14), (0.9, -e - 0.02, 1.62), 0.012, "Path")
    tube([(0.07, 1.5), (0.09, 1.63)], 5, (0.9, -e - 0.02, 0), "Wood")
    box((0.4, 0.24, 0.18), (1.0, -e + 0.1, 1.24), "Brick", rz=8, vary=0.1)
    mark("Top", (0, 0, 2.5))

with asset("Rubble", fit=(3, 3, 1.3), lean=0.05):
    # what is left of a house: a corner of its walls, charred beams, stones
    box((1.5, 0.2, 1.05), (-0.55, 1.2, 0.52), "Plaster", taper=0.9, ry=3, vary=0.06)
    box((0.5, 0.2, 0.5), (0.4, 1.2, 0.25), "PlasterWarm", taper=0.7, ry=-10, vary=0.06)
    box((0.2, 1.3, 0.8), (-1.25, 0.5, 0.4), "Plaster", taper=0.85, rx=-4, vary=0.06)
    box((0.2, 0.5, 0.35), (-1.25, -0.5, 0.17), "PlasterWarm", taper=0.7, rx=12, vary=0.06)
    box((0.9, 0.2, 0.32), (0.85, -1.2, 0.16), "PlasterWarm", taper=0.8, ry=6, vary=0.06)
    bar((-1.2, 1.1, 1.0), (0.3, -0.2, 0.08), 0.1, c="BeamDark")
    bar((-1.1, -0.9, 0.06), (0.7, 0.4, 0.3), 0.1, c="Dark")
    bar((0.2, 1.0, 0.05), (1.2, 0.2, 0.2), 0.09, c="BeamDark")
    for x, y, r_, c in ((0.3, 0.5, 0.34, "Stone"), (-0.4, -0.3, 0.3, "StoneDark"), (0.9, -0.5, 0.26, "Stone"), (-0.6, 0.6, 0.24, "StoneLight")):
        stone((x, y, 0), r_, c, s=(1.2, 1, 0.75))
    box((0.5, 0.36, 0.05), (0.1, -0.8, 0.07), "RoofRedDark", rz=30, rx=8, vary=0.1)
    box((0.4, 0.3, 0.05), (0.75, 0.1, 0.12), "RoofRed", rz=-50, ry=14, vary=0.1)
    tuft((-0.95, 0.9, 0), 0.2, "Moss")
    tuft((0.5, -1.05, 0.3), 0.12, "MossDark")


def boat(variant, paint):
    """A rowing boat, its bow to +X. It floats: the keel is 0.06 under z = 0."""
    with asset("Boat", 1, variant, fit=(1, 1, 1), lean=0, ao=0.35):
        st = [(-0.46, 0.13, 0.05, 0.25), (-0.2, 0.21, -0.05, 0.19), (0.16, 0.2, -0.05, 0.2), (0.47, 0.025, 0.08, 0.3)]
        t = 0.028
        bm = bmesh.new()
        O, I = [], []
        for k, (x, b, keel, top) in enumerate(st):
            O.append([bm.verts.new(p) for p in ((x, -b, top), (x, -b * 0.72, keel + 0.05), (x, 0, keel), (x, b * 0.72, keel + 0.05), (x, b, top))])
            xi = x + (t if k == 0 else (-0.07 if k == len(st) - 1 else 0))
            bi = max(b - t, 0.008)
            I.append([bm.verts.new(p) for p in ((xi, -bi, top), (xi, -bi * 0.72, keel + 0.05 + t), (xi, 0, keel + t), (xi, bi * 0.72, keel + 0.05 + t), (xi, bi, top))])
        for s in range(len(st) - 1):
            for k in range(4):
                bm.faces.new((O[s][k], O[s + 1][k], O[s + 1][k + 1], O[s][k + 1]))
                bm.faces.new((I[s][k + 1], I[s + 1][k + 1], I[s + 1][k], I[s][k]))
            bm.faces.new((O[s][0], I[s][0], I[s + 1][0], O[s + 1][0]))
            bm.faces.new((O[s][4], O[s + 1][4], I[s + 1][4], I[s][4]))
        for s in (0, -1):
            bm.faces.new(O[s])
            bm.faces.new(I[s][::-1])
            bm.faces.new((O[s][0], O[s][4], I[s][4], I[s][0]))
        kit._add(bm, "Wood", "Trim", 0.07)
        # a painted strake along the gunwale
        for sy in (-1, 1):
            for (x0, b0, _, t0), (x1, b1, _, t1) in zip(st, st[1:]):
                bar((x0, sy * (b0 + 0.008), t0 - 0.01), (x1, sy * (b1 + 0.008), t1 - 0.01), 0.022, 0.05, paint, vary=0.03)
        box((0.05, 0.4, 0.03), (-0.2, 0, 0.13), "WoodLight")
        box((0.05, 0.38, 0.03), (0.14, 0, 0.14), "WoodLight")
        for sy in (-1, 1):
            pole((-0.02, sy * 0.21, 0.2), (-0.28, sy * 0.4, 0.06), 0.012, "WoodLight")
            with at((-0.28, sy * 0.4, 0.06), rz=-sy * 37):
                box((0.14, 0.012, 0.06), (-0.06, 0, -0.01), "WoodLight", ry=-20)
        if variant == 2:
            tube([(0.06, 0.0), (0.075, 0.1)], 5, (0.3, 0, 0.03), "Thatch", top="Water")
        mark("Seat", (-0.2, 0, 0.16))


boat(1, "RoofRed")
boat(2, "RoofTeal")

with asset("Dock", fit=(1, 1, 1), lean=0):
    # one cell of a landing stage along X; z = 0 is the water, the piles go 0.3 under it
    x = -0.5
    while x < 0.49:
        w = min(rnd().uniform(0.17, 0.23), 0.5 - x)
        box((w - 0.012, 0.86 + J(0.04), 0.045), (x + w / 2, J(0.015), 0.25 + J(0.006)), "WoodLight" if rnd().random() < 0.5 else "Wood", rz=J(1.5), vary=0.08)
        x += w
    for sy in (-1, 1):
        bar((-0.5, sy * 0.33, 0.2), (0.5, sy * 0.33, 0.2), 0.06, 0.07, "Beam")
    for sx, sy, h in ((-1, -1, 0.42), (1, -1, 0.3), (-1, 1, 0.33), (1, 1, 0.46)):
        tube([(0.06, -0.3), (0.055, h)], 5, (sx * 0.33, sy * 0.42, 0), "Bark", top="WoodLight", wob=0.05, vary=0.08)
    tube([(0.07, 0.3), (0.085, 0.33), (0.07, 0.36)], 5, (0.33, 0.42, 0), "Path")
    mark("Moor", (0.33, 0.55, 0.3))

# ---- what the game already hangs and stands between its buildings (Models/Trim, DeckLand) ----------------------------

with asset("WallLamp", fit=(1, 1, 1), lean=0):
    # hangs on a wall at y = 0 (the wall is behind it, +Y); the origin is where the bracket meets the wall
    box((0.08, 0.03, 0.14), (0, -0.015, 0.2), "IronDark")
    bar((0, 0, 0.24), (0, -0.24, 0.3), 0.03, c="IronDark")
    bar((0, 0, 0.14), (0, -0.14, 0.27), 0.022, c="IronDark")
    pole((0, -0.22, 0.3), (0, -0.22, 0.24), 0.009, "IronDark")
    lantern((0, -0.22, 0.24), 0.11)
    mark("Light", (0, -0.22, 0.12))

with asset("Flag", fit=(1, 1, 1.5), lean=0):
    # a pole for roofs and towers; the cloth flies to +X and turns about the pole
    tube([(0.03, 0), (0.022, 1.4)], 5, c="WoodLight", vary=0.05)
    bloom((0, 0, 1.38), 0.05, "Gold")
    rows = []
    for i in range(5):
        x = 0.02 + i * 0.11
        k = 1 - 0.1 * i
        y = 0.04 * math.sin(i * 1.6)
        rows.append([(x, y, 1.2 + 0.15 * k), (x, y * 1.3, 1.2 + 0.01 * i), (x, y, 1.2 - 0.15 * k + 0.02 * i)])
    cloth(rows, piece="Cloth", cols=["Red", "Yellow"] * 4)
    sway("Cloth", (0, 0, 1), 16, (0, 0, 1.2))
    mark("Top", (0, 0, 1.45))

with asset("GlowCap", fit=(1, 1, 1), lean=0.02):
    # for the foot of a wall in a cave
    mushroom((0.02, 0, 0), 0.3, 0.34, 8, 30, spots=2)
    mushroom((-0.16, -0.08, 0), 0.16, 0.18, -12, 140, spots=0)
    mark("Light", (0, 0, 0.3))

with asset("HoleLadder", fit=(1, 1, 1), lean=0):
    # the way down to another district: a ring of stones round a hole with a ladder in it
    faces([(0.3 * math.cos(6.283 * i / 8), 0.3 * math.sin(6.283 * i / 8), 0.02) for i in range(8)], [list(range(8))], "Dark")
    for i in range(7):
        a = 6.283 * i / 7 + 0.3
        stone((0.36 * math.cos(a), 0.36 * math.sin(a), 0), 0.12 + J(0.02), "Stone" if i % 3 else "StoneDark", s=(1.1, 1.1, 0.8))
    with at((0, 0.2, -0.3), rx=-8):
        ladder(0.8, 0.26, 3, n=4, r=0.022)
    tuft((0.3, -0.34, 0), 0.07, "Moss")
