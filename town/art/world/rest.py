"""Giants' Rest: golems who lay down a thousand years ago, in pieces that Places/RestGiants puts together, and what lies about them."""
# set: WorldRest
from model import *

ROUGH = "Head Chest Hips Forearm Knee Hand HandLeft Foot Ribs Face Menhir RuneStone RuneRing Slab Kerb Palm Finger Singer Conductor Cairn".split()  # rough stone in the game (Plaster), the rest is smooth

CHALK, CHALK_TOP, CHALK_LOW = "#e2dcca", "#f6f1e2", "#b9b19c"
STRAW, STRAW_LOW = "#dcb765", "#a07c3e"
WAX, FLAME = "#fbf3dc", "#ffd98a"
CLAY, CLAY_LOW = "#d9875c", "#a55c3c"
WHITE = "#ffffff"


def fitted(m, parts, voxel, size, each=22, core=90, deep=0.16, gap=0.05, bulge=0.05, seed=0, mossy=0.62, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, joint=MOSS_LOW):
    """Shapes grown together and laid out in boulders that fit, like the golem's chest: every stone is a cushion of about `each`
    triangles with its rim sunk in, and moss lies between them. Returns the whole skin."""
    skin = fused(parts, voxel, 2) if len(parts) > 1 else fine(parts[0], voxel)
    a, b, c = (skin.V[skin.T[:, i]] for i in range(3))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / 2
    count = max(5, int(area / (size * size)))
    rng = np.random.default_rng(seed)
    seeds = [skin.V[rng.integers(len(skin.V))]]
    for _ in range(count - 1):  # each far from the others, but not too evenly
        far = cKDTree(np.array(seeds)).query(skin.V)[0] * rng.uniform(0.6, 1, len(skin.V))
        seeds.append(skin.V[far.argmax()])
    seeds = np.array(seeds)
    for _ in range(2):
        index = cKDTree(seeds).query(skin.V)[1]
        seeds = np.array([skin.V[index == i].mean(0) if (index == i).any() else seeds[i] for i in range(count)])
    dist = np.linalg.norm(skin.V[:, None] - seeds[None], axis=2)
    least = dist.min(1)
    patches, sunk = [], []
    for i in range(count):
        near = dist[:, i] - least < 4 * voxel
        faces = skin.T[near[skin.T].any(1)]
        if len(faces) < 4:
            continue
        used, inverse = np.unique(faces, return_inverse=True)
        bm = bmesh.new()
        corners = [bm.verts.new(p) for p in skin.V[used]]
        for f in inverse.reshape(-1, 3):
            bm.faces.new([corners[k] for k in f])
        planes = []
        for j in np.argsort(np.linalg.norm(seeds - seeds[i], axis=1))[1:16]:
            way = seeds[j] - seeds[i]
            long = np.linalg.norm(way)
            if long < 1e-6:
                continue
            way /= long
            at = seeds[i] + way * (long - gap * size) / 2
            planes.append((at, way))
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=at, plane_no=way, clear_outer=True)
        if len(bm.faces) < 3:
            bm.free()
            continue
        patch = _patch(bm)
        inner = np.min([(at - patch.V) @ way for at, way in planes], axis=0) / (0.24 * size)
        rim = (1 - np.clip(inner, 0, 1)) ** 2
        patch.V = patch.V + patch.normals() * (rng.uniform(-1, 1) * bulge * size - deep * size * rim)[:, None]
        patches.append(patch)
        sunk.append(rim)
    under = skin.copy()
    under.V = skin.V - skin.normals() * deep * size * 0.8
    m.add(under, joint, tris=core, top=MOSS, sharp=80)
    whole = paint(merged(*patches), colour, top=top, low=low, moss=MOSS_TOP, joint=np.concatenate(sunk) ** 1.5 * 0.55, mossy=mossy, sharp=48, seed=seed)
    mean, at = len(whole.V) / len(patches), 0
    for patch in patches:
        n = len(patch.V)
        patch.C, patch.S = whole.C[at : at + n] * rng.uniform(0.94, 1.06), whole.S[at : at + n]
        at += n
        m.parts.append(lighter(patch, max(8, int(each * (n / mean) ** 0.6))))
    return skin


