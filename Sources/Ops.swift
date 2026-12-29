import UIKit

enum JoinOp {
    static func code(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let q = s.firstIndex(of: "?") { s = String(s[..<q]) }
        let parts = s.components(separatedBy: "/").filter { !$0.isEmpty }
        if let last = parts.last, parts.count >= 2 { return last }
        return s
    }

    static func run(acc: Account, invite: String) async throws -> String {
        let c = DiscordClient(acc)
        defer { c.close() }
        let body: [String: Any] = ["session_id": Nonce.hex(16), "location": "Join Guild", "captcha_key": NSNull()]
        let (st, obj) = try await c.api("POST", "/invites/\(invite)", json: body)
        if st == 200 {
            let g = (obj as? [String: Any])?["guild"] as? [String: Any]
            return (g?["id"] as? String) ?? "ok"
        }
        throw ApiError(status: st, msg: DiscordClient.errMsg(obj))
    }
}

enum AvatarOp {
    static func jpeg(_ img: UIImage, side: CGFloat = 256, q: CGFloat = 0.86) -> Data? {
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1
        fmt.opaque = true
        let r = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: fmt)
        let out = r.image { _ in
            let w = img.size.width, h = img.size.height
            let s = max(side / max(w, 1), side / max(h, 1))
            let nw = w * s, nh = h * s
            img.draw(in: CGRect(x: (side - nw) / 2, y: (side - nh) / 2, width: nw, height: nh))
        }
        return out.jpegData(compressionQuality: q)
    }

    static func apply(acc: Account, jpeg: Data, globalName: String? = nil) async throws -> String {
        let c = DiscordClient(acc)
        defer { c.close() }
        var body: [String: Any] = ["avatar": "data:image/jpeg;base64," + jpeg.base64EncodedString()]
        if let g = globalName, !g.isEmpty { body["global_name"] = g }
        let (st, obj) = try await c.api("PATCH", "/users/@me", json: body)
        if st == 200 { return ((obj as? [String: Any])?["username"] as? String) ?? acc.label }
        throw ApiError(status: st, msg: DiscordClient.errMsg(obj))
    }
}

enum NameGen {
    static let a = ["あや", "かの", "りん", "みお", "ゆい", "そら", "はる", "なつ", "こは", "まい",
                    "Kazu", "Neko", "Rei", "Aki", "Sora", "Yuu", "Hina", "Riku", "Yuna", "Teto"]
    static let b = ["ramen", "neko", "mochi", "sora", "kaze", "mori", "hoshi", "tsuki",
                    "sakura", "yume", "cloud", "drift", "pixel", "lumen", "nova"]
    static func random() -> String {
        let n = Int.random(in: 10...999)
        return a.randomElement()! + (Bool.random() ? b.randomElement()! : "") + String(n)
    }
}

enum TokenOp {
    struct Me { let id: String; let name: String }

    static func check(_ acc: Account) async throws -> Me {
        let c = DiscordClient(acc, timeout: 15)
        defer { c.close() }
        let (st, obj) = try await c.api("GET", "/users/@me")
        guard st == 200, let o = obj as? [String: Any], let id = o["id"] as? String else {
            throw ApiError(status: st, msg: DiscordClient.errMsg(obj))
        }
        let name = (o["global_name"] as? String) ?? (o["username"] as? String) ?? id
        return Me(id: id, name: name)
    }
}

enum Checker {
    static func run(_ list: [Account], concurrency: Int = 4,
                    onEach: (@MainActor () -> Void)? = nil) async {
        guard !list.isEmpty else { return }
        await Runner.run(list, concurrency: concurrency, delay: 0.15...0.5) { acc, _ in
            do {
                let me = try await TokenOp.check(acc)
                AccountStore.shared.fill(acc.id, userId: me.id, username: me.name)
                AccountStore.shared.setVerified(acc.id, true)
                Log.shared.write("✓ 驗證 \(me.name)")
            } catch {
                AccountStore.shared.setVerified(acc.id, false)
                Log.shared.write("✗ 驗證失敗 \(acc.label): \(error.localizedDescription)")
            }
            await onEach?()
        }
        Log.shared.write("檢查完成: 有效 \(AccountStore.shared.verifiedCount) / 共 \(AccountStore.shared.count)")
    }
}