"""People: the tiny folk of the kingdom in its four ages, soldiers, carriers and animals, and the five heroes.

Everybody faces -Y, so a figure's right hand is at -X. A person is 0.87 cells to the top of the head (CityPeopleConfig.Height
is 0.04 units and a cell 0.046); hats stand above that. A child is 0.68 of that. Limbs are pieces of their own that sway
round the shoulder or the hip (axis left to right), so the game can make them walk by turning two welds."""
import math

from mathutils import Matrix, Vector

import kit
from kit import *

X = (1, 0, 0)


# Nothing here is tinted by the game, and "Body" is the piece of everything that is not a limb
def box(size, loc=(0, 0, 0), c=None, piece="Body", **k):
    kit.box(size, loc, c, piece, **k)


def lathe(profile, n=8, loc=(0, 0, 0), c=None, piece="Body", **k):
    kit.lathe(profile, n, loc, c, piece, **k)


def blob(r, loc=(0, 0, 0), c="Leaf", piece="Body", **k):
    kit.blob(r, loc, c, piece, **k)


def rod(a, b, r, c=None, piece="Body", n=5):
    kit.rod(a, b, r, c, piece, n)


SKINS = ["#ffdbba", "#eaba8e", "#be845c", "#80563e", "#f8cca0"]
EYE = "#3a2c30"


def ball(r, loc, c, piece="Body", s=(1, 1, 1), n=6, rings=3, **k):
    """A turned ball: cheaper than a blob and with a pole up and down. 2 * n * (rings - 1) triangles."""
    prof = [(0, -r * s[2])] + [(r * math.sin(math.pi * i / rings), -r * s[2] * math.cos(math.pi * i / rings)) for i in range(1, rings)] + [(0, r * s[2])]
    lathe(prof, n, loc, c, piece, squash=(s[0], s[1]), **k)


def dot(r, loc, c=EYE, piece="Body", n=4, deep=0.012, **k):
    """A flat stud looking to -Y: eyes, buttons."""
    lathe([(r, 0), (r * 0.6, deep), (0, deep)], n, loc, c, piece, rx=90, turn=45 if n == 4 else 0, **k)


# ---- people ----------------------------------------------------------------------------------------------------------

group("People")

HIP, SHOULDER, HEAD = 0.17, 0.43, 0.665  # heights of the joints and of the head's middle
HEAD_R = 0.2


def hat_of(hat, c, c2="Gold", r=HEAD_R):
    """Hats sit on a head whose middle is at HEAD; `r` is the head's radius."""
    k = r / HEAD_R
    top = HEAD + r * 0.93
    with at((0, 0, top), s=k):
        if hat == "Straw":
            lathe([(0.3, -0.075), (0.15, -0.045), (0.125, 0.03), (0, 0.06)], 7, (0, 0, 0), c)
            lathe([(0.152, -0.047), (0.142, -0.02)], 7, (0, 0, 0), c2)
        elif hat == "Cap":
            lathe([(0.205, -0.12), (0.19, -0.03), (0.1, 0.035), (0, 0.045)], 6, (0, 0.012, 0), c)
            box((0.22, 0.12, 0.028), (0, -0.2, -0.105), c, rx=-8)
        elif hat == "Beret":
            lathe([(0.15, -0.07), (0.25, -0.03), (0.2, 0.03), (0, 0.055)], 7, (0.02, 0.01, 0), c, ry=10)
            ball(0.03, (0.04, 0.01, 0.065), c2, n=4, rings=2)
        elif hat == "Crown":
            lathe([(0.105, -0.04), (0.12, 0.0), (0.14, 0.075)], 6, (0, 0, 0), c)
            for i in range(5):
                a = math.radians(i * 72 - 90)
                lathe([(0.042, 0), (0, 0.075)], 3, (0.125 * math.cos(a), 0.125 * math.sin(a), 0.06), c, turn=i * 72 - 90)
            dot(0.028, (0, -0.118, 0.03), c2)
        elif hat == "Hennin":  # a lady's pointed hat with a veil
            lathe([(0.16, -0.09), (0.1, 0.1), (0, 0.34)], 6, (0, 0.05, 0), c, rx=-22)
            lathe([(0.165, -0.092), (0.15, -0.045)], 6, (0, 0.05, 0), c2, rx=-22)
            box((0.14, 0.02, 0.3), (0, 0.27, 0.12), "White", rx=-24, taper=0.4)
        elif hat == "Scarf":  # a kerchief tied over the hair
            ball(0.215, (0, 0.065, -0.15), c, s=(1, 1, 0.95), n=6, rings=4)
            box((0.1, 0.05, 0.1), (0, 0.26, -0.27), c, rx=30, taper=0.4)
        elif hat == "Bun":
            ball(0.212, (0, 0.065, -0.15), c, s=(1, 1, 0.95), n=6, rings=4)
            blob(0.085, (0, 0.1, 0.05), c, "Body", bumps=0, detail=0, vary=0)
        elif hat == "Hair":
            ball(0.212, (0, 0.065, -0.15), c, s=(1, 1, 0.95), n=6, rings=4)
        elif hat == "Braids":
            ball(0.212, (0, 0.065, -0.15), c, s=(1, 1, 0.95), n=6, rings=4)
            for sx in (-1, 1):
                box((0.07, 0.07, 0.2), (sx * 0.19, 0.03, -0.36), c, taper=0.6)
                ball(0.035, (sx * 0.19, 0.03, -0.47), c2, n=4, rings=2)
        elif hat == "Hood":
            ball(0.225, (0, 0.06, -0.15), c, s=(1, 1, 1), n=6, rings=3)
            lathe([(0.06, 0), (0, 0.1)], 4, (0, 0.12, 0.0), c, rx=50)
        elif hat == "Leather":  # a soldier's leather cap
            lathe([(0.212, -0.1), (0.2, -0.03), (0.11, 0.035), (0, 0.05)], 6, (0, 0.01, 0), c)
            lathe([(0.218, -0.105), (0.214, -0.075)], 6, (0, 0.01, 0), c2)
        elif hat == "Helmet":
            lathe([(0.235, -0.115), (0.212, -0.1), (0.2, -0.03), (0.11, 0.04), (0, 0.07)], 6, (0, 0.01, 0), c)
            box((0.04, 0.03, 0.1), (0, -0.195, -0.13), c)
        elif hat == "Great":  # a knight's helm with a plume
            lathe([(0.215, -0.32), (0.225, -0.1), (0.14, 0.03), (0, 0.06)], 6, (0, 0, 0), c, turn=30)
            box((0.24, 0.03, 0.035), (0, -0.2, -0.17), EYE)
            box((0.03, 0.03, 0.2), (0, -0.203, -0.2), "Gold")
            blob(0.08, (0, 0.06, 0.12), c2, "Body", s=(0.6, 1.5, 1.2), bumps=0.1, detail=0, vary=0.05)
            blob(0.06, (0, 0.17, 0.05), c2, "Body", s=(0.6, 1.3, 1.1), bumps=0.1, detail=0, vary=0.05)


