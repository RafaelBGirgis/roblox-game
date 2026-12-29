"""Workshops: each one a small crooked house or shed with one big thing in its yard that says what is made there."""
import kit
from kit import *

group("Workshops")

GLOW = "GlowHot"


# ---- helpers of this module -------------------------------------------------------------------------------------------


def outline(points, t, c, piece="Trim", vary=0.0):
    """A flat shape [(x, z), ...] standing upright in the current `at`, facing -Y, `t` thick (from y = 0 to y = -t)."""
    with at((0, 0, 0), rx=90):
        plate(points, 0, t, c, piece, vary)


def cogpoints(n, r0, r1, square=True, turn=0.0):
    pts = []
    for i in range(n):
        a = turn + 2 * math.pi * i / n
        step = 2 * math.pi / n
        if square:
            for k, r in ((0.0, r0), (0.12, r1), (0.5, r1), (0.62, r0)):
                pts.append((r * math.cos(a + k * step), r * math.sin(a + k * step)))
        else:
            pts.append((r0 * math.cos(a), r0 * math.sin(a)))
            pts.append((r1 * math.cos(a + step * 0.75), r1 * math.sin(a + step * 0.75)))
    return pts


def heartpoints(s, n=14):
    pts = []
    for i in range(n):
        t = -2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x * s / 32, (z + 2.5) * s / 32))
    return pts


def ring(r0, r1, t, n=10, c="Iron", piece="Trim"):
    """A flat hoop round Z in the current `at`, from z = 0 to z = t."""
    bm = bmesh.new()
    v = [[bm.verts.new((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z)) for i in range(n)] for r, z in ((r0, 0), (r1, 0), (r1, t), (r0, t))]
    for i in range(n):
        j = (i + 1) % n
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
            bm.faces.new((v[a][i], v[a][j], v[b][j], v[b][i]))
    kit._add(bm, c, piece)


def log(a, b, r, bark="Bark", cut="WoodLight", n=7):
    """A log from a to b with light ends."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized() * 0.012
    rod(a, b, r, bark, n=n)
    rod(a - d, b + d, r * 0.78, cut, n=n)


def barrel(r, h, loc=(0, 0, 0), c="Wood", hoop="Iron", n=7, lid=None, **k):
    """A barrel standing on `loc` (or lying, with rx / ry)."""
    with at(loc, **k):
        lathe([(r * 0.8, 0), (r, h * 0.3), (r, h * 0.7), (r * 0.8, h)], n, c=c, vary=0.05)
        lathe([(r * 1.04, h * 0.24), (r * 1.04, h * 0.34)], n, c=hoop)
        lathe([(r * 1.04, h * 0.66), (r * 1.04, h * 0.76)], n, c=hoop)


def sack(loc, c="Sand", s=0.24):
    blob(s, (loc[0], loc[1], loc[2] + s * 0.8), c, s=(1.1, 0.9, 0.95), detail=1, bumps=0.1, vary=0.04)
    box((s * 0.5, s * 0.4, s * 0.3), (loc[0], loc[1], loc[2] + s * 1.75), c, taper=1.5)
    box((s * 0.4, s * 0.34, s * 0.08), (loc[0], loc[1], loc[2] + s * 1.6), "Beam")


def table(loc, w=0.8, d=0.42, h=0.34, c="WoodLight", legs="Beam"):
    box((w, d, 0.06), (loc[0], loc[1], loc[2] + h), c, vary=0.04)
    for x in (-1, 1):
        box((0.07, d * 0.8, h - 0.03), (loc[0] + x * (w / 2 - 0.08), loc[1], loc[2] + (h - 0.03) / 2), legs)
    return loc[2] + h + 0.03


def loaf(loc, s=1.0, rz=0, c="Bread"):
    with at(loc, rz=rz):
        blob(0.2 * s, (0, 0, 0.1 * s), c, s=(1.7, 0.85, 0.75), detail=1, bumps=0.04, vary=0.03)
        for x in (-0.14, 0.0, 0.14):
            box((0.035 * s, 0.2 * s, 0.03 * s), (x * s, 0, 0.245 * s), "Sand", rz=25)


def sign(x, y, z, c="WoodLight", piece="Sign", w=0.36, h=0.28, out=0.16):
    """A board hanging from an iron arm on a front wall at (x, y), top at z; it sways. Returns the board's middle."""
    for sx in (-1, 1):
        box((0.035, out, 0.035), (x + sx * w * 0.42, y - out / 2, z), "IronDark")
    box((w + 0.1, 0.04, 0.04), (x, y - out, z), "IronDark")
    for sx in (-1, 1):
        box((0.02, 0.02, 0.08), (x + sx * w * 0.32, y - out, z - 0.05), "IronDark", piece)
    box((w, 0.035, h), (x, y - out, z - 0.08 - h / 2), c, piece)
    sway(piece, (1, 0, 0), 7, (x, y - out, z))
    return (x, y - out - 0.02, z - 0.08 - h / 2)


def round_window(r=0.17, c="Beam"):
    lathe([(r + 0.04, 0), (r + 0.04, 0.045)], 8, c=c, rx=90, turn=22.5)
    lathe([(r, 0.04), (r, 0.06)], 8, c="#ffe9a8", piece="Glass", rx=90, turn=22.5)


def glow_arch(w, h, loc, framec="StoneLight", depth=0.08, glow=GLOW):
    """The mouth of an oven or a kiln looking to -Y, its bottom middle at `loc`: a stone arch with fire in it."""
    with at(loc):
        box((w + 0.16, depth, h * 0.6), (0, 0, h * 0.3), framec, vary=0.05)
        lathe([(w / 2 + 0.08, 0), (w / 2 + 0.08, depth)], 8, (0, depth / 2, h * 0.6), framec, rx=90, squash=(1, 0.8 * h / w), vary=0.05)
        box((w, 0.02, h * 0.6), (0, -depth / 2 - 0.004, h * 0.3), glow, "Glass")
        lathe([(w / 2, 0), (w / 2, 0.02)], 8, (0, -depth / 2 + 0.008, h * 0.6), glow, "Glass", rx=90, squash=(1, 0.8 * h / w))


def cottage(cx, cy, w, d, h=1.2, rise=0.95, ridge="y", foot="StoneDark", jetty=0.07, door_dx=0.0, doorc="Wood", timber="Beam",
            courses=4, sag=0.05, over=0.15, wallc=1.0, door_w=0.34, door_h=0.6, brace=None, posts=0):
    """The small house of a workshop: a footing, plaster walls with timber on the front, a sagging roof. Returns the
    front's y and the height of the wall top."""
    footh = 0.2
    top = walls(w, d, h, (cx, cy, 0), c=wallc, foot=foot, footh=footh)
    fy = cy - d / 2
    if ridge == "y":
        box((w + 2 * jetty + 0.05, d + 2 * jetty + 0.05, 0.07), (cx, cy, top + 0.035), timber)
        gable(w + 2 * jetty, d + 2 * jetty, rise, (cx, cy, top + 0.07), ridge="y", wall=0.93, courses=courses, over=over, sag=sag)
    else:
        box((w + 0.06, d + 0.06, 0.07), (cx, cy, top - 0.035), timber)
        gable(w, d, rise, (cx, cy, top), ridge="x", wall=0.93, courses=courses, over=over, sag=sag)
    with at((cx, fy, footh)):
        frame(w, top - footh - (0.07 if ridge == "x" else 0), c=timber, brace=brace, posts=posts)
    with at((cx + door_dx, fy, footh - 0.04)):
        door(door_w, door_h, c=doorc, arch=True, knob=False, step=None)
        box((door_w + 0.2, 0.2, 0.08), (0, -0.1, -0.02), "Stone")
    return fy, top


