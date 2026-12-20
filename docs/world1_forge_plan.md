# Świat 1 „Kuźnia Stali” — plan biomu (etap planowania)

> Dokument projektowy, nie specyfikacja kodu. Nic z tego nie jest jeszcze zaimplementowane.
> Podgląd mapy świata: `docs/world1_forge_map.png` (skala 1 kafel = 5 px, siatka tła = ekrany 20×11).
> Jednostki: kafle 16×16 (`Cfg.TILE`), ekran = 20×11 kafli, BPM 120 (1 beat = 0,5 s, 1 takt = 2 s).

## 1. Koncepcja i klimat

**Fabuła wejścia (decyzja użytkownika).** Sala Prób (obecna plansza startowa) zostaje bez zmian, a jej wyjście `E`
na razie nadal kończy demo. Właściwa gra zaczyna się od sekwencji **„Przeniesienie”** (do zaprojektowania później):
bohater zostaje przeniesiony do świata gry **bez broni** i w **Sanktuarium Ołtarza (A0)** odnajduje na ołtarzu
**Gitarę Startową** z GDD. W A0 nie ma żadnych przeciwników (tylko ruch i skok). Dopiero stamtąd prowadzi droga do
Bramy Kuźni (R1), gdzie na postumencie leży **Kostka Distortion** — zdobywana na początku biomu, przed pierwszym
rycerzem. Ten plan opisuje kuźnię od R1 w głąb; A0 to w grafie tylko zaślepka.

**Aktualizacja — sekwencja startowa zbudowana (zastępuje zaślepkę A0).** Gra zaczyna się w **Szczelinie**
(`arrival`, `THE RIFT`, A1): bohater wychodzi z portalu w miejscu `S` (wschodni płaskowyż, `const INTRO := "portal"`),
portal znika, bohater idzie **na zachód** przez trzy jaskinie bez przeciwników, barier i przedmiotów:
A2 `cave_mouth` (CAVE MOUTH, 46×17) → A3 `cave_drop` (THE DROP, 30×34, pionowe zejście półkami co 3 kafle) →
A4 `cave_tunnel` (FORGE TUNNEL, 44×22, zawrotka: górna galeria na zachód, dolny tunel z pochodniami na wschód) →
**zachodnie drzwi R1** (Brama Kuźni, wiersze 11–13). Pokoje mają własne motywy grafiki (`THEME`: `intro`, `caves`).
Gitarę bohater zdobywa dopiero w kuźni (miejsce i stan „bez broni” do zaprojektowania — logika poza mapą).

Bohater schodzi z Sanktuarium do starej kuźni, w której stal hartuje się w rytm 120 BPM.
Kuźnia „gra” w takt: młoty parowe spadają na stopę, z zaworów bucha para na werbel, w kadziach pulsuje lawa
na downbeat. Paleta: czerń, stal, purpura, ogień (lawa i żar) plus chłodny błękit w zbiornikach hartowniczych.
Tło: istniejące warstwy `world_1_forge` (hala odlewni z lawą, stalowe rusztowania) pasują do R1–R3 i areny;
nowe strefy dostaną własne kafle i tła z PixelLab (lista w punkcie 4a).

Strefy (od wejścia w głąb):
0. **Sanktuarium Ołtarza** (A0, do zaprojektowania) — miejsce przybycia do świata gry, gitara na ołtarzu.
1. **Wejście** — Brama Kuźni, przejście z Sanktuarium, pierwsza Stacja Strojenia, postument z Kostką Distortion.
2. **Odlewnia** — kadzie z lawą, suwnice, pierwsze pułapki terenowe (lawa), mieszanka rycerzy i pełzaczy.
3. **Hale Kowadeł** — młoty parowe w rytm stopy, „korytarz rycerzy”, górne galerie (sekret po bossie).
4. **Zbiorniki Hartownicze (chłodnie)** — pionowy szyb w dół przez zbiorniki z olejem i parą, Feedback Wispy.
5. **Warsztat Mistrza** — spokojny pokój zapisu przed bossem, dźwignia windy (skrót do Odlewni).
6. **Serce Kuźni** — arena bossa.
7. **Komin Kuźni i Dach** — dostępne dopiero z podwójnym skokiem; wyjście do Świata 2 „Zakład Nr 9”.

