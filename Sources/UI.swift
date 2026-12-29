import UIKit
import PhotosUI
import UniformTypeIdentifiers

enum Skin {
    static let bg = UIColor(white: 0.04, alpha: 1)
    static let card = UIColor(white: 0.10, alpha: 1)
    static let field = UIColor(white: 0.16, alpha: 1)
    static let accent = UIColor(red: 0.98, green: 0.20, blue: 0.30, alpha: 1)
    static let good = UIColor(red: 0.24, green: 0.80, blue: 0.45, alpha: 1)
    static let bad = UIColor(red: 0.95, green: 0.36, blue: 0.36, alpha: 1)
    static let dim = UIColor(white: 0.42, alpha: 1)
}

func lbl(_ t: String, _ size: CGFloat, _ weight: UIFont.Weight, _ color: UIColor = .label) -> UILabel {
    let l = UILabel()
    l.text = t
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    l.numberOfLines = 0
    return l
}

func primaryButton(_ t: String, _ sel: Selector, _ target: Any) -> UIButton {
    var c = UIButton.Configuration.filled()
    c.title = t
    c.baseBackgroundColor = Skin.accent
    c.baseForegroundColor = .white
    c.cornerStyle = .large
    c.contentInsets = .init(top: 13, leading: 14, bottom: 13, trailing: 14)
    let b = UIButton(configuration: c)
    b.addTarget(target, action: sel, for: .touchUpInside)
    return b
}

func ghostButton(_ t: String, _ sel: Selector, _ target: Any) -> UIButton {
    var c = UIButton.Configuration.gray()
    c.title = t
    c.baseBackgroundColor = Skin.field
    c.baseForegroundColor = .white
    c.cornerStyle = .large
    c.contentInsets = .init(top: 11, leading: 12, bottom: 11, trailing: 12)
    let b = UIButton(configuration: c)
    b.addTarget(target, action: sel, for: .touchUpInside)
    return b
}

func toast(_ vc: UIViewController, _ s: String) {
    let a = UIAlertController(title: nil, message: s, preferredStyle: .alert)
    vc.present(a, animated: true)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { a.dismiss(animated: true) }
}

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
        let tp = UITabBarAppearance()
        tp.configureWithOpaqueBackground()
        tp.backgroundColor = bg
        tabBar.standardAppearance = tp
        tabBar.scrollEdgeAppearance = tp
        let np = UINavigationBarAppearance()
        np.configureWithOpaqueBackground()
        np.backgroundColor = bg
        np.titleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = np
        UINavigationBar.appearance().scrollEdgeAppearance = np
    }
}

// MARK: - 帳號

final class AccountCell: UITableViewCell {
    private let dot = UIView()
    private let name = UILabel()
    private let sub = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Skin.card
        selectionStyle = .none
        dot.layer.cornerRadius = 5
        dot.translatesAutoresizingMaskIntoConstraints = false
        name.font = .systemFont(ofSize: 14, weight: .semibold)
        name.textColor = .white
        sub.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        sub.textColor = .secondaryLabel
        let st = UIStackView(arrangedSubviews: [name, sub])
        st.axis = .vertical
        st.spacing = 3
        st.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(dot)
        contentView.addSubview(st)
        NSLayoutConstraint.activate([
            dot.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            dot.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 10),
            dot.heightAnchor.constraint(equalToConstant: 10),
            st.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 12),
            st.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            st.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func bind(_ a: Account) {
        name.text = a.username ?? "未命名帳號"
        sub.text = "••••" + String(a.token.suffix(6)) + (a.proxy.map { "  ·  \($0)" } ?? "")
        switch a.verified {
        case true?: dot.backgroundColor = Skin.good
        case false?: dot.backgroundColor = Skin.bad
        default: dot.backgroundColor = Skin.dim
        }
    }
}

