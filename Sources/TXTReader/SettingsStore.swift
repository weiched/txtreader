import AppKit
import SwiftUI

enum ThemeMode: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var label: String {
        switch self {
        case .light: return "浅色"
        case .dark: return "深色"
        case .system: return "跟随系统"
        }
    }
    var icon: String {
        switch self {
        case .light: return "sun.max"
        case .dark: return "moon"
        case .system: return "circle.lefthalf.filled"
        }
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b: Double
        switch s.count {
        case 6:
            r = Double((v >> 16) & 0xFF) / 255
            g = Double((v >> 8) & 0xFF) / 255
            b = Double(v & 0xFF) / 255
        case 3:
            r = Double((v >> 8) & 0xF) / 15
            g = Double((v >> 4) & 0xF) / 15
            b = Double(v & 0xF) / 15
        default:
            r = 0; g = 0; b = 0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    var hexString: String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return String(format: "#%02X%02X%02X",
                      Int(round(ns.redComponent * 255)),
                      Int(round(ns.greenComponent * 255)),
                      Int(round(ns.blueComponent * 255)))
    }
}

/// 全局阅读设置，持久化到 UserDefaults
/// 背景色 / 文字色按主题（浅色、深色）各记忆一套，切换主题时同时切换
@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()
    private let d = UserDefaults.standard

    static let bgPalette = ["#FFFFFF", "#F7F2E7", "#FAF3DC", "#EAF2E5", "#E9F1F8", "#EFEFED", "#1E1E21", "#2A2A30"]
    static let textPalette = [
        "#000000", "#333333", "#663399", "#34495E", "#3E5C5B",
        "#6B4F3A", "#8A8A8A", "#B8B2A7", "#D8D8DA", "#FFFFFF",
    ]
    /// 常用字体（排在选择器最前面）
    static let preferredFonts = [
        "PingFang SC", "Hiragino Sans GB", "Songti SC", "Kaiti SC", "STFangsong",
        "Yuanti SC", "Baoli SC", "Lantinghei SC", "Menlo", "Charter", "Georgia",
        "Palatino", "Avenir Next", "Helvetica Neue", "Times New Roman",
    ]
    /// 系统全部字体族
    static let allFontFamilies: [String] = NSFontManager.shared.availableFontFamilies
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }

    @Published var themeMode: ThemeMode { didSet { d.set(themeMode.rawValue, forKey: "themeMode"); applySystemAppearance() } }
    @Published var fontName: String { didSet { d.set(fontName, forKey: "fontName") } }
    @Published var fontSize: Double { didSet { d.set(fontSize, forKey: "fontSize") } }
    @Published var lineSpacing: Double { didSet { d.set(lineSpacing, forKey: "lineSpacing") } }
    @Published var opacity: Double { didSet { d.set(opacity, forKey: "opacity") } }

    // 每套主题各自记忆的背景/文字颜色
    @Published private(set) var bgHexForLight: String { didSet { d.set(bgHexForLight, forKey: "bgHexLight") } }
    @Published private(set) var bgHexForDark: String { didSet { d.set(bgHexForDark, forKey: "bgHexDark") } }
    @Published private(set) var textHexForLight: String { didSet { d.set(textHexForLight, forKey: "textHexLight") } }
    @Published private(set) var textHexForDark: String { didSet { d.set(textHexForDark, forKey: "textHexDark") } }

    var isDark: Bool { ThemeManager.shared.isDark }

    init() {
        themeMode = ThemeMode(rawValue: d.string(forKey: "themeMode") ?? "") ?? .light
        let savedFont = d.string(forKey: "fontName") ?? "PingFang SC"
        let fontUsable = NSFont(name: savedFont, size: 16) != nil
            || NSFontManager.shared.availableFontFamilies.contains(savedFont)
        fontName = fontUsable ? savedFont : "PingFang SC"
        let fs = d.double(forKey: "fontSize")
        fontSize = fs == 0 ? 16 : min(36, max(12, fs))
        let ls = d.double(forKey: "lineSpacing")
        lineSpacing = ls == 0 ? 1.8 : min(3.0, max(1.2, ls))
        let op = d.double(forKey: "opacity")
        opacity = op == 0 ? 1.0 : min(1.0, max(0.3, op))
        bgHexForLight = d.string(forKey: "bgHexLight") ?? Self.bgPalette[1]
        bgHexForDark = d.string(forKey: "bgHexDark") ?? "#1E1E21"
        textHexForLight = d.string(forKey: "textHexLight") ?? Self.textPalette[1]
        textHexForDark = d.string(forKey: "textHexDark") ?? "#D8D8DA"
        // 清理旧版颜色选择的键
        for k in ["bgChoice", "customBgHex", "textChoice", "customTextHex", "userTouchedBg", "userTouchedText"] {
            d.removeObject(forKey: k)
        }
        applySystemAppearance()
    }

    func applySystemAppearance() {
        switch themeMode {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system: NSApp.appearance = nil
        }
        ThemeManager.shared.refresh()
    }

    // MARK: 当前主题的颜色

    var currentBgHex: String { isDark ? bgHexForDark : bgHexForLight }
    var currentTextHex: String { isDark ? textHexForDark : textHexForLight }

    func setBgColor(_ hex: String) {
        let v = hex.uppercased()
        if isDark { bgHexForDark = v } else { bgHexForLight = v }
    }

    func setTextColor(_ hex: String) {
        let v = hex.uppercased()
        if isDark { textHexForDark = v } else { textHexForLight = v }
    }

    var backgroundColor: Color { Color(hex: currentBgHex) }
    var textColor: Color { Color(hex: currentTextHex) }

    var bodyFont: NSFont {
        if let f = NSFont(name: fontName, size: fontSize) { return f }
        // 家族名（如 "Yuanti SC"）走 NSFontManager 转换
        return NSFontManager.shared.convert(NSFont.systemFont(ofSize: fontSize), toFamily: fontName)
    }

    func makeBold(_ font: NSFont) -> NSFont {
        NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
    }
}
