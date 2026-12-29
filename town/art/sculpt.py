"""Sculpting for You Are the Town: shapes are joined softly in a field of distances, broken into fitted stones if wanted, turned
into a mesh, made light, and painted on their corners. The game builds them without any upload (Shared/MeshKit).

    from sculpt import Sculpt, export, rgb, mix, sm          (python3 art/deep/<file>.py, from the town folder)

    s = Sculpt((-8, 0, -8), (8, 14, 8), vox=0.4)             a box of space in studs: X right, Y up, -Z is the front
    s.ell((0, 5, 0), (6, 5, 7))                               an egg: middle, three radii
    s.cap((3, 3, 0), (5, 0, -1), 1.6, 1.1)                    a limb from a to b with a radius at each end
    s.box((0, 9, -5), (3, 2, 1), r=0.8, rot=(-10, 0, 0))      a rounded box: middle, half sizes; rot in degrees
    s.ell(..., cut=True)                                      the same shapes carve when cut=True; k is how softly they join
    s.rocks(size=5)                                           everything becomes fitted boulders with joints
    s.lumps(0.3, 3)                                           gentle unevenness
    m = s.mesh(tris=700, paint=stone(rgb(150, 150, 140)))     see `stone` and `skin` for painting, or write your own
    export("MossyWallA", m, pivot=(0, 0, 0))                  writes src/shared/Meshes/MossyWallA.luau

A painter gets `c` with c.P (places), c.N (normals), c.up (N's Y), c.ao (0 dark .. 1 open), c.gap (1 in a joint between
boulders), c.tone (-1..1, the same all over one boulder), c.w (slow noise -1..1), and returns colours 0..1 for every corner.
The part's own Color multiplies them in the game: paint grey rock pale and it takes every level's tint.
"""
from __future__ import annotations

import base64
import json
import math
import os
import re
import sys
from pathlib import Path

import fast_simplification
import numpy as np
from scipy import ndimage as ND
from scipy.spatial import cKDTree
from skimage import measure

TOWN = Path(__file__).resolve().parent.parent
SCULPTED = TOWN / "src" / "shared" / "Sculpted"
sys.path.insert(0, str(TOWN / "art"))


def rgb(r, g, b):
    return np.array([r, g, b], np.float32) / 255


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    t = np.clip(np.asarray(t, np.float32), 0, 1)
    if a.ndim == 1:
        a = np.broadcast_to(a, (len(t), 3))
    return a + (b - a) * t[:, None]


def turn(rot):
    """Roblox's CFrame.Angles(x, y, z) in degrees, as a matrix whose columns are the turned axes"""
    x, y, z = (math.radians(v) for v in rot)
    rx = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rz = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return rx @ ry @ rz


