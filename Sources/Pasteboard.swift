import Foundation

/// 867 字节 NSKeyedArchiver bplist 模板 + 定长槽位写入
enum PB {

    // 实测槽位偏移（数据区起点，每个槽 32 字节）
    static let offEncrytoken  = 354
    static let offOpenid      = 460
    static let offPfkey       = 513
    static let offPayToken    = 548
    static let offAccessToken = 584
    static let slot = 32

    static var template: Data? {
        Data(base64Encoded: kTemplateB64, options: .ignoreUnknownCharacters)
    }

    /// 生成 pasteboard base64
    static func build(_ a: Acc, strict: Bool = true) -> (String?, String) {
        guard var raw = template else { return (nil, "模板解码失败") }
        guard raw.count >= 616 else { return (nil, "模板长度异常 \(raw.count)") }

        if strict {
            if a.openid.count != 32      { return (nil, "openid 长度 \(a.openid.count) 不等于 32") }
            if a.accessToken.count != 32 { return (nil, "access_token 长度 \(a.accessToken.count) 不等于 32") }
        }

        var note = ""

        let b64: String = raw.withUnsafeMutableBytes { buf -> String in
            guard let base = buf.baseAddress else { return "" }

            func write(_ off: Int, _ s: String, _ label: String, force: Bool = false) {
                if !force && s.isEmpty { return }
                guard off + slot <= buf.count else { return }
                var bytes = Array(s.utf8)
                if bytes.count > slot { bytes = Array(bytes.prefix(slot)) }
                if bytes.count != slot {
                    note += "⚠️ \(label) 长度 \(bytes.count)，补空格到 32\n"
                }
                for j in 0..<slot {
                    base.storeBytes(of: j < bytes.count ? bytes[j] : 0x20,
                                    toByteOffset: off + j, as: UInt8.self)
                }
            }

            write(offOpenid,      a.openid,      "openid")
            write(offPayToken,    a.payToken,    "pay_token")
            write(offAccessToken, a.accessToken, "access_token")
            // 只有长度正确才覆盖，否则保留模板原值
            if a.encrytoken.count == slot { write(offEncrytoken, a.encrytoken, "encrytoken") }
            if a.pfkey.count      == slot { write(offPfkey,      a.pfkey,      "pfkey")      }

            return Data(bytes: base, count: buf.count).base64EncodedString()
        }

        return (b64, note)
    }

    /// 反解任意 pasteboard base64，用于对比真 QQ 的回调包
    static func dump(base64: String) -> String {
        guard let raw = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else {
            return "base64 解码失败"
        }
        var lines = ["长度 \(raw.count) 字节"]
        guard raw.count >= 8,
              String(data: raw.prefix(8), encoding: .ascii) == "bplist00" else {
            lines.append("⚠️ 不是 bplist00 开头")
            return lines.joined(separator: "\n")
        }

        var cur = [UInt8]()
        var start = 0
        for (i, byte) in raw.enumerated() {
            if byte >= 32 && byte < 127 {
                if cur.isEmpty { start = i }
                cur.append(byte)
            } else {
                if cur.count >= 4, let s = String(bytes: cur, encoding: .ascii) {
                    lines.append(String(format: "  %4d  %@", start, s))
                }
                cur.removeAll(keepingCapacity: true)
            }
        }
        if cur.count >= 4, let s = String(bytes: cur, encoding: .ascii) {
            lines.append(String(format: "  %4d  %@", start, s))
        }
        return lines.joined(separator: "\n")
    }

    /// 读出五个槽位，对比用
    static func slots(_ d: Data) -> String {
        func at(_ o: Int) -> String {
            guard o < d.count else { return "?" }
            let end = min(o + slot, d.count)
            let bytes = [UInt8](d[o..<end])
            let s = String(bytes: bytes, encoding: .ascii) ?? "?"
            return s.trimmingCharacters(in: CharacterSet(charactersIn: " \0"))
        }
        return """
        @\(offEncrytoken) encrytoken   = \(at(offEncrytoken))
        @\(offOpenid) openid       = \(at(offOpenid))
        @\(offPfkey) pfkey        = \(at(offPfkey))
        @\(offPayToken) pay_token    = \(at(offPayToken))
        @\(offAccessToken) access_token = \(at(offAccessToken))
        """
    }

    // 由 template.bin(867B) base64 编码，勿手改
    static let kTemplateB64 = """
    YnBsaXN0MDBieWJpcGxpc3QxLjDUAQIDBAUGBwhZJGFyY2hpdmVyWCRvYmplY3RzVCR0b3BYJHZlcnNpb25fEA9OU0tleWVkQXJjaGl2ZXKvEBwJCgsMDQ4PEBESExQVFhcYGRobHB0eHyAhIiMkVSRudWxs0yUmJygpKlYkY2xhc3NXTlMua2V5c1pOUy5vYmplY3RzgBusKywtLi8wMTIzNDU2gAKAA4AEgAWABoAHgAiACYAKgAuADIANrDc4OTo7PD0+P0BBQoAOgA+AEIARgBOAFIAVgBaAF4AYgBmAGlpleHBpcmVzX2luXxASYXBwc2lnbl9idW5kbGVudWxsWmVuY3J5dG9rZW5ccGFzc0RhdGFSZXNwU3JldFZvcGVuaWRScGZedXNlcl9jYW5jZWxsZWRVcGZrZXlZcGF5X3Rva2VuU21zZ1xhY2Nlc3NfdG9rZW4SAHanAFEyXxAgZGQwMmMxMTMwMmUwOWY4NTQwMGI4MzRiYmQzYWMwNGTSJSdDRIASoNJFRkdIWCRjbGFzc2VzWiRjbGFzc25hbWWjSElKV05TQXJyYXlYTlNPYmplY3ReTlNNdXRhYmxlQXJyYXkQAF8QIEEyQzQwQ0Y0QjJGMzVERTUxMjNCMzAyNzFDNkExQkRGXm9wZW5tb2JpbGVfaW9zUk5PXxAgNjVkMGEzMGJlZGJjNzNmNTNkODM3MDE0MWU2MjIwZGZfECA1QzBsTldoVFRUT2ZpWElpck50TEN2R1lVQXYxdzFVeFBfECBFRkMwODY3QUNBQjdEMDdBMzZFQjg3NkUzMTIxNEU5N9JFRktMo0xNSlxOU0RpY3Rpb25hcnlfEBNOU011dGFibGVEaWN0aW9uYXJ50U5PVHJvb3SAARIAAYagABQAHQAnADAANQA+AFAClAKeAG8AdQDiAO0BAgENARoBHgElASgBNwE9AUcBSwFYAV0BXwGCAYoBxwHJAewB+wH+AiECRAJFAmgAfACDAIsAlgCYAL0ApQCnAKkAqwCtAK8AsQCzALUAtwC5ALsAygDMAM4A0ADSANQA1gDYANoA3ADeAOABhwGJAY8BmAGjAbgBpwGvAm0CfgJxApcCnAAAAAAAAAIBAAAAAAAAAFAAAAAAAAAAAAAAAAAAAAKj
    """
}
