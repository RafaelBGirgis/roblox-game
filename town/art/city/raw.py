"""Raw: where raw goods come from. On the decks little yards with crops, trees and sheep; in the caves holes in the
golem's own rock. Every kind is one asset at level 1 (fields, the garden and the fold have a second look).

Moving pieces: RainBarrel Drop (sway), Quarry Load (sway), FishingDock Line and Fish (sway), GrainFarm Scarecrow (sway),
OreMine Wheel (spin). Lanterns and the dock's window are Glass."""
from kit import *
import kit

group("Raw")


# ---- helpers of this module -----------------------------------------------------------------------------------------


def put(verts, faces, cols, piece="Trim", vary=0.0):
    """Takes a mesh with its own winding (counterclockwise from outside) and a colour per face."""
    m = kit._stack[-1]
    V = np.array([tuple(m @ Vector(v)) for v in verts], np.float64).reshape(-1, 3)
    if m.determinant() < 0:
        faces = [f[::-1] for f in faces]
    r = rnd()
    if not isinstance(cols, list):
        cols = [cols] * len(faces)
    out = []
    for c in cols:
        base = np.array(colour(c))
        out.append(np.clip(base * (1 + r.uniform(-vary, vary)), 0, 1) if vary else base)
    kit._cur.raw.setdefault(piece, []).append((V, [list(f) for f in faces], out, False))


def tube(path, radii, n=5, c="Wood", piece="Trim", vary=0.0, capc=None, squash=1.0):
    """A round bar along a bent line; a radius of 0 at an end makes a point. capc: the colour of the ends."""
    pts = [Vector(p) for p in path]
    if not hasattr(radii, "__len__"):
        radii = [radii] * len(pts)
    verts, rings, u = [], [], None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if u is None:
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = (ref - t * ref.dot(t)).normalized()
        else:
            u = (u - t * u.dot(t)).normalized()
        w = t.cross(u)
        if radii[i] <= 1e-6:
            rings.append([len(verts)])
            verts.append(p)
        else:
            ring = []
            for k in range(n):
                a = 2 * math.pi * k / n
                ring.append(len(verts))
                verts.append(p + (u * math.cos(a) + w * math.sin(a) * squash) * radii[i])
            rings.append(ring)
    faces, cols = [], []
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                faces.append((a[0], b[j], b[i]))
            elif len(b) == 1:
                faces.append((a[i], a[j], b[0]))
            else:
                faces.append((a[i], a[j], b[j], b[i]))
            cols.append(c)
    if len(rings[0]) > 1:
        faces.append(rings[0][::-1])
        cols.append(capc or c)
    if len(rings[-1]) > 1:
        faces.append(rings[-1])
        cols.append(capc or c)
    put(verts, faces, cols, piece, vary)


def plank(a, b, w=0.1, t=0.05, c="WoodLight", piece="Trim", vary=0.1, ends=False):
    """A board from a to b, w high and t thick; its ends are left open unless `ends`."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length / 2
    verts = [(sx * L, sy * t / 2, sz * w / 2) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    if ends:
        faces += [(0, 2, 3, 1), (4, 5, 7, 6)]
    with at((a + b) / 2, rz=math.degrees(math.atan2(d.y, d.x)), ry=-math.degrees(math.atan2(d.z, math.hypot(d.x, d.y)))):
        put(verts, faces, c, piece, vary)


def post(loc, h, w=0.11, c="Beam", tilt=5, piece="Trim"):
    q = rnd()
    box((w, w, h), (loc[0], loc[1], loc[2] + h / 2), c, piece, rx=q.uniform(-tilt, tilt), ry=q.uniform(-tilt, tilt), taper=0.8, vary=0.08)


def fence(pts, h=0.6, c="WoodLight", postc="Beam", gaps=(), rails=(0.42, 0.8)):
    """A fence that wobbles: a post on every point, two rails between neighbours."""
    q = rnd()
    for x, y in pts:
        post((x, y, 0), h * q.uniform(0.9, 1.18), c=postc, tilt=6)
    for i in range(len(pts) - 1):
        if i in gaps:
            continue
        (ax, ay), (bx, by) = pts[i], pts[i + 1]
        for f in rails:
            plank((ax, ay, h * f + q.uniform(-0.04, 0.04)), (bx, by, h * f + q.uniform(-0.04, 0.04)), 0.08, 0.04, c)


def ground(w, d, c, h=0.07, n=14, wob=0.06, loc=(0, 0), power=4.0, z0=0.0, vary=0.0):
    """A patch of ground with a hand-drawn outline."""
    q = rnd()
    pts = []
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        ca, sa = math.cos(a), math.sin(a)
        k = (abs(ca) ** power + abs(sa) ** power) ** (-1 / power) * (1 - q.uniform(0, wob))
        pts.append((loc[0] + ca * k * w / 2, loc[1] + sa * k * d / 2))
    plate(pts, z0, z0 + h, c, vary=vary)


def slab_roof(w, d, zf, zb, loc, c="Thatch", t=0.09, sag=0.07, over=0.1, vary=0.1):
    """A lean-to roof over a floor w by d at `loc`: zf high at the front, zb at the back, hanging in the middle."""
    y0, y1 = -d / 2 - over, d / 2 + over
    prof = [(y0, zf - 0.03), (y1, zb), (y1, zb + t), ((y0 + y1) / 2, (zf + zb) / 2 + t + 0.05), (y0, zf + t)]
    sweep(prof, [(-w / 2 - over, sag * 0.5, 1), (-w * 0.1, -sag, 1), (w / 2 + over, sag * 0.6, 1)], c, axis="x", vary=vary, loc=loc)


def log(a, b, r=0.16, c="Bark", n=6):
    tube([a, b], r, n, c, capc="WoodLight", vary=0.08)


def barrel(loc, r=0.3, h=0.7, c="Wood", hoop="Iron", n=8, water=False):
    lathe([(r * 0.84, 0), (r, h * 0.35), (r, h * 0.65), (r * 0.86, h), (r * 0.72, h), (r * 0.72, h * 0.9)], n, loc, c, vary=0.08)
    if hoop:
        lathe([(r * 1.03, h * 0.28), (r * 1.03, h * 0.36)], n, loc, hoop)
        lathe([(r * 1.03, h * 0.64), (r * 1.03, h * 0.72)], n, loc, hoop)
    if water:
        cyl(r * 0.74, 0.02, (loc[0], loc[1], loc[2] + h * 0.86), "Water", n=n)


def bucket(loc, r=0.24, h=0.4, c="WoodLight", fill="Water", n=7):
    lathe([(r * 0.78, 0), (r, h), (r * 0.82, h), (r * 0.8, h * 0.75)], n, loc, c, vary=0.08)
    if fill:
        cyl(r * 0.82, 0.03, (loc[0], loc[1], loc[2] + h * 0.76), fill, n=n)


def basket(loc, r=0.36, h=0.4, c="Straw", fill=None, n=7):
    lathe([(r * 0.7, 0), (r, h * 0.8), (r * 0.96, h), (r * 0.82, h), (r * 0.8, h * 0.6)], n, loc, c, vary=0.1)
    if fill:
        blob(r * 0.8, (loc[0], loc[1], loc[2] + h * 0.85), fill, s=(1, 1, 0.55), detail=0, bumps=0.25, vary=0.12)


def sack(loc, r=0.24, c="Sand", rz=0):
    with at(loc, rz=rz):
        blob(r, (0, 0, r * 0.95), c, s=(1, 0.8, 1.15), detail=0, bumps=0.15, vary=0.08)
        box((r * 0.5, r * 0.4, r * 0.3), (0, 0, r * 2.1), c, taper=1.5)


def rock(r, loc, c="Stone", s=(1, 1, 1), detail=0, bumps=0.22):
    blob(r, loc, c, s=s, detail=detail, bumps=bumps, vary=0.1)


def moss(loc, r=0.3, c="Moss", s=(1.3, 1, 0.4)):
    blob(r, loc, c, s=s, detail=0, bumps=0.25, vary=0.1)


def wheel(r, loc, c="Wood", t=0.08, n=8, hub="IronDark"):
    """A cart wheel standing in the XZ plane, its middle at `loc`."""
    lathe([(r * 0.2, -t * 0.8), (r, -t / 2), (r, t / 2), (r * 0.2, t * 0.8)], n, loc, c, rx=90, vary=0.06)
    if hub:
        lathe([(r * 0.22, -t), (r * 0.22, t)], 5, loc, hub, rx=90)


def minecart(loc, rz, body="Wood", load="Coal", load2=None):
    with at(loc, rz=rz):
        box((0.95, 0.6, 0.42), (0, 0, 0.44), body, taper=1.22, vary=0.08)
        box((1.2, 0.66, 0.06), (0, 0, 0.64), "IronDark")
        blob(0.3, (-0.18, 0, 0.68), load, s=(1.1, 0.8, 0.7), detail=0, bumps=0.3, vary=0.15)
        blob(0.26, (0.22, 0.03, 0.7), load2 or load, s=(1.1, 0.9, 0.7), detail=0, bumps=0.3, vary=0.15)
        for x in (-0.3, 0.3):
            for y in (-0.31, 0.31):
                wheel(0.17, (x, y, 0.17), "IronDark", t=0.06, n=7, hub=None)


def barrow(loc, rz, load=None, c="Wood"):
    """A wheelbarrow, its wheel to +X."""
    with at(loc, rz=rz):
        box((0.6, 0.46, 0.26), (0, 0, 0.36), c, taper=1.3, vary=0.08, ry=-8)
        wheel(0.16, (0.42, 0, 0.16), "WoodLight", n=7, hub=None)
        for y in (-0.2, 0.2):
            plank((0.42, y * 0.5, 0.17), (-0.72, y * 1.2, 0.42), 0.05, 0.05, "Beam")
            box((0.05, 0.05, 0.26), (-0.28, y, 0.13), "Beam")
        if load:
            blob(0.27, (0, 0, 0.5), load, s=(1.1, 0.85, 0.6), detail=0, bumps=0.25, vary=0.12)


def tool(a, b, head, headc="Iron", r=0.035, c="WoodLight"):
    """A handle from a (on the ground) to b, with a head at b: "pick", "spade", "axe", "fork"."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rz = math.degrees(math.atan2(d.y, d.x))
    pitch = -math.degrees(math.atan2(d.z, math.hypot(d.x, d.y)))
    plank(a, b, r * 2, r * 2, c)
    with at(b, rz=rz, ry=pitch):
        if head == "pick":
            box((0.08, 0.09, 0.8), (0, 0, 0), headc, taper=0.4)
            box((0.08, 0.09, 0.4), (0, 0, -0.2), headc, taper=2.2)
        elif head == "spade":
            box((0.34, 0.05, 0.26), (0.12, 0, 0), headc, taper=0.9)
        elif head == "axe":
            box((0.2, 0.06, 0.34), (-0.04, 0, -0.1), headc)
        elif head == "fork":
            for k in (-1, 0, 1):
                box((0.3, 0.03, 0.03), (0.15, 0, k * 0.08), headc)
            box((0.04, 0.04, 0.22), (0, 0, 0), headc)