def _patch(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = Mesh([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def lump(m, at, size, seed, tris=50, turn=(0, 0, 0), colour=ROCK, mossy=0.8, cuts=14):
    """One boulder of its own"""
    stone = rock((0, 0, 0), size, seed, cuts=cuts, detail=3, rough=0.03).moved(at, turn)
    m.add(stone, colour, tris=tris, top=ROCK_TOP, low=ROCK_LOW if colour == ROCK else None, moss=MOSS_TOP, mossy=mossy, sharp=48, seed=seed)
    return stone


def reach(skin, a, b, axis, r):
    """How far along `axis` the skin reaches near the two other coordinates a, b"""
    i, j = [k for k in range(3) if k != axis]
    near = np.hypot(skin.V[:, i] - a, skin.V[:, j] - b) < r
    return skin.V[near, axis].max() if near.any() else 0.0


def drawn(m, skin, points, r, axis=1, colour=CRACK):
    """A dark line carved into the skin: closed eyes, a mouth. points: the two coordinates that are not `axis`"""
    P = []
    for a, b in points:
        p = [a, b]
        p.insert(axis, reach(skin, a, b, axis, r * 2.5) - r * 0.45)
        P.append(p)
    m.add(tube(curve(P, 9), [r * 0.5] + [r] * 7 + [r * 0.5], 5), colour, patchy=0, sharp=80)


def cushion(m, at, r, seed=0, tris=60, lumps=0):
    """A soft dome of moss"""
    dome = rough_(ball(r=1, detail=3), 0.6, 0.3, seed)
    dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.35)
    m.add(dome.moved(at, size=r), MOSS, tris=tris, top=MOSS_TOP, low=MOSS_LOW, sharp=88)


def candle(m, at, tall, r=0.45):
    m.add(drum(at, r, tall, r * 0.85, sides=6), WAX, low="#b9ab8c", sharp=80)
    m.glow(lathe([(0, 0), (r * 0.75, r * 0.7), (0, r * 2.4)], (at[0], at[1], at[2] + tall), 5), FLAME)


# ---- the sleepers, 20 studs to one body unit. Every piece has its middle where the pose has its joint.


def Head(m):
    """Asleep: heavy brow, closed eyes, a quiet smile. 0,0,0 is the middle of the head, the face looks to the front"""
    fitted(m, [rock((0, -2, 1), (29, 25, 28), 1, cuts=20), rock((0, -1, 10), (31, 28, 11), 2), rock((0, -1, -15), (17, 16, 10), 6)], 1.0, 11, each=20, core=70, seed=3)
    face = fused([rock((0, 9, -2), (26, 13, 18), 3), rock((0, 13.5, -9.6), (19, 10, 9), 4), ball((-9.6, 11.6, -3.4), (4.6, 4, 4), 2), ball((9.6, 11.6, -3.4), (4.6, 4, 4), 2)], 0.7, 3)
    m.add(face, ROCK, tris=230, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.93, sharp=60)
    lump(m, (0, 17.2, 2.8), (6.4, 7.6, 11), 5, 56, (-10, 0, 0), mossy=2)
    m.add(ball((0, 19.4, -1.2), (4.4, 3, 2.8), 2), ROCK, tris=50, top=ROCK_TOP, low=ROCK_LOW, sharp=80)
    for s in (-1, 1):
        lump(m, (s * 8, 13.4, 11.0), (16, 11, 6.6), 7 + s, 54, (4, s * 7, -s * 7))  # brow
        lid = ball((s * 7.6, 13.2, 4.2), (5.2, 4.2, 4.4), 3)
        m.add(lid, ROCK_TOP, tris=64, low=ROCK, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(200, 340, 9))
        lash = np.stack([s * 7.6 + 5.0 * np.cos(a), 13.5 + 3.4 * np.sqrt(np.maximum(1 - (np.cos(a) * 0.9) ** 2 - 0.12, 0)) + 0.5, 4.6 + 3.0 * np.sin(a)], -1)
        m.add(tube(lash, [0.35, 0.6, 0.72, 0.78, 0.8, 0.78, 0.72, 0.6, 0.35], 4), CRACK, tris=48, patchy=0, sharp=88)
        lump(m, (s * 15.4, -1, 0.5), (4.6, 9, 11), 11 + s, 34)  # ear
    P = []
    for x, z in ((-6.6, -6.0), (-4, -7.4), (0, -8.0), (4, -7.4), (6.6, -6.0)):
        P.append((x, reach(face, x, z, 1, 1.6) - 0.15, z))
    m.add(tube(curve(P, 8), [0.35, 0.6, 0.7, 0.75, 0.75, 0.7, 0.6, 0.35], 4), CRACK, patchy=0, sharp=88)
    # moss where hair would be, some of it over one brow
    cushion(m, (-1, -3, 14.2), (13.5, 12.5, 2.6), 4, tris=100)
    cushion(m, (9.5, 8, 13.4), (6, 6.5, 1.9), 6, tris=44)
    m.tris = 1130


def Chest(m):
    """Chest and shoulders as a mound; 0,0,0 is the middle of the ribs, shoulders at 1.42 units to the sides"""
    parts = [
        rock((0, 0, 2), (52, 33, 31), 1, cuts=22),
        rock((0, -9, 4), (42, 18, 26), 2),  # back
        rock((0, 1, 17.5), (21, 19, 12), 3),  # neck
        rock((0, 0, -14), (38, 28, 22), 4),  # belly
        rock((0, 2, -27), (36, 26, 16), 5),
    ]
    for s in (-1, 1):
        parts.append(rock((s * 28.4, 0, 8.4), (27, 27, 26), 6 + s, cuts=18))  # shoulder
        parts.append(rock((s * 14, -1, 15), (22, 23, 11), 8 + s))
        parts.append(rock((s * 12.6, 14.5, 4.4), (23, 7.5, 19), 10 + s, detail=2).moved(turn=(0, 0, -s * 5)))  # breast plate
    fitted(m, parts, 1.6, 15.5, each=22, core=150, seed=5, mossy=0.6)
    cushion(m, (-27, -1, 19.4), (12, 12, 2.6), 3, tris=60)
    cushion(m, (25, -5, 19.4), (9, 10, 2.4), 5, tris=50)
    m.tris = 960


def Hips(m):
    """What he sits on; 0,0,0 is between the hips"""
    parts = [rock((0, 0, -1), (42, 28, 21), 1), rock((0, 1, 8), (37, 28, 14), 2)]
    for s in (-1, 1):
        parts.append(rock((s * 12.6, 3, -3), (20, 22, 19), 3 + s))
    fitted(m, parts, 1.4, 14.5, each=20, core=60, seed=2, mossy=0.7)
    m.tris = 400


def Forearm(m):
    """One length of arm or leg: from 0,0,0 up to 0,0,28 and 16 thick. Stretched to fit between two joints."""
    parts = [rock((0, 0, 4.5), (17.5, 17, 14), 1), rock((0.6, -0.4, 14), (15, 15.5, 14), 2), rock((-0.3, 0.3, 23.5), (17.5, 17, 14), 3)]
    # Nobody knows which side of it will be up: the moss sits in the joints
    fitted(m, parts, 1.0, 10.5, each=17, core=36, seed=4, mossy=2, low=ROCK, deep=0.14)
    m.shaded = 0.3
    m.tris = 250


def Knee(m):
    """A knee, an elbow or a shoulder that looks out of the grass with moss on it; 23 thick, 0,0,0 is its middle"""
    fitted(m, [rock((0, 0, 0), (23, 23, 22), 5, cuts=18), rock((3, 2, -5), (17, 17, 12), 6)], 1.1, 13, each=17, core=24, seed=6, mossy=0.7)
    cushion(m, (-1, 0, 9.8), (8.5, 8, 2.0), 2, tris=36)
    m.tris = 200


def Hand(m):
    """An open right hand, palm up, fingers to the front and a little curled; 0,0,0 is the wrist"""
    fitted(m, [rock((0, 9, 0), (24, 20, 10), 1, cuts=18), rock((0, -3, 0.5), (16, 11, 11), 4), rock((8.5, 6, 2.2), (9, 13, 8), 3)], 0.8, 9.2, each=18, core=40, seed=7, mossy=0.93)
    for i, x in enumerate((-8.7, -2.9, 2.9, 8.6)):
        long = (0.86, 1.05, 1.1, 0.95)[i]
        for k, (y, z, r, tilt) in enumerate(((20.2, 0.4, 3.5, 6), (27.4, 2.8, 3.2, 28), (32.4, 8.2, 2.8, 62))):
            lump(m, (x * (1 + 0.05 * k), 18 + (y - 18) * long, z), (r * 1.95, 11.8 * long, r * 2.0), i * 3 + k, 24, (tilt, 0, 0), mossy=2)
    for k, (at, way) in enumerate((((13.2, 9, 2.6), (12, 0, -42)), ((18, 14.8, 5.4), (32, 0, -22)))):
        lump(m, at, (7 - k, 12.5 - k, 7 - k), 20 + k, 30, way, mossy=2)
    cushion(m, (-4, 5, 4.4), (5, 4.4, 1.5), 3, tris=30)
    m.tris = 390  # two of them have to fit into the set


def HandLeft(m):
    """The same hand with its thumb on the other side"""
    Hand(m)
    m.parts = [part.moved(size=(-1, 1, 1)) for part in m.parts]


def Foot(m):
    """A foot flat on the ground, three toes to the front; 0,0,0 is the ankle, the sole lies 7.6 below"""
    fitted(m, [rock((0, 4, -2.2), (22, 27, 11), 1, cuts=18), rock((0, -2, 3), (17, 17, 14), 2)], 1.0, 11, each=17, core=30, seed=9, mossy=0.72)
    for i, x in enumerate((-7.4, 0, 7.4)):
        lump(m, (x, 18.6 - abs(x) * 0.25, -3.4), (8.2, 12, 8.6), 4 + i, 34, mossy=0.9)
    m.tris = 330


def Ribs(m):
    """One pair of the Eldest's ribs with its piece of spine: 96 high, 92 wide inside, the spine runs to front and back"""
    high, wide = 96, 46
    for s in (-1, 1):
        way = [(s * wide * 0.98, 0, -8), (s * wide * 1.1, 0, high * 0.36), (s * wide * 0.94, 0, high * 0.7), (s * wide * 0.52, 0, high * 0.93), (0, 0, high)]
        P = curve(way, 9)
        for k in range(8):  # stone upon stone, thinner towards the ridge
            a, b = P[k], P[k + 1]
            d = b - a
            tilt = math.degrees(math.atan2(d[0], d[2]))
            thick = 15 - k * 0.6
            stone = rock((0, 0, 0), (thick, thick, np.linalg.norm(d) * 1.42), k + 10 * (s + 1), cuts=14, rough=0.03).moved((a + b) / 2, (0, tilt, 0))
            m.add(stone, ROCK_TOP if k % 3 == 1 else ROCK, tris=36, top=ROCK_TOP, low=ROCK_LOW if k < 2 else None, moss=MOSS_TOP, mossy=0.66, sharp=48, seed=k)
        cushion(m, (s * wide * 1.0, 0, 0), (13, 12, 5), 3 + s, tris=40)
    for k, y in enumerate((-17, 0, 17)):  # the bones of his back
        lump(m, (0.6 * (-1) ** k, y, high + (1.6 if k == 1 else 0)), (17 if k == 1 else 14, 18, 16), k + 2, 60, mossy=0.6)
        m.add(tube([(0, y - 9, high - 1), (0, y + 9, high - 1)], 4, 6), MOSS_LOW, sharp=80)
    for x, y, long in ((1.5, -15, 15), (-2, 4, 21), (2.5, 17, 11)):  # moss hangs from it, high over everybody's head
        strand = tube(curve([(x, y, high - 5), (x * 1.3, y + 0.6, high - 5 - long * 0.6), (x * 0.8, y - 0.4, high - 5 - long)], 4), [1.5, 1.8, 1.5, 0.4], 5)
        m.add(strand, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    m.shaded = 0.35
    m.tris = 760


def Face(m):
    """The Eldest's face in the grass, 66 wide and 84 long, the chin towards the back, low enough to walk up on"""
    fitted(m, [rock((0, 4, -9), (66, 84, 31), 1, cuts=24)], 2.0, 23, each=20, core=80, deep=0.1, seed=8, mossy=2)
    base = rock((0, 2, -7.4), (50, 68, 30), 1, cuts=24)
    m.add(base, ROCK, tris=90, top=ROCK_TOP, sharp=60)
    lump(m, (0, 4, 9), (13, 30, 13), 3, 60, (-9, 0, 0), mossy=2)  # nose
    m.add(ball((0, -9.5, 8.6), (9, 6, 5), 2), ROCK, tris=60, top=ROCK_TOP, low=ROCK_LOW, sharp=80)
    lump(m, (0, -31, 3), (40, 16, 12), 4, 60, mossy=0.95)  # chin
    for s in (-1, 1):
        lump(m, (s * 17.5, 22, 7.4), (33, 14, 9.5), 2 + s, 60, (-5, 0, -s * 7), mossy=0.95)  # brow
        m.add(ball((s * 18, 8.6, 5.2), (11, 7.4, 5.4), 3), ROCK_TOP, tris=70, low=ROCK, patchy=0.05, sharp=88)  # lid
        a = np.radians(np.linspace(196, 344, 9))
        P = np.stack([s * 18 + 11.2 * np.cos(a), 9.4 + 7.4 * np.sin(a), np.full(9, 7.2)], -1)
        m.add(tube(P, [0.6, 1.1, 1.4, 1.5, 1.5, 1.5, 1.4, 1.1, 0.6], 4), CRACK, tris=48, patchy=0, sharp=88)
        lump(m, (s * 22, -12, 3.4), (20, 22, 10), 6 + s, 50, mossy=2)  # cheek
    lips = lump(m, (0, -18.5, 3), (31, 14, 10), 12, 44, mossy=2)
    P = curve([(x, y, reach(lips, x, y, 2, 1.5) + 0.3) for x, y in ((-12, -15), (-7, -17.4), (0, -18.4), (7, -17.4), (12, -15))], 8)
    m.add(tube(P, [0.8, 1.3, 1.5, 1.6, 1.6, 1.5, 1.3, 0.8], 4), CRACK, patchy=0, sharp=88)
    # moss for hair and for a beard
    for at, r, seed in (((-20, 36, 4.6), (16, 11, 4.6), 1), ((6, 40, 5), (17, 10, 5), 2), ((27, 31, 4), (10, 10, 4.4), 3), ((-6, -39, 2), (17, 7, 4), 4)):
        cushion(m, at, r, seed, tris=46)
    m.tris = 980


# ---- stones


def Menhir(m):
    """A standing stone 18 tall, deep in the ground, a little crooked, with moss on its head"""
    body = [rock((0, 0, 5), (7.0, 4.4, 20), 2, cuts=14), rock((0.4, 0, 13.5), (5.6, 3.8, 10), 5), rock((0, 0, -1), (8, 5.2, 6), 8)]
    fitted(m, [bent(fused(body, 0.5, 2), 1.1, 18)], 0.55, 5.6, each=15, core=30, seed=3, mossy=0.7, deep=0.11)
    cushion(m, (1.1, 0, 18.0), (2.5, 1.7, 0.7), 3, tris=30)
    m.tris = 230


def RuneStone(m):
    """A broad standing stone 20 tall and 11 wide on a round of paving, looking to the front; the rune is set into it 11 up"""
    fitted(m, [rock((0, 0, 8.4), (12.4, 6.2, 23), 4, cuts=20)], 0.7, 7.4, each=17, core=40, seed=12, mossy=0.62, deep=0.1)
    plate = lathe([(0, 1.4), (4.6, 1.4), (4.9, 2.6), (4.2, 3.0), (0, 3.0)], sides=14, turn=(-90, 0, 0)).moved((0, 0, 11))
    m.add(plate, ROCK_TOP, low=ROCK, sharp=40)
    for i in range(7):
        a = i * math.tau / 7 + 0.2
        lump(m, (7.2 * math.cos(a), 6.2 * math.sin(a), -0.3), (6.4, 6, 2.2), i + 40, 14, (0, 0, math.degrees(a)), mossy=0.97)
    cushion(m, (0.2, 0, 19.2), (4.6, 2.4, 0.9), 3, tris=40)
    m.tris = 340


def RuneRing(m):
    """The ring of a rune, 7.2 wide, flat to the front, white: the game gives it its colour"""
    a = np.radians(np.linspace(0, 360, 13))
    ring = tube(np.stack([3.2 * np.cos(a), np.zeros(13), 3.2 * np.sin(a)], -1), 0.4, 3, close=False)
    m.add(ring, WHITE, patchy=0, sharp=40)
    m.shaded = 0
    m.tris = 130


def RuneSign(m):
    """What stands in the ring: a sleeping eye over a stem, 5 high, white"""
    a = np.radians(np.linspace(200, 340, 6))
    m.add(tube(np.stack([1.9 * np.cos(a), np.zeros(6), 1.6 + 1.7 * np.sin(a)], -1), 0.34, 3), WHITE, patchy=0, sharp=40)
    m.add(tube([(0, 0, 2.3), (0, 0, -2.4)], 0.36, 3), WHITE, patchy=0, sharp=40)
    m.add(tube([(-1.1, 0, -1.5), (0, 0, -0.5), (1.1, 0, -1.5)], 0.32, 3), WHITE, patchy=0, sharp=40)
    m.shaded = 0
    m.tris = 90


def Slab(m):
    """A flat stone 10 wide, 10 long and 2 thick; 0,0,0 is its middle"""
    m.add(rock((0, 0, 0), (10, 10, 2.2), 15, cuts=12, rough=0.02), ROCK, tris=70, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.985, sharp=40)
    m.tris = 70


def Gem(m):
    """A round smooth stone 2 thick, white; 0,0,0 is its middle"""
    m.add(rock((0, 0, 0), (2, 2, 1.9), 3, cuts=10, rough=0.02), WHITE, tris=64, low="#d8d2c4", patchy=0.04, sharp=60)
    m.shaded = 0.15
    m.tris = 64


def Soil(m):
    """Loose earth, 28 wide and a little higher in the middle, white"""
    bed = rough_(ball(r=1, detail=3), 0.3, 0.1, 5)
    bed.V[:, 2] = np.maximum(bed.V[:, 2], -0.3)
    m.add(bed.moved(size=(14, 14, 1.5)), WHITE, tris=110, low="#cfc6b8", patchy=0.2, sharp=70)
    m.shaded = 0.1
    m.tris = 110


def Kerb(m):
    """A ring of ten stones, 27 wide inside"""
    for i in range(10):
        a = i * math.tau / 10 + 0.06 * math.sin(i * 2.3)
        lump(m, (15.6 * math.cos(a), 15.6 * math.sin(a), 0.9 + 0.3 * math.sin(i * 1.7)), (4.2, 9.6, 4.4 + math.sin(i * 2.9)), i + 60, 22, (0, 4 * math.sin(i), math.degrees(a)), mossy=0.9)
    m.tris = 190


def Palm(m):
    """The sleeper's hand of the gatherer, without its fingertips: palm up, 20 wide, fingers to the front, 0,0,0 on the ground under it"""
    fitted(m, [rock((0, 0, 0.8), (21, 23, 6), 1, cuts=18), rock((0, -14, 0.2), (15, 14, 6), 2)], 0.8, 9.5, each=18, core=30, seed=5, mossy=2)
    for i in range(4):
        long = 9 if i in (0, 3) else 11
        lump(m, ((i - 1.5) * 5.2, 9.6 + long / 2, 2.0), (4.9, long + 1.5, 4.6), i + 30, 26, (17, 0, 0), mossy=2)
    lump(m, (12.6, 1.5, 2.2), (5.2, 11, 5), 36, 28, (12, 0, -34), mossy=2)
    m.tris = 300


def Finger(m):
    """A fingertip 7.5 long to the front; 0,0,0 is its middle"""
    lump(m, (0, 0, 0), (4.5, 8.6, 4), 38, 40, mossy=2)
    m.tris = 40


def Singer(m):
    """One of the singing stones, 15 tall and 6 wide: eyes shut, mouth wide open to the front; the band of its note glows"""
    skin = fine(bent(rock((0, 0, 6.5), (6.8, 4.8, 17.5), 21, cuts=16), 0.5, 15), 0.4)
    m.add(skin, ROCK, tris=130, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.7, sharp=48)
    at = lambda x, z: reach(skin, x, z, 1, 0.6)
    m.add(ball((0, at(0, 7.6) - 0.1, 7.6), (1.35, 0.4, 1.7), 2), CRACK, tris=44, patchy=0, sharp=88)
    m.add(ball((0, at(0, 6.8) + 0.12, 6.7), (0.8, 0.3, 0.6), 1), "#e2877a", tris=24, patchy=0, sharp=88)
    for s in (-1, 1):
        P = [(s * 0.7, at(s * 0.7, 10.6), 10.6), (s * 1.4, at(s * 1.4, 11.2), 11.2), (s * 2.1, at(s * 2.1, 10.6), 10.6)]
        m.add(tube(P, 0.24, 4), CRACK, patchy=0, sharp=88)
    lump(m, (0, at(0, 9.6), 9.7), (1.2, 1.2, 1.7), 5, 18, mossy=2)
    cushion(m, (0.5, 0, 14.9), (2.4, 1.8, 0.8), 3, tris=36)
    a = np.radians(np.linspace(0, 360, 13))
    m.glow(tube(np.stack([3.45 * np.cos(a), 2.5 * np.sin(a), 2.2 + 0.1 * np.sin(a * 3)], -1), 0.28, 3, close=False), WHITE)
    m.tris = 230


def Conductor(m):
    """A small stone, 7 tall, with both arms up and a baton, on a flat stone"""
    lump(m, (0, 0, 0.3), (6.6, 6.4, 1.8), 50, 26, mossy=0.97)
    lump(m, (0, 0, 3.7), (3.0, 2.6, 5.8), 51, 40, mossy=0.75)
    for s in (-1, 1):
        m.add(tube(curve([(s * 1.1, 0, 4.2), (s * 2.6, 0.5, 4.8), (s * 3.5, 1.1, 6.9)], 4), [0.45, 0.42, 0.4, 0.46], 5), ROCK, top=ROCK_TOP, sharp=60)
        m.add(box((s * 0.6, 1.25, 4.9), (0.35, 0.2, 0.7), 0), CRACK, patchy=0)
    m.add(tube([(3.5, 1.1, 6.9), (4.8, 2.4, 9.2)], [0.16, 0.08], 4), BARK, patchy=0)
    cushion(m, (0, 0, 6.5), (1.3, 1.2, 0.6), 2, tris=20)
    m.tris = 150


def Cairn(m):
    """Flat stones on each other, 9 wide, and a candle that somebody still lights"""
    z = -0.6
    for i, (wide, tall) in enumerate(((9, 3.1), (7.2, 2.7), (5.3, 3.0), (3.4, 2.4))):
        colour = (ROCK, CHALK, ROCK_TOP, CHALK)[i]
        slab = rock((0.3 * math.sin(i * 2.1), 0.3 * math.cos(i * 1.7), z + tall / 2), (wide, wide * 0.82, tall * 1.12), i + 3, cuts=12, detail=3).moved(turn=(3 * math.sin(i), 4 * math.cos(i * 2), i * 50))
        m.add(slab, colour, tris=30, top=ROCK_TOP if i % 2 == 0 else CHALK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.8, sharp=50, seed=i)
        z += tall * 0.93
    cushion(m, (0.2, 0.2, z + 0.1), (1.4, 1.2, 0.5), 2, tris=24, lumps=4)
    candle(m, (7.0, -4.2, -0.2), 1.9, 0.5)
    m.tris = 190


def Chalk(m):
    """Smooth pale boulders that lie together like sheep; the biggest is 16 wide"""
    spots = (((0, 0, 2.2), (16, 13.5, 11), 1), ((12.5, 5, 0.8), (9.5, 8.5, 6.6), 2), ((-6, 11.5, 0.6), (8, 7, 5.6), 3), ((-12.5, -5.5, 0.2), (6, 5.4, 4.2), 4))
    for at, size, seed in spots:
        stone = rock(at, size, seed + 20, cuts=9, rough=0.03)
        m.add(stone, CHALK, tris=48, top=CHALK_TOP, low=CHALK_LOW, moss=MOSS_TOP, mossy=0.9, sharp=70, seed=seed)
    cushion(m, (-1.5, 1, 7.6), (4.2, 3.4, 1.0), 5, tris=30, lumps=5)
    m.tris = 220


# ---- what grows, nests and is brought


def MossBank(m):
    """Where the land has come up round a sleeper: a soft bank of moss, 40 wide and 7 high"""
    bank = rough_(ball(r=1, detail=3), 0.8, 0.22, 3).moved((0, 0, 0.6), size=(20, 17, 6.6))
    bank.V[:, 2] = np.maximum(bank.V[:, 2], -1.5)
    m.add(bank, MOSS, tris=110, top=MOSS_TOP, low=MOSS_LOW, sharp=88)
    m.shaded = 0.35
    m.tris = 110


def Nest(m):
    """A nest of straw, 5 wide, a white bird asleep in it and two eggs beside her"""
    ring = lathe([(0, 0), (2.1, 0), (2.7, 0.9), (2.4, 1.8), (1.7, 1.5), (1.3, 0.9), (0, 0.8)], sides=9)
    m.add(rough_(ring, 0.6, 0.16, 2), STRAW, top="#dcc287", low=STRAW_LOW, sharp=60)
    bird = fused([ball((0, -0.3, 1.9), (1.25, 1.6, 1.1), 2), ball((0, 0.9, 2.7), 0.72, 2), ball((0, -1.7, 2.1), (0.7, 0.9, 0.35), 1)], 0.16, 1)
    m.add(bird, "#f4f1e8", tris=90, top="#ffffff", low="#dcd8cc", sharp=88)
    m.add(drum((0, 1.5, 2.6), 0.2, 0.55, 0, sides=5, turn=(-80, 0, 0)), "#ff9d3c", patchy=0)
    for x in (-1.1, 1.2):
        m.add(ball((x, 0.5, 1.25), (0.42, 0.42, 0.55), 1), "#b3d3e0", patchy=0, sharp=88)
    m.shaded = 0.4
    m.tris = 200


def ladder(m, at, tall, lean):
    for x in (-0.55, 0.55):
        m.add(box((x, 0, tall / 2), (0.2, 0.2, tall), 0.04), "#9b7a4d", low="#5f4427", sharp=30)
    for i in range(int(tall / 1.1)):
        m.add(box((0, 0, 0.8 + i * 1.1), (1.1, 0.16, 0.16), 0), "#a88656", sharp=30)
    for part in m.parts[-(2 + int(tall / 1.1)) :]:
        part.V = part.V @ rotation(-lean, 0, 0).T + np.asarray(at, float)


def Offering(m):
    """What the tiny people bring a sleeper: a flat stone 7 wide, candles, a bowl of berries, a ladder far too short"""
    m.add(rock((0, 0, 0.3), (7, 4.6, 1.0), 4, cuts=10, detail=2), ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.93, sharp=45)
    candle(m, (-2.2, -0.2, 0.7), 1.3)
    candle(m, (2.2, 0.9, 0.7), 2.2)
    m.add(lathe([(0, 0.7), (0.8, 0.7), (1.15, 1.25), (0.9, 1.2), (0, 1.0)], sides=8), CLAY, low=CLAY_LOW, sharp=60)
    for i in range(4):
        m.add(ball((0.4 * math.cos(i * 1.7), 0.4 * math.sin(i * 1.7), 1.25 + 0.12 * (i % 2)), 0.34, 1), "#b8475a", patchy=0, sharp=88)
    ladder(m, (4.6, 0, 0), 6.8, 22)
    m.tris = 190


def Bowl(m):
    """A bowl of clay for a golem's hand, 1.5 wide; 0,0,0 is its middle"""
    m.add(lathe([(0, -0.3), (0.4, -0.3), (0.72, 0.1), (0.78, 0.55), (0.66, 0.55), (0.6, 0.2), (0, 0.1)], sides=9), CLAY, low=CLAY_LOW, sharp=60)
    m.tris = 90


def Candles(m):
    """Five candles in a row 11 long, as the tiny people set them"""
    for i in range(5):
        candle(m, (i * 2.6 - 5.2, ((i * 5) % 4) * 0.5 - 0.7, 0), 1.3 + (i % 3) * 0.6, 0.5)
    m.tris = 60


def Urn(m):
    """A giant's garden urn, fallen over and half in the ground, 15 long, dark soil in its mouth to +X"""
    pot = lathe([(0, -7.5), (4.2, -7.5), (6.6, -4), (7.2, 0.5), (6, 4.6), (5.2, 6), (6.6, 7.4), (6.6, 8), (5.2, 8)], sides=12)
    inside = lathe([(5.2, 8), (4.6, 6.6), (0, 6.2)], sides=12)
    turned = lambda s: s.moved((0, 0, 3.4), (0, 83, 0))
    m.add(rough_(turned(pot), 4, 0.25, 1), CLAY, top="#cf987a", low=CLAY_LOW, moss=MOSS_TOP, mossy=0.9, sharp=50)
    m.add(turned(inside), "#4a3930", patchy=0.05, sharp=60)
    cushion(m, (11, 0, 0.6), (4.5, 5, 1.6), 2, tris=40, lumps=5)
    m.tris = 230


def Mist(m):
    """Flowers so fine and pale that a hollow full of them looks like mist, 36 wide; their hearts glow at night"""
    haze = rough_(ball(r=1, detail=3), 0.4, 0.2, 7).moved((0, 0, 1.0), size=(18, 16, 1.7))
    haze.V[:, 2] = np.maximum(haze.V[:, 2], 0.1)
    m.add(haze, "#d6e0f4", tris=120, top="#eef2ff", low="#c6d4f2", sharp=88, patchy=0.05)
    for x, y, r in ((-6, 3, 0.9), (5, -5, 1.1), (9, 6, 0.8), (-2, -8, 0.7)):
        m.glow(ball((x, y, 2.9), r, 1), "#e6eeff")
    m.shaded = 0.2
    m.tris = 110
