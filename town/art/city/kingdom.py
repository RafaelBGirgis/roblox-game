"""The kingdom: what defends it (Watchtower, Gatehouse, Barracks), the Keep in four ages, the six wonders, and the
pieces of the kingdom wall with the bridge over its moat.

Wall pieces fill one cell and do not lean, so they join: the wall runs along X through the middle of the cell, 0.6 thick,
its walk 1.46 high and its merlons 1.7. An arm reaches the cell's edge at +X, -X, +Y (behind) or -Y (front).
"""
import math, random

import kit
from kit import *

RED, GOLD = "Red", "Yellow"  # CityStyle.Flag and FlagSecond


# ---- helpers ----------------------------------------------------------------------------------------------------------


def tower(r, h, loc=(0, 0, 0), n=8, c="Stone", piece="Trim", taper=0.86, rings=4, vary=0.15, corbel=0.07, foot="StoneDark", turn=None):
    """A round tower that narrows upwards and steps out under its top. Returns (height of the top, radius there)."""
    turn = 180 / n if turn is None else turn
    rt = r * taper
    ch = 0.24 if corbel else 0
    prof = [(r + (rt - r) * i / rings, (h - ch) * i / rings) for i in range(rings + 1)]
    if corbel:
        prof += [(rt + corbel, h - ch + 0.1), (rt + corbel, h)]
    lathe(prof, n, loc, c, piece, turn=turn, vary=vary)
    if foot:
        lathe([(r * 1.16 + 0.03, 0), (r * 1.05, 0.22)], n, loc, foot, "Trim", turn=turn, vary=0.08)
    return loc[2] + h, rt + corbel


def keep_block(w, d, h, loc=(0, 0, 0), c=0.92, piece="Wall", taper=0.9, rings=4, vary=0.08, corbel=0.08):
    """A square tower with a batter, in courses. Returns (top, width at the top, depth at the top)."""
    ch = 0.26 if corbel else 0
    prof = [(1 + (taper - 1) * i / rings, (h - ch) * i / rings) for i in range(rings + 1)]
    k = taper
    if corbel:
        k = taper + corbel * 2 / w
        prof += [(k, h - ch + 0.1), (k, h)]
    s = math.sqrt(2) / 2
    lathe(prof, 4, loc, c, piece, turn=45, vary=vary, squash=(w * s, d * s))
    return loc[2] + h, w * k, d * k


def merlons(r, loc, n=6, h=0.17, t=0.09, c="StoneLight", piece="Trim", turn=0.0, w=None):
    """Battlements round a tower top at `loc`."""
    w = w or 2 * math.pi * r / n * 0.52
    for i in range(n):
        with at(loc, rz=turn + 360 * i / n):
            box((w, t, h), (0, -(r - t / 2), h / 2), c, piece)


def crenels(w, d, loc, h=0.2, t=0.1, c="StoneLight", piece="Trim", step=0.42, sides=(0, 90, 180, 270)):
    """Battlements round a square top (w by d) at `loc`."""
    for rz in sides:
        ln, off = (w, d / 2) if rz in (0, 180) else (d, w / 2)
        k = max(2, round(ln / step / 2) + 1)
        mw = ln / (2 * k - 1)
        for i in range(k):
            if rz in (90, 270) and i in (0, k - 1) and len(sides) == 4:
                continue  # the corner merlons belong to the front and the back
            u = -ln / 2 + mw / 2 + (ln - mw) * i / (k - 1)
            with at(loc, rz=rz):
                box((mw, t, h), (u, -(off - t / 2), h / 2), c, piece)


def cone(r, h, loc, n=8, c=1.0, piece="Roof", flare=0.12, courses=3, knob="Gold", turn=None, vary=0.07):
    """A pointed, flared roof with a golden knob."""
    spire(r, h, loc, n=n, courses=courses, flare=flare, c=c, piece=piece, turn=180 / n if turn is None else turn, vary=vary)
    if knob:
        lathe([(0.0, -0.05), (0.05, 0.0), (0.0, 0.1)], 4, (loc[0], loc[1], loc[2] + h + 0.03), knob)


def flag(loc, h=0.7, w=0.42, c=RED, c2=GOLD, fh=None, plain=False):
    """A flag on its pole standing on `loc`: a piece of its own that turns a little in the wind."""
    name = f"Flag{sum(1 for p in kit._cur.moves if p.startswith('Flag')) + 1}"
    fh = fh or w * 0.62
    with at(loc):
        lathe([(0.022, 0), (0.018, h), (0.0, h + 0.06)], 4, (0, 0, 0), "BeamDark", name)
        with at((0.015, 0, h - fh - 0.02), rx=90):
            if plain:
                plate([(0, 0), (w, -0.02), (w * 0.78, fh / 2), (w, fh + 0.02), (0, fh)], -0.012, 0.012, c, name)
            else:
                plate([(0, 0), (w * 0.5, 0.03), (w, -0.02), (w * 0.78, fh / 2), (w, fh + 0.02), (w * 0.5, fh - 0.03), (0, fh)], -0.012, 0.012, c, name)
                plate([(0, fh * 0.36), (w * 0.84, fh * 0.4), (w * 0.84, fh * 0.6), (0, fh * 0.64)], -0.018, 0.018, c2, name)
        sway(name, (0, 0, 1), 9, (0, 0, 0))


def banner(w=0.26, h=0.6, c=RED, c2=GOLD, piece="Trim"):
    """A cloth hanging on a wall that looks to -Y; its top middle is the origin of the current `at`."""
    with at((0, -0.02, 0), rx=90):
        plate([(-w / 2, 0), (-w / 2, -h), (0, -h + w * 0.45), (w / 2, -h), (w / 2, 0)], -0.012, 0.012, c, piece)
        plate([(-w * 0.2, -0.02), (-w * 0.2, -h + w * 0.5), (0, -h + w * 0.72), (w * 0.2, -h + w * 0.5), (w * 0.2, -0.02)], -0.02, 0.02, c2, piece)
    box((w + 0.08, 0.04, 0.04), (0, -0.02, 0.01), "BeamDark", piece)


def slit(w=0.1, h=0.3, c="StoneShade", lit=True):
    """A narrow window looking to -Y, its middle at the origin of the current `at`."""
    box((w + 0.07, 0.03, h + 0.08), (0, -0.01, 0), c)
    box((w, 0.03, h), (0, -0.025, 0), "#ffe9a8" if lit else "Dark", "Glass" if lit else "Trim")


def pane(w=0.26, h=0.4, c="StoneLight", point=True):
    """A castle window looking to -Y with a pointed head."""
    box((w + 0.08, 0.04, h + 0.06), (0, -0.012, -0.01), c)
    box((w, 0.04, h), (0, -0.03, 0), "#ffe9a8", "Glass")
    if point:
        lathe([(w * 0.62, 0), (w * 0.62, 0.04)], 3, (0, 0.008, h / 2 - 0.02), c, rx=90, turn=-90, squash=(1, 0.8))


def moss(loc, r=0.15, c="Moss", s=(1.5, 1.1, 0.7)):
    blob(r, loc, c, s=s, detail=0, bumps=0.25, vary=0.12)


def arch(span, spring, rise, wide, top, deep, c="StoneLight", piece="Trim", vary=0.0, steps=6):
    """A block from z = spring to `top`, `wide` across (X) and `deep` (Y), with an arched way through it."""
    pts = [(-wide / 2, spring)]
    for i in range(steps + 1):
        t = math.pi * (1 - i / steps)
        pts.append((span / 2 * math.cos(t), spring + rise * math.sin(t)))
    pts += [(wide / 2, spring), (wide / 2, top), (-wide / 2, top)]
    sweep(pts, [(-deep / 2, 0, 1), (deep / 2, 0, 1)], c, piece, axis="y", vary=vary)


def stakes(x0, x1, y, h=0.7, n=None, r=0.06, c="Wood"):
    """A palisade of pointed logs along X."""
    n = n or max(2, round(abs(x1 - x0) / (r * 2.1)))
    q = rnd()
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        hh = h * q.uniform(0.88, 1.08)
        lathe([(r, 0), (r, hh - 0.1), (0.0, hh)], 4, (x, y, 0), c, turn=q.uniform(0, 90), vary=0.1)


