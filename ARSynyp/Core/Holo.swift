import RealityKit
import UIKit
import Metal
import simd

// MARK: - Интерактивтілік (сайттағы userData сияқты)

/// Объектінің мінез-құлқы: ақпарат, ұстау, түйме, оқиғалар
final class Behavior {
    var info: (String, String)? = nil
    var grab = false
    weak var grabTarget: Entity? = nil
    var isButton = false
    var onPress: (() -> Void)? = nil
    var onTap: (() -> Void)? = nil
    var onGrab: (() -> Void)? = nil
    var onDrag: (() -> Void)? = nil
    var onRelease: (() -> Void)? = nil
    var noMove = false
    var noRoll = false
    var yawOnly = false
    var constrain: ((inout SIMD3<Float>) -> Void)? = nil
    var holo: HoloPanelState? = nil     // голограмма түйме болса — hover/active
    var active = false
    var key = ""
    var home = SIMD3<Float>(0, 0, 0)
    var homeQ = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
    var exp = SIMD3<Float>(0, 0, 0)
    var dirScale: Float = 1
    var placed = false
    var noPick = false
    var rollGain: Float = 1     // қолды бұрғандағы айналу күшейткіші
    var shell = false          // қабық (мембрана т.б.): ішіндегі объектілер басымырақ
}

struct InteractComponent: Component { var b: Behavior }

/// Камераға қарайтын ентити: yawOnly=true — тек Y осі бойынша
struct FaceCameraComponent: Component { var yawOnly = true; var tilt: Float = 0 }

extension Entity {
    var beh: Behavior? { components[InteractComponent.self]?.b }

    /// Мінез-құлық қосады (жоқ болса жасайды) және коллизия жасайды
    @MainActor @discardableResult
    func interactive(info: (String, String)? = nil, grab: Bool = false, collide: Bool = true) -> Behavior {
        let b = beh ?? Behavior()
        if let info { b.info = info }
        if grab { b.grab = true }
        components.set(InteractComponent(b: b))
        if collide {
            if let m = self as? ModelEntity, m.collision == nil { m.generateCollisionShapes(recursive: false) }
            if children.count > 0 { generateCollisionShapes(recursive: true) }
            Interact.fixRings(self)
        }
        return b
    }

    var interactiveAncestor: Entity? {
        var e: Entity? = self
        while let cur = e {
            if let b = cur.components[InteractComponent.self]?.b, !b.noPick { return cur }
            e = cur.parent
        }
        return nil
    }

    @MainActor func visibleDeep() -> Bool {
        var e: Entity? = self
        while let c = e { if !c.isEnabled { return false }; e = c.parent }
        return true
    }
}

@MainActor
enum Interact {
    /// Торус/доға үшін дәл коллизия (шеңбер бойындағы кішкентай шарлар)
    @discardableResult
    static func ring(_ e: ModelEntity, R: Float, r: Float, arc: Float = 2 * .pi) -> ModelEntity {
        e.name = "ring|\(R)|\(r)|\(arc)"
        return e
    }

    static func fixRings(_ e: Entity) {
        if let m = e as? ModelEntity, m.name.hasPrefix("ring|") {
            let parts = m.name.split(separator: "|")
            if parts.count >= 3, let R = Float(parts[1]), let r = Float(parts[2]) {
                let arc = parts.count > 3 ? (Float(parts[3]) ?? 2 * .pi) : 2 * .pi
                var shapes: [ShapeResource] = []
                let n = max(6, Int(16 * arc / (2 * .pi)) + 1)
                for i in 0..<n {
                    let a = Float(i) / Float(max(1, n - 1)) * arc
                    shapes.append(ShapeResource.generateSphere(radius: max(r * 1.8, 0.008)).offsetBy(translation: SIMD3<Float>(cos(a) * R, sin(a) * R, 0)))
                }
                m.collision = CollisionComponent(shapes: shapes)
            }
        }
        for c in e.children { fixRings(c) }
    }
}

// MARK: - Голограмма материалдары (Metal шейдерлері)

final class HoloPanelState {
    var color: SIMD3<Float>
    var hover: Float = 0
    weak var model: ModelEntity?
    var material: CustomMaterial?
    init(color: SIMD3<Float>) { self.color = color }

    @MainActor func setHover(_ h: Float) {
        guard abs(h - hover) > 0.01, var m = material, let e = model else { return }
        hover = h
        m.custom.value = SIMD4<Float>(color.x, color.y, color.z, h)
        material = m
        e.model?.materials = [m]
    }
}

