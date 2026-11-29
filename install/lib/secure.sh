# shellcheck shell=bash
# Downloads are data, not instructions: everything the installer fetches is checked against
# install/checksums.txt before it is unpacked, and nothing is unpacked outside its own folder.
# The hashes there are pinned to a release tag, so a new upload to the same URL is not used silently.

CHECKSUMS="${CHECKSUMS:-${ROOT:-.}/install/checksums.txt}"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

expected_sha() { # expected_sha NAME: the hash pinned in install/checksums.txt (nothing when not pinned)
  [ -f "$CHECKSUMS" ] || return 0
  awk -v n="$1" '$2 == n { print $1; exit }' "$CHECKSUMS"
}

fetch_verified() { # fetch_verified URL DEST NAME: download once, and only keep it when the SHA-256 matches
  local url="$1" dst="$2" name="$3" want got
  want="$(expected_sha "$name")"
  if [ -z "$want" ]; then
    warn "no SHA-256 for $name in install/checksums.txt: not downloading it"
    return 1
  fi
  if ! curl -fsSL --max-time 300 -o "$dst" "$url"; then
    warn "could not download $name"
    return 1
  fi
  got="$(sha256_of "$dst")"
  if [ "$got" != "$want" ]; then
    rm -f "$dst"
    fail "$name does not match its SHA-256 (got $got, expected $want): the download was not used"
    return 1
  fi
  return 0
}

extract_verified() { # extract_verified ARCHIVE DEST: unpack only into DEST, and only paths that stay inside it
  local arc="$1" dst="$2" list
  list="$(tar -tf "$arc" 2>/dev/null)" || { warn "not a readable archive: $arc"; return 1; }
  # absolute paths, ../ and links pointing out of DEST write over files the archive has no business touching.
  # Names come from tar -t; link targets only show in the long listing (tar -tv)
  if printf '%s\n' "$list" | grep -qE '(^/|(^|/)\.\.(/|$))' ||
     tar -tvf "$arc" 2>/dev/null | grep -qE '( -> | link to )(/|(.*/)?\.\.(/|$))'; then
    fail "refusing $arc: it would write outside $dst"
    return 1
  fi
  mkdir -p "$dst" || return 1
  tar -xf "$arc" -C "$dst" 2>/dev/null
}
# an update is code from the network: it may only come from this project (any fork of it), never from an address
# that was edited into the repo
update_remote_ok() {
  local u; u="$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)"
  [[ "$u" =~ ^(https://|git@|ssh://(git@)?)(www\.)?github\.com[:/][^/]+/DarkShadowShell(\.git)?/?$ ]]
}

# update_precheck: before the pull moves anything, fetch and ask about a changed installer (an answer after the pull
# came too late: the new files were already there, and the next run started them without asking)
update_precheck() {
  local up t
  GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git -c credential.helper= -C "$ROOT" fetch origin >>"${LOG:-/dev/null}" 2>&1 || return 0
  up="$(git -C "$ROOT" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || echo origin/main)"
  t="$(git -C "$ROOT" rev-parse "$up" 2>/dev/null || true)"
  update_guard "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)" "$t" || return 1
  # shellcheck disable=SC2034  # read by install.sh, which sources this file
  GUARD_CHECKED="$t"
}

# update_guard OLD NEW: an update can bring a new install.sh, or scripts it runs, and that code runs with your
# files and asks for sudo. A changed installer is never started on its own: a terminal gets the summary and a
# question, an update from Settings (no terminal) is refused and the user runs rice-update instead.
update_guard() {
  local old="$1" new="$2" a=""
  [ -n "$old" ] && [ -n "$new" ] && [ "$old" != "$new" ] || return 0
  # install/patches and bin are run by the installer it just pulled, so they are code too
  git -C "$ROOT" diff --quiet "$old" "$new" -- install.sh install/lib install/patches bin 2>/dev/null && return 0
  if [ "${RICE_TRUST_UPDATE:-0}" = 1 ]; then
    warn "new installer started because RICE_TRUST_UPDATE=1"
    return 0
  fi
  # V7.35: say which kind of code changed, and list EVERY changed file grouped by its folder (bin/, quickshell/...).
  # Only install.sh and the files under install/ run with your files and ask for sudo; everything else (bin scripts,
  # config, quickshell ...) runs as you, so an update without install/ says "no sudo" instead of warning about the
  # password. The question stays for both: a changed script must be seen before it runs.
  if git -C "$ROOT" diff --quiet "$old" "$new" -- install.sh install/lib install/patches 2>/dev/null; then
    warn "This update changes the shell's own files (no sudo needed):"
  else
    warn "This update changes install.sh or the files it runs, with your files and maybe sudo:"
  fi
  # git prints paths sorted, so a folder's files stay together; print one header per folder
  git -C "$ROOT" diff --name-status "$old" "$new" 2>/dev/null | awk -F'\t' '
    { p = $2; d = p; sub(/\/[^\/]*$/, "", d); if (d == p) d = "."
      if (d != last) { print "      " (d == "." ? "(top level)" : d "/"); last = d }
      printf "        %s  %s\n", $1, p }'
  local total; total="$(git -C "$ROOT" diff --name-only "$old" "$new" 2>/dev/null | wc -l | tr -d ' ')"
  [ "${total:-0}" -gt 0 ] && printf '      %s file(s) change; your settings and dotfiles are kept.\n' "$total"
  if [ ! -t 0 ] || [ -n "${RICE_GUI:-}" ]; then
    # from Settings > Update Center: a terminal opens with rice-update, which shows this and asks (nothing moves here)
    local mark="$HOME/.cache/rice/update-terminal" now last=0
    now="$(date +%s)"; last="$(cat "$mark" 2>/dev/null || echo 0)"
    case "$last" in '' | *[!0-9]*) last=0 ;; esac
    if [ -n "${RICE_GUI:-}" ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ -x "$HOME/.local/bin/rice-term" ] && [ $((now - last)) -ge 60 ]; then
      mkdir -p "${mark%/*}"; echo "$now" >"$mark"
      # one terminal, at most once a minute, and without RICE_GUI: the installer it runs asks there instead of
      # opening yet another terminal (an endless chain of them was possible before)
      # shellcheck disable=SC2016  # the single quotes are meant: the terminal's own shell expands $HOME
      setsid -f env -u RICE_GUI -u NO_COLOR -u GIT_TERMINAL_PROMPT -u GCM_INTERACTIVE "$HOME/.local/bin/rice-term" -e bash -c '"$HOME/.local/bin/rice-update"; echo; read -n1 -rsp "Press a key to close"' >/dev/null 2>&1
      fail "This update changes the installer: a terminal opened to show what changes and ask you. Nothing was changed yet."
    else
      fail "Not starting it on its own. Run  rice-update  in a terminal to see what changed and apply it."
    fi
    return 1
  fi
  printf '  Apply this update? [y/N] '
  read -r a || a=""
  case "$a" in
    y | Y | yes | YES) return 0 ;;
    *) fail "Nothing was changed."; return 1 ;;
  esac
}

