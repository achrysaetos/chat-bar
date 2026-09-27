import Foundation

struct Message: Identifiable, Codable {
    enum Role: String, Codable { case user, assistant }
    var id = UUID()
    let role: Role
    var text: String
}

/// Everything sent with a request besides the conversation. Each field persists under its own defaults key.
struct Settings {
    var model = "qwen-3-8-27b"
    var effort = "high"
    var search = "off"
    var system = ""

    private static let keys: [(String, WritableKeyPath<Settings, String>)] = [
        ("model", \.model), ("effort", \.effort), ("search", \.search), ("system", \.system),
    ]

    static func load() -> Settings {
        var settings = Settings()
        for (key, path) in keys {
            if let value = UserDefaults.standard.string(forKey: key) { settings[keyPath: path] = value }
        }
        return settings
    }

    func save(changedFrom old: Settings) {
        for (key, path) in Self.keys where self[keyPath: path] != old[keyPath: path] {
            UserDefaults.standard.set(self[keyPath: path], forKey: key)
        }
    }
}

@MainActor
final class Chat: ObservableObject {
    enum Phase {
        case idle
        case streaming(Task<Void, Never>)
        case failed(String)
    }

    @Published private(set) var messages: [Message] = Chat.load()
    @Published private(set) var phase = Phase.idle
    @Published private(set) var hasKey = Keychain.read() != nil

    var isStreaming: Bool {
        if case .streaming = phase { return true }
        return false
    }

    @Published private(set) var settings = Settings.load() {
        didSet { settings.save(changedFrom: oldValue) }
    }
    @Published private(set) var notice: String?

    func forgetKey() {
        Keychain.delete()
        hasKey = false
    }

    /// Handles Return in the field. Returns false when the input was not accepted, so the draft stays.
    func submit(_ input: String) -> Bool {
        let input = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return false }
        if !hasKey {
            Keychain.save(input)
            hasKey = true
        } else if input.hasPrefix("/") {
            notice = run(input.dropFirst())
        } else {
            guard !isStreaming else { return false }
            notice = nil
            messages.append(Message(role: .user, text: input))
            respond()
        }
        return true
    }

    private func run(_ command: Substring) -> String? {
        let parts = command.split(separator: " ", maxSplits: 1)
        let arg = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : nil
        switch parts.first ?? "" {
        case "clear":
            clear()
            return nil
        case "model":
            return set(\.model, to: arg, label: "Model")
        case "reasoning":
            return set(\.effort, to: arg, label: "Reasoning", allowed: ["none", "minimal", "low", "medium", "high", "xhigh", "max"])
        case "search":
            return set(\.search, to: arg, label: "Web search", allowed: ["off", "on", "auto"])
        case "system":
            return set(\.system, to: arg == "clear" ? "" : arg, label: "System prompt")
        case "help":
            return """
                /clear  Delete the conversation
                /model <name>  Set the model, for example qwen-3-8-27b
                /reasoning <level>  none, minimal, low, medium, high, xhigh or max
                /search <mode>  Web search: off, on or auto (the model decides)
                /system <text>  Instructions sent with every chat. /system clear removes them.
                Leave out the value to see the current setting.
                """
        default:
            return "Unknown command. Type /help to see the commands."
        }
    }

    private func set(_ path: WritableKeyPath<Settings, String>, to value: String?, label: String, allowed: [String]? = nil) -> String {
        if let value {
            if let allowed, !allowed.contains(value) {
                return "\(label) must be one of \(allowed.joined(separator: ", "))"
            }
            settings[keyPath: path] = value
        }
        let current = settings[keyPath: path]
        return "\(label): \(current.isEmpty ? "none" : current)"
    }

    func retry() {
        guard case .failed = phase else { return }
        if messages.last?.role == .assistant { messages.removeLast() }
        respond()
    }

    @discardableResult
    func cancel() -> Bool {
        guard case .streaming(let task) = phase else { return false }
        task.cancel()
        return true
    }

    func clear() {
        cancel()
        messages = []
        if case .failed = phase { phase = .idle }
        save()
    }

    private func respond() {
        guard let key = Keychain.read() else { hasKey = false; return }
        let history = messages
        let reply = Message(role: .assistant, text: "")
        messages.append(reply)
        let settings = self.settings
        phase = .streaming(Task {
            do {
                try await Venice.stream(history, key: key, settings: settings) { delta in
                    guard let i = self.messages.firstIndex(where: { $0.id == reply.id }) else { return }
                    self.messages[i].text += delta
                }
                phase = .idle
            } catch {
                phase = Task.isCancelled ? .idle : .failed(error.localizedDescription)
            }
            messages.removeAll { $0.id == reply.id && $0.text.isEmpty }
            save()
        })
    }

    private static let file = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ChatBar/history.json")

    private static func load() -> [Message] {
        (try? JSONDecoder().decode([Message].self, from: Data(contentsOf: file))) ?? []
    }

    private func save() {
        try? FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(messages).write(to: Self.file, options: .atomic)
    }
}