def person(kind, level, variant, coat, trim, skin, hat, hatc, hat2="Gold", legs="BeamDark", cut="coat", size=1.0, head=1.0,
           hair=None, belt=None, apron=None, right=None, left=None, back=None):
    """cut: "coat" (to the hips), "robe" (down to the feet), "dress" (wide hem). `right`, `left`, `back`: functions that put
    something in the right hand, on the left arm or on the back. `hair` shows under a hat."""
    with asset(kind, level, variant, fit=(0.5, 0.5, 0.9), lean=0, ao=0.25):
        with at(s=size):
            r = HEAD_R * head
            # legs
            for sx, piece in ((1, "LegL"), (-1, "LegR")):
                box((0.085, 0.12, HIP + 0.02), (sx * 0.062, -0.012, (HIP + 0.02) / 2), legs, piece, taper=0.85)
                sway(piece, X, 30, (sx * 0.062, 0, HIP))
            # coat
            sq = (1, 0.84)
            if cut == "coat":
                lathe([(0.125, 0.14), (0.15, 0.165), (0.13, 0.36), (0.075, 0.475)], 6, (0, 0, 0), coat, "Body", squash=sq)
                wide = 0.13
            elif cut == "robe":
                lathe([(0.165, 0.035), (0.172, 0.07), (0.13, 0.36), (0.075, 0.475)], 6, (0, 0, 0), coat, "Body", squash=sq)
                lathe([(0.176, 0.03), (0.18, 0.08)], 6, (0, 0, 0), trim, "Body", squash=sq)
                wide = 0.135
            else:
                lathe([(0.215, 0.04), (0.205, 0.08), (0.12, 0.35), (0.075, 0.475)], 7, (0, 0, 0), coat, "Body", squash=(1, 0.9))
                wide = 0.125
            if belt:
                br = {"coat": 0.142, "robe": 0.151, "dress": 0.15}[cut]
                lathe([(br, 0.265), (br - 0.004, 0.305)], 7 if cut == "dress" else 6, (0, 0, 0), belt, "Body", squash=(1, 0.9) if cut == "dress" else sq)
            if apron:
                if cut == "dress":
                    box((0.17, 0.03, 0.25), (0, -0.152, 0.2), apron, rx=-16, taper=0.7)
                else:
                    box((0.15, 0.03, 0.2), (0, -0.124, 0.26), apron, rx=-5, taper=0.75)
            # head: two dark dots and nothing else
            blob(r, (0, 0, HEAD), SKINS[skin], "Body", s=(1, 0.96, 0.93), bumps=0, detail=1, vary=0)
            for sx in (-1, 1):
                dot(0.026 * head, (sx * 0.075 * head, -r * 0.83, HEAD + 0.01 * head))
            if hair:
                ball(r * 1.05, (0, 0.06 * head, HEAD + 0.0), hair, s=(1, 1, 0.95), n=6, rings=4)
            hat_of(hat, hatc, hat2, r)
            # arms
            for sx, piece, held in ((1, "ArmL", left), (-1, "ArmR", right)):
                with at((sx * wide * 0.92, 0, SHOULDER), ry=-sx * 14):
                    box((0.075, 0.085, 0.2), (sx * 0.025, 0, -0.085), trim, piece, taper=0.82)
                    box((0.055, 0.06, 0.055), (sx * 0.025, 0, -0.2), SKINS[skin], piece)
                    if held:
                        with at((sx * 0.025, 0, -0.2), ry=sx * 14):
                            held(piece)
                sway(piece, X, 35, (sx * wide * 0.92, 0, SHOULDER))
            if back:
                back()


# what they hold; drawn at the hand, upright
def spear(length=1.0, flag=None):
    def make(piece):
        box((0.028, 0.028, length), (-0.01, -0.045, length / 2 - 0.2), "Wood", piece)
        lathe([(0.04, 0), (0, 0.14)], 4, (-0.01, -0.045, length - 0.2), "#c4cad6", piece)
        if flag:
            box((0.02, 0.2, 0.12), (-0.01, 0.07, length - 0.3), flag, piece, taper=0.5, rx=90)
    return make


def sword(piece):
    box((0.035, 0.02, 0.42), (-0.01, -0.05, 0.23), "#d5dae4", piece, taper=0.5)
    box((0.03, 0.14, 0.03), (-0.01, -0.05, 0.03), "Gold", piece)
    box((0.03, 0.03, 0.08), (-0.01, -0.05, -0.02), "BeamDark", piece)


def shield(c, c2, tall=False):
    def make(piece):
        if tall:
            lathe([(0.0, -0.21), (0.13, -0.05), (0.14, 0.12), (0.12, 0.15)], 5, (0.03, -0.085, 0.08), c, piece, squash=(1, 0.3), turn=90)
            dot(0.05, (0.03, -0.125, 0.09), c2, piece, n=4)
        else:
            lathe([(0.15, 0), (0.15, 0.03), (0.06, 0.06)], 7, (0.03, -0.06, 0.08), c, piece, rx=90)
            lathe([(0.055, 0), (0.03, 0.035)], 5, (0.03, -0.115, 0.08), c2, piece, rx=90)
    return make


def sack():
    ball(0.17, (0, 0.2, 0.37), "#dcc59a", s=(1, 0.85, 1.15), n=6, rings=4)
    box((0.07, 0.07, 0.06), (0, 0.2, 0.585), "#c9ae7e", "Body")
    lathe([(0.062, 0.545), (0.062, 0.565)], 5, (0, 0.2, 0), "Beam", "Body")


def basket(goods):
    def make():
        lathe([(0.11, 0.2), (0.15, 0.47), (0.158, 0.47), (0.158, 0.5)], 6, (0, 0.21, 0), "WoodLight", "Body", squash=(1, 0.85), vary=0.08)
        for i, (dx, dy) in enumerate(((-0.06, -0.02), (0.06, 0.0), (0.0, 0.05), (0.0, -0.04))):
            blob(0.062, (dx, 0.21 + dy, 0.5 + (0.03 if i == 3 else 0)), goods[i % len(goods)], "Body", bumps=0.05, detail=0, vary=0.04)
        for sx in (-1, 1):
            box((0.03, 0.2, 0.03), (sx * 0.09, 0.07, 0.43), "Beam", "Body")
    return make


def bundle():  # firewood tied to the back
    for i, (dx, dz) in enumerate(((-0.05, 0), (0.05, 0), (0, 0.075))):
        lathe([(0.05, -0.22), (0.05, 0.22)], 5, (dx, 0.19, 0.36 + dz), "Wood" if i != 1 else "Bark", "Body", ry=90)
    lathe([(0.115, -0.02), (0.115, 0.02)], 5, (0, 0.19, 0.385), "Sand", "Body", ry=90)


