import Phaser from 'phaser';
import { GAME_HEIGHT, GAME_WIDTH, PALETTE, PLAYER, RENDER_SCALE } from './config';
import { BootScene } from './scenes/BootScene';
import { TestRoomScene } from './scenes/TestRoomScene';
import { enablePixelPerfectScale } from './screen';

const game = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: GAME_WIDTH * RENDER_SCALE,
  height: GAME_HEIGHT * RENDER_SCALE,
  backgroundColor: PALETTE.void,
  pixelArt: true,
  roundPixels: true,
  scale: {
    // Size is driven by enablePixelPerfectScale (whole-pixel zoom only).
    mode: Phaser.Scale.NONE,
    autoCenter: Phaser.Scale.CENTER_BOTH,
  },
  physics: {
    default: 'arcade',
    arcade: {
      gravity: { x: 0, y: PLAYER.gravity },
      debug: false,
    },
  },
  scene: [BootScene, TestRoomScene],
});

enablePixelPerfectScale(game);

// Handy for debugging in the browser console.
(window as unknown as { game: Phaser.Game }).game = game;
