# API key entry

With no key in the Keychain the text field becomes a secure field ("Paste your Venice API key") with a note under it. Pressing Return stores the key and switches to the chat field.

## Sub-features

- First run with no key shows the secure field.
- Cmd+V pastes into the field. The app has no Edit menu, so `Panel.performKeyEquivalent` handles Cmd+X/C/V/A/Z.
- Return saves the key to the Keychain (service `chat-bar`, account `venice`).
- Change API Key in the right-click menu deletes the key and shows the field again.

## How to get to it (user POV)

Launch with no key, or right-click the icon and choose Change API Key.

## Driving it with chatbar.sh

Cmd+V can be proven without touching the key. Save the clipboard with `pbpaste`, `pbcopy` a probe string, run `chatbar.sh open`, press Cmd+V, and read `value of text field 1 of group 1 of window 1`. Press Cmd+A and Delete, then restore the clipboard.

The rest deletes the user's real key, so only drive it when the user asks and can paste the key back, or when the key is available to you without printing it.

```sh
chatbar.sh menu "Change API Key"
security find-generic-password -s chat-bar -a venice >/dev/null 2>&1 || echo "key removed"
chatbar.sh open          # expect the secure field in open-*.png
```

To restore, the user pastes the key into the field and presses Return. Then `chatbar.sh doctor` must say `ok: API key in Keychain`.

## Gotchas

- The build is signed ad hoc, so each rebuild changes the signature. macOS then asks "ChatBar wants to use your confidential information" on the first Keychain read. That dialog blocks the drive until someone clicks Always Allow.