# Settlers: undyed wool and straw hats
person("Settler", 1, 1, "#b08a5c", "#decca8", 0, "Straw", "#eec86e", "#b98a4e", legs="#6e5440", belt="Beam")
person("Settler", 1, 2, "#96966a", "#eee0c4", 1, "Scarf", "#e8dcc0", cut="dress", legs="#6e5440", apron="#f0e6d0")
person("Settler", 1, 3, "#cdaf88", "#efe2c8", 4, "Straw", "#e0b862", "#b98a4e", legs="#7a5a42", size=0.68, head=1.12)
# Crafters: bright shirts and caps
person("Crafter", 1, 1, "#4286ce", "#f6eedc", 1, "Cap", "#6e4c38", legs="#5a4a44", apron="#a8703f", belt="BeamDark", hair="#4a3428")
person("Crafter", 1, 2, "#e06446", "#f6eedc", 2, "Bun", "#3d2a24", cut="dress", legs="#5a4a44", apron="White")
person("Crafter", 1, 3, "#52a474", "#f6eedc", 0, "Cap", "#484e62", legs="#5a4a44", size=0.68, head=1.12, hair="#c98a3c")
# Guildfolk: long robes in deep colours, and berets
person("Guildfolk", 1, 1, "#7e2c4a", "#ecb852", 0, "Beret", "#ecb852", "#ce4a56", cut="robe", belt="#ecb852", hair="#5a3a2a")
person("Guildfolk", 1, 2, "#225c68", "#ecb852", 3, "Braids", "#2e2226", "#ce4a56", cut="dress", belt="#ecb852")
person("Guildfolk", 1, 3, "#4e3e8a", "#ecb852", 4, "Beret", "#ce4a56", "#ecb852", cut="robe", size=0.68, head=1.12, hair="#8a5a34")
# Courtiers: white and gold down to the ground
person("Courtier", 1, 1, "#faf6ee", "#ffcc46", 1, "Crown", "#ffcc46", "#e8524a", cut="robe", belt="#ffcc46", hair="#6a4630")
person("Courtier", 1, 2, "#f0c4e0", "#ffcc46", 0, "Hennin", "#d86aa8", "#ffcc46", cut="dress", belt="#ffcc46", hair="#e8b85a")
person("Courtier", 1, 3, "#cee2fa", "#ffcc46", 2, "Crown", "#ffcc46", "#4a90e2", cut="robe", size=0.68, head=1.12, hair="#3a2a26")

# Soldiers: leather and a spear, then a shield and a helmet, then a knight
person("Soldier", 1, 1, "#9a6a44", "#c9a678", 1, "Leather", "#7a5236", "#5e4030", legs="#5a4a44", belt="BeamDark", right=spear(0.95))
person("Soldier", 3, 1, "#b03434", "#ece0c8", 0, "Helmet", "#969eb0", legs="#4c4650", belt="BeamDark", right=spear(1.05),
       left=shield("#b03434", "Gold"))
person("Soldier", 5, 1, "#b8bfcc", "#969eb0", 0, "Great", "#aab2c2", "#e0463c", legs="#7c8494", belt="#e0463c", apron="#e0463c",
       right=sword, left=shield("#e0463c", "Gold", tall=True))

# Carriers: a sack, a basket, firewood
person("Carrier", 1, 1, "#b08a5c", "#decca8", 2, "Straw", "#eec86e", "#b98a4e", legs="#6e5440", belt="Beam", back=sack)
person("Carrier", 1, 2, "#e8a83e", "#f6eedc", 0, "Scarf", "#e06446", cut="dress", legs="#5a4a44", apron="White",
       back=basket(["Bread", "Red", "Pumpkin", "LeafLight"]))
person("Carrier", 1, 3, "#52a474", "#f6eedc", 3, "Hood", "#6e4c38", legs="#5a4a44", belt="BeamDark", back=bundle)


# ---- animals ----------------------------------------------------------------------------------------------------------


