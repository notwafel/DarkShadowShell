# Audyt wydajności DarkShadow Shell (RAM / CPU / IPC)

Stan: V7.49. Host audytu: macOS (brak Hyprlanda), więc liczby procesów i zależności są ustalone ze źródeł
(kod, `main.c` mpvpaper, `demux/demux.c` mpv), a pomiary RSS/PSS trzeba wykonać na maszynie docelowej
poleceniami z sekcji 8. Nie podaję wymyślonych liczb.

Cel: ~2.0 GB → 1.2–1.5 GB w spoczynku, 2×2560×1440, tapeta 4K 60 FPS, bez obniżania jakości, FPS ani rozdzielczości.

---

## 1. Mapa procesów (przed)

```
Hyprland (config/hypr/*.lua)
├─ rice-bar start ──────────────► quickshell -p rice-desktop          [QS #1, największy]
│   ├─ rice-ws-watch            bash + socat, zdarzenia socket2 (tylko dla Waybara)
│   ├─ rice-rules watch         python, subskrypcja socket2 (reguły okien)
│   ├─ rice-update watch        python, 1 wybudzenie / 24 h
│   ├─ rice-screentime watch    python, hyprctl activewindow co 10 s
│   ├─ rice-welcome start       jednorazowo (potem exit)
│   ├─ Variants → rice-busy <screen>   python, 1 na monitor (auto-hide)
│   ├─ rice-cava                tylko gdy wizualizer ma odbiorcę (CavaFeed)
│   └─ 214 obiektów `Process` (185 miejsc z `command:`), 156 spawnów `bash -c` (jednorazowe)
├─ rice-walls awww ─────────────► awww-daemon; gdy tapeta to wideo: mpvpaper -p -o … ALL <plik>   [1 proces, 1 mpv]
├─ rice-notifyd                 ustawia usługę D-Bus i wychodzi (serwer powiadomień = QS)
├─ rice-services polkit         agent polkit (jednorazowo)
├─ hypridle
├─ border-sync                  jednorazowo (albo niri apply)
├─ ws-watch                     bash + socat (tylko Waybar)
├─ rice-canvasd                 python, czyta /dev/input (Infinite Desktop)
└─ rice-settings                „parked" — domyślnie TRZYMA ~300 MB (bin/rice-settings:23-24)
```

Współdzielone dostawcy danych, które już istnieją (i są dobre):

```
BarSvc (singleton)   → rice-services bar      (co 10 s, tylko gdy bar/dock widać)
                     → rice-weather json      (na żądanie / 30 min)
CavaFeed (singleton) → rice-cava              (jeden proces na całą powłokę, users > 0)
NotifServer (QS)     → D-Bus org.freedesktop.Notifications (maxTracked 200)
```

## 2. Zduplikowane pobieranie danych

| Dane | Kto pyta | Jak | Uwaga |
|---|---|---|---|
| Wi-Fi / BT / DND | BarSvc, ControlCenter, WifiMenu, BluetoothMenu | 4 niezależne procesy (`rice-services bar`, `rice-services state`, `nmcli`, `rice-bluetooth`) | CC i menu tylko gdy otwarte; bar co 10 s |
| Pogoda | BarSvc.wx, ForecastWidget, WeatherPillsWidget, SkyWidget, DynIsland | 5 × własny `rice-weather` + 5 × Timer 1 800 000 ms | ten sam JSON, 5 ścieżek |
| Zegar/data | 22 × `now = new Date()` w 22 Timerach (1 s / 15 s / 30 s / 60 s) | każdy widget własny tick | patrz §3 |
| fonts.json | `Fonts.qml` × 3 powłoki (desktop, settings, welcome) | `watchChanges` **plus** reload co 5 s | 36 odczytów/min łącznie |
| sfx.json | `Sfx.qml` × 3 powłoki | reload co 30 s | 6/min |
| Właściciel powiadomień | Notifs.qml | `busctl --user status` co 60 s | da się z D-Bus `NameOwnerChanged` |
| Aktywne okno | rice-screentime (10 s), rice-busy (zdarzenia), Bar (focus 1 s gdy nagrywanie) | różne źródła | screentime jest jedynym „pollującym" |