def log_tower(w, h, loc, c="Wood", vary=0.1):
    """A square tower of upright planks with dark corner posts."""
    x, y, z = loc
    keep_block(w, w, h, loc, c, "Trim", taper=0.9, rings=3, vary=vary, corbel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod((x + sx * w / 2, y + sy * w / 2, z), (x + sx * w * 0.45, y + sy * w * 0.45, z + h + 0.02), 0.035, "BeamDark", n=4)


# ---- walls -----------------------------------------------------------------------------------------------------------

WALK, MERLON = 1.36, 0.24


def run(x0, x1, merlon=True, c="Stone", cuts=2, foot=True):
    """A stretch of the kingdom wall along X."""
    q = rnd()
    prof = [(0.33, 0.0), (0.315, 0.5), (0.3, 0.95), (0.3, WALK), (-0.3, WALK), (-0.3, 0.95), (-0.315, 0.5), (-0.33, 0.0)]
    xs = sorted([x0, x1] + [x0 + (x1 - x0) * (i + 1 + q.uniform(-0.25, 0.25)) / (cuts + 1) for i in range(cuts)])
    sweep(prof, [(x, 0, 1) for x in xs], c, vary=0.13)
    mid, ln = (x0 + x1) / 2, x1 - x0
    if foot:
        sweep([(0.41, 0.0), (0.36, 0.2), (-0.36, 0.2), (-0.41, 0.0)], [(x0, 0, 1), (mid, 0, 1), (x1, 0, 1)], "StoneDark", vary=0.08)
    cx0 = max(x0, 0.41) if x0 > 0 else x0  # an arm's walk starts outside the turret
    box((x1 - cx0, 0.76, 0.1), ((cx0 + x1) / 2, 0, WALK + 0.05), "StoneLight")
    if merlon:
        for s in (-1, 1):
            box((0.5, 0.1, MERLON), (mid, s * 0.33, WALK + 0.1 + MERLON / 2), "StoneLight", vary=0.04)


def turret(roof=False, r=0.4, h=1.92):
    top, rt = tower(r, h, n=8, taper=0.9, rings=3, corbel=0.06)
    if roof:
        lathe([(rt - 0.04, 0), (rt - 0.04, 0.12)], 8, (0, 0, top), "StoneLight", turn=22.5)
        cone(rt - 0.06, 0.78, (0, 0, top + 0.12), flare=0.1)
    else:
        merlons(rt, (0, 0, top), n=6, h=0.2)
    return top


def wmoss(x, side, r=0.1, z=0.05):
    """Moss at the wall's foot that stays inside the cell."""
    moss((max(-0.5 + r * 2, min(0.5 - r * 2, x)), side * (0.49 - r * 1.45), z), r)


def arms(turns):
    for rz in turns:
        with at(rz=rz):
            run(0.26, 0.5, merlon=False, cuts=0)


def wall(kind, variant=1, roof=False):
    return asset(kind, 1, variant, fit=(1, 1, 3 if roof else 2), tints={"Roof": "RoofBlue"}, lean=0, ao=0.35)


group("Walls")

with wall("WallStraight"):
    run(-0.5, 0.5)
    wmoss(-0.22, -1, 0.1)
    wmoss(0.3, 1, 0.08)

with wall("WallStraight", 2):  # mossy and a little broken
    run(-0.5, 0.5, merlon=False)
    box((0.5, 0.1, MERLON), (0, 0.33, WALK + 0.1 + MERLON / 2), "StoneLight")
    box((0.3, 0.1, MERLON * 0.55), (-0.1, -0.33, WALK + 0.1 + MERLON * 0.27), "StoneLight", rz=3)
    for x, side, z, r in ((-0.3, -1, 0.07, 0.11), (0.12, -1, 0.05, 0.09), (0.34, 1, 0.06, 0.1), (-0.2, 1, 0.05, 0.09)):
        wmoss(x, side, r, z)
    moss((0.18, -0.3, WALK + 0.12), 0.08)
    with at((0.2, -0.325, 0.0), rx=1.8):  # ivy climbing the front
        for z, x, r in ((0.3, 0.02, 0.12), (0.62, -0.05, 0.1), (0.9, 0.04, 0.085)):
            blob(r, (x, 0, z), "MossDark", s=(1.3, 0.35, 1.3), detail=0, bumps=0.25, vary=0.12)

with wall("WallStraight", 3, roof=True):  # a little turret with banners
    run(-0.5, 0.5, merlon=False)
    for s in (-1, 1):
        for x in (-0.4, 0.4):
            box((0.2, 0.1, MERLON), (x, s * 0.33, WALK + 0.1 + MERLON / 2), "StoneLight")
    top, w, d = keep_block(0.52, 0.8, 1.86, c="Stone", piece="Trim", taper=0.96, rings=3, vary=0.06, corbel=0.05)
    cone(0.36, 0.62, (0, 0, top), n=4, turn=45, flare=0.1)
    for rz in (0, 180):
        with at((0, 0, 1.6), rz=rz):
            with at((0, -0.41, 0)):
                banner(0.24, 0.62)
    wmoss(0.3, -1, 0.09)

with wall("WallCorner", roof=True):
    arms((0, 90))
    turret(True)
    moss((-0.3, -0.3, 0.06), 0.09)

with wall("WallTee"):
    run(-0.5, 0.5, merlon=False, cuts=1)
    arms((90,))
    turret()
    wmoss(0.3, -1, 0.09)

with wall("WallCross"):
    run(-0.5, 0.5, merlon=False, cuts=1)
    arms((90, 270))
    turret()

with wall("WallEnd", roof=True):
    arms((0,))
    turret(True)
    moss((-0.3, 0.3, 0.06), 0.09)
    moss((-0.3, -0.3, 0.05), 0.08)

with wall("WallPost", roof=True):
    turret(True)
    with at((0, 0, 1.5)):
        with at((0, -0.43, 0)):
            banner(0.22, 0.55)
    moss((0.3, 0.3, 0.06), 0.09)
    moss((-0.3, -0.3, 0.05), 0.08)

with asset("Bridge", 1, 1, fit=(1, 1, 1), lean=0, ao=0.35):
    # planks across, on two beams; the road runs along Y
    q = rnd()
    ys = [-0.5 + i / 6 for i in range(7)]
    sweep([(-0.4, 0.07), (0.4, 0.07), (0.4, 0.14), (-0.4, 0.14)], [(y, q.uniform(-0.008, 0.008) if 0 < i < 6 else 0, 1) for i, y in enumerate(ys)], "Wood", axis="y", vary=0.12)
    for s in (-1, 1):
        # a stone kerb with a rounded stone rail on short pillars
        sweep([(s * 0.5, 0.0), (s * 0.36, 0.0), (s * 0.36, 0.2), (s * 0.5, 0.2)], [(-0.5, 0, 1), (-0.12, 0, 1), (0.2, 0, 1), (0.5, 0, 1)], "Stone", axis="y", vary=0.08)
        sweep([(s * 0.48, 0.34), (s * 0.38, 0.34), (s * 0.37, 0.42), (s * 0.43, 0.45), (s * 0.49, 0.42)], [(-0.5, 0, 1), (0.5, 0, 1)], "StoneLight", axis="y")
        for y in (-0.25, 0.25):
            box((0.09, 0.12, 0.16), (s * 0.43, y, 0.27), "StoneDark", taper=0.8)
        box((0.15, 0.16, 0.5), (s * 0.43, 0, 0.25), "Stone", taper=0.85, vary=0.05)
        lathe([(0.1, 0.0), (0.075, 0.07), (0.0, 0.12)], 4, (s * 0.43, 0, 0.5), "StoneLight", turn=45)


# ---- defence ---------------------------------------------------------------------------------------------------------

group("Defence")


def defence(kind, level, fit):
    level = {1: 1, 3: 2, 5: 3}[level]  # the looks were drawn as 1, 3 and 5
    return asset(kind, level, 1, fit=fit, tints={"Roof": "RoofRed"}, lean=0.012)


def shield(c=RED, boss="Gold", r=0.15, n=8):
    """A round shield looking to -Y at the origin of the current `at`."""
    lathe([(r, 0), (r * 0.7, 0.035), (0.0, 0.05)] if boss else [(r, 0), (0.0, 0.05)], n, (0, 0, 0), c, rx=90)
    if boss:
        lathe([(r * 0.3, 0.03), (0.0, 0.08)], 5, (0, 0, 0), boss, rx=90)


def straw_man(loc, rz=0):
    with at(loc, rz=rz, ry=5):
        box((0.06, 0.06, 0.8), (0, 0, 0.4), "Beam")
        blob(0.19, (0, 0, 0.5), "Straw", s=(1, 0.8, 1.3), detail=0, bumps=0.15)
        blob(0.11, (0, 0, 0.86), "Path", detail=0, bumps=0.08)
        box((0.6, 0.05, 0.05), (0, 0, 0.64), "Beam")
        lathe([(0.14, 0), (0.0, 0.14)], 5, (0, 0, 0.93), "Thatch")


def shield_rack(loc, rz=0):
    with at(loc, rz=rz):
        box((0.9, 0.05, 0.05), (0, 0, 0.42), "Beam")
        for x in (-0.42, 0.42):
            box((0.05, 0.05, 0.46), (x, 0, 0.23), "Beam")
        for x, c in ((-0.25, "Yellow"), (0.0, "Blue"), (0.25, RED)):
            with at((x, -0.05, 0.26), rx=-12):
                shield(c, None, 0.13, n=6)


# Watchtower: a lookout on legs, then a stone tower with a timber gallery, then a tall tower with battlements and banners
with defence("Watchtower", 1, (1, 1, 4)):
    with at(s=(0.9, 0.9, 1)):
        for sx in (-1, 1):
            for sy in (-1, 1):
                rod((sx * 0.38, sy * 0.38, 0), (sx * 0.25, sy * 0.25, 2.34), 0.045, "Beam", n=5)
        for rz in (0, 90, 180, 270):
            with at(rz=rz):
                rod((-0.36, -0.36, 0.25), (0.3, -0.3, 1.25), 0.026, "Wood", n=4)
                rod((0.3, -0.3, 1.25), (-0.26, -0.26, 2.2), 0.026, "Wood", n=4)
                box((0.62, 0.05, 0.05), (0, -0.305, 1.25), "BeamDark")
        box((0.82, 0.82, 0.07), (0, 0, 2.36), "WoodLight", vary=0.08)
        for rz in (0, 90, 180, 270):
            with at((0, 0, 2.4), rz=rz):
                box((0.84, 0.04, 0.13), (0, -0.4, 0.09), "Wood", vary=0.1)
                box((0.84, 0.04, 0.11), (0, -0.4, 0.24), "WoodLight", vary=0.1)
                box((0.05, 0.05, 0.78), (0.37, -0.37, 0.39), "Beam")
        spire(0.56, 0.72, (0, 0, 3.16), n=4, turn=45, flare=0.1, c="Thatch", piece="Trim", vary=0.1)
        with at((0.12, -0.43, 0), rx=-7):  # the ladder
            for x in (-0.11, 0.11):
                box((0.035, 0.035, 2.36), (x, 0, 1.18), "WoodLight")
            for i in range(6):
                box((0.22, 0.03, 0.03), (0, 0, 0.3 + i * 0.37), "Wood")
        with at((-0.18, -0.43, 2.56)):
            shield(RED, "Gold", 0.13)
        flag((0, 0, 3.84), 0.5, 0.3)
        cyl(0.1, 0.24, (-0.3, 0.05, 0), "Wood", n=6, r2=0.09, vary=0.08)
        moss((0.33, 0.36, 0.04), 0.11)
        mark("Lookout", (0, 0, 2.45))

with defence("Watchtower", 3, (1, 1, 5)):
    with at(s=(0.9, 0.9, 1)):
        top, rt = tower(0.33, 2.7, taper=0.84, rings=5, corbel=0.06)
        lathe([(rt, -0.04), (0.47, 0.1), (0.47, 0.42), (0.43, 0.42), (0.43, 0.12)], 8, (0, 0, top), "WoodLight", turn=22.5, vary=0.1)
        lathe([(0.48, 0.0), (0.48, 0.07)], 8, (0, 0, top + 0.07), "Beam", turn=22.5)
        cyl(0.27, 0.72, (0, 0, top), "#ffe9a8", "Glass", n=8, turn=22.5)
        for i in range(8):
            with at((0, 0, top + 0.1), rz=i * 45 + 22.5):
                box((0.05, 0.05, 0.64), (0, -0.42, 0.32), "Beam")
        cone(0.42, 1.05, (0, 0, top + 0.74), flare=0.07)
        with at((0, -0.345, 0)):
            door(0.24, 0.42, arch=True, step="StoneLight")
        with at((0, -0.3, 1.5)):
            slit(0.09, 0.28)
        with at(rz=90):
            with at((0, -0.29, 1.9)):
                slit(0.09, 0.26)
        with at((0, -0.46, top + 0.26)):
            shield(RED, "Gold", 0.13)
        flag((0, 0, top + 1.8), 0.55, 0.34)
        moss((0.3, -0.3, 0.05), 0.13)
        moss((-0.33, 0.2, 0.05), 0.11)
        blob(0.09, (0.16, -0.29, 0.75), "MossDark", s=(1.3, 0.4, 1.6), detail=0, bumps=0.2)
        mark("Lookout", (0, 0, top + 0.1))

with defence("Watchtower", 5, (1, 1, 6)):
    with at(s=(0.9, 0.9, 1)):
        top, rt = tower(0.37, 3.25, c="StoneLight", taper=0.8, rings=6, corbel=0.0, foot="Stone")
        lathe([(0.39, 0), (0.39, 0.09)], 8, (0, 0, 1.7), "Gold", turn=22.5)
        lathe([(rt, -0.3), (0.46, 0.0), (0.46, 0.34), (0.4, 0.34), (0.4, 0.2)], 8, (0, 0, top), "Stone", turn=22.5, vary=0.09)
        merlons(0.46, (0, 0, top + 0.34), n=8, h=0.16, turn=0)
        cyl(0.3, 0.72, (0, 0, top + 0.2), "StoneLight", n=8, turn=22.5, vary=0.06)
        for i in range(4):
            with at((0, 0, top + 0.62), rz=i * 90):
                with at((0, -0.28, 0)):
                    slit(0.13, 0.2, c="Stone")
        cone(0.36, 1.35, (0, 0, top + 0.92), flare=0.11, courses=4)
        lathe([(0.34, 0), (0.34, 0.06)], 8, (0, 0, top + 0.88), "Gold", turn=22.5)
        with at((0, -0.385, 0)):
            door(0.26, 0.46, arch=True, step="StoneLight", c="RoofRedDark")
        for rz, z in ((0, 2.75), (120, 2.6), (240, 2.6)):
            with at(rz=rz):
                with at((0, -0.325, z)):
                    banner(0.24, 0.75)
        with at((0, -0.345, 1.35)):
            slit(0.09, 0.28)
        with at(rz=90):
            with at((0, -0.33, 2.1)):
                slit(0.09, 0.26)
        flag((0, 0, top + 2.3), 0.62, 0.4)
        for x, y, r in ((0.32, -0.32, 0.14), (-0.36, 0.1, 0.12), (0.1, 0.38, 0.1)):
            moss((x, y, 0.05), r)
        blob(0.1, (-0.2, -0.3, 0.9), "MossDark", s=(1.3, 0.4, 1.8), detail=0, bumps=0.2)
        mark("Lookout", (0, 0, top + 0.34))


# Gatehouse: stands in the line of a wall (along X) over a road (along Y)
def portcullis(z=1.0, w=0.96, c="IronDark"):
    for x in (-0.3, 0.0, 0.3):
        lathe([(0.0, -0.1), (0.035, 0.0), (0.035, 0.46)], 4, (x, -0.16, z - 0.24), c)
    for dz in (0.0, 0.17):
        box((w, 0.045, 0.045), (0, -0.16, z + dz), c)


with defence("Gatehouse", 1, (3, 1, 3)):
    for s in (-1, 1):
        log_tower(0.72, 1.9, (s * 1.03, 0, 0))
        box((0.8, 0.8, 0.06), (s * 1.03, 0, 1.93), "WoodLight")
        for rz in (0, 90, 180, 270):
            with at((s * 1.03, 0, 1.96), rz=rz):
                box((0.8, 0.04, 0.2), (0, -0.38, 0.1), "Wood", vary=0.1)
                box((0.045, 0.045, 0.56), (0.36, -0.36, 0.28), "Beam")
        spire(0.54, 0.62, (s * 1.03, 0, 2.52), n=4, turn=45, flare=0.08, c="Thatch", piece="Trim", vary=0.1)
        with at((s * 1.03, -0.345, 1.2)):
            slit(0.1, 0.24, c="BeamDark", lit=False)
        # the gate's two leaves stand open
        with at((s * 0.7, 0.1, 0), rz=s * 52):
            box((0.56, 0.05, 1.1), (-s * 0.28, 0, 0.58), "Wood", vary=0.1)
            box((0.56, 0.06, 0.06), (-s * 0.28, 0, 0.3), "IronDark")
            box((0.56, 0.06, 0.06), (-s * 0.28, 0, 0.9), "IronDark")
    box((1.6, 0.6, 0.08), (0, 0, 1.36), "WoodLight", vary=0.08)
    box((1.6, 0.1, 0.14), (0, -0.28, 1.27), "Beam")
    box((1.6, 0.1, 0.14), (0, 0.28, 1.27), "Beam")
    with at((0, 0, 1.4)):
        stakes(-0.74, 0.74, -0.3, 0.42, n=9, r=0.05, c="Wood")
        stakes(-0.74, 0.74, 0.3, 0.42, n=9, r=0.05, c="Wood")
    with at((0, -0.37, 1.72)):
        shield(RED, "Gold", 0.16)
    flag((1.03, 0, 3.12), 0.45, 0.3, c=GOLD, c2=RED)
    moss((-1.2, -0.37, 0.05), 0.08)
    moss((0.72, 0.38, 0.05), 0.08)
    mark("Gate", (0, -0.5, 0))


def stone_gate(level):
    high = level == 5
    h = 3.0 if high else 2.5
    c = "StoneLight" if high else "Stone"
    for s in (-1, 1):
        top, rt = tower(0.4, h, (s * 1.03, 0, 0), c=c, taper=0.88, rings=5, corbel=0.06, foot="StoneDark")
        if high:
            lathe([(rt + 0.01, 0), (rt + 0.01, 0.08)], 8, (s * 1.03, 0, top - 0.3), "Gold", turn=22.5)
        merlons(rt, (s * 1.03, 0, top), n=8, h=0.16, turn=22.5)
        cyl(rt - 0.12, 0.2, (s * 1.03, 0, top), "StoneDark", n=8, turn=22.5)
        cone(rt - 0.13, 1.15 if high else 0.85, (s * 1.03, 0, top + 0.2), flare=0.1, courses=4 if high else 3)
        with at((s * 1.03, -0.37, 1.75)):
            slit(0.09, 0.3)
        with at((s * 1.03, -0.385, h - 0.5)):
            banner(0.26, 0.8 if high else 0.6, c=RED if high else GOLD, c2=GOLD if high else RED)
        with at(rz=0 if s > 0 else 180):
            run(1.36, 1.5, merlon=False, cuts=0)
        if high:
            flag((s * 1.03, 0, top + 1.38), 0.5, 0.34)
    arch(1.0, 0.8, 0.42, 1.34, 2.0, 0.74, "Stone", vary=0.1)
    for s in (-1, 1):
        box((0.17, 0.74, 0.8), (s * 0.585, 0, 0.4), "Stone", vary=0.08)
    box((0.2, 0.8, 0.26), (0, 0, 1.3), "StoneLight", taper=1.25)  # the keystone
    portcullis()
    blob(0.06, (0, -0.42, 1.52), "Glow", detail=0, bumps=0)
    box((0.03, 0.08, 0.03), (0, -0.4, 1.58), "IronDark")
    if not high:
        box((1.4, 0.84, 0.08), (0, 0, 2.04), "StoneLight")
        crenels(1.3, 0.84, (0, 0, 2.08), sides=(0, 180), step=0.3, h=0.2)
        with at((0, -0.38, 1.82)):
            shield(RED, "Gold", 0.15)
        flag((-1.03, 0, 3.58), 0.45, 0.32, c=GOLD, c2=RED)
    else:
        # a chamber over the gate, with a roof of its own
        box((1.44, 0.9, 0.09), (0, 0, 2.04), "Stone")
        ztop, w, d = keep_block(1.3, 0.84, 1.25, (0, 0, 2.08), "StoneLight", "Trim", taper=0.96, rings=3, vary=0.07, corbel=0.05)
        gable(w, d, 0.7, (0, 0, ztop), ridge="y", over=0.1, wall="StoneLight", wallpiece="Trim", courses=4, sag=0.03, ends=0.08)
        for z in (2.55,):
            for x in (-0.3, 0.3):
                with at((x, -0.42, z)):
                    pane(0.2, 0.3)
        with at((0, -0.41, 3.5)):
            shield(RED, "Gold", 0.16)
        lathe([(0.0, 0), (0.06, 0.06), (0.0, 0.2)], 4, (0, -0.4, ztop + 0.74), "Gold")
        lathe([(0.0, 0), (0.06, 0.06), (0.0, 0.2)], 4, (0, 0.4, ztop + 0.74), "Gold")
    moss((-1.2, -0.38, 0.05), 0.08)
    moss((0.68, -0.37, 0.05), 0.08)
    moss((1.25, 0.38, 0.05), 0.08)
    mark("Gate", (0, -0.5, 0))


with defence("Gatehouse", 3, (3, 1, 4)):
    stone_gate(3)
with defence("Gatehouse", 5, (3, 1, 5)):
    stone_gate(5)


# Barracks: a long house behind a yard
def yard(c="Wood", stone=False):
    """The drill yard in front: straw man, shields, and a fence round it."""
    straw_man((1.55, -1.0, 0), rz=-12)
    shield_rack((-1.5, -1.05, 0), rz=8)
    with at((0.75, -1.15, 0)):  # a weapon stand
        box((0.5, 0.05, 0.05), (0, 0, 0.5), "Beam")
        for x in (-0.22, 0.22):
            box((0.05, 0.3, 0.05), (x, 0, 0.25), "Beam", rx=20)
        for x in (-0.1, 0.1):
            rod((x, 0.12, 0), (x, -0.05, 0.9), 0.016, "WoodLight", n=4)
            lathe([(0.03, 0), (0.0, 0.1)], 4, (x, -0.06, 0.9), "Iron")


with defence("Barracks", 1, (5, 3, 3)):
    w, d, y = 3.6, 1.5, 0.55
    top, tw, td = keep_block(w, d, 1.0, (0, y, 0), "Wood", "Trim", taper=0.98, rings=2, vary=0.1, corbel=0)
    box((w + 0.06, d + 0.06, 0.14), (0, y, 0.07), "StoneDark", vary=0.08)
    gable(w, d, 0.95, (0, y, top), ridge="x", over=0.2, c="Thatch", piece="Trim", wall="WoodLight", wallpiece="Trim", courses=3, sag=0.07, vary=0.1, ends=0.14)
    fy = y - d / 2
    with at((0, fy, 0.14)):
        frame(w, 0.86, brace="v", posts=5, c="BeamDark")
    with at((0, fy, 0.1)):
        door(0.44, 0.66, c="Beam")
    for x in (-1.2, 1.2):
        with at((x, fy, 0.6)):
            window(0.3, 0.24, sill=False)
    with at((0, fy - 0.03, 1.05)):
        shield(RED, "Gold", 0.17)
    # the palisade
    stakes(-2.4, -0.45, -1.4, 0.62, n=13)
    stakes(0.45, 2.4, -1.4, 0.62, n=13)
    for s in (-1, 1):
        with at((s * 2.4, 0, 0), rz=90):
            stakes(-1.4, -0.2, 0, 0.62, n=8)
        lathe([(0.08, 0), (0.08, 0.9), (0.0, 1.02)], 5, (s * 0.45, -1.4, 0), "Beam")
    yard()
    flag((0.45, -1.4, 1.0), 0.45, 0.3)
    chimney(0.7, (1.2, y + 0.2, top + 0.45), w=0.2, c="Stone")
    moss((-2.1, 1.15, 0.05), 0.12)
    moss((2.0, 1.2, 0.05), 0.11)


def stone_barracks(level):
    high = level == 5
    w, d, y = 4.3, 1.6, 0.52
    hh = 1.95 if high else 1.3
    c = "StoneLight" if high else "Stone"
    top, tw, td = keep_block(w, d, hh, (0, y, 0), c, "Trim", taper=0.975, rings=4 if high else 3, vary=0.08, corbel=0.04)
    box((w + 0.12, d + 0.12, 0.2), (0, y, 0.1), "StoneDark", vary=0.08, bevel=0.03)
    gable(tw, td, 1.05 if high else 0.9, (0, y, top), ridge="x", over=0.18, wall=c, wallpiece="Trim", courses=4, sag=0.05, ends=0.12)
    fy = y - d / 2
    for x in (-1.65, -1.05, 1.05, 1.65):
        with at((x, fy, 0.75)):
            pane(0.22, 0.3, c="StoneDark", point=not high)
        if high:
            with at((x, fy + 0.012, 1.45)):
                pane(0.22, 0.3, c="Stone", point=False)
    # the gate tower
    th = 3.15 if high else 2.4
    ttop, w2, d2 = keep_block(1.3, 1.2, th, (0, -0.15, 0), "StoneLight" if not high else "Marble", "Trim", taper=0.9, rings=5, vary=0.07, corbel=0.07)
    crenels(w2, d2, (0, -0.15, ttop), step=0.42 if high else 0.3)
    with at((0, -0.75, 0)):
        door(0.52, 0.8, arch=True, c="BeamDark", framec="StoneDark", step="StoneLight", knob=not high)
    with at((0, -0.72, 1.55), rx=-3):
        for s in (-1, 1):
            rod((s * 0.4, -0.02, -0.4), (-s * 0.4, -0.02, 0.45), 0.02, "WoodLight", n=4)
            lathe([(0.04, 0), (0.0, 0.13)], 4, (-s * 0.43, -0.02, 0.47), "Iron", ry=-s * 43)
        shield(RED, "Gold", 0.24)
    flag((0.25, 0.1, ttop), 0.8, 0.5)
    for s in (-1, 1) if not high else ():
        dormer_x = s * 1.35
        with at((dormer_x, fy + 0.3, top + 0.12)):
            box((0.4, 0.44, 0.3), (0, 0.12, 0.15), c)
            gable(0.4, 0.44, 0.22, (0, 0.12, 0.3), ridge="y", courses=1, over=0.07, sag=0, ends=0.06, wall=c, wallpiece="Trim")
            with at((0, -0.1, 0.16)):
                slit(0.14, 0.16)
    chimney(0.85, (1.7, y + 0.3, top + 0.35), w=0.22, c="Stone")
    # a low wall round the yard
    for s in (-1, 1):
        sweep([(-0.09, 0), (0.09, 0), (0.07, 0.4), (-0.07, 0.4)], [(s * 0.6, 0, 1), (s * 1.5, 0, 1), (s * 2.36, 0, 1)], "Stone", vary=0.1, loc=(0, -1.38, 0))
        sweep([(-0.09, 0), (0.09, 0), (0.07, 0.4), (-0.07, 0.4)], [(-1.38, 0, 1), (-0.7, 0, 1), (-0.15, 0, 1)], "Stone", vary=0.1, axis="y", loc=(s * 2.36, 0, 0))
        box((0.2, 0.2, 0.62), (s * 0.6, -1.38, 0.31), "StoneLight", taper=0.85)
        lathe([(0.13, 0), (0.0, 0.14)], 4, (s * 0.6, -1.38, 0.62), "StoneDark", turn=45)
    yard()
    if high:
        box((w + 0.07, d + 0.07, 0.08), (0, y, 1.12), "Stone")
        tx, ty = -1.95, -0.35
        t2, rt = tower(0.46, 3.3, (tx, ty, 0), c="Marble", taper=0.86, rings=4, corbel=0.07, foot=None)
        merlons(rt, (tx, ty, t2), n=6, h=0.15, turn=0)
        cone(rt - 0.1, 1.2, (tx, ty, t2 + 0.1), flare=0.1, courses=3)
        with at((tx, ty - rt + 0.05, 2.75)):
            banner(0.28, 0.85)
        flag((tx, ty, t2 + 1.34), 0.5, 0.36)
        for x in (-0.36, 0.36):
            with at((x, -0.72, 2.75)):
                banner(0.24, 0.7)
        with at((0, -0.7, 2.25)):
            slit(0.12, 0.3)
        box((1.36, 1.26, 0.07), (0, -0.15, ttop - 0.42), "Gold")
    else:
        with at((0, -0.7, 2.0)):
            slit(0.12, 0.3)
    for x, yy, r in ((-2.27, 1.2, 0.1), (2.27, 0.9, 0.1), (-1.0, -1.2, 0.1), (2.2, -1.15, 0.1), (-0.75, -0.62, 0.11))[: 3 if high else 5]:
        moss((x, yy, 0.05), r)


with defence("Barracks", 3, (5, 3, 3)):
    stone_barracks(3)
with defence("Barracks", 5, (5, 3, 4)):
    stone_barracks(5)


# ---- the Keep --------------------------------------------------------------------------------------------------------

group("Kingdom")

ROCK = "#b7a58e"


def crag(R, z0, z1, c=ROCK, n=16, inset=0.3, p=4.0, seed=1, vary=0.1, loc=(0, 0)):
    """A tier of rock with a rounded-square outline, `R` to its sides at the foot, narrower by `inset` on top."""
    q = random.Random(seed)
    bm = bmesh.new()
    low, top = [], []
    for i in range(n):
        a = 2 * math.pi * (i + q.uniform(-0.25, 0.25)) / n
        k = (abs(math.cos(a)) ** p + abs(math.sin(a)) ** p) ** (-1 / p)
        r0, r1 = R * k * q.uniform(0.9, 1.0), (R - inset) * k * q.uniform(0.9, 1.0)
        low.append(bm.verts.new((loc[0] + r0 * math.cos(a), loc[1] + r0 * math.sin(a), z0)))
        top.append(bm.verts.new((loc[0] + r1 * math.cos(a), loc[1] + r1 * math.sin(a), z1 + q.uniform(-0.04, 0.04))))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[i], low[j], top[j], top[i]))
    mid = bm.verts.new((loc[0], loc[1], z1 + 0.03))
    for i in range(n):
        bm.faces.new((top[i], top[(i + 1) % n], mid))
    kit._add(bm, c, "Trim", vary)