### Lista pokojów

| ID | Nazwa (napis w grze) | Rozmiar (kafle) | Rola |
|----|----------------------|-----------------|------|
| R0 | Sala Prób (`THE REHEARSAL HALL`) | 120×17 (istn.) | Plansza startowa — **bez zmian**, niepołączona z kuźnią; `E` = koniec dema. |
| A0 | Sanktuarium Ołtarza (roboczo) | — | Zastąpione przez A1–A4 (niżej); gitara w kuźni. |
| A1 | Szczelina (`THE RIFT`, `arrival`) | 40×17 | Start gry: portal przy `S` (wschód), filary nad lawą, drzwi W → A2. Motyw `intro`. |
| A2 | Wylot Jaskini (`CAVE MOUTH`, `cave_mouth`) | 46×17 | Grzbiet skalny i kotlina (zejście 6, powrót po filarze 3+3). Motyw `caves`. |
| A3 | Zejście (`THE DROP`, `cave_drop`) | 30×34 (pion) | Siedem półek zygzakiem co 3 kafle, drzwi E na górze, W na dole. |
| A4 | Tunel Kuźni (`FORGE TUNNEL`, `cave_tunnel`) | 44×22 | Zawrotka: oba wyjścia na wschodzie, dolne → drzwi W bramy R1. |
| R1 | Brama Kuźni (`FORGE GATE`) | 40×17 | Przedsionek biomu. Od zachodu: Stacja Strojenia przy wejściu, 2 pełzacze (pierwsza walka Gitarą Startową, bez rycerzy), **postument z Kostką Distortion `P`** na podwyższeniu 2–3 kafle, obok kukła `D` do ćwiczenia ładowanego ataku, na wschodzie **bariera C na głównej ścieżce do R2** (jak w R0) i pękająca podłoga C → sekret X1. Wysoka półka nad bramą (6 kafli) — Struna po bossie. |
| R2 | Odlewnia (`THE FOUNDRY`) | 100×22 | Długi pokój z kadziami lawy (przepaści 3–4 kafle), 2 piętra pomostów. 2 rycerzy, 3 pełzacze. Checkpoint R w połowie. Wylot windy (SC1) przy wschodniej ścianie. Suwnica pod sufitem — sekret po bossie. |
| R3 | Hale Kowadeł (`ANVIL HALLS`) | 90×17 | Młoty parowe na stopę, 3 rycerzy (jeden na podwyższeniu), 2 pełzacze. Checkpoint R. Szyb w podłodze → R4. Górna galeria (6 kafli nad podłogą) — po bossie. Krata SC2 we wschodniej ścianie (otwierana od komina). |
| R4 | Zbiorniki Hartownicze (`QUENCH TANKS`) | 30×40 (pion) | Zejście w dół po pomostach (stopnie ≤ 3 kafle, da się wrócić w górę), zawory pary na werbel, 2–3 Feedback Wispy. Checkpoint R w połowie. Wysoka półka zachodnia (6 kafli) → X3 po bossie. Dół: drzwi W → R5, drzwi E → arena R6. |
| R5 | Warsztat Mistrza (`MASTER'S WORKSHOP`) | 74×14 | Bez wrogów: Stacja Strojenia przed bossem, napisy fabularne, dźwignia windy SC1 (12×26 szyb do R2). |
| R6 | Serce Kuźni (`THE FORGE HEART`) | 40×22 | Arena bossa (2×2 ekrany). Wrota zamykają się po wejściu do końca walki. Po walce: 7-strunowa + Wah, otwarty strop → R7. |
| R7 | Komin Kuźni (`THE CHIMNEY`) | 22×40 (pion) | Wspinaczka tylko z podwójnym skokiem (półki co 5–6 kafli), na górze checkpoint R. Boczna krata SC2 → R3. |
| R8 | Dach Kuźni (`FORGE ROOF`) | 40×12 | Stacja Strojenia, widok na kominy Zakładu Nr 9 w tle, wyjście E → Świat 2. |
| X1 | Zsyp Żużla (`SLAG CHUTE`) | 40×12 | Sekret pod R1 za pękającą podłogą C (dostępny od razu — nagroda za Distortion): Struna (+10 max HP), 1 rycerz-strażnik. Powrót: półki ≤ 3 kafle do otworu w podłodze R1. |
| X3 | Komora Hartownicza (`TEMPERING VAULT`) | 30×14 | Sekret po bossie (wejście z wysokiej półki R4): mini-wyzwanie (fala 2 rycerzy + 2 pełzaczy) i Złota Kostka. Wyjście: klapa w podłodze R3 otwierana od dołu. |

