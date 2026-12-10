/**
 * Which tile a solid '#' cell of a room map gets. Pure data logic, no Phaser — the Godot port
 * (godot/scripts/world/slice_builder.gd, wall_tile()) uses the same rule, so both look identical.
 *
 * Edges: top surface -> ledge, underside -> ceiling. Everything else is wall fill, varied by a
 * deterministic hash of the cell: mostly bricks, some mirrored bricks, rare lava-vein bricks
 * (never near a cracked barrier 'C', which must stay recognizable), rare plates, and dark
 * cracked stone only inside thick masses (cells with solid on all four sides).
 */
export const WALL_TILES = {
  stone: 0,
  top: 1,
  stoneAlt: 2,
  ceiling: 3,
  bricksLava: 4,
  rubble: 5,
  rubbleAlt: 6,
  plateChain: 7,
  plateCrown: 8,
  plateVent: 9,
} as const;

/** Tiles in the full World 1 sheet; a smaller sheet (procedural fallback, 4 tiles) gets no variants. */
export const WALL_TILE_COUNT = 10;

export function wallTile(room: readonly string[], r: number, c: number, variants: boolean): number {
  const at = (rr: number, cc: number): string => room[rr]?.[cc] ?? '#'; // outside the map counts as solid
  const solid = (rr: number, cc: number): boolean => at(rr, cc) === '#';
  if (r > 0 && !solid(r - 1, c)) return WALL_TILES.top;
  if (r < room.length - 1 && !solid(r + 1, c) && at(r + 1, c) !== 'C') return WALL_TILES.ceiling;
  const h = (c * c * 7 + r * r * 13 + c * r * 5 + c * 3 + r) % 31;
  if (!variants) return h < 8 ? WALL_TILES.stoneAlt : WALL_TILES.stone;
  const deep = solid(r - 1, c) && solid(r + 1, c) && solid(r, c - 1) && solid(r, c + 1);
  let nearBarrier = false;
  for (let dr = -2; dr <= 2; dr++) for (let dc = -2; dc <= 2; dc++) if (at(r + dr, c + dc) === 'C') nearBarrier = true;
  if (h === 0) return WALL_TILES.plateChain + (c % 3);
  if (h < 3 && !nearBarrier) return WALL_TILES.bricksLava;
  if (deep && h < 10) return WALL_TILES.rubble + ((r + c) % 2);
  if (h < 8) return WALL_TILES.stoneAlt;
  return WALL_TILES.stone;
}
