import UIKit
import PhotosUI
import UniformTypeIdentifiers

final class TabsVC: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        let a = UINavigationController(rootViewController: AccountsVC())
        a.tabBarItem = UITabBarItem(title: "帳號", image: UIImage(systemName: "person.2.fill"), tag: 0)
        let o = UINavigationController(rootViewController: OpsVC())
        o.tabBarItem = UITabBarItem(title: "操作", image: UIImage(systemName: "bolt.fill"), tag: 1)
        let l = UINavigationController(rootViewController: LogVC())
        l.tabBarItem = UITabBarItem(title: "日誌", image: UIImage(systemName: "terminal.fill"), tag: 2)
        viewControllers = [a, o, l]
        let bg = UIColor(white: 0.06, alpha: 1)
        let tp = UITabBarAppearance(); tp.configureWithOpaqueBackground(); tp.backgroundColor = bg
        tabBar.standardAppearance = tp; tabBar.scrollEdgeAppearance = tp
        let np = UINavigationBarAppearance(); np.configureWithOpaqueBackground(); np.backgroundColor = bg
        np.titleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = np
        UINavigationBar.appearance().scrollEdgeAppearance = np
    }
}

final class AccountsVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .insetGrouped)
    private var accs: [Account] { AccountStore.shared.accounts }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.04, alpha: 1)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "匯入", style: .done, target: self, action: #selector(importTapped))
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "清空", style: .plain, target: self, action: #selector(clearTapped))
        table.dataSource = self; table.delegate = self
        table.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        table.backgroundColor = .clear
        table.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        title = "帳號 \(accs.count)"
        table.reloadData()
    }

    func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int { accs.count }

    func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = tv.dequeueReusableCell(withIdentifier: "c", for: ip)
        let a = accs[ip.row]
        var cfg = UIListContentConfiguration.subtitleCell()
        cfg.text = "\(ip.row + 1). \(a.username ?? "-")  \(a.email ?? "")"
        cfg.secondaryText = "\(a.userId ?? "?")  ·  \(a.proxy ?? "direct")"
        cfg.textProperties.font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        cfg.secondaryTextProperties.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        cfg.secondaryTextProperties.color = .secondaryLabel
        c.contentConfiguration = cfg
        c.selectionStyle = .none
        c.backgroundColor = UIColor(white: 0.09, alpha: 1)
        return c
    }

    @objc func importTapped() { navigationController?.pushViewController(ImportVC(), animated: true) }

    @objc func clearTapped() {
        let al = UIAlertController(title: "清空 App 內帳號？", message: "原始 jsonl 檔不受影響", preferredStyle: .alert)
        al.addAction(UIAlertAction(title: "取消", style: .cancel))
        al.addAction(UIAlertAction(title: "清空", style: .destructive) { _ in
            AccountStore.shared.clear()
            self.table.reloadData()
            self.title = "帳號 0"
        })
        present(al, animated: true)
    }
}

final class ImportVC: UIViewController, UIDocumentPickerDelegate {
    private let tv = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "匯入 jsonl"
        view.backgroundColor = UIColor(white: 0.04, alpha: 1)
        tv.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
        tv.textColor = .label
        tv.backgroundColor = UIColor(white: 0.1, alpha: 1)
        tv.layer.cornerRadius = 12
        tv.autocorrectionType = .no
        tv.autocapitalizationType = .none
        tv.translatesAutoresizingMaskIntoConstraints = false

