"""Services: what the people need besides goods. Storehouse, Market, Lantern, Wayfarers' Hall, Tavern, Bridge House,
School, Warm Springs, Bathhouse and the Echo Hall (Storehouse, Market, Tavern and Echo Hall at levels 1 to 3)."""
import math

import kit
import numpy as np
from kit import *

group("Services")

PANE = "#ffe9a8"


# ---- helpers ---------------------------------------------------------------------------------------------------------


def arc(R, n, a0=0.0, a1=180.0, zs=1.0):
    return [(R * math.cos(math.radians(a0 + (a1 - a0) * i / n)), R * math.sin(math.radians(a0 + (a1 - a0) * i / n)) * zs) for i in range(n + 1)]


def vault_profile(R, n=8, thick=0.09, a0=-10.0, a1=190.0, lip=0.035, zs=1.0):
    """Outline of a barrel roof seen from its end: courses step down both sides."""
    pts = []
    for i in range(n):
        A0, A1 = a1 - (a1 - a0) * i / n, a1 - (a1 - a0) * (i + 1) / n
        r0, r1 = (R + lip, R) if (A0 + A1) / 2 > 90 else (R, R + lip)
        for r, A in ((r0, A0), (r1, A1)):
            p = (r * math.cos(math.radians(A)), r * math.sin(math.radians(A)) * zs)
            if not pts or abs(pts[-1][0] - p[0]) + abs(pts[-1][1] - p[1]) > 1e-6:
                pts.append(p)
    return pts + arc(R - thick, max(4, n - 2), a0, a1, zs)


def porthole(r=0.16, c="Beam"):
    """A round window looking to -Y, its middle at the origin of the current `at`."""
    lathe([(r + 0.045, 0), (r + 0.045, 0.03)], 8, (0, 0, 0), c, rx=90)
    lathe([(r, 0), (r, 0.045)], 8, (0, 0, 0), PANE, "Glass", rx=90)


def barrel(r=0.2, h=0.42, loc=(0, 0, 0), c="Wood", band="IronDark"):
    lathe([(r * 0.82, 0), (r, h * 0.32), (r, h * 0.68), (r * 0.82, h)], 7, loc, c, vary=0.09)
    if band:
        lathe([(r * 1.04, h * 0.44), (r * 1.04, h * 0.56)], 7, loc, band)


def crate(s=0.4, loc=(0, 0, 0), rz=0, c="Wood", fill=None):
    """A crate standing on `loc`; `fill`: the colour of the goods heaped in it."""
    with at(loc, rz):
        box((s, s, s * 0.8), (0, 0, s * 0.4), c, vary=0.08)
        box((s * 1.06, s * 1.06, s * 0.14), (0, 0, s * 0.72), "BeamDark" if c != "BeamDark" else "Wood")
        if fill:
            blob(s * 0.4, (0, 0, s * 0.8), fill, s=(1, 1, 0.55), detail=0, bumps=0.25, vary=0.12)


def sack(r=0.26, loc=(0, 0, 0), c="Path"):
    blob(r, (loc[0], loc[1], loc[2] + r * 0.95), c, s=(1, 0.9, 1.15), detail=0, bumps=0.12)
    blob(r * 0.3, (loc[0], loc[1], loc[2] + r * 2.05), c, detail=0, bumps=0.05)


def bench(w=1.0, loc=(0, 0, 0), rz=0, c="Beam"):
    with at(loc, rz):
        box((w, 0.2, 0.05), (0, 0, 0.2), c, vary=0.06)
        for x in (-1, 1):
            box((0.06, 0.18, 0.18), (x * w * 0.38, 0, 0.09), "BeamDark")


def banner(w, h, c, piece="Trim"):
    """Hangs down from the origin of the current `at`, looking to -Y."""
    sweep([(-w / 2, 0), (w / 2, 0), (w / 2, -h), (0, -h + w * 0.45), (-w / 2, -h)], [(-0.015, 0, 1), (0.015, 0, 1)], c, piece, axis="y")
    box((w + 0.08, 0.04, 0.04), (0, 0, 0.01), "BeamDark", piece)


def lamp(loc, s=0.1, hood="IronDark"):
    """A small lantern, its pane in Glass."""
    box((s, s, s * 1.3), loc, "Glow", "Glass")
    box((s * 1.5, s * 1.5, s * 0.3), (loc[0], loc[1], loc[2] + s * 0.8), hood, taper=0.5)


def flowers(loc, n=3, r=0.07, spread=0.16):
    q = rnd()
    for i in range(n):
        blob(r, (loc[0] + q.uniform(-spread, spread), loc[1] + q.uniform(-spread, spread), loc[2] + r * 0.6), q.choice(["Pink", "Yellow", "White", "Coral", "Purple"]), detail=0, bumps=0.1)


