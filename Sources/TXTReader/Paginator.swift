import AppKit

/// 基于 NSLayoutManager 的精确分页：返回每页在文本中的字符范围
enum Paginator {

    static func pageRanges(storage: NSTextStorage, width: CGFloat, height: CGFloat) -> [NSRange] {
        let length = storage.length
        guard width > 20, height > 20, length > 0 else { return [] }

        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)

        var ranges: [NSRange] = []
        var location = 0
        let maxSize = Int.max
        while location < length, ranges.count < maxSize {
            let container = NSTextContainer(size: CGSize(width: width, height: height))
            container.lineFragmentPadding = 0
            layoutManager.addTextContainer(container)
            let glyphRange = layoutManager.glyphRange(for: container)
            let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            guard charRange.length > 0 else { break }
            ranges.append(charRange)
            location = charRange.upperBound
            if ranges.count > 5000 { break } // 安全上限
        }
        return ranges
    }
}
