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
 * Empty, floor or wall. A solid cell is in a wall mass when its solid run is taller than it is wide
 * (border walls, pillars, narrow blocks), otherwise floor (ground, platforms, ceiling). Only the
 * middle column of a wall mass is drawn as wall (no rows of identical columns side by side).
 * Cells outside the map repeat the nearest edge cell, so the border reaches past the screen.
 */
export function terrainClass(room: readonly string[], r: number, c: number): number {
  const rr = Math.min(Math.max(r, 0), room.length - 1);
  const cc = Math.min(Math.max(c, 0), room[rr].length - 1);
  if (room[rr][cc] !== '#') return TERRAIN.empty;
  if (run(room, rr, cc, 1, 0) <= run(room, rr, cc, 0, 1)) return TERRAIN.floor;
  // A wall mass several cells wide gets a single wall column in its middle; the rest is floor fill.
  let lo = cc;
  let hi = cc;
  while (room[rr][lo - 1] === '#') lo--;
  while (room[rr][hi + 1] === '#') hi++;
  return cc === Math.floor((lo + hi) / 2) ? TERRAIN.wall : TERRAIN.floor;
}

/** Atlas index of the dual-grid tile on the corner above-left of cell (vr, vc); 0 = nothing. */
export function terrainTile(room: readonly string[], vr: number, vc: number): number {
  return (
    terrainClass(room, vr - 1, vc - 1) +
    3 * terrainClass(room, vr - 1, vc) +
    9 * terrainClass(room, vr, vc - 1) +
    27 * terrainClass(room, vr, vc)
  );
}

/** Fallback tile of a solid cell: ledge on top, ceiling underneath, stone elsewhere. */
export function fallbackTile(room: readonly string[], r: number, c: number): number {
  const solid = (rr: number, cc: number): boolean => (room[rr]?.[cc] ?? '#') === '#';
  if (r > 0 && !solid(r - 1, c)) return FALLBACK_TILES.top;
  if (r < room.length - 1 && !solid(r + 1, c) && room[r + 1][c] !== 'C') return FALLBACK_TILES.ceiling;
  return (c * 7 + r * 13) % 11 === 0 ? FALLBACK_TILES.stoneAlt : FALLBACK_TILES.stone;
}
