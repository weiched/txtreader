import SwiftUI

struct HeaderBar: View {
    @EnvironmentObject var book: BookState
    @EnvironmentObject var theme: ThemeManager
    @EnvironmentObject var settings: SettingsStore

    @State private var narrow = false

    var body: some View {
        headerStack(showTitle: !narrow, compact: narrow)
            .padding(.leading, narrow ? 72 : 78)   // 避开红绿灯按钮，窄窗时尽量靠左
            .padding(.trailing, narrow ? 8 : 12)
            .padding(.vertical, 6)
            .frame(height: 54)
            .background(headerBackground)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { narrow = geo.size.width < 580 }
                        .onChange(of: geo.size.width) { _, width in
                            narrow = width < 580
                        }
                }
            )
    }

    private func headerStack(showTitle: Bool, compact: Bool) -> some View {
        HStack(spacing: compact ? 2 : 6) {
            ToolButton(icon: "sidebar.leading", label: "目录",
                       isActive: book.sidebarMode == .toc, compact: compact) {
                book.showSidebar(mode: .toc)
            }
            ToolButton(icon: "magnifyingglass", label: "搜索",
                       isActive: book.sidebarMode == .search, compact: compact) {
                book.showSidebar(mode: .search)
            }
            ToolButton(icon: "clock.arrow.circlepath", label: "记忆",
                       isActive: book.sidebarMode == .history, compact: compact) {
                book.showSidebar(mode: .history)
            }

            Spacer()

            if showTitle {
                Text(book.fileName.isEmpty ? "阅读器" : book.fileName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.isDark ? Color.white.opacity(0.9) : Color.black.opacity(0.8))
                    .lineLimit(1)
                    .frame(maxWidth: 220)
            }

            Spacer()

            ToolButton(icon: "chevron.left", label: "上一页", compact: compact) { book.previousPage() }
            ToolButton(icon: "chevron.right", label: "下一页", compact: compact) { book.nextPage() }
            ToolButton(icon: "arrow.up.backward.and.arrow.down.forward", label: "沉浸阅读", compact: compact) {
                book.toggleImmersive()
            }
            ToolButton(icon: "ellipsis", label: "设置", isActive: book.showSettingsPanel, compact: compact) {
                book.showSettingsPanel.toggle()
            }
            .popover(isPresented: $book.showSettingsPanel, arrowEdge: .bottom) {
                SettingsPanel()
                    .frame(width: 320)
            }
        }
    }

    private var headerBackground: some View {
        Rectangle().fill(theme.isDark ? Color(hex: "#232326") : Color(hex: "#F4F3F0"))
    }
}