def curtain(p, q, top, t=0.3, c=0.9, step=0.76, low=0.0):
    """A castle wall from p to q (x, y) with merlons on the side away from the middle of the castle."""
    (x0, y0), (x1, y1) = p, q
    ln = math.hypot(x1 - x0, y1 - y0)
    ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    out = 1 if (-(y1 - y0) * mx + (x1 - x0) * my) > 0 else -1  # which local side looks away from (0, 0)
    r = rnd()
    with at((mx, my, 0), rz=ang):
        h1 = low + (top - low) * 0.5
        prof = [(-t / 2 - 0.03, low), (t / 2 + 0.03, low), (t / 2, h1), (t / 2, top), (-t / 2, top), (-t / 2, h1)]
        cuts = max(1, round(ln / 1.8))
        xs = [-ln / 2] + [-ln / 2 + ln * (i + 1 + r.uniform(-0.2, 0.2)) / (cuts + 1) for i in range(cuts)] + [ln / 2]
        sweep(prof, [(x, 0, 1) for x in xs], c, "Wall", vary=0.07)
        k = max(1, round(ln / step))
        for i in range(k):
            box((ln / k * 0.5, 0.1, 0.2), (-ln / 2 + ln * (i + 0.5) / k, out * (t / 2 - 0.03), top + 0.1), 0.97, "Wall")


