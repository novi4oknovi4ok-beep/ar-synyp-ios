import RealityKit
import UIKit
import simd

/// Түртуге/шымшуға жауап беретін ентити
struct InteractComponent: Component {
    var title: String = ""
    var info: String = ""
    var grabbable: Bool = false
    var isButton: Bool = false
    var key: String = ""
    var action: (() -> Void)? = nil
}

/// Камераға қарай бұрылатын ентити (тек Y осі бойынша)
struct FaceCameraComponent: Component {}

@MainActor
enum Interact {
    static func set(_ e: Entity, title: String = "", info: String = "", grab: Bool = false, key: String = "", button: Bool = false, action: (() -> Void)? = nil, collision: Bool = true) {
        e.components.set(InteractComponent(title: title, info: info, grabbable: grab, isButton: button, key: key, action: action))
        if collision {
            if let m = e as? ModelEntity { m.generateCollisionShapes(recursive: false) }
            else { e.generateCollisionShapes(recursive: true) }
            fixRings(e)
        }
    }

    /// Тор (сақина) пішінді ентитилердің коллизиясы ортасын жаппауы үшін — шеңбер бойындағы шарлармен
    static func ring(_ e: ModelEntity, R: Float, r: Float) -> ModelEntity {
        e.name = "ring|\(R)|\(r)"
        return e
    }

    static func fixRings(_ e: Entity) {
        if let m = e as? ModelEntity, m.name.hasPrefix("ring|") {
            let parts = m.name.split(separator: "|")
            if parts.count == 3, let R = Float(parts[1]), let r = Float(parts[2]) {
                let n = 16
                var shapes: [ShapeResource] = []
                for i in 0..<n {
                    let a = Float(i) / Float(n) * 2 * Float.pi
                    shapes.append(ShapeResource.generateSphere(radius: max(r * 1.6, 0.012)).offsetBy(translation: SIMD3<Float>(sin(a) * R, 0, cos(a) * R)))
                }
                m.collision = CollisionComponent(shapes: shapes)
            }
        }
        for c in e.children { fixRings(c) }
    }

    static func setInfo(_ e: Entity, _ pair: (String, String), grab: Bool = false, key: String = "") {
        set(e, title: pair.0, info: pair.1, grab: grab, key: key)
    }
}

// MARK: - Текстура салу (UIKit арқылы суретке салып, RealityKit текстурасына айналдыру)

@MainActor
enum Tex {
    static func image(_ w: Int, _ h: Int, _ draw: (CGContext, CGSize) -> Void) -> CGImage? {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let size = CGSize(width: w, height: h)
        let img = UIGraphicsImageRenderer(size: size, format: f).image { ctx in draw(ctx.cgContext, size) }
        return img.cgImage
    }

    static func make(_ w: Int, _ h: Int, _ draw: (CGContext, CGSize) -> Void) -> TextureResource? {
        guard let cg = image(w, h, draw) else { return nil }
        return try? TextureResource.generate(from: cg, options: TextureResource.CreateOptions(semantic: .color))
    }

    static func text(_ s: String, in rect: CGRect, size: CGFloat, weight: UIFont.Weight = .bold, color: UIColor = .white, align: NSTextAlignment = .center) {
        let p = NSMutableParagraphStyle()
        p.alignment = align
        p.lineBreakMode = .byWordWrapping
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: p,
        ]
        (s as NSString).draw(in: rect, withAttributes: attrs)
    }

    static func textWidth(_ s: String, size: CGFloat, weight: UIFont.Weight = .bold) -> CGFloat {
        (s as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: weight)]).width
    }

    static func gradient(_ ctx: CGContext, _ rect: CGRect, _ top: UIColor, _ bottom: UIColor) {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let g = CGGradient(colorsSpace: cs, colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1]) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
        ctx.restoreGState()
    }

    /// Тік градиент (математика графигі үшін)
    static func rainbow() -> TextureResource? {
        make(8, 256) { ctx, s in
            let cs = CGColorSpaceCreateDeviceRGB()
            let cols = [UIColor(hex: 0xff3b6b), UIColor(hex: 0xffb340), UIColor(hex: 0xfff36b), UIColor(hex: 0x4dff9a), UIColor(hex: 0x33c8ff), UIColor(hex: 0x6b5bff)].map { $0.cgColor }
            let locs: [CGFloat] = [0, 0.2, 0.4, 0.6, 0.8, 1]
            if let g = CGGradient(colorsSpace: cs, colors: cols as CFArray, locations: locs) {
                ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
            }
        }
    }
}

// MARK: - Голограммалық элементтер