@MainActor
enum HoloMat {
    static let library: MTLLibrary? = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary()

    static func rgb(_ c: UIColor) -> SIMD3<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD3<Float>(Float(r), Float(g), Float(b))
    }

    static func custom(_ name: String, value: SIMD4<Float>, texture: TextureResource? = nil, twoSided: Bool = true) -> CustomMaterial? {
        guard let lib = library else { return nil }
        let shader = CustomMaterial.SurfaceShader(named: name, in: lib)
        guard var m = try? CustomMaterial(surfaceShader: shader, lightingModel: .unlit) else { return nil }
        m.custom.value = value
        if let texture { m.custom.texture = CustomMaterial.Texture(texture) }
        m.blending = .transparent(opacity: .init(floatLiteral: 1.0))
        if twoSided { m.faceCulling = .none }
        return m
    }

    static func panel(_ tex: TextureResource, color: UIColor) -> RealityKit.Material {
        let c = rgb(color)
        if let m = custom("holoPanel", value: SIMD4<Float>(c.x, c.y, c.z, 0), texture: tex) { return m }
        return Mat.texture(tex, opacity: 0.9)
    }

    static func textured(_ tex: TextureResource, opacity: Float = 1, tint: UIColor = .white) -> RealityKit.Material {
        let c = rgb(tint)
        if let m = custom("texAlpha", value: SIMD4<Float>(c.x, c.y, c.z, opacity), texture: tex) { return m }
        return Mat.texture(tex, opacity: opacity)
    }

    static func beam(_ color: UIColor) -> RealityKit.Material {
        let c = rgb(color)
        if let m = custom("holoBeam", value: SIMD4<Float>(c.x, c.y, c.z, 1)) { return m }
        return Mat.glow(color, opacity: 0.12)
    }

    static func grid(_ color: UIColor) -> RealityKit.Material {
        let c = rgb(color)
        if let m = custom("holoGrid", value: SIMD4<Float>(c.x, c.y, c.z, 1)) { return m }
        return Mat.glow(color, opacity: 0.05)
    }

    static func glow(_ color: UIColor, opacity: Float = 1) -> RealityKit.Material {
        let c = rgb(color)
        if let m = custom("glowSprite", value: SIMD4<Float>(c.x, c.y, c.z, opacity)) { return m }
        return Mat.glow(color, opacity: opacity * 0.6)
    }

    static func clip(_ color: UIColor, level: Float) -> CustomMaterial? {
        let c = rgb(color)
        return custom("clipSurface", value: SIMD4<Float>(c.x, c.y, c.z, level))
    }

    static func clipLine(_ color: UIColor, level: Float) -> CustomMaterial? {
        let c = rgb(color)
        return custom("clipLine", value: SIMD4<Float>(c.x, c.y, c.z, level))
    }

    static func heightColor(opacity: Float = 0.92) -> RealityKit.Material {
        if let m = custom("heightColor", value: SIMD4<Float>(1, 1, 1, opacity)) { return m }
        var m = Mat.pbr(UIColor(hex: 0x5f9dff), rough: 0.5, opacity: opacity)
        m.faceCulling = .none
        return m
    }

    /// Сайттағы holoMat: мөлдір, жарқыраған түс
    static func holo(_ color: UIColor, _ opacity: Float = 0.35) -> RealityKit.Material {
        Mat.glow(color, opacity: opacity)
    }
}

// MARK: - Текстура салу

@MainActor
enum Tex {
    static let FONT = "SF Pro"

    static func image(_ w: Int, _ h: Int, opaque: Bool = false, _ draw: (CGContext, CGSize) -> Void) -> CGImage? {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = opaque
        let size = CGSize(width: w, height: h)
        let img = UIGraphicsImageRenderer(size: size, format: f).image { ctx in draw(ctx.cgContext, size) }
        return img.cgImage
    }