def castle_tower(x, y, r, h, roof, n=8, flagged=None, rings=3, slits=(0,), shade=0.92, courses=3, flare=0.12, fh=0.6):
    """A white tower under a blue spire. `slits`: turns (degrees) of the windows near the top."""
    top, rt = tower(r, h, (x, y, 0), n=n, c=shade, piece="Wall", taper=0.86, rings=rings, vary=0.07, corbel=0.07, foot=None)
    cone(rt - 0.02, roof, (x, y, top), n=n, flare=flare, courses=courses)
    for rz in slits:
        with at((x, y, top - 0.62), rz=rz):
            with at((0, -(r * 0.87 + 0.005), 0)):
                slit(0.1, 0.3, c="StoneDark")
    if flagged:
        flag((x, y, top + roof + 0.02), fh, fh * 0.66, c=flagged, plain=True)
    return top + roof


def bartizan(x, y, z, r=0.27, h=1.25, roof=0.8, shade=0.95):
    """A little round tower hanging on a corner, its floor at z."""
    lathe([(0.04, -0.42), (r, 0.0), (r, h - 0.16), (r + 0.05, h - 0.08), (r + 0.05, h)], 6, (x, y, z), shade, "Wall", turn=30, vary=0.06)
    cone(r + 0.03, roof, (x, y, z + h), n=6, flare=0.08, courses=1, knob=None)


def bush(loc, r=0.22, c="Leaf"):
    blob(r, loc, c, s=(1.2, 1.1, 0.85), detail=0, bumps=0.25, vary=0.12)


