import Foundation

struct APIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Client for an EDInbark server (the web UI's address, see api/openapi.yaml)
struct APIClient: Equatable {
    let base: URL

    /// nil unless `string` is an http(s) URL
    init?(base string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host() != nil
        else { return nil }
        base = url
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    func ensembles() async throws -> [DirectoryEnsemble] {
        let (data, response) = try await URLSession.shared.data(from: base.appending(path: "ensembles"))
        try Self.check(response, what: "Ensemble directory")
        return try Self.decoder.decode([DirectoryEnsemble].self, from: data)
    }

    func streamURL(for station: Station) -> URL {
        serviceURL(station).appending(path: "stream.aac")
    }

    /// `md5` makes the URL change with the image, so caches never return an old one
    func slideURL(for station: Station, md5: String) -> URL {
        serviceURL(station).appending(path: "sls").appending(queryItems: [URLQueryItem(name: "v", value: md5)])
    }

    /// Live events of a service (server-sent events). Ends when the connection drops
    func events(for station: Station) -> AsyncThrowingStream<ServerEvent, Error> {
        let url = serviceURL(station).appending(path: "events")
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var request = URLRequest(url: url)
                    request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    // the server sends a keep-alive every 15 s
                    request.timeoutInterval = 60
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    try Self.check(response, what: "Events")

                    var parser = SSEParser()
                    for try await byte in bytes {
                        if let message = parser.feed(byte), let event = Self.decode(message) {
                            continuation.yield(event)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func serviceURL(_ station: Station) -> URL {
        base.appending(components: "api", "v1", "sources", station.host, String(station.port),
                       "services", String(station.sid))
    }

    private static func check(_ response: URLResponse, what: String) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError(message: "\(what): HTTP \(http.statusCode)")
        }
    }

    private static func decode(_ message: SSEMessage) -> ServerEvent? {
        let data = Data(message.data.utf8)
        switch message.event {
        case "status":
            return (try? decoder.decode(SourceStatus.self, from: data)).map(ServerEvent.status)
        case "dl":
            return (try? decoder.decode(DynamicLabel.self, from: data)).map(ServerEvent.dynamicLabel)
        case "sls":
            return (try? decoder.decode(Slide.self, from: data)).map(ServerEvent.slide)
        default:
            // ensemble, stats, future events: not used here
            return nil
        }
    }
}