    static func make(_ w: Int, _ h: Int, opaque: Bool = false, _ draw: (CGContext, CGSize) -> Void) -> TextureResource? {
        guard let cg = image(w, h, opaque: opaque, draw) else { return nil }
        return try? TextureResource.generate(from: cg, options: TextureResource.CreateOptions(semantic: .color))
    }

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular, mono: Bool = false) -> UIFont {
        mono ? UIFont.monospacedSystemFont(ofSize: size, weight: weight) : UIFont.systemFont(ofSize: size, weight: weight)
    }

    @discardableResult
    static func text(_ s: String, at p: CGPoint, font: UIFont, color: UIColor = .white, align: NSTextAlignment = .center, glow: UIColor? = nil, ctx: CGContext? = nil) -> CGSize {
        let ps = NSMutableParagraphStyle(); ps.alignment = align
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: ps]
        let ns = s as NSString
        let sz = ns.size(withAttributes: attrs)
        var origin = CGPoint(x: p.x, y: p.y - sz.height / 2)
        if align == .center { origin.x -= sz.width / 2 } else if align == .right { origin.x -= sz.width }
        if let glow, let ctx {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 16, color: glow.cgColor)
            ns.draw(at: origin, withAttributes: attrs)
            ctx.restoreGState()
        } else {
            ns.draw(at: origin, withAttributes: attrs)
        }
        return sz
    }

    static func width(_ s: String, _ font: UIFont) -> CGFloat {
        (s as NSString).size(withAttributes: [.font: font]).width
    }

    static func wrap(_ text: String, font: UIFont, maxW: CGFloat) -> [String] {
        var out: [String] = []
        for para in text.components(separatedBy: "\n") {
            var line = ""
            for w in para.split(separator: " ", omittingEmptySubsequences: false).map(String.init) {
                let test = line.isEmpty ? w : line + " " + w
                if width(test, font) > maxW && !line.isEmpty { out.append(line); line = w } else { line = test }
            }
            out.append(line)
        }
        return out
    }

    static func roundRect(_ ctx: CGContext, _ r: CGRect, _ radius: CGFloat) {
        ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: radius).cgPath)
    }

    static func gradient(_ ctx: CGContext, _ rect: CGRect, _ top: UIColor, _ bottom: UIColor) {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let g = CGGradient(colorsSpace: cs, colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1]) else { return }
        ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
    }

    /// Биіктік градиенті (көк → жасыл → қызыл)
    static func heightRamp() -> TextureResource? {
        make(4, 256, opaque: true) { ctx, s in
            for y in 0..<256 {
                let z = 1 - CGFloat(y) / 255          // жоғарғы жиек — ең биік
                let hue = 0.66 - z * 0.66
                ctx.setFillColor(UIColor(hue: hue, saturation: 0.9, brightness: 1, alpha: 1).cgColor)
                ctx.fill(CGRect(x: 0, y: CGFloat(y), width: s.width, height: 1))
            }
        }
    }
}

// MARK: - Голограмма элементтері (сайттағы makeHoloButton, makeInfoPanel, makeLabel)

@MainActor
enum Holo {
    /// Голограммалы түйме: ішінде белгі (emoji) және мәтін
    static func button(icon: String = "", label: String = "", sub: String = "", w: Float = 0.3, h: Float = 0.16, color: UIColor = UIColor(hex: 0x33e1ff), onPress: (() -> Void)? = nil) -> ModelEntity {
        let W = 512, H = max(32, Int(512 * h / w))
        let Hf = CGFloat(H), Wf = CGFloat(W)
        let tex = Tex.make(W, H) { ctx, _ in
            if !icon.isEmpty {
                Tex.text(icon, at: CGPoint(x: Wf / 2, y: Hf * (label.isEmpty ? 0.5 : 0.36)), font: Tex.font(Hf * 0.42), glow: color, ctx: ctx)
            }
            if !label.isEmpty {
                var fs = Hf * (icon.isEmpty ? 0.32 : 0.2)
                while Tex.width(label, Tex.font(fs, .bold)) > Wf * 0.9 && fs > 10 { fs -= 2 }
                Tex.text(label, at: CGPoint(x: Wf / 2, y: icon.isEmpty ? Hf * (sub.isEmpty ? 0.5 : 0.4) : Hf * 0.74), font: Tex.font(fs, .bold), glow: color, ctx: ctx)
            }
            if !sub.isEmpty {
                var fs = Hf * 0.13
                while Tex.width(sub, Tex.font(fs)) > Wf * 0.92 && fs > 8 { fs -= 1 }
                Tex.text(sub, at: CGPoint(x: Wf / 2, y: Hf * 0.88), font: Tex.font(fs), color: UIColor(white: 1, alpha: 0.8))
            }
        }
        let mesh = MeshResource.generatePlane(width: w, height: h)
        let state = HoloPanelState(color: HoloMat.rgb(color))
        let mat = tex.map { HoloMat.panel($0, color: color) } ?? (Mat.glow(color, opacity: 0.4) as RealityKit.Material)
        let e = ModelEntity(mesh: mesh, materials: [mat])
        state.model = e
        state.material = mat as? CustomMaterial
        let b = Behavior()
        b.isButton = onPress != nil
        b.onPress = onPress
        b.holo = state
        e.components.set(InteractComponent(b: b))
        e.collision = CollisionComponent(shapes: [.generateBox(width: w, height: h, depth: 0.01)])
        return e
    }

