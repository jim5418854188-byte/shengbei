import CoreGraphics
import SwiftUI
import simd

/// 与 `Cup3DStageView` 里虚拟相机完全一致的投影，用来把杯底轮廓画成 2D 接触阴影。
///
/// 相机参数必须和 `CupSceneRig.build` 保持一致，否则阴影会和杯子错位。
enum CupProjection {
    static let cameraPosition = SIMD3<Float>(0, 4.05, 4.0)
    static let lookTarget = SIMD3<Float>(0, 0.30, 0)
    static let fieldOfViewDegrees: Float = 26
    /// 舞台宽高比（与 HTML 预览的 272 × 244 一致）。
    static let aspect: CGFloat = 272.0 / 244.0

    /// 世界坐标 → 舞台内坐标（原点左上、y 向下）。
    static func point(_ world: SIMD3<Float>, in size: CGSize) -> CGPoint {
        let forward = simd_normalize(lookTarget - cameraPosition)
        let right = simd_normalize(simd_cross(forward, SIMD3<Float>(0, 1, 0)))
        let up = simd_cross(right, forward)

        let delta = world - cameraPosition
        let depth = simd_dot(delta, forward)
        let x = simd_dot(delta, right)
        let y = simd_dot(delta, up)

        let halfTan = tan(fieldOfViewDegrees * .pi / 360)
        let ndcX = x / (depth * halfTan * Float(aspect))
        let ndcY = y / (depth * halfTan)

        return CGPoint(
            x: size.width * (0.5 + 0.5 * CGFloat(ndcX)),
            y: size.height * (0.5 - 0.5 * CGFloat(ndcY))
        )
    }
}

/// 单只杯子落在桌面上的轮廓：俯视是月牙形（外缘半径恒为 `outerRadius`，内缘向内收），
/// 这里按相机投影画成 2D 路径，模糊后就是杯子下方那块接触阴影。
struct CupFootprintShape: Shape {
    /// -1 左杯，+1 右杯。
    var side: Double
    /// 舞台尺寸（宽高比必须等于 `CupProjection.aspect`）。
    var stageSize: CGSize

    func path(in rect: CGRect) -> Path {
        let segments = 72
        var points: [CGPoint] = []
        points.reserveCapacity((segments + 1) * 2)

        func project(radius: Double, theta: Double) -> CGPoint {
            let world = SIMD3<Float>(
                Float(side * radius * cos(theta)),
                0,
                Float(radius * sin(theta))
            )
            return CupProjection.point(world, in: stageSize)
        }

        // 外缘：从 -halfSpan 到 +halfSpan
        for i in 0...segments {
            let s = Double(i) / Double(segments)
            let theta = -CupMeshBuilder.halfSpan + 2 * CupMeshBuilder.halfSpan * s
            points.append(project(radius: CupMeshBuilder.outerRadius, theta: theta))
        }
        // 内缘：反向走回来，围成月牙
        for i in stride(from: segments, through: 0, by: -1) {
            let s = Double(i) / Double(segments)
            let theta = -CupMeshBuilder.halfSpan + 2 * CupMeshBuilder.halfSpan * s
            let w = pow(max(0, sin(Double.pi * s)), CupMeshBuilder.taperPower)
            let radius = CupMeshBuilder.outerRadius - 2 * CupMeshBuilder.halfWidth * w
            points.append(project(radius: radius, theta: theta))
        }

        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}