def moss(loc, r=0.22, s=(1.4, 1, 0.35)):
    blob(r, loc, "Moss", s=s, detail=0, bumps=0.25, vary=0.1)


# ---- Sawmill ----------------------------------------------------------------------------------------------------------

with asset("Sawmill", fit=(5, 3, 3), tints={"Wall": "PlasterWarm", "Roof": "RoofRed"}, lean=0.03):
    # the open shed: posts, a plank back, a hanging roof
    cx, cy, w, d, top = 0.9, 0.55, 2.7, 1.5, 1.55
    box((w + 0.5, d + 0.9, 0.08), (cx - 0.1, cy - 0.35, 0.04), "Stone", bevel=0.02, vary=0.05)
    for x in (-1, 0, 1):
        box((0.14, 0.14, top - 0.08), (cx + x * (w / 2 - 0.08), cy - d / 2 + 0.08, top / 2 + 0.04), "Beam")
        box((0.5, 0.08, 0.08), (cx + x * (w / 2 - 0.08) - (0.16 if x > -1 else -0.16), cy - d / 2 + 0.08, top - 0.22), "Beam", ry=40 if x > -1 else -40)
    box((w, 0.1, top - 0.08), (cx, cy + d / 2 - 0.05, top / 2 + 0.04), "Wood", vary=0.05)
    for i in range(5):
        box((0.05, 0.03, top - 0.1), (cx - w / 2 + 0.3 + i * 0.52, cy + d / 2 - 0.11, top / 2 + 0.04), "Beam")
    box((w, 0.12, 0.12), (cx, cy - d / 2 + 0.08, top - 0.06), "BeamDark")
    gable(w, d, 0.8, (cx, cy, top), ridge="x", courses=4, over=0.2, sag=0.09, ends=0.16)
    # the sawyer's room at the end of the shed
    box((0.9, d - 0.1, top - 0.1), (cx + w / 2 - 0.45, cy + 0.02, top / 2 + 0.03), 1.0, "Wall")
    with at((cx + w / 2 - 0.45, cy - d / 2 + 0.07, 0.08)):
        door(0.3, 0.56, arch=False, knob=False, step=None)
        frame(0.9, top - 0.2, brace=None)
    with at((cx + w / 2 - 0.45, cy - d / 2 + 0.07, 1.05)):
        window(0.22, 0.2, sill=False)
    with at((cx + w / 2, cy, 0.85), rz=90):
        window(0.3, 0.3, shutters="RoofGreenDark")
    # the saw bench in front, the log on it and the blade in the log
    bx, by = 0.1, -0.78
    for x in (-0.75, 0.75):
        box((0.12, 0.5, 0.42), (bx + x, by, 0.29), "Beam")
    box((2.0, 0.6, 0.1), (bx, by, 0.52), "Wood", vary=0.05)
    log((bx - 0.2, by + 0.02, 0.8), (bx + 0.95, by + 0.02, 0.8), 0.23)
    with at((bx - 0.45, by + 0.04, 0.84)):
        outline(cogpoints(12, 0.5, 0.6, square=False), 0.035, "Iron", "Saw")
        lathe([(0.12, 0), (0.12, 0.08)], 8, (0, 0.02, 0), "Red", "Saw", rx=90)
        spin("Saw", (0, 1, 0), 2.0, (0, 0, 0))
    blob(0.3, (bx - 0.5, by - 0.42, 0.06), "Straw", s=(1.4, 0.8, 0.5), detail=0, bumps=0.1)
    # logs waiting, held by stakes
    for x, z in ((-1.42, 0.3), (-2.0, 0.3), (-1.71, 0.8)):
        log((x, -0.55 + (0.1 if z > 0.5 else 0), z), (x, 1.2, z), 0.29)
    for x in (-2.33, -1.09):
        box((0.08, 0.08, 0.75), (x, 0.9, 0.37), "BeamDark", ry=4 if x > -2 else -4)
        box((0.08, 0.08, 0.75), (x, -0.25, 0.37), "BeamDark", ry=4 if x > -2 else -4)
    # fresh planks, a stump with the axe in it
    for i in range(4):
        box((1.25, 0.34, 0.07), (-1.55 + (i % 2) * 0.06, -1.12, 0.05 + i * 0.08), "WoodLight", rz=(i - 1.5) * 4, vary=0.06)
    cyl(0.17, 0.24, (1.9, -0.95, 0), "Bark", n=7)
    cyl(0.14, 0.012, (1.9, -0.95, 0.24), "WoodLight", n=7)
    box((0.04, 0.04, 0.5), (1.96, -0.95, 0.5), "Wood", ry=-28)
    box((0.16, 0.035, 0.12), (1.86, -0.95, 0.3), "Iron", ry=-28)
    moss((cx - 0.9, cy - 0.5, top + 0.33), 0.2, (1.6, 1, 0.3))


# ---- Weaver -----------------------------------------------------------------------------------------------------------

with asset("Weaver", fit=(3, 3, 3), tints={"Wall": "PlasterWarm", "Roof": "RoofPlum"}, lean=0.05):
    cx, cy, w, d = 0.52, 0.48, 1.45, 1.6
    fy, top = cottage(cx, cy, w, d, h=1.2, rise=1.0, ridge="y", door_dx=0.3, doorc="RoofPlumDark")
    with at((cx - 0.3, fy, 0.78)):
        window(0.26, 0.3, shutters="RoofPlumDark", box_="Wood")
    with at((cx, fy - 0.07, top + 0.4)):
        round_window(0.15)
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3)
    chimney(0.7, (cx + 0.38, cy + 0.4, top + 0.45), w=0.18)
    moss((cx + 0.45, cy - 0.3, top + 0.62), 0.2, (1, 1.5, 0.3))
    # new cloth drying in the wind
    ry_, rz_ = -0.68, 2.3
    for x in (-0.42, -1.36):
        box((0.09, 0.09, rz_), (x, ry_, rz_ / 2), "Beam")
        box((0.34, 0.07, 0.07), (x, ry_, 0.2), "Beam", ry=55 if x < -1 else -55)
    box((1.12, 0.08, 0.08), (-0.89, ry_, rz_), "BeamDark")
    for i, (c, ln, piece) in enumerate((("Coral", 1.75, "ClothA"), ("Yellow", 1.35, "ClothB"), ("RoofTeal", 1.6, "ClothA"))):
        x = -1.17 + i * 0.28
        box((0.25, 0.03, ln * 0.55), (x, ry_ - 0.07, rz_ - ln * 0.275), c, piece)
        box((0.25, 0.03, ln * 0.47), (x, ry_ - 0.1, rz_ - ln * 0.55 - ln * 0.225), c, piece, rx=-7, vary=0.05)
        box((0.25, 0.1, 0.03), (x, ry_ - 0.03, rz_ + 0.05), c, piece)
    sway("ClothA", (1, 0, 0), 7, (-0.89, ry_, rz_))
    sway("ClothB", (1, 0, 0), 9, (-0.89, ry_, rz_))
    # a ball of wool as big as the weaver, a small one, baskets
    blob(0.42, (-0.3, -1.08, 0.4), "Pink", detail=1, bumps=0.02, vary=0.05)
    with at((-0.3, -1.08, 0.4), rx=50, ry=25):
        ring(0.39, 0.45, 0.05, 10, "Red")
    with at((-0.3, -1.08, 0.4), rx=-40, ry=-35):
        ring(0.39, 0.45, 0.05, 10, "Red")
    blob(0.2, (0.3, -1.22, 0.2), "Blue", detail=1, bumps=0.03, vary=0.05)
    cyl(0.2, 0.2, (-1.12, 0.1, 0), "WoodLight", n=7, r2=0.24)
    for i, c in enumerate(("Yellow", "Coral", "RoofTeal")):
        blob(0.1, (-1.12 + math.cos(i * 2.1) * 0.1, 0.1 + math.sin(i * 2.1) * 0.1, 0.24), c, detail=0, bumps=0.05)
    # rolls of cloth leaning on the house
    for i, c in enumerate(("RoofTeal", "Coral")):
        rod((-0.42 + i * 0.16, 0.25 + i * 0.3, 0), (-0.26 + i * 0.05, 0.25 + i * 0.3, 0.8), 0.08, c, n=6)
    blob(0.17, (-1.2, 0.85, 0.1), "Leaf", s=(1.2, 1, 0.8), detail=0)


