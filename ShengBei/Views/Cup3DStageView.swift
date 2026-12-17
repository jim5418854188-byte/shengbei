import SwiftUI
import RealityKit
import UIKit
import simd
import Foundation

/// RealityKit 场景：两只立体筊杯 + 主光 / 补光 / 轮廓光 / 顶部柔光 + 虚拟相机。
///
/// - 几何优先来自 App 包里的模型文件 `Resources/jiaobei.glb`（`CupModelLoader` 解析），
///   没有模型时退回 `CupMeshBuilder` 的程序化网格；
/// - 材质外观由 `CupFinish` 决定（默认深棕木），可在设置里切换；
/// - 每只杯子由三份网格组成：平面一侧（更暗）、凸面一侧、描边壳（沿法线外扩、只画背面，
///   把轮廓从卡片底色里勾出来）；
/// - 翻转 = 绕杯身长轴滚转；滚过 90° / 270°（杯子侧立）时把网格换成左右镜像的那一份，
///   这样翻面之后月牙朝向不变，杯子也始终待在自己的位置上；
/// - 落定时不是直接滚过去，而是抛起来在空中多翻几圈再落下（`startTumble`），
///   落地后带一次很轻的回弹；
/// - 角度由 `ThrowFlowViewModel.liveFlipDegrees` 或落定后的 `CupFace` 驱动，不是装饰性旋转；
/// - 接触阴影不在这里画：由 `CupRingView` 按同一套相机投影画在杯子下方，
///   抬起程度通过 `lifts` 告诉它。
@MainActor
final class CupSceneRig: ObservableObject {
    /// 网格生成失败时为 true，界面会退回 2D 绘制。
    @Published private(set) var failed = false
    /// 两只杯子当前的抬起程度（0...1），给接触阴影用。
    @Published private(set) var lifts: [Double] = [0, 0]

    private var bodies: [Entity] = []
    /// 每只杯子三份网格：平面一侧、凸面一侧、描边壳。
    private var flatCups: [ModelEntity] = []
    private var convexCups: [ModelEntity] = []
    private var shells: [ModelEntity] = []
    private var mirroredFlags: [Bool] = [false, false]
    private var lastAngles: [Double] = [0, 0]
    /// 画面上实际摆到的角度（弧度），抛掷动画会临时超出目标角度。
    private var visualAngles: [Double] = [0, 0]
    private var bounceTasks: [Task<Void, Never>?] = [nil, nil]
    private var tumbleTasks: [Task<Void, Never>?] = [nil, nil]
    private var tumbling: [Bool] = [false, false]
    private var tumbleTargets: [Double] = [0, 0]
    private var normalMeshes: [MeshResource] = []
    private var mirroredMeshes: [MeshResource] = []
    private var hasApplied = false
    private var isBuilt = false

