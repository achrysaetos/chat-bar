# Chat Bar

A macOS menu bar app for chatting with models through the [Venice API](https://docs.venice.ai). Press Option+Space and a floating panel opens, like Spotlight.

<img src="docs/screenshot.png" alt="The Chat Bar panel with model, reasoning, search and instruction controls above a sample conversation" width="680">

## Install

Requires macOS 13 or later, Xcode or the Command Line Tools, and a Venice API key.

```sh
./bundle.sh
```

This builds the app, installs it to `/Applications`, and opens it. Press Option+Space, paste your API key, and press Return. The key is stored in the macOS Keychain.

macOS asks for Keychain access again after each rebuild. Choose **Always Allow**.

## Use

| Action | Result |
| --- | --- |
| Option+Space, or click the icon | Show or hide the panel |
| Return | Send the message |
| Esc | Stop a reply, or close the panel |
| Right-click the icon | Clear Chat, Change API Key, Open at Login, Quit |

The controls under the field set the model, how much it reasons, web search (off, on, or auto, where the model decides), and instructions sent with every chat. They're remembered between launches.

Chat Bar starts a new chat after 5 minutes without use. The current conversation is saved in `~/Library/Application Support/ChatBar/history.json`.

## Develop

The code is in `Sources/ChatBar` and has no dependencies. To test a change in the real app, follow the [verify skill](.claude/skills/verify/SKILL.md).
