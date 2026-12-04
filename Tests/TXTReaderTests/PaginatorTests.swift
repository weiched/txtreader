import XCTest
import AppKit
@testable import TXTReader

final class PaginatorTests: XCTestCase {

    private func makeStorage(_ text: String, font: NSFont, lineSpacingMultiple: CGFloat = 1.5) -> NSTextStorage {
        let para = NSMutableParagraphStyle()
        para.lineHeightMultiple = lineSpacingMultiple
        para.firstLineHeadIndent = 32
        para.paragraphSpacing = 8
        return NSTextStorage(attributedString: NSAttributedString(string: text, attributes: [
            .font: font,
            .paragraphStyle: para,
        ]))
    }

    func testPaginationCoversAllText() {
        let text = String(repeating: "这是一段用于测试分页的中文正文，混入一些 English words too。\n", count: 80)
        let storage = makeStorage(text, font: NSFont.systemFont(ofSize: 16))
        let ranges = Paginator.pageRanges(storage: storage, width: 620, height: 600)
        XCTAssertGreaterThan(ranges.count, 2)
        // 页与页首尾相接，覆盖全文
        for (i, r) in ranges.enumerated() {
            XCTAssertGreaterThan(r.length, 0)
            if i > 0 {
                XCTAssertEqual(r.location, ranges[i - 1].upperBound)
            }
        }
        XCTAssertEqual(ranges.last?.upperBound, (text as NSString).length)
    }

    func testSmallerPageHeightYieldsMorePages() {
        let text = String(repeating: "段落内容示例。\n", count: 120)
        let storage = makeStorage(text, font: NSFont.systemFont(ofSize: 16))
        let few = Paginator.pageRanges(storage: storage, width: 620, height: 800)
        let many = Paginator.pageRanges(storage: storage, width: 620, height: 400)
        XCTAssertGreaterThan(many.count, few.count)
    }

    func testLargerFontYieldsMorePages() {
        let text = String(repeating: "字号影响分页结果。\n", count: 120)
        let small = Paginator.pageRanges(storage: makeStorage(text, font: NSFont.systemFont(ofSize: 12)),
                                         width: 620, height: 600)
        let large = Paginator.pageRanges(storage: makeStorage(text, font: NSFont.systemFont(ofSize: 28)),
                                         width: 620, height: 600)
        XCTAssertGreaterThanOrEqual(large.count, small.count)
    }

    func testEmptyAndTinyInput() {
        let storage = makeStorage("", font: NSFont.systemFont(ofSize: 16))
        XCTAssertTrue(Paginator.pageRanges(storage: storage, width: 600, height: 600).isEmpty)
        let one = makeStorage("字", font: NSFont.systemFont(ofSize: 16))
        XCTAssertEqual(Paginator.pageRanges(storage: one, width: 600, height: 600).count, 1)
    }
}

final class EncodingTests: XCTestCase {

    func testUtf8() throws {
        let original = "第一章 初见\n你好，世界。"
        let data = try XCTUnwrap(original.data(using: .utf8))
        XCTAssertEqual(TxtLoader.decode(data), original)
    }

    func testUtf8BOM() throws {
        let original = "你好，世界。"
        var data = Data([0xEF, 0xBB, 0xBF])
        data += try XCTUnwrap(original.data(using: .utf8))
        XCTAssertEqual(TxtLoader.decode(data), original)
    }

    func testGB18030() throws {
        let original = "第二章 雨夜\n门店不大。"
        let gbNS = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        let gb = String.Encoding(rawValue: gbNS)
        let data = try XCTUnwrap(original.data(using: gb))
        XCTAssertEqual(TxtLoader.decode(data), original)
    }

    func testUtf16LE() throws {
        let original = "第三章 旧书店"
        var data = Data([0xFF, 0xFE])
        data += try XCTUnwrap(original.data(using: .utf16LittleEndian))
        XCTAssertEqual(TxtLoader.decode(data), original)
    }

    func testNormalize() {
        let raw = "\r\n　　第一章　测试　\r\n\r\n  正文一行。  \n"
        let normalized = TxtLoader.normalize(raw)
        XCTAssertEqual(normalized, "第一章　测试\n正文一行。")
    }
}
