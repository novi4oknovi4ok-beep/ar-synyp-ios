import RealityKit
import UIKit
import simd

/// ФИЗИКА: Ньютон бесігі, жарық дисперсиясы (призма), Күн жүйесі (тартылыс)
@MainActor
final class PhysicsSubject: Subject {
    private var cradlePivots: [Entity] = []
    private var amp: Float = 0
    private var swingT: Float = 0
    private var nBalls = 1
    private var lastSign: Float = 0
    private let beams = Entity()
    private var prism: ModelEntity!
    private var orbitPivots: [(Entity, Float)] = []
    private var moonPivot: Entity?
    private var speed: Float = 1
    private var orbitT: Float = 0
    private let sunGlow = Entity()

    override var welcome: (String, String)? {
        ("⚛️ Физика", "Ньютон бесігінің шарын түртіңіз — ол тербеледі. Призманы, Күнді және ғаламшарларды түртіп, заңдылықтарын біліңіз. Түймелермен тәжірибені басқарыңыз.")
    }

    override func build() {
        buildCradle(at: V(-0.4, 0, 0.05))
        buildPrism(at: V(0, 0, -0.28))
        buildSolar(at: V(0.4, 0, 0.05))
    }

    override func buttons() -> [ButtonSpec] {
        [
            ButtonSpec(icon: "🎱", title: "1 шар") { [weak self] in self?.swing(1) },
            ButtonSpec(icon: "🎱", title: "2 шар") { [weak self] in self?.swing(2) },
            ButtonSpec(icon: "🌈", title: "Жарық") { [weak self] in self?.toggleBeams() },
            ButtonSpec(icon: "🪐", title: "Жылдамдық") { [weak self] in self?.toggleSpeed() },
        ]
    }

    private func pedestal(at p: SIMD3<Float>, h: Float) {
        let ped = Make.model(MeshGen.cylinder(r: 0.13, h: h, segments: 40), Mat.pbr(UIColor(hex: 0x101a36), rough: 0.25, metal: 0.6))
        ped.position = p + V(0, h / 2, 0)
        root.addChild(ped)
        let ring = Make.model(MeshGen.torus(R: 0.13, r: 0.004, segments: 48, minor: 6), Mat.glow(kind.color))
        ring.position = p + V(0, h, 0)
        root.addChild(ring)
    }

    // MARK: Ньютон бесігі

    private func buildCradle(at o: SIMD3<Float>) {
        let h: Float = 0.33
        pedestal(at: o, h: h)
        let g = Entity()
        g.position = o + V(0, h, 0)
        root.addChild(g)
        let metal = Mat.pbr(UIColor(hex: 0xd0d6e0), rough: 0.15, metal: 1)
        let base = Make.box(0.3, 0.02, 0.14, Mat.pbr(UIColor(hex: 0x1b1b22), rough: 0.3), radius: 0.005)
        base.position.y = 0.01
        g.addChild(base)
        let top: Float = 0.3
        for x in [-0.13, 0.13] as [Float] { for z in [-0.055, 0.055] as [Float] {
            g.addChild(Make.rod(from: V(x, 0.02, z), to: V(x, top, z), r: 0.004, metal))
        } }
        for z in [-0.055, 0.055] as [Float] { g.addChild(Make.rod(from: V(-0.13, top, z), to: V(0.13, top, z), r: 0.004, metal)) }
        let L: Float = 0.2, r: Float = 0.025
        let ballM = Mat.pbr(UIColor(hex: 0xe8edf5), rough: 0.05, metal: 1)
        let strM = Mat.pbr(UIColor(hex: 0x333333))
        for i in 0..<5 {
            let pv = Entity()
            pv.position = V((Float(i) - 2) * (2 * r + 0.0005), top, 0)
            g.addChild(pv)
            for z in [-0.055, 0.055] as [Float] { pv.addChild(Make.rod(from: V(0, 0, z), to: V(0, -L, 0), r: 0.0012, strM, segments: 6)) }
            let ball = Make.sphere(r, ballM)
            ball.position = V(0, -L, 0)
            pv.addChild(ball)
            Interact.set(ball, title: "Ньютон бесігі", info: "Импульс пен энергияның сақталу заңы. Бір шар соқтығысқанда оның импульсі ортадағы шарлар арқылы беріліп, ең шеткі шар дәл сондай жылдамдықпен ұшып шығады. Екі шарды тартсаңыз — екі шар ұшады!", key: "ball")
            cradlePivots.append(pv)
        }
        let lab = Holo.label("Ньютон бесігі", height: 0.035, accent: kind.color)
        lab.position = V(0, 0.38, 0)
        g.addChild(lab)
    }

