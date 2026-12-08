import Phaser from 'phaser';
import { GAME_HEIGHT, GAME_WIDTH, PALETTE } from '../config';
import { getSynth } from '../audio/GuitarSynth';
import { generateTextures } from '../gfx/Textures';
import { createPixelFont, pixelText } from '../gfx/PixelFont';

/**
 * Generates all procedural assets, then waits for a user gesture —
 * browsers only allow an AudioContext to start after one.
 */
export class BootScene extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  create(): void {
    generateTextures(this);
    createPixelFont(this);

    this.add.tileSprite(0, 0, GAME_WIDTH, GAME_HEIGHT, 'bg').setOrigin(0);
    const cx = GAME_WIDTH / 2;
    pixelText(this, cx, 70, 'RIFF ABYSS', PALETTE.fire).setOrigin(0.5).setScale(3);
    pixelText(this, cx, 100, 'A RHYTHM METROIDVANIA', PALETTE.purpleLight).setOrigin(0.5);
    this.add.image(cx, 140, 'hero', 'attack').setScale(2);
    const prompt = pixelText(this, cx, 190, 'PRESS ANY KEY OR CLICK TO ROCK', PALETTE.chrome).setOrigin(0.5);
    pixelText(this, cx, 240, 'BEST WITH HEADPHONES', PALETTE.steel).setOrigin(0.5);
    this.tweens.add({ targets: prompt, alpha: 0.2, duration: 500, yoyo: true, repeat: -1 });

    let started = false;
    const go = async () => {
      if (started) return;
      started = true;
      await getSynth().resume();
      this.scene.start('TestRoom');
    };
    this.input.keyboard?.once('keydown', go);
    this.input.once('pointerdown', go);
  }
}