class Mesh:
    def __init__(self, V, T, N, C):
        self.V, self.T, self.N, self.C = (np.asarray(a) for a in (V, T, N, C))

    def moved(self, by=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        m = turn(rot)
        return Mesh((self.V * scale) @ m.T + np.array(by), self.T, self.N @ m.T, self.C)

    def mirrored(self):
        """The other side: left for right"""
        flip = np.array([-1, 1, 1], np.float32)
        return Mesh(self.V * flip, self.T[:, ::-1], self.N * flip, self.C)

    def tinted(self, paint):
        """paint(V, N, C) gives new colours"""
        return Mesh(self.V, self.T, self.N, np.clip(paint(self.V, self.N, self.C), 0, 1))


def merge(*meshes):
    V, T, N, C, at = [], [], [], [], 0
    for m in meshes:
        V.append(m.V), N.append(m.N), C.append(m.C), T.append(m.T + at)
        at += len(m.V)
    return Mesh(np.vstack(V), np.vstack(T), np.vstack(N), np.vstack(C))


class Paint:
    pass


class Sculpt:
    def __init__(self, lo, hi, vox=0.5, seed=1):
        pad = vox * 3
        self.vox = float(vox)
        self.lo = np.array(lo, np.float32) - pad
        self.n = np.ceil((np.array(hi, np.float32) + pad - self.lo) / vox).astype(int) + 1
        assert np.prod(self.n) < 4e7, f"{self.n} is too many cells: use a larger vox"
        self.ax = [self.lo[i] + np.arange(self.n[i], dtype=np.float32) * vox for i in range(3)]
        self.d = np.full(self.n, 40, np.float32)
        self.rnd = np.random.default_rng(seed)
        self.G = self.O = None
        self._w = None

    # Shapes ------------------------------------------------------------------------------------------------------
    def _part(self, lo, hi, margin):
        q = tuple(
            slice(
                int(max(0, (lo[i] - margin - self.lo[i]) / self.vox)),
                int(min(self.n[i], (hi[i] + margin - self.lo[i]) / self.vox + 2)),
            )
            for i in range(3)
        )
        return q, np.meshgrid(*[self.ax[i][q[i]] for i in range(3)], indexing="ij", sparse=True)

    def _join(self, q, e, k, cut):
        d = self.d[q]
        k = max(k, 1e-3)
        if cut:
            h = np.maximum(k - np.abs(d + e), 0) / k
            self.d[q] = np.maximum(d, -e) + h * h * k * 0.25
        else:
            h = np.maximum(k - np.abs(d - e), 0) / k
            self.d[q] = np.minimum(d, e) - h * h * k * 0.25

    def _local(self, c, reach, rot, margin):
        q, (X, Y, Z) = self._part(np.array(c) - reach, np.array(c) + reach, margin)
        x, y, z = X - c[0], Y - c[1], Z - c[2]
        if rot is None or not any(rot):
            return q, x, y, z
        m = turn(rot)
        return q, m[0, 0] * x + m[1, 0] * y + m[2, 0] * z, m[0, 1] * x + m[1, 1] * y + m[2, 1] * z, m[0, 2] * x + m[1, 2] * y + m[2, 2] * z

    def ell(self, c, r, k=1.0, cut=False, rot=None):
        q, x, y, z = self._local(c, max(r), rot, k + 2 * self.vox)
        k0 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2) + 1e-6
        k1 = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2) + 1e-6
        self._join(q, (k0 * (k0 - 1) / k1).astype(np.float32), k, cut)
        return self

    def ball(self, c, r, k=1.0, cut=False):
        return self.ell(c, (r, r, r), k, cut)

    def cap(self, a, b, ra, rb=None, k=1.0, cut=False):
        rb = ra if rb is None else rb
        a, b = np.array(a, float), np.array(b, float)
        m = max(ra, rb)
        q, (X, Y, Z) = self._part(np.minimum(a, b) - m, np.maximum(a, b) + m, k + 2 * self.vox)
        d = b - a
        t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / max(d @ d, 1e-9), 0, 1)
        e = np.sqrt((X - a[0] - t * d[0]) ** 2 + (Y - a[1] - t * d[1]) ** 2 + (Z - a[2] - t * d[2]) ** 2) - (ra + (rb - ra) * t)
        self._join(q, e.astype(np.float32), k, cut)
        return self

    def box(self, c, h, r=0.5, k=1.0, rot=None, cut=False):
        h = np.array(h, float)
        r = min(r, float(h.min()) * 0.98)
        q, x, y, z = self._local(c, float(np.linalg.norm(h)), rot, k + 2 * self.vox)
        L = [np.abs(v) - (h[i] - r) for i, v in enumerate((x, y, z))]
        e = np.sqrt(sum(np.maximum(v, 0) ** 2 for v in L)) + np.minimum(np.maximum(np.maximum(L[0], L[1]), L[2]), 0) - r
        self._join(q, e.astype(np.float32), k, cut)
        return self

    def path(self, points, radii, k=1.0, cut=False):
        """capsules from point to point: a root, a tail, a horn"""
        radii = [radii] * len(points) if np.isscalar(radii) else radii
        for i in range(len(points) - 1):
            self.cap(points[i], points[i + 1], radii[i], radii[i + 1], k, cut)
        return self

    def cut_below(self, y):
        """flat underneath, for what stands on the ground"""
        j = int(np.searchsorted(self.ax[1], y))
        self.d[:, :j, :] = np.maximum(self.d[:, :j, :], (y - self.ax[1][:j])[None, :, None])
        return self

    def cut_behind(self, z):
        """flat at the back (+Z), for what leans against a wall"""
        j = int(np.searchsorted(self.ax[2], z))
        self.d[:, :, j:] = np.maximum(self.d[:, :, j:], (self.ax[2][j:] - z)[None, None, :])
        return self

    # Surface -----------------------------------------------------------------------------------------------------
    def noise(self, scale):
        """slow noise -1..1 over the whole box, `scale` studs from bump to bump"""
        shape = [max(2, int(v * self.vox / scale) + 2) for v in self.n]
        w = ND.zoom(self.rnd.normal(size=shape), [self.n[i] / shape[i] for i in range(3)], order=1)
        w = w[: self.n[0], : self.n[1], : self.n[2]]
        w = np.pad(w, [(0, self.n[i] - w.shape[i]) for i in range(3)], mode="edge").astype(np.float32)
        return w / max(float(np.abs(w).max()), 1e-6)

    def lumps(self, amp=0.3, scale=3.0):
        near = np.abs(self.d) < amp * 2 + self.vox * 3
        self.d[near] += self.noise(scale)[near] * amp
        return self

    def rocks(self, size=5.0, amp=1.0, joint=0.35, flat=(1, 1, 1), keep=None):
        """Breaks the surface into fitted boulders about `size` studs across. `joint`: how wide the gaps are, in studs.
        `flat` stretches the boulders along the axes, (1.6, 1, 1) lies them down. `keep(P)` gives 0..1: 1 leaves the surface whole."""
        band = size * 0.5 + self.vox * 2
        I = np.argwhere(np.abs(self.d) < band)
        P = self.lo + I * self.vox
        box = self.n * self.vox
        n = max(4, int(np.prod(box / (size * np.array(flat))) * 1.1))
        seeds = self.lo + self.rnd.random((n, 3)) * box
        w = self.noise(size * 1.6)
        self._w = w
        wv = w[tuple(I.T)]
        W = 1 / np.array(flat, np.float32)
        f, ix = cKDTree(seeds * W).query(P * W + (wv * size * 0.16)[:, None], k=2, workers=-1)
        gap = f[:, 1] - f[:, 0]
        off = (self.rnd.random(n) * 2 - 1)[ix[:, 0]]
        g = (size * 0.3 * np.exp(-gap / joint) + off * size * 0.12) * amp + wv * size * 0.04
        if keep is not None:
            g = g * (1 - np.clip(keep(P), 0, 1))
        self.d[tuple(I.T)] += g.astype(np.float32)
        self.G = np.zeros(self.n, np.float32)
        self.G[tuple(I.T)] = np.exp(-gap / (joint * 1.6))
        self.O = np.zeros(self.n, np.float32)
        self.O[tuple(I.T)] = off
        return self

    def sample(self, V, field=None):
        A = self.d if field is None else field
        return ND.map_coordinates(A, ((np.asarray(V) - self.lo) / self.vox).T, order=1, mode="nearest")

    def mesh(self, tris=600, paint=None, ao=0.55):
        """`ao`: how dark the deepest folds get. The mesh has about `tris` triangles."""
        F = self.d.copy()
        for axis in range(3):
            edge = [slice(None)] * 3
            for side in (0, -1):
                edge[axis] = side
                F[tuple(edge)] = np.maximum(F[tuple(edge)], self.vox)
        V, T, _, _ = measure.marching_cubes(F, 0, spacing=(self.vox,) * 3)
        V = V + self.lo
        if len(T) > tris:
            for agg in (7, 9, 10):
                V, T = fast_simplification.simplify(V.astype(np.float32), T.astype(np.int32), target_count=int(tris), agg=agg)
                if len(T) <= tris * 1.15:
                    break
        V, T = np.asarray(V, np.float32), np.asarray(T, np.int64)
        grad = np.gradient(ND.gaussian_filter(self.d, 0.8), self.vox)
        N = np.stack([self.sample(V, g) for g in grad], 1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
        # Outwards, counter-clockwise
        face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        if np.sum(np.einsum("ij,ij->i", face, N[T[:, 0]])) < 0:
            T = T[:, ::-1]
        c = Paint()
        c.P, c.N, c.up = V, N, N[:, 1]
        open_ = np.zeros(len(V), np.float32)
        for reach in (1.5, 3, 6):
            r = reach * self.vox
            open_ += np.clip(self.sample(V + N * r) / r, 0, 1) / 3
        c.ao = open_
        c.gap = np.clip(self.sample(V, self.G), 0, 1) if self.G is not None else np.zeros(len(V), np.float32)
        c.tone = self.sample(V, self.O) if self.O is not None else np.zeros(len(V), np.float32)
        if self._w is None:
            self._w = self.noise(max(2.0, float(max(self.n)) * self.vox / 5))
        c.w = self.sample(V, self._w)
        C = np.asarray((paint or stone(rgb(200, 200, 200)))(c), np.float32)
        C = C * (1 - ao * (1 - sm(0.0, 0.85, c.ao)))[:, None]
        return Mesh(V, T, N, np.clip(C, 0, 1))


# Painters ---------------------------------------------------------------------------------------------------------
def stone(base, moss=None, dark=0.45, vary=0.12, moss_from=0.35):
    """Rock: every boulder a little lighter or darker, dark joints, and moss on what looks up and in the joints."""
    base = np.asarray(base, np.float32)

    def paint(c):
        C = np.broadcast_to(base, (len(c.P), 3)) * (1 + vary * c.tone + 0.06 * c.w)[:, None]
        C = C * (1 - dark * c.gap)[:, None]
        if moss is not None:
            C = mix(C, moss, np.maximum(sm(moss_from, moss_from + 0.45, c.up + c.w * 0.2), sm(0.5, 1.0, c.gap) * 0.6 * sm(-0.3, 0.3, c.up)))
        return C

    return paint


def skin(base, belly=None, back=None, spots=None):
    """A creature: `belly` on what looks down or forward, `back` on what looks up, `spots` in patches."""
    base = np.asarray(base, np.float32)

    def paint(c):
        C = np.broadcast_to(base, (len(c.P), 3)) * (1 + 0.07 * c.w)[:, None]
        if back is not None:
            C = mix(C, back, sm(0.2, 0.8, c.up + c.w * 0.15))
        if belly is not None:
            C = mix(C, belly, sm(0.15, 0.7, -c.up * 0.8 - c.N[:, 2] * 0.5))
        if spots is not None:
            C = mix(C, spots, sm(0.45, 0.6, c.w))
        return C

    return paint


def where(c, lo, hi, soft=0.5):
    """1 inside the box from lo to hi, fading over `soft` studs: for painting an eye socket, a mouth, a band"""
    t = np.ones(len(c.P), np.float32)
    for i in range(3):
        t *= sm(lo[i] - soft, lo[i], c.P[:, i]) * (1 - sm(hi[i], hi[i] + soft, c.P[:, i]))
    return t


# Writing ----------------------------------------------------------------------------------------------------------
SETS = {"Cave": "DeepCave", "Deep": "DeepShared", "Camp": "DeepCamp"}  # by the first word of a name; else Deep<word>
_started: dict = {}


def export(name: str, mesh: Mesh, pivot=(0, 0, 0)):
    """`pivot`: the point of the sculpture that the game places (a foot on the ground, a joint).

    The mesh goes to server/Sculpture/<set> through art/pack.py (DESIGN.md, "Meshes"); its size and where its pivot is go to
    shared/Sculpted/<set>.luau, which MeshKit reads. A set is everything one script exports: run the whole script."""
    import pack

    word = re.match(r"[A-Z][a-z]+", name).group(0)
    group = SETS.get(word, "Deep" + word)
    if group not in _started:
        _started[group] = (pack.start(group), {})
    folder, infos = _started[group]
    V, T = mesh.V.astype(np.float64), mesh.T
    # Painted as the eye sees them; pack wants them linear
    C = np.clip(mesh.C, 0, 1).astype(np.float64)
    linear = np.where(C <= 0.04045, C / 12.92, ((C + 0.055) / 1.055) ** 2.4)
    middle = pack.write(folder, name, V, T, linear, mesh.N)
    size = np.maximum(V.max(0) - V.min(0), 1e-3)
    off = middle - np.array(pivot, float)
    infos[name] = (size, off, len(T))
    lines = [
        "--!strict",
        f"-- Written by art/sculpt.py ({os.environ.get('SCULPT_SOURCE', 'see art/deep')}) with the meshes of the set {group}.",
        "-- Size: of the mesh's box. Offset: from its pivot (a foot, a joint) to the middle of that box.",
        "return {",
        f'\tSet = "{group}",',
        "\tMeshes = {",
    ]
    for key in sorted(infos):
        z, o, n = infos[key]
        lines.append(
            f"\t\t{key} = {{ Size = Vector3.new({z[0]:.3f}, {z[1]:.3f}, {z[2]:.3f}), "
            f"Offset = Vector3.new({o[0]:.3f}, {o[1]:.3f}, {o[2]:.3f}), Triangles = {n} }},"
        )
    lines += ["\t},", "}", ""]
    SCULPTED.mkdir(parents=True, exist_ok=True)
    (SCULPTED / f"{group}.luau").write_text("\n".join(lines))
    print(f"{name}: {len(T)} triangles, {size[0]:.1f} x {size[1]:.1f} x {size[2]:.1f}")


def look(path: str, *meshes, eye=(0.6, 0.5, -1), size=700):
    """A quick picture of meshes, lit from above the camera: python only, to see what one is making."""
    from PIL import Image

    m = merge(*meshes)
    eye = np.array(eye, float) / np.linalg.norm(eye)
    right = np.cross((0, 1, 0), -eye)
    right /= np.linalg.norm(right)
    up = np.cross(-eye, right)
    mid, reach = (m.V.min(0) + m.V.max(0)) / 2, np.linalg.norm(m.V.max(0) - m.V.min(0)) / 2
    P = m.V - mid
    x, y, depth = P @ right, P @ up, P @ eye
    scale = size * 0.46 / reach
    px, py = x * scale + size / 2, size / 2 - y * scale
    light = np.array(eye) * 0.5 + up * 0.75 + right * 0.4
    light /= np.linalg.norm(light)
    shade = 0.4 + 0.75 * np.clip(m.N @ light, 0, 1)
    col = np.clip(m.C * shade[:, None], 0, 1)
    img = np.full((size, size, 3), 0.13, np.float32)
    zbuf = np.full((size, size), -1e9, np.float32)
    for a, b, c_ in m.T:
        xs, ys = px[[a, b, c_]], py[[a, b, c_]]
        x0, x1 = int(max(0, xs.min())), int(min(size - 1, xs.max()) + 1)
        y0, y1 = int(max(0, ys.min())), int(min(size - 1, ys.max()) + 1)
        if x0 >= x1 or y0 >= y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        den = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(den) < 1e-9:
            continue
        w0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / den
        w1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / den
        w2 = 1 - w0 - w1
        z = w0 * depth[a] + w1 * depth[b] + w2 * depth[c_]
        ok = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (z > zbuf[y0:y1, x0:x1])
        zbuf[y0:y1, x0:x1][ok] = z[ok]
        img[y0:y1, x0:x1][ok] = (w0[..., None] * col[a] + w1[..., None] * col[b] + w2[..., None] * col[c_])[ok]
    Image.fromarray((np.clip(img, 0, 1) ** (1 / 1.0) * 255).astype(np.uint8)).save(path)
