# Świat 1 „Kuźnia Stali” — plan biomu (etap planowania)

> Dokument projektowy, nie specyfikacja kodu. Nic z tego nie jest jeszcze zaimplementowane.
> Podgląd mapy świata: generowany skryptem poza repo (ścieżka w raporcie agenta), w skali 1 kafel = 5 px.
> Jednostki: kafle 16×16 (`Cfg.TILE`), ekran = 20×11 kafli, BPM 120 (1 beat = 0,5 s, 1 takt = 2 s).

## 1. Koncepcja i klimat

Bohater schodzi z Sali Prób (obecna plansza startowa) do starej kuźni, w której stal hartuje się w rytm 120 BPM.
Kuźnia „gra” w takt: młoty parowe spadają na stopę, z zaworów bucha para na werbel, w kadziach pulsuje lawa
na downbeat. Paleta: czerń, stal, purpura, ogień (lawa i żar) plus chłodny błękit w zbiornikach hartowniczych.
Tło: istniejące warstwy `world_1_forge` (hala odlewni z lawą, stalowe rusztowania) pasują do R1–R3 i areny;
dla zbiorników (R4) i komina (R7) przydałyby się warianty (patrz pytania).

Strefy (od wejścia w głąb):
1. **Wejście** — Brama Kuźni, przejście z planszy startowej, pierwsza Stacja Strojenia.
2. **Odlewnia** — kadzie z lawą, suwnice, pierwsze pułapki terenowe (lawa), mieszanka rycerzy i pełzaczy.
3. **Hale Kowadeł** — młoty parowe w rytm stopy, „korytarz rycerzy”, górne galerie (sekret po bossie).
4. **Zbiorniki Hartownicze (chłodnie)** — pionowy szyb w dół przez zbiorniki z olejem i parą, Feedback Wispy.
5. **Warsztat Mistrza** — spokojny pokój zapisu przed bossem, dźwignia windy (skrót do Odlewni).
6. **Serce Kuźni** — arena bossa.
7. **Komin Kuźni i Dach** — dostępne dopiero z podwójnym skokiem; wyjście do Świata 2 „Zakład Nr 9”.

### Lista pokojów

| ID | Nazwa (napis w grze) | Rozmiar (kafle) | Rola |
|----|----------------------|-----------------|------|
| R0 | Sala Prób (`THE REHEARSAL HALL`) | 120×17 (istn.) | Plansza startowa: nauka, kostka Distortion, bariera C, The Gauntlet. Wyjście E → R1. |
| R1 | Brama Kuźni (`FORGE GATE`) | 40×17 | Przedsionek biomu, Stacja Strojenia, pierwszy widok na żar. 1 pełzacz. Pękająca podłoga C → sekret X1. |
| R2 | Odlewnia (`THE FOUNDRY`) | 100×22 | Długi pokój z kadziami lawy (przepaści 3–4 kafle), 2 piętra pomostów. 2 rycerzy, 3 pełzacze. Checkpoint R w połowie. Wylot windy (SC1) przy wschodniej ścianie. Suwnica pod sufitem — sekret po bossie. |
| R3 | Hale Kowadeł (`ANVIL HALLS`) | 90×17 | Młoty parowe na stopę, 3 rycerzy (jeden na podwyższeniu), 2 pełzacze. Checkpoint R. Szyb w podłodze → R4. Górna galeria (6 kafli nad podłogą) — po bossie. Krata SC2 we wschodniej ścianie (otwierana od komina). |
| R4 | Zbiorniki Hartownicze (`QUENCH TANKS`) | 30×40 (pion) | Zejście w dół po pomostach (stopnie ≤ 3 kafle, da się wrócić w górę), zawory pary na werbel, 2–3 Feedback Wispy. Checkpoint R w połowie. Wysoka półka zachodnia (6 kafli) → X3 po bossie. Dół: drzwi W → R5, drzwi E → arena R6. |
| R5 | Warsztat Mistrza (`MASTER'S WORKSHOP`) | 74×14 | Bez wrogów: Stacja Strojenia przed bossem, napisy fabularne, dźwignia windy SC1 (12×26 szyb do R2). |
| R6 | Serce Kuźni (`THE FORGE HEART`) | 40×22 | Arena bossa (2×2 ekrany). Wrota zamykają się po wejściu do końca walki. Po walce: 7-strunowa + Wah, otwarty strop → R7. |
| R7 | Komin Kuźni (`THE CHIMNEY`) | 22×40 (pion) | Wspinaczka tylko z podwójnym skokiem (półki co 5–6 kafli), na górze checkpoint R. Boczna krata SC2 → R3. |
| R8 | Dach Kuźni (`FORGE ROOF`) | 40×12 | Stacja Strojenia, widok na kominy Zakładu Nr 9 w tle, wyjście E → Świat 2. |
| X1 | Zsyp Żużla (`SLAG CHUTE`) | 40×12 | Sekret pod R1 za pękającą podłogą C (dostępny od razu — nagroda za Distortion): Struna (+10 max HP), 1 rycerz-strażnik. Powrót: półki ≤ 3 kafle do otworu w podłodze R1. |
| X3 | Komora Hartownicza (`TEMPERING VAULT`) | 30×14 | Sekret po bossie (wejście z wysokiej półki R4): mini-wyzwanie (fala 2 rycerzy + 2 pełzaczy) i Złota Kostka. Wyjście: klapa w podłodze R3 otwierana od dołu. |