        let paste = UIButton(type: .system); paste.setTitle("貼上剪貼簿", for: .normal)
        paste.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)
        let file = UIButton(type: .system); file.setTitle("揀檔案", for: .normal)
        file.addTarget(self, action: #selector(fileTapped), for: .touchUpInside)
        let go = UIButton(type: .system); go.setTitle("匯入", for: .normal)
        go.addTarget(self, action: #selector(doImport), for: .touchUpInside)
        let bar = UIStackView(arrangedSubviews: [paste, file, UIView(), go])
        bar.axis = .horizontal; bar.spacing = 20
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar); view.addSubview(tv)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            tv.topAnchor.constraint(equalTo: bar.bottomAnchor, constant: 8),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tv.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    @objc func pasteTapped() { tv.text = UIPasteboard.general.string ?? "" }

    @objc func fileTapped() {
        var types: [UTType] = [.json, .plainText, .data]
        if let jl = UTType(filenameExtension: "jsonl") { types.insert(jl, at: 0) }
        let p = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        p.delegate = self
        present(p, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let u = urls.first else { return }
        let scoped = u.startAccessingSecurityScopedResource()
        defer { if scoped { u.stopAccessingSecurityScopedResource() } }
        if let d = try? Data(contentsOf: u), let s = String(data: d, encoding: .utf8) {
            tv.text = (tv.text ?? "") + "\n" + s
        }
    }

    @objc func doImport() {
        let n = AccountStore.shared.importText(tv.text ?? "")
        let al = UIAlertController(title: "匯入 \(n) 個",
                                   message: "目前共 \(AccountStore.shared.accounts.count) 個帳號",
                                   preferredStyle: .alert)
        al.addAction(UIAlertAction(title: "好", style: .default) { _ in
            self.navigationController?.popViewController(animated: true)
        })
        present(al, animated: true)
    }
}

final class OpsVC: UIViewController, PHPickerViewControllerDelegate {
    private let scroll = UIScrollView()
    private let stack = UIStackView()

    private let inviteTV = UITextView()
    private let joinDelay = UIStepper()
    private let joinDelayLabel = UILabel()
    private let joinConc = UIStepper()
    private let joinConcLabel = UILabel()

    private var pickedImages: [Data] = []
    private let imgLabel = UILabel()
    private let renameSwitch = UISwitch()
    private let imgConc = UIStepper()
    private let imgConcLabel = UILabel()

    private let statusSeg = UISegmentedControl(items: ["online", "idle", "dnd"])
    private let customTF = UITextField()
    private let actTF = UITextField()
    private let rotSwitch = UISwitch()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "批次操作"
        view.backgroundColor = UIColor(white: 0.04, alpha: 1)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -30)
        ])
        let tap = UITapGestureRecognizer(target: self, action: #selector(closeKeyboard))
        tap.cancelsTouchesInView = false
        scroll.addGestureRecognizer(tap)
        buildJoin()
        buildAvatar()
        buildIdle()
    }

    // MARK: builders

    private func header(_ t: String) -> UILabel {
        let l = UILabel(); l.text = t
        l.font = .systemFont(ofSize: 19, weight: .heavy); l.textColor = .white
        return l
    }
    private func hint(_ t: String) -> UILabel {
        let l = UILabel(); l.text = t; l.numberOfLines = 0
        l.font = .systemFont(ofSize: 12); l.textColor = .secondaryLabel
        return l
    }
    private func spacer(_ h: CGFloat) -> UIView {
        let v = UIView(); v.heightAnchor.constraint(equalToConstant: h).isActive = true; return v
    }
    private func row(_ title: String, _ control: UIView, _ value: UILabel) -> UIView {
        let l = UILabel(); l.text = title
        l.font = .systemFont(ofSize: 14); l.textColor = .label
        value.font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        value.textColor = .systemTeal
        let s = UIStackView(arrangedSubviews: [l, control, value])
        s.axis = .horizontal; s.spacing = 10; s.alignment = .center
        return s
    }
    private func button(_ title: String, _ sel: Selector) -> UIButton {
        var cfg = UIButton.Configuration.filled()
        cfg.title = title
        cfg.baseBackgroundColor = UIColor(red: 0.98, green: 0.20, blue: 0.30, alpha: 1)
        cfg.cornerStyle = .large
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        let b = UIButton(configuration: cfg)
        b.addTarget(self, action: sel, for: .touchUpInside)
        return b
    }

    private func buildJoin() {
        stack.addArrangedSubview(header("① 大量入群"))
        inviteTV.backgroundColor = UIColor(white: 0.1, alpha: 1)
        inviteTV.textColor = .label
        inviteTV.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        inviteTV.layer.cornerRadius = 10
        inviteTV.autocorrectionType = .no
        inviteTV.autocapitalizationType = .none
        inviteTV.heightAnchor.constraint(equalToConstant: 84).isActive = true
        stack.addArrangedSubview(inviteTV)
        stack.addArrangedSubview(hint("每行一個邀請碼或 discord.gg/xxx；多個會輪流分給帳號"))
        joinDelay.minimumValue = 0; joinDelay.maximumValue = 15; joinDelay.stepValue = 0.5; joinDelay.value = 2
        joinDelay.addTarget(self, action: #selector(stepChanged), for: .valueChanged)
        joinDelayLabel.text = "每位間隔 2.0s"
        joinConc.minimumValue = 1; joinConc.maximumValue = 30; joinConc.stepValue = 1; joinConc.value = 4
        joinConc.addTarget(self, action: #selector(stepChanged), for: .valueChanged)
        joinConcLabel.text = "併發 4"
        stack.addArrangedSubview(row("每位間隔", joinDelay, joinDelayLabel))
        stack.addArrangedSubview(row("同時進行", joinConc, joinConcLabel))
        stack.addArrangedSubview(button("開始入群", #selector(joinTapped)))
    }

    private func buildAvatar() {
        stack.addArrangedSubview(spacer(12))
        stack.addArrangedSubview(header("② 批次換頭像"))
        imgLabel.text = "未選圖片"; imgLabel.font = .systemFont(ofSize: 13); imgLabel.textColor = .secondaryLabel
        stack.addArrangedSubview(button("選圖片（可多選）", #selector(pickImages)))
        stack.addArrangedSubview(imgLabel)
        renameSwitch.isOn = true
        stack.addArrangedSubview(row("同時改顯示名", renameSwitch, UILabel()))
        imgConc.minimumValue = 1; imgConc.maximumValue = 20; imgConc.stepValue = 1; imgConc.value = 3
        imgConc.addTarget(self, action: #selector(stepChanged), for: .valueChanged)
        imgConcLabel.text = "併發 3"
        stack.addArrangedSubview(row("同時進行", imgConc, imgConcLabel))
        stack.addArrangedSubview(button("開始換頭像", #selector(avatarTapped)))
    }

    private func buildIdle() {
        stack.addArrangedSubview(spacer(12))
        stack.addArrangedSubview(header("③ 掛機（Gateway 常駐）"))
        statusSeg.selectedSegmentIndex = 0
        statusSeg.selectedSegmentTintColor = UIColor(red: 0.98, green: 0.20, blue: 0.30, alpha: 1)
        statusSeg.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        stack.addArrangedSubview(statusSeg)
        styleTF(customTF, "自訂狀態文字（可留空）")
        styleTF(actTF, "活動名 Playing: xxx（可留空）")
        stack.addArrangedSubview(customTF)
        stack.addArrangedSubview(actTF)
        rotSwitch.isOn = true
        stack.addArrangedSubview(row("隨機切 online/idle/dnd", rotSwitch, UILabel()))
        let h = UIStackView(arrangedSubviews: [button("全部上線", #selector(idleStart)),
                                               button("全部下線", #selector(idleStop)),
                                               button("套用狀態", #selector(idleApply))])
        h.axis = .horizontal; h.spacing = 8; h.distribution = .fillEqually
        stack.addArrangedSubview(h)
        stack.addArrangedSubview(hint("上線時會開一條靜音音訊保住 App，切去背景都唔會斷（狀態欄會有播放圖示）。令牌失效／被鎖嘅帳號會自動停喺重連循環。"))
    }

    private func styleTF(_ tf: UITextField, _ ph: String) {
        tf.placeholder = ph
        tf.backgroundColor = UIColor(white: 0.1, alpha: 1)
        tf.textColor = .label
        tf.font = .systemFont(ofSize: 14)
        tf.layer.cornerRadius = 10
        tf.autocorrectionType = .no
        tf.autocapitalizationType = .none
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        tf.leftViewMode = .always
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.heightAnchor.constraint(equalToConstant: 42).isActive = true
    }

    @objc func closeKeyboard() { view.endEditing(true) }

    @objc func stepChanged() {
        joinDelayLabel.text = String(format: "每位間隔 %.1fs", joinDelay.value)
        joinConcLabel.text = "併發 \(Int(joinConc.value))"
        imgConcLabel.text = "併發 \(Int(imgConc.value))"
    }

    private func toast(_ s: String) {
        let a = UIAlertController(title: nil, message: s, preferredStyle: .alert)
        present(a, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { a.dismiss(animated: true) }
    }

    // MARK: 入群

    @objc func joinTapped() {
        let raw = (inviteTV.text ?? "").components(separatedBy: .whitespacesAndNewlines)
        let codes = raw.map { JoinOp.code($0) }.filter { !$0.isEmpty }
        guard !codes.isEmpty else { toast("先貼邀請碼"); return }
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast("先去「帳號」頁匯入 jsonl"); return }
        let conc = max(1, Int(joinConc.value))
        let gap = joinDelay.value
        let ok = Counter(), bad = Counter()
        Log.shared.write("入群開始: \(list.count) 個帳號 / \(codes.count) 個邀請")
        Task.detached {
            await Runner.run(list, concurrency: conc, delay: 0...gap) { acc, i in
                let c = codes[i % codes.count]
                do {
                    let gid = try await JoinOp.run(acc: acc, invite: c)
                    await ok.inc()
                    Log.shared.write("✓ 入群 \(acc.label) → \(c) guild=\(gid)")
                } catch {
                    await bad.inc()
                    Log.shared.write("✗ 入群 \(acc.label) → \(c): \(error.localizedDescription)")
                }
            }
            Log.shared.write("入群完成: 成功 \(await ok.n) / 失敗 \(await bad.n)")
        }
    }

    // MARK: 頭像

    @objc func pickImages() {
        var cfg = PHPickerConfiguration()
        cfg.selectionLimit = 0
        cfg.filter = .images
        let p = PHPickerViewController(configuration: cfg)
        p.delegate = self
        present(p, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }
        let lock = NSLock()
        var out: [Data] = []
        let group = DispatchGroup()
        for r in results {
            group.enter()
            r.itemProvider.loadDataRepresentation(forTypeIdentifier: "public.image") { data, _ in
                if let data = data, let img = UIImage(data: data), let j = AvatarOp.jpeg(img) {
                    lock.lock(); out.append(j); lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            self.pickedImages = out
            self.imgLabel.text = "已選 \(out.count) 張（已轉 256×256 jpeg）"
        }
    }

    @objc func avatarTapped() {
        let imgs = pickedImages
        guard !imgs.isEmpty else { toast("先選圖片"); return }
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast("先去「帳號」頁匯入 jsonl"); return }
        let conc = max(1, Int(imgConc.value))
        let doRename = renameSwitch.isOn
        let ok = Counter(), bad = Counter()
        Log.shared.write("換頭像開始: \(list.count) 帳號 / \(imgs.count) 圖")
        Task.detached {
            await Runner.run(list, concurrency: conc, delay: 0.4...1.2) { acc, _ in
                guard let jpeg = imgs.randomElement() else { return }
                let name = doRename ? NameGen.random() : nil
                do {
                    let u = try await AvatarOp.apply(acc: acc, jpeg: jpeg, globalName: name)
                    await ok.inc()
                    Log.shared.write("✓ 頭像 \(acc.label) → \(u)\(name.map { " (" + $0 + ")" } ?? "")")
                } catch {
                    await bad.inc()
                    Log.shared.write("✗ 頭像 \(acc.label): \(error.localizedDescription)")
                }
            }
            Log.shared.write("換頭像完成: 成功 \(await ok.n) / 失敗 \(await bad.n)")
        }
    }

    // MARK: 掛機

    @objc func idleStart() {
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast("先去「帳號」頁匯入 jsonl"); return }
        let m = IdleManager.shared
        m.status = ["online", "idle", "dnd"][max(0, statusSeg.selectedSegmentIndex)]
        m.customText = customTF.text ?? ""
        m.activity = actTF.text ?? ""
        m.rotate = rotSwitch.isOn
        m.start(list)
        IdleAudio.shared.start()
        IdleAudio.shared.refresh()
    }

    @objc func idleStop() {
        IdleManager.shared.stopAll()
        IdleAudio.shared.stop()
    }

    @objc func idleApply() {
        let m = IdleManager.shared
        m.status = ["online", "idle", "dnd"][max(0, statusSeg.selectedSegmentIndex)]
        m.customText = customTF.text ?? ""
        m.activity = actTF.text ?? ""
        m.rotate = rotSwitch.isOn
        m.applySettings()
    }
}

final class LogVC: UIViewController {
    private let tv = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "日誌"
        view.backgroundColor = UIColor(white: 0.04, alpha: 1)
        tv.isEditable = false
        tv.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
        tv.textColor = UIColor(white: 0.88, alpha: 1)
        tv.backgroundColor = UIColor(white: 0.08, alpha: 1)
        tv.layer.cornerRadius = 10
        tv.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            tv.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "清空", style: .plain, target: self, action: #selector(clearAll))
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "分享", style: .plain, target: self, action: #selector(share))
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Log.shared.didChange, object: nil)
        refresh()
    }

    @objc func refresh() {
        tv.text = Log.shared.lines.joined(separator: "\n")
        let n = (tv.text ?? "").count
        if n > 0 { tv.scrollRangeToVisible(NSRange(location: n - 1, length: 1)) }
    }

    @objc func clearAll() {
        Log.shared.clear()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.refresh() }
    }

    @objc func share(_ sender: UIBarButtonItem) {
        let vc = UIActivityViewController(activityItems: [tv.text ?? ""], applicationActivities: nil)
        present(vc, animated: true)
    }
}
