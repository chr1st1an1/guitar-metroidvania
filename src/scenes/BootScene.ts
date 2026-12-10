import Phaser from 'phaser';
import { GAME_HEIGHT, GAME_WIDTH, PALETTE } from '../config';
import { getSynth } from '../audio/GuitarSynth';
import { configureHeroSprites, preloadHeroSprites, resolveHeroLook } from '../gfx/HeroSprites';
import { generateTextures, preloadWorldTiles } from '../gfx/Textures';
import { createPixelFont, pixelText } from '../gfx/PixelFont';
import { ParallaxBackground, preloadParallax } from '../gfx/Parallax';
import { centerStatic, pin } from './view';

/**
 * Generates all procedural assets, then waits for a user gesture —
 * browsers only allow an AudioContext to start after one.
 */
export class BootScene extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  preload(): void {
    preloadHeroSprites(this);
    preloadParallax(this);
    preloadWorldTiles(this);
  }

  create(): void {
    configureHeroSprites(this);
    generateTextures(this);
    createPixelFont(this);
    centerStatic(this.cameras.main);

    new ParallaxBackground(this).update(this.cameras.main);
    // Darken the backdrop so the title reads clearly.
    pin(this.add.rectangle(0, 0, GAME_WIDTH, GAME_HEIGHT, PALETTE.void, 0.45).setOrigin(0));
    const cx = GAME_WIDTH / 2;
    const H = GAME_HEIGHT;
    pixelText(this, cx, H * 0.24, 'RIFF ABYSS', PALETTE.fire).setOrigin(0.5).setScale(3);
    pixelText(this, cx, H * 0.36, 'A RHYTHM METROIDVANIA', PALETTE.purpleLight).setOrigin(0.5);
    const hero = resolveHeroLook(this, 'attack', 'attack');
    // Same scale as in game: PNG art renders pixel-for-pixel.
    this.add.image(cx, H * 0.53, hero.key, hero.frame).setScale(hero.scale);
    const prompt = pixelText(this, cx, H * 0.72, 'PRESS ANY KEY OR CLICK TO ROCK', PALETTE.chrome).setOrigin(0.5);
    pixelText(this, cx, H * 0.88, 'BEST WITH HEADPHONES', PALETTE.steel).setOrigin(0.5);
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
