import Foundation
import simd

/// 读取 App 包里的筊杯模型文件（`Resources/jiaobei.glb`）。
///
/// 模型由 `tools/build_cup_model.js` 生成：月牙形杯身，带 UV、烘焙 AO 顶点色和木纹贴图。
/// 这里只取几何（位置 / 法线 / 索引）交给 RealityKit；贴图暂时没有接入（见 README）。
/// 读取或解析失败时返回 nil，调用方退回 `CupMeshBuilder` 的程序化网格。
enum CupModelLoader {

    /// 从 App 包里找模型。Xcode 打包后资源通常在包根目录，保留目录结构时在 `Resources/` 下。
    static func load(named name: String = "jiaobei") -> CupMeshData? {
        let bundle = Bundle.main
        guard let url = bundle.url(forResource: name, withExtension: "glb")
                ?? bundle.url(forResource: name, withExtension: "glb", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return parse(data)
    }

    /// 解析 GLB（glTF 2.0 二进制）：12 字节头 + JSON 块 + BIN 块。
    static func parse(_ data: Data) -> CupMeshData? {
        let bytes = [UInt8](data)
        guard bytes.count > 20,
              uint32(bytes, 0) == 0x4654_6C67,   // 'glTF'
              uint32(bytes, 4) == 2 else { return nil }

        var offset = 12
        var jsonData: Data?
        var binStart = -1
        var binLength = 0
        while offset + 8 <= bytes.count {
            let length = Int(uint32(bytes, offset) ?? 0)
            let type = uint32(bytes, offset + 4) ?? 0
            let start = offset + 8
            guard length >= 0, start + length <= bytes.count else { return nil }
            if type == 0x4E4F_534A {            // 'JSON'
                jsonData = Data(bytes[start..<(start + length)])
            } else if type == 0x004E_4942 {     // 'BIN\0'
                binStart = start
                binLength = length
            }
            offset = start + length
        }

        guard binStart >= 0, let jsonData,
              let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let meshes = root["meshes"] as? [[String: Any]],
              let primitives = meshes.first?["primitives"] as? [[String: Any]],
              let primitive = primitives.first,
              let attributes = primitive["attributes"] as? [String: Any],
              let positionIndex = attributes["POSITION"] as? Int,
              let normalIndex = attributes["NORMAL"] as? Int,
              let indexIndex = primitive["indices"] as? Int,
              let accessors = root["accessors"] as? [[String: Any]],
              let views = root["bufferViews"] as? [[String: Any]] else {
            return nil
        }

        guard let positions = readVectors(positionIndex, components: 3, accessors: accessors, views: views, bytes: bytes, binStart: binStart, binLength: binLength),
              let normals = readVectors(normalIndex, components: 3, accessors: accessors, views: views, bytes: bytes, binStart: binStart, binLength: binLength),
              let indices = readIndices(indexIndex, accessors: accessors, views: views, bytes: bytes, binStart: binStart, binLength: binLength),
              positions.count == normals.count, !indices.isEmpty else {
            return nil
        }

        let vertexCount = UInt32(positions.count)
        guard indices.allSatisfy({ $0 < vertexCount }) else { return nil }
        return CupMeshData(positions: positions, normals: normals, indices: indices)
    }

    // MARK: - 读取

    private static func uint32(_ bytes: [UInt8], _ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= bytes.count else { return nil }
        return UInt32(bytes[offset])
            | UInt32(bytes[offset + 1]) << 8
            | UInt32(bytes[offset + 2]) << 16
            | UInt32(bytes[offset + 3]) << 24
    }

    private static func float32(_ bytes: [UInt8], _ offset: Int) -> Float? {
        guard let raw = uint32(bytes, offset) else { return nil }
        return Float(bitPattern: raw)
    }

    /// accessor 在 BIN 块里的起始偏移、元素个数和步长。
    private static func layout(_ index: Int, accessors: [[String: Any]], views: [[String: Any]], binStart: Int, binLength: Int) -> (start: Int, count: Int, componentType: Int, stride: Int)? {
        guard accessors.indices.contains(index),
              let viewIndex = accessors[index]["bufferView"] as? Int,
              views.indices.contains(viewIndex),
              let count = accessors[index]["count"] as? Int,
              let componentType = accessors[index]["componentType"] as? Int else {
            return nil
        }
        let view = views[viewIndex]
        let viewOffset = view["byteOffset"] as? Int ?? 0
        let accessorOffset = accessors[index]["byteOffset"] as? Int ?? 0
        let start = binStart + viewOffset + accessorOffset
        guard start >= binStart, start <= binStart + binLength else { return nil }
        return (start, count, componentType, view["byteStride"] as? Int ?? 0)
    }

    private static func readVectors(_ index: Int, components: Int, accessors: [[String: Any]], views: [[String: Any]], bytes: [UInt8], binStart: Int, binLength: Int) -> [SIMD3<Float>]? {
        guard let info = layout(index, accessors: accessors, views: views, binStart: binStart, binLength: binLength),
              info.componentType == 5126, info.count > 0 else { return nil }   // 只支持 float
        let stride = info.stride > 0 ? info.stride : components * 4
        var result: [SIMD3<Float>] = []
        result.reserveCapacity(info.count)
        for i in 0..<info.count {
            let base = info.start + i * stride
            guard let x = float32(bytes, base),
                  let y = float32(bytes, base + 4),
                  let z = float32(bytes, base + 8) else { return nil }
            result.append(SIMD3<Float>(x, y, z))
        }
        return result
    }

    private static func readIndices(_ index: Int, accessors: [[String: Any]], views: [[String: Any]], bytes: [UInt8], binStart: Int, binLength: Int) -> [UInt32]? {
        guard let info = layout(index, accessors: accessors, views: views, binStart: binStart, binLength: binLength),
              info.count > 0 else { return nil }
        var result: [UInt32] = []
        result.reserveCapacity(info.count)
        switch info.componentType {
        case 5121: // uint8
            let stride = info.stride > 0 ? info.stride : 1
            for i in 0..<info.count {
                let offset = info.start + i * stride
                guard offset < bytes.count else { return nil }
                result.append(UInt32(bytes[offset]))
            }
        case 5123: // uint16
            let stride = info.stride > 0 ? info.stride : 2
            for i in 0..<info.count {
                let offset = info.start + i * stride
                guard offset + 2 <= bytes.count else { return nil }
                result.append(UInt32(bytes[offset]) | UInt32(bytes[offset + 1]) << 8)
            }
        case 5125: // uint32
            let stride = info.stride > 0 ? info.stride : 4
            for i in 0..<info.count {
                guard let value = uint32(bytes, info.start + i * stride) else { return nil }
                result.append(value)
            }
        default:
            return nil
        }
        return result
    }
}