    /// Ақпарат панелі (кеңістікте қалқып тұратын карта)
    static func infoPanel(_ title: String, _ body: String, w: Float = 0.42, color: UIColor) -> ModelEntity {
        let W: CGFloat = 768
        let bodyFont = Tex.font(30), titleFont = Tex.font(44, .bold)
        let lines = Tex.wrap(body, font: bodyFont, maxW: W - 60)
        let titleLines = Tex.wrap(title, font: titleFont, maxW: W - 60)
        let H = min(1100, 60 + CGFloat(titleLines.count) * 52 + CGFloat(lines.count) * 40 + 40)
        let tex = Tex.make(Int(W), Int(H)) { ctx, _ in
            let r = CGRect(x: 4, y: 4, width: W - 8, height: H - 8)
            ctx.saveGState()
            Tex.roundRect(ctx, r, 26); ctx.clip()
            Tex.gradient(ctx, r, UIColor(red: 10 / 255, green: 30 / 255, blue: 50 / 255, alpha: 0.9), UIColor(red: 5 / 255, green: 15 / 255, blue: 30 / 255, alpha: 0.9))
            ctx.restoreGState()
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 16, color: color.cgColor)
            ctx.setStrokeColor(color.cgColor); ctx.setLineWidth(4)
            Tex.roundRect(ctx, r, 26); ctx.strokePath()
            ctx.restoreGState()
            var y: CGFloat = 54
            for l in titleLines { Tex.text(l, at: CGPoint(x: 30, y: y), font: titleFont, align: .left, glow: color, ctx: ctx); y += 52 }
            y += 12
            for l in lines { Tex.text(l, at: CGPoint(x: 30, y: y), font: bodyFont, color: UIColor(red: 220 / 255, green: 245 / 255, blue: 1, alpha: 0.95), align: .left); y += 40 }
        }
        let h = w * Float(H / W)
        let e = ModelEntity(mesh: .generatePlane(width: w, height: h), materials: [tex.map { HoloMat.textured($0) } ?? (Mat.glow(.black, opacity: 0.8) as RealityKit.Material)])
        return e
    }

    /// Кішкене жазу — әрқашан камераға қарайды
    static func label(_ text: String, size: Float = 0.05, color: UIColor = .white, bg: UIColor? = UIColor(red: 0, green: 20 / 255, blue: 40 / 255, alpha: 0.6), mono: Bool = false) -> ModelEntity {
        let font = Tex.font(48, .semibold, mono: mono)
        let tw = Int(ceil(Tex.width(text, font))) + 40
        let tex = Tex.make(tw, 72) { ctx, s in
            if let bg {
                ctx.setFillColor(bg.cgColor)
                Tex.roundRect(ctx, CGRect(origin: .zero, size: s), 18); ctx.fillPath()
            }
            Tex.text(text, at: CGPoint(x: s.width / 2, y: s.height / 2 + 2), font: font, color: color)
        }
        let w = size * Float(tw) / 72
        let e = ModelEntity(mesh: .generatePlane(width: w, height: size), materials: [tex.map { HoloMat.textured($0) } ?? (Mat.glow(color) as RealityKit.Material)])
        e.components.set(FaceCameraComponent(yawOnly: false))
        return e
    }

    /// Динамикалық экран (текстурасы жаңартылатын жазық)
    static func screen(w: Float, h: Float) -> ModelEntity {
        ModelEntity(mesh: .generatePlane(width: w, height: h), materials: [Mat.glow(.black, opacity: 0.6)])
    }

    static func setScreen(_ e: ModelEntity, px: (Int, Int), _ draw: (CGContext, CGSize) -> Void) {
        if let t = Tex.make(px.0, px.1, draw) { e.model?.materials = [HoloMat.textured(t)] }
    }

    /// Жұмсақ жарқыл (sprite)
    static func glow(_ color: UIColor, size: Float, opacity: Float = 1) -> ModelEntity {
        let e = ModelEntity(mesh: .generatePlane(width: size, height: size), materials: [HoloMat.glow(color, opacity: opacity)])
        e.components.set(FaceCameraComponent(yawOnly: false))
        return e
    }
}
