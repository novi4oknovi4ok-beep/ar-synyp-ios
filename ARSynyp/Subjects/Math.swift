import RealityKit
import UIKit
import simd

/// МАТЕМАТИКА: кеңістіктік денелер (формулалар) және 3D функция графигі
@MainActor
final class MathSubject: Subject {
    private var solids: [(Entity, Float)] = []
    private var spin = true
    private let graph = Entity()
    private var graphModel: ModelEntity?
    private var fIndex = 0
    private var graphLabel: ModelEntity?

    private let functions: [(String, String, (Float, Float) -> Float)] = [
        ("z = sin(x)·cos(y)", "Толқын тәрізді бет. Синус пен косинустың көбейтіндісі — периодты функция, шыңдар мен ойпаттар кезектеседі.", { x, y in sin(x * 3) * cos(y * 3) }),
        ("z = x² − y² (ер)", "Гиперболалық параболоид — «ер» пішінді бет. Бір бағытта ойыс, екінші бағытта дөңес. Ортадағы нүкте — ер нүктесі.", { x, y in x * x - y * y }),
        ("z = x² + y²", "Айналу параболоиды — ойыс «тостаған». Спутник антенналары мен прожекторлар осындай пішінде жасалады: сәулелер фокусқа жиналады.", { x, y in x * x + y * y }),
        ("z = sin(r)/r", "«Толқын» беті: r = √(x² + y²). Суға тас тастағандағы толқындарға ұқсайды.", { x, y in let r = sqrt(x * x + y * y) * 9 + 0.0001; return sin(r) / r * 2 }),
    ]

    override var welcome: (String, String)? {
        ("📐 Математика", "Кеңістіктік денелерді түртіңіз — көлем және бет ауданы формулалары шығады. Денені шымшып алып, жақыннан қарауға болады. Ортада — 3D функция графигі: «График» түймесімен ауыстырыңыз.")
    }

    override func build() {
        let edgeM = Mat.glow(.white, opacity: 0.9)
        let col = kind.color
        func mat(_ hex: UInt32) -> PhysicallyBasedMaterial { Mat.pbr(UIColor(hex: hex), rough: 0.25, metal: 0.1, emit: UIColor(hex: hex), emitI: 0.25, opacity: 0.8) }

        let a: Float = 0.1
        // куб
        let cubeV: [SIMD3<Float>] = [V(-1, -1, -1), V(1, -1, -1), V(1, 1, -1), V(-1, 1, -1), V(-1, -1, 1), V(1, -1, 1), V(1, 1, 1), V(-1, 1, 1)].map { $0 * (a / 2) }
        let cubeF = [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 3, 7, 4]]
        let cubeE = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
        addSolid(poly(cubeV, cubeF, cubeE, mat(0x5f9dff), edgeM), "Куб", "Қыры a болса:\nV = a³\nS = 6a²\nКеңістік диагоналі d = a√3\nТөбесі 8, қыры 12, жағы 6.\nЭйлер формуласы: Т − Қ + Ж = 8 − 12 + 6 = 2")

        // пирамида
        let s = a * 0.6
        let pyrV: [SIMD3<Float>] = [V(-s, -s * 0.8, -s), V(s, -s * 0.8, -s), V(s, -s * 0.8, s), V(-s, -s * 0.8, s), V(0, s * 1.2, 0)]
        let pyrF = [[0, 1, 2, 3], [0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]]
        let pyrE = [(0, 1), (1, 2), (2, 3), (3, 0), (0, 4), (1, 4), (2, 4), (3, 4)]
        addSolid(poly(pyrV, pyrF, pyrE, mat(0xffb340), edgeM), "Пирамида", "Дұрыс төртбұрышты пирамида:\nV = ⅓ · S_табан · h\nS_толық = S_табан + S_бүйір\nТөбесі 5, қыры 8, жағы 5.\nТ − Қ + Ж = 2")