def lantern(loc, s=1.0, string=0.2):
    with at(loc, s=s):
        box((0.2, 0.2, 0.24), (0, 0, 0), "#ffd98a", "Glass", taper=0.85)
        box((0.26, 0.26, 0.05), (0, 0, 0.14), "IronDark", taper=0.6)
        box((0.2, 0.2, 0.04), (0, 0, -0.13), "IronDark")
        if string:
            box((0.03, 0.03, string), (0, 0, 0.16 + string / 2), "BeamDark")


def leaf(L, W, c="LeafLight", under="Leaf", droop=0.5, cup=0.3, n=5, rise=0.2):
    """A big cupped leaf from the origin along +X; water runs down its middle to the tip."""
    rows, verts = [], [(0, 0, 0)]
    for i in range(1, n):
        t = i / n
        x, z = L * t, rise * L * math.sin(t * math.pi * 0.7) - droop * t * t
        w = W / 2 * math.sin(math.pi * t) ** 0.6
        rows.append((len(verts), len(verts) + 1, len(verts) + 2))
        verts += [(x, w, z + cup * w), (x, 0, z), (x, -w, z + cup * w)]
    tip = len(verts)
    verts.append((L, 0, rise * L * math.sin(math.pi * 0.7) - droop))
    f = [(0, rows[0][1], rows[0][0]), (0, rows[0][2], rows[0][1])]
    for a, b in zip(rows, rows[1:]):
        f += [(a[0], a[1], b[1], b[0]), (a[1], a[2], b[2], b[1])]
    f += [(rows[-1][0], rows[-1][1], tip), (rows[-1][1], rows[-1][2], tip)]
    put(verts, f, c, vary=0.07)
    put([(x, y, z - 0.02) for x, y, z in verts], [g[::-1] for g in f], under)


def crop_row(x, y0, y1, w=0.26, h=0.55, segs=5, top="Straw", side="LeafLight", wob=0.06):
    """A row of crops along Y: green below, the colour of the crop on top."""
    q = rnd()
    verts, faces, cols = [], [], []
    for i in range(segs + 1):
        y = y0 + (y1 - y0) * i / segs
        dx, hh, ww = q.uniform(-wob, wob), h * q.uniform(0.82, 1.15), w * q.uniform(0.9, 1.12)
        verts += [(x + dx - ww, y, 0.05), (x + dx - ww * 1.15, y, hh * 0.55), (x + dx + q.uniform(-0.07, 0.07), y, hh), (x + dx + ww * 1.15, y, hh * 0.55), (x + dx + ww, y, 0.05)]
    for i in range(segs):
        a, b = i * 5, i * 5 + 5
        for k in range(4):
            faces.append((a + k, a + k + 1, b + k + 1, b + k))
            cols.append(side if k in (0, 3) else top)
    faces += [(4, 3, 2, 1, 0), tuple(segs * 5 + k for k in range(5))]
    cols += [top, top]
    put(verts, faces, cols, vary=0.1)


def rim(r0, r1, t, n=10, c="Wood", piece="Trim"):
    """The rim of a wheel in the XZ plane round the origin, from radius r0 to r1, t thick."""
    verts, faces = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        ca, sa = math.cos(a), math.sin(a)
        verts += [(r1 * ca, -t / 2, r1 * sa), (r1 * ca, t / 2, r1 * sa), (r0 * ca, t / 2, r0 * sa), (r0 * ca, -t / 2, r0 * sa)]
    for i in range(n):
        a, b = i * 4, ((i + 1) % n) * 4
        for k in range(4):
            f = [a + k, b + k, b + (k + 1) % 4, a + (k + 1) % 4]
            p = [Vector(verts[j]) for j in f]
            nrm = (p[1] - p[0]).cross(p[2] - p[0])
            mid = sum(p, Vector()) / 4
            core = Vector((mid.x, 0, mid.z)).normalized() * (r0 + r1) / 2
            faces.append(f if nrm.dot(mid - core) > 0 else f[::-1])
    put(verts, faces, c, piece, vary=0.06)


def sheep(loc, rz=0, s=1.0, lying=False, c="Wool"):
    """A lump of wool with a dark head, looking to -Y."""
    with at(loc, rz=rz, s=s):
        z = 0.3 if lying else 0.46
        blob(0.34, (0, 0.04, z), c, s=(0.95, 1.25, 0.85), detail=1, bumps=0.2, vary=0.05)
        box((0.2, 0.26, 0.2), (0, -0.5, z + 0.1), "#4a4038", taper=0.75, rx=-25)
        box((0.3, 0.06, 0.06), (0, -0.42, z + 0.2), "#4a4038")
        if not lying:
            for y in (-0.2, 0.24):
                box((0.3, 0.08, 0.26), (0, y, 0.13), "#4a4038", taper=0.8)


