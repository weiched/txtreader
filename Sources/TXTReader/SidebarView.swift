import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var book: BookState
    @EnvironmentObject var theme: ThemeManager
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            if book.sidebarMode == .search {
                searchField
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
            }
            switch book.sidebarMode {
            case .search:
                searchResults
            case .history:
                historyList
            default:
                chapterList
            }
        }
        .frame(width: 216)
        .background(sidebarBackground)
    }

    private var sidebarBackground: some View {
        Rectangle().fill(theme.isDark ? Color(hex: "#1B1B1E") : Color(hex: "#F9F8F5"))
    }

    // MARK: - 目录

    private var chapterList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(book.chapters) { chapter in
                        ChapterRow(chapter: chapter, isCurrent: chapter.id == book.currentChapter)
                            .id(chapter.id)
                            .onTapGesture { book.setChapter(chapter.id) }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .onChange(of: book.currentChapter) { _, newValue in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
            .onAppear {
                proxy.scrollTo(book.currentChapter, anchor: .center)
            }
        }
    }

    // MARK: - 搜索

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            TextField("搜索全文…", text: $book.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .onSubmit { book.performSearch() }
                .onChange(of: book.searchQuery) { _, _ in
                    searchTask?.cancel()
                    searchTask = Task {
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        guard !Task.isCancelled else { return }
                        book.performSearch()
                    }
                }
            if !book.searchQuery.isEmpty {
                Button {
                    book.searchQuery = ""
                    book.searchResults = []
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
        )
    }

    private var searchResults: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                if book.searchQuery.isEmpty {
                    EmptyHint(text: "输入关键词，搜索全文")
                } else if book.searchResults.isEmpty && !book.isSearching {
                    EmptyHint(text: "未找到「\(book.searchQuery)」")
                } else {
                    ForEach(book.searchResults) { result in
                        SearchResultRow(result: result)
                            .onTapGesture { book.jump(to: result) }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
    }

    // MARK: - 阅读记忆（按 txt 文件）

    private var historyList: some View {
        VStack(spacing: 0) {
            if book.bookRecords.isEmpty {
                EmptyHint(text: "暂无阅读记录\n打开过的 txt 会自动记录在这里")
            } else {
                HStack {
                    Text("共 \(book.bookRecords.count) 本")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        book.clearBookRecords()
                    } label: {
                        Text("清空")
                            .font(.system(size: 11))
                            .foregroundStyle(.red.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 4)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(book.bookRecords) { record in
                            BookRecordRow(record: record)
                                .contentShape(Rectangle())
                                .onTapGesture { book.jumpToBook(record) }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private struct ChapterRow: View {
    let chapter: Chapter
    let isCurrent: Bool
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        Text(chapter.title)
            .font(.system(size: 13))
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isCurrent ? Color.accentColor.opacity(0.16) : Color.clear)
            )
            .foregroundStyle(isCurrent ? Color.accentColor : (theme.isDark ? Color.white.opacity(0.72) : Color.black.opacity(0.66)))
            .contentShape(Rectangle())
    }
}

private struct SearchResultRow: View {
    let result: SearchResult
    @EnvironmentObject var theme: ThemeManager
    @EnvironmentObject var book: BookState

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Color.accentColor)
            snippet
                .font(.system(size: 12))
                .foregroundStyle(theme.isDark ? Color.white.opacity(0.6) : Color.black.opacity(0.55))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.clear)
        )
        .contentShape(Rectangle())
    }

    private var title: String {
        "第 \(result.chapterIndex + 1) 章 · \(book.chapters.indices.contains(result.chapterIndex) ? book.chapters[result.chapterIndex].title : "")"
    }

    private var snippet: some View {
        Text(result.snippetBefore)
            .fontWeight(.regular)
        + Text(result.snippetMatch).fontWeight(.bold).foregroundColor(.accentColor)
        + Text(result.snippetAfter)
    }
}

private struct EmptyHint: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 30)
    }
}

private struct BookRecordRow: View {
    let record: BookRecord
    @EnvironmentObject var book: BookState
    @EnvironmentObject var theme: ThemeManager

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    private var isCurrent: Bool {
        record.path == book.fileURL?.path
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(record.title)
                .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isCurrent ? Color.accentColor : (theme.isDark ? Color.white.opacity(0.82) : Color.black.opacity(0.74)))
            HStack {
                Text(positionText)
                    .lineLimit(1)
                Spacer()
                Text(Self.relativeFormatter.localizedString(for: record.timestamp, relativeTo: Date()))
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isCurrent ? Color.accentColor.opacity(0.1) : Color.clear)
        )
    }

    private var positionText: String {
        let chapter = "第 \(record.chapterIndex + 1) 章 · \(record.chapterTitle)"
        if isCurrent, record.chapterIndex == book.currentChapter {
            return "当前 · 第 \(record.page + 1) / \(record.totalPages) 页"
        }
        return "\(chapter) · 第 \(min(record.page + 1, record.totalPages)) / \(record.totalPages) 页"
    }
}