Sekrety wewnątrz pokojów: R1 — półka nad bramą (6 kafli nad podłogą, po bossie); R2 — suwnica (pomost 6 kafli
nad najwyższym pomostem); R3 — górna galeria. (Wcześniejszy pomysł wnęki w R0 odpada — R0 nie łączy się z kuźnią.)

## 2. Mapa świata (graf połączeń)

Położenie pokojów w kaflach świata (x, y — lewy górny róg; tak jest narysowany podgląd):
A0 (90,0, zaślepka 30×17) · R1 (120,0) · X1 (120,17) · R2 (160,0) · winda (246,22) · R3 (260,5) · X3 (290,22) ·
R4 (320,22) · R5 (246,48) · R6 (350,40) · R7 (350,0) · R8 (372,0) · Świat 2 od x = 412.
Na podglądzie R0 jest narysowana osobno (pod spodem, bez połączenia), a strzałka „Przeniesienie” do A0 jest przerywana.

Połączenia (`—` otwarte w obie strony, `[x]` blokada):
- R0 ⇢ A0: sekwencja „Przeniesienie” (do zaprojektowania; R0 i jej `E` bez zmian).
- A0 — R1: drzwi poziome przy podłodze (zachodnia ściana R1). **Zbudowane jako:** A1 (W) — A2 (E), A2 (W) — A3 (E, góra),
  A3 (W, dół) — A4 (E, góra), A4 (E, dół) — R1 (W, drzwi `1`).
- R1 — R2: drzwi poziome przy podłodze, przed nimi bariera `[C]` (Distortion z postumentu w tym samym pokoju).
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

Główna ścieżka: (R0 ⇢) A0 → R1 → R2 → R3 → R4 (w dół) → R5 (zapis) → R4 → R6 (boss) → R7 (w górę) → R8 → Świat 2.

**Wejście do kuźni.** Nie z wyjścia `E` planszy startowej (decyzja użytkownika) — wejście prowadzi z A0
(Sanktuarium Ołtarza), które zaprojektujemy osobno. Do tego czasu R1 można testować, startując w niej bezpośrednio
(tymczasowy `S` w R1 albo debugowy wybór pokoju).

**Przejścia (drzwi).** Każde przejście ma min. 3 kafle wysokości, podłoga po obu stronach na tej samej wysokości
(przejścia poziome) albo otwór min. 3 kafle szerokości (pionowe: R3↔R4, R6↔R7). Przy przejściu w dół gracz spada
na pomost 2–3 kafle niżej, z którego da się wrócić skokiem.

**Skróty otwierane od drugiej strony:**
- **SC1 — Winda Odlewni** (R5 ↔ R2): klatka windy stoi na dole; dźwignię uruchamia się atakiem w R5. Potem winda
  łączy Warsztat (zapis przed bossem) z Odlewnią — szybki powrót do R1 bez przechodzenia R3 i R4.
  Od strony R2 widać zamknięty szyb (napis `LIFT - POWER BELOW`).
- **SC2 — Krata Komina** (R7 ↔ R3): krata we wschodniej ścianie R3, otwierana tylko od strony komina (dźwignia).
  Po bossie skraca drogę z Bramy do Świata 2: R1 → R2 → R3 → R7 → R8.
- **Klapa X3 → R3**: jednostronne wyjście z sekretu (otwierana od dołu), żeby nie wracać przez R4.

