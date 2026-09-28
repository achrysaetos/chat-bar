import Foundation

struct Message: Identifiable, Codable {
    enum Role: String, Codable { case user, assistant }
    var id = UUID()
    let role: Role
    var text: String
    var reasoning: String?

    /// Reasoning arrives as `reasoning_content`, or inside a `<think>` block at the start of the text.
    var parts: (thinking: String, answer: String) {
        var thinking = reasoning ?? ""
        var answer = Substring(text)
        if let close = answer.range(of: "</think>") {
            thinking += answer[..<close.lowerBound].replacingOccurrences(of: "<think>", with: "")
            answer = answer[close.upperBound...]
        } else if let open = answer.range(of: "<think>") {
            thinking += answer[open.upperBound...]
            answer = answer[..<open.lowerBound]
        }
        return (thinking.trimmingCharacters(in: .whitespacesAndNewlines), answer.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Everything sent with a request besides the conversation. Each field persists under its own defaults key.
struct Settings {
    var model = "qwen-3-8-27b"
    var effort = "medium"
    var search = "off"
    var system = ""

    static let efforts = ["none", "minimal", "low", "medium", "high", "xhigh", "max"]
    static let searchModes = [("off", "Search off"), ("on", "Search on"), ("auto", "Search auto")]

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

    @Published var settings = Settings.load() {
        didSet { settings.save(changedFrom: oldValue) }
    }
    @Published private(set) var models: [String] = []

    private static let idleLimit: TimeInterval = 5 * 60
    private var lastSeen = (try? Chat.file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast

    func markSeen() {
        lastSeen = .now
    }

    /// Opens to an empty chat when the panel has not been used for a while, the way Spotlight starts blank.
    func startFreshIfIdle() {
        if !isStreaming, Date.now.timeIntervalSince(lastSeen) > Self.idleLimit, !messages.isEmpty { clear() }
    }

    func loadModels() {
        guard models.isEmpty, let key = Keychain.read() else { return }
        Task { models = (try? await Venice.models(key: key)) ?? [] }
    }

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
        } else {
            guard !isStreaming else { return false }
            messages.append(Message(role: .user, text: input))
            respond()
        }
        return true
    }

    /// Replaces the last reply with a new one. Also retries after a failed request.
    func regenerate() {
        guard !isStreaming, !messages.isEmpty else { return }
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
                    self.messages[i].text += delta.content ?? ""
                    if let reasoning = delta.reasoningContent { self.messages[i].reasoning = (self.messages[i].reasoning ?? "") + reasoning }
                }
                phase = .idle
            } catch {
                phase = Task.isCancelled ? .idle : .failed(error.localizedDescription)
            }
            messages.removeAll { $0.id == reply.id && $0.parts.answer.isEmpty }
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