def legs4(w, l, h, t, c, hoof=None, piece="Legs", hip=None, cy=0.0):
    """Four legs under a body w wide and l long (between the legs' middles), h high; they reach up into the body."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((t, t, h), (sx * w / 2, cy + sy * l / 2, h / 2), c, piece, taper=0.8)
            if hoof:
                box((t * 0.95, t * 0.95, 0.05), (sx * w / 2, cy + sy * l / 2, 0.025), hoof, piece)
    sway(piece, X, 10, (0, cy, h * 0.8 if hip is None else hip))


def animal(kind, variant=1, fit=(0.5, 0.7, 0.5)):
    return asset(kind, 1, variant, fit=fit, lean=0, ao=0.25)


def sheep(variant, wool, face):
    with animal("Sheep", variant):
        blob(0.2, (0, 0.03, 0.28), wool, "Body", s=(0.92, 1.25, 0.88), bumps=0.14, detail=1, vary=0.03)
        blob(0.085, (0, -0.25, 0.34), face, "Body", s=(0.85, 1.15, 1.0), bumps=0, detail=1, vary=0)
        blob(0.07, (0, -0.2, 0.43), wool, "Body", s=(1.1, 0.9, 0.7), bumps=0.1, detail=0, vary=0.03)
        for sx in (-1, 1):
            box((0.08, 0.035, 0.04), (sx * 0.1, -0.22, 0.37), face, "Body", ry=sx * 25)
            dot(0.016, (sx * 0.04, -0.325, 0.36), "White" if face != "#efe2cc" else EYE)
        blob(0.055, (0, 0.28, 0.3), wool, "Body", bumps=0.1, detail=0)
        legs4(0.17, 0.26, 0.17, 0.05, face, cy=0.03)


sheep(1, "Wool", "#4a3e42")
sheep(2, "#e8dcc8", "#efe2cc")
sheep(3, "#6a5a56", "#3a3034")


def chicken(variant, c, tail):
    with animal("Chicken", variant, fit=(0.3, 0.3, 0.3)):
        blob(0.095, (0, 0.015, 0.14), c, "Body", s=(0.85, 1.15, 0.9), bumps=0, detail=1, vary=0.03)
        blob(0.058, (0, -0.075, 0.235), c, "Body", bumps=0, detail=1, vary=0)
        box((0.02, 0.07, 0.04), (0, -0.07, 0.3), "Red", "Body", taper=0.6)
        lathe([(0.025, 0), (0, 0.05)], 4, (0, -0.125, 0.23), "Yellow", "Body", rx=90)
        box((0.02, 0.025, 0.035), (0, -0.12, 0.195), "Red", "Body")
        box((0.03, 0.1, 0.1), (0, 0.13, 0.2), tail, "Body", rx=-35, taper=0.5)
        for sx in (-1, 1):
            dot(0.012, (sx * 0.035, -0.118, 0.25), n=4)
            box((0.03, 0.11, 0.07), (sx * 0.082, 0.02, 0.14), tail, "Body", rx=-12, taper=0.7)
            box((0.016, 0.016, 0.07), (sx * 0.035, 0.01, 0.035), "Yellow", "Body")
            box((0.04, 0.06, 0.012), (sx * 0.035, -0.015, 0.006), "Yellow", "Body")


chicken(1, "White", "#e8dcc8")
chicken(2, "#b8683a", "#7a3e28")


def pig(variant, c, dark):
    with animal("Pig", variant):
        blob(0.17, (0, 0.03, 0.22), c, "Body", s=(0.92, 1.35, 0.88), bumps=0, detail=1, vary=0.02)
        blob(0.115, (0, -0.2, 0.25), c, "Body", s=(1, 1, 0.95), bumps=0, detail=1, vary=0)
        lathe([(0.055, 0), (0.05, 0.05)], 6, (0, -0.29, 0.235), dark, "Body", rx=90)
        for sx in (-1, 1):
            dot(0.016, (sx * 0.055, -0.3, 0.29))
            dot(0.012, (sx * 0.02, -0.342, 0.24), "#b06a6a", n=4)
            lathe([(0.045, 0), (0, 0.08)], 3, (sx * 0.075, -0.19, 0.33), dark, "Body", ry=sx * 30, rx=-25)
        blob(0.03, (0, 0.26, 0.27), dark, "Body", bumps=0, detail=0)
        legs4(0.16, 0.26, 0.13, 0.055, dark, cy=0.03)


pig(1, "#f4aaa4", "#e58c8c")
pig(2, "#e8b89a", "#8a5a4a")


def cow(variant, c, patch, nose="#f0a8a0"):
    with animal("Cow", variant, fit=(0.6, 1.0, 0.8)):
        blob(0.24, (0, 0.06, 0.45), c, "Body", s=(0.85, 1.5, 0.82), bumps=0, detail=1, vary=0.02)
        blob(0.12, (0.1, 0.16, 0.53), patch, "Body", s=(1, 1.4, 1), bumps=0.1, detail=0, vary=0)
        blob(0.1, (-0.13, -0.08, 0.5), patch, "Body", s=(1, 1.3, 1.2), bumps=0.1, detail=0, vary=0)
        blob(0.125, (0, -0.36, 0.56), c, "Body", s=(0.9, 1.2, 1.0), bumps=0, detail=1, vary=0)
        box((0.15, 0.1, 0.11), (0, -0.48, 0.51), nose, "Body", bevel=0.03)
        blob(0.07, (0.06, -0.35, 0.63), patch, "Body", bumps=0, detail=0, vary=0)
        for sx in (-1, 1):
            dot(0.018, (sx * 0.065, -0.475, 0.6))
            lathe([(0.025, 0), (0, 0.09)], 4, (sx * 0.075, -0.34, 0.66), "#f4ead4", "Body", ry=sx * 35)
            box((0.09, 0.03, 0.05), (sx * 0.15, -0.33, 0.6), patch, "Body", ry=sx * 20)
        blob(0.07, (0, 0.2, 0.26), nose, "Body", bumps=0, detail=0, vary=0)
        box((0.03, 0.03, 0.2), (0, 0.42, 0.36), c, "Body", rx=-10)
        blob(0.035, (0, 0.44, 0.24), patch, "Body", bumps=0, detail=0)
        legs4(0.2, 0.4, 0.37, 0.075, c, hoof="#4a3e42", cy=0.06)


cow(1, "#faf4e8", "#6a4a3a")
cow(2, "#b8683a", "#f4ead4")


def dog(variant, c, dark):
    with animal("Dog", variant, fit=(0.4, 0.6, 0.4)):
        blob(0.11, (0, 0.04, 0.2), c, "Body", s=(0.85, 1.6, 0.85), bumps=0, detail=1, vary=0.02)
        blob(0.095, (0, -0.17, 0.31), c, "Body", bumps=0, detail=1, vary=0)
        box((0.085, 0.1, 0.07), (0, -0.27, 0.285), c, "Body", bevel=0.02)
        blob(0.022, (0, -0.32, 0.305), EYE, "Body", bumps=0, detail=0)
        for sx in (-1, 1):
            dot(0.015, (sx * 0.045, -0.258, 0.34))
            box((0.035, 0.07, 0.1), (sx * 0.095, -0.15, 0.31), dark, "Body", ry=sx * 12)
        rod((0, 0.19, 0.23), (0, 0.27, 0.37), 0.018, dark, "Body", n=4)
        legs4(0.1, 0.2, 0.17, 0.045, c, cy=0.04)


dog(1, "#b07a4a", "#6e4a30")
dog(2, "#efe6d8", "#4a3e42")


def cat(variant, c, dark):
    with animal("Cat", variant, fit=(0.3, 0.5, 0.3)):
        blob(0.08, (0, 0.03, 0.14), c, "Body", s=(0.85, 1.6, 0.85), bumps=0, detail=1, vary=0.02)
        blob(0.08, (0, -0.13, 0.22), c, "Body", s=(1.05, 0.95, 0.9), bumps=0, detail=1, vary=0)
        for sx in (-1, 1):
            dot(0.013, (sx * 0.035, -0.205, 0.235))
            lathe([(0.035, 0), (0, 0.07)], 3, (sx * 0.05, -0.12, 0.27), dark, "Body", ry=sx * 15)
        rod((0, 0.14, 0.16), (0, 0.22, 0.25), 0.018, c, "Body", n=4)
        rod((0, 0.22, 0.25), (0, 0.2, 0.36), 0.016, dark, "Body", n=4)
        legs4(0.07, 0.15, 0.12, 0.032, c, cy=0.03)


cat(1, "#e8974a", "#b8683a")
cat(2, "#7c7c88", "#4c4c58")


def horse(variant, c, mane, saddle=None):
    with animal("Horse", variant, fit=(0.6, 1.1, 1.0)):
        blob(0.21, (0, 0.08, 0.58), c, "Body", s=(0.8, 1.6, 0.85), bumps=0, detail=1, vary=0.02)
        lathe([(0.11, 0), (0.08, 0.3)], 6, (0, -0.2, 0.6), c, "Body", rx=30, squash=(0.8, 1.1))
        blob(0.1, (0, -0.42, 0.89), c, "Body", s=(0.8, 1.6, 0.85), bumps=0, detail=1, vary=0)
        box((0.1, 0.07, 0.09), (0, -0.56, 0.86), mane if variant == 2 else "#5a4038", "Body", bevel=0.025)
        box((0.045, 0.1, 0.36), (0, -0.25, 0.8), mane, "Body", rx=30)
        box((0.05, 0.08, 0.07), (0, -0.4, 0.99), mane, "Body")
        for sx in (-1, 1):
            dot(0.017, (sx * 0.067, -0.48, 0.93), rz=-sx * 50)
            lathe([(0.03, 0), (0, 0.08)], 3, (sx * 0.05, -0.33, 0.97), c, "Body", ry=sx * 12)
        blob(0.07, (0, 0.42, 0.48), mane, "Body", s=(0.7, 0.8, 2.2), bumps=0.1, detail=0)
        if saddle:
            box((0.3, 0.26, 0.05), (0, 0.06, 0.75), saddle, "Body", bevel=0.02)
            box((0.35, 0.2, 0.15), (0, 0.06, 0.675), "#e8dcc0", "Body", taper=0.85)
        legs4(0.17, 0.42, 0.52, 0.07, c, hoof="#3a3034", cy=0.08)


horse(1, "#9a6238", "#3a2a26")
horse(2, "#eee6d8", "#b8b0a8", saddle="#b03434")
horse(3, "#5a4038", "#2e2226", saddle="BeamDark")


# ---- the heroes -------------------------------------------------------------------------------------------------------
# One per golem kind, in the colours of its stone. They are modelled about 1 high and scaled to 0.83 cells (5 studs at 6
# studs a cell), hat and hair included. Pieces: Body, Head, ArmL, ArmR, LegL, LegR, Tool; marks HandR and Neck.

group("Hero")

H_HIP, H_SHOULDER, H_NECK, H_HEAD, H_R = 0.31, 0.555, 0.61, 0.79, 0.19
H_ARM = 0.265  # shoulder to the middle of the hand
SMILE = "#9a4a3c"


def face(x, z, out=0.0):
    """A place on the front of a hero's head."""
    y = 0.95 * math.sqrt(max(H_R * H_R - x * x - ((z - H_HEAD) / 0.94) ** 2, 0))
    return (x, -y - out, z)


