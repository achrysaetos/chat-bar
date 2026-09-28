# Cancel a streaming reply

Esc while a reply is streaming stops it and keeps the panel open. Whatever text had arrived stays. A second Esc closes the panel.

## Sub-features

- The first Esc cancels and the panel stays open.
- Partial text stays in the transcript and is saved. An empty reply is dropped.
- A new message can be sent right after cancelling.

## How to get to it (user POV)

Ask for something long, press Esc while text is still arriving.

## Driving it with chatbar.sh

```sh
chatbar.sh open
osascript -e 'tell application "System Events" to keystroke "Count from 1 to 300, one number per line"'
chatbar.sh key return
sleep 4
chatbar.sh key esc       # panel still visible, text stopped mid-count
sleep 2
chatbar.sh shot after-cancel   # identical text to key-esc: nothing more arrived
chatbar.sh history       # last message is the partial assistant reply
chatbar.sh key esc       # panel closes
```

## Gotchas

- A fast model can finish before the Esc lands. Ask for something long enough, and compare the two screenshots to show the text stopped.
- A reasoning model spends the first seconds thinking. An Esc during that time drops the empty reply, and `history` then ends on the user message. Wait until answer text shows, about 4 seconds at medium effort.