Wniosek: najdroższa duplikacja to **pogoda** (5 procesów + 5 timerów) i **data** (22 timery). Nie są to duże
procesy, ale to 27 timerów i dziesiątki wybudzeń/min w jednym procesie QS.

## 3. QML: obiekty w tle, timery, tekstury

Liczby (294 pliki QML, 54 169 linii):

- **248** `Timer`; w `rice-desktop` **124**, `rice-settings` 83, `rice-apps` 18, `rice-lockscreen` 16, `rice-welcome` 5.
- **10** timerów `repeat: true` z `running: true` (zawsze), **88** powtarzalnych warunkowo (dobrze: `running:` zależne od widoczności).
- **22** niezależne `new Date()` (§2).
- **52** `Canvas` (rasteryzacja CPU; najdroższe: `WavyLine`, `WavyArc` — `interval: 50`), **16** `MultiEffect`, **12** `layer.enabled` (FBO).
  Wszystkie 12 `layer.enabled` są w pickerach/podglądach lub `RoundImage` (na żądanie) — nie ma stałego pełnoekranowego FBO.
- Widgety: `WidgetWindow` liczy powierzchnię **na rozmiar widgetu + 56 px**, nie pełny ekran (świadoma optymalizacja, V7.44), więc bufory są małe.
- Ukryte widgety: `Variants` + `active:` — wyłączony widget nie powstaje („an off widget takes no memory").
- Pełnoekranowe powierzchnie: `DynIsland` i panele — sprawdzić liczbę warstw na monitor (§7 pomiar).

Animacje — stan i wnioski:

- Wspólny język ruchu: `Look.decel/accel`, Material 3, `WidgetWindow.fk` 130/380 ms, menu fade 180/120 ms, `DynIsland` własna sprężyna. **Zamierzone różnice — nie ujednolicać.**
- Konkurencja o tę samą właściwość: `WidgetWindow` animuje `fk`, `holder.opacity`, `holder.scale` i `Translate.y` z różnych miejsc (auto-hide vs edytor). Działa, ale trzy niezależne `Behavior` na jednym obiekcie — do ewentualnego scalenia w jeden stan `fk`.
- Zduplikowany mechanizm fazy: `WavyLine`, `WavyArc`, `GaugeWidget` (×2), `Slider`, `GamePanel`, `Lyrics` liczą fazę `Date.now()` w **własnych** timerach 33–50 ms. Kandydat na jeden `Tick` singleton (jeden Timer, subskrybenci czytają `t`) — mniej callbacków na klatkę, bez zmiany wyglądu.

## 4. mpvpaper / mpv — zweryfikowane w źródle

- `src/main.c`: **jeden** `mpv_handle` i **jeden** `mpv_render_context` na proces; `render(output)` woła
  `mpv_render_context_render` dla każdej powierzchni z tego samego kontekstu GL. Czyli `mpvpaper … ALL` **dekoduje raz
  i prezentuje na oba monitory**. Dwa procesy mpvpaper = podwójne dekodowanie — tego nie robimy (skrypt już używa `ALL`).
- Pamięć: domyślne limity demuxera w mpv (`demux/demux.c`): `max_bytes = 150 MiB`, `max_bytes_bw = 50 MiB` → do ~200 MB
  pakietów. Dla lokalnego pliku w pętli to zbędne. **V7.49**: `demuxer-max-bytes=64MiB`, `demuxer-max-back-bytes=16MiB`,
  `demuxer-donate-buffer=no` (bez wpływu na dekoder, FPS i jakość).
- `hwdec=auto-safe` jest OK dla libmpv render API: NVIDIA → `nvdec` (zero-copy CUDA/EGL), AMD/Intel → `vaapi`
  (+`vaapi-egl`). Weryfikacja na maszynie: log mpv (`msg-level=vd=v`) albo `nvidia-smi` / `intel_gpu_top` / `radeontop`.
- `profile=fast` = tańsze skalowanie, ale też `vd-lavc-skip*` (delikatny kompromis jakości). Zostawione świadomie;
  jeśli priorytetem jest absolutna jakość — usunąć i zmierzyć CPU.
- `-p` (pauza gdy pełnoekranowe okno zasłania) — zostaje: realna oszczędność w grach.
- Odrzucone alternatywy: osobny mpvpaper na monitor (2× dekodowanie), `glpaper` (brak dekodera), `hyprpaper`/`swaybg`
  (tylko statyczne), plugin do kompozytora (nie do utrzymania). Współdzielenie klatek „ponad" mpvpaper nie jest
  potrzebne, bo jeden proces już je współdzieli.

## 5. Główne rekomendacje (architektura vs kod)

| # | Zmiana | Typ | Zysk | Ryzyko |
|---|---|---|---|---|
| A1 | `Settings` domyślnie „lazy" zamiast parked | arch. | ~300 MB | wolniejsze otwarcie (~1 s) |
| A2 | Jedno źródło pogody (BarSvc.refreshWx dla wszystkich widgetów) | arch. | 4 procesy + 4 timery mniej | niskie |
| A3 | Jeden `Clock` singleton zamiast 22 timerów daty | arch. | 21 timerów mniej | niskie |
| A4 | Jeden `Tick` dla efektów fazowych | arch./kod | mniej callbacków/klatkę | niskie |
| C1 | Limit bufora demuxera mpvpaper | kod | ~120–160 MB | bardzo niskie (V7.49) |
| C2 | `Fonts`/`Sfx`: reload tylko po realnej zmianie (albo 30 s/60 s) | kod | 30+ wybudzeń/min | niskie |
| C3 | Właściciel powiadomień: D-Bus `NameOwnerChanged` zamiast `busctl` co 60 s | kod | 1 proces/min | niskie |

Kolejność: C1 (zrobione) → pomiar → A1 (decyzja użytkownika) → A2/A3 → A4 → C2/C3.

## 6. Mapa po (docelowa)

```
Hyprland
├─ quickshell rice-desktop  (bar, dock, widgety, wyspa, panele — jeden proces)
│   ├─ BarSvc ──► rice-services bar (10 s)   ── jedno źródło Wi-Fi/BT/DND dla bara/docka/CC
│   │           └► rice-weather (30 min)     ── jedno źródło pogody dla wszystkich widgetów
│   ├─ Clock (singleton, 1 tick)             ── data dla wszystkich widgetów
│   ├─ Tick (singleton, 1 timer fazy)        ── płyny/gwiazdy/ringi
│   ├─ CavaFeed ──► rice-cava (users > 0)
│   └─ rice-busy × monitor (zdarzenia)
├─ mpvpaper (1 proces, 1 dekod, bufor 64+16 MiB)
├─ rice-screentime watch / rice-rules watch / rice-update watch   (zdarzenia, nie polling)
└─ rice-settings  — tylko na żądanie (lazy)
```

## 7. Weryfikacja (na maszynie docelowej)

```sh
# 1) punkt odniesienia i po każdej zmianie (PSS = uczciwa pamięć)
rice-perf                 # tabela: pamięć + CPU na część
rice-perf json            # to samo + "fixes"

# 2) sam mpvpaper i GPU
pgrep -af mpvpaper
nvidia-smi                # lub: intel_gpu_top / radeontop
cat /proc/$(pgrep -x mpvpaper | head -1)/smaps_rollup | grep -E 'Pss|Private'

# 3) CPU i wybudzenia
pidstat -p $(pgrep -f quickshell/rice-desktop) 1 10
powertop --time=30 --html=/tmp/pw.html     # „Wakeups/s"

# 4) IPC (ile procesów potomnych spawnuje shell)
strace -f -c -p $(pgrep -f quickshell/rice-desktop) -e trace=execve   # 10 s, potem Ctrl-C

# 5) poprawność wspólnych danych
#    zmień jasność motywu / tapetę / Wi-Fi i sprawdź, czy bar, dock, CC i widgety aktualizują się razem
```

Kryteria sukcesu: suma `rice-perf` ≤ 1.5 GB przy 2 monitorach i 4K60; brak wzrostu CPU; brak migotania/rozjazdu
danych między komponentami; ustawienia nadal działają.

## 8. Zasady, których ten audyt przestrzega

- Żadnych limitów FPS, rozdzielczości, bitrate ani wyłączania efektów „dla RAM-u".
- Każda zmiana osobno, po pomiarze; możliwość powrotu.
- Usunięcie funkcji tylko za wyraźną zgodą.
