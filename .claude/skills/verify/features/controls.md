# Controls row

Under the text field sits a row of small controls: model, reasoning, search, Instructions, and New chat on the right.

## Sub-features

- The model menu lists every Venice text model, loaded from `GET /models?type=text` when the panel becomes key. The current model is always listed, even if the request fails. Picking one saves it to the `model` default.
- The reasoning menu picks one of none, minimal, low, medium, high, xhigh, max and saves it to the `effort` default.
- The search menu picks Search off, Search on, or Search auto and saves `off`, `auto` or `on` to the `search` default. The control turns from gray to the primary text color when search is not off.
- Instructions opens an inline field under the row. Text saves to the `system` default as you type. Return or Esc closes it. The control uses the primary text color while instructions are set.
- New chat empties the transcript and `history.json`, and is disabled when the chat is empty.
- After 5 minutes without the panel in use, the next open starts an empty chat. The clock starts when the panel loses key, and at launch it is the modification time of `history.json`.

## How to get to it (user POV)

Open the panel and click a control.

## Driving it with chatbar.sh

The menus are reached by their current titles with `pick`. The saved values are the proof, read with `defaults read local.chat-bar`. `cleanup` restores the user's settings, so no manual reset is needed.

```sh
chatbar.sh open                         # the row shows the model, Medium, Search off, Instructions, New chat
chatbar.sh pick "Medium" "Low"          # panel: visible (the menu did not close the panel)
defaults read local.chat-bar effort     # low
chatbar.sh pick "Search off" "Search auto"
defaults read local.chat-bar search     # auto
```

Model list: with the panel open, `osascript -e 'tell application "System Events" to tell process "ChatBar" to click menu button "<model>" of group 1 of window 1'` opens the menu, and `count menu items of menu 1` of that button is well over 1 when the list loaded (128 on 2026-09-28). Press Esc to close the menu.

Instructions: in one command, `chatbar.sh open`, click `button 1 of group 1 of window 1`, and check that `count text fields of group 1 of window 1` went from 1 to 2. The editor has focus and holds the user's real prompt, so press Cmd+A before typing `Always answer in French.`, then Return. `defaults read local.chat-bar system` shows the text and the field count is back to 1. Then `chatbar.sh ask "Say hello in one word"` must reply `Bonjour`. Do not ask for "pong", which is the same word in French.

New chat: click `button 2 of group 1 of window 1`. `chatbar.sh history` says `messages: 0`, and the button's `enabled` is false.

Fresh-chat proof: the idle clock starts at the modification time of `history.json` when the app launches, so a relaunch avoids waiting 5 minutes. Run `chatbar.sh ask "Reply with the word pong"`, then `kill $(cat .verify-state/pid)`, then `touch -t $(date -v-10M +%Y%m%d%H%M.%S) ~/Library/Application\ Support/ChatBar/history.json`, and relaunch with `build/ChatBar.app/Contents/MacOS/ChatBar > .verify-state/app.log 2>&1 & echo $! > .verify-state/pid`. `chatbar.sh history` still says 2 messages, then `chatbar.sh open`, and `history` says `messages: 0`.

## Gotchas

- Clicking a control must not close the panel. If a menu makes the panel lose key, it hides, which would be a bug.
- The settings live in the user's real `local.chat-bar` defaults. `launch` backs them up and `cleanup` restores them. If a run skipped `launch`, back them up yourself with `defaults export local.chat-bar <file>` first.
