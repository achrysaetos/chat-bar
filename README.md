# ChatBar

A macOS menu bar app for chatting with models through the [Venice API](https://docs.venice.ai). Press Option+Space and a floating panel opens near the top of the screen, like Spotlight. Replies stream in as they arrive.

## Quickstart

Requires macOS 13 or later and Xcode or the Command Line Tools.

```sh
./bundle.sh
open build/ChatBar.app
```

1. Press Option+Space, or click the speech bubble in the menu bar.
2. Paste your Venice API key and press Return. The key is stored in the macOS Keychain.
3. Type a question and press Return.

To start ChatBar automatically, right-click the menu bar icon and choose Open at Login. Because the build is signed ad hoc, macOS asks for Keychain access again after each rebuild. Choose Always Allow.

## Usage

| Action | Result |
| --- | --- |
| Option+Space or click the icon | Show or hide the panel |
| Return | Send the message |
| Esc | Stop a streaming reply, or close the panel |
| Right-click the icon | Clear Chat, Change API Key, Open at Login, Quit |

Type `/` to see the slash commands:

| Command | Result |
| --- | --- |
| `/help` | List the commands |
| `/clear` | Delete the conversation |
| `/model` | Show the model. `/model <name>` sets it. |
| `/reasoning` | Show the reasoning effort. `/reasoning <level>` sets it to `none`, `minimal`, `low`, `medium`, `high`, `xhigh`, or `max`. |
| `/search` | Show web search. `/search on`, `/search auto` or `/search off` sets it. With search on, replies cite their sources. |
| `/system` | Show the system prompt. `/system <text>` sets it and `/system clear` removes it. |

The defaults are `qwen-3-8-27b` with `high` reasoning, web search off, and no system prompt. Settings persist across launches. You can also set them from the shell:

```sh
defaults write local.chat-bar model qwen-3-8-27b
defaults write local.chat-bar effort high
defaults write local.chat-bar search auto
defaults write local.chat-bar system "Answer briefly."
```

The conversation is saved to `~/Library/Application Support/ChatBar/history.json`.

## Development

The source is in `Sources/ChatBar`. The package has no dependencies.

| File | Contents |
| --- | --- |
| `App.swift` | Menu bar icon, floating panel, global hotkey |
| `Chat.swift` | Conversation state, slash commands, persistence |
| `ChatView.swift` | SwiftUI interface |
| `Venice.swift` | Streaming client for Venice chat completions |
| `Keychain.swift` | API key storage |

To verify a change, drive the real app with the verify skill in `.claude/skills/verify`. Start with `chatbar.sh launch` and `chatbar.sh doctor`. See the skill's `SKILL.md` for the full procedure.
