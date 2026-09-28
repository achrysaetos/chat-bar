# Ask a question

The core loop. The user types, presses Return, and watches the assistant reply stream into the transcript. The chat is saved to `history.json` when each reply finishes and reloads on launch.

## Sub-features

- Return sends. Empty or whitespace-only input does nothing.
- The reply streams, starting as a spinner (or a "Thinking…" row for reasoning models) and growing as text arrives.
- Clicking "Thinking…" or "Thoughts" expands the reasoning.
- Scrolling up during a stream stays put. Scrolling back to the bottom follows the stream again.
- Your messages sit in light gray bubbles on the right. Replies start without blank lines above them.
- The transcript auto-scrolls to the bottom.
- Markdown renders in replies: bold, italic, inline code and links, plus headings, bulleted and numbered lists (nested ones indent), block quotes, code blocks in a gray box with a copy button on hover, and tables. Try "Show a heading, a nested list, a code block and a 2x2 table".
- Replies persist across quit and relaunch.
- API errors show inline in red with a Retry button.
- A finished reply has Copy (the reply as Markdown, then "Copied" for 1.5 seconds) and, on the last reply only, Regenerate, which replaces it with a new reply. Earlier replies show Copy on hover.

## How to get to it (user POV)

Open the panel, type a question, press Return.

## Driving it with chatbar.sh

```sh
chatbar.sh ask "Reply with the word pong"
# ok: history grew N -> N+2, and the last line is "assistant: pong"
# evidence: ask-streaming-*.png (spinner or partial text) and ask-done-*.png (full reply)
```

Persistence proof. Relaunch inside the same run, because `cleanup` restores the user's history. Run `kill $(cat .verify-state/pid)`, then `build/ChatBar.app/Contents/MacOS/ChatBar > .verify-state/app.log 2>&1 & echo $! > .verify-state/pid`, then `chatbar.sh open`. The transcript must still show the exchange.

Error proof. The binary runs inside the bundle, so its defaults domain is `local.chat-bar`. Run `defaults write local.chat-bar model not-a-model`, then `chatbar.sh ask "hi"`. Expect a red API error with a Retry button in `ask-timeout-*.png`. `history` must end on `user: hi` because an empty failed reply is dropped. Always finish with `defaults delete local.chat-bar model`.

## Gotchas

- `ask` waits for `history.json`, which is written only when a reply finishes or fails. A reply that streams forever never shows up there, and `ask` times out after 90 seconds.
- `keystroke` types into whatever window has key focus. If the panel failed to open, the text lands in the terminal.
