import Foundation

/// txt 文件读取与编码识别（UTF-8 / UTF-16 / GB18030 / Big5）
enum TxtLoader {

    static func read(from url: URL) -> Result<String, Error> {
        guard let data = try? Data(contentsOf: url) else {
            return .failure(ReaderError.cannotReadFile)
        }
        guard let text = decode(data) else {
            return .failure(ReaderError.unsupportedEncoding)
        }
        return .success(text)
    }

    enum ReaderError: LocalizedError {
        case cannotReadFile
        case unsupportedEncoding

        var errorDescription: String? {
            switch self {
            case .cannotReadFile: return "无法读取文件"
            case .unsupportedEncoding: return "无法识别文件编码"
            }
        }
    }

    static func decode(_ data: Data) -> String? {
        if data.count >= 3, data[data.startIndex] == 0xEF,
           data[data.startIndex + 1] == 0xBB, data[data.startIndex + 2] == 0xBF {
            let body = data.subdata(in: (data.startIndex + 3)..<data.endIndex)
            return String(data: body, encoding: .utf8)
        }
        if data.count >= 2, data[data.startIndex] == 0xFF, data[data.startIndex + 1] == 0xFE {
            return String(data: data.subdata(in: (data.startIndex + 2)..<data.endIndex),
                          encoding: .utf16LittleEndian)
        }
        if data.count >= 2, data[data.startIndex] == 0xFE, data[data.startIndex + 1] == 0xFF {
            return String(data: data.subdata(in: (data.startIndex + 2)..<data.endIndex),
                          encoding: .utf16BigEndian)
        }
        // UTF-8（严格校验，失败则尝试中文常见编码）
        if let s = String(data: data, encoding: .utf8) { return s }
        for enc in [String.Encoding(
                        rawValue: CFStringConvertEncodingToNSStringEncoding(
                            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))),
                    String.Encoding(
                        rawValue: CFStringConvertEncodingToNSStringEncoding(
                            CFStringEncoding(CFStringEncodings.big5.rawValue)))] {
            if let s = String(data: data, encoding: enc) { return s }
        }
        if let s = String(data: data, encoding: .utf16) { return s }
        return nil
    }

    /// 规范正文：去 BOM、按行去首尾空白（含全角空格）、去掉空行，返回整理后的全文
    static func normalize(_ raw: String) -> String {
        var lines: [String] = []
        raw.enumerateLines { line, _ in
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { lines.append(t) }
        }
        return lines.joined(separator: "\n")
    }
}
