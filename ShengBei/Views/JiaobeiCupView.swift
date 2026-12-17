import SwiftUI
import simd

/// 竖向月牙形筊杯轮廓：外弧饱满朝左、内弧微凹朝右，两端收尖。
/// 两只杯子左右并排、外弧朝外时，正好围成一个圆环。
struct JiaobeiCupShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let top = CGPoint(x: rect.minX + w * 0.94, y: rect.minY + h * 0.04)
        let bottom = CGPoint(x: rect.minX + w * 0.94, y: rect.minY + h * 0.96)
        let outer1 = CGPoint(x: rect.minX - w * 0.08, y: rect.minY + h * 0.20)
        let outer2 = CGPoint(x: rect.minX - w * 0.08, y: rect.minY + h * 0.80)
        let inner1 = CGPoint(x: rect.minX + w * 0.52, y: rect.minY + h * 0.75)
        let inner2 = CGPoint(x: rect.minX + w * 0.52, y: rect.minY + h * 0.25)

        var path = Path()
        path.move(to: top)
        path.addCurve(to: bottom, control1: outer1, control2: outer2)
        path.addCurve(to: top, control1: inner1, control2: inner2)
        path.closeSubpath()
        return path
    }
}

/// 单面绘制（白色陶瓷质感）：
/// - 平面：哑光斜向渐变 + 一道内刻弧线 + 一个小圆点；
/// - 凸面：横向高光带 + 更亮的鼓面。
/// 两种面在光泽与纹理上明显不同，落定后下方圆标还会显示「平 / 凸」。
struct JiaobeiFaceView: View {
    let face: CupFace

    var body: some View {
        ZStack {
            // 侧面厚度
            JiaobeiCupShape()
                .fill(PopupTheme.cupEdge)
                .offset(x: 5, y: 3)

            // 主面
            JiaobeiCupShape()
                .fill(faceFill)

            // 轮廓
            JiaobeiCupShape()
                .stroke(PopupTheme.cupStroke, lineWidth: 1.2)

            if face == .flat {
                JiaobeiCupShape()
                    .stroke(Color.black.opacity(0.10), lineWidth: 2)
                    .scaleEffect(x: 0.66, y: 0.80)
                    .offset(x: -6)

                Circle()
                    .fill(Color.black.opacity(0.11))
                    .frame(width: 6, height: 6)
                    .offset(x: -16)
            } else {
                JiaobeiCupShape()
                    .fill(Color.white.opacity(0.95))
                    .scaleEffect(x: 0.70, y: 0.84)
                    .offset(x: -8)
            }
        }
    }

