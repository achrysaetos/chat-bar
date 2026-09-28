# ChatBar

A macOS menu bar app for chatting with models through the [Venice API](https://docs.venice.ai). Press Option+Space and a floating panel opens near the top of the screen, like Spotlight. Replies stream in as they arrive.

<img src="docs/screenshot.png" alt="The ChatBar panel with the model, reasoning, search and instruction controls above a conversation" width="560">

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
| Esc | Stop a streaming reply, close the instructions editor, or close the panel |
| Right-click the icon | Clear Chat, Change API Key, Open at Login, Quit |

The row of controls under the field sets how ChatBar asks:

| Control | Result |
| --- | --- |
| Model | Pick any Venice text model. The list loads from Venice when the panel opens. |
| Reasoning | `none`, `minimal`, `low`, `medium`, `high`, `xhigh`, or `max` |
| Search | Off, auto (the model decides), or on. |
| Instructions | A system prompt sent with every chat. It turns darker when set. Return or Esc closes the editor. |
| New chat | Delete the conversation |

When a model reasons, a Thinking row above the reply expands to show the reasoning. ChatBar starts a new chat when the panel has not been used for 5 minutes.

The defaults are `qwen-3-8-27b` with `medium` reasoning, web search off, and no system prompt. Settings persist across launches. You can also set them from the shell:

```sh
defaults write local.chat-bar model qwen-3-8-27b
defaults write local.chat-bar effort medium
defaults write local.chat-bar search auto
defaults write local.chat-bar system "Answer briefly."
```

The conversation is saved to `~/Library/Application Support/ChatBar/history.json`.

## Development

The source is in `Sources/ChatBar`. The package has no dependencies.

| File | Contents |
| --- | --- |
| `App.swift` | Menu bar icon, floating panel, global hotkey |
| `Chat.swift` | Conversation state, settings, persistence |
| `ChatView.swift` | SwiftUI interface |
| `Markdown.swift` | Renders replies: headings, lists, code blocks, quotes, tables |
| `Venice.swift` | Streaming client for Venice chat completions |
| `Keychain.swift` | API key storage |

To verify a change, drive the real app with the verify skill in `.claude/skills/verify`. Start with `chatbar.sh launch` and `chatbar.sh doctor`. See the skill's `SKILL.md` for the full procedure.
