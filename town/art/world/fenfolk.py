"""Reedwake, the village of the Weeping Fen, and what lives round it: houses on stilts under deep roofs of reed, the rain house,
nets that dry, hoods against the damp, herons and teals."""
# set: WorldFenFolk
from fen import *
from fen import bar, capsule, reedroof

GOLD = "#ff9f42"
DAUB, DAUB_LOW = "#cdbd9c", "#94846a"
FIELD, FIELD_LOW = "#8e8a78", "#5f5d50"
ROUGH = ()


def hut(m, long, wide, wall, high, seed=0, stilt=8, chimney=True):
    """A house on stilts: its deck at 0, door and eaves to the front; daub between dark timbers under a deep roof of reed"""
    rng = np.random.default_rng(seed)
    L, W = long / 2, wide / 2
    for x in (-L - 0.5, 0, L + 0.5):
        for y in (-W - 0.2, W + 2.4):
            bar(m, (x + rng.uniform(-0.3, 0.3), y, -stilt), (x, y, 0), 0.36)
    for i, y in enumerate(np.linspace(-W, W + 2.6, 5)):
        m.add(box((rng.uniform(-0.25, 0.25), y, -0.2), (long + 2.4, (wide + 3.2) / 5 * 0.94, 0.35), 0), BOARD, low=TIMBER, patchy=0.25, seed=i, sharp=20)
    m.add(box((0, 0, 0.65), (long, wide, 1.3), 0), FIELD, low=FIELD_LOW, patchy=0.5, sharp=25, seed=seed)  # a foot of field stones
    m.add(box((0, 0, wall / 2 + 0.6), (long - 0.5, wide - 0.5, wall - 0.6), 0), DAUB, low=DAUB_LOW, patchy=0.2, seed=seed)
    for x in (-L + 0.15, -L * 0.33, L * 0.33, L - 0.15):
        bar(m, (x, W - 0.15, 0.8), (x, W - 0.15, wall + 0.3), 0.24)
    for x in (-L + 0.15, L - 0.15):
        bar(m, (x, -W + 0.15, 0.8), (x, -W + 0.15, wall + 0.3), 0.24)
        bar(m, (x, -W, 2.7), (x, W, 2.7), 0.18)
    bar(m, (-L, W - 0.12, wall), (L, W - 0.12, wall), 0.25)
    for s in (-1, 1):
        bar(m, (s * (L - 0.2), W - 0.1, 1.3), (s * L * 0.38, W - 0.1, wall), 0.17)
        m.glow(box((s * L * 0.66, W - 0.12, 2.75), (1.35, 0.3, 1.3), 0), GOLD)
        c = np.array((s * L * 0.66, W + 0.08, 2.75))
        bar(m, c - (0.7, 0, 0), c + (0.7, 0, 0), 0.08)
        bar(m, c - (0, 0, 0.7), c + (0, 0, 0.7), 0.08)
        m.glow(box((s * (L - 0.2), -W * 0.45, 3.3), (0.3, 1.2, 0.9), 0), GOLD)
    m.add(box((0, W - 0.18, 2.0), (1.9, 0.3, 3.1), 0), "#4c3a2a", low=TIMBER_LOW, sharp=20)
    m.add(reedroof(long, wide, high, seed=seed).moved((0, 0, wall + 0.05)), THATCH, top=THATCH_TOP, low=THATCH_LOW, moss=DAMP_TOP, mossy=0.93, patchy=0.35, seed=seed, sharp=50)
    m.add(tube([(x, 0, wall + high + 0.1 - 0.25 * (1 - (x / L) ** 2)) for x in (-L * 0.78, 0, L * 0.78)], 0.6, 5), THATCH_LOW, top=THATCH, patchy=0.3, sharp=60)
    if chimney:
        m.add(box((L * 0.5, -W * 0.35, wall + high * 0.8), (1.7, 1.7, high * 0.9), 0.1), "#7d7868", low="#5b574c", patchy=0.3, sharp=25)
    m.shaded = 0.5
    m.tris = 900


def Hut(m):
    hut(m, 11, 8, 5.0, 6.2)


def HutSmall(m):
    hut(m, 8, 7, 4.2, 5.8, 5)


