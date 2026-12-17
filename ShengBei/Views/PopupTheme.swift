import SwiftUI

/// 弹窗式界面的配色：白底圆角卡片、深色文字、蓝色胶囊主按钮。
/// 对照抖音原片的苹果风格弹窗；杯子在两种外观下都保持白色陶瓷质感。
enum PopupTheme {
    static let card = Color(light: 0xFFFFFF, dark: 0x1D1C1B)
    static let ink = Color(light: 0x1C1B19, dark: 0xF6F3EE)
    static let ink2 = Color(light: 0x6F6A63, dark: 0xB4ACA2)
    static let ink3 = Color(light: 0xA09A92, dark: 0x8A837A)
    static let field = Color(light: 0xF4F3F1, dark: 0x2A2927)
    static let blue = Color(light: 0x1668F3, dark: 0x3B82F6)
    static let blueSoft = Color(light: 0xEAF1FF, dark: 0x1E2A44)
    static let seal = Color(light: 0xB5442F, dark: 0xE07A62)
    static let ok = Color(light: 0x2F9E63, dark: 0x5CC08A)
    static let warn = Color(light: 0xB8761F, dark: 0xE1AC63)
    static let hair = Color.primary.opacity(0.08)

    // 筊杯：白色陶瓷，侧面厚度用略深的暖灰
    static let cupEdge = Color(light: 0xBDB6AD, dark: 0x6E6860)
    static let cupStroke = Color.black.opacity(0.16)
    static let cupShadow = Color.black.opacity(0.18)

    static let cardRadius: CGFloat = 40
}

extension DivinationResult {
    /// 弹窗里结果大字的颜色。
    var popupTint: Color {
        switch self {
        case .sheng: return PopupTheme.seal
        case .xiao: return PopupTheme.warn
        case .yin: return PopupTheme.ink2
        }
    }
}

// MARK: - 按钮

struct PopupPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PopupPrimaryBody(configuration: configuration)
    }
}

private struct PopupPrimaryBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .background(
                (isEnabled ? PopupTheme.blue : PopupTheme.blue.opacity(0.4)),
                in: Capsule()
            )
            .shadow(color: PopupTheme.blue.opacity(isEnabled ? 0.28 : 0), radius: 12, x: 0, y: 6)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct PopupGhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PopupGhostBody(configuration: configuration)
    }
}

private struct PopupGhostBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(isEnabled ? PopupTheme.ink : PopupTheme.ink3)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 10)
            .background(PopupTheme.field, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - 小组件

/// 弹窗里的小胶囊标签：输入方式、模拟结果、状态提示。
struct PopupPill: View {
    enum Kind {
        case plain
        case blue
        case ok
        case warn
        case seal
    }

    let text: String
    var kind: Kind = .plain

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch kind {
        case .plain: return PopupTheme.ink2
        case .blue: return PopupTheme.blue
        case .ok: return PopupTheme.ok
        case .warn: return PopupTheme.warn
        case .seal: return PopupTheme.seal
        }
    }

    private var background: Color {
        switch kind {
        case .plain: return PopupTheme.field
        case .blue: return PopupTheme.blueSoft
        case .ok: return PopupTheme.ok.opacity(0.14)
        case .warn: return PopupTheme.warn.opacity(0.15)
        case .seal: return PopupTheme.seal.opacity(0.12)
        }
    }
}

/// 卡片左上角 / 右上角的圆形小图标按钮。
struct PopupIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PopupTheme.ink2)
                .frame(width: 32, height: 32)
                .background(PopupTheme.field, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