def rough(profile, n, loc, c="Stone", jit=0.07, squash=(1, 1), vary=0.12, seed=1):
    """A lathe whose rings wobble: rims of rock."""
    import kit

    bm, q, rings = bmesh.new(), random.Random(seed), []
    for r, z in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, 0, z))])
            continue
        ring = []
        for i in range(n):
            a, k = 2 * math.pi * (i + q.uniform(-0.2, 0.2)) / n, 1 + q.uniform(-jit, jit)
            ring.append(bm.verts.new((r * k * squash[0] * math.cos(a), r * k * squash[1] * math.sin(a), z + (q.uniform(-jit, jit) * 0.8 if z > 0 else 0))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    with at(loc):
        kit._add(bm, c, "Trim", vary)


def bush(r, loc, c="Leaf"):
    blob(r, (loc[0], loc[1], loc[2] + r * 0.55), c, s=(1.15, 1, 0.8), detail=0, bumps=0.22, vary=0.1)


# ---- Storehouse ------------------------------------------------------------------------------------------------------

def storehouse(lv):
    with asset("Storehouse", lv, 1, fit=(5, 3, 3), tints={"Wall": "PlasterWarm", "Roof": "RoofGreen"}, lean=0.04):
        w, d, cy = 4.3, 2.1, 0.22
        lift = 0 if lv == 1 else 0.55  # raised: a loft
        top = walls(w, d, 1.25 + lift, (0, cy, 0), foot="StoneDark" if lv == 1 else "Brick", footh=0.22 if lv == 1 else 0.5)
        R = d / 2 + 0.13
        sweep(vault_profile(R, 8, zs=1.03), [(-w / 2 - 0.12, 0.03, 1), (0, -0.05, 1), (w / 2 + 0.12, 0.03, 1)], 1.0, "Roof", axis="x", vary=0.08, loc=(0, cy, top))
        for sx in (-1, 1):
            # the end walls up into the vault, and a darker rib over each end
            sweep(arc(R - 0.08, 8, zs=1.03), [(sx * (w / 2 - 0.08), 0, 1), (sx * w / 2, 0, 1)], 0.97, "Wall", axis="x", loc=(0, cy, top))
            sweep(vault_profile(R + 0.05, 6, thick=0.14, lip=0, zs=1.03), [(sx * (w / 2 + 0.06), 0.03, 1), (sx * (w / 2 + 0.22), 0.03, 1)], 0.76, "Roof", axis="x", loc=(0, cy, top))
            with at((sx * w / 2, cy, 0.22), rz=90 * sx):
                frame(d, top - 0.22, brace="x", posts=1)
            with at((sx * (w / 2 + 0.005), cy, top + 0.45), rz=90 * sx):
                porthole(0.18)
        fy = cy - d / 2
        with at((0, cy + d / 2, 0.8), rz=180):
            window(0.4, 0.3, sill=False)
        # the porch with the big doors
        box((1.8, 0.62, 1.6), (0, fy - 0.08, 0.8), "WoodLight", vary=0.05)
        for x in (-0.6, 0, 0.6):
            box((0.05, 0.02, 1.6), (x * 1.45, fy - 0.4, 0.8), "Wood")
        gable(1.8, 1.25, 0.8, (0, fy + 0.22, 1.6), ridge="y", wall="WoodLight", wallpiece="Trim", courses=3, over=0.14, sag=0.03, c=0.9)
        py = fy - 0.39
        for sx in (-1, 1):
            box((0.52, 0.04, 1.12), (sx * 0.27, py - 0.02, 0.6), "Beam", vary=0.06)
            box((0.5, 0.02, 0.06), (sx * 0.27, py - 0.05, 0.95), "IronDark")
            box((0.5, 0.02, 0.06), (sx * 0.27, py - 0.05, 0.3), "IronDark")
        box((1.2, 0.06, 0.08), (0, py - 0.02, 1.2), "BeamDark")
        box((1.3, 0.3, 0.05), (0, py - 0.12, 0.025), "Stone", bevel=0.012)
        with at((0, py - 0.005, 1.9)):
            porthole(0.15)
        # a beam with a hook over the eye
        box((0.07, 0.4, 0.07), (0, py - 0.12, 2.25), "BeamDark")
        rod((0, py - 0.27, 2.22), (0, py - 0.27, 2.0), 0.012, "Path", n=3)
        # timber and a window on each side of the porch
        for sx in (-1, 1):
            with at((sx * 1.53, fy, 0.22)):
                frame(1.24, top - 0.22, brace=None, posts=0)
            with at((sx * 1.53, fy, 0.78)):
                window(0.34, 0.3, shutters="RoofGreenDark")
        if lv > 1:
            # windows of the loft, the hoist that swings a crate up to it, and a lantern on the ridge that lets the air through
            for x in (-1.85, -1.25, 1.25, 1.85)[: 2 if lv == 3 else 4]:
                with at((x, fy, top - 0.3)):
                    window(0.28, 0.3, sill=False)
            rod((0, py - 0.27, 2.2), (0, py - 0.27, 1.75), 0.02, "Path", "Load", n=3)
            box((0.34, 0.32, 0.3), (0, py - 0.27, 1.62), "WoodLight", "Load")
            sway("Load", (0, 1, 0), 7, (0, py - 0.27, 2.2))
            zr = top + R * 1.03
            box((0.95, 0.75, 0.4), (0, cy, zr + 0.1), "WoodLight", vary=0.05)
            for s in (-1, 1):
                box((0.7, 0.02, 0.18), (0, cy + s * 0.38, zr + 0.14), 1.0, "Glass")
            gable(0.95, 0.75, 0.36, (0, cy, zr + 0.3), ridge="x", courses=1, over=0.12, sag=0, ends=0.12, wall="WoodLight", wallpiece="Trim", c=0.85)
        if lv == 3:
            # the silo with its hat
            sx_, sy_ = 1.72, -0.86
            lathe([(0.52, 0), (0.5, 0.12), (0.46, 0.13), (0.44, 1.5), (0.46, 2.9), (0.52, 2.98)], 10, (sx_, sy_, 0), "StoneLight", vary=0.07)
            for z in (0.9, 1.8, 2.66):
                lathe([(0.475, 0), (0.475, 0.09)], 10, (sx_, sy_, z), "Gold")
            spire(0.5, 0.95, (sx_, sy_, 2.98), n=10, flare=0.12, c=0.95)
            blob(0.08, (sx_, sy_, 3.95), "Gold", detail=0, bumps=0)
            with at((sx_, sy_ - 0.45, 0)):
                door(0.26, 0.42, arch=True, step=None)
        # what does not fit inside
        if lv < 3:
            crate(0.58, (1.55, -1.14, 0), 12, "Wood")
            crate(0.38, (1.5, -1.12, 0.47), -16, "WoodLight", fill="Pumpkin")
            crate(0.4, (2.12, -1.18, 0), -8, "WoodLight", fill="LeafLight")
        sack(0.27, (-1.3, -1.15, 0), "Path")
        sack(0.23, (-1.82, -1.18, 0), "Straw")
        barrel(0.24, 0.5, (-2.2, -1.1, 0))
        # moss creeps over the roof, and grass grows at the foot
        blob(0.42, (-1.35, cy + 0.1, top + R * 1.0), "Moss", s=(1.5, 1.0, 0.28), detail=0, bumps=0.3)
        blob(0.3, (0.9, cy + 0.55, top + R * 0.84), "MossDark", s=(1.4, 1.0, 0.3), detail=0, bumps=0.3)
        bush(0.22, (2.25, 0.9, 0), "LeafDark")


for _lv in (1, 2, 3):
    storehouse(_lv)

# ---- Market ----------------------------------------------------------------------------------------------------------


def tent(profile, n, loc, colours):
    """A round tent: stripes of cloth that run up to the middle, seen from inside as well."""
    V, faces, cols = [], [], []
    for r, z in profile:
        for i in range(n):
            a = 2 * math.pi * i / n
            V.append((loc[0] + r * math.cos(a), loc[1] + r * math.sin(a), loc[2] + z))
    for k in range(len(profile) - 1):
        for i in range(n):
            j = (i + 1) % n
            f = [k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i]
            faces += [f, f[::-1]] if k < 2 else [f]
            cols += [np.array(colour(colours[i % len(colours)]))] * (2 if k < 2 else 1)
    kit._cur.raw.setdefault("Trim", []).append((np.array(V, float), faces, cols, False))


def stall(x, cloth, goods, high=0.0, y=0.0, table="Wood", peak=False):
    with at((x, y, 0)):
        box((1.3, 0.62, 0.52), (0, -0.3, 0.3), table, vary=0.07)
        box((1.36, 0.7, 0.05), (0, -0.3, 0.58), "WoodLight")
        # a slanted board of goods at the front
        box((1.3, 0.42, 0.06), (0, -0.82, 0.5), "WoodLight", rx=24)
        for i, g in enumerate(goods):
            gx = (i - (len(goods) - 1) / 2) * 1.2 / len(goods)
            blob(0.15, (gx, -0.36 + 0.06 * (i % 2), 0.7), g, s=(1.1, 1, 0.75), detail=0, bumps=0.25, vary=0.12)
            blob(0.11, (gx + 0.03, -0.82, 0.6), goods[(i + 1) % len(goods)], s=(1.2, 1, 0.7), detail=0, bumps=0.25, vary=0.12)
        if cloth is None:
            return
        zf, zb = 1.42 + high, (1.5 if peak else 2.0) + high
        for sx in (-1, 1):
            box((0.07, 0.07, zf), (sx * 0.68, -0.98, zf / 2), "Beam")
            box((0.07, 0.07, zb), (sx * 0.68, 0.72, zb / 2), "Beam")
        ln, ang = math.hypot(1.86, zb - zf), math.degrees(math.atan2(zb - zf, 1.86))
        zr = zf + 0.72
        for i in range(5):
            c = cloth if i % 2 == 0 else "White"
            sx = (i - 2) * 0.3
            if peak:
                # a tent: two slopes from a ridge
                for y0_, z0_ in ((-1.08, zf), (0.8, zb)):
                    dy, dz = y0_ - (-0.14), z0_ - zr
                    box((0.3, math.hypot(dy, dz), 0.045), (sx, (y0_ - 0.14) / 2, (z0_ + zr) / 2 + 0.03), c, rx=math.degrees(math.atan2(dz, dy)))
            else:
                box((0.3, ln, 0.045), (sx, -0.15, (zf + zb) / 2 + 0.03), c, rx=ang)
            box((0.3, 0.035, 0.2 if i % 2 == 0 else 0.13), (sx, -1.09, zf - (0.07 if i % 2 == 0 else 0.035)), c)


def market(lv):
    with asset("Market", lv, 1, fit=(5, 3, 3), lean=0.035):
        plate([(-2.4, -1.3), (-1.2, -1.44), (0.4, -1.4), (2.38, -1.3), (2.44, 0.3), (2.3, 1.36), (0.2, 1.42), (-2.36, 1.3), (-2.44, -0.2)], 0, 0.06, "Path" if lv < 3 else "StoneLight")
        stall(1.6, "Red", ["Pumpkin", "Red", "Yellow"])
        stall(0, "Yellow" if lv == 1 else None, ["Bread", "Straw", "Bread"], high=0.2, y=0.08, table="WoodLight", peak=True)
        stall(-1.6, "RoofTeal", ["LeafLight", "Purple", "Coral"])
        # the back: boards, and the store of crates and barrels
        box((4.5, 0.08, 0.5), (0, 0.98, 0.42), "Beam", vary=0.06)
        crate(0.42, (1.9, 1.02, 0.06), 8, "Wood", fill="Red")
        crate(0.36, (1.42, 1.1, 0.06), -12, "WoodLight")
        barrel(0.2, 0.46, (-1.25, 1.14, 0.06))
        barrel(0.2, 0.46, (-1.7, 1.12, 0.06), "WoodLight")
        sack(0.2, (-2.14, 1.0, 0.06), "Straw")
        # pumpkins and baskets spill out at the front corners
        crate(0.36, (0.8, -1.2, 0.06), 20, "WoodLight", fill="Coral")
        crate(0.34, (-0.8, -1.22, 0.06), -14, "Wood", fill="LeafLight")
        blob(0.17, (2.22, -1.12, 0.19), "Pumpkin", s=(1, 1, 0.8), detail=0, bumps=0.1)
        blob(0.12, (2.02, -1.26, 0.15), "Pumpkin", s=(1, 1, 0.8), detail=0, bumps=0.1)
        sack(0.19, (-2.2, -1.1, 0.06), "Path")
        if lv > 1:
            # the round tent over the middle, higher and in two tiers at level 3
            r = 1.15 if lv == 2 else 1.36
            z = 2.05
            for a in (45, 135, 225, 315):
                x, y = 0.93 * r * math.cos(math.radians(a)), 0.05 + 0.93 * r * math.sin(math.radians(a))
                cyl(0.05, z + 0.08, (x, y, 0), "Beam", n=5)
            stripes = ("Yellow", "White") if lv == 2 else ("Purple", "White")
            tent([(r + 0.03, -0.2), (r, 0.08), (r * 0.52, 0.5), (0.05, 1.05)] if lv == 2 else [(r + 0.03, -0.2), (r, 0.08), (r * 0.6, 0.48), (r * 0.56, 0.5)], 12, (0, 0.05, z), stripes)
            top = z + 1.05
            if lv == 3:
                tent([(r * 0.6, 0.0), (r * 0.58, 0.32), (r * 0.66, 0.34), (r * 0.3, 0.75), (0.05, 1.3)], 12, (0, 0.05, z + 0.48), ("Yellow", "White"))
                top = z + 1.76
                for s in (-1, 1):
                    cyl(0.045, 3.0, (s * 2.3, 0.98, 0), "Beam", n=5)
                    box((0.5, 0.03, 1.1), (s * 2.05, 0.96, 2.35), "Purple")
                    box((0.5, 0.036, 0.12), (s * 2.05, 0.96, 1.86), "Gold")
                    blob(0.07, (s * 2.3, 0.98, 3.02), "Gold", detail=0, bumps=0)
            blob(0.1 if lv == 3 else 0.07, (0, 0.05, top), "Gold", detail=0, bumps=0)
            cyl(0.03, 0.7, (0, 0.05, top), "WoodLight", n=4)
            sweep([(0.03, 0), (0.6, -0.14), (0.03, -0.3)], [(-0.012, 0, 1), (0.012, 0, 1)], "Red", "Flag", axis="y", loc=(0, 0.05, top + 0.68))
            sway("Flag", (0, 0, 1), 12, (0, 0.05, top + 0.5))
            for s in (-1, 1):
                lamp((s * r * 0.62, 0.05 - r * 0.62, z - 0.22), 0.12)
            return
        # a lamp under the middle cloth
        box((1.6, 0.06, 0.06), (0, -0.06, 2.3), "Beam")
        rod((0, -0.06, 2.3), (0, -0.06, 1.86), 0.012, "IronDark", n=3)
        lamp((0, -0.06, 1.8), 0.13)
        # the pole with the pennant
        cyl(0.05, 2.95, (0, 1.02, 0), "Beam", n=5, r2=0.035)
        blob(0.06, (0, 1.02, 2.98), "Gold", detail=0, bumps=0)
        sweep([(0.03, 0), (0.7, -0.16), (0.03, -0.34)], [(-0.012, 0, 1), (0.012, 0, 1)], "Purple", "Flag", axis="y", loc=(0, 1.02, 2.9))
        sway("Flag", (0, 0, 1), 12, (0, 1.02, 2.75))


for _lv in (1, 2, 3):
    market(_lv)

# ---- Lantern ---------------------------------------------------------------------------------------------------------

with asset("Lantern", 1, 1, fit=(1, 1, 3), lean=0.0):
    lathe([(0.38, 0), (0.3, 0.26)], 6, (0, 0, 0), "Stone", vary=0.1)
    with at((0, 0, 0), ry=3.5):
        lathe([(0.1, 0.2), (0.065, 1.86)], 4, (0, 0, 0), "Beam", turn=45)
        with at((0, 0, 0), ry=-2):
            lathe([(0.08, 1.8), (0.3, 1.9)], 6, (0, 0, 0), "IronDark")
            lathe([(0.2, 1.9), (0.28, 2.42)], 6, (0, 0, 0), "Glow", "Glass")
            for a in (30, 150, 270):
                x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
                rod((x * 0.215, y * 0.215, 1.9), (x * 0.295, y * 0.295, 2.42), 0.022, "IronDark", n=3)
            lathe([(0.44, 2.38), (0.17, 2.64), (0, 2.9)], 6, (0, 0, 0), "RoofRed", vary=0.08)
    blob(0.13, (0.2, -0.2, 0.12), "Moss", s=(1.2, 1, 0.7), detail=0, bumps=0.3)

# ---- Wayfarers' Hall -------------------------------------------------------------------------------------------------

with asset("WayfarersHall", 1, 1, fit=(5, 3, 4), tints={"Wall": "PlasterMint", "Roof": "RoofBlue"}, lean=0.045):
    hx, hy, w, d = 1.05, 0.2, 2.25, 2.1
    top = walls(w, d, 1.0, (hx, hy, 0), foot="StoneDark", footh=0.18)
    box((w + 0.2, d + 0.2, 0.08), (hx, hy, top + 0.04), "Beam")
    top2 = walls(w + 0.14, d + 0.14, 0.74, (hx, hy, top + 0.08))
    gable(w + 0.14, d + 0.14, 1.6, (hx, hy, top2), ridge="y", wall=0.97, courses=4, over=0.17, sag=0.05)
    fy, fy2 = hy - d / 2, hy - d / 2 - 0.07
    with at((hx, fy, 0.18)):
        frame(w, top - 0.18, brace=None)
    with at((hx - 0.1, fy, 0)):
        door(0.44, 0.74, c="RoofBlueDark", arch=True)
    with at((hx + 0.74, fy, 0.6)):
        window(0.3, 0.34, shutters="RoofBlueDark", box_="Wood")
    with at((hx, fy2, top + 0.08)):
        frame(w + 0.14, 0.74, brace="v", posts=1)
    for x in (-0.58, 0.58):
        with at((hx + x, fy2, top + 0.47)):
            window(0.26, 0.32)
    # the compass rose in the gable
    with at((hx, fy2 - 0.005, top2 + 0.5)):
        lathe([(0.34, 0), (0.34, 0.03)], 8, (0, 0, 0), "Gold", rx=90)
        lathe([(0.26, 0), (0.26, 0.045)], 8, (0, 0, 0), "White", rx=90)
        box((0.09, 0.03, 0.27), (0.07, -0.055, 0.1), "Red", ry=35, taper=0.2)
        box((0.09, 0.03, 0.27), (-0.07, -0.055, -0.1), "IronDark", ry=215, taper=0.2)
    with at((hx + w / 2 + 0.07, hy, top + 0.08), rz=90):
        frame(d + 0.14, 0.74, brace="/", posts=1)
        with at((0.45, 0, 0.4)):
            window(0.24, 0.3)
    with at((hx + w / 2, hy - 0.3, 0.6), rz=90):
        window(0.28, 0.32)
    # the lower wing
    wx, wy, ww, wd = -1.2, 0.35, 2.1, 1.8
    wtop = walls(ww, wd, 1.05, (wx, wy, 0), c=0.9, foot="StoneDark", footh=0.18)
    gable(ww, wd, 0.82, (wx - 0.05, wy, wtop), ridge="x", wall=0.88, courses=3, over=0.16, sag=0.05, c=0.84)
    wf = wy - wd / 2
    with at((wx, wf, 0.18)):
        frame(ww, wtop - 0.18, brace=None, posts=0)
    with at((wx - 0.1, wf, 0.66)):
        window(0.8, 0.32, box_="Wood")
    with at((wx - ww / 2, wy, 0.18), rz=270):
        frame(wd, wtop - 0.18, brace=None)
    chimney(1.25, (-1.9, 0.8, 1.2), w=0.24, c="StoneDark", pot="StoneShade")
    # signs to everywhere on a crooked post
    with at((-0.55, -1.15, 0), ry=4):
        cyl(0.055, 1.75, (0, 0, 0), "Beam", n=5, r2=0.045)
        arrow = [(-0.36, -0.1), (0.3, -0.1), (0.46, 0), (0.3, 0.1), (-0.36, 0.1)]
        with at((0.1, -0.06, 1.5), rz=-14):
            sweep(arrow, [(-0.025, 0, 1), (0.025, 0, 1)], "Yellow", axis="y")
        with at((-0.1, -0.06, 1.2), rz=192):
            sweep(arrow, [(-0.025, 0, 1), (0.025, 0, 1)], "Coral", axis="y")
    # a packed bag with a rolled blanket, a bench and a lamp at the door
    with at((-1.75, -1.08, 0), rz=14):
        box((0.5, 0.36, 0.52), (0, 0, 0.26), "Wood", bevel=0.05)
        box((0.3, 0.06, 0.2), (0, -0.2, 0.2), "WoodLight")
        lathe([(0.12, -0.27), (0.12, 0.27)], 6, (0, 0, 0.63), "Red", ry=90)
    bench(0.9, (-1.05, -0.78, 0))
    box((0.05, 0.22, 0.05), (hx - 0.62, fy - 0.11, 1.0), "IronDark")
    lamp((hx - 0.62, fy - 0.2, 0.9), 0.1)
    bush(0.2, (2.05, -1.08, 0))
    barrel(0.19, 0.42, (0.2, -1.05, 0), band=None)

# ---- Tavern ----------------------------------------------------------------------------------------------------------

def tavern(lv):
    with asset("Tavern", lv, 1, fit=(3, 3, 3), tints={"Roof": "RoofRed"}, lean=0.05):
        cz, back = 1.1, 1.35
        lathe([(0.97, 0), (1.12, 0.5), (1.15, 1.15), (1.12, 1.8), (0.97, 2.3)], 14, (0, back, cz), "Wood", vary=0.1, rx=90)
        lathe([(0.9, 0), (0.9, 0.025)], 14, (0, back - 2.29, cz), "WoodLight", vary=0.04, rx=90)
        for y in (back - 0.34, back - 2.02):
            lathe([(1.165, 0), (1.165, 0.16)], 14, (0, y, cz), "IronDark" if lv < 3 else "Gold", rx=90)
        for sx in (-1, 1):
            box((0.42, 1.9, 0.5), (sx * 0.98, 0.2, 0.25), "StoneDark", bevel=0.06, vary=0.08)
            blob(0.2, (sx * 1.02, -0.72, 0.16), "Stone", detail=0)
        lift = 0 if lv == 1 else 0.8
        if lv > 1:
            # a timbered room sits on the barrel
            box((1.86, 2.3, 1.1), (0, 0.16, 2.13), "Plaster")
            box((1.98, 2.42, 0.08), (0, 0.16, 1.96), "Beam")
            with at((0, 0.16 - 1.15, 2.0)):
                frame(1.86, 0.68, brace="v", posts=1)
            for s in (-1, 1):
                with at((s * 0.45, 0.16 - 1.15, 2.36)):
                    window(0.26, 0.3, sill=False, box_="Wood" if lv == 3 else None)
                with at((s * 0.93, 0.16, 2.0), rz=90 * s):
                    frame(2.3, 0.68, brace="x", posts=1)
        if lv == 3:
            # the stair turret with its hat
            lathe([(0.46, 0), (0.42, 0.2), (0.4, 3.0), (0.47, 3.1)], 8, (0.98, 0.95, 0), "StoneLight", turn=22.5, vary=0.09)
            spire(0.45, 1.15, (0.98, 0.95, 3.1), n=8, turn=22.5, flare=0.13)
            blob(0.07, (0.98, 0.95, 4.27), "Gold", detail=0, bumps=0)
            for z in (1.5, 2.6):
                with at((0.98, 0.95, z), rz=90):
                    with at((0, -0.4, 0)):
                        window(0.14, 0.26, c="Stone", sill=False)
        # the crooked roof sits on it like a hat
        gable(1.9, 2.36, 0.95, (0, 0.14, 1.88 + lift), ridge="y", over=0.3, courses=3, sag=0.07, wall="Wood", wallpiece="Trim", vary=0.09)
        fy = back - 2.3
        with at((0, fy - 0.02, 0.1)):
            door(0.5, 0.82, c="BeamDark", framec="Beam", arch=True)
        with at((0.6, fy - 0.03, 1.28)):
            porthole(0.17)
        with at((-0.6, fy - 0.03, 1.02)):
            porthole(0.17)
        with at((0, fy - 0.06, 2.28 + lift)):
            porthole(0.13)
        # the sign: a foaming mug
        box((0.07, 0.55, 0.07), (-0.86, fy - 0.2, 1.86), "Beam")
        rod((-0.86, fy - 0.36, 1.84), (-0.86, fy - 0.36, 1.68), 0.014, "IronDark", "Sign", n=3)
        lathe([(0.15, 0), (0.17, 0.36)], 7, (-0.86, fy - 0.36, 1.3), "Yellow", "Sign")
        box((0.05, 0.12, 0.2), (-0.86, fy - 0.36 + 0.2, 1.49), "Yellow", "Sign")
        blob(0.17, (-0.86, fy - 0.36, 1.68), "White", "Sign", s=(1, 1, 0.5), detail=0, bumps=0.2)
        sway("Sign", (0, 1, 0), 9, (-0.86, fy - 0.36, 1.84))
        # a crooked chimney at the back
        with at((0.38 if lv < 3 else -0.4, 0.85, 2.3 + lift), ry=5):
            chimney(0.72, (0, 0, 0), w=0.22, c="StoneDark", pot="StoneShade")
        # the yard: a table on a keg, benches, barrels, a lamp
        barrel(0.22, 0.46, (-1.2, -1.15, 0))
        barrel(0.17, 0.36, (-1.22, -0.72, 0), "WoodLight")
        barrel(0.2, 0.4, (0.95, -1.12, 0), "WoodLight", band=None)
        lathe([(0.3, 0.4), (0.3, 0.45)], 8, (0.95, -1.12, 0), "Wood")
        for dx, dy in ((-0.1, 0.05), (0.12, -0.06)):
            cyl(0.045, 0.1, (0.95 + dx, -1.12 + dy, 0.45), "Yellow", n=5)
        bench(0.62, (0.95, -1.4, 0))
        bench(0.5, (1.36, -1.05, 0), rz=90)
        box((0.05, 0.2, 0.05), (0.42, fy - 0.1, 1.72), "IronDark")
        lamp((0.42, fy - 0.19, 1.62), 0.1)
        blob(0.3, (0.6, -0.3, 2.32 + lift), "Moss", s=(1.0, 1.3, 0.3), detail=0, bumps=0.3)
        flowers((-0.42, -1.2, 0), 3, 0.06, 0.12)


for _lv in (1, 2, 3):
    tavern(_lv)

# ---- Bridge House ----------------------------------------------------------------------------------------------------

with asset("BridgeHouse", 1, 1, fit=(3, 3, 3), tints={"Roof": "RoofOrange"}, lean=0.04):
    ty = 0.62
    for sx in (-1, 1):
        lathe([(0.5, 0), (0.44, 0.32), (0.41, 1.82), (0.48, 1.9), (0.48, 2.06)], 9, (sx * 0.9, ty, 0), "Stone", vary=0.09, turn=20)
        spire(0.48, 0.85, (sx * 0.9, ty, 2.06), n=9, courses=2, flare=0.12, turn=20)
        blob(0.045, (sx * 0.9, ty, 2.93), "Gold", detail=0, bumps=0)
        with at((sx * 0.9, ty, 1.45), rz=-12 * sx):
            box((0.1, 0.03, 0.26), (0, -0.425, 0), PANE, "Glass")
            box((0.16, 0.03, 0.05), (0, -0.43, -0.16), "StoneDark")
        stones(0.7, 0.3, 0.2, (sx * 1.0, ty - 0.42, 0), "StoneDark", n=3)
    # the flags of both towns
    with at((0.9, ty - 0.47, 1.22)):
        banner(0.36, 0.72, "Red")
    with at((-0.9, ty - 0.47, 1.22)):
        banner(0.36, 0.72, "Blue")
    # the gate beam, and the winch that turns on it
    box((1.2, 0.3, 0.24), (0, ty, 1.6), "Beam", vary=0.05)
    for sx in (-1, 1):
        box((0.1, 0.24, 0.36), (sx * 0.42, ty, 1.86), "BeamDark")
    lathe([(0.15, -0.38), (0.17, 0), (0.15, 0.38)], 7, (0, ty, 1.98), "Wood", "Winch", ry=90, vary=0.1)
    for sx in (-1, 1):
        box((0.04, 0.05, 0.5), (sx * 0.31, ty, 1.98), "BeamDark", "Winch")
        box((0.04, 0.5, 0.05), (sx * 0.31, ty, 1.98), "BeamDark", "Winch")
    spin("Winch", (1, 0, 0), 0.5, (0, ty, 1.98))
    # the bridge of planks, held by two ropes
    for i in range(7):
        y = -1.26 + i * 0.4
        box((1.12 if i % 2 else 1.06, 0.37, 0.09), (0.02 * (i % 3 - 1), y, 0.17), "WoodLight" if i % 2 else "Wood", vary=0.07)
    for sx in (-1, 1):
        box((0.1, 2.8, 0.1), (sx * 0.5, -0.06, 0.08), "BeamDark")
        rod((sx * 0.26, ty - 0.08, 1.95), (sx * 0.5, -1.25, 0.26), 0.022, "Path", n=4)
        for y in (-1.36, -0.55):
            cyl(0.045, 0.52, (sx * 0.56, y, 0.1), "Beam", n=5)
        rod((sx * 0.56, -1.36, 0.56), (sx * 0.56, -0.55, 0.56), 0.02, "Path", n=3)
    rod((0, ty - 0.1, 1.5), (0, ty - 0.1, 1.34), 0.012, "IronDark", n=3)
    lamp((0, ty - 0.1, 1.27), 0.13)
    blob(0.3, (1.02, 0.28, 0.1), "Moss", s=(1.3, 1, 0.5), detail=0, bumps=0.3)
    bush(0.2, (-1.2, -0.1, 0), "LeafDark")
    flowers((-1.12, -0.42, 0), 2, 0.06, 0.1)
    blob(0.2, (0.5, ty + 0.3, 2.3), "Moss", s=(1.2, 1, 0.4), detail=0, bumps=0.3)

# ---- School ----------------------------------------------------------------------------------------------------------

with asset("School", 1, 1, fit=(5, 3, 3), tints={"Wall": "Plaster", "Roof": "RoofTeal"}, lean=0.04):
    w, d, cy = 4.3, 1.8, 0.4
    top = walls(w, d, 1.3, (0, cy, 0), foot="Brick", footh=0.2)
    gable(w, d, 1.05, (0, cy, top), ridge="x", wall=0.97, courses=4, over=0.16, sag=0.05)
    fy = cy - d / 2
    for x in (-1.78, -1.08, 1.08, 1.78):
        with at((x, fy, 0.78)):
            window(0.32, 0.46, c="BeamDark", box_="Wood" if abs(x) > 1.5 else None)
    for sx in (-1, 1):
        with at((sx * 1.43, fy, 0.2)):
            frame(1.44, top - 0.2, brace=None, posts=0, t=0.06)
        with at((sx * w / 2, cy, 0.2), rz=90 * sx):
            frame(d, top - 0.2, brace=None)
        with at((sx * w / 2, cy, 0.8), rz=90 * sx):
            window(0.3, 0.42, c="BeamDark")
    for x in (-1.2, 1.2):
        with at((x, cy + d / 2, 0.8), rz=180):
            window(0.32, 0.44, c="BeamDark", sill=False)
    # the bell tower over the door
    tw, td, tyy, th = 1.3, 0.9, -0.62, 1.78
    walls(tw, td, th, (0, tyy, 0), c=0.94, foot="Brick", footh=0.2)
    box((tw + 0.14, td + 0.14, 0.08), (0, tyy, th + 0.04), "Beam")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.09, 0.09, 0.66), (sx * 0.52, tyy + sy * 0.33, th + 0.41), "Beam")
    box((tw - 0.1, 0.08, 0.08), (0, tyy, th + 0.7), "BeamDark")
    spire(0.8, 0.8, (0, tyy, th + 0.74), n=4, turn=45, courses=3, flare=0.1, squash=(1, 0.76), c=0.86)
    blob(0.05, (0, tyy, th + 1.58), "Gold", detail=0, bumps=0)
    lathe([(0.0, 0.42), (0.09, 0.4), (0.16, 0.24), (0.2, 0.06), (0.29, 0)], 7, (0, tyy, th + 0.16), "Gold", "Bell")
    box((0.03, 0.03, 0.1), (0, tyy, th + 0.62), "IronDark", "Bell")
    sway("Bell", (0, 1, 0), 22, (0, tyy, th + 0.68))
    ty0 = tyy - td / 2
    with at((0, ty0, 0)):
        door(0.44, 0.76, c="Beam", arch=True)
    # a slate over the door
    box((0.62, 0.04, 0.36), (0, ty0 - 0.02, 1.36), "WoodLight")
    box((0.52, 0.03, 0.27), (0, ty0 - 0.04, 1.36), "Dark")
    box((0.3, 0.02, 0.03), (-0.04, ty0 - 0.055, 1.41), "White")
    # two pencils as tall as a door
    for sx, c in ((1, "Yellow"), (-1, "Coral")):
        with at((sx * 1.0, -1.22, 0), ry=-3 * sx):
            lathe([(0.13, 0), (0.13, 0.16)], 5, (0, 0, 0), "Pink")
            lathe([(0.12, 0.16), (0.12, 0.95)], 5, (0, 0, 0), c, vary=0.05)
            lathe([(0.12, 0.95), (0.045, 1.2), (0, 1.32)], 5, (0, 0, 0), "WoodLight")
    chimney(0.9, (-1.5, cy + 0.35, top + 0.5), w=0.22, smokes=False)
    # the yard: an apple tree, a bench, a fence
    cyl(0.08, 0.8, (-2.05, -1.0, 0), "Bark", n=4, r2=0.05)
    blob(0.44, (-2.05, -1.0, 1.0), "Leaf", s=(1, 1, 0.85), vary=0.1)
    for p in ((-1.8, -1.2, 1.5), (-2.3, -0.85, 1.42), (-1.9, -0.72, 1.6)):
        blob(0.05, p, "Red", detail=0, bumps=0)
    bench(0.8, (1.9, -0.95, 0))
    for i in range(3):
        box((0.05, 0.05, 0.3), (1.5 + i * 0.45, -1.4, 0.15), "WoodLight")
    box((1.0, 0.03, 0.05), (1.95, -1.4, 0.22), "WoodLight")
    blob(0.3, (1.3, cy - 0.3, top + 0.78), "Moss", s=(1.4, 1, 0.3), detail=0, bumps=0.3)