def HutLong(m):
    hut(m, 15, 8.5, 4.8, 6.8, 9)


def RainHouse(m):
    """The pride of the village: a tower of oak on stilts, 27 over its deck, that catches the sweet rain in a cistern under two
    roofs of reed; the bell hangs between them"""
    for x in (-5.4, 5.4):
        for y in (-5.4, 5.4):
            bar(m, (x, y, -8), (x * 0.94, y * 0.94, 0), 0.5)
            bar(m, (x * 0.62, y * 0.62, 6), (x * 0.5, y * 0.5, 19.5), 0.38)
    m.add(box((0, 0, -0.2), (13, 13, 0.45), 0), BOARD, low=TIMBER, patchy=0.3, sharp=20)
    m.add(box((0, 0, 0.8), (9, 9, 1.7), 0), FIELD, low=FIELD_LOW, patchy=0.5, sharp=25)
    m.add(box((0, 0, 3.6), (8.6, 8.6, 5.2), 0), DAUB, low=DAUB_LOW, patchy=0.2)
    for x in (-4.2, 4.2):
        for y in (-4.2, 4.2):
            bar(m, (x, y, 1), (x, y, 6.4), 0.3)
    for s in (-1, 1):
        bar(m, (s * 4.2, 4.3, 1.8), (s * 1.6, 4.3, 6), 0.2)
        m.glow(box((s * 2.9, 4.25, 3.6), (1.3, 0.3, 1.7), 0), GOLD)
        m.glow(box((s * 4.25, 0, 3.6), (0.3, 1.5, 1.7), 0), GOLD)
    m.add(box((0, 4.25, 2.7), (2.1, 0.35, 3.8), 0), "#4c3a2a", low=TIMBER_LOW, sharp=20)
    look = dict(top=THATCH_TOP, low=THATCH_LOW, moss=DAMP_TOP, mossy=0.93, patchy=0.35, sharp=50)
    m.add(reedroof(8.6, 8.6, 4.6, 1.9, 0.5, 1, 5, 4).moved((0, 0, 6.2)), THATCH, seed=1, **look)
    m.add(box((0, 0, 12.4), (6.8, 6.8, 0.4), 0), BOARD, low=TIMBER, sharp=20)
    m.add(lathe([(0, 12.6), (2.6, 12.6), (2.9, 14.4), (2.6, 16.2), (2.2, 16.2), (0, 15.8)], sides=9), "#6b5138", low=TIMBER_LOW, top="#7fa39e", sharp=40, patchy=0.2)
    m.add(reedroof(6.4, 6.4, 6.2, 1.9, 0.6, 2, 5, 4).moved((0, 0, 19.6)), THATCH, seed=2, **look)
    m.add(lathe([(0, 19.2), (0.35, 19.1), (0.6, 18.0), (0.95, 17.3), (0, 17.5)], (0, 3.0, 0), 7), "#a98a45", low="#6d5426", sharp=60)
    m.shaded = 0.5
    m.tris = 900


def Nets(m):
    """Nets and eel traps drying on poles, 9 along X"""
    for x in (-4, 0, 4):
        bar(m, (x, 0, -3), (x, 0.2, 4.6), 0.14)
    bar(m, (-4.6, 0.2, 4.3), (4.6, 0.2, 4.3), 0.11)
    for x in (-2, 2):
        net = sheet([(x - 1.9, 0.2, 4.3), (x, 0.1, 4.2), (x + 1.9, 0.2, 4.3), (x - 1.7, 0.8, 1.5), (x, 0.9, 0.8), (x + 1.7, 0.7, 1.4)], [(0, 1, 4, 3), (1, 2, 5, 4)], 0.08)
        m.add(net, "#8f8a6d", low="#6a6852", patchy=0.4, sharp=30)
    m.add(lathe([(0, 0), (0.7, 0.1), (0.8, 1.2), (0.35, 2.4), (0, 2.4)], (3.2, 1.3, 0.4), 6, (90, 0, 30)), "#a07f4e", low=TIMBER, sharp=50)


