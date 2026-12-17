import XCTest
import simd
@testable import ShengBei

/// 立体筊杯网格的形状测试：保证几何没有写反（法线朝外、外缘是标准圆、平面在上）。
final class CupMeshBuilderTests: XCTestCase {

    private let ringSegments = 40
    private let spineSegments = 80

    func testMeshIsWellFormed() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)

        XCTAssertEqual(mesh.positions.count, (spineSegments + 1) * ringSegments)
        XCTAssertEqual(mesh.normals.count, mesh.positions.count)
        XCTAssertEqual(mesh.indices.count % 3, 0)
        XCTAssertEqual(mesh.indices.count, spineSegments * ringSegments * 6)

        for index in mesh.indices {
            XCTAssertLessThan(Int(index), mesh.positions.count)
        }
        for normal in mesh.normals {
            XCTAssertEqual(simd_length(normal), 1, accuracy: 0.001)
        }
    }

    /// 带符号体积为正说明三角形绕序朝外（配合关闭背面剔除，设备上不会缺面）。
    func testWindingIsOutward() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        var volume: Float = 0
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = mesh.positions[Int(mesh.indices[t])]
            let b = mesh.positions[Int(mesh.indices[t + 1])]
            let c = mesh.positions[Int(mesh.indices[t + 2])]
            volume += simd_dot(a, simd_cross(b, c))
        }
        XCTAssertGreaterThan(volume, 0)
    }

    /// 外缘（截面角 0°）到圆环中心的距离恒等于 `outerRadius`，两杯并排才能围成圆环。
    func testOuterEdgeIsACircle() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let center = SIMD3<Float>(Float(CupMeshBuilder.pivotOffset), 0, 0)

        for i in 0...spineSegments {
            let vertex = mesh.positions[i * ringSegments] // j == 0 → 外缘
            let offset = vertex - center
            let radius = sqrt(offset.x * offset.x + offset.z * offset.z)
            XCTAssertEqual(Double(radius), CupMeshBuilder.outerRadius, accuracy: 0.001)
        }
    }

    /// 角度为 0 时平面朝上、凸面朝下，且厚度关于旋转中心对称（平放与翻面都能贴地）。
    /// 平面正中央刻了一道浅槽，所以顶点高度是"顶面高度 - 槽深"。
    func testFlatSideFacesUpAndThicknessIsSymmetric() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let middle = mesh.positions[(spineSegments / 2) * ringSegments + (ringSegments / 4)] // 截面角 90°
        let bottom = mesh.positions[(spineSegments / 2) * ringSegments + (ringSegments * 3) / 4] // 截面角 270°

        XCTAssertGreaterThan(middle.y, 0)
        XCTAssertLessThan(bottom.y, 0)
        XCTAssertEqual(Double(middle.y), CupMeshBuilder.restHeight - CupMeshBuilder.grooveDepth, accuracy: 0.001)
        XCTAssertEqual(Double(bottom.y), -CupMeshBuilder.restHeight, accuracy: 0.001)
    }

    /// 刻槽只出现在平面中段：中段顶点比理论顶面低一个槽深，靠近尖端处没有槽。
    func testGrooveOnlyRunsAlongTheMiddle() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let top = ringSegments / 4
        let yOffset = (CupMeshBuilder.flatHeight - CupMeshBuilder.convexHeight) / 2

        func expectedTop(at s: Double) -> Double {
            let w = pow(max(0, sin(Double.pi * s)), CupMeshBuilder.taperPower)
            return CupMeshBuilder.flatHeight * w - yOffset
        }

        let midIndex = spineSegments / 2
        let tipIndex = spineSegments / 10
        let mid = mesh.positions[midIndex * ringSegments + top]
        let tip = mesh.positions[tipIndex * ringSegments + top]

        XCTAssertEqual(Double(mid.y), expectedTop(at: 0.5) - CupMeshBuilder.grooveDepth, accuracy: 0.001)
        XCTAssertEqual(Double(tip.y), expectedTop(at: 0.1), accuracy: 0.001)
    }

    /// 镜像网格只是把 x 取反并翻转绕序。
    func testMirroredMeshFlipsX() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let mirrored = CupMeshBuilder.mirrored(mesh)

        XCTAssertEqual(mirrored.positions.count, mesh.positions.count)
        for i in mesh.positions.indices {
            XCTAssertEqual(mirrored.positions[i].x, -mesh.positions[i].x, accuracy: 0.0001)
            XCTAssertEqual(mirrored.positions[i].y, mesh.positions[i].y, accuracy: 0.0001)
        }

        var volume: Float = 0
        for t in stride(from: 0, to: mirrored.indices.count, by: 3) {
            let a = mirrored.positions[Int(mirrored.indices[t])]
            let b = mirrored.positions[Int(mirrored.indices[t + 1])]
            let c = mirrored.positions[Int(mirrored.indices[t + 2])]
            volume += simd_dot(a, simd_cross(b, c))
        }
        XCTAssertGreaterThan(volume, 0)
    }

    /// 拆分后的两份网格合起来正好是原来的全部三角形，且平面一侧的面法线朝上。
    func testSplitKeepsEveryTriangleAndFlatSideFacesUp() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let parts = CupMeshBuilder.split(mesh)

        XCTAssertEqual(parts.flat.indices.count + parts.convex.indices.count, mesh.indices.count)
        XCTAssertFalse(parts.flat.indices.isEmpty)
        XCTAssertFalse(parts.convex.indices.isEmpty)

        for t in stride(from: 0, to: parts.flat.indices.count, by: 3) {
            let a = parts.flat.positions[Int(parts.flat.indices[t])]
            let b = parts.flat.positions[Int(parts.flat.indices[t + 1])]
            let c = parts.flat.positions[Int(parts.flat.indices[t + 2])]
            XCTAssertGreaterThan(simd_cross(b - a, c - a).y, 0)
        }
        for t in stride(from: 0, to: parts.convex.indices.count, by: 3) {
            let a = parts.convex.positions[Int(parts.convex.indices[t])]
            let b = parts.convex.positions[Int(parts.convex.indices[t + 1])]
            let c = parts.convex.positions[Int(parts.convex.indices[t + 2])]
            XCTAssertLessThanOrEqual(simd_cross(b - a, c - a).y, 0)
        }
    }

    /// 描边壳：每个顶点沿法线外扩指定距离，索引和法线不变。
    func testExpandedMeshPushesVerticesAlongNormals() {
        let mesh = CupMeshBuilder.build(spineSegments: spineSegments, ringSegments: ringSegments)
        let shell = CupMeshBuilder.expanded(mesh, by: CupMeshBuilder.outlineDistance)

        XCTAssertEqual(shell.positions.count, mesh.positions.count)
        XCTAssertEqual(shell.indices.count, mesh.indices.count)
        for i in mesh.positions.indices {
            let delta = shell.positions[i] - mesh.positions[i]
            XCTAssertEqual(simd_length(delta), CupMeshBuilder.outlineDistance, accuracy: 0.0001)
        }
    }
}
