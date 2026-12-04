import AppKit

/// 跟踪系统外观变化
@MainActor
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()
    @Published private(set) var isDark = false

    private init() {
        refresh()
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChanged"), object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        let name = NSApp.effectiveAppearance.bestMatch(from: [
            NSAppearance.Name("NSAppearanceNameAqua"),
            NSAppearance.Name("NSAppearanceNameDarkAqua"),
        ]) ?? NSAppearance.Name("NSAppearanceNameAqua")
        let dark = name.rawValue.contains("Dark")
        if dark != isDark {
            isDark = dark
        }
    }
}