    func build(into content: inout RealityViewCameraContent, finish: CupFinish) {
        guard !isBuilt else { return }
        isBuilt = true

        do {
            // 优先用 App 包里的模型文件（Resources/jiaobei.glb）；没有或解析失败时退回程序化网格。
            let model = CupModelLoader.load()
            let base = model ?? CupMeshBuilder.build()
            let mirroredBase = CupMeshBuilder.mirrored(base)
            let parts = CupMeshBuilder.split(base)
            let mirroredParts = CupMeshBuilder.split(mirroredBase)

            // 顺序固定：0 平面、1 凸面、2 描边壳
            normalMeshes = [
                try Self.makeMesh(parts.flat, name: "jiaobei-flat"),
                try Self.makeMesh(parts.convex, name: "jiaobei-convex"),
                try Self.makeMesh(CupMeshBuilder.expanded(base, by: CupMeshBuilder.outlineDistance), name: "jiaobei-outline")
            ]
            mirroredMeshes = [
                try Self.makeMesh(mirroredParts.flat, name: "jiaobei-flat-mirrored"),
                try Self.makeMesh(mirroredParts.convex, name: "jiaobei-convex-mirrored"),
                try Self.makeMesh(CupMeshBuilder.expanded(mirroredBase, by: CupMeshBuilder.outlineDistance), name: "jiaobei-outline-mirrored")
            ]

            content.camera = .virtual

            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = CupProjection.fieldOfViewDegrees
            camera.position = CupProjection.cameraPosition
            camera.orientation = Self.lookRotation(from: CupProjection.cameraPosition, to: CupProjection.lookTarget)
            content.add(camera)

            // 主光：左前上方。关掉阴影贴图——内缘近乎垂直的侧壁在阴影贴图下会出现锯齿状自阴影，
            // 接触阴影改由 CupRingView 用同一套投影画在杯子下方。
            let key = DirectionalLight()
            key.light.color = UIColor(red: 1.0, green: 0.965, blue: 0.92, alpha: 1)
            key.light.intensity = 2100
            let keyPosition = SIMD3<Float>(-1.7, 4.4, 2.6)
            key.position = keyPosition
            key.orientation = Self.lookRotation(from: keyPosition, to: .zero)
            content.add(key)

            // 补光：右侧偏暖，让背光面不死白。
            let fill = DirectionalLight()
            fill.light.color = UIColor(red: 1.0, green: 0.945, blue: 0.88, alpha: 1)
            fill.light.intensity = 780
            let fillPosition = SIMD3<Float>(3.2, 2.4, 2.0)
            fill.position = fillPosition
            fill.orientation = Self.lookRotation(from: fillPosition, to: .zero)
            content.add(fill)

            // 轮廓光：后上方偏冷，勾出边缘。
            let rim = DirectionalLight()
            rim.light.color = UIColor(red: 0.87, green: 0.91, blue: 1.0, alpha: 1)
            rim.light.intensity = 900
            let rimPosition = SIMD3<Float>(0.8, 2.4, -3.8)
            rim.position = rimPosition
            rim.orientation = Self.lookRotation(from: rimPosition, to: .zero)
            content.add(rim)

            // 顶部柔光：平面朝上时视线反射到后上方，这盏灯负责让平面有一层渐变反光。
            let top = DirectionalLight()
            top.light.color = .white
            top.light.intensity = 1400
            let topPosition = SIMD3<Float>(0.5, 7.6, -7.4)
            top.position = topPosition
            top.orientation = Self.lookRotation(from: topPosition, to: .zero)
            content.add(top)

            let convexMaterial = Self.makeCupMaterial(finish: finish, tint: finish.tint)
            let flatMaterial = Self.makeCupMaterial(finish: finish, tint: finish.flatTint)
            let outlineMaterial = Self.makeOutlineMaterial(finish: finish)

            for index in 0..<2 {
                let pivot = Entity()
                let x = Float(CupMeshBuilder.pivotOffset) * (index == 0 ? -1 : 1)
                pivot.position = SIMD3<Float>(x, Float(CupMeshBuilder.restHeight), 0)
                if index == 1 {
                    pivot.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 1, 0))
                }

                let body = Entity()
                let flatCup = ModelEntity(mesh: normalMeshes[0], materials: [flatMaterial])
                let convexCup = ModelEntity(mesh: normalMeshes[1], materials: [convexMaterial])
                let shell = ModelEntity(mesh: normalMeshes[2], materials: [outlineMaterial])
                body.addChild(flatCup)
                body.addChild(convexCup)
                body.addChild(shell)

                pivot.addChild(body)
                content.add(pivot)
                bodies.append(body)
                flatCups.append(flatCup)
                convexCups.append(convexCup)
                shells.append(shell)
            }

