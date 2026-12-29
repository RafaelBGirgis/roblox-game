"""Puts the strips of city_levels.mjs on one sheet: a row for each kind, a column for each level.
    python3 tests/preview/city_levels.py /tmp/looks [Deck|Cave] [Full|Simple|Block] [sheet.png]
"""
import os
import sys

from PIL import Image, ImageDraw

KINDS = ["Storehouse", "Market", "Tavern", "School", "Bathhouse", "EchoHall", "Watchtower", "Gatehouse", "Barracks", "Keep"]
out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/looks"
where = sys.argv[2] if len(sys.argv) > 2 else "Deck"
detail = sys.argv[3] if len(sys.argv) > 3 else "Full"
sheet = sys.argv[4] if len(sys.argv) > 4 else os.path.join(out, f"levels{'' if where == 'Deck' else where}{'' if detail == 'Full' else detail}.png")

strips = []
for kind in KINDS:
    path = os.path.join(out, f"{kind}_{where}_{detail}.png")
    if os.path.exists(path):
        strips.append((kind, Image.open(path).convert("RGB")))
# Two kinds side by side; a strip of more than three levels has a row to itself
HALF, LABEL = 900, 26
rows, row = [], []
for kind, strip in strips:
    if strip.width > HALF:
        if row:
            rows.append(row)
            row = []
        rows.append([(kind, strip)])
    else:
        row.append((kind, strip))
        if len(row) == 2:
            rows.append(row)
            row = []
if row:
    rows.append(row)
height = sum(max(strip.height for _, strip in row) + LABEL for row in rows)
page = Image.new("RGB", (HALF * 2, height), (250, 246, 236))
pen = ImageDraw.Draw(page)
y = 0
for row in rows:
    tall = max(strip.height for _, strip in row)
    x = 0
    for kind, strip in row:
        levels = 6 if strip.width > HALF else 3
        pen.text((x + 8, y + 6), f"{kind} ({where}, {detail}): level " + " | ".join(str(level) for level in range(1, levels + 1)) + "  (left to right)", fill=(58, 44, 48))
        page.paste(strip, (x, y + LABEL + tall - strip.height))
        x += strip.width
    y += tall + LABEL
page.save(sheet)
print(sheet, page.size)
