import RealityKit
import UIKit
import simd

/// Кеңістікте қалқып тұратын голограммалық мәзір: 5 пән картасы
@MainActor
final class HoloMenu {
    let root = Entity()
    private let pivot = Entity()
    private var cards: [ModelEntity] = []
    private var baseY: [Float] = []
    private let ring = Entity()
    private var particles: [ModelEntity] = []
    private let height: Float

    init(height: Float, onSelect: @escaping (SubjectKind) -> Void) {
        self.height = height
        let cyan = UIColor(hex: 0x33e1ff)

        // Жердегі проектор: жарқыраған сақиналар мен жарық бағанасы
        let base = Make.model(MeshGen.cylinder(r: 0.32, h: 0.025, segments: 48), Mat.pbr(UIColor(hex: 0x0c1428), rough: 0.25, metal: 0.6))
        base.position.y = 0.0125
        root.addChild(base)
        let r1 = Make.model(MeshGen.torus(R: 0.32, r: 0.008), Mat.glow(cyan))
        r1.position.y = 0.026
        ring.addChild(r1)
        let r2 = Make.model(MeshGen.ring(inner: 0.18, outer: 0.2), Mat.glow(cyan, opacity: 0.8))
        r2.position.y = 0.027
        ring.addChild(r2)
        for i in 0..<6 {
            let seg = Make.box(0.05, 0.004, 0.012, Mat.glow(.white))
            let a = Float(i) / 6 * 2 * Float.pi
            seg.position = V(sin(a) * 0.26, 0.028, cos(a) * 0.26)
            seg.orientation = simd_quatf(angle: a, axis: V(0, 1, 0))
            ring.addChild(seg)
        }
        root.addChild(ring)
        let beam = Make.model(MeshGen.frustum(r1: 0.25, r2: 0.6, h: max(0.1, height - 0.3), segments: 40), Mat.glow(cyan, opacity: 0.07))
        beam.position.y = 0.03 + max(0.1, height - 0.3) / 2
        root.addChild(beam)

        for i in 0..<26 {
            let p = Make.sphere(0.006, Mat.glow(i % 3 == 0 ? .white : cyan))
            let a = Float.random(in: 0..<(2 * Float.pi)), r = Float.random(in: 0.05...0.5)
            p.position = V(sin(a) * r, Float.random(in: 0.05...height), cos(a) * r)
            particles.append(p)
            root.addChild(p)
        }

        // Карталар
        pivot.position.y = height
        pivot.components.set(FaceCameraComponent())
        root.addChild(pivot)
        let title = Holo.label("AR Сынып — пәнді таңдаңыз", height: 0.07, accent: cyan, faceCamera: false)
        title.position = V(0, 0.3, 0)
        pivot.addChild(title)

        let kinds = SubjectKind.allCases
        for (i, k) in kinds.enumerated() {
            let off = Float(i) - Float(kinds.count - 1) / 2
            let card = Holo.card(icon: k.icon, title: k.title, subtitle: k.tagline, color: k.color)
            card.position = V(off * 0.34, 0, -off * off * 0.045)
            card.orientation = simd_quatf(angle: -off * 0.2, axis: V(0, 1, 0))
            card.components.set(InteractComponent(title: "", info: "", grabbable: false, isButton: true, key: k.title, action: { onSelect(k) }))
            card.collision = CollisionComponent(shapes: [.generateBox(width: 0.3, height: 0.38, depth: 0.02)])
            // картаның артындағы жарқыл
            let glow = Make.model(MeshResource.generatePlane(width: 0.33, height: 0.41, cornerRadius: 0.04), Mat.glow(k.color, opacity: 0.25))
            glow.position.z = -0.006
            card.addChild(glow)
            pivot.addChild(card)
            cards.append(card)
            baseY.append(0)
        }
        let hint = Holo.label("Картаны түртіңіз немесе қолмен шымшыңыз 🤏", height: 0.035, accent: cyan, faceCamera: false)
        hint.position = V(0, -0.26, 0)
        pivot.addChild(hint)
    }

    func update(dt: Float, time: Float) {
        guard root.isEnabled else { return }
        for (i, c) in cards.enumerated() {
            c.position.y = baseY[i] + 0.012 * sin(time * 1.6 + Float(i) * 0.9)
        }
        ring.orientation = simd_quatf(angle: time * 0.4, axis: V(0, 1, 0))
        for p in particles {
            p.position.y += dt * 0.08
            if p.position.y > height + 0.3 { p.position.y = 0.05 }
        }
    }

    func show() {
        root.isEnabled = true
        pivot.scale = SIMD3<Float>(repeating: 0.01)
        var t = pivot.transform
        t.scale = SIMD3<Float>(repeating: 1)
        pivot.move(to: t, relativeTo: root, duration: 0.5, timingFunction: .easeOut)
    }