def mushroom(x, y, h, R, c, spots=0, z0=0.15, bend=0.12, n=9):
    """A giant mushroom: a bent stem, gills and a cap."""
    q = rnd()
    b = bend * q.choice((-1, 1))
    tube([(x - b, y, z0), (x + b * 0.6, y + 0.03, h * 0.45), (x, y, h - R * 0.28)], [R * 0.2, R * 0.14, R * 0.13], 6, "MushroomStem", vary=0.05)
    zc = h - R * 0.62
    lathe([(R * 0.2, -0.12 * R), (R * 0.93, 0.0)], n, (x, y, zc), "Sand", vary=0.06, squash=(1, 0.93))
    k = R * 0.66
    lathe([(R * 0.93, 0.0), (R, 0.07 * R), (R * 0.9, 0.42 * k), (R * 0.6, 0.78 * k), (R * 0.26, 0.96 * k), (0, k)], n, (x, y, zc), c, vary=0.07, squash=(1, 0.93))
    for i in range(spots):
        a = q.uniform(0, 6.28)
        rr = R * q.uniform(0.3, 0.75)
        zz = zc + k * math.cos(rr / R * math.pi / 2) ** 0.8
        blob(R * q.uniform(0.09, 0.15), (x + rr * math.cos(a), y + rr * math.sin(a) * 0.93, zz), "White", s=(1, 1, 0.45), detail=0, bumps=0.1)


def glowshroom(loc, h=0.4, c="GlowTeal"):
    cyl(0.05, h, loc, "MushroomStem", n=4)
    dome(h * 0.42, h * 0.36, (loc[0], loc[1], loc[2] + h * 0.85), n=6, rings=2, c=c, piece="Trim")


def young_tree(loc, h, r, leaf_="Leaf", big=True, bend=0.12):
    """A tree of the nursery: a crooked trunk and a crown of lumps."""
    q = rnd()
    x, y, _ = loc
    bx, by = q.uniform(-bend, bend), q.uniform(-bend, bend)
    tube([(x, y, 0), (x + bx, y + by, h * 0.3), (x + bx * 0.4, y, h * 0.62)], [r * 0.2, r * 0.13, r * 0.09], 5, "Bark", vary=0.06)
    other = {"Leaf": "LeafLight", "LeafLight": "Leaf"}[leaf_]
    blob(r * 0.92, (x + bx * 0.4, y, h * 0.7), leaf_, s=(1, 1, 0.85), detail=1 if big else 0, bumps=0.3, vary=0.1)
    blob(r * 0.62, (x + r * 0.6, y - 0.25 * r, h * 0.58), "LeafDark" if big else leaf_, s=(1, 1, 0.8), detail=0, bumps=0.25, vary=0.1)
    blob(r * 0.6, (x - r * 0.55, y + q.uniform(-0.3, 0.1) * r, h * 0.62), leaf_, s=(1, 1, 0.8), detail=0, bumps=0.25, vary=0.1)
    if big:
        blob(r * 0.55, (x - r * 0.1, y - r * 0.2, h * 0.7 + r * 0.62), other, s=(1.1, 1.1, 0.7), detail=0, bumps=0.25, vary=0.1)


# ---- on the decks ---------------------------------------------------------------------------------------------------


def rain_barrel():
    with asset("RainBarrel", 1, 1, fit=(3, 3, 3), lean=0.015):
        # a round of flat stones under it
        lathe([(1.02, 0), (0.96, 0.14)], 9, (0, 0.1, 0), "StoneDark", vary=0.1, turn=10)
        for a in (20, 95, 160, 215, 280, 335):
            rock(0.2, (1.0 * math.cos(math.radians(a)), 0.1 + 1.0 * math.sin(math.radians(a)), 0.05), "Stone", s=(1.2, 1, 0.6))
        # the barrel
        lathe([(0.62, 0.14), (0.76, 0.5), (0.78, 0.9), (0.7, 1.32), (0.66, 1.5), (0.58, 1.5), (0.58, 1.36)], 10, (0, 0.1, 0), "Wood", vary=0.1)
        for z in (0.45, 1.12):
            lathe([(0.79, z), (0.79, z + 0.09)], 10, (0, 0.1, 0), "Iron")
        cyl(0.6, 0.03, (0, 0.1, 1.37), "Water", n=10)
        # two great leaves catch the rain and pour it in
        tube([(0.35, 1.0, 0), (0.42, 1.05, 1.3), (0.3, 0.85, 2.35)], [0.09, 0.07, 0.05], 4, "LeafDark")
        with at((0.3, 0.87, 2.33), rz=-104, ry=-6):
            leaf(1.75, 1.45, "LeafLight", "Leaf", droop=0.62)
        tube([(-0.5, 1.1, 0), (-0.75, 1.15, 1.1), (-0.62, 0.95, 2.0)], [0.08, 0.06, 0.045], 4, "LeafDark")
        with at((-0.62, 0.96, 1.98), rz=-52, ry=-4):
            leaf(1.5, 1.2, "Leaf", "LeafDark", droop=0.5)
        tube([(0.95, 0.85, 0), (1.1, 0.8, 0.7), (1.0, 0.6, 1.25)], [0.06, 0.05, 0.035], 4, "LeafDark")
        with at((1.0, 0.61, 1.24), rz=-80):
            leaf(0.95, 0.8, "LeafLight", "Leaf", droop=0.45)
        blob(0.1, (0.0, -0.18, 1.78), "Water", "Drop", s=(1, 1, 1.5), detail=0, bumps=0)
        sway("Drop", (0, 1, 0), 6, (0.0, -0.18, 2.1))
        # the tap, the bucket under it and the things that stand about
        box((0.1, 0.34, 0.1), (0, -0.78, 0.55), "Gold")
        box((0.1, 0.1, 0.16), (0, -0.92, 0.48), "Gold")
        bucket((0, -1.08, 0), 0.26, 0.4)
        barrel((1.05, -0.45, 0), 0.3, 0.72, "WoodLight")
        plate([(-1.3, -1.2), (-0.9, -1.3), (-0.5, -1.15), (-0.45, -0.85), (-0.8, -0.7), (-1.2, -0.8)], 0, 0.02, "Water")
        moss((-0.95, -0.25, 0.12), 0.3)
        moss((0.55, 0.3, 1.5), 0.16, "Moss", s=(1.2, 1, 0.5))
        # a bench with two jugs
        box((0.7, 0.3, 0.06), (-1.05, 0.35, 0.3), "WoodLight", rz=80, vary=0.08)
        for y in (0.1, 0.6):
            box((0.07, 0.24, 0.28), (-1.05, y, 0.14), "Beam", rz=80)
        lathe([(0.1, 0), (0.15, 0.14), (0.07, 0.3), (0.09, 0.36)], 6, (-1.02, 0.2, 0.33), "Copper", vary=0.06)
        lathe([(0.08, 0), (0.12, 0.1), (0.06, 0.22), (0.08, 0.27)], 6, (-1.08, 0.52, 0.33), "BrickDark", vary=0.06)


rain_barrel()


def tree_nursery():
    with asset("TreeNursery", 1, 1, fit=(5, 5, 4), lean=0.03):
        ground(4.8, 4.8, "Grass")
        young_tree((-1.35, 1.35, 0), 3.5, 0.88, "Leaf")
        young_tree((0.35, 1.5, 0), 2.9, 0.76, "LeafLight")
        young_tree((1.65, 0.75, 0), 2.3, 0.64, "Leaf")
        young_tree((-1.7, -0.3, 0), 1.8, 0.5, "LeafLight", big=False)
        tree(1.5, 0.5, (-0.4, 0.05, 0), "LeafDark", kind="pine")
        # next year's: a bed of seedlings, each tied to its stick
        ground(2.5, 0.75, "Soil", h=0.13, n=9, loc=(-1.05, -1.75), wob=0.1)
        for i in range(4):
            x = -1.95 + i * 0.6
            box((0.04, 0.04, 0.6), (x + 0.07, -1.72, 0.38), "WoodLight", ry=4)
            blob(0.17, (x, -1.75, 0.34 + (i % 2) * 0.06), "GrassLight", s=(1, 1, 1.3), detail=0, bumps=0.25, vary=0.1)
        # the stump with the axe in it, and what was cut
        lathe([(0.42, 0), (0.33, 0.12), (0.3, 0.42)], 7, (1.05, -0.8, 0), "Bark", vary=0.08)
        cyl(0.26, 0.02, (1.05, -0.8, 0.42), "WoodLight", n=7)
        tool((1.6, -0.75, 0.95), (1.15, -0.8, 0.55), "axe")
        log((0.75, -1.55, 0.2), (2.05, -1.5, 0.2), 0.19)
        log((0.8, -1.95, 0.2), (2.1, -1.92, 0.2), 0.2)
        log((0.9, -1.73, 0.53), (2.15, -1.72, 0.55), 0.18)
        # a bit of fence at the back, and a barrow of earth
        fence([(-2.25, 0.6), (-2.3, 1.5), (-2.22, 2.25), (-1.2, 2.3), (-0.2, 2.24)])
        barrow((1.75, -0.2, 0), 200, "Soil")
        blob(0.16, (2.1, 1.7, 0.1), "LeafDark", s=(1.2, 1, 0.8), detail=0)
        blob(0.07, (2.0, 1.55, 0.14), "Yellow", detail=0, bumps=0)
        blob(0.07, (-0.9, -0.9, 0.12), "White", detail=0, bumps=0)


