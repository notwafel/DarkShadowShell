#!/usr/bin/env python3
"""The installer of DarkShadowShell Reimagined, full screen in the terminal. No dependencies.

It only asks: what you choose here goes to install.sh as options, and that does the work (the same steps as
./install.sh --classic). Nothing on the computer changes before Install on the last page.

The atom in the middle of the install is the progress: its orbits light up as far as it is."""
import json
import math
import os
import random
import re
import select
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import termios
import threading
import time
import tty
import unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
HOME = os.path.expanduser("~")
RICE = HOME + "/.config/rice"
BIN = HOME + "/.local/bin"
GIT = os.path.exists(ROOT + "/.git")


def label(v):
    """9.12 in the file VERSION is shown as 9.1.2 (bin/rice-update label says why)"""
    m = re.match(r"^(\d+)\.(\d)(\d)$", v)
    if not m or int(m.group(1)) < 9 or m.group(2) + m.group(3) == "00":
        return v
    return m.group(1) + "." + m.group(2) + ("." + m.group(3) if m.group(3) != "0" else "")


DRY = any(a in ("-n", "--dry-run") for a in sys.argv[1:])

# ---------------------------------------------------------------- words
LANGS = [("en", "English"), ("pl", "Polski"), ("de", "Deutsch"), ("es", "Español"), ("fr", "Français"), ("it", "Italiano"),
         ("pt-BR", "Português"), ("nl", "Nederlands"), ("cs", "Čeština"), ("sv", "Svenska"), ("ro", "Română"), ("hu", "Magyar"),
         ("tr", "Türkçe"), ("ru", "Русский"), ("uk", "Українська"), ("ja", "日本語"), ("ko", "한국어"), ("zh-CN", "简体中文"),
         ("id", "Indonesia"), ("vi", "Tiếng Việt")]
PL = {
    "Language": "Język", "Welcome": "Witaj", "Desktop": "Pulpit", "Extras": "Dodatki", "Programs": "Programy", "Review": "Sprawdź", "Install": "Instaluj", "Done": "Gotowe",
    "The language of the shell, and of this installer where it can.": "Język powłoki, a także tego instalatora, jeśli go zna.",
    "Welcome to Reimagined": "Witaj w Reimagined", "The bar, the widgets, Settings, the lock screen and the rest of your desktop, made as one.": "Pasek, widżety, Ustawienia, ekran blokady i cała reszta pulpitu, zrobione jako całość.",
    "Version": "Wersja", "You have": "Masz teraz", "nothing yet": "jeszcze nic", "User": "Użytkownik", "System": "System", "Processor": "Procesor", "Graphics": "Grafika", "Programs from": "Programy z", "Nothing on this computer changes until you say so on the last page.": "Nic się nie zmieni, dopóki nie potwierdzisz tego na ostatniej stronie.",
    "Begin": "Zaczynamy", "Update": "Aktualizuj", "Change the setup": "Zmień wybór", "Reinstall": "Od nowa", "Quit": "Wyjdź", "Next": "Dalej", "Back": "Wstecz",
    "Puts the version of this folder in. Your settings and choices stay.": "Wgrywa wersję z tego folderu. Ustawienia i wybory zostają.",
    "Gets the newest version. Your settings and choices stay.": "Pobiera najnowszą wersję. Ustawienia i wybory zostają.", "Go through the pages again and install what you add.": "Przejdź strony jeszcze raz i doinstaluj to, co dodasz.",
    "Writes every file again, also the ones you changed. Yours are backed up first.": "Zapisuje wszystkie pliki od nowa, także te zmienione. Twoje najpierw trafią do kopii.", "A few pages of choices, then it installs by itself.": "Kilka stron wyborów, potem instaluje się samo.", "Leave without changing anything.": "Wyjdź bez żadnych zmian.",
    "Which window manager carries the shell. Mark more than one and you pick on the login screen.": "Na jakim menedżerze okien stoi powłoka. Zaznacz więcej niż jeden, a wybierzesz przy logowaniu.", "A tiling desktop with rich animations. The shell is made on it.": "Kafelkowy pulpit z bogatymi animacjami. Na nim powstaje ta powłoka.",
    "Windows side by side on an endless strip that you scroll.": "Okna obok siebie na niekończącej się wstędze, którą przewijasz.",
    "Small and quick, with a layout of its own for every workspace.": "Mały i szybki, z osobnym układem dla każdego obszaru.",
    "The calm classic: windows share the screen, nothing moves by itself.": "Spokojny klasyk: okna dzielą ekran, nic nie rusza się samo.", "One endless canvas: drag it, zoom it, fly between nine places.": "Jedno płótno bez końca: przesuwasz je, przybliżasz i skaczesz między dziewięcioma miejscami.",
    "not for this release": "nie na to wydanie", "%s is too old for it.": "%s jest na to za stare.", "The shell needs Hyprland 0.55, %s has %s.": "Powłoka potrzebuje Hyprlanda 0.55, a %s ma %s.", "and": "i", "or": "albo", "mark": "zaznacz", "go on": "dalej",
    "installed": "zainstalowany", "will be installed": "zostanie zainstalowany", "recommended": "polecany",
    "What else comes along. You can change all of it later.": "Co jeszcze dochodzi. Wszystko zmienisz też później.",
    "Infinite Desktop": "Infinite Desktop", "Move and zoom your windows on an endless canvas in Hyprland 0.56 or later.": "Przesuwaj i skaluj okna na nieskończonym płótnie w Hyprlandzie 0.56 lub nowszym.",
    "Boot animation": "Animacja startu", "The boot animation": "Animacja startu", "An atom while the computer starts, or your own picture later (Plymouth). It changes only this system's own start: Windows and other systems stay as they are.": "Atom, gdy komputer się włącza, a później też Twój własny obraz (Plymouth). Zmienia tylko start tego systemu: Windows i inne systemy zostają, jakie były.",
    "Login screen": "Ekran logowania", "The login screen of the shell for SDDM, with your wallpaper and colors.": "Ekran logowania powłoki dla SDDM, z Twoją tapetą i kolorami.", "Now this computer logs in with %s, SDDM takes its place.": "Teraz logujesz się przez %s. SDDM zajmie jego miejsce.",
    "Depth on the lock screen": "Głębia na ekranie blokady", "The clock stands behind the person in your wallpaper. Downloads about 300 MB in the background.": "Zegar chowa się za postacią z tapety. Pobiera w tle około 300 MB.",
    "Live wallpapers": "Żywe tapety", "Videos as your wallpaper (mpvpaper).": "Filmy jako tapeta (mpvpaper).", "Sound visualizer": "Wizualizer dźwięku", "The bars that dance with your music, in the bar and the widgets (cava).": "Słupki tańczące do muzyki, na pasku i w widżetach (cava).",
    "Fish shell": "Powłoka fish", "A friendly command line with suggestions and colors.": "Przyjazny wiersz poleceń z podpowiedziami i kolorami.", "Fastfetch": "Fastfetch", "A card about your system in the terminal.": "Karta o Twoim systemie w terminalu.",
    "Calendar app": "Kalendarz", "GNOME Calendar, opened from the clock.": "Kalendarz GNOME, otwierany z zegara.", "Volume mixer": "Mikser głośności", "Pavucontrol, every program's own volume.": "Pavucontrol, osobna głośność każdego programu.",
    "Update the system first": "Najpierw zaktualizuj system", "Arch wants this before new programs. Off: faster, but a download can fail.": "Arch wymaga tego przed nowymi programami. Bez tego jest szybciej, ale pobieranie może się nie udać.",
    "What the keys open, and everything that gets installed.": "Co otwierają skróty i wszystko, co się zainstaluje.", "Terminal": "Terminal", "Browser": "Przeglądarka", "File manager": "Menedżer plików", "Super + Return": "Super + Return", "Super + B": "Super + B", "Super + E": "Super + E",
    "the one I have": "ta, którą mam", "none": "żadna", "our own Files": "nasz własny Files", "Nautilus too": "także Nautilus", "in all": "razem", "new": "nowe", "here already": "już są", "new ": "nowy", "here": "jest",
    "%s cannot be filled by this installer. It copies the shell and tells you at the end what is still missing.": "%s: ten instalator nie umie tu doinstalować programów. Skopiuje powłokę i na końcu powie, czego brakuje.",
    "This happens when you go on.": "To się stanie, gdy pójdziesz dalej.", "Window manager": "Menedżer okien", "%d new, %d are here already": "%d nowych, %d już jest", "Left out": "Pominięte", "nothing": "nic", "Your old files": "Twoje stare pliki", "are kept in ~/.config": "zostają w ~/.config", "on": "tak", "off": "nie",
    "It asks for your password once, then runs by itself.": "Raz zapyta o hasło, potem działa samo.", "It runs by itself.": "Działa samo.", "Start now.": "Zacznij teraz.",
    "Your password": "Twoje hasło", "It is needed once, to install programs. It goes to sudo on this computer and nowhere else.": "Potrzebne raz, do instalacji programów. Trafia do sudo na tym komputerze i nigdzie indziej.", "That is not it. Try again.": "To nie to. Spróbuj jeszcze raz.", "Checking…": "Sprawdzam…", "You may not use sudo here. Ask who set up this computer.": "Nie możesz tu używać sudo. Zapytaj osobę, która ustawiała ten komputer.",
    "Installing Reimagined": "Instaluję Reimagined", "Updating Reimagined": "Aktualizuję Reimagined", "What it is doing": "Co teraz robi", "Packages": "Programy", "Fonts": "Czcionki", "Config files": "Konfiguracja", "Apps and scripts": "Aplikacje i skrypty", "Finishing": "Wykończenie", "Your choices": "Twoje wybory", "Getting ready": "Przygotowanie",
    "Stop the installation?": "Przerwać instalację?", "What is installed so far stays.": "To, co już zainstalowane, zostanie.", "Keep going": "Działaj dalej", "Stop": "Przerwij",
    "It is there after the next login.": "Zobaczysz go po następnym zalogowaniu.",
    "The dry run is over": "Próba skończona", "Nothing was changed. Run ./install.sh to install it.": "Nic nie zostało zmienione. Żeby zainstalować, uruchom ./install.sh.",
    "Reimagined is installed": "Reimagined jest zainstalowany", "Reimagined is up to date": "Reimagined jest aktualny", "Something went wrong": "Coś poszło nie tak", "Not everything worked": "Nie wszystko się udało",
    "Log out and pick %s on the login screen. The rest starts by itself, with a short tour.": "Wyloguj się i wybierz %s na ekranie logowania. Reszta ruszy sama, z krótkim powitaniem.", "It is running already. Super + U opens Settings, Super + / shows the keys.": "Już działa. Super + U otwiera Ustawienia, Super + / pokazuje skróty.",
    "You stopped it": "Instalacja przerwana", "This is what it said:": "Oto co powiedział:", "Everything it printed: %s": "Wszystko, co wypisał: %s", "Restart now": "Uruchom ponownie", "Later": "Później", "Close": "Zamknij", "Try the plain installer: ./install.sh --classic": "Spróbuj zwykłego instalatora: ./install.sh --classic", "Restarts the computer.": "Uruchamia komputer ponownie.", "Closes this. Restart whenever you like.": "Zamyka to okno. Uruchom ponownie, kiedy chcesz.",
    "move": "ruch", "choose": "wybierz", "change": "zmień", "back": "wstecz", "quit": "wyjdź", "scroll": "przewiń", "any key": "dowolny klawisz", "Make the window a little larger, please.": "Powiększ trochę okno.", "Setting the terminal": "Ustawiam terminal", "Setting the browser": "Ustawiam przeglądarkę", "The login screen": "Ekran logowania", "Depth, in the background": "Głębia, w tle", "Infinite Desktop (its page opens after you log in)": "Infinite Desktop (jego strona otworzy się po zalogowaniu)", "Language of the shell": "Język powłoki",
    "Dry run: nothing will be changed.": "Próba: nic nie zostanie zmienione.", "the package manager": "menedżera pakietów",
}
lang = "en"


