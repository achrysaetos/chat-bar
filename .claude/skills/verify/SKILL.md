---
name: verify
description: Drive the real ChatBar macOS menu bar app (Option+Space floating chat panel over the Venice chat completions API) and capture proof. Use after any change to Sources/ChatBar, before claiming a ChatBar feature works, or to reproduce a ChatBar bug.
---

# Verify ChatBar

ChatBar is a native macOS accessory app with no Dock icon and no main window. A user touches three things: the menu bar icon (`bubble.left`), the Option+Space hotkey, and a borderless floating panel with one text field and a transcript. The driver is `chatbar.sh` next to this file. It uses System Events for keystrokes and clicks, CoreGraphics for the right-click, `screencapture` for screenshots, and `history.json` as the durable side effect.

It must run in a macOS shell on the user's Mac. A Linux VM or container cannot build or drive it.

## Requirements

- Xcode or the Command Line Tools (`swift`, `codesign`).
- The terminal running the driver needs Accessibility (System Events keystrokes) and Screen Recording (`screencapture`) in System Settings > Privacy & Security. `doctor` reports the Accessibility grant. A screenshot showing only the wallpaper means Screen Recording is missing.
- A Venice key in the Keychain (service `chat-bar`, account `venice`) for anything that talks to the API. Never print it. `security find-generic-password -s chat-bar -a venice` without `-w` checks for it safely.

## Isolation

There is exactly one instance per Mac. The hotkey is global and `~/Library/Application Support/ChatBar/history.json` is shared with the user's own copy. `launch` refuses if a ChatBar it did not start is running. Do not kill the user's copy. Ask them to quit it from its right-click menu.

`launch` backs up the user's `history.json` and `cleanup` restores it, so test messages never leak into their real chat.

## Helper

All commands run from the repo root.

```sh
.claude/skills/verify/chatbar.sh launch          # bundle.sh build, back up history, start build/ChatBar.app, wait for the status item
.claude/skills/verify/chatbar.sh doctor          # read-only: our pid, stale build, Keychain key, Accessibility, history size
.claude/skills/verify/chatbar.sh open            # press Option+Space, screenshot
.claude/skills/verify/chatbar.sh click-icon      # left-click the menu bar icon, screenshot
.claude/skills/verify/chatbar.sh ask "question"  # open, type, Return, wait for a saved assistant reply, screenshots
.claude/skills/verify/chatbar.sh key esc         # press Esc (or: key return), screenshot
.claude/skills/verify/chatbar.sh menu "Clear Chat"   # right-click the icon and pick an item, screenshot
.claude/skills/verify/chatbar.sh history         # message count and the last message in history.json
.claude/skills/verify/chatbar.sh shot label      # screenshot now
.claude/skills/verify/chatbar.sh cleanup         # kill our pid only, restore history.json, keep evidence
```

Ready means the status item exists in System Events (`menu bar item 1 of menu bar 2 of process "ChatBar"`). `launch` waits up to 10 seconds for it and prints `ready: pid N`.

## Doctor

Run `doctor` first, and again whenever a drive step behaves oddly. Any `FAIL` line means stop and fix the environment. `WARN: Sources/ changed` means relaunch, because you are about to verify an old binary.

## Drive

Features live in [`features/`](features/README.md). Each file lists the user path, the driver commands, and the end state that proves it. Cover every path the feature file lists, not only the most convenient one.

The panel is a nonactivating `NSPanel`. It does not appear in `windows of process "ChatBar"` reliably, so screenshots are the evidence of visibility. The panel hides when it loses key status, so any click on another app between steps closes it. Wait at least 0.5 seconds after opening before typing.

## Evidence

Screenshots go to `.verify-evidence/` at the repo root with a timestamp and label. Logs and the pid live in `.verify-state/`. Both are gitignored.

A proof has these parts:

- It drives the real user path (hotkey, icon, keystrokes). Calling Swift internals or editing `history.json` by hand proves nothing.
- It captures the action and the resulting state: the `ask-streaming` screenshot plus the `ask-done` one, not just the last frame.
- It checks the side effect. A completed reply shows up in `history.json` (the `ask` and `history` commands read it), and a Keychain change shows up in `security find-generic-password`.
- It uses the real Venice API. There is no mock. A reply costs a few tokens, so keep questions short ("Reply with the word pong").

Read the screenshots with your image viewer before claiming anything. A command exiting 0 only means the keystrokes were sent.

## Cleanup

Always run `cleanup`, including after a failed attempt. It kills only the pid in `.verify-state/pid` and restores the user's `history.json`. It never kills by process name. Evidence in `.verify-evidence/` survives it. Delete that folder yourself only when the user no longer needs the proof.