        // үшбұрышты призма
        var prV: [SIMD3<Float>] = []
        for y in [-a / 2, a / 2] { for k in 0..<3 { let t = Float(k) / 3 * 2 * Float.pi; prV.append(V(sin(t) * a * 0.6, y, cos(t) * a * 0.6)) } }
        let prF = [[0, 1, 2], [3, 4, 5], [0, 1, 4, 3], [1, 2, 5, 4], [2, 0, 3, 5]]
        let prE = [(0, 1), (1, 2), (2, 0), (3, 4), (4, 5), (5, 3), (0, 3), (1, 4), (2, 5)]
        addSolid(poly(prV, prF, prE, mat(0x4dff9a), edgeM), "Үшбұрышты призма", "Дұрыс үшбұрышты призма:\nV = S_табан · h\nS_бүйір = P_табан · h\nТөбесі 6, қыры 9, жағы 5.")

        // цилиндр
        let cyl = Make.model(MeshGen.cylinder(r: a * 0.5, h: a * 1.1, segments: 40), mat(0x33e1ff))
        addSolid(cyl, "Цилиндр", "Радиусы r, биіктігі h:\nV = πr²h\nS_бүйір = 2πrh\nS_толық = 2πr(r + h)")

        // конус
        let cone = Make.model(MeshGen.cone(r: a * 0.55, h: a * 1.2, segments: 40), mat(0xff6b9a))
        addSolid(cone, "Конус", "Радиусы r, биіктігі h, жасаушысы l:\nV = ⅓πr²h\nS_бүйір = πrl\nl = √(r² + h²)")

        // шар
        let sph = Make.sphere(a * 0.55, mat(0xd36bff))
        addSolid(sph, "Шар", "Радиусы R:\nV = ⁴⁄₃πR³\nS = 4πR²\nШардың кез келген қимасы — дөңгелек.")

        // октаэдр
        let o = a * 0.65
        let octV: [SIMD3<Float>] = [V(o, 0, 0), V(-o, 0, 0), V(0, o, 0), V(0, -o, 0), V(0, 0, o), V(0, 0, -o)]
        let octF = [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [0, 3, 4], [4, 3, 1], [1, 3, 5], [5, 3, 0]]
        let octE = [(0, 2), (1, 2), (4, 2), (5, 2), (0, 3), (1, 3), (4, 3), (5, 3), (0, 4), (4, 1), (1, 5), (5, 0)]
        addSolid(poly(octV, octF, octE, mat(0xfff36b), edgeM), "Октаэдр", "Дұрыс октаэдр — 8 үшбұрыш жақ.\nТөбесі 6, қыры 12, жағы 8.\nV = (√2/3)·a³\nПлатон денелерінің бірі.")

        // доғамен орналастыру + тұғырлар
        let n = solids.count
        for (i, (e, _)) in solids.enumerated() {
            let t = Float(i) / Float(n - 1)
            let ang = -1.15 + t * 2.3
            let p = V(sin(ang) * 0.52, 0, -cos(ang) * 0.38)
            let ped = Make.model(MeshGen.cylinder(r: 0.06, h: 0.32, segments: 32), Mat.pbr(UIColor(hex: 0x101a36), rough: 0.25, metal: 0.6))
            ped.position = p + V(0, 0.16, 0)
            root.addChild(ped)
            let ring = Make.model(MeshGen.torus(R: 0.06, r: 0.003, segments: 32, minor: 6), Mat.glow(col))
            ring.position = p + V(0, 0.32, 0)
            root.addChild(ring)
            e.position = p + V(0, 0.45, 0)
            root.addChild(e)
        }

