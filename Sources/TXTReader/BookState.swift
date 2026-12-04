import AppKit
import SwiftUI
import Combine

enum SidebarMode: String {
    case toc, search, history
}

/// 一本书的阅读记录（以 txt 文件为单位）
struct BookRecord: Codable, Identifiable {
    var path: String
    var title: String
    var chapterIndex: Int
    var chapterTitle: String
    var page: Int
    var totalPages: Int
    var timestamp: Date
    var id: String { path }
}

struct SearchResult: Identifiable {
    let id: Int
    let chapterIndex: Int
    let range: NSRange
    let snippetBefore: String
    let snippetMatch: String
    let snippetAfter: String
}

/// 书籍状态：加载、章节、分页、翻页、搜索、进度记忆
@MainActor
final class BookState: ObservableObject {
    static let shared = BookState()

    @Published private(set) var fileURL: URL?
    @Published var chapters: [Chapter] = []
    @Published var currentChapter: Int = 0
    @Published var pageRanges: [NSRange] = []
    @Published var currentPage: Int = 0
    @Published var immersive = false
    @Published var sidebarMode: SidebarMode? = .toc
    @Published private(set) var bookRecords: [BookRecord] = []
    @Published var searchQuery = ""
    @Published var searchResults: [SearchResult] = []
    @Published var isSearching = false
    @Published var activeMatch: NSRange?
    @Published var loadError: String?
    @Published var showSettingsPanel = false
    @Published var showFontPicker = false
    @Published private(set) var paginationKey = 0   // 触发视图刷新

    private(set) var normalized = ""
    private var attributedCache: (typKey: String, chapter: Int, attr: NSAttributedString)?
    private var pendingSize: CGSize = .zero
    private var paginationTask: Task<Void, Never>?
    private var pendingTargetLocation: Int?
    private var pendingRestorePage: Int?
    private var keyMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    private let d = UserDefaults.standard

    var typKey: String {
        let s = SettingsStore.shared
        return "\(s.fontName)|\(s.fontSize)|\(s.lineSpacing)|\(s.textColor.hexString)"
    }

    var fileName: String { fileURL?.lastPathComponent ?? "" }

    var currentChapterTitle: String {
        chapters.indices.contains(currentChapter) ? chapters[currentChapter].title : ""
    }

    var progressText: String {
        pageRanges.isEmpty ? "– / –" : "\(currentPage + 1) / \(pageRanges.count)"
    }

    private init() {
        loadBookRecords()
        // 清理旧版按章节存储的记忆数据
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("history:") {
            d.removeObject(forKey: key)
        }
        let s = SettingsStore.shared
        Publishers.Merge(
            s.$fontSize.dropFirst().map { _ in () },
            s.$lineSpacing.dropFirst().map { _ in () }
        )
        .merge(with: s.$fontName.dropFirst().map { _ in () })
        .merge(with: s.$themeMode.dropFirst().map { _ in () })
        .debounce(for: .milliseconds(150), scheduler: DispatchQueue.main)
        .sink { [weak self] _ in
            Task { @MainActor in self?.requestPagination() }
        }
        .store(in: &cancellables)
    }

    // MARK: 打开文件

    func openPanel() {
        let panel = NSOpenPanel()
        panel.title = "打开 TXT 文件"
        panel.allowedContentTypes = [.plainText, .text, .data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url: url)
    }

    func open(url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        switch TxtLoader.read(from: url) {
        case .failure(let error):
            loadError = error.localizedDescription
        case .success(let raw):
            loadError = nil
            normalized = TxtLoader.normalize(raw)
            chapters = ChapterParser.parse(normalized)
            fileURL = url
            attributedCache = nil
            let restore = d.integer(forKey: "lastChapter")
            let sameFile = d.string(forKey: "lastFile") == url.path
            if !sameFile { pendingRestorePage = nil }
            setChapter(sameFile && chapters.indices.contains(restore) ? restore : 0)
            var recent = d.stringArray(forKey: "recentFiles") ?? []
            recent.removeAll { $0 == url.path }
            recent.insert(url.path, at: 0)
            d.set(Array(recent.prefix(10)), forKey: "recentFiles")
            requestPagination()
        }
    }

    func restoreLastBookIfNeeded() {
        guard fileURL == nil, let path = d.string(forKey: "lastFile"),
              FileManager.default.fileExists(atPath: path) else { return }
        pendingRestorePage = d.integer(forKey: "lastPage")
        open(url: URL(fileURLWithPath: path))
    }

    private func saveProgress() {
        guard let url = fileURL else { return }
        d.set(url.path, forKey: "lastFile")
        d.set(currentChapter, forKey: "lastChapter")
        d.set(currentPage, forKey: "lastPage")
        recordBookProgress()
    }

    // MARK: 阅读记忆（以 txt 文件为单位，记录每本书读到的位置）

    private static let bookHistoryKey = "readingHistory"

