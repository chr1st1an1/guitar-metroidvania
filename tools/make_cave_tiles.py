"""Builds the cave terrain atlas from the PixelLab sheet godot/assets/caves/pixellab-tileset-cave-stone-ffc57eb0.png.

The sheet is a 4x4 "dual-grid" tileset of 32x32 tiles with ONE terrain (cave stone) against empty
(transparency). Each tile sits on a corner between four map cells; its four 16x16 quadrants show those
cells (top-left, top-right, bottom-left, bottom-right) as stone or empty. The corner mask of every sheet
tile is read from its transparency (same as tools/make_world1_tiles.py), so the order in the sheet does
not matter.

Writes godot/assets/caves/cave_terrain.png — 32x32 tiles, CAVE_COLUMNS per row:

  0-15   base tiles, index = mask = 1*TL + 2*TR + 4*BL + 8*BR (1 = stone); 0 stays empty
  16-19  variants of the walkable stone surface (mask 12): mirrored, cracked, pebbles, ore glints
  20-25  variants of the solid fill (mask 15): mirrored, flipped, turned, cracked, ore vein, hollow

The constants must match Cfg.ROOM_THEMES "caves" -> "terrain" (columns, tiles, top/fill variants) and
SliceBuilder.terrain_tile_solid(). The game draws the tiles at scale 0.5, offset by half a cell.

    python3 tools/make_cave_tiles.py
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, 'godot/assets/caves')
SHEET = 'pixellab-tileset-cave-stone-ffc57eb0.png'
OUT = 'cave_terrain.png'
T = 32
Q = 16
CAVE_COLUMNS = 8
TOP, FILL = 12, 15


def load_sheet(path):
    """{mask: tile}; mask bits: 1 TL, 2 TR, 4 BL, 8 BR."""
    im = Image.open(path).convert('RGBA')
    alpha = im.getchannel('A')
    tiles = {}
    for r in range(im.height // T):
        for c in range(im.width // T):
            tile = im.crop((c * T, r * T, c * T + T, r * T + T))
            mask = 0
            for bit, (qx, qy) in zip((1, 2, 4, 8), ((0, 0), (1, 0), (0, 1), (1, 1))):
                x0, y0 = c * T + qx * Q, r * T + qy * Q
                opaque = sum(1 for y in range(y0, y0 + Q) for x in range(x0, x0 + Q) if alpha.getpixel((x, y)))
                if opaque > Q * Q // 4:
                    mask |= bit
            if mask in tiles:
                raise SystemExit(f'{path}: two tiles for corner mask {mask:04b}')
            tiles[mask] = tile
    missing = [m for m in range(16) if m not in tiles]
    if missing:
        raise SystemExit(f'{path}: no tile for corner masks {missing}')
    return tiles


DEEP, DARK = (12, 10, 18, 255), (24, 22, 32, 255)
LIP, HI = (92, 98, 110, 255), (150, 170, 178, 255)
ORE, ORE_HI = (150, 140, 52, 255), (214, 196, 92, 255)


def put(t, pts, c, keep_empty=True):
    """Paint pixels; keep_empty leaves transparent pixels alone (the silhouette never changes)."""
    for x, y in pts:
        if 0 <= x < T and 0 <= y < T and (not keep_empty or t.getpixel((x, y))[3]):
            t.putpixel((x, y), c)


def crack(t, pts):
    put(t, pts, DEEP)
    put(t, [(x + 1, y) for x, y in pts if (x + 1, y) not in pts], LIP)


def top_variants(base):
    mirror = base.transpose(Image.FLIP_LEFT_RIGHT)
    cracked = base.copy()
    crack(cracked, [(9, 19), (10, 20), (10, 21), (11, 22), (11, 23), (12, 24), (12, 25), (13, 26)])
    crack(cracked, [(22, 21), (21, 22), (21, 23), (22, 24), (23, 25)])
    pebbles = mirror.copy()   # loose stones lying on the ledge (above the silhouette)
    for x0, w, h in ((4, 3, 2), (19, 2, 1), (25, 4, 2)):
        put(pebbles, [(x, y) for x in range(x0, x0 + w) for y in range(16 - h, 16)], LIP, keep_empty=False)
        put(pebbles, [(x0, 16 - h)], HI, keep_empty=False)
        put(pebbles, [(x0 + w - 1, 15)], DARK, keep_empty=False)
    glints = base.copy()
    put(glints, [(8, 22), (9, 22), (9, 23), (20, 25), (21, 24), (25, 21)], ORE)
    put(glints, [(9, 22), (21, 24)], ORE_HI)
    return [mirror, cracked, pebbles, glints]


def fill_variants(base):
    mirror = base.transpose(Image.FLIP_LEFT_RIGHT)
    flipped = base.transpose(Image.FLIP_TOP_BOTTOM)
    turned = base.transpose(Image.ROTATE_180)
    cracked = mirror.copy()
    crack(cracked, [(14, 6), (14, 7), (13, 8), (13, 9), (14, 10), (15, 11), (15, 12), (14, 13), (13, 14), (13, 15),
                    (14, 16), (15, 17), (16, 18), (16, 19), (15, 20), (15, 21), (16, 22)])
    vein = flipped.copy()
    pts = [(4, 24), (5, 23), (6, 23), (7, 22), (8, 21), (9, 21), (10, 20), (11, 19), (12, 19), (13, 18), (14, 18),
           (15, 17), (16, 16), (17, 16), (18, 15), (19, 14), (20, 14), (21, 13)]
    put(vein, pts, ORE)
    put(vein, pts[::4], ORE_HI)
    hollow = turned.copy()
    put(hollow, [(x, y) for x in range(10, 21) for y in range(11, 21) if abs(x - 15) + abs(y - 15.5) < 6], DEEP)
    put(hollow, [(x, y) for x in range(10, 21) for y in range(11, 21) if abs(x - 15) + abs(y - 15.5) in (5.5, 6)], DARK)
    put(hollow, [(12, 12), (13, 11), (14, 11)], LIP)
    return [mirror, flipped, turned, cracked, vein, hollow]


def main():
    sheet = load_sheet(os.path.join(DIR, SHEET))
    tiles = [sheet[m] if m else Image.new('RGBA', (T, T)) for m in range(16)]
    tiles += top_variants(sheet[TOP])     # 16-19
    tiles += fill_variants(sheet[FILL])   # 20-25
    rows = (len(tiles) + CAVE_COLUMNS - 1) // CAVE_COLUMNS
    atlas = Image.new('RGBA', (CAVE_COLUMNS * T, rows * T))
    for i, t in enumerate(tiles):
        atlas.paste(t, (i % CAVE_COLUMNS * T, i // CAVE_COLUMNS * T))
    atlas.save(os.path.join(DIR, OUT))
    print('wrote', os.path.join(DIR, OUT), len(tiles), 'tiles')


if __name__ == '__main__':
    main()
