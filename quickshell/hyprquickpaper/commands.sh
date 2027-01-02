#!/usr/bin/env bash
# Sets a wallpaper and makes the colors of the shell from it (DarkShadow's Shell).
# Replace "random" with: fade, wipe, grow, outer, wave, center, any, random
# A video is a live wallpaper: rice-walls plays it (mpvpaper) and gives this script one frame of it.
# What went wrong (no ImageMagick, matugen errors ...) is written to ~/.cache/rice/colors.log.

img="$1"
[[ -f "$img" ]] || { echo "commands.sh: not a file: $img" >&2; exit 1; }
shopt -s nocasematch
case "$img" in
  *.mp4|*.webm|*.mkv|*.mov|*.avi|*.m4v)
    if [ -x "$HOME/.local/bin/rice-walls" ] && "$HOME/.local/bin/rice-walls" is-live "$img"; then
      exec "$HOME/.local/bin/rice-walls" set "$img"
    fi ;;
esac
shopt -u nocasematch

mkdir -p "$HOME/.cache/rice" "$HOME/.config/rice"
log="$HOME/.cache/rice/colors.log"
: >"$log"
say() { echo "$(date '+%H:%M:%S') $*" >>"$log"; }

# A still picture replaces the main video, except when the image is its color sample.
# The shared wallpaper helper only stops players that the shell owns.
if [ -z "$RICE_LIVE" ] && [ -f "$HOME/.cache/rice/live-wallpaper" ]; then
  rm -f "$HOME/.cache/rice/live-wallpaper"
  if [ -x "$HOME/.local/bin/rice-walls" ]; then
    "$HOME/.local/bin/rice-walls" reconcile 2>>"$log"
  fi
fi

if [ -z "$RICE_COLORS_ONLY" ]; then
  # the animation you chose (Settings > Wallpaper > Animation): a ripple from your pointer, a wave ...
  targs=(-t random --transition-duration 1)
  # V4.92: the picture changes while the colors are made (they waited for it before)
  if [ -x "$HOME/.local/bin/rice-walls" ]; then
    { RICE_LIVE="$RICE_LIVE" "$HOME/.local/bin/rice-walls" show "$img" 2>>"$log" || say "awww could not set it (is awww-daemon running?)"; } &
  elif command -v awww >/dev/null 2>&1; then
    { awww img "$img" "${targs[@]}" 2>>"$log" || awww img "$img" 2>>"$log" || say "awww could not set it (is awww-daemon running?)"; } &
  elif command -v swww >/dev/null 2>&1; then
    { swww img "$img" "${targs[@]}" 2>>"$log" || swww img "$img" 2>>"$log"; } &
  else
    say "no awww: the wallpaper itself was not changed"
  fi
fi

src="$HOME/.cache/quickshell/thumbs/$(basename "$img")"
[[ -f "$src" ]] || src="$img"

# ImageMagick 7 is "magick", 6 is "convert"
im=""
if command -v magick >/dev/null 2>&1; then im=magick
elif command -v convert >/dev/null 2>&1; then im=convert
fi
sat=50; lum=50
if [ -n "$im" ]; then
  # how colorful it is: the chroma (HCL), not the HSL saturation. HSL calls a near-black pixel with a hint of blue
  # "saturated", so a black or white wallpaper with a few stars came out pink or blue before
  # V4.92: both in one go (the picture is read and made small once)
  read -r s l < <("$im" -define jpeg:size=200x200 "${src}[0]" -resize 64x64! \( +clone -colorspace HCL -channel G -separate +channel -format "%[fx:mean*100] " -write info: +delete \) \
    -colorspace Gray -format "%[fx:mean*100]\n" info: 2>>"$log")
  [[ "$s" =~ ^[0-9.]+$ ]] && sat="$s"
  [[ "$l" =~ ^[0-9.]+$ ]] && lum="$l"
else
  say "ImageMagick is missing: grey wallpapers are not detected (install imagemagick)"
fi

