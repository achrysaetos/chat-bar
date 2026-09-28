# Open and dismiss the panel

The panel is a 640-point wide rounded panel near the top of the screen under the mouse. It shows one text field ("Ask anything"), a row of controls, and, once there are messages, a transcript that grows with the conversation until the whole panel is square (640 by 640 points), then scrolls.

## Sub-features

- Option+Space toggles it from any app.
- Left-clicking the menu bar icon toggles it.
- Esc closes it when nothing is streaming.
- Clicking any other window closes it.
- The text field has focus as soon as it opens.

## How to get to it (user POV)

Press Option+Space, or click the speech bubble in the menu bar. Press it again, press Esc, or click elsewhere to close it.

## Driving it with chatbar.sh

```sh
chatbar.sh open          # panel: visible, and the panel in open-*.png
chatbar.sh key hotkey    # panel: hidden (Option+Space toggles off)
chatbar.sh key hotkey    # panel: visible
chatbar.sh key esc       # panel: hidden
chatbar.sh click-icon    # panel: visible
chatbar.sh click-icon    # panel: hidden
```

Focus proof: after `open`, `osascript -e 'tell application "System Events" to keystroke "hi"'` then `shot focus`. The text must show in the field.

## Gotchas

- Clicking the icon while the panel is open hides it (observed on macOS 26.6). If `click-icon` ever reports `panel: visible` twice in a row, the resign-key hide and the click are racing.
- Another app holding Option+Space (the ChatGPT desktop app does) swallows the hotkey. If `open` shows nothing but `click-icon` works, check for that before blaming the code.
