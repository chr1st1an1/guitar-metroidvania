/**
 * Three-layer parallax background (sky / far ruins / near chains) from PNGs in
 * public/assets/bg_layer/, with procedural placeholders for any file that is missing.
 *
 * Layer data (file, scroll factor, depth) lives in PARALLAX_LAYERS (src/config.ts) so the same
 * numbers can be copied into Godot 4 Parallax2D nodes.
 */
import Phaser from 'phaser';
import {
  GAME_HEIGHT,
  GAME_WIDTH,
  PARALLAX_DIR,
  PARALLAX_LAYERS,
  PARALLAX_PLACEHOLDER as PH,
  RENDER_SCALE,
  SCREEN_HEIGHT,
  SCREEN_WIDTH,
  type ParallaxLayerDef,
} from '../config';
import { FIXED_OFFSET, pin } from '../scenes/view';

// ------------------------------------------------------------------ loading

/** Queue the layer PNGs in a scene's preload(). A missing file gets a generated placeholder. */
export function preloadParallax(scene: Phaser.Scene): void {
  const byKey = new Map<string, ParallaxLayerDef>(PARALLAX_LAYERS.map((l) => [l.key, l]));
  scene.load.on(Phaser.Loader.Events.FILE_LOAD_ERROR, (file: Phaser.Loader.File) => {
    const def = byKey.get(file.key);
    if (!def) return;
    console.warn(`[parallax] Could not load ${file.src} — using a placeholder.`);
    makePlaceholder(scene, def);
  });
  for (const l of PARALLAX_LAYERS) {
    if (!scene.textures.exists(l.key)) scene.load.image(l.key, PARALLAX_DIR + l.file);
  }
}

/** Makes sure every layer has a texture (placeholder if the PNG never arrived) with crisp filtering. */
function ensureTextures(scene: Phaser.Scene): void {
  for (const l of PARALLAX_LAYERS) {
    if (!scene.textures.exists(l.key)) makePlaceholder(scene, l);
    scene.textures.get(l.key).setFilter(Phaser.Textures.FilterMode.NEAREST);
  }
}

/**
 * Smallest scale (in screen pixels per texture pixel) that covers the whole 640x360 screen.
 * Upscaling is rounded up to an integer so every art pixel is an even NxN block:
 * 320x180 -> 2, 640x360 -> 1, 344x192 -> 2 (a few edge pixels cropped). Larger art scales down.
 */
export function coverScale(texW: number, texH: number): number {
  const fill = Math.max(SCREEN_WIDTH / texW, SCREEN_HEIGHT / texH);
  return fill >= 1 ? Math.ceil(fill - 1e-3) : fill;
}

// ------------------------------------------------------------------ view

interface Layer {
  def: ParallaxLayerDef;
  /** Side-by-side copies of the art; repositioned every frame for seamless X looping. */
  copies: Phaser.GameObjects.Image[];
  /** Layer scale in world units (screen pixels per art pixel / RENDER_SCALE). */
  scale: number;
  /** Screen pixels per art pixel (2 for 320x180 art). */
  screenScale: number;
  /** Width of one copy in world units. */
  span: number;
}

/**
 * The background for one scene. Call update() every frame.
 *
 * Why not a TileSprite: in Phaser 3.90 a TileSprite with a non-power-of-two texture (e.g. 344x192)
 * is first redrawn — with smoothing — into a power-of-two canvas and scaled back when rendered,
 * which blurs pixel art. Plain images drawn 1:1 with NEAREST stay pixel-exact at any art size.
 */
export class ParallaxBackground {
  private readonly layers: Layer[] = [];

  constructor(scene: Phaser.Scene) {
    ensureTextures(scene);
    for (const def of PARALLAX_LAYERS) {
      const src = scene.textures.get(def.key).getSourceImage();
      const screenScale = coverScale(src.width, src.height);
      // setScale is in world units; the camera zoom (RENDER_SCALE) supplies the rest.
      const scale = screenScale / RENDER_SCALE;
      const span = src.width * scale;
      // Art taller than the screen: keep the bottom (horizon / ground), crop the top.
      const y = Math.min(0, GAME_HEIGHT - src.height * scale);
      const count = Math.ceil(GAME_WIDTH / span) + 1;
      const copies: Phaser.GameObjects.Image[] = [];
      for (let i = 0; i < count; i++) {
        copies.push(pin(scene.add.image(0, y, def.key).setOrigin(0, 0).setScale(scale).setDepth(def.depth)));
      }
      this.layers.push({ def, copies, scale, screenScale, span });
    }
  }

  update(cam: Phaser.Cameras.Scene2D.Camera): void {
    for (const { def, copies, scale, screenScale, span } of this.layers) {
      // Same as TileSprite.tilePositionX = scrollX * scrollFactor / scaleX (in art pixels).
      const tilePositionX = (cam.scrollX * def.scrollFactor) / scale;
      const wrapped = ((tilePositionX % (span / scale)) + span / scale) % (span / scale);
      // Snap to whole screen pixels so the scaled art never shimmers.
      const shift = Math.round(wrapped * screenScale) / screenScale;
      copies.forEach((img, i) => (img.x = FIXED_OFFSET.x - shift * scale + i * span));
    }
  }
}