**Punkty zapisu.** Dwa poziomy:
- **Stacja Strojenia** (nowy obiekt, proponowany znak `Q`): zapis gry między pokojami + pełne HP. R1, R5, R8.
- **Checkpoint `R`** (istniejący): odrodzenie w pokoju. R2 środek, R3 przed korytarzem młotów,
  R4 w połowie szybu, R7 na górze.
- **Śmierć na arenie** (decyzja użytkownika): odrodzenie przy Stacji Strojenia w Warsztacie (R5). Stacja stoi przy
  wschodnich drzwiach R5, ok. 1 ekran od wrót areny. Wejście na arenę ustawia punkt odrodzenia na R5 nawet wtedy,
  gdy gracz ominął Warsztat — żeby nie wracać aż do R1.

## 3. Progresja metroidvanii

Kolejność zdobywania:
1. **A0: Gitara Startowa z ołtarza** (do zaprojektowania). Bohater przybywa bez broni; w A0 nie ma przeciwników.
2. **R1, zachodnia część:** tylko pełzacze (bez tarczy — wystarczą zwykłe riffy) — pierwsza walka gitarą.
3. **R1: Kostka Distortion** na postumencie, przed pierwszym rycerzem i przed każdą barierą C. Kukła obok
   i bariera C na wyjściu do R2 uczą naładowanego ataku ON-BEAT (to samo zadanie, co bariera w R0).
4. **R2–R5** przechodzi się z samą Distortion. Pierwszy rycerz z tarczą stoi dopiero w R2 (albo w X1, sekret za C).
   Dalsze bariery C służą już tylko sekretom (X1). Opancerzeni rycerze wymagają Distortion (tarcza) — „blokada
   miękka” sprawdzająca umiejętność.
5. **R6: boss Moloch** → **Gitara 7-strunowa + Wah-Wah** (podwójny skok).
6. Z podwójnym skokiem: strop areny → R7 Komin → R8 Dach → **Świat 2**, plus sekrety: X3, suwnica R2, galeria R3,
   półka R1 i skrót SC2.

### Blokady

| Blokada | Gdzie | Wymaga | Reguła projektowa |
|---------|-------|--------|-------------------|
| Bariera C | wyjście R1 → R2, podłoga R1 → X1 | Distortion ON-BEAT | Postument z kostką w tym samym pokoju, przed obiema barierami. |
| Rycerz z tarczą | od R2 (i X1) | Distortion ON-BEAT | Żadnego rycerza przed postumentem; przed nim tylko pełzacze. |
| Wysoka półka „W” | R1, R2, R3, R4 → X3, R6 → R7, cały R7 | podwójny skok | Wysokość 5–6 kafli (pojedynczy skok ~3,8 kafla — bez szans; podwójny ~7 kafli — z zapasem). Nigdy 4 kafle (zbyt blisko granicy). |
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
  (ten sam rytm, co kroki rycerza — gracz zna go z rycerzy w R2–R3).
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
otwierają po walce. Przegrana = odrodzenie przy Stacji Strojenia w R5 (ok. 1 ekran do wrót).

### Przedmiot po bossie: **Gitara 7-strunowa + Wah-Wah** (`7-STRING + WAH`)
- Działanie (z GDD): w powietrzu drugie wciśnięcie skoku = fala basu w dół, która wybija bohatera
  (podwójny skok). Wybicie **ON-BEAT** daje wyższy skok (propozycja: zwykłe ok. 3 kafle, ON-BEAT ok. 3,8 kafla;
  razem z pierwszym skokiem ok. 6,8–7,6 kafla).
- Projektowo: półki „W” 5–6 kafli; przy 6 kaflach zalecane wybicie w takt, ale nie wymagane (zapas).
- Potwierdzone przez użytkownika jako nagroda za bossa. Delay/Echo **nie** pojawia się w Świecie 1.
- Otwiera: szyb R6 → R7 (Komin, cała wspinaczka) → R8 Dach → **Świat 2 „Zakład Nr 9”**; sekrety X3, suwnica R2,
  galeria R3, półka R1; dźwignię skrótu SC2.
- Opcja (do decyzji): fala w dół rozbija też „blaszane klapy” w podłodze — drugi typ blokady, przydatny w Świecie 2.

