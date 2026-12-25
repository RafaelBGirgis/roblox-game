"""Homes: the house of a family in its four ages (Settlers, Crafters, Guildfolk, Courtiers), three looks each.

    1  huts of thatch: a round hut, a tent hut, a crooked hut with a big chimney
    2  timber-framed houses: with a jetty, with a gable over the door, with a lean-to shed
    3  brick guild houses: with stepped gables, with a corner turret, two joined ones with a hoist
    4  townhouses: with a dome, with a vaulted hall and wings, with a grand gable and a tower

Wall and Roof are tinted by the game (shades near 1); thatch, brick, stone and timber have their own colours in Trim.
The helpers here are lighter than the kit's (no hidden faces): a home is copied hundreds of times.
"""
import kit
from kit import *

group("Homes")

FIT = (3, 3, 3)
GLASS = "#ffe9a8"

# ---- light shapes -------------------------------------------------------------------------------------------------------


def put(V, faces, c, piece="Trim", vary=0.0):
    """Faces as they are given (counterclockwise seen from outside), nothing added and nothing turned over."""
    cur, m = kit._cur, kit._stack[-1]
    P = np.array([tuple(m @ Vector(v)) for v in V], np.float64).reshape(-1, 3)
    base = np.array(colour(c))
    cols = [np.clip(base * (1 + cur.rnd.uniform(-vary, vary)), 0, 1) if vary else base for _ in faces]
    cur.raw.setdefault(piece, []).append((P, [list(f) for f in faces], cols, False))


def _col(piece, c):
    return (1.0 if piece in kit.TINTED else "Stone") if c is None else c


_SIDES = {"b": (0, 3, 2, 1), "t": (4, 5, 6, 7), "f": (0, 1, 5, 4), "r": (1, 2, 6, 5), "k": (2, 3, 7, 6), "l": (3, 0, 4, 7)}


