import Phaser from 'phaser';
import { GAME_HEIGHT, PALETTE } from '../../config';
import { pixelText } from '../../gfx/PixelFont';
import { pin } from '../view';

const NAMES: Record<string, string> = {
  ArrowLeft: 'LEFT',
  ArrowRight: 'RIGHT',
  ArrowUp: 'UP',
  ArrowDown: 'DOWN',
  Space: 'SPACE',
};

/**
 * Input check overlay (toggle with F2): lists the keys the browser currently reports as held,
 * straight from DOM events. If a key you are pressing is missing here, the keyboard itself is not
 * sending it (key ghosting) — the game never received it.
 */
export class KeyDebug {
  private readonly held = new Set<string>();
  private readonly text: Phaser.GameObjects.BitmapText;
  private visible = false;

  constructor(scene: Phaser.Scene) {
    this.text = pin(pixelText(scene, 4, GAME_HEIGHT - 40, '', PALETTE.gold)).setDepth(120).setVisible(false);
    window.addEventListener('keydown', this.onDown);
    window.addEventListener('keyup', this.onUp);
    window.addEventListener('blur', this.onBlur);
    scene.events.once(Phaser.Scenes.Events.SHUTDOWN, () => this.destroy());
  }

  private readonly onDown = (e: KeyboardEvent): void => {
    if (e.code === 'F2') {
      e.preventDefault();
      if (!e.repeat) this.visible = !this.visible;
    } else this.held.add(e.code);
    this.render();
  };

  private readonly onUp = (e: KeyboardEvent): void => {
    this.held.delete(e.code);
    this.render();
  };

  private readonly onBlur = (): void => {
    this.held.clear();
    this.render();
  };

  private render(): void {
    const keys = [...this.held].map((c) => NAMES[c] ?? c.replace(/^Key|^Digit/, ''));
    this.text.setVisible(this.visible).setText(`KEYS (${keys.length}): ${keys.join(' + ') || '-'}`);
  }

  private destroy(): void {
    window.removeEventListener('keydown', this.onDown);
    window.removeEventListener('keyup', this.onUp);
    window.removeEventListener('blur', this.onBlur);
  }
}
