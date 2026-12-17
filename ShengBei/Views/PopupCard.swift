import SwiftUI

/// 弹窗背后的模糊背景：模拟「App 画面被弹窗盖住」的观感。
/// 真实 App 里这里可以换成任意内容，弹窗始终浮在最上层。
struct PopupBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(light: 0xF3EDE4, dark: 0x221D19),
                    Color(light: 0xE4DCCF, dark: 0x14110F)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(light: 0xF6D9C4, dark: 0x4A2F24).opacity(0.85))
                .frame(width: 320, height: 320)
                .blur(radius: 70)
                .offset(x: -110, y: -260)

            Circle()
                .fill(Color(light: 0xCFD9F5, dark: 0x1F2A44).opacity(0.85))
                .frame(width: 300, height: 300)
                .blur(radius: 70)
                .offset(x: 130, y: -120)

            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            Color.black.opacity(0.26)
                .ignoresSafeArea()
        }
    }
}

/// 白色圆角弹窗卡片：所有流程都在这张卡片里完成，不做整屏页面跳转。
struct PopupCard<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, 24)
            .padding(.top, 26)
            .padding(.bottom, 22)
            .frame(maxWidth: 360)
            .background(
                PopupTheme.card,
                in: RoundedRectangle(cornerRadius: PopupTheme.cardRadius, style: .continuous)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 34, x: 0, y: 24)
            .padding(.horizontal, 22)
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.78)) {
                    appeared = true
                }
            }
    }
}