def blk(size, loc=(0, 0, 0), c=None, piece="Trim", skip="b", taper=1.0, rz=0, rx=0, ry=0, vary=0.0, shear=(0, 0)):
    """A block round `loc` without the sides in `skip`: b(ottom) t(op) f(ront) k(back) l(eft) r(ight)."""
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    V = []
    for z in (-1, 1):
        k, sh = (taper, shear) if z > 0 else (1, (0, 0))
        V += [(x * sx * k + sh[0], y * sy * k + sh[1], z * sz) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    with at(loc, rz, rx, ry):
        put(V, [f for k, f in _SIDES.items() if k not in skip], _col(piece, c), piece, vary)


def pane(w, h, y=0.0, c=None, piece="Trim", x=0.0, z=0.0, vary=0.0):
    """A flat rectangle looking to -Y."""
    put([(x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2)], [(0, 1, 2, 3)], _col(piece, c), piece, vary)


def disc(r, y=0.0, c=None, piece="Trim", n=8, half=False, x=0.0, z=0.0, squash=1.0, rim=0.0):
    """A flat round (or half round) looking to -Y; `rim` gives it sides back to y + rim."""
    k = n // 2 + 1 if half else n
    ang = [math.pi * i / (k - 1) if half else 2 * math.pi * (i + 0.5) / n for i in range(k)]
    V = [(x + r * math.cos(a), y, z + r * squash * math.sin(a)) for a in ang]
    F = [tuple(range(k))]
    if rim:
        V += [(p[0], y + rim, p[2]) for p in V]
        F += [(j, i, i + k, j + k) for i, j in ((i, (i + 1) % k) for i in range(k if not half else k - 1))]
    put(V, F, _col(piece, c), piece)


def turned(profile, n=10, loc=(0, 0, 0), c=None, piece="Trim", wob=0.0, vary=0.0, squash=(1, 1), turn=0.0, lid=True, droop=0.0, rx=0, ry=0):
    """Like the kit's lathe, but not quite round (`wob`), its rings hanging a little (`droop`), and with no floor."""
    q = rnd()
    ph = [q.uniform(0, 6.28) for _ in range(3)]
    V, F, rings = [], [], []
    for r, z in profile:
        if r <= 1e-6:
            V.append((0, 0, z))
            rings.append([len(V) - 1])
            continue
        ring = []
        for i in range(n):
            a = math.radians(turn) + 2 * math.pi * i / n
            k = 1 + wob * (math.sin(2 * a + ph[0]) + 0.6 * math.sin(3 * a + ph[1]))
            V.append((r * k * squash[0] * math.cos(a), r * k * squash[1] * math.sin(a), z + droop * r * math.sin(a + ph[2])))
            ring.append(len(V) - 1)
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1:
                break
            if len(a) == 1:
                F.append((a[0], b[i], b[j]))
            elif len(b) == 1:
                F.append((a[i], a[j], b[0]))
            else:
                F.append((a[i], a[j], b[j], b[i]))
    if lid and len(rings[-1]) > 1:
        F.append(tuple(rings[-1]))
    with at(loc, 0, rx, ry):
        put(V, F, _col(piece, c), piece, vary)


def tuft(r, loc, c, h=1.3):
    lathe([(r, 0), (0, r * h)], 4, loc, c, turn=rnd().uniform(0, 90))


# ---- roofs ------------------------------------------------------------------------------------------------------------


def roof(w, d, rise, loc, ridge="x", over=0.18, ends=0.14, thick=0.08, courses=3, sag=0.05, p=1.22, c=1.0, piece="Roof", wall=None,
         wallpiece="Wall", vary=0.07, tilt=0.0, lip=0.035, cap=True, front=True, back=True):
    """A pitched roof on walls w by d whose top middle is `loc`: the slopes curve out to the eaves (p > 1), the ridge
    hangs by `sag` and rises to one end by `tilt`. `wall` fills the gables. Returns top(u, s): the height of the
    tiles u beside the ridge and s along it."""
    length, span = (w, d) if ridge == "x" else (d, w)
    half = span / 2
    run = half + over
    th = over / run
    H = (rise - thick) / (1 - th**p)
    zoff = thick - H * th**p
    g = lambda u: H * max(0.0, 1 - abs(u) / run) ** p + zoff
    left = []
    for i in range(courses):
        u0, u1 = run * (1 - i / courses), run * (1 - (i + 1) / courses)
        left += [(-u0, g(u0) + lip), (-u1, g(u1))]
    if cap:
        rc = min(0.07, run * 0.2)
        left[-1] = (-rc, g(rc))
        outer = left + [(-rc, g(0) + 0.035), (rc, g(0) + 0.035)] + [(-u, z) for u, z in reversed(left)]
    else:
        outer = left + [(-u, z) for u, z in reversed(left)][1:]
    if courses > 1:
        under = [(run, g(run) - thick * 0.9), (run * 0.5, g(run * 0.5) - thick), (0, g(0) - thick * 1.2), (-run * 0.5, g(run * 0.5) - thick), (-run, g(run) - thick * 0.9)]
    else:
        under = [(run, g(run) - thick * 0.9), (0, g(0) - thick * 1.6), (-run, g(run) - thick * 0.9)]
    L = length / 2 + ends
    stations = [(-L, -tilt, 1), (0, -sag, 1), (L, tilt, 1)] if (sag or tilt) else [(-L, 0, 1), (L, 0, 1)]
    with at(loc):
        sweep(outer + under, stations, c, piece, axis=ridge, vary=vary)
        if wall is not None:
            for side in (-1, 1):
                if (side < 0 and not front) or (side > 0 and not back):
                    continue
                s = side * length / 2
                lift = side * tilt * (length / 2) / L
                pts = [(-half, 0), (half, 0), (half * 0.5, g(half * 0.5) - thick * 0.5 + lift), (-half * 0.5, g(half * 0.5) - thick * 0.5 + lift), (0, g(0) - thick * 0.7 + lift)]
                V = [(s, u, z) if ridge == "x" else (u, s, z) for u, z in pts]
                F = [(0, 1, 2, 3), (3, 2, 4)]
                if (ridge == "x") == (side < 0):
                    F = [f[::-1] for f in F]
                put(V, F, wall, wallpiece)
    return lambda u, s=0.0: loc[2] + g(u) - sag * (1 - min(1.0, abs(s) / L)) + tilt * s / L


def thatch_cone(r, h, tiers=3, n=10, c="Thatch", lipt=0.09):
    """A round roof of thatch in hanging tiers, standing on the wall top at the origin."""
    prof = [(r * 0.72, -0.1)]
    for i in range(tiers):
        t0 = i / tiers
        r0 = r * (1 - t0) ** 1.15 + (0.06 if i else 0)
        z0 = h * t0**0.9
        prof += [(r0, z0 - (0.14 if i == 0 else 0.03)), (r0 * 0.985, z0 + lipt)]
    prof += [(0.07, h)]
    turned(prof, n, (0, 0, 0), c, vary=0.09, wob=0.035, droop=0.035)


def dormer(w, h, d, shade=0.86, wall=1.0, c="Beam"):
    """A little gabled window in a roof: its front bottom middle at the origin, running back d."""
    blk((w, d, h), (0, d / 2, h / 2), wall, "Wall", skip="bk")
    roof(w, d, w * 0.6, (0, d / 2, h), ridge="y", over=0.06, ends=0.07, thick=0.05, courses=1, sag=0, c=shade, wall=wall, cap=False, back=False, vary=0.04)
    with at((0, 0, h * 0.56)):
        win(w * 0.5, h * 0.52, c, sill=False)


# ---- what stands in a wall ---------------------------------------------------------------------------------------------


def planter(w, c="Wood", n=4):
    blk((w, 0.11, 0.09), (0, 0, 0), c, skip="kb")
    q = rnd()
    flower = q.choice(["Pink", "Yellow", "Red", "White", "Purple"])
    for i in range(n):
        tuft(0.055, ((i + 0.5) / n * w * 0.9 - w * 0.45, q.uniform(-0.01, 0.01), 0.03), flower if i % 2 == 0 else "Leaf")


def win(w=0.3, h=0.4, c="Beam", shut=None, flowers=None, sill=True, cross=True, arch=False, d=0.035, bars=None):
    """A window looking to -Y, its middle at the origin. Pale frames get dark glazing bars."""
    t = 0.04
    bars = bars or {"StoneLight": "Beam", "Marble": "StoneShade"}.get(c, c)
    blk((w + 2 * t, d, h + 2 * t), (0, -d / 2, 0), c, skip="k")
    pane(w, h, -d - 0.004, GLASS, "Glass")
    if arch:
        disc(w / 2 + t, -d, c, n=6, half=True, z=h / 2 + t - 0.002, squash=0.8, rim=d)
        disc(w / 2, -d - 0.004, GLASS, "Glass", n=6, half=True, z=h / 2 - 0.002, squash=0.8)
    if cross:
        pane(t * 0.45, h + (w * 0.36 if arch else 0), -d - 0.008, bars, z=w * 0.18 if arch else 0)
        for z in ((h * 0.5, h * 0.12, -h * 0.26) if h > 0.6 else (h * 0.5,) if arch else (h * 0.12,)):
            pane(w, t * 0.45, -d - 0.008, bars, z=z)
    if sill:
        blk((w + 2 * t + 0.08, d + 0.05, 0.045), (0, -(d + 0.05) / 2, -h / 2 - t - 0.02), c, skip="kb")
    if shut:
        for sx in (-1, 1):
            blk((w * 0.5, 0.03, h + t), (sx * (w / 2 + t + w * 0.25 + 0.005), -0.015, 0), shut, skip="k", vary=0.06)
    if flowers:
        with at((0, -0.1, -h / 2 - t - 0.085)):
            planter(w + 0.16, flowers)


def roundwin(r=0.15, c="Beam", d=0.035, cross=True, n=8):
    disc(r + 0.04, -d, c, n=n, rim=d)
    disc(r, -d - 0.004, GLASS, "Glass", n=n)
    if cross:
        bars = {"StoneLight": "Beam", "Marble": "StoneShade"}.get(c, c)
        pane(0.02, r * 1.9, -d - 0.008, bars)
        pane(r * 1.9, 0.02, -d - 0.008, bars)


def patch(w, h, c="BrickDark", x=0.0, z=0.0):
    """A few bricks of another colour, or where the plaster fell off: flat on the wall of the current `at`."""
    pane(w, h, -0.005, c, x=x, z=z, vary=0.08)


def door_(w=0.34, h=0.58, c="Wood", framec="BeamDark", arch=False, step="Stone", d=0.045, piece="Trim", knob="Gold"):
    """A door looking to -Y, its bottom middle at the origin."""
    t = 0.05
    blk((w + 2 * t, d, h + (0 if arch else t)), (0, -d / 2, (h + (0 if arch else t)) / 2), framec, skip="kb")
    pane(w, h, -d - 0.004, c, piece, z=h / 2)
    if arch:
        disc(w / 2 + t, -d, framec, half=True, z=h - 0.002, squash=0.75, rim=d)
        disc(w / 2, -d - 0.004, c, piece, half=True, z=h - 0.002, squash=0.75)
    pane(0.014, h, -d - 0.008, framec, z=h / 2)
    if knob:
        pane(0.04, 0.04, -d - 0.009, knob, x=w * 0.26, z=h * 0.48)
    if step:
        blk((w + 0.26, 0.22, 0.06), (0, -0.1, 0.03), step, vary=0.05)
    mark("Door", (0, -0.3, 0))


def beam(x0, z0, x1, z1, t=0.07, c="Beam", out=0.03, ends=False):
    """A timber on a wall, in the XZ plane of the current `at`, looking to -Y."""
    dx, dz = x1 - x0, z1 - z0
    with at(((x0 + x1) / 2, 0, (z0 + z1) / 2), ry=-math.degrees(math.atan2(dz, dx))):
        blk((math.hypot(dx, dz), out, t), (0, -out / 2, 0), c, skip="k" if ends else "klr")


def timber(w, h, posts=(), braces=(), rails=(), t=0.075, c="Beam", bottom=True):
    """Framing of a wall w wide and h high, bottom middle at the origin: corner posts, plates, then what is asked."""
    for x in (-w / 2 + t / 2, w / 2 - t / 2):
        beam(x, 0, x, h, t, c, ends=True)
    beam(-w / 2, h - t / 2, w / 2, h - t / 2, t, c)
    if bottom:
        beam(-w / 2, t / 2, w / 2, t / 2, t, c)
    for x in posts:
        beam(x, t, x, h - t, t * 0.85, c)
    for z in rails:
        beam(-w / 2 + t, z, w / 2 - t, z, t * 0.85, c)
    for b in braces:
        beam(*b, t * 0.8, c)


def stack(h, loc, w=0.2, c="Brick", cap="StoneDark", lean_=(0, 0), pots=1, potc="BrickDark", smokes=True, taper=0.86):
    """A crooked chimney standing on `loc`."""
    with at(loc, rx=lean_[0], ry=lean_[1]):
        blk((w, w, h), (0, 0, h / 2), c, taper=taper, vary=0.09)
        blk((w * 1.12, w * 1.12, 0.06), (0, 0, h + 0.02), cap, skip="")
        for i in range(pots):
            x = (i - (pots - 1) / 2) * w * 0.42
            turned([(w * 0.2, h + 0.04), (w * 0.15, h + 0.15)], 5, (x, 0, 0), potc)
        if smokes:
            smoke((0, 0, h + 0.2))


# ---- what stands by the door ---------------------------------------------------------------------------------------------


def barrel(loc, r=0.14, h=0.32, c="Wood"):
    turned([(r * 0.84, 0), (r, h * 0.5), (r * 0.84, h)], 7, loc, c, vary=0.1)
    turned([(r * 1.02, h * 0.7), (r * 0.95, h * 0.82)], 7, loc, "IronDark", lid=False)


def bench(loc, rz=0, w=0.52):
    with at(loc, rz):
        blk((w, 0.15, 0.04), (0, 0, 0.17), "WoodLight", skip="", vary=0.06)
        for x in (-1, 1):
            blk((0.05, 0.13, 0.16), (x * w * 0.36, 0, 0.08), "Beam", skip="bt")


def woodpile(loc, rz=0, rows=(3, 2), r=0.07, ln=0.36):
    """Logs lying along Y."""
    with at(loc, rz):
        for j, n in enumerate(rows):
            for i in range(n):
                x = (i - (n - 1) / 2) * r * 2.05
                with at((x, ln / 2 + rnd().uniform(-0.03, 0.03), r * 0.95 + j * r * 1.75), rx=90):
                    turned([(r, 0), (r, ln)], 5, (0, 0, 0), rnd().choice(["Wood", "Bark", "WoodLight"]), turn=rnd().uniform(0, 70))
                    put([(r * math.cos(a), r * math.sin(a), 0) for a in (0, 1.26, 2.51, 3.77, 5.03)][::-1], [(0, 1, 2, 3, 4)], "WoodLight")


def bush(loc, r=0.16, c="Leaf", s=(1.2, 1, 0.8)):
    blob(r, loc, c, s=s, detail=0, vary=0.1)


def moss(loc, r=0.2, s=(1.3, 1, 0.35), c="Moss", more=False):
    blob(r, loc, c, s=(s[0], s[1], s[2] * 0.8), detail=0, bumps=0.3, vary=0.12)
    if more:
        blob(r * 0.6, (loc[0] + r * s[0] * 0.8, loc[1] + r * s[1] * 0.5, loc[2] - 0.01), "MossDark" if c == "Moss" else "Moss", s=(s[0], s[1], s[2] * 0.8), detail=0, bumps=0.3, vary=0.12)


def rock(loc, r=0.12, c="StoneDark"):
    blob(r, loc, c, s=(1.2, 1, 0.7), detail=0, bumps=0.2, vary=0.1)


def topiary(loc, r=0.2, c="Leaf", h=1.7):
    turned([(r * 0.7, 0), (r, r * 0.55), (r * 0.72, r * 1.2), (0, r * h)], 6, loc, c, vary=0.1, wob=0.03)


def footing(w, d, h, loc=(0, 0), c="StoneDark", rocks=()):
    blk((w, d, h), (loc[0], loc[1], h / 2), c, taper=0.97, vary=0.07)
    for x, y in rocks:
        rock((x, y, h * 0.4), h * 0.75)


def finial(loc, h=0.22, c="Gold"):
    lathe([(0.035, 0), (0.06, h * 0.3), (0.02, h * 0.55), (0, h)], 5, loc, c)


# ---- 1: the Settlers' huts of thatch --------------------------------------------------------------------------------------


def round_hut():
    with asset("House", 1, 1, fit=FIT, tints={"Wall": "PlasterWarm"}, lean=0.05):
        turned([(1.13, 0), (1.1, 0.2)], 10, (0, 0, 0), "StoneDark", vary=0.09, wob=0.03, turn=18)
        turned([(0.97, 0.16), (0.93, 1.0)], 10, (0, 0, 0), 1.0, "Wall", lid=False, turn=18)
        with at((0.02, 0, 0.98), ry=3.5):
            thatch_cone(1.36, 1.22)
            turned([(0.3, 1.0), (0.22, 1.16), (0.0, 1.34)], 6, (0, 0, 0), "ThatchDark", vary=0.08)
            for a in (20, 140, 260):
                with at((0, 0, 1.2), rz=a, rx=22):
                    blk((0.035, 0.035, 0.42), (0, 0, 0.12), "Beam")
            smoke((0, 0, 1.45))
        moss((-0.72, -0.5, 1.5), 0.2, s=(1.4, 1.1, 0.45), more=True)
        moss((0.55, 0.7, 1.52), 0.15, s=(1.3, 1.1, 0.45), c="MossDark")
        # the door under a hood of thatch
        with at((0, -0.9, 0.16)):
            door_(0.38, 0.62, "Wood", "Beam", arch=True, d=0.07)
            blk((0.66, 0.26, 0.08), (0, -0.1, 0.84), "ThatchDark", rx=-22, skip="", vary=0.08)
        for a in (36, -72):
            with at((0, 0, 0.64), rz=a):
                with at((0, -0.915, 0)):
                    roundwin(0.13, "WoodLight", d=0.05)
        blk((0.6, 0.34, 0.1), (0, -1.2, 0.05), "Stone", vary=0.06, taper=0.9)
        barrel((-0.98, -0.82, 0), 0.15, 0.36)
        woodpile((0.95, -1.05, 0), rz=62, rows=(3, 2), ln=0.34)
        blob(0.1, (0.62, -1.18, 0.07), "Pumpkin", s=(1, 1, 0.75), detail=0, bumps=0.05)
        bush((-1.12, 0.45, 0.1), 0.17)
        rock((1.12, 0.35, 0.05), 0.13)


def tent_hut():
    with asset("House", 1, 2, fit=FIT, tints={"Wall": "PlasterWarm"}, lean=0.045):
        y = 0.12
        footing(2.15, 2.1, 0.14, (0, y), rocks=((-1.02, -0.9), (1.05, 0.95)))
        top = roof(1.92, 1.9, 2.0, (0, y, 0.12), ridge="y", over=0.05, ends=0.16, thick=0.15, courses=4, sag=0.09, p=1.1, c="Thatch", piece="Trim",
                   wall="WoodLight", wallpiece="Trim", vary=0.09, lip=0.05, tilt=0.03)
        fy = y - 0.95
        with at((0, fy, 0.12)):
            door_(0.4, 0.66, "Wood", "Beam", arch=False, d=0.06)
            beam(-0.7, 0.02, 0.7, 0.02, 0.07, "Beam", out=0.04)
            for x in (-0.48, 0.48):
                pane(0.016, 0.86 - abs(x) * 0.5, -0.004, "Wood", x=x, z=(0.86 - abs(x) * 0.5) / 2)
            beam(-0.42, 0.98, 0.42, 0.98, 0.07, "Beam", out=0.04)
            with at((0, 0, 1.3)):
                roundwin(0.12, "Beam", d=0.05)
        # the crossed poles of the gables and the ridge pole
        for sy, ln in ((fy - 0.17, 0.78), (y + 0.95 + 0.17, 0.6)):
            for sx in (-1, 1):
                with at((0, sy, 2.0), ry=sx * 36):
                    blk((0.07, 0.07, ln), (0, 0, ln / 2 - 0.2), "Beam", skip="")
        blk((0.07, 2.5, 0.07), (0, y, 2.1), "BeamDark", skip="", rx=1.5)
        # poles tied across the thatch hold it down
        for sx in (-1, 1):
            for u in (0.36, 0.7):
                blk((0.05, 2.0, 0.05), (sx * u, y - 0.02, top(u) + 0.035), "Beam", skip="b", rx=0.8)
        # a smoke flap, moss and what lies about
        with at((0.3, y + 0.42, top(0.3) - 0.02), ry=44):
            blk((0.3, 0.34, 0.06), (0, 0, 0.05), "ThatchDark", skip="b", vary=0.06)
        smoke((0.12, y + 0.42, 2.2))
        with at((-0.62, y - 0.3, top(0.62) - 0.03), ry=-56):
            moss((0, 0, 0), 0.24, s=(1.3, 1.5, 0.4), more=True)
        with at((0.72, y - 0.55, top(0.72) - 0.02), ry=56):
            moss((0, 0, 0), 0.17, s=(1.2, 1.4, 0.4), c="MossDark")
        # chopping block with an axe, pumpkins, a rack of sticks
        cyl(0.13, 0.2, (0.98, -1.12, 0), "WoodLight", n=7, r2=0.12)
        with at((0.98, -1.12, 0.2), rz=30, ry=-28):
            blk((0.035, 0.035, 0.34), (0, 0, 0.17), "Beam")
            blk((0.14, 0.03, 0.1), (0.05, 0, 0.04), "Iron", skip="")
        blob(0.13, (-0.9, -1.12, 0.09), "Pumpkin", s=(1, 1, 0.75), detail=0, bumps=0.05)
        blob(0.09, (-1.13, -0.95, 0.06), "Pumpkin", s=(1, 1, 0.8), detail=0, bumps=0.05)
        bush((-1.16, 0.2, 0.08), 0.15, "LeafDark")
        woodpile((1.08, 0.3, 0), rz=90, rows=(2, 1), ln=0.4)


def crooked_hut():
    with asset("House", 1, 3, fit=FIT, tints={"Wall": "Plaster"}, lean=0.06):
        y, w, d = 0.12, 2.0, 1.7
        footing(2.26, 1.96, 0.24, (0, y), rocks=((1.1, -0.85), (-1.12, 0.3)))
        blk((w, d, 0.82), (0, y, 0.6), 1.0, "Wall", taper=0.97)
        top = roof(w, d, 1.18, (0, y, 1.0), ridge="x", over=0.24, ends=0.2, thick=0.14, courses=3, sag=0.11, p=1.15, c="Thatch", piece="Trim",
                   wall=0.96, vary=0.09, lip=0.05, tilt=0.07)
        # a patch on the thatch and moss
        with at((0.4, y - 0.5, top(0.5, 0.4) - 0.01), rx=47):
            blk((0.42, 0.34, 0.05), (0, 0, 0.02), "ThatchDark", skip="b", rz=8)
        with at((0.72, y + 0.48, top(0.48, 0.72) - 0.02), rx=-47):
            moss((0, 0, 0), 0.22, s=(1.5, 1.2, 0.4), more=True)
        with at((-0.2, y - 0.72, top(0.72, -0.2) - 0.02), rx=47):
            moss((0, 0, 0), 0.16, s=(1.5, 1.1, 0.4), c="MossDark")
        # the big chimney of field stones
        stack(2.25, (-0.74, y + 0.46, 0), w=0.46, c="Stone", cap="StoneDark", lean_=(-1.5, 3.5), pots=2, potc="StoneDark", taper=0.74)
        rock((-0.98, y + 0.62, 0.1), 0.2, "Stone")
        rock((-0.74, y + 0.24, 0.5), 0.13, "StoneDark")
        rock((-0.96, y + 0.42, 0.95), 0.11, "StoneLight")
        rock((-0.7, y + 0.27, 1.9), 0.09, "StoneDark")
        fy = y - d / 2
        with at((-0.42, fy, 0.2)):
            door_(0.36, 0.6, "Wood", "Beam", d=0.05)
        with at((0.45, fy, 0.68)):
            win(0.34, 0.32, "Beam", shut="RoofGreenDark", flowers="Wood")
        with at((0, fy, 0.24)):
            for x in (-0.96, 0.96, 0.05):
                beam(x, 0, x * 0.99, 0.76, 0.08, "Beam", ends=True)
        with at((w / 2, y - 0.1, 0.7), rz=90):
            win(0.3, 0.3, "Beam", sill=False)
        with at((w / 2, y, 1.5), rz=90):
            roundwin(0.1, "Beam", cross=False, n=6)
        bench((0.5, fy - 0.32, 0), rz=4)
        with at((1.22, -0.1, 0.1), rz=12, rx=90):
            turned([(0.1, -0.3), (0.09, 0.3)], 6, (0, 0, 0), "Bark")
        barrel((-1.05, fy - 0.22, 0), 0.13, 0.3)
        bush((1.15, 0.75, 0.09), 0.16)


# ---- 2: the Crafters' timber-framed houses ---------------------------------------------------------------------------------


def jetty_house():
    with asset("House", 2, 1, fit=FIT, tints={"Wall": "Plaster", "Roof": "RoofRed"}, lean=0.05):
        y = 0.08
        # a ground floor of stone, the upper floor juts out on its beams
        blk((1.96, 1.8, 1.06), (0, y + 0.1, 0.53), "Stone", taper=0.97, vary=0.06)
        for x, yy in ((-0.95, -0.72), (0.98, -0.3), (0.2, 1.05), (-1.0, 0.7)):
            rock((x, yy, 0.08), 0.15)
        blk((2.36, 2.2, 0.13), (0, y, 1.1), "Beam", skip="", vary=0.05)
        w, d, z0, h = 2.2, 2.06, 1.16, 0.74
        blk((w, d, h), (0, y, z0 + h / 2), 1.0, "Wall")
        top = roof(w, d, 1.02, (0, y, z0 + h), ridge="y", over=0.2, ends=0.17, courses=4, sag=0.06, wall=0.96, tilt=0.03)
        fy = y - d / 2
        for x in (-0.8, 0, 0.8):
            blk((0.1, 0.2, 0.1), (x, fy + 0.04, 1.0), "BeamDark", skip="k")
        with at((0, fy, z0)):
            timber(w, h, braces=((-1.02, 0.08, -0.5, 0.66), (1.02, 0.08, 0.5, 0.66)), posts=(-0.42, 0.42))
            with at((0, 0, 0.4)):
                win(0.4, 0.38, "Beam", flowers="Wood")
            # the gable: a collar, a king post and a little window
            beam(-0.62, h + 0.42, 0.62, h + 0.42, 0.07)
            beam(0, h + 0.45, 0, h + 0.9, 0.07, ends=True)
            beam(-0.62, h + 0.02, -0.25, h + 0.4, 0.06)
            beam(0.62, h + 0.02, 0.25, h + 0.4, 0.06)
            with at((0, 0, h + 0.2)):
                win(0.2, 0.2, "Beam", sill=False, cross=False)
        for sx, rz in ((1, 90), (-1, 270)):
            with at((sx * w / 2, y, z0), rz=rz):
                timber(d, h, posts=(0,), braces=((-0.95 * sx, 0.08, -0.4 * sx, 0.66),), bottom=False)
                with at((0.5 * sx, 0, 0.4)):
                    win(0.28, 0.32, "Beam", sill=False)
        with at((0, y + d / 2, z0), rz=180):
            timber(w, h, posts=(0,), bottom=False)
        gy = y + 0.1 - 0.9
        with at((0, gy, 0)):
            patch(0.26, 0.12, "StoneDark", x=-0.78, z=0.2)
            patch(0.2, 0.1, "StoneLight", x=0.8, z=0.75)
            patch(0.22, 0.11, "StoneDark", x=-0.1, z=0.85)
        with at((0.98, y + 0.1, 0), rz=90):
            patch(0.26, 0.12, "StoneDark", x=-0.5, z=0.3)
            patch(0.22, 0.1, "StoneLight", x=0.55, z=0.25)
            patch(0.2, 0.1, "StoneDark", x=-0.3, z=0.85)
        with at((0.36, gy, 0)):
            door_(0.38, 0.64, "Wood", "BeamDark", arch=True, d=0.05)
        with at((-0.5, gy, 0.58)):
            win(0.3, 0.3, "BeamDark", shut="RoofGreenDark")
        with at((0.98, y + 0.3, 0.6), rz=90):
            win(0.28, 0.3, "BeamDark", sill=False)
        stack(1.0, (0.64, y + 0.52, top(0.64) - 0.25), w=0.24, c="Stone", lean_=(3, 4), pots=1)
        with at((-0.7, y - 0.2, top(0.7) - 0.02), ry=-45):
            moss((0, 0, 0), 0.2, s=(1.1, 1.6, 0.4))
        barrel((-0.2, gy - 0.2, 0), 0.14, 0.33)
        bush((-1.0, gy - 0.12, 0.1), 0.17)
        tuft(0.06, (-1.0, gy - 0.2, 0.2), "Pink")
        bench((0.98, gy + 0.4, 0), rz=90, w=0.46)


def dormer_house():
    with asset("House", 2, 2, fit=FIT, tints={"Wall": "PlasterWarm", "Roof": "RoofOrange"}, lean=0.045):
        y, w, d = 0.15, 2.4, 1.7
        footing(2.58, 1.88, 0.28, (-0.02, y), rocks=((-1.22, -0.6),))
        blk((w, d, 1.0), (0, y, 0.76), 1.0, "Wall")
        top = roof(w, d, 1.2, (0, y, 1.25), ridge="x", over=0.2, ends=0.15, courses=4, sag=0.08, wall=0.96, tilt=-0.03)
        fy = y - d / 2
        # the tall gable over the door
        dw, dy0 = 0.9, fy - 0.2
        blk((dw, 0.95, 1.6), (0, dy0 + 0.475, 1.02), 1.0, "Wall", skip="bk")
        roof(dw, 0.8, 0.58, (0, dy0 + 0.4, 1.82), ridge="y", over=0.12, ends=0.1, thick=0.06, courses=3, sag=0.02, c=0.84, wall=0.96, back=False)
        with at((0, dy0, 0.22)):
            door_(0.36, 0.62, "Wood", "BeamDark", arch=True, d=0.05)
            blk((0.74, 0.3, 0.07), (0, -0.2, -0.13), "StoneDark", vary=0.05)
            timber(dw, 1.6, rails=(0.84,), bottom=False)
            beam(-0.4, 0.9, -0.16, 1.5, 0.06)
            beam(0.4, 0.9, 0.16, 1.5, 0.06)
            with at((0, 0, 1.22)):
                win(0.24, 0.3, "Beam", flowers="Wood")
            with at((0, 0, 1.86)):
                roundwin(0.085, "Beam", cross=False, n=6)
        with at((0, fy, 0.28)):
            for sx in (-1, 1):
                beam(sx * 1.19, 0, sx * 1.19, 0.97, 0.08, ends=True)
                beam(sx * 0.48, 0.03, sx * 1.2, 0.03, 0.07)
                beam(sx * 0.48, 0.93, sx * 1.2, 0.93, 0.07)
                beam(sx * 1.16, 0.06, sx * 0.95, 0.9, 0.06)
                with at((sx * 0.8, 0, 0.5)):
                    win(0.3, 0.34, "Beam", shut="RoofTealDark" if sx > 0 else None, sill=True)
        for sx, rz in ((-1, 270),):
            with at((sx * w / 2, y, 0.28), rz=rz):
                timber(d, 0.97, posts=(0,), braces=((0.8, 0.06, 0.1, 0.9),), bottom=False)
                beam(-0.36, 1.45, 0.36, 1.45, 0.07)
                beam(0, 1.0, 0, 1.9, 0.07, ends=True)
                with at((-0.4, 0, 0.5)):
                    win(0.26, 0.3, "Beam", sill=False)
        with at((0, y + d / 2, 0.28), rz=180):
            timber(w, 0.97, posts=(-0.4, 0.4), bottom=False)
            with at((0.8, 0, 0.5)):
                win(0.28, 0.3, "Beam", sill=False)
        # the chimney stands outside the end wall
        blk((0.38, 0.62, 1.3), (w / 2 + 0.04, y + 0.15, 0.65), "Stone", taper=0.8, vary=0.09)
        stack(1.7, (w / 2 + 0.03, y + 0.15, 1.1), w=0.3, c="Stone", lean_=(1.5, -3), pots=2, taper=0.84)
        rock((w / 2 + 0.14, y - 0.12, 0.3), 0.1, "StoneDark")
        with at((-0.82, y - 0.45, top(0.45, -0.82) - 0.02), rx=48):
            moss((0, 0, 0), 0.22, s=(1.6, 1.1, 0.4))
        with at((0.75, y + 0.5, top(0.5, 0.75) - 0.02), rx=-48):
            moss((0, 0, 0), 0.18, s=(1.5, 1.1, 0.4), c="MossDark")
        bench((-0.84, fy - 0.2, 0), w=0.5)
        barrel((0.78, fy - 0.22, 0), 0.13, 0.3)
        bush((1.12, fy - 0.12, 0.1), 0.16)
        tuft(0.06, (1.08, fy - 0.22, 0.2), "Yellow")
        woodpile((-1.02, y + 0.92, 0), rz=90, rows=(2, 1), ln=0.34)


def leanto_house():
    with asset("House", 2, 3, fit=FIT, tints={"Wall": "PlasterRose", "Roof": "RoofBlue"}, lean=0.05):
        x, y = -0.42, 0.1
        footing(1.78, 1.98, 0.22, (x, y), rocks=((-1.22, -0.7), (-1.2, 0.8)))
        blk((1.6, 1.8, 0.84), (x, y, 0.62), 1.0, "Wall")
        blk((1.82, 2.0, 0.12), (x, y, 1.08), "Beam", skip="", vary=0.05)
        w, d, z0, h = 1.72, 1.9, 1.14, 0.74
        blk((w, d, h), (x, y, z0 + h / 2), 1.0, "Wall")
        top = roof(w, d, 1.05, (x, y, z0 + h), ridge="y", over=0.18, ends=0.16, courses=4, sag=0.06, wall=0.96, tilt=-0.03)
        fy = y - d / 2
        with at((x, fy, z0)):
            timber(w, h, braces=((-0.78, 0.08, -0.4, 0.66), (0.78, 0.08, 0.4, 0.66)))
            with at((0, 0, 0.4)):
                win(0.34, 0.36, "Beam", flowers="Wood")
            beam(-0.5, h + 0.4, 0.5, h + 0.4, 0.07)
            beam(-0.3, h + 0.03, 0, h + 0.4, 0.06)
            beam(0.3, h + 0.03, 0, h + 0.4, 0.06)
            with at((0, 0, h + 0.62)):
                roundwin(0.085, "Beam", cross=False, n=6)
        with at((x - w / 2, y, z0), rz=270):
            timber(d, h, posts=(0,), braces=((0.88, 0.08, 0.4, 0.66), (-0.88, 0.08, -0.4, 0.66)), bottom=False)
            with at((0.45, 0, 0.4)):
                win(0.26, 0.3, "Beam", sill=False)
        with at((x + w / 2, y, z0), rz=90):
            timber(d, h, posts=(0,), bottom=False)
        with at((x, y + d / 2, z0), rz=180):
            timber(w, h, posts=(0,), bottom=False)
        with at((x, y - 0.9, 0.22)):
            door_(0.36, 0.6, "Wood", "BeamDark", d=0.05)
            for sx in (-1, 1):
                beam(sx * 0.76, 0, sx * 0.76, 0.8, 0.08, ends=True)
            with at((-0.5, 0, 0.42)):
                win(0.22, 0.26, "BeamDark", sill=False)
        with at((x - 0.8, y + 0.2, 0.62), rz=270):
            win(0.28, 0.3, "BeamDark", shut="RoofRedDark")
        # the shed of planks under its own slope of roof, open to the front, full of firewood
        sx0 = x + 0.8
        blk((0.92, 1.5, 0.78), (sx0 + 0.45, y + 0.15, 0.39), "Wood", skip="bfl", vary=0.07)
        for px in (sx0 + 0.87,):
            blk((0.09, 0.09, 0.8), (px, y - 0.6, 0.4), "Beam")
        with at((sx0 + 0.5, y + 0.1, 1.02), ry=24):
            blk((1.16, 1.8, 0.09), (0, 0, 0), 0.8, "Roof", skip="", vary=0.05)
            blk((0.3, 1.84, 0.05), (0.45, 0, 0.06), 0.72, "Roof", skip="b")
        woodpile((sx0 + 0.45, y - 0.58, 0), rows=(4, 3, 2), r=0.085, ln=0.5)
        with at((sx0 + 0.92, y + 0.3, 0.42), rz=90):
            pane(0.3, 0.26, -0.004, "BeamDark")
        stack(0.95, (x + 0.42, y + 0.6, top(0.42) - 0.25), w=0.24, c="Brick", lean_=(-3, 3))
        with at((x - 0.6, y + 0.1, top(0.6) - 0.02), ry=-45):
            moss((0, 0, 0), 0.2, s=(1.1, 1.6, 0.4))
        barrel((x - 0.55, y - 1.12, 0), 0.14, 0.33)
        bush((x + 0.6, y - 1.1, 0.1), 0.15)
        tuft(0.06, (x + 0.62, y - 1.2, 0.18), "Red")


# ---- 3: the Guildfolk's houses of brick and stone ---------------------------------------------------------------------------


def stepped_gable(w, z, c="Brick", capc="StoneLight", steps=3, sh=0.31, t=0.3):
    """A crow-stepped gable: bottom middle of its front at the origin of the `at`, on a wall w wide, from height z up."""
    for i in range(steps):
        ww = w * (1 - i * 0.3) + 0.06
        blk((ww, t, sh), (0, t / 2, z + sh * (i + 0.5)), c, vary=0.05)
        blk((ww + 0.07, t + 0.07, 0.055), (0, t / 2, z + sh * (i + 1) + 0.01), capc, skip="" if i == steps - 1 else "b")


def stepped_house():
    with asset("House", 3, 1, fit=FIT, tints={"Wall": "Plaster", "Roof": "RoofTeal"}, lean=0.035):
        y, w, d = 0.14, 2.1, 2.0
        footing(2.36, 2.26, 0.26, (0, y), rocks=((-1.15, -0.95),))
        blk((w, d, 1.74), (0, y, 1.11), "Brick", vary=0.05)
        blk((w + 0.1, d + 0.1, 0.1), (0, y, 1.13), "StoneLight", skip="")
        top = roof(w, d - 0.5, 0.92, (0, y, 1.98), ridge="y", over=0.14, ends=0.0, courses=4, sag=0.04)
        fy = y - d / 2
        with at((0, fy, 0)):
            stepped_gable(w, 1.98)
            patch(0.3, 0.09, x=0.75, z=0.5)
            patch(0.24, 0.09, x=-0.9, z=1.3, c="#d98a66")
            patch(0.3, 0.09, x=0.1, z=0.95)
            with at((0, 0, 2.36)):
                roundwin(0.14, "StoneLight")
            for x in (-0.58, 0.58):
                with at((x, 0, 1.56)):
                    win(0.3, 0.42, "StoneLight", arch=True)
            with at((0, 0, 1.56)):
                win(0.26, 0.4, "StoneLight", arch=True, sill=False)
            with at((-0.58, 0, 0.72)):
                win(0.34, 0.36, "StoneLight", flowers="Wood")
            with at((0.42, 0, 0.14)):
                door_(0.4, 0.66, "BeamDark", "StoneLight", arch=True, d=0.06)
                blk((0.8, 0.36, 0.14), (0, -0.2, -0.07), "Stone", vary=0.05, skip="")
        with at((0, y + d / 2, 0), rz=180):
            stepped_gable(w, 1.98)
            for x in (-0.5, 0.5):
                with at((x, 0, 1.56)):
                    win(0.28, 0.4, "StoneLight", sill=False)
        for sx, rz in ((1, 90), (-1, 270)):
            for x in (-0.45, 0.45):
                with at((sx * w / 2, y + x, 1.56), rz=rz):
                    win(0.26, 0.4, "StoneLight", sill=False)
            with at((sx * w / 2, y + 0.3 * sx, 0.72), rz=rz):
                win(0.28, 0.34, "StoneLight", sill=False)
        # the guild's sign swings on its iron
        sx, sy, sz = w / 2 + 0.02, fy + 0.25, 1.62
        blk((0.36, 0.04, 0.04), (sx + 0.16, sy, sz), "IronDark", skip="")
        beam_c = (sx + 0.2, sy, sz - 0.2)
        with at(beam_c):
            lathe([(0.15, -0.02), (0.15, 0.02)], 8, (0, 0, 0), "Gold", "Sign", rx=90)
            blk((0.02, 0.02, 0.1), (0, 0, 0.16), "IronDark", "Sign", skip="")
        sway("Sign", (1, 0, 0), 7, (sx + 0.2, sy, sz))
        stack(1.0, (-0.66, y + 0.42, top(0.66) - 0.2), w=0.26, c="BrickDark", lean_=(2, -3), pots=2)
        # ivy up the corner, moss, a barrel and a bench
        blob(0.3, (-w / 2 - 0.02, fy + 0.12, 0.75), "LeafDark", s=(0.5, 0.7, 2.2), detail=0, bumps=0.3, vary=0.12)
        blob(0.2, (-w / 2 - 0.03, fy + 0.5, 0.45), "Leaf", s=(0.45, 1.2, 1.4), detail=0, bumps=0.3, vary=0.12)
        with at((0.62, y + 0.1, top(0.62) - 0.02), ry=40):
            moss((0, 0, 0), 0.18, s=(1.1, 1.6, 0.4))
        barrel((-0.2, fy - 0.2, 0), 0.14, 0.34)
        bush((1.2, fy + 0.1, 0.1), 0.15)


def turret_house():
    with asset("House", 3, 2, fit=FIT, tints={"Wall": "PlasterWarm", "Roof": "RoofPlum"}, lean=0.035):
        x, y, w, d = 0.27, 0.25, 1.8, 1.9
        footing(2.0, 2.1, 0.26, (x, y), rocks=((1.3, -0.5), (0.3, 1.25)))
        blk((w, d, 1.66), (x, y, 1.07), "Brick", vary=0.05)
        blk((w + 0.1, d + 0.1, 0.1), (x, y, 1.12), "StoneLight", skip="")
        top = roof(w, d, 1.08, (x, y, 1.9), ridge="x", over=0.18, ends=0.1, courses=3, sag=0.05, wall="Brick", wallpiece="Trim", tilt=0.02)
        fy = y - d / 2
        # stone copings on the gable ends
        for sx in (-1, 1):
            blk((0.14, d + 0.3, 0.07), (x + sx * (w / 2 + 0.12), y, 1.9), "StoneLight", skip="")
        # the round turret on the corner with its pointed hat
        tx, ty, tr = -0.7, -0.58, 0.5
        turned([(tr + 0.05, 0), (tr + 0.04, 0.26), (tr, 0.27), (tr * 0.97, 2.2)], 8, (tx, ty, 0), "BrickDark", vary=0.06, turn=22.5, lid=False)
        turned([(tr + 0.02, 2.12), (tr + 0.1, 2.2), (tr + 0.1, 2.3)], 8, (tx, ty, 0), "StoneLight", turn=22.5)
        spire(tr + 0.03, 0.92, (tx, ty, 2.3), n=8, courses=3, flare=0.12, c=0.82, turn=22.5)
        finial((tx, ty, 3.18), 0.22)
        ay = ty - tr * 0.924
        for z, hh in ((1.62, 0.44), (0.78, 0.4)):
            with at((tx, ay + 0.01, z)):
                win(0.24, hh, "StoneLight", arch=True, sill=False)
        with at((tx, ty, 1.62), rz=-45):
            with at((0, -tr * 0.924 + 0.01, 0)):
                win(0.2, 0.4, "StoneLight", sill=False, cross=False)
        with at((0, fy, 0)):
            for xx in (0.3, 0.86):
                with at((xx, 0, 1.5)):
                    win(0.28, 0.42, "StoneLight", arch=True, flowers="Wood" if xx > 0.5 else None)
            with at((0.86, 0, 0.72)):
                win(0.3, 0.34, "StoneLight")
            with at((0.3, 0, 0.14)):
                door_(0.38, 0.64, "BeamDark", "StoneLight", arch=True, d=0.06)
                blk((0.78, 0.34, 0.14), (0, -0.19, -0.07), "Stone", vary=0.05, skip="")
        # a dormer on the front slope
        with at((x + 0.2, fy + 0.2, top(d / 2 - 0.2) - 0.12)):
            dormer(0.44, 0.42, 0.55, c="StoneLight")
        with at((x + w / 2, y, 0), rz=90):
            for xx in (-0.45, 0.45):
                with at((xx, 0, 1.5)):
                    win(0.26, 0.4, "StoneLight", sill=False)
            with at((0, 0, 2.3)):
                roundwin(0.13, "StoneLight")
            patch(0.3, 0.1, x=0.4, z=0.6)
        with at((x - w / 2, y, 0), rz=270):
            with at((0, 0, 2.3)):
                roundwin(0.13, "StoneLight")
            with at((-0.45, 0, 1.5)):
                win(0.26, 0.4, "StoneLight", sill=False)
        with at((x, y + d / 2, 0), rz=180):
            with at((0.4, 0, 1.5)):
                win(0.26, 0.4, "StoneLight", sill=False)
            patch(0.34, 0.1, x=-0.4, z=0.7)
            patch(0.26, 0.1, x=-0.1, z=1.6)
        stack(1.0, (x + 0.42, y + 0.4, top(0.4) - 0.25), w=0.26, c="BrickDark", lean_=(-3, 2), pots=1)
        blob(0.3, (x + w / 2 + 0.02, y - 0.5, 0.85), "LeafDark", s=(0.45, 1.3, 2.3), detail=0, bumps=0.3, vary=0.12)
        blob(0.2, (x + w / 2 + 0.03, y - 0.05, 0.5), "Leaf", s=(0.45, 1.2, 1.6), detail=0, bumps=0.3, vary=0.12)
        with at((x - 0.45, y + 0.5, top(0.5) - 0.02), rx=-42):
            moss((0, 0, 0), 0.18, s=(1.6, 1.1, 0.4))
        barrel((0.95, fy - 0.2, 0), 0.14, 0.34)


def twin_house():
    with asset("House", 3, 3, fit=FIT, tints={"Wall": "PlasterWarm", "Roof": "RoofGreen"}, lean=0.04):
        ax, bx, y = -0.62, 0.64, 0.16
        footing(2.66, 2.16, 0.24, (0.01, y), rocks=((-1.28, -0.5), (1.28, 0.7)))
        # the tall one of brick with the hoist in its gable
        aw, ad = 1.36, 2.0
        blk((aw, ad, 1.94), (ax, y, 1.2), "Brick", vary=0.05)
        blk((aw + 0.1, 0.12, 0.1), (ax, y - ad / 2, 1.2), "StoneLight", skip="k")
        ta = roof(aw, ad, 0.92, (ax, y, 2.16), ridge="y", over=0.13, ends=0.14, courses=3, sag=0.04, wall="Brick", wallpiece="Trim")
        fa = y - ad / 2
        with at((ax, fa, 0)):
            with at((0, 0, 0.14)):
                door_(0.4, 0.66, "BeamDark", "StoneLight", arch=True, d=0.06)
                blk((0.76, 0.3, 0.12), (0, -0.17, -0.06), "Stone", vary=0.05, skip="")
            for xx in (-0.3, 0.3):
                with at((xx, 0, 1.64)):
                    win(0.26, 0.44, "StoneLight", arch=True)
            with at((0, 0, 2.3)):
                door_(0.24, 0.3, "Wood", "StoneLight", d=0.04, step=None, knob=None)
            pane(0.5, 0.12, -0.004, "StoneLight", z=1.02)
            patch(0.26, 0.09, x=-0.45, z=0.6)
            patch(0.22, 0.09, x=0.42, z=2.2, c="#d98a66")
        # the hoist: a beam, a rope and a crate that swings
        hz = 2.84
        blk((0.08, 0.5, 0.08), (ax, fa - 0.2, hz), "Beam", skip="")
        blk((0.016, 0.016, 0.44), (ax, fa - 0.38, hz - 0.24), "BeamDark", "Hoist", skip="")
        blk((0.24, 0.24, 0.22), (ax, fa - 0.38, hz - 0.56), "WoodLight", "Hoist", skip="", vary=0.08, rz=14)
        sway("Hoist", (0, 1, 0), 5, (ax, fa - 0.38, hz - 0.03))
        with at((ax - aw / 2, y, 0), rz=270):
            for xx, z in ((-0.5, 1.64), (0.45, 1.64), (0.45, 0.72)):
                with at((xx, 0, z)):
                    win(0.26, 0.4, "StoneLight", sill=False)
        with at((ax, y + ad / 2, 0), rz=180):
            with at((0, 0, 1.64)):
                win(0.28, 0.4, "StoneLight", sill=False)
        # the lower one, plastered, its upper floor framed
        bw, bd, by = 1.22, 1.8, y + 0.04
        blk((bw, bd, 0.74), (bx, by, 0.6), 1.0, "Wall")
        blk((bw + 0.14, bd + 0.14, 0.1), (bx + 0.02, by, 1.0), "Beam", skip="l", vary=0.05)
        blk((bw + 0.08, bd + 0.1, 0.62), (bx + 0.04, by, 1.36), 1.0, "Wall", skip="bl")
        tb = roof(bw + 0.08, bd + 0.1, 0.86, (bx + 0.04, by, 1.67), ridge="y", over=0.14, ends=0.14, courses=3, sag=0.05, c=0.82, wall=0.96, tilt=0.02)
        fb = by - bd / 2 - 0.05
        with at((bx + 0.04, fb, 1.05)):
            timber(bw + 0.08, 0.62, braces=((-0.6, 0.08, -0.3, 0.55), (0.6, 0.08, 0.3, 0.55)))
            with at((0, 0, 0.33)):
                win(0.3, 0.32, "Beam", flowers="Wood")
            beam(-0.36, 0.95, 0.36, 0.95, 0.06)
            beam(0, 0.62, 0, 1.3, 0.06, ends=True)
        with at((bx, by - bd / 2, 0.24)):
            with at((0, 0, 0.36)):
                win(0.46, 0.34, "BeamDark", shut="RoofRedDark")
        with at((bx + 0.04 + (bw + 0.08) / 2, by, 1.05), rz=90):
            timber(bd + 0.1, 0.62, posts=(0,), braces=((-0.85, 0.08, -0.45, 0.55),), bottom=False)
            with at((0.45, 0, 0.33)):
                win(0.26, 0.3, "Beam", sill=False)
        with at((bx + bw / 2, by + 0.3, 0.6), rz=90):
            win(0.28, 0.3, "BeamDark", sill=False)
        with at((bx + 0.04, by + bd / 2 + 0.05, 1.05), rz=180):
            timber(bw + 0.08, 0.62, posts=(0,), bottom=False)
        stack(1.3, (bx + 0.3, by + 0.5, tb(0.3) - 0.25), w=0.26, c="BrickDark", lean_=(-2, 3), pots=1)
        with at((ax + 0.42, y + 0.3, ta(0.42) - 0.02), ry=42):
            moss((0, 0, 0), 0.17, s=(1.1, 1.6, 0.4))
        with at((bx - 0.25, by - 0.3, tb(0.29) - 0.02), ry=-42):
            moss((0, 0, 0), 0.15, s=(1.1, 1.5, 0.4), c="MossDark")
        barrel((bx + 0.42, by - bd / 2 - 0.2, 0), 0.14, 0.34)
        bush((-1.2, fa - 0.05, 0.1), 0.14)


# ---- 4: the Courtiers' townhouses ---------------------------------------------------------------------------------------------


def egg(r, h, loc, n=10, c=1.0, piece="Roof", bulge=1.06, rings=4):
    """A dome that swells a little before it closes."""
    prof = [(r * 0.96, 0)]
    for i in range(1, rings):
        t = i / rings
        prof.append((r * bulge * math.cos(math.pi / 2 * t) ** 0.8 if i > 1 else r * bulge, h * (0.16 if i == 1 else math.sin(math.pi / 2 * t) ** 1.1)))
    prof.append((0, h))
    turned(prof, n, loc, c, piece, vary=0.05, turn=18)


def terrace(w, d, c="Marble", y=0.0):
    blk((w, d, 0.2), (0, y, 0.1), c, taper=0.985, vary=0.03)


def domed_house():
    with asset("House", 4, 1, fit=FIT, tints={"Wall": "PlasterRose", "Roof": "RoofTeal"}, lean=0.02):
        y, w, d = 0.3, 2.46, 1.9
        terrace(2.8, 2.72)
        blk((w, d, 1.5), (0, y, 0.95), 1.0, "Wall")
        blk((w + 0.2, d + 0.2, 0.15), (0, y, 1.77), "Marble", skip="")
        # a low roof with a walk round it, hipped
        turned([(1.0, 1.84), (0.72, 2.24)], 4, (0, y, 0), 0.8, "Roof", turn=45, squash=(1.76, 1.36), vary=0.06)
        # the bay of marble with the door, and the dome over it
        blk((1.0, 0.62, 1.95), (0, -0.7, 1.17), "Marble", skip="bk", vary=0.02)
        blk((1.1, 0.7, 0.1), (0, -0.72, 2.18), "Marble", skip="")
        turned([(0.6, 2.2), (0.56, 2.42)], 10, (0, -0.42, 0), "Marble", turn=18)
        turned([(0.6, 2.4), (0.6, 2.46)], 10, (0, -0.42, 0), "Gold", turn=18)
        egg(0.54, 0.72, (0, -0.42, 2.44))
        finial((0, -0.42, 3.14), 0.26)
        with at((0, -1.01, 0.2)):
            door_(0.36, 0.62, 0.72, "Marble", arch=True, d=0.05, piece="Roof", step=None)
            with at((0, 0, 1.38)):
                roundwin(0.17, "Gold")
            for x in (-0.38, 0.38):
                blk((0.1, 0.06, 1.9), (x, -0.03, 0.95), "StoneLight", skip="kb")
        blk((0.8, 0.22, 0.06), (0, -1.14, 0.23), "StoneLight", vary=0.03)
        blk((1.0, 0.16, 0.1), (0, -1.4, 0.05), "StoneLight", vary=0.03)
        fy = y - d / 2
        for sx in (-1, 1):
            with at((sx * 0.88, fy, 1.02)):
                win(0.3, 0.74, "Marble", arch=True, flowers="Marble")
            with at((sx * w / 2, y, 1.02), rz=90 * sx):
                for xx in (-0.5, 0.5):
                    with at((xx, 0, 0)):
                        win(0.28, 0.7, "Marble", arch=True, sill=False)
            stack(0.62, (sx * 0.92, y + 0.42, 1.95), w=0.24, c="Marble", cap="StoneLight", lean_=(0, sx * 1.5), pots=2, potc="Copper", smokes=sx > 0)
            topiary((sx * 1.1, -1.02, 0.2), 0.2)
            turned([(0.11, 0.2), (0.15, 0.36)], 6, (sx * 0.66, -1.2, 0), "StoneLight")
            tuft(0.1, (sx * 0.66, -1.2, 0.36), "Pink" if sx > 0 else "White")
        with at((0, y + d / 2, 1.02), rz=180):
            for xx in (-0.7, 0, 0.7):
                with at((xx, 0, 0)):
                    win(0.28, 0.7, "Marble", arch=True, sill=False)
        # a dormer either side of the dome
        for sx in (-1, 1):
            with at((sx * 0.82, fy + 0.16, 1.84)):
                dormer(0.34, 0.3, 0.4, shade=0.72, c="Marble")


def vaulted_house():
    with asset("House", 4, 2, fit=FIT, tints={"Wall": "Plaster", "Roof": "RoofBlue"}, lean=0.02):
        y, w, d = 0.2, 1.7, 2.1
        terrace(2.8, 2.72, "StoneLight")
        blk((w, d, 1.74), (0, y, 1.07), 1.0, "Wall")
        blk((w + 0.16, d + 0.12, 0.1), (0, y, 1.92), "Marble", skip="")
        # the vault: a barrel of copper sheets with standing seams
        n, rx_, rz_ = 8, 0.95, 0.94
        prof = []
        for i in range(n):
            a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
            k = 1.035 if i < n / 2 else 1.0
            k2 = 1.0 if i < n / 2 else 1.035
            prof += [(rx_ * k * math.cos(a0), rz_ * k * math.sin(a0)), (rx_ * k2 * math.cos(a1), rz_ * k2 * math.sin(a1))]
        sweep(prof, [(-1.12, 0, 1), (0, -0.04, 1), (1.12, 0.0, 1)], 1.0, "Roof", axis="y", vary=0.07, loc=(0, y + 0.02, 1.96))
        fy = y - d / 2
        # the round gable with its rose window
        with at((0, fy - 1.12 + d / 2 - 0.012 + 0.02, 1.96)):
            disc(0.84, 0, 0.97, "Wall", n=12, half=True, squash=0.97)
            with at((0, 0, 0.36)):
                disc(0.3, -0.03, "Gold", n=10, rim=0.03)
                disc(0.23, -0.034, GLASS, "Glass", n=10)
                pane(0.025, 0.46, -0.038, "Gold")
                pane(0.46, 0.025, -0.038, "Gold")
        finial((0, fy - 0.08, 2.92), 0.26)
        # the wings
        for sx in (-1, 1):
            blk((0.64, 1.6, 1.14), (sx * 1.07, y + 0.1, 0.77), 0.97, "Wall", skip="b" + ("l" if sx > 0 else "r"))
            with at((sx * 1.09, y + 0.1, 1.4), ry=sx * 14):
                blk((0.76, 1.76, 0.09), (0, 0, 0), 0.8, "Roof", skip="", vary=0.05)
            blk((0.1, 1.72, 0.1), (sx * 1.42, y + 0.1, 1.33), "Marble", skip="")
            with at((sx * 1.07, y + 0.1 - 0.8, 0.84)):
                win(0.26, 0.56, "Marble", arch=True, flowers="Marble")
            with at((sx * 1.39, y + 0.1, 0.84), rz=90 * sx):
                for xx in (-0.4, 0.4):
                    with at((xx, 0, 0)):
                        win(0.24, 0.5, "Marble", arch=True, sill=False)
            # columns carry the balcony
            turned([(0.11, 0.2), (0.085, 0.3), (0.075, 1.24), (0.11, 1.32)], 6, (sx * 0.62, -1.08, 0), "Marble", lid=False)
            topiary((sx * 1.14, -1.0, 0.2), 0.19, h=2.3)
        blk((1.56, 0.5, 0.12), (0, fy - 0.22, 1.38), "Marble", skip="")
        for x in (-0.72, -0.36, 0, 0.36, 0.72):
            blk((0.05, 0.05, 0.2), (x, fy - 0.42, 1.54), "Marble", skip="bt")
        blk((1.56, 0.07, 0.05), (0, fy - 0.42, 1.66), "Marble", skip="")
        with at((0, fy, 0.2)):
            door_(0.4, 0.7, 0.72, "Marble", arch=True, d=0.05, piece="Roof", step=None)
            with at((0, 0, 1.24)):
                door_(0.34, 0.46, GLASS, "Marble", arch=True, d=0.04, piece="Glass", step=None, knob=None)
        blk((1.0, 0.3, 0.08), (0, -1.22, 0.24), "Marble", skip="", vary=0.03)
        with at((0, y + d / 2, 1.2), rz=180):
            for xx in (-0.45, 0.45):
                with at((xx, 0, 0)):
                    win(0.28, 0.7, "Marble", arch=True, sill=False)
        with at((0, y + d / 2 + 0.03, 1.96), rz=180):
            disc(0.84, 0, 0.97, "Wall", n=12, half=True, squash=0.97)
            with at((0, 0, 0.36)):
                roundwin(0.2, "Marble", n=10)
        stack(0.9, (1.06, y + 0.62, 1.2), w=0.24, c="Marble", cap="StoneLight", lean_=(0, 2), pots=2, potc="Copper")


def towered_house():
    with asset("House", 4, 3, fit=FIT, tints={"Wall": "PlasterMint", "Roof": "RoofPlum"}, lean=0.02):
        x, y, w, d = 0.38, 0.34, 1.9, 1.8
        terrace(2.8, 2.72)
        blk((w, d, 1.52), (x, y, 0.96), 1.0, "Wall")
        blk((w + 0.16, d + 0.16, 0.13), (x, y, 1.76), "Marble", skip="")
        top = roof(w, d, 1.0, (x, y + 0.08, 1.82), ridge="y", over=0.14, ends=0.1, courses=3, sag=0.04, wall=0.96, front=False)
        fy = y - d / 2
        # the grand gable: a curved front that stands above the roof, with a marble coping
        shape = [(-1.0, 0), (1.0, 0), (1.0, 0.22), (0.72, 0.5), (0.5, 0.66), (0.4, 0.92), (0.2, 1.12), (0, 1.3), (-0.2, 1.12), (-0.4, 0.92), (-0.5, 0.66), (-0.72, 0.5), (-1.0, 0.22)]
        sweep(shape, [(fy - 0.055, 0, 1), (fy + 0.16, 0, 1)], 0.98, "Wall", axis="y", loc=(x, 0, 1.82))
        sweep([(u * 1.05, z * 1.04 + 0.01) for u, z in shape[2:]], [(fy - 0.02, 0, 1), (fy + 0.2, 0, 1)], "Marble", "Trim", axis="y", loc=(x, 0, 1.8))
        finial((x, fy + 0.1, 3.14), 0.24)
        with at((x, fy - 0.055, 0)):
            with at((0, 0, 2.3)):
                roundwin(0.17, "Gold", n=10)
            with at((0.08, 0, 0.2)):
                door_(0.38, 0.64, 0.72, "Marble", arch=True, d=0.05, piece="Roof", step=None)
            with at((-0.52, 0, 0.82)):
                win(0.24, 0.5, "Marble", arch=True)
            with at((0.66, 0, 0.82)):
                win(0.24, 0.5, "Marble", arch=True)
            # the balcony with its blossoms
            with at((0.08, 0, 1.44)):
                door_(0.46, 0.4, GLASS, "Marble", arch=True, d=0.04, piece="Glass", step=None, knob=None)
        blk((1.16, 0.4, 0.1), (x + 0.08, fy - 0.2, 1.36), "Marble", skip="")
        blk((1.16, 0.06, 0.16), (x + 0.08, fy - 0.38, 1.48), "Marble", skip="b")
        for i in range(3):
            tuft(0.08, (x + 0.08 + (i - 1) * 0.36, fy - 0.38, 1.55), ("Pink", "Leaf", "White")[i])
        for sx in (-1, 1):
            turned([(0.06, 0.2), (0.05, 1.31)], 5, (x + 0.08 + sx * 0.5, fy - 0.34, 0), "Marble", lid=False)
        blk((0.9, 0.3, 0.08), (x + 0.08, -1.2, 0.24), "Marble", skip="", vary=0.03)
        # the round tower with a golden crown and an onion of copper
        tx, ty, tr = -0.84, -0.5, 0.5
        turned([(tr + 0.04, 0.2), (tr, 0.4), (tr * 0.96, 2.2)], 8, (tx, ty, 0), "Marble", vary=0.03, turn=22.5, lid=False)
        turned([(tr, 2.12), (tr + 0.08, 2.2), (tr + 0.08, 2.3)], 8, (tx, ty, 0), "Gold", turn=22.5)
        turned([(tr * 0.9, 2.3), (tr * 1.1, 2.46), (tr * 0.95, 2.68), (tr * 0.42, 2.9), (tr * 0.14, 3.04), (0, 3.2)], 8, (tx, ty, 0), 0.82, "Roof", vary=0.06, turn=22.5)
        finial((tx, ty, 3.16), 0.22)
        for a in (0, -45, 45):
            with at((tx, ty, 0), rz=a):
                with at((0, -tr * 0.924 * 0.97 + 0.012, 1.6)):
                    win(0.22, 0.46, "StoneLight", arch=a == 0, sill=False, bars="StoneShade")
                if a == 0:
                    with at((0, -tr * 0.924 + 0.012, 0.78)):
                        win(0.22, 0.4, "StoneLight", arch=True, sill=False, bars="StoneShade")
        with at((x + w / 2, y, 1.0), rz=90):
            for xx in (-0.45, 0.45):
                with at((xx, 0, 0)):
                    win(0.28, 0.7, "Marble", arch=True, sill=False)
        with at((x, y + d / 2, 0), rz=180):
            with at((0, 0, 1.0)):
                win(0.3, 0.7, "Marble", arch=True, sill=False)
            with at((0, -0.08, 2.3)):
                roundwin(0.15, "Marble", n=8)
        stack(0.9, (x + 0.48, y + 0.4, top(0.48) - 0.25), w=0.24, c="Marble", cap="StoneLight", lean_=(-1, 2), pots=1, potc="Copper")
        topiary((1.14, -1.05, 0.2), 0.2)
        bush((-1.1, 0.6, 0.28), 0.2, "Leaf", s=(1.2, 1.6, 0.9))
        tuft(0.07, (-1.1, 0.5, 0.4), "Pink")


round_hut()
tent_hut()
crooked_hut()
jetty_house()
dormer_house()
leanto_house()
stepped_house()
turret_house()
twin_house()
domed_house()
vaulted_house()
towered_house()
