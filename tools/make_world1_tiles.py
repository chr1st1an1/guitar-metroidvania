"""Builds the World 1 terrain art from the two PixelLab sheets in godot/assets/world_1_assets/:

  floor_tileset.png   128x128: 4x4 "dual-grid" tiles of 32x32 (brick floor, grey ledge on top)
  wall_tileset.png    128x128: same layout (riveted iron wall)

Dual grid: each 32x32 tile sits on a corner between four map cells and its four 16x16 quadrants
show those cells (top-left, top-right, bottom-left, bottom-right) as solid or empty. The script
finds which of the 16 corner combinations each sheet tile is (from its transparency), so the order
of tiles in the sheet does not matter.

It writes, to godot/assets/world_1_assets/ and public/assets/world_1_assets/:

  world1_terrain.png  288x320: 32x32 tiles, 9 per row. Tile index = s(TL) + 3*s(TR) + 9*s(BL) + 27*s(BR)
                      with s = 0 empty, 1 floor, 2 wall: every quadrant comes from the floor or the
                      wall sheet, so floor and wall cells can meet inside one tile. Indices 81-86 are
                      variants of the walkable floor surface (index 36): mirrored, cracked, embers,
                      worn, pebbles, scorched.
  world1_cracked.png  32x32: cracked barrier (iron wall with a glowing fracture).

The game draws them at scale 0.5 (32 px of art = one 16-unit map cell), offset by half a cell.
Which cells are floor and which are wall: src/data/terrain.ts (Godot: SliceBuilder.terrain_tile).

    python3 tools/make_world1_tiles.py
"""
import os
import random
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, 'godot/assets/world_1_assets')
OUT_DIRS = [SRC_DIR, os.path.join(ROOT, 'public/assets/world_1_assets')]
T = 32   # tile size in the sheets
Q = 16   # quadrant size


def load_sheet(name):
    """{mask: tile} for a 4x4 dual-grid sheet; mask bits: 1 TL, 2 TR, 4 BL, 8 BR."""
    im = Image.open(os.path.join(SRC_DIR, name)).convert('RGBA')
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
                raise SystemExit(f'{name}: two tiles for corner mask {mask:04b}')
            tiles[mask] = tile
    missing = [m for m in range(16) if m not in tiles]
    if missing:
        raise SystemExit(f'{name}: no tile for corner masks {missing}')
    return tiles


floor = load_sheet('floor_tileset.png')
wall = load_sheet('wall_tileset.png')
QUADS = ((0, 0), (Q, 0), (0, Q), (Q, Q))   # TL, TR, BL, BR


def terrain_tile(states):
    """states: (TL, TR, BL, BR), each 0 empty / 1 floor / 2 wall."""
    mask = sum(1 << i for i, s in enumerate(states) if s)
    out = Image.new('RGBA', (T, T))
    for (qx, qy), s in zip(QUADS, states):
        if s:
            src = floor[mask] if s == 1 else wall[mask]
            out.paste(src.crop((qx, qy, qx + Q, qy + Q)), (qx, qy))
    return out


FLOOR_TOP = 9 + 27   # index of the walkable floor surface: TL, TR empty; BL, BR floor


def floor_top_variants(base):
    """Variants of the walkable floor surface, in the sheet's own colours, so long floors do not
    repeat one tile. Edges stay where they are (the tiles still join) — only details change."""
    def bright(c):
        return sum(c[:3])
    pal = sorted({base.getpixel((x, y)) for y in range(Q, T) for x in range(T) if base.getpixel((x, y))[3]}, key=bright)
    dark, mid, light = pal[0], pal[len(pal) // 2], pal[-1]
    stone = (95, 78, 92, 255)
    ember, hot = (140, 20, 36, 255), (255, 122, 26, 255)
    mirror = base.transpose(Image.FLIP_LEFT_RIGHT)

    def edit(src, pts):
        t = src.copy()
        for (x, y), c in pts:
            if c is None or t.getpixel((x, y))[3]:
                t.putpixel((x, y), c if c is not None else (0, 0, 0, 0))
        return t

    def add(src, pts):   # may also draw on empty pixels (pebbles on top of the ledge)
        t = src.copy()
        for (x, y), c in pts:
            t.putpixel((x, y), c)
        return t

    cracked = edit(base, [((x, y), dark) for x, y in ((9, 17), (10, 18), (10, 19), (11, 20), (12, 20), (13, 21),
                                                      (22, 18), (23, 19), (23, 20), (24, 21))])
    embers = edit(mirror, [((x, y), ember) for x, y in ((6, 24), (7, 24), (19, 25), (20, 25), (27, 23))]
                  + [((x, y), hot) for x, y in ((7, 24), (20, 25))])
    worn = edit(base, [((x, 19), mid) for x in (3, 4, 5, 14, 15, 26, 27, 28)]
                + [((x, 16), None) for x in (20, 21, 22)] + [((x, 17), dark) for x in (20, 21, 22)])
    pebbles = add(mirror, [((5, 15), stone), ((6, 15), mid), ((17, 15), mid), ((25, 15), stone), ((26, 15), stone),
                           ((26, 14), mid)])
    scorched = edit(base, [((x, y), dark) for x in range(12, 20) for y in (17, 18) if (x + y) % 3]
                    + [((14, 17), ember), ((17, 18), ember)])
    return [mirror, cracked, embers, worn, pebbles, scorched]


tiles = [terrain_tile((i % 3, i // 3 % 3, i // 9 % 3, i // 27 % 3)) for i in range(81)]
tiles += floor_top_variants(tiles[FLOOR_TOP])   # indices 81.. (see FLOOR_TOP_VARIANTS in data/terrain.ts)
rows = (len(tiles) + 8) // 9
atlas = Image.new('RGBA', (9 * T, rows * T))
for i, t in enumerate(tiles):
    atlas.paste(t, (i % 9 * T, i // 9 * T))

# Cracked barrier: a full iron-wall tile, darkened, with a glowing zigzag fracture.
cracked = wall[15].copy()
px = cracked.load()
for y in range(T):
    for x in range(T):
        r, g, b, a = px[x, y]
        px[x, y] = (r * 3 // 4, g * 3 // 4, b * 3 // 4, a)
rng = random.Random(7)
GLOW, CORE, EMBER = (140, 20, 36, 255), (255, 122, 26, 255), (181, 143, 69, 255)
# The fracture enters and leaves at x = 15, so stacked barrier blocks join into one crack.
path, x = [], 15
for y in range(T):
    left = T - 1 - y   # rows left: drift back towards 15 in time
    step = rng.choice((-1, 0, 0, 1))
    if abs(x + step - 15) > left:
        step = -1 if x > 15 else 1
    x = max(8, min(T - 9, x + step)) if y else x
    path.append(x)
for y, x in enumerate(path):
    for dx in (-1, 1):
        px[x + dx, y] = GLOW
    px[x, y] = CORE
    if 3 < y < T - 4 and rng.random() < 0.12:   # short side branch
        d = rng.choice((-1, 1))
        for k in range(2, 5):
            px[x + d * k, y + k // 2] = GLOW if k < 4 else EMBER

for out_dir in OUT_DIRS:
    os.makedirs(out_dir, exist_ok=True)
    atlas.save(os.path.join(out_dir, 'world1_terrain.png'))
    cracked.save(os.path.join(out_dir, 'world1_cracked.png'))
    print('wrote', out_dir)
