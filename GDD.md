# Game Design Document — *Riff Abyss* (tytuł roboczy)

## 1. Wizja

**Gatunek:** 2D Pixel Art Metroidvania z walką opartą na wyczuciu rytmu (Rhythm-Action).

**Pitch:** Samotny gitarzysta schodzi w głąb połączonych światów, z których każdy brzmi jak inny
podgatunek ciężkiej muzyki. Świat "gra" w swoim tempie — tłoki, wahadła, wrogowie i pułapki
poruszają się w takt. Gracz może walczyć w dowolnym momencie, ale prawdziwa siła przychodzi
dopiero wtedy, gdy zgra się z rytmem.

**Styl wizualny:** 16-bitowy pixel art (bazowa rozdzielczość 640×360, w Godocie 768×432 — kamera oddalona o 20%: bohater 64 px, świat z kafli 16 px w skali 2×; obraz powiększany do okna tylko o całkowitą wielokrotność
bez wygładzania). Ciemna, metalowa paleta: czerń, stal, purpura, ogień.
Tło: 3 warstwy paralaksy (niebo 0.1, odległe ruiny 0.25, bliski plan z łańcuchami 0.75), zapętlone w poziomie.

**Filary designu:**
1. **Rytm jest mocą, nie przymusem** — gra nigdy nie blokuje akcji poza taktem; nagradza za trafienie w takt.
2. **Każdy świat to inny groove** — zmiana BPM zmienia odczucie walki, platformówki i zagadek.
3. **Sprzęt = progresja** — ulepszenia Metroidvanii to efekty i sprzęt gitarowy, które otwierają nowe ścieżki.

## 2. Bohater

Gitarzysta bez imienia (placeholder: *"The Riffer"*). Porusza się płynnie (przyspieszenie / hamowanie,
coyote time, buforowanie skoku, zmienna wysokość skoku). Jego broń to gitara emitująca fale dźwiękowe.

## 3. Światy

| # | Świat | Gatunek | BPM | Klimat i mechaniki |
|---|-------|---------|-----|--------------------|
| 1 | **Kuźnia Stali** | Klasyczny Heavy Metal / NWOBHM | **120** | Lochy, ściany ze wzmacniaczy, stalowe kraty. Tempo "wejściowe" — uczy podstaw rytmu. |
| 2 | **Zakład Nr 9** | Industrial / Nu-Metal | **135** | Fabryki, tłoki i prasy poruszające się w rytm, taśmociągi, synkopowane wzory pułapek. |
| 3 | **Katedra Żałoby** | Gotycki Doom / Symphonic Metal | **85** | Katedry, organy piszczałkowe, powolne ciężkie uderzenia. Okno trafienia węższe — wymaga precyzji. |
| 4 | **Autostrada Thrashu** | Thrash / Speed Metal | **165** | Szybkie tempo, sekcje "walki z czasem", zapadające się platformy, pościgi. |

Każdy świat ma własny podkład perkusyjny (generowany proceduralnie), paletę oraz bossa,
którego wzorzec ataków jest zapisany w taktach.

**Prolog (przed Światem 1).** Bohater przenosi się ze swojego świata: wychodzi z portalu w Szczelinie (`THE RIFT`),
portal znika, a on idzie na zachód przez jaskinie (`CAVE MOUTH`, `THE DROP`, `FORGE TUNNEL`) do zachodniej bramy
Kuźni. W prologu nie ma broni ani przeciwników — tylko ruch i skoki; gitarę bohater zdobywa w Kuźni.

## 4. Mechanika rytmu

### 4.1 Metronom (Rhythm Bar)
- Na dole ekranu znajduje się wizualny **pasek rytmu** z **centralnym punktem uderzenia**.
- Znaczniki beatów zjeżdżają z obu stron do środka; w chwili beatu stykają się z punktem uderzenia.
- Pierwsza ćwierćnuta taktu (downbeat) jest wyróżniona kolorem ognia.

### 4.2 Ocena trafienia
Gracz może atakować w dowolnym momencie (jedno wciśnięcie = jeden atak; przytrzymanie klawisza nie powtarza ataku).
Każdy atak jest oceniany względem najbliższego beatu:

| Ocena | Okno (domyślnie, 120 BPM) | Efekt |
|-------|---------------------------|-------|
| **ON-BEAT** | ±130 ms | **3× obrażeń** (15), przesterowany riff, fala o ~2× większym zasięgu (120 zamiast 56 jednostek) i szybsza, ładuje pasek **Gain** |
| **MISS (OFF-BEAT)** | poza oknem | Obrażenia bazowe (5), krótka fala, **stłumiona, fałszująca struna**, przerwane combo i **zacięcie gitary na 0,7 s** |

**Skok w rytm:** jeśli skok został wciśnięty ON-BEAT (w oknie ±130 ms), to aż do lądowania ataki w powietrzu
mają szersze okno **±200 ms** (`RHYTHM.air_hit_window_ms`). Skok i riff „na raz” są przez to wyrozumiałe.
Fioletowy błysk pod stopami pokazuje, że skok trafił w beat.