# ---- Warm Springs ----------------------------------------------------------------------------------------------------

with asset("Springs", 1, 1, fit=(5, 3, 3), lean=0.0, ao=0.38):
    ux, uy, lx, ly = 1.15, 0.2, -1.15, -0.15
    rough([(1.24, 0), (1.22, 0.45), (1.1, 0.95), (1.03, 1.3), (0.9, 1.32), (0.86, 1.12)], 12, (ux, uy, 0), "Stone", squash=(1, 0.94), seed=3)
    lathe([(1.0, 1.2), (0, 1.22)], 12, (ux, uy, 0), "Water", vary=0.05, squash=(1, 0.94))
    rough([(1.2, 0), (1.16, 0.34), (1.08, 0.62), (0.94, 0.63), (0.9, 0.42)], 12, (lx, ly, 0), "Stone", squash=(1, 0.95), seed=5)
    lathe([(1.04, 0.5), (0, 0.52)], 12, (lx, ly, 0), "WaterDeep", vary=0.05, squash=(1, 0.95))
    q = rnd()
    for cx, cyy, rr, n0 in ((ux, uy, 1.22, 7), (lx, ly, 1.18, 6)):
        for i in range(n0):
            a = math.radians(200 + i * 26 + q.uniform(-8, 8)) if cx > 0 else math.radians(150 + i * 28 + q.uniform(-8, 8))
            r0 = q.uniform(0.16, 0.27)
            blob(r0, (cx + rr * math.cos(a), cyy + rr * 0.93 * math.sin(a), r0 * 0.5), q.choice(["StoneDark", "Stone", "StoneShade"]), s=(1.1, 1, 0.9), detail=0, bumps=0.25, vary=0.1)
    # the spill from one into the next
    box((0.56, 0.4, 0.07), (0.2, 0.02, 1.27), "Water", ry=5)
    box((0.06, 0.38, 0.8), (-0.14, 0.02, 0.9), "Foam", ry=17)
    blob(0.3, (-0.34, 0.0, 0.54), "Foam", s=(1.1, 1, 0.3), detail=0, bumps=0.25)
    # boulders lean over the pools, moss on their heads
    blob(0.66, (0.28, 0.82, 1.1), "StoneDark", s=(1.1, 0.85, 2.0), detail=1, bumps=0.22, vary=0.1)
    blob(0.5, (-0.72, 0.98, 0.66), "Stone", s=(1.15, 0.8, 1.6), detail=1, bumps=0.22, vary=0.1)
    blob(0.36, (0.3, 0.8, 2.32), "Moss", s=(1.3, 1.1, 0.5), detail=0, bumps=0.3)
    blob(0.26, (-0.72, 0.96, 1.42), "MossDark", s=(1.3, 1.1, 0.45), detail=0, bumps=0.3)
    blob(0.32, (0.02, -1.12, 0.14), "StoneDark", s=(1.2, 1, 0.9), detail=0, bumps=0.2)
    blob(0.24, (2.22, 1.2, 0.12), "StoneDark", detail=0, bumps=0.2)
    blob(0.3, (-2.18, 0.86, 0.14), "Stone", s=(1, 1, 0.8), detail=0, bumps=0.2)
    blob(0.2, (0.42, -0.95, 0.1), "StoneLight", detail=0, bumps=0.2)
    blob(0.22, (2.12, -0.42, 0.5), "Moss", s=(1.2, 1.2, 0.4), detail=0, bumps=0.3)
    # someone left a duck, a bucket and a towel
    blob(0.13, (-1.5, -0.42, 0.6), "Yellow", s=(1.2, 0.9, 0.8), detail=0, bumps=0.05)
    blob(0.08, (-1.4, -0.44, 0.75), "Yellow", detail=0, bumps=0)
    box((0.08, 0.05, 0.03), (-1.31, -0.44, 0.74), "Pumpkin")
    for x in (1.58, 2.22):
        cyl(0.035, 0.74, (x, -1.2, 0), "Beam", n=4)
    box((0.76, 0.05, 0.05), (1.9, -1.2, 0.72), "Beam")
    box((0.4, 0.07, 0.46), (1.86, -1.2, 0.52), "Coral", vary=0.04)
    box((0.4, 0.075, 0.07), (1.86, -1.2, 0.42), "White")
    lathe([(0.11, 0), (0.14, 0.24)], 6, (1.3, -1.28, 0), "Wood", vary=0.08)
    blob(0.17, (1.5, 0.12, 1.36), "Skin", detail=0, bumps=0)
    blob(0.19, (1.5, 0.14, 1.5), "White", s=(1, 1, 0.6), detail=0, bumps=0.15)
    # ferns and flowers, a stone lamp, stepping stones
    blob(0.3, (-1.98, 1.12, 0.3), "LeafLight", s=(1.2, 0.9, 1.2), detail=0, bumps=0.35)
    blob(0.22, (-2.26, -1.1, 0.2), "Leaf", s=(1.1, 1, 1.1), detail=0, bumps=0.35)
    flowers((-1.85, 0.98, 0.52), 2, 0.07, 0.1)
    flowers((-2.1, -1.2, 0.3), 2, 0.06, 0.08)
    for x, y in ((0.75, -1.3), (0.3, -1.42), (-0.35, -1.36)):
        lathe([(0.17, 0), (0.15, 0.05)], 6, (x, y, 0), "StoneLight", vary=0.1, turn=x * 90)
    lathe([(0.1, 0), (0.07, 0.55), (0.16, 0.6)], 5, (-0.55, -1.2, 0), "Stone")
    box((0.17, 0.17, 0.17), (-0.55, -1.2, 0.69), "GlowTeal", "Glass")
    lathe([(0.24, 0.77), (0.0, 0.95)], 5, (-0.55, -1.2, 0), "StoneDark")
    smoke((ux, uy, 1.5))
    smoke((lx, ly, 0.8))