## 4. Wrogowie, pułapki, sekrety

| Pokój | Wrogowie | Pułapki rytmiczne | Uwagi |
|-------|----------|-------------------|-------|
| A0 / A1–A4 | — | — | bez broni, bez przeciwników; jaskinie tylko platformowo |
| R1 | 2× N (przed postumentem), kukła `D` | — | pierwsza walka Gitarą Startową; **żadnych rycerzy przed kostką** |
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
Pułapki **zabierają HP i odrzucają, nie zabijają od razu** (decyzja użytkownika); śmierć tylko, gdy HP spadnie do 0
(zwykłe „WIPED OUT!” i odrodzenie w checkpoincie):
- **Lawa**: 20 obrażeń i przeniesienie na ostatni bezpieczny grunt (ostatnia pozycja stojąca na podłodze ≥ 2 kafle
  od krawędzi lawy), krótka nietykalność jak po trafieniu.
- **Młot parowy** (pułapka, nie wróg): opada na stopę, 25 obrażeń i odrzut poza strefę młota, nie do zniszczenia.
- **Zawór pary**: bucha na werbel na 2 kafle w górę, 10 obrażeń i odrzut w bok.
- Zasada projektowa: pod każdą pułapką i obok lawy musi istnieć bezpieczny grunt w zasięgu odrzutu (`HURT.knockback_x`).

**Nagrody za backtracking:**
- **Struna** (+10 max HP) ×4: X1 (od razu, za C), suwnica R2, galeria R3, półka nad bramą R1 (trzy ostatnie po bossie).
- **Złota Kostka** (X3): +15 startowego Gain po każdym odrodzeniu albo wolniejsze opadanie Gain — do wyboru.
- Napisy fabularne w R5 i X1 (krótkie, po angielsku, np. `THE MASTER FORGES ON THE ONE.`).

## 4a. Grafika do zamówienia w PixelLab (nowe strefy)

Format zgodny z obecnym pipeline (`tools/make_world1_tiles.py`, `Cfg.PARALLAX_LAYERS`):
- **Kafle terenu:** arkusz „dual-grid” **4×4 kafle 32×32 = 128×128 px**, przezroczyste tło, ten sam układ co
  `floor_1_tileset.png` / `wall_tileset.png`; dla każdej strefy para: **podłoga** (`floor_tileset.png`) i **ściana**
  (`wall_tileset.png`). Skrypt składa z nich atlas 81 kafli + warianty wierzchu i cegieł.
- **Bariera C:** pojedynczy kafel **32×32** (`cracked.png`) w stylu ściany strefy.
- **Tła:** dwie warstwy **344×192 px** na strefę: `<strefa>_bg.png` (daleki plan, scroll 0.15, nieprzezroczysty)
  i `<strefa>_mid.png` (bliższy plan, scroll 0.5, przezroczyste tło u góry/po bokach), jak `world_1_forge_*`.
- Proponowane miejsca: `godot/assets/world_1_assets/<strefa>/` (kafle) i `godot/assets/world_1_forge/<strefa>/` (tła).

| Strefa (pokoje) | Kafle 128×128 (podłoga + ściana) | Bariera 32×32 | Tła 344×192 (bg + mid) | Uwagi |
|-----------------|----------------------------------|---------------|------------------------|-------|
| Brama + Odlewnia (R1, R2, X1) | obecny zestaw `world_1` | obecna | obecne `world_1_forge` | nic nowego (postument kostki: grafika `P` jak w R0) |
| Hale Kowadeł (R3) | płyty stalowe z nitami / ściana z kowadłami i łańcuchami | tak | hala z młotami parowymi w oddali | |
| Zbiorniki Hartownicze (R4, X3) | kratowe pomosty, mokra stal / nitowane zbiorniki i rury | tak | zbiorniki z olejem, para, chłodny błękit | |
| Warsztat Mistrza (R5) | deski i płyty / cegła z narzędziami | — | warsztat lutnika: gitary i formy na ścianach | spokojniejsza paleta |
| Serce Kuźni (R6) | **własny zestaw:** posadzka z płyt kuźniczych z żarzącymi się szczelinami / ściana pieca z nitowanej stali i cegły ogniotrwałej | opcjonalnie (jeśli w arenie pojawi się bariera, np. kratownica stropu) | wielki piec, łańcuchy, żar | decyzja użytkownika: arena dostaje własne kafle |
| Komin (R7) | sadza i cegła komina / ściana komina | tak | wnętrze komina, iskry w górę | pionowy pokój |
| Dach (R8) | blacha dachowa / murek | — | nocne niebo, kominy Zakładu Nr 9 | zapowiedź Świata 2 |

