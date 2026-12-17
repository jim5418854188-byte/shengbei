import Foundation
import simd

/// 程序化生成的月牙形筊杯网格数据（纯数据，不依赖 RealityKit，方便单测）。
///
/// 形状与 `preview/index.html` 里 Three.js 版本用的是同一套公式：
/// - 外缘半径恒为 `outerRadius`，所以两只杯子左右并排、外弧朝外时正好围成一个圆环；
/// - 内缘半径 = `outerRadius - 2·halfWidth·w(θ)`，两杯之间留出杏仁形缺口；
/// - 截面一侧近乎平（平面，中央带一道浅刻槽）、一侧隆起（凸面），两端收尖；
/// - 网格原点在杯身最厚处（旋转中心），方便绕长轴翻滚。
struct CupMeshData {
    let positions: [SIMD3<Float>]
    let normals: [SIMD3<Float>]
    let indices: [UInt32]
}

enum CupMeshBuilder {
    /// 外缘半径（世界单位）。
    static let outerRadius: Double = 1.0
    /// 单只杯子沿圆弧覆盖的半角（85°，两杯的尖端在上下方几乎相接）。
    static let halfSpan: Double = 85 * Double.pi / 180
    /// 杯身最厚处的径向半宽。
    static let halfWidth: Double = 0.38
    /// 凸面（隆起一侧）的最大厚度。
    static let convexHeight: Double = 0.27
    /// 平面（近乎平的一侧）的最大厚度。
    static let flatHeight: Double = 0.15
    /// 收尖指数：越接近 1，两端越圆钝（不再是刀锋尖）。
    static let taperPower: Double = 0.78
    /// 平面中央浅刻槽的深度（只在杯身中段，随收尖逐渐变浅）。
    static let grooveDepth: Double = 0.017
    /// 旋转中心到圆环中心的距离（= 外缘半径 - 径向半宽）。
    static let pivotOffset: Double = outerRadius - halfWidth
    /// 杯子平放时，旋转中心离地面的高度。
    static let restHeight: Double = (convexHeight + flatHeight) / 2
    /// 翻滚过程中最多抬多高（按 |sin(角度)| 缩放）。
    static let liftHeight: Double = 0.34

    // MARK: - 抛掷动画（与 preview/index.html 里的 TUMBLE 参数一致）

    /// 落定时抛起来再落下的腾空高度。
    static let tumbleHeight: Double = 0.78
    /// 一次抛掷动画的时长（秒）。
    static let tumbleDuration: Double = 0.95
    /// 抛在空中额外多转的整圈数。
    static let tumbleExtraTurns: Double = 2
    /// 空中歪头的最大角度（弧度），落地时归零。
    static let tumbleTilt: Double = 0.26
    /// 空中绕竖轴自转的最大角度（弧度），落地时归零。
    static let tumbleTwist: Double = 0.38
    /// 空中横向漂移的最大距离，落地时归零。
    static let tumbleDrift: Double = 0.07

