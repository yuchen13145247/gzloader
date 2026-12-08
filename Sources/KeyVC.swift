import UIKit

final class KeyVC: UIViewController {

    static var shared: KeyVC?

    private let logView   = UITextView()
    private let inputView = UITextView()
    private let status    = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        KeyVC.shared = self
        view.backgroundColor = .systemBackground
        buildUI()
        log("就绪。等游戏发来 QQ 登录请求。\n当前回调目标：\(AppDelegate.pendingCallback)")
        // 冷启动时带进来的 URL，日志先攒着，这里补输出
        for line in AppDelegate.pendingLogs { log(line) }
        AppDelegate.pendingLogs.removeAll()
    }

    // MARK: - UI

    private func buildUI() {
        let title = UILabel()
        title.text = "GZ Loader"
        title.font = .boldSystemFont(ofSize: 22)

        status.font = .systemFont(ofSize: 13)
        status.textColor = .secondaryLabel
        status.numberOfLines = 0
        status.text = "等待请求"

        logView.isEditable = false
        logView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        logView.backgroundColor = .secondarySystemBackground
        logView.layer.cornerRadius = 8
        logView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)

        inputView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        inputView.backgroundColor = .secondarySystemBackground
        inputView.layer.cornerRadius = 8
        inputView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        inputView.text = UIPasteboard.general.string ?? ""
        inputView.translatesAutoresizingMaskIntoConstraints = false
        inputView.heightAnchor.constraint(equalToConstant: 100).isActive = true

        let bPaste = mkBtn("粘贴")   { [weak self] in self?.doPaste() }
        let bGo    = mkBtn("上号")   { [weak self] in self?.doLogin() }
        let bDump  = mkBtn("解析URL") { [weak self] in self?.dumpURL() }
        let bClear = mkBtn("清日志")  { [weak self] in self?.logView.text = "" }

        let row = UIStackView(arrangedSubviews: [bPaste, bGo, bDump, bClear])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 8

        let stack = UIStackView(arrangedSubviews: [
            title, status, logView, caption("卡密 / acc / pasteboard URL"), inputView, row,
        ])
        stack.axis = .vertical
        stack.spacing = 10
        stack.distribution = .fill
        logView.setContentHuggingPriority(.defaultLow, for: .vertical)
        logView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            logView.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
        ])
    }

    private func caption(_ s: String) -> UILabel {
        let l = UILabel()
        l.text = s
        l.font = .systemFont(ofSize: 12)
        l.textColor = .secondaryLabel
        return l
    }

    private func mkBtn(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        b.backgroundColor = .secondarySystemBackground
        b.layer.cornerRadius = 8
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 42).isActive = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    // MARK: - 日志

    func log(_ s: String) {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        let line = "[\(df.string(from: Date()))] \(s)\n"
        let old = logView.text ?? ""
        logView.text = old + line
        let end = NSRange(location: (logView.text ?? "").count, length: 0)
        if end.location > 0 {
            logView.scrollRangeToVisible(NSRange(location: end.location - 1, length: 1))
        }
    }

    // MARK: - 动作

    private func doPaste() {
        let s = UIPasteboard.general.string ?? ""
        inputView.text = s
        log("从剪贴板粘贴了 \(s.count) 字符")
    }

    private func doLogin() {
        let raw = (inputView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if raw.lowercased().contains("pasteboard=") {
            dumpURL()
            return
        }

        guard let acc = AccParser.parse(raw) else {
            status.text = "解析失败"
            log("❌ 解析不出 access_token / openid")
            return
        }
        log("解析结果：\n\(acc.summary)")
        status.text = "openid \(acc.openid.prefix(10))…"

        let (pb, note) = PB.build(acc)
        if !note.isEmpty { log(note) }
        guard let pb = pb else {
            status.text = "生成失败"
            log("❌ pasteboard 生成失败")
            return
        }
        log("✅ pasteboard 生成成功，\(pb.count) 字符")

        guard var comp = URLComponents(string: AppDelegate.pendingCallback) else {
            log("❌ callback 非法：\(AppDelegate.pendingCallback)")
            return
        }
        var items = comp.queryItems ?? []
        items.removeAll { $0.name == "objectlocation" || $0.name == "pasteboard" }
        items.append(URLQueryItem(name: "objectlocation", value: "url"))
        items.append(URLQueryItem(name: "pasteboard", value: pb))
        comp.queryItems = items

        guard let final = comp.url else {
            log("❌ 拼 URL 失败")
            return
        }

        log("🚀 回调游戏\n\(final.absoluteString.prefix(140))…")
        status.text = "回调中…"

        UIApplication.shared.open(final, options: [:]) { [weak self] ok in
            self?.status.text = ok ? "已交给游戏" : "回调失败"
            self?.log(ok ? "✅ 系统已把 URL 交给游戏" : "❌ 系统拒绝打开，检查 callback scheme")
        }
    }

    /// 解析输入框里的完整回调 URL，dump 出 pasteboard 结构
    private func dumpURL() {
        let raw = (inputView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let r = raw.range(of: "pasteboard=") else {
            log("❌ 文本里没有 pasteboard=")
            return
        }
        var b64 = String(raw[r.upperBound...])
        if let amp = b64.firstIndex(of: "&") { b64 = String(b64[..<amp]) }
        b64 = b64.removingPercentEncoding ?? b64

        log("===== pasteboard 反解 =====")
        log(PB.dump(base64: b64))

        if let d = Data(base64Encoded: b64, options: .ignoreUnknownCharacters), d.count >= 616 {
            log("===== 槽位对比（模板原值）=====")
            log(PB.slots(d))
        }
        status.text = "已解析"
    }
}
