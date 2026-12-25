import Foundation
import RealityKit
import UIKit

/// 物理碰撞分组定义（避开 1 << 0 的 CollisionGroup.default，确保与 RealityKit LiDAR 场景网格无冲突）
struct GameCollisionGroup {
    static let desk       = CollisionGroup(rawValue: 1 << 1)
    static let building   = CollisionGroup(rawValue: 1 << 2)
    static let troop      = CollisionGroup(rawValue: 1 << 3)
    static let projectile = CollisionGroup(rawValue: 1 << 4)
    static let debris     = CollisionGroup(rawValue: 1 << 5)
    static let turretBolt = CollisionGroup(rawValue: 1 << 6)
    static let unitShot   = CollisionGroup(rawValue: 1 << 7)

    /// 真实 LiDAR 场景网格 + 桌面安全防穿透底板
    static let worldSurfaces: CollisionGroup = [desk, .sceneUnderstanding]
}

/// 建筑蓝图规格（用于「原阵地再战」还原玩家阵型以及一键预设现代堡垒）
struct SavedBuildingSpec {
    let kind: BuildingKind
    let localPosition: SIMD3<Float>
}

/// 单次受击结算结果
struct BuildingDamageResult {
    let wasDestroyed: Bool
    let detachedTier: ModelEntity?
    let remainingRatio: Float
}

/// 程序化未来科幻军事 PBR 贴图与材质库（通过 CoreGraphics 在内存中实时生成，零外部资源依赖，100% 兼容 iOS 17）
@MainActor
final class TacticalMaterialLibrary {
    static let shared = TacticalMaterialLibrary()

    private(set) var armorTexture: TextureResource?
    private(set) var glassTexture: TextureResource?
    private(set) var hazardTexture: TextureResource?
    private(set) var helipadTexture: TextureResource?
    private(set) var shieldHexTexture: TextureResource?
    private(set) var scorchTexture: TextureResource?
    private(set) var lunarTexture: TextureResource?

    private init() {
        armorTexture = makeTexture(name: "tac_armor_plate_v3", size: 256, opaque: true) { ctx, rect in
            // 黑曜石钛合金深色渐变装甲板
            let colors = [
                UIColor(red: 0.14, green: 0.19, blue: 0.28, alpha: 1).cgColor,
                UIColor(red: 0.08, green: 0.12, blue: 0.19, alpha: 1).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
            } else {
                UIColor(red: 0.12, green: 0.16, blue: 0.24, alpha: 1).setFill()
                ctx.fill(rect)
            }
            // 斜切装甲接缝线
            UIColor(red: 0.04, green: 0.07, blue: 0.12, alpha: 1).setStroke()
            ctx.setLineWidth(4)
            ctx.stroke(rect.insetBy(dx: 6, dy: 6))
            ctx.move(to: CGPoint(x: 0, y: rect.midY))
            ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            ctx.move(to: CGPoint(x: rect.midX, y: 0))
            ctx.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            ctx.strokePath()
            // 未来科技青色能量电路微光接缝
            UIColor(red: 0.18, green: 0.80, blue: 0.99, alpha: 0.55).setStroke()
            ctx.setLineWidth(2)
            ctx.move(to: CGPoint(x: 18, y: rect.midY - 2))
            ctx.addLine(to: CGPoint(x: rect.midX - 18, y: rect.midY - 2))
            ctx.move(to: CGPoint(x: rect.midX + 18, y: rect.midY + 2))
            ctx.addLine(to: CGPoint(x: rect.maxX - 18, y: rect.midY + 2))
            ctx.move(to: CGPoint(x: rect.midX - 2, y: 18))
            ctx.addLine(to: CGPoint(x: rect.midX - 2, y: rect.midY - 18))
            ctx.strokePath()
            // 钛合金铆钉点阵
            UIColor(red: 0.48, green: 0.62, blue: 0.78, alpha: 1).setFill()
            for x in stride(from: 22, to: 240, by: 48) {
                for y in stride(from: 22, to: 240, by: 48) {
                    ctx.fill(CGRect(x: x, y: y, width: 5, height: 5))
                }
            }
        }

        glassTexture = makeTexture(name: "tac_glass_wall_v3", size: 256, opaque: true) { ctx, rect in
            UIColor(red: 0.05, green: 0.12, blue: 0.24, alpha: 1).setFill()
            ctx.fill(rect)
            let cols = 6, rows = 8
            let cw = rect.width / CGFloat(cols)
            let ch = rect.height / CGFloat(rows)
            for r in 0..<rows {
                for c in 0..<cols {
                    let lit = ((r * 7 + c * 3) % 4 == 0) || (r == 2 && c > 0 && c < 5)
                    let winColor: UIColor = lit
                        ? (r % 3 == 0
                            ? UIColor(red: 0.20, green: 0.88, blue: 1.0, alpha: 1)
                            : (r % 3 == 1
                                ? UIColor(red: 0.68, green: 0.56, blue: 1.0, alpha: 0.95)
                                : UIColor(red: 0.99, green: 0.92, blue: 0.56, alpha: 0.95)))
                        : UIColor(red: 0.42, green: 0.58, blue: 0.76, alpha: 0.20)
                    winColor.setFill()
                    ctx.fill(CGRect(x: CGFloat(c) * cw + 4, y: CGFloat(r) * ch + 4, width: cw - 8, height: ch - 8))
                }
            }
            // 中段未来全息蓝青扫描光带
            let bandColors = [
                UIColor(red: 0.12, green: 0.88, blue: 1.0, alpha: 0.0).cgColor,
                UIColor(red: 0.12, green: 0.88, blue: 1.0, alpha: 0.42).cgColor,
                UIColor(red: 0.12, green: 0.88, blue: 1.0, alpha: 0.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bandColors, locations: [0, 0.5, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 92), end: CGPoint(x: 0, y: 156), options: [])
            }
            UIColor(red: 0.04, green: 0.07, blue: 0.14, alpha: 1).setStroke()
            ctx.setLineWidth(5)
            for r in 0...rows {
                ctx.move(to: CGPoint(x: 0, y: CGFloat(r) * ch))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: CGFloat(r) * ch))
            }
            for c in 0...cols {
                ctx.move(to: CGPoint(x: CGFloat(c) * cw, y: 0))
                ctx.addLine(to: CGPoint(x: CGFloat(c) * cw, y: rect.maxY))
            }
            ctx.strokePath()
        }

        hazardTexture = makeTexture(name: "tac_hazard_bunker_v3", size: 256, opaque: true) { ctx, rect in
            UIColor(red: 0.18, green: 0.23, blue: 0.31, alpha: 1).setFill()
            ctx.fill(rect)
            // 顶部科技青色能量边线
            UIColor(red: 0.16, green: 0.86, blue: 1.0, alpha: 0.85).setFill()
            ctx.fill(CGRect(x: 0, y: 10, width: rect.width, height: 6))
            // 底部黑黄军工警戒斜纹
            let bandY = rect.height - 44
            UIColor(red: 0.96, green: 0.64, blue: 0.08, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: bandY, width: rect.width, height: 44))
            UIColor(red: 0.07, green: 0.10, blue: 0.16, alpha: 1).setFill()
            for x in stride(from: -60, to: 320, by: 36) {
                let path = UIBezierPath()
                path.move(to: CGPoint(x: CGFloat(x), y: bandY))
                path.addLine(to: CGPoint(x: CGFloat(x + 18), y: bandY))
                path.addLine(to: CGPoint(x: CGFloat(x - 6), y: rect.height))
                path.addLine(to: CGPoint(x: CGFloat(x - 24), y: rect.height))
                path.close()
                path.fill()
            }
        }

        helipadTexture = makeTexture(name: "tac_helipad_v3", size: 256, opaque: true) { ctx, rect in
            UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1).setFill()
            ctx.fill(rect)
            UIColor(red: 0.16, green: 0.86, blue: 1.0, alpha: 0.9).setStroke()
            ctx.setLineWidth(8)
            ctx.strokeEllipse(in: rect.insetBy(dx: 24, dy: 24))
            UIColor(red: 0.96, green: 0.64, blue: 0.08, alpha: 1).setStroke()
            ctx.setLineWidth(8)
            ctx.strokeEllipse(in: rect.insetBy(dx: 40, dy: 40))
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 88, y: 72, width: 18, height: 112))
            ctx.fill(CGRect(x: 150, y: 72, width: 18, height: 112))
            ctx.fill(CGRect(x: 88, y: 118, width: 80, height: 18))
        }

        shieldHexTexture = makeTexture(name: "tac_shield_hex_v3", size: 256, opaque: false) { ctx, rect in
            // 半透明青色底膜 + 蜂窝六边形能量力场栅格
            UIColor(red: 0.12, green: 0.82, blue: 1.0, alpha: 0.18).setFill()
            ctx.fill(rect)
            UIColor(red: 0.35, green: 0.94, blue: 1.0, alpha: 0.82).setStroke()
            ctx.setLineWidth(2.4)
            let radius: CGFloat = 22
            let dx: CGFloat = radius * 1.5
            let dy: CGFloat = radius * sqrt(3.0)
            var col = 0
            var x: CGFloat = -radius
            while x < rect.width + radius * 2 {
                let yOffset: CGFloat = (col % 2 == 0) ? 0 : dy * 0.5
                var y: CGFloat = -dy + yOffset
                while y < rect.height + dy * 2 {
                    let path = UIBezierPath()
                    for i in 0..<6 {
                        let angle = CGFloat(i) * (.pi / 3.0)
                        let px = x + cos(angle) * (radius - 1.5)
                        let py = y + sin(angle) * (radius - 1.5)
                        if i == 0 { path.move(to: CGPoint(x: px, y: py)) }
                        else { path.addLine(to: CGPoint(x: px, y: py)) }
                    }
                    path.close()
                    path.stroke()
                    y += dy
                }
                x += dx
                col += 1
            }
            // 顶部高亮能量封边
            UIColor(red: 0.72, green: 0.98, blue: 1.0, alpha: 0.95).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 6))
        }

        scorchTexture = makeTexture(name: "tac_scorch_crater_v3", size: 256, opaque: false) { ctx, rect in
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let colors = [
                UIColor(red: 1.0, green: 0.42, blue: 0.08, alpha: 0.82).cgColor,
                UIColor(red: 0.14, green: 0.06, blue: 0.04, alpha: 0.92).cgColor,
                UIColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 0.68).cgColor,
                UIColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 0.0).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.24, 0.62, 1.0]) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: center,
                    startRadius: 2,
                    endCenter: center,
                    endRadius: rect.width * 0.48,
                    options: []
                )
            }
        }

        // 未来科技感太空月球环形山表面纹理（月壤深灰玄武岩 + 多层陨石坑光影 + 科幻六角能量网格与轨道航标）
        lunarTexture = makeTexture(name: "tac_lunar_surface_v6", size: 512, opaque: true) { ctx, rect in
            let w = rect.width, h = rect.height
            let cx = w * 0.5, cy = h * 0.5
            let bgColors = [
                UIColor(red: 0.24, green: 0.28, blue: 0.34, alpha: 1).cgColor,
                UIColor(red: 0.15, green: 0.18, blue: 0.23, alpha: 1).cgColor,
                UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1).cgColor
            ] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 0.62, 1.0]) {
                ctx.drawRadialGradient(g, startCenter: CGPoint(x: cx, y: cy), startRadius: 8, endCenter: CGPoint(x: cx, y: cy), endRadius: w * 0.52, options: [.drawsAfterEndLocation])
            }
            // 绘制确定性环形山陨石坑（凹陷暗底 + 银灰高光外缘）
            var seed: UInt64 = 42913
            func nextRand() -> CGFloat {
                seed = (seed &* 6364136223846793005 &+ 1442695040888963407)
                return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
            }
            for _ in 0..<26 {
                let ang = nextRand() * .pi * 2.0
                let dist = (0.18 + nextRand() * 0.30) * w
                let cr = (0.025 + nextRand() * 0.068) * w
                let px = cx + cos(ang) * dist
                let py = cy + sin(ang) * dist
                let cColors = [
                    UIColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 0.72).cgColor,
                    UIColor(red: 0.16, green: 0.20, blue: 0.26, alpha: 0.45).cgColor,
                    UIColor(red: 0.68, green: 0.76, blue: 0.86, alpha: 0.38).cgColor,
                    UIColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 0.0).cgColor
                ] as CFArray
                if let cg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cColors, locations: [0.0, 0.58, 0.84, 1.0]) {
                    ctx.drawRadialGradient(cg, startCenter: CGPoint(x: px - cr * 0.12, y: py - cr * 0.12), startRadius: 1, endCenter: CGPoint(x: px, y: py), endRadius: cr, options: [])
                }
            }
            // 未来基地同心青色轨道圆环与放射能量导线
            UIColor(red: 0.16, green: 0.82, blue: 0.98, alpha: 0.42).setStroke()
            ctx.setLineWidth(2.0)
            for frac: CGFloat in [0.18, 0.31, 0.44] {
                ctx.strokeEllipse(in: CGRect(x: cx - w * frac, y: cy - h * frac, width: w * frac * 2, height: h * frac * 2))
            }
            for k in 0..<8 {
                let a = CGFloat(k) * (.pi / 4.0)
                ctx.move(to: CGPoint(x: cx + cos(a) * w * 0.12, y: cy + sin(a) * h * 0.12))
                ctx.addLine(to: CGPoint(x: cx + cos(a) * w * 0.46, y: cy + sin(a) * h * 0.46))
            }
            ctx.strokePath()
        }
    }

    func lunarSurfaceMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = lunarTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 1))
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.18)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.86)
        return mat
    }

    func lunarRockMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.26, green: 0.29, blue: 0.34, alpha: 1))
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.12)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.92)
        return mat
    }

    func armorMaterial(tint: UIColor = UIColor(red: 0.62, green: 0.70, blue: 0.80, alpha: 1)) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = armorTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: tint, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: tint)
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.68)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.38)
        return mat
    }

    func darkSteelMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.13, green: 0.17, blue: 0.24, alpha: 1))
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.82)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.30)
        return mat
    }

    func oliveSteelMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        let tint = UIColor(red: 0.44, green: 0.49, blue: 0.42, alpha: 1)
        if let tex = armorTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: tint, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: tint)
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.68)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.42)
        return mat
    }

    func copperMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.72, green: 0.38, blue: 0.12, alpha: 1))
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.90)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.26)
        return mat
    }

    func brassCasingMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.95, green: 0.74, blue: 0.14, alpha: 1))
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.94)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.20)
        return mat
    }

    func amberVisorMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        let amber = UIColor(red: 0.98, green: 0.66, blue: 0.08, alpha: 1)
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: amber)
        mat.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: amber)
        mat.emissiveIntensity = 1.6
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.92)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.12)
        return mat
    }

    func glassWallMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = glassTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.14, green: 0.32, blue: 0.54, alpha: 1))
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.62)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.18)
        return mat
    }

    func hazardBunkerMaterial(tint: UIColor = .white) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = hazardTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: tint, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.42, green: 0.46, blue: 0.52, alpha: 1))
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.25)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.72)
        return mat
    }

    func helipadMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = helipadTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .darkGray)
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.35)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.52)
        return mat
    }

    func emissiveMaterial(color: UIColor, intensity: Float = 2.0) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: color)
        mat.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: color)
        mat.emissiveIntensity = intensity
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.2)
        return mat
    }

    func energyShieldMaterial(
        color: UIColor = .systemCyan,
        opacity: Float = 0.42,
        useHexTexture: Bool = false
    ) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if useHexTexture, let tex = shieldHexTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: color, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: color)
        }
        mat.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: color)
        mat.emissiveIntensity = useHexTexture ? 2.1 : 1.6
        mat.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.12)
        return mat
    }

    func scorchMaterial(opacity: Float = 0.90) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let tex = scorchTexture {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        } else {
            mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: UIColor(red: 0.08, green: 0.05, blue: 0.04, alpha: 1))
        }
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.0)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.96)
        mat.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        return mat
    }

    func fireballMaterial(color: UIColor, intensity: Float = 3.2, opacity: Float = 0.92) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: color)
        mat.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: color)
        mat.emissiveIntensity = intensity
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.4)
        mat.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        return mat
    }

    func smokeMaterial(darkness: CGFloat = 0.11, opacity: Float = 0.68) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = PhysicallyBasedMaterial.BaseColor(
            tint: UIColor(red: darkness, green: darkness * 1.05, blue: darkness * 1.15, alpha: 1)
        )
        mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.0)
        mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.95)
        mat.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        return mat
    }

    private func makeTexture(name: String, size: Int, opaque: Bool = true, draw: (CGContext, CGRect) -> Void) -> TextureResource? {
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = opaque
        let renderer = UIGraphicsImageRenderer(size: rect.size, format: format)
        let image = renderer.image { rendererCtx in
            draw(rendererCtx.cgContext, rect)
        }
        guard let cgImage = image.cgImage else { return nil }
        return try? TextureResource.generate(from: cgImage, withName: name, options: .init(semantic: .color))
    }
}

