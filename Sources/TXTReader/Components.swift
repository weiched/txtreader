import SwiftUI

// MARK: - 通用小组件

struct ToolButton: View {
    let icon: String
    let label: String
    var isActive = false
    var compact = false
    let action: () -> Void
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .frame(height: 17)
                Text(label)
                    .font(.system(size: 10))
            }
            // 整个按钮矩形都是可点击热区，而不仅是图标文字
            .frame(width: compact ? 42 : 50, height: 42)
            .contentShape(Rectangle())
            .foregroundStyle(isActive ? Color.accentColor : (theme.isDark ? Color.white.opacity(0.82) : Color.black.opacity(0.72)))
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isActive ? Color.accentColor.opacity(0.12) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .help(label)
    }
}

struct SwatchButton: View {
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(color)
                .frame(width: 24, height: 24)
                .overlay(
                    Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .overlay(
                    Circle().strokeBorder(Color.accentColor, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                        .padding(-4)
                )
        }
        .buttonStyle(.plain)
    }
}

struct SettingRow<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            content
        }
    }
}
