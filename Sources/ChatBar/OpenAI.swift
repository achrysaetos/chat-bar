import Foundation

enum OpenAI {
    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private struct Body: Encodable {
        struct Input: Encodable { let role: String, content: String }
        struct Reasoning: Encodable { let effort: String }
        let model: String
        let reasoning: Reasoning
        let input: [Input]
        let stream = true
        let store = false
    }

    /// `{"error": {"message": ...}}`, the shape of both an HTTP error body and a failed response.
    private struct Failed: Decodable {
        struct Detail: Decodable { let message: String }
        let error: Detail?
    }

    private struct Event: Decodable {
        let type: String
        let delta: String?
        let message: String?
        let response: Failed?
    }

    @MainActor
    static func stream(_ messages: [Message], key: String, model: String, effort: String, onDelta: (String) -> Void) async throws {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!, timeoutInterval: 300)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Body(
            model: model,
            reasoning: Body.Reasoning(effort: effort),
            input: messages.map { Body.Input(role: $0.role.rawValue, content: $0.text) }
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
            let message = (try? JSONDecoder().decode(Failed.self, from: data))?.error?.message
            throw Failure(errorDescription: message ?? "HTTP \(status)")
        }
    }

    @MainActor
    private static func read(_ bytes: URLSession.AsyncBytes, onDelta: (String) -> Void) async throws {
        for try await line in bytes.lines where line.hasPrefix("data: ") {
            guard let event = try? JSONDecoder().decode(Event.self, from: Data(line.dropFirst(6).utf8)) else { continue }
            switch event.type {
            case "response.output_text.delta":
                onDelta(event.delta ?? "")
            case "response.completed", "response.incomplete":
                return
            case "response.failed", "error":
                throw Failure(errorDescription: event.response?.error?.message ?? event.message ?? "Request failed")
            default:
                continue
            }
        }
        throw Failure(errorDescription: "The connection closed before the reply finished.")
    }
}