/// 防御建筑运行时状态记录：包含血量、3D 血条、受击闪白、模块化分层与现代武器/动画节点
final class BuildingRecord {
    let id: UUID = UUID()
    let kind: BuildingKind
    let entity: ModelEntity
    let footprintSize: SIMD3<Float>
    let totalHeight: Float
    let restLocalPosition: SIMD3<Float>

    var maxHealth: Float
    var health: Float
    var isDestroyed: Bool = false

    /// 轨道炮塔旋转炮头、火控雷达盘、炮口焰与冷却
    let turretHead: Entity?
    let radarDish: Entity?
    let turretMuzzleFlash: Entity?
    var turretFireCooldown: Float = 0.35
    private var muzzleFlashTimer: Float = 0

    /// 聚变核心三层逆向约束环与等离子核
    let coreRingA: Entity?
    let coreRingB: Entity?
    let coreRingC: Entity?
    let coreCrystal: Entity?

    /// 指挥大厦屋顶闪烁航空信标 + 悬浮全息光环
    let beaconEntity: ModelEntity?
    let holoHalo: Entity?

    /// 底座反重力悬浮光环（仅反重力开启时亮起并呼吸脉动）
    let hoverHalo: Entity?

    /// 03号城墙 / 聚变核心半透明六边形能量力场护盾（受击瞬闪，血量 < 25% 碎裂消散）
    let energyShield: Entity?
    private let shieldPanels: [ModelEntity]
    private var shieldFlashTimer: Float = 0
    private var isShieldFlashing: Bool = false
    var isShieldShattered: Bool = false

    /// 建筑损毁冒烟 GPU 粒子节点（血量 < 50% 自动挂载持续冒烟）
    var damagedSmokeEntity: Entity? = nil

    /// 受损冒烟计时器（血量 < 52% 时周期释放电弧火花）
    var smolderTimer: Float = 0

    /// 可逐层脱落的模块化建筑部件
    var modularTiers: [ModelEntity]
    private let initialTierCount: Int

    /// 顶部 3D 公告板血条
    private let healthBarPivot: Entity
    private let healthBarFill: ModelEntity
    private let healthBarFullWidth: Float

    /// 受击闪烁计时
    private var hitFlashTimer: Float = 0
    private var isFlashing: Bool = false
    private let baseTint: UIColor

    init(
        kind: BuildingKind,
        entity: ModelEntity,
        footprintSize: SIMD3<Float>,
        totalHeight: Float,
        restLocalPosition: SIMD3<Float>,
        maxHealth: Float,
        baseTint: UIColor,
        turretHead: Entity? = nil,
        radarDish: Entity? = nil,
        turretMuzzleFlash: Entity? = nil,
        coreRingA: Entity? = nil,
        coreRingB: Entity? = nil,
        coreRingC: Entity? = nil,
        coreCrystal: Entity? = nil,
        beaconEntity: ModelEntity? = nil,
        holoHalo: Entity? = nil,
        hoverHalo: Entity? = nil,
        energyShield: Entity? = nil,
        shieldPanels: [ModelEntity] = [],
        modularTiers: [ModelEntity] = [],
        healthBarPivot: Entity,
        healthBarFill: ModelEntity,
        healthBarFullWidth: Float
    ) {
        self.kind = kind
        self.entity = entity
        self.footprintSize = footprintSize
        self.totalHeight = totalHeight
        self.restLocalPosition = restLocalPosition
        self.maxHealth = maxHealth
        self.health = maxHealth
        self.baseTint = baseTint
        self.turretHead = turretHead
        self.radarDish = radarDish
        self.turretMuzzleFlash = turretMuzzleFlash
        self.coreRingA = coreRingA
        self.coreRingB = coreRingB
        self.coreRingC = coreRingC
        self.coreCrystal = coreCrystal
        self.beaconEntity = beaconEntity
        self.holoHalo = holoHalo
        self.hoverHalo = hoverHalo
        self.energyShield = energyShield
        self.shieldPanels = shieldPanels
        self.modularTiers = modularTiers
        self.initialTierCount = modularTiers.count
        self.healthBarPivot = healthBarPivot
        self.healthBarFill = healthBarFill
        self.healthBarFullWidth = healthBarFullWidth
    }

    var healthRatio: Float {
        max(0, min(1, health / max(1, maxHealth)))
    }

    @MainActor
    func takeDamage(_ amount: Float) -> BuildingDamageResult {
        guard !isDestroyed else {
            return BuildingDamageResult(wasDestroyed: false, detachedTier: nil, remainingRatio: 0)
        }

        health = max(0, health - amount)
        let ratio = healthRatio

        updateHealthBarVisual(ratio: ratio)
        triggerHitFlash()
        if !isShieldShattered, !shieldPanels.isEmpty {
            if ratio < 0.25 {
                isShieldShattered = true
                energyShield?.isEnabled = false
            } else {
                triggerShieldImpactFlash()
            }
        }

        if health <= 0 {
            isDestroyed = true
            return BuildingDamageResult(wasDestroyed: true, detachedTier: nil, remainingRatio: 0)
        }

        var detached: ModelEntity? = nil
        if initialTierCount > 0 && !modularTiers.isEmpty {
            let expectedRemainingTiers = Int(ceil(ratio * Float(initialTierCount)))
            if modularTiers.count > max(1, expectedRemainingTiers) {
                detached = modularTiers.removeLast()
            }
        }
        return BuildingDamageResult(wasDestroyed: false, detachedTier: detached, remainingRatio: ratio)
    }

    @MainActor
    func triggerMuzzleFlash(duration: Float = 0.085) {
        muzzleFlashTimer = duration
        turretMuzzleFlash?.isEnabled = true
    }

    @MainActor
    func updateVisuals(
        deltaTime: Float,
        elapsedTime: Float,
        cameraWorldPosition: SIMD3<Float>,
        antiGravityEnabled: Bool = true
    ) {
        if hitFlashTimer > 0 {
            hitFlashTimer = max(0, hitFlashTimer - deltaTime)
            if hitFlashTimer == 0 && isFlashing {
                isFlashing = false
                applyDamageTintedMaterial(ratio: healthRatio)
            }
        }

        if shieldFlashTimer > 0 {
            shieldFlashTimer = max(0, shieldFlashTimer - deltaTime)
            if shieldFlashTimer == 0 && isShieldFlashing {
                isShieldFlashing = false
                restoreShieldMaterial()
            }
        }

        // 六边形能量护盾呼吸微光脉动
        if let shield = energyShield, !isShieldShattered {
            let pulse: Float = 1.0 + sin(elapsedTime * 4.4) * 0.014
            shield.scale = SIMD3<Float>(pulse, 1.0, pulse)
        }

        if muzzleFlashTimer > 0 {
            muzzleFlashTimer = max(0, muzzleFlashTimer - deltaTime)
            if muzzleFlashTimer == 0 {
                turretMuzzleFlash?.isEnabled = false
            }
        }

        // 反重力底座悬停能量光环呼吸动画
        if let halo = hoverHalo {
            halo.isEnabled = antiGravityEnabled
            if antiGravityEnabled {
                let s: Float = 1.0 + sin(elapsedTime * 5.2) * 0.055
                halo.scale = SIMD3<Float>(s, 1.0, s)
            }
        }

        // 3D 血条实时公告板朝向 AR 相机
        let pivotWorldPos = healthBarPivot.position(relativeTo: nil)
        if simd_distance_squared(pivotWorldPos, cameraWorldPosition) > 0.0025 {
            healthBarPivot.look(
                at: cameraWorldPosition,
                from: pivotWorldPos,
                upVector: SIMD3<Float>(0, 1, 0),
                relativeTo: nil
            )
        }

        // 轨道炮塔火控雷达自转
        if let radar = radarDish {
            radar.orientation = simd_quatf(angle: elapsedTime * 4.2, axis: SIMD3<Float>(0, 1, 0))
        }

        // 指挥大厦屋顶航空红灯周期闪烁 + 全息战术光环旋转
        if let beacon = beaconEntity {
            let lit = sin(elapsedTime * 6.5) > 0
            beacon.model?.materials = [UnlitMaterial(color: lit ? .systemRed : UIColor(red: 0.25, green: 0.04, blue: 0.04, alpha: 1))]
        }
        if let holo = holoHalo {
            holo.orientation = simd_quatf(angle: elapsedTime * 1.6, axis: SIMD3<Float>(0, 1, 0))
            holo.position.y = 0.025 + sin(elapsedTime * 3.2) * 0.003
        }

        // 聚变核心三层逆向陀螺约束环 + 脉动等离子核
        if let ringA = coreRingA {
            ringA.orientation = simd_quatf(angle: elapsedTime * 1.5, axis: SIMD3<Float>(1, 0.7, 0))
        }
        if let ringB = coreRingB {
            ringB.orientation = simd_quatf(angle: -elapsedTime * 2.2, axis: SIMD3<Float>(0, 1, 0.8))
        }
        if let ringC = coreRingC {
            ringC.orientation = simd_quatf(angle: elapsedTime * 3.1, axis: SIMD3<Float>(0.6, -0.5, 1))
        }
        if let crystal = coreCrystal {
            let pulse: Float = 1.0 + sin(elapsedTime * 4.8) * 0.14
            crystal.scale = SIMD3<Float>(repeating: pulse)
            crystal.orientation = simd_quatf(angle: elapsedTime * 2.4, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: .pi * 0.25, axis: SIMD3<Float>(1, 0, 1))
        }
    }

    private func triggerHitFlash() {
        hitFlashTimer = 0.10
        isFlashing = true
        let flashMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.93, blue: 0.76, alpha: 1.0))
        entity.model?.materials = [flashMat]
    }

    @MainActor
    private func triggerShieldImpactFlash() {
        shieldFlashTimer = 0.14
        isShieldFlashing = true
        let impactMat = TacticalMaterialLibrary.shared.energyShieldMaterial(
            color: UIColor(red: 0.78, green: 0.98, blue: 1.0, alpha: 1.0),
            opacity: 0.84,
            useHexTexture: true
        )
        for panel in shieldPanels {
            panel.model?.materials = [impactMat]
        }
    }

    @MainActor
    private func restoreShieldMaterial() {
        let baseOpacity: Float = (kind == .core) ? 0.24 : 0.44
        let restMat = TacticalMaterialLibrary.shared.energyShieldMaterial(
            color: UIColor(red: 0.26, green: 0.88, blue: 1.0, alpha: 1.0),
            opacity: baseOpacity,
            useHexTexture: true
        )
        for panel in shieldPanels {
            panel.model?.materials = [restMat]
        }
    }

    @MainActor
    private func applyDamageTintedMaterial(ratio: Float) {
        let scorch = UIColor(red: 0.32, green: 0.12, blue: 0.10, alpha: 1.0)
        let blended = Self.blendColor(from: scorch, to: baseTint, factor: CGFloat(ratio))
        if kind == .wall {
            entity.model?.materials = [TacticalMaterialLibrary.shared.hazardBunkerMaterial(tint: blended)]
        } else {
            entity.model?.materials = [TacticalMaterialLibrary.shared.armorMaterial(tint: blended)]
        }
    }

    private func updateHealthBarVisual(ratio: Float) {
        let clamped = max(0.001, ratio)
        healthBarFill.scale.x = clamped
        healthBarFill.position.x = healthBarFullWidth * 0.5 * (1.0 - clamped)

        let barColor: UIColor
        if ratio > 0.6 { barColor = .systemGreen }
        else if ratio > 0.3 { barColor = .systemOrange }
        else { barColor = .systemRed }
        healthBarFill.model?.materials = [UnlitMaterial(color: barColor)]
    }

    private static func blendColor(from c1: UIColor, to c2: UIColor, factor: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        c1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        c2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(
            red: r1 + (r2 - r1) * factor,
            green: g1 + (g2 - g1) * factor,
            blue: b1 + (b2 - b1) * factor,
            alpha: 1.0
        )
    }
}