@MainActor
enum Holo {
    /// Жазу тақтайшасы (капсула пішінді)
    static func label(_ text: String, height: Float = 0.045, color: UIColor = .white, bg: UIColor = UIColor(hex: 0x0b1530), accent: UIColor = UIColor(hex: 0x33e1ff), faceCamera: Bool = true) -> ModelEntity {
        let fs: CGFloat = 54
        let ph = 84
        let tw = Int(Tex.textWidth(text, size: fs)) + 60
        let pw = max(ph, tw)
        let tex = Tex.make(pw, ph) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            Tex.gradient(ctx, r, bg.mixed(with: accent, 0.25), bg)
            ctx.setStrokeColor(accent.cgColor)
            ctx.setLineWidth(6)
            ctx.stroke(r.insetBy(dx: 3, dy: 3))
            Tex.text(text, in: CGRect(x: 0, y: (s.height - fs * 1.2) / 2, width: s.width, height: fs * 1.3), size: fs, color: color)
        }
        let w = height * Float(pw) / Float(ph)
        let mesh = MeshResource.generatePlane(width: w, height: height, cornerRadius: height * 0.3)
        let mat: RealityKit.Material = tex.map { Mat.texture($0, opacity: 0.94) } ?? Mat.glow(bg)
        let e = ModelEntity(mesh: mesh, materials: [mat])
        if faceCamera { e.components.set(FaceCameraComponent()) }
        return e
    }

    /// Көп жолды мәтін тақтасы
    static func panel(title: String, body: String, width: Float = 0.5, accent: UIColor) -> ModelEntity {
        let pw = 900, ph = 560
        let tex = Tex.make(pw, ph) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            Tex.gradient(ctx, r, UIColor(hex: 0x0d1a3a), UIColor(hex: 0x060b1c))
            ctx.setStrokeColor(accent.cgColor); ctx.setLineWidth(8); ctx.stroke(r.insetBy(dx: 4, dy: 4))
            Tex.text(title, in: CGRect(x: 30, y: 26, width: s.width - 60, height: 80), size: 52, color: accent)
            Tex.text(body, in: CGRect(x: 40, y: 120, width: s.width - 80, height: s.height - 140), size: 38, weight: .medium, color: .white, align: .left)
        }
        let h = width * Float(ph) / Float(pw)
        let mesh = MeshResource.generatePlane(width: width, height: h, cornerRadius: 0.02)
        return ModelEntity(mesh: mesh, materials: [tex.map { Mat.texture($0, opacity: 0.93) } ?? Mat.glow(.black)])
    }

    /// Мәзір картасы
    static func card(icon: String, title: String, subtitle: String, color: UIColor, width: Float = 0.3, height: Float = 0.38) -> ModelEntity {
        let pw = 600, ph = Int(600 * height / width)
        let tex = Tex.make(pw, ph) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            Tex.gradient(ctx, r, color.mixed(with: .black, 0.35), UIColor(hex: 0x050816))
            // жарқыраған шеңбер
            ctx.setFillColor(color.withAlphaComponent(0.35).cgColor)
            ctx.fillEllipse(in: CGRect(x: s.width / 2 - 170, y: 70, width: 340, height: 340))
            ctx.setStrokeColor(color.cgColor); ctx.setLineWidth(6)
            ctx.strokeEllipse(in: CGRect(x: s.width / 2 - 170, y: 70, width: 340, height: 340))
            Tex.text(icon, in: CGRect(x: 0, y: 130, width: s.width, height: 230), size: 180)
            Tex.text(title, in: CGRect(x: 10, y: 450, width: s.width - 20, height: 100), size: 74, weight: .heavy)
            Tex.text(subtitle, in: CGRect(x: 20, y: 560, width: s.width - 40, height: 120), size: 40, weight: .medium, color: color.mixed(with: .white, 0.5))
            ctx.setStrokeColor(color.cgColor); ctx.setLineWidth(12)
            ctx.stroke(r.insetBy(dx: 6, dy: 6))
            ctx.setFillColor(color.cgColor)
            ctx.fill(CGRect(x: 0, y: s.height - 18, width: s.width, height: 18))
        }
        let mesh = MeshResource.generatePlane(width: width, height: height, cornerRadius: 0.03)
        return ModelEntity(mesh: mesh, materials: [tex.map { Mat.texture($0, opacity: 0.92) } ?? Mat.glow(color)])
    }

    /// Голограммалық түйме
    static func button(icon: String, title: String, color: UIColor, width: Float = 0.17, height: Float = 0.075, action: @escaping () -> Void) -> ModelEntity {
        let pw = 520, ph = Int(520 * height / width)
        let tex = Tex.make(pw, ph) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            Tex.gradient(ctx, r, color.mixed(with: .black, 0.2), color.mixed(with: .black, 0.7))
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.85).cgColor); ctx.setLineWidth(8)
            ctx.stroke(r.insetBy(dx: 4, dy: 4))
            let fs = s.height * 0.42
            Tex.text(icon, in: CGRect(x: 16, y: (s.height - fs * 1.25) / 2, width: s.height, height: fs * 1.3), size: fs)
            Tex.text(title, in: CGRect(x: s.height + 4, y: (s.height - fs * 0.95) / 2, width: s.width - s.height - 16, height: fs * 1.2), size: fs * 0.74, weight: .bold, align: .left)
        }
        let mesh = MeshResource.generatePlane(width: width, height: height, cornerRadius: height * 0.25)
        let e = ModelEntity(mesh: mesh, materials: [tex.map { Mat.texture($0, opacity: 0.95) } ?? Mat.glow(color)])
        e.components.set(InteractComponent(title: "", info: "", grabbable: false, isButton: true, key: title, action: action))
        e.collision = CollisionComponent(shapes: [.generateBox(width: width, height: height, depth: 0.02)])
        return e
    }
}
