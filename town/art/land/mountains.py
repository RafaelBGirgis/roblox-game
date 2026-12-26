"""The mountains of the golem's land (shoulders, crown and back), one mesh each, and the small shapes that lie on them: the set LandMountains.

    lune run tests/preview/heights_dump.luau /tmp/heights.json
    python3 art/land/mountains.py /tmp/heights.json

Run both again whenever GridConfig.Mountains, Cell or the size of a deck changes: tests/preview/mountain_smoke compares the packed
meshes with Grid.Rise. It writes src/server/Sculpture/LandMountains and Config/LandMeshData.

The ground has a corner at the middle of every cell and runs straight in between, as Grid.Rise does, so what is drawn is what
feet and houses stand on. Beyond the rim it goes on over the deck's edge and hangs down in soft tongues onto the golem's rock, never
further out than MOST; underneath it is closed. Lengths are body units from the middle of the deck, Y = 0 its flat ground.
"""
import json, os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import Delaunay, cKDTree
from skimage import measure

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import pack

MOST = 0.26  # how far beyond the rim, at most (the rock falls off there: no ledge)
TWIST = 0.0025  # a cell whose ground is bent more than this gets corners of its own
rgb = lambda r, g, b: np.where((c := np.array([r, g, b]) / 255) <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
# The greens and the rock of the golem himself (art/golem/sculpt.py, Fieldstone), so that he and his land are one; LandStyle.Mountain.Green and .Top are the same for the parts
FOOT, GREEN, TOP = rgb(118, 176, 44), rgb(138, 192, 54), rgb(158, 208, 66)
MOSS, EARTH = rgb(104, 158, 40), rgb(112, 92, 62)
ROCK, ROCK_DARK = rgb(226, 200, 162), rgb(186, 154, 116)
WORN = rgb(168, 176, 84)


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(x, z, seed):
    """Soft hills and dales between -1 and 1, about one of them to the unit"""
    rng = np.random.default_rng(seed)
    total = np.zeros(np.broadcast(x, z).shape)
    for _ in range(7):
        a, f, p = rng.uniform(0, 2 * np.pi), rng.uniform(0.7, 1.5) * 2 * np.pi, rng.uniform(0, 2 * np.pi)
        total = total + np.sin(f * (np.cos(a) * x + np.sin(a) * z) + p)
    return np.clip(total / 3.2, -1, 1)


class Deck:
    def __init__(self, grid, cell):
        self.cell, self.columns, self.rows = cell, grid["Columns"], grid["Rows"]
        self.high = np.array(grid["Rise"], float).reshape(self.rows, self.columns)
        self.land = np.array(grid["Land"], bool).reshape(self.rows, self.columns)
        self.x = (np.arange(self.columns) - (self.columns - 1) / 2) * cell
        self.z = (np.arange(self.rows) - (self.rows - 1) / 2) * cell

    def rise(self, x, z):
        """Grid.Rise, in body units"""
        c = np.clip(np.asarray(x) / self.cell + (self.columns - 1) / 2, 0, self.columns - 1)
        r = np.clip(np.asarray(z) / self.cell + (self.rows - 1) / 2, 0, self.rows - 1)
        i, j = np.minimum(c.astype(int), self.columns - 2), np.minimum(r.astype(int), self.rows - 2)
        u, v, h = c - i, r - j, self.high
        return (h[j, i] * (1 - u) + h[j, i + 1] * u) * (1 - v) + (h[j + 1, i] * (1 - u) + h[j + 1, i + 1] * u) * v


def ground(deck, rim, inner):
    """Corners and triangles of the ground within `rim`, a loop of places; `inner` says which middles of cells belong to it"""
    X, Z = np.meshgrid(deck.x, deck.z)
    keep = inner(X, Z)
    ids = np.full(keep.shape, -1)
    ids[keep] = np.arange(keep.sum()) + len(rim)
    flat = np.concatenate([rim, np.stack([X[keep], Z[keep]], -1)])
    # The strip between the outermost middles and the rim; every whole square of four middles is laid by hand below
    whole = keep[:-1, :-1] & keep[1:, :-1] & keep[:-1, 1:] & keep[1:, 1:]
    square = {}
    for r, c in zip(*np.nonzero(whole)):
        square[(r, c)] = (ids[r, c], ids[r, c + 1], ids[r + 1, c + 1], ids[r + 1, c])
    middle = lambda t: flat[t].mean(0)
    triangles = []
    rng = np.random.default_rng(1)
    for t in Delaunay(flat + rng.uniform(-1e-7, 1e-7, flat.shape)).simplices:
        x, z = middle(t)
        at = (int(np.floor(z / deck.cell + (deck.rows - 1) / 2)), int(np.floor(x / deck.cell + (deck.columns - 1) / 2)))
        if at in square:
            continue
        a, b, c = flat[t]
        turn = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(turn) > 1e-7:
            triangles.append(t if turn < 0 else t[::-1])
    more = []
    h = deck.high
    for (r, c), (p, q, s, t) in square.items():
        a, b, d, e = h[r, c], h[r, c + 1], h[r + 1, c + 1], h[r + 1, c]
        bent = abs(a + d - b - e)
        if bent / 16 > TWIST:  # very bent: with a small square in the middle, and a corner in that
            m = len(flat) + len(more)
            x, z = (deck.x[c] + deck.x[c + 1]) / 2, (deck.z[r] + deck.z[r + 1]) / 2
            f = deck.cell / 4
            more += [[x, z], [x - f, z - f], [x + f, z - f], [x + f, z + f], [x - f, z + f]]
            corners = (p, q, s, t)
            for i in range(4):
                j = (i + 1) % 4
                o, w, u, v = corners[i], corners[j], m + 1 + j, m + 1 + i
                triangles += [(o, v, w), (w, v, u), (v, m, u)]
        elif bent / 4 > TWIST:  # bent: with a corner in the middle
            m = len(flat) + len(more)
            more.append([(deck.x[c] + deck.x[c + 1]) / 2, (deck.z[r] + deck.z[r + 1]) / 2])
            triangles += [(p, m, q), (q, m, s), (s, m, t), (t, m, p)]
        elif a + d > b + e:  # along the ridge
            triangles += [(p, s, q), (p, t, s)]
        else:
            triangles += [(p, t, q), (q, t, s)]
    return np.concatenate([flat, np.array(more).reshape(-1, 2)]), np.array(triangles)


def mountain(deck, name, rim, out, reach, hang, seed, inner, thick=None, closed=True):
    """`thick`: how far under its rim it is closed; without it under the flat ground. `out`: which way the rim looks at each of its places, `closed`: with an underside, `reach` and `hang` how far the turf goes out and down there"""
    flat, T = ground(deck, rim, inner)
    V = np.stack([flat[:, 0], deck.rise(flat[:, 0], flat[:, 1]), flat[:, 1]], -1)
    count = len(rim)
    edge = V[:count]
    # The slope goes on over the rim before it bends down
    back = 0.8 * deck.cell
    lean = (deck.rise(rim[:, 0] - out[:, 0] * back, rim[:, 1] - out[:, 1] * back) - edge[:, 1]) / back
    lean = np.clip(lean, 0.1, 1.2)
    lean = np.convolve(np.r_[lean[-3:], lean, lean[:3]], np.ones(7) / 7, "valid")
    rings = []
    for share in (0.22, 0.45, 0.66, 0.84, 1.0):
        # A cubic curve: over the edge along the slope, then straight down and a little back
        t, u = share, 1 - share
        far = 3 * u * u * t * 0.5 * reach + 3 * u * t * t * 1.06 * reach + t**3 * 0.8 * reach
        down = 3 * u * u * t * 0.5 * reach * lean + 3 * u * t * t * 0.42 * hang + t**3 * hang
        rings.append(np.stack([edge[:, 0] + out[:, 0] * far, edge[:, 1] - down, edge[:, 2] + out[:, 1] * far], -1))
    # Under the turf, back into the rock
    under = edge[:, 1] - thick if thick else np.full(count, -0.13)
    rings.append(np.stack([edge[:, 0] - out[:, 0] * 0.1, under, edge[:, 2] - out[:, 1] * 0.1], -1))
    before = np.arange(count)
    faces = [T]
    after = np.roll(before, -1)
    start = len(V)
    for ring in rings:
        now = np.arange(count) + start
        start += count
        then = np.roll(now, -1)
        faces += [np.stack([before, after, then], -1), np.stack([before, then, now], -1)]
        before, after = now, then
    if closed:
        faces.append(np.stack([before, after, np.full(count, start)], -1))
        rings.append([[0, -0.13, 0]])
    V = np.concatenate([V, *rings])
    T = np.concatenate(faces)

    # Colours ----------------------------------------------------------------------------------------------------------
    n = np.zeros_like(V)
    face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for i in range(3):
        np.add.at(n, T[:, i], face)
    up = n[:, 1] / np.maximum(np.linalg.norm(n, axis=1), 1e-9)
    x, y, z = V.T
    slow, fine = noise(x, z, seed), noise(x * 3.1, z * 3.1, seed + 1)
    share = y / deck.high.max()
    # One meadow green that drifts a little, so that no edge of a colour shows where the mountain begins
    C = mix(np.broadcast_to(GREEN, V.shape), FOOT, 0.45 + 0.45 * slow)
    C = mix(C, TOP, 0.35 * smooth(0.1, 0.9, fine * 0.6 - slow * 0.5))
    # Worn turf where it is steep. Bare rock is the golem's own, which rises round the rim: he may be of any stone
    top = len(flat)
    bare = smooth(0.3, 0.55, fine * 0.65 + slow * 0.35 + 2.2 * (0.74 - up)) * smooth(0.9, 0.78, up)
    bare[top:] = 0
    C = mix(C, WORN, 0.6 * bare)
    # Down the skirt it stays the same green, for it dives in between boulders that are overgrown; earth where it is torn off
    C[top + 5 * count :] = EARTH
    print(f"{name}: {len(T)} triangles, {len(V)} corners, to {reach.max():.2f} beyond the rim, {hang.max():.2f} down")
    return V, T, C


def shoulder(deck, seed=11):
    """The left one: the neck is at +X, the front at -Z"""
    w, d = deck.columns * deck.cell / 2, deck.rows * deck.cell / 2
    side = lambda n: (np.arange(n) + 0.5) / n * 2 - 1
    a, b = side(deck.columns), side(deck.rows)
    one = lambda t, v: np.full(len(t), float(v))
    # Round the rim, seen from above with X to the right and Z down: clockwise
    u = np.concatenate([np.stack(p, -1) for p in [(a, one(a, -1)), (one(b, 1), b), (-a, one(a, 1)), (one(b, -1), -b)]])
    # The corners of the deck are cut round
    bend = 0.055
    rim = u * [w, d]
    lack = np.stack([np.maximum(np.abs(rim[:, 0]) - (w - bend), 0), np.maximum(np.abs(rim[:, 1]) - (d - bend), 0)], -1)
    far = np.linalg.norm(lack, axis=1)
    pull = np.where(far > bend, bend / np.maximum(far, 1e-9), 1)[:, None]
    rim = np.sign(rim) * (np.minimum(np.abs(rim), [w - bend, d - bend]) + lack * pull)
    # Which way it looks: turning over a few cells at the corners
    p = 9
    out = np.sign(u) * np.abs(u) ** p
    out /= np.linalg.norm(out, axis=1)[:, None]
    s = np.arctan2(u[:, 1], u[:, 0])
    tongues = 0.5 * np.sin(9 * s + 0.6) + 0.35 * np.sin(17 * s + 2) + 0.3 * np.sin(29 * s + 1)
    neck = smooth(0.75, 1, u[:, 0]) * smooth(0.95, 0.7, np.abs(u[:, 1]))
    reach = 0.15 + 0.03 * np.sin(3 * s + 0.4) + 0.035 * np.sin(5 * s + 1) + 0.018 * tongues
    hang = 0.22 + 0.03 * tongues + 0.02 * np.sin(4 * s)
    reach, hang = reach * (1 - 0.3 * neck), hang * (1 - 0.2 * neck)
    return mountain(deck, "LeftShoulder", rim, out, np.minimum(reach, MOST), hang, seed, lambda X, Z: np.ones(X.shape, bool))


def crown(deck, seed=23):
    radius = deck.columns * deck.cell / 2
    s = -np.arange(112) / 112 * 2 * np.pi - np.pi / 2
    out = -np.stack([np.cos(s), np.sin(s)], -1)[::-1]
    s = np.arctan2(out[:, 1], out[:, 0])
    front = smooth(0.45, 0.9, -out[:, 1])  # above the eyes
    rear = smooth(0.2, 0.9, out[:, 1])
    corner = np.abs(np.sin(2 * s)) ** 3  # there the head goes on
    tongues = 0.5 * np.sin(7 * s + 1) + 0.35 * np.sin(13 * s + 2) + 0.3 * np.sin(23 * s)
    reach = 0.12 + 0.06 * corner + 0.03 * np.sin(3 * s + 2) + 0.02 * np.sin(5 * s) + 0.012 * tongues - 0.015 * front
    hang = 0.2 + 0.03 * tongues
    edge = radius - 0.1 * deck.cell  # every middle of a cell that is land
    return mountain(deck, "Crown", out * (radius + 0.004), out, np.minimum(reach, MOST), hang, seed, lambda X, Z: X * X + Z * Z < edge * edge)


def back(deck, name="Back", seed=37, shelf=False):
    """Behind the shoulders, and the shelves in packed rock: its rim follows the outermost cells, whichever there are (GridConfig, Land)"""
    fine, pad = 8, 3
    solid = np.pad(np.kron(deck.land, np.ones((fine, fine))), pad * fine)
    soft = ndimage.gaussian_filter(solid, 0.55 * fine)
    loop = max(measure.find_contours(soft, 0.36), key=len)[:-1]
    place = lambda p: np.stack([(p[:, 1] + 0.5) / fine - pad - deck.columns / 2, (p[:, 0] + 0.5) / fine - pad - deck.rows / 2], -1) * deck.cell
    loop = place(loop)
    # As many places as there are cells along it
    far = np.r_[0, np.cumsum(np.linalg.norm(np.roll(loop, -1, 0) - loop, axis=1))]
    count = int(far[-1] / deck.cell)
    even = np.arange(count) / count * far[-1]
    rim = np.stack([np.interp(even, far, np.r_[loop[:, i], loop[:1, i]]) for i in (0, 1)], -1)
    x, z = rim.T
    if np.sum(x * np.roll(z, -1) - z * np.roll(x, -1)) < 0:  # clockwise, seen from above
        rim = rim[::-1]
    along = sum(np.roll(rim, -i, 0) - np.roll(rim, i, 0) for i in (1, 2, 3))
    out = np.stack([along[:, 1], -along[:, 0]], -1)
    out /= np.linalg.norm(out, axis=1)[:, None]
    s = np.arange(count) / count * 2 * np.pi
    tongues = 0.5 * np.sin(11 * s + 0.6) + 0.35 * np.sin(19 * s + 2) + 0.3 * np.sin(31 * s + 1)
    trunk = smooth(0.4, 0.9, -out[:, 1])  # towards the hollow behind his head and the shoulders
    reach = (0.13 + 0.04 * np.sin(4 * s + 0.4) + 0.03 * np.sin(7 * s + 1) + 0.02 * tongues) * (1 - 0.6 * trunk)
    hang = 0.22 + 0.03 * tongues
    if shelf:  # short: his rock shows between one town and the next
        reach, hang = 0.3 * reach + 0.02, 0.35 * hang + 0.02
    land = np.argwhere(deck.land)
    middles = cKDTree(np.stack([deck.x[land[:, 1]], deck.z[land[:, 0]]], -1))
    inner = lambda X, Z: (middles.query(np.stack([X, Z], -1))[0] < 1e-6)
    return mountain(deck, name, rim, out, reach, hang, seed, inner, 0.12 if shelf else 0.3, not shelf)


# Small shapes, stretched to their size in the game --------------------------------------------------------------------


def sweep(points, colours, stations=((0, -0.5, 0), (0, 0.5, 0))):
    """A profile (across, up), from left to right, drawn along a line of stations (x, z, heading in radians)"""
    P, K = np.array(points, float), np.array(colours, float)
    n, many = len(P), len(stations)
    V = np.concatenate([np.c_[x + P[:, 0] * np.cos(a), P[:, 1], z - P[:, 0] * np.sin(a)] for x, z, a in stations])
    T = []
    for s in range(many - 1):
        for i in range(n - 1):
            if np.abs(P[i] - P[i + 1]).max() > 1e-9:  # two corners in one place part two colours
                a, b = s * n + i, (s + 1) * n + i
                T += [(a, b, a + 1), (a + 1, b, b + 1)]
        T += [(s * n, (s + 1) * n - 1, (s + 1) * n), ((s + 1) * n - 1, (s + 2) * n - 1, (s + 1) * n)]  # the underside
    end = (many - 1) * n
    for i in range(1, n - 1):
        T += [(0, i, i + 1), (end, end + i + 1, end + i)]
    return V, np.array(T), np.concatenate([K] * many)


# A bend turns by 45 degrees towards +X, in cells: two of them make a square corner of a lane (Hills.Paths) round. Its middle
# is the origin, where it goes along +Z. TURN is its radius, LandMeshData.Turn; its ends are TURN * tan(22.5) from the corner.
TURN = 0.853


def bend(steps=4):
    a = np.linspace(-np.pi / 8, np.pi / 8, steps + 1)
    return [(TURN * (1 - np.cos(t)), TURN * np.sin(t), t) for t in a]


def lane():
    """A trodden lane, softly rounded at both sides, 0.84 cells wide. White: the parts give it its colour."""
    half = [(0.42, -0.5), (0.415, 0.12), (0.395, 0.36), (0.365, 0.47), (0.32, 0.5)]
    points = [(-x, y) for x, y in half] + half[::-1]
    return points, [np.ones(3)] * len(points)


SAND, WATER, SHALLOW = rgb(238, 214, 160), rgb(58, 158, 214), rgb(100, 192, 228)


def stream():
    """Water one cell wide between low banks: meadow outside, a little sand inside"""
    brim = mix(GREEN, TOP, np.array(0.6))
    half = [(0.68, -0.5, GREEN), (0.6, 0.1, GREEN), (0.51, 0.42, brim), (0.45, 0.5, brim), (0.4, 0.44, SAND), (0.355, 0.3, SAND)]
    half += [(0.37, 0.37, SHALLOW), (0.29, 0.37, WATER)]
    points = [(-x, y, c) for x, y, c in half] + half[::-1]
    return [p[:2] for p in points], [p[2] for p in points]


def bank():
    """One bank along broad water: meadow that swells up a little and goes down into sand at the water (+X)"""
    brim = mix(GREEN, TOP, np.array(0.6))
    points = [(-0.3, -0.5), (-0.22, 0.1), (-0.13, 0.42), (-0.06, 0.5), (0.0, 0.44), (0.07, 0.1), (0.1, -0.5)]
    return points, [GREEN, GREEN, brim, brim, SAND, SAND, SAND]


KNOLL = {"Knoll": (0, 0), "KnollSide": (0, 1), "KnollCorner": (1, 1)}  # which of its sides run out far: +X and +Z


def knoll(far):
    """What a house on a slope stands on: level on top, a soft brim, and wider downwards; a side that runs out far ends in a
    long foot. Meadow like the ground, with the golem's pale rock looking out of its steep side. The level top is one unit
    wide round the origin; so are the numbers here."""
    around = 28
    s = np.arange(around) / around * 2 * np.pi
    c, d = np.cos(s), np.sin(s)
    #          near, far, how high, how square
    profile = [(0.0, 0.0, 0.5, 8), (0.035, 0.035, 0.475, 7), (0.07, 0.085, 0.37, 6), (0.1, 0.15, 0.17, 5)]
    profile += [(0.125, 0.225, -0.07, 4.4), (0.15, 0.32, -0.3, 3.8), (0.19, 0.45, -0.5, 3.3)]
    rings = []
    for near, wide, high, p in profile:
        r = (np.abs(c) ** p + np.abs(d) ** p) ** (-1 / p)
        lump = 0.022 * np.sin(5 * s + 1 + 2 * high) + 0.018 * np.sin(8 * s + 3 * high) if near else 0  # grown, not turned
        x, z = r * c * (1 + lump), r * d * (1 + lump)
        reach = lambda v, long: np.where(v > 0, v * (0.5 + (wide if long else near)), v * (0.5 + near))
        rings.append(np.stack([reach(x, far[0]), np.full(around, high), reach(z, far[1])], -1))
    V = np.concatenate([[[0, 0.5, 0]], *rings, [[0, -0.5, 0]]])
    T = []
    for i in range(around):
        j = (i + 1) % around
        T.append((0, 1 + j, 1 + i))
        for ring in range(len(profile) - 1):
            a, b = 1 + ring * around, 1 + (ring + 1) * around
            T += [(a + i, a + j, b + j), (a + i, b + j, b + i)]
        last = 1 + (len(profile) - 1) * around
        T.append((len(V) - 1, last + i, last + j))
    x, y, z = V.T
    turn = np.arctan2(z, x)
    C = mix(np.broadcast_to(FOOT, V.shape), GREEN, 0.5 + y)
    C = mix(C, TOP, 0.5 * smooth(0.3, 0.5, y))
    patch = 0.5 + 0.5 * np.sin(3 * turn + 0.4) * np.cos(2 * turn + 5 * y) + 0.25 * np.sin(7 * turn + 2 + 4 * y)
    bare = smooth(0.42, 0.75, patch) * smooth(-0.48, -0.2, y) * smooth(0.44, 0.2, y)
    C = mix(C, mix(np.broadcast_to(ROCK, V.shape), ROCK_DARK, 0.5 - y), 0.8 * bare)
    return V, np.array(T), C


def stone():
    """A boulder that lies in the slope, one unit large: rounded, with moss on its back"""
    n = 12
    rows = np.linspace(0, np.pi, 8)[1:-1]
    ring = np.arange(n) / n * 2 * np.pi
    V = [[0, 1, 0]] + [[np.sin(a) * np.cos(t), np.cos(a), np.sin(a) * np.sin(t)] for a in rows for t in ring] + [[0, -1, 0]]
    V = np.array(V, float)
    # Worn flat on a few sides
    for side, far in (((1, 0.3, 0.2), 0.8), ((-0.8, 0.4, -0.5), 0.78), ((0.1, 0.5, -1), 0.8), ((-0.2, 0.2, 1), 0.74), ((0.3, 1, 0.2), 0.8)):
        side = np.array(side) / np.linalg.norm(side)
        V -= np.maximum(V @ side - far, 0)[:, None] * side * 0.9
    V = V / (V.max(0) - V.min(0))
    T = []
    for i in range(n):
        j = (i + 1) % n
        T.append((0, 1 + j, 1 + i))
        for r in range(len(rows) - 1):
            a, b = 1 + r * n, 1 + (r + 1) * n
            T += [(a + i, a + j, b + j), (a + i, b + j, b + i)]
        T.append((len(V) - 1, 1 + (len(rows) - 1) * n + i, 1 + (len(rows) - 1) * n + j))
    C = mix(np.broadcast_to(ROCK_DARK, V.shape), ROCK, V[:, 1] + 0.6)
    return V, np.array(T), mix(C, GREEN, 0.9 * smooth(0.3, 0.48, V[:, 1] + 0.05 * V[:, 0]))


def main(path):
    dump = json.load(open(path))
    left, right, top = (Deck(dump["Grids"][k], dump["Cell"]) for k in ("LeftShoulder", "RightShoulder", "Crown"))
    assert np.abs(left.high - right.high[:, ::-1]).max() < 1e-6, "the right shoulder is no mirror image of the left one"
    folder = pack.start("LandMountains")
    V, T, C = shoulder(left)
    lines = []

    def write(name, V, T, C, note=""):
        at = pack.write(folder, name, V, T, C)
        size = V.max(0) - V.min(0)
        v = lambda p: "v(" + ", ".join(f"{x:.5g}" for x in p) + ")"
        lines.append(f"\t{name} = {{ At = {v(np.round(at, 5) + 0.0)}, Size = {v(size)} }}, -- {len(T)} triangles{note}")

    write("LeftShoulder", V, T, C)
    write("RightShoulder", V * [-1, 1, 1], T[:, ::-1], C)
    write("Crown", *crown(top))
    write("Back", *back(Deck(dump["Grids"]["Back"], dump["Cell"])))
    for index in (1, 2, 3):
        write(f"BackCliff{index}", *back(Deck(dump["Grids"][f"BackCliff{index}"], dump["Cell"]), f"BackCliff{index}", 40 + index, True))
        left, right = (Deck(dump["Grids"][f"{side}Cliff{index}"], dump["Cell"]) for side in ("Left", "Right"))
        assert np.abs(left.high - right.high[:, ::-1]).max() < 1e-6, f"the right shelf {index} is no mirror image of the left one"
        V, T, C = back(left, f"LeftCliff{index}", 50 + index, True)
        write(f"LeftCliff{index}", V, T, C)
        write(f"RightCliff{index}", V * [-1, 1, 1], T[:, ::-1], C)
    write("Lane", *sweep(*lane()))
    write("Stream", *sweep(*stream()))
    write("StreamBend", *sweep(*stream(), bend()))
    write("Bank", *sweep(*bank()))
    for name, far in KNOLL.items():
        write(name, *knoll(far))
    write("Stone", *stone())
    with open(f"{pack.ROOT}/src/shared/Config/LandMeshData.luau", "w") as out:
        out.write(
            "--!strict\n-- Written by art/land/mountains.py: the meshes of the set LandMountains, in body units from the middle of their deck.\n"
            "-- Lane, Stream and Bank are as wide as they are here in cells, one unit high and long; the level top of a knoll is one unit wide.\n"
            "local v = Vector3.new\n\nexport type Mesh = { At: Vector3, Size: Vector3 }\n\n"
            "local LandMeshData: { [string]: Mesh } = {\n" + "\n".join(lines) + "\n}\n\nreturn table.freeze(LandMeshData)\n"
        )


main(sys.argv[1])
