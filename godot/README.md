# Riff Abyss — port do Godot 4

Port 1:1 prototypu Vertical Slice (TypeScript + Phaser 3) do Godot 4.3+ (renderer GL Compatibility).

## Uruchomienie
1. Otwórz `godot/project.godot` w Godot 4.3 lub nowszym (pierwsze otwarcie importuje PNG).
2. Otwórz `res://tools/build_vertical_slice.gd` w edytorze skryptów i uruchom go: **File → Run** (`Ctrl+Shift+X`).
   Powstaną `res://tiles/vertical_slice_tileset.tres` (kafle 16×16 z kolizjami) i
   `res://scenes/vertical_slice.tscn` (kompletny pokój).
3. Uruchom projekt (`F5`). Scena startowa `scenes/main.tscn` ładuje `vertical_slice.tscn`; jeśli jej jeszcze nie ma,
   buduje ten sam pokój w pamięci, więc gra startuje także bez kroku 2.

Skrypt z kroku 2 uruchom ponownie po zmianie mapy (`scripts/data/test_room.gd`), grafik bohatera lub klatek animacji
(`assets/hero_running/east/`, `assets/hero_idle_annimation/`).

## Kafle platform
Teren Świata 1 pochodzi z dwóch arkuszy PixelLab w `assets/world_1_assets/`: `floor_1_tileset.png` (podłoga;
zamiennik `floor_tileset.png` — zmień `FLOOR_SHEET` w skrypcie)
i `wall_tileset.png` (ściana) — „dual-grid”, 4×4 kafle 32×32. `python3 tools/make_world1_tiles.py` (w katalogu
głównym repozytorium) składa z nich `world1_terrain.png` (atlas 81 kafli: każda ćwiartka podłoga albo ściana, plus 6 wariantów wierzchu podłogi i 7 wariantów cegieł)
i `world1_cracked.png` (bariera 32×32), tu i w `public/assets/world_1_assets/`.

W scenie: warstwa `World/Terrain` rysuje grafikę (kafle 32×32 w skali 0,5, przesunięte o pół komórki), a kolizje
zostają w `World/Tiles` i `World/Cracked` na siatce 16×16 — przezroczyste (`modulate` alfa 0), gdy grafika istnieje.
Bloki bariery to sprite'y w `World/BarrierArt`. Która komórka jest podłogą, a która ścianą, decyduje
`SliceBuilder.terrain_class()` — ta sama reguła co `terrainClass()` w `src/data/terrain.ts`.
Po zmianie kafli uruchom ponownie `tools/build_vertical_slice.gd` (Ctrl+Shift+X).

## Co odpowiada czemu
| Prototyp (Phaser) | Godot |
|---|---|
| `src/config.ts` | `scripts/config.gd` (`Cfg`) |
| `RhythmEngine` + zegar `AudioContext` | Autoload `RhythmManager` (zegar z `AudioServer`) |
| `GuitarSynth` (Web Audio) | `scripts/audio/guitar_synth.gd` + `dsp.gd` → `AudioStreamWAV` |
| `Groove`, `Health`, `AttackGate`, `MetronomeKnight`, `SnareCrawler`, `DrumPattern` | `scripts/core/*.gd` |
| `Player`, `Knight`, `Crawler` | `scripts/entities/*.gd` |
| `TestRoomScene` + ekran tytułowy `BootScene` | `scripts/world/vertical_slice.gd` |
| `ParallaxBackground` | `scripts/world/parallax_backdrop.gd` |
| `Hud`, `RhythmBar`, `KeyDebug`, `PixelFont` | `scripts/ui/*.gd` |
| proceduralne tekstury (`Textures.ts`) | `assets/generated/*.png` (wyeksportowane z działającej gry) |

## Rytm i dźwięk
- Perkusja to wyrenderowana w kodzie 4-taktowa pętla (`AudioStreamWAV`, crash co 4 takty jak w prototypie).
- Zegar gry: `pozycja pętli + AudioServer.get_time_since_last_mix() − AudioServer.get_output_latency()`, czyli to,
  co gracz właśnie słyszy. Beat 0 = początek pętli; okno ON-BEAT ±130 ms (`Cfg.RHYTHM.hit_window_ms`),
  kalibracja w `Cfg.RHYTHM.audio_offset_ms`.
- Moment ataku to chwila dotarcia zdarzenia klawisza (`_input`, włączone `agile_event_flushing`), nie następna klatka
  fizyki. Godot nie podaje znacznika czasu zdarzenia, więc dokładność zależy od częstotliwości odpytywania wejścia.
- Gitara i efekty: te same przepisy co w Web Audio (Karplus-Strong, waveshaper `((1+k)x)/(1+k|x|)` z k=60, filtry
  RBJ, obwiednie), renderowane do `AudioStreamWAV` i buforowane; riffy są przygotowywane w tle przy starcie.
  Szyny: Drums 0.7, Guitar 0.55, Sfx 0.6, Master 0.8 + kompresor (−14 dB, 4:1, 3 ms / 150 ms).

## Różnice względem prototypu
- **Odradzanie wrogów przy punkcie zapisu:** po śmierci bohater wraca do ostatniego checkpointu, a wszyscy rycerze i
  pełzacze wracają na swoje posterunki z pełnym HP i tarczą. W prototypie pokonani wrogowie zostają pokonani —
  ustaw `Cfg.CHECKPOINT.respawn_enemies = false`, żeby zachowanie było identyczne.
- **Tło paralaksy** to własny węzeł zamiast `Parallax2D`: odtwarza algorytm prototypu piksel w piksel pod zoomem
  kamery 2×. Te same liczby (`scroll_factor`, `depth`, szerokość 344) można wpisać do `Parallax2D`
  (`scroll_scale.x`, `z_index`, `repeat_size.x`).
- Wykrywanie trafień (fale, wrogowie, cios rycerza, kostka) to prostokąty jak ciała Arcade Physics; z kafelkami
  zderza się `CharacterBody2D` bohatera.
