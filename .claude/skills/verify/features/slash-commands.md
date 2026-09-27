# Slash commands

Typing `/` in the field shows a hint line with the commands and the current settings. Return runs the command instead of sending a message. The result shows in the same hint line until the next submit.

## Sub-features

- `/clear` empties the transcript and `history.json`, and the panel collapses to the field.
- `/model` shows the current model. `/model <name>` sets it and saves it to the `model` default.
- `/reasoning` shows the current effort. `/reasoning <level>` sets it when the level is one of none, minimal, low, medium, high, xhigh, max, and saves it to the `effort` default. Any other level shows an error and changes nothing.
- `/help` lists every command with a one-line description in the hint line.
- `/search` shows web search. `/search on|auto|off` sets it and saves it to the `search` default. Any other value shows an error. With search on or auto, replies can carry superscript citations.
- `/system` shows the system prompt. `/system <text>` sets it and saves it to the `system` default. `/system clear` removes it. The hint line shows `/system set` or `/system none`, never the text.
- An unknown command points to /help and sends nothing.
- Commands work while a reply is streaming. Plain messages don't.

## How to get to it (user POV)

Open the panel and type a command, for example `/reasoning high`, then press Return.

## Driving it with chatbar.sh

```sh
chatbar.sh open
osascript -e 'tell application "System Events" to keystroke "/"'
chatbar.sh shot slash-hint              # hint line lists /clear /model /reasoning with current values
osascript -e 'tell application "System Events" to keystroke "reasoning high"'
chatbar.sh key return                   # hint line reads "Reasoning: high"
defaults read local.chat-bar effort     # high
osascript -e 'tell application "System Events" to keystroke "/reasoning turbo"'
chatbar.sh key return                   # error line, and the default is still high
defaults read local.chat-bar effort     # high
osascript -e 'tell application "System Events" to keystroke "/clear"'
chatbar.sh key return
chatbar.sh history                      # messages: 0
osascript -e 'tell application "System Events" to keystroke "/search auto"'
chatbar.sh key return                   # "Web search: auto"
osascript -e 'tell application "System Events" to keystroke "/system Always answer in French."'
chatbar.sh key return                   # "System prompt: Always answer in French."
chatbar.sh ask "Reply with the word pong"   # reply is in French, proving the system prompt was sent
defaults delete local.chat-bar effort; defaults delete local.chat-bar search; defaults delete local.chat-bar system
```

## Gotchas

- `/model` accepts any name without checking it. A bad name only shows up as an API error on the next message.
- The settings live in the user's real `local.chat-bar` defaults. Delete or restore them after a run.