Sekrety wewnątrz pokojów: R0 — wnęka pod sufitem nad blokiem w kol. 100–105 (półka ok. 6 kafli wyżej, po bossie);
R2 — suwnica (pomost 6 kafli nad najwyższym pomostem); R3 — górna galeria.

## 2. Mapa świata (graf połączeń)

Położenie pokojów w kaflach świata (x, y — lewy górny róg; tak jest narysowany podgląd):
R0 (0,0) · R1 (120,0) · X1 (120,17) · R2 (160,0) · winda (246,22) · R3 (260,5) · X3 (290,22) · R4 (320,22) ·
R5 (246,48) · R6 (350,40) · R7 (350,0) · R8 (372,0) · Świat 2 od x = 412.

Połączenia (`—` otwarte w obie strony, `[x]` blokada):
- R0 — R1: drzwi w miejscu wyjścia `E` (poziome, podłoga R0 wiersz 14).
- R1 — R2: drzwi poziome przy podłodze.
- R1 — X1: pękająca podłoga `[C]` (Distortion), powrót półkami w górę.
- R2 — R3: drzwi poziome (R3 leży 5 kafli niżej — schody/pomosty po stronie R2).
- R3 — R4: szyb w podłodze R3 (otwór 3 kafle), R4 da się pokonać w górę bez nowych przedmiotów.
- R4 — R5: drzwi poziome na dole szybu (zachód).
- R4 — R6: wrota bossa `[BOSS LOCK]` na dole szybu (wschód).
- R5 — R2: winda `[SC1]`, uruchamiana dźwignią w R5.
- R6 — R7: strop areny `[W]` (po bossie, podwójny skok).
- R7 — R3: krata `[SC2]`, otwierana od strony komina.
- R7 — R8: wyjście z góry komina `[W]`; R8 — Świat 2: wyjście `E`.
- R4 — X3: wysoka półka `[W]`; X3 → R3: klapa w podłodze R3 otwierana od dołu.

Główna ścieżka: R0 → R1 → R2 → R3 → R4 (w dół) → R5 (zapis) → R4 → R6 (boss) → R7 (w górę) → R8 → Świat 2.

**Wejście z planszy startowej.** Proponuję wykorzystać istniejące wyjście `E` (kol. 113, wiersz 13 w `test_room.gd`):
zamiast kończyć demo („THE END”), staje się drzwiami do R1. W mapie R0 wystarczy otworzyć prawą ścianę
(kol. 119, wiersze 11–13 = przejście 3 kafle wysokości) albo zostawić bramę E jako „drzwi” z przejściem po wejściu
w nią. Warunek wejścia (rozbita bariera C) zostaje — i tak trzeba ją rozbić, by dojść do E.