    /// 生成一只杯子的网格。`flat` 表示角度为 0 时朝上的那一面（平面）。
    ///
    /// 默认细分与 HTML 预览一致（160 × 96）：更细的网格在清漆高光下不会有明显的分段感。
    static func build(spineSegments: Int = 160, ringSegments: Int = 96) -> CupMeshData {
        let yOffset = (flatHeight - convexHeight) / 2
        var positions: [SIMD3<Float>] = []
        positions.reserveCapacity((spineSegments + 1) * ringSegments)

        for i in 0...spineSegments {
            let s = Double(i) / Double(spineSegments)
            let theta = -halfSpan + 2 * halfSpan * s
            let w = pow(max(0, sin(Double.pi * s)), taperPower)
            let a = halfWidth * w
            let hc = convexHeight * w
            let hf = flatHeight * w
            let spineRadius = outerRadius - a
            let nx = -cos(theta)
            let nz = sin(theta)
            // 刻槽只走中间一段，两端收尖处不刻
            let grooveSpan = smoothstep(0.12, 0.32, s) * (1 - smoothstep(0.68, 0.88, s))

            for j in 0..<ringSegments {
                let phi = Double(j) / Double(ringSegments) * 2 * Double.pi
                let c = cos(phi)
                let sn = sin(phi)
                var y = sn >= 0 ? hf * pow(sn, 0.55) : -hc * pow(-sn, 0.9)
                if sn > 0 {
                    let d = (phi - Double.pi / 2) / 0.09
                    y -= grooveDepth * w * exp(-d * d) * grooveSpan
                }
                let x = spineRadius * nx + a * c * nx + pivotOffset
                let z = spineRadius * nz + a * c * nz
                positions.append(SIMD3<Float>(Float(x), Float(y - yOffset), Float(z)))
            }
        }

        // 三角形：前半圈（平面）排在前，后半圈（凸面）排在后。
        var indices: [UInt32] = []
        indices.reserveCapacity(spineSegments * ringSegments * 6)
        for i in 0..<spineSegments {
            for j in 0..<ringSegments {
                let j2 = (j + 1) % ringSegments
                let v0 = UInt32(i * ringSegments + j)
                let v1 = UInt32(i * ringSegments + j2)
                let v2 = UInt32((i + 1) * ringSegments + j)
                let v3 = UInt32((i + 1) * ringSegments + j2)
                indices.append(contentsOf: [v0, v2, v1, v1, v2, v3])
            }
        }

        // 用带符号体积判断绕序，保证法线朝外。
        var volume: Double = 0
        for t in stride(from: 0, to: indices.count, by: 3) {
            let a = positions[Int(indices[t])]
            let b = positions[Int(indices[t + 1])]
            let c = positions[Int(indices[t + 2])]
            volume += Double(simd_dot(a, simd_cross(b, c)))
        }
        if volume < 0 {
            for t in stride(from: 0, to: indices.count, by: 3) {
                indices.swapAt(t + 1, t + 2)
            }
        }

        var normals = [SIMD3<Float>](repeating: .zero, count: positions.count)
        for t in stride(from: 0, to: indices.count, by: 3) {
            let ia = Int(indices[t])
            let ib = Int(indices[t + 1])
            let ic = Int(indices[t + 2])
            let a = positions[ia]
            let b = positions[ib]
            let c = positions[ic]
            let faceNormal = simd_cross(b - a, c - a)
            normals[ia] += faceNormal
            normals[ib] += faceNormal
            normals[ic] += faceNormal
        }
        for i in normals.indices {
            let length = simd_length(normals[i])
            if length < 1e-6 {
                // 收尖处三角形退化：给一个沿脊线方向的法线，避免 NaN。
                normals[i] = i < ringSegments ? SIMD3<Float>(0, 0, -1) : SIMD3<Float>(0, 0, 1)
            } else {
                normals[i] = normals[i] / length
            }
        }

        return CupMeshData(positions: positions, normals: normals, indices: indices)
    }

    /// 左右镜像一份（用于翻滚到侧面时切换，保证翻面后月牙朝向不变）。
    static func mirrored(_ mesh: CupMeshData) -> CupMeshData {
        let positions = mesh.positions.map { SIMD3<Float>(-($0.x), $0.y, $0.z) }
        let normals = mesh.normals.map { SIMD3<Float>(-($0.x), $0.y, $0.z) }
        var indices = mesh.indices
        for t in stride(from: 0, to: indices.count, by: 3) {
            indices.swapAt(t + 1, t + 2)
        }
        return CupMeshData(positions: positions, normals: normals, indices: indices)
    }

    /// 按面把网格拆成「平面一侧」和「凸面一侧」两份（面法线朝上 = 平面）。
    ///
    /// 预览里是靠顶点色把平面一侧整体压暗的；RealityKit 这边没有接顶点色，
    /// 所以拆成两份网格、分别给两种材质，效果一样。
    static func split(_ mesh: CupMeshData) -> (flat: CupMeshData, convex: CupMeshData) {
        var flatIndices: [UInt32] = []
        var convexIndices: [UInt32] = []
        flatIndices.reserveCapacity(mesh.indices.count / 2)
        convexIndices.reserveCapacity(mesh.indices.count / 2)

        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let ia = Int(mesh.indices[t])
            let ib = Int(mesh.indices[t + 1])
            let ic = Int(mesh.indices[t + 2])
            let faceNormal = simd_cross(mesh.positions[ib] - mesh.positions[ia],
                                        mesh.positions[ic] - mesh.positions[ia])
            if faceNormal.y > 0 {
                flatIndices.append(contentsOf: [mesh.indices[t], mesh.indices[t + 1], mesh.indices[t + 2]])
            } else {
                convexIndices.append(contentsOf: [mesh.indices[t], mesh.indices[t + 1], mesh.indices[t + 2]])
            }
        }

        return (
            CupMeshData(positions: mesh.positions, normals: mesh.normals, indices: flatIndices),
            CupMeshData(positions: mesh.positions, normals: mesh.normals, indices: convexIndices)
        )
    }

    /// 沿法线整体外扩一份（用作描边壳，配合「只画背面」的材质）。
    static func expanded(_ mesh: CupMeshData, by distance: Float) -> CupMeshData {
        var positions = mesh.positions
        for i in positions.indices {
            positions[i] += mesh.normals[i] * distance
        }
        return CupMeshData(positions: positions, normals: mesh.normals, indices: mesh.indices)
    }

    /// 描边壳外扩的距离（世界单位，与预览里的 `OUTLINE` 一致）。
    static let outlineDistance: Float = 0.022

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }
}