# ---- Windmill ---------------------------------------------------------------------------------------------------------

with asset("Windmill", fit=(3, 3, 5), tints={"Wall": "Plaster", "Roof": "RoofRed"}, lean=0.03):
    ty = 0.35
    lathe([(1.04, 0), (0.98, 0.5), (0.9, 0.56)], 10, (0, ty, 0), "StoneDark", vary=0.08)
    stones(1.3, 0.2, 0.22, (0.2, ty - 0.98, 0), "Stone", n=4)
    lathe([(0.9, 0.5), (0.8, 1.7), (0.69, 2.95)], 10, (0, ty, 0), 1.0, "Wall")
    # the gallery and its rail
    lathe([(0.78, 1.5), (1.13, 1.64), (1.13, 1.72)], 10, (0, ty, 0), "Beam")
    with at((0, ty, 1.98)):
        ring(1.06, 1.12, 0.05, 10, "BeamDark")
    for i in range(5):
        a = math.radians(18 + i * 72)
        box((0.05, 0.05, 0.3), (1.09 * math.cos(a), ty + 1.09 * math.sin(a), 1.86), "Beam")
    # the cap, the shaft's little house and the tail pole
    spire(0.7, 1.0, (0, ty, 2.95), n=10, courses=3, flare=0.14)
    blob(0.07, (0, ty, 3.98), "Gold", detail=0, bumps=0)
    hub = (0, -0.72, 3.38)
    box((0.42, 0.6, 0.36), (0, ty - 0.52, 3.3), 0.82, "Roof")
    gable(0.42, 0.6, 0.16, (0, ty - 0.52, 3.48), ridge="y", courses=1, over=0.05, sag=0, ends=0.04, c=0.9)
    rod((0, -0.5, hub[2]), (0, hub[1] + 0.02, hub[2]), 0.07, "BeamDark", n=6)
    rod((0, ty + 0.5, 3.2), (0, ty + 1.08, 1.75), 0.04, "Beam")
    rod((0, ty + 1.08, 1.75), (0.0, ty + 1.08, 1.98), 0.03, "BeamDark")
    # the sails
    with at(hub):
        for i in range(4):
            with at((0, 0, 0), ry=20 + i * 90):
                box((0.07, 0.06, 1.36), (0, 0, 0.68), "Beam", "Sails")
                box((0.4, 0.02, 0.98), (0.22, 0.01, 0.86), "White" if i % 2 == 0 else "Yellow", "Sails", vary=0.04)
                for z in (0.38, 0.86, 1.34):
                    box((0.44, 0.03, 0.035), (0.21, -0.012, z), "Beam", "Sails")
                box((0.03, 0.03, 0.98), (0.42, -0.012, 0.86), "Beam", "Sails")
        lathe([(0.13, 0), (0.1, 0.1), (0, 0.16)], 6, (0, 0, 0), "Gold", "Sails", rx=90)
        spin("Sails", (0, 1, 0), 0.6, (0, 0, 0))
    with at((0, ty - 0.9, 0.12)):
        door(0.36, 0.72, arch=True, knob=False, c="Wood", depth=0.1)
    with at((0, ty - 0.71, 2.35)):
        round_window(0.15)
    with at((0, ty, 1.1), rz=72):
        with at((0, -0.83, 0)):
            window(0.2, 0.3)
    with at((0, ty, 2.3), rz=108):
        with at((0, -0.73, 0)):
            window(0.18, 0.24, sill=False)
    # flour, a millstone leaning on the wall, moss
    sack((0.98, -0.86, 0), "Sand", 0.22)
    sack((1.2, -1.2, 0), "Marble", 0.2)
    sack((0.75, -1.22, 0), "Marble", 0.18)
    lathe([(0.3, 0), (0.3, 0.1)], 8, (-0.95, -0.62, 0.28), "StoneLight", rx=72, rz=-30)
    box((0.08, 0.12, 0.08), (-0.975, -0.67, 0.29), "Coal", rx=72, rz=-30)
    moss((-0.62, ty - 0.72, 0.52), 0.2, (1.3, 1, 0.5))
    blob(0.2, (-1.1, 0.95, 0.12), "Leaf", s=(1.2, 1, 0.8), detail=0)


# ---- Bakery -----------------------------------------------------------------------------------------------------------

with asset("Bakery", fit=(3, 3, 3), tints={"Wall": "Plaster", "Roof": "RoofOrange"}, lean=0.05):
    cx, cy, w, d = 0.55, 0.42, 1.4, 1.6
    fy, top = cottage(cx, cy, w, d, h=1.15, rise=1.0, ridge="y", door_dx=-0.28, doorc="Wood")
    with at((cx + 0.3, fy, 0.75)):
        window(0.3, 0.3, box_="Wood")
        box((0.5, 0.3, 0.03), (0, -0.16, 0.3), 0.9, "Roof", rx=-20)
    with at((cx, fy - 0.07, top + 0.42)):
        window(0.2, 0.22, sill=False)
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3)
    # the big loaf over the door, swaying
    p = sign(cx - 0.02, fy - 0.07, top + 0.08, c="BeamDark", w=0.5, h=0.05, out=0.2)
    with at((p[0], p[1] + 0.02, p[2] - 0.2)):
        blob(0.17, (0, 0, 0), "Bread", "Sign", s=(1.7, 0.8, 0.8), detail=1, bumps=0.04, vary=0.03)
        for x in (-0.12, 0.0, 0.12):
            box((0.03, 0.16, 0.03), (x, -0.06, 0.1), "Sand", "Sign", rz=25)
    # the oven leans on the house, its chimney is the tallest thing in the street
    ox, oy = -0.72, 0.2
    box((1.3, 1.5, 0.3), (ox, oy, 0.15), "StoneDark", bevel=0.03, vary=0.06)
    dome(0.62, 1.05, (ox, oy, 0.28), n=10, rings=4, c="Brick", piece="Trim", vary=0.1, squash=(1, 1.15))
    glow_arch(0.5, 0.52, (ox, oy - 0.7, 0.3), depth=0.12)
    box((0.9, 0.3, 0.05), (ox, oy - 0.82, 0.3), "Stone")
    box((0.34, 0.34, 1.0), (ox - 0.12, oy + 0.42, 1.4), "Brick", taper=0.85, vary=0.08)
    box((0.3, 0.3, 0.75), (ox - 0.1, oy + 0.42, 2.2), "BrickDark", taper=0.9, vary=0.08, ry=3)
    box((0.36, 0.36, 0.07), (ox - 0.08, oy + 0.42, 2.58), "StoneDark")
    smoke((ox - 0.08, oy + 0.42, 2.66))
    # bread on a table, a peel, firewood, flour
    tz = table((0.72, -1.15, 0), 0.95, 0.42, 0.34)
    box((0.99, 0.46, 0.015), (0.72, -1.15, tz + 0.005), "White")
    loaf((0.5, -1.15, tz), 0.95, rz=12)
    blob(0.11, (0.92, -1.08, tz + 0.08), "Bread", s=(1, 1, 0.75), detail=0, bumps=0.05)
    blob(0.1, (1.05, -1.24, tz + 0.07), "Sand", s=(1, 1, 0.75), detail=0, bumps=0.05)
    blob(0.1, (0.82, -1.27, tz + 0.07), "Bread", s=(1, 1, 0.75), detail=0, bumps=0.05)
    rod((-0.05, oy - 0.62, 0.0), (-0.12, oy - 0.5, 1.15), 0.025, "WoodLight")
    box((0.2, 0.03, 0.26), (-0.13, oy - 0.48, 1.25), "WoodLight", rx=-6)
    for i in range(3):
        log((-1.38, -0.95 + i * 0.15, 0.08), (-0.9, -0.98 + i * 0.15, 0.08), 0.075, n=5)
    for i in range(2):
        log((-1.36, -0.88 + i * 0.15, 0.21), (-0.88, -0.9 + i * 0.15, 0.21), 0.075, n=5)
    sack((-0.15, -1.2, 0), "Marble", 0.19)
    moss((ox + 0.2, oy + 0.1, 1.2), 0.2, (1.2, 1.2, 0.3))


