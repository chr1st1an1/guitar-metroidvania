# AGENTS.md — instrukcje techniczne dla agentów

> **Od teraz gra rozwijana jest wyłącznie w Godot 4 (`godot/`).** Prototyp w Phaserze (`src/`, `public/`) jest
> zamrożony jako wzorzec i demo w przeglądarce — nie przenoś do niego zmian ani nie utrzymuj zgodności 1:1.
> Nowe grafiki trafiają do `godot/assets/` (pliki wrzucone do `public/assets/` kopiuj do Godota).

## Stack
- **TypeScript** (strict) + **Vite** + **Phaser 3**.
- Konfiguracja Phasera: `pixelArt: true` (ostre piksele 16-bit), widoczny obszar świata 320×180 jednostek
  (`GAME_WIDTH/GAME_HEIGHT` w `src/config.ts`), renderowany w skali całkowitej `RENDER_SCALE` = 2 (bazowa rozdzielczość ekranu 640×360 = płótno,
  kamery z zoomem 2×). Kafle 16 px wyświetlają się jako bloki 2×2, a PNG bohatera (64 px) 1:1.
  Przybliżenie zmieniaj przez `GAME_WIDTH/GAME_HEIGHT`; zoom kamery tylko całkowity, przez `setupCamera`.
  Kamera w poziomie trzyma bohatera sztywno (`CAMERA.lerpX = 1`) — wygładzony lerp przy zaokrąglaniu pikseli
  powoduje drganie bohatera o piksel co klatkę (rozmyta animacja biegu).
  Obiekty przypięte do ekranu (HUD) twórz przez `pin()` z `src/scenes/view.ts` — samo `setScrollFactor(0)`
  przy zoomie przesuwa je poza ekran,
  skalowanie płótna tylko całkowite w fizycznych pikselach (`src/screen.ts`, z uwzględnieniem `devicePixelRatio`;
  wolne miejsce to czarna ramka) — nie wracaj do `Scale.FIT`, nie włączaj antyaliasingu ani wygładzania tekstur.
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
  assets/                 # grafiki PNG (serwowane jako /assets/...): hero_idle, hero_run, hero_jump (opc.), hero_attack
    hero_run_annimation/  # klatki animacji biegu (dowolne nazwy, odtwarzane w kolejności naturalnej)
    bg_layer/             # tło paralaksy: bg_layer_1_sky.png, bg_layer_2_far.png, bg_layer_3_near.png
    world_1_assets/       # grafika terenu Świata 1: world1_terrain.png (atlas kafli 32x32, 9 w rzędzie), world1_cracked.png (32x32)
tools/make_world1_tiles.py  # składa atlas terenu z arkuszy PixelLab godot/assets/world_1_assets/{floor_1,wall}_tileset.png
tools/make_cave_tiles.py    # atlas terenu jaskiń godot/assets/caves/cave_terrain.png z arkusza PixelLab cave-stone (jeden teren)
vite.config.ts            # plugin `virtual:hero-assets`: lista PNG bohatera generowana w czasie budowania
src/
  main.ts                 # konfiguracja Phaser.Game
  screen.ts               # skalowanie pixel-perfect: całkowity zoom płótna 640×360 do okna
  config.ts               # stałe (rozdzielczość, paleta, tuning)
  core/
    RhythmEngine.ts       # zegar rytmu i ocena trafień — BEZ zależności od Phasera
    Groove.ts             # combo + pasek Gain — BEZ zależności od Phasera
    DrumPattern.ts        # wzór perkusji (dane) — wspólny dla syntezatora i wrogów ruszających się na stopę
    MetronomeKnight.ts    # logika Metronom-Rycerza (decyzje na każde uderzenie stopy, tarcza, HP)
    SnareCrawler.ts       # logika Werblowego Pełzacza (skok na każdy werbel, bez tarczy)
    AttackGate.ts         # anty-mash: cooldown jeden atak na beat, zacięcie gitary po pudle
    Health.ts             # punkty życia (gracz)
  audio/
    GuitarSynth.ts        # Web Audio API: perkusja + syntetyczna gitara (Karplus-Strong + WaveShaper)
  data/
    testRoom.ts           # mapy pokojów jako tablice znaków (czyste dane, legenda w pliku)
    terrain.ts            # reguły terenu: podłoga/ściana, indeks kafla dual-grid, kafle zastępcze
  entities/
    Player.ts             # bohater: fizyka platformówki (coyote time, jump buffer, zmienny skok, odrzut po trafieniu)
    Knight.ts             # widok Phasera dla MetronomeKnight (sprite, tarcza, wahadło, strefa ciosu)
    Crawler.ts            # widok Phasera dla SnareCrawler (animacja skoku)
  gfx/
    Textures.ts           # proceduralne generowanie sprite'ów pixel art
    PixelFont.ts          # proceduralny font bitmapowy 5x7
    HeroSprites.ts        # PNG bohatera: pozy + animacja biegu, linia stóp, łańcuch fallbacków do sprite'a proceduralnego
    Parallax.ts           # 3-warstwowe tło paralaksy (kopie Image zapętlone w X) + zastępcze tekstury przy braku PNG
  scenes/
    BootScene.ts          # generowanie tekstur, ekran "kliknij aby zacząć" (odblokowanie AudioContext)
    TestRoomScene.ts      # pokój testowy (Świat 1)
    view.ts               # zoom kamer (RENDER_SCALE) i pin() dla elementów przypiętych do ekranu
    ui/RhythmBar.ts       # metronom na dole ekranu (tylko odczyt RhythmEngine)
    ui/Hud.ts             # pasek HP, Gain, combo, sloty ekwipunku
    ui/KeyDebug.ts        # F2: lista klawiszy trzymanych wg zdarzeń DOM (diagnoza ghostingu klawiatury)
