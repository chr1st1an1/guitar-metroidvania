import { readdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin } from 'vite';

/**
 * The browser cannot list a directory, so hero art is discovered at build/dev time and exposed as
 * `virtual:hero-assets`: the run-animation frames (from the first of these folders under public/
 * that holds PNGs, in natural name order) and the single-pose PNGs present in public/assets.
 */
const ROOT = dirname(fileURLToPath(import.meta.url));
const RUN_FRAME_DIRS = ['assets/hero_run_annimation', 'assets/hero_run_animation', 'run'];

function heroAssets(): Plugin {
  const id = 'virtual:hero-assets';
  const resolved = '\0' + id;
  const poses = (): string[] => {
    try {
      return readdirSync(resolve(ROOT, 'public', 'assets'))
        .filter((f) => /^hero_.*\.png$/i.test(f))
        .map((f) => `assets/${f}`);
    } catch {
      return [];
    }
  };
  const runFrames = (): string[] => {
    for (const dir of RUN_FRAME_DIRS) {
      try {
        const files = readdirSync(resolve(ROOT, 'public', dir))
          .filter((f) => f.toLowerCase().endsWith('.png'))
          .sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
        if (files.length) return files.map((f) => `${dir}/${f}`);
      } catch {
        // folder missing: try the next one
      }
    }
    return [];
  };
  return {
    name: 'hero-assets',
    resolveId: (source) => (source === id ? resolved : null),
    load: (lid) =>
      lid === resolved ? `export default ${JSON.stringify({ runFrames: runFrames(), poses: poses() })};` : null,
    configureServer(server) {
      // Re-list when frames are added/removed while `npm run dev` is running.
      const reload = (file: string) => {
        if (!file.endsWith('.png')) return;
        const mod = server.moduleGraph.getModuleById(resolved);
        if (mod) server.moduleGraph.invalidateModule(mod);
      };
      server.watcher.on('add', reload);
      server.watcher.on('unlink', reload);
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [heroAssets()],
  build: {
    target: 'es2022',
    chunkSizeWarningLimit: 2000,
  },
});