final class AccountsVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let summary = UILabel()
    private let emptyBox = UIStackView()
    private var checking = false

    private var accs: [Account] { AccountStore.shared.accounts }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "帳號"
        view.backgroundColor = Skin.bg

        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "新增", style: .done,
                                                            target: self, action: #selector(addTapped))
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "ellipsis.circle"), menu: menu())

        summary.font = .systemFont(ofSize: 12, weight: .medium)
        summary.textColor = .secondaryLabel
        summary.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(summary)

        table.dataSource = self
        table.delegate = self
        table.register(AccountCell.self, forCellReuseIdentifier: "c")
        table.backgroundColor = .clear
        table.rowHeight = 62
        table.separatorColor = UIColor(white: 0.18, alpha: 1)
        table.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(table)

        buildEmpty()

        NSLayoutConstraint.activate([
            summary.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            summary.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            summary.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            table.topAnchor.constraint(equalTo: summary.bottomAnchor, constant: 8),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    private func menu() -> UIMenu {
        UIMenu(children: [
            UIAction(title: "檢查全部", image: UIImage(systemName: "checkmark.shield")) { [weak self] _ in
                self?.checkAll()
            },
            UIAction(title: "從網址匯入", image: UIImage(systemName: "link")) { [weak self] _ in
                self?.urlTapped()
            },
            UIAction(title: "清空", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                self?.clearTapped()
            }
        ])
    }

    private func buildEmpty() {
        emptyBox.axis = .vertical
        emptyBox.spacing = 14
        emptyBox.alignment = .center
        emptyBox.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyBox)

        let icon = UIImageView(image: UIImage(systemName: "person.badge.plus"))
        icon.tintColor = Skin.accent
        icon.contentMode = .scaleAspectFit
        icon.heightAnchor.constraint(equalToConstant: 54).isActive = true
        emptyBox.addArrangedSubview(icon)
        emptyBox.addArrangedSubview(lbl("先加入一個帳號", 21, .bold, .white))

        let steps = lbl("""
        1. 用電腦瀏覽器登入 Discord
        2. F12 → Network → 複製 authorization
        3. 回來這裡貼上，其他都不用填
        """, 13, .regular, .secondaryLabel)
        steps.textAlignment = .center
        emptyBox.addArrangedSubview(steps)

        let b = primaryButton("貼上 token 新增", #selector(addTapped), self)
        b.widthAnchor.constraint(equalToConstant: 220).isActive = true
        emptyBox.addArrangedSubview(b)

        NSLayoutConstraint.activate([
            emptyBox.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyBox.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -50),
            emptyBox.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 30),
            emptyBox.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -30)
        ])
    }

    private func refresh() {
        table.reloadData()
        let n = accs.count
        summary.text = n == 0 ? "" : "共 \(n) 個 · 已驗證 \(AccountStore.shared.verifiedCount) 個"
        emptyBox.isHidden = n > 0
        table.isHidden = n == 0
    }

    func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int { accs.count }

    func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = tv.dequeueReusableCell(withIdentifier: "c", for: ip) as! AccountCell
        c.bind(accs[ip.row])
        return c
    }

    func tableView(_ tv: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let a = accs[ip.row]
        let del = UIContextualAction(style: .destructive, title: "移除") { [weak self] _, _, done in
            AccountStore.shared.remove(a.id)
            self?.refresh()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [del])
    }

    @objc func addTapped() { navigationController?.pushViewController(AddVC(), animated: true) }

    @objc func checkAll() {
        let list = accs
        guard !list.isEmpty else { toast(self, "還沒有帳號"); return }
        guard !checking else { toast(self, "正在檢查中"); return }
        checking = true
        toast(self, "開始檢查 \(list.count) 個")
        Task.detached {
            await Checker.run(list) { [weak self] in self?.refresh() }
            await MainActor.run { self.checking = false }
        }
    }

    @objc func urlTapped() {
        let al = UIAlertController(title: "從網址匯入", message: "貼上 jsonl 網址", preferredStyle: .alert)
        al.addTextField {
            $0.placeholder = "https://.../accounts.jsonl"
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
        }
        al.addAction(UIAlertAction(title: "取消", style: .cancel))
        al.addAction(UIAlertAction(title: "匯入", style: .default) { [weak self] _ in
            guard let self = self,
                  let s = al.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let u = URL(string: s), u.scheme?.hasPrefix("http") == true else { return }
            Task { @MainActor in
                do {
                    var req = URLRequest(url: u)
                    req.timeoutInterval = 30
                    req.cachePolicy = .reloadIgnoringLocalCacheData
                    let (data, resp) = try await URLSession.shared.data(for: req)
                    guard (resp as? HTTPURLResponse)?.statusCode ?? 0 == 200 else {
                        throw ApiError(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, msg: "下載失敗")
                    }
                    let n = AccountStore.shared.importText(String(data: data, encoding: .utf8) ?? "")
                    self.refresh()
                    toast(self, "匯入 \(n) 個")
                } catch {
                    toast(self, "失敗：\(error.localizedDescription)")
                }
            }
        })
        present(al, animated: true)
    }

    @objc func clearTapped() {
        guard !accs.isEmpty else { return }
        let al = UIAlertController(title: "清空 App 內帳號？", message: "原始檔案不受影響", preferredStyle: .alert)
        al.addAction(UIAlertAction(title: "取消", style: .cancel))
        al.addAction(UIAlertAction(title: "清空", style: .destructive) { [weak self] _ in
            AccountStore.shared.clear()
            self?.refresh()
        })
        present(al, animated: true)
    }
}