def tower_house(level):
    """Levels 1 and 2: a stone tower house on a knoll, with a timbered storey under a steep roof."""
    two = level >= 2
    cx, cy = (-0.3, 0.5) if two else (0.0, 0.3)
    crag(2.9 if two else 2.3, 0, 0.3, n=14, inset=0.35, seed=level, loc=(0.2 if two else 0, 0))
    crag(2.55 if two else 1.95, 0.3, 0.42, "Grass", n=14, inset=0.12, seed=level, vary=0.05, loc=(0.2 if two else 0, 0))
    h = 3.3 if two else 3.0
    top, w, d = keep_block(2.6, 2.4, h, (cx, cy, 0), 0.93, "Wall", taper=0.86, rings=5, vary=0.09, corbel=0.1)
    # the timbered storey juts out over the stone
    box((w + 0.16, d + 0.16, 0.1), (cx, cy, top + 0.05), "Beam")
    t2 = walls(w + 0.1, d + 0.1, 0.8, (cx, cy, top + 0.1), c="Plaster", piece="Trim")
    gable(w + 0.1, d + 0.1, 1.5, (cx, cy, t2), ridge="x", over=0.2, wall="Plaster", wallpiece="Trim", courses=5, sag=0.06, ends=0.16)
    fy = cy - (d + 0.1) / 2
    with at((cx, fy, top + 0.1)):
        frame(w + 0.1, 0.8, brace="v", posts=3)
    for x in (-0.65, 0, 0.65):
        with at((cx + x, fy, top + 0.52)):
            window(0.26, 0.32, sill=False)
    for sx, rz in ((1, 90), (-1, 270)):
        with at((cx + sx * (w + 0.1) / 2, cy, top + 0.1), rz=rz):
            frame(d + 0.1, 0.8, brace="x", posts=1)
        with at((cx + sx * (w + 0.1) / 2, cy, t2 + 0.5), rz=rz):
            window(0.24, 0.3, sill=False)
    chimney(1.5, (cx - 0.7, cy + 0.5, t2 + 0.5), w=0.28, c="Stone")
    # the way in: a stair to a door above the ground
    fy = cy - 1.2
    with at((cx, fy - 0.02, 0.9)):
        door(0.5, 0.8, arch=True, c="BeamDark", framec="StoneDark", step=None)
    for i in range(5):
        box((0.7, 0.22, 0.12), (cx, fy - 0.12 - i * 0.2, 0.84 - i * 0.11), "StoneLight", vary=0.06)
    for x, z in ((-0.7, 1.9), (0.7, 1.9), (0, 2.3)):
        with at((cx + x * 0.95, cy - 1.2 * (1 - 0.14 * z / h) - 0.01, z)):
            pane(0.22, 0.36, c="StoneDark")
    for sx, rz in ((1, 90), (-1, 270)):
        with at((cx, cy, 1.8), rz=rz):
            with at((0, -1.3 * (1 - 0.14 * 1.8 / h) + 0.02, 0)):
                slit(0.12, 0.36)
    with at((cx - 0.75, fy - 0.03, 1.5)):
        banner(0.3, 0.7, c=GOLD, c2=RED)
    flag((cx + 1.2, cy, t2 + 1.52), 0.7, 0.5, c=GOLD, c2=RED)
    lathe([(0.0, 0), (0.07, 0.07), (0.0, 0.22)], 4, (cx - 1.42, cy, t2 + 1.5), "Gold")
    if two:
        # a round tower with a hat, a hall against the house, a yard behind a low wall
        tx, ty = 1.75, -0.45
        tt, rt = tower(0.68, 3.75, (tx, ty, 0), c=0.93, piece="Wall", taper=0.85, rings=5, vary=0.09, corbel=0.08, foot=None)
        merlons(rt, (tx, ty, tt), n=8, h=0.17, c=0.98, piece="Wall", turn=22.5)
        cone(rt - 0.12, 1.5, (tx, ty, tt + 0.08), flare=0.1, courses=4)
        flag((tx, ty, tt + 1.6), 0.7, 0.46, c=GOLD, c2=RED)
        for rz, z in ((0, 2.9), (60, 2.0), (-60, 2.0)):
            with at((tx, ty, z), rz=rz):
                with at((0, -0.61, 0)):
                    slit(0.11, 0.32)
        if level == 3:
            # a second tower behind the house, taller than all, and banners at the gate
            bx, by = -1.55, 1.55
            bt, br = tower(0.62, 5.0, (bx, by, 0), c=0.93, piece="Wall", taper=0.86, rings=6, vary=0.09, corbel=0.08, foot=None)
            merlons(br, (bx, by, bt), n=8, h=0.17, c=0.98, piece="Wall", turn=22.5)
            cone(br - 0.12, 1.7, (bx, by, bt + 0.08), flare=0.1, courses=4)
            flag((bx, by, bt + 1.8), 0.7, 0.5)
            for z in (3.4, 4.4):
                with at((bx, by, z)):
                    with at((0, -0.56, 0)):
                        slit(0.11, 0.32)
        hx, hy = -1.95, -0.6
        ht, hw, hd = keep_block(1.3, 1.9, 1.75, (hx, hy, 0), 0.93, "Wall", taper=0.95, rings=3, vary=0.09, corbel=0.05)
        gable(hw, hd, 0.9, (hx, hy, ht), ridge="y", over=0.14, wall="Plaster", wallpiece="Trim", courses=4, sag=0.04)
        with at((hx, hy - 0.93, 1.25)):
            pane(0.3, 0.46, c="StoneDark")
        with at((hx - 0.63, hy, 1.2), rz=270):
            for x in (-0.45, 0.45):
                with at((x, 0, 0)):
                    slit(0.14, 0.34)
        for a, b in (((-2.5, -1.75), (-0.75, -2.3)), ((0.75, -2.3), (1.9, -1.55))):
            curtain(a, b, 1.0, t=0.22, c=0.9, step=0.5)
        for x in (-0.75, 0.75):
            box((0.3, 0.3, 1.25), (x, -2.3, 0.62), 0.95, "Wall", taper=0.85)
            lathe([(0.22, 0), (0.0, 0.2)], 4, (x, -2.3, 1.25), "StoneDark", turn=45)
        bush((2.3, 1.5, 0.45), 0.3)
        bush((-2.2, 1.6, 0.48), 0.26, "LeafDark")
    bush((cx + 1.5, cy + 1.1, 0.42), 0.26)
    bush((cx - 1.55, cy - 0.3 + (1.6 if two else 0), 0.42), 0.22, "LeafDark")
    for x, y, r in ((cx + 0.9, cy - 1.25, 0.14), (cx - 1.32, cy + 0.6, 0.13), (cx + 1.3, cy + 0.9, 0.12)):
        moss((x, y, 0.44), r)
    blob(0.3, (2.0 if not two else 2.7, -1.6 if not two else 0.6, 0.1), ROCK, s=(1.2, 1, 0.8), detail=0, vary=0.1)
    blob(0.24, (-1.9 if not two else -2.9, 1.2 if not two else 0.4, 0.1), ROCK, s=(1.2, 1, 0.8), detail=0, vary=0.1)
    mark("Door", (cx, fy - 1.1, 0.3))


def castle(level):
    """Levels 4 to 6: the white castle on its crag, under blue spires."""
    big = level == 6
    rich = level >= 5
    B = 0.5
    crag(3.42, 0, 0.36, n=18, inset=0.3, seed=level)
    crag(3.06, 0.36, B, "Grass", n=18, inset=0.1, seed=level, vary=0.05)
    X, YF, YB = 2.4, -2.35, 2.35
    wt = B + (1.55 if big else 1.35)  # the top of the curtain wall
    # the four corner towers
    hf, hb = (3.3, 4.5) if big else (2.95, 3.9)
    castle_tower(X, YF, 0.52, hf, 1.5 if big else 1.25, flagged=RED, slits=(0, 90), courses=2)
    castle_tower(-X, YF, 0.52, hf, 1.5 if big else 1.25, flagged=RED if rich else None, slits=(0,), courses=2)
    castle_tower(X, YB, 0.6, hb, 1.9 if big else 1.6, flagged=RED, slits=(0, 90))
    castle_tower(-X, YB, 0.58, hb - 0.55, 1.75 if big else 1.5, flagged=RED if rich else None, slits=(0,))
    curtain((-X, YB), (X, YB), wt)
    curtain((X, YB), (X, YF), wt)
    curtain((-X, YF), (-X, YB), wt)
    gx = 0.78
    curtain((-X, YF), (-gx, YF), wt)
    curtain((gx, YF), (X, YF), wt)
    # the gate
    gh = B + (2.55 if big else 2.15)
    for s in (-1, 1):
        castle_tower(s * gx, YF - 0.08, 0.4, gh, 1.15 if big else 0.95, n=6, slits=(), courses=2, flare=0.1)
    with at((0, YF - 0.05, 0)):
        arch(0.84, B + 0.55, 0.42, 2 * gx - 0.3, wt + 0.3, 0.5, 0.92, "Wall")
        box((0.84, 0.3, 0.02), (0, 0.05, B + 0.56), "Dark")
        for x in (-0.25, 0.0, 0.25):
            box((0.045, 0.045, 0.5), (x, -0.12, B + 0.74), "IronDark")
        box((0.84, 0.045, 0.045), (0, -0.12, B + 0.62), "IronDark")
        crenels(2 * gx - 0.3, 0.5, (0, 0, wt + 0.3), sides=(0,), step=0.3, c=0.97, piece="Wall")
        with at((0, -0.27, wt + 0.12)):
            shield(RED, "Gold", 0.17)
    for s in (-1, 1):
        with at((s * gx, YF - 0.08 - 0.36, B + 1.75)):
            banner(0.26, 0.8)
    # the road up to the gate
    box((0.8, 1.0, 0.1), (0, YF - 0.62, B - 0.24), "Path", rx=27)
    # the old tower in the middle, grown tall
    cy = 0.75
    ch = B + (3.1 if big else 2.8)
    top, w, d = keep_block(2.5, 2.3, ch, (0, cy, 0), 0.93, "Wall", taper=0.88, rings=5, vary=0.07, corbel=0.09)
    crenels(w, d, (0, cy, top), step=0.34, c=0.98, piece="Wall")
    fy = cy - 1.15
    for z, xs in ((B + 1.15, (-0.6, 0.6)), (B + 1.95, (-0.7, 0, 0.7))) + (((B + 2.62, (-0.35, 0.35)),) if big else ()):
        for x in xs:
            with at((x * 0.95, cy - 1.15 * (1 - 0.12 * z / ch) - 0.012, z)):
                pane(0.22, 0.38, c="StoneDark")
    with at((0, fy + 0.02, B)):
        door(0.5, 0.74, c="RoofBlueDark", framec="StoneDark", step=None, knob=False)
    for sx, rz in ((1, 90), (-1, 270)):
        with at((0, cy, B + 2.2), rz=rz):
            for x in (0.0,):
                with at((x, -1.25 * (1 - 0.12 * (B + 2.2) / ch) - 0.012, 0)):
                    slit(0.13, 0.36, c="StoneDark")
    # the round tower on top of it
    dh = 1.3 if big else 1.2
    dt, rt = tower(0.84, dh, (0, cy, top), c=0.95, piece="Wall", taper=0.9, rings=3, vary=0.06, corbel=0.08, foot=None)
    merlons(rt, (0, cy, dt), n=6, h=0.17, c=0.99, piece="Wall", turn=0)
    for i in range(4):
        with at((0, cy, top + dh * 0.5), rz=i * 90):
            with at((0, -0.8, 0)):
                slit(0.12, 0.34, c="StoneDark")
    if big:
        lathe([(rt + 0.01, 0), (rt + 0.01, 0.09)], 8, (0, cy, dt - 0.32), "Gold", turn=22.5)
        # a tower on the tower, and its spire
        ut, ur = tower(0.56, 0.62, (0, cy, dt), c=0.96, piece="Wall", taper=0.94, rings=2, vary=0.06, corbel=0.06, foot=None)
        cone(ur - 0.01, 1.9, (0, cy, ut), flare=0.13, courses=4)
        tip = ut + 1.9
        lathe([(0.0, -0.02), (0.1, 0.1), (0.0, 0.3)], 5, (0, cy, tip), "Gold")
        flag((0, cy, tip + 0.2), 0.62, 0.56)
        for sx in (-1, 1):
            for sy in (-1, 1):
                bartizan(sx * (w / 2 - 0.02), cy + sy * (d / 2 - 0.02), top - 0.75)
    else:
        cone(rt - 0.14, 1.7, (0, cy, dt + 0.06), flare=0.12, courses=4)
        flag((0, cy, dt + 1.81), 0.62, 0.56)
    if rich:
        # a slim tower beside the keep, and a hall with a tall window
        castle_tower(1.42, cy - 0.75, 0.4, B + 3.95, 1.45, flagged=None, slits=(0,), n=6, courses=2)
        hx, hy = -1.5, -0.75
        ht, hw, hd = keep_block(1.15, 1.6, B + 1.95, (hx, hy, 0), 0.94, "Wall", taper=0.96, rings=3, vary=0.07, corbel=0.05)
        gable(hw, hd, 0.85, (hx, hy, ht), ridge="y", over=0.12, wall=0.95, wallpiece="Wall", courses=3, sag=0.03, ends=0.08)
        with at((hx, hy - 0.79, B + 1.3)):
            pane(0.32, 0.6, c="StoneDark")
        lathe([(0.0, 0), (0.06, 0.06), (0.0, 0.2)], 4, (hx, hy - 0.86, ht + 0.86), "Gold")
    else:
        bush((-1.6, -1.2, B + 0.15), 0.34)
    # green things and stones
    bush((1.7, -1.5, B + 0.12), 0.3, "LeafDark")
    for x, y, r in ((-1.2, YF - 0.3, 0.16), (1.5, YF - 0.28, 0.14), (X + 0.3, 0.4, 0.15))[: 2 if big else 3]:
        moss((x, y, B * 0.75), r)
    for x, y, r in ((-3.0, -2.95, 0.34), (3.05, 2.9, 0.3), (1.1, -3.2, 0.2)):
        blob(r, (x, y, r * 0.3), ROCK, s=(1.2, 1, 0.8), detail=0, vary=0.1)
    mark("Door", (0, YF - 1.1, 0))


