import Foundation

struct Acc {
    var openid      = ""
    var accessToken = ""
    var payToken    = ""
    var expiresIn   = ""
    var encrytoken  = ""
    var pfkey       = ""

    var summary: String {
        """
        openid       = \(openid) (\(openid.count))
        access_token = \(accessToken) (\(accessToken.count))
        pay_token    = \(payToken) (\(payToken.count))
        expires_in   = \(expiresIn)
        encrytoken   = \(encrytoken.isEmpty ? "(用模板原值)" : encrytoken)
        pfkey        = \(pfkey.isEmpty ? "(用模板原值)" : pfkey)
        """
    }
}

enum AccParser {

    /// 支持：query 串 / OP 竖线格式 / 含 access_token 的任意文本
    static func parse(_ text: String) -> Acc? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }

        var a = Acc()
        a.openid      = get(t, "openid")
        a.accessToken = get(t, "access_token")
        a.payToken    = get(t, "pay_token")
        a.expiresIn   = get(t, "expires_in")
        a.encrytoken  = get(t, "encrytoken")
        a.pfkey       = get(t, "pfkey")

        if a.openid.isEmpty || a.accessToken.isEmpty {
            let pattern = "([0-9A-Fa-f]{16,64})\\s*\\|\\s*([0-9A-Fa-f]{16,64})(?:\\s*\\|\\s*([A-Za-z0-9\\-]{8,64}))?"
            if let re = try? NSRegularExpression(pattern: pattern),
               let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) {
                func g(_ i: Int) -> String {
                    guard i < m.numberOfRanges, let r = Range(m.range(at: i), in: t) else { return "" }
                    return String(t[r])
                }
                if a.openid.isEmpty      { a.openid = g(1) }
                if a.accessToken.isEmpty { a.accessToken = g(2) }
                if a.payToken.isEmpty    { a.payToken = g(3) }
            }
        }

        guard !a.openid.isEmpty, !a.accessToken.isEmpty else { return nil }
        if a.payToken.isEmpty  { a.payToken = a.accessToken }
        if a.expiresIn.isEmpty { a.expiresIn = "7776000" }
        return a
    }

    private static func get(_ text: String, _ key: String) -> String {
        let pattern = "(?:^|[?&;#\\s])\(key)\\s*=\\s*([^&;\\s#]+)"
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return "" }
        let raw = String(text[r])
        return raw.removingPercentEncoding ?? raw
    }
}