    private func swing(_ n: Int) {
        nBalls = n
        amp = 0.65
        swingT = 0
        lastSign = -1
    }

    override func didTap(_ e: Entity) {
        guard let c = e.components[InteractComponent.self] else { return }
        if c.key == "ball" { swing(Bool.random() ? 1 : 2) }
        if c.key == "prism" {
            var t = prism.transform
            t.rotation = simd_quatf(angle: 0.35, axis: V(0, 1, 0)) * t.rotation
            prism.move(to: t, relativeTo: prism.parent, duration: 0.4, timingFunction: .easeInOut)
        }
    }

    // MARK: Призма

    private func buildPrism(at o: SIMD3<Float>) {
        let h: Float = 0.38
        pedestal(at: o, h: h)
        let g = Entity()
        g.position = o + V(0, h + 0.08, 0)
        root.addChild(g)
        prism = Make.model(MeshGen.cylinder(r: 0.07, h: 0.13, segments: 3, phase: Float.pi / 2), Mat.pbr(UIColor(hex: 0xcfe8ff), rough: 0.02, metal: 0, emit: UIColor(hex: 0x6080ff), emitI: 0.1, opacity: 0.4))
        Interact.set(prism, title: "Жарық дисперсиясы", info: "Ақ жарық — түрлі түсті сәулелердің қоспасы. Призмада әр түстің сыну көрсеткіші әртүрлі: күлгін сәуле көбірек, қызыл сәуле азырақ сынады. Сондықтан ақ жарық кемпірқосаққа жіктеледі (Ньютон, 1666).", key: "prism")
        g.addChild(prism)
        let lamp = Make.model(MeshGen.cylinder(r: 0.025, h: 0.06), Mat.pbr(UIColor(hex: 0x30343c), rough: 0.3, metal: 0.8))
        lamp.orientation = simd_quatf(angle: Float.pi / 2, axis: V(0, 0, 1))
        lamp.position = V(-0.36, 0, 0.06)
        g.addChild(lamp)
        // сәулелер
        beams.addChild(Make.rod(from: V(-0.33, 0, 0.055), to: V(-0.02, 0, 0.0), r: 0.005, Mat.glow(.white, opacity: 0.9), segments: 8))
        let cols: [UInt32] = [0xff2a2a, 0xff8a1a, 0xffee33, 0x33ff55, 0x33c8ff, 0x3355ff, 0x9a3dff]
        for (i, c) in cols.enumerated() {
            let a = -0.05 - Float(i) * 0.045
            let end = V(cos(a) * 0.38, 0, sin(a) * 0.38 - 0.0)
            beams.addChild(Make.rod(from: V(0.02, 0, 0), to: end, r: 0.004, Mat.glow(UIColor(hex: c), opacity: 0.85), segments: 8))
        }
        g.addChild(beams)
        let lab = Holo.label("Призма · кемпірқосақ", height: 0.035, accent: kind.color)
        lab.position = V(0, 0.16, 0)
        g.addChild(lab)
    }

    private func toggleBeams() {
        beams.isEnabled.toggle()
        toast(beams.isEnabled ? "🌈 Жарық қосылды" : "Жарық өшірілді")
    }

    // MARK: Күн жүйесі

