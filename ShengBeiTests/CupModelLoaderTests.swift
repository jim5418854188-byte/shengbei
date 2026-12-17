import XCTest
import simd
@testable import ShengBei

/// 模型文件解析测试：确认 `Resources/jiaobei.glb` 真的被打包进了 App，并且几何读出来是对的。
final class CupModelLoaderTests: XCTestCase {

    private func bundledModelData() throws -> Data {
        let bundle = Bundle.main
        let url = try XCTUnwrap(
            bundle.url(forResource: "jiaobei", withExtension: "glb")
                ?? bundle.url(forResource: "jiaobei", withExtension: "glb", subdirectory: "Resources"),
            "模型没有打包进 App：检查 Resources/jiaobei.glb 是否在 Copy Bundle Resources 里"
        )
        return try Data(contentsOf: url)
    }

    func testBundledModelParses() throws {
        let mesh = try XCTUnwrap(CupModelLoader.parse(try bundledModelData()))

        XCTAssertGreaterThan(mesh.positions.count, 5000)
        XCTAssertEqual(mesh.normals.count, mesh.positions.count)
        XCTAssertEqual(mesh.indices.count % 3, 0)
        for index in mesh.indices {
            XCTAssertLessThan(Int(index), mesh.positions.count)
        }
        for normal in mesh.normals {
            XCTAssertEqual(simd_length(normal), 1, accuracy: 0.001)
        }
    }

    /// 绕序朝外（配合关闭背面剔除，设备上不会缺面）。
    func testWindingIsOutward() throws {
        let mesh = try XCTUnwrap(CupModelLoader.parse(try bundledModelData()))
        var volume: Float = 0
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = mesh.positions[Int(mesh.indices[t])]
            let b = mesh.positions[Int(mesh.indices[t + 1])]
            let c = mesh.positions[Int(mesh.indices[t + 2])]
            volume += simd_dot(a, simd_cross(b, c))
        }
        XCTAssertGreaterThan(volume, 0)
    }

    /// 模型和程序化网格用的是同一套坐标：外缘是半径 1 的圆，平面朝上、凸面朝下。
    func testModelMatchesProceduralShape() throws {
        let mesh = try XCTUnwrap(CupModelLoader.parse(try bundledModelData()))
        let center = SIMD3<Float>(Float(CupMeshBuilder.pivotOffset), 0, 0)
        let maxRadius = mesh.positions.reduce(Float(0)) { partial, vertex in
            let offset = vertex - center
            return max(partial, sqrt(offset.x * offset.x + offset.z * offset.z))
        }
        XCTAssertEqual(Double(maxRadius), CupMeshBuilder.outerRadius, accuracy: 0.002)

        let minY = mesh.positions.reduce(Float.greatestFiniteMagnitude) { min($0, $1.y) }
        let maxY = mesh.positions.reduce(-Float.greatestFiniteMagnitude) { max($0, $1.y) }
        XCTAssertEqual(Double(minY), -CupMeshBuilder.restHeight, accuracy: 0.002)
        // 平面正中刻了浅槽，所以最高点比理论顶面略低一点点
        XCTAssertEqual(Double(maxY), CupMeshBuilder.restHeight, accuracy: 0.005)
    }

    /// 损坏的数据不应该让界面崩掉。
    func testGarbageReturnsNil() {
        XCTAssertNil(CupModelLoader.parse(Data([0, 1, 2, 3])))
        XCTAssertNil(CupModelLoader.parse(Data(repeating: 0, count: 64)))
    }
}
