#!/bin/bash
# Drives the real ChatBar app on macOS. Usage is documented in SKILL.md next to this file.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && while [ ! -f Package.swift ] && [ "$PWD" != / ]; do cd ..; done; pwd)"
[ -f "$ROOT/Package.swift" ] || { echo "FAIL: no Package.swift above $0" >&2; exit 1; }
APP="$ROOT/build/ChatBar.app"
BIN="$APP/Contents/MacOS/ChatBar"
STATE="$ROOT/.verify-state"
EVIDENCE="$ROOT/.verify-evidence"
HISTORY="$HOME/Library/Application Support/ChatBar/history.json"
mkdir -p "$STATE" "$EVIDENCE"

die() { echo "FAIL: $*" >&2; exit 1; }
ours() { [ -f "$STATE/pid" ] && kill -0 "$(cat "$STATE/pid")" 2>/dev/null; }
se() { osascript -e "tell application \"System Events\" to $1"; }

count() {
  [ -f "$HISTORY" ] || { echo 0; return; }
  osascript -l JavaScript -e "ObjC.import('Foundation');
    JSON.parse(\$.NSString.stringWithContentsOfFileEncodingError('$HISTORY', 4, null).js).length"
}

last() {
  osascript -l JavaScript -e "ObjC.import('Foundation');
    const m = JSON.parse(\$.NSString.stringWithContentsOfFileEncodingError('$HISTORY', 4, null).js);
    const x = m[m.length - 1]; x ? x.role + ': ' + x.text : ''"
}

shot() {
  local file
  file="$EVIDENCE/$(date +%Y%m%d-%H%M%S)-$1.png"
  screencapture -x "$file"
  echo "evidence: $file"
}

case "${1:-}" in
  launch)
    if pgrep -x ChatBar >/dev/null && ! ours; then
      die "another ChatBar (pid $(pgrep -x ChatBar | tr '\n' ' ')) is running. It owns Option+Space and history.json. Ask the user to quit it."
    fi
    ours && die "already launched (pid $(cat "$STATE/pid")). Run cleanup first."
    "$ROOT/bundle.sh" >"$STATE/build.log" 2>&1 || { tail -30 "$STATE/build.log"; die "build failed"; }
    rm -f "$STATE/history.backup.json" "$STATE/no-history"
    if [ -f "$HISTORY" ]; then cp "$HISTORY" "$STATE/history.backup.json"; else touch "$STATE/no-history"; fi
    "$BIN" >"$STATE/app.log" 2>&1 &
    echo $! >"$STATE/pid"
    for _ in $(seq 20); do
      se 'exists menu bar item 1 of menu bar 2 of process "ChatBar"' 2>/dev/null | grep -q true && { echo "ready: pid $(cat "$STATE/pid")"; exit 0; }
      sleep 0.5
    done
    die "status item never appeared. See $STATE/app.log"
    ;;

  doctor)
    ours && echo "ok: our ChatBar pid $(cat "$STATE/pid") ($(ps -p "$(cat "$STATE/pid")" -o command=))" || echo "FAIL: our instance is not running"
    echo "info: ChatBar processes: $(pgrep -x ChatBar | tr '\n' ' ')"
    if [ -f "$BIN" ] && [ -z "$(find "$ROOT/Sources" "$ROOT/Package.swift" -newer "$BIN")" ]; then echo "ok: build is newer than Sources/"; else echo "WARN: Sources/ changed since the last build. Relaunch."; fi
    security find-generic-password -s chat-bar -a venice >/dev/null 2>&1 && echo "ok: API key in Keychain" || echo "WARN: no API key. The panel shows the key field."
    se 'name of first process' >/dev/null 2>&1 && echo "ok: Accessibility granted" || echo "FAIL: grant Accessibility to this terminal (System Settings > Privacy & Security)"
    echo "info: history has $(count) messages"
    ;;

  open)
    ours || die "not launched"
    se 'key code 49 using option down'
    sleep 0.6
    shot open
    ;;

  click-icon)
    ours || die "not launched"
    se 'click menu bar item 1 of menu bar 2 of process "ChatBar"'
    sleep 0.6
    shot click-icon
    ;;

  ask)
    ours || die "not launched"
    [ -n "${2:-}" ] || die "usage: chatbar.sh ask \"question\""
    before=$(count)
    se 'key code 49 using option down'
    sleep 0.6
    se "keystroke \"$2\""
    se 'key code 36'
    sleep 1
    shot ask-streaming
    for _ in $(seq 90); do
      now=$(count)
      if [ "$now" -ge $((before + 2)) ] && last | grep -q '^assistant: .'; then
        shot ask-done
        echo "ok: history grew $before -> $now"
        last
        exit 0
      fi
      sleep 1
    done
    shot ask-timeout
    die "no completed reply in history.json after 90s (was $before, now $(count))"
    ;;

  key)
    ours || die "not launched"
    case "${2:-}" in
      esc) se 'key code 53' ;;
      return) se 'key code 36' ;;
      *) die "usage: chatbar.sh key esc|return" ;;
    esac
    sleep 0.4
    shot "key-$2"
    ;;

  menu)
    ours || die "not launched"
    [ -n "${2:-}" ] || die "usage: chatbar.sh menu \"Clear Chat\""
    read -r x y w h < <(se 'get {position, size} of menu bar item 1 of menu bar 2 of process "ChatBar"' | tr -d ',')
    osascript -l JavaScript -e "ObjC.import('CoreGraphics');
      const p = \$.CGPointMake($x + $w / 2, $y + $h / 2);
      [3, 4].forEach(t => \$.CGEventPost(0, \$.CGEventCreateMouseEvent(null, t, p, 1)))" >/dev/null &
    sleep 0.8
    se "tell process \"ChatBar\" to click menu item \"$2\" of menu 1 of menu bar item 1 of menu bar 2"
    sleep 0.4
    shot "menu-$(echo "$2" | tr ' ' '-')"
    ;;

  history)
    echo "messages: $(count)"
    [ -f "$HISTORY" ] && last
    ;;

  shot)
    shot "${2:-manual}"
    ;;

  cleanup)
    if ours; then kill "$(cat "$STATE/pid")"; echo "killed pid $(cat "$STATE/pid")"; fi
    rm -f "$STATE/pid"
    if [ -f "$STATE/history.backup.json" ]; then
      cp "$STATE/history.backup.json" "$HISTORY" && rm "$STATE/history.backup.json" && echo "restored the user's history.json"
    elif [ -f "$STATE/no-history" ]; then
      rm -f "$HISTORY" "$STATE/no-history" && echo "removed history.json created by this run"
    fi
    echo "evidence kept in $EVIDENCE"
    ;;

  *)
    sed -n '/^## Helper/,/^## /p' "$(dirname "$0")/SKILL.md"
    exit 1
    ;;
esac
