"""Builds the World 1 platform tiles from the PixelLab sheet godot/assets/world_1_assets/floor_tileset.png.

The sheet is an 8x8 grid of 16x16 cells, but its art is shifted by 1 px and has transparent
borders, so cells cannot be used as-is. This picks the cells we need, fills the empty border by
repeating the nearest opaque row/column and writes, in the layout the game expects:

  world1_tiles.png    64x16: stone (brick wall), top (brick + orange-trimmed ledge),
                      stoneAlt (mirrored brick), ceiling (brick + ledge underneath)
  world1_cracked.png  16x16: cracked barrier (brick with a glowing fracture)

to godot/assets/world_1_assets/ and public/assets/world_1_assets/.

    python3 tools/make_world1_tiles.py
"""
import os
from PIL import Image, ImageOps
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(ROOT, 'godot/assets/world_1_assets/floor_tileset.png')
OUT_DIRS = [os.path.join(ROOT, 'godot/assets/world_1_assets'), os.path.join(ROOT, 'public/assets/world_1_assets')]
im = Image.open(src).convert('RGBA')

def cell(r, c):
    """Cell at row r, column c of the 8x8 grid."""
    return im.crop((c*16, r*16, c*16+16, r*16+16))

def fill_edges(t):
    """Fill transparent border rows/cols by copying the nearest opaque row/col."""
    t = t.copy(); px = t.load()
    bb = t.getchannel('A').getbbox()
    x0, y0, x1, y1 = bb
    for y in range(t.height):
        for x in range(t.width):
            if px[x, y][3] == 0:
                sx = min(max(x, x0), x1 - 1); sy = min(max(y, y0), y1 - 1)
                px[x, y] = px[sx, sy]
    return t

# Picked cells (row, column): (1,4) dark bricks, (2,0) orange-trimmed ledge, (1,5) bricks with a lava crack.
stone = fill_edges(cell(1, 4))
alt = ImageOps.mirror(stone)
strip = fill_edges(cell(2, 0).crop((0, 0, 16, 6))).crop((0, 0, 16, 5))   # orange-trimmed ledge, 16x5
top = stone.copy(); top.alpha_composite(strip.crop((0, 1, 16, 5)), (0, 0))
ceil = stone.copy(); ceil.alpha_composite(ImageOps.flip(strip.crop((0, 1, 16, 5))), (0, 12))
cracked = fill_edges(cell(1, 5))

sheet = Image.new('RGBA', (64, 16))
for i, t in enumerate([stone, top, alt, ceil]):   # TILES = {stone:0, top:1, stoneAlt:2, ceiling:3}
    sheet.paste(t, (i*16, 0))
for out_dir in OUT_DIRS:
    os.makedirs(out_dir, exist_ok=True)
    sheet.save(os.path.join(out_dir, 'world1_tiles.png'))
    cracked.save(os.path.join(out_dir, 'world1_cracked.png'))
    print('wrote', out_dir)