def hero_head(skin, brows, eye=EYE, blush="#f2928c", wide=0.07, lashes=False):
    blob(H_R, (0, 0, H_HEAD), skin, "Head", s=(1, 0.95, 0.94), bumps=0, detail=2, vary=0)
    for sx in (-1, 1):
        ball(0.03, face(sx * wide, H_HEAD + 0.005, -0.012), eye, "Head", s=(0.85, 0.6, 1.25), n=8, rings=3)
        blob(0.01, face(sx * wide - 0.008, H_HEAD + 0.02, 0.004), "White", "Head", bumps=0, detail=0, vary=0)
        box((0.058, 0.014, 0.015), face(sx * wide, H_HEAD + 0.068, 0.002), brows, "Head", ry=sx * 3, rz=sx * 15, bevel=0.004)
        ball(0.03, face(sx * 0.112, H_HEAD - 0.05, -0.012), blush, "Head", s=(1, 0.5, 0.7), n=8, rings=3)
        blob(0.036, (sx * H_R * 0.98, 0.01, H_HEAD - 0.01), skin, "Head", s=(0.5, 0.8, 1), bumps=0, detail=0, vary=0)
        if lashes:
            box((0.03, 0.01, 0.01), face(sx * (wide + 0.034), H_HEAD + 0.03, 0.003), eye, "Head", ry=-sx * 30, rz=-sx * 20)
    blob(0.017, face(0, H_HEAD - 0.032, -0.006), skin, "Head", bumps=0, detail=1, vary=0)
    pts = [face(x, H_HEAD - 0.082 + 0.3 * abs(x) ** 1.3 * 6, 0.002) for x in (-0.055, -0.03, 0, 0.03, 0.055)]
    for a, b in zip(pts, pts[1:]):
        rod(a, b, 0.0075, SMILE, "Head", n=4)


def hero_legs(trouser, boot, sole=None, r=0.066, x=0.078, cuff=None):
    for sx, piece in ((1, "LegL"), (-1, "LegR")):
        lathe([(r * 0.92, 0.1), (r, 0.2), (r * 1.06, H_HIP), (r * 0.7, H_HIP + 0.03)], 10, (sx * x, 0, 0), trouser, piece)
        lathe([(r * 1.22, 0.0), (r * 1.26, 0.035), (r * 1.1, 0.11), (r * 1.2, 0.135), (r * 0.9, 0.14)], 10, (sx * x, 0, 0), boot, piece)
        blob(r * 1.2, (sx * x, -0.07, 0.05), boot, piece, s=(1.0, 1.25, 0.6), bumps=0, detail=1, vary=0)
        if sole:
            lathe([(r * 1.3, 0.0), (r * 1.3, 0.022)], 10, (sx * x, -0.03, 0), sole, piece, squash=(1, 1.55))
        if cuff:
            lathe([(r * 1.24, 0.12), (r * 1.3, 0.15), (r * 1.0, 0.155)], 10, (sx * x, 0, 0), cuff, piece)
        sway(piece, X, 35, (sx * x, 0, H_HIP))


def hand_r(fwd=22, splay=10, x=0.172):
    """Where the right hand's middle is, for an arm turned `fwd` degrees forward and `splay` outward."""
    m = Matrix.Rotation(math.radians(splay), 4, "Y") @ Matrix.Rotation(math.radians(-fwd), 4, "X")
    return Vector((-x, 0, H_SHOULDER)) + m @ Vector((0, 0, -H_ARM))


def hero_arms(sleeve, skin, x=0.172, r=0.055, roll=None, cuff=None, glove=None, fwd=22, splay=10, puff=1.0, bell=1.0):
    """`roll`: the sleeves are rolled up, with this colour for the roll. `bell` widens the sleeve at the wrist."""
    for sx, piece in ((1, "ArmL"), (-1, "ArmR")):
        with at((sx * x, 0, H_SHOULDER), ry=-sx * splay, rx=-fwd if sx < 0 else -4):
            blob(r * 1.2 * puff, (0, 0, -0.005), sleeve, piece, bumps=0, detail=1, vary=0)
            if roll:
                lathe([(r * 0.98, -0.12), (r * 1.04, 0)], 10, (0, 0, 0), sleeve, piece)
                lathe([(r * 1.04, -0.15), (r * 1.14, -0.14), (r * 1.14, -0.105), (r * 1.0, -0.1)], 10, (0, 0, 0), roll, piece)
                lathe([(r * 0.74, -0.24), (r * 0.86, -0.14)], 10, (0, 0, 0), skin, piece)
            else:
                lathe([(r * 0.9 * bell, -0.225), (r * 0.94 * (bell + 1) / 2, -0.12), (r * 1.04, 0)], 10, (0, 0, 0), sleeve, piece)
                if cuff:
                    lathe([(r * 0.96 * bell, -0.245), (r * 1.06 * bell, -0.235), (r * 1.06 * bell, -0.2), (r * 0.9 * bell, -0.195)], 10, (0, 0, 0), cuff, piece)
            blob(0.052 if not glove else 0.06, (0, 0, -H_ARM), glove or skin, piece, s=(0.9, 1, 1.05), bumps=0, detail=1, vary=0)
            if glove:
                lathe([(0.066, -0.215), (0.056, -0.24)], 10, (0, 0, 0), glove, piece)
            if sx < 0:
                mark("HandR", (0, 0, -H_ARM))
        sway(piece, X, 35, (sx * x, 0, H_SHOULDER))


def torso(profile, c, squash=(1, 0.8), n=12, **k):
    lathe(profile, n, (0, 0, 0), c, "Body", squash=squash, **k)


def neck(skin):
    lathe([(0.06, 0.55), (0.05, 0.64)], 10, (0, 0, 0), skin, "Body")
    mark("Neck", (0, 0, H_NECK))


def hair_cap(c, back=0.035, up=0.02, r=1.06, s=(1, 1, 0.93)):
    blob(H_R * r, (0, back, H_HEAD + up), c, "Head", s=s, bumps=0, detail=2, vary=0.02)


