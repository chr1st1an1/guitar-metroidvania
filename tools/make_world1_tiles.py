"""Builds the World 1 terrain art from the two PixelLab sheets in godot/assets/world_1_assets/:

  floor_1_tileset.png 128x128: 4x4 "dual-grid" tiles of 32x32 (brick floor, rusty ledge on top);
                      floor_tileset.png is the grey-ledge alternative (FLOOR_SHEET below)
  wall_tileset.png    128x128: same layout (riveted iron wall)

Dual grid: each 32x32 tile sits on a corner between four map cells and its four 16x16 quadrants
show those cells (top-left, top-right, bottom-left, bottom-right) as solid or empty. The script
finds which of the 16 corner combinations each sheet tile is (from its transparency), so the order
of tiles in the sheet does not matter.

It writes, to godot/assets/world_1_assets/ and public/assets/world_1_assets/:

  world1_terrain.png  288x352: 32x32 tiles, 9 per row. Tile index = s(TL) + 3*s(TR) + 9*s(BL) + 27*s(BR)
                      with s = 0 empty, 1 floor, 2 wall: every quadrant comes from the floor or the
                      wall sheet, so floor and wall cells can meet inside one tile. Indices 81-86 are
                      variants of the walkable floor surface (index 36): mirrored, cracked, lava
                      seam, broken ledge, rubble, scorched; 87-93 of the brick fill (index 40):
                      mirrored, cracked, missing brick, chipped, sooty, iron plate, worn mortar.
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
OUT_DIRS = [SRC_DIR]   # Godot only (the Phaser prototype in public/ is frozen)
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


FLOOR_SHEET = 'floor_1_tileset.png'   # alternative: 'floor_tileset.png' (grey ledges)
floor = load_sheet(FLOOR_SHEET)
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


FLOOR_TOP = 9 + 27      # walkable floor surface: TL, TR empty; BL, BR floor
FLOOR_FILL = 1 + 3 + 9 + 27   # brick fill: all four corners floor

# Detail colours: the sheet's own darks plus the game's fire palette.
DEEP, DARK, LIP = (10, 6, 16, 255), (18, 11, 29, 255), (110, 92, 108, 255)
ROCK, ROCK_HI = (70, 55, 73, 255), (130, 114, 128, 255)
EMBER, FIRE, HOT = (140, 20, 36, 255), (214, 74, 26, 255), (255, 160, 60, 255)


def put(t, pts, c, keep_empty=True):
    """Paint pixels; keep_empty leaves transparent pixels alone (the silhouette never changes)."""
    for x, y in pts:
        if not keep_empty or t.getpixel((x, y))[3]:
            t.putpixel((x, y), c)


def crack(t, pts):
    """A crack: deep core with a lighter lip on its right."""
    put(t, pts, DEEP)
    put(t, [(x + 1, y) for x, y in pts if (x + 1, y) not in pts], LIP)


def lava(t, pts):
    """A glowing seam: hot core, fire around it, ember fringe."""
    put(t, pts, HOT)
    ring = {(x + dx, y + dy) for x, y in pts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - set(pts)
    put(t, ring, FIRE)


def floor_top_variants(base):
    """Variants of the walkable floor surface. The silhouette stays the same (only the broken
    ledge loses a few pixels at the top), so the tiles still join."""
    mirror = base.transpose(Image.FLIP_LEFT_RIGHT)

    cracked = base.copy()
    crack(cracked, [(8, 16), (8, 17), (9, 18), (9, 19), (10, 20), (10, 21), (11, 22), (11, 23), (12, 24), (12, 25), (13, 26), (13, 27)])
    crack(cracked, [(10, 20), (11, 20), (12, 19), (13, 19), (14, 18), (24, 17), (24, 18), (23, 19), (23, 20), (24, 21)])

    lava_seam = mirror.copy()
    lava(lava_seam, [(x, 28) for x in range(5, 22)])
    lava(lava_seam, [(16, 22), (17, 21), (17, 20), (18, 19), (18, 18)])
    put(lava_seam, [(6, 26), (13, 25), (20, 26), (9, 30)], EMBER)

    broken = base.copy()
    for y, (x0, x1) in ((16, (18, 26)), (17, (19, 25)), (18, (20, 24))):
        put(broken, [(x, y) for x in range(x0, x1)], (0, 0, 0, 0), keep_empty=False)
    put(broken, [(17, 16), (18, 17), (19, 18), (20, 19), (21, 19), (22, 19), (23, 19), (24, 18), (25, 17), (26, 16)], DARK)
    crack(broken, [(22, 20), (22, 21), (21, 22), (21, 23)])

    rubble = mirror.copy()
    for x0, w, h in ((2, 3, 2), (18, 2, 1), (24, 4, 3), (29, 2, 1)):   # on the ledge, not over its notch
        put(rubble, [(x, y) for x in range(x0, x0 + w) for y in range(16 - h, 16)], ROCK, keep_empty=False)
        put(rubble, [(x0, 16 - h)], ROCK_HI, keep_empty=False)
        put(rubble, [(x0 + w - 1, 15)], DARK, keep_empty=False)

    scorched = base.copy()
    put(scorched, [(x, y) for x in range(9, 25) for y in range(16, 22) if (x * 3 + y) % 4 and abs(x - 17) + abs(y - 18) < 9], DARK)
    put(scorched, [(15, 17), (19, 19), (12, 20)], EMBER)
    put(scorched, [(16, 15), (21, 14), (11, 15)], HOT, keep_empty=False)
    put(scorched, [(16, 14), (21, 13)], FIRE, keep_empty=False)

    return [mirror, cracked, lava_seam, broken, rubble, scorched]


def fill_variants(base):
    """Variants of the brick fill (inside floors, blocks and pillars)."""
    mirror = base.transpose(Image.FLIP_LEFT_RIGHT)

    cracked = base.copy()
    crack(cracked, [(14, 10), (14, 11), (13, 12), (13, 13), (14, 14), (15, 15), (15, 16), (14, 17), (13, 18), (13, 19),
                    (14, 20), (15, 21), (16, 22), (16, 23), (15, 24), (15, 25), (16, 26), (16, 27)])
    crack(cracked, [(13, 18), (12, 18), (11, 19), (10, 19), (16, 22), (17, 22), (18, 21), (19, 21)])

    hole = base.copy()
    put(hole, [(x, y) for x in range(9, 21) for y in range(10, 28)], DEEP)
    put(hole, [(x, 10) for x in range(9, 21)] + [(9, y) for y in range(10, 28)], DARK)
    put(hole, [(11, 27), (12, 27), (12, 26), (17, 27), (18, 27)], ROCK)
    put(hole, [(12, 26)], ROCK_HI)

    chipped = mirror.copy()   # big brick with broken-off corners and a chunk knocked out of its face
    for x0, y0, dx, dy in ((8, 10, 1, 1), (21, 10, -1, 1), (8, 27, 1, -1), (21, 27, -1, -1)):
        put(chipped, [(x0 + dx * i, y0 + dy * j) for i in range(5) for j in range(5) if i + j < 5], DEEP)
        put(chipped, [(x0 + dx * i, y0 + dy * (4 - i)) for i in range(5)], LIP)
    put(chipped, [(x, y) for x in range(12, 18) for y in range(15, 20) if abs(x - 14.5) + abs(y - 17) < 4], DEEP)
    put(chipped, [(x, 15) for x in range(13, 17)] + [(12, 16), (17, 16)], LIP)
    put(chipped, [(13, 21), (16, 22), (14, 23)], ROCK_HI)

    sooty = base.copy()   # blackened, darker brick
    soot = (24, 16, 32, 255)
    put(sooty, [(x, y) for x in range(9, 21) for y in range(11, 28) if (x + 2 * y) % 5], soot)
    put(sooty, [(x, y) for x in range(10, 20) for y in range(13, 26) if (x * y) % 3 == 0], DARK)

    plate = base.copy()   # riveted iron patch bolted over the brick
    iron, iron_hi, iron_lo = (58, 60, 78, 255), (104, 108, 128, 255), (30, 30, 44, 255)
    put(plate, [(x, y) for x in range(10, 20) for y in range(12, 25)], iron)
    put(plate, [(x, 12) for x in range(10, 20)] + [(10, y) for y in range(12, 25)], iron_hi)
    put(plate, [(x, 24) for x in range(10, 20)] + [(19, y) for y in range(12, 25)], iron_lo)
    for rx, ry in ((12, 14), (17, 14), (12, 22), (17, 22)):
        put(plate, [(rx, ry)], iron_hi)
        put(plate, [(rx + 1, ry + 1)], iron_lo)

    worn = mirror.copy()   # crumbling mortar, a split brick and loose grit
    put(worn, [(x, y) for x in range(2, 30) for y in (7, 8, 9) if (x // 3) % 2 and (x + y) % 3], DEEP)
    put(worn, [(x, y) for x in range(4, 27) for y in (28, 29, 30) if (x // 2) % 3 == 0], DEEP)
    put(worn, [(x, 10) for x in range(3, 30, 3)] + [(x, 27) for x in range(5, 26, 4)], ROCK_HI)
    crack(worn, [(15, 10), (15, 11), (14, 12), (14, 13), (15, 14), (15, 15), (16, 16), (16, 17), (15, 18), (15, 19),
                 (15, 20), (16, 21), (16, 22), (17, 23), (17, 24), (16, 25), (16, 26), (16, 27)])
    crack(worn, [(24, 12), (25, 13), (25, 14), (26, 15), (26, 16)])

    return [mirror, cracked, hole, chipped, sooty, plate, worn]


tiles = [terrain_tile((i % 3, i // 3 % 3, i // 9 % 3, i // 27 % 3)) for i in range(81)]
tiles += floor_top_variants(tiles[FLOOR_TOP])   # 81-86 (FLOOR_TOP_VARIANTS in data/terrain.ts)
tiles += fill_variants(tiles[FLOOR_FILL])        # 87-93 (FLOOR_FILL_VARIANTS)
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

# Rubble lips: art drawn over the top edge of the walkable floor so the ground line is not ruler-
# straight (collision stays flat). Each lip is 32x16 art px (one 16x16 cell at scale 0.5); the floor
# surface (the dark outline row of the floor-top tile) is lip row LIP_SURFACE. Bumps and stones rise
# up to 7 art px (3.5 world units) above it and never touch the lip's left/right 3 px, so lips and
# bare floor join anywhere. world1_lips.png holds LIP_VARIANTS lips side by side.
LIP_SURFACE, LIP_VARIANTS = 12, 6


def lips(base):
    bp = base.load()
    outline = bp[16, 16] if bp[16, 16][3] else (24, 14, 26, 255)
    hi = [(144, 69, 52, 255), (135, 67, 53, 255)]
    fill = [(127, 61, 54, 255), (121, 61, 54, 255), (129, 65, 55, 255), (116, 61, 57, 255)]
    deep = (101, 56, 60, 255)
    stone = [(110, 92, 108, 255), (86, 70, 84, 255)]
    rng = random.Random(41)
    out = []
    for v in range(LIP_VARIANTS):
        lip = Image.new('RGBA', (T, 16), (0, 0, 0, 0))
        px = lip.load()
        mask = set()
        # 1-2 rubble humps: a plateau with ragged shoulders.
        x = rng.randint(3, 6)
        for _ in range(rng.choice((1, 2, 2))):
            w = rng.randint(7, 14)
            if x + w > T - 3:
                break
            top = rng.randint(3, 7)
            for i in range(w):
                edge = min(i, w - 1 - i)
                h = max(1, min(top, 2 * edge + 1 + rng.choice((0, 1)))) if edge < 3 else top - rng.choice((0, 0, 0, 1))
                for y in range(LIP_SURFACE - h, LIP_SURFACE + 1):
                    mask.add((x + i, y))
            x += w + rng.randint(2, 5)
        for (mx, my) in mask:
            px[mx, my] = rng.choice(fill) if my < LIP_SURFACE else fill[0]
        for (mx, my) in mask:
            if my >= LIP_SURFACE:
                continue
            if (mx, my - 1) not in mask:
                px[mx, my] = outline
                if (mx, my + 1) in mask and my + 1 < LIP_SURFACE:
                    px[mx, my + 1] = rng.choice(hi)
            elif (mx - 1, my) not in mask or (mx + 1, my) not in mask:
                px[mx, my] = outline
            elif rng.random() < 0.08:
                px[mx, my] = deep
        # Loose stones on the bare stretches: 2-3 px pebbles sitting on the surface.
        for _ in range(rng.randint(1, 3)):
            sx = rng.randint(3, T - 6)
            if any((sx + d, LIP_SURFACE - 1) in mask for d in range(-1, 4)):
                continue
            sw = rng.choice((2, 3))
            c = rng.choice(stone)
            for d in range(sw):
                px[sx + d, LIP_SURFACE - 1] = c
                px[sx + d, LIP_SURFACE] = outline
            px[sx + rng.randrange(sw), LIP_SURFACE - 2] = outline
        out.append(lip)
    sheet = Image.new('RGBA', (T * LIP_VARIANTS, 16), (0, 0, 0, 0))
    for i, l in enumerate(out):
        sheet.paste(l, (i * T, 0))
    return sheet


lip_sheet = lips(tiles[FLOOR_TOP])

for out_dir in OUT_DIRS:
    os.makedirs(out_dir, exist_ok=True)
    atlas.save(os.path.join(out_dir, 'world1_terrain.png'))
    cracked.save(os.path.join(out_dir, 'world1_cracked.png'))
    lip_sheet.save(os.path.join(out_dir, 'world1_lips.png'))
    print('wrote', out_dir)
