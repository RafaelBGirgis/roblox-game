"""Homes: the house of a family in its four ages (Settlers, Crafters, Guildfolk, Courtiers), three looks each."""
from kit import *

group("Homes")


def timber_house(variant, side):
    with asset("House", 2, variant, fit=(2, 2, 3), tints={"Wall": "Plaster", "Roof": "RoofRed"}, lean=0.05):
        w, d = 1.5, 1.3
        top = walls(w, d, 0.85, (0, 0.05, 0), foot="StoneDark", footh=0.16)
        # the upper floor juts out over the street
        box((w + 0.16, d + 0.16, 0.07), (0, 0.05, top + 0.035), "Beam")
        top2 = walls(w + 0.12, d + 0.12, 0.62, (0, 0.05, top + 0.07))
        gable(w + 0.12, d + 0.12, 0.85, (0, 0.05, top2), ridge="y", wall=0.97, courses=4, over=0.16)
        fy = 0.05 - d / 2
        with at((0, fy, 0.16)):
            frame(w, top - 0.16, brace=None, posts=0)
        with at((side * 0.38, fy, 0.16)):
            door(0.32, 0.52, arch=True)
        with at((-side * 0.36, fy, 0.56)):
            window(0.28, 0.3, shutters="RoofGreenDark", box_="Wood")
        fy2 = 0.05 - d / 2 - 0.06
        with at((0, fy2, top + 0.07)):
            frame(w + 0.12, 0.62, brace="v", posts=1)
        for x in (-0.4, 0.4):
            with at((x, fy2, top + 0.4)):
                window(0.22, 0.28)
        with at((0, fy2 - 0.0, top2 + 0.32)):
            window(0.2, 0.22, sill=False)
        # sides
        for sx, rz in ((1, 90), (-1, 270)):
            with at((sx * (w / 2 + 0.06), 0.05, top + 0.07), rz=rz):
                frame(d + 0.12, 0.62, brace="x", posts=1)
            with at((sx * w / 2, 0.25, 0.55), rz=rz):
                window(0.24, 0.28)
        chimney(1.0, (-side * 0.45, 0.4, top2 + 0.1), w=0.2)
        blob(0.16, (side * 0.6, fy - 0.2, 0.1), "Leaf", s=(1.2, 1, 0.8), detail=0)
        cyl(0.11, 0.24, (-side * 0.62, fy - 0.16, 0), "Wood", n=7, r2=0.1)


timber_house(1, 1)


def stone_house(variant, side):
    with asset("House", 3, variant, fit=(2, 2, 4), tints={"Wall": "PlasterWarm", "Roof": "RoofBlue"}, lean=0.04):
        w, d = 1.5, 1.4
        top = walls(w, d, 1.0, (0, 0, 0), c="Brick", piece="Trim")
        stones(w + 0.1, 0.12, 0.2, (0, -d / 2, 0), "StoneDark", n=5)
        box((w + 0.12, d + 0.12, 0.08), (0, 0, top + 0.04), "StoneLight", bevel=0.02)
        top2 = walls(w, d, 0.8, (0, 0, top + 0.08))
        box((w + 0.14, d + 0.14, 0.07), (0, 0, top2 + 0.035), "Beam")
        top3 = walls(w + 0.1, d + 0.1, 0.55, (0, 0, top2 + 0.07))
        gable(w + 0.1, d + 0.1, 0.95, (0, 0, top3), ridge="x", wall=0.97, courses=4, over=0.18, sag=0.05)
        fy = -d / 2
        with at((0, fy, 0)):
            door(0.36, 0.6, arch=True, c="RoofBlueDark")
        for x in (-0.5, 0.5):
            with at((x, fy, 0.6)):
                window(0.22, 0.34, c="StoneLight", arch=True, sill=False)
        for x in (-0.45, 0, 0.45):
            with at((x, fy, top + 0.5)):
                window(0.22, 0.36, shutters="RoofBlueDark" if x else None, box_="Wood" if x == 0 else None)
        with at((0, fy - 0.05, top2 + 0.07)):
            frame(w + 0.1, 0.55, brace="v", posts=3)
        # a dormer in the roof
        with at((side * 0.3, fy + 0.12, top3 + 0.2)):
            box((0.36, 0.4, 0.34), (0, 0.1, 0.17), 1.0, "Wall")
            gable(0.36, 0.4, 0.2, (0, 0.1, 0.34), ridge="y", courses=1, over=0.06, sag=0, ends=0.05, wall=0.95)
            with at((0, -0.1, 0.18)):
                window(0.2, 0.2, sill=False)
        chimney(1.2, (-side * 0.5, 0.25, top3 + 0.1), w=0.22)
        chimney(0.9, (side * 0.55, -0.1, top3 + 0.25), w=0.16, smokes=False)
        with at((side * (w / 2 + 0.02), 0, 1.75), rz=90 * side):
            box((0.05, 0.3, 0.04), (0, -0.15, 0.2), "IronDark")
            box((0.34, 0.03, 0.26), (0, -0.2, 0.05), "Gold", piece="Sign")
        sway("Sign", (1, 0, 0), 8, (side * (w / 2 + 0.2), 0, 1.95))


stone_house(1, 1)
timber_house(2, -1)
