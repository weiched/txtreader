import SwiftUI

@main
struct TXTReaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var settings = SettingsStore.shared
    @StateObject private var book = BookState.shared
    @StateObject private var theme = ThemeManager.shared

    var body: some Scene {
        WindowGroup("阅读器", id: "main") {
            RootView()
                .environmentObject(settings)
                .environmentObject(book)
                .environmentObject(theme)
                .frame(minWidth: 400, minHeight: 300)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 980, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开 TXT 文件…") { BookState.shared.openPanel() }
                    .keyboardShortcut("o")
            }
            CommandMenu("阅读") {
                Button("上一页") { BookState.shared.previousPage() }
                    .keyboardShortcut("[", modifiers: .command)
                Button("下一页") { BookState.shared.nextPage() }
                    .keyboardShortcut("]", modifiers: .command)
                Divider()
                Button("沉浸阅读") { BookState.shared.toggleImmersive() }
                    .keyboardShortcut("i", modifiers: [.command, .shift])
                Divider()
                Button("目录") { BookState.shared.showSidebar(mode: .toc) }
                    .keyboardShortcut("t", modifiers: .command)
                Button("搜索") { BookState.shared.showSidebar(mode: .search) }
                    .keyboardShortcut("f", modifiers: .command)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = SettingsStore.shared
        handleLaunchArguments()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first { BookState.shared.open(url: url) }
    }

    /// 支持：`TXTReader book.txt` 直接打开；`--snapshot out.png [--mode dark|light|immersive|settings] [book.txt]`
    @MainActor
    private func handleLaunchArguments() {
        let args = CommandLine.arguments
        let snapshotIdx = args.firstIndex(of: "--snapshot")
        let modeIdx = args.firstIndex(of: "--mode")
        let mode: String? = modeIdx.flatMap { idx in args.indices.contains(idx + 1) ? args[idx + 1] : nil }
        let bookPath = args.dropFirst(2).first { $0.hasSuffix(".txt") && FileManager.default.fileExists(atPath: $0) }
            ?? args.first { $0.hasSuffix(".txt") && FileManager.default.fileExists(atPath: $0) }

        switch mode {
        case "dark": SettingsStore.shared.themeMode = .dark
        case "light": SettingsStore.shared.themeMode = .light
        default: break
        }

        if let bookPath {
            BookState.shared.open(url: URL(fileURLWithPath: bookPath))
        } else if snapshotIdx == nil {
            BookState.shared.restoreLastBookIfNeeded()
        }

        if let sizeIdx = args.firstIndex(of: "--size"), args.indices.contains(sizeIdx + 1) {
            let parts = args[sizeIdx + 1].split(separator: "x").compactMap { Double($0) }
            if parts.count == 2 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if let w = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 200 }) {
                        let f = w.frame
                        w.setFrame(CGRect(x: f.minX, y: f.maxY - parts[1],
                                          width: parts[0], height: parts[1]), display: true)
                    }
                }
            }
        }

        switch mode {
        case "immersive":
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { BookState.shared.immersive = true }
        case "settings":
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { BookState.shared.showSettingsPanel = true }
        case "fonts":
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { BookState.shared.showSettingsPanel = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { BookState.shared.showFontPicker = true }
        case "history":
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { BookState.shared.sidebarMode = .history }
        case "setstyle":
            // 调试：写入一组设置，用于验证持久化往返
            let s = SettingsStore.shared
            s.fontName = "Songti SC"
            s.fontSize = 20
            s.lineSpacing = 2.4
            s.setTextColor("#6B4F3A")
            s.setBgColor("#EAF2E5")
            s.opacity = 0.9
        default: break
        }

        if let snapshotIdx, args.indices.contains(snapshotIdx + 1) {
            let out = args[snapshotIdx + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                Self.captureWindow(to: out)
                NSApp.terminate(nil)
            }
        }
    }

    /// 把主窗口内容渲染为 PNG（截取自身窗口，无需屏幕录制权限）
    static func captureWindow(to path: String) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 200 }) else {
            print("快照失败：找不到窗口")
            return
        }
        // 优先直接抓取真实窗口位图（含弹出面板等上方窗口）
        let frame = window.frame
        // CG 全局坐标原点在「主屏」左上角；AppKit 的主屏是原点为 (0,0) 的那块
        let primaryHeight = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.height
            ?? frame.maxY
        let cgBounds = CGRect(x: frame.minX, y: primaryHeight - frame.maxY,
                              width: frame.width, height: frame.height)
        if let cg = CGWindowListCreateImage(
            cgBounds,
            [.optionOnScreenAboveWindow, .optionIncludingWindow],
            CGWindowID(window.windowNumber),
            [.bestResolution, .boundsIgnoreFraming]
        ), let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
            print("快照已保存: \(path)")
            return
        }
        // 回退：PDF 渲染
        guard let content = window.contentView else { return }
        let pdf = content.dataWithPDF(inside: content.bounds)
        guard let image = NSImage(data: pdf) else { return }
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(content.bounds.width * scale),
            pixelsHigh: Int(content.bounds.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return }
        rep.size = content.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: content.bounds)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: path))
        print("快照已保存: \(path)")
    }
}
