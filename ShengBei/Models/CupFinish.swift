import UIKit

/// 筊杯的材质外观。默认深棕木（对应预览里的木质实物质感），可在「设置 → 杯子材质」里切换。
///
/// 参数与 `preview/index.html` 里的 `FINISH` 对应；预览里粗糙度还要乘上模型自带的
/// 粗糙度贴图（约 0.3），RealityKit 端没有接贴图，所以这里直接写乘完之后的值。
/// 预览里的颜色是线性空间值，这里换算成了 sRGB（`UIColor` 默认按 sRGB 解释）。
enum CupFinish: String, CaseIterable, Identifiable {
    /// 深棕木（默认）
    case wood
    /// 灰白
    case stone
    /// 朱红漆
    case lacquer
    /// 白瓷
    case porcelain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wood: return "深棕木"
        case .stone: return "灰白"
        case .lacquer: return "朱红漆"
        case .porcelain: return "白瓷"
        }
    }

    /// 杯体底色（凸面一侧）。
    var tint: UIColor {
        switch self {
        case .stone:
            return UIColor(red: 0.60, green: 0.585, blue: 0.555, alpha: 1)
        case .wood:
            return UIColor(red: 0.425, green: 0.260, blue: 0.150, alpha: 1)
        case .lacquer:
            return UIColor(red: 0.542, green: 0.111, blue: 0.098, alpha: 1)
        case .porcelain:
            return UIColor(red: 0.861, green: 0.850, blue: 0.828, alpha: 1)
        }
    }

    /// 平面一侧的底色：比杯体更暗，平面 / 凸面一眼能分开。
    var flatTint: UIColor {
        switch self {
        case .stone:
            return UIColor(red: 0.502, green: 0.498, blue: 0.488, alpha: 1)
        case .wood:
            return UIColor(red: 0.550, green: 0.390, blue: 0.260, alpha: 1)
        case .lacquer:
            return UIColor(red: 0.495, green: 0.102, blue: 0.089, alpha: 1)
        case .porcelain:
            return UIColor(red: 0.742, green: 0.732, blue: 0.713, alpha: 1)
        }
    }

    /// 描边颜色：一圈沿法线外扩、只画背面的深色壳，把轮廓从卡片底色里勾出来。
    var outlineColor: UIColor {
        switch self {
        case .stone:
            return UIColor(red: 0.30, green: 0.29, blue: 0.28, alpha: 1)
        case .wood:
            return UIColor(red: 0.32, green: 0.20, blue: 0.10, alpha: 1)
        case .lacquer:
            return UIColor(red: 0.22, green: 0.03, blue: 0.02, alpha: 1)
        case .porcelain:
            return UIColor(red: 0.36, green: 0.35, blue: 0.34, alpha: 1)
        }
    }

    /// 基础粗糙度（越大越哑光）。真实筊杯是打磨过的木 / 陶，整体偏哑光。
    var roughness: Float {
        switch self {
        case .stone: return 0.58
        case .wood: return 0.62
        case .lacquer: return 0.45
        case .porcelain: return 0.34
        }
    }

    /// 清漆层强度：薄薄一层即可，太厚会显出塑料 / 金属的镜面感。
    var clearcoat: Float {
        switch self {
        case .stone: return 0.18
        case .wood: return 0.14
        case .lacquer: return 0.45
        case .porcelain: return 0.55
        }
    }

    /// 清漆层粗糙度（越小高光越锐）：拉高让高光化成柔和的大渐变。
    var clearcoatRoughness: Float {
        switch self {
        case .stone: return 0.50
        case .wood: return 0.45
        case .lacquer: return 0.26
        case .porcelain: return 0.22
        }
    }
}