tree_nursery()


def sheepfold(variant, side):
    with asset("Sheepfold", 1, variant, fit=(5, 5, 3), lean=0.03):
        with at(s=(side, 1, 1)):
            ground(4.8, 4.8, "GrassLight")
            ground(1.3, 1.5, "Path", h=0.082, n=11, loc=(0, -1.65), wob=0.2, power=2.5)
            # the fence, open at the gate; the shed stands in its back corner
            fence([(0.8, -2.22), (2.2, -2.25), (2.25, -1.1), (2.2, 0.0), (2.25, 0.95)])
            fence([(0.25, 2.2), (-1.0, 2.25), (-2.2, 2.2), (-2.25, 1.1), (-2.2, 0.0), (-2.26, -1.1), (-2.2, -2.2), (-0.8, -2.24)])
            for x in (-0.8, 0.8):
                post((x, -2.23, 0), 0.95, 0.15, "Beam", tilt=3)
            # the gate stands open
            for z in (0.3, 0.58):
                plank((-0.8, -2.2, z), (-1.35, -1.25, z + 0.03), 0.09, 0.04, "WoodLight")
            plank((-0.85, -2.1, 0.25), (-1.3, -1.35, 0.62), 0.07, 0.04, "WoodLight")
            # the shed: boards at the back, thatch hanging over hay
            box((1.9, 0.08, 1.25), (1.2, 2.08, 0.62), "Wood", vary=0.08)
            box((0.08, 1.0, 1.0), (2.14, 1.6, 0.5), "Wood", vary=0.08)
            for x in (0.3, 2.1):
                post((x, 1.0, 0), 1.0, 0.13, "Beam", tilt=3)
            slab_roof(1.9, 1.25, 0.98, 1.42, (1.2, 1.5, 0), "Thatch", sag=0.09)
            slab_roof(1.9, 0.5, 1.33, 1.5, (1.2, 1.95, 0), "ThatchDark", sag=0.09, over=0.13, t=0.07)
            blob(0.5, (1.5, 1.6, 0.22), "Straw", s=(1.2, 0.8, 0.7), detail=1, bumps=0.25, vary=0.1)
            blob(0.25, (0.85, 1.3, 0.1), "Straw", s=(1.2, 1, 0.6), detail=0, bumps=0.25, vary=0.1)
            # the trough
            box((0.9, 0.36, 0.22), (-1.5, 1.75, 0.16), "Wood", taper=1.15, vary=0.08, rz=8)
            box((0.82, 0.26, 0.03), (-1.5, 1.75, 0.27), "Water", rz=8)
            # the flock
            sheep((-1.3, -0.8, 0.06), 35, 1.05)
            sheep((0.6, -0.9, 0.06), -60 if variant == 1 else 100, 1.1)
            sheep((-1.1, 0.85, 0.06), 120, 1.0, lying=variant == 2)
            sheep((0.0, 0.25, 0.06), 15, 0.62)
            sheep((1.2, 0.3, 0.06), 200 if variant == 1 else -20, 0.95, lying=variant == 1)
            blob(0.14, (-0.5, 1.5, 0.12), "Grass", s=(1.2, 1, 0.9), detail=0)
            blob(0.12, (1.7, -1.7, 0.12), "Grass", s=(1.2, 1, 0.9), detail=0)
            bucket((0.55, 0.85, 0.06), 0.17, 0.3, fill=None)


sheepfold(1, 1)
sheepfold(2, -1)


def grain_farm(variant, side):
    with asset("GrainFarm", 1, variant, fit=(5, 5, 3), lean=0.02):
        with at(s=(side, 1, 1)):
            ground(4.8, 4.8, "Soil")
            # rows of green stalks with gold on top; three are cut already where the stack stands
            for i in range(9):
                x = -2.08 + i * 0.52
                if i < 4:
                    crop_row(x, -2.15, 2.15, 0.15, 0.5, 6, "Straw" if i % 2 else "Thatch")
                else:
                    crop_row(x, -2.15, -0.3 - (i % 3) * 0.14, 0.15, 0.5, 3, "Thatch" if i % 2 else "Straw")
            for x in (0.3, 1.1, 1.9):
                box((0.5, 2.1, 0.05), (x, 1.0, 0.085), "Straw", vary=0.1, rz=rnd().uniform(-3, 3))
            # the stack, with sheaves waiting round it
            lathe([(0.68, 0.06), (0.76, 0.8), (0.4, 0.9)], 9, (1.45, 1.35, 0), "Straw", vary=0.1)
            lathe([(0.92, 0.72), (0.86, 0.86), (0.6, 1.4), (0.24, 1.85), (0, 2.0)], 9, (1.45, 1.35, 0), "Thatch", vary=0.1)
            for x, y in ((0.35, 0.5), (0.5, 2.0), (2.1, 0.3)):
                lathe([(0.2, 0.06), (0.09, 0.38), (0.19, 0.6), (0, 0.5)], 5, (x, y, 0), "Straw", vary=0.12, turn=x * 90)
            tool((0.65, 1.15, 0.07), (0.9, 1.25, 1.3), "fork", r=0.03)
            # the scarecrow, with a crow that is not scared
            with at((0.27, -1.3, 0), s=0.85):
                p = "Scarecrow"
                box((0.1, 0.1, 2.0), (0, 0, 1.0), "Beam", p)
                box((1.6, 0.16, 0.2), (0, 0, 1.5), "Blue", p, ry=5, vary=0.06)
                box((0.6, 0.3, 0.75), (0, 0, 1.25), "Blue", p, taper=0.75, vary=0.06)
                box((0.2, 0.18, 0.3), (-0.85, 0, 1.38), "Straw", p, taper=1.6)
                box((0.2, 0.18, 0.3), (0.85, 0, 1.52), "Straw", p, taper=1.6)
                blob(0.25, (0, -0.02, 1.9), "Sand", p, detail=0, bumps=0.08)
                box((0.5, 0.36, 0.1), (0, 0, 1.68), "Red", p)
                lathe([(0.48, 0), (0.24, 0.05), (0.2, 0.3), (0.05, 0.36)], 7, (0, 0, 2.06), "Wood", p, rx=-8)
                blob(0.13, (0.62, 0, 1.72), "Coal", p, s=(1.4, 0.9, 1), detail=0, bumps=0.1)
                box((0.12, 0.05, 0.05), (0.84, 0, 1.74), "Yellow", p)
                sway(p, (0, 1, 0), 3, (0, 0, 0))
            # a fence along the back, where the wind comes from
            fence([(-2.3, 1.2), (-2.3, 2.3), (-1.1, 2.33), (0.1, 2.28)], h=0.55)
            sack((2.0, 2.0, 0.06), 0.22, rz=20)
            sack((1.75, 2.2, 0.06), 0.2, rz=-30)
            if variant == 2:
                basket((2.05, -0.1, 0.07), 0.28, 0.32, "Wood", "Straw")


grain_farm(1, 1)
grain_farm(2, -1)