# ---- Brickworks -------------------------------------------------------------------------------------------------------

with asset("Brickworks", fit=(5, 3, 3), tints={"Wall": "PlasterWarm", "Roof": "RoofOrange"}, lean=0.03):
    kx, ky = 1.35, 0.3
    # the bottle kiln
    lathe([(1.08, 0), (1.05, 0.24)], 10, (kx, ky, 0), "StoneDark", vary=0.08)
    lathe([(0.98, 0.2), (0.96, 1.15), (0.8, 1.55), (0.52, 2.2), (0.42, 2.62)], 10, (kx, ky, 0), "Brick", vary=0.1)
    lathe([(0.99, 1.08), (0.99, 1.2)], 10, (kx, ky, 0), "BrickDark")
    lathe([(0.52, 2.56), (0.52, 2.7)], 10, (kx, ky, 0), "BrickDark")
    lathe([(0.34, 2.7), (0.34, 2.72)], 10, (kx, ky, 0), "Coal")
    glow_arch(0.62, 0.8, (kx, ky - 0.96, 0.2), depth=0.14)
    for a in (55, -55):
        with at((kx, ky, 0), rz=a):
            box((0.3, 0.1, 0.36), (0, -0.95, 0.5), "StoneLight")
            box((0.2, 0.02, 0.26), (0, -1.0, 0.5), GLOW, "Glass")
    smoke((kx, ky, 2.8))
    # the drying shed: bricks in rows under a hanging roof
    cx, cy, w, d, top = -1.15, 0.45, 2.3, 1.7, 1.35
    for x in (-1, 1):
        for y in (-1, 1):
            box((0.13, 0.13, top), (cx + x * (w / 2 - 0.07), cy + y * (d / 2 - 0.07), top / 2), "Beam")
    box((w, 0.08, 0.8), (cx, cy + d / 2 - 0.05, top - 0.4), "Wood", vary=0.05)
    box((w, 0.1, 0.1), (cx, cy - d / 2 + 0.07, top - 0.05), "BeamDark")
    gable(w, d, 0.7, (cx, cy, top), ridge="x", courses=4, over=0.18, sag=0.08, ends=0.14)
    # the little counting room under the same roof
    box((0.75, d - 0.3, top - 0.02), (cx - w / 2 + 0.42, cy + 0.08, top / 2), 1.0, "Wall")
    with at((cx - w / 2 + 0.42, cy - d / 2 + 0.23, 0)):
        door(0.28, 0.55, arch=False, knob=False, step=None)
    with at((cx - w / 2 + 0.42, cy - d / 2 + 0.23, 0.95)):
        window(0.2, 0.18, sill=False)
    with at((cx - w / 2 + 0.045, cy + 0.08, 0.7), rz=270):
        window(0.3, 0.3, shutters="RoofOrangeDark", box_="Wood")
    for i, c in enumerate(("BrickDark", "Brick")):
        box((0.6, 0.4, 0.22), (0.25, 1.0, 0.11 + i * 0.23), c, vary=0.14, rz=i * 6 - 3)
    chimney(0.5, (cx - w / 2 + 0.4, cy + 0.3, top + 0.3), w=0.16, smokes=False)
    for i, (bw, c) in enumerate(((1.25, "Brick"), (1.1, "BrickDark"), (0.8, "Brick"))):
        box((bw, 0.62, 0.26), (cx + 0.42 + i * 0.03, cy + 0.15, 0.13 + i * 0.27), c, vary=0.14, rz=i * 3 - 2)
    for i in range(3):
        box((0.36, 0.2, 0.14), (-0.5 + i * 0.5, -1.15 + (i % 2) * 0.1, 0.07), "Copper", rz=i * 24 - 20, vary=0.1)
    box((0.36, 0.2, 0.14), (-0.02, -1.1, 0.21), "Brick", rz=30)
    # clay: a heap, a barrow
    blob(0.36, (-1.75, -1.0, 0.08), "Ore", s=(1.3, 0.9, 0.6), detail=1, bumps=0.15, vary=0.08)
    box((0.04, 0.04, 0.6), (-1.6, -0.95, 0.45), "Wood", ry=20)
    with at((-0.95, -0.95, 0), rz=-20):
        box((0.5, 0.36, 0.2), (0, 0, 0.3), "Wood", taper=1.25)
        blob(0.2, (0, 0, 0.4), "Ore", s=(1.1, 0.8, 0.5), detail=0)
        lathe([(0.13, 0), (0.13, 0.06)], 8, (0.32, 0.03, 0.13), "BeamDark", rx=90)
        for y in (-0.16, 0.16):
            box((0.5, 0.04, 0.04), (-0.4, y, 0.3), "Beam", ry=-8)
            box((0.04, 0.04, 0.2), (-0.15, y, 0.1), "Beam")
    moss((cx + 0.6, cy - 0.45, top + 0.28), 0.2, (1.6, 1, 0.3))


# ---- Soap Maker -------------------------------------------------------------------------------------------------------

