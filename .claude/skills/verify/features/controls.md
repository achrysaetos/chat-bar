# Controls row

Under the text field sits a row of small controls: model, reasoning, search, Instructions, and New chat on the right. They replace the old slash commands. Typing `/` now sends a normal message.

## Sub-features

- The model menu lists every Venice text model, loaded from `GET /models?type=text` when the panel becomes key. The current model is always listed, even if the request fails. Picking one saves it to the `model` default.
- The reasoning menu picks one of none, minimal, low, medium, high, xhigh, max and saves it to the `effort` default.
- The search menu picks Search off, Auto search, or Search on and saves `off`, `auto` or `on` to the `search` default. The control turns from gray to the primary text color when search is not off.
- Instructions opens an inline field under the row. Text saves to the `system` default as you type. Return or Esc closes it. The control uses the primary text color while instructions are set.
- New chat empties the transcript and `history.json`, and is disabled when the chat is empty.
- After 5 minutes without the panel in use, the next open starts an empty chat. The clock starts when the panel loses key, and at launch it is the modification time of `history.json`.

## How to get to it (user POV)

Open the panel and click a control.

## Driving it with chatbar.sh

System Events can click the controls by their titles, but SwiftUI menus in a borderless panel are awkward to reach. Use screenshots as the proof and `defaults read local.chat-bar` for the saved values.

```sh
chatbar.sh open                         # the row shows the model, Medium, Search off, Instructions, New chat
# click Reasoning, pick Low; then:
defaults read local.chat-bar effort     # low
# click Instructions, type "Always answer in French.", press Return
chatbar.sh ask "Reply with the word pong"   # reply is in French
defaults delete local.chat-bar effort; defaults delete local.chat-bar system
```

Fresh-chat proof: `chatbar.sh ask "hi"`, press Esc to close the panel, wait 5 minutes, then `chatbar.sh open`. The transcript must be empty and `chatbar.sh history` must say `messages: 0`.

## Gotchas

- Clicking a control must not close the panel. If a menu makes the panel lose key, it hides, which would be a bug.
- The settings live in the user's real `local.chat-bar` defaults. Delete or restore them after a run.