def herb_garden(variant, side):
    with asset("HerbGarden", 1, variant, fit=(3, 3, 3), lean=0.02):
        with at(s=(side, 1, 1)):
            # a raised bed of boards
            for a, b in (((-1.4, -1.38), (1.4, -1.4)), ((1.4, -1.4), (1.38, 1.4)), ((1.38, 1.4), (-1.4, 1.38)), ((-1.4, 1.38), (-1.4, -1.38))):
                plank((*a, 0.16), (*b, 0.17), 0.32, 0.08, "WoodLight", ends=True)
            for x in (-1.4, 1.4):
                for y in (-1.4, 1.4):
                    post((x, y, 0), 0.42, 0.13, "Beam", tilt=4)
            box((2.72, 2.72, 0.06), (0, 0, 0.26), "SoilDark")
            # lavender in a row
            for i in range(3):
                y = -0.9 + i * 0.86
                blob(0.3, (-0.9, y, 0.38), "LeafDark", s=(1, 1.1, 0.7), detail=0, bumps=0.2)
                blob(0.27, (-0.9, y, 0.62), "Purple" if variant == 1 else "Pink", s=(1, 1.1, 0.9), detail=1, bumps=0.16, vary=0.12)
            if variant == 1:
                # beans up a wigwam of sticks
                with at((0.62, 0.62, 0.28)):
                    for a in (30, 150, 270):
                        tube([(0.42 * math.cos(math.radians(a)), 0.42 * math.sin(math.radians(a)), 0), (-0.05 * math.cos(math.radians(a)), -0.05 * math.sin(math.radians(a)), 2.3)], 0.035, 4, "Beam")
                    blob(0.42, (0, 0, 0.75), "Leaf", s=(1, 1, 1.7), detail=1, bumps=0.25, vary=0.12)
                    for x, y, z in ((-0.3, -0.3, 0.9), (0.25, -0.33, 0.5), (0.36, 0.1, 1.15)):
                        box((0.08, 0.08, 0.3), (x, y, z), "Red", taper=0.5, rx=10)
            else:
                # sunflowers looking at the sun
                for x, y, h in ((0.45, 0.85, 2.1), (0.85, 0.55, 1.7), (0.95, 1.0, 2.4)):
                    tube([(x, y, 0.28), (x + 0.04, y - 0.03, h * 0.6), (x, y - 0.1, h)], 0.035, 4, "Leaf")
                    lathe([(0.26, 0), (0.24, 0.05), (0.11, 0.07)], 7, (x, y - 0.1, h), "Yellow", rx=62, vary=0.08)
                    lathe([(0.12, 0.05), (0.1, 0.09)], 6, (x, y - 0.1, h), "Bark", rx=62)
                    blob(0.14, (x + 0.1, y, h * 0.5), "Leaf", s=(1.3, 1, 0.5), detail=0)
            # somebody has to do the flying: a skep on a stool
            with at((0.72, -0.75, 0.28)):
                box((0.7, 0.6, 0.06), (0, 0, 0.2), "Wood", vary=0.06)
                for x in (-0.26, 0.26):
                    box((0.07, 0.5, 0.2), (x, 0, 0.09), "Beam")
                lathe([(0.3, 0.23), (0.33, 0.4), (0.27, 0.43), (0.28, 0.58), (0.19, 0.62), (0.18, 0.74), (0, 0.84)], 8, (0, 0, 0), "Thatch", vary=0.1)
                box((0.12, 0.05, 0.1), (0, -0.31, 0.3), "Dark")
            # low herbs between
            for x, y, c in ((-0.1, -1.0, "GrassLight"), (-0.1, -0.35, "Pink" if variant == 1 else "Yellow"), (-0.1, 0.3, "LeafLight"), (-0.15, 0.95, "GrassLight")):
                blob(0.24, (x, y, 0.36), c, s=(1, 1.1, 0.7), detail=0, bumps=0.12, vary=0.1)
            # a row of cabbages and a row of something yellow at the front
            for i in range(4):
                blob(0.15, (-0.95 + i * 0.36, -1.12 + (i % 2) * 0.05, 0.33), "Leaf" if i % 2 else "LeafLight", s=(1, 1, 0.7), detail=0, bumps=0.1, vary=0.1)
            crop_row(-0.48, -0.75, 1.0, 0.09, 0.26, 3, "Yellow" if variant == 1 else "White", "Leaf", wob=0.03)
            with at((0, 0, 0.28)):
                crop_row(0.3, -0.2, 1.15, 0.1, 0.22, 2, "GrassLight", "LeafDark", wob=0.03)
            # a trellis with a rose at the back
            for x in (-1.25, -0.35):
                box((0.06, 0.06, 1.5), (x, 1.22, 1.0), "Beam", ry=rnd().uniform(-3, 3))
            for z in (0.8, 1.2, 1.6):
                plank((-1.3, 1.22, z), (-0.3, 1.22, z + 0.03), 0.05, 0.03, "WoodLight")
            blob(0.34, (-0.8, 1.2, 0.95), "Leaf", s=(1.4, 0.45, 1.5), detail=0, bumps=0.25, vary=0.1)
            for x, z in ((-1.05, 1.25), (-0.6, 0.9), (-0.75, 1.5)):
                blob(0.08, (x, 1.1, z), "Coral", detail=0, bumps=0.1)
            # the can
            lathe([(0.13, 0), (0.15, 0.26), (0.1, 0.28)], 6, (0.35, -1.12, 0.29), "Iron")
            plank((0.45, -1.12, 0.42), (0.72, -1.2, 0.62), 0.05, 0.05, "Iron", vary=0)


herb_garden(1, 1)
herb_garden(2, -1)


def fishing_dock():
    with asset("FishingDock", 1, 1, fit=(3, 3, 3), tints={"Wall": "PlasterMint", "Roof": "RoofTeal"}, lean=0.02):
        q = rnd()
        # the pier: boards on piles
        for i in range(8):
            y = -1.22 + i * 0.35
            box((2.8 - q.uniform(0, 0.12), 0.33, 0.09), (q.uniform(-0.04, 0.04), y, 0.4 + q.uniform(-0.012, 0.012)), "WoodLight", vary=0.12, rz=q.uniform(-1.2, 1.2))
        for x, y, h in ((-1.3, -1.3, 0.95), (1.3, -1.3, 0.85), (-1.32, 1.3, 0.6), (1.3, 1.28, 0.75), (0.0, -1.36, 0.42)):
            cyl(0.13, h, (x, y, 0), "Beam", n=6, r2=0.11)
        for y in (-1.25, 1.25):
            plank((-1.3, y, 0.3), (1.3, y, 0.3), 0.12, 0.08, "Beam")
        # the hut
        hx, hy = -0.62, 0.66
        top = walls(1.3, 1.25, 0.95, (hx, hy, 0.44))
        gable(1.3, 1.25, 0.62, (hx, hy, top), ridge="x", wall=0.95, courses=3, over=0.14, sag=0.05)
        with at((hx - 0.2, hy - 0.625, 0.44)):
            door(0.34, 0.6, c="Wood", step=None)
        with at((hx + 0.37, hy - 0.625, 0.95)):
            window(0.22, 0.26, shutters=None)
        with at((hx + 0.65, hy, 0.95), rz=90):
            window(0.26, 0.28, shutters="RoofTealDark")
        box((1.36, 1.31, 0.08), (hx, hy, 0.5), "Beam")
        # a fish on a pole tells everybody what is for supper
        cyl(0.06, 1.85, (0.66, 0.1, 0.44), "Beam", n=5, r2=0.045)
        with at((0.62, 0.1, 2.5), rz=8):
            p = "Fish"
            blob(0.52, (0, 0, 0), "Coral", p, s=(1.05, 0.26, 0.52), detail=1, bumps=0.08, vary=0.06)
            box((0.34, 0.07, 0.36), (0.62, 0, 0), "Coral", p, ry=45)
            blob(0.07, (-0.3, -0.12, 0.08), "White", p, s=(1, 0.5, 1), detail=0, bumps=0)
            box((0.08, 0.08, 0.22), (0.04, 0, -0.3), "Beam", p)
            sway(p, (0, 0, 1), 10, (0.04, 0, -0.3))
        # the rod and what is on it
        plank((0.98, -0.62, 0.46), (0.98, -1.36, 1.7), 0.05, 0.05, "Beam")
        box((0.12, 0.3, 0.24), (0.98, -0.72, 0.56), "Wood")
        p = "Line"
        box((0.025, 0.025, 0.66), (0.98, -1.36, 1.37), "White", p)
        blob(0.13, (0.98, -1.36, 0.9), "Blue", p, s=(0.7, 0.5, 1.5), detail=0, bumps=0.1)
        sway(p, (0, 1, 0), 8, (0.98, -1.36, 1.7))
        # the catch, a rack of fish in the wind, a keg of salt
        basket((-0.5, -0.8, 0.44), 0.32, 0.36, "Wood", "Crystal")
        basket((0.1, -0.95, 0.44), 0.22, 0.26, "Straw", "Blue")
        for y in (0.45, 1.25):
            box((0.07, 0.07, 1.05), (1.18, y, 0.95), "Beam", rx=q.uniform(-3, 3))
        plank((1.18, 0.4, 1.42), (1.18, 1.3, 1.46), 0.05, 0.05, "WoodLight")
        for i, y in enumerate((0.58, 0.8, 1.02, 1.17)):
            box((0.05, 0.13, 0.34), (1.18, y, 1.22 - (i % 2) * 0.03), ("Crystal", "Coral", "Crystal", "Blue")[i], taper=0.45, rx=q.uniform(-6, 6))
        barrel((0.55, 1.0, 0.44), 0.24, 0.52, "Wood", n=7)
        cyl(0.2, 0.09, (-1.05, -1.0, 0.44), "Sand", n=7)
        cyl(0.13, 0.08, (-1.05, -1.0, 0.52), "Sand", n=6)
        # steps down at the back
        box((0.7, 0.3, 0.2), (0.55, 1.5 - 0.17, 0.1), "Wood", vary=0.08)


