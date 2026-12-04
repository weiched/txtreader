import Foundation

struct Chapter: Identifiable, Equatable {
    let id: Int                 // 序号
    let title: String
    let location: Int           // 正文起始位置（不含标题行）
    let length: Int             // 正文长度
    var range: NSRange { NSRange(location: location, length: length) }
}

/// 智能识别章节标题
enum ChapterParser {

    /// (正则, 优先级权重)。整行匹配，避免把正文里的"第X章"误判为标题。
    static let patterns: [(regex: NSRegularExpression, weight: Int, minCount: Int)] = {
        let defs: [(String, Int, Int)] = [
            // 第X章/节/回/卷/部/篇/集/话……
            (#"^\s*(第\s*[0-9０-９〇零一二两三四五六七八九十百千万]+\s*[章节節回卷部篇集話话幕][^\n]{0,40})\s*$"#, 3, 1),
            // 序章 / 楔子 / 引子 / 尾声 / 番外 ……
            (#"^\s*((?:序章|序言|序|楔子|引子|前言|自序|后记|後記|尾声|尾聲|终章|終章|番外)(?:[\s：:·、.．-][^\n]{0,30})?)\s*$"#, 3, 1),
            // Chapter 12 / CHAPTER 12
            (#"^\s*(Chapter\s+\d{1,4}(?:\.\d+)?(?:[.:．\s][^\n]{0,40})?|CHAPTER\s+\d{1,4})\s*$"#, 2, 1),
            // 1、标题 / 1. 标题（需出现多次才采信，避免误判普通列表）
            (#"^\s*\d{1,3}\s*[、.．]\s*\S[^\n]{0,30}\s*$"#, 1, 4),
            // （一）/ (12) 形式
            (#"^\s*[（(]\s*(?:\d{1,3}|[一二三四五六七八九十]{1,4})\s*[)）]\s*\S{0,30}\s*$"#, 1, 4),
        ]
        return defs.compactMap { (str: String, weight: Int, minCount: Int) -> (regex: NSRegularExpression, weight: Int, minCount: Int)? in
            guard let re = try? NSRegularExpression(pattern: str, options: [.anchorsMatchLines]) else { return nil }
            return (regex: re, weight: weight, minCount: minCount)
        }
    }()

    /// 返回章节列表；若识别不到标题，则按段落切成若干虚拟分节。
    static func parse(_ text: String) -> [Chapter] {
        let ns = text as NSString
        guard ns.length > 0 else { return [] }

        // 每个正则各自的命中行
        var hits: [[(range: NSRange, line: String)]] = Array(repeating: [], count: patterns.count)
        text.enumerateLines { line, stop in
            // 行在全文中的位置由外部不必关心，这里只取标题文本
            for (i, def) in patterns.enumerated() {
                let r = def.regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: (line as NSString).length))
                if r != nil {
                    hits[i].append((NSRange(location: 0, length: (line as NSString).length), line))
                }
            }
            _ = stop
        }

        // 采信所有达到出现次数门槛的规则组，合并标题（按位置排序去重）
        var candidates: [(loc: Int, title: String)] = []
        for (i, def) in patterns.enumerated() {
            let list = hits[i]
            guard list.count >= def.minCount else { continue }
            var searchStart = 0
            for hit in list {
                let found = ns.range(of: hit.line, options: .literal,
                                     range: NSRange(location: searchStart, length: ns.length - searchStart))
                guard found.location != NSNotFound else { continue }
                candidates.append((found.location,
                                   (hit.line as NSString).trimmingCharacters(in: .whitespaces)))
                searchStart = found.location + found.length
            }
        }
        guard !candidates.isEmpty else { return virtualSections(text) }

        var starts: [(loc: Int, title: String)] = []
        for c in candidates.sorted(by: { $0.loc < $1.loc }) {
            // 同一行被多个规则命中时只保留一次
            if let last = starts.last, c.loc < last.loc + max(last.title.utf16.count, 1) { continue }
            starts.append(c)
        }

        var chapters: [Chapter] = []
        // 首个标题之前的正文
        if starts[0].loc > 0, let head = ns.substring(to: starts[0].loc) as String? {
            let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count > 100 {
                let headTitle = trimmed.prefix(14).appending("…")
                chapters.append(Chapter(id: 0, title: String(headTitle),
                                        location: 0, length: starts[0].loc))
            }
        }
        for (idx, s) in starts.enumerated() {
            let titleLineEnd = ns.range(of: "\n", options: .literal, range: NSRange(location: s.loc, length: ns.length - s.loc))
            let bodyStart = titleLineEnd.location == NSNotFound ? ns.length : titleLineEnd.location + 1
            let bodyEnd = idx + 1 < starts.count ? starts[idx + 1].loc : ns.length
            let len = max(0, bodyEnd - bodyStart)
            chapters.append(Chapter(id: chapters.count, title: s.title,
                                    location: bodyStart, length: len))
        }
        // 重新编号
        return chapters.enumerated().map { i, c in
            Chapter(id: i, title: c.title, location: c.location, length: c.length)
        }
    }

    /// 没有章节标题的长文：按段落切成约 2 万字的分节，便于翻页与目录导航
    static func virtualSections(_ text: String, chunk: Int = 20_000) -> [Chapter] {
        let ns = text as NSString
        guard ns.length > 0 else { return [] }
        guard ns.length > chunk * 3 / 2 else {
            return [Chapter(id: 0, title: "全文", location: 0, length: ns.length)]
        }
        var chapters: [Chapter] = []
        var loc = 0
        while loc < ns.length {
            var end = min(loc + chunk, ns.length)
            // 尽量在段落边界断开
            if end < ns.length {
                let back = ns.range(of: "\n", options: .backwards,
                                    range: NSRange(location: max(loc, end - 2000), length: end - max(loc, end - 2000)))
                if back.location != NSNotFound { end = back.location + 1 }
            }
            let head = ns.substring(with: NSRange(location: loc, length: min(16, end - loc)))
            let firstLine = head.components(separatedBy: "\n").first ?? head
            let title = firstLine.count > 12 ? String(firstLine.prefix(12)) + "…" : firstLine
            chapters.append(Chapter(id: chapters.count, title: title.isEmpty ? "第 \(chapters.count + 1) 部分" : title,
                                    location: loc, length: end - loc))
            loc = end
        }
        return chapters
    }

    static func chapterIndex(at location: Int, in chapters: [Chapter]) -> Int {
        var idx = 0
        for (i, c) in chapters.enumerated() where location >= c.location { idx = i }
        return idx
    }
}
