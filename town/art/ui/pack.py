"""Puts the pictures of build.py into two sheets and writes them as text for the game: nothing is uploaded.

    python3 art/ui/build.py /tmp/ui && python3 art/ui/map.py /tmp/ui && python3 art/ui/pack.py /tmp/ui        (needs numpy, Pillow, imagequant, zstandard)

src/client/Ui/Pictures/Map.luau says where each picture lies. Icons_n and Pieces_n hold the pixels, one picture after the
other in the same order: 256 colours of its own (RGBA, a byte each), then one byte a pixel; all of it compressed with
Zstandard, as Base64. Ui/Skin.luau reads them.
"""
import base64, glob, os, sys

import imagequant
import numpy as np
import zstandard
from PIL import Image

LETTERS = 180000  # in one ModuleScript; Studio takes no more than 200,000
CELL, SIDE = 96, 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/client/Ui/Pictures")

# Pieces that are cut into nine: what stays unstretched at the left, top, right and bottom, in pixels of the picture
SLICES = dict(
    Beam=(62, 30, 62, 30), Note=(34, 34, 34, 34), Panel=(26, 26, 26, 26), Sheet=(72, 72, 72, 72), Key=(34, 30, 34, 38),
    Well=(14, 14, 14, 14), Tab=(20, 26, 40, 26),
)


def write(kind, places, pictures, size):
    raw, proof = b"", Image.new("RGBA", size)
    for name, (x, y, w, h) in places.items():
        pixels = np.asarray(pictures[name]).copy()
        pixels[pixels[..., 3] < 6] = 0
        few = imagequant.quantize_pil_image(Image.fromarray(pixels), dithering_level=0.6, max_colors=256)
        palette = np.array(few.getpalette("RGBA"), np.uint8)
        palette = np.concatenate([palette, np.zeros(1024 - len(palette), np.uint8)])
        index = np.asarray(few)
        assert index.shape == (h, w)
        raw += palette.tobytes() + index.tobytes()
        proof.paste(Image.fromarray(palette.reshape(-1, 4)[index]), (x, y))
    text = base64.b64encode(zstandard.ZstdCompressor(level=19).compress(raw)).decode()
    parts = [text[i : i + LETTERS] for i in range(0, len(text), LETTERS)]
    for old in glob.glob(f"{OUT}/{kind}_*.luau"):
        os.remove(old)
    for i, part in enumerate(parts):
        with open(f"{OUT}/{kind}_{i + 1}.luau", "w") as f:
            f.write(f'--!strict\n-- Written by art/ui/pack.py\nreturn "{part}"\n')
    print(kind, size, f"{len(text) / 1000:.0f} kB in {len(parts)} parts")
    proof.save(f"{sys.argv[1]}/sheet_{kind}.png")
    return len(parts)


def main():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    names = [os.path.basename(p)[:-4] for p in sorted(glob.glob(f"{sys.argv[1]}/*.png")) if "sheet_" not in p and "map_" not in p]
    source = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pieces.py")).read()
    pieces = [n for n in names if f'picture("{n}"' in source]
    icons = [n for n in names if n not in pieces]
    os.makedirs(OUT, exist_ok=True)
    pictures = {n: Image.open(f"{sys.argv[1]}/{n}.png").convert("RGBA") for n in names}
    lines = ["--!strict", "-- Written by art/ui/pack.py", "return {"]

    across = SIDE // CELL
    places = {}
    for i, n in enumerate(icons):
        pictures[n] = pictures[n].resize((CELL - 4, CELL - 4), Image.LANCZOS)
        places[n] = (i % across * CELL + 2, i // across * CELL + 2, CELL - 4, CELL - 4)
    size = (across * CELL, -(-len(icons) // across) * CELL)
    count = write("Icons", places, pictures, size)
    lines.append(f"\tIcons = {{ Width = {size[0]}, Height = {size[1]}, Parts = {count} }},")
    lines.append("\tIcon = {")
    lines += [f'\t\t{{ "{n}", {p[0]}, {p[1]}, {p[2]}, {p[3]} }},' for n, p in places.items()]
    lines.append("\t} :: { { any } },")

    # Pieces in rows, the highest first
    places, x, y, row, wide = {}, 0, 0, 0, 0
    for n in sorted(pieces, key=lambda n: -pictures[n].height):
        w, h = pictures[n].size
        if x + w > SIDE:
            x, y, row = 0, y + row + 4, 0
        places[n] = (x, y, w, h)
        x, row, wide = x + w + 4, max(row, h), max(wide, x + w)
    size = (wide, y + row)
    assert max(size) <= SIDE, "Roblox takes no larger picture"
    count = write("Pieces", places, pictures, size)
    lines.append(f"\tPieces = {{ Width = {size[0]}, Height = {size[1]}, Parts = {count} }},")
    lines.append("\t-- x, y, width, height; then what is not stretched at the left, top, right and bottom")
    lines.append("\tPiece = {")
    for n, p in places.items():
        numbers = ", ".join(str(v) for v in (*p, *SLICES.get(n, ())))
        lines.append(f'\t\t{{ "{n}", {numbers} }},')
    lines.append("\t} :: { { any } },")

    # The painted map of the world, a sheet for itself
    world = Image.open(f"{sys.argv[1]}/map_World.png").convert("RGBA")
    place = (0, 0, *world.size)
    count = write("World", {"World": place}, {"World": world}, world.size)
    lines.append(f"\tWorlds = {{ Width = {world.width}, Height = {world.height}, Parts = {count} }},")
    lines.append(f'\tWorld = {{ {{ "World", 0, 0, {world.width}, {world.height} }} }} :: {{ {{ any }} }},')
    lines.append("}")
    with open(f"{OUT}/Map.luau", "w") as f:
        f.write("\n".join(lines) + "\n")


main()