fishing_dock()


# ---- in the rock ----------------------------------------------------------------------------------------------------


def drip_well():
    with asset("DripWell", 1, 1, fit=(3, 3, 3), lean=0.0):
        # the well: a ring of stones round still water
        lathe([(1.04, 0), (1.06, 0.45), (0.98, 0.74), (0.8, 0.8), (0.78, 0.6)], 10, (0, 0, 0), "Stone", vary=0.12)
        for i in range(9):
            a = math.radians(i * 40 + 8)
            rock(0.21, (0.92 * math.cos(a), 0.92 * math.sin(a), 0.76), "StoneLight", s=(1.15, 1.15, 0.6))
        cyl(0.8, 0.03, (0, 0, 0.62), "Water", n=10)
        cyl(0.36, 0.012, (0, 0, 0.652), "Foam", n=8)
        cyl(0.22, 0.012, (0, 0, 0.665), "Water", n=8)
        # the rock leans over it and drips
        tube([(0.25, 1.05, 0), (0.3, 1.1, 1.2), (0.2, 0.9, 2.15), (0.08, 0.4, 2.68), (0, -0.1, 2.62), (-0.02, -0.35, 2.5)], [0.44, 0.36, 0.34, 0.3, 0.2, 0.0], 7, "StoneDark", vary=0.12)
        rock(0.42, (-0.5, 1.05, 0.25), "StoneShade", s=(1.2, 0.8, 1.1), detail=1)
        rock(0.3, (0.95, 0.95, 0.2), "StoneDark", s=(1, 0.9, 1.2))
        for x, y, z, r, L, c in ((0, 0, 2.52, 0.2, 0.78, "Stone"), (0.12, 0.28, 2.5, 0.14, 0.5, "StoneDark"), (-0.14, 0.2, 2.5, 0.11, 0.36, "StoneLight"), (0.05, -0.22, 2.5, 0.09, 0.3, "StoneDark"), (0.2, 0.78, 2.15, 0.12, 0.42, "Stone")):
            lathe([(0, -L), (r * 0.5, -L * 0.45), (r, 0.08)], 5, (x, y, z), c, vary=0.08)
        blob(0.09, (0, 0, 1.25), "Crystal", s=(1, 1, 1.5), detail=0, bumps=0)
        lathe([(0.22, 0), (0.12, 0.45), (0, 0.9)], 5, (-1.15, 0.7, 0), "StoneDark", vary=0.1)
        lathe([(0.14, 0), (0, 0.5)], 5, (-1.3, 0.35, 0), "Stone", vary=0.1)
        # what people leave at a well
        bucket((0.95, -1.12, 0), 0.25, 0.4)
        plank((-0.95, -0.85, 0.0), (-0.55, -0.6, 1.15), 0.06, 0.06, "Wood")
        lathe([(0.0, -0.06), (0.12, 0.0), (0.12, 0.05)], 6, (-0.52, -0.58, 1.15), "Wood")
        moss((-0.8, -0.62, 0.8), 0.3)
        moss((0.2, 0.72, 2.5), 0.3, "MossDark", s=(1.2, 1, 0.5))
        moss((0.7, 0.75, 0.75), 0.22, "MossDark")
        glowshroom((-1.2, -0.85, 0), 0.4)
        glowshroom((-1.0, -1.15, 0), 0.26)
        glowshroom((1.3, 0.25, 0), 0.3)


drip_well()


def mushroom_cellar():
    with asset("MushroomCellar", 1, 1, fit=(5, 3, 3), lean=0.02):
        # a bed of black earth behind an old log
        ground(4.7, 2.2, "Soil", h=0.22, n=12, loc=(0, 0.3), wob=0.08)
        tube([(-2.25, -0.82, 0.13), (-0.6, -0.92, 0.15), (0.9, -0.8, 0.14)], [0.17, 0.19, 0.17], 6, "Bark", capc="WoodLight", vary=0.08)
        mushroom(-1.2, 0.38, 2.62, 1.08, "Mushroom", spots=5)
        mushroom(0.72, 0.62, 1.98, 0.84, "Straw", spots=0, bend=0.1)
        mushroom(1.82, 0.12, 1.32, 0.55, "Purple", spots=3, bend=0.08, n=8)
        # the small ones glow
        for x, y, h in ((-0.15, -0.45, 0.5), (0.3, -0.6, 0.36), (-2.1, -0.5, 0.44), (2.2, 0.85, 0.34)):
            glowshroom((x, y, 0.2), h)
        # shelf mushrooms on the log
        for x in (-1.5, -1.15, 0.2):
            lathe([(0.16, 0), (0.0, 0.06)], 5, (x, -0.98, 0.26), "Straw", squash=(1, 0.7))
        # picked: a basket and a crate, and a light to pick by
        basket((1.45, -1.0, 0), 0.38, 0.42, "WoodLight", "Mushroom")
        box((0.62, 0.46, 0.3), (2.05, -0.75, 0.15), "Wood", vary=0.1, rz=-14)
        blob(0.2, (2.05, -0.75, 0.3), "Straw", s=(1.3, 0.9, 0.5), detail=0, bumps=0.3, vary=0.15)
        tube([(-2.2, -1.1, 0), (-2.22, -1.12, 1.1), (-2.0, -1.12, 1.4), (-1.82, -1.12, 1.32)], 0.04, 4, "Beam")
        lantern((-1.82, -1.12, 1.08), 0.9, string=0.08)
        moss((0.2, -0.86, 0.3), 0.2)
        moss((-2.0, 0.95, 0.24), 0.26, "MossDark")


mushroom_cellar()