    private func buildSolar(at o: SIMD3<Float>) {
        let h: Float = 0.3
        pedestal(at: o, h: h)
        let g = Entity()
        g.position = o + V(0, h + 0.2, 0)
        root.addChild(g)
        let sun = Make.sphere(0.05, Mat.glow(UIColor(hex: 0xffc83d)))
        Interact.set(sun, title: "Бүкіләлемдік тартылыс заңы", info: "F = G·m₁·m₂ / r²\nКүн ғаламшарларды тартады, ал ғаламшарлардың жылдамдығы оларды құлап кетуден сақтайды — нәтижесінде орбита пайда болады. Күннен алыстаған сайын ғаламшар баяу қозғалады (Кеплердің 3-заңы: T² ~ a³).", key: "sun")
        g.addChild(sun)
        let halo = Make.sphere(0.068, Mat.glow(UIColor(hex: 0xff8a1a), opacity: 0.25))
        sunGlow.addChild(halo)
        g.addChild(sunGlow)
        let pl = PointLight()
        pl.light.intensity = 3000
        pl.light.color = UIColor(hex: 0xffd27a)
        pl.light.attenuationRadius = 0.8
        g.addChild(pl)

        let planets: [(String, Float, Float, UInt32, String)] = [
            ("Меркурий", 0.09, 0.009, 0xb0a090, "0,39"),
            ("Шолпан (Венера)", 0.13, 0.014, 0xffd59a, "0,72"),
            ("Жер", 0.18, 0.015, 0x3d8bff, "1"),
            ("Марс", 0.23, 0.011, 0xff5a3d, "1,52"),
        ]
        for (name, r, size, col, au) in planets {
            let orbit = Make.model(MeshGen.ring(inner: r - 0.0012, outer: r + 0.0012, segments: 72), Mat.glow(.white, opacity: 0.35))
            g.addChild(orbit)
            let pv = Entity()
            pv.orientation = simd_quatf(angle: Float.random(in: 0..<(2 * Float.pi)), axis: V(0, 1, 0))
            g.addChild(pv)
            let p = Make.sphere(size, Mat.pbr(UIColor(hex: col), rough: 0.6))
            p.position = V(r, 0, 0)
            Interact.set(p, title: name, info: "Күннен орташа қашықтығы \(au) а.б. Орбитада Күннің тартылыс күші мен ғаламшардың инерциясы теңеседі.", key: "planet")
            pv.addChild(p)
            if name == "Жер" {
                let mp = Entity()
                p.addChild(mp)
                let moon = Make.sphere(0.005, Mat.pbr(UIColor(hex: 0xcccccc)))
                moon.position = V(0.03, 0, 0)
                Interact.set(moon, title: "Ай", info: "Жердің табиғи серігі. Жерді 27,3 тәулікте бір айналып шығады. Теңіздегі тасу мен қайту — Айдың тартылыс күшінің әсері.", key: "moon")
                mp.addChild(moon)
                moonPivot = mp
            }
            orbitPivots.append((pv, 0.9 / pow(r / 0.09, 1.5)))
        }
        let lab = Holo.label("Күн жүйесі", height: 0.035, accent: kind.color)
        lab.position = V(0, 0.18, 0)
        g.addChild(lab)
    }

    private func toggleSpeed() {
        speed = speed == 1 ? 4 : (speed == 4 ? 0 : 1)
        toast(speed == 0 ? "⏸ Орбиталар тоқтатылды" : "🪐 Жылдамдық ×\(Int(speed))")
    }

    override func update(dt: Float) {
        // бесік
        if amp > 0.001 {
            swingT += dt
            let w: Float = 7.0
            let v = -amp * exp(-0.22 * swingT) * cos(w * swingT)
            let sgn: Float = v < 0 ? -1 : 1
            if sgn != lastSign { room?.playClick(1103); lastSign = sgn }
            for (i, pv) in cradlePivots.enumerated() {
                var a: Float = 0
                if v < 0 && i < nBalls { a = v }
                if v > 0 && i >= cradlePivots.count - nBalls { a = v }
                pv.orientation = simd_quatf(angle: a, axis: V(0, 0, 1))
            }
            if exp(-0.22 * swingT) * amp < 0.01 { amp = 0 }
        }
        // орбиталар
        orbitT += dt * speed
        for (pv, w) in orbitPivots {
            pv.orientation = simd_quatf(angle: w * dt * speed, axis: V(0, 1, 0)) * pv.orientation
        }
        moonPivot?.orientation = simd_quatf(angle: 3 * dt * speed, axis: V(0, 1, 0)) * (moonPivot?.orientation ?? simd_quatf(angle: 0, axis: V(0, 1, 0)))
        let s = 1 + 0.06 * sin(time * 3)
        sunGlow.scale = V(s, s, s)
    }
}
