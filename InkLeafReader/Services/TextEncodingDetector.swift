import Foundation

enum TextEncodingDetector {
    static func decode(_ data: Data) -> (text: String, encodingName: String) {
        if data.isEmpty {
            return ("", "UTF-8")
        }

        // 1. Check BOM markers first
        if data.count >= 3, data[0] == 0xEF, data[1] == 0xBB, data[2] == 0xBF {
            if let text = String(data: data.dropFirst(3), encoding: .utf8) {
                return (normalizeLineEndings(text), "UTF-8 (BOM)")
            }
        }
        if data.count >= 2, data[0] == 0xFF, data[1] == 0xFE {
            if let text = String(data: data.dropFirst(2), encoding: .utf16LittleEndian) {
                return (normalizeLineEndings(text), "UTF-16 LE")
            }
        }
        if data.count >= 2, data[0] == 0xFE, data[1] == 0xFF {
            if let text = String(data: data.dropFirst(2), encoding: .utf16BigEndian) {
                return (normalizeLineEndings(text), "UTF-16 BE")
            }
        }

        // 2. Try strict UTF-8
        if let text = String(data: data, encoding: .utf8) {
            return (normalizeLineEndings(text), "UTF-8")
        }

        // 3. Try GB18030 (superset of GBK and GB2312)
        let gb18030 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        if let text = String(data: data, encoding: String.Encoding(rawValue: gb18030)) {
            return (normalizeLineEndings(text), "GB18030/GBK")
        }

        // 4. Try Big5 (Traditional Chinese)
        let big5 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.big5.rawValue)
        )
        if let text = String(data: data, encoding: String.Encoding(rawValue: big5)) {
            return (normalizeLineEndings(text), "Big5")
        }

        // 5. Try UTF-16 variants
        for (encoding, name): (String.Encoding, String) in [
            (.utf16, "UTF-16"),
            (.utf16LittleEndian, "UTF-16 LE"),
            (.utf16BigEndian, "UTF-16 BE")
        ] {
            if let text = String(data: data, encoding: encoding) {
                return (normalizeLineEndings(text), name)
            }
        }

        // 6. Final fallback
        let fallback = String(data: data, encoding: .isoLatin1) ?? String(decoding: data, as: UTF8.self)
        return (normalizeLineEndings(fallback), "ISO-8859-1")
    }

    static func normalizeLineEndings(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