**Zasady przeciw "mashowaniu":**
- Po trafieniu ON-BEAT kolejny atak odblokowuje się dopiero, gdy otwiera się okno następnego beatu — maksymalnie **jeden atak na beat**.
- Wciśnięcie ataku w tym czasie ("TOO FAST!") liczy się jak pudło: zacięcie na 0,7 s i przerwane combo.
- W trakcie zacięcia wciśnięcia nic nie robią ("JAMMED!", suche kliknięcie); bohater jest zabarwiony na czerwono, a pod punktem uderzenia na pasku rytmu kurczy się czerwony pasek blokady.
- **Atak naładowany (Distortion) da się zacząć zawsze:** każde wciśnięcie zaczyna ładowanie — także poza rytmem,
  w trakcie zacięcia i w czasie cooldownu. Pełne naładowanie (0,32 s) zawsze wystrzeli przy puszczeniu, a ocenie
  podlega moment **puszczenia**: ON-BEAT = 25 obrażeń i rozbicie tarczy, poza rytmem = 6 obrażeń i zacięcie.
- Krótkie stuknięcie w trakcie blokady (puszczone przed naładowaniem) nadal liczy się jak "TOO FAST!"/"JAMMED!",
  więc ładowanie nie otwiera furtki do mashowania (zmierzone: tyle samo ataków przy mashowaniu co wcześniej).

Dodatkowo:
- Okno trafienia jest stałe w milisekundach, ale dla Świata 3 (85 BPM) zawęża się (precyzja),
  a w Świecie 4 (165 BPM) skaluje się w dół proporcjonalnie, by zachować trudność.
- **Combo**: kolejne ON-BEAT z rzędu zwiększają mnożnik Gain. Pudło resetuje combo.
- Kalibracja opóźnienia audio (offset) w menu opcji.

### 4.3 Gain (przester)
- Pasek 0–100. Każde ON-BEAT dodaje Gain (bazowo +12, z bonusem za combo).
- Gain powoli opada, jeśli gracz nie gra w takt.
- Pełny Gain jest zasobem dla najmocniejszych umiejętności (Full Stack).

## 4.4 Zdrowie bohatera
- **100 HP**, pasek w lewym górnym rogu HUD (nad paskiem Gain). Po trafieniu pasek błyska, a jasny segment pokazuje
  właśnie utracone punkty i powoli znika; poniżej 30% pasek pulsuje.
- Obrażenia (Metronom-Rycerz): **dotyk 10**, **cios mieczem 25**. Każde trafienie: odrzut, chwilowa nietykalność
  (bohater miga), przerwane combo i −20 Gain; nad głową liczba utraconych punktów.
- **Śmierć** (0 HP): bohater pada, cały Gain przepada, napis "WIPED OUT!", po 1,6 s odrodzenie w ostatnim minionym
  checkpoincie (albo w punkcie startowym pokoju) z pełnym HP i 1,5 s nietykalności. Postęp w pokoju (zebrane przedmioty,
  rozbite bariery) zostaje. Pokonani wrogowie: w prototypie Phaser zostają pokonani; w porcie Godot 4 domyślnie
  **odradzają się przy punkcie zapisu** (wszyscy wracają na swoje posterunki z pełnym HP i tarczą) — przełącznik
  `CHECKPOINT.respawn_enemies` w `godot/scripts/config.gd`.
- Leczenie: na razie brak (planowane źródła: znajdźki / Full Stack).

## 5. Ekwipunek gitarowy (ulepszenia Metroidvanii)

| Ulepszenie | Działanie | Otwiera |
|------------|-----------|---------|
| **Gitara Startowa** (czysty / lekki crunch) | Podstawowe cięcie falą dźwiękową przed bohaterem. | — |
| **Kostka Distortion / Overdrive** | Naładowany (przytrzymany i puszczony) atak **w rytm** niszczy popękane bariery akustyczne i pancerze wrogów. | Popękane ściany, opancerzeni wrogowie |
| **Kostka Delay / Echo** | Tworzy dźwiękowy hologram gracza, który trwa **2 takty** i powtarza jego ataki — pozwala wciskać odległe przełączniki. | Zagadki z przełącznikami na odległość / z czasem |
| **Gitara 7-strunowa + Wah-Wah** | Fala uderzeniowa w dół działająca jak **podwójny skok** (wybicie na fali basu). Wybicie w takt daje wyższy skok. | Wyższe półki, szyby pionowe |
| **Wzmacniacz Lampowy (Full Stack)** | Po zebraniu **pełnego paska Gain** uwalnia falę uderzeniową na cały ekran. | Bariery "ciszy", fale wrogów, fazy bossów |

## 6. Wrogowie

### 6.1 Opancerzony Metronom-Rycerz (Ś1) — zaimplementowany
- **Ruch tylko na stopę perkusji:** rycerz wykonuje dokładnie jedną akcję przy każdym uderzeniu stopy
  (w Świecie 1: na 1, 2&, 3, 3& w takcie), a między uderzeniami stoi nieruchomo. Jego chód jest więc
  synkopowany, ale w pełni przewidywalny ze słuchu.
