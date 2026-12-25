"""The little kingdoms: a ring of walls with towers and a gate, a hall, a keep and houses (TRADE.md). Fronts look to +Y."""
# set: WorldRealm
import math

import marks
from model import *

STONE, SLATE, THATCH, TIMBER, PLASTER = "#b8a88a", "#7d4a3c", "#b99a5c", "#5e4029", "#e4d6b6"


def Tower(m, r=4.2, tall=17, hat=11, seed=1):
    body = lathe([(0, -4), (r * 1.18, -4), (r * 1.12, 0), (r, 4), (r * 0.96, tall - 3), (r * 1.2, tall - 1.6), (r * 1.2, tall), (0, tall)], sides=14)
    stony(m, [body], 0.5, seed)
    m.add(lathe([(0, tall - .2), (r * 1.45, tall - .2), (r * 0.8, tall + hat * .4), (0.12, tall + hat), (0, tall + hat)], sides=14), SLATE, top="#a2604c", low="#5a332a", sharp=30)
    for a in range(0, 360, 90):
        t = math.radians(a + 20)
        m.glow(box((r * 0.99 * math.cos(t), r * 0.99 * math.sin(t), tall * .68), (0.5, 0.9, 1.7), .1, (0, 0, a + 20)), "#ffcf7a")


def stony(m, body, voxel, seed, tris=700):
    marks.stony(m, body, voxel, 2.4, seed, tris=tris, gap=0.05, bulge=0.05, mossy=0.86, crack="#857a66")


def Keep(m):
    Tower(m, 6.4, 36, 17, 5)


def TallTower(m):
    Tower(m, 4.6, 24, 13, 9)


def Hall(m):
    stony(m, [box((0, 0, 8), (15, 22, 22), .4)], .55, 14)
    roof = sheet([(-8.6, -12, 0), (8.6, -12, 0), (0, -11, 12), (-8.6, 12, 0), (8.6, 12, 0), (0, 11, 12)], [(1, 4, 5, 2), (0, 2, 5, 3)], .9)
    m.add(roof.moved((0, 0, 18.6)), SLATE, top="#a2604c", low="#5a332a", sharp=30)
    for y in (-11, 11): m.add(sheet([(-7.2, y, 18.8), (7.2, y, 18.8), (0, y, 29)], [(0, 1, 2)], .8), STONE)
    for k in range(4):
        for sx in (-1, 1): m.glow(box((sx * 7.5, -7.5 + k * 5, 12), (.5, 1.3, 3.8), .2), "#ffcf7a")
    for x in (-3, 0, 3): m.glow(box((x, 11.1, 13), (1.3, .5, 4.4), .2), "#ffcf7a")


def Gate(m):
    parts = [box((sx * 9, 0, 6), (6, 8, 18), .3) for sx in (-1, 1)] + [box((0, 0, 13.4), (13, 7, 5), .3)]
    parts += [box((x, sy * 3.4, 16.6), (1.6, 1.1, 1.8), .1) for x in range(-11, 12, 3) for sy in (-1, 1)]
    marks.stony(m, parts, .45, 2.4, 3, tris=1100, gap=.05, bulge=.05, mossy=.86, crack="#857a66")
    for sx in (-1, 1):
        m.add(box((sx * 6.6, 7.5, 5), (.5, 6.4, 10), .1, (0, 0, sx * 12)), TIMBER)
        m.glow(ball((sx * 7.6, 4.8, 9), .55, 1), "#ffb44e")


def House(m, w=6, d=8, h=4.6, seed=0, thatch=True):
    m.add(box((0, 0, h / 2 - .5), (w, d, h + 1), .1), PLASTER, low="#b09a78", seed=seed)
    m.add(box((0, 0, .2), (w + .4, d + .4, 1.6), .15), "#968b78")
    for sx in (-1, 1):
        for sy in (-1, 1): m.add(box((sx * w / 2, sy * d / 2, h / 2), (.5, .5, h + .3), .05), TIMBER)
        m.add(box((sx * (w / 2 + .03), 0, h * .62), (.25, d, .32), .03), TIMBER)
        m.add(box((sx * (w / 2 + .03), 0, h * .5), (.25, .32, h), .03), TIMBER)
    for sy in (-1, 1):
        m.add(box((0, sy * (d / 2 + .03), h * .98), (w, .3, .4), .03), TIMBER)
        m.add(sheet([(-w / 2, sy * d / 2, h), (w / 2, sy * d / 2, h), (0, sy * d / 2, h + w * .72)], [(0, 1, 2)], .3), PLASTER)
    roof = sheet([(-w * .66, -d * .6, -w * .2), (w * .66, -d * .6, -w * .2), (0, -d * .6, w * .8), (-w * .66, d * .6, -w * .2), (w * .66, d * .6, -w * .2), (0, d * .6, w * .74)], [(1, 4, 5, 2), (0, 2, 5, 3)], .6 if thatch else .35)
    m.add(roof.moved((0, 0, h)), THATCH if thatch else SLATE, top="#d3b878" if thatch else "#a2604c", low="#7d6338" if thatch else "#5a332a", sharp=30, seed=seed)
    m.add(box((0, d / 2 + .1, 1.5), (1.4, .3, 3), .1), TIMBER)
    for x in (-w * .3, w * .3): m.glow(box((x, d / 2 + .08, h * .55), (.9, .25, 1.1), .06), "#ffd98a")
    m.add(box((w * .22, -d * .2, h + w * .7), (1.1, 1.1, 3), .1), "#968b78")


def SlateHouse(m):
    House(m, 7, 10, 6.4, 2, False)


def SmallHouse(m):
    House(m, 5.4, 7, 4, 4, True)


def Wall(m):
    marks.stony(m, [box((0, 0, 3.4), (10.6, 2.8, 14.8), .2)] + [box((x, .9, 11.4), (1.6, .9, 1.8), .1) for x in (-4, -1, 2, 5)], .45, 2.2, 21, tris=380, gap=.05, bulge=.05, mossy=.86, crack="#857a66")


def FlagPole(m):
    m.add(tube([(0, 0, 0), (0, 0, 9)], .14, 5), TIMBER)


def Flag(m):
    """White, for the colours of a kingdom"""
    m.add(sheet([(0, 0, 9), (0, -2, 8.7), (0, -4.4, 8.9), (0, -4, 7.4), (0, -4.6, 6), (0, -2, 5.9), (0, 0, 6.1)],
                [(0, 1, 5, 6), (1, 2, 3, 5), (3, 4, 5)], .12), "#ffffff")
