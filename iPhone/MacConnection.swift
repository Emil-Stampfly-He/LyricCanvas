import Foundation

struct MacState: Decodable {
    let title, artist, album, before, line, after, font, color, cover: String
    let duration, position: Double
    let playing: Bool
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Only the temporary, private IPv4 endpoints advertised by the Mac app are accepted.
/// Credentials stay in memory. Never load the HTML from a scanned URL.
struct MacConnection {
    enum Command: String { case previous, toggle, next }
    enum Failure: Error { case expired, unavailable }
    private let base: URL
    private static let http: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.timeoutIntervalForRequest = 3
        config.timeoutIntervalForResource = 6
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }()

    init?(_ input: String, testLoopback: Bool = false) {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: value), let host = parts.host,
              let port = parts.port, (1...65535).contains(port),
              let uuid = UUID(uuidString: String(parts.path.dropFirst().dropLast())),
              value.lowercased() == "http://\(host):\(port)/\(uuid.uuidString.lowercased())/",
              let url = parts.url else { return nil }
        let bytes = host.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard bytes.count == 4, bytes.map({String($0)}).joined(separator: ".") == host else { return nil }
        guard bytes[0] == 10 || (bytes[0] == 192 && bytes[1] == 168)
            || (bytes[0] == 172 && (16...31).contains(bytes[1]))
            || (testLoopback && host == "127.0.0.1") else { return nil }
        base = url
    }

    private func request(_ path: String, post: Bool = false, limit: Int) async throws -> Data {
        var req = URLRequest(url: base.appendingPathComponent(path))
        if post {
            req.httpMethod = "POST"
            req.setValue("control", forHTTPHeaderField: "X-Lyric-Canvas")
        }
        let (bytes, response) = try await Self.http.bytes(for: req)
        guard let result = response as? HTTPURLResponse else { throw Failure.unavailable }
        if result.statusCode == 404 { throw Failure.expired }
        guard result.statusCode == 200, response.expectedContentLength <= limit else { throw Failure.unavailable }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw Failure.unavailable }
            data.append(byte)
        }
        return data
    }

    func state() async throws -> MacState {
        let data = try await request("state", limit: 128_000)
        return try JSONDecoder().decode(MacState.self, from: data)
    }
    func cover(_ path: String) async throws -> Data {
        guard path.range(of: "^cover/[0-9a-f]{24}$", options: .regularExpression) != nil else { throw Failure.unavailable }
        return try await request(path, limit: 600_000)
    }
    func send(_ command: Command) async throws {
        _ = try await request(command.rawValue, post: true, limit: 0)
    }
}