# ---- Bathhouse -------------------------------------------------------------------------------------------------------

with asset("Bathhouse", 1, 1, fit=(5, 3, 3), tints={"Wall": "Marble", "Roof": "RoofTeal"}, lean=0.03):
    w, d, cy = 4.3, 1.9, 0.42
    top = walls(w, d, 1.2, (0, cy, 0), foot="StoneLight", footh=0.16)
    box((w + 0.22, 2.5, 0.12), (0, 0.16, top + 0.06), "Coral", bevel=0.03)
    fy = cy - d / 2
    # the great dome on its drum, a small one on each side
    lathe([(1.02, 0), (1.0, 0.32)], 12, (0, cy, top + 0.1), 0.95, "Wall")
    lathe([(1.07, 0.3), (1.07, 0.38)], 12, (0, cy, top + 0.1), "Coral")
    dome(1.0, 1.1, (0, cy, top + 0.46), n=12, rings=4)
    lathe([(0.1, 0), (0.05, 0.1), (0.09, 0.2), (0, 0.42)], 5, (0, cy, top + 1.52), "Gold")
    for a in (-38, 0, 38):
        with at((0, cy, top + 0.27), rz=a):
            box((0.2, 0.04, 0.17), (0, -1.0, 0), PANE, "Glass")
    for sx in (-1, 1):
        lathe([(0.7, 0), (0.68, 0.14)], 10, (sx * 1.5, cy, top + 0.1), 0.93, "Wall")
        dome(0.66, 0.74, (sx * 1.5, cy, top + 0.24), n=10, rings=3, c=0.84)
        lathe([(0.06, 0), (0.0, 0.22)], 4, (sx * 1.5, cy, top + 0.95), "Gold")
    # steam leaves a vent behind the left dome
    cyl(0.12, 0.5, (-2.0, cy + 0.6, top + 0.1), "StoneLight", n=6, r2=0.1)
    lathe([(0.17, 0), (0.05, 0.12)], 6, (-2.0, cy + 0.6, top + 0.6), "Coral")
    smoke((-2.0, cy + 0.6, top + 0.76))
    # columns carry the porch, a pediment over the door
    for x in (-2.0, -1.0, 1.0, 2.0):
        lathe([(0.16, 0), (0.105, 0.12), (0.095, 1.08), (0.17, top)], 6, (x, -0.82, 0), "White", vary=0.03)
    gable(1.5, 0.62, 0.42, (0, -0.72, top + 0.12), ridge="y", wall=0.98, courses=2, over=0.1, sag=0, ends=0.05, c=0.92)
    with at((0, -1.035, top + 0.26)):
        lathe([(0.11, 0), (0.11, 0.03)], 8, (0, 0, 0), "Gold", rx=90)
    with at((0, fy, 0)):
        door(0.6, 0.86, c="RoofTealDark", framec="StoneLight", arch=True, knob=False, step=None)
    for sx in (-1, 1):
        with at((sx * 1.5, fy, 0.7)):
            porthole(0.21, "Coral")
        with at((sx * w / 2, cy, 0.72), rz=90 * sx):
            porthole(0.19, "Coral")
        box((0.1, 0.05, 0.9), (sx * 0.75, fy - 0.02, 0.6), 0.9, "Wall")
    box((4.4, 0.72, 0.06), (0, -0.86, 0.03), "StoneLight", vary=0.04)
    # the warm pool in front, and a tub on each side
    box((1.7, 0.6, 0.26), (0, -1.16, 0.13), "StoneLight", bevel=0.04, vary=0.04)
    box((1.46, 0.4, 0.05), (0, -1.16, 0.25), "Water")
    for i, (x, y) in enumerate(((-0.34, -1.14), (0.08, -1.2), (0.42, -1.12))):
        blob(0.08 + 0.025 * (i % 2), (x, y, 0.3), "White", detail=0, bumps=0.1)
    for sx in (-1, 1):
        lathe([(0.27, 0), (0.31, 0.34), (0.26, 0.34), (0.25, 0.26)], 8, (sx * 1.5, -1.17, 0.04), "Wood", vary=0.1)
        lathe([(0.26, 0.3), (0, 0.31)], 8, (sx * 1.5, -1.17, 0.04), "Water")
    blob(0.1, (1.45, -1.15, 0.42), "Skin", detail=0, bumps=0)
    box((0.3, 0.07, 0.03), (-1.5, -1.42, 0.37), "Coral")
    for sx in (-1, 1):
        lathe([(0.11, 0), (0.14, 0.2)], 6, (sx * 2.25, -1.22, 0.04), "Brick")
        lathe([(0.15, 0.18), (0.1, 0.5), (0.0, 0.9)], 6, (sx * 2.25, -1.22, 0.04), "LeafDark", vary=0.1)
    smoke((0, -1.16, 0.45))

