# guitar-metroidvania

Metroidvania guitar pixel art rhythmic game — 2D Rhythm-Metroidvania w TypeScript + Vite + Phaser 3.

- Design: [`GDD.md`](GDD.md)
- Instrukcje techniczne dla agentów: [`AGENTS.md`](AGENTS.md)
- Port do Godot 4: [`godot/README.md`](godot/README.md)

## Uruchomienie

```bash
npm install
npm run dev
```

## Sterowanie (Vertical Slice, Świat 1 — 120 BPM)

| Akcja | Klawisze |
|-------|----------|
| Ruch | ← → / A D |
| Skok | Spacja / W / ↑ / Z / K (przytrzymaj = wyżej) |
| Riff | J / X — w takt = ON-BEAT (3× obrażeń, dłuższa fala, Gain); pudło zacina gitarę na 0,7 s, max jeden atak na beat |
| Atak naładowany | z kostką Distortion: przytrzymaj J/X i puść w takt |
| Restart | R |
| Podgląd wciśniętych klawiszy (diagnoza ghostingu) | F2 |

Cel: zdobądź kostkę Distortion na górnej półce i rozbij popękaną barierę po prawej.