def quarry():
    with asset("Quarry", 1, 1, fit=(5, 3, 3), lean=0.0):
        ground(4.8, 2.8, "Path", h=0.05, n=12)
        # the face they cut from, in steps
        box((2.5, 1.35, 1.3), (-1.1, 0.7, 0.65), "Stone", bevel=0.07, vary=0.08, rz=2)
        box((1.45, 1.15, 0.78), (-1.6, 0.78, 1.66), "StoneLight", bevel=0.06, vary=0.08, rz=-3)
        box((0.95, 1.0, 0.5), (-0.42, 0.86, 1.53), "Stone", bevel=0.05, vary=0.08, rz=4)
        box((1.95, 1.3, 0.85), (1.25, 0.75, 0.42), "StoneLight", bevel=0.06, vary=0.08, rz=-2)
        box((0.9, 0.95, 0.55), (1.8, 0.9, 1.1), "Stone", bevel=0.05, vary=0.08, rz=5)
        # where the next block will come loose
        box((1.1, 0.03, 0.04), (-0.75, 0.02, 0.86), "StoneShade")
        box((0.04, 0.03, 0.84), (-1.3, 0.02, 0.44), "StoneShade")
        box((0.04, 0.03, 0.84), (-0.2, 0.03, 0.44), "StoneShade")
        box((0.07, 0.07, 0.24), (-0.9, 0.0, 0.92), "Iron", rx=20, taper=0.3)
        # the crane: a mast, a boom and a winch
        mx, my = 0.5, -0.4
        tube([(mx, my, 0), (mx + 0.03, my, 1.5), (mx, my, 2.9)], [0.1, 0.09, 0.07], 5, "Beam", vary=0.06)
        for dx, dy in ((-0.55, 0.1), (0.2, 0.55), (0.2, -0.5)):
            plank((mx + dx, my + dy, 0.02), (mx, my, 0.9), 0.07, 0.07, "BeamDark")
        tip = (1.92, my, 2.62)
        tube([(mx, my, 1.05), tip], [0.08, 0.06], 5, "Beam", vary=0.06)
        tube([(mx, my, 2.85), tip], 0.02, 3, "Sand")
        tube([(mx - 0.1, my, 0.75), (mx - 0.02, my, 2.85)], 0.02, 3, "Sand")
        cyl(0.13, 0.34, (mx - 0.12, my + 0.17, 0.72), "Wood", n=6, rx=90)
        plank((mx - 0.12, my - 0.2, 0.72), (mx - 0.3, my - 0.2, 0.95), 0.04, 0.04, "IronDark")
        # the load swings
        p = "Load"
        tube([tip, (tip[0], tip[1], 1.82)], 0.022, 3, "Sand", p)
        box((0.72, 0.55, 0.5), (tip[0], my, 1.45), "StoneLight", p, bevel=0.04, vary=0.06)
        box((0.09, 0.58, 0.53), (tip[0], my, 1.45), "Beam", p)
        for s in (-1, 1):
            tube([(tip[0], my, 1.84), (tip[0] + s * 0.3, my, 1.7)], 0.02, 3, "Sand", p)
        sway(p, (0, 1, 0), 5, tip)
        # cut blocks waiting for the cart, on a sledge
        for y in (-1.22, -0.82):
            plank((1.2, y, 0.1), (2.3, y, 0.1), 0.1, 0.08, "Beam", ends=True)
        box((0.62, 0.5, 0.42), (1.55, -1.02, 0.36), "Stone", vary=0.08, rz=4)
        box((0.5, 0.48, 0.38), (2.08, -1.0, 0.34), "StoneLight", vary=0.08, rz=-5)
        box((0.5, 0.42, 0.32), (1.75, -1.02, 0.73), "StoneLight", vary=0.08, rz=12)
        # a ladder up the face, a pick, rubble and moss
        for x in (-2.15, -1.85):
            plank((x, -0.28, 0.0), (x, 0.08, 1.42), 0.05, 0.05, "WoodLight")
        for i in range(4):
            t = 0.15 + i * 0.22
            plank((-2.17, -0.28 + 0.36 * t, 1.42 * t), (-1.83, -0.28 + 0.36 * t, 1.42 * t), 0.04, 0.04, "WoodLight")
        tool((-0.1, -0.75, 0.05), (-0.3, -0.12, 1.05), "pick")
        rock(0.2, (0.95, -1.05, 0.1), "StoneDark")
        rock(0.15, (-1.1, -0.9, 0.08), "StoneLight")
        rock(0.12, (-0.65, -1.1, 0.07), "Stone")
        rock(0.17, (-1.7, -0.6, 0.09), "Stone")
        moss((-0.5, 0.5, 1.8), 0.3)
        moss((-2.0, 0.7, 2.06), 0.26, "MossDark")
        moss((0.9, 1.0, 0.86), 0.24, "MossDark")


quarry()


def clay_pit():
    with asset("ClayPit", 1, 1, fit=(5, 3, 3), lean=0.015):
        ground(4.8, 2.8, "Brick", h=0.12, n=12, vary=0.0)
        # one very big jar, so that everybody knows
        jx, jy = 1.45, 0.42
        lathe([(0.36, 0.1), (0.68, 0.5), (0.78, 1.0), (0.62, 1.52), (0.36, 1.8), (0.38, 1.98), (0.5, 2.1), (0.4, 2.1), (0.33, 1.96)], 10, (jx, jy, 0), "Copper", vary=0.05)
        lathe([(0.775, 0.86), (0.8, 1.0), (0.765, 1.14)], 10, (jx, jy, 0), "Sand")
        cyl(0.335, 0.02, (jx, jy, 1.94), "Dark", n=10)
        # the bank they cut from, in steps
        box((2.5, 0.95, 0.9), (-1.0, 0.88, 0.5), "BrickDark", bevel=0.09, taper=0.92, vary=0.07, rz=2)
        box((1.5, 0.85, 0.62), (-1.5, 0.92, 1.2), "Brick", bevel=0.08, taper=0.88, vary=0.07, rz=-3)
        box((0.9, 0.85, 0.5), (-1.85, 0.05, 0.33), "BrickDark", bevel=0.08, taper=0.88, vary=0.07, rz=6)
        blob(0.3, (-0.2, 0.25, 0.2), "Brick", s=(1.3, 1, 0.7), detail=0, bumps=0.25, vary=0.08)
        box((0.9, 0.03, 0.04), (-0.8, 0.39, 0.62), "#7a3f30")
        box((0.04, 0.03, 0.5), (-0.4, 0.4, 0.38), "#7a3f30")
        # wet in the bottom
        plate([(-1.4, -0.75), (-0.9, -0.95), (-0.2, -0.8), (0.1, -0.45), (-0.3, -0.15), (-1.0, -0.2), (-1.5, -0.4)], 0.11, 0.135, "Water")
        tool((-0.75, 0.2, 0.1), (-0.62, 0.34, 1.35), "spade")
        barrow((-1.55, -1.0, 0.1), 20, "BrickDark")
        # pots drying in a row on a board
        box((2.0, 0.42, 0.06), (1.2, -1.0, 0.24), "WoodLight", vary=0.08, rz=-2)
        for x in (0.45, 1.95):
            rock(0.15, (x, -1.0, 0.14), "Stone")
        for i, c in enumerate(("Copper", "BrickDark", "Sand", "Copper")):
            x = 0.42 + i * 0.52
            if i == 2:
                lathe([(0.1, 0), (0.17, 0.12), (0.08, 0.32), (0.1, 0.4), (0.07, 0.4)], 6, (x, -1.0, 0.27), c, vary=0.06)
            else:
                lathe([(0.12, 0), (0.22, 0.16), (0.14, 0.32), (0.17, 0.37), (0.12, 0.37)], 6, (x, -1.0, 0.27), c, vary=0.06)
        moss((-1.6, 0.9, 1.52), 0.3)
        moss((-2.1, -0.95, 0.14), 0.24, "MossDark")
        moss((2.1, 0.9, 0.14), 0.22, "Moss")


clay_pit()


def portal(w, h, c="Beam", t=0.24):
    """A pit mouth looking to -Y, its floor middle at the origin: two props, a lintel and the dark behind them."""
    box((w, 0.12, h), (0, 0.1, h / 2), "Dark")
    for s in (-1, 1):
        box((t, t + 0.04, h), (s * w / 2, -0.04, h / 2), c, ry=s * 4, vary=0.08)
    box((w + 0.7, t + 0.1, t + 0.02), (0, -0.06, h + 0.02), c, ry=2, vary=0.08)


