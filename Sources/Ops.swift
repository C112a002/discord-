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
                    onEach: @escaping @MainActor () -> Void = {}) async {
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
            await onEach()
        }
        Log.shared.write("檢查完成: 有效 \(AccountStore.shared.verifiedCount) / 共 \(AccountStore.shared.count)")
    }
}