**Przejścia (drzwi).** Każde przejście ma min. 3 kafle wysokości, podłoga po obu stronach na tej samej wysokości
(przejścia poziome) albo otwór min. 3 kafle szerokości (pionowe: R3↔R4, R6↔R7). Przy przejściu w dół gracz spada
na pomost 2–3 kafle niżej, z którego da się wrócić skokiem.

**Skróty otwierane od drugiej strony:**
- **SC1 — Winda Odlewni** (R5 ↔ R2): klatka windy stoi na dole; dźwignię uruchamia się atakiem w R5. Potem winda
  łączy Warsztat (zapis przed bossem) z Odlewnią — szybki powrót do R1/R0 bez przechodzenia R3 i R4.
  Od strony R2 widać zamknięty szyb (napis `LIFT - POWER BELOW`).
- **SC2 — Krata Komina** (R7 ↔ R3): krata we wschodniej ścianie R3, otwierana tylko od strony komina (dźwignia).
  Po bossie skraca drogę R0 → Świat 2 do R1 → R2 → R3 → R7 → R8.
- **Klapa X3 → R3**: jednostronne wyjście z sekretu (otwierana od dołu), żeby nie wracać przez R4.

**Punkty zapisu.** Dwa poziomy:
- **Stacja Strojenia** (nowy obiekt, proponowany znak `Q`): zapis gry między pokojami + pełne HP. R1, R5, R8.
- **Checkpoint `R`** (istniejący): odrodzenie w pokoju. R0 (jest), R2 środek, R3 przed korytarzem młotów,
  R4 w połowie szybu, R7 na górze, R6 — przy wejściu na arenę (śmierć na arenie = powrót do R5 albo do R
  przy wrotach, patrz pytania).

## 3. Progresja metroidvanii

Kolejność zdobywania:
1. **R0: Kostka Distortion** (jest) → rozbicie bariery C → wyjście E.
2. **R1–R5** przechodzi się z samą Distortion. Bariery C w biomie służą już tylko sekretom i skrótom (X1),
   bo gracz ma kostkę przed wejściem — utrwalają naładowany atak ON-BEAT.
   Opancerzeni rycerze wymagają Distortion (tarcza) — to „blokada miękka” sprawdzająca umiejętność.
3. **R6: boss Moloch** → **Gitara 7-strunowa + Wah-Wah** (podwójny skok).
4. Z podwójnym skokiem: strop areny → R7 Komin → R8 Dach → **Świat 2**, plus sekrety: X3, suwnica R2, galeria R3,
   wnęka R0 i skrót SC2.

### Blokady

| Blokada | Gdzie | Wymaga | Reguła projektowa |
|---------|-------|--------|-------------------|
| Bariera C | R0 (jest), podłoga R1 → X1 | Distortion ON-BEAT | Kostka zawsze osiągalna przed barierą. |
| Wysoka półka „W” | R0, R2, R3, R4 → X3, R6 → R7, cały R7 | podwójny skok | Wysokość 5–6 kafli (pojedynczy skok ~3,8 kafla — bez szans; podwójny ~7 kafli — z zapasem). Nigdy 4 kafle (zbyt blisko granicy). |
| Szeroka przepaść „W” | lawa w R2 przy suwnicy | podwójny skok | 8–9 kafli (pojedynczy skok w biegu ~6). |
| Wrota bossa | R4 → R6 | — (zamykają się za graczem) | Otwierają się po pokonaniu bossa; droga powrotna R6 → R4 zawsze otwarta potem. |
| Skróty SC1/SC2 | R2/R5, R3/R7 | dźwignia z drugiej strony | Skrót nigdy nie jest jedyną drogą — główna ścieżka zawsze istnieje w obie strony. |

### Boss: **Moloch, Mistrz Kuźni** (`MOLOCH, THE FORGEMASTER`)

Olbrzymi kowal z ramieniem-młotem parowym i miechem na plecach, na wysokość ~3 kafli (sprite ok. 96×96 w skali 0,5).
Na środku areny stoi kowadło — jego „metronom”: dzwoni na każdy beat, a na downbeat sypie iskrami.
Wszystkie ataki zapisane w taktach na wzorze perkusji Świata 1 (stopa: 1, 2&, 3, 3&; werbel: 2, 4).
Odporny na zwykłe riffy poza oknem słabości; HP proponowane 300 (≈ 12 naładowanych ON-BEAT po 25).

