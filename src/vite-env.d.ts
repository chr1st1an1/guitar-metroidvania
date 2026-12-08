/// <reference types="vite/client" />

/** Hero PNGs found in public/ at build time (URLs relative to the site root). */
declare module 'virtual:hero-assets' {
  const assets: {
    /** Run animation frames, in natural name order. */
    runFrames: string[];
    /** Single-pose files present in public/assets (hero_*.png). */
    poses: string[];
  };
  export default assets;
}