# ---- Echo Hall -------------------------------------------------------------------------------------------------------


def echo_hall(level):
    grand = {1: 0, 3: 1, 5: 2}[level]
    with asset("EchoHall", grand + 1, 1, fit=(5, 5, 4), tints={"Roof": "RoofPlum"}, lean=0.015):
        sz = 0.4
        if grand:
            lathe([(2.48, 0), (2.48, 0.14)], 12, (0, 0, 0), "StoneLight" if grand == 1 else "Marble", vary=0.05)
            sz = 0.5
        lathe([(2.36, 0), (2.36, sz - 0.07), (2.3, sz)], 16, (0, 0, 0), "WoodLight", vary=0.06)
        # the shell: bands that step into it, each a little smaller than the one before
        R, y0, D = (2.08, 2.2, 2.32)[grand], 0.62, 1.68
        prof = arc(1.0, 8, zs=1.12) + arc(0.93, 8, zs=1.12)[::-1]
        bands = 3 + grand
        colours = [(1.0, "Roof"), ("Coral", "Trim"), ("Yellow", "Trim"), ("White", "Trim"), (0.8, "Roof")]
        if grand == 2:
            colours = [(1.0, "Roof"), ("Gold", "Trim"), ("Coral", "Trim"), ("White", "Trim"), (0.8, "Roof")]
        for i in range(bands):
            t0, t1 = math.radians(82 * i / bands), math.radians(82 * (i + 1) / bands)
            st = [(y0 + D * math.sin(t0), sz, R * math.cos(t0) + 0.045), (y0 + D * math.sin(t1), sz, R * math.cos(t1))]
            if i == bands - 1:
                st.append((y0 + D, sz, 0.03))
            c, piece = colours[i]
            sweep(prof, st, c, piece, axis="y", vary=0.05)
        if grand == 2:
            sweep(arc(1.05, 8, zs=1.12) + arc(0.9, 8, zs=1.12)[::-1], [(y0 - 0.08, sz, R), (y0 + 0.02, sz, R)], "Gold", axis="y")
        # the star over the mouth of the shell
        sr = 0.24 + 0.05 * grand
        star = [((sr if i % 2 == 0 else sr * 0.45) * math.sin(math.radians(i * 36)), (sr if i % 2 == 0 else sr * 0.45) * math.cos(math.radians(i * 36))) for i in range(10)]
        sy, szz = y0 - 0.1, sz + R * 1.12 + 0.42 + 0.05 * grand
        box((0.05, 0.05, 0.3), (0, sy + 0.06, sz + R * 1.12 + 0.1), "BeamDark")
        sweep(star, [(-0.04, 0, 1), (0.04, 0, 1)], "Glow", "Star", axis="y", loc=(0, sy, szz))
        sway("Star", (0, 1, 0), 12, (0, sy, szz))
        # the band: a big drum, a bass and two horns
        lathe([(0.44, 0), (0.47, 0.2), (0.44, 0.4)], 8, (0.75, -1.02, sz), "Red", vary=0.05)
        lathe([(0.41, 0.4), (0.0, 0.42)], 8, (0.75, -1.02, sz), "White")
        with at((-0.6, -0.9, sz), rx=-10, ry=6):
            blob(0.4, (0, 0, 0.42), "Wood", s=(1, 0.42, 1.05), detail=0, bumps=0.05)
            blob(0.3, (0, 0, 0.92), "Wood", s=(1, 0.42, 1.0), detail=0, bumps=0.05)
            box((0.09, 0.07, 0.9), (0, -0.04, 1.5), "BeamDark")
            box((0.03, 0.02, 1.2), (0, -0.16, 0.95), "White")
            blob(0.08, (0, -0.02, 1.98), "BeamDark", detail=0, bumps=0)
        for sx in (-1, 1):
            with at((sx * 2.08, -0.3, sz), ry=-4 * sx):
                lathe([(0.13, 0), (0.1, 0.3), (0.085, 1.5)], 6, (0, 0, 0), "Copper")
                lathe([(0.08, 0), (0.11, 0.2), (0.19, 0.36), (0.31, 0.46)], 7, (0, 0.06, 1.42), "Gold", rx=62)
                lathe([(0.25, 0.462), (0.25, 0.47)], 7, (0, 0.06, 1.42), "Dark", rx=62)
        # rows of seats
        for sx in (-1, 1):
            bench(1.2, (sx * 1.08, -1.78, sz), rz=sx * -14)
        smoke((0, -1.0, 2.0))
        if not grand:
            bush(0.2, (2.25, 2.2, 0), "LeafDark")
            bush(0.18, (-2.2, 2.25, 0))
            return
        # two pylons behind the shell
        h = 3.5 if grand == 1 else 4.3
        for sx in (-1, 1):
            px, py = sx * 2.12, 1.55
            lathe([(0.3, 0), (0.24, 0.3), (0.2, h - 0.22), (0.29, h - 0.12), (0.29, h)], 8, (px, py, 0), 0.78, "Roof", vary=0.05)
            lathe([(0.3, 0), (0.38, 0.24), (0.26, 0.58), (0.07, 0.8), (0, 1.02)], 8, (px, py, h), 1.0 if grand == 1 else "Gold", "Roof" if grand == 1 else "Trim", vary=0.04)
            if grand == 1:
                lamp((px, py - 0.27, h - 0.5), 0.13, hood="Gold")
            else:
                with at((px, py - 0.25, h - 0.3)):
                    banner(0.42, 1.0, "Coral")
        # footlights along the front of the stage
        n = 5
        for i in range(n):
            a = math.radians(270 + (i - (n - 1) / 2) * (17 if grand == 1 else 20))
            box((0.12, 0.12, 0.11), (2.2 * math.cos(a), 2.2 * math.sin(a), sz + 0.05), "Glow", "Glass", rz=math.degrees(a) + 90)
        if grand == 2:
            # lamps round the mouth of the shell, and steps up to the stage
            for i in range(5):
                a = math.radians(30 + i * 30)
                box((0.12, 0.08, 0.12), (R * math.cos(a), y0 - 0.14, sz + R * 1.12 * math.sin(a)), "Glow", "Glass")
            for sx in (-1, 1):
                with at((sx * 2.2, 0.62 - 0.1, sz)):
                    lathe([(0.14, 0), (0.1, 0.1), (0.1, 0.7), (0.17, 0.8)], 6, (0, -0.5, 0), "Marble")


echo_hall(1)
echo_hall(3)
echo_hall(5)
