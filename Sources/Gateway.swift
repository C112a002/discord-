import Foundation

final class Gateway {
    let acc: Account
    var status = "online"
    var customText = ""
    var activity = ""
    var rotate = false

    private var running = false
    private var seq: Int?
    private var connected = false
    private var identified = false
    private var task: URLSessionWebSocketTask?
    private var wsSession: URLSession?
    private var wsDelegate: NetDelegate?
    private var hb: Task<Void, Never>?
    private var rot: Task<Void, Never>?
    private(set) var stateText = "離線"

    init(_ acc: Account) { self.acc = acc }

    func start() {
        if running { return }
        running = true
        Task { [weak self] in await self?.loop() }
    }

    func stop() {
        running = false
        teardown()
        stateText = "已離線"
    }

    func pushPresence() {
        guard running, connected, let t = task else { return }
        Task { [weak self] in await self?.push(task: t) }
    }

    private func loop() async {
        var backoff: Double = 4
        while running {
            let t0 = Date()
            do { try await connectOnce() }
            catch {
                if running { Log.shared.write("WS 斷線 \(acc.label): \(short(error))") }
            }
            teardown()
            if !running { break }
            if Date().timeIntervalSince(t0) > 60 { backoff = 4 }
            let wait = min(backoff, 90) * Double.random(in: 0.85...1.35)
            backoff = min(backoff * 1.7, 90)
            stateText = "重連中"
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        }
        stateText = "已停止"
    }

    private func connectOnce() async throws {
        guard running else { return }
        stateText = "連線中"
        let c = DiscordClient(acc, timeout: 15)
        let (st, obj) = try await c.api("GET", "/gateway")
        c.close()
        guard st == 200,
              let base = (obj as? [String: Any])?["url"] as? String,
              let url = URL(string: base + "/?v=10&encoding=json") else {
            throw ApiError(status: st, msg: "gateway url failed")
        }
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        let px = ProxyConfig.parse(acc.proxy)
        if let px = px { cfg.connectionProxyDictionary = px.dictionary }
        let d = NetDelegate(cfg: px)
        wsDelegate = d
        let s = URLSession(configuration: cfg, delegate: d, delegateQueue: nil)
        wsSession = s
        let t = s.webSocketTask(with: url)
        task = t
        t.resume()

        while running {
            let m = try await t.receive()
            var text = ""
            switch m {
            case .string(let v): text = v
            case .data(let v): text = String(data: v, encoding: .utf8) ?? ""
            @unknown default: break
            }
            guard let data = text.data(using: .utf8),
                  let p = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { continue }
            try await handle(p, task: t)
        }
    }

    private func handle(_ p: [String: Any], task t: URLSessionWebSocketTask) async throws {
        if let s = p["s"] as? Int { seq = s }
        switch p["op"] as? Int ?? -1 {
        case 10:
            let d = p["d"] as? [String: Any] ?? [:]
            let iv = (d["heartbeat_interval"] as? NSNumber)?.doubleValue ?? 41250
            startHeartbeat(iv / 1000.0)
            // HELLO 之後一定要 IDENTIFY，否則連線永遠不會變 READY
            if !identified {
                stateText = "驗證中"
                await identify(task: t)
            }
        case 0:
            let name = p["t"] as? String ?? ""
            if name == "READY" {
                connected = true
                identified = true
                stateText = status
                await push(task: t)
                startRotation()
                Log.shared.write("↑ 上線 \(acc.label) (\(status))")
            }
        case 1:
            await beat(task: t)
        case 7:
            throw ApiError(status: 1000, msg: "reconnect")
        case 9:
            identified = false
            connected = false
            try await Task.sleep(nanoseconds: UInt64(Double.random(in: 1...3) * 1_000_000_000))
            stateText = "驗證中"
            await identify(task: t)
        case 11:
            break
        default:
            break
        }
    }

    private func startHeartbeat(_ sec: Double) {
        hb?.cancel()
        hb = Task { [weak self] in
            guard let self = self else { return }
            var first = true
            while !Task.isCancelled && self.running {
                let wait = first ? sec * Double.random(in: 0.2...0.85) : sec
                first = false
                try? await Task.sleep(nanoseconds: UInt64(max(0.5, wait) * 1_000_000_000))
                if Task.isCancelled { break }
                guard self.running, let t = self.task else { break }
                await self.beat(task: t)
            }
        }
    }