Elementy specjalne (nie są kaflami dual-grid, każdy wymaga obsługi w kodzie poza moim zakresem):
- **Lawa:** pasek animacji 4 klatki 32×32 (**128×32**) dla powierzchni + 1 kafel 32×32 wnętrza.
- **Krata skrótu:** 32×64 (zamknięta/otwarta jako 2 klatki → 64×64); **dźwignia** 32×32 ×2 stany.
- **Winda (SC1):** klatka 64×64. **Kowadło areny:** 64×32. **Stacja Strojenia:** 32×48.
- **Młot parowy:** 32×64 (2 klatki: górą/dołem → 64×64); **zawór pary:** 32×32 + chmura pary 32×48 (3 klatki).
- Postacie: **Moloch** (ok. 192×192 w grafice = 96×96 w świecie, skala 0,5), **Feedback Wisp** (64×64).

Technicznie: dziś pipeline obsługuje jeden zestaw kafli i jedną parę tła na cały świat. Wybór zestawu per pokój
wymaga rozszerzenia `tools/make_world1_tiles.py` i `slice_builder.gd` (moja część) oraz TileSetu/tła per pokój
w `tools/build_vertical_slice.gd` i `ParallaxBackdrop` (poza moim zakresem).

## 5. Wymagania techniczne (poza zakresem projektanta poziomów)

1. **System pokojów i przejść:** wiele plików danych w `godot/scripts/data/` (np. `forge_gate.gd`, `foundry.gd`…)
   z `MAP`, `SIGNS` i `DOORS`; znaczniki drzwi w mapie jako cyfry `1`–`9` → `DOORS = {"1": {"room": "foundry",
   "door": "1"}}`; rejestr świata (np. `world_1.gd`: id, plik, położenie na mapie). Przejście: wygaszenie ekranu,
   załadowanie pokoju, pojawienie się przy odpowiednich drzwiach z zachowaniem kierunku. R0 zostaje bez zmian
   (`E` nadal wywołuje `_finish()`); sekwencja „Przeniesienie” i A0 to osobne zadanie na później.
2. **Budowa scen:** `tools/build_vertical_slice.gd` buduje jedną scenę — potrzebne budowanie każdego pokoju
   (np. `scenes/rooms/<id>.tscn`) albo budowa w pamięci przez `SliceBuilder` przy wejściu.
3. **Stan gry (autoload, np. `GameState`):** posiadane przedmioty (Distortion, Wah), rozbite bariery i otwarte skróty
   per pokój, pokonany boss, zebrane sekrety, ostatnia Stacja Strojenia, wymuszony punkt odrodzenia areny (R5);
   zapis do `user://save.json`.
   Distortion jest dziś stanem pokoju — musi stać się globalny.
4. **Nowe obiekty mapy:** `Q` Stacja Strojenia, `G` krata/brama skrótu + dźwignia, `L` lawa, `H` młot parowy,
   `V` zawór pary, `U` Struna, `W` przedmiot Wah, `B` boss, cyfry = drzwi. Reguła terenu w `slice_builder.gd`
   (moja część) — lawa jako osobna klasa kafla.
5. **Pułapki:** obrażenia + odrzut / przeniesienie na ostatni bezpieczny grunt (lawa), nie natychmiastowa śmierć.
6. **Gracz:** podwójny skok (stałe `PLAYER.wah_*` w `config.gd`, ocena ON-BEAT wybicia z `RhythmManager`),
   slot w HUD, max HP zmienne (Struny).
