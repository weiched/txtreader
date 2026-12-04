import SwiftUI

struct SettingsPanel: View {
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var book: BookState
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("阅读设置")
                .font(.system(size: 14, weight: .semibold))

            themeSection
            backgroundSection
            fontSection
            sizeSection
            spacingSection
            textColorSection
            opacitySection
        }
        .padding(18)
        .background(.regularMaterial)
    }

    // MARK: 主题

    private var themeSection: some View {
        SettingRow(title: "主题") {
            HStack(spacing: 8) {
                ForEach(ThemeMode.allCases) { mode in
                    Button {
                        settings.themeMode = mode
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 15, weight: .medium))
                            Text(mode.label)
                                .font(.system(size: 11))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 9)
                                .fill(settings.themeMode == mode ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .strokeBorder(settings.themeMode == mode ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: settings.themeMode == mode ? 1.5 : 1)
                        )
                        .foregroundStyle(settings.themeMode == mode ? Color.accentColor : .primary.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: 背景

    private var backgroundSection: some View {
        SettingRow(title: "背景") {
            VStack(spacing: 8) {
                swatchGrid(SettingsStore.bgPalette,
                           selectedHex: settings.currentBgHex) { settings.setBgColor($0) }
                HStack {
                    Spacer()
                    ColorPicker("", selection: customBgBinding, supportsOpacity: false)
                        .labelsHidden()
                        .scaleEffect(0.85)
                        .frame(width: 26, height: 26)
                        .help("自定义背景色")
                }
            }
        }
    }

    private var customBgBinding: Binding<Color> {
        Binding(
            get: { Color(hex: settings.currentBgHex) },
            set: { settings.setBgColor($0.hexString) }
        )
    }

    // MARK: 字体

    private var fontSection: some View {
        SettingRow(title: "字体") {
            Button {
                book.showFontPicker = true
            } label: {
                HStack {
                    Text(settings.fontName)
                        .font(.system(size: 13))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.primary.opacity(0.06))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $book.showFontPicker, arrowEdge: .bottom) {
                FontPickerView()
            }
        }
    }

    // MARK: 字号 / 间距 / 透明度

    private var sizeSection: some View {
        SettingRow(title: "字号") {
            HStack(spacing: 10) {
                Slider(value: $settings.fontSize, in: 12...36, step: 1)
                Text("\(Int(settings.fontSize))")
                    .font(.system(size: 12).monospacedDigit())
                    .frame(width: 26, alignment: .trailing)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var spacingSection: some View {
        SettingRow(title: "间距") {
            HStack(spacing: 10) {
                Slider(value: $settings.lineSpacing, in: 1.2...3.0, step: 0.1)
                Text(String(format: "%.1f", settings.lineSpacing))
                    .font(.system(size: 12).monospacedDigit())
                    .frame(width: 26, alignment: .trailing)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var textColorSection: some View {
        SettingRow(title: "文字颜色") {
            VStack(spacing: 8) {
                swatchGrid(SettingsStore.textPalette,
                           selectedHex: settings.currentTextHex) { settings.setTextColor($0) }
                HStack {
                    Spacer()
                    ColorPicker("", selection: customTextBinding, supportsOpacity: false)
                        .labelsHidden()
                        .scaleEffect(0.85)
                        .frame(width: 26, height: 26)
                        .help("自定义文字颜色")
                }
            }
        }
    }

    private var customTextBinding: Binding<Color> {
        Binding(
            get: { Color(hex: settings.currentTextHex) },
            set: { settings.setTextColor($0.hexString) }
        )
    }

    /// 色板网格：每行 5 个
    private func swatchGrid(_ palette: [String], selectedHex: String, onPick: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 10) {
            ForEach(palette, id: \.self) { hex in
                SwatchButton(color: Color(hex: hex),
                             isSelected: selectedHex.caseInsensitiveCompare(hex) == .orderedSame) {
                    onPick(hex)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var opacitySection: some View {
        SettingRow(title: "透明度") {
            HStack(spacing: 10) {
                Slider(value: $settings.opacity, in: 0.3...1.0, step: 0.05)
                Text("\(Int(round(settings.opacity * 100)))%")
                    .font(.system(size: 12).monospacedDigit())
                    .frame(width: 36, alignment: .trailing)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// 字体选择器：全部系统字体 + 搜索 + 按字体本身样式预览
struct FontPickerView: View {
    @EnvironmentObject var settings: SettingsStore
    @State private var query = ""

    private var commonFonts: [String] {
        SettingsStore.preferredFonts.filter { isInstalled($0) && matches($0) }
    }

    private var otherFonts: [String] {
        SettingsStore.allFontFamilies.filter { !SettingsStore.preferredFonts.contains($0) && matches($0) }
    }

    private var isInstalled: (String) -> Bool {
        let installed = Set(SettingsStore.allFontFamilies)
        return { installed.contains($0) }
    }

    private func matches(_ name: String) -> Bool {
        query.isEmpty || name.localizedStandardContains(query)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField("搜索字体…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !query.isEmpty {
                    Button {
                        query = ""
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
                    .fill(Color.primary.opacity(0.06))
            )

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if !commonFonts.isEmpty {
                        sectionHeader("常用")
                        ForEach(commonFonts, id: \.self) { row($0) }
                    }
                    if !otherFonts.isEmpty {
                        sectionHeader("全部字体")
                        ForEach(otherFonts, id: \.self) { row($0) }
                    }
                    if commonFonts.isEmpty && otherFonts.isEmpty {
                        Text("未找到字体")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 30)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(12)
        .frame(width: 300, height: 400)
        .background(.regularMaterial)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }

    private func row(_ family: String) -> some View {
        let selected = family == settings.fontName
        return Button {
            settings.fontName = family
        } label: {
            HStack {
                Text(family)
                    .font(previewFont(family))
                    .lineLimit(1)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(selected ? Color.accentColor.opacity(0.12) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func previewFont(_ family: String) -> Font {
        if let ns = NSFont(name: family, size: 13) {
            return Font.custom(ns.fontName, size: 13)
        }
        return .system(size: 13)
    }
}