final class AddVC: UIViewController, UIDocumentPickerDelegate {
    private let tv = UITextView()
    private let auto = UISwitch()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "新增帳號"
        view.backgroundColor = Skin.bg
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "加入", style: .done,
                                                            target: self, action: #selector(commit))

        tv.backgroundColor = Skin.card
        tv.textColor = .white
        tv.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        tv.layer.cornerRadius = 14
        tv.textContainerInset = .init(top: 12, left: 10, bottom: 12, right: 10)
        tv.autocorrectionType = .no
        tv.autocapitalizationType = .none
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)

        let paste = ghostButton("貼上剪貼簿", #selector(pasteTapped), self)
        let file = ghostButton("揀檔案", #selector(fileTapped), self)
        let row = UIStackView(arrangedSubviews: [paste, file])
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(row)

        let hint = lbl("每行一個 token，或 email:密碼:token，也可以直接貼整份 jsonl。重複的會自動覆蓋。",
                       12, .regular, .secondaryLabel)
        hint.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hint)

        auto.isOn = true
        let autoRow = UIStackView(arrangedSubviews: [lbl("加入後自動檢查", 13, .regular, .white), UIView(), auto])
        autoRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(autoRow)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            hint.topAnchor.constraint(equalTo: row.bottomAnchor, constant: 10),
            hint.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            tv.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 10),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            tv.heightAnchor.constraint(greaterThanOrEqualToConstant: 220),
            autoRow.topAnchor.constraint(equalTo: tv.bottomAnchor, constant: 12),
            autoRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            autoRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            autoRow.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard (tv.text ?? "").isEmpty, let s = UIPasteboard.general.string, !s.isEmpty else { return }
        if s.contains(".") && s.count > 50 { tv.text = s }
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

    @objc func commit() {
        let n = AccountStore.shared.importText(tv.text ?? "")
        guard n > 0 else { toast(self, "找不到有效的 token"); return }
        if auto.isOn {
            let fresh = AccountStore.shared.accounts.filter { $0.verified == nil }
            Task.detached { await Checker.run(fresh) }
        }
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - 操作

final class OpsVC: UIViewController, PHPickerViewControllerDelegate {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let ready = UILabel()
    private let progress = UILabel()
    private var actions: [UIButton] = []
    private var busy = false
    private var advBox: UIView?

    private let inviteTV = UITextView()
    private var picked: [Data] = []
    private let imgLabel = UILabel()
    private let rename = UISwitch()
    private let statusSeg = UISegmentedControl(items: ["上線", "閒置", "勿擾"])
    private let customTF = UITextField()
    private let actTF = UITextField()
    private let rotate = UISwitch()

    private let joinGap = UISlider()
    private let joinConc = UISlider()
    private let imgConc = UISlider()
    private let joinGapL = UILabel()
    private let joinConcL = UILabel()
    private let imgConcL = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "操作"
        view.backgroundColor = Skin.bg
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "進階", style: .plain,
                                                            target: self, action: #selector(toggleAdv))

        ready.font = .systemFont(ofSize: 12, weight: .medium)
        ready.textColor = .secondaryLabel
        ready.translatesAutoresizingMaskIntoConstraints = false
        progress.font = .systemFont(ofSize: 12, weight: .medium)
        progress.textColor = Skin.accent
        progress.translatesAutoresizingMaskIntoConstraints = false

        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        view.addSubview(ready)
        view.addSubview(progress)

        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            ready.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            ready.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            ready.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            progress.topAnchor.constraint(equalTo: ready.bottomAnchor, constant: 3),
            progress.leadingAnchor.constraint(equalTo: ready.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: ready.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: progress.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -30)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(closeKeyboard))
        tap.cancelsTouchesInView = false
        scroll.addGestureRecognizer(tap)

        buildIdle()
        buildAvatar()
        buildJoin()
        buildAdvanced()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        sync()
    }

    private func cardBox(_ title: String, _ hint: String) -> (UIView, UIStackView) {
        let box = UIView()
        box.backgroundColor = Skin.card
        box.layer.cornerRadius = 16
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([
            s.topAnchor.constraint(equalTo: box.topAnchor, constant: 14),
            s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -14)
        ])
        s.addArrangedSubview(lbl(title, 17, .heavy, .white))
        s.addArrangedSubview(lbl(hint, 12, .regular, .secondaryLabel))
        stack.addArrangedSubview(box)
        return (box, s)
    }

    private func buildIdle() {
        let (_, s) = cardBox("保持上線", "讓所有帳號掛在線上，狀態可隨機輪換")
        statusSeg.selectedSegmentIndex = 0
        statusSeg.selectedSegmentTintColor = Skin.accent
        s.addArrangedSubview(statusSeg)
        style(customTF, "自訂狀態文字（可留空）")
        style(actTF, "活動名 Playing: xxx（可留空）")
        s.addArrangedSubview(customTF)
        s.addArrangedSubview(actTF)
        rotate.isOn = true
        s.addArrangedSubview(UIStackView(arrangedSubviews: [lbl("隨機切換狀態", 13, .regular, .white), UIView(), rotate]))
        let on = primaryButton("全部上線", #selector(idleStart), self)
        let off = ghostButton("全部下線", #selector(idleStop), self)
        let row = UIStackView(arrangedSubviews: [on, off])
        row.spacing = 8
        row.distribution = .fillEqually
        s.addArrangedSubview(row)
        actions.append(on)
    }

    private func buildAvatar() {
        let (_, s) = cardBox("換頭像", "隨機分配已選圖片，可同時改顯示名")
        imgLabel.text = "未選圖片"
        imgLabel.font = .systemFont(ofSize: 12)
        imgLabel.textColor = .secondaryLabel
        s.addArrangedSubview(ghostButton("選圖片（可多選）", #selector(pickImages), self))
        s.addArrangedSubview(imgLabel)
        rename.isOn = true
        s.addArrangedSubview(UIStackView(arrangedSubviews: [lbl("同時改顯示名", 13, .regular, .white), UIView(), rename]))
        let go = primaryButton("開始換頭像", #selector(avatarTapped), self)
        s.addArrangedSubview(go)
        actions.append(go)
    }

    private func buildJoin() {
        let (_, s) = cardBox("加入伺服器", "每行一個邀請碼或 discord.gg 連結，會輪流分配給帳號")
        inviteTV.backgroundColor = Skin.field
        inviteTV.textColor = .white
        inviteTV.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        inviteTV.layer.cornerRadius = 10
        inviteTV.autocorrectionType = .no
        inviteTV.autocapitalizationType = .none
        inviteTV.heightAnchor.constraint(equalToConstant: 78).isActive = true
        s.addArrangedSubview(inviteTV)
        let go = primaryButton("開始加入", #selector(joinTapped), self)
        s.addArrangedSubview(go)
        actions.append(go)
    }

    private func buildAdvanced() {
        let (box, s) = cardBox("進階", "數字越小越慢但越安全")
        s.addArrangedSubview(sliderRow("每位間隔", joinGap, joinGapL, 0, 15, 3))
        s.addArrangedSubview(sliderRow("同時進行", joinConc, joinConcL, 1, 20, 3))
        s.addArrangedSubview(sliderRow("頭像併發", imgConc, imgConcL, 1, 15, 2))
        box.isHidden = true
        advBox = box
    }

    private func sliderRow(_ title: String, _ sl: UISlider, _ l: UILabel,
                           _ lo: Float, _ hi: Float, _ v: Float) -> UIStackView {
        sl.minimumValue = lo
        sl.maximumValue = hi
        sl.value = v
        sl.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        sl.widthAnchor.constraint(equalToConstant: 110).isActive = true
        l.font = .monospacedSystemFont(ofSize: 12, weight: .semibold)
        l.textColor = Skin.accent
        let row = UIStackView(arrangedSubviews: [lbl(title, 13, .regular, .white), UIView(), l, sl])
        row.spacing = 8
        return row
    }

    private func style(_ tf: UITextField, _ ph: String) {
        tf.placeholder = ph
        tf.backgroundColor = Skin.field
        tf.textColor = .white
        tf.font = .systemFont(ofSize: 14)
        tf.layer.cornerRadius = 10
        tf.autocorrectionType = .no
        tf.autocapitalizationType = .none
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        tf.leftViewMode = .always
        tf.heightAnchor.constraint(equalToConstant: 42).isActive = true
    }

    @objc func toggleAdv() { advBox?.isHidden.toggle() }

    @objc func closeKeyboard() { view.endEditing(true) }

    @objc func sliderMoved() {
        joinGapL.text = String(format: "%.1fs", joinGap.value)
        joinConcL.text = "\(Int(joinConc.value))"
        imgConcL.text = "\(Int(imgConc.value))"
    }

    private func sync() {
        let n = AccountStore.shared.count
        ready.text = n == 0 ? "先去「帳號」分頁新增帳號" : "\(n) 個帳號 · 有效 \(AccountStore.shared.verifiedCount) 個"
        let locked = busy || n == 0
        for b in actions {
            b.isEnabled = !locked
            b.alpha = locked ? 0.5 : 1
        }
    }

    private func setBusy(_ v: Bool, _ msg: String) {
        busy = v
        progress.text = msg
        sync()
    }

    private func applyIdleSettings() {
        let m = IdleManager.shared
        m.status = ["online", "idle", "dnd"][max(0, statusSeg.selectedSegmentIndex)]
        m.customText = customTF.text ?? ""
        m.activity = actTF.text ?? ""
        m.rotate = rotate.isOn
    }

    @objc func idleStart() {
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast(self, "先新增帳號"); return }
        applyIdleSettings()
        IdleManager.shared.start(list)
        IdleAudio.shared.start()
        IdleAudio.shared.refresh()
        setBusy(false, "已開始掛機 \(list.count) 條")
    }

    @objc func idleStop() {
        IdleManager.shared.stopAll()
        IdleAudio.shared.stop()
        setBusy(false, "已全部下線")
    }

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
            self.picked = out
            self.imgLabel.text = out.isEmpty ? "未選圖片" : "已選 \(out.count) 張"
        }
    }

    @objc func avatarTapped() {
        guard !busy else { return }
        guard !picked.isEmpty else { toast(self, "先選圖片"); return }
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast(self, "先新增帳號"); return }

        let imgs = picked
        let doRename = rename.isOn
        let conc = max(1, Int(imgConc.value))
        let ok = Counter()
        let bad = Counter()
        setBusy(true, "換頭像中…")
        Log.shared.write("換頭像開始: \(list.count) 帳號 / \(imgs.count) 圖")

        Task.detached {
            await Runner.run(list, concurrency: conc, delay: 0.4...1.2) { acc, _ in
                guard let jpeg = imgs.randomElement() else { return }
                let name = doRename ? NameGen.random() : nil
                do {
                    let u = try await AvatarOp.apply(acc: acc, jpeg: jpeg, globalName: name)
                    await ok.inc()
                    Log.shared.write("✓ 頭像 \(acc.label) → \(u)")
                } catch {
                    await bad.inc()
                    Log.shared.write("✗ 頭像 \(acc.label): \(error.localizedDescription)")
                }
                let done = await ok.n + await bad.n
                await MainActor.run { self.progress.text = "進度 \(done)/\(list.count)" }
            }
            let a = await ok.n
            let b = await bad.n
            Log.shared.write("換頭像完成: 成功 \(a) / 失敗 \(b)")
            await MainActor.run { self.setBusy(false, "完成：成功 \(a)，失敗 \(b)") }
        }
    }

    @objc func joinTapped() {
        guard !busy else { return }
        let codes = (inviteTV.text ?? "").components(separatedBy: .whitespacesAndNewlines)
            .map { JoinOp.code($0) }.filter { !$0.isEmpty }
        guard !codes.isEmpty else { toast(self, "先貼邀請碼"); return }
        let list = AccountStore.shared.accounts
        guard !list.isEmpty else { toast(self, "先新增帳號"); return }

        let conc = max(1, Int(joinConc.value))
        let gap = Double(joinGap.value)
        let ok = Counter()
        let bad = Counter()
        setBusy(true, "入群中…")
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
                let done = await ok.n + await bad.n
                await MainActor.run { self.progress.text = "進度 \(done)/\(list.count)" }
            }
            let a = await ok.n
            let b = await bad.n
            Log.shared.write("入群完成: 成功 \(a) / 失敗 \(b)")
            await MainActor.run { self.setBusy(false, "完成：成功 \(a)，失敗 \(b)") }
        }
    }
}

// MARK: - 日誌

final class LogVC: UIViewController {
    private let tv = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "日誌"
        view.backgroundColor = Skin.bg
        tv.isEditable = false
        tv.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
        tv.textColor = UIColor(white: 0.88, alpha: 1)
        tv.backgroundColor = Skin.card
        tv.layer.cornerRadius = 12
        tv.textContainerInset = .init(top: 10, left: 8, bottom: 10, right: 8)
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            tv.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "清空", style: .plain,
                                                            target: self, action: #selector(clearAll))
        navigationItem.leftBarButtonItems = [
            UIBarButtonItem(title: "分享", style: .plain, target: self, action: #selector(share)),
            UIBarButtonItem(title: "複製", style: .plain, target: self, action: #selector(copyAll))
        ]
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                               name: Log.shared.didChange, object: nil)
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

    @objc func copyAll() {
        UIPasteboard.general.string = tv.text ?? ""
        toast(self, "已複製")
    }

    @objc func share() {
        let vc = UIActivityViewController(activityItems: [tv.text ?? ""], applicationActivities: nil)
        present(vc, animated: true)
    }
}