for lv, tint, roof in ((1, "Stone", "RoofRed"), (2, "StoneLight", "RoofRed"), (3, "StoneLight", "RoofBlue"), (4, "Marble", "RoofBlue"), (5, "Marble", "RoofBlue"), (6, "White", "RoofBlue")):
    with asset("Keep", lv, 1, fit=(7, 7, 7 if lv < 6 else 8), tints={"Wall": tint, "Roof": roof}, lean=0.008):
        (tower_house if lv < 4 else castle)(lv)


# ---- the six wonders ---------------------------------------------------------------------------------------------------


def wonder(kind, tints=None):
    return asset(kind, 1, 1, fit=(5, 5, 6), tints=tints, lean=0.006)


def disc(r, z0, z1, c, n=14, r2=None, vary=0.05, loc=(0, 0), turn=0.0):
    lathe([(r, 0), (r if r2 is None else r2, z1 - z0)], n, (loc[0], loc[1], z0), c, vary=vary, turn=turn)


def ball(r, loc, c, n=6, piece="Trim", s=(1, 1), tall=1.0):
    k = 0.72
    lathe([(0.0, -r * tall), (r * k, -r * k * tall), (r, 0.0), (r * k, r * k * tall), (0.0, r * tall)], n, loc, c, piece, squash=s)


def column(h, loc, r=0.16, c="Marble", n=6):
    lathe([(r * 1.35, 0), (r * 1.35, 0.08), (r, 0.11), (r * 0.82, h - 0.14), (r * 1.3, h - 0.08), (r * 1.3, h)], n, loc, c, vary=0.03)


# A stepped temple under a sun whose rays turn
with wonder("SunTemple"):
    box((4.8, 4.8, 0.28), (0, 0, 0.14), "Sand", vary=0.05, bevel=0.04)
    box((4.2, 4.2, 0.28), (0, 0.05, 0.42), "Path", vary=0.05, bevel=0.04)
    box((3.6, 3.5, 0.28), (0, 0.15, 0.7), "Marble", vary=0.04, bevel=0.03)
    F = 0.84
    for i in range(5):  # the stair
        box((1.3, 0.24, 0.17), (0, -1.62 - i * 0.19, F - 0.09 - i * 0.165), "Marble", vary=0.05)
    for s in (-1, 1):
        box((0.22, 0.9, 0.5), (s * 0.78, -2.0, 0.4), "Sand", rx=0, taper=0.9)
    keep_block(2.3, 2.0, 1.55, (0, 0.45, F), "Plaster", "Trim", taper=0.97, rings=3, vary=0.04, corbel=0)
    for x in (-1.45, -0.55, 0.55, 1.45):
        column(1.55, (x, -1.25, F))
    for y in (-0.35, 0.55, 1.45):
        for s in (-1, 1):
            column(1.55, (s * 1.45, y, F), n=5)
    box((3.4, 3.3, 0.26), (0, 0.1, F + 1.68), "Marble", vary=0.03)
    box((3.5, 3.4, 0.07), (0, 0.1, F + 1.84), "Gold")
    rt = F + 1.88
    gable(3.3, 3.2, 0.66, (0, 0.1, rt), ridge="y", over=0.12, c="RoofOrange", piece="Trim", wall="Marble", wallpiece="Trim", courses=4, sag=0, ends=0.1, vary=0.08)
    with at((0, -1.52, rt + 0.3), rx=90):
        lathe([(0.2, 0), (0.0, 0.05)], 8, (0, 0, 0), "Gold")
    box((0.8, 0.08, 1.15), (0, -0.56, F + 0.57), "#ffe9a8", "Glass")  # the way in glows
    box((1.0, 0.1, 0.12), (0, -0.56, F + 1.2), "Gold")
    # the sun on the roof
    sz = 4.52
    cyl(0.22, 0.6, (0, 0.1, rt + 0.5), RED, n=6, r2=0.14)
    with at((0, 0.1, sz), rx=90):
        lathe([(0.82, -0.1), (0.86, 0.0), (0.82, 0.1)], 14, (0, 0, 0), "Gold")
        lathe([(0.7, 0.1), (0.6, 0.15), (0.0, 0.17)], 14, (0, 0, 0), "Yellow")
        lathe([(0.7, -0.1), (0.0, -0.15)][::-1], 14, (0, 0, 0), "Yellow")
    for s in (-1, 1):
        ball(0.07, (s * 0.26, -0.08, sz + 0.14), "Dark", n=5, tall=1.5)
        ball(0.11, (s * 0.44, -0.06, sz - 0.12), "RoofOrange", n=5, s=(1, 0.5), tall=0.7)
        box((0.26, 0.05, 0.06), (s * 0.11, -0.09, sz - 0.24), "Dark", ry=-s * 24)
    for i in range(12):
        long = i % 2 == 0
        with at((0, 0.1, sz), ry=i * 30):
            lathe([(0.2 if long else 0.15, 0.88), (0.0, 1.4 if long else 1.18)], 4, (0, 0, 0), "RoofOrange" if long else RED, "Rays", squash=(1, 0.4))
    spin("Rays", (0, 1, 0), 0.4, (0, 0.1, sz))
    for s in (-1, 1):
        # a fire in a bowl, and sheaves behind
        lathe([(0.12, 0), (0.09, 0.4), (0.3, 0.62), (0.26, 0.62)], 7, (s * 1.95, -1.9, 0.56), RED)
        blob(0.2, (s * 1.95, -1.9, 1.3), "GlowHot", s=(1, 1, 1.5), detail=0, bumps=0.3)
        lathe([(0.2, 0), (0.12, 0.5), (0.3, 0.95), (0.0, 1.0)], 6, (s * 2.05, 1.85, 0.56), "Straw", vary=0.08, ry=s * 8)
        box((0.3, 0.3, 0.06), (s * 2.05, 1.85, 0.56 + 0.5), "Thatch", rz=20)
        bush((s * 2.15, 0.2, 0.3), 0.2, "LeafLight")
    mark("Door", (0, -2.5, 0))


# Pipes that catch a shower and sing, under a cloud of their own
with wonder("RainOrgan"):
    lathe([(2.42, 0), (2.36, 0.22), (2.2, 0.3)], 14, (0, 0, 0), "Stone", vary=0.07)
    lathe([(2.2, 0.3), (0.0, 0.32)], 14, (0, 0, 0), "StoneLight", vary=0.04)
    # the case
    sweep([(-0.75, 0), (0.75, 0), (0.75, 1.3), (0.55, 1.55), (-0.75, 1.55)], [(-2.0, 0, 1), (2.0, 0, 1)], "Wood", vary=0.08, loc=(0, 0.95, 0.3))
    box((4.2, 1.7, 0.12), (0, 0.95, 1.9), "WoodLight", vary=0.05)
    for s in (-1, 1):
        lathe([(0.16, 0), (0.12, 1.6), (0.2, 1.7), (0.0, 2.1)], 6, (s * 2.05, 0.3, 0.3), "Beam")
        ball(0.1, (s * 2.05, 0.3, 2.45), "Gold", n=5)
    heights = [1.2, 1.75, 2.3, 2.75, 3.1, 2.75, 2.3, 1.75, 1.2]
    for i, h in enumerate(heights):
        x, k = (i - 4) * 0.45, abs(i - 4)
        y, r = 0.95 + k * 0.07, 0.19
        c = "Gold" if i % 2 == 0 else "RoofBlue"
        lathe([(0.07, 0.0), (r, 0.34), (r, h - 0.1), (r * 1.28, h - 0.04), (r * 1.28, h), (r * 0.8, h), (r * 0.8, h - 0.12)], 7, (x, y, 1.96), c, vary=0.04)
        box((0.2, 0.06, 0.07), (x, y - r + 0.01, 1.96 + 0.52), "Dark")
    for i in range(6):  # a row of small pipes in front
        x = (i - 2.5) * 0.3
        h = 0.5 + 0.16 * abs(i - 2.5)
        lathe([(0.05, 0), (0.1, 0.14), (0.1, h), (0.07, h)], 5, (x, 0.42, 1.96), "Copper")
    # the keys, and a stool
    box((2.7, 0.6, 0.12), (0, -0.05, 1.2), "WoodLight", rx=-8)
    box((2.4, 0.4, 0.06), (0, -0.1, 1.3), "White", rx=-8)
    for i in range(7):
        box((0.12, 0.22, 0.06), ((i - 3) * 0.32 + 0.05, 0.0, 1.345), "Dark", rx=-8)
    for s in (-1, 1):
        box((0.14, 0.5, 0.9), (s * 1.25, 0.0, 0.75), "Wood")
    lathe([(0.2, 0), (0.1, 0.1), (0.1, 0.42), (0.3, 0.5), (0.3, 0.6), (0.0, 0.64)], 7, (0.15, -1.1, 0.3), RED)
    # the last note runs into a basin
    lathe([(0.6, 0), (0.7, 0.34), (0.6, 0.34), (0.56, 0.2)], 9, (-1.5, -1.25, 0.3), "StoneDark", vary=0.07)
    disc(0.6, 0.52, 0.56, "Water", n=9, loc=(-1.5, -1.25), vary=0)
    sweep([(-0.1, 0), (0.1, 0), (0.1, 0.05), (-0.1, 0.05)], [(0.3, 1.25, 1), (-0.5, 0.95, 1), (-1.1, 0.3, 1)], "Water", axis="y", loc=(-1.72, 0, 0.3))
    moss((1.55, -1.15, 0.36), 0.3)
    with at((1.55, -1.2, 0.56)):  # a snail listens
        lathe([(0.0, -0.08), (0.16, -0.04), (0.16, 0.04), (0.0, 0.08)], 7, (0, 0.03, 0.14), "Coral", rx=90)
        blob(0.09, (0.16, 0, 0.05), "Sand", s=(1.6, 0.8, 0.7), detail=0, bumps=0.1)
    moss((-2.0, 0.9, 0.1), 0.2)
    moss((2.1, 1.3, 0.1), 0.18)
    # the cloud
    cz = 5.38
    for x, y, z, r, c in ((0, 0.6, cz, 0.75, "White"), (0.85, 0.55, cz - 0.08, 0.58, "Foam"), (-0.9, 0.65, cz - 0.05, 0.62, "White"), (-0.3, 0.3, cz + 0.22, 0.5, "White"), (1.45, 0.7, cz - 0.16, 0.36, "Foam"), (-1.5, 0.6, cz - 0.15, 0.4, "Foam")):
        blob(r, (x, y, z), c, "Cloud", s=(1.15, 1, 0.72), detail=1, bumps=0.12, vary=0.03)
    for i, x in enumerate((-1.2, -0.65, -0.1, 0.5, 1.05)):
        lathe([(0.0, -0.1), (0.06, -0.03), (0.0, 0.16)], 4, (x, 0.6 + (i % 2) * 0.2, cz - 0.75 - (i % 3) * 0.14), "Water", "Cloud")
    sway("Cloud", (0, 1, 0), 4, (0, 0.6, cz))
    mark("Door", (0.15, -1.6, 0.3))


# Onion towers behind a scallop shell as big as a house, a pearl inside
def onion(r, loc, c, n=8):
    prof = [(r * 0.95, 0), (r * 1.38, r * 0.45), (r * 1.3, r * 0.95), (r * 0.75, r * 1.5), (r * 0.25, r * 1.95), (0.0, r * 2.7)]
    lathe(prof, n, loc, c, vary=0.07, turn=180 / n)
    blob(0.11, (loc[0], loc[1], loc[2] + r * 2.75), "White", detail=0, bumps=0)


