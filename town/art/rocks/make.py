#!/usr/bin/env python3
"""Makes the boulders of the golem's caves: low, chiselled stones like those in the picture of the standing giant.

    cd town && python3 art/rocks/make.py

Writes art/rocks/Rock1.obj .. Rock6.obj (to be imported into Roblox once, as MeshParts) and tests/preview/rocks.json (the same for
the previews). Each fills the box from -0.5 to 0.5; its face is towards -Z and its back is flat.
"""
import json
import math
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull

HERE = Path(__file__).resolve().parent
COUNT = 6


def stone(seed: int) -> list:
    r = np.random.default_rng(seed)
    points = []
    # The outline: a rough polygon that reaches well into the corners, so that stones fit against each other
    corners = r.integers(7, 10)
    turn = r.uniform(0, math.tau)
    for i in range(corners):
        angle = turn + (i + r.uniform(-0.28, 0.28)) / corners * math.tau
        x, y = math.cos(angle), math.sin(angle)
        reach = (abs(x) ** 4.5 + abs(y) ** 4.5) ** (-1 / 4.5) * r.uniform(0.9, 1.0)
        points += [(x * reach, y * reach, 1.0), (x * reach * 0.985, y * reach * 0.985, r.uniform(0.25, 0.6))]
    # The face: a few large planes, no two alike
    for i in range(r.integers(4, 6)):
        angle = r.uniform(0, math.tau) if i else turn
        far = r.uniform(0.35, 0.68)
        points.append((math.cos(angle) * far, math.sin(angle) * far, r.uniform(-0.85, -0.35)))
    points.append((r.uniform(-0.25, 0.25), r.uniform(-0.25, 0.25), -1.0))
    p = np.array(points)
    low, high = p.min(0), p.max(0)
    p = (p - low) / (high - low) - 0.5
    hull = ConvexHull(p)
    faces = []
    for simplex, equation in zip(hull.simplices, hull.equations):
        a, b, c = (p[i] for i in simplex)
        if np.dot(np.cross(b - a, c - a), equation[:3]) < 0:
            b, c = c, b
        faces.append([a.round(4).tolist(), b.round(4).tolist(), c.round(4).tolist()])
    return faces


def main() -> None:
    rocks = {}
    for number in range(1, COUNT + 1):
        faces = stone(number * 11 + 3)
        rocks[f"Rock{number}"] = faces
        lines = [f"o Rock{number}"]
        for face in faces:
            lines += ["v {} {} {}".format(*corner) for corner in face]
        for face in faces:
            normal = np.cross(np.subtract(face[1], face[0]), np.subtract(face[2], face[0]))
            normal = normal / np.linalg.norm(normal)
            lines.append("vn {:.4f} {:.4f} {:.4f}".format(*normal))
        # Corners are not shared, or the edges would be drawn smooth
        lines += [f"f {i * 3 + 1}//{i + 1} {i * 3 + 2}//{i + 1} {i * 3 + 3}//{i + 1}" for i in range(len(faces))]
        (HERE / f"Rock{number}.obj").write_text("\n".join(lines) + "\n")
        print(f"Rock{number}: {len(faces)} triangles")
    (HERE.parent.parent / "tests/preview/rocks.json").write_text(json.dumps(rocks))


if __name__ == "__main__":
    main()
