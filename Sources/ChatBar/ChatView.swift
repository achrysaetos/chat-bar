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
                .padding(16)
            if let hint {
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
            if !chat.messages.isEmpty || !chat.hasKey {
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
                .onSubmit(submit)
        } else {
            SecureField("Paste your OpenAI API key", text: $draft)
                .onSubmit { chat.setKey(draft); draft = "" }
        }
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if !chat.hasKey {
                        Text("Your key is stored in the macOS Keychain.").foregroundStyle(.secondary)
                    }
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
            .frame(height: chat.hasKey ? 420 : 50)
            .onAppear { proxy.scrollTo("end") }
            .onChange(of: chat.messages.last?.text) { _ in proxy.scrollTo("end", anchor: .bottom) }
        }
    }

    private var hint: String? {
        guard chat.hasKey else { return nil }
        if draft.hasPrefix("/") {
            return "/clear   /model \(chat.model)   /reasoning \(chat.effort)"
        }
        return chat.notice
    }

    private func submit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.hasPrefix("/") || !chat.isStreaming else { return }
        chat.submit(text)
        draft = ""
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