            apply(angles: [0, 0], reduceMotion: true)
            // 首次出现（开始页、结果页）直接摆好，不播放抛掷动画。
            hasApplied = false
        } catch {
            failed = true
        }
    }

    /// 切换杯子材质（设置里改了外观时调用）。
    func setFinish(_ finish: CupFinish) {
        guard !flatCups.isEmpty else { return }
        let convexMaterial = Self.makeCupMaterial(finish: finish, tint: finish.tint)
        let flatMaterial = Self.makeCupMaterial(finish: finish, tint: finish.flatTint)
        let outlineMaterial = Self.makeOutlineMaterial(finish: finish)

        func apply(_ entity: ModelEntity, _ material: RealityKit.Material) {
            guard var component = entity.model else { return }
            component.materials = [material]
            entity.model = component
        }

        for cup in flatCups { apply(cup, flatMaterial) }
        for cup in convexCups { apply(cup, convexMaterial) }
        for shell in shells { apply(shell, outlineMaterial) }
    }

    /// 把角度（度）应用到两只杯子上：
    /// - 落定（目标已停稳、且角度跳变较大）→ 抛起来多翻几圈再落下；
    /// - 翻转过程中 → 跟着实时角度缓动过去。
    func apply(angles: [Double], reduceMotion: Bool) {
        guard bodies.count == 2, flatCups.count == 2, convexCups.count == 2, shells.count == 2 else { return }

        for index in 0..<2 {
            let degrees = angles.indices.contains(index) ? angles[index] : 0
            let target = degrees * Double.pi / 180

            if tumbling[index] {
                // 抛掷动画进行中：目标没变就让它跑完，变了就重新起跳。
                if abs(Self.normalized(target - tumbleTargets[index])) < 0.02 { continue }
                cancelTumble(index: index)
            } else if bounceTasks[index] != nil, abs(degrees - lastAngles[index]) < 0.01 {
                // 落定回弹进行中，角度没变就别打断它。
                continue
            }

            let delta = abs(degrees - lastAngles[index])
            let wasSettled = Self.isSettled(lastAngles[index])
            let nowSettled = Self.isSettled(degrees)
            lastAngles[index] = degrees
            let restingLift = CupMeshBuilder.liftHeight * abs(sin(target))

            if !hasApplied || reduceMotion {
                cancelBounce(index: index)
                setPose(index: index, angle: target, lift: restingLift, tilt: 0, twist: 0, drift: 0)
                lifts[index] = abs(sin(target))
                continue
            }

            if nowSettled, !wasSettled || delta > 60 {
                cancelBounce(index: index)
                startTumble(index: index, from: visualAngles[index], target: target)
                continue
            }

            if delta > 8 {
                cancelBounce(index: index)
                var transform = Transform()
                transform.translation = SIMD3<Float>(0, Float(restingLift), 0)
                transform.rotation = simd_quatf(angle: Float(target), axis: SIMD3<Float>(0, 0, 1))
                bodies[index].move(to: transform, relativeTo: nil, duration: 0.22, timingFunction: .easeOut)
                visualAngles[index] = target
                updateMesh(index: index, angle: target)
                lifts[index] = abs(sin(target))
            } else {
                cancelBounce(index: index)
                setPose(index: index, angle: target, lift: restingLift, tilt: 0, twist: 0, drift: 0)
                lifts[index] = abs(sin(target))
            }
        }
        hasApplied = true
    }

    // MARK: - 抛掷动画

    /// 把杯子抛起来：在空中多翻几圈（抛物线腾空 + 绕长轴连转 + 一点歪头和自转），落地后回弹一次。
    private func startTumble(index: Int, from: Double, target: Double) {
        cancelTumble(index: index)

        var delta = Self.normalized(target - from)
        if delta < 0.6 { delta += 2 * Double.pi }   // 至少转一整圈
        let total = delta + 2 * Double.pi * CupMeshBuilder.tumbleExtraTurns
        let duration = CupMeshBuilder.tumbleDuration
        let peak = CupMeshBuilder.tumbleHeight
        let spin: Double = index == 0 ? 1 : -1

        tumbleTargets[index] = target
        tumbling[index] = true

        tumbleTasks[index] = Task { @MainActor [weak self] in
            guard let self else { return }
            let start = Date()
            while !Task.isCancelled {
                let u = min(1, Date().timeIntervalSince(start) / duration)
                let eased = 1 - pow(1 - u, 1.7)          // 越转越慢，落地时刚好停住
                let angle = from + total * eased
                let lift = peak * 4 * u * (1 - u)         // 抛物线腾空
                let tilt = CupMeshBuilder.tumbleTilt * sin(u * 2 * Double.pi) * (1 - u)
                let twist = CupMeshBuilder.tumbleTwist * sin(u * Double.pi) * spin
                let drift = CupMeshBuilder.tumbleDrift * sin(u * Double.pi) * spin

                self.setPose(index: index, angle: angle, lift: lift, tilt: tilt, twist: twist, drift: drift)
                self.lifts[index] = min(1, lift / peak)

                if u >= 1 { break }
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
            guard !Task.isCancelled else { return }
            self.tumbling[index] = false
            self.setPose(index: index, angle: target, lift: 0, tilt: 0, twist: 0, drift: 0)
            self.lifts[index] = 0
            self.scheduleBounce(index: index)
        }
    }

    private func cancelTumble(index: Int) {
        tumbleTasks[index]?.cancel()
        tumbleTasks[index] = nil
        tumbling[index] = false
    }

    private func cancelBounce(index: Int) {
        bounceTasks[index]?.cancel()
        bounceTasks[index] = nil
    }

    /// 直接把杯子摆到指定姿态（滚转角 + 抬起高度 + 空中的一点歪头 / 自转 / 漂移）。
    private func setPose(index: Int, angle: Double, lift: Double, tilt: Double, twist: Double, drift: Double) {
        guard bodies.indices.contains(index), flatCups.indices.contains(index), shells.indices.contains(index) else { return }

        var transform = Transform()
        transform.translation = SIMD3<Float>(Float(drift), Float(lift), 0)
        var rotation = simd_quatf(angle: Float(angle), axis: SIMD3<Float>(0, 0, 1))
        if twist != 0 {
            rotation = simd_quatf(angle: Float(twist), axis: SIMD3<Float>(0, 1, 0)) * rotation
        }
        if tilt != 0 {
            rotation = simd_quatf(angle: Float(tilt), axis: SIMD3<Float>(1, 0, 0)) * rotation
        }
        transform.rotation = rotation

        bodies[index].transform = transform
        visualAngles[index] = angle
        updateMesh(index: index, angle: angle)
    }

    /// 杯子侧立（90° / 270°）时换成左右镜像的网格。
    private func updateMesh(index: Int, angle: Double) {
        let shouldMirror = Self.shouldMirror(angle)
        guard shouldMirror != mirroredFlags[index] else { return }
        let meshes = shouldMirror ? mirroredMeshes : normalMeshes
        guard meshes.count == 3 else { return }

        func swap(_ entity: ModelEntity, _ mesh: MeshResource) {
            guard var component = entity.model else { return }
            component.mesh = mesh
            entity.model = component
        }

        swap(flatCups[index], meshes[0])
        swap(convexCups[index], meshes[1])
        swap(shells[index], meshes[2])
        mirroredFlags[index] = shouldMirror
    }

    // MARK: - 资源

    private static func makeMesh(_ data: CupMeshData, name: String) throws -> MeshResource {
        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffers.Positions(data.positions)
        descriptor.normals = MeshBuffers.Normals(data.normals)
        descriptor.primitives = .triangles(data.indices)

        let model = try MeshResource.Model(id: name, descriptors: [descriptor])
        var contents = MeshResource.Contents()
        contents.models = [model]
        return try MeshResource.generate(from: contents)
    }

    /// 杯体材质：底色 + 粗糙度 + 一层清漆，高光跟着曲面走。
    /// 平面一侧和凸面一侧各用一份（`tint` 不同），这样没有顶点色也能一眼分出平面 / 凸面。
    /// （模型自带的木纹 / 粗糙度 / 法线贴图暂未接入，见 README。）
    private static func makeCupMaterial(finish: CupFinish, tint: UIColor) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: tint, texture: nil)
        material.roughness = .init(floatLiteral: finish.roughness)
        material.metallic = .init(floatLiteral: 0.0)
        material.clearcoat = .init(floatLiteral: finish.clearcoat)
        material.clearcoatRoughness = .init(floatLiteral: finish.clearcoatRoughness)
        // 网格绕序在生成时已经校正，这里再关掉背面剔除，避免设备上出现"缺一面"。
        material.faceCulling = .none
        return material
    }

    /// 描边壳的材质：深色、哑光、**只画背面**——外扩的壳只在轮廓处露出来，
    /// 把杯子从卡片底色里勾出来（浅色杯子放在白卡片上尤其需要）。
    private static func makeOutlineMaterial(finish: CupFinish) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: finish.outlineColor, texture: nil)
        material.roughness = .init(floatLiteral: 1.0)
        material.metallic = .init(floatLiteral: 0.0)
        material.faceCulling = .front
        return material
    }

    /// 让实体的 -Z 轴指向目标（相机与方向光都按这个约定工作）。
    private static func lookRotation(from source: SIMD3<Float>, to target: SIMD3<Float>) -> simd_quatf {
        let direction = simd_normalize(target - source)
        return simd_quatf(from: SIMD3<Float>(0, 0, -1), to: direction)
    }

    private static func isSettled(_ degrees: Double) -> Bool {
        let remainder = abs(degrees).truncatingRemainder(dividingBy: 180)
        return remainder < 1 || remainder > 179
    }

    /// 把角度归一化到 0..<2π。
    private static func normalized(_ radians: Double) -> Double {
        var value = radians.truncatingRemainder(dividingBy: 2 * Double.pi)
        if value < 0 { value += 2 * Double.pi }
        return value
    }

    /// 多圈翻滚时按角度取模判断用哪一份网格。
    private static func shouldMirror(_ radians: Double) -> Bool {
        let value = normalized(radians)
        return value >= Double.pi / 2 && value < 3 * Double.pi / 2
    }

    /// 落定后先轻轻弹起一点再落下。
    private func scheduleBounce(index: Int) {
        guard bodies.indices.contains(index) else { return }
        bounceTasks[index]?.cancel()

        var resting = Transform()
        resting.translation = SIMD3<Float>(0, 0, 0)
        resting.rotation = simd_quatf(angle: Float(visualAngles[index]), axis: SIMD3<Float>(0, 0, 1))

        bounceTasks[index] = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard let self, !Task.isCancelled, self.bodies.indices.contains(index) else { return }
            var up = resting
            up.translation.y += 0.05
            self.bodies[index].move(to: up, relativeTo: nil, duration: 0.11, timingFunction: .easeOut)
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard !Task.isCancelled, self.bodies.indices.contains(index) else { return }
            self.bodies[index].move(to: resting, relativeTo: nil, duration: 0.13, timingFunction: .easeIn)
            self.bounceTasks[index] = nil
        }
    }
}

/// 弹窗里两只立体筊杯的 3D 舞台。失败时自动退回 2D 绘制。
@MainActor
struct Cup3DStageView: View {
    @ObservedObject var rig: CupSceneRig
    let angles: [Double]
    let finish: CupFinish

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if rig.failed {
                Cup2DRingView(angles: angles)
            } else {
                RealityView { content in
                    rig.build(into: &content, finish: finish)
                } update: { _ in
                    rig.apply(angles: angles, reduceMotion: reduceMotion)
                }
                .onChange(of: finish) { _, newValue in
                    rig.setFinish(newValue)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
