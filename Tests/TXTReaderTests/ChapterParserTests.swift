import XCTest
@testable import TXTReader

final class ChapterParserTests: XCTestCase {

    func testChineseChapterTitles() {
        let text = """
        第一章 初见
        那是一个很普通的春天。
        街道两旁的桐树冒出了新芽。

        第二章 雨夜
        雨下了整整一夜。
        """
        let chapters = ChapterParser.parse(text)
        XCTAssertEqual(chapters.count, 2)
        XCTAssertEqual(chapters[0].title, "第一章 初见")
        XCTAssertEqual(chapters[1].title, "第二章 雨夜")
        XCTAssertTrue(chapters[0].range.length > 0)
        let ns = text as NSString
        XCTAssertEqual(ns.substring(with: chapters[0].range).trimmingCharacters(in: .whitespacesAndNewlines),
                       "那是一个很普通的春天。\n街道两旁的桐树冒出了新芽。")
    }

    func testVariousFormats() {
        let text = """
        序章
        开端。
        Chapter 1 The Beginning
        Some words.
        12、远行
        走了很远。
        第十三章
        回来了。
        """
        let chapters = ChapterParser.parse(text)
        XCTAssertGreaterThanOrEqual(chapters.count, 3)
        XCTAssertTrue(chapters.contains { $0.title.contains("Chapter 1") })
        XCTAssertTrue(chapters.contains { $0.title.contains("第十三章") })
    }

    func testNoChaptersFallsBackToVirtualSections() {
        var text = ""
        for i in 0..<3000 { text += "这是第\(i)个段落的正文内容，没有任何章节标题标记出现。\n" }
        let chapters = ChapterParser.parse(text)
        XCTAssertGreaterThan(chapters.count, 1)
        // 所有分节正文拼起来覆盖全文
        let total = chapters.reduce(0) { $0 + $1.length }
        XCTAssertEqual(total, (text as NSString).length)
    }

    func testShortTextSingleSection() {
        let text = "只有一段话的短文。"
        let chapters = ChapterParser.parse(text)
        XCTAssertEqual(chapters.count, 1)
        XCTAssertEqual(chapters[0].title, "全文")
    }

    func testChapterIndexAt() {
        let text = """
        第一章 A
        正文甲。
        第二章 B
        正文乙。
        """
        let chapters = ChapterParser.parse(text)
        let ns = text as NSString
        let bodyStartOfSecond = chapters[1].location
        XCTAssertEqual(ChapterParser.chapterIndex(at: bodyStartOfSecond + 1, in: chapters), 1)
        XCTAssertEqual(ChapterParser.chapterIndex(at: 0, in: chapters), 0)
        XCTAssertLessThan(bodyStartOfSecond, ns.length)
    }
}