    private func loadBookRecords() {
        guard let data = d.data(forKey: Self.bookHistoryKey),
              let list = try? Self.historyDecoder().decode([BookRecord].self, from: data) else {
            bookRecords = []
            return
        }
        // 文件已不存在的记录直接剔除
        bookRecords = list
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { $0.timestamp > $1.timestamp }
    }

    private func recordBookProgress() {
        guard let url = fileURL, chapters.indices.contains(currentChapter), !pageRanges.isEmpty else { return }
        var list = d.data(forKey: Self.bookHistoryKey)
            .flatMap { try? Self.historyDecoder().decode([BookRecord].self, from: $0) } ?? []
        let record = BookRecord(path: url.path,
                                title: url.lastPathComponent,
                                chapterIndex: currentChapter,
                                chapterTitle: chapters[currentChapter].title,
                                page: currentPage,
                                totalPages: pageRanges.count,
                                timestamp: Date())
        if let idx = list.firstIndex(where: { $0.path == url.path }) {
            list[idx] = record
        } else {
            list.append(record)
        }
        if let data = try? Self.historyEncoder.encode(list) {
            d.set(data, forKey: Self.bookHistoryKey)
        }
        bookRecords = list
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { $0.timestamp > $1.timestamp }
    }

    private static func historyDecoder() -> JSONDecoder {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .secondsSince1970
        return dec
    }

