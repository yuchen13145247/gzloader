import UIKit

class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    /// 游戏发来的 QQ 授权请求解析出的回调目标
    static var pendingCallback = "tencent1106467070://qzapp/mqzone/0"
    static var pendingAppId    = "1106467070"

    /// 界面还没起来时收到的日志，等 KeyVC 就绪后再吐出去
    static var pendingLogs: [String] = []

    static func log(_ s: String) {
        if let vc = KeyVC.shared {
            vc.log(s)
        } else {
            pendingLogs.append(s)
        }
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = KeyVC()
        w.makeKeyAndVisible()
        window = w
        return true
    }

    // 没配 SceneDelegate 时走这里
    func application(_ app: UIApplication,
                     open url: URL,
                     options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        let from = options[.sourceApplication] as? String ?? "-"
        AppDelegate.log("""
        📥 收到 URL
           scheme = \(url.scheme ?? "-")
           host   = \(url.host ?? "-")
           from   = \(from)
           raw    = \(String(url.absoluteString.prefix(160)))
        """)
        AppDelegate.handle(url)
        return true
    }

    static func handle(_ url: URL) {
        var hit = false
        if let cb = rawParam(url, "callback") {
            pendingCallback = cb
            log("✅ callback = \(cb)")
            hit = true
        }
        if let id = rawParam(url, "app_id") ?? rawParam(url, "appid") {
            pendingAppId = id
            log("✅ app_id = \(id)")
            hit = true
        }
        if !hit {
            log("ℹ️ 没解析出 callback / app_id")
        }
    }

    /// 从原始 query 取参数，避免嵌套 URL 被 URLComponents 切坏
    static func rawParam(_ url: URL, _ name: String) -> String? {
        guard let q = url.query else { return nil }
        for pair in q.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard kv.count == 2, String(kv[0]) == name else { continue }
            let v = String(kv[1])
            return v.removingPercentEncoding ?? v
        }
        return nil
    }
}