**Faza 1 — „Zwrotka” (100–65% HP), pętla 4 taktów (8 s):**
- Takt 1 — telegraf: unosi młot, na podłodze żarzy się znacznik w miejscu bohatera z beatu 1.
- Takt 2 — kucie: uderzenia w znaczniki na każdą stopę (1, 2&, 3, 3&), przesuwając się o 3 kafle w stronę gracza
  (ten sam rytm, co kroki rycerza — gracz zna go z R0–R3).
- Takt 3 — fala uderzeniowa: na downbeat młot w kowadło, fala 1 kafel wysokości biegnie po podłodze w obie strony
  (przeskoczyć w takt); na werbel 2 i 4 spadają iskry z sufitu (cienie na podłodze).
- Takt 4 — przegrzanie: młot utyka w kowadle, piec w piersi otwiera się na beaty 2–4. Riffy ON-BEAT zadają obrażenia,
  **naładowany Distortion ON-BEAT kruszy jedną z 3 płyt pancerza** (jak tarcza rycerza) i ogłusza do końca taktu.

**Faza 2 — „Refren” (65–30% HP), pętla 8 taktów:**
- Kanały lawy przy ścianach areny podnoszą się na takt 1 i opadają na takt 5 — boczne półki stają się jedynym
  bezpiecznym miejscem w czasie fali.
- Kucie na pełny wzór (stopa + werbel), fala uderzeniowa na 1 i 3.
- Co 8 taktów z pieca wyskakują 2 Werblowe Pełzacze.
- Okno słabości skrócone do 2 beatów (3–4 w takcie 4 i 8).

**Faza 3 — „Solo” (30–0% HP), call & response po 2 takty:**
- Takt „call”: Moloch wybija na kowadle 1-taktowy riff (iskry spadają w miejscach i krokach tego riffu — wzór
  widać i słychać).
- Takt „response”: powtarza ten sam wzór młotem, a piec jest otwarty cały takt — 4 trafienia ON-BEAT z rzędu
  (combo ≥ 4) zadają bonus i ogłuszają. Pudło = natychmiastowa fala uderzeniowa.
- Cios kończący: naładowany Distortion ON-BEAT na downbeat po ogłuszeniu (`FINAL BLOW!`).
- Muzyka: na czas walki cięższy wzór perkusji (podwójna stopa w taktach 4 i 8) — nadal 120 BPM.

**Arena R6 (40×22):** płaska podłoga ~34 kafle, kowadło 2×2 pośrodku (przeszkoda do przeskoczenia, 2 kafle),
dwie boczne półki 3 kafle nad podłogą (szer. 5 kafli) jako schronienie przed falą i lawą, kanały lawy 3 kafle przy
ścianach (faza 2), sufit wysoko (miejsce na skoki). W stropie zawalony komin (kratownica) nad lewą półką — po
śmierci bossa jego młot przebija kratownicę (scenka) i odsłania szyb do R7. Wrota W zamykają się po wejściu,
otwierają po walce. Checkpoint R przed wrotami (w R4) — przegrana = szybki powrót.

### Przedmiot po bossie: **Gitara 7-strunowa + Wah-Wah** (`7-STRING + WAH`)
- Działanie (z GDD): w powietrzu drugie wciśnięcie skoku = fala basu w dół, która wybija bohatera
  (podwójny skok). Wybicie **ON-BEAT** daje wyższy skok (propozycja: zwykłe ok. 3 kafle, ON-BEAT ok. 3,8 kafla;
  razem z pierwszym skokiem ok. 6,8–7,6 kafla).
- Projektowo: półki „W” 5–6 kafli; przy 6 kaflach zalecane wybicie w takt, ale nie wymagane (zapas).
- Otwiera: szyb R6 → R7 (Komin, cała wspinaczka) → R8 Dach → **Świat 2 „Zakład Nr 9”**; sekrety X3, suwnica R2,
  galeria R3, wnęka R0; dźwignię skrótu SC2.