        // 3D график
        graph.position = V(0, 0.3, 0.12)
        root.addChild(graph)
        let axisM: [(SIMD3<Float>, UInt32, String)] = [(V(1, 0, 0), 0xff4d4d, "x"), (V(0, 1, 0), 0x4dff88, "z"), (V(0, 0, 1), 0x4d9bff, "y")]
        for (d, c, name) in axisM {
            graph.addChild(Make.rod(from: -d * 0.24, to: d * 0.24, r: 0.0025, Mat.glow(UIColor(hex: c)), segments: 8))
            let tip = Make.model(MeshGen.cone(r: 0.008, h: 0.022, segments: 12), Mat.glow(UIColor(hex: c)))
            tip.position = d * 0.25
            tip.orientation = simd_quatf(from: V(0, 1, 0), to: d)
            graph.addChild(tip)
            let l = Holo.label(name, height: 0.03, accent: UIColor(hex: c))
            l.position = d * 0.28
            graph.addChild(l)
        }
        // графиктің астындағы тор
        for i in 0...8 {
            let t = -0.2 + Float(i) * 0.05
            graph.addChild(Make.rod(from: V(t, -0.12, -0.2), to: V(t, -0.12, 0.2), r: 0.0008, Mat.glow(col, opacity: 0.4), segments: 4))
            graph.addChild(Make.rod(from: V(-0.2, -0.12, t), to: V(0.2, -0.12, t), r: 0.0008, Mat.glow(col, opacity: 0.4), segments: 4))
        }
        showFunction(0, announce: false)
    }

    private func poly(_ v: [SIMD3<Float>], _ f: [[Int]], _ edges: [(Int, Int)], _ m: RealityKit.Material, _ em: RealityKit.Material) -> Entity {
        let g = Entity()
        g.addChild(Make.model(MeshGen.polyhedron(v, faces: f), m))
        for (a, b) in edges { g.addChild(Make.rod(from: v[a], to: v[b], r: 0.0018, em, segments: 6)) }
        for p in v { let s = Make.sphere(0.004, em); s.position = p; g.addChild(s) }
        return g
    }

    private func addSolid(_ e: Entity, _ title: String, _ text: String) {
        Interact.set(e, title: title, info: text, grab: true, key: title)
        solids.append((e, Float.random(in: 0.3...0.6)))
    }

    private var homes: [ObjectIdentifier: SIMD3<Float>] = [:]

    override func didGrab(_ e: Entity) {
        if homes[ObjectIdentifier(e)] == nil { homes[ObjectIdentifier(e)] = e.position }
    }

    override func buttons() -> [ButtonSpec] {
        [
            ButtonSpec(icon: "📈", title: "График") { [weak self] in
                guard let self else { return }
                self.showFunction((self.fIndex + 1) % self.functions.count, announce: true)
            },
            ButtonSpec(icon: "🔄", title: "Айналдыру") { [weak self] in
                guard let self else { return }
                self.spin.toggle()
                self.toast(self.spin ? "🔄 Айналу қосылды" : "⏸ Айналу тоқтады")
            },
            ButtonSpec(icon: "↩️", title: "Орнына") { [weak self] in self?.resetSolids() },
            ButtonSpec(icon: "🧮", title: "Эйлер") { [weak self] in
                self?.info("Эйлер формуласы", "Кез келген дөңес көпжақ үшін:\nТ − Қ + Ж = 2\n(Т — төбелер, Қ — қырлар, Ж — жақтар саны)\n\nКуб: 8 − 12 + 6 = 2\nПирамида: 5 − 8 + 5 = 2\nОктаэдр: 6 − 12 + 8 = 2\nПризма: 6 − 9 + 5 = 2")
            },
        ]
    }

    private func resetSolids() {
        for (e, _) in solids {
            if let h = homes[ObjectIdentifier(e)] { e.animate(position: h, duration: 0.6) }
        }
    }

    private func showFunction(_ i: Int, announce: Bool) {
        fIndex = i
        let f = functions[i]
        graphModel?.removeFromParent()
        let mesh = MeshGen.surface(n: 44, size: 0.2, heightScale: i == 3 ? 0.12 : 0.1, f: f.2)
        let mat: RealityKit.Material = Tex.rainbow().map { tex -> RealityKit.Material in
            var m = Mat.litTexture(tex, rough: 0.35)
            m.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: UIColor(white: 0.25, alpha: 1), texture: MaterialParameters.Texture(tex))
            m.emissiveIntensity = 0.6
            return m
        } ?? (Mat.pbr(kind.color) as RealityKit.Material)
        let gm = Make.model(mesh, mat)
        Interact.set(gm, title: f.0, info: f.1, key: "graph")
        graph.addChild(gm)
        graphModel = gm
        graphLabel?.removeFromParent()
        let l = Holo.label(f.0, height: 0.04, accent: kind.color)
        l.position = V(0, 0.22, 0)
        graph.addChild(l)
        graphLabel = l
        if announce { info(f.0, f.1) }
    }

    override func update(dt: Float) {
        guard spin else { return }
        for (e, w) in solids {
            e.orientation = simd_quatf(angle: w * dt, axis: V(0, 1, 0)) * e.orientation
        }
        graphModel?.orientation = simd_quatf(angle: 0.15 * dt, axis: V(0, 1, 0)) * (graphModel?.orientation ?? simd_quatf(angle: 0, axis: V(0, 1, 0)))
    }
}