def belt(r, z, c="BeamDark", buckle="Gold", squash=(1, 0.8), h=0.04):
    lathe([(r, z), (r + 0.006, z + 0.006), (r + 0.006, z + h - 0.006), (r, z + h)], 12, (0, 0, 0), c, "Body", squash=squash)
    if buckle:
        box((0.05, 0.02, h + 0.012), (0, -(r + 0.008) * squash[1], z + h / 2), buckle, "Body", bevel=0.006)


def hammer(handle, head, band=None, long=0.34, size=1.0, piece="Tool"):
    """Held upright in the fist: the handle runs along Z through the origin."""
    lathe([(0.017, -0.08), (0.02, -0.07), (0.016, long)], 8, (0, 0, 0), handle, piece)
    with at((0, 0, long), s=size):
        box((0.1, 0.2, 0.105), (0, 0, 0), head, piece, bevel=0.018)
        if band:
            box((0.108, 0.05, 0.113), (0, 0, 0), band, piece, bevel=0.01)


@contextmanager
def hero(name, top):
    """`top`: how high the figure is as modelled, so that it comes out 0.83 cells."""
    with asset("Hero" + name, 1, 1, fit=(0.6, 0.6, 0.83), lean=0, ao=0.25) as a:
        with at(s=0.83 / top):
            yield a



def hold(fwd=22, splay=10, tilt=14, lean=14):
    """The Tool is drawn inside this: at the right hand, upright but for `tilt` forward and `lean` outward."""
    return at(tuple(hand_r(fwd, splay)), rx=tilt, ry=lean)


def tuft(r, h, loc, c, tip, rx=0, ry=0, n=6):
    """A lock of hair like a flame."""
    with at(loc, rx=rx, ry=ry):
        lathe([(r * 0.8, -r * 0.3), (r, h * 0.15), (r * 0.6, h * 0.6)], n, (0, 0, 0), c, "Head")
        lathe([(r * 0.6, h * 0.6), (0, h)], n, (0, 0, 0), tip, "Head")


# Bram the Mason, of the Fieldstone golem: grey cloak, a floppy hat with moss on it, a mason's hammer
with hero("Bram", 1.0943):
    skin, grey, dark, hairc = "#eaba8e", "#9a9c9e", "#74706c", "#8a6248"
    hero_legs("#646a74", "#5a4034", sole="#3e2c26", cuff="#7a5a44")
    torso([(0.1, 0.27), (0.168, 0.3), (0.172, 0.4), (0.13, 0.54), (0.07, 0.6)], grey, squash=(1, 0.82))
    lathe([(0.19, 0.19), (0.18, 0.4), (0.14, 0.56), (0.08, 0.61)], 12, (0, 0.085, 0), dark, squash=(0.92, 0.6))
    lathe([(0.125, 0.55), (0.135, 0.585), (0.07, 0.625)], 12, (0, 0.01, 0), dark, squash=(1, 0.85))
    dot(0.028, (0, -0.118, 0.575), "Gold", n=8)
    belt(0.172, 0.325, "#5a4034", squash=(1, 0.82))
    box((0.07, 0.035, 0.08), (-0.1, -0.135, 0.3), "#7a5a44", bevel=0.012)  # a pouch
    box((0.02, 0.02, 0.07), (0.176, -0.03, 0.33), "Wood")  # the trowel in the belt
    box((0.012, 0.1, 0.1), (0.18, -0.03, 0.25), "#c8ccd4", taper=0.2, ry=180)
    blob(0.05, (0.11, 0.06, 0.585), "Moss", s=(1.2, 1, 0.5), bumps=0.25, detail=0)
    neck(skin)
    hero_head(skin, "#6e4c38")
    hair_cap(hairc, back=0.045, up=0.0)
    blob(0.118, (0, -0.075, 0.66), hairc, "Head", s=(1.1, 0.8, 0.9), bumps=0.06, detail=1, vary=0.03)
    for sx in (-1, 1):
        blob(0.07, (sx * 0.135, -0.04, 0.71), hairc, "Head", s=(0.7, 1, 1.2), bumps=0.06, detail=1, vary=0.03)
    with at((0, 0.02, 0.905), rx=-5):
        lathe([(0.29, -0.04), (0.305, -0.025), (0.21, 0.0), (0.168, 0.02), (0.152, 0.1), (0.11, 0.165), (0, 0.19)], 12, (0, 0, 0), "#8a8f80", "Head")
        lathe([(0.172, 0.018), (0.16, 0.06)], 12, (0, 0, 0), "#5a4034", "Head")
        blob(0.06, (0.13, -0.12, 0.02), "Moss", "Head", s=(1.3, 1, 0.55), bumps=0.25, detail=1)
        blob(0.05, (-0.06, 0.09, 0.15), "MossDark", "Head", s=(1.2, 1, 0.6), bumps=0.25, detail=0)
        blob(0.045, (-0.2, 0.1, 0.0), "Moss", "Head", s=(1.2, 1, 0.5), bumps=0.25, detail=0)
        blob(0.022, (0.15, -0.14, 0.055), "Yellow", "Head", bumps=0, detail=0)
        blob(0.018, (0.1, -0.16, 0.045), "White", "Head", bumps=0, detail=0)
    hero_arms(grey, skin, cuff=dark)
    with hold():
        hammer("Wood", "#a4a8b0", band="#6e727c")