with asset("SoapMaker", fit=(3, 3, 3), tints={"Wall": "PlasterMint", "Roof": "RoofTeal"}, lean=0.05):
    cx, cy, w, d = 0.52, 0.46, 1.45, 1.6
    fy, top = cottage(cx, cy, w, d, h=1.2, rise=0.95, ridge="x", door_dx=0.3, doorc="RoofTealDark", over=0.2)
    with at((cx - 0.3, fy, 0.75)):
        window(0.28, 0.3, shutters="RoofTealDark")
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3, box_="Wood")
    with at((cx + w / 2, cy, top + 0.45), rz=90):
        round_window(0.13)
    # a dormer looking at the street
    with at((cx - 0.1, fy + 0.3, top + 0.12)):
        box((0.4, 0.5, 0.34), (0, 0.15, 0.17), 0.96, "Wall")
        gable(0.4, 0.5, 0.2, (0, 0.15, 0.34), ridge="y", courses=1, over=0.06, sag=0, ends=0.05, wall=0.9)
        with at((0, -0.1, 0.17)):
            window(0.2, 0.2, sill=False)
    # the copper pipe that lets the steam out
    px, py = cx + 0.42, cy + 0.42
    cyl(0.1, 1.1, (px, py, top + 0.3), "Copper", n=7)
    lathe([(0.1, 0), (0.2, 0.06), (0.0, 0.2)], 7, (px, py, top + 1.4), "Copper")
    smoke((px, py, top + 1.5))
    # the vat over its fire, foam running over
    vx, vy = -0.72, -0.62
    stones(1.25, 1.2, 0.2, (vx, vy, 0), "StoneDark", n=4)
    lathe([(0.45, 0.02), (0.45, 0.16)], 8, (vx, vy, 0), GLOW, "Glass")
    lathe([(0.48, 0.16), (0.62, 0.4), (0.62, 0.88), (0.66, 0.92), (0.55, 0.93)], 10, (vx, vy, 0), "Copper", vary=0.05)
    lathe([(0.635, 0.56), (0.635, 0.66)], 10, (vx, vy, 0), "Gold")
    blob(0.5, (vx, vy, 0.93), "White", s=(1.05, 1.05, 0.5), detail=1, bumps=0.2, vary=0.02)
    blob(0.2, (vx + 0.5, vy - 0.3, 0.8), "White", s=(1, 1, 1.2), detail=0, bumps=0.2, vary=0.02)
    blob(0.15, (vx + 0.55, vy - 0.36, 0.52), "White", detail=0, bumps=0.2, vary=0.02)
    # bubbles, up and away
    for i, (bx, bz, by, r) in enumerate(((-0.45, 1.6, -0.75, 0.2), (-1.02, 1.98, -0.55, 0.25), (-0.62, 2.5, -0.65, 0.16), (-1.2, 1.4, -0.95, 0.12))):
        blob(r, (bx, by, bz), "Crystal" if i % 2 else "Pink", "Bubbles", detail=1 if r > 0.18 else 0, bumps=0, vary=0)
        box((r * 0.3, r * 0.1, r * 0.3), (bx + r * 0.4, by - r * 0.85, bz + r * 0.4), "White", "Bubbles", ry=45)
    sway("Bubbles", (0, 1, 0), 10, (vx, vy, 0.9))
    # soap: cut bars on a table, a drying shelf on the wall
    tz = table((0.85, -1.15, 0), 0.8, 0.4, 0.32)
    for i, c in enumerate(("Pink", "GrassLight", "Purple", "Yellow", "Crystal")):
        box((0.2, 0.14, 0.1), (0.6 + (i % 3) * 0.24, -1.15 + (i // 3) * 0.03, tz + 0.05 + (i // 3) * 0.1), c, rz=i * 14 - 20)
    for z in (0.55, 0.85):
        box((0.5, 0.12, 0.03), (-0.02, fy + 0.2, z), "Beam")
    box((0.04, 0.1, 0.9), (0.2, fy + 0.2, 0.45), "Beam")
    box((0.04, 0.1, 0.9), (-0.24, fy + 0.2, 0.45), "Beam")
    for i, c in enumerate(("Purple", "Pink", "GrassLight", "Yellow")):
        box((0.13, 0.1, 0.09), (-0.13 + (i % 2) * 0.22, fy + 0.2, 0.61 + (i // 2) * 0.3), c)
    blob(0.17, (-1.2, 0.75, 0.1), "Leaf", s=(1.2, 1, 0.8), detail=0)


# ---- Heart Forge ------------------------------------------------------------------------------------------------------

with asset("HeartForge", fit=(5, 3, 4), tints={"Roof": "RoofRedDark"}, lean=0.02):
    hy = 0.46
    # the hearth: a hill of stone with a heart for a mouth
    box((3.3, 2.0, 0.3), (0, hy - 0.1, 0.15), "StoneDark", bevel=0.04, vary=0.06)
    box((2.9, 1.7, 2.45), (0, hy, 1.5), "StoneShade", taper=0.9, bevel=0.06, vary=0.05)
    for sx in (-1, 1):
        box((0.5, 0.5, 2.0), (sx * 1.35, hy - 0.75, 1.25), "StoneDark", taper=0.8, bevel=0.04, vary=0.06)
    stones(3.0, 0.2, 0.26, (0, hy - 0.98, 0.3), "Stone", n=7)
    fy = hy - 0.85 + 0.03
    with at((0, fy + 0.04, 1.5)):
        outline([(1.05 * math.cos(a), 0.95 * math.sin(a)) for a in [math.pi * 2 * i / 12 for i in range(12)]], 0.06, "Dark")
    with at((0, fy - 0.03, 1.02)):
        outline(heartpoints(1.5), 0.08, GLOW, "Heart")
        sway("Heart", (0, 1, 0), 2, (0, 0, 0.5))
    box((2.4, 0.6, 0.3), (0, hy - 1.0, 0.45), "Stone", bevel=0.04, vary=0.05)
    # a hood of tiles, the chimney through it
    box((3.2, 1.95, 0.16), (0, hy, 2.76), "StoneDark", bevel=0.03, vary=0.05)
    spire(1.0, 0.75, (0, hy, 2.84), n=4, courses=3, flare=0.1, turn=45, tip=0.45, squash=(2.1, 1.22))
    box((1.25, 0.95, 0.75), (0, hy, 3.45), "StoneDark", taper=0.8, vary=0.06, ry=2)
    box((1.15, 0.9, 0.12), (0.01, hy, 3.86), "StoneShade", bevel=0.02)
    lathe([(0.3, 0), (0.3, 0.02)], 8, (0.01, hy, 3.92), "Coal", squash=(1.3, 1))
    smoke((0, hy, 3.96))
    # copper veins that run from it
    for sx in (-1, 1):
        rod((sx * 1.3, hy - 0.2, 1.9), (sx * 2.25, hy - 0.2, 1.9), 0.1, "Copper", n=6)
        rod((sx * 2.25, hy - 0.2, 1.82), (sx * 2.25, hy - 0.2, 3.5), 0.1, "Copper", n=6)
        lathe([(0.15, 0), (0.15, 0.1)], 6, (sx * 2.25, hy - 0.2, 3.5), "Copper")
        lathe([(0.14, 0), (0.14, 0.08)], 6, (sx * 2.25, hy - 0.2, 2.6), "Gold")
        box((0.16, 0.16, 1.8), (sx * 2.25, hy - 0.02, 0.9), "StoneDark", taper=0.8)
    # bellows as fat as a frog
    bx, by = 1.75, -0.78
    box((1.0, 0.7, 0.14), (bx, by, 0.28), "Beam")
    box((0.12, 0.6, 0.22), (bx - 0.3, by, 0.11), "BeamDark")
    box((0.12, 0.6, 0.22), (bx + 0.3, by, 0.11), "BeamDark")
    blob(0.42, (bx, by, 0.62), "Red", "Bellows", s=(1.15, 0.85, 0.7), detail=1, bumps=0.06, vary=0.04)
    box((1.05, 0.7, 0.09), (bx - 0.02, by, 0.95), "WoodLight", "Bellows", ry=-10)
    rod((bx + 0.45, by, 1.03), (bx + 0.68, by, 1.14), 0.04, "Wood", "Bellows")
    rod((bx - 0.45, by, 0.5), (bx - 0.8, by + 0.2, 0.6), 0.06, "IronDark")
    sway("Bellows", (0, 1, 0), 6, (bx - 0.45, by, 0.35))
    # the anvil and what is on it, coal, a trough to quench
    ax, ay = -1.55, -0.95
    cyl(0.3, 0.42, (ax, ay, 0), "Bark", n=7)
    box((0.42, 0.3, 0.14), (ax, ay, 0.49), "IronDark", taper=1.4)
    box((0.9, 0.34, 0.16), (ax, ay, 0.64), "IronDark", bevel=0.03)
    lathe([(0.1, 0), (0.0, 0.3)], 5, (ax - 0.43, ay, 0.64), "IronDark", ry=-90)
    box((0.5, 0.1, 0.06), (ax + 0.05, ay, 0.75), "Glow", rz=14)
    box((0.06, 0.06, 0.55), (ax + 0.55, ay + 0.2, 0.32), "Wood", ry=-18)
    box((0.26, 0.14, 0.14), (ax + 0.63, ay + 0.2, 0.6), "Iron", ry=-18)
    blob(0.34, (-0.55, -1.15, 0.06), "Coal", s=(1.3, 0.8, 0.6), detail=1, bumps=0.2, vary=0.15)
    box((0.7, 0.34, 0.26), (0.6, -1.2, 0.13), "Wood", taper=1.15, rz=-8)
    box((0.62, 0.26, 0.02), (0.6, -1.2, 0.25), "Water", rz=-8)
    moss((-1.0, hy - 0.5, 2.9), 0.22, (1.5, 1, 0.3))


# ---- Toolsmith --------------------------------------------------------------------------------------------------------

with asset("Toolsmith", fit=(3, 3, 3), tints={"Wall": "Stone", "Roof": "RoofBlue"}, lean=0.04):
    cx, cy, w, d = 0.52, 0.5, 1.45, 1.6
    fy, top = cottage(cx, cy, w, d, h=1.2, rise=0.95, ridge="y", door_dx=-0.02, doorc="BeamDark", timber="BeamDark", door_w=0.38)
    stones(w + 0.1, 0.12, 0.24, (cx, fy, 0.1), "StoneDark", n=5)
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3, c="BeamDark", bars=True)
    # a cog turns over the door
    with at((cx, fy - 0.1, top + 0.42)):
        outline(cogpoints(7, 0.2, 0.28), 0.06, "Gold", "Cog")
        lathe([(0.08, 0), (0.08, 0.09)], 6, c="IronDark", piece="Cog", rx=90)
        spin("Cog", (0, 1, 0), 0.5, (0, 0, 0))
    # the forge chimney at the back
    box((0.36, 0.36, 1.5), (cx + 0.4, cy + 0.45, top + 0.6), "StoneDark", taper=0.8, vary=0.08)
    box((0.36, 0.36, 0.07), (cx + 0.4, cy + 0.45, top + 1.36), "StoneShade")
    smoke((cx + 0.4, cy + 0.45, top + 1.45))
    # a lean-to with the fire in it
    lx = cx - w / 2 - 0.3
    box((0.6, 0.9, 0.5), (lx, cy + 0.2, 0.25), "StoneDark", bevel=0.03, vary=0.06)
    box((0.4, 0.5, 0.04), (lx, cy + 0.1, 0.51), GLOW, "Glass")
    blob(0.14, (lx, cy + 0.25, 0.52), "Coal", s=(1.2, 1.5, 0.5), detail=0, vary=0.15)
    box((0.07, 0.07, 1.2), (lx - 0.26, cy - 0.2, 0.6), "BeamDark")
    box((0.74, 1.15, 0.06), (lx - 0.02, cy + 0.2, 1.3), 0.85, "Roof", ry=18, vary=0.06)
    # one hammer for a golem's hand
    with at((-0.78, -0.75, 0), ry=5, rx=-4):
        box((0.17, 0.17, 2.1), (0, 0, 1.05), "WoodLight", taper=0.85)
        box((0.95, 0.5, 0.5), (0, 0, 2.2), "Iron", bevel=0.05)
        for sx in (-1, 1):
            box((0.1, 0.58, 0.58), (sx * 0.47, 0, 2.2), "IronDark", bevel=0.03)
        box((0.24, 0.24, 0.12), (0, 0, 1.85), "Gold")
    stones(0.6, 0.5, 0.18, (-0.78, -0.75, 0), "Stone", n=4)
    # the anvil and the iron on it, a grindstone, tools on the wall
    ax, ay = 0.0, -1.15
    cyl(0.24, 0.36, (ax, ay, 0), "Bark", n=7)
    box((0.3, 0.24, 0.1), (ax, ay, 0.41), "IronDark", taper=1.4)
    box((0.7, 0.28, 0.13), (ax, ay, 0.52), "IronDark", bevel=0.025)
    lathe([(0.08, 0), (0.0, 0.24)], 5, (ax - 0.33, ay, 0.52), "IronDark", ry=-90)
    box((0.4, 0.08, 0.05), (ax + 0.02, ay, 0.61), GLOW, rz=14)
    with at((1.05, -1.05, 0)):
        for sx in (-1, 1):
            box((0.06, 0.3, 0.42), (sx * 0.12, 0, 0.21), "Beam")
        lathe([(0.26, -0.045), (0.26, 0.045)], 9, (0, 0, 0.42), "StoneLight", ry=90)
        rod((-0.2, 0, 0.42), (0.26, 0, 0.42), 0.025, "IronDark")
    with at((cx + 0.45, fy, 0.62)):
        box((0.36, 0.03, 0.04), (0, -0.02, 0.2), "BeamDark")
        box((0.03, 0.03, 0.34), (-0.1, -0.03, 0.03), "WoodLight")
        box((0.12, 0.04, 0.07), (-0.1, -0.03, 0.2), "Iron")
        box((0.03, 0.03, 0.34), (0.08, -0.03, 0.03), "WoodLight")
        box((0.1, 0.03, 0.12), (0.08, -0.03, -0.1), "Iron")
    with at((cx - 0.45, fy, 0.8)):
        window(0.22, 0.26, c="BeamDark")
    moss((-1.25, -0.3, 0.06), 0.2, (1.2, 1, 0.5))


# ---- Cookhouse --------------------------------------------------------------------------------------------------------

with asset("Cookhouse", fit=(3, 3, 3), tints={"Wall": "PlasterRose", "Roof": "RoofRed"}, lean=0.05):
    cx, cy, w, d = 0.52, 0.44, 1.45, 1.6
    fy, top = cottage(cx, cy, w, d, h=1.2, rise=0.95, ridge="x", door_dx=0.28, doorc="RoofRedDark", over=0.2)
    # a serving hatch with its shutter held open
    with at((cx - 0.3, fy, 0.78)):
        window(0.36, 0.3, sill=True)
        box((0.5, 0.2, 0.04), (0, -0.14, -0.2), "WoodLight")
        box((0.46, 0.3, 0.03), (0, -0.15, 0.27), 0.88, "Roof", rx=-25)
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3, shutters="RoofRedDark")
    with at((cx + w / 2, cy, top + 0.42), rz=90):
        window(0.18, 0.2, sill=False)
    box((0.3, 0.3, 1.25), (cx + 0.4, cy + 0.4, top + 0.55), "Stone", taper=0.82, vary=0.08, ry=-3)
    box((0.32, 0.32, 0.06), (cx + 0.43, cy + 0.4, top + 1.19), "StoneDark")
    # the pot could bathe a family
    px, py = -0.66, -0.7
    stones(1.1, 1.0, 0.18, (px, py, 0), "StoneDark", n=4)
    lathe([(0.42, 0.02), (0.36, 0.2)], 8, (px, py, 0), GLOW, "Glass")
    for a in (20, 110):
        with at((px, py, 0.12), rz=a):
            log((-0.6, 0, 0), (0.6, 0, 0.02), 0.075, n=5)
    lathe([(0.3, 0.2), (0.62, 0.4), (0.74, 0.8), (0.66, 1.2), (0.72, 1.3), (0.6, 1.3)], 10, (px, py, 0), "IronDark", vary=0.04)
    lathe([(0.61, 1.26), (0.61, 1.31)], 10, (px, py, 0), "Pumpkin")
    for a in (0, 180):
        with at((px, py, 1.12), rz=a):
            box((0.1, 0.24, 0.06), (0.78, 0, 0), "Iron")
    blob(0.14, (px - 0.25, py - 0.2, 1.33), "Bread", s=(1, 1, 0.6), detail=0, bumps=0.05)
    blob(0.12, (px + 0.12, py - 0.32, 1.33), "Mushroom", s=(1, 1, 0.7), detail=0, bumps=0.05)
    blob(0.1, (px - 0.1, py + 0.2, 1.33), "LeafLight", s=(1.3, 0.8, 0.5), detail=0, bumps=0.05)
    blob(0.11, (px + 0.3, py + 0.1, 1.33), "White", s=(1, 1, 0.6), detail=0, bumps=0.05)
    with at((px, py, 1.3)):
        rod((0.1, 0.0, -0.1), (0.5, 0.12, 1.3), 0.045, "WoodLight", "Spoon")
        blob(0.1, (0.52, 0.13, 1.36), "WoodLight", "Spoon", detail=0, bumps=0)
        sway("Spoon", (0, 0, 1), 14, (0, 0, 0))
    smoke((px, py, 1.7))
    # bowls on a table, a pumpkin, onions hanging
    tz = table((0.95, -1.15, 0), 0.8, 0.42, 0.34)
    for i, c in enumerate(("Blue", "Yellow", "Coral")):
        lathe([(0.07, 0), (0.12, 0.09), (0.1, 0.09)], 7, (0.7 + i * 0.25, -1.15 + (i % 2) * 0.06, tz), c)
    blob(0.2, (0.3, -1.2, 0.16), "Pumpkin", s=(1, 1, 0.8), detail=0, bumps=0.12)
    box((0.04, 0.04, 0.08), (0.3, -1.2, 0.34), "LeafDark")
    blob(0.13, (0.08, -1.0, 0.1), "Pumpkin", s=(1, 1, 0.8), detail=0, bumps=0.1)
    box((0.03, 0.03, 0.5), (cx + 0.62, fy - 0.03, 0.75), "Straw")
    for i in range(3):
        blob(0.06, (cx + 0.62, fy - 0.05, 0.95 - i * 0.16), "White" if i % 2 else "Red", detail=0, bumps=0.05)
    barrel(0.17, 0.36, (-1.22, 0.3, 0), n=7)
    moss((cx - 0.3, cy - 0.5, top + 0.4), 0.2, (1.5, 1, 0.3))


# ---- Brewery ----------------------------------------------------------------------------------------------------------

with asset("Brewery", fit=(5, 3, 3), tints={"Wall": "PlasterWarm", "Roof": "RoofGreen"}, lean=0.04):
    cx, cy, w, d = 1.25, 0.44, 1.9, 1.65
    fy, top = cottage(cx, cy, w, d, h=1.2, rise=1.0, ridge="x", door_dx=-0.45, doorc="RoofGreenDark", over=0.2, posts=1, door_w=0.36)
    with at((cx + 0.42, fy, 0.78)):
        window(0.34, 0.32, shutters="RoofGreenDark")
    with at((cx + w / 2, cy, 0.75), rz=90):
        window(0.28, 0.3)
    with at((cx + w / 2, cy, top + 0.45), rz=90):
        window(0.18, 0.2, sill=False)
    # the copper chimney of the brewing kettle
    px, py = cx + 0.55, cy + 0.42
    cyl(0.17, 0.5, (px, py, top + 0.3), "Copper", n=8, r2=0.12)
    cyl(0.12, 0.55, (px, py, top + 0.8), "Copper", n=8, r2=0.1)
    lathe([(0.15, 0), (0.15, 0.06)], 8, (px, py, top + 1.35), "Gold")
    smoke((px, py, top + 1.45))
    # hops climbing the corner
    for i in range(3):
        blob(0.15, (cx + w / 2 - 0.05 - (i % 2) * 0.12, fy - 0.03, 0.35 + i * 0.3), "LeafLight" if i % 2 else "Leaf", s=(1, 0.6, 1.1), detail=0, bumps=0.2)
    # a mug hangs over the door
    p = sign(cx - 0.45, fy, top - 0.08, c="BeamDark", w=0.34, h=0.04, out=0.2)
    cyl(0.1, 0.2, (p[0], p[1] + 0.02, p[2] - 0.24), "Yellow", "Sign", n=7)
    blob(0.11, (p[0], p[1] + 0.02, p[2] - 0.02), "White", "Sign", s=(1, 1, 0.6), detail=0, bumps=0.15)
    box((0.06, 0.03, 0.12), (p[0] + 0.13, p[1] + 0.02, p[2] - 0.14), "Yellow", "Sign")
    # the great barrel in its cradle
    bx, by, bz, r = -1.25, 0.35, 1.2, 0.98
    with at((bx, by + 1.0, bz), rx=90):
        lathe([(r * 0.8, 0), (r * 0.96, 0.4), (r, 1.0), (r * 0.96, 1.6), (r * 0.8, 2.0)], 10, c="Wood", vary=0.07)
        for z in (0.34, 0.95, 1.56):
            k = r * 1.035 if 0.5 < z < 1.5 else r * 0.975
            lathe([(k, z), (k, z + 0.1)], 10, c="Iron")
        lathe([(r * 0.72, 2.0), (r * 0.72, 2.02)], 10, c="WoodLight", vary=0.05)
    for y in (-0.3, 1.0):
        box((1.75, 0.2, 0.5), (bx, by + y - 0.35 + 0.0, 0.25), "Beam", taper=0.75)
        for sx in (-1, 1):
            box((0.3, 0.2, 0.5), (bx + sx * 0.8, by + y - 0.35, 0.45), "BeamDark", ry=sx * 35)
    rod((bx, by - 1.0, 0.62), (bx, by - 1.2, 0.62), 0.05, "Gold")
    box((0.05, 0.05, 0.14), (bx, by - 1.17, 0.7), "Gold")
    # a mug that is always full, kegs, a crate
    cyl(0.2, 0.42, (bx + 0.05, -1.12, 0), "Yellow", n=8)
    box((0.08, 0.05, 0.22), (bx + 0.3, -1.12, 0.22), "Yellow")
    blob(0.23, (bx + 0.05, -1.12, 0.44), "White", s=(1, 1, 0.6), detail=0, bumps=0.2, vary=0.02)
    barrel(0.25, 0.5, (-2.1, -1.05, 0), c="WoodLight")
    barrel(0.22, 0.46, (-0.3, -1.1, 0.22), c="Wood", ry=90, rz=20, lid=None)
    moss((bx - 0.35, by + 0.2, bz + 0.9), 0.24, (1, 1.6, 0.3))


# ---- Armory -----------------------------------------------------------------------------------------------------------

with asset("Armory", fit=(5, 3, 3), tints={"Roof": "RoofRed"}, lean=0.02):
    cx, cy, w, d, h = 0.75, 0.42, 3.0, 1.8, 1.8
    box((w + 0.14, d + 0.14, 0.3), (cx, cy, 0.15), "StoneShade", bevel=0.04, vary=0.06)
    box((w, d, h), (cx, cy, h / 2), "StoneDark", taper=0.95, vary=0.04)
    stones(w, 0.14, 0.3, (cx, cy - d / 2 - 0.02, 0.05), "Stone", n=8)
    box((w + 0.1, d + 0.1, 0.14), (cx, cy, h), "Stone", bevel=0.03, vary=0.05)
    # merlons all round
    for x in (-1.3, -0.65, 0, 0.65, 1.3):
        for y in (-1, 1):
            box((0.4, 0.26, 0.34), (cx + x, cy + y * (d / 2 - 0.1), h + 0.22), "Stone", vary=0.08, taper=0.92)
    for y in (-0.3, 0.3):
        for x in (-1, 1):
            box((0.26, 0.36, 0.34), (cx + x * (w / 2 - 0.1), cy + y, h + 0.22), "Stone", vary=0.08, taper=0.92)
    # a tent roof inside the wall walk, the flag on it
    spire(1.0, 0.95, (cx, cy, h + 0.07), n=4, courses=3, flare=0.06, turn=45, squash=(1.55, 0.8))
    rod((cx, cy, h + 0.95), (cx, cy, h + 1.42), 0.025, "BeamDark")
    box((0.42, 0.02, 0.2), (cx + 0.22, cy, h + 1.3), "Red", "Flag")
    box((0.16, 0.02, 0.2), (cx + 0.5, cy, h + 1.3), "Yellow", "Flag", taper=0.3)
    sway("Flag", (0, 0, 1), 12, (cx, cy, h + 1.3))
    fy = cy - d / 2
    # the shield over two crossed spears
    with at((cx - 0.15, fy - 0.04, 1.1)):
        for a in (-50, 50):
            with at((0, 0, 0), ry=a):
                box((0.07, 0.06, 2.1), (0, 0.0, 0), "WoodLight")
                lathe([(0.1, 0), (0.0, 0.3)], 4, (0, 0, 1.05), "Iron", squash=(1, 0.4))
        lathe([(0.62, 0), (0.62, 0.05), (0.52, 0.08)], 10, (0, -0.03, 0), "Gold", rx=90)
        lathe([(0.52, 0), (0.5, 0.1)], 10, (0, -0.06, 0), "Red", rx=90)
        box((0.14, 0.03, 0.98), (0, -0.165, 0), "White")
        box((0.98, 0.03, 0.14), (0, -0.165, 0), "White")
        blob(0.13, (0, -0.17, 0), "Gold", s=(1, 0.6, 1), detail=0, bumps=0)
    with at((cx + 1.12, fy, 0.1)):
        door(0.42, 0.72, c="BeamDark", framec="Stone", arch=True, knob=False, depth=0.08, step=None)
        box((0.5, 0.02, 0.05), (0, -0.07, 0.25), "Iron")
        box((0.5, 0.02, 0.05), (0, -0.07, 0.55), "Iron")
    with at((cx + w / 2 - 0.02, cy, 1.1), rz=90):
        window(0.14, 0.4, c="Stone", sill=False)
    with at((cx - 0.95, fy + 0.02, 1.35)):
        window(0.14, 0.34, c="Stone", sill=False)
    # for practice: a target with an arrow in it, a rack of spears, a dummy
    with at((-1.75, -0.45, 0), rz=14):
        box((0.1, 0.1, 1.5), (0, 0.3, 0.72), "Beam", rx=16)
        for sx in (-1, 1):
            box((0.08, 0.08, 1.1), (sx * 0.4, 0.12, 0.52), "Beam", rx=8, ry=-sx * 14)
        with at((0, 0, 0.95), rx=-10):
            lathe([(0.62, 0), (0.62, 0.1)], 12, c="Straw", rx=90)
            lathe([(0.6, 0.1), (0.6, 0.11)], 12, c="White", rx=90)
            lathe([(0.42, 0.1), (0.42, 0.125)], 12, c="Blue", rx=90)
            lathe([(0.2, 0.1), (0.2, 0.14)], 8, c="Yellow", rx=90)
            rod((0.06, -0.12, 0.04), (0.14, -0.62, 0.12), 0.02, "Beam")
            box((0.1, 0.1, 0.02), (0.135, -0.56, 0.11), "Red", rx=80)
    with at((-0.2, -1.2, 0)):
        for sx in (-1, 1):
            box((0.07, 0.3, 0.7), (sx * 0.35, 0, 0.35), "Beam")
        box((0.8, 0.07, 0.07), (0, 0, 0.62), "BeamDark")
        for i in range(4):
            x = -0.24 + i * 0.16
            rod((x, 0.1, 0.02), (x, -0.05, 1.25), 0.02, "WoodLight")
            lathe([(0.05, 0), (0.0, 0.16)], 4, (x, -0.05, 1.25), "Iron", rx=-7)
    box((0.5, 0.34, 0.3), (0.75, -1.2, 0.15), "Wood", vary=0.05, rz=8)
    box((0.54, 0.38, 0.04), (0.75, -1.2, 0.31), "BeamDark", rz=8)
    moss((cx + 1.2, cy - 0.85, h + 0.1), 0.18, (1.4, 1, 0.4))
    moss((cx - 1.5, cy - 0.3, 0.3), 0.2, (0.5, 1.2, 0.6))


# ---- Jeweller ---------------------------------------------------------------------------------------------------------

with asset("Jeweller", fit=(3, 3, 3), tints={"Wall": "Marble", "Roof": "RoofPlum"}, lean=0.02):
    jy = 0.25
    lathe([(1.25, 0), (1.22, 0.12), (1.12, 0.2)], 12, (0, jy - 0.05, 0), "StoneLight", vary=0.04)
    lathe([(1.0, 0.18), (1.0, 1.4)], 12, (0, jy, 0), 1.0, "Wall", turn=15)
    lathe([(1.02, 1.38), (1.12, 1.44), (1.12, 1.52), (1.0, 1.56)], 12, (0, jy, 0), "Gold", turn=15)
    dome(1.04, 0.72, (0, jy, 1.54), n=12, rings=3, squash=(1, 1))
    # a lantern on the dome and the gem in its setting
    lathe([(0.34, 0), (0.3, 0.1)], 8, (0, jy, 2.2), "Gold")
    lathe([(0.24, 0), (0.24, 0.26)], 8, (0, jy, 2.26), "#ffe9a8", "Glass")
    for i in range(4):
        a = math.radians(45 + i * 90)
        box((0.05, 0.05, 0.3), (0.24 * math.cos(a), jy + 0.24 * math.sin(a), 2.4), "Gold")
    lathe([(0.34, 0), (0.2, 0.1), (0.14, 0.12)], 8, (0, jy, 2.52), "Gold")
    lathe([(0.0, -0.3), (0.24, 0.0), (0.0, 0.3)], 4, (0, jy, 2.92), "Gem", "Gem", vary=0.1)
    lathe([(0.0, -0.3), (0.24, 0.0), (0.0, 0.3)], 4, (0, jy, 2.92), "Gem", "Gem", turn=45, vary=0.14, squash=(0.8, 0.8))
    spin("Gem", (0, 0, 1), 0.5, (0, jy, 2.92))
    # the shop window with today's work under a pink awning
    fy = jy - 1.0
    with at((0, fy + 0.03, 0)):
        box((0.86, 0.08, 0.62), (0, -0.01, 0.88), "Gold")
        box((0.74, 0.02, 0.5), (0, -0.06, 0.88), "#ffe9a8", "Glass")
        box((0.04, 0.03, 0.5), (0, -0.075, 0.88), "Gold")
        box((1.0, 0.3, 0.07), (0, -0.12, 0.54), "Gold", bevel=0.015)
        box((0.9, 0.14, 0.4), (0, -0.04, 0.33), "Marble")
        for i, c in enumerate(("GemTeal", "Red", "Gem")):
            lathe([(0.0, -0.09), (0.075, 0.0), (0.0, 0.09)], 4, ((i - 1) * 0.3, -0.18, 0.68), c, vary=0.1)
        for i in range(4):
            x = -0.42 + i * 0.28
            sweep([(-0.46, 0), (-0.2, 0.2), (0, 0.24), (0, 0.19), (-0.2, 0.15), (-0.46, -0.05)], [(x, 0, 1), (x + 0.28, 0, 1)], "Pink" if i % 2 == 0 else "White", axis="x", loc=(0, 0, 1.17))
    # two doors, hedges, a lantern
    for sx in (-1, 1):
        with at((0, jy, 0), rz=sx * 58):
            with at((0, -0.97, 0.16)):
                door(0.34, 0.66, c="RoofPlumDark" if sx == 1 else "RoofPlum", framec="Gold", arch=True, knob=True, step=None, depth=0.07)
            box((0.5, 0.3, 0.07), (0, -1.12, 0.2), "Marble")
        blob(0.2, (sx * 0.78, -1.12, 0.26), "Leaf", detail=1, bumps=0.1)
        cyl(0.13, 0.14, (sx * 0.78, -1.12, 0), "Brick", n=7, r2=0.16)
    for sx in (-1, 1):
        with at((0, jy, 0), rz=sx * 122):
            with at((0, -0.98, 0.9)):
                window(0.22, 0.4, c="Gold", arch=True, sill=False)
    box((0.04, 0.2, 0.04), (0.58, fy + 0.1, 1.28), "IronDark")
    box((0.1, 0.1, 0.14), (0.58, fy + 0.02, 1.17), "Glow", "Glass")
    box((0.13, 0.13, 0.03), (0.58, fy + 0.02, 1.25), "IronDark")
