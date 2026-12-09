/**
 * Pixel-perfect canvas scaling: the 640x360 canvas is enlarged only by whole multiples of
 * *physical* screen pixels (accounting for devicePixelRatio), so every art pixel becomes an even
 * NxN block. A non-integer stretch (e.g. 2.25x in a 1440 px window) makes 1-px details 2 or 3 px
 * wide at random, which reads as blur/wobble on the detailed hero animation.
 * The remaining space around the canvas stays as a black border.
 */
import type Phaser from 'phaser';
import { SCREEN_HEIGHT, SCREEN_WIDTH } from './config';

/** Largest whole-number scale that fits the window in physical pixels (fractional only if < 1). */
export function integerZoom(viewW: number, viewH: number, dpr: number): number {
  const fit = Math.min((viewW * dpr) / SCREEN_WIDTH, (viewH * dpr) / SCREEN_HEIGHT);
  const k = fit >= 1 ? Math.floor(fit + 1e-6) : fit;
  return k / dpr; // CSS zoom: k physical pixels per canvas pixel
}

export function enablePixelPerfectScale(game: Phaser.Game): void {
  const apply = () => game.scale.setZoom(integerZoom(window.innerWidth, window.innerHeight, window.devicePixelRatio || 1));
  apply();
  // Fires on window resize and on browser zoom (which changes devicePixelRatio).
  window.addEventListener('resize', apply);
}
