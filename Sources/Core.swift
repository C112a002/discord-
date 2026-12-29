import Foundation
import UIKit

struct Account: Codable {
    var id: String
    var email: String?
    var password: String?
    var username: String?
    var token: String
    var userId: String?
    var ua: String?
    var superProps: String?
    var proxy: String?
    var ts: Int?
    var verified: Bool?

    enum CodingKeys: String, CodingKey {
        case id, email, password, username, token
        case userId = "user_id", ua, superProps = "super_props", proxy, ts, verified
    }

    init() { id = UUID().uuidString; token = "" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        token = (try? c.decode(String.self, forKey: .token)) ?? ""
        email = Account.str(c, .email)
        password = Account.str(c, .password)
        username = Account.str(c, .username)
        userId = Account.str(c, .userId)
        ua = Account.str(c, .ua)
        superProps = Account.str(c, .superProps)
        proxy = Account.str(c, .proxy)
        verified = try? c.decode(Bool.self, forKey: .verified)
        if let t = try? c.decode(Int.self, forKey: .ts) { ts = t }
        else if let d = try? c.decode(Double.self, forKey: .ts) { ts = Int(d) }
        else { ts = nil }
        if let i = Account.str(c, .id), !i.isEmpty { id = i }
        else if let u = userId, !u.isEmpty { id = u }
        else { id = email ?? UUID().uuidString }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(token, forKey: .token)
        try c.encodeIfPresent(email, forKey: .email)
        try c.encodeIfPresent(password, forKey: .password)
        try c.encodeIfPresent(username, forKey: .username)
        try c.encodeIfPresent(userId, forKey: .userId)
        try c.encodeIfPresent(ua, forKey: .ua)
        try c.encodeIfPresent(superProps, forKey: .superProps)
        try c.encodeIfPresent(proxy, forKey: .proxy)
        try c.encodeIfPresent(ts, forKey: .ts)
        try c.encodeIfPresent(verified, forKey: .verified)
    }

    private static func str(_ c: KeyedDecodingContainer<CodingKeys>, _ k: CodingKeys) -> String? {
        if let s = try? c.decode(String.self, forKey: k) { return s }
        if let i = try? c.decode(Int64.self, forKey: k) { return String(i) }
        return nil
    }

    var label: String { username ?? email ?? String(token.prefix(10)) }
}

final class AccountStore {
    static let shared = AccountStore()
    private(set) var accounts: [Account] = []
    private let url: URL = {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return d.appendingPathComponent("accounts.json")
    }()

    private init() { load() }

    func load() {
        guard let d = try? Data(contentsOf: url) else { return }
        accounts = (try? JSONDecoder().decode([Account].self, from: d)) ?? []
    }

    func save() {
        if let d = try? JSONEncoder().encode(accounts) { try? d.write(to: url, options: .atomic) }
    }

    @discardableResult
    func importText(_ text: String) -> Int {
        var added = 0
        if let d = text.data(using: .utf8),
           let arr = try? JSONDecoder().decode([Account].self, from: d), !arr.isEmpty {
            for a in arr where !a.token.isEmpty { merge(a); added += 1 }
            save(); return added
        }
        for line in text.components(separatedBy: .newlines) {
            let s = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard s.hasPrefix("{"), let d = s.data(using: .utf8) else { continue }
            if let a = try? JSONDecoder().decode(Account.self, from: d), !a.token.isEmpty {
                merge(a); added += 1
            } else if let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
                      let t = o["token"] as? String, !t.isEmpty {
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
                merge(a); added += 1
            }
        }
        save(); return added
    }

    private func merge(_ a: Account) {
        if let i = accounts.firstIndex(where: { $0.token == a.token }) { accounts[i] = a }
        else { accounts.append(a) }
    }

    func clear() { accounts.removeAll(); save() }
}

enum Nonce {
    static func hex(_ n: Int) -> String {
        var s = ""
        for _ in 0..<n { s += String(format: "%02x", UInt8.random(in: 0...255)) }
        return s
    }
}

final class Log {
    static let shared = Log()
    let didChange = Notification.Name("bulkops.log")

    private let lock = NSLock()
    private var store: [String] = []

    private static let fmtLock = NSLock()
    private static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var lines: [String] {
        lock.lock(); defer { lock.unlock() }
        return store
    }

    private static func stamp() -> String {
        fmtLock.lock(); defer { fmtLock.unlock() }
        return fmt.string(from: Date())
    }

    func write(_ s: String) {
        let line = "[\(Log.stamp())] \(s)"
        lock.lock()
        store.append(line)
        if store.count > 3000 { store.removeFirst(store.count - 3000) }
        lock.unlock()
        print(line)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            NotificationCenter.default.post(name: self.didChange, object: nil)
        }
    }

    func clear() {
        lock.lock()
        store.removeAll()
        lock.unlock()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            NotificationCenter.default.post(name: self.didChange, object: nil)
        }
    }
}

actor Counter { private(set) var n = 0; func inc() { n += 1 } }

actor Gate {
    private var value: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []
    init(_ v: Int) { value = max(1, v) }
    func wait() async {
        if value > 0 { value -= 1; return }
        await withCheckedContinuation { c in waiters.append(c) }
    }
    func signal() {
        if waiters.isEmpty { value += 1 } else { waiters.removeFirst().resume() }
    }
}

enum Runner {
    static func run<T>(_ items: [T], concurrency: Int, delay: ClosedRange<Double> = 0...0,
                       _ work: @escaping (T, Int) async -> Void) async {
        let gate = Gate(concurrency)
        await withTaskGroup(of: Void.self) { group in
            for (i, item) in items.enumerated() {
                group.addTask {
                    await gate.wait()
                    await work(item, i)
                    await gate.signal()
                    if delay.upperBound > 0 {
                        let d = Double.random(in: delay)
                        try? await Task.sleep(nanoseconds: UInt64(max(0, d) * 1_000_000_000))
                    }
                }
            }
        }
    }
}