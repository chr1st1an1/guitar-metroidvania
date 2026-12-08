# AGENTS.md — instrukcje techniczne dla agentów

## Stack
- **TypeScript** (strict) + **Vite** + **Phaser 3**.
- Konfiguracja Phasera: `pixelArt: true` (ostre piksele 16-bit), rozdzielczość wewnętrzna 384×216 (`GAME_WIDTH/GAME_HEIGHT` w `src/config.ts`;
  przybliżenie kamery zmieniaj tą rozdzielczością, nie zoomem kamery),
  skalowanie `Phaser.Scale.FIT` — nie włączaj antyaliasingu ani wygładzania tekstur.
- Fizyka: Phaser Arcade Physics.

## Komendy
```bash
npm install       # zależności
npm run dev       # serwer deweloperski Vite
npm run build     # tsc --noEmit + vite build
```

## Architektura

```
public/
  assets/                 # grafiki PNG (serwowane jako /assets/...): hero_idle, hero_run, hero_attack
src/
  main.ts                 # konfiguracja Phaser.Game
  config.ts               # stałe (rozdzielczość, paleta, tuning)
  core/
    RhythmEngine.ts       # zegar rytmu i ocena trafień — BEZ zależności od Phasera
    Groove.ts             # combo + pasek Gain — BEZ zależności od Phasera
    DrumPattern.ts        # wzór perkusji (dane) — wspólny dla syntezatora i wrogów ruszających się na stopę
    MetronomeKnight.ts    # logika Metronom-Rycerza (decyzje na każde uderzenie stopy, tarcza, HP)
  audio/
    GuitarSynth.ts        # Web Audio API: perkusja + syntetyczna gitara (Karplus-Strong + WaveShaper)
  data/
    testRoom.ts           # mapy pokojów jako tablice znaków (czyste dane)
  entities/
    Player.ts             # bohater: fizyka platformówki (coyote time, jump buffer, zmienny skok, odrzut po trafieniu)
    Knight.ts             # widok Phasera dla MetronomeKnight (sprite, tarcza, wahadło, strefa ciosu)
  gfx/
    Textures.ts           # proceduralne generowanie sprite'ów pixel art
    PixelFont.ts          # proceduralny font bitmapowy 5x7
    HeroSprites.ts        # ładowanie PNG bohatera z public/assets + fallback na sprite proceduralny
  scenes/
    BootScene.ts          # generowanie tekstur, ekran "kliknij aby zacząć" (odblokowanie AudioContext)
    TestRoomScene.ts      # pokój testowy (Świat 1)
    ui/RhythmBar.ts       # metronom na dole ekranu (tylko odczyt RhythmEngine)
    ui/Hud.ts             # Gain, combo, sloty ekwipunku
```

### Zasady
1. **Logika gry i zegar rytmu są oddzielone od Phasera.** `src/core/` nie może importować `phaser`.
   `RhythmEngine` operuje na czasie w sekundach pobieranym z funkcji zegara (w grze: `AudioContext.currentTime`),
   dzięki czemu jest testowalny i deterministyczny.
2. **Jedno źródło czasu:** pozycja w rytmie zawsze wynika z `AudioContext.currentTime`, nigdy z `delta` klatki
   ani `Date.now()`. Sceny jedynie *czytają* stan `RhythmEngine` i rysują go.
3. **Dźwięk wyłącznie z Web Audio API** (`src/audio/GuitarSynth.ts`): perkusja (stopa + werbel + hi-hat)
   w zadanym BPM planowana z wyprzedzeniem (lookahead scheduler), syntetyczna gitara — czysta przy pudle,
   przesterowana (WaveShaper) przy trafieniu w rytm. **Nie używaj zewnętrznych plików MP3/WAV/OGG.**
4. **Grafika proceduralna:** tymczasowe sprite'y generuj przez `Phaser.GameObjects.Graphics` /
   Canvas → `generateTexture`. Paleta: czerń, stal, purpura, ogień (patrz `PALETTE` w `src/config.ts`).
   Wyjątek uzgodniony: bohater używa grafik PNG z `public/assets/` (`hero_idle/run/attack.png`, 64×64,
   wyświetlane w skali `HERO_ART.scale`); proceduralny sprite zostaje jako fallback, gdy plik się nie wczyta.
   Każdy nowy plik graficzny ładuj w `preload()`, z filtrem NEAREST i z fallbackiem. Innych plików graficznych
   nie dodawaj, dopóki nie zostanie to uzgodnione.
5. **Wrogowie w rytmie:** logikę wroga trzymaj w `src/core/` jako klasę bez Phasera, wywoływaną zdarzeniami
   rytmu (`RhythmEngine.createStepPoller` + `DrumPattern`); encja w `src/entities/` jedynie animuje jej decyzje.
   Nie przesuwaj wrogów w rytmie na podstawie `delta` klatki.
6. **Timing wejścia:** ataki odczytuj z surowych zdarzeń DOM (`KeyboardEvent.timeStamp` →
   `GuitarSynth.eventTimeToClock`), a nie z pętli `update` — inaczej ocena trafień ma do 16 ms błędu.
7. Stałe tuningowe (prędkości, okna trafień, obrażenia) trzymaj w `src/config.ts`, nie w scenach.
8. Teksty w UI gry po angielsku (krótkie, w stylu arcade); dokumentacja projektowa po polsku.

## Przed commitem
- **Zawsze uruchom `npm run build` i napraw wszystkie błędy TypeScript przed zatwierdzeniem kodu.**
- Nie commituj `node_modules/` ani `dist/`.
- Aktualizuj `GDD.md`, gdy zmienia się design, oraz ten plik, gdy zmienia się architektura.