    private var faceFill: LinearGradient {
        switch face {
        case .flat:
            return LinearGradient(
                colors: [
                    Color(light: 0xFFFFFF, dark: 0xFFFFFF),
                    Color(light: 0xF1EEEA, dark: 0xF1EEEA),
                    Color(light: 0xDDD7CF, dark: 0xDDD7CF)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .convex:
            return LinearGradient(
                stops: [
                    .init(color: Color(light: 0xD9D3CB, dark: 0xD9D3CB), location: 0.00),
                    .init(color: Color(light: 0xFFFFFF, dark: 0xFFFFFF), location: 0.22),
                    .init(color: Color(light: 0xFFFFFF, dark: 0xFFFFFF), location: 0.44),
                    .init(color: Color(light: 0xEFEBE6, dark: 0xEFEBE6), location: 0.70),
                    .init(color: Color(light: 0xCFC8BF, dark: 0xCFC8BF), location: 1.00)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}

/// 带 3D 翻转的虚拟筊杯（绕竖轴翻转，像翻书一样）。
///
/// `angle` 单位是度：
/// - 0°    → 平面朝上
/// - ±180° → 凸面朝上
/// 由 `ThrowFlowViewModel.liveFlipDegrees` 或落定后的 `CupFace` 驱动，不是装饰性的持续旋转。
struct JiaobeiCupView: View {
    let angle: Double
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if showsFlatSide {
                JiaobeiFaceView(face: .flat)
            } else {
                // 预先把凸面图案水平镜像，这样整体转到 180° 时图案方向正好正确。
                JiaobeiFaceView(face: .convex)
                    .scaleEffect(x: -1, anchor: .center)
            }
        }
        .frame(width: height / 2, height: height)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.75), value: angle)
        .accessibilityHidden(true)
    }

    /// 把角度归一化到 0..<360，前半圈显示平面、后半圈显示凸面。
    private var showsFlatSide: Bool {
        let remainder = angle.truncatingRemainder(dividingBy: 360)
        let normalized = remainder < 0 ? remainder + 360 : remainder
        return normalized < 90 || normalized >= 270
    }
}

/// 2D 兜底绘制（RealityKit 网格生成失败时使用）：两只杯子左右并排、绕竖轴翻面。
@MainActor
struct Cup2DRingView: View {
    let angles: [Double]
    var height: CGFloat = 200

    var body: some View {
        HStack(spacing: 0) {
            JiaobeiCupView(angle: angle(at: 0), height: height)
            JiaobeiCupView(angle: angle(at: 1), height: height)
                .scaleEffect(x: -1, anchor: .center)
        }
    }

    private func angle(at index: Int) -> Double {
        angles.indices.contains(index) ? angles[index] : 0
    }
}

/// 两只筊杯围成的圆环 + 下方两个小圆标（未落定显示 1 / 2，落定后显示 平 / 凸）。
///
/// 杯子本身是 RealityKit 渲染的立体实物（`Cup3DStageView`），
/// 下面这层阴影按杯底轮廓 + 同一套相机投影画出（`CupFootprintShape`），
/// 杯子抬得越高，阴影越淡越大（抬起程度由 `CupSceneRig.lifts` 实时给出）。
@MainActor
struct CupRingView: View {
    let angles: [Double]
    let faces: [CupFace?]
    var height: CGFloat = 244

    @EnvironmentObject private var app: AppModel
    @StateObject private var rig = CupSceneRig()

    private var stageSize: CGSize {
        CGSize(width: height * CupProjection.aspect, height: height)
    }

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                ForEach(0..<2, id: \.self) { index in
                    contactShadow(at: index)
                }
                Cup3DStageView(rig: rig, angles: angles, finish: app.settings.cupFinish)
                    .frame(width: stageSize.width, height: stageSize.height)
            }
            .frame(width: stageSize.width, height: stageSize.height)

            HStack {
                badge(0)
                Spacer(minLength: 0)
                badge(1)
            }
            .padding(.horizontal, 14)
        }
    }

    private func angle(at index: Int) -> Double {
        angles.indices.contains(index) ? angles[index] : 0
    }

    private func face(at index: Int) -> CupFace? {
        faces.indices.contains(index) ? faces[index] : nil
    }

    /// 杯子被抬起得越高（0...1），接触阴影越淡越大。
    /// 3D 舞台可用时用实时抬起程度（含抛掷腾空），退回 2D 绘制时按角度估算。
    private func lift(at index: Int) -> Double {
        if !rig.failed, rig.lifts.indices.contains(index) {
            return rig.lifts[index]
        }
        return abs(sin(angle(at: index) * Double.pi / 180))
    }

    /// 两层阴影：一层大范围柔影 + 一层贴近杯底的接触阴影。
    private func contactShadow(at index: Int) -> some View {
        let lifted = lift(at: index)
        let side = index == 0 ? -1.0 : 1.0
        let anchorPoint = CupProjection.point(
            SIMD3<Float>(Float(side * CupMeshBuilder.pivotOffset), 0, 0),
            in: stageSize
        )
        let anchor = UnitPoint(
            x: anchorPoint.x / stageSize.width,
            y: anchorPoint.y / stageSize.height
        )

        return ZStack {
            CupFootprintShape(side: side, stageSize: stageSize)
                .fill(Color.black.opacity(0.15 * (1 - 0.6 * lifted)))
                .blur(radius: 16 + 14 * lifted)

            CupFootprintShape(side: side, stageSize: stageSize)
                .fill(Color.black.opacity(0.22 * (1 - 0.75 * lifted)))
                .blur(radius: 6 + 8 * lifted)
        }
        .frame(width: stageSize.width, height: stageSize.height)
        .scaleEffect(1 + 0.3 * lifted, anchor: anchor)
        .accessibilityHidden(true)
    }

    private func badge(_ index: Int) -> some View {
        let settled = face(at: index)
        return Text(settled?.shortTitle ?? "\(index + 1)")
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(settled == nil ? PopupTheme.ink2 : PopupTheme.blue)
            .frame(width: 30, height: 30)
            .background(settled == nil ? PopupTheme.field : PopupTheme.blueSoft, in: Circle())
            .accessibilityLabel(settled == nil ? "第 \(index + 1) 杯，尚未落定" : "第 \(index + 1) 杯：\(settled?.title ?? "")")
    }
}