# Odile the Potter, of the Clay golem: rust apron, rolled sleeves, a jug, a clay lantern at her hip
with hero("Odile", 1.0798):
    skin, cream, rust, teal, clay, hairc = "#be845c", "#f6e6ca", "#c8552e", "#3a849e", "#c47a56", "#3d2a24"
    hero_legs(cream, "#7a4a36", sole="#4a2e24")
    torso([(0.2, 0.13), (0.212, 0.17), (0.15, 0.37), (0.128, 0.45), (0.122, 0.53), (0.07, 0.6)], teal, squash=(1, 0.82))
    lathe([(0.212, 0.125), (0.218, 0.14), (0.214, 0.175)], 12, (0, 0, 0), "#e8be82", squash=(1, 0.82))
    lathe([(0.105, 0.555), (0.118, 0.585), (0.07, 0.62)], 12, (0, 0, 0), cream, squash=(1, 0.85))
    box((0.21, 0.022, 0.25), (0, -0.152, 0.265), rust, rx=-15, bevel=0.01, taper=0.8)
    box((0.14, 0.022, 0.13), (0, -0.112, 0.455), rust, rx=-3, bevel=0.01)
    box((0.09, 0.02, 0.07), (0.03, -0.165, 0.27), "#a8452a", rx=-15, bevel=0.008)
    lathe([(0.142, 0.375), (0.146, 0.385), (0.14, 0.415)], 12, (0, 0, 0), rust, squash=(1, 0.82))
    for sx in (-1, 1):
        blob(0.05, (sx * 0.055, 0.125, 0.4), rust, s=(1.1, 0.6, 0.8), bumps=0, detail=1, vary=0)
        box((0.035, 0.02, 0.13), (sx * 0.035, 0.14, 0.31), rust, ry=sx * 12, rx=12)
    rod((0.15, -0.07, 0.385), (0.165, -0.085, 0.33), 0.006, "BeamDark", n=4)
    lathe([(0.028, 0), (0.046, 0.02), (0.046, 0.075), (0.02, 0.095), (0.0, 0.1)], 8, (0.168, -0.09, 0.235), clay)
    dot(0.022, (0.168, -0.137, 0.282), "GlowTeal", n=6)
    dot(0.022, (0.215, -0.09, 0.282), "GlowTeal", n=6, rz=90)
    neck(skin)
    hero_head(skin, hairc, lashes=True)
    hair_cap(hairc, back=0.04, up=0.015)
    blob(0.1, (0, 0.07, 0.985), hairc, "Head", s=(1.1, 1, 0.95), bumps=0, detail=1, vary=0.02)
    lathe([(0.186, -0.028), (0.196, 0), (0.186, 0.028)], 12, (0, 0.035, 0.9), "#e8be82", "Head", rx=-12)
    blob(0.04, (0.14, -0.06, 0.94), "#e8be82", "Head", s=(1, 0.6, 1.3), bumps=0, detail=0, vary=0)
    for sx in (-1, 1):
        blob(0.018, (sx * 0.19, 0.0, 0.735), "Gold", "Head", bumps=0, detail=0, vary=0)
    hero_arms(cream, skin, roll="#e6d2ae")
    with hold(tilt=0, lean=0):
        lathe([(0.04, -0.12), (0.082, -0.08), (0.09, -0.02), (0.06, 0.05), (0.042, 0.08), (0.056, 0.11), (0.046, 0.11), (0.034, 0.08)], 8, (0, -0.105, 0.0), clay, "Tool")
        lathe([(0.091, -0.045), (0.093, -0.03), (0.087, -0.005)], 8, (0, -0.105, 0.0), cream, "Tool")
        rod((0, -0.06, 0.075), (0, -0.005, 0.05), 0.013, clay, "Tool", n=6)
        rod((0, -0.005, 0.05), (0, -0.005, -0.03), 0.013, clay, "Tool", n=6)
        rod((0, -0.005, -0.03), (0, -0.03, -0.06), 0.013, clay, "Tool", n=6)

# Corvin the Scribe, of the Slate golem: blue coat, spectacles, a slate tablet on his back, book and quill
with hero("Corvin", 1.147):
    skin, blue, dark, pale, hairc = "#ffdbba", "#52709e", "#48566c", "#e8f0f6", "#2f2a33"
    hero_legs("#3e4658", "#2e3240", sole="#20222c", r=0.06, x=0.072)
    torso([(0.165, 0.19), (0.172, 0.22), (0.135, 0.4), (0.124, 0.52), (0.07, 0.6)], blue, squash=(1, 0.8))
    lathe([(0.17, 0.185), (0.177, 0.2), (0.172, 0.235)], 12, (0, 0, 0), pale, squash=(1, 0.8))
    box((0.035, 0.02, 0.33), (0, -0.118, 0.39), pale, rx=-6)
    for z in (0.3, 0.38, 0.46):
        dot(0.014, (0, -0.118 - (0.46 - z) * 0.1 - 0.012, z), "Gold", n=6)
    lathe([(0.095, 0.555), (0.11, 0.6), (0.085, 0.64), (0.075, 0.6)], 12, (0, 0, 0), pale, squash=(1, 0.9))
    belt(0.141, 0.365, dark, buckle="#84d0ff", squash=(1, 0.8), h=0.035)
    box((0.235, 0.03, 0.27), (0, 0.135, 0.42), "Wood", rx=4, bevel=0.01)  # the tablet
    box((0.19, 0.03, 0.225), (0, 0.142, 0.42), "#566480", rx=4)
    for i, w in enumerate((0.13, 0.1, 0.14)):
        box((w, 0.01, 0.014), (0.02 - i * 0.01, 0.16 + i * 0.003, 0.48 - i * 0.05), pale, rx=4)
    box((0.03, 0.012, 0.4), (0.0, -0.112, 0.43), "BeamDark", ry=38, rx=-4)
    neck(skin)
    hero_head(skin, hairc, eye="#2f3a56")
    for sx in (-1, 1):  # spectacles
        ring = [face(sx * 0.07 + 0.046 * math.cos(a), H_HEAD + 0.005 + 0.046 * math.sin(a), 0.004) for a in [math.radians(i * 45) for i in range(8)]]
        cy = min(p[1] for p in ring) - 0.012
        ring = [(p[0], cy, p[2]) for p in ring]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            rod(a, b, 0.006, "Gold", "Head", n=3)
        rod((sx * 0.116, cy, H_HEAD + 0.01), (sx * 0.186, -0.03, H_HEAD + 0.02), 0.005, "Gold", "Head", n=3)
    rod((-0.024, -0.196, H_HEAD + 0.012), (0.024, -0.196, H_HEAD + 0.012), 0.006, "Gold", "Head", n=3)
    hair_cap(hairc, back=0.04, up=0.015)
    blob(0.07, (0.07, -0.13, 0.915), hairc, "Head", s=(1.4, 0.7, 0.6), bumps=0, detail=1, vary=0.02)
    with at((0.015, 0.03, 0.935), ry=9):
        lathe([(0.15, 0), (0.24, 0.03), (0.22, 0.08), (0.1, 0.115), (0, 0.12)], 12, (0, 0, 0), dark, "Head")
        lathe([(0.156, -0.012), (0.162, 0.005), (0.156, 0.02)], 12, (0, 0, 0), pale, "Head")
        with at((-0.17, 0.03, 0.07), ry=-20, rx=-25):
            rod((0, 0, -0.03), (0, 0, 0.11), 0.006, pale, "Head", n=4)
            blob(0.045, (0, 0, 0.06), "White", "Head", s=(0.25, 0.75, 1.5), bumps=0.06, detail=1, vary=0.03)
    hero_arms(blue, skin, cuff=pale, r=0.05, fwd=30)
    with hold(fwd=30, tilt=-12, lean=0):
        box((0.18, 0.06, 0.23), (0.03, -0.06, 0.09), "#8a3a4a", "Tool", bevel=0.008)
        box((0.172, 0.045, 0.215), (0.036, -0.06, 0.09), "#f4ead4", "Tool")
        box((0.184, 0.064, 0.03), (0.03, -0.06, 0.09), "Gold", "Tool")
        dot(0.03, (0.03, -0.092, 0.14), "Gold", "Tool", n=4)
        with at((-0.03, -0.06, 0.19), rx=10, ry=-22):
            rod((0, 0, -0.04), (0, 0, 0.17), 0.005, pale, "Tool", n=4)
            blob(0.045, (0, 0, 0.1), "White", "Tool", s=(0.22, 0.75, 2.0), bumps=0.06, detail=1, vary=0.03)