    private static let historyEncoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        return enc
    }()

    func clearBookRecords() {
        d.removeObject(forKey: Self.bookHistoryKey)
        bookRecords = []
    }

    /// 从记忆跳转：当前书直接跳位置，别的书先打开再跳
    func jumpToBook(_ record: BookRecord) {
        guard FileManager.default.fileExists(atPath: record.path) else { return }
        if record.path != fileURL?.path {
            open(url: URL(fileURLWithPath: record.path))
        }
        guard chapters.indices.contains(record.chapterIndex) else { return }
        pendingRestorePage = max(0, min(record.page, max(0, record.totalPages - 1)))
        setChapter(record.chapterIndex)
    }

    // MARK: 章节与翻页

    func setChapter(_ index: Int) {
        let clamped = max(0, min(chapters.count - 1, index))
        guard clamped >= 0 else { return }
        currentChapter = clamped
        currentPage = 0
        pageRanges = []   // 切章后清掉旧页，避免重排时误用旧章锚点
        activeMatch = nil
        requestPagination()
    }

    func nextPage() {
        guard !pageRanges.isEmpty else { return }
        if currentPage < pageRanges.count - 1 {
            currentPage += 1
            activeMatch = nil
        } else if currentChapter < chapters.count - 1 {
            setChapter(currentChapter + 1)
        }
    }

    func previousPage() {
        guard !pageRanges.isEmpty else { return }
        if currentPage > 0 {
            currentPage -= 1
            activeMatch = nil
        } else if currentChapter > 0 {
            let target = currentChapter - 1
            currentChapter = target
            pendingTargetLocation = chapters[target].location + max(0, chapters[target].length - 1)
            requestPagination()
        }
    }

    func toggleImmersive() { immersive.toggle() }

    func showSidebar(mode: SidebarMode) {
        if sidebarMode == mode {
            sidebarMode = nil
        } else {
            sidebarMode = mode
            if mode == .search { performSearch() }
        }
    }

    // MARK: 分页

    func requestPagination(size: CGSize? = nil) {
        if let s = size { pendingSize = s }
        paginationTask?.cancel()
        paginationTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            self?.repaginate()
        }
    }

    func repaginate() {
        guard !normalized.isEmpty, !chapters.isEmpty, pendingSize.width > 20 else { return }
        // 窗口尺寸/排版变化时，锚定当前页首字符：重排后跳到包含它的新页，保证阅读位置不变
        let anchor: Int? = pageRanges.indices.contains(currentPage) ? pageRanges[currentPage].location : nil
        let storage = NSTextStorage(attributedString: attributedForChapter(currentChapter))
        let ranges = Paginator.pageRanges(storage: storage, width: pendingSize.width, height: pendingSize.height)
        pageRanges = ranges

        if let target = pendingTargetLocation {
            pendingTargetLocation = nil
            if let idx = ranges.firstIndex(where: { NSLocationInRange(target, $0) }) {
                currentPage = idx
            }
        } else if let restore = pendingRestorePage {
            if ranges.indices.contains(restore) { currentPage = restore }
            pendingRestorePage = nil
        } else if let anchor, let idx = ranges.firstIndex(where: { NSLocationInRange(anchor, $0) }) {
            currentPage = idx
        } else if !ranges.indices.contains(currentPage) {
            currentPage = max(0, ranges.count - 1)
        }
        paginationKey += 1
        saveProgress()
    }

    func pageAttributed() -> NSAttributedString {
        guard pageRanges.indices.contains(currentPage) else { return NSAttributedString() }
        let r = pageRanges[currentPage]
        let full = attributedForChapter(currentChapter)
        let page = NSMutableAttributedString(attributedString: full.attributedSubstring(from: r))

        // 页首若处于段落中间，去掉该行错误的首行缩进
        if r.location > 0, r.location - 1 < normalized.utf16.count,
           (normalized as NSString).substring(with: NSRange(location: r.location - 1, length: 1)) != "\n" {
            if let nl = page.string.firstIndex(of: "\n") {
                let endIdx = page.string.distance(from: page.string.startIndex, to: nl)
                if let existing = page.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle {
                    let m = existing.mutableCopy() as! NSMutableParagraphStyle
                    m.firstLineHeadIndent = 0
                    page.addAttribute(.paragraphStyle, value: m, range: NSRange(location: 0, length: endIdx))
                }
            }
        }

        // 高亮搜索命中
        if let m = activeMatch, NSIntersectionRange(m, r).length > 0 {
            let local = NSRange(location: m.location - r.location, length: m.length)
            page.addAttribute(.backgroundColor, value: NSColor.systemYellow.withAlphaComponent(0.45), range: NSRange(location: max(0, local.location), length: local.length))
        }
        return page
    }

    private func attributedForChapter(_ index: Int) -> NSAttributedString {
        let key = typKey
        if let c = attributedCache, c.typKey == key, c.chapter == index {
            return c.attr
        }
        let s = SettingsStore.shared
        let attr = NSMutableAttributedString()

        let headingFont = s.makeBold(s.bodyFont.withSize(s.fontSize * 1.5))
        let headingPara = NSMutableParagraphStyle()
        headingPara.lineHeightMultiple = CGFloat(s.lineSpacing)
        headingPara.paragraphSpacing = CGFloat(s.fontSize) * 1.1
        headingPara.alignment = .left

        let bodyFont = s.bodyFont
        let bodyPara = NSMutableParagraphStyle()
        bodyPara.lineHeightMultiple = CGFloat(s.lineSpacing)
        bodyPara.paragraphSpacing = CGFloat(s.fontSize) * 0.35
        bodyPara.firstLineHeadIndent = CGFloat(s.fontSize) * 2
        bodyPara.alignment = .left

        let nsColor = NSColor(s.textColor)
        let title = chapters.indices.contains(index) ? chapters[index].title : ""
        attr.append(NSAttributedString(string: title + "\n", attributes: [
            .font: headingFont,
            .paragraphStyle: headingPara,
            .foregroundColor: nsColor,
        ]))
        if chapters.indices.contains(index) {
            let c = chapters[index]
            let ns = normalized as NSString
            let body = ns.substring(with: c.range)
            attr.append(NSAttributedString(string: body, attributes: [
                .font: bodyFont,
                .paragraphStyle: bodyPara,
                .foregroundColor: nsColor,
            ]))
        }
        attributedCache = (key, index, attr)
        return attr
    }

    // MARK: 搜索

    func performSearch() {
        let q = searchQuery.trimmingCharacters(in: .whitespaces)
        searchResults = []
        guard !q.isEmpty, !normalized.isEmpty else { return }
        isSearching = true
        let ns = normalized as NSString
        var results: [SearchResult] = []
        var searchRange = NSRange(location: 0, length: ns.length)
        while results.count < 300 {
            let found = ns.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], range: searchRange)
            guard found.location != NSNotFound, found.length > 0 else { break }
            let ci = ChapterParser.chapterIndex(at: found.location, in: chapters)
            let before = max(0, found.location - 18)
            let afterMax = min(ns.length, found.upperBound + 26)
            let seg = { (r: NSRange) in
                ns.substring(with: r).replacingOccurrences(of: "\n", with: " ")
            }
            results.append(SearchResult(
                id: found.location,
                chapterIndex: ci,
                range: found,
                snippetBefore: before < found.location ? seg(NSRange(location: before, length: found.location - before)) : "",
                snippetMatch: seg(found),
                snippetAfter: seg(NSRange(location: found.upperBound, length: afterMax - found.upperBound))
            ))
            searchRange = NSRange(location: found.upperBound, length: ns.length - found.upperBound)
            if searchRange.length <= 0 { break }
        }
        searchResults = results
        isSearching = false
    }

    func jump(to result: SearchResult) {
        activeMatch = result.range
        pendingTargetLocation = result.range.location
        currentChapter = result.chapterIndex
        currentPage = 0
        requestPagination()
    }

    // MARK: 快捷键

    func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            // 输入控件获得焦点时不拦截；正文视图只可选中文本、不可编辑，方向键仍翻页
            if let fr = event.window?.firstResponder {
                if let tv = fr as? NSTextView {
                    if tv.isEditable { return event }
                } else if fr is NSSlider || fr is NSTextField {
                    return event
                }
            }
            switch event.keyCode {
            case 123, 126, 116:  // ← ↑ PageUp
                self.previousPage()
                return nil
            case 124, 125, 121, 49:  // → ↓ PageDown Space
                self.nextPage()
                return nil
            case 53:  // Esc
                if self.immersive { self.immersive = false; return nil }
                return event
            default:
                return event
            }
        }
    }
}
