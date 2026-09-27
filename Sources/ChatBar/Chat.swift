import Foundation

struct Message: Identifiable, Codable {
    enum Role: String, Codable { case user, assistant }
    var id = UUID()
    let role: Role
    var text: String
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

    private static let efforts = ["none", "minimal", "low", "medium", "high", "xhigh", "max"]

    @Published private(set) var model = UserDefaults.standard.string(forKey: "model") ?? "openai-gpt-6-luna" {
        didSet { UserDefaults.standard.set(model, forKey: "model") }
    }
    @Published private(set) var effort = UserDefaults.standard.string(forKey: "effort") ?? "xhigh" {
        didSet { UserDefaults.standard.set(effort, forKey: "effort") }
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
            if let arg { model = arg }
            return "Model: \(model)"
        case "reasoning":
            if let arg {
                guard Self.efforts.contains(arg) else {
                    return "Reasoning must be one of \(Self.efforts.joined(separator: ", "))"
                }
                effort = arg
            }
            return "Reasoning: \(effort)"
        default:
            return "Unknown command. Try /clear, /model <name>, /reasoning <level>"
        }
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
        let model = self.model
        let effort = self.effort
        phase = .streaming(Task {
            do {
                try await Venice.stream(history, key: key, model: model, effort: effort) { delta in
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