/// 未来科幻桌面微缩 3D 设施、突击兵/MBT-X9/VTOL-07 兵种、弹壳/电弧特效与模块化坍塌碎屑工厂（100% iOS 17 安全图元 + .usdz 自动替换槽）
@MainActor
enum BuildingFactory {
    /// 内存缓存已解析的 .usdz 模板实体，避免批量部署时重复磁盘 IO 与反序列化
    private static var usdzTemplateCache: [String: Entity] = [:]

    /// 按 1:1 原始米制比例加载已校准坐标系的 .usdz 场景资源（用于 Models/lunar_diorama.usdz 厚体月岩沙盘）
    static func loadRawUSDZ(named resourceName: String) -> Entity? {
        let template: Entity
        if let cached = usdzTemplateCache[resourceName] {
            template = cached
        } else {
            let url = Bundle.main.url(forResource: resourceName, withExtension: "usdz")
                ?? Bundle.main.url(forResource: resourceName, withExtension: "usdz", subdirectory: "Models")
            guard let modelURL = url,
                  let loaded = try? Entity.load(contentsOf: modelURL, withName: nil) else {
                return nil
            }
            usdzTemplateCache[resourceName] = loaded
            template = loaded
        }
        let instance = template.clone(recursive: true)
        instance.name = "USDZ_Raw_\(resourceName)"
        return instance
    }

    /// 若工程 Bundle 内置了高精度 .usdz 真 3D 模型（如 mbt_x9.usdz / trooper.usdz / vtol_hound.usdz / def_twr_01.usdz / wall_03.usdz）
    /// 则自动加载、按目标高度归一化缩放、X/Z 几何居中、底面精确贴合 Y=0，并校准朝前方向（RealityKit 以 -Z 为前向）。
    static func loadCustomUSDZ(named resourceName: String, targetHeight: Float, yawOffset: Float = 0) -> Entity? {
        let template: Entity
        if let cached = usdzTemplateCache[resourceName] {
            template = cached
        } else {
            let url = Bundle.main.url(forResource: resourceName, withExtension: "usdz")
                ?? Bundle.main.url(forResource: resourceName, withExtension: "usdz", subdirectory: "Models")
            guard let modelURL = url,
                  let loaded = try? Entity.load(contentsOf: modelURL, withName: nil) else {
                return nil
            }
            usdzTemplateCache[resourceName] = loaded
            template = loaded
        }

        let instance = template.clone(recursive: true)
        let bounds = instance.visualBounds(relativeTo: instance)
        let h = max(0.001, bounds.extents.y)
        let scale = targetHeight / h

        let container = Entity()
        container.name = "USDZ_\(resourceName)"
        instance.scale = SIMD3<Float>(repeating: scale)
        instance.position = SIMD3<Float>(
            -bounds.center.x * scale,
            -bounds.min.y * scale,
            -bounds.center.z * scale
        )
        let orientPivot = Entity()
        orientPivot.orientation = simd_quatf(angle: yawOffset, axis: SIMD3<Float>(0, 1, 0))
        orientPivot.addChild(instance)
        container.addChild(orientPivot)
        return container
    }

    // MARK: - 1. 未来防御建筑生成

