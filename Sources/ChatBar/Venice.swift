import Foundation

enum Venice {
    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private struct Body: Encodable {
        struct Message: Encodable { let role: String, content: String }
        struct VeniceParameters: Encodable {
            let enableWebSearch: String
            let enableWebCitations: Bool
            let includeVeniceSystemPrompt = false
            let stripThinkingResponse = true
        }
        let model: String
        let messages: [Message]
        let reasoningEffort: String
        let stream = true
        let veniceParameters: VeniceParameters
    }

    /// One streamed chunk, or an error body, which is `{"error": "..."}` both before and during a stream.
    private struct Chunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta?
        }
        let choices: [Choice]?
        let error: String?
    }

    @MainActor
    static func stream(_ messages: [Message], key: String, settings: Settings, onDelta: (String) -> Void) async throws {
        var request = URLRequest(url: URL(string: "https://api.venice.ai/api/v1/chat/completions")!, timeoutInterval: 300)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let system = settings.system.isEmpty ? [] : [Body.Message(role: "system", content: settings.system)]
        request.httpBody = try encoder.encode(Body(
            model: settings.model,
            messages: system + messages.map { Body.Message(role: $0.role.rawValue, content: $0.text) },
            reasoningEffort: settings.effort,
            veniceParameters: .init(enableWebSearch: settings.search, enableWebCitations: settings.search != "off")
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
            let message = (try? JSONDecoder().decode(Chunk.self, from: data))?.error
            throw Failure(errorDescription: message ?? "HTTP \(status)")
        }
    }

    @MainActor
    private static func read(_ bytes: URLSession.AsyncBytes, onDelta: (String) -> Void) async throws {
        for try await line in bytes.lines where line.hasPrefix("data: ") {
            let payload = line.dropFirst(6)
            if payload == "[DONE]" { return }
            guard let chunk = try? JSONDecoder().decode(Chunk.self, from: Data(payload.utf8)) else { continue }
            if let error = chunk.error { throw Failure(errorDescription: error) }
            if let text = chunk.choices?.first?.delta?.content { onDelta(text) }
        }
        throw Failure(errorDescription: "The connection closed before the reply finished.")
    }
}
