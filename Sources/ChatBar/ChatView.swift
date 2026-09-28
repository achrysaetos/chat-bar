import SwiftUI

struct ChatView: View {
    @ObservedObject var chat: Chat
    let dismiss: () -> Void
    @State private var draft = ""
    @State private var editingInstructions = false
    @State private var headerHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var atBottom = true
    @FocusState private var focus: Focus?

    private enum Focus { case draft, instructions }
    private static let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    private static let width: CGFloat = 640

    /// The transcript scrolls once the whole panel would be taller than it is wide.
    private var maxTranscriptHeight: CGFloat {
        max(Self.width - headerHeight - 1, 160)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                field
                    .textFieldStyle(.plain)
                    .font(.system(size: 18))
                    .focused($focus, equals: .draft)
                    .fixedSize(horizontal: false, vertical: true)
                    .onSubmit { if chat.submit(draft) { draft = "" } }
                if chat.hasKey {
                    controls
                    if editingInstructions { instructions }
                } else {
                    Text("Your key is stored in the macOS Keychain.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .onHeightChange { headerHeight = $0 }
            if !chat.messages.isEmpty {
                Divider().opacity(0.6)
                transcript
            }
        }
        .frame(width: Self.width)
        .background(.regularMaterial, in: Self.shape)
        .overlay(Self.shape.strokeBorder(.white.opacity(0.12)))
        .tint(.primary)
        .onExitCommand(perform: escape)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            focus = .draft
            chat.loadModels()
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

    private var controls: some View {
        HStack(spacing: 16) {
            Menu {
                picker(\.model, chat.models.contains(chat.settings.model) ? chat.models : [chat.settings.model] + chat.models)
            } label: {
                Label(chat.settings.model, systemImage: "cpu")
            }
            .fixedSize()
            Menu {
                picker(\.effort, Settings.efforts, title: \.capitalized)
            } label: {
                Label(chat.settings.effort.capitalized, systemImage: "brain")
            }
            .fixedSize()
            Menu {
                picker(\.search, Settings.searchModes.map(\.0)) { mode in Settings.searchModes.first { $0.0 == mode }!.1 }
            } label: {
                Label(Settings.searchModes.first { $0.0 == chat.settings.search }?.1 ?? "Search", systemImage: "globe")
            }
            .fixedSize()
            .foregroundStyle(chat.settings.search == "off" ? Color.secondary : Color.primary)
            Button {
                editingInstructions.toggle()
                focus = editingInstructions ? .instructions : .draft
            } label: {
                Label("Instructions", systemImage: "text.quote")
            }
            .foregroundStyle(chat.settings.system.isEmpty ? Color.secondary : Color.primary)
            Spacer()
            Button(action: chat.clear) {
                Label("New chat", systemImage: "square.and.pencil")
            }
            .disabled(chat.messages.isEmpty)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(.borderless)
        .labelStyle(.titleAndIcon)
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
    }

    private func picker(_ path: WritableKeyPath<Settings, String>, _ values: [String], title: @escaping (String) -> String = { $0 }) -> some View {
        Picker("", selection: $chat.settings[dynamicMember: path]) {
            ForEach(values, id: \.self) { Text(title($0)).tag($0) }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    private var instructions: some View {
        TextField("Instructions sent with every chat", text: $chat.settings.system, axis: .vertical)
            .textFieldStyle(.plain)
            .font(.callout)
            .lineLimit(1...5)
            .fixedSize(horizontal: false, vertical: true)
            .focused($focus, equals: .instructions)
            .onSubmit {
                editingInstructions = false
                focus = .draft
            }
            .padding(10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(chat.messages) { message in
                        MessageRow(
                            message: message,
                            active: chat.isStreaming && message.id == chat.messages.last?.id,
                            regenerate: regenerateAction(for: message)
                        )
                    }
                    if case .failed(let reason) = chat.phase {
                        HStack {
                            Text(reason).foregroundStyle(.red)
                            Button("Retry", action: chat.regenerate)
                        }
                    }
                }
                .font(.system(size: 14))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .id("content")
                .onHeightChange { contentHeight = $0 }
                .background(BottomTracker(atBottom: $atBottom))
            }
            .scrollIndicators(.never)
            .frame(height: contentHeight > 0 ? min(contentHeight, maxTranscriptHeight) : maxTranscriptHeight)
            .onAppear { proxy.scrollTo("content", anchor: .bottom) }
            .onChange(of: chat.messages.count) { _ in proxy.scrollTo("content", anchor: .bottom) }
            // Follow a streaming reply only while the reader is already at the bottom, so scrolling up to read sticks.
            .onChange(of: streamedLength) { _ in if atBottom { proxy.scrollTo("content", anchor: .bottom) } }
        }
    }

    private func regenerateAction(for message: Message) -> (@MainActor () -> Void)? {
        guard message.id == chat.messages.last?.id, !chat.isStreaming else { return nil }
        return chat.regenerate
    }

    private var streamedLength: Int {
        guard let last = chat.messages.last else { return 0 }
        return last.text.utf8.count + (last.reasoning?.utf8.count ?? 0)
    }

    private func escape() {
        if chat.cancel() { return }
        if editingInstructions {
            editingInstructions = false
            focus = .draft
            return
        }
        dismiss()
    }
}

private extension View {
    func onHeightChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        background(GeometryReader { geometry in
            Color.clear
                .onAppear { action(geometry.size.height) }
                .onChange(of: geometry.size.height) { action($0) }
        })
    }
}

/// Tracks whether the reader is at the bottom of the enclosing AppKit scroll view.
/// It updates only when the scroll position moves, so text arriving below does not count as scrolling away.
/// SwiftUI geometry does not follow trackpad scrolling reliably on macOS, so this reads the clip view directly.
private struct BottomTracker: NSViewRepresentable {
    @Binding var atBottom: Bool

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { context.coordinator.attach(to: view.enclosingScrollView) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(atBottom: $atBottom) }

    final class Coordinator {
        private let atBottom: Binding<Bool>
        private weak var scrollView: NSScrollView?
        private var observer: NSObjectProtocol?

        init(atBottom: Binding<Bool>) { self.atBottom = atBottom }

        func attach(to scrollView: NSScrollView?) {
            guard let scrollView, scrollView !== self.scrollView else { return }
            self.scrollView = scrollView
            scrollView.contentView.postsBoundsChangedNotifications = true
            observer = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: scrollView.contentView, queue: .main
            ) { [weak self] _ in self?.update() }
        }

        private func update() {
            guard let scrollView, let document = scrollView.documentView else { return }
            let visible = scrollView.documentVisibleRect
            let distance = document.isFlipped ? document.bounds.height - visible.maxY : visible.minY
            if atBottom.wrappedValue != (distance < 40) { atBottom.wrappedValue = distance < 40 }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}

private struct MessageRow: View {
    let message: Message
    let active: Bool
    /// Set only on the last reply once it has finished.
    let regenerate: (@MainActor () -> Void)?
    @State private var hovering = false

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 80)
        case .assistant:
            let parts = message.parts
            VStack(alignment: .leading, spacing: 10) {
                if !parts.thinking.isEmpty {
                    Thinking(text: parts.thinking, active: active && parts.answer.isEmpty)
                }
                if !parts.answer.isEmpty {
                    Markdown(parts.answer)
                } else if parts.thinking.isEmpty {
                    ProgressView().controlSize(.small)
                }
                if !active && !parts.answer.isEmpty {
                    ReplyActions(text: parts.answer, regenerate: regenerate)
                        .opacity(hovering || regenerate != nil ? 1 : 0)
                }
            }
            .onHover { hovering = $0 }
        }
    }
}

/// Copy and Regenerate under a finished reply. The last reply always shows them, earlier ones on hover.
private struct ReplyActions: View {
    let text: String
    let regenerate: (@MainActor () -> Void)?
    @State private var copied = false

    var body: some View {
        HStack(spacing: 14) {
            Button {
                copyToPasteboard(text)
                copied = true
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    copied = false
                }
            } label: {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            if let regenerate {
                Button(action: regenerate) {
                    Label("Regenerate", systemImage: "arrow.clockwise")
                }
            }
        }
        .buttonStyle(.borderless)
        .labelStyle(.titleAndIcon)
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
    }
}

private struct Thinking: View {
    let text: String
    let active: Bool
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Text(active ? "Thinking…" : "Thoughts")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
            }
            .buttonStyle(.plain)
            if expanded {
                Text(text)
                    .textSelection(.enabled)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) { Capsule().fill(.quaternary).frame(width: 2) }
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
    }
}
