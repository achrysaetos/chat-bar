import SwiftUI

struct ChatView: View {
    @ObservedObject var chat: Chat
    let dismiss: () -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            field
                .textFieldStyle(.plain)
                .font(.system(size: 20))
                .focused($focused)
                .onSubmit { if chat.submit(draft) { draft = "" } }
                .padding(16)
            if let hint {
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
            if !chat.messages.isEmpty {
                Divider()
                transcript
            }
        }
        .frame(width: 640)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .onExitCommand { if !chat.cancel() { dismiss() } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            focused = true
        }
    }

    @ViewBuilder private var field: some View {
        if chat.hasKey {
            TextField("Ask anything", text: $draft, axis: .vertical)
                .lineLimit(1...6)
        } else {
            SecureField("Paste your Venice API key", text: $draft)
        }
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(chat.messages) { MessageRow(message: $0) }
                    if case .failed(let reason) = chat.phase {
                        HStack {
                            Text(reason).foregroundStyle(.red)
                            Button("Retry", action: chat.retry)
                        }
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(16)
            }
            .frame(height: 420)
            .onAppear { proxy.scrollTo("end") }
            .onChange(of: chat.messages.last?.text) { _ in proxy.scrollTo("end", anchor: .bottom) }
        }
    }

    private var hint: String? {
        guard chat.hasKey else { return "Your key is stored in the macOS Keychain." }
        if draft.hasPrefix("/") {
            let s = chat.settings
            return "/help   /clear   /model \(s.model)   /reasoning \(s.effort)   /search \(s.search)   /system \(s.system.isEmpty ? "none" : "set")"
        }
        return chat.notice
    }
}

private struct MessageRow: View {
    let message: Message

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        case .assistant where message.text.isEmpty:
            ProgressView().controlSize(.small)
        case .assistant:
            Text(markdown)
                .textSelection(.enabled)
        }
    }

    private var markdown: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: message.text, options: options)) ?? AttributedString(message.text)
    }
}
