import Foundation

struct ProxyConfig {
    var host: String
    var port: Int
    var user: String?
    var pass: String?
    var socks: Bool

    static func parse(_ raw: String?) -> ProxyConfig? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        let lower = s.lowercased()
        let isSocks = lower.hasPrefix("socks")
        if !s.contains("://") { s = "http://" + s }
        guard let u = URLComponents(string: s), let h = u.host, !h.isEmpty else { return nil }
        return ProxyConfig(host: h, port: u.port ?? (isSocks ? 1080 : 8080),
                           user: u.user?.removingPercentEncoding,
                           pass: u.password?.removingPercentEncoding,
                           socks: isSocks || (u.scheme?.lowercased().hasPrefix("socks") ?? false))
    }

    var dictionary: [AnyHashable: Any] {
        if socks { return ["SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port] }
        return ["HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
                "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port]
    }
}

final class NetDelegate: NSObject, URLSessionDelegate {
    let cfg: ProxyConfig?
    init(cfg: ProxyConfig?) { self.cfg = cfg }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        resolve(challenge, completionHandler)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        resolve(challenge, completionHandler)
    }
    private func resolve(_ ch: URLAuthenticationChallenge,
                         _ done: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let m = ch.protectionSpace.authenticationMethod
        if let cfg = cfg, let u = cfg.user, let p = cfg.pass,
           m == NSURLAuthenticationMethodHTTPBasic || m == NSURLAuthenticationMethodHTTPDigest || m.contains("Proxy") {
            done(.useCredential, URLCredential(user: u, password: p, persistence: .forSession))
        } else {
            done(.performDefaultHandling, nil)
        }
    }
}

struct ApiError: LocalizedError {
    let status: Int
    let msg: String
    var errorDescription: String? { msg.isEmpty ? "HTTP \(status)" : "\(status) \(msg)" }
}

final class DiscordClient {
    static let defaultUA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    let acc: Account
    private let session: URLSession
    private let delegate: NetDelegate

    init(_ acc: Account, timeout: TimeInterval = 25) {
        self.acc = acc
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeout
        cfg.timeoutIntervalForResource = 60
        let px = ProxyConfig.parse(acc.proxy)
        if let px = px { cfg.connectionProxyDictionary = px.dictionary }
        let d = NetDelegate(cfg: px)
        delegate = d
        session = URLSession(configuration: cfg, delegate: d, delegateQueue: nil)
    }

    func close() { session.finishTasksAndInvalidate() }

    var headers: [String: String] {
        var h: [String: String] = [
            "authorization": acc.token,
            "user-agent": acc.ua ?? DiscordClient.defaultUA,
            "accept-language": "en-US,en;q=0.9",
            "origin": "https://discord.com",
            "referer": "https://discord.com/channels/@me",
            "x-discord-locale": "en-US",
            "x-debug-options": "bugReporterEnabled"
        ]
        if let sp = acc.superProps, !sp.isEmpty { h["x-super-properties"] = sp }
        return h
    }

    func api(_ method: String, _ path: String, json: [String: Any]? = nil,
             query: [String: String] = [:]) async throws -> (Int, Any?) {
        var attempt = 0
        while true {
            guard var comps = URLComponents(string: "https://discord.com/api/v10" + path) else {
                throw ApiError(status: 0, msg: "bad url")
            }
            if !query.isEmpty { comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
            guard let url = comps.url else { throw ApiError(status: 0, msg: "bad url") }
            var req = URLRequest(url: url)
            req.httpMethod = method
            for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
            if let json = json {
                req.httpBody = try JSONSerialization.data(withJSONObject: json)
                req.setValue("application/json", forHTTPHeaderField: "content-type")
            }
            let (data, resp) = try await session.data(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            if status == 429 && attempt < 3 {
                let ra = ((obj as? [String: Any])?["retry_after"] as? NSNumber)?.doubleValue ?? 2.5
                try await Task.sleep(nanoseconds: UInt64((ra + 0.4) * 1_000_000_000))
                attempt += 1
                continue
            }
            return (status, obj)
        }
    }

    static func errMsg(_ obj: Any?) -> String {
        guard let d = obj as? [String: Any] else { return "" }
        var parts: [String] = []
        if let m = d["message"] as? String { parts.append(m) }
        if let e = d["errors"] as? [String: Any] {
            for (_, v) in e {
                guard let vv = v as? [String: Any] else { continue }
                if let arr = vv["_errors"] as? [[String: Any]] {
                    for a in arr { if let m = a["message"] as? String { parts.append(m) } }
                }
            }
        }
        if let code = d["code"] as? Int { parts.append("code=\(code)") }
        return parts.joined(separator: " | ")
    }
}