    func hide() {
        var t = pivot.transform
        t.scale = SIMD3<Float>(repeating: 0.01)
        pivot.move(to: t, relativeTo: root, duration: 0.35, timingFunction: .easeIn)
        let r = root
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.37) { r.isEnabled = false }
    }
}

/// Пәннің безендірілген кеңістігі: платформа, жарқыраған сақиналар, бөлшектер, атауы, түймелер
@MainActor
final class SubjectSpace {
    let root = Entity()
    let content = Entity()
    private let rings = Entity()
    private let bar = Entity()
    private var motes: [ModelEntity] = []
    private let kind: SubjectKind

    init(kind: SubjectKind) {
        self.kind = kind
        let c = kind.color
        let plat = Make.model(MeshGen.cylinder(r: 0.7, h: 0.03, segments: 64), Mat.pbr(UIColor(hex: 0x0a1024), rough: 0.2, metal: 0.7))
        plat.position.y = 0.015
        root.addChild(plat)
        let top = Make.model(MeshGen.ring(inner: 0.0, outer: 0.66, segments: 64), Mat.pbr(c.mixed(with: .black, 0.85), rough: 0.15, metal: 0.3, emit: c, emitI: 0.15))
        top.position.y = 0.031
        root.addChild(top)
        let edge = Make.model(MeshGen.torus(R: 0.7, r: 0.007, segments: 72), Mat.glow(c))
        edge.position.y = 0.03
        root.addChild(edge)
        for (i, r) in [0.25, 0.45, 0.6].enumerated() {
            let rr = Float(r)
            let ring = Make.model(MeshGen.ring(inner: rr, outer: rr + 0.006, segments: 64), Mat.glow(c, opacity: 0.6))
            ring.position.y = 0.033 + Float(i) * 0.0005
            rings.addChild(ring)
            for k in 0..<3 {
                let tick = Make.box(0.04, 0.003, 0.01, Mat.glow(.white))
                let a = Float(k) / 3 * 2 * Float.pi + Float(i)
                tick.position = V(sin(a) * (rr + 0.003), 0.034, cos(a) * (rr + 0.003))
                tick.orientation = simd_quatf(angle: a, axis: V(0, 1, 0))
                rings.addChild(tick)
            }
        }
        root.addChild(rings)

        for i in 0..<30 {
            let m = Make.sphere(Float.random(in: 0.003...0.007), Mat.glow(i % 4 == 0 ? .white : c, opacity: 0.85))
            let a = Float.random(in: 0..<(2 * Float.pi)), r = Float.random(in: 0.3...0.72)
            m.position = V(sin(a) * r, Float.random(in: 0.05...1.3), cos(a) * r)
            motes.append(m)
            root.addChild(m)
        }

        let title = Holo.label("\(kind.icon)  \(kind.title)", height: 0.08, accent: c)
        title.position = V(0, 1.35, -0.2)
        root.addChild(title)

        root.addChild(content)
        bar.components.set(FaceCameraComponent())
        root.addChild(bar)
    }

    func setButtons(_ specs: [ButtonSpec]) {
        bar.children.removeAll()
        let w: Float = 0.18, gap: Float = 0.015
        let perRow = 4
        for (i, s) in specs.enumerated() {
            let row = i / perRow
            let col = i % perRow
            let count = min(perRow, specs.count - row * perRow)
            let x = (Float(col) - Float(count - 1) / 2) * (w + gap)
            let b = Holo.button(icon: s.icon, title: s.title, color: kind.color.mixed(with: UIColor(hex: 0x1a2a5a), 0.45), width: w, action: s.action)
            b.position = V(x, 0.16 + Float(row) * 0.09, 0.82 + Float(row) * 0.03)
            b.orientation = simd_quatf(angle: -0.55, axis: V(1, 0, 0))
            bar.addChild(b)
        }
    }

    func update(dt: Float, time: Float) {
        rings.orientation = simd_quatf(angle: time * 0.25, axis: V(0, 1, 0))
        for m in motes {
            m.position.y += dt * 0.05
            if m.position.y > 1.4 { m.position.y = 0.04 }
        }
    }

    func show() {
        root.scale = SIMD3<Float>(repeating: 0.01)
        var t = root.transform
        t.scale = SIMD3<Float>(repeating: 1)
        root.move(to: t, relativeTo: root.parent, duration: 0.55, timingFunction: .easeOut)
    }

    func hide() {
        var t = root.transform
        t.scale = SIMD3<Float>(repeating: 0.01)
        root.move(to: t, relativeTo: root.parent, duration: 0.4, timingFunction: .easeIn)
    }
}