- Opcja (do decyzji): fala w dół rozbija też „blaszane klapy” w podłodze — drugi typ blokady, przydatny w Świecie 2.

## 4. Wrogowie, pułapki, sekrety

| Pokój | Wrogowie | Pułapki rytmiczne | Uwagi |
|-------|----------|-------------------|-------|
| R1 | 1× N | — | rozgrzewka po Gauntlet, bez rycerzy |
| X1 | 1× K | — | rycerz-strażnik na 10 kaflach płaskiej podłogi |
| R2 | 2× K, 3× N | lawa (stała), pulsuje na downbeat | rycerze na szerokich pomostach (≥ 8 kafli), pełzacze przy kadziach; zawsze da się ominąć górnym pomostem |
| R3 | 3× K, 2× N | młoty parowe na stopę | młot opada na stopę i podnosi się przed następną — przejście pod młotem między uderzeniami; rycerze między młotami |
| R4 | 2–3× Feedback Wisp | zawory pary na werbel | pierwsze spotkanie z Wispem w pionowym szybie |
| R5 | — | — | pokój odpoczynku |
| R6 | boss (+ pełzacze w fazie 2) | lawa w fazie 2 | |
| R7 | 2× Wisp | para na werbel | sprawdzian podwójnego skoku |
| X3 | fala: 2× K + 2× N | — | mini-wyzwanie, drzwi zamknięte do końca fali |

Zasady: `K`/`N` w wierszu tuż nad `#`; rycerz ma min. 8 kafli płaskiej podłogi (patrol 6 + doskok);
żaden wróg nie blokuje jednokaflowego przejścia bez drogi obejścia.

**Nowe typy (propozycje dla głównego agenta, bez implementacji):**
- **Feedback Wisp** (szkic z GDD): latający pisk sprzężenia, przesuwa się o 1 kafel w stronę gracza na każdy beat
  (ćwierćnuty — trzeci „rytm” po stopie rycerza i werblu pełzacza). 10 HP, **trafienia OFF-BEAT przez niego
  przechodzą** — uczy grania w takt bez tarczy. Kontakt 10 HP.
- **Młot parowy** (pułapka, nie wróg): opada na stopę, 25 obrażeń, nie do zniszczenia.
- **Zawór pary** (pułapka): bucha na werbel na 2 kafle w górę, odrzuca (10 obrażeń).
- **Lawa**: 20 obrażeń i powrót na ostatni bezpieczny grunt (nie śmierć) — do decyzji.

**Nagrody za backtracking:**
- **Struna** (+10 max HP) ×4: X1 (od razu, za C), suwnica R2, galeria R3, wnęka R0 (trzy ostatnie po bossie).
- **Złota Kostka** (X3): +15 startowego Gain po każdym odrodzeniu albo wolniejsze opadanie Gain — do wyboru.
- Napisy fabularne w R5 i X1 (krótkie, po angielsku, np. `THE MASTER FORGES ON THE ONE.`).

## 5. Wymagania techniczne (poza zakresem projektanta poziomów)

1. **System pokojów i przejść:** wiele plików danych w `godot/scripts/data/` (np. `forge_gate.gd`, `foundry.gd`…)
   z `MAP`, `SIGNS` i `DOORS`; znaczniki drzwi w mapie jako cyfry `1`–`9` → `DOORS = {"1": {"room": "foundry",
   "door": "1"}}`; rejestr świata (np. `world_1.gd`: id, plik, położenie na mapie). Przejście: wygaszenie ekranu,
   załadowanie pokoju, pojawienie się przy odpowiednich drzwiach z zachowaniem kierunku. Pokój R0 musi zmienić
   `E` z „końca gry” (`_finish()` w `vertical_slice.gd`) na przejście.
2. **Budowa scen:** `tools/build_vertical_slice.gd` buduje jedną scenę — potrzebne budowanie każdego pokoju
   (np. `scenes/rooms/<id>.tscn`) albo budowa w pamięci przez `SliceBuilder` przy wejściu.