- **Hełm-metronom:** wahadło na hełmie wychyla się do skrajnej pozycji dokładnie na każdy beat — to wskazówka rytmu.
- **Zachowanie:** patroluje swój odcinek podłogi (do 6 kafli w każdą stronę); gdy gracz jest blisko na tym samym
  poziomie, odwraca się do niego i podchodzi szybszym krokiem (12 px zamiast 8). W zasięgu ciosu robi **zamach**
  (jedno uderzenie stopy, czytelny telegraf), po czym **tnie dwa razy** — na dwóch kolejnych uderzeniach stopy
  (drugie cięcie tylko, jeśli gracz wciąż jest w zasięgu). Rytm ataku: zamach–cios–cios, ok. 2,7 ciosu na takt
  (wcześniej 2).
- **Tarcza:** blokuje każdy atak (OFF-BEAT, ON-BEAT, naładowany poza rytmem). Rozbija ją **wyłącznie
  naładowany atak z kostką Distortion trafiony ON-BEAT**. Po rozbiciu rycerz jest oszołomiony przez 4 uderzenia stopy
  i przyjmuje normalne obrażenia (30 HP).
- **Kontakt i cios:** odrzucają gracza, przerywają combo i zabierają 20 Gain; po trafieniu gracz jest chwilowo nietykalny.
- Pokonanie daje +30 Gain.

### 6.2 Werblowy Pełzacz (Snare Crawler, Ś1) — zaimplementowany
- Mały pancerzyk-werbel na pajęczych nóżkach. **Rusza się tylko na werbel** (beaty 2 i 4) — przeciwieństwo
  rycerza, który chodzi na stopę. Na każdy werbel skacze o jeden kafel: patroluje (do 3 kafli w każdą stronę),
  a gdy zauważy gracza na swoim poziomie (do 6 kafli), skacze w jego stronę; na krawędzi podłoża czeka.
- **Bez tarczy, 10 HP:** dwa zwykłe riffy albo jeden ON-BEAT. Kontakt zabiera 10 HP. Pokonanie: +10 Gain.
- Uczy słuchania werbla; pierwszy stoi na platformie w drodze do kostki Distortion (da się go pokonać bez niej).

### 6.3 Szkice
- **Feedback Wisp** (Ś1) — dryfujący pisk sprzężenia, porusza się co beat.
- **Piston Drone** (Ś2) — atakuje na 2 i 4.
- **Choir Wraith** (Ś3) — wolne, potężne ataki na downbeat.
- **Speed Demon** (Ś4) — szybkie serie ósemkowe.

## 7. Sterowanie (domyślne)
| Akcja | Klawiatura |
|-------|------------|
| Ruch | ← → / A D |
| Skok | Spacja / W / ↑ / Z / K |
| Atak (riff) | J / X |
| Atak naładowany (Distortion) | przytrzymaj J / X i puść w takt |
| Restart pokoju | R |
| Podgląd klawiszy (diagnostyka) | F2 |

Zalecany układ bez ghostingu klawiatury: **A/D** ruch, **K** skok, **J** atak (ręce na osobnych klawiszach).
Na wielu klawiaturach kombinacja strzałka + Spacja + J nie rejestruje trzeciego klawisza (bieg + ładowanie + skok).

## 8. Pętla gry
Eksploracja → napotkanie bariery → odnalezienie sprzętu → powrót (backtracking) → nowa strefa → boss świata.

## 9. Zakres Vertical Slice (Świat 1, 120 BPM)
- Jeden pokój testowy (120×17 kafli): część szkoleniowa z kostką Distortion i popękaną barierą, za nią „The Gauntlet”
  — podwyższenia, trzypoziomowa wspinaczka po platformach, 4 rycerzy i 4 pełzacze, checkpoint za barierą i wyjście
  na końcu. Ruch, skok, pasek rytmu zsynchronizowany z perkusją Web Audio.
- Atak gitarą z oceną OFF-BEAT / ON-BEAT i różnym dźwiękiem.
- Kostka Distortion do zebrania; popękana ściana po prawej rozbijana naładowanym atakiem w takt.

## 10. Port do Godot 4
- Folder `godot/` zawiera port Vertical Slice 1:1 (Godot 4.3+, GL Compatibility): te same stałe (`scripts/config.gd`
  = `src/config.ts`), ta sama mapa, wrogowie, Gain, bariera, kostka Distortion, HUD metronomu i dźwięk.
- Zegar rytmu: pozycja odtwarzania pętli perkusji na `AudioServer` (z kompensacją opóźnienia wyjścia), okno ON-BEAT ±130 ms.
- Dźwięk: te same przepisy syntezy co w Web Audio, renderowane w kodzie do `AudioStreamWAV` (bez plików audio).
- Scenę i TileSet generuje skrypt edytora `godot/tools/build_vertical_slice.gd` (Ctrl+Shift+X).
- Różnica względem prototypu: odradzanie wrogów przy checkpoincie (patrz 4.4).

