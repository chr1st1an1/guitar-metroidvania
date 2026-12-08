/**
 * World 1 — test room (vertical slice). Pure data, no Phaser.
 *
 * Legend:
 *   #  solid stone            C  cracked barrier (needs an ON-BEAT charged Distortion attack)
 *   S  player spawn           P  Distortion pedal pickup
 *   D  training dummy         A  amp stack (decor, 2x2 tiles, anchored bottom-left)
 *   T  wall torch (decor)     E  exit gate (anchored bottom-left)
 *   K  Armored Metronome Knight (patrols along its floor, moves only on kick drums)
 */
export const TEST_ROOM: string[] = [
  '############################################################',
  '#...........................................######.........#',
  '#...........................................######.........#',
  '#...........................................######.........#',
  '#...............................P...........######.........#',
  '#...........................#########.......######.........#',
  '#..................T........................######.........#',
  '#...........................................######.........#',
  '#....................#####..................######.........#',
  '#.......T..........................T........######..T......#',
  '#...............................................CC.........#',
  '#.............#####.............................CC.........#',
  '#.....................................##........CC.........#',
  '#.A..S.....D...........D.........K....##.A......CC.....E...#',
  '############################################################',
  '############################################################',
  '############################################################',
];

export interface RoomSign {
  col: number;
  row: number;
  text: string;
}

export const TEST_ROOM_SIGNS: RoomSign[] = [
  { col: 3, row: 8, text: 'ARROWS/WASD: MOVE   SPACE: JUMP' },
  { col: 3, row: 10, text: 'J/X: RIFF - HIT ON THE BEAT FOR 2X!' },
  { col: 20, row: 6, text: 'SOMETHING LOUD UP THERE...' },
  { col: 34, row: 11, text: 'CRACKED BARRIER AHEAD' },
];