7. **Boss:** `core/forgemaster.gd` (czysta logika na `StepPoller` + takty, fazy, okna słabości, testowalna bez sceny),
   `entities/forgemaster.gd` (animacja), pasek HP bossa, wzór perkusji bossa w `DrumPattern`, scenka po walce.
8. **Wrogowie/pułapki:** Feedback Wisp (`core/` + `entities/`), młot parowy i zawór pary jako logika rytmiczna w `core/`.
9. **Kamera i tło w pionowych pokojach:** kamera już śledzi Y; sprawdzić paralaksę przy przewijaniu w pionie
   (dziś przesuwana tylko w X: `background.update_scroll(x)`), granice kamery per pokój.
10. **Grafika per pokój:** wybór zestawu kafli i tła dla pokoju (patrz 4a).
11. **Opcjonalnie:** mapa świata w menu pauzy (dane z rejestru pokojów).

### Proponowana kolejność prac (małe kroki)
1. `GameState` + globalna Distortion (bez zmian widocznych w grze); stan startowy bez gitary (na potrzeby A0).
2. Format pokoju z `DOORS` + rejestr; start testowy w R1 (R0 bez zmian); przejście R1 ↔ R2 (szkic) — test w obie strony.
3. Stacja Strojenia i zapis/odczyt gry.
4. Mapy R1 (postument `P`, kukła `D`, bariera C, pełzacze) i X1 (tylko istniejące elementy: `#`, `C`, `K`, `N`, `R`, `P`, `D`); kafle per pokój, gdy przyjdą arkusze PixelLab.
5. Lawa (`L`) + R2 Odlewnia; potem młot parowy + R3 Hale Kowadeł.
6. R4 pionowy (kamera/paralaksa w pionie) + Feedback Wisp.
7. R5 Warsztat + krata/dźwignia + winda SC1.
8. Logika bossa w `core/` z testami, potem encja, arena R6 i wrota.
9. Wah (podwójny skok) + pickup; R7 Komin, R8 Dach, skrót SC2, zaślepka Świata 2.
10. Sekrety W (X3, suwnica, galeria, półka R1), Struny, Złota Kostka; dopracowanie napisów i tła.

Osobno, później: sekwencja „Przeniesienie” i Sanktuarium Ołtarza (A0) z wejściem do R1 — wymaga stanu „bez broni”
(atak zablokowany do podniesienia gitary) i pickupu Gitary Startowej (poza moim zakresem).

Po każdym kroku z mapą: kontrola przechodniości (BFS, obie strony), podgląd PNG, przebudowa sceny w edytorze.

## 6. Decyzje użytkownika (rozstrzygnięte)

1. Wejście do kuźni nie z wyjścia `E` planszy startowej — przez sekwencję „Przeniesienie” i gitarę na ołtarzu (A0),
   do zaprojektowania później; R0 bez zmian, `E` na razie kończy demo.
2. Nagroda za bossa: 7-strunowa + Wah-Wah (podwójny skok). Delay/Echo nie w Świecie 1.
3. Lawa i pułapki zabierają HP i odrzucają na bezpieczny grunt, nie zabijają od razu.
4. Śmierć na arenie → odrodzenie przy Stacji Strojenia w Warsztacie (R5).
5. Nowe kafle i tła dla nowych stref zamówi użytkownik w PixelLab (lista w 4a).
6. Kostka Distortion zdobywana w kuźni, na początku biomu (postument w R1) — przed nią tylko przeciwnicy, którzy jej
   nie wymagają (pełzacze), bez rycerzy z tarczą.
7. W A0 bohater jest bez broni i nie spotyka przeciwników; gitara z ołtarza to Gitara Startowa z GDD.
8. Arena bossa (R6) dostaje własne kafle (arkusze podłoga + ściana 128×128, w 4a).
9. Sala Prób (R0) to tylko wstępny Vertical Slice — w docelowej grze zostanie usunięta; grę zacznie sekwencja
   „Przeniesienie” i A0, a samouczek przejmuje R1 (pełzacze, kostka Distortion, kukła, bariera).

## 7. Otwarte pytania do użytkownika

Brak — wszystkie rozstrzygnięte (sekcja 6).
