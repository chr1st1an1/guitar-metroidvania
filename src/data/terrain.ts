/**
 * Room-map terrain rules, pure data logic (no Phaser). The Godot port (godot/scripts/world/
 * slice_builder.gd: terrain_class, terrain_tile, fallback_tile) uses the same rules — change both.
 *
 * World 1 art (tools/make_world1_tiles.py -> world1_terrain.png) is a "dual grid": 32x32 tiles
 * drawn at scale 0.5 on the corners between map cells (offset by half a cell). Each tile's four
 * quadrants show the four cells around its corner, each empty, floor or wall. Collision still
 * uses the plain 16x16 cell grid, so gameplay does not depend on the art.
 */
export const TERRAIN = { empty: 0, floor: 1, wall: 2 } as const;

/** Tiles per row of world1_terrain.png (9x9 = 81 = 3^4 corner combinations). */
export const TERRAIN_ATLAS_COLUMNS = 9;

/** Procedural fallback sheet (gfx/Textures.ts), used when world1_terrain.png is missing. */
export const FALLBACK_TILES = { stone: 0, top: 1, stoneAlt: 2, ceiling: 3 } as const;

/** Length of the run of solid '#' cells through (r, c) along one axis. */
function run(room: readonly string[], r: number, c: number, dr: number, dc: number): number {
  let n = 0;
  for (let rr = r, cc = c; room[rr]?.[cc] === '#'; rr += dr, cc += dc) n++;
  for (let rr = r - dr, cc = c - dc; room[rr]?.[cc] === '#'; rr -= dr, cc -= dc) n++;
  return n;
}

/**
 * Class of a solid cell on its own: wall when its solid run is taller than it is wide (border
 * walls, pillars, narrow blocks) — but only the middle column of such a mass, so there are no
 * rows of identical columns side by side; everything else is floor (ground, platforms, ceiling).
 */
function baseClass(room: readonly string[], r: number, c: number): number {
  if (room[r][c] !== '#') return TERRAIN.empty;
  if (run(room, r, c, 1, 0) <= run(room, r, c, 0, 1)) return TERRAIN.floor;
  let lo = c;
  let hi = c;
  while (room[r][lo - 1] === '#') lo--;
  while (room[r][hi + 1] === '#') hi++;
  return c === Math.floor((lo + hi) / 2) ? TERRAIN.wall : TERRAIN.floor;
}

/**
 * Empty, floor or wall. A wall column continues up and down through the solid cells it touches
 * (floor under a block, the ceiling above a pillar), so it runs to the edge of the map.
 * Cells outside the map repeat the nearest edge cell, so the border reaches past the screen.
 */
export function terrainClass(room: readonly string[], r: number, c: number): number {
  const rr = Math.min(Math.max(r, 0), room.length - 1);
  const cc = Math.min(Math.max(c, 0), room[rr].length - 1);
  const own = baseClass(room, rr, cc);
  if (own !== TERRAIN.floor) return own;
  for (const dr of [-1, 1]) {
    for (let y = rr + dr; room[y]?.[cc] === '#'; y += dr) {
      if (baseClass(room, y, cc) === TERRAIN.wall) return TERRAIN.wall;
    }
  }
  return TERRAIN.floor;
}

/** Atlas index of the walkable floor surface (corners: top two empty, bottom two floor). */
export const FLOOR_TOP = 9 + 27;
/** Variants of FLOOR_TOP (atlas 81..86: mirrored, cracked, lava seam, broken ledge, rubble, scorched). */
export const FLOOR_TOP_VARIANTS = 6;
/** Atlas index of the brick fill (all four corners floor). */
export const FLOOR_FILL = 1 + 3 + 9 + 27;
/** Variants of FLOOR_FILL (atlas 87..93: mirrored, cracked, missing brick, chipped, sooty, iron plate, worn mortar). */
export const FLOOR_FILL_VARIANTS = 7;

/** Atlas index of the dual-grid tile on the corner above-left of cell (vr, vc); 0 = nothing. */
export function terrainTile(room: readonly string[], vr: number, vc: number): number {
  const i =
    terrainClass(room, vr - 1, vc - 1) +
    3 * terrainClass(room, vr - 1, vc) +
    9 * terrainClass(room, vr, vc - 1) +
    27 * terrainClass(room, vr, vc);
  // Variants picked by a fixed hash of the position: about half of the walkable floor, 40% of the bricks.
  if (i === FLOOR_TOP) {
    const h = (vc * vc * 7 + vr * 5 + vc * 3) % 13;
    return h < FLOOR_TOP_VARIANTS ? 81 + h : i;
  }
  if (i === FLOOR_FILL) {
    const h = (vc * vc * 7 + vr * vr * 11 + vc * vr * 3 + vr) % 17;
    return h < FLOOR_FILL_VARIANTS ? 81 + FLOOR_TOP_VARIANTS + h : i;
  }
  return i;
}

/** Fallback tile of a solid cell: ledge on top, ceiling underneath, stone elsewhere. */
export function fallbackTile(room: readonly string[], r: number, c: number): number {
  const solid = (rr: number, cc: number): boolean => (room[rr]?.[cc] ?? '#') === '#';
  if (r > 0 && !solid(r - 1, c)) return FALLBACK_TILES.top;
  if (r < room.length - 1 && !solid(r + 1, c) && room[r + 1][c] !== 'C') return FALLBACK_TILES.ceiling;
  return (c * 7 + r * 13) % 11 === 0 ? FALLBACK_TILES.stoneAlt : FALLBACK_TILES.stone;
}