```

### Port Godot 4 (`godot/`)

```
godot/
  project.godot            # 768x432 (świat 384x216, kamera oddalona o 20% względem Phasera), stretch canvas_items + keep (+ integer), filtr Nearest, Input Map, Autoload RhythmManager
  assets/                  # kopia public/assets + assets/generated/ (proceduralne tekstury wyeksportowane z Phasera do PNG)
                           # world_1_assets/: arkusze PixelLab floor_1_ (lub floor_) i wall_tileset.png + atlas z tools/make_world1_tiles.py
                           # caves/: tło Caves_background.png, arkusz PixelLab pixellab-tileset-cave-stone-ffc57eb0.png + atlas cave_terrain.png (tools/make_cave_tiles.py)
                           # portal/: tło pokoju startowego bez namalowanego portalu + portal jako sprite (tools/make_portal_art.py)
  scenes/main.tscn         # scena startowa: buduje bieżący pokój GameState w pamięci (SliceBuilder)
  tools/build_vertical_slice.gd  # @tool EditorScript (Ctrl+Shift+X): TileSet .tres + podgląd pokojów scenes/rooms/<id>.tscn
  scripts/
    config.gd              # Cfg — kopia 1:1 src/config.ts (nazwy w snake_case)
    rhythm_manager.gd      # Autoload: zegar z AudioServer, judge, poll_beats, StepPoller (port RhythmEngine)
    core/                  # groove, health, attack_gate, drum_pattern, metronome_knight, snare_crawler — czysta logika
    audio/dsp.gd, guitar_synth.gd  # synteza offline (oscylatory, Karplus-Strong, biquady, waveshaper) -> AudioStreamWAV
    entities/              # player (CharacterBody2D), knight, crawler — tylko animują decyzje z core/
    ui/                    # pixel_text, glow, hud, rhythm_bar, key_debug
    world/                 # vertical_slice (logika pokoju), slice_builder (budowa drzewa), parallax_backdrop
    data/world_1.gd, data/rooms/*.gd  # rejestr pokojów Świata 1 i ich mapy, napisy, drzwi
  shaders/tint_fill.gdshader  # odpowiednik setTintFill()
```
- Zmiany robimy tylko tutaj (stałe w `scripts/config.gd`, mapy w `scripts/data/rooms/`). Gra buduje pokoje w pamięci
  przy każdym wejściu; `tools/build_vertical_slice.gd` zapisuje TileSet i sceny pokojów tylko do podglądu w edytorze.
- Bohater w Godocie: pozy `assets/hero_idle.png`, `hero_run.png`, `hero_jumping.png`, `hero_attack.png` (64×64) oraz
  animacje (kolejność naturalna klatek): bieg `assets/hero_running/east/` i spoczynek `assets/hero_idle_annimation/`
  w pętli (`HERO_ART.run_fps` / `idle_fps`), skok `assets/hero_jumping_annimation/east/` — klatka zależy od prędkości
  pionowej (odbicie → szczyt → opadanie; „running jump” z PixelLab, `HERO_ART.jump_animation = false` → statyczna poza
  `hero_jumping.png`), atak `assets/hero_attack_animation/east/` — raz na cios, `attack_fps` (atak w biegu po ziemi: opcjonalne
  klatki `assets/hero_run_attack/east/`, a bez nich nogi dalej grają cykl biegu),
  poza ataku trwa co najmniej tyle co animacja. Poza `hero_jammed.png` — gdy gitara jest zacięta, a bohater stoi (bez czerwonego
  odcienia `MISS_TINT`, który dotyczy tylko innych póz).
  Czytelność na ciemnym tle: shader `shaders/hero.gdshader` (obrys 1 px + rozjaśnienie, `HERO_ART.outline_color` / `brightness`);
  ciemniejsze animacje (bieg, skok) są przy starcie rozjaśniane do średniej jasności spoczynku (`match_brightness`, `max_lift`). Wszystko w skali 0,5, kotwica na linii stóp; gracz wczytuje grafiki
  z folderów przy starcie (`Player._reload_art`), więc nowe pliki działają bez przebudowy sceny.
- Metronom-Rycerz w Godocie: grafiki PixelLab ze źródeł `assets/knight_src/` (ignorowane przez Godota, `.gdignore`):
  poza spoczynku, poza blokowania (gdy tarcza zatrzyma cios), cykl chodu, doskok do bohatera (`jumping`, akcja „leap”
  w `MetronomeKnight`: `KNIGHT.leap_range` / `leap_px` / `leap_cooldown_kicks`; wyłączony: `leap_px = 0`), atak (klatki 0–2 zamach, 3–8 cios)
  i „down” (bez tarczy: ogłuszenie po rozbiciu tarczy, potem upadek przy śmierci), osobne klatki east/west, skala 0,5.
  Po rozbiciu tarczy chód, atak i doskok używają wersji bez tarczy (`down_walking`, `down_attack`, `down_jumping`,
  `Knight._shield_set`). Linia stóp zestawu = dół pierwszej klatki. Metronom jest wycinany tylko, gdy pręt styka się
  z hełmem (iskry płomienia nie są brane za metronom). `python3 tools/make_knight_art.py` wycina z każdej klatki
  narysowany metronom (pręt z czerwoną kulką) i zapisuje `assets/knight/` oraz `scripts/data/knight_art.gd` (`KnightArt`:
  ścieżki, środek, linia stóp, punkt zaczepienia i kąt metronomu w każdej klatce). Węzeł `Pendulum` kołysze się w tym
  miejscu w rytm (`Knight._render`); klatki, w których metronomu nie da się oddzielić od płonącego miecza, zachowują
  narysowany. Chód zsynchronizowany z beatem (cykl na 2 beaty). Po zmianie grafik uruchom skrypt ponownie.
  Bez tych plików rycerz wraca do proceduralnego `knight.png`.
  Nowy model (igła z żarzącym się czubkiem, metronom `assets/knight/metronome.png`, kierunki south-east/south-west → east/west):
  spoczynek, chód, blokowanie (animacja), atak oraz chód i atak bez tarczy (`down_walking`, `down_attack`; ogłuszony po
  utracie tarczy stoi jak w pierwszej klatce `down_walking`); tylko „down” (upadek przy śmierci) to stary model z prętem `metronome_legacy.png` (`KnightArt.NEW_MODEL_SETS`). Klatka ciosu w ataku
  (`strike` w `KnightArt.SETS`) jest wykrywana przez skrypt — pierwsza z największym przyrostem pikseli względem klatki 0;
  wcześniejsze klatki to zamach. Zestawy doskoku zostały usunięte (doskok wyłączony, bez grafik pokazuje chód). Rycerz nie podskakuje na stopę: logika przesuwa
  `brain.x` na stopę, a ciało idzie do tego miejsca równym krokiem (`Knight._walk_to_brain`, `KNIGHT.walk_speed_mul`).
- Werblowy Pełzacz w Godocie: grafiki PixelLab `assets/enemy_snare/<zestaw>/<east|west>/frame_NNN.png` (68×68, skala 0,5,
  kopia z `public/assets/enemy_snare/`, south-east/south-west → east/west): `walk` (krok patrolu na werbel; klatka 0 to
  poza stania), `spring` (skok na bohatera, gdy go ściga — `SnareCrawler.chasing`), `damage` (klatki 0–3 przy trafieniu,
  całość przy śmierci, potem zanikanie). Linia stóp = dół narysowanej części pierwszej klatki zestawu; hitbox
  `Crawler.ART_BODY` (14×20). Bez plików wraca proceduralny `crawler.png`. Obroty z `enemy_snar_dying` nie są używane
  (widok z przodu).
- Nierówna krawędź podłogi: `tools/make_world1_tiles.py` generuje też `assets/world_1_assets/world1_lips.png`
  (6 „warg” gruzu 32×16, powierzchnia w wierszu 12), które `SliceBuilder._add_lips` kładzie na wierzchu podłogi
  (komórka `#` z pustym nad nią, sąsiedzi po bokach też takie) stałym hashem, przed postaciami (z_index 31).
  Kolizja zostaje płaska; skrypt zapisuje już tylko do `godot/` (Phaser zamrożony).
- Komiksowe napisy walki: `python3 tools/make_fx_text.py` rysuje `assets/fx_text/<słowo>.png` (ON-BEAT!, MISS!...,
  grafika 2× w skali 0,5). `VerticalSlice._float_text` i tytuł `_banner` pokazują grafikę, gdy istnieje plik o nazwie
  tekstu (małe litery, reszta znaków → `_`), inaczej pikselową czcionkę; tuning w `Cfg.FX_TEXT`.
  Ten sam skrypt rysuje napisy HUD-u (`hud_*.png`: HP, GAIN, MAX!, COMBO, nazwa świata, BPM, ocena na pasku metronomu)
  i pojedyncze znaki cyfr `hud_glyph_<steel|gold>_<znak>.png`; `scripts/ui/comic_label.gd` (`ComicLabel`) składa je
  w rząd. Bez grafik HUD wraca do pikselowej czcionki. Obraz nie pulsuje już na beat (`LIGHTING.beat_pulse = 0`).
- Postacie PixelLab (bohater, rycerz) są rysowane `Cfg.GROUND_SINK_PX` (2 px grafiki) niżej niż linia kolizji, bo górne
  2 px podłogi to ciemny obrys — bez tego stopy wyglądają, jakby wisiały nad ziemią.
- Światło i efekty (pierwsza wersja, `Cfg.LIGHTING`, każdy element da się wyłączyć): pełnoekranowy shader
  `shaders/post_fx.gdshader` w `CanvasLayer` 5 (nad tłem i światem, pod HUD-em) — schodkowa winieta, tonowanie
  (fioletowe cienie, ciepłe światła), ciepły błysk na beat; schodkowe plamy światła pochodni (`Glow.bands`);
  iskry `CPUParticles2D` unoszące się z dołu pokoju i z pochodni; krótkie światło przy bohaterze po riffie ON-BEAT.
- Pasek metronomu (`scripts/ui/rhythm_bar.gd`) rysowany w `_draw()`: kuta płyta z nitami i kolcami na końcach,
  znaczniki-kostki gitarowe, igła z klejnotem w punkcie uderzenia (podgląd `docs/rhythm_bar_preview.png`).
- Motywy pokojów (`Cfg.ROOM_THEMES`, `Cfg.DEFAULT_THEME = "forge"`): pokój wybiera motyw stałą `const THEME := "<nazwa>"`
  w pliku danych (`World1.theme(id)`; bez niej — kuźnia). Motyw to `"parallax"` (lista warstw w formacie
  `PARALLAX_LAYERS`; druga warstwa = kolejny wpis), `"terrain"` (`atlas`, `columns`, `tiles`, `mode`, `lips`, `cracked`)
  i `"embers"`. `SliceBuilder.build` ustawia `ParallaxBackdrop.room_theme` (eksportowane, zapisuje się w podglądzie
  sceny) i rysuje teren atlasem motywu. `mode: "floor_wall"` = atlas kuźni (3 stany rogów, reguła poniżej, wargi gruzu,
  `world1_cracked.png`); `mode: "solid"` = jeden rodzaj terenu: każda komórka `#` to kamień, indeks
  = 1·TL + 2·TR + 4·BL + 8·BR (0–15), dalej `top_variants` wariantów wierzchu (maska 12) i `fill_variants` wypełnienia
  (maska 15) wybieranych stałym hashem (`SliceBuilder.terrain_tile_solid`). Motywy: `forge` (warstwy kuźni + forge glow),
  `intro` (`assets/portal/beginning_no_portal.png` — `Beginning_back_ground.png` z zamalowanym portalem, teren jaskiń — klify tła to ten sam ciemny kamień), `caves`
  (`assets/caves/Caves_background.png`, jedna warstwa, bez iskier). `python3 tools/make_cave_tiles.py` składa
  `assets/caves/cave_terrain.png` (26 kafli, 8 w rzędzie: 16 masek + 4 warianty wierzchu + 6 wypełnienia) z arkusza
  PixelLab dual-grid (maska rogów z przezroczystości); po zmianie arkusza uruchom ponownie.
- Tło Godota (motyw `forge`): dwie warstwy `assets/world_1_forge/` (`world_1_forge_bg.png` 0.15, `world_1_forge_mid.png` 0.5) w
  `Cfg.PARALLAX_LAYERS` (każda powtarzana jako obraz + jego lustro, bez szwu; `"mirror_wrap": false` wyłącza; skala `"screen_scale": 2` — piksel grafiki = 2 piksele ekranu zamiast 3, obraz wyrównany do góry (`"align": "top"`;
  dół zasłania podłoga i HUD), a pas pod nim (`"fill_gap"`) wypełnia średni kolor skrajnego wiersza; podgląd `docs/parallax_scale_preview.png`); dalsza warstwa ma animowane piece i strumienie
  metalu (`shaders/forge_glow.gdshader`, klucz `"glow"` warstwy; zmienia tylko gorące, pomarańczowe piksele, podgląd `docs/forge_glow_preview.gif`); scena zapisana ze starymi warstwami przebudowuje je przy starcie (`ParallaxBackdrop._ready`).
- Pokoje świata: dane w `scripts/data/rooms/*.gd` (`ID`, `TITLE`, `MAP`, `SIGNS`,
  `DOORS`), rejestr w `scripts/data/world_1.gd` (`World1.ROOMS`, `START_ROOM`, `WARP_ORDER`). Drzwi to cyfry `1`–`9`
  przy krawędzi mapy (komórki niesolidne); `DOORS` mapuje cyfrę na `{"room", "door"}` pokoju docelowego, bohater
  pojawia się 1,5 kafla w głąb od drzwi. `main.gd` podmienia pokój na sygnał `GameState.room_requested`
  (każdy pokój budowany w pamięci przez `SliceBuilder.build(tileset, room_id)`). Gra zaczyna się w Szczelinie
  (`START_ROOM = "arrival"`, `THE RIFT`, motyw `intro`, `const INTRO := "portal"` — sekwencja portalu w miejscu `S`
  po prawej stronie, bohater idzie w lewo). Dalej jaskinie bez przeciwników, barier i przedmiotów (motyw `caves`):
  `cave_mouth` (CAVE MOUTH) → `cave_drop` (THE DROP, pionowy szyb w dół) → `cave_tunnel` (FORGE TUNNEL, zawrotka:
  górna galeria na zachód, dolny tunel na wschód) → zachodnie drzwi `1` Bramy Kuźni (`forge_gate`; jej `S` służy
  już tylko F3 i testom). Kolejność F3: `WARP_ORDER`. Dawna plansza testowa została usunięta.
  Autoload `GameState` trzyma stan między pokojami: kostka Distortion, rozbite bariery, HP i Gain; muzyka nie
  zatrzymuje się przy przejściu. R resetuje cały stan, F3 (debug) przenosi do następnego pokoju z `WARP_ORDER`.
  F11 lub Alt+Enter przełącza pełny ekran (`main.gd`, start w pełnym ekranie: `Cfg.START_FULLSCREEN`); w oknie
  skalowanie jest całkowite, w pełnym ekranie ułamkowe (`Cfg.FULLSCREEN_FRACTIONAL`: obraz wypełnia ekran, piksele nierówne,
  np. 2,5× na 1920×1080; `false` = całkowite z czarną ramką).
- Kamera ma zoom 2, więc jednostki świata = jednostki Phasera; HUD i tło są w `CanvasLayer` ze skalą 2 (współrzędne `Cfg.GAME_WIDTH`×`GAME_HEIGHT` = 384×216).
  Napisy z `SIGNS` pokojów są ukryte (`Cfg.SHOW_WALL_SIGNS = false`), dane zostają.
  Fala riffu przelatuje nad niskimi stopniami (1 kafel, `COMBAT.wave_step_clearance`), więc trafia wrogów na półkach.
- Czas rytmu tylko z `RhythmManager.now()` (pozycja pętli perkusji na `AudioServer`), nigdy z `delta`.
- Klasy nie mogą nazywać się jak klasy wbudowane Godota (stąd `ParallaxBackdrop`, nie `ParallaxBackground`).
- Skrypty używane przez narzędzie w edytorze (`config`, `fx`, `world_1`, pokoje, `slice_builder`, `pixel_text`, `glow`,
  `parallax_backdrop`) mają `@tool`; skrypty węzłów są podpinane przez `set_script()`.

### Agenci
- `.claude/agents/world-builder.md` — projektant mapy i świata (plansze, teren, tło, rozmieszczenie wrogów i obiektów).
  Zadania dotyczące świata deleguj do niego; nie zmienia logiki bohatera, wrogów, rytmu ani dźwięku i nie commituje.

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
   Wyjątek uzgodniony: bohater używa grafik PNG z `public/assets/` (pozy `hero_idle/run/jump/attack.png`
   oraz klatki biegu w `hero_run_annimation/`, wyświetlane 1:1 przez skalę `HERO_ART.scale`). Przeglądarka nie
   listuje katalogów, więc pliki wykrywa plugin w `vite.config.ts` — nowe klatki wystarczy wrzucić do folderu.
   Kotwica postaci to linia stóp mierzona z przezroczystości obrazka, nie dolna krawędź pliku.
   Proceduralny sprite zostaje jako ostatni fallback, gdy plików brak lub się nie wczytają.
   Drugi wyjątek: tło paralaksy z `public/assets/bg_layer/` (3 warstwy, dane w `PARALLAX_LAYERS` w `config.ts`:
   plik, `scrollFactor`, `depth` — te same wartości przenosi się do Godot 4 `Parallax2D`). Skala warstwy to
   najmniejsza całkowita wielokrotność pokrywająca ekran 640×360 (320×180 → 2×, 640×360 → 1×, nadmiar przycinany
   od góry); przesunięcie w pikselach grafiki `scrollX * scrollFactor / scale`. Warstwa to kilka kopii `Image`
   obok siebie (pętla w X), **nie `TileSprite`** — w Phaser 3.90 TileSprite z teksturą NPOT (np. 344×192) jest
   przeskalowywany z wygładzaniem do POT i rozmywa pixel art. Brakujący plik → tekstura zastępcza z `loaderror`.
   Trzeci wyjątek: teren Świata 1 (`public/assets/world_1_assets/`, ścieżki w `WORLD_TILES` w `config.ts`).
   Źródło to dwa arkusze PixelLab „dual-grid” 4×4 kafli 32×32: `floor_1_tileset.png` (podłoga; `FLOOR_SHEET` w skrypcie,
   alternatywa `floor_tileset.png`) i `wall_tileset.png` (ściana) w `godot/assets/world_1_assets/`. `python3 tools/make_world1_tiles.py` rozpoznaje maskę rogów każdego
   kafla po przezroczystości i składa `world1_terrain.png` — atlas 81 kafli, indeks = s(TL) + 3·s(TR) + 9·s(BL) + 27·s(BR),
   s = 0 pusto / 1 podłoga / 2 ściana, plus 6 wariantów wierzchu podłogi (81–86) i 7 wariantów cegieł (87–93),
   wybieranych stałym hashem pozycji — oraz `world1_cracked.png` (32×32). Po zmianie arkuszy uruchom go ponownie.
   Grafika jest tylko warstwą wizualną: kafle 32×32 w skali 0,5 na rogach komórek (przesunięcie o pół kafla).
   **Kolizje zostają na siatce 16×16** (proceduralne kafle `tiles`, ukryte, gdy grafika jest dostępna — wtedy są
   też fallbackiem). Klasa komórki: masa ściany, gdy ciągła kolumna `#` jest wyższa niż ciągły wiersz, inaczej podłoga;
   w masie ściany tylko środkowa kolumna jest ścianą, reszta to wypełnienie podłogą; kolumna ściany biegnie dalej
   w górę i w dół przez stykające się komórki `#` (podłogę, sufit) aż do krawędzi mapy
   (`src/data/terrain.ts`; ta sama reguła w `godot/scripts/world/slice_builder.gd` — zmieniaj obie razem).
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