    private func beat(task t: URLSessionWebSocketTask) async {
        let d: Any = seq.map { $0 as Any } ?? NSNull()
        await send(["op": 1, "d": d], task: t)
    }

    private func identify(task t: URLSessionWebSocketTask) async {
        let payload: [String: Any] = ["op": 2, "d": [
            "token": acc.token,
            "capabilities": 30717,
            "properties": props(),
            "compress": false,
            "large_threshold": 100,
            "presence": presence()
        ]]
        await send(payload, task: t)
    }

    private func push(task t: URLSessionWebSocketTask) async {
        await send(["op": 3, "d": presence()], task: t)
    }

    func presence() -> [String: Any] {
        var acts: [[String: Any]] = []
        if !customText.isEmpty {
            acts.append(["name": "Custom Status", "type": 4, "state": customText, "emoji": NSNull()])
        }
        if !activity.isEmpty { acts.append(["name": activity, "type": 0]) }
        return ["since": 0, "activities": acts, "status": status, "afk": false]
    }

    private func props() -> [String: Any] {
        if let sp = acc.superProps, let d = Data(base64Encoded: sp),
           let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] { return o }
        return [
            "os": "Windows", "browser": "Chrome", "device": "", "system_locale": "en-US",
            "browser_user_agent": acc.ua ?? DiscordClient.defaultUA, "browser_version": "131.0.0.0",
            "os_version": "10", "referrer": "", "referring_domain": "",
            "release_channel": "stable", "client_build_number": 380000, "native_build_number": 52000,
            "client_version": "0.0.1", "client_event_source": NSNull()
        ]
    }

    private func startRotation() {
        rot?.cancel()
        guard rotate else { return }
        rot = Task { [weak self] in
            guard let self = self else { return }
            while !Task.isCancelled && self.running {
                try? await Task.sleep(nanoseconds: UInt64(Int.random(in: 45...150)) * 1_000_000_000)
                if Task.isCancelled || !self.running { break }
                self.status = ["online", "online", "idle", "dnd"].randomElement() ?? "online"
                self.stateText = self.status
                if let t = self.task, self.connected { await self.push(task: t) }
            }
        }
    }

    private func send(_ obj: [String: Any], task t: URLSessionWebSocketTask) async {
        guard let d = try? JSONSerialization.data(withJSONObject: obj),
              let s = String(data: d, encoding: .utf8) else { return }
        do { try await t.send(.string(s)) } catch { }
    }

    private func teardown() {
        hb?.cancel(); hb = nil
        rot?.cancel(); rot = nil
        connected = false
        identified = false
        seq = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        wsSession?.invalidateAndCancel()
        wsSession = nil
        wsDelegate = nil
    }

    private func short(_ e: Error) -> String {
        if let a = e as? ApiError { return a.errorDescription ?? "api" }
        let n = e as NSError
        return "\(n.domain) \(n.code) \(String(n.localizedDescription.prefix(60)))"
    }
}

final class IdleManager {
    static let shared = IdleManager()
    private var gws: [String: Gateway] = [:]
    private let lock = NSLock()
    var status = "online"
    var customText = ""
    var activity = ""
    var rotate = true

    func start(_ accs: [Account]) {
        lock.lock()
        for a in accs where gws[a.id] == nil && !a.token.isEmpty {
            let g = Gateway(a)
            g.status = status; g.customText = customText; g.activity = activity; g.rotate = rotate
            gws[a.id] = g
            g.start()
        }
        let n = gws.count
        lock.unlock()
        Log.shared.write("掛機: \(n) 條連線運行中")
    }

    func stopAll() {
        lock.lock()
        let all = Array(gws.values)
        gws.removeAll()
        lock.unlock()
        all.forEach { $0.stop() }
        Log.shared.write("掛機: 全部下線")
    }

    func applySettings() {
        lock.lock()
        let all = Array(gws.values)
        lock.unlock()
        for g in all {
            g.status = status; g.customText = customText; g.activity = activity; g.rotate = rotate
            g.pushPresence()
        }
        Log.shared.write("掛機: 狀態已套用")
    }

    var count: Int { lock.lock(); defer { lock.unlock() }; return gws.count }
}