def Hood(m):
    """A hood and cape of waxed wool for HamletKit's folk; 0,0,0 is the middle of the head at scale 1"""
    m.add(lathe([(0.0, -0.62), (0.62, -0.62), (0.46, -0.3), (0.42, 0.1), (0.22, 0.42), (0, 0.5)], (0, -0.08, 0), 7), "#ffffff", low="#c9c4b8", sharp=70, patchy=0.08)
    m.add(ball((0, 0.3, 0.02), (0.2, 0.17, 0.24), 0), "#caa184", patchy=0)


# ---- animals


SLATE, GREY, PALE = "#3c4852", "#7d8b94", "#c3c8c4"


def Heron(m):
    """A grey heron, 5.4 tall, on one spot in the shallows; its foot at 0"""
    m.add(tube(curve([(0, -1.7, 2.35), (0, -0.7, 2.75), (0, 0.3, 3.05), (0, 0.9, 3.4)], 5), [0.1, 0.5, 0.66, 0.55, 0.24], 6), GREY, low=SLATE, top="#93a1a8", sharp=80, patchy=0.1)
    m.add(tube(curve([(0, 0.8, 3.3), (0, 1.35, 3.8), (0, 0.85, 4.5), (0, 1.0, 5.1)], 5), np.linspace(0.3, 0.16, 5), 5), PALE, low="#a9afb0", sharp=80, patchy=0)
    m.add(ball((0, 1.2, 5.25), (0.2, 0.36, 0.2), 0), PALE, patchy=0, sharp=80)
    m.add(tube([(0, 1.4, 5.25), (0, 2.6, 5.12)], [0.12, 0.015], 4), "#c79a45", patchy=0)
    m.add(tube([(0, 1.3, 5.44), (0, 0.8, 5.4), (0, 0.1, 5.2)], [0.13, 0.11, 0.02], 3), "#2e353c", patchy=0)
    for s in (-1, 1):
        m.add(tube([(s * 0.25, -0.1, 2.6), (s * 0.27, -0.2, 1.35), (s * 0.27, 0.0, -0.6)], 0.075, 3), "#8a7a52", patchy=0)
        m.add(ball((s * 0.42, -0.5, 2.9), (0.2, 1.2, 0.48), 0), GREY, low=SLATE, sharp=80)


def HeronFlying(m):
    """Wings out, 9 across; its middle at 0"""
    m.add(tube(curve([(0, -2.0, 0), (0, -0.5, 0.05), (0, 0.9, 0.1), (0, 1.5, 0.35)], 4), [0.1, 0.45, 0.5, 0.2], 6), GREY, low=SLATE, sharp=80)
    m.add(tube([(0, 1.3, 0.4), (0, 1.9, 0.45), (0, 3.2, 0.3)], [0.2, 0.17, 0.02], 4), PALE)
    m.add(tube([(0, -1.6, 0), (0, -4.2, -0.15)], 0.1, 3), "#6a6048")
    for s in (-1, 1):
        w = [(s * 0.3, 0.8, 0.2), (s * 0.3, -0.9, 0.1), (s * 2.2, 1.2, 1.1), (s * 2.3, -1.0, 0.9), (s * 4.6, 0.3, 0.8), (s * 4.2, -1.3, 0.5)]
        me = paint(sheet(w, [(0, 2, 3, 1), (2, 4, 5, 3)], 0.12), "#8b98a3", patchy=0.05)
        me.C[np.abs(me.V[:, 0]) > 3.4] = linear("#3f4a55")
        m.add(me)


def Teal(m):
    """A small duck, 2 long, afloat at 0"""
    m.add(tube(curve([(0, -1.15, 0.5), (0, -0.6, 0.22), (0, 0.2, 0.2), (0, 0.8, 0.3)], 4), [0.06, 0.4, 0.46, 0.2], 6), "#8d8878", low="#5e5a4e", top="#a39d8a", sharp=80)
    m.add(tube([(0, 0.6, 0.3), (0, 0.85, 0.9)], [0.2, 0.15], 5), "#7a4a34", patchy=0)
    m.add(ball((0, 0.92, 1.0), (0.21, 0.3, 0.22), 0), "#7a4a34", top="#3f6b58", patchy=0, sharp=80)
    m.add(tube([(0, 1.1, 0.98), (0, 1.5, 0.9)], [0.1, 0.05], 4), "#4a4a48", patchy=0)
