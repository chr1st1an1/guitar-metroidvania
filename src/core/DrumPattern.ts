/**
 * The drum groove as pure data. Shared by the synth (which plays it) and by gameplay
 * (enemies that move on the kick drum), so both always agree on where the kicks are.
 */

export interface DrumStep {
  kick?: boolean;
  snare?: boolean;
  /** Hi-hat velocity 0..1. */
  hat?: number;
}

/** Eighth notes per beat. */
export const STEPS_PER_BEAT = 2;

/** One bar of eighth notes: classic heavy-metal backbeat (kicks on 1, 2&, 3, 3&). */
export const DRUM_PATTERN: DrumStep[] = [
  { kick: true, hat: 0.9 },
  { hat: 0.5 },
  { snare: true, hat: 0.8 },
  { kick: true, hat: 0.5 },
  { kick: true, hat: 0.9 },
  { kick: true, hat: 0.5 },
  { snare: true, hat: 0.8 },
  { hat: 0.6 },
];

export function drumStepAt(step: number): DrumStep {
  const n = DRUM_PATTERN.length;
  return DRUM_PATTERN[((step % n) + n) % n];
}

export const isKickStep = (step: number): boolean => !!drumStepAt(step).kick;

export const isSnareStep = (step: number): boolean => !!drumStepAt(step).snare;