def T(s):
    return PL.get(s, s) if lang == "pl" else s


# ---------------------------------------------------------------- the screen
LINUX = os.environ.get("TERM", "") in ("linux", "vt100", "vt220")     # the bare console: few letters, sixteen colors
TRUE = os.environ.get("COLORTERM", "") in ("truecolor", "24bit")
ACC, ACC2, NUC = (146, 226, 203), (74, 132, 118), (255, 184, 142)
INK, DIM, FAINT, LINE = (236, 238, 240), (158, 164, 170), (98, 104, 110), (58, 63, 68)
GOOD, WARN, BAD = (146, 226, 170), (245, 208, 120), (255, 140, 132)
ROWBG, KEYBG = (38, 44, 45), (146, 226, 203)
CONSOLE = str.maketrans({"●": "*", "○": "o", "✔": "√", "✘": "x", "❯": ">", "‹": "<", "›": ">", "…": ".", "╭": "┌", "╮": "┐", "╰": "└", "╯": "┘", "━": "─", "▸": ">", "·": "·", "↑": "^", "↓": "v", "←": "<", "→": ">", "⏎": " ", "▌": "█"})


def mix(a, b, k):
    return (round(a[0] + (b[0] - a[0]) * k), round(a[1] + (b[1] - a[1]) * k), round(a[2] + (b[2] - a[2]) * k))


def to256(c):
    r, g, b = c
    if max(c) - min(c) < 12:
        v = (r + g + b) // 3
        return 16 if v < 5 else 231 if v > 246 else 232 + min(23, max(0, round((v - 8) / 10)))
    q = [0 if v < 48 else 1 if v < 115 else (v - 35) // 40 for v in c]
    return 16 + 36 * q[0] + 6 * q[1] + q[2]


def to16(c, bg=False):
    hi = max(c) > 170
    if max(c) < 60:
        return 40 if bg else 30
    if max(c) < 130 and not bg:
        return 90
    v = sum(1 << i for i in range(3) if c[i] > max(c) * 0.72)
    return (40 if bg else (90 if hi else 30)) + v


_sgr = {}


def sgr(fg, bg, bold):
    k = (fg, bg, bold)
    if k not in _sgr:
        o = "0" + (";1" if bold else "")
        if LINUX:
            o += ";%d" % to16(fg) + (";%d" % to16(bg, True) if bg else "")
        elif TRUE:
            o += ";38;2;%d;%d;%d" % fg + (";48;2;%d;%d;%d" % bg if bg else "")
        else:
            o += ";38;5;%d" % to256(fg) + (";48;5;%d" % to256(bg) if bg else "")
        _sgr[k] = "\x1b[" + o + "m"
    return _sgr[k]


def cw(ch):
    return 0 if unicodedata.combining(ch) else 2 if unicodedata.east_asian_width(ch) in "WF" else 1


def width(s):
    return sum(cw(c) for c in s)


def fit(s, n):
    if width(s) <= n:
        return s
    o, w = "", 0
    for c in s:
        if w + cw(c) > n - 1:
            break
        o += c
        w += cw(c)
    return o.rstrip() + "…"


def wrap(s, n):
    out, cur = [], ""
    for w in s.split():
        if cur and width(cur) + 1 + width(w) > n:
            out.append(cur)
            cur = w
        else:
            cur = (cur + " " + w).strip()
    return out + [cur] if cur else out


class Screen:
    def __init__(self):
        self.old, self.w, self.h = [], 0, 0
        self.resize()

    def resize(self):
        s = shutil.get_terminal_size((80, 24))
        if (s.columns, s.lines) != (self.w, self.h):
            self.w, self.h = s.columns, s.lines
            self.old = []
            sys.stdout.write("\x1b[2J")
        self.clear()

    def clear(self):
        self.c = [[(" ", INK, None, False)] * self.w for _ in range(self.h)]
        self.dx, self.dy, self.k, self.clip, self.hits = 0, 0, 1.0, None, []

    def put(self, x, y, s, fg=INK, bg=None, bold=False):
        x, y = int(x + self.dx), int(y + self.dy)          # (a little picture can ask for half a line)
        if not 0 <= y < self.h or (self.clip and not self.clip[0] <= y < self.clip[1]):
            return
        if LINUX:
            s = s.translate(CONSOLE)
        if self.k < 1:
            fg = mix((14, 16, 18), fg, self.k)
        row = self.c[y]
        for ch in s:
            n = cw(ch)
            if n == 0:
                continue
            if 0 <= x and x + n <= self.w:
                row[x] = (ch, fg, bg if bg is not None else row[x][2], bold)
                if n == 2:
                    row[x + 1] = ("", fg, bg if bg is not None else row[x + 1][2], bold)
            x += n

    def fill(self, x, y, w, h, bg):
        for j in range(y + self.dy, y + self.dy + h):
            if 0 <= j < self.h and not (self.clip and not self.clip[0] <= j < self.clip[1]):
                for i in range(max(0, x + self.dx), min(self.w, x + self.dx + w)):
                    self.c[j][i] = (" ", INK, bg, False)

    def box(self, x, y, w, h, fg=LINE):
        self.put(x, y, "╭" + "─" * (w - 2) + "╮", fg)
        for j in range(1, h - 1):
            self.put(x, y + j, "│", fg)
            self.put(x + w - 1, y + j, "│", fg)
        self.put(x, y + h - 1, "╰" + "─" * (w - 2) + "╯", fg)

    def hit(self, x, y, w, h, fn):
        self.hits.append((x + self.dx, y + self.dy, w, h, fn))

    def flush(self):
        o, last = ["\x1b[?2026h"], None
        for y, row in enumerate(self.c):
            if self.old and self.old[y] == row:
                continue
            old = self.old[y] if self.old else None
            x = 0
            while x < self.w:
                if old and old[x] == row[x]:
                    x += 1
                    continue
                o.append("\x1b[%d;%dH" % (y + 1, x + 1))
                while x < self.w and not (old and old[x] == row[x]):
                    ch, fg, bg, b = row[x]
                    if ch:
                        k = (fg, bg, b)
                        if k != last:
                            o.append(sgr(fg, bg, b))
                            last = k
                        # the last cell of the screen would scroll it on some terminals
                        if not (y == self.h - 1 and x == self.w - 1):
                            o.append(ch)
                    x += 1
        o.append("\x1b[?2026l")
        self.old = self.c
        if len(o) > 2:
            sys.stdout.write("".join(o))
            sys.stdout.flush()


class Dots:
    """little dots: 2 x 4 in every cell (braille), on the bare console 1 x 2 (half blocks). Units: dots of a 2 x 4 grid"""

    def __init__(self, cols, rows):
        self.cols, self.rows, self.b = cols, rows, {}

    def dot(self, x, y, c, z=0.0):
        x, y = int(x), int(y)
        if not (0 <= x < self.cols * 2 and 0 <= y < self.rows * 4):
            return
        cell = (x >> 1, y >> 2)
        if LINUX:
            bit = 1 if (y & 3) < 2 else 2
        else:
            bit = ((1, 8), (2, 16), (4, 32), (64, 128))[y & 3][x & 1]
        v = self.b.get(cell)
        if v is None:
            self.b[cell] = [bit, c, z]
        else:
            v[0] |= bit
            if z >= v[2]:
                v[1], v[2] = c, z

    def disc(self, x, y, r, c, z=0.0):
        for j in range(int(y - r) - 1, int(y + r) + 2):
            for i in range(int(x - r) - 1, int(x + r) + 2):
                if (i - x) ** 2 + (j - y) ** 2 <= r * r:
                    self.dot(i, j, c, z)

    def draw(self, s, x, y):
        for (i, j), (bit, c, _) in self.b.items():
            s.put(x + i, y + j, ("", "▀", "▄", "█")[bit] if LINUX else chr(0x2800 + bit), c)


def ease(x):
    x = max(0.0, min(1.0, x))
    return 1 - (1 - x) ** 3


def smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def atom(s, x, y, cols, rows, t, reveal=1.0, progress=None, speed=1.0, hot=0.0, small=False):
    """our logo, alive. progress 0..1: that much of the orbits is lit"""
    d = Dots(cols, rows)
    cx, cy = cols - 0.5, rows * 2 - 0.5
    R = min(cols, rows * 2) * 0.96 * (0.35 + 0.65 * ease(reveal * 1.2))
    b = R * 0.36
    spin = 0.0 if small else t * 0.10 * speed
    n = max(60, int(R * 7))
    for k in range(3):
        a = k * math.pi / 3 + spin
        ca, sa = math.cos(a), math.sin(a)
        show = smooth(reveal * 1.6 - k * 0.2)
        for i in range(int(n * show)):
            p = i / n
            w = p * 2 * math.pi - math.pi / 2
            ex, ey = R * math.cos(w), b * math.sin(w)
            front = 0.5 + 0.5 * math.sin(w)
            c = mix(ACC2, ACC, front) if progress is None else (mix(ACC2, ACC, 0.45 + 0.55 * front) if (k + p) / 3 <= progress else mix(LINE, FAINT, 0.35 * front))
            d.dot(cx + ex * ca - ey * sa, cy + ex * sa + ey * ca, c, front)
    # the nucleus: a few grains that turn round each other
    if reveal > 0.05:
        g = R * (0.17 + 0.012 * math.sin(t * 3)) * ease(reveal * 2)
        for i in range(5):
            w = i * 1.2566 + t * 0.8
            d.disc(cx + g * 0.55 * math.cos(w), cy + g * 0.55 * math.sin(w), g * 0.62, mix(NUC, (255, 236, 220), 0.5 + 0.5 * math.sin(w)) if i % 2 == 0 else mix(NUC, (190, 96, 72), 0.25), 3 + math.sin(w))
    for k in range(3):
        a = k * math.pi / 3 + spin
        ca, sa = math.cos(a), math.sin(a)
        far = 1 + 2.2 * (1 - ease(reveal * 1.1))
        for i in range(1 if small else 9):
            w = t * (1.9 + 0.25 * k) * speed + k * 2.1 - i * 0.07 * (1 + hot)
            ex, ey = R * far * math.cos(w), b * far * math.sin(w)
            px, py = cx + ex * ca - ey * sa, cy + ex * sa + ey * ca
            if i == 0:
                d.disc(px, py, max(1.0, R * 0.062), (255, 255, 255), 9)
            else:
                d.dot(px, py, mix((255, 255, 255), ACC, i / 8), 8 - i * 0.1)
    d.draw(s, x, y)


# ---------------------------------------------------------------- this computer
def out(cmd, t=8):
    try:
        return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL, text=True, timeout=t).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def read(p):
    try:
        return open(p, errors="replace").read().strip()
    except OSError:
        return ""


