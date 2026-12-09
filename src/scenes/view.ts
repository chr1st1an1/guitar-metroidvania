/**
 * Camera / screen helpers for the integer render scale.
 *
 * The game logic works in world units (GAME_WIDTH x GAME_HEIGHT visible at a time). The canvas is
 * RENDER_SCALE times larger and cameras are zoomed by RENDER_SCALE, so 16 px tiles show as 2x2
 * blocks while the 64 px hero PNGs (drawn at scale 1/RENDER_SCALE) render pixel-for-pixel.
 */
import type Phaser from 'phaser';
import { GAME_HEIGHT, GAME_WIDTH, RENDER_SCALE } from '../config';

/**
 * Under camera zoom, a scrollFactor-0 object at (x, y) is drawn relative to the camera centre,
 * so screen-fixed objects need this offset to keep using 0..GAME_WIDTH coordinates.
 */
export const FIXED_OFFSET = {
  x: (GAME_WIDTH * (RENDER_SCALE - 1)) / 2,
  y: (GAME_HEIGHT * (RENDER_SCALE - 1)) / 2,
};

type Pinnable = Phaser.GameObjects.GameObject &
  Phaser.GameObjects.Components.ScrollFactor &
  Phaser.GameObjects.Components.Transform;

/** Fixes an object to the screen, positioned in world-unit screen coordinates (0..GAME_WIDTH). */
export function pin<T extends Pinnable>(obj: T): T {
  obj.setScrollFactor(0);
  obj.x += FIXED_OFFSET.x;
  obj.y += FIXED_OFFSET.y;
  return obj;
}

/** Applies the integer zoom to a camera. */
export function setupCamera(cam: Phaser.Cameras.Scene2D.Camera): void {
  cam.setZoom(RENDER_SCALE);
  cam.setRoundPixels(true);
}

/** For static screens (no follow): show world area 0..GAME_WIDTH x 0..GAME_HEIGHT. */
export function centerStatic(cam: Phaser.Cameras.Scene2D.Camera): void {
  setupCamera(cam);
  cam.centerOn(GAME_WIDTH / 2, GAME_HEIGHT / 2);
}