// ------------------------------------------------------------------ placeholders

/** Deterministic PRNG so placeholders look the same every run. */
function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

const W = PH.width;
const H = PH.height;

/** fillRect that wraps around the left/right edge, so the texture tiles seamlessly in X. */
function wrapRect(g: Phaser.GameObjects.Graphics, x: number, y: number, w: number, h: number): void {
  const x0 = ((Math.round(x) % W) + W) % W;
  g.fillRect(x0, y, w, h);
  if (x0 + w > W) g.fillRect(x0 - W, y, w, h);
}

function makePlaceholder(scene: Phaser.Scene, def: ParallaxLayerDef): void {
  if (scene.textures.exists(def.key)) return;
  const g = scene.make.graphics({ x: 0, y: 0 }, false);
  if (def.depth <= -40) drawSky(g);
  else if (def.depth <= -20) drawFar(g);
  else drawNear(g);
  g.generateTexture(def.key, W, H);
  g.destroy();
}

/** Opaque sky: void -> rust -> blood bands with dithered seams, a gold eclipse and hills. */
function drawSky(g: Phaser.GameObjects.Graphics): void {
  const bands: [number, number][] = [
    [0, PH.void],
    [60, PH.rust],
    [120, PH.blood],
  ];
  bands.forEach(([y, c], i) => {
    const end = bands[i + 1]?.[0] ?? H;
    g.fillStyle(c, 1).fillRect(0, y, W, end - y);
    if (i > 0) {
      // checkerboard dither of the previous colour over the seam
      g.fillStyle(bands[i - 1][1], 1);
      for (let dy = 0; dy < 6; dy++) for (let x = (dy % 2); x < W; x += 2 + dy) g.fillRect(x, y + dy, 1, 1);
    }
  });
  // eclipse: gold ring with a void core
  const cx = 210;
  const cy = 70;
  g.fillStyle(PH.gold, 1).fillCircle(cx, cy, 15);
  g.fillStyle(PH.void, 1).fillCircle(cx, cy, 13);
  // distant hills (wrap-safe sine sum)
  g.fillStyle(PH.rust, 1);
  for (let x = 0; x < W; x++) {
    const t = (x / W) * Math.PI * 2;
    const top = Math.round(138 + Math.sin(t * 3) * 8 + Math.sin(t * 7 + 1) * 4);
    g.fillRect(x, top, 1, H - top);
  }
  g.fillStyle(PH.void, 1);
  for (let x = 0; x < W; x++) {
    const t = (x / W) * Math.PI * 2;
    const top = Math.round(156 + Math.sin(t * 4 + 2) * 5 + Math.sin(t * 9) * 2);
    g.fillRect(x, top, 1, H - top);
  }
}

/** Transparent layer with silhouettes of ruined towers and spires. */
function drawFar(g: Phaser.GameObjects.Graphics): void {
  const r = rng(4242);
  for (let i = 0; i < 9; i++) {
    const x = Math.round((i / 9) * W + r() * 20);
    const w = 8 + Math.round(r() * 14);
    const top = 70 + Math.round(r() * 50);
    g.fillStyle(PH.void, 1);
    wrapRect(g, x, top, w, H - top);
    // spire
    for (let s = 0; s < w / 2; s++) wrapRect(g, x + s, top - (w / 2 - s) * 2, w - s * 2, 2);
    // rust rim light and gold windows
    g.fillStyle(PH.rust, 1);
    wrapRect(g, x, top, 1, H - top);
    g.fillStyle(PH.gold, 1);
    for (let wy = top + 8; wy < H - 30; wy += 14) if (r() < 0.5) wrapRect(g, x + Math.floor(w / 2) - 1, wy, 2, 3);
  }
  // rubble line
  g.fillStyle(PH.void, 1);
  for (let x = 0; x < W; x++) {
    const t = (x / W) * Math.PI * 2;
    const top = Math.round(150 + Math.sin(t * 5) * 4 + Math.sin(t * 13) * 2);
    g.fillRect(x, top, 1, H - top);
  }
}

/** Transparent layer with near pillars and hanging chains. */
function drawNear(g: Phaser.GameObjects.Graphics): void {
  for (const px of [0, W / 2]) {
    g.fillStyle(PH.void, 1);
    wrapRect(g, px, 0, 18, H);
    g.fillStyle(PH.rust, 1);
    wrapRect(g, px + 2, 0, 2, H);
    wrapRect(g, px - 3, 0, 24, 5);
  }
  const r = rng(777);
  for (const cx of [48, 92, 128, 208, 252, 296]) {
    const len = 30 + Math.round(r() * 70);
    for (let y = 0; y < len; y += 5) {
      g.fillStyle(PH.rust, 1);
      wrapRect(g, cx, y, 3, 4);
      g.fillStyle(PH.void, 1);
      wrapRect(g, cx + 1, y + 1, 1, 2);
    }
    // gold hook / blood drop at the end
    g.fillStyle(r() < 0.5 ? PH.gold : PH.blood, 1);
    wrapRect(g, cx, len, 3, 3);
  }
}