# Hesper the Smith, of the Ember golem: dark leather, hair like a fire, a hammer that glows
with hero("Hesper", 1.1348):
    skin, stone, dark, rust, glow, leather = "#d99a6c", "#5e5456", "#42393e", "#a6482e", "GlowHot", "#7a4a34"
    hero_legs(dark, "#2e282c", sole="#8a8088", r=0.07)
    torso([(0.11, 0.27), (0.16, 0.3), (0.155, 0.4), (0.15, 0.52), (0.08, 0.6)], stone, squash=(1, 0.82))
    box((0.2, 0.022, 0.2), (0, -0.135, 0.25), leather, rx=-2, bevel=0.012, taper=1.15)
    box((0.15, 0.022, 0.17), (0, -0.126, 0.445), leather, rx=-3, bevel=0.012)
    belt(0.164, 0.335, "#2e282c", buckle=glow, squash=(1, 0.82), h=0.045)
    lathe([(0.1, 0.56), (0.12, 0.59), (0.075, 0.63)], 12, (0, 0, 0), rust, squash=(1, 0.9))
    blob(0.035, (0.03, -0.1, 0.565), rust, s=(1, 0.6, 1.4), bumps=0, detail=0, vary=0)
    for dx, tilt in ((0, 4), (0.022, -4)):  # tongs in the belt
        with at((0.15 + dx * 0.3, -0.085, 0.36), ry=tilt, rx=-4):
            box((0.014, 0.014, 0.27), (0, 0, -0.07), "IronDark")
    neck(skin)
    hero_head(skin, "#b8401e", lashes=True, eye="#4a2c22")
    hair_cap("#e8552d", back=0.035, up=0.015)
    tuft(0.1, 0.21, (0, 0.0, 0.93), "#ee6a2c", "#ffb03a", rx=-12)
    tuft(0.075, 0.19, (-0.09, 0.02, 0.91), "#e8552d", "#ff9a34", rx=-14, ry=-28)
    tuft(0.075, 0.2, (0.09, 0.03, 0.91), "#e8552d", "#ff9a34", rx=-18, ry=26)
    tuft(0.07, 0.17, (0, 0.11, 0.87), "#d84a28", "#ff9a34", rx=-50)
    tuft(0.05, 0.11, (0.04, -0.13, 0.93), "#ee6a2c", "#ffb03a", rx=35, ry=20)
    lathe([(0.2, -0.018), (0.206, 0), (0.2, 0.018)], 12, (0, 0.03, 0.895), dark, "Head", rx=-10)
    for sx in (-1, 1):  # goggles pushed up
        with at(face(sx * 0.07, 0.905, 0.012), rx=78):
            lathe([(0.046, 0), (0.046, 0.03), (0.036, 0.034)], 8, (0, 0, 0), "#c8923c", "Head")
            lathe([(0.034, 0.03), (0, 0.042)], 8, (0, 0, 0), "#ffc46a", "Head")
    hero_arms(stone, skin, roll=dark, glove=leather, r=0.058, x=0.18)
    lathe([(0.085, -0.02), (0.07, 0.025), (0, 0.045)], 8, (0.195, 0, 0.585), "#8a8088", "ArmL", ry=18)
    with at(tuple(hand_r(22, 10, 0.18)), rx=30, ry=26):
        hammer("BeamDark", glow, band="IronDark", long=0.3, size=1.2)

# Linnea the Cutter, of the Crystal golem: pale robe, a long plait, a crown of rose quartz, a chisel
with hero("Linnea", 1.0864):
    skin, robe, rose, deep, violet, hairc = "#f8cca0", "#f8eef4", "#e2a8be", "#b47496", "#a87cd6", "#d6c6f0"
    hero_legs(robe, deep, sole="#8a5a78", r=0.06, x=0.072)
    torso([(0.19, 0.06), (0.2, 0.1), (0.14, 0.38), (0.122, 0.52), (0.07, 0.6)], robe, squash=(1, 0.82))
    lathe([(0.196, 0.055), (0.206, 0.075), (0.2, 0.115)], 12, (0, 0, 0), rose, squash=(1, 0.82))
    lathe([(0.142, 0.37), (0.147, 0.385), (0.138, 0.41)], 12, (0, 0, 0), violet, squash=(1, 0.82))
    box((0.035, 0.016, 0.15), (0.04, -0.128, 0.31), violet, rx=-10, ry=6)
    lathe([(0.155, 0.5), (0.15, 0.55), (0.08, 0.62)], 12, (0, 0, 0), rose, squash=(1, 0.85))
    lathe([(0, -0.035), (0.024, 0), (0, 0.035)], 5, (0, -0.128, 0.5), "#ff8cd2")
    neck(skin)
    hero_head(skin, "#cbb6e2", lashes=True, eye="#5a3a6a", blush="#f4a0b4")
    hair_cap(hairc, back=0.04, up=0.015)
    for sx in (-1, 1):
        blob(0.06, (sx * 0.165, -0.06, 0.74), hairc, "Head", s=(0.6, 0.8, 1.9), bumps=0, detail=1, vary=0.02)
    for i in range(4):  # the plait hangs with the head
        blob(0.062 - i * 0.006, (0, 0.2 + i * 0.012, 0.7 - i * 0.085), hairc, "Head", s=(1, 0.8, 1), bumps=0, detail=1, vary=0.03)
    blob(0.03, (0, 0.24, 0.39), "#ff8cd2", "Head", bumps=0, detail=0, vary=0)
    lathe([(0.15, -0.015), (0.158, 0), (0.15, 0.02)], 12, (0, 0.02, 0.935), "Gold", "Head")
    for i, (deg, h) in enumerate(((-90, 0.16), (-50, 0.12), (-130, 0.12), (-10, 0.09), (-170, 0.09), (35, 0.07), (145, 0.07))):
        a = math.radians(deg)
        with at((0.15 * math.cos(a), 0.02 + 0.15 * math.sin(a), 0.93), ry=math.cos(a) * 16, rx=math.sin(a) * 12):
            lathe([(0.022, 0), (0.032, h * 0.55), (0, h)], 5, (0, 0, 0), "#f4a6c4" if i % 2 == 0 else "#ffc2dc", "Head", turn=i * 30)
    hero_arms(robe, skin, cuff=rose, bell=1.45, r=0.05)
    with hold(tilt=18, lean=30):
        lathe([(0.022, -0.085), (0.032, -0.07), (0.03, 0.06), (0.024, 0.07)], 8, (0, 0, 0), "Wood", "Tool")
        lathe([(0.034, 0.055), (0.034, 0.08)], 8, (0, 0, 0), "Gold", "Tool")
        box((0.04, 0.018, 0.2), (0, 0, 0.175), "#c9d2e0", "Tool", taper=1.6)
        box((0.064, 0.016, 0.025), (0, 0, 0.286), "#eef2f8", "Tool", taper=0.85)
        lathe([(0, -0.03), (0.02, 0), (0, 0.03)], 4, (0, -0.012, 0.16), "#ff8cd2", "Tool")
