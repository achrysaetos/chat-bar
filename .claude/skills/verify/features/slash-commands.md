# Slash commands

Typing `/` in the field shows a hint line with the commands and the current settings. Return runs the command instead of sending a message. The result shows in the same hint line until the next submit.

## Sub-features

- `/clear` empties the transcript and `history.json`, and the panel collapses to the field.
- `/model` shows the current model. `/model <name>` sets it and saves it to the `model` default.
- `/reasoning` shows the current effort. `/reasoning <level>` sets it when the level is one of none, minimal, low, medium, high, xhigh, max, and saves it to the `effort` default. Any other level shows an error and changes nothing.
- An unknown command shows a usage line and sends nothing.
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
defaults delete local.chat-bar effort
```

## Gotchas

- `/model` accepts any name without checking it. A bad name only shows up as an API error on the next message.
- The settings live in the user's real `local.chat-bar` defaults. Delete or restore them after a run.
