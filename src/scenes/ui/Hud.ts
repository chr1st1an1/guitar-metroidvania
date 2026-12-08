import Phaser from 'phaser';
import { GAME_WIDTH, PALETTE } from '../../config';
import type { Groove } from '../../core/Groove';
import type { RhythmEngine } from '../../core/RhythmEngine';
import { pixelText } from '../../gfx/PixelFont';

/** Top-of-screen HUD: Gain meter, combo, equipment slots, world/BPM readout. */
export class Hud {
  private g: Phaser.GameObjects.Graphics;
  private combo: Phaser.GameObjects.BitmapText;
  private maxLabel: Phaser.GameObjects.BitmapText;
  private pedalIcon: Phaser.GameObjects.Image;
  private shownGain = 0;
  private time = 0;

  constructor(
    scene: Phaser.Scene,
    private readonly engine: RhythmEngine,
    private readonly groove: Groove,
    worldName: string,
  ) {
    const fix = <T extends Phaser.GameObjects.Components.ScrollFactor & Phaser.GameObjects.Components.Depth>(o: T) =>
      o.setScrollFactor(0).setDepth(100);
    this.g = fix(scene.add.graphics());
    fix(pixelText(scene, 6, 5, 'GAIN', PALETTE.fireLight));
    this.maxLabel = fix(pixelText(scene, 136, 5, 'MAX!', PALETTE.gold)).setVisible(false);
    this.combo = fix(pixelText(scene, 6, 17, '', PALETTE.steelLight));
    fix(pixelText(scene, GAME_WIDTH - 6, 5, `W1 ${worldName}`, PALETTE.purpleLight)).setOrigin(1, 0);
    fix(pixelText(scene, GAME_WIDTH - 16, 15, `${engine.bpm} BPM`, PALETTE.steelLight)).setOrigin(1, 0);
    // equipment slot
    this.pedalIcon = fix(scene.add.image(GAME_WIDTH - 22, 34, 'pedal')).setTint(PALETTE.iron).setAlpha(0.6);
  }

  setPedal(owned: boolean): void {
    this.pedalIcon.clearTint().setAlpha(owned ? 1 : 0.6);
    if (!owned) this.pedalIcon.setTint(PALETTE.iron);
  }

  update(dt: number): void {
    this.time += dt;
    const g = this.g;
    g.clear();
    // Gain meter
    const x = 32;
    const y = 5;
    const w = 100;
    const h = 7;
    this.shownGain += (this.groove.gainRatio - this.shownGain) * Math.min(1, dt * 12);
    g.fillStyle(PALETTE.black, 1).fillRect(x - 1, y - 1, w + 2, h + 2);
    g.fillStyle(PALETTE.coal, 1).fillRect(x, y, w, h);
    const fillW = Math.round(w * this.shownGain);
    if (fillW > 0) {
      g.fillStyle(PALETTE.fireDark, 1).fillRect(x, y, fillW, h);
      g.fillStyle(PALETTE.fire, 1).fillRect(x, y, fillW, h - 3);
      g.fillStyle(PALETTE.fireLight, 1).fillRect(x, y, fillW, 1);
    }
    for (let i = 1; i < 10; i++) g.fillStyle(PALETTE.black, 0.6).fillRect(x + i * 10, y, 1, h);
    const full = this.groove.isGainFull;
    this.maxLabel.setVisible(full && Math.floor(this.time * 6) % 2 === 0);

    this.combo.setText(this.groove.combo > 1 ? `COMBO X${this.groove.combo}` : '');
    this.combo.setTint(this.groove.combo >= 8 ? PALETTE.gold : PALETTE.steelLight);

    // metronome LED next to BPM readout
    const led = this.engine.phase() < 0.18;
    g.fillStyle(PALETTE.black, 1).fillRect(GAME_WIDTH - 12, 15, 6, 6);
    g.fillStyle(led ? (this.engine.isDownbeat(this.engine.currentBeat()) ? PALETTE.fire : PALETTE.gold) : PALETTE.iron, 1);
    g.fillRect(GAME_WIDTH - 11, 16, 4, 4);

    // equipment slot frame
    g.fillStyle(PALETTE.black, 0.8).fillRect(GAME_WIDTH - 32, 25, 20, 19);
    g.lineStyle(1, PALETTE.gunmetal, 1).strokeRect(GAME_WIDTH - 31.5, 25.5, 19, 18);
  }
}