def coral(loc, c, h=1.0, rz=0, s=1):
    with at(loc, rz=rz):
        rod((0, 0, 0), (0.05 * s, 0, h * 0.55), 0.07, c, n=5)
        for dx, z0, z1 in ((0.34, 0.3, 0.95), (-0.3, 0.42, 1.0), (0.05, 0.5, 1.2)):
            rod((0.04 * s, 0, h * z0), (dx * s * h, 0, h * z1), 0.055, c, n=5)
            ball(0.085, (dx * s * h, 0, h * z1 + 0.03), c, n=5)


with wonder("CoralPalace"):
    lathe([(2.45, 0), (2.3, 0.2), (0.0, 0.22)], 14, (0, 0, 0), "Sand", vary=0.05)
    lathe([(2.05, 0.21), (2.05, 0.27), (0.0, 0.27)], 14, (0, 0, 0), "Water", vary=0.03)
    lathe([(1.75, 0.2), (1.6, 0.4), (0.0, 0.42)], 12, (0, 0.55, 0), "Sand", vary=0.05)
    z, py = 0.4, 0.7
    lathe([(1.4, 0), (1.3, 0.9), (1.25, 1.8), (1.35, 1.9), (1.35, 2.1), (0.0, 2.3)], 12, (0, py, z), "PlasterRose", vary=0.05, turn=15)
    lathe([(1.38, 0), (1.38, 0.1)], 12, (0, py, z + 1.9), "Gold", turn=15)
    for x, y, r, h, c in ((0, py + 0.15, 0.52, 4.1, "RoofTeal"), (-1.6, py + 0.1, 0.42, 3.0, "Coral"), (1.62, py, 0.4, 2.45, "Coral"), (0.75, py + 1.25, 0.3, 3.3, "RoofTeal")):
        top, rt = tower(r, h, (x, y, 0.3), c="Marble", taper=0.82, rings=3, vary=0.04, corbel=0.06, foot=None)
        lathe([(rt + 0.02, 0), (rt + 0.02, 0.08)], 8, (x, y, top - 0.02), "Gold", turn=22.5)
        onion(rt * 0.98, (x, y, top + 0.06), c)
        with at((x, y - r * 0.87, top - 0.6)):
            slit(0.13, 0.36, c="Pink")
    # the shell fans out over the door
    with at((0, py - 1.5, z + 0.05), rx=12):
        for i, turn in enumerate((-63, -42, -21, 0, 21, 42, 63)):
            with at(ry=turn):
                top = 1.9 - abs(turn) * 0.004
                lathe([(0.0, 0.1), (0.24, 0.9), (0.36, top - 0.35), (0.3, top - 0.08), (0.0, top)], 5, (0, 0.02 * (i % 2), 0), "White" if i % 2 == 0 else "Coral", squash=(1, 0.36), turn=90, vary=0.04)
        blob(0.5, (0, -0.2, 0.05), "Pink", s=(1.6, 0.8, 0.45), detail=1, bumps=0.08)
        blob(0.3, (0, -0.3, 0.42), "Glow", detail=1, bumps=0)
    for s in (-1, 1):
        with at((0, py, z + 1.15), rz=s * 62):
            with at((0, -1.3, 0)):
                slit(0.16, 0.4, c="Pink")
    coral((-1.95, -0.95, 0.2), "RoofOrange", 1.05, rz=20)
    coral((1.9, -1.05, 0.2), "Purple", 0.9, rz=-25, s=-1)
    coral((-2.0, 1.2, 0.2), "Pink", 0.7, rz=70)
    with at((1.05, -1.75, 0.26)):  # a crab
        blob(0.13, (0, 0, 0.06), RED, s=(1.4, 1, 0.6), detail=0, bumps=0.1)
        for s in (-1, 1):
            ball(0.06, (s * 0.2, -0.1, 0.1), RED, n=4)
    with at((-0.9, -1.95, 0.25)):  # a starfish
        for i in range(5):
            with at(rz=i * 72):
                lathe([(0.07, 0), (0.0, 0.24)], 4, (0, 0, 0.03), "RoofOrange", rx=-90, squash=(1, 0.5))
    blob(0.22, (2.0, 0.9, 0.3), "Stone", s=(1.2, 1, 0.8), detail=0)
    mark("Door", (0, -1.9, 0.25))


# An observatory that wears the night sky; planets circle the star on its top
with wonder("StarDome"):
    lathe([(2.4, 0), (2.34, 0.26), (0.0, 0.3)], 14, (0, 0, 0), "StoneDark", vary=0.07)
    cx, cy, wz = 0.0, 0.15, 0.28
    lathe([(1.98, 0), (1.9, 0.5), (1.86, 1.0), (1.84, 1.5), (1.84, 2.0)], 12, (cx, cy, wz), "Marble", vary=0.06, turn=15)
    lathe([(1.97, 0), (1.97, 0.16), (1.84, 0.2)], 12, (cx, cy, wz + 1.95), "Gold", turn=15)
    dz = wz + 2.12
    dome(1.82, 1.85, (cx, cy, dz), n=12, rings=5, c="RoofBlueDark", piece="Trim", vary=0.06)
    # the slot and the telescope looking out of it
    with at((cx, cy, dz), rx=42):
        box((0.9, 0.5, 1.5), (0, 0, 1.25), "Dark", taper=0.8)
        lathe([(0.28, 1.2), (0.32, 2.5), (0.42, 2.5), (0.42, 3.0), (0.34, 3.0), (0.3, 2.85)], 8, (0, 0, 0), "Gold")
        lathe([(0.43, 0), (0.43, 0.2)], 8, (0, 0, 2.56), RED)
        lathe([(0.35, 0), (0.35, 0.12)], 8, (0, 0, 1.95), "Copper")
        lathe([(0.34, 0), (0.0, 0.04)], 8, (0, 0, 2.93), "Crystal")
    # stars on the dome, joined up like in a chart of the sky
    for turn, lift in ((62, 18), (40, 42), (84, 48), (-55, 22), (-38, 50), (-80, 40), (130, 30), (-130, 34), (175, 45), (10, 20)):
        x = 1.86 * math.cos(math.radians(lift)) * math.sin(math.radians(turn))
        y = -1.86 * math.cos(math.radians(lift)) * math.cos(math.radians(turn))
        ball(0.1, (cx + x, cy + y, dz + 1.88 * math.sin(math.radians(lift))), "Yellow", n=4, tall=1.0)
    # the star on its mast, and the planets round it
    sz = 5.45
    lathe([(0.07, 0), (0.035, 1.5)], 5, (cx, cy, dz + 1.8), "Gold")
    for rx_, ry_ in ((0, 0), (90, 0), (0, 90)):
        lathe([(0.0, -0.34), (0.11, 0.0), (0.0, 0.34)], 4, (cx, cy, sz), "Glow", rx=rx_, ry=ry_)
    with at((cx, cy, sz)):
        for i in range(14):
            a0, a1 = 2 * math.pi * i / 14, 2 * math.pi * (i + 1) / 14
            rod((1.69 * math.cos(a0), 1.69 * math.sin(a0), 0), (1.69 * math.cos(a1), 1.69 * math.sin(a1), 0), 0.03, "Copper", "Orbit", n=3)
        rod((-1.69, 0, 0), (1.69, 0, 0), 0.025, "Copper", "Orbit", n=3)
        rod((0, -1.1, -0.1), (0, 0, 0), 0.025, "Copper", "Orbit", n=3)
        blob(0.27, (1.69, 0, 0), "Coral", "Orbit", detail=1, bumps=0.04)
        lathe([(0.36, -0.015), (0.48, -0.015), (0.48, 0.015), (0.36, 0.015)], 9, (1.69, 0, 0), "Yellow", "Orbit", ry=20)
        blob(0.2, (-1.69, 0, 0), "Crystal", "Orbit", detail=1, bumps=0.04)
        blob(0.16, (0, -1.1, -0.1), "LeafLight", "Orbit", detail=0, bumps=0.04)
        spin("Orbit", (0, 0, 1), 0.6, (0, 0, 0))
    with at((cx, cy - 1.97, wz)):
        door(0.6, 1.0, arch=True, c="RoofBlueDark", framec="Gold", step="StoneLight")
    for turn in (40, -40, 90, -90, 140, -140):
        with at((cx, cy, wz + 1.25), rz=turn):
            with at((0, -1.86, 0), rx=90):
                lathe([(0.3, -0.04), (0.3, 0.05)], 8, (0, 0, 0), "Gold")
                lathe([(0.22, 0.03), (0.22, 0.07)], 8, (0, 0, 0), "#ffe9a8", "Glass")
    with at((1.75, -1.55, 0.28), rz=-36):
        box((0.8, 0.24, 0.08), (0, 0, 0.28), "Wood")
        for x in (-0.3, 0.3):
            box((0.08, 0.2, 0.26), (x, 0, 0.13), "Beam")
    bush((-1.9, -1.35, 0.4), 0.26, "LeafDark")
    moss((2.1, 1.0, 0.3), 0.2)
    mark("Door", (0, -2.3, 0.28))


# A timber tower on four legs that lets out a flock of kites
def kite(i, loc, size, turn, c, c2, mast):
    name = f"Kite{i}"
    x, y, z = loc
    with at(loc, rz=turn, rx=-10):
        s = size
        with at(rx=90):
            plate([(0, -s * 0.8), (s * 0.5, 0), (0, s * 0.55)], -0.012, 0.012, c, name)
            plate([(0, -s * 0.8), (0, s * 0.55), (-s * 0.5, 0)], -0.012, 0.012, c2, name)
        box((s, 0.03, 0.03), (0, -0.02, 0), "BeamDark", name)
        box((0.03, 0.03, s * 1.35), (0, -0.02, -s * 0.125), "BeamDark", name)
        for k in range(3):  # the tail
            box((0.16, 0.02, 0.07), (0.05 * (k % 2 * 2 - 1), 0, -s * 0.8 - 0.14 - k * 0.2), c2 if k % 2 else c, name, ry=30 * (k % 2 * 2 - 1))
        rod((0, 0, -s * 0.8), (0, 0, -s * 0.8 - 0.62), 0.008, "White", name, n=3)
    rod(mast, loc, 0.008, "White", name, n=3)
    ax = Vector((1, 0.3, 0)).normalized()
    sway(name, tuple(ax), 3 + i, mast)