ASK = r'''
. "$1/install/lib/ui.sh" >/dev/null 2>&1; trap - EXIT; . "$1/install/lib/distro.sh"
echo "family $FAMILY"; echo "name $DISTRO_NAME"; echo "atomic $FEDORA_ATOMIC"; echo "flavor $DISTRO_FLAVOR"
for p in "${ARCH_PKGS[@]}"; do echo "arch $p"; done; for p in "${FEDORA_PKGS[@]}"; do echo "fedora $p"; done
for p in "${DEBIAN_PKGS[@]}"; do echo "debian $p"; done; for p in "${VOID_PKGS[@]}"; do echo "void $p"; done; for p in "${SUSE_PKGS[@]}"; do echo "suse $p"; done
case "$FAMILY" in fedora) P=F ;; debian) P=D ;; suse) P=S ;; void) P=V ;; *) P= ;; esac
for w in NIRI MANGO SWAY DRIFT; do n="${P}PKG_$w[@]"; for p in "${!n}"; do echo "wm:${w,,} $p"; done; done
[ "$FAMILY" = void ] && for p in "${VPKG_HYPR[@]}"; do echo "wm:hyprland $p"; done
for e in "${EXTRAS[@]}"; do echo "extra $(extra_field "$e" 0) $(extra_field "$e" 3) $(extra_field "$e" 4)"; done
'''

# Debian, Ubuntu, openSUSE: what this release is too old for ("hyprland 0.53.3")
OLD = r'''
. "$1/install/lib/ui.sh" >/dev/null 2>&1; trap - EXIT; . "$1/install/lib/distro.sh"; ROOT="$1"
NATIVE_SOURCED=1 . "$1/install/native.sh"
native_known bash | grep -q . || exit 0
v="$(native_version hyprland)"; ver_ge "$v" 0.55 || command -v Hyprland >/dev/null 2>&1 || echo "hyprland ${v%%[+-]*}"
command -v mango >/dev/null 2>&1 || native_can_mango || echo "mango "
'''


WMS = [("hyprland", "Hyprland", "A tiling desktop with rich animations. The shell is made on it."),
       ("niri", "niri", "Windows side by side on an endless strip that you scroll."),
       ("mango", "MangoWM", "Small and quick, with a layout of its own for every workspace."),
       ("sway", "sway", "The calm classic: windows share the screen, nothing moves by itself."),
       ("drift", "DriftWM", "One endless canvas: drag it, zoom it, fly between nine places.")]


class Computer:
    def __init__(self):
        self.version = label(read(ROOT + "/VERSION").lstrip("vV")) or "?"
        self.have = label(read(RICE + "/version").lstrip("vV"))
        self.user = os.environ.get("USER") or out(["id", "-un"])
        self.family, self.name, self.atomic, self.pk, self.wm_pk, self.ex = "other", "Linux", False, {"arch": [], "fedora": [], "debian": [], "suse": [], "void": []}, {k: [] for k, _, _ in WMS}, {}
        for ln in out(["bash", "-c", ASK, "_", ROOT], 20).split("\n"):
            a, _, b = ln.partition(" ")
            if a in self.pk:
                self.pk[a].append(b)
            elif a[:3] == "wm:":
                self.wm_pk[a[3:]].append(b)
            elif a == "extra":
                f = b.split()
                self.ex[f[0]] = f[1:]
            elif a == "family":
                self.family = b
            elif a == "name":
                self.name = b
            elif a == "atomic":
                self.atomic = b == "1"
        m = re.search(r"^model name\s*:\s*(.*)$", read("/proc/cpuinfo"), re.M)
        self.cpu = re.sub(r"\((R|TM|tm)\)|CPU|Processor|\s+@.*|with Radeon.*", "", m.group(1) if m else "").strip() or os.uname().machine
        g = [x.split(": ", 1)[-1] for x in out(["lspci"]).split("\n") if re.search(r"VGA|3D|Display", x)]
        g = [(re.search(r"\[([^\]]*(?:GeForce|Radeon|Arc|Graphics|RTX|GTX)[^\]]*)\]", x) or re.search(r"(.*)", x)).group(1).split(" / ")[0] for x in g]
        self.gpu = ", ".join(re.sub(r"\s*\(rev.*|Corporation\s*|Advanced Micro Devices, Inc\. ", "", x) for x in g[:2]) or "?"
        self.installed = set()
        if self.family == "arch":
            self.installed = set(out(["pacman", "-Qq"]).split())
        elif self.family in ("fedora", "suse"):
            self.installed = set(out(["rpm", "-qa", "--qf", "%{name}\n"], 20).split())
        elif self.family == "debian":
            self.installed = {x.split()[0] for x in out(["dpkg-query", "-W", "-f", "${Package} ${db:Status-Status}\n"], 20).split("\n") if x.endswith(" installed")}
        elif self.family == "void":
            self.installed = {x.split()[1].rsplit("-", 1)[0] for x in out(["xbps-query", "-l"], 20).split("\n") if x.startswith("ii ")}
        self.source = {"void": "xbps", "arch": "pacman" + (", AUR" if self.family == "arch" else ""), "fedora": "dnf, COPR", "debian": "apt", "suse": "zypper", "gentoo": "Portage", "nixos": "nix/module.nix"}.get(self.family, "")
        self.can = self.family in ("arch", "fedora", "debian", "suse", "gentoo", "void") and not self.atomic
        self.dm = os.path.basename(os.path.realpath("/etc/systemd/system/display-manager.service")).replace(".service", "") if os.path.exists("/etc/systemd/system/display-manager.service") else next((n for n in ("sddm", "gdm", "lightdm", "greetd", "emptty", "lxdm") if os.path.exists("/var/service/" + n)), "")
        cmds = {"hyprland": ("Hyprland", "hyprland"), "niri": ("niri",), "mango": ("mango",), "sway": ("sway",), "drift": ("driftwm",)}
        self.wm_here = {k: any(shutil.which(c) for c in v) for k, v in cmds.items()}
        for k in ("mango", "sway"):
            if self.wm_here[k]:
                self.installed |= {p.split("|")[0] for p in self.wm_pk[k][:1]}       # (built by the installer, or under another name)
        self.too_old = {}
        if self.family in ("debian", "suse"):
            for ln in out(["bash", "-c", OLD, "_", ROOT], 60).split("\n"):
                a, _, b = ln.partition(" ")
                if a in ("hyprland", "mango"):
                    self.too_old[a] = b
        self.live = "mango" if os.environ.get("MANGO_INSTANCE_SIGNATURE") else "hyprland" if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") else "niri" if os.environ.get("NIRI_SOCKET") else \
            "drift" if "driftwm" in os.environ.get("XDG_CURRENT_DESKTOP", "").lower() else "sway" if os.environ.get("SWAYSOCK") else ""


TERMS = [("kitty", "kitty"), ("foot", "foot"), ("alacritty", "Alacritty"), ("ghostty", "Ghostty"), ("wezterm", "WezTerm")]
BROWSERS = [("", "the one I have"), ("firefox", "Firefox"), ("chromium", "Chromium"), ("vivaldi", "Vivaldi"), ("epiphany", "GNOME Web")]


class Choice:
    def __init__(self, pc):
        self.pc = pc
        wm = read(RICE + "/wm")
        # every window manager you marked, in the order of WMS
        l = [x for x, _, _ in WMS if x in re.split(r"[+,]", wm.replace("both", "hyprland+niri"))]
        self.wms = [x for x in l if x not in pc.too_old] or [pc.live or ("niri" if "hyprland" in pc.too_old else next((k for k, _, _ in WMS if pc.wm_here[k]), "hyprland"))]
        skip = set(read(RICE + "/skip").split())
        self.on = {n: n not in skip for n in pc.ex}
        if not pc.have:
            self.on["nautilus"] = False if "nautilus" in self.on else False
        self.canvas = False
        self.sddm = pc.can and (pc.dm in ("", "sddm")) and pc.family != "nixos"
        self.depth = False
        self.boot = False
        self.upgrade = True
        t = read(RICE + "/terminal")
        have = [x for x, _ in TERMS if shutil.which(x)]
        self.term = t if t in dict(TERMS) else have[0] if have else "kitty"
        self.browser = ""
        self.terms = [x for x in TERMS if pc.family == "arch" or x[0] in ("kitty", "foot", "alacritty") or shutil.which(x[0])] if pc.can and pc.family != "gentoo" else [x for x in TERMS if x[0] == "kitty" or shutil.which(x[0])]
        self.browsers = [x for x in BROWSERS if pc.family == "arch" or x[0] in ("", "firefox", "chromium", "epiphany")] if pc.can and pc.family != "gentoo" else BROWSERS[:1]
        self.mode = "install"

    def skip(self):
        s = [n for n, v in self.on.items() if not v]
        if self.term != "kitty" and "kitty" in self.on and "kitty" not in s:
            s.append("kitty")
        if self.term == "kitty" and "kitty" in s:
            s.remove("kitty")
        return s

    def wm_arg(self):
        return "both" if self.wms == ["hyprland", "niri"] else "+".join(self.wms)

    def wm_names(self, last="and"):
        n = [dict((a, b) for a, b, _ in WMS)[x] for x in self.wms]
        return (", ".join(n[:-1]) + " " + T(last) + " " + n[-1]) if len(n) > 1 else n[0]

    def extra_pkgs(self):
        o = [self.term] if self.term != "kitty" else []
        if self.browser:
            o.append(self.browser)
        if self.sddm and self.pc.family == "arch":
            o += ["sddm", "qt6-svg", "qt6-declarative"]
        elif self.sddm and self.pc.family in ("fedora", "debian", "suse", "void"):
            o += ["sddm"]
        if self.boot:            # (rice-boot PKGS: the same names)
            o += {"arch": ["plymouth"], "void": ["plymouth"], "debian": ["plymouth", "plymouth-label"], "fedora": ["plymouth", "plymouth-plugin-script", "plymouth-plugin-label"],
                  "suse": ["plymouth", "plymouth-dracut", "plymouth-plugin-script", "plymouth-plugin-label"]}.get(self.pc.family, [])
        return o

    def packages(self):
        """[(name, is it here)]"""
        pc, l = self.pc, []
        base = list(pc.pk.get(pc.family, []))
        drop = {x for n in self.skip() for x in pc.ex.get(n, [])}
        for k in self.wms:
            base += pc.wm_pk[k]
        if "hyprland" not in self.wms:
            drop |= {"hyprland", "xdg-desktop-portal-hyprland"}
        for p in base + self.extra_pkgs():
            alt = p.split("|")
            if drop & set(alt) or any(alt[0] == x[0] for x in l):
                continue
            l.append((alt[0], bool(pc.installed & set(alt))))
        return sorted(l, key=lambda x: x[1])