mode="$(cat "$HOME/.config/rice/color-mode" 2>/dev/null)"
scheme=""
navy=""
case "$mode" in
  grey) sat=0; lum=50 ;;
  navy) navy=1 ;;
  ""|auto) ;;
  *) scheme="$("$HOME/.local/bin/rice-colors" scheme "$mode" 2>/dev/null)" ;;
esac

if [ -n "$scheme" ]; then
  # named color scheme from Settings > Home > Colors: "<matugen type> <seed> <workspace marker>"
  read -r stype seed ws <<<"$scheme"
  cmd=(matugen color hex "$seed" --type "$stype")
elif [ -n "$navy" ]; then
  ws='#8a8a8a'
  cmd=(matugen color hex "#1a2a5e")
elif awk "BEGIN{exit !($sat < 7)}"; then
  # black, white or grey: everything in grey too (no made-up color), the same for dark and light pictures
  ws='#8a8a8a'
  cmd=(matugen color hex "#808080" --type scheme-monochrome)
  say "a grey wallpaper (chroma $sat): monochrome colors"
else
  ws='@on_accent'
  cmd=(matugen image "$src" --source-color-index 0)
fi

# V9.2.2: the light desktop (rice-tone). V10: it may go by the wallpaper: a bright one makes everything light
[ -x "$HOME/.local/bin/rice-tone" ] && "$HOME/.local/bin/rice-tone" look "$src" 2>>"$log"
grep -q '"light": *true' "$HOME/.config/rice/tone.json" 2>/dev/null && cmd+=(-m light)

mat="$(command -v matugen 2>/dev/null)"
[ -z "$mat" ] && [ -x "$HOME/.local/bin/matugen" ] && mat="$HOME/.local/bin/matugen"
if [ -z "$mat" ]; then
  say "matugen is not installed: the colors cannot follow the wallpaper"
  if [ ! -f "$HOME/.cache/rice/colors-told" ]; then
    notify-send -a Wallpaper "Colors need matugen" \
      "Install the matugen package (NixOS: pkgs.matugen), then pick the wallpaper again." 2>/dev/null
    : >"$HOME/.cache/rice/colors-told"
  fi
else
  rm -f "$HOME/.cache/rice/colors-told"
  cmd[0]="$mat"
  # never waits for an answer. Older matugen has no --source-color-index: left out then
  if ! "${cmd[@]}" -q </dev/null 2>>"$log"; then
    say "matugen failed: ${cmd[*]} -q (trying again without the newer options)"
    plain=(); skip=""
    for a in "${cmd[@]}"; do
      if [ -n "$skip" ]; then skip=""; continue; fi
      if [ "$a" = "--source-color-index" ]; then skip=1; continue; fi
      plain+=("$a")
    done
    if ! "${plain[@]}" </dev/null >>"$log" 2>&1; then
      # an older matugen without this scheme type: its default type then
      basic=(); skip=""
      for a in "${plain[@]}"; do
        if [ -n "$skip" ]; then skip=""; continue; fi
        if [ "$a" = "--type" ]; then skip=1; continue; fi
        basic+=("$a")
      done
      "${basic[@]}" </dev/null >>"$log" 2>&1 || say "matugen failed again: see the lines above"
    fi
  fi
fi

mkdir -p "$HOME/.cache"
echo "$img" > "$HOME/.cache/hyprquickpaper-current"

# recolor notifications and the lock screen (Shadow's Shell)
"$HOME/.local/bin/rice-colors" refresh >/dev/null 2>&1 &
# the icons of our apps (Files, Photos, Music, Videos) take the new colors too
[ -x "$HOME/.local/bin/rice-app" ] && "$HOME/.local/bin/rice-app" icons >/dev/null 2>&1 &
# the login screen (SDDM) takes the new wallpaper and colors, when it is the shell's (V5.01: only rice-walls did it,
# so a wallpaper picked in the picker, in Files or in Photos never got there and the login screen kept the old one)
if [ -x "$HOME/.local/bin/rice-sddm" ] && { [ -w /usr/share/sddm/themes/darkshadow-shell/user ] || [ -w /var/lib/darkshadow-shell-sddm ]; }; then
  "$HOME/.local/bin/rice-sddm" sync >/dev/null 2>&1 &
fi
