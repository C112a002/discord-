final class AccountStore {
    static let shared = AccountStore()

    private let lock = NSLock()
    private var _accounts: [Account] = []

    var accounts: [Account] {
        lock.lock(); defer { lock.unlock() }
        return _accounts
    }
    var count: Int { lock.lock(); defer { lock.unlock() }; return _accounts.count }
    var verifiedCount: Int {
        lock.lock(); defer { lock.unlock() }
        return _accounts.filter { $0.verified == true }.count
    }

    private let url: URL = {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return d.appendingPathComponent("accounts.json")
    }()

    private init() { load() }

    func load() {
        guard let d = try? Data(contentsOf: url) else { return }
        let arr = (try? JSONDecoder().decode([Account].self, from: d)) ?? []
        lock.lock(); _accounts = arr; lock.unlock()
    }

    private func persist() {
        let snap = accounts
        if let d = try? JSONEncoder().encode(snap) { try? d.write(to: url, options: .atomic) }
    }

    @discardableResult
    func importText(_ text: String) -> Int {
        var added = 0

        if let d = text.data(using: .utf8),
           let arr = try? JSONDecoder().decode([Account].self, from: d), !arr.isEmpty {
            lock.lock()
            for a in arr where !a.token.isEmpty { mergeLocked(a); added += 1 }
            lock.unlock()
            persist()
            return added
        }

        for line in text.components(separatedBy: .newlines) {
            let s = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !s.isEmpty, !s.hasPrefix("#") else { continue }
            if s.hasPrefix("{") {
                if let a = parseJSONLine(s) { lock.lock(); mergeLocked(a); lock.unlock(); added += 1 }
                continue
            }
            if let a = parseFlatLine(s) { lock.lock(); mergeLocked(a); lock.unlock(); added += 1 }
        }
        persist()
        return added
    }

    private func parseJSONLine(_ s: String) -> Account? {
        guard let d = s.data(using: .utf8) else { return nil }
        if let a = try? JSONDecoder().decode(Account.self, from: d), !a.token.isEmpty { return a }
        guard let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let t = cleanToken(o["token"] as? String) else { return nil }
        var a = Account()
        a.token = t
        a.email = o["email"] as? String
        a.username = o["username"] as? String
        a.password = o["password"] as? String
        a.userId = o["user_id"] as? String
        a.ua = o["ua"] as? String
        a.superProps = o["super_props"] as? String
        a.proxy = o["proxy"] as? String
        if let u = a.userId, !u.isEmpty { a.id = u }
        return a
    }

    private func parseFlatLine(_ s: String) -> Account? {
        let parts = s.components(separatedBy: ":")
        if parts.count >= 3, let t = cleanToken(parts.last) {
            var a = Account()
            a.token = t
            a.email = parts[0]
            a.password = parts.dropFirst().dropLast().joined(separator: ":")
            return a
        }
        if let t = cleanToken(s) {
            var a = Account()
            a.token = t
            return a
        }
        return nil
    }

    private func cleanToken(_ raw: String?) -> String? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        for p in ["Bearer ", "bearer ", "\""] where s.hasPrefix(p) { s = String(s.dropFirst(p.count)) }
        for suffix in ["\"", ",", ";"] where s.hasSuffix(suffix) { s = String(s.dropLast()) }
        s = s.trimmingCharacters(in: .whitespaces)
        let seg = s.components(separatedBy: ".")
        guard seg.count >= 3, s.count >= 50, s.count <= 220, !s.contains(" "),
              seg.allSatisfy({ $0.count >= 5 }) else { return nil }
        return s
    }

    private func mergeLocked(_ a: Account) {
        if let i = _accounts.firstIndex(where: { $0.token == a.token }) { _accounts[i] = a }
        else { _accounts.append(a) }
    }

    func setVerified(_ id: String, _ v: Bool) {
        lock.lock()
        if let i = _accounts.firstIndex(where: { $0.id == id }) { _accounts[i].verified = v }
        lock.unlock()
        persist()
    }

    func fill(_ id: String, userId: String, username: String) {
        lock.lock()
        if let i = _accounts.firstIndex(where: { $0.id == id }) {
            _accounts[i].userId = userId
            _accounts[i].username = username
        }
        lock.unlock()
        persist()
    }

    func remove(_ id: String) {
        lock.lock(); _accounts.removeAll { $0.id == id }; lock.unlock()
        persist()
    }

    func clear() {
        lock.lock(); _accounts.removeAll(); lock.unlock()
        persist()
    }
}