3. **Stan gry (autoload, np. `GameState`):** posiadane przedmioty (Distortion, Wah), rozbite bariery i otwarte skróty
   per pokój, pokonany boss, zebrane sekrety, ostatnia Stacja Strojenia; zapis do `user://save.json`.
   Distortion jest dziś stanem pokoju — musi stać się globalny.
4. **Nowe obiekty mapy:** `Q` Stacja Strojenia, `G` krata/brama skrótu + dźwignia, `L` lawa, `H` młot parowy,
   `V` zawór pary, `U` Struna, `W` przedmiot Wah, `B` boss, cyfry = drzwi. Reguła terenu w `slice_builder.gd`
   (moja część) — lawa jako osobna klasa kafla.
5. **Gracz:** podwójny skok (stałe `PLAYER.wah_*` w `config.gd`, ocena ON-BEAT wybicia z `RhythmManager`),
   slot w HUD, max HP zmienne (Struny).
6. **Boss:** `core/forgemaster.gd` (czysta logika na `StepPoller` + takty, fazy, okna słabości, testowalna bez sceny),
   `entities/forgemaster.gd` (animacja), pasek HP bossa, wzór perkusji bossa w `DrumPattern`, scenka po walce.
7. **Wrogowie/pułapki:** Feedback Wisp (`core/` + `entities/`), młot parowy i zawór pary jako logika rytmiczna w `core/`.
8. **Kamera i tło w pionowych pokojach:** kamera już śledzi Y; sprawdzić paralaksę przy przewijaniu w pionie
   (dziś przesuwana tylko w X: `background.update_scroll(x)`), granice kamery per pokój.
9. **Grafika:** kafle lawy, kraty, windy, kowadła (PixelLab) i tło dla zbiorników/komina; boss i Wisp.
10. **Opcjonalnie:** mapa świata w menu pauzy (dane z rejestru pokojów).

### Proponowana kolejność prac (małe kroki)
1. `GameState` + globalna Distortion (bez zmian widocznych w grze).
2. Format pokoju z `DOORS` + rejestr; R0 z drzwiami zamiast końca gry; przejście R0 ↔ R1 (pusta R1) — test w obie strony.
3. Stacja Strojenia i zapis/odczyt gry.
4. Mapy R1 i X1 (tylko istniejące elementy: `#`, `C`, `K`, `N`, `R`).
5. Lawa (`L`) + R2 Odlewnia; potem młot parowy + R3 Hale Kowadeł.
6. R4 pionowy (kamera/paralaksa w pionie) + Feedback Wisp.
7. R5 Warsztat + krata/dźwignia + winda SC1.
8. Logika bossa w `core/` z testami, potem encja, arena R6 i wrota.
9. Wah (podwójny skok) + pickup; R7 Komin, R8 Dach, skrót SC2, zaślepka Świata 2.
10. Sekrety W (X3, suwnica, galeria, wnęka R0), Struny, Złota Kostka; dopracowanie napisów i tła.

Po każdym kroku z mapą: kontrola przechodniości (BFS, obie strony), podgląd PNG, przebudowa sceny w edytorze.

## 6. Otwarte pytania do użytkownika

1. Czy wyjście `E` z planszy startowej ma stać się drzwiami do Bramy Kuźni (koniec obecnego „THE END”), czy demo
   ma zachować zakończenie, a wejście do kuźni będzie osobnym przejściem?
2. Przedmiot po bossie: **7-strunowa + Wah-Wah (podwójny skok)** — zgoda? Czy Delay/Echo ma się pojawić już
   w Świecie 1 (np. jako sekret), czy dopiero w Zakładzie Nr 9?
3. Lawa i pułapki: zabierają HP i cofają na ostatni bezpieczny grunt, czy zabijają od razu?
4. Śmierć na arenie bossa: odrodzenie przy wrotach (checkpoint R w R4), czy przy ostatniej Stacji Strojenia (R5)?
5. Grafika: czy zamawiamy nowe kafle/tła PixelLab dla Zbiorników, Komina i areny, czy na start wszystko na obecnym
   zestawie `world_1`?
