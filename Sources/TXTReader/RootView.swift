import SwiftUI

struct RootView: View {
    @EnvironmentObject var book: BookState
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var theme: ThemeManager

    @State private var isDropTargeted = false
    @State private var immersiveBarVisible = false
    @State private var immersiveBarHover = false
    @State private var topZoneHover = false

    var body: some View {
        ZStack {
            settings.backgroundColor.ignoresSafeArea()

            VStack(spacing: 0) {
                if !book.immersive { HeaderBar() }
                HStack(spacing: 0) {
                    if !book.immersive, book.sidebarMode != nil {
                        SidebarView()
                        Divider()
                    }
                    mainArea
                }
            }

            if book.immersive {
                immersiveOverlay
            }
        }
        .opacity(settings.opacity)
        .background(WindowConfigurator().ignoresSafeArea())
        .overlay(dropHighlight)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            book.open(url: url)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .onAppear { book.installKeyMonitor() }
        .alert("无法打开文件", isPresented: Binding(
            get: { book.loadError != nil },
            set: { if !$0 { book.loadError = nil } }
        )) {
            Button("好") { book.loadError = nil }
        } message: {
            Text(book.loadError ?? "")
        }
    }

    // MARK: - 主阅读区

    private var mainArea: some View {
        VStack(spacing: 0) {
            readingCanvas
            if !book.immersive {
                pagerBar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(settings.backgroundColor)
    }

    private var readingCanvas: some View {
        GeometryReader { geo in
            let topPad: CGFloat = book.immersive ? 34 : 18
            let bottomPad: CGFloat = book.immersive ? 26 : 12
            let colW = min(geo.size.width - 88, 720)
            let marginW = max((geo.size.width - colW) / 2, 0)
            let pageH = max(geo.size.height - topPad - bottomPad, 40)
            let pageSize = CGSize(width: colW, height: pageH)

            ZStack(alignment: .topLeading) {
                if book.fileURL == nil {
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    PageTextView(text: book.pageAttributed(), width: colW)
                        .frame(width: colW, height: pageH)
                        .padding(.leading, marginW)
                        .padding(.top, topPad)
                }

                // 点击左右空白翻页
                HStack(spacing: colW) {
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture { book.previousPage() }
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture { book.nextPage() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(book.fileURL != nil)
            }
            .onChange(of: pageSize) { _, newSize in
                book.requestPagination(size: newSize)
            }
            .onAppear {
                book.requestPagination(size: pageSize)
            }
        }
    }

    private var pagerBar: some View {
        HStack(spacing: 16) {
            roundChevron("chevron.left") { book.previousPage() }
            Text(book.progressText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 52)
            roundChevron("chevron.right") { book.nextPage() }
        }
        .frame(height: 44)
    }

    private func roundChevron(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(0.06)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "book")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(Color.accentColor.opacity(0.75))
            Text("更纯粹的阅读体验")
                .font(.system(size: 20, weight: .semibold))
            Text("将 txt 文件拖入窗口，或点击下方按钮打开\n支持 UTF-8 / GBK 等常见编码")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                book.openPanel()
            } label: {
                Text("打开 TXT 文件")
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 9)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
        }
        .padding(30)
    }

    // MARK: - 沉浸模式

    private var immersiveOverlay: some View {
        VStack(spacing: 0) {
            // 鼠标移到顶部浮现工具条
            Color.clear
                .frame(height: 40)
                .contentShape(Rectangle())
                .onHover { hovering in
                    topZoneHover = hovering
                    withAnimation(.easeInOut(duration: 0.18)) {
                        immersiveBarVisible = hovering || immersiveBarHover
                    }
                }

            if immersiveBarVisible {
                immersiveBar
                    .padding(.top, 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .onHover { hovering in
                        immersiveBarHover = hovering
                        withAnimation(.easeInOut(duration: 0.18)) {
                            immersiveBarVisible = hovering || topZoneHover
                        }
                    }
            }

            Spacer()
        }
        .task(id: immersiveBarVisible) {
            guard immersiveBarVisible else { return }
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if !Task.isCancelled, !immersiveBarHover, !topZoneHover {
                withAnimation(.easeInOut(duration: 0.25)) { immersiveBarVisible = false }
            }
        }
    }

    private var immersiveBar: some View {
        HStack(spacing: 14) {
            Text(book.currentChapterTitle)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .frame(maxWidth: 260, alignment: .leading)
            Text(book.progressText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { book.immersive = false }
            } label: {
                Label("退出沉浸阅读", systemImage: "arrow.down.right.and.arrow.up.left")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .keyboardShortcut(.escape, modifiers: [])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            Capsule().fill(.regularMaterial)
                .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        )
        .padding(.horizontal, 40)
    }

    // MARK: - 拖放高亮

    private var dropHighlight: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.accentColor.opacity(0.08))
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2.5, dash: [8, 5]))
            Text("松开以打开 TXT 文件")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.accentColor)
        }
        .padding(14)
        .opacity(isDropTargeted ? 1 : 0)
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
    }
}
