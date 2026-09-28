import Foundation

enum Venice {
    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private struct Body: Encodable {
        struct Message: Encodable { let role: String, content: String }
        struct VeniceParameters: Encodable {
            let enableWebSearch: String
            let includeVeniceSystemPrompt = false
        }
        let model: String
        let messages: [Message]
        let reasoningEffort: String
        let stream = true
        let veniceParameters: VeniceParameters
    }

    struct Delta: Decodable {
        let content: String?
        let reasoningContent: String?
    }

    /// One streamed chunk, or an error body, which is `{"error": "..."}` both before and during a stream.
    private struct Chunk: Decodable {
        struct Choice: Decodable { let delta: Delta? }
        let choices: [Choice]?
        let error: String?
    }

    private static let base = URL(string: "https://api.venice.ai/api/v1/")!

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    static func models(key: String) async throws -> [String] {
        struct List: Decodable {
            struct Model: Decodable { let id: String }
            let data: [Model]
        }
        var request = URLRequest(url: URL(string: "models?type=text", relativeTo: base)!)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode(List.self, from: data).data.map(\.id).sorted()
    }

    @MainActor
    static func stream(_ messages: [Message], key: String, settings: Settings, onDelta: (Delta) -> Void) async throws {
        var request = URLRequest(url: base.appendingPathComponent("chat/completions"), timeoutInterval: 300)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let system = settings.system.isEmpty ? [] : [Body.Message(role: "system", content: settings.system)]
        request.httpBody = try encoder.encode(Body(
            model: settings.model,
            messages: system + messages.map { Body.Message(role: $0.role.rawValue, content: $0.role == .user ? $0.text : $0.parts.answer) },
            reasoningEffort: settings.effort,
            veniceParameters: .init(enableWebSearch: settings.search)
        ))

        for attempt in 0... {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 200 {
                return try await read(bytes, onDelta: onDelta)
            }
            if attempt == 0 && (status == 429 || status >= 500) {
                try await Task.sleep(nanoseconds: 1_500_000_000)
                continue
            }
            var data = Data()
            for try await byte in bytes { data.append(byte) }
            let message = (try? decoder.decode(Chunk.self, from: data))?.error
            throw Failure(errorDescription: message ?? "HTTP \(status)")
        }
    }

    @MainActor
    private static func read(_ bytes: URLSession.AsyncBytes, onDelta: (Delta) -> Void) async throws {
        for try await line in bytes.lines where line.hasPrefix("data: ") {
            let payload = line.dropFirst(6)
            if payload == "[DONE]" { return }
            guard let chunk = try? decoder.decode(Chunk.self, from: Data(payload.utf8)) else { continue }
            if let error = chunk.error { throw Failure(errorDescription: error) }
            if let delta = chunk.choices?.first?.delta { onDelta(delta) }
        }
        throw Failure(errorDescription: "The connection closed before the reply finished.")
    }
}
