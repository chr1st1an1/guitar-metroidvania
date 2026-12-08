import Phaser from 'phaser';
import { GAME_HEIGHT, GAME_WIDTH, PALETTE } from '../../config';
import type { HitResult, RhythmEngine } from '../../core/RhythmEngine';
import { pixelText } from '../../gfx/PixelFont';
import { pin } from '../view';

const BAR_W = 300;
const BAR_H = 20;
/** Pixels between two beat markers. */
const SPACING = 56;

/**
 * Metronome strip at the bottom of the screen: beat markers slide in from both
 * sides and meet at the central strike point exactly when the drum hits.
 * Purely a view — it only reads the RhythmEngine.
 */
export class RhythmBar {
  private g: Phaser.GameObjects.Graphics;
  private label: Phaser.GameObjects.BitmapText;
  private flashColor = 0xffffff;
  private flash = 0;
  private lastHit: HitResult | null = null;
  private lastHitAge = 99;
  /** 0..1 remaining guitar-jam lock (off-beat penalty), drawn on the strike point. */
  private jam = 0;
  private readonly cx = GAME_WIDTH / 2;
  private readonly top = GAME_HEIGHT - BAR_H - 3;

  constructor(scene: Phaser.Scene, private readonly engine: RhythmEngine) {
    this.g = pin(scene.add.graphics()).setDepth(100);
    this.label = pin(pixelText(scene, this.cx, this.top - 10, '', 0xffffff).setOrigin(0.5, 0)).setDepth(101);
  }

  setJam(remaining: number): void {
    this.jam = remaining;
  }

  /** Called on every judged hit. */
  showHit(hit: HitResult, charged = false): void {
    this.lastHit = hit;
    this.lastHitAge = 0;
    const on = hit.judgement === 'ON_BEAT';
    this.flashColor = on ? (charged ? PALETTE.purpleLight : PALETTE.fire) : PALETTE.steel;
    this.flash = 1;
    const timing = hit.offsetMs < 0 ? 'EARLY' : 'LATE';
    this.label.setText(on ? (charged ? 'POWER CHORD!' : 'ON-BEAT!') : `MISS - ${timing}`);
    this.label.setTint(on ? PALETTE.gold : PALETTE.blood).setAlpha(1);
  }

  update(dt: number): void {
    const e = this.engine;
    const g = this.g;
    const { cx, top } = this;
    const left = cx - BAR_W / 2;
    const midY = top + BAR_H / 2;
    const pos = e.beatPosition();
    const phase = e.phase();

    this.flash = Math.max(0, this.flash - dt * 4);
    this.lastHitAge += dt;
    if (this.lastHitAge > 0.6) this.label.setAlpha(Math.max(0, 1 - (this.lastHitAge - 0.6) * 3));

    g.clear();
    // frame
    g.fillStyle(PALETTE.black, 0.85).fillRect(left - 2, top - 2, BAR_W + 4, BAR_H + 4);
    g.fillStyle(PALETTE.coal, 1).fillRect(left, top, BAR_W, BAR_H);
    g.fillStyle(PALETTE.gunmetal, 1).fillRect(left, top, BAR_W, 1).fillRect(left, top + BAR_H - 1, BAR_W, 1);
    g.fillStyle(PALETTE.iron, 1).fillRect(left, midY, BAR_W, 1);

    // hit window zone
    const win = Math.max(2, Math.round(e.hitWindowBeats * SPACING));
    g.fillStyle(PALETTE.purpleDark, 1).fillRect(cx - win, top + 1, win * 2, BAR_H - 2);

    if (Number.isFinite(pos)) {
      const first = Math.ceil(pos) - 1;
      for (let b = first; b <= first + 4; b++) {
        if (b < 0) continue;
        const dist = (b - pos) * SPACING;
        if (dist < -4 || dist > BAR_W / 2 - 2) continue;
        const down = e.isDownbeat(b);
        const color = down ? PALETTE.fire : PALETTE.steelLight;
        const h = down ? 14 : 10;
        const w = down ? 3 : 2;
        const alpha = Math.min(1, (BAR_W / 2 - dist) / 40);
        g.fillStyle(color, alpha);
        const dx = Math.round(Math.max(0, dist));
        g.fillRect(Math.round(cx - dx - w), Math.round(midY - h / 2), w, h);
        g.fillRect(Math.round(cx + dx), Math.round(midY - h / 2), w, h);
      }
    }

    // strike point: pulses on every beat
    const pulse = Number.isFinite(pos) ? Math.max(0, 1 - phase * 3) : 0;
    const size = 5 + Math.round(pulse * 3);
    g.fillStyle(PALETTE.black, 1);
    this.diamond(g, cx, midY, size + 2);
    g.fillStyle(this.jam > 0 ? PALETTE.fireDark : pulse > 0.3 ? PALETTE.gold : PALETTE.purpleLight, 1);
    this.diamond(g, cx, midY, size);
    if (this.jam > 0) {
      // Jammed: red bar under the strike point drains until attacks unlock again.
      const w = Math.round(40 * this.jam);
      g.fillStyle(PALETTE.blood, 1).fillRect(cx - w, top + BAR_H - 3, w * 2, 2);
    }
    if (this.flash > 0) {
      g.fillStyle(this.flashColor, this.flash);
      this.diamond(g, cx, midY, size + 4 + Math.round((1 - this.flash) * 6));
    }

    // tick showing where the last hit landed (timing feedback)
    if (this.lastHit && this.lastHitAge < 1) {
      const off = (this.lastHit.offsetMs / 1000 / e.beatDuration) * SPACING;
      const x = Math.round(cx + Phaser.Math.Clamp(off, -BAR_W / 2, BAR_W / 2));
      g.fillStyle(this.lastHit.judgement === 'ON_BEAT' ? PALETTE.gold : PALETTE.blood, 1 - this.lastHitAge);
      g.fillRect(x, top + 1, 1, BAR_H - 2);
    }
  }

  private diamond(g: Phaser.GameObjects.Graphics, x: number, y: number, r: number): void {
    g.fillTriangle(x - r, y, x, y - r, x + r, y);
    g.fillTriangle(x - r, y, x, y + r, x + r, y);
  }
}
