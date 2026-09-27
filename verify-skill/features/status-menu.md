# Right-click menu

Right-clicking the menu bar icon shows Clear Chat, Change API Key, Open at Login (with a checkmark when on), and Quit.

## Sub-features

- Clear Chat empties the transcript and `history.json`.
- Change API Key (see [api-key.md](api-key.md)).
- Open at Login toggles `SMAppService.mainApp` registration.
- Quit exits the app.

## How to get to it (user POV)

Right-click the speech bubble in the menu bar.

## Driving it with chatbar.sh

```sh
chatbar.sh ask "Reply with the word pong"
chatbar.sh menu "Clear Chat"
chatbar.sh history       # messages: 0
chatbar.sh open          # panel shows only the text field

chatbar.sh menu "Quit"
pgrep -x ChatBar || echo "quit"
```

After Quit, run `cleanup` anyway so it restores `history.json`.

## Gotchas

- `menu` posts a real right-click through CoreGraphics at the icon's center, then clicks the item through System Events. If the menu screenshot shows the panel instead of a menu, the right-click registered as a left click.
- Open at Login only works for the bundled app. It changes the user's real login items, so turn it back off after testing.