# ---------------------------------------------------------------- sudo
class Password:
    """the password lives only in this program. sudo asks a little helper, the helper asks here (a socket only you can open)"""

    def __init__(self):
        # in your home: /tmp and /run may not run programs, and the helpers are two tiny scripts (no password in them)
        os.makedirs(HOME + "/.cache", exist_ok=True)
        self.pw, self.dir = None, tempfile.mkdtemp(prefix="reimagined-", dir=HOME + "/.cache")
        self.sudo = shutil.which("sudo") or "sudo"
        os.chmod(self.dir, 0o700)
        self.sock = self.dir + "/ask"
        self.helper = self.dir + "/askpass"

    def free(self):
        """no password is needed: sudo does not ask here"""
        return subprocess.run(["sudo", "-n", "true"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True).returncode == 0

    def right(self, pw):
        subprocess.run(["sudo", "-k"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        r = subprocess.run(["sudo", "-S", "-p", "", "-v"], input=pw + "\n", stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, env=dict(os.environ, LC_ALL="C"), start_new_session=True)
        if r.returncode == 0:
            self.pw = pw
            self.serve()
            return "yes"
        return "never" if re.search(r"not in the sudoers|may not run sudo|not allowed", r.stderr) else "no"

    def serve(self):
        with open(self.helper, "w") as f:
            f.write("#!/bin/sh\nexec python3 -c 'import socket,sys\ns=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); print(s.makefile().read(),end=\"\")' '%s'\n" % self.sock)
        os.chmod(self.helper, 0o700)
        # sudo asks a helper only when it is told to (-A): every sudo of the installer, makepkg and paru goes through this one
        with open(self.dir + "/sudo", "w") as f:
            f.write("#!/bin/sh\nexec '%s' -A \"$@\"\n" % self.sudo)
        os.chmod(self.dir + "/sudo", 0o700)
        srv = socket.socket(socket.AF_UNIX)
        srv.bind(self.sock)
        os.chmod(self.sock, 0o600)
        srv.listen(8)

        def loop():
            while True:
                try:
                    c, _ = srv.accept()
                    uid = struct.unpack("3i", c.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[1]
                    if uid in (os.getuid(), 0) and self.pw is not None:
                        c.sendall((self.pw + "\n").encode())
                    c.close()
                except OSError:
                    return
        threading.Thread(target=loop, daemon=True).start()

    def close(self):
        self.pw = None
        shutil.rmtree(self.dir, ignore_errors=True)


# ---------------------------------------------------------------- the work
STEPS = [("Packages", 60), ("Fonts", 8), ("Config files", 6), ("Apps and scripts", 10), ("Finishing", 14), ("Your choices", 2)]


class Work(threading.Thread):
    def __init__(self, ch, pw):
        super().__init__(daemon=True)
        self.ch, self.pw = ch, pw
        self.t0, self.took = time.time(), 0
        self.steps = [{"n": n, "w": w, "st": "", "t0": 0, "t": 0, "f": 0.0} for n, w in STEPS]
        if not self.pkgs():
            self.steps[0]["w"] = 1
        self.now, self.lines, self.bad, self.warn = "", [], [], []
        self.log = tempfile.NamedTemporaryFile(prefix="reimagined-install-", suffix=".log", delete=False).name
        self.rc, self.proc, self.stop, self.done = None, None, False, False

    def pkgs(self):
        return self.ch.pc.can

    def progress(self):
        tot = sum(s["w"] for s in self.steps)
        return min(1.0, sum(s["w"] * (1.0 if s["st"] in ("ok", "skip") else s["f"]) for s in self.steps) / tot)

    def at(self, name):
        i = next((k for k, s in enumerate(self.steps) if s["n"] == name), None)
        if i is None:
            return
        for k, s in enumerate(self.steps):
            if s["st"] == "run":
                s["st"], s["t"], s["f"] = "ok", time.time() - s["t0"], 1.0
            elif k < i and s["st"] == "":
                s["st"] = "skip"
        self.steps[i].update(st="run", t0=time.time())

    def say(self, ln):
        ln = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]|\r", "", ln).rstrip()
        if ln.strip():
            self.lines.append(ln.strip())
            del self.lines[:-200]

    def heard(self, ln):
        ln = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]|\r", "", ln).rstrip()
        m = re.match(r"^\s*\[(\d+)/(\d+)\] (.+)$", ln)
        if m:
            self.at(m.group(3).strip())
            self.ntask = 0
            return
        cur = next((s for s in self.steps if s["st"] == "run"), None)
        m = re.match(r"^\s*(▶|✔|✘|!|•)\s+(.*)$", ln)
        if m:
            k, x = m.groups()
            if k == "▶":
                self.now = x
            elif k in "✔✘" and cur:
                # a step has some twenty tasks: each one goes half of what is left
                n = {"Finishing": 0.10, "Apps and scripts": 0.22, "Config files": 0.2, "Fonts": 0.5}.get(cur["n"], 0.03)
                cur["f"] = min(0.97, cur["f"] + (1 - cur["f"]) * n)
                if k == "✘":
                    self.bad.append(x)
            elif k == "!":
                self.warn.append(x)
            self.say(("" if k == "•" else k + " ") + x)
        elif ln.strip():
            self.say(ln)

    def told(self):
        """what did not work, once each and without the path of the log"""
        o = []
        for x in self.bad + self.warn:
            x = re.sub(r"\s*\((details|see)[: ].*\)$", "", x)
            if x not in o:
                o.append(x)
        return o

    def tail(self):
        """what pacman, dnf and the others print goes to the log: shown as it comes, and counted"""
        f = open(self.log, errors="replace")
        rest = ""
        while not self.done:
            d = f.read()
            if not d:
                time.sleep(0.12)
                continue
            rest += d.replace("\r", "\n")
            *ls, rest = rest.split("\n")
            for ln in ls:
                if ln.startswith("### ") or not ln.strip():
                    continue
                self.say(ln)
                m = re.search(r"\(\s*(\d+)/(\d+)\)\s+(?:installing|upgrading|reinstalling)|\[\s*(\d+)/(\d+)\]|\((\d+) of (\d+)\)", ln)
                s = self.steps[0]
                if m and s["st"] == "run":
                    g = [int(x) for x in m.groups() if x]
                    if g[1] > 0:
                        s["f"] = max(s["f"], min(0.96, 0.25 + 0.7 * g[0] / g[1]))
                elif s["st"] == "run" and re.search(r"downloading|Downloading|Fetching", ln):
                    s["f"] = min(0.25, s["f"] + 0.004)

    def env(self):
        e = dict(os.environ, RICE_TUI="1", RICE_LOG=self.log, NO_COLOR="1", LC_MESSAGES="C")
        if self.pw.pw is not None:
            e["SUDO_ASKPASS"] = self.pw.helper
            e["PATH"] = self.pw.dir + ":" + e.get("PATH", "/usr/bin:/bin")
        add = self.ch.extra_pkgs() if self.ch.mode != "update" else []
        if add and self.pkgs():
            e["RICE_ADD_PKGS"] = " ".join(add)
        return e

    def run_one(self, cmd, both=False):
        self.proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", env=self.env(), start_new_session=True)
        for ln in self.proc.stdout:
            self.heard(ln)
        return self.proc.wait()

    def engine(self):
        c = ["bash", ROOT + "/install.sh"]
        if self.ch.mode == "update":
            # a folder without git (a downloaded archive) is the new version already: nothing to fetch
            return c + ["--update" if GIT else "--pulled"]
        sk = self.ch.skip()
        c += ["--yes", "--wm=" + self.ch.wm_arg(), "--skip=" + ",".join(sk) if sk else "--all-extras"]
        # the language picked on the first page: the installer writes it to the shell's settings (settings-app.json),
        # which the shell and the update keep; an update page has none, so it leaves the language alone
        if lang and lang != "en":
            c.append("--lang=" + lang)
        if self.ch.mode == "reinstall":
            c.append("--reinstall")
        if not self.pkgs():
            c.append("--no-packages")
        if not self.ch.upgrade:
            c.append("--no-upgrade")
        if DRY:
            c.append("--dry-run")
        return c

    def run(self):
        threading.Thread(target=self.tail, daemon=True).start()
        try:
            # V9.8.0: an update does not rewrite the language: the TUI's language comes from the old settings (or the
            # system), and after the update put the system's Polish back while the shell stayed English
            if self.ch.mode != "update":
                self.save_lang()
            self.rc = self.run_one(self.engine())
            if self.rc == 0 and not self.stop and not DRY:
                self.at("Your choices")
                self.after()
        except Exception as e:                                       # noqa: BLE001 (it has to reach the last page)
            self.bad.append(str(e))
            self.rc = 1
        for s in self.steps:
            if s["st"] == "run":
                s["st"], s["t"] = ("ok" if self.rc == 0 else "bad"), time.time() - s["t0"]
            elif s["st"] == "" and self.rc == 0:
                s["st"] = "skip"
        self.took = time.time() - self.t0
        self.done = True

    def save_lang(self):
        if DRY:
            return
        os.makedirs(RICE, exist_ok=True)
        p = RICE + "/settings-app.json"
        try:
            j = json.load(open(p))
        except (OSError, ValueError):
            j = {}
        if j.get("lang") != lang:
            j["lang"] = lang
            with open(p + ".tmp", "w") as f:
                json.dump(j, f)
            os.replace(p + ".tmp", p)

    def after(self):
        c = self.ch
        if c.mode == "update":
            return
        if shutil.which(c.term):
            self.heard("▶ " + T("Setting the terminal"))
            open(RICE + "/terminal", "w").write(c.term + "\n")
        if c.browser and os.path.exists(BIN + "/rice-browser"):
            self.heard("▶ " + T("Setting the browser"))
            for ln in out([BIN + "/rice-browser", "list"]).split("\n"):
                i = ln.lstrip("*").split("\t")[0]
                if c.browser in i.lower():
                    out([BIN + "/rice-browser", "set", i])
                    break
        if c.sddm and c.pc.can and os.path.exists(BIN + "/rice-sddm"):
            self.heard("▶ " + T("The login screen"))
            if self.run_one([BIN + "/rice-sddm", "install"]) != 0:
                self.warn.append(T("The login screen") + ": Settings > Lock & login")
        if c.boot and c.pc.can and os.path.exists(BIN + "/rice-boot"):
            self.heard("▶ " + T("The boot animation"))
            if self.run_one(["python3", BIN + "/rice-boot", "on", "atom"]) != 0:
                self.warn.append(T("The boot animation") + ": Settings > Lock & login")
        if c.depth and os.path.exists(BIN + "/rice-depth"):
            self.heard("▶ " + T("Depth, in the background"))
            os.makedirs(HOME + "/.cache/rice", exist_ok=True)
            subprocess.Popen(["setsid", "-f", BIN + "/rice-depth", "setup"], stdin=subprocess.DEVNULL, stdout=open(HOME + "/.cache/rice/depth-setup.log", "w"), stderr=subprocess.STDOUT)
        elif not c.depth and not c.pc.have:
            open(RICE + "/no-depth", "w").close()
        if c.canvas and "hyprland" in c.wms:
            if c.pc.live == "hyprland":
                self.heard("▶ Infinite Desktop")
                if self.run_one(["python3", BIN + "/rice-canvas", "on"]) != 0:
                    self.warn.append("Infinite Desktop: Settings > Desktop > Infinite Desktop")
            else:
                self.heard("▶ " + T("Infinite Desktop (its page opens after you log in)"))
                open(RICE + "/want-canvas", "w").close()

    def halt(self):
        self.stop = True
        if self.proc and self.proc.poll() is None:
            try:
                os.killpg(self.proc.pid, signal.SIGINT)
            except OSError:
                pass


# ---------------------------------------------------------------- the pages
class App:
    def __init__(self):
        self.s = Screen()
        self.pc, self.ch = None, None
        self.pw = Password()
        self.t0 = time.time()
        self.page, self.prev, self.turn, self.dir = "intro", "", 0.0, 1
        self.cur = {}                       # page -> which line
        self.bar = {}                       # page -> where the highlight is drawn (it glides)
        self.scroll = 0
        self.work = None
        self.modal = ""
        self.typed, self.pwmsg, self.checking = "", "", False
        self.code = 0
        self.run = True
        self.gauge = 0.0
        self.track = 0.0

    ORDER = ["lang", "welcome", "desktop", "extras", "programs", "review", "install", "done"]
    NAMES = {"lang": "Language", "welcome": "Welcome", "desktop": "Desktop", "extras": "Extras", "programs": "Programs", "review": "Review", "install": "Install", "done": "Done"}

    def go(self, p):
        a = self.ORDER.index(self.page) if self.page in self.ORDER else -1
        self.dir = 1 if self.ORDER.index(p) > a else -1
        self.prev, self.page, self.turn, self.scroll = self.page, p, time.time(), 0
        self.bar.pop(p, None)
        if p in ("review", "desktop", "extras"):
            self.cur.pop(p, None)

    # ---- parts
    def buttons(self, x, y, names, at, base, hint=True):
        """names on a line; at: the one that is chosen (or -1)"""
        s = self.s
        for i, (n, fn) in enumerate(names):
            w = width(n) + 6
            on = i == at
            s.fill(x, y, w, 1, KEYBG if on else ROWBG)
            s.put(x + 3, y, n, (16, 28, 25) if on else DIM, KEYBG if on else ROWBG, on)
            s.hit(x, y, w, 1, fn)
            x += w + 2

    def row(self, x, y, w, on, page):
        """the highlight under a line; it slides from the last one"""
        if on:
            b = self.bar.get(page)
            b = y if b is None else b + (y - b) * 0.45
            if abs(b - y) < 0.3:
                b = y
            self.bar[page] = b
            self.s.fill(x, round(b), w, 1, ROWBG)
            self.s.put(x, round(b), "▌", ACC, ROWBG)

    def move(self, page, d, n):
        self.cur[page] = (self.cur.get(page, 0) + d) % max(1, n)

    # ---- frames
    def frame(self):
        s = self.s
        s.resize()
        t = time.time() - self.t0
        if s.w < 72 or s.h < 22:
            s.put(max(0, (s.w - 38) // 2), s.h // 2, T("Make the window a little larger, please."), WARN)
            s.flush()
            return
        if self.page == "intro":
            self.intro(t)
            s.flush()
            return
        self.W = min(92, s.w - 6)
        self.X = (s.w - self.W) // 2
        # a very tall window: everything stays together in the middle
        self.H = min(s.h, 38)
        s.dy = (s.h - self.H) // 2
        self.head(t)
        self.top = 6 if self.H > 26 and not LINUX else 4
        self.bot = self.H - 2
        k = ease((time.time() - self.turn) / 0.30)
        s.dx = round((1 - k) * 14) * self.dir
        s.k = 0.25 + 0.75 * k
        getattr(self, "p_" + self.page)(t)
        s.dx, s.dy, s.k = 0, 0, 1.0
        if self.modal:
            self.m_draw(t)
        s.flush()

    def intro(self, t):
        s = self.s
        rows = min(17, s.h - 7)
        cols = rows * 2 + 6
        y = (s.h - rows - 4) // 2
        atom(s, (s.w - cols) // 2, y, cols, rows, t * 1.2, reveal=min(1.0, t / 1.5), speed=2.4 - 1.4 * smooth(t / 1.8), hot=1 - smooth(t / 1.8))
        # the letters fall into place
        for n, (txt, c, at) in enumerate((("DarkShadowShell", INK, 0.55), ("Reimagined", ACC, 0.95))):
            x = (s.w - len(txt)) // 2
            for i, ch in enumerate(txt):
                p = (t - at - i * 0.035) / 0.4
                if p > 0:
                    s.put(x + i, y + rows + 1 + n, ch if p >= 1 else random.choice("abcdefghikmnorstuvxz"), mix((30, 34, 36), c, ease(p)), None, n == 0 or p >= 1)
        if t > 2.5 and self.pc is not None:
            self.go("lang")

    def head(self, t):
        s, x, w = self.s, self.X, self.W
        a = 0
        if not LINUX and self.H > 26:
            atom(s, x, 0, 13, 5, t, speed=1.0, small=True)
            a = 15
        s.put(x + a, 1, "Reimagined", INK, None, True)
        s.put(x + a, 2, T(self.NAMES[self.page]), ACC)
        # the way: a dot for every page, an electron on it
        i = self.ORDER.index(self.page)
        self.track += (i - self.track) * 0.22
        step, n = 5, len(self.ORDER)
        tx = x + w - (n - 1) * step - 1
        for k in range((n - 1) * step + 1):
            lit = k <= self.track * step
            s.put(tx + k, 2, "━" if lit else "─", ACC2 if lit else LINE)
        for k in range(n):
            s.put(tx + k * step, 2, "●" if k <= self.track + 0.05 else "○", ACC if k <= self.track + 0.05 else FAINT)
        s.put(tx + round(self.track * step), 2, "●", (255, 255, 255), None, True)
        v = "V" + self.pc.version
        s.put(x + w - len(v), 1, v, FAINT)
        if DRY:
            m = T("Dry run: nothing will be changed.")
            s.put(x + w - len(v) - 2 - width(m), 1, m, WARN)
        s.put(x, 5 if a else 3, "─" * w, LINE)

    def foot(self, keys):
        x = self.X
        s = self.s
        for k, n in keys:
            s.put(x, self.H - 1, k, ACC)
            x += width(k) + 1
            s.put(x, self.H - 1, T(n), FAINT)
            x += width(T(n)) + 3

    def title(self, a, b):
        s = self.s
        s.put(self.X, self.top + 1, T(a), INK, None, True)
        y = self.top + 2
        for ln in wrap(T(b), self.W)[:2]:
            s.put(self.X, y, ln, DIM)
            y += 1
        return y + 1

    # ---- 1 language
    def p_lang(self, t):
        s = self.s
        y = self.title("Language", "The language of the shell, and of this installer where it can.")
        cur = self.cur.setdefault("lang", [c for c, _ in LANGS].index(lang))
        cols, cwid = 4, self.W // 4
        for i, (c, n) in enumerate(LANGS):
            cx, cy = self.X + (i % cols) * cwid, y + (i // cols) * 2
            on = i == cur
            s.fill(cx, cy, cwid - 2, 1, KEYBG if on else ROWBG)
            s.put(cx + 2, cy, n, (16, 28, 25) if on else INK, KEYBG if on else ROWBG, on)
            s.hit(cx, cy, cwid - 2, 1, lambda i=i: (self.set_lang(i), self.go("welcome")))
        self.foot([("↑ ↓ ← →", "move"), ("Enter", "choose"), ("q", "quit")])

    def set_lang(self, i):
        global lang
        self.cur["lang"] = i
        lang = LANGS[i][0]

    def k_lang(self, k):
        c = self.cur["lang"]
        d = {"left": -1, "right": 1, "up": -4, "down": 4, "tab": 1}.get(k)
        if d is not None:
            self.set_lang(max(0, min(len(LANGS) - 1, c + d)) if abs(d) == 4 else (c + d) % len(LANGS))
        elif k == "enter":
            self.go("welcome")

    # ---- 2 welcome
    def ways(self):
        if self.pc.have:
            return [(T("Update"), "update", "Gets the newest version. Your settings and choices stay." if GIT else "Puts the version of this folder in. Your settings and choices stay."), (T("Change the setup"), "install", "Go through the pages again and install what you add."),
                    (T("Reinstall"), "reinstall", "Writes every file again, also the ones you changed. Yours are backed up first.")]
        return [(T("Begin"), "install", "A few pages of choices, then it installs by itself."), (T("Quit"), "quit", "Leave without changing anything.")]

    def way(self, m):
        if m == "quit":
            self.run = False
            return
        self.ch.mode = m
        self.go("review" if m == "update" else "desktop")

    def p_welcome(self, t):
        s, x = self.s, self.X
        rows = min(13, self.bot - self.top - 7)
        cols = rows * 2 + 2
        atom(s, x, self.top + 1, cols, rows, t, speed=1.0)
        rx = x + cols + 4
        w = self.W - cols - 4
        y = self.top + 1
        s.put(rx, y, T("Welcome to Reimagined"), INK, None, True)
        y += 1
        for ln in wrap(T("The bar, the widgets, Settings, the lock screen and the rest of your desktop, made as one."), w):
            s.put(rx, y, ln, DIM)
            y += 1
        y += 1
        pc = self.pc
        for a, b in (("Version", pc.version), ("You have", pc.have or T("nothing yet")), ("User", pc.user), ("System", pc.name), ("Processor", pc.cpu), ("Graphics", pc.gpu), ("Programs from", pc.source or "-")):
            if y >= self.bot - 6:
                break
            s.put(rx, y, T(a), FAINT)
            s.put(rx + 14, y, fit(b, w - 14), INK)
            y += 1
        y = max(y + 1, self.top + 2 + rows) if self.H > 26 else y + 1
        l = wrap(T("Nothing on this computer changes until you say so on the last page."), self.W - 2)
        s.put(x, self.bot - 5, "✔ " + l[0], GOOD)
        ws = self.ways()
        c = self.cur.setdefault("welcome", 0)
        self.buttons(x, self.bot - 3, [(n, lambda m=m: self.way(m)) for n, m, _ in ws], c, 0)
        s.put(x, self.bot - 1, fit(T(ws[c][2]), self.W), DIM)
        self.foot([("← →", "move"), ("Enter", "choose"), ("Esc", "back"), ("q", "quit")])

    def k_welcome(self, k):
        n = len(self.ways())
        if k in ("left", "right", "tab", "up", "down"):
            self.move("welcome", -1 if k in ("left", "up") else 1, n)
        elif k == "enter":
            self.way(self.ways()[self.cur["welcome"]][1])
        elif k == "esc":
            self.go("lang")

    # ---- 3 desktop

    def art_wm(self, x, y, k, t, on, H=3):
        """windows that move the way that desktop moves them"""
        s = self.s
        c = ACC if on else FAINT
        W = 16
        p = (t * 0.45) % 3
        s.fill(x, y, W, H, (24, 28, 29))
        if k == "hyprland":
            a = 8 + round(4 * smooth(min(1, p)) - 4 * smooth(min(1, max(0, p - 1.5))))
            boxes = [(0, 0, a, 3), (a + 1, 0, W - a - 1, 1), (a + 1, 2, W - a - 1, 1)]
        elif k == "mango":
            # one big window and a stack, three columns, the big one on the right: a layout for every workspace
            w = [[(0, 0, 9, 3), (10, 0, 6, 1), (10, 2, 6, 1)], [(0, 0, 5, 3), (6, 0, 4, 3), (11, 0, 5, 3)], [(7, 0, 9, 3), (0, 0, 6, 1), (0, 2, 6, 1)]]
            f, n = w[int(p) % 3], w[(int(p) + 1) % 3]
            q = smooth(max(0, min(1, (p % 1) * 2 - 1)))
            boxes = [tuple(round(u + (v - u) * q) for u, v in zip(f[i], n[i])) for i in range(3)]
        elif k == "sway":
            boxes = [(0, 0, 8, 3), (9, 0, 7, 3)] if p < 1.5 else [(0, 0, 8, 3), (9, 0, 7, 1), (9, 2, 7, 1)]
        elif k == "drift":
            o = round(5 * math.sin(t * 0.7))
            boxes = [(2 + o, 0, 5, 1), (9 + o, 1, 6, 2), (-5 + o, 2, 5, 1), (17 + o, 0, 4, 2)]
        else:
            o = round(7 * smooth(p % 1)) + 7 * int(p)
            boxes = [((i * 7 - o) % 28 - 7, 0, 6, 3) for i in range(4)]
        for i, (bx, by, bw, bh) in enumerate(boxes):
            for j in range(bh):
                a, b = max(0, bx), min(W, bx + bw)
                if b > a:
                    if by + j < H:
                        s.fill(x + a, y + by + j, b - a, 1, mix((24, 28, 29), c, 0.85 if i == 0 else 0.38))

    def p_desktop(self, t):
        s, x, c, pc = self.s, self.X, self.ch, self.pc
        y = self.title("Desktop", "Which window manager carries the shell. Mark more than one and you pick on the login screen.")
        cur = self.cur.setdefault("desktop", [w[0] for w in WMS].index(c.wms[0]))
        # five of them: with their boxes where the window is high enough, else close together
        room = self.bot - 1 - y
        tall = 5 if room >= 5 * len(WMS) else 3
        fits = len(WMS) if tall == 5 else max(1, (room + 1) // 3)
        first = max(0, min(cur - fits + 1, len(WMS) - fits))
        if fits < len(WMS):
            s.put(x + self.W - 1, y, "↑" if first else " ", DIM)
            s.put(x + self.W - 1, y + fits * 3 - 2, "↓" if first + fits < len(WMS) else " ", DIM)
        for i, (k, n, d) in list(enumerate(WMS))[first:first + fits]:
            on, old = i == cur, k in pc.too_old
            if tall == 3:
                y -= 1
                if on:
                    s.fill(x, y + 1, self.W - 2, 2, ROWBG)
            else:
                s.box(x, y, self.W, 5, ACC if on else LINE)
            if on:
                s.put(x + 1, y + 2, "▌", ACC)
            self.art_wm(x + 3, y + 1, k, t, on and not old, 3 if tall == 5 else 2)
            s.put(x + 23, y + 1, n, FAINT if old else INK, None, True)
            have = pc.wm_here[k]
            tag = T("not for this release") if old else T("installed") if have else T("will be installed")
            s.put(x + 24 + width(n), y + 1, "· " + tag + (" · " + T("recommended") if k == "hyprland" and not old else ""), GOOD if have else FAINT if old else WARN)
            s.put(x + self.W - 5, y + 1, " " if old else "✔" if k in c.wms else "○", ACC if k in c.wms else FAINT, None, True)
            m = T(d) if not old else T("%s is too old for it.") % pc.name if k == "mango" or not pc.too_old[k] else T("The shell needs Hyprland 0.55, %s has %s.") % (pc.name, pc.too_old[k])
            for j, ln in enumerate(wrap(m, self.W - 30)[:2 if tall == 5 else 1]):
                s.put(x + 23, y + 2 + j, ln, DIM)
            s.hit(x, y + (tall == 3), self.W, tall, lambda i=i: (self.cur.update(desktop=i), self.mark_wm(i)))
            y += 5 if tall == 5 else 4
        self.foot([("↑ ↓", "move"), ("Space", "mark"), ("Enter", "go on"), ("Esc", "back"), ("q", "quit")])

    def mark_wm(self, i):
        """on or off; at least one stays"""
        k, c = WMS[i][0], self.ch
        if k in self.pc.too_old:
            return
        self.marked = True
        l = [x for x in c.wms if x != k] if k in c.wms else c.wms + [k]
        c.wms = [w[0] for w in WMS if w[0] in l] or c.wms

    def k_desktop(self, k):
        if k in ("up", "down", "tab"):
            self.move("desktop", -1 if k == "up" else 1, 3)
        elif k == "space":
            self.mark_wm(self.cur["desktop"])
        elif k in ("enter", "right"):
            w = WMS[self.cur["desktop"]][0]
            # nothing marked by hand: Enter takes the one you stand on
            if not getattr(self, "marked", False) and w not in self.ch.wms and w not in self.pc.too_old:
                self.ch.wms = [w]
            self.go("extras")
        elif k in ("esc", "left"):
            self.go("welcome")

    # ---- 4 extras
    def items(self):
        c, pc, o = self.ch, self.pc, []
        if "hyprland" in c.wms and pc.family != "nixos":
            o.append(("canvas", "Infinite Desktop", "Move and zoom your windows on an endless canvas in Hyprland 0.56 or later."))
        if pc.can:
            o.append(("sddm", "Login screen", "The login screen of the shell for SDDM, with your wallpaper and colors."))
            if pc.family not in ("nixos", "gentoo") and not os.path.exists("/var/lib/darkshadow-boot/state.json"):
                o.append(("boot", "Boot animation", "An atom while the computer starts, or your own picture later (Plymouth). It changes only this system's own start: Windows and other systems stay as they are."))
        o.append(("depth", "Depth on the lock screen", "The clock stands behind the person in your wallpaper. Downloads about 300 MB in the background."))
        for k, n, d in (("mpvpaper", "Live wallpapers", "Videos as your wallpaper (mpvpaper)."), ("cava", "Sound visualizer", "The bars that dance with your music, in the bar and the widgets (cava)."),
                        ("fish", "Fish shell", "A friendly command line with suggestions and colors."), ("fastfetch", "Fastfetch", "A card about your system in the terminal."),
                        ("calendar", "Calendar app", "GNOME Calendar, opened from the clock."), ("pavucontrol", "Volume mixer", "Pavucontrol, every program's own volume.")):
            if k in c.on:
                o.append((k, n, d))
        if pc.family == "arch":
            o.append(("upgrade", "Update the system first", "Arch wants this before new programs. Off: faster, but a download can fail."))
        return o

    def is_on(self, k):
        return getattr(self.ch, k) if k in ("canvas", "sddm", "boot", "depth", "upgrade") else self.ch.on[k]

    def flip(self, k):
        if k in ("canvas", "sddm", "boot", "depth", "upgrade"):
            setattr(self.ch, k, not getattr(self.ch, k))
        else:
            self.ch.on[k] = not self.ch.on[k]

    def art(self, x, y, w, h, k, t, on):
        d = Dots(w, h)
        W, H = w * 2, h * 4
        a, b = (ACC, ACC2) if on else (DIM, FAINT)

        def rect(x0, y0, rw, rh, c, z=1.0, full=False):
            for i in range(int(x0), int(x0 + rw)):
                for j in range(int(y0), int(y0 + rh)):
                    if full or i in (int(x0), int(x0 + rw) - 1) or j in (int(y0), int(y0 + rh) - 1):
                        d.dot(i, j, c, z)
        if k == "canvas":
            z = 0.8 + 0.3 * math.sin(t * 0.8)
            for i, (wx, wy) in enumerate(((0, 0), (-26, -9), (24, 8), (-20, 12), (27, -12))):
                rect(W / 2 + (wx + 6 * math.sin(t * 0.5)) * z - 9 * z, H / 2 + (wy + 3 * math.cos(t * 0.5)) * z - 4 * z, 18 * z, 8 * z, a if i == 0 else b, 5 - i)
        elif k == "sddm":
            rect(W * 0.12, 0, W * 0.76, H, b)
            d.disc(W / 2, H * 0.36, H * 0.14, a, 2)
            for i in range(int((t * 2.5) % 7)):
                d.disc(W / 2 - 12 + i * 4, H * 0.74, 1, a, 2)
        elif k == "boot":
            for n in range(3):
                q = n * math.pi / 3
                for i in range(90):
                    e = i * math.pi / 45
                    x, y = H * 0.85 * math.cos(e), H * 0.3 * math.sin(e)
                    d.dot(int(W / 2 + x * math.cos(q) - y * math.sin(q) * 0.6), int(H / 2 + (x * math.sin(q) + y * math.cos(q)) * 0.55), b, 1)
                e = t * (1.4 + n * 0.3) + n * 2
                x, y = H * 0.85 * math.cos(e), H * 0.3 * math.sin(e)
                d.disc(W / 2 + x * math.cos(q) - y * math.sin(q) * 0.6, H / 2 + (x * math.sin(q) + y * math.cos(q)) * 0.55, 1.4, a, 3)
            d.disc(W / 2, H / 2, H * 0.13, a, 2)
        elif k == "depth":
            m = lambda i: H * 0.95 - H * 0.6 * max(0, 1 - abs(i - W * 0.5) / (W * 0.33)) - 1.5 * math.sin(i * 0.8)
            sx = W * 0.5 + W * 0.2 * math.sin(t * 0.6)
            for i in range(W):
                for j in range(H):
                    if j > m(i):
                        if (i + j) % 2 == 0:
                            d.dot(i, j, b, 3)
                    elif (i - sx) ** 2 + (j - H * 0.36) ** 2 < (H * 0.3) ** 2:
                        d.dot(i, j, a, 1)
        elif k == "mpvpaper":
            rect(W * 0.12, 0, W * 0.76, H, b)
            for i in range(int(H * 0.5)):
                for j in range(int(H * 0.5)):
                    if abs(j - H * 0.25) < (H * 0.5 - i) * 0.5:
                        d.dot(W / 2 - H * 0.18 + i, H * 0.25 + j, a, 2)
            for i in range(int(W * 0.68 * ((t * 0.2) % 1))):
                d.dot(W * 0.16 + i, H * 0.86, a, 2)
        elif k == "cava":
            for i in range(0, W - 2, 4):
                v = abs(math.sin(t * 2.1 + i * 0.35) * 0.6 + math.sin(t * 3.3 + i * 0.13) * 0.4)
                rect(i, H - 1 - v * (H - 2), 3, v * (H - 2) + 1, mix(b, a, v), 1, True)
        elif k in ("pavucontrol",):
            for i in range(3):
                yy = H * (0.2 + 0.3 * i)
                v = 0.5 + 0.35 * math.sin(t * (0.7 + i * 0.3) + i)
                rect(4, yy, W - 8, 1.1, b)
                rect(4, yy, (W - 8) * v, 1.1, a, 2)
                d.disc(4 + (W - 8) * v, yy, 2, a, 3)
        elif k == "calendar":
            for i in range(7):
                for j in range(4):
                    on2 = i + j * 7 == int(t * 1.5) % 28
                    (d.disc if on2 else rect)(*((6 + i * (W - 12) / 6.3, 3 + j * (H - 5) / 3.4, 2, a, 3) if on2 else (5 + i * (W - 12) / 6.3, 2 + j * (H - 5) / 3.4, 2, 2, b)))
        elif k == "upgrade":
            for i in range(120):
                w2 = i / 120 * 5.2 + t * 2
                d.dot(W / 2 + H * 0.42 * math.cos(w2), H / 2 + H * 0.42 * math.sin(w2), mix(b, a, i / 120), 1)
        else:
            for j in range(4):
                n = [0.5, 0.8, 0.35, 0.65][j]
                rect(4, 1 + j * H / 4, 3, 2, a, 1, True)
                rect(10, 1 + j * H / 4, (W - 16) * n * min(1, max(0, (t * 0.7) % 4 - j * 0.5)), 2, b, 1, True)
        d.draw(self.s, x, y)

    def p_extras(self, t):
        s, x = self.s, self.X
        y0 = self.title("Extras", "What else comes along. You can change all of it later.")
        it = self.items()
        n = len(it)
        cur = self.cur.setdefault("extras", 0)
        lw = 38
        for i, (k, nm, _) in enumerate(it):
            y = y0 + i
            self.row(x, y, lw, i == cur, "extras")
            on = self.is_on(k)
            s.put(x + 2, y, "●" if on else "○", ACC if on else FAINT)
            s.put(x + 5, y, fit(T(nm), lw - 6), INK if i == cur else DIM, None, i == cur)
            s.hit(x, y, lw, 1, lambda i=i, k=k: (self.cur.update(extras=i), self.flip(k)))
        by = min(self.bot - 1, y0 + n + 1)
        self.row(x, by, lw, cur >= n, "extras")
        self.buttons(x, by, [(T("Next"), lambda: self.go("programs")), (T("Back"), lambda: self.go("desktop"))], cur - n if cur >= n else -1, n)
        rx, rw = x + lw + 3, self.W - lw - 3
        k, nm, d = it[min(cur, n - 1)]
        ah = min(7, max(4, self.bot - y0 - 9))
        s.box(rx, y0 - 1, rw, ah + 2, ACC2 if self.is_on(k) else LINE)
        self.art(rx + 2, y0, rw - 4, ah, k, t, self.is_on(k))
        yy = y0 + ah + 2
        s.put(rx, yy, T(nm), INK, None, True)
        s.put(rx + rw - width(T("on") if self.is_on(k) else T("off")), yy, T("on") if self.is_on(k) else T("off"), ACC if self.is_on(k) else FAINT)
        ls = wrap(T(d), rw)
        if k == "sddm" and self.pc.dm not in ("", "sddm"):
            ls += wrap(T("Now this computer logs in with %s, SDDM takes its place.") % self.pc.dm, rw)
        for j, ln in enumerate(ls[:max(1, self.bot - yy - 1)]):
            s.put(rx, yy + 1 + j, ln, DIM)
        self.foot([("↑ ↓", "move"), ("Space", "change"), ("Enter", "choose"), ("Esc", "back")])

    def k_extras(self, k):
        it = self.items()
        n, c = len(it), self.cur.get("extras", 0)
        if k in ("up", "down", "tab"):
            self.move("extras", -1 if k == "up" else 1, n + 1)
        elif k in ("left", "right") and c >= n:
            self.cur["extras"] = n + (1 if k == "right" else 0)
        elif k in ("space", "enter", "left", "right") and c < n:
            self.flip(it[c][0])
        elif k in ("enter", "space"):
            self.go("programs" if c == n else "desktop")
        elif k == "n":
            self.go("programs")
        elif k == "esc":
            self.go("desktop")

    # ---- 5 programs
    def picks(self):
        c = self.ch
        fm = [("0", "our own Files"), ("1", "Nautilus too")] if "nautilus" in c.on and self.pc.can else [("0", "our own Files")]
        return [("term", "Terminal", "Super + Return", c.terms, c.term), ("browser", "Browser", "Super + B", c.browsers, c.browser), ("files", "File manager", "Super + E", fm, "1" if c.on.get("nautilus") and len(fm) > 1 else "0")]

    def turn_pick(self, i, d):
        k, _, _, l, v = self.picks()[i]
        ks = [a for a, _ in l]
        n = ks[(ks.index(v) + d) % len(ks)] if v in ks else ks[0]
        if k == "term":
            self.ch.term = n
        elif k == "browser":
            self.ch.browser = n
        else:
            self.ch.on["nautilus"] = n == "1"

    def p_programs(self, t):
        s, x = self.s, self.X
        y = self.title("Programs", "What the keys open, and everything that gets installed.")
        cur = self.cur.setdefault("programs", 0)
        for i, (k, n, key, l, v) in enumerate(self.picks()):
            self.row(x, y, self.W, i == cur, "programs")
            on = i == cur
            s.put(x + 2, y, T(n), INK if on else DIM, None, on)
            s.put(x + 20, y, key, FAINT)
            val = T(dict(l).get(v, v))
            vx = x + 40
            if len(l) > 1:
                s.put(vx - 2, y, "‹", ACC if on else FAINT)
                s.put(vx + width(val) + 1, y, "›", ACC if on else FAINT)
            s.put(vx, y, val, ACC if on else INK, None, on)
            if k != "files" and v:
                here = shutil.which(v) is not None or v in self.pc.installed
                g = T("here") if here else T("new ")
                s.put(x + self.W - 1 - width(g), y, g, FAINT if here else WARN)
            s.hit(x, y, self.W, 1, lambda i=i: (self.cur.update(programs=i), self.turn_pick(i, 1)))
            y += 1
        y += 1
        self.row(x, self.bot - 1, 30, cur >= 3, "programs")
        end = self.bot - 2
        if not self.pc.can or self.pc.family == "gentoo":
            m = T("%s cannot be filled by this installer. It copies the shell and tells you at the end what is still missing.") % self.pc.name if not self.pc.can else "Portage: bash install/gentoo.sh --pretend"
            for ln in wrap(m, self.W):
                s.put(x, y, ln, WARN if not self.pc.can else DIM)
                y += 1
        else:
            pk = self.ch.packages()
            new = sum(1 for p in pk if not p[1])
            s.put(x, y, str(len(pk)), INK, None, True)
            a = x + len(str(len(pk))) + 1
            s.put(a, y, T("in all"), DIM)
            a += width(T("in all")) + 3
            s.put(a, y, str(new), WARN, None, True)
            s.put(a + len(str(new)) + 1, y, T("new"), DIM)
            a += len(str(new)) + width(T("new")) + 4
            s.put(a, y, str(len(pk) - new), GOOD, None, True)
            s.put(a + len(str(len(pk) - new)) + 1, y, T("here already"), DIM)
            y += 2
            cols = 3
            cwid = self.W // cols
            rows = end - y
            tot = (len(pk) + cols - 1) // cols
            self.scroll = max(0, min(self.scroll, tot - rows))
            for i, (n, h) in enumerate(pk):
                r = i // cols - self.scroll
                if 0 <= r < rows:
                    s.put(x + (i % cols) * cwid, y + r, "✔" if h else "+", ACC2 if h else WARN)
                    s.put(x + (i % cols) * cwid + 2, y + r, fit(n, cwid - 4), FAINT if h else INK)
            if tot > rows:
                h = max(1, rows * rows // tot)
                o = round((rows - h) * self.scroll / max(1, tot - rows))
                for r in range(rows):
                    s.put(x + self.W - 1, y + r, "┃" if o <= r < o + h else "│", ACC2 if o <= r < o + h else LINE)
        self.buttons(x, self.bot - 1, [(T("Next"), lambda: self.go("review")), (T("Back"), lambda: self.go("extras"))], cur - 3 if cur >= 3 else -1, 3)
        self.foot([("↑ ↓", "move"), ("← →", "change"), ("PgUp PgDn", "scroll"), ("Enter", "choose"), ("Esc", "back")])

    def k_programs(self, k):
        c = self.cur.get("programs", 0)
        if k in ("up", "down", "tab"):
            self.move("programs", -1 if k == "up" else 1, 4)
        elif k in ("pgdn", "wheeldn"):
            self.scroll += 3
        elif k in ("pgup", "wheelup"):
            self.scroll -= 3
        elif c < 3 and k in ("left", "right", "enter", "space"):
            self.turn_pick(c, -1 if k == "left" else 1)
        elif c >= 3 and k in ("left", "right"):
            self.cur["programs"] = 4 if k == "right" else 3
        elif k in ("enter", "space"):
            self.go("review" if c == 3 else "extras")
        elif k == "n":
            self.go("review")
        elif k == "esc":
            self.go("extras")

    # ---- 6 review
    def p_review(self, t):
        s, x, c, pc = self.s, self.X, self.ch, self.pc
        y = self.title("Review", "This happens when you go on.")
        l = [("Version", ("V%s  →  V%s" % (pc.have, pc.version) if c.mode != "update" or not GIT else "V" + pc.have + "  →  " + T("Update").lower()) if pc.have else "V" + pc.version)]
        if c.mode != "update":
            l.append(("Window manager", c.wm_names()))
            if pc.can and pc.family != "gentoo":
                pk = c.packages()
                new = sum(1 for p in pk if not p[1])
                l.append(("Programs", T("%d new, %d are here already") % (new, len(pk) - new)))
            l.append(("Terminal", dict(TERMS)[c.term]))
            if c.browser:
                l.append(("Browser", dict(BROWSERS)[c.browser]))
            if pc.can:
                l.append(("Login screen", T("on") if c.sddm else T("off")))
                if c.boot:
                    l.append(("Boot animation", T("on")))
            if "hyprland" in c.wms:
                l.append(("Infinite Desktop", T("on") if c.canvas else T("off")))
            off = [T(n) for k, n, _ in self.items() if k in c.on and not c.on[k]]
            l.append(("Left out", ", ".join(off) or T("nothing")))
        l += [("Language", dict(LANGS)[lang]), ("Your old files", T("are kept in ~/.config"))]
        for a, b in l:
            s.put(x, y, T(a), FAINT)
            s.put(x + 20, y, fit(b, self.W - 20), INK)
            y += 1
        s.put(x, self.bot - 4, T("It asks for your password once, then runs by itself.") if self.need_pw() else T("It runs by itself."), DIM)
        cur = self.cur.setdefault("review", 0)
        self.buttons(x, self.bot - 2, [(T("Update") if c.mode == "update" else T("Install"), self.start), (T("Back"), self.back_review)], cur, 0)
        self.foot([("← →", "move"), ("Enter", "choose"), ("Esc", "back"), ("q", "quit")])

    def need_pw(self):
        return self.pc.can and not DRY and os.getuid() != 0

    def back_review(self):
        self.go("welcome" if self.ch.mode == "update" else "programs")

    def k_review(self, k):
        if k in ("left", "right", "tab"):
            self.move("review", 1, 2)
        elif k == "enter":
            self.start() if self.cur["review"] == 0 else self.back_review()
        elif k == "esc":
            self.back_review()

    def start(self):
        if self.need_pw() and self.pw.pw is None and not self.pw.free():
            self.modal, self.typed, self.pwmsg = "pw", "", ""
            return
        self.begin()

    def begin(self):
        self.modal = ""
        self.go("install")
        self.work = Work(self.ch, self.pw)
        self.work.start()

    # ---- 7 install
    def p_install(self, t):
        s, x, w = self.s, self.X, self.work
        self.gauge += (w.progress() - self.gauge) * 0.08
        p = self.gauge
        el = int((w.took if w.done else time.time() - w.t0))
        y = self.top + 1
        s.put(x, y, T("Updating Reimagined") if self.ch.mode == "update" else T("Installing Reimagined"), INK, None, True)
        tm = "%d:%02d" % (el // 60, el % 60)
        s.put(x + self.W - len(tm), y, tm, DIM)
        rows = min(13, max(9, self.bot - self.top - 9))
        cols = rows * 2 + 2
        ay = y + 1
        atom(s, x, ay, cols, rows, t, progress=p, speed=1.5, hot=0.4)
        pc = "%d%%" % round(p * 100)
        s.put(x + (cols - len(pc)) // 2, ay + rows, pc, ACC, None, True)
        rx = x + cols + 3
        rw = self.W - cols - 3
        yy = ay + 1
        for st in w.steps:
            m, c = {"ok": ("✔", ACC), "run": (("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"[int(t * 11) % 10] if not LINUX else "|/-\\"[int(t * 8) % 4]), NUC), "bad": ("✘", BAD), "skip": ("·", FAINT), "": ("○", LINE)}[st["st"]]
            s.put(rx, yy, m, c, None, True)
            s.put(rx + 3, yy, T(st["n"]), INK if st["st"] == "run" else DIM if st["st"] in ("ok", "bad") else FAINT, None, st["st"] == "run")
            if st["st"] in ("ok", "run", "bad"):
                z = int(st["t"] if st["st"] != "run" else time.time() - st["t0"])
                z = "%d:%02d" % (z // 60, z % 60)
                s.put(rx + rw - len(z), yy, z, FAINT)
            yy += 1
        for j, ln in enumerate(wrap(w.now, rw)[:2]):
            s.put(rx, yy + 1 + j, ln, ACC2)
        # what it prints
        by = ay + rows + 2
        s.put(x, by, T("What it is doing"), FAINT)
        n = self.bot - by - 1
        for j, ln in enumerate(w.lines[-n:] if n > 0 else []):
            k = (j + 1) / max(1, min(n, len(w.lines)))
            s.put(x, by + 1 + j, fit(ln, self.W), mix(LINE, DIM, k))
        if w.done and p > 0.995 or w.done and w.rc != 0:
            self.pw.close()
            self.go("done")
        self.foot([("Ctrl+C", "quit")])

    def k_install(self, k):
        if k in ("ctrlc", "q", "esc") and not self.work.done:
            self.modal, self.cur["stop"] = "stop", 0

    # ---- 8 done
    def ends(self):
        if self.work.rc != 0 or DRY or self.pc.live:
            return [(T("Close"), self.leave, "")]
        return [(T("Later"), self.leave, "Closes this. Restart whenever you like."), (T("Restart now"), self.reboot, "Restarts the computer.")]

    def leave(self):
        self.code = 0 if self.work.rc == 0 else 1
        self.run = False

    def reboot(self):
        self.code = 0
        self.run = False
        self.after_exit = ["bash", ROOT + "/bin/rice-sys", "reboot"] if not os.path.isdir("/run/systemd/system") else ["systemctl", "reboot"]

    def p_done(self, t):
        s, x, w = self.s, self.X, self.work
        good = w.rc == 0
        rows = min(11, self.bot - self.top - 6)
        cols = rows * 2 + 2
        since = time.time() - self.turn
        atom(s, x, self.top + 1, cols, rows, t, progress=1.0 if good else self.gauge, speed=1.0 + 3 * (1 - smooth(since / 1.6)) if good else 0.4)
        if good and since < 1.6:                 # a wave leaves it
            d = Dots(cols + 20, rows + 2)
            r = ease(since / 1.6) * rows * 3.2
            for i in range(160):
                a = i / 160 * 6.2832
                d.dot(cols - 0.5 + r * math.cos(a), rows * 2 + r * math.sin(a), mix(ACC, (20, 24, 26), since / 1.6))
            d.draw(s, x, self.top + 1)
        rx, rw = x + cols + 4, self.W - cols - 4
        y = self.top + 2
        head = "The dry run is over" if good and DRY else ("Reimagined is up to date" if self.ch.mode == "update" else "Reimagined is installed") if good else "You stopped it" if w.stop else "Something went wrong"
        s.put(rx, y, T(head), INK if good else BAD, None, True)
        s.put(rx, y + 1, "V%s · %d:%02d" % (label(read(ROOT + "/VERSION").lstrip("vV")), w.took // 60, w.took % 60), FAINT)
        y += 3
        if good:
            wm = self.ch.wm_names("or")
            m = T("Nothing was changed. Run ./install.sh to install it.") if DRY else T("It is running already. Super + U opens Settings, Super + / shows the keys.") if self.pc.live else T("It is there after the next login.") if self.ch.mode == "update" else T("Log out and pick %s on the login screen. The rest starts by itself, with a short tour.") % wm
            for ln in wrap(m, rw):
                s.put(rx, y, ln, DIM)
                y += 1
            y += 1
            for ln in w.told()[:max(0, self.bot - y - 5)]:
                s.put(rx, y, "! " + fit(ln, rw - 2), WARN)
                y += 1
        else:
            s.put(rx, y, T("This is what it said:"), DIM)
            y += 1
            for ln in (w.bad[-2:] + w.lines[-6:])[:max(1, self.bot - y - 5)]:
                s.put(rx, y, fit(ln, rw), FAINT)
                y += 1
            s.put(rx, y + 1, fit(T("Try the plain installer: ./install.sh --classic"), rw), WARN)
        e = self.ends()
        c = self.cur.setdefault("done", 0) % len(e)
        self.buttons(x, self.bot - 3, [(n, f) for n, f, _ in e], c, 0)
        s.put(x, self.bot - 1, fit(T(e[c][2]) if e[c][2] else T("Everything it printed: %s") % w.log, self.W), DIM)
        self.foot([("← →", "move"), ("Enter", "choose")])

    def k_done(self, k):
        e = self.ends()
        if k in ("left", "right", "tab"):
            self.move("done", 1, len(e))
        elif k == "enter":
            e[self.cur.get("done", 0) % len(e)][1]()
        elif k in ("q", "esc"):
            self.leave()

    # ---- the small windows
    def m_draw(self, t):
        s = self.s
        for row in s.c:                          # what is behind goes dark
            for i, (ch, fg, bg, b) in enumerate(row):
                row[i] = (ch, mix((14, 16, 18), fg, 0.3), mix((14, 16, 18), bg, 0.3) if bg else None, b)
        s.hits = []
        w = min(62, s.w - 8)
        h = 10
        x, y = (s.w - w) // 2, (s.h - h) // 2
        s.fill(x, y, w, h, (24, 28, 29))
        s.box(x, y, w, h, ACC2)
        if self.modal == "pw":
            s.put(x + 3, y + 1, T("Your password"), INK, None, True)
            for j, ln in enumerate(wrap(T("It is needed once, to install programs. It goes to sudo on this computer and nowhere else."), w - 6)[:3]):
                s.put(x + 3, y + 2 + j, ln, DIM)
            s.fill(x + 3, y + 6, w - 6, 1, ROWBG)
            shown = "●" * min(len(self.typed), w - 10)
            s.put(x + 4, y + 6, shown, ACC, ROWBG)
            if (t * 1.6) % 1 < 0.6 and not self.checking:
                s.put(x + 4 + len(shown), y + 6, "▌", ACC, ROWBG)
            m = T("Checking…") if self.checking else self.pwmsg
            s.put(x + 3, y + 8, m, DIM if self.checking else BAD)
            hint = "Enter · Esc"
            s.put(x + w - 3 - len(hint), y + 8, hint, FAINT)
        else:
            s.put(x + 3, y + 1, T("Stop the installation?"), INK, None, True)
            s.put(x + 3, y + 3, T("What is installed so far stays."), DIM)
            self.buttons(x + 3, y + 6, [(T("Keep going"), lambda: setattr(self, "modal", "")), (T("Stop"), self.halt)], self.cur.get("stop", 0), 0)

    def halt(self):
        self.modal = ""
        self.work.halt()

    def m_key(self, k, raw):
        if self.modal == "stop":
            if k in ("left", "right", "tab"):
                self.move("stop", 1, 2)
            elif k == "enter":
                self.halt() if self.cur.get("stop", 0) else setattr(self, "modal", "")
            elif k == "esc":
                self.modal = ""
            return
        if self.checking:
            return
        if k == "enter" and self.typed:
            self.checking = True

            def test(p):
                r = self.pw.right(p)
                self.checking = False
                self.typed = ""
                if r == "yes":
                    self.modal = "go"
                else:
                    self.pwmsg = T("You may not use sudo here. Ask who set up this computer.") if r == "never" else T("That is not it. Try again.")
            threading.Thread(target=test, args=(self.typed,), daemon=True).start()
        elif k == "esc":
            self.modal, self.typed = "", ""
        elif k == "back":
            self.typed = self.typed[:-1]
        elif k == "ctrlu":
            self.typed = ""
        elif raw and raw.isprintable():
            self.typed += raw

    # ---- keys
    KEYS = {"\x1b[A": "up", "\x1b[B": "down", "\x1b[C": "right", "\x1b[D": "left", "\x1bOA": "up", "\x1bOB": "down", "\x1bOC": "right", "\x1bOD": "left", "\x1b[5~": "pgup", "\x1b[6~": "pgdn",
            "\r": "enter", "\n": "enter", " ": "space", "\t": "tab", "\x1b[Z": "up", "\x1b": "esc", "\x7f": "back", "\x08": "back", "\x03": "ctrlc", "\x15": "ctrlu"}

    def keys(self, data):
        for m in re.finditer(r"\x1b\[<(\d+);(\d+);(\d+)([Mm])|\x1b\[[0-9;]*[A-Za-z~]|\x1bO[A-D]|\x1b|.", data, re.S):
            r = m.group(0)
            if m.group(1):
                self.mouse(int(m.group(1)), int(m.group(2)) - 1, int(m.group(3)) - 1, m.group(4) == "M")
                continue
            k = self.KEYS.get(r, r if len(r) == 1 else "")
            if self.modal == "pw" and k == "space":
                self.m_key("", " ")
                continue
            if k == "ctrlc":
                if self.page == "install" and not self.work.done:
                    self.k_install("ctrlc")
                elif not self.modal or self.modal == "pw":
                    self.run, self.code = False, 130
                continue
            if self.modal:
                self.m_key(k, r if len(r) == 1 else "")
            elif self.page == "intro":
                if self.pc is not None:
                    self.go("lang")
            elif k in ("q", "Q") and self.page not in ("install", "done"):
                self.run = False
            else:
                k = {"h": "left", "j": "down", "k": "up", "l": "right"}.get(k, k)
                try:
                    getattr(self, "k_" + self.page)(k)
                except KeyError:                 # a key that came before the page was drawn for the first time
                    getattr(self, "p_" + self.page)(time.time() - self.t0)
                    getattr(self, "k_" + self.page)(k)

    def mouse(self, b, x, y, down):
        if b in (64, 65):
            if self.page == "programs" and not self.modal:
                self.k_programs("wheelup" if b == 64 else "wheeldn")
            return
        if b != 0 or not down:
            return
        for hx, hy, hw, hh, fn in reversed(self.s.hits):
            if hx <= x < hx + hw and hy <= y < hy + hh:
                fn()
                return

    def loop(self):
        fd = sys.stdin.fileno()

        def look():
            pc = Computer()
            self.ch = Choice(pc)
            self.pc = pc
        threading.Thread(target=look, daemon=True).start()
        fps = 12 if LINUX else 24
        while self.run:
            t = time.time()
            if self.modal == "go":
                self.begin()
            self.hits = self.s.hits
            self.frame()
            left = max(0.0, 1 / fps - (time.time() - t))
            if select.select([fd], [], [], left)[0]:
                d = os.read(fd, 4096)
                if not d:
                    break
                # a letter of more than one byte, or an arrow, may come in two parts
                if d[-1:] == b"\x1b" or d[-1] >= 0x80:
                    if select.select([fd], [], [], 0.03)[0]:
                        d += os.read(fd, 4096)
                self.keys(d.decode("utf-8", "replace"))


def first_lang():
    global lang
    try:
        l = json.load(open(RICE + "/settings-app.json")).get("lang", "")
    except (OSError, ValueError):
        l = ""
    e = (os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or "").split(".")[0].replace("_", "-")
    for want in (l, e, e.split("-")[0]):
        for c, _ in LANGS:
            if want and (c == want or c.split("-")[0] == want):
                lang = c
                return


def main():
    if not (sys.stdin.isatty() and sys.stdout.isatty()):
        return 97
    s = shutil.get_terminal_size((80, 24))
    if s.columns < 72 or s.lines < 22:
        return 97
    enc = (sys.stdout.encoding or "").lower().replace("-", "")
    if enc != "utf8":
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except AttributeError:
            return 97
    first_lang()
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    a = None
    try:
        tty.setraw(fd)
        sys.stdout.write("\x1b[?1049h\x1b[?25l\x1b[?1000h\x1b[?1006h\x1b[2J")
        a = App()
        a.after_exit = None
        a.loop()
    finally:
        if a:
            a.pw.close()
            if a.work and not a.work.done:
                a.work.halt()
        sys.stdout.write("\x1b[0m\x1b[?1006l\x1b[?1000l\x1b[?25h\x1b[?1049l")
        sys.stdout.flush()
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
    if a.work:
        good = a.work.rc == 0
        print("\n  DarkShadowShell Reimagined: " + T("The dry run is over" if good and DRY else ("Reimagined is up to date" if a.ch.mode == "update" else "Reimagined is installed") if good else "Something went wrong"))
        print("  " + T("Everything it printed: %s") % a.work.log + "\n")
    if a.after_exit:
        subprocess.run(a.after_exit)
    return a.code


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    sys.exit(main())