with wonder("KiteTower", {"Roof": "RoofGreen"}):
    lathe([(2.4, 0), (2.3, 0.2), (0.0, 0.26)], 14, (0, 0, 0), "GrassLight", vary=0.05)
    cy = 0.2
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod((sx * 1.3, cy + sy * 1.25, 0.1), (sx * 0.9, cy + sy * 0.85, 2.55), 0.09, "Beam", n=5)
            blob(0.16, (sx * 1.3, cy + sy * 1.25, 0.2), "Stone", detail=0, s=(1.2, 1.2, 0.8))
    for rz in (0, 90, 180, 270):
        with at((0, cy, 0), rz=rz):
            rod((-1.2, -1.17, 0.5), (0.98, -0.95, 1.9), 0.045, "Wood", n=4)
            rod((1.2, -1.17, 0.5), (-0.98, -0.95, 1.9), 0.045, "Wood", n=4)
            box((2.1, 0.09, 0.09), (0, -1.02, 1.5), "BeamDark")
    box((2.8, 2.7, 0.14), (0, cy, 2.6), "WoodLight", vary=0.07)
    for rz in (0, 90, 180, 270):
        with at((0, cy, 2.67), rz=rz):
            box((2.8, 0.06, 0.07), (0, -1.33, 0.42), "Wood")
            for x in (-1.35, -0.68, 0.0, 0.68, 1.35):
                box((0.06, 0.06, 0.42), (x, -1.33, 0.21), "Beam")
    with at((0.5, cy - 1.52, 0.15), rx=-9):  # the ladder
        for x in (-0.17, 0.17):
            box((0.05, 0.05, 2.65), (x, 0, 1.3), "WoodLight")
        for i in range(7):
            box((0.34, 0.04, 0.04), (0, 0, 0.25 + i * 0.36), "Wood")
    ct = walls(1.7, 1.5, 1.05, (0, cy + 0.2, 2.67), c="Plaster", piece="Trim")
    gable(1.7, 1.5, 1.0, (0, cy + 0.2, ct), ridge="y", over=0.16, wall="Plaster", wallpiece="Trim", courses=4, sag=0.04)
    with at((0, cy + 0.2 - 0.75, 2.67)):
        frame(1.7, 1.05, brace="v", posts=1)
        with at((-0.42, 0, 0)):
            door(0.3, 0.6, step=None)
        with at((0.42, 0, 0.6)):
            window(0.3, 0.3)
    with at((0, cy + 0.2 - 0.77, ct + 0.4), rx=90):
        lathe([(0.2, -0.03), (0.2, 0.04)], 8, (0, 0, 0), "Beam")
        lathe([(0.14, 0.02), (0.14, 0.06)], 8, (0, 0, 0), "#ffe9a8", "Glass")
    for sx, rz in ((1, 90), (-1, 270)):
        with at((sx * 0.85, cy + 0.2, 2.67), rz=rz):
            frame(1.5, 1.05, brace="x", posts=0)
    mast = (0, cy + 0.2, 5.75)
    lathe([(0.06, 0), (0.035, 1.3)], 5, (0, cy + 0.2, ct + 0.9), "WoodLight")
    ball(0.08, mast, "Gold", n=5)
    kite(1, (-1.65, -0.7, 5.15), 0.9, -24, RED, "Yellow", mast)
    kite(2, (1.6, -0.8, 5.25), 0.8, 24, "Yellow", RED, mast)
    kite(3, (-1.95, -1.3, 3.95), 0.66, -30, "Blue", "White", mast)
    kite(4, (2.0, 0.7, 4.3), 0.7, 40, "Purple", "Yellow", mast)
    box((0.55, 0.45, 0.42), (-1.65, -1.55, 0.44), RED, rz=20, vary=0.05)
    box((0.6, 0.5, 0.06), (-1.65, -1.55, 0.66), "Yellow", rz=20)
    with at((1.65, -1.6, 0.45), ry=90):
        lathe([(0.24, -0.14), (0.24, -0.1), (0.12, -0.1), (0.12, 0.1), (0.24, 0.1), (0.24, 0.14)], 8, (0, 0, 0), "Yellow")
    moss((1.7, 1.5, 0.25), 0.24)
    bush((-1.85, 1.4, 0.4), 0.3)
    mark("Door", (0.5, -1.8, 0.2))


# A blossom tree that caught the moon, and somebody asleep below
def glow_cap(loc, r=0.2):
    x, y, z = loc
    lathe([(r * 0.3, 0), (r * 0.22, r * 1.3)], 5, loc, "MushroomStem")
    lathe([(r, 0), (r * 0.8, r * 0.45), (0.0, r * 0.75)], 7, (x, y, z + r * 1.3), "GlowTeal")


with wonder("DreamGarden"):
    lathe([(2.42, 0), (2.3, 0.22), (0.0, 0.28)], 14, (0, 0, 0), "Moss", vary=0.06)
    # the tree
    lathe([(0.62, 0), (0.42, 0.35), (0.34, 1.0), (0.3, 1.7)], 7, (0.85, 0.6, 0.2), "Bark", vary=0.08, ry=6)
    for a, b, r in (((1.0, 0.6, 1.8), (0.55, 0.45, 3.5), 0.24), ((0.95, 0.6, 1.7), (-0.95, 0.2, 3.2), 0.17), ((0.9, 0.5, 2.4), (1.55, -0.7, 3.4), 0.13), ((0.6, 0.45, 3.4), (0.9, 0.3, 4.5), 0.15), ((-0.3, 0.3, 2.75), (-1.25, -0.25, 5.72), 0.07)):
        rod(a, b, r, "Bark", n=5)
    for s in (0, 1, 2):
        rod((0.85, 0.6, 0.6), (0.85 + 0.85 * math.cos(s * 2.1 + 0.5), 0.6 + 0.85 * math.sin(s * 2.1 + 0.5), 0.2), 0.14, "Bark", n=4)
    blob(1.5, (0.5, 0.4, 3.85), "RoofPlum", s=(1.12, 1.0, 0.66), detail=2, bumps=0.2, vary=0.08)
    blob(1.0, (-1.1, 0.1, 3.4), "Pink", s=(1.1, 1.0, 0.7), detail=1, bumps=0.2, vary=0.07)
    blob(1.05, (0.95, 0.3, 4.75), "Purple", s=(1.1, 1.0, 0.72), detail=1, bumps=0.2, vary=0.07)
    blob(0.68, (1.62, -0.85, 3.5), "Pink", s=(1.1, 1.0, 0.75), detail=1, bumps=0.2, vary=0.07)
    blob(0.6, (-0.2, 1.2, 4.3), "Pink", s=(1.1, 1.0, 0.75), detail=1, bumps=0.2, vary=0.07)
    blob(0.7, (-0.35, -0.55, 4.25), "Purple", s=(1.1, 1.0, 0.75), detail=1, bumps=0.2, vary=0.07)
    blob(0.62, (1.75, 0.9, 4.0), "RoofPlum", s=(1.1, 1.0, 0.8), detail=1, bumps=0.2, vary=0.07)
    blob(0.5, (0.5, -0.95, 3.45), "RoofPlum", s=(1.1, 1.0, 0.8), detail=1, bumps=0.2, vary=0.07)
    q = rnd()
    for i in range(14):  # blossom
        a, rr = q.uniform(0, 6.28), q.uniform(0.2, 1.5)
        x, y = 0.45 + rr * math.cos(a) * 1.1, 0.35 + rr * math.sin(a)
        blob(0.11, (x, y, 5.0 - rr * rr * 0.42 + (0.42 if abs(x - 0.95) < 0.7 and abs(y - 0.3) < 0.7 else 0)), "White" if i % 3 else "Pink", detail=0, bumps=0.1, s=(1.2, 1.2, 0.7))
    for i, (x, y) in enumerate(((-1.7, -0.3), (-0.9, -0.75), (0.2, -0.6), (1.9, -1.1), (1.2, -0.75), (-0.35, -0.2))):  # blossom hangs in strings
        zt = 3.05 - (i % 3) * 0.15
        lathe([(0.0, 0), (0.05, -0.3), (0.13, -0.62), (0.1, -0.85), (0.0, -0.95)][::-1], 5, (x, y, zt), "Pink" if i % 2 == 0 else "Purple", vary=0.08)
    # the moon it caught hangs beside the crown
    mx, my, mz, R = -1.45, -0.25, 4.95, 0.62
    pts = [(R * math.cos(t), R * math.sin(t)) for t in [math.radians(a) for a in range(70, 291, 22)]]
    pts += [(R * 0.5 + R * 0.78 * math.cos(t), R * 0.78 * math.sin(t)) for t in [math.radians(a) for a in range(232, 127, -15)]]
    with at((mx, my, mz), ry=-20):
        with at(rx=90):
            plate(pts, -0.09, 0.09, "Glow", "Moon")
    rod((-1.25, -0.25, 5.72), (mx - 0.12, my, mz + R * 0.93), 0.012, "White", "Moon", n=3)
    blob(0.06, (mx + 0.35, my - 0.05, mz - 0.9), "Glow", "Moon", detail=0, bumps=0)
    rod((mx + 0.12, my, mz - R * 0.6), (mx + 0.35, my - 0.05, mz - 0.9), 0.008, "White", "Moon", n=3)
    sway("Moon", (0, 1, 0), 6, (-1.25, -0.25, 5.72))
    # the hammock, and the dreamer in it
    lathe([(0.11, 0), (0.08, 1.55), (0.0, 1.62)], 5, (-2.05, -0.5, 0.2), "Wood", ry=-6)
    hx0, hx1, hy, hz = -1.85, 0.5, -0.45, 1.62
    st = []
    for i in range(7):
        t = i / 6
        k = math.sin(math.pi * t)
        st.append((hx0 + (hx1 - hx0) * t, -0.62 * k, 0.12 + 0.88 * k))
    sweep([(-0.42, 0.2), (0.0, 0.0), (0.42, 0.2), (0.0, 0.07)], st, "Yellow", "Hammock", vary=0.06, loc=(0, hy, hz))
    blob(0.3, (-0.5, hy, hz - 0.36), "Blue", "Hammock", s=(1.8, 1.0, 0.5), detail=1, bumps=0.1)
    ball(0.17, (-1.25, hy, hz - 0.26), "Skin", n=6, piece="Hammock")
    lathe([(0.17, 0), (0.1, 0.12), (0.0, 0.36)], 6, (-1.3, hy, hz - 0.2), RED, "Hammock", ry=-50)
    blob(0.05, (-1.58, hy, hz - 0.0), "White", "Hammock", detail=0, bumps=0)
    sway("Hammock", (1, 0, 0), 7, ((hx0 + hx1) / 2, hy, hz))
    # mushroom lamps, lavender, a mirror of water
    lathe([(0.85, 0), (0.0, 0.03)], 9, (0.95, -1.5, 0.25), "Water", squash=(1, 0.6))
    for x, y, r in ((2.0, -0.6, 0.3), (-0.45, -1.35, 0.2), (1.9, -0.15, 0.16), (-1.2, 1.6, 0.24)):
        glow_cap((x, y, 0.22), r)
    for i, (x, y) in enumerate(((-2.0, 0.7), (-1.6, 1.05), (-1.95, -1.25), (0.1, -1.9), (1.6, 1.5))):
        lathe([(0.1, 0), (0.13, 0.25), (0.0, 0.62)], 5, (x, y, 0.2), "Pink" if i == 1 else "Purple", vary=0.1)
        blob(0.13, (x, y, 0.24), "LeafDark", detail=0, s=(1.2, 1.2, 0.6))
    blob(0.3, (1.9, 0.9, 0.3), "Stone", s=(1.2, 1, 0.7), detail=0)
    for x, y, z in ((0.3, -1.2, 1.5), (1.5, -1.3, 2.2), (-1.0, -1.2, 2.5)):  # fireflies
        blob(0.035, (x, y, z), "Glow", detail=0, bumps=0)
    mark("Door", (0, -2.3, 0.25))