def coal_pit():
    with asset("CoalPit", 1, 1, fit=(5, 3, 3), lean=0.0):
        ground(4.8, 2.8, "StoneShade", h=0.05, n=12)
        # the mouth, propped with timber, in a hump of rock
        blob(1.28, (-1.0, 1.0, 0.9), "StoneShade", s=(1.03, 0.4, 1.15), detail=1, bumps=0.14, vary=0.1)
        rock(0.5, (-0.3, 1.05, 1.5), "StoneDark", s=(1.1, 0.7, 0.9))
        rock(0.5, (-2.0, 0.95, 0.3), "StoneDark", s=(0.8, 0.8, 1.2))
        rock(0.55, (0.15, 1.0, 0.35), "StoneDark", s=(1, 0.75, 1.2))
        with at((-1.05, 0.25, 0)):
            portal(1.6, 1.95)
        lantern((-1.05, 0.08, 1.62), 1.0, string=0.14)
        # the heap
        blob(0.82, (1.35, 0.45, 0.32), "Coal", s=(1.15, 0.9, 0.85), detail=1, bumps=0.3, vary=0.2)
        rock(0.36, (0.7, 0.2, 0.2), "IronDark", bumps=0.3)
        rock(0.34, (2.0, 0.0, 0.2), "Coal", bumps=0.3)
        rock(0.2, (1.1, -0.35, 0.12), "Coal", bumps=0.3)
        rock(0.13, (2.2, -0.55, 0.08), "IronDark", bumps=0.3)
        blob(0.08, (1.2, -0.2, 0.42), "GlowHot", detail=0, bumps=0)
        tool((0.55, -0.4, 0.05), (0.8, 0.1, 1.2), "spade")
        # rails out of the dark, and the cart on them
        path = [(-1.05, 0.25), (-1.05, -0.3), (-0.75, -0.85), (-0.1, -1.05), (1.3, -1.05)]
        for off in (-0.2, 0.2):
            pts = []
            for i, (x, y) in enumerate(path):
                ax, ay = path[max(i - 1, 0)]
                bx, by = path[min(i + 1, len(path) - 1)]
                d = Vector((bx - ax, by - ay, 0)).normalized()
                pts.append((x - d.y * off, y + d.x * off, 0.1))
            tube(pts, 0.035, 4, "Iron")
        for (x, y), a in (((-1.05, 0.0), 0), ((-0.95, -0.55), 30), ((-0.45, -0.97), 65), ((0.2, -1.05), 90), ((0.75, -1.05), 90), ((1.25, -1.05), 90)):
            box((0.62, 0.12, 0.05), (x, y, 0.075), "BeamDark", rz=a)
        minecart((0.5, -1.05, 0.1), 0, "Wood", "Coal", "IronDark")
        # sacks ready to go, and somebody's hat on a peg
        sack((2.0, -1.05, 0.05), 0.24, "Sand", rz=15)
        sack((1.75, -0.7, 0.05), 0.22, "Sand", rz=-25)
        blob(0.1, (2.0, -1.05, 0.56), "Coal", detail=0, bumps=0.3)
        post((-2.15, -0.1, 0), 1.3, 0.1, "Beam", tilt=4)
        blob(0.2, (-2.15, -0.1, 1.32), "Yellow", s=(1, 1, 0.6), detail=0, bumps=0.05)
        moss((-1.6, 0.6, 1.9), 0.25, "MossDark")


coal_pit()


def ore_mine():
    with asset("OreMine", 1, 1, fit=(5, 3, 4), lean=0.0):
        ground(4.8, 2.8, "StoneShade", h=0.05, n=12)
        x0 = -0.9
        # the rock, with the vein in it
        box((2.3, 1.1, 1.5), (-1.1, 0.88, 0.75), "StoneShade", bevel=0.1, taper=0.9, vary=0.08, rz=-2)
        box((2.3, 1.15, 1.35), (1.1, 0.85, 0.68), "StoneShade", bevel=0.1, taper=0.92, vary=0.08, rz=3)
        box((1.7, 1.0, 1.1), (1.35, 0.9, 1.85), "StoneDark", bevel=0.1, taper=0.85, vary=0.08, rz=-4, ry=4)
        rock(0.4, (-2.1, 0.6, 0.3), "StoneDark", s=(0.9, 0.9, 1.2))
        for x, z, s in ((0.85, 1.05, 0.34), (1.7, 1.75, 0.42), (1.95, 0.62, 0.26), (1.0, 2.25, 0.22), (0.3, 0.5, 0.2)):
            box((s, s, s), (x, 0.3 if z < 1.4 else 0.42, z), "Ore", rx=38, ry=24, rz=32, vary=0.15)
        box((0.14, 0.14, 0.14), (1.4, 0.26, 1.15), "Gem", rx=40, ry=30)
        box((0.12, 0.12, 0.12), (2.05, 0.4, 2.0), "GemTeal", rx=40, ry=30)
        # the way in, and the winding tower over it
        with at((x0, 0.34, 0)):
            portal(1.25, 1.6, t=0.2)
        ty = -0.2
        for s in (-1, 1):
            tube([(x0 + s * 1.0, ty + 0.1, 0), (x0 + s * 0.42, ty + 0.1, 3.3)], [0.11, 0.08], 5, "Beam", vary=0.06)
            tube([(x0 + s * 0.42, ty + 0.1, 3.2), (x0 + s * 0.75, 1.1, 1.45)], 0.07, 4, "BeamDark")
        plank((x0 - 0.68, ty + 0.1, 2.1), (x0 + 0.68, ty + 0.1, 2.14), 0.16, 0.14, "Beam")
        plank((x0 - 0.64, ty + 0.12, 2.2), (x0 + 0.45, ty + 0.12, 3.05), 0.1, 0.08, "BeamDark")
        plank((x0 + 0.64, ty + 0.14, 2.2), (x0 - 0.45, ty + 0.14, 3.05), 0.1, 0.08, "BeamDark")
        box((1.1, 0.16, 0.16), (x0, ty + 0.1, 3.22), "Beam")
        box((0.1, 0.5, 0.1), (x0, ty - 0.1, 3.22), "IronDark")
        # the wheel turns
        wy = ty - 0.22
        with at((x0, wy, 3.22)):
            p = "Wheel"
            rim(0.54, 0.66, 0.1, 9, "Wood", p)
            box((1.12, 0.06, 0.1), (0, 0, 0), "Gold", p, ry=45)
            box((1.12, 0.06, 0.1), (0, 0, 0), "Gold", p, ry=-45)
            lathe([(0.12, -0.07), (0.12, 0.07)], 6, (0, 0, 0), "IronDark", p, rx=90)
            spin(p, (0, 1, 0), 1.0, (0, 0, 0))
        # the rope: down to the bucket on one side, to the winch on the other
        tube([(x0 + 0.64, wy, 3.22), (x0 + 0.64, wy, 1.42)], 0.022, 3, "Sand")
        lathe([(0.22, 0), (0.3, 0.42), (0.25, 0.42), (0.24, 0.3)], 7, (x0 + 0.64, wy, 0.95), "Copper", vary=0.06)
        blob(0.22, (x0 + 0.64, wy, 1.32), "Ore", s=(1, 1, 0.6), detail=0, bumps=0.3, vary=0.15)
        tube([(x0 + 0.64, wy, 1.75), (x0 + 0.88, wy, 1.36)], 0.018, 3, "Sand")
        tube([(x0 + 0.64, wy, 1.75), (x0 + 0.4, wy, 1.36)], 0.018, 3, "Sand")
        tube([(x0 - 0.64, wy, 3.22), (x0 - 1.1, -0.95, 0.4)], 0.022, 3, "Sand")
        cyl(0.16, 0.5, (x0 - 1.1, -0.7, 0.38), "Wood", n=6, rx=90)
        for y in (-0.66, -1.24):
            box((0.4, 0.07, 0.5), (x0 - 1.1, y, 0.25), "Beam", taper=0.6)
        plank((x0 - 1.1, -1.3, 0.38), (x0 - 0.86, -1.3, 0.62), 0.04, 0.04, "IronDark")
        lantern((x0 - 0.8, ty - 0.08, 1.75), 0.95, string=0.1)
        # the cart on its rails, and ore sorted in a heap
        for y in (-1.22, -0.82):
            plank((-0.4, y, 0.09), (2.35, y + 0.03, 0.09), 0.07, 0.07, "Iron", vary=0.04)
        for x in (-0.1, 0.65, 1.4, 2.15):
            box((0.12, 0.62, 0.05), (x, -1.01, 0.07), "BeamDark", rz=rnd().uniform(-5, 5))
        minecart((1.2, -1.02, 0.1), 0, "Iron", "Ore", "StoneDark")
        rock(0.3, (2.0, -0.2, 0.15), "Ore", bumps=0.3)
        rock(0.17, (2.2, -0.55, 0.1), "Ore", bumps=0.3)
        tool((0.1, -0.6, 0.05), (0.25, 0.0, 1.0), "pick")
        moss((1.3, 0.75, 2.42), 0.3, "MossDark")
        moss((-1.9, 0.8, 1.5), 0.26)


ore_mine()
