import SwiftUI
import UIKit

// MARK: - 颜色与尺寸

/// 统一的视觉规范：深红木色、米白底色、少量朱红点缀。
/// 所有颜色都提供浅色 / 深色两套值，适配系统外观。
enum Theme {
    static let background = Color(light: 0xF6F0E6, dark: 0x15100D)
    static let surface = Color(light: 0xFFFBF4, dark: 0x211915)
    static let surfaceMuted = Color(light: 0xF0E7DA, dark: 0x2C211B)
    static let textPrimary = Color(light: 0x2B1C16, dark: 0xF4EADF)
    static let textSecondary = Color(light: 0x7A675B, dark: 0xB7A595)
    static let textTertiary = Color(light: 0x9C8B7F, dark: 0x8B7B6E)
    static let accent = Color(light: 0xB5442F, dark: 0xE07A62)
    static let accentSoft = Color(light: 0xF3DDD4, dark: 0x3B241D)
    static let onAccent = Color(light: 0xFFF9F2, dark: 0x1B0F0B)
    static let stroke = Color(light: 0xE7DACB, dark: 0x3A2E26)
    static let divider = Color(light: 0xEDE2D5, dark: 0x33281F)
    static let positive = Color(light: 0x3E7A52, dark: 0x82CF9A)
    static let warning = Color(light: 0xA86C22, dark: 0xE1AC63)
    static let cool = Color(light: 0x5C5E6E, dark: 0xA6A8BA)

    // 红木筊杯（图形本身在两种外观下保持木色，只微调明度）
    static let woodLight = Color(light: 0xC46A46, dark: 0xCE7852)
    static let woodMid = Color(light: 0x8C3523, dark: 0x99422D)
    static let woodDark = Color(light: 0x571B11, dark: 0x632217)
    static let woodEdge = Color(light: 0x2A0C07, dark: 0x1F0805)
    static let gold = Color(light: 0xE0B27C, dark: 0xE8C08F)

    static let cardRadius: CGFloat = 26
    static let controlRadius: CGFloat = 16
    static let pagePadding: CGFloat = 20
}

extension DivinationResult {
    var tint: Color {
        switch self {
        case .sheng: return Theme.accent
        case .xiao: return Theme.warning
        case .yin: return Theme.cool
        }
    }
}

// MARK: - 颜色工具

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}

// MARK: - 卡片与页面背景

extension View {
    func cardStyle(padding: CGFloat = 18, radius: CGFloat = Theme.cardRadius) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.stroke.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 14, x: 0, y: 8)
    }

    func pageBackground() -> some View {
        self.background(Theme.background.ignoresSafeArea())
    }
}

// MARK: - 按钮样式

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration)
    }
}

private struct PrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.system(.headline, design: .default, weight: .semibold))
            .foregroundStyle(Theme.onAccent)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 20)
            .background(
                (isEnabled ? Theme.accent : Theme.accent.opacity(0.38)),
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration)
    }
}

private struct SecondaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.system(.headline, design: .default, weight: .semibold))
            .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .background(
                Theme.surface,
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - 通用小组件

/// 胶囊标签：用于标注当前输入方式、模拟结果等。
struct PillTag: View {
    let text: String
    var systemImage: String? = nil
    var tint: Color = Theme.textSecondary
    var background: Color = Theme.surfaceMuted

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
            }
            Text(text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(background, in: Capsule())
    }
}

struct IconCircleButton: View {
    let systemName: String
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 42, height: 42)
                .background(Theme.surface, in: Circle())
                .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// 掷筊页底部的小操作按钮（图标 + 文字）。
struct ControlButton: View {
    let title: String
    let systemImage: String
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isEnabled ? Theme.textSecondary : Theme.textTertiary.opacity(0.6))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.stroke.opacity(0.85), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}