    static func createBuilding(kind: BuildingKind, at localPosition: SIMD3<Float>) -> BuildingRecord {
        let libs = TacticalMaterialLibrary.shared
        let baseSize: SIMD3<Float>
        let totalVisualHeight: Float
        let mass: Float
        let baseTint: UIColor

        switch kind {
        case .turret:
            baseSize = SIMD3<Float>(0.072, 0.036, 0.072)
            totalVisualHeight = 0.138
            mass = 0.52
            baseTint = UIColor(red: 0.54, green: 0.58, blue: 0.52, alpha: 1)
        case .wall:
            baseSize = SIMD3<Float>(0.156, 0.062, 0.066)
            totalVisualHeight = 0.104
            mass = 0.68
            baseTint = UIColor(red: 0.66, green: 0.70, blue: 0.74, alpha: 1)
        case .tower:
            baseSize = SIMD3<Float>(0.076, 0.030, 0.076)
            totalVisualHeight = 0.196
            mass = 0.56
            baseTint = UIColor(red: 0.56, green: 0.62, blue: 0.70, alpha: 1)
        case .core:
            baseSize = SIMD3<Float>(0.108, 0.052, 0.108)
            totalVisualHeight = 0.165
            mass = 0.92
            baseTint = UIColor(red: 0.56, green: 0.64, blue: 0.82, alpha: 1)
        }

        let baseMat: PhysicallyBasedMaterial = (kind == .wall)
            ? libs.hazardBunkerMaterial(tint: baseTint)
            : libs.armorMaterial(tint: baseTint)

        let rootEntity = ModelEntity(
            mesh: .generateBox(size: baseSize, cornerRadius: 0.004),
            materials: [baseMat]
        )
        rootEntity.name = "Building_\(kind.callsign)_\(UUID().uuidString.prefix(6))"

        let restLocalPos = SIMD3<Float>(
            localPosition.x,
            localPosition.y + baseSize.y * 0.5 + 0.003,
            localPosition.z
        )
        rootEntity.position = restLocalPos

        var modularTiers: [ModelEntity] = []
        var turretHead: Entity? = nil
        var radarDish: Entity? = nil
        var turretMuzzleFlash: Entity? = nil
        var coreRingA: Entity? = nil
        var coreRingB: Entity? = nil
        var coreRingC: Entity? = nil
        var coreCrystal: Entity? = nil
        var beaconEntity: ModelEntity? = nil
        var holoHalo: Entity? = nil
        var energyShield: Entity? = nil
        var shieldPanels: [ModelEntity] = []

        // 每座建筑底部的反重力科幻悬停光环
        let haloRadius = max(baseSize.x, baseSize.z) * 0.56
        let hoverHalo = makeOrbitalRingFrame(
            radius: haloRadius,
            thickness: 0.0026,
            material: libs.emissiveMaterial(color: .systemCyan, intensity: 2.0)
        )
        hoverHalo.position = SIMD3<Float>(0, -baseSize.y * 0.46, 0)
        rootEntity.addChild(hoverHalo)

        let buildingYawOffset: Float = (kind == .turret) ? .pi : 0
        let customBuildHeight: Float = (kind == .turret) ? 0.146 : ((kind == .wall) ? 0.112 : ((kind == .core) ? 0.185 : totalVisualHeight))
        if let customBuildingMesh = loadCustomUSDZ(named: kind.usdzResourceName, targetHeight: customBuildHeight, yawOffset: buildingYawOffset) {
            // 已加载 Blender 精修高精度 .usdz 真 3D PBR 模型（含自发光通道与可动子部件）：隐藏占位方块底座
            rootEntity.model = nil
            if kind == .turret {
                customBuildingMesh.position.y -= baseSize.y * 0.5
                rootEntity.addChild(customBuildingMesh)

                let flashMat = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.58, blue: 0.18, alpha: 1), intensity: 6.5)
                let flashCoreMat = libs.emissiveMaterial(color: UIColor(red: 0.75, green: 0.95, blue: 1.0, alpha: 1), intensity: 7.5)
                let mFlash = Entity()
                for xo: Float in [-0.013, 0.013] {
                    let outer = ModelEntity(mesh: .generateCone(height: 0.026, radius: 0.0085), materials: [flashMat])
                    outer.orientation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
                    outer.position = SIMD3<Float>(xo, 0, -0.010)
                    let core = ModelEntity(mesh: .generateSphere(radius: 0.0055), materials: [flashCoreMat])
                    core.position = SIMD3<Float>(xo, 0, 0)
                    mFlash.addChild(outer)
                    mFlash.addChild(core)
                }
                mFlash.isEnabled = false

                // 优先使用 Blender 精确切分的独立 TurretHead 节点（八角底座焊死桌面，仅上部双联炮头 360° 追瞄与俯仰！）
                if let splitHead = customBuildingMesh.findEntity(named: "TurretHead") {
                    let headPosInRoot = splitHead.position(relativeTo: rootEntity)
                    let turretPivot = Entity()
                    turretPivot.name = "ArticulatedUSDZTurretHead"
                    turretPivot.position = headPosInRoot
                    rootEntity.addChild(turretPivot)
                    splitHead.setParent(turretPivot, preservingWorldTransform: true)
                    mFlash.position = SIMD3<Float>(0, 0.014, -0.068)
                    turretPivot.addChild(mFlash)
                    turretHead = turretPivot
                } else {
                    let barrelHeightOffset: Float = customBuildHeight * 0.74
                    let turretPivot = Entity()
                    turretPivot.name = "CustomUSDZTurretPivot"
                    turretPivot.position = SIMD3<Float>(0, barrelHeightOffset - baseSize.y * 0.5, 0)
                    customBuildingMesh.position = SIMD3<Float>(0, -barrelHeightOffset, 0)
                    turretPivot.addChild(customBuildingMesh)
                    mFlash.position = SIMD3<Float>(0, 0.004, -0.068)
                    turretPivot.addChild(mFlash)
                    rootEntity.addChild(turretPivot)
                    turretHead = turretPivot
                }
                turretMuzzleFlash = mFlash
            } else {
                customBuildingMesh.position.y -= baseSize.y * 0.5
                rootEntity.addChild(customBuildingMesh)
            }
        } else {
            switch kind {
            case .turret:
                let built = buildRailgunTurretModules(baseSize: baseSize)
                modularTiers = built.tiers
                turretHead = built.head
                radarDish = built.radar
                turretMuzzleFlash = built.muzzleFlash
                for t in built.tiers { rootEntity.addChild(t) }
                rootEntity.addChild(built.head)

            case .wall:
                let built = buildERABastionModules(baseSize: baseSize)
                for pillar in built.pillars { rootEntity.addChild(pillar) }
                modularTiers = built.tiers
                for t in built.tiers { rootEntity.addChild(t) }

            case .tower:
                let built = buildCommandTowerModules(baseSize: baseSize)
                modularTiers = built.tiers
                beaconEntity = built.beacon
                holoHalo = built.holoHalo
                for t in built.tiers { rootEntity.addChild(t) }

            case .core:
                let built = buildFusionCoreModules(baseSize: baseSize)
                modularTiers = built.tiers
                coreRingA = built.ringA
                coreRingB = built.ringB
                coreRingC = built.ringC
                coreCrystal = built.crystal
                for t in built.tiers { rootEntity.addChild(t) }
                rootEntity.addChild(built.ringA)
                rootEntity.addChild(built.ringB)
                rootEntity.addChild(built.ringC)
                rootEntity.addChild(built.crystal)
                rootEntity.addChild(built.beam)
            }
        }

        // 为 03号城墙与聚变核心挂载半透明发光六边形能量力场屏障（复刻参考视频半透明全息能量盾质感！）
        if kind == .wall {
            let shieldBundle = makeWallHexEnergyShield(width: 0.168, height: 0.046, yBase: customBuildHeight - baseSize.y * 0.5 - 0.008)
            rootEntity.addChild(shieldBundle.root)
            energyShield = shieldBundle.root
            shieldPanels = shieldBundle.panels
        } else if kind == .core {
            let shieldBundle = makeCoreHexContainmentShield(radius: 0.092, height: 0.135, yCenter: 0.068 - baseSize.y * 0.5)
            rootEntity.addChild(shieldBundle.root)
            energyShield = shieldBundle.root
            shieldPanels = shieldBundle.panels
        }

        // 3D 顶部公告板血条
        let barWidth: Float = max(0.062, baseSize.x * 0.85)
        let (healthPivot, healthFill) = makeHealthBar(
            width: barWidth,
            yOffset: totalVisualHeight - baseSize.y * 0.5 + 0.026
        )
        rootEntity.addChild(healthPivot)

        // 涵盖整体高度的复合碰撞箱
        let collisionCenterY = (totalVisualHeight - baseSize.y) * 0.5
        let collisionBox = ShapeResource.generateBox(
            size: SIMD3<Float>(baseSize.x, totalVisualHeight, baseSize.z)
        ).offsetBy(translation: SIMD3<Float>(0, collisionCenterY, 0))

        rootEntity.components.set(CollisionComponent(
            shapes: [collisionBox],
            filter: CollisionFilter(group: GameCollisionGroup.building, mask: .all)
        ))

        let physicsMaterial = PhysicsMaterialResource.generate(
            staticFriction: 0.85,
            dynamicFriction: 0.65,
            restitution: 0.14
        )
        rootEntity.components.set(PhysicsBodyComponent(
            shapes: [collisionBox],
            mass: mass,
            material: physicsMaterial,
            mode: .dynamic
        ))
        rootEntity.components.set(PhysicsMotionComponent())

        return BuildingRecord(
            kind: kind,
            entity: rootEntity,
            footprintSize: baseSize,
            totalHeight: totalVisualHeight,
            restLocalPosition: restLocalPos,
            maxHealth: kind.maxHealth,
            baseTint: baseTint,
            turretHead: turretHead,
            radarDish: radarDish,
            turretMuzzleFlash: turretMuzzleFlash,
            coreRingA: coreRingA,
            coreRingB: coreRingB,
            coreRingC: coreRingC,
            coreCrystal: coreCrystal,
            beaconEntity: beaconEntity,
            holoHalo: holoHalo,
            hoverHalo: hoverHalo,
            energyShield: energyShield,
            shieldPanels: shieldPanels,
            modularTiers: modularTiers,
            healthBarPivot: healthPivot,
            healthBarFill: healthFill,
            healthBarFullWidth: barWidth
        )
    }

    // MARK: - 2. 四类现代军事设施高精度多部件拼装

    private static func buildRailgunTurretModules(
        baseSize: SIMD3<Float>
    ) -> (tiers: [ModelEntity], head: Entity, radar: Entity, muzzleFlash: Entity) {
        let libs = TacticalMaterialLibrary.shared
        let darkSteel = libs.darkSteelMaterial()
        let oliveSteel = libs.oliveSteelMaterial()
        let cyanGlow = libs.emissiveMaterial(color: .systemCyan, intensity: 2.8)
        let orangeGlow = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.56, blue: 0.16, alpha: 1), intensity: 4.2)

        // DEF-TWR 01 重型柱身 + 6根外伸液压锚固腿 + 两侧弯曲金属弹链
        let shaft = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.050, 0.044, 0.050), cornerRadius: 0.008),
            materials: [oliveSteel]
        )
        shaft.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.022, 0)
        for i in 0..<6 {
            let ang = Float(i) * (2.0 * .pi / 6.0)
            let strut = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.008, 0.022, 0.015), cornerRadius: 0.002),
                materials: [darkSteel]
            )
            strut.position = SIMD3<Float>(cos(ang) * baseSize.x * 0.52, -0.026, sin(ang) * baseSize.z * 0.52)
            strut.orientation = simd_quatf(angle: -ang, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: 0.45, axis: SIMD3<Float>(0, 0, 1))
            shaft.addChild(strut)
        }
        for sx: Float in [-1, 1] {
            let belt = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.007, 0.028, 0.012), cornerRadius: 0.001),
                materials: [darkSteel]
            )
            belt.position = SIMD3<Float>(sx * 0.027, 0.004, -0.004)
            belt.orientation = simd_quatf(angle: sx * 0.22, axis: SIMD3<Float>(0, 0, 1))
            shaft.addChild(belt)
        }
        let collar = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.060, 0.014, 0.060), cornerRadius: 0.006),
            materials: [oliveSteel]
        )
        collar.position = SIMD3<Float>(0, 0.024, 0)
        shaft.addChild(collar)

        // DEF-TWR 01 旋转炮塔本体（-Z 为炮口方向，匹配 Entity.look(at:)）
        let head = Entity()
        head.name = "DEFTWR01TurretHead"
        head.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.064, 0)

        let shroud = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.048, 0.024, 0.056), cornerRadius: 0.004),
            materials: [oliveSteel]
        )
        head.addChild(shroud)

        // 左右两侧装甲弹药荚舱 + 弹鼓
        for sx: Float in [-1, 1] {
            let pod = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.016, 0.020, 0.034), cornerRadius: 0.003),
                materials: [oliveSteel]
            )
            pod.position = SIMD3<Float>(sx * 0.031, 0.002, 0.004)
            head.addChild(pod)

            let drum = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.014, 0.013, 0.014), cornerRadius: 0.004),
                materials: [darkSteel]
            )
            drum.position = SIMD3<Float>(sx * 0.031, -0.010, 0.006)
            head.addChild(drum)
        }

        // 双联长管重型穿甲机炮（真实圆柱炮管）+ 镂空炮口制退器 + 顶部蓝光充能槽
        for xOffset: Float in [-0.013, 0.013] {
            let barrel = ModelEntity(
                mesh: .generateCylinder(height: 0.058, radius: 0.0040),
                materials: [darkSteel]
            )
            barrel.position = SIMD3<Float>(xOffset, 0.001, -0.048)
            barrel.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            head.addChild(barrel)

            let brake = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.0086, 0.0086, 0.014), cornerRadius: 0.001),
                materials: [oliveSteel]
            )
            brake.position = SIMD3<Float>(xOffset, 0.001, -0.072)
            head.addChild(brake)

            let capGlow = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.004, 0.003, 0.014)),
                materials: [cyanGlow]
            )
            capGlow.position = SIMD3<Float>(xOffset, 0.013, 0.012)
            head.addChild(capGlow)
        }

        // 中央双青色光电火控镜头
        for yOff: Float in [-0.004, 0.004] {
            let lens = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.007, 0.004, 0.005)),
                materials: [cyanGlow]
            )
            lens.position = SIMD3<Float>(0, yOff + 0.001, -0.029)
            head.addChild(lens)
        }

        // 双联橙蓝混合圆锥炮口烈焰（开火时瞬亮）
        let muzzleFlash = Entity()
        muzzleFlash.position = SIMD3<Float>(0, 0.001, -0.084)
        for xOffset: Float in [-0.013, 0.013] {
            let core = ModelEntity(mesh: .generateSphere(radius: 0.0065), materials: [cyanGlow])
            core.position = SIMD3<Float>(xOffset, 0, 0)
            let flame = ModelEntity(mesh: .generateCone(height: 0.028, radius: 0.0085), materials: [orangeGlow])
            flame.position = SIMD3<Float>(xOffset, 0, -0.012)
            flame.orientation = simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            muzzleFlash.addChild(core)
            muzzleFlash.addChild(flame)
        }
        muzzleFlash.isEnabled = false
        head.addChild(muzzleFlash)

        // 后置通信天线
        let radar = Entity()
        radar.position = SIMD3<Float>(0.018, 0.022, 0.020)
        let ant = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.002, 0.028, 0.002)), materials: [darkSteel])
        radar.addChild(ant)
        head.addChild(radar)

        return ([shaft], head, radar, muzzleFlash)
    }

    private static func buildERABastionModules(
        baseSize: SIMD3<Float>
    ) -> (pillars: [ModelEntity], tiers: [ModelEntity]) {
        let libs = TacticalMaterialLibrary.shared
        let darkSteel = libs.darkSteelMaterial()
        let armor = libs.armorMaterial(tint: UIColor(red: 0.62, green: 0.66, blue: 0.72, alpha: 1))
        let cyanGlow = libs.emissiveMaterial(color: .systemCyan, intensity: 2.5)
        let shieldMat = libs.energyShieldMaterial(color: UIColor(red: 0.45, green: 0.88, blue: 1.0, alpha: 1), opacity: 0.75, useHexTexture: true)

        // 03号 双层重装堡垒城墙：5根前斜重型装甲扶壁肋柱
        var pillars: [ModelEntity] = []
        for xOffset: Float in [-0.064, -0.032, 0.0, 0.032, 0.064] {
            let buttress = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.012, baseSize.y * 1.15, baseSize.z * 0.42), cornerRadius: 0.002),
                materials: [armor]
            )
            buttress.position = SIMD3<Float>(xOffset, 0.002, -baseSize.z * 0.48)
            buttress.orientation = simd_quatf(angle: 0.18, axis: SIMD3<Float>(1, 0, 0))
            pillars.append(buttress)
        }

        // 前后双排顶层重甲女墙 + 冰蓝能量玻璃胸墙 + 4挺微型自动哨戒机枪/光电球（可逐层炸飞）
        var tiers: [ModelEntity] = []
        for (idx, zOff) in [-baseSize.z * 0.36, baseSize.z * 0.36].enumerated() {
            let parapet = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(baseSize.x * 0.98, 0.022, 0.016), cornerRadius: 0.002),
                materials: [armor]
            )
            parapet.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.011, zOff)

            let glassShield = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(baseSize.x * 0.94, 0.012, 0.004)),
                materials: [shieldMat]
            )
            glassShield.position = SIMD3<Float>(0, 0.017, 0)
            parapet.addChild(glassShield)

            for gx: Float in [-0.048, 0.048] {
                let miniGun = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(0.007, 0.007, 0.014), cornerRadius: 0.001),
                    materials: [darkSteel]
                )
                miniGun.position = SIMD3<Float>(gx, 0.016, idx == 0 ? -0.004 : 0.004)
                parapet.addChild(miniGun)

                let optic = ModelEntity(mesh: .generateSphere(radius: 0.0028), materials: [cyanGlow])
                optic.position = SIMD3<Float>(gx * 0.4, 0.016, idx == 0 ? -0.006 : 0.006)
                parapet.addChild(optic)
            }
            tiers.append(parapet)
        }

        return (pillars, tiers)
    }

    private static func buildCommandTowerModules(
        baseSize: SIMD3<Float>
    ) -> (tiers: [ModelEntity], beacon: ModelEntity, holoHalo: Entity) {
        let libs = TacticalMaterialLibrary.shared
        let copper = libs.copperMaterial()
        let armor = libs.armorMaterial(tint: UIColor(red: 0.60, green: 0.66, blue: 0.74, alpha: 1))
        let cyanGlow = libs.emissiveMaterial(color: UIColor(red: 0.52, green: 0.88, blue: 1.0, alpha: 1), intensity: 2.8)
        let violetGlow = libs.emissiveMaterial(color: UIColor(red: 0.58, green: 0.52, blue: 1.0, alpha: 1), intensity: 2.4)

        // 特斯拉高压电弧塔 TESLA：4根斜撑钢架腿 + 真实圆柱铜绕感应线圈塔身 + 3层青光蓄能环 + 顶球发射极 + 6根放电针
        let coilBody = ModelEntity(
            mesh: .generateCylinder(height: 0.098, radius: 0.016),
            materials: [copper]
        )
        coilBody.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.050, 0)

        for i in 0..<4 {
            let ang = Float(i) * (.pi * 0.5) + .pi * 0.25
            let leg = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.010, 0.068, 0.012), cornerRadius: 0.002),
                materials: [armor]
            )
            leg.position = SIMD3<Float>(cos(ang) * 0.032, -0.028, sin(ang) * 0.032)
            leg.orientation = simd_quatf(angle: -ang, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: 0.42, axis: SIMD3<Float>(0, 0, 1))
            coilBody.addChild(leg)
        }

        for (idx, yOff) in [-0.026 as Float, 0.008, 0.040].enumerated() {
            let capRing = makeOrbitalRingFrame(radius: 0.024 - Float(idx) * 0.002, thickness: 0.0032, material: cyanGlow)
            capRing.position = SIMD3<Float>(0, yOff, 0)
            coilBody.addChild(capRing)
        }

        // 顶部高压放电球 + 外圈放电环 + 6 根高能电弧发射针
        let emitterTop = ModelEntity(
            mesh: .generateSphere(radius: 0.020),
            materials: [libs.armorMaterial(tint: UIColor(red: 0.65, green: 0.80, blue: 0.96, alpha: 1))]
        )
        emitterTop.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.122, 0)

        let eqRing = makeOrbitalRingFrame(radius: 0.031, thickness: 0.0042, material: armor)
        emitterTop.addChild(eqRing)

        let holoHalo = makeOrbitalRingFrame(radius: 0.036, thickness: 0.0024, material: violetGlow)
        emitterTop.addChild(holoHalo)

        var lastTip = ModelEntity(mesh: .generateSphere(radius: 0.0035), materials: [cyanGlow])
        for i in 0..<6 {
            let ang = Float(i) * (2.0 * .pi / 6.0)
            let rod = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.003, 0.022, 0.003), cornerRadius: 0.001),
                materials: [copper]
            )
            rod.position = SIMD3<Float>(cos(ang) * 0.022, 0.014, sin(ang) * 0.022)
            rod.orientation = simd_quatf(angle: -ang, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: -0.58, axis: SIMD3<Float>(0, 0, 1))
            emitterTop.addChild(rod)

            let tip = ModelEntity(mesh: .generateSphere(radius: 0.0034), materials: [cyanGlow])
            tip.position = SIMD3<Float>(cos(ang) * 0.030, 0.024, sin(ang) * 0.030)
            emitterTop.addChild(tip)
            lastTip = tip
        }

        return ([coilBody, emitterTop], lastTip, holoHalo)
    }

    private static func buildFusionCoreModules(
        baseSize: SIMD3<Float>
    ) -> (tiers: [ModelEntity], ringA: Entity, ringB: Entity, ringC: Entity, crystal: Entity, beam: ModelEntity) {
        let libs = TacticalMaterialLibrary.shared
        let darkSteel = libs.darkSteelMaterial()
        let cyanGlow = libs.emissiveMaterial(color: .systemCyan, intensity: 2.5)
        let violetGlow = libs.emissiveMaterial(color: UIColor(red: 0.68, green: 0.36, blue: 1.0, alpha: 1), intensity: 2.6)
        let goldGlow = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.88, blue: 0.28, alpha: 1), intensity: 3.0)
        let beamMat = libs.energyShieldMaterial(color: .systemCyan, opacity: 0.24)

        // 4 根斜置钛金约束柱 + 青色高能导管
        var pylons: [ModelEntity] = []
        let rOff = baseSize.x * 0.42
        let dirs: [(Float, Float, Float)] = [(1, 0, 0), (-1, 0, .pi), (0, 1, -.pi * 0.5), (0, -1, .pi * 0.5)]
        for (dx, dz, yaw) in dirs {
            let pylon = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.015, 0.068, 0.020), cornerRadius: 0.002),
                materials: [darkSteel]
            )
            pylon.position = SIMD3<Float>(dx * rOff, baseSize.y * 0.5 + 0.030, dz * rOff)
            pylon.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: 0.22, axis: SIMD3<Float>(0, 0, 1))
            let conduit = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.005, 0.058, 0.005)),
                materials: [cyanGlow]
            )
            conduit.position = SIMD3<Float>(-0.007, 0, 0)
            pylon.addChild(conduit)
            pylons.append(pylon)
        }

        // 三层嵌套逆向旋转陀螺约束环（钛灰 + 赛博青 + 霓虹紫）
        let coreCenterY = baseSize.y * 0.5 + 0.052
        let ringA = makeOrbitalRingFrame(radius: 0.036, thickness: 0.0044, material: libs.armorMaterial(tint: .lightGray))
        ringA.position = SIMD3<Float>(0, coreCenterY, 0)

        let ringB = makeOrbitalRingFrame(radius: 0.028, thickness: 0.0036, material: cyanGlow)
        ringB.position = SIMD3<Float>(0, coreCenterY, 0)

        let ringC = makeOrbitalRingFrame(radius: 0.020, thickness: 0.0028, material: violetGlow)
        ringC.position = SIMD3<Float>(0, coreCenterY, 0)

        let crystal = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.020, 0.020, 0.020), cornerRadius: 0.004),
            materials: [goldGlow]
        )
        crystal.position = SIMD3<Float>(0, coreCenterY, 0)

        let beam = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.013, 0.15, 0.013), cornerRadius: 0.006),
            materials: [beamMat]
        )
        beam.position = SIMD3<Float>(0, baseSize.y * 0.5 + 0.120, 0)

        return (pylons, ringA, ringB, ringC, crystal, beam)
    }

    /// 03号堡垒城墙顶部半透明六边形能量力场屏障（冰蓝六边形网格 + 顶部高亮激光封边 + 两侧能量发生柱）
    private static func makeWallHexEnergyShield(width: Float, height: Float, yBase: Float) -> (root: Entity, panels: [ModelEntity]) {
        let libs = TacticalMaterialLibrary.shared
        let root = Entity()
        root.name = "WallHexEnergyShield"
        root.position = SIMD3<Float>(0, yBase + height * 0.5, 0)

        let hexMat = libs.energyShieldMaterial(
            color: UIColor(red: 0.26, green: 0.88, blue: 1.0, alpha: 1.0),
            opacity: 0.44,
            useHexTexture: true
        )
        let rimMat = libs.emissiveMaterial(color: UIColor(red: 0.58, green: 0.96, blue: 1.0, alpha: 1.0), intensity: 3.2)

        let pane = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(width, height, 0.0032)),
            materials: [hexMat]
        )
        root.addChild(pane)

        let topRail = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(width + 0.004, 0.0026, 0.0045)),
            materials: [rimMat]
        )
        topRail.position = SIMD3<Float>(0, height * 0.5, 0)
        root.addChild(topRail)

        let botRail = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(width, 0.0022, 0.0042)),
            materials: [rimMat]
        )
        botRail.position = SIMD3<Float>(0, -height * 0.5, 0)
        root.addChild(botRail)

        for sx: Float in [-1, 1] {
            let post = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.004, height + 0.003, 0.005)),
                materials: [rimMat]
            )
            post.position = SIMD3<Float>(sx * width * 0.5, 0, 0)
            root.addChild(post)
        }
        return (root, [pane])
    }

    /// 聚变核心外围八角半透明六边形力场保护罩（血量 > 25% 常驻，低于 25% 碎裂）
    private static func makeCoreHexContainmentShield(radius: Float, height: Float, yCenter: Float) -> (root: Entity, panels: [ModelEntity]) {
        let libs = TacticalMaterialLibrary.shared
        let root = Entity()
        root.name = "CoreHexContainmentShield"
        root.position = SIMD3<Float>(0, yCenter, 0)

        let hexMat = libs.energyShieldMaterial(
            color: UIColor(red: 0.24, green: 0.86, blue: 1.0, alpha: 1.0),
            opacity: 0.24,
            useHexTexture: true
        )
        let rimMat = libs.emissiveMaterial(color: UIColor(red: 0.48, green: 0.94, blue: 1.0, alpha: 1.0), intensity: 2.6)

        var panels: [ModelEntity] = []
        let sides = 8
        let segW = 2.0 * radius * tan(.pi / Float(sides))
        for i in 0..<sides {
            let ang = Float(i) * (2.0 * .pi / Float(sides))
            let panel = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(segW * 0.96, height, 0.0022)),
                materials: [hexMat]
            )
            panel.position = SIMD3<Float>(sin(ang) * radius, 0, cos(ang) * radius)
            panel.orientation = simd_quatf(angle: ang, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(panel)
            panels.append(panel)
        }

        let topRing = makeOrbitalRingFrame(radius: radius, thickness: 0.0024, material: rimMat)
        topRing.position = SIMD3<Float>(0, height * 0.5, 0)
        root.addChild(topRing)

        return (root, panels)
    }

    /// 建筑部署全息青光空降牵引光柱（复刻参考视频 00:12–00:17 全息扫描降落建造特效）
    static func makeHolographicDropBeam(height: Float = 0.28, radius: Float = 0.072) -> (root: Entity, scanRing: Entity, column: ModelEntity) {
        let libs = TacticalMaterialLibrary.shared
        let root = Entity()
        root.name = "HolographicDropBeam"

        let beamMat = libs.energyShieldMaterial(
            color: UIColor(red: 0.22, green: 0.90, blue: 1.0, alpha: 1.0),
            opacity: 0.20,
            useHexTexture: false
        )
        let column = ModelEntity(
            mesh: .generateCylinder(height: height, radius: radius),
            materials: [beamMat]
        )
        column.position = SIMD3<Float>(0, height * 0.5, 0)
        root.addChild(column)

        let ringMat = libs.emissiveMaterial(color: UIColor(red: 0.45, green: 0.96, blue: 1.0, alpha: 1.0), intensity: 3.4)
        let groundRing = makeOrbitalRingFrame(radius: radius * 1.15, thickness: 0.0032, material: ringMat)
        groundRing.position = SIMD3<Float>(0, 0.004, 0)
        root.addChild(groundRing)

        let scanRingMat = libs.emissiveMaterial(color: UIColor(red: 0.80, green: 0.98, blue: 1.0, alpha: 1.0), intensity: 4.6)
        let scanRing = makeOrbitalRingFrame(radius: radius * 1.08, thickness: 0.0042, material: scanRingMat)
        scanRing.position = SIMD3<Float>(0, height * 0.85, 0)
        root.addChild(scanRing)

        return (root, scanRing, column)
    }

    // MARK: - iOS 18+ RealityKit GPU ParticleEmitterComponent 电影级粒子工厂

    /// VTOL-07 螺旋制导导弹白色持久尾烟 GPU 粒子发射器（爆炸后脱离滞空 2.2s 缓缓消散）
    static func makeMissileContrailEmitter() -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.impact
        emitter.emitterShape = .point
        emitter.emitterShapeSize = SIMD3<Float>(0.004, 0.004, 0.004)
        emitter.birthLocation = .volume
        emitter.birthDirection = .local
        emitter.emissionDirection = SIMD3<Float>(0, 0, 1)
        emitter.speed = 0.035
        emitter.speedVariation = 0.022
        emitter.isEmitting = true

        emitter.mainEmitter.birthRate = 115
        emitter.mainEmitter.lifeSpan = 2.1
        emitter.mainEmitter.lifeSpanVariation = 0.45
        emitter.mainEmitter.size = 0.011
        emitter.mainEmitter.sizeVariation = 0.004
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 2.9
        emitter.mainEmitter.acceleration = SIMD3<Float>(0, 0.022, 0)
        emitter.mainEmitter.spreadingAngle = 0.42
        emitter.mainEmitter.blendMode = .alpha
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 0.88)),
            end: .single(UIColor(red: 0.65, green: 0.68, blue: 0.72, alpha: 0.0))
        )
        return emitter
    }

    /// 烟花瀑布式抛物线灼热火星雨 GPU 粒子发射器（复刻参考视频 00:31–00:33 满屏金橙火花喷泉！）
    static func makeFireworkSparksEmitter(intensity: Float = 1.0) -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.sparks
        let clamped = max(0.5, min(2.0, intensity))
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3<Float>(repeating: 0.022 * clamped)
        emitter.birthLocation = .surface
        emitter.birthDirection = .normal
        emitter.speed = 0.66 * clamped
        emitter.speedVariation = 0.28 * clamped
        emitter.burstCount = Int(68.0 * clamped)
        emitter.burstCountVariation = 14
        emitter.timing = .once(warmUp: 0, emit: .init(duration: 0.11, variation: nil))

        emitter.mainEmitter.birthRate = 160.0 * clamped
        emitter.mainEmitter.lifeSpan = 0.88
        emitter.mainEmitter.lifeSpanVariation = 0.30
        emitter.mainEmitter.size = 0.0068 * clamped
        emitter.mainEmitter.sizeVariation = 0.0026
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 0.14
        emitter.mainEmitter.acceleration = SIMD3<Float>(0, -1.72, 0)
        emitter.mainEmitter.spreadingAngle = .pi * 0.62
        emitter.mainEmitter.blendMode = .additive
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 1.0, green: 0.96, blue: 0.74, alpha: 1.0)),
            end: .single(UIColor(red: 1.0, green: 0.30, blue: 0.04, alpha: 0.0))
        )
        emitter.burst()
        return emitter
    }

    /// 爆轰白炽火球核心 GPU 粒子发射器
    static func makeFireballEmitter(intensity: Float = 1.0, accentColor: UIColor = .systemOrange) -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.impact
        let clamped = max(0.5, min(2.0, intensity))
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3<Float>(repeating: 0.026 * clamped)
        emitter.birthLocation = .volume
        emitter.birthDirection = .normal
        emitter.speed = 0.20 * clamped
        emitter.speedVariation = 0.09
        emitter.burstCount = Int(28.0 * clamped)
        emitter.burstCountVariation = 6
        emitter.timing = .once(warmUp: 0, emit: .init(duration: 0.12, variation: nil))

        emitter.mainEmitter.birthRate = 95.0 * clamped
        emitter.mainEmitter.lifeSpan = 0.44
        emitter.mainEmitter.lifeSpanVariation = 0.12
        emitter.mainEmitter.size = 0.030 * clamped
        emitter.mainEmitter.sizeVariation = 0.010
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 2.35
        emitter.mainEmitter.acceleration = SIMD3<Float>(0, 0.24, 0)
        emitter.mainEmitter.spreadingAngle = .pi
        emitter.mainEmitter.blendMode = .additive
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 1.0, green: 0.96, blue: 0.78, alpha: 1.0)),
            end: .single(accentColor.withAlphaComponent(0.0))
        )
        emitter.burst()
        return emitter
    }

    /// 滚滚上升滞空焦黑浓烟柱 GPU 粒子发射器
    static func makeBlackSmokeEmitter(intensity: Float = 1.0) -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.impact
        let clamped = max(0.5, min(2.0, intensity))
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3<Float>(0.032 * clamped, 0.020 * clamped, 0.032 * clamped)
        emitter.birthLocation = .volume
        emitter.birthDirection = .local
        emitter.emissionDirection = SIMD3<Float>(0, 1, 0)
        emitter.speed = 0.14 * clamped
        emitter.speedVariation = 0.06
        emitter.burstCount = Int(22.0 * clamped)
        emitter.burstCountVariation = 5
        emitter.timing = .once(warmUp: 0, emit: .init(duration: 0.42, variation: nil))

        emitter.mainEmitter.birthRate = 18.0 * clamped
        emitter.mainEmitter.lifeSpan = 2.5
        emitter.mainEmitter.lifeSpanVariation = 0.65
        emitter.mainEmitter.size = 0.026 * clamped
        emitter.mainEmitter.sizeVariation = 0.008
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 3.2
        emitter.mainEmitter.acceleration = SIMD3<Float>(0.014, 0.058, -0.012)
        emitter.mainEmitter.spreadingAngle = 0.68
        emitter.mainEmitter.blendMode = .alpha
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 0.14, green: 0.13, blue: 0.13, alpha: 0.78)),
            end: .single(UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 0.0))
        )
        emitter.burst()
        return emitter
    }

    /// 受损建筑（HP < 50%）持续战损冒烟 GPU 粒子发射器
    static func makeDamagedBuildingSmokeEmitter() -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.impact
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3<Float>(0.024, 0.012, 0.024)
        emitter.birthLocation = .volume
        emitter.birthDirection = .local
        emitter.emissionDirection = SIMD3<Float>(0, 1, 0)
        emitter.speed = 0.085
        emitter.speedVariation = 0.03
        emitter.isEmitting = true

        emitter.mainEmitter.birthRate = 15
        emitter.mainEmitter.lifeSpan = 1.9
        emitter.mainEmitter.lifeSpanVariation = 0.45
        emitter.mainEmitter.size = 0.016
        emitter.mainEmitter.sizeVariation = 0.005
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 2.8
        emitter.mainEmitter.acceleration = SIMD3<Float>(0.008, 0.045, -0.006)
        emitter.mainEmitter.spreadingAngle = 0.45
        emitter.mainEmitter.blendMode = .alpha
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 0.16, green: 0.14, blue: 0.13, alpha: 0.68)),
            end: .single(UIColor(red: 0.09, green: 0.09, blue: 0.11, alpha: 0.0))
        )
        return emitter
    }

    /// 高压电弧 / 能量护盾碎裂蓝白火花 GPU 爆发发射器
    static func makeElectricSparkBurstEmitter(color: UIColor = UIColor(red: 0.55, green: 0.88, blue: 1.0, alpha: 1.0), count: Int = 34) -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent.Presets.sparks
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = SIMD3<Float>(repeating: 0.016)
        emitter.birthLocation = .surface
        emitter.birthDirection = .normal
        emitter.speed = 0.42
        emitter.speedVariation = 0.18
        emitter.burstCount = count
        emitter.burstCountVariation = 8
        emitter.timing = .once(warmUp: 0, emit: .init(duration: 0.10, variation: nil))

        emitter.mainEmitter.birthRate = 120.0
        emitter.mainEmitter.lifeSpan = 0.48
        emitter.mainEmitter.lifeSpanVariation = 0.16
        emitter.mainEmitter.size = 0.0052
        emitter.mainEmitter.sizeVariation = 0.0020
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 0.1
        emitter.mainEmitter.acceleration = SIMD3<Float>(0, -1.25, 0)
        emitter.mainEmitter.spreadingAngle = .pi * 0.72
        emitter.mainEmitter.blendMode = .additive
        emitter.mainEmitter.opacityCurve = .quickFadeInOut
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor.white),
            end: .single(color.withAlphaComponent(0.0))
        )
        emitter.burst()
        return emitter
    }

    /// VTOL-07 独立螺旋制导空地导弹实体（含炽橙喷口尾焰 + iOS 18 GPU 持续白色尾烟发射器）
    static func makeGuidedMissileEntity() -> (missile: ModelEntity, contrailNode: Entity) {
        let libs = TacticalMaterialLibrary.shared
        let bodyMat = libs.armorMaterial(tint: UIColor(red: 0.88, green: 0.90, blue: 0.94, alpha: 1.0))
        let tipMat = libs.emissiveMaterial(color: .systemRed, intensity: 2.2)
        let plumeMat = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.62, blue: 0.14, alpha: 1.0), intensity: 5.5)

        // 沿 -Z 方向朝前（匹配 look(at:)）
        let missile = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(0.0052, 0.0052, 0.032), cornerRadius: 0.0022),
            materials: [bodyMat]
        )
        missile.name = "VTOLGuidedMissile_\(UUID().uuidString.prefix(5))"

        let nose = ModelEntity(
            mesh: .generateCone(height: 0.011, radius: 0.0032),
            materials: [tipMat]
        )
        nose.position = SIMD3<Float>(0, 0, -0.020)
        nose.orientation = simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        missile.addChild(nose)

        let flame = ModelEntity(
            mesh: .generateCone(height: 0.018, radius: 0.0046),
            materials: [plumeMat]
        )
        flame.position = SIMD3<Float>(0, 0, 0.022)
        flame.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        missile.addChild(flame)

        // 挂载在导弹尾部的独立 GPU 白烟发射器节点（引爆时脱离滞空 2.2s 完整保留螺旋白烟轨迹！）
        let contrailNode = Entity()
        contrailNode.name = "MissileContrailEmitter"
        contrailNode.position = SIMD3<Float>(0, 0, 0.020)
        contrailNode.components.set(makeMissileContrailEmitter())
        missile.addChild(contrailNode)

        return (missile, contrailNode)
    }

    /// 用 8 段短杆拼接八边形轨道约束环（无需 iOS 18 generateCylinder/Torus）
    private static func makeOrbitalRingFrame(radius: Float, thickness: Float, material: Material) -> Entity {
        let ring = Entity()
        let segments = 8
        let segLen = 2.0 * radius * tan(.pi / Float(segments))
        for i in 0..<segments {
            let angle = Float(i) * (2.0 * .pi / Float(segments))
            let seg = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(segLen, thickness, thickness), cornerRadius: thickness * 0.25),
                materials: [material]
            )
            seg.position = SIMD3<Float>(sin(angle) * radius, 0, cos(angle) * radius)
            seg.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
            ring.addChild(seg)
        }
        return ring
    }

    // MARK: - 3. 3D 公告板血条

    static func makeHealthBar(width: Float, yOffset: Float) -> (pivot: Entity, fill: ModelEntity) {
        let height: Float = 0.007
        let depth: Float = 0.0025

        let pivot = Entity()
        pivot.name = "HealthBarPivot"
        pivot.position = SIMD3<Float>(0, yOffset, 0)

        let bg = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(width + 0.004, height + 0.003, depth)),
            materials: [UnlitMaterial(color: UIColor.black.withAlphaComponent(0.78))]
        )
        bg.position = SIMD3<Float>(0, 0, 0.001)
        pivot.addChild(bg)

        let fill = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(width, height, depth)),
            materials: [UnlitMaterial(color: .systemGreen)]
        )
        fill.position = SIMD3<Float>(0, 0, -0.0005)
        pivot.addChild(fill)

        return (pivot, fill)
    }

    // MARK: - 4. 现代战争 3 类进攻装甲/机甲/无人机兵种工厂（100% iOS 17 安全图元）

    struct UnitVisualRig {
        let root: ModelEntity
        let bodyPivot: Entity
        let turretPivot: Entity?
        let legL: Entity?
        let legR: Entity?
        let rotors: [Entity]
        let muzzleFlash: Entity?
        let healthBarPivot: Entity
        let healthBarFill: ModelEntity
        let healthBarWidth: Float
    }

    static func createUnitEntity(kind: AttackerUnitKind, at localPosition: SIMD3<Float>) -> UnitVisualRig {
        let libs = TacticalMaterialLibrary.shared
        let slateArmor = libs.armorMaterial(tint: UIColor(red: 0.44, green: 0.49, blue: 0.56, alpha: 1))
        let oliveHull = libs.oliveSteelMaterial()
        let darkFrame = libs.darkSteelMaterial()
        let visorMat = libs.amberVisorMaterial()
        let cyanGlow = libs.emissiveMaterial(color: UIColor(red: 0.30, green: 0.88, blue: 1.0, alpha: 1), intensity: 2.8)
        let jetOrange = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.56, blue: 0.16, alpha: 1), intensity: 3.0)
        let whiteGlow = libs.emissiveMaterial(color: .white, intensity: 3.0)
        let yellowBand = libs.emissiveMaterial(color: .systemYellow, intensity: 1.4)
        let flashCyan = libs.emissiveMaterial(color: UIColor(red: 0.62, green: 0.96, blue: 1.0, alpha: 1), intensity: 4.6)
        let flashGold = libs.emissiveMaterial(color: UIColor(red: 1.0, green: 0.88, blue: 0.35, alpha: 1), intensity: 4.6)

        // 隐形轻量根实体（承载碰撞体与物理），子部件挂载在 bodyPivot 上方便动画
        let root = ModelEntity()
        root.name = "Attacker_\(kind.rawValue)_\(UUID().uuidString.prefix(5))"
        root.position = SIMD3<Float>(localPosition.x, kind.cruiseAltitude, localPosition.z)

        let bodyPivot = Entity()
        root.addChild(bodyPivot)

        var turretPivot: Entity? = nil
        var legL: Entity? = nil
        var legR: Entity? = nil
        var rotors: [Entity] = []
        var muzzleFlash: Entity? = nil
        let barWidth: Float
        let barY: Float
        let collisionShape: ShapeResource

        // 优先加载 Blender 精修内置高精度 .usdz 真 3D PBR 模型（全部已统一 +Z 朝前，翻转 π 对应 RealityKit -Z 前向）
        let customUSDZHeight: Float = (kind == .mech) ? 0.064 : (kind == .tank ? 0.056 : 0.044)
        let unitYawOffset: Float = .pi
        if let customModel = loadCustomUSDZ(named: kind.usdzResourceName, targetHeight: customUSDZHeight, yawOffset: unitYawOffset) {
            bodyPivot.addChild(customModel)
            let mFlash = ModelEntity(mesh: .generateSphere(radius: kind == .tank ? 0.010 : 0.0075), materials: [kind == .drone ? flashGold : flashCyan])
            mFlash.isEnabled = false

            // MBT-X9 独立可动炮塔节点：车体沿路线行驶，上部电磁轨道炮塔独立旋转锁敌！
            if kind == .tank, let splitTurret = customModel.findEntity(named: "Turret") {
                let tPos = splitTurret.position(relativeTo: bodyPivot)
                let tPiv = Entity()
                tPiv.name = "ArticulatedTankTurret"
                tPiv.position = tPos
                bodyPivot.addChild(tPiv)
                splitTurret.setParent(tPiv, preservingWorldTransform: true)
                mFlash.position = SIMD3<Float>(0, 0.008, -0.068)
                tPiv.addChild(mFlash)
                turretPivot = tPiv
            } else {
                mFlash.position = SIMD3<Float>(
                    0,
                    kind == .drone ? 0.006 : (kind == .tank ? 0.036 : 0.038),
                    kind == .tank ? -0.066 : (kind == .drone ? -0.060 : -0.036)
                )
                bodyPivot.addChild(mFlash)
            }
            muzzleFlash = mFlash
            barWidth = (kind == .mech) ? 0.038 : 0.056
            barY = (kind == .mech) ? 0.072 : (kind == .tank ? 0.066 : 0.052)
            collisionShape = (kind == .mech)
                ? ShapeResource.generateCapsule(height: 0.062, radius: 0.019)
                : ShapeResource.generateBox(size: SIMD3<Float>(0.064, 0.044, 0.088))
        } else {
            switch kind {
            case .mech:
                // === 未来重装电磁突击兵（-Z 为朝前方向：琥珀金护目镜全盔 + 炭灰外骨骼护甲 + 胸前青光电池 + 发光电磁突击步枪）===
                func buildLeg(sx: Float) -> Entity {
                    let g = Entity(); g.position = SIMD3<Float>(sx * 0.0068, 0.022, 0)
                    let thigh = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0068, 0.011, 0.0072), cornerRadius: 0.001), materials: [darkFrame])
                    thigh.position = SIMD3<Float>(0, -0.005, 0); g.addChild(thigh)
                    let knee = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0064, 0.0045, 0.005), cornerRadius: 0.001), materials: [slateArmor])
                    knee.position = SIMD3<Float>(0, -0.011, -0.003); g.addChild(knee)
                    let greave = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0068, 0.010, 0.0076), cornerRadius: 0.001), materials: [slateArmor])
                    greave.position = SIMD3<Float>(0, -0.0165, 0); g.addChild(greave)
                    let boot = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0072, 0.0042, 0.0125), cornerRadius: 0.001), materials: [darkFrame])
                    boot.position = SIMD3<Float>(0, -0.0205, -0.0025); g.addChild(boot)
                    return g
                }
                let lP = buildLeg(sx: -1); bodyPivot.addChild(lP); legL = lP
                let rP = buildLeg(sx: 1); bodyPivot.addChild(rP); legR = rP

                let pelvis = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.018, 0.007, 0.011), cornerRadius: 0.002), materials: [darkFrame])
                pelvis.position = SIMD3<Float>(0, 0.0245, 0); bodyPivot.addChild(pelvis)

                let torso = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.019, 0.0165, 0.0125), cornerRadius: 0.003), materials: [slateArmor])
                torso.position = SIMD3<Float>(0, 0.035, 0); bodyPivot.addChild(torso)
                for xo: Float in [-0.003, 0.001] {
                    let cell = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0022, 0.0055, 0.0022)), materials: [cyanGlow])
                    cell.position = SIMD3<Float>(xo, 0.0365, -0.0068); bodyPivot.addChild(cell)
                }
                let pack = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.013, 0.013, 0.0055), cornerRadius: 0.001), materials: [darkFrame])
                pack.position = SIMD3<Float>(0, 0.036, 0.0082); bodyPivot.addChild(pack)

                let helm = ModelEntity(mesh: .generateSphere(radius: 0.0078), materials: [slateArmor])
                helm.position = SIMD3<Float>(0, 0.0495, -0.0005); bodyPivot.addChild(helm)
                let visor = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0112, 0.0046, 0.0055), cornerRadius: 0.001), materials: [visorMat])
                visor.position = SIMD3<Float>(0, 0.0498, -0.0055); bodyPivot.addChild(visor)
                let jawGlow = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0038, 0.0018, 0.002)), materials: [cyanGlow])
                jawGlow.position = SIMD3<Float>(0, 0.0460, -0.0078); bodyPivot.addChild(jawGlow)
                let ant = ModelEntity(mesh: .generateCylinder(height: 0.011, radius: 0.0006), materials: [darkFrame])
                ant.position = SIMD3<Float>(0.0078, 0.055, 0.001); bodyPivot.addChild(ant)

                for xo: Float in [-0.013, 0.013] {
                    let paul = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0072, 0.0085, 0.0095), cornerRadius: 0.002), materials: [slateArmor])
                    paul.position = SIMD3<Float>(xo, 0.0395, 0); bodyPivot.addChild(paul)
                }

                // 手持发光电磁突击步枪（青光加速导轨 + 青光弹匣 + 枪口青焰）
                let rifle = Entity(); rifle.position = SIMD3<Float>(0.005, 0.0325, -0.016)
                let rBody = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0046, 0.0068, 0.030), cornerRadius: 0.001), materials: [darkFrame])
                rifle.addChild(rBody)
                let rGlow = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0050, 0.0024, 0.012)), materials: [cyanGlow])
                rGlow.position = SIMD3<Float>(0, 0.0018, -0.007); rifle.addChild(rGlow)
                let rMag = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0032, 0.0085, 0.0052)), materials: [darkFrame])
                rMag.position = SIMD3<Float>(0, -0.0065, 0.001); rifle.addChild(rMag)
                let rMagGlow = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0036, 0.0045, 0.0018)), materials: [cyanGlow])
                rMagGlow.position = SIMD3<Float>(0, -0.0065, 0.001); rifle.addChild(rMagGlow)
                bodyPivot.addChild(rifle)

                let mFlash = ModelEntity(mesh: .generateSphere(radius: 0.0072), materials: [flashCyan])
                mFlash.position = SIMD3<Float>(0.005, 0.033, -0.041); mFlash.isEnabled = false
                bodyPivot.addChild(mFlash); muzzleFlash = mFlash

                barWidth = 0.036; barY = 0.064
                collisionShape = ShapeResource.generateCapsule(height: 0.054, radius: 0.018)

            case .tank:
                // === MBT-X9 重型电磁主战坦克（-Z 朝前：青光轮毂负重轮 + 发光履带 + 分叉电磁轨道主炮 + 双侧机炮 + 尾部橙焰喷口）===
                let hull = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.040, 0.0145, 0.064), cornerRadius: 0.003), materials: [slateArmor])
                hull.position = SIMD3<Float>(0, 0.0145, 0); bodyPivot.addChild(hull)
                let glacis = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.034, 0.008, 0.018), cornerRadius: 0.002), materials: [darkFrame])
                glacis.position = SIMD3<Float>(0, 0.015, -0.030)
                glacis.orientation = simd_quatf(angle: -0.42, axis: SIMD3<Float>(1, 0, 0))
                bodyPivot.addChild(glacis)

                for xo: Float in [-0.014, 0.014] {
                    let headLight = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0045, 0.0025, 0.002)), materials: [whiteGlow])
                    headLight.position = SIMD3<Float>(xo, 0.0175, -0.0345); bodyPivot.addChild(headLight)
                    let exhaust = ModelEntity(mesh: .generateCylinder(height: 0.006, radius: 0.0030), materials: [jetOrange])
                    exhaust.position = SIMD3<Float>(xo * 0.72, 0.017, 0.034)
                    exhaust.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                    bodyPivot.addChild(exhaust)
                }

                // 左右侧裙装甲 + 青光履带 + 5对真实圆柱负重轮与青光轮毂！
                for sx: Float in [-1, 1] {
                    let track = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0095, 0.0125, 0.068), cornerRadius: 0.002), materials: [darkFrame])
                    track.position = SIMD3<Float>(sx * 0.0225, 0.0075, 0); bodyPivot.addChild(track)
                    let skirt = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0045, 0.011, 0.056), cornerRadius: 0.001), materials: [slateArmor])
                    skirt.position = SIMD3<Float>(sx * 0.0268, 0.0135, 0); bodyPivot.addChild(skirt)
                    let fGlow = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0102, 0.0085, 0.008)), materials: [cyanGlow])
                    fGlow.position = SIMD3<Float>(sx * 0.0225, 0.0085, -0.0325); bodyPivot.addChild(fGlow)

                    for w in 0..<5 {
                        let wz: Float = -0.022 + Float(w) * 0.011
                        let wheel = ModelEntity(mesh: .generateCylinder(height: 0.010, radius: 0.0048), materials: [darkFrame])
                        wheel.position = SIMD3<Float>(sx * 0.0225, 0.0055, wz)
                        wheel.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
                        bodyPivot.addChild(wheel)
                        let rim = ModelEntity(mesh: .generateCylinder(height: 0.0108, radius: 0.0033), materials: [cyanGlow])
                        rim.position = SIMD3<Float>(sx * 0.0225, 0.0055, wz)
                        rim.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
                        bodyPivot.addChild(rim)
                    }
                }

                // 多面重甲炮塔 + 分叉双轨电磁主炮 + 双侧机炮 + 三光电观瞄 + 双天线
                let turret = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.036, 0.0135, 0.036), cornerRadius: 0.003), materials: [slateArmor])
                turret.position = SIMD3<Float>(0, 0.0265, 0.003); bodyPivot.addChild(turret)
                for xo: Float in [-0.0032, 0.0032] {
                    let rail = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0032, 0.0064, 0.048), cornerRadius: 0.001), materials: [darkFrame])
                    rail.position = SIMD3<Float>(xo, 0.0005, -0.036); turret.addChild(rail)
                }
                let railCore = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0028, 0.0036, 0.044)), materials: [cyanGlow])
                railCore.position = SIMD3<Float>(0, 0.0005, -0.035); turret.addChild(railCore)
                for xo: Float in [-0.013, 0.013] {
                    let ant = ModelEntity(mesh: .generateCylinder(height: 0.022, radius: 0.0006), materials: [darkFrame])
                    ant.position = SIMD3<Float>(xo, 0.017, 0.014); turret.addChild(ant)
                    let sideGun = ModelEntity(mesh: .generateCylinder(height: 0.016, radius: 0.0012), materials: [darkFrame])
                    sideGun.position = SIMD3<Float>(xo * 1.75, 0.001, -0.010)
                    sideGun.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                    turret.addChild(sideGun)
                }

                let tFlash = ModelEntity(mesh: .generateCone(height: 0.024, radius: 0.009), materials: [flashCyan])
                tFlash.position = SIMD3<Float>(0, 0.027, -0.062)
                tFlash.orientation = simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                tFlash.isEnabled = false
                bodyPivot.addChild(tFlash); muzzleFlash = tFlash

                barWidth = 0.052; barY = 0.056
                collisionShape = ShapeResource.generateBox(size: SIMD3<Float>(0.056, 0.036, 0.068))

            case .drone:
                // === VTOL-07 HOUND 四发倾转重装炮艇（-Z 朝前：橄榄灰隐身机身 + 四倾转涵道涡扇 + 蓝白圆锥尾焰 + 翼下火箭巢/6导弹 + 机头加特林）===
                let fuse = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.024, 0.015, 0.072), cornerRadius: 0.004), materials: [oliveHull])
                bodyPivot.addChild(fuse)
                let canopy = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.015, 0.0085, 0.026), cornerRadius: 0.002), materials: [libs.glassWallMaterial()])
                canopy.position = SIMD3<Float>(0, 0.0082, -0.026)
                canopy.orientation = simd_quatf(angle: -0.22, axis: SIMD3<Float>(1, 0, 0))
                bodyPivot.addChild(canopy)

                // V 型双垂尾
                for sx: Float in [-1, 1] {
                    let vtail = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0028, 0.020, 0.016), cornerRadius: 0.001), materials: [oliveHull])
                    vtail.position = SIMD3<Float>(sx * 0.016, 0.011, 0.032)
                    vtail.orientation = simd_quatf(angle: -sx * 0.35, axis: SIMD3<Float>(0, 0, 1))
                    bodyPivot.addChild(vtail)
                }

                // 4 翼尖倾转涵道涡扇 + 蓝白圆锥喷焰 + 翼下火箭巢/AGM 导弹
                let fanConfigs: [(Float, Bool, Float, Float)] = [
                    (-1, true, 0.040, -0.014), (1, true, 0.040, -0.014),
                    (-1, false, 0.034, 0.018), (1, false, 0.034, 0.018)
                ]
                let plumeMat = libs.energyShieldMaterial(color: UIColor(red: 0.48, green: 0.88, blue: 1.0, alpha: 1), opacity: 0.72)
                for (sx, isFront, spanX, posZ) in fanConfigs {
                    let wing = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(spanX, 0.0036, isFront ? 0.018 : 0.012), cornerRadius: 0.001), materials: [oliveHull])
                    wing.position = SIMD3<Float>(sx * (spanX * 0.5 + 0.006), 0.004, posZ)
                    bodyPivot.addChild(wing)

                    let nac = Entity(); nac.position = SIMD3<Float>(sx * (spanX + 0.010), 0.003, posZ)
                    let shroud = ModelEntity(mesh: .generateCylinder(height: 0.019, radius: 0.0105), materials: [darkFrame])
                    nac.addChild(shroud)
                    let intakeRing = makeOrbitalRingFrame(radius: 0.010, thickness: 0.0022, material: cyanGlow)
                    intakeRing.position = SIMD3<Float>(0, 0.0095, 0); nac.addChild(intakeRing)
                    let plume = ModelEntity(mesh: .generateCone(height: 0.022, radius: 0.0068), materials: [plumeMat])
                    plume.position = SIMD3<Float>(0, -0.020, 0)
                    plume.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
                    nac.addChild(plume)

                    let fanHub = Entity(); fanHub.position = SIMD3<Float>(0, 0.010, 0)
                    let b1 = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.017, 0.0012, 0.0032)), materials: [slateArmor])
                    let b2 = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.0032, 0.0012, 0.017)), materials: [slateArmor])
                    fanHub.addChild(b1); fanHub.addChild(b2)
                    nac.addChild(fanHub); rotors.append(fanHub)
                    bodyPivot.addChild(nac)

                    if isFront {
                        let rPod = ModelEntity(mesh: .generateCylinder(height: 0.015, radius: 0.0048), materials: [darkFrame])
                        rPod.position = SIMD3<Float>(sx * 0.022, -0.004, posZ - 0.002)
                        rPod.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                        bodyPivot.addChild(rPod)
                        for m in 0..<3 {
                            let mx = sx * (0.030 + Float(m) * 0.0042)
                            let my: Float = -0.0045 - (m == 1 ? 0.0025 : 0)
                            let msl = ModelEntity(mesh: .generateCylinder(height: 0.022, radius: 0.0015), materials: [darkFrame])
                            msl.position = SIMD3<Float>(mx, my, posZ - 0.004)
                            msl.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                            bodyPivot.addChild(msl)
                            let band = ModelEntity(mesh: .generateCylinder(height: 0.003, radius: 0.0017), materials: [yellowBand])
                            band.position = SIMD3<Float>(mx, my, posZ - 0.010)
                            band.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                            bodyPivot.addChild(band)
                        }
                    }
                }

                // 机头 FLIR 光电球 + 六管旋转加特林机炮 + 炮口火光
                let flir = ModelEntity(mesh: .generateSphere(radius: 0.0045), materials: [darkFrame])
                flir.position = SIMD3<Float>(0, -0.008, -0.044); bodyPivot.addChild(flir)
                let gatling = ModelEntity(mesh: .generateCylinder(height: 0.024, radius: 0.0026), materials: [darkFrame])
                gatling.position = SIMD3<Float>(0, -0.011, -0.036)
                gatling.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                bodyPivot.addChild(gatling)

                let dFlash = ModelEntity(mesh: .generateCone(height: 0.020, radius: 0.007), materials: [flashGold])
                dFlash.position = SIMD3<Float>(0, -0.011, -0.052)
                dFlash.orientation = simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
                dFlash.isEnabled = false
                bodyPivot.addChild(dFlash); muzzleFlash = dFlash

                barWidth = 0.054; barY = 0.034
                collisionShape = ShapeResource.generateBox(size: SIMD3<Float>(0.088, 0.028, 0.074))
            }
        }

        let (hpPivot, hpFill) = makeHealthBar(width: barWidth, yOffset: barY)
        root.addChild(hpPivot)

        root.components.set(CollisionComponent(
            shapes: [collisionShape],
            filter: CollisionFilter(
                group: GameCollisionGroup.troop,
                mask: [GameCollisionGroup.building, GameCollisionGroup.turretBolt, GameCollisionGroup.projectile, GameCollisionGroup.desk, .sceneUnderstanding]
            )
        ))
        root.components.set(PhysicsBodyComponent(shapes: [collisionShape], mass: 0.12, mode: .kinematic))

        return UnitVisualRig(
            root: root,
            bodyPivot: bodyPivot,
            turretPivot: turretPivot,
            legL: legL,
            legR: legR,
            rotors: rotors,
            muzzleFlash: muzzleFlash,
            healthBarPivot: hpPivot,
            healthBarFill: hpFill,
            healthBarWidth: barWidth
        )
    }

    // MARK: - 5. 模块化逐层剥离与整楼坍塌碎屑

    static func detachModularTier(
        _ tier: ModelEntity,
        from building: ModelEntity,
        impactOriginWorld: SIMD3<Float>,
        parentAnchor: AnchorEntity
    ) -> ModelEntity {
        let worldTransform = tier.transformMatrix(relativeTo: nil)
        let localInAnchor = parentAnchor.convert(transform: Transform(matrix: worldTransform), from: nil)

        tier.removeFromParent()
        tier.transform = localInAnchor
        tier.name = "DetachedTier_\(UUID().uuidString.prefix(5))"

        let boundsSize = tier.visualBounds(relativeTo: tier).extents
        let safeSize = SIMD3<Float>(
            max(0.016, boundsSize.x),
            max(0.012, boundsSize.y),
            max(0.016, boundsSize.z)
        )
        let shape = ShapeResource.generateBox(size: safeSize)
        tier.components.set(CollisionComponent(
            shapes: [shape],
            filter: CollisionFilter(
                group: GameCollisionGroup.debris,
                mask: [GameCollisionGroup.desk, .sceneUnderstanding, GameCollisionGroup.building, GameCollisionGroup.debris]
            )
        ))
        tier.components.set(PhysicsBodyComponent(
            shapes: [shape],
            mass: 0.055,
            material: .generate(staticFriction: 0.62, dynamicFriction: 0.48, restitution: 0.34),
            mode: .dynamic
        ))
        tier.components.set(PhysicsMotionComponent())
        parentAnchor.addChild(tier)

        let tierWorldPos = tier.position(relativeTo: nil)
        var pushDir = tierWorldPos - impactOriginWorld
        pushDir.y = 0
        if simd_length_squared(pushDir) < 1e-5 {
            pushDir = SIMD3<Float>(Float.random(in: -1...1), 0, Float.random(in: -1...1))
        }
        let impulse = simd_normalize(pushDir) * 0.062 + SIMD3<Float>(0, 0.092, 0)
        tier.applyLinearImpulse(impulse, relativeTo: nil)
        tier.applyAngularImpulse(
            SIMD3<Float>(Float.random(in: -0.0055...0.0055), Float.random(in: -0.004...0.004), Float.random(in: -0.0055...0.0055)),
            relativeTo: nil
        )
        return tier
    }

    static func spawnModularCollapse(
        from record: BuildingRecord,
        impactOriginWorld: SIMD3<Float>,
        parentAnchor: AnchorEntity
    ) -> [ModelEntity] {
        let libs = TacticalMaterialLibrary.shared
        var chunks: [ModelEntity] = []
        for tier in record.modularTiers {
            let detached = detachModularTier(tier, from: record.entity, impactOriginWorld: impactOriginWorld, parentAnchor: parentAnchor)
            chunks.append(detached)
        }
        record.modularTiers.removeAll()

        let origin = record.entity.position(relativeTo: parentAnchor)
        let impactLocal = parentAnchor.convert(position: impactOriginWorld, from: nil)
        let debrisCount = (record.kind == .core) ? 18 : 14
        let palette: [UIColor] = record.kind == .core
            ? [.systemYellow, .systemCyan, .systemPurple, .darkGray]
            : [.systemOrange, .darkGray, UIColor(red: 0.25, green: 0.30, blue: 0.38, alpha: 1), .gray]

        for idx in 0..<debrisCount {
            let size = SIMD3<Float>(
                Float.random(in: 0.011...0.032),
                Float.random(in: 0.008...0.022),
                Float.random(in: 0.011...0.030)
            )
            let material: Material
            if idx % 4 == 0 {
                // 灼热发光核心残片
                let emberColor: UIColor = (record.kind == .core) ? .systemCyan : .systemOrange
                material = libs.emissiveMaterial(color: emberColor, intensity: 2.2)
            } else if idx % 2 == 0 {
                // 带程序化科技装甲贴图的钛合金碎板
                material = libs.armorMaterial(tint: palette.randomElement() ?? .darkGray)
            } else {
                var mat = PhysicallyBasedMaterial()
                mat.baseColor = PhysicallyBasedMaterial.BaseColor(tint: palette.randomElement() ?? .darkGray)
                mat.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: 0.55)
                mat.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: 0.58)
                material = mat
            }

            let chunk = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.002), materials: [material])
            let offset = SIMD3<Float>(
                Float.random(in: -0.036...0.036),
                Float.random(in: 0.002...max(0.055, record.totalHeight * 0.72)),
                Float.random(in: -0.036...0.036)
            )
            chunk.position = origin + offset
            let shape = ShapeResource.generateBox(size: size)
            chunk.components.set(CollisionComponent(
                shapes: [shape],
                filter: CollisionFilter(
                    group: GameCollisionGroup.debris,
                    mask: [GameCollisionGroup.desk, .sceneUnderstanding, GameCollisionGroup.building, GameCollisionGroup.debris]
                )
            ))
            chunk.components.set(PhysicsBodyComponent(
                shapes: [shape],
                mass: 0.028,
                material: .generate(staticFriction: 0.58, dynamicFriction: 0.45, restitution: 0.36),
                mode: .dynamic
            ))
            chunk.components.set(PhysicsMotionComponent())
            parentAnchor.addChild(chunk)

            // 真实径向爆破推力（远离撞击点四散喷飞 + 强3D翻滚角动量）
            var radial = chunk.position - impactLocal
            radial.y = 0
            if simd_length_squared(radial) < 1e-5 {
                radial = SIMD3<Float>(Float.random(in: -1...1), 0, Float.random(in: -1...1))
            }
            let radialDir = simd_normalize(radial)
            let ejectSpeed = Float.random(in: 0.038...0.072)
            chunk.applyLinearImpulse(
                radialDir * ejectSpeed + SIMD3<Float>(0, Float.random(in: 0.055...0.115), 0),
                relativeTo: parentAnchor
            )
            chunk.applyAngularImpulse(
                SIMD3<Float>(
                    Float.random(in: -0.0042...0.0042),
                    Float.random(in: -0.0042...0.0042),
                    Float.random(in: -0.0042...0.0042)
                ),
                relativeTo: parentAnchor
            )
            chunks.append(chunk)
        }
        return chunks
    }

    static func spawnHitSparks(
        at localPosition: SIMD3<Float>,
        color: UIColor,
        parentAnchor: AnchorEntity,
        count: Int = 5
    ) -> [ModelEntity] {
        spawnRicochetSparks(
            at: localPosition,
            normalDir: SIMD3<Float>(0, 1, 0),
            color: color,
            parentAnchor: parentAnchor,
            count: count
        )
    }

    /// 金属跳弹/爆炸炙热火花针（高弹性 0.55，会在桌面和建筑表面真实弹跳）
    static func spawnRicochetSparks(
        at localPosition: SIMD3<Float>,
        normalDir: SIMD3<Float>,
        color: UIColor,
        parentAnchor: AnchorEntity,
        count: Int = 8
    ) -> [ModelEntity] {
        var sparks: [ModelEntity] = []
        let sparkMat = TacticalMaterialLibrary.shared.emissiveMaterial(color: color, intensity: 3.4)
        let baseNormal = simd_length_squared(normalDir) > 1e-4 ? simd_normalize(normalDir) : SIMD3<Float>(0, 1, 0)

        for _ in 0..<count {
            let len = Float.random(in: 0.009...0.017)
            let thick: Float = 0.0028
            let size = SIMD3<Float>(thick, thick, len)
            let spark = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.001), materials: [sparkMat])
            spark.position = localPosition + SIMD3<Float>(
                Float.random(in: -0.012...0.012),
                Float.random(in: 0.002...0.018),
                Float.random(in: -0.012...0.012)
            )
            let shape = ShapeResource.generateBox(size: SIMD3<Float>(repeating: 0.0045))
            spark.components.set(CollisionComponent(
                shapes: [shape],
                filter: CollisionFilter(group: GameCollisionGroup.debris, mask: [GameCollisionGroup.desk, .sceneUnderstanding, GameCollisionGroup.building])
            ))
            spark.components.set(PhysicsBodyComponent(
                shapes: [shape],
                mass: 0.005,
                material: .generate(staticFriction: 0.25, dynamicFriction: 0.2, restitution: 0.58),
                mode: .dynamic
            ))
            spark.components.set(PhysicsMotionComponent())
            parentAnchor.addChild(spark)

            let scatter = SIMD3<Float>(
                Float.random(in: -0.9...0.9),
                Float.random(in: 0.2...1.0),
                Float.random(in: -0.9...0.9)
            )
            let dir = simd_normalize(baseNormal * 0.7 + scatter)
            spark.applyLinearImpulse(dir * Float.random(in: 0.018...0.036), relativeTo: parentAnchor)
            spark.applyAngularImpulse(SIMD3<Float>(Float.random(in: -0.002...0.002), Float.random(in: -0.002...0.002), 0), relativeTo: parentAnchor)
            sparks.append(spark)
        }
        return sparks
    }

    /// 科幻发光曳光弹/电磁轨道弹丸（沿 -Z 方向拉长，配合 look(at:) 朝飞行方向对齐）
    static func makeTracerBolt(length: Float, thickness: Float, color: UIColor) -> ModelEntity {
        let boltMat = TacticalMaterialLibrary.shared.emissiveMaterial(color: color, intensity: 3.6)
        let bolt = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(thickness, thickness, length), cornerRadius: thickness * 0.45),
            materials: [boltMat]
        )
        let core = ModelEntity(
            mesh: .generateBox(size: SIMD3<Float>(thickness * 0.48, thickness * 0.48, length * 0.85)),
            materials: [UnlitMaterial(color: .white)]
        )
        bolt.addChild(core)
        return bolt
    }

    /// 桌面焦黑弹坑贴花（贴地生成，带中央余烬高光）
    static func makeScorchDecal(at localPosition: SIMD3<Float>, radius: Float, parentAnchor: AnchorEntity) -> ModelEntity {
        let decal = ModelEntity(
            mesh: .generatePlane(width: radius * 2.0, depth: radius * 2.0),
            materials: [TacticalMaterialLibrary.shared.scorchMaterial(opacity: 0.90)]
        )
        decal.name = "BlastScorchDecal"
        decal.position = SIMD3<Float>(localPosition.x, 0.0022, localPosition.z)
        decal.orientation = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: SIMD3<Float>(0, 1, 0))
        parentAnchor.addChild(decal)
        return decal
    }

    /// 贴地水平扩散冲击波光环（8 段拼接）
    static func makeGroundShockRing(radius: Float, color: UIColor) -> Entity {
        let mat = TacticalMaterialLibrary.shared.emissiveMaterial(color: color, intensity: 2.8)
        return makeOrbitalRingFrame(radius: radius, thickness: 0.0032, material: mat)
    }

    /// 真实黄铜弹壳刚体抛壳（带金属材质、高弹跳系数 0.52，撞击真实桌面或建筑多次翻滚弹跳）
    static func spawnShellCasings(
        at localPosition: SIMD3<Float>,
        ejectDir: SIMD3<Float>,
        parentAnchor: AnchorEntity,
        count: Int = 2
    ) -> [ModelEntity] {
        var casings: [ModelEntity] = []
        let brassMat = TacticalMaterialLibrary.shared.brassCasingMaterial()
        let dir = simd_length_squared(ejectDir) > 1e-4 ? simd_normalize(ejectDir) : SIMD3<Float>(1, 0, 0)
        for _ in 0..<count {
            let casing = ModelEntity(
                mesh: .generateCylinder(height: 0.0072, radius: 0.0015),
                materials: [brassMat]
            )
            casing.position = localPosition + SIMD3<Float>(
                Float.random(in: -0.006...0.006),
                Float.random(in: -0.004...0.004),
                Float.random(in: -0.006...0.006)
            )
            let shape = ShapeResource.generateBox(size: SIMD3<Float>(0.0036, 0.0075, 0.0036))
            casing.components.set(CollisionComponent(
                shapes: [shape],
                filter: CollisionFilter(group: GameCollisionGroup.debris, mask: [GameCollisionGroup.desk, .sceneUnderstanding, GameCollisionGroup.building])
            ))
            casing.components.set(PhysicsBodyComponent(
                shapes: [shape],
                mass: 0.004,
                material: .generate(staticFriction: 0.30, dynamicFriction: 0.22, restitution: 0.52),
                mode: .dynamic
            ))
            casing.components.set(PhysicsMotionComponent())
            parentAnchor.addChild(casing)

            let impulse = (dir * Float.random(in: 0.0016...0.0028))
                + SIMD3<Float>(Float.random(in: -0.0007...0.0007), Float.random(in: 0.0012...0.0022), Float.random(in: -0.0007...0.0007))
            casing.applyLinearImpulse(impulse, relativeTo: parentAnchor)
            casing.applyAngularImpulse(
                SIMD3<Float>(Float.random(in: -0.0004...0.0004), Float.random(in: -0.0004...0.0004), Float.random(in: -0.0004...0.0004)),
                relativeTo: parentAnchor
            )
            casings.append(casing)
        }
        return casings
    }

    /// 炮口空气压力冲击环（开炮瞬间垂直于炮口方向急速扩张）
    static func makeMuzzleShockRing(radius: Float, color: UIColor) -> Entity {
        let mat = TacticalMaterialLibrary.shared.energyShieldMaterial(color: color, opacity: 0.72)
        let ring = makeOrbitalRingFrame(radius: radius, thickness: 0.0022, material: mat)
        // 默认环在 XZ 平面，旋转 90° 到 XY 平面以便用 look(at:) 垂直于飞行方向 -Z
        let wrapper = Entity()
        ring.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        wrapper.addChild(ring)
        return wrapper
    }

    /// 立体分支特斯拉高压闪电链（主锯齿电弧 + 2 条中段分支电弧，100% 3D 立体发光线段）
    static func makeTeslaLightningBolt(
        from startLocal: SIMD3<Float>,
        to endLocal: SIMD3<Float>,
        parentAnchor: AnchorEntity
    ) -> [ModelEntity] {
        let libs = TacticalMaterialLibrary.shared
        let coreMat = libs.emissiveMaterial(color: UIColor(red: 0.88, green: 0.96, blue: 1.0, alpha: 1), intensity: 4.5)
        let haloMat = libs.emissiveMaterial(color: UIColor(red: 0.48, green: 0.54, blue: 1.0, alpha: 1), intensity: 3.4)
        var created: [ModelEntity] = []

        func appendChain(a: SIMD3<Float>, b: SIMD3<Float>, segs: Int, jitter: Float, thick: Float, mat: Material) -> [SIMD3<Float>] {
            var pts: [SIMD3<Float>] = []
            for i in 0...segs {
                let t = Float(i) / Float(segs)
                var p = a + (b - a) * t
                if i > 0 && i < segs {
                    let env = sin(t * .pi)
                    p.x += Float.random(in: -jitter...jitter) * env
                    p.y += Float.random(in: -jitter * 0.7...jitter * 0.7) * env
                    p.z += Float.random(in: -jitter...jitter) * env
                }
                pts.append(p)
            }
            for i in 0..<segs {
                let p0 = pts[i], p1 = pts[i + 1]
                let dist = simd_distance(p0, p1)
                guard dist > 0.001 else { continue }
                let seg = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(thick, thick, dist)),
                    materials: [mat]
                )
                let mid = (p0 + p1) * 0.5
                seg.position = mid
                seg.look(at: p1, from: mid, upVector: SIMD3<Float>(0, 1, 0), relativeTo: parentAnchor)
                parentAnchor.addChild(seg)
                created.append(seg)
            }
            return pts
        }

        let mainPts = appendChain(a: startLocal, b: endLocal, segs: 9, jitter: 0.038, thick: 0.0046, mat: coreMat)
        _ = appendChain(a: startLocal, b: endLocal, segs: 8, jitter: 0.052, thick: 0.0032, mat: haloMat)
        // 4 条高能多分支高压电弧叉（强化特斯拉链式闪电视觉冲击力）
        for idx in [2, 4, 6, 7] where idx < mainPts.count {
            let origin = mainPts[idx]
            let forkEnd = origin + SIMD3<Float>(
                Float.random(in: -0.088...0.088),
                Float.random(in: -0.085 ... -0.020),
                Float.random(in: -0.088...0.088)
            )
            _ = appendChain(a: origin, b: forkEnd, segs: 3, jitter: 0.026, thick: 0.0024, mat: haloMat)
        }
        return created
    }

    // MARK: - 6. 一键预设现代军事堡垒布局

    static func presetFortressLayout() -> [SavedBuildingSpec] {
        [
            SavedBuildingSpec(kind: .core,   localPosition: SIMD3<Float>( 0.00, 0, -0.08)),
            SavedBuildingSpec(kind: .tower,  localPosition: SIMD3<Float>(-0.28, 0, -0.24)),
            SavedBuildingSpec(kind: .tower,  localPosition: SIMD3<Float>( 0.28, 0, -0.24)),
            SavedBuildingSpec(kind: .turret, localPosition: SIMD3<Float>(-0.38, 0,  0.09)),
            SavedBuildingSpec(kind: .turret, localPosition: SIMD3<Float>( 0.38, 0,  0.09)),
            SavedBuildingSpec(kind: .wall,   localPosition: SIMD3<Float>( 0.00, 0,  0.30)),
            SavedBuildingSpec(kind: .wall,   localPosition: SIMD3<Float>(-0.32, 0,  0.28)),
            SavedBuildingSpec(kind: .wall,   localPosition: SIMD3<Float>( 0.32, 0,  0.28))
        ]
    }
}
