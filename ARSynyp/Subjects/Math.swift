import RealityKit
import UIKit
import simd

// МАТЕМАТИКА: 3D фигуралар (жазба, диагональ, қима), ауада сызу, калькулятор, 3D график (сайттағы math.js)

private let A: Float = 0.2

private struct ShapeDef { let n: String; let icon: String; let info: String }
private let ORDER = ["cube", "pyr", "prism", "cyl", "cone", "sphere", "octa", "dodeca"]
private let SHAPES: [String: ShapeDef] = [
    "cube": ShapeDef(n: "Куб", icon: "🧊", info: "Қыры a болса:\nV = a³\nS = 6a²\nКеңістік диагоналі d = a√3\nТөбесі 8, қыры 12, жағы 6.\nЭйлер формуласы: Т − Қ + Ж = 8 − 12 + 6 = 2"),
    "pyr": ShapeDef(n: "Пирамида", icon: "🔺", info: "Дұрыс төртбұрышты пирамида:\nV = ⅓ · S_табан · h\nS_толық = S_табан + S_бүйір\nТөбесі 5, қыры 8, жағы 5.\nТ − Қ + Ж = 2"),
    "prism": ShapeDef(n: "Призма", icon: "🔷", info: "Дұрыс үшбұрышты призма:\nV = S_табан · h\nS_бүйір = P_табан · h\nТөбесі 6, қыры 9, жағы 5."),
    "cyl": ShapeDef(n: "Цилиндр", icon: "🥫", info: "Радиусы r, биіктігі h:\nV = πr²h\nS_бүйір = 2πrh\nS_толық = 2πr(r + h)"),
    "cone": ShapeDef(n: "Конус", icon: "🍦", info: "Радиусы r, биіктігі h, жасаушысы l:\nV = ⅓πr²h\nS_бүйір = πrl\nl = √(r² + h²)"),
    "sphere": ShapeDef(n: "Шар", icon: "⚪", info: "Радиусы R:\nV = ⁴⁄₃πR³\nS = 4πR²\nШардың кез келген қимасы — дөңгелек."),
    "octa": ShapeDef(n: "Октаэдр", icon: "💎", info: "Дұрыс октаэдр — 8 үшбұрыш жақ.\nТөбесі 6, қыры 12, жағы 8.\nV = (√2/3)·a³\nПлатон денелерінің бірі."),
    "dodeca": ShapeDef(n: "Додекаэдр", icon: "⚽", info: "Дұрыс додекаэдр — 12 бесбұрыш жақ.\nТөбесі 20, қыры 30, жағы 12.\nПлатонның 5 дұрыс көпжағының бірі."),
]

private func polyVerts(_ key: String) -> [SIMD3<Float>]? {
    switch key {
    case "cube":
        let h = A / 2
        return [V(-h, -h, -h), V(h, -h, -h), V(h, h, -h), V(-h, h, -h), V(-h, -h, h), V(h, -h, h), V(h, h, h), V(-h, h, h)]
    case "pyr":
        let h = A / 2, y = A * 0.55
        return [V(-h, -y, -h), V(h, -y, -h), V(h, -y, h), V(-h, -y, h), V(0, y, 0)]
    case "prism":
        let r = A * 0.6, y = A * 0.55
        var v: [SIMD3<Float>] = []
        for s: Float in [-1, 1] { for k in 0..<3 { let a = Float(k) / 3 * 2 * .pi; v.append(V(r * sin(a), s * y, r * cos(a))) } }
        return v
    case "octa":
        let r = A * 0.7
        return [V(r, 0, 0), V(-r, 0, 0), V(0, r, 0), V(0, -r, 0), V(0, 0, r), V(0, 0, -r)]
    case "dodeca":
        let t: Float = (1 + sqrt(5)) / 2, ir = 1 / t
        var v: [SIMD3<Float>] = []
        for x: Float in [-1, 1] { for y: Float in [-1, 1] { for z: Float in [-1, 1] { v.append(V(x, y, z)) } } }
        for a: Float in [-1, 1] { for b: Float in [-1, 1] {
            v.append(V(0, a * ir, b * t)); v.append(V(a * ir, b * t, 0)); v.append(V(a * t, 0, b * ir))
        } }
        let r = A * 0.65
        return v.map { simd_normalize($0) * r }
    default: return nil
    }
}

@MainActor
final class MathSubject: SubjectInstance {
    static let def = SubjectDef(id: "math", name: "Математика", icon: "📐", tagline: "3D геометрия · Сызу", color: 0xffd24d,
                                hint: "Фигураны шымшып айналдырыңыз; «Жазба» — фигураны ашады") { MathSubject(ctx: $0) }

    private let color: UInt32 = 0xffd24d
    private let holder = Entity()
    private var shapeKey = "cube"
    private var shape: Entity?
    private var faces: ModelEntity?
    private var edges: ModelEntity?
    private var lines: Entity?
    private var net: Entity?
    private var netSet: ((Float) -> Void)?
    private var showLines = false
    private var cutOn = false
    private var cutT: Float = 0
    private let cutQuad: ModelEntity
    private let picker = Entity()
    // сызу
    private let draw = Entity()
    private var drawOn = false
    private var stroke: (pts: [SIMD3<Float>], col: UInt32, mesh: ModelEntity?)? = nil
    private var strokeCol: UInt32 = 0x5ff0ff
    private var frame = 0
    private var drawDist: Float = 1
    private let palette = Entity()
    // калькулятор
    private let calc = Entity()
    private var expr = ""
    private let disp = Holo.screen(w: 0.36, h: 0.072)
    // график
    private let graph = Entity()
    private let surf: ModelEntity
    private let wire: ModelEntity
    private var gLabel: ModelEntity?
    private var fi = 0
    private var floaters: [(ModelEntity, Float, Float)] = []

    private struct Fn { let n: String; let f: (Float, Float, Float) -> Float }
    private let FN: [Fn] = [
        Fn(n: "z = sin(x)·cos(y)") { x, y, t in sin(x * 2 + t) * cos(y * 2) },
        Fn(n: "z = x² − y² (ер беті)") { x, y, _ in (x * x - y * y) * 0.6 },
        Fn(n: "z = e^(−(x²+y²)) (Гаусс)") { x, y, _ in exp(-(x * x + y * y) * 1.2) * 1.4 - 0.4 },
        Fn(n: "z = sin(√(x²+y²) − t)") { x, y, t in sin(hypot(x, y) * 4 - t * 2) * 0.45 },
    ]

    override init(ctx: Ctx) {
        cutQuad = ModelEntity(mesh: .generatePlane(width: 0.5, depth: 0.5), materials: [holoMat(0xff5ad7, 0.25)])
        surf = ModelEntity(mesh: .generatePlane(width: 0.4, depth: 0.4), materials: [HoloMat.heightColor()])
        wire = ModelEntity(mesh: .generateBox(size: 0.0001), materials: [basicMat(0xffffff, 0.15)])
        super.init(ctx: ctx)
        ctx.setMode(.rotate)
        let stage = ctx.stage
        holder.position.y = 0.28
        stage.addChild(holder)
        cutQuad.isEnabled = false
        holder.addChild(cutQuad)

        // фигура таңдау бағанасы
        picker.position = V(-0.42, 0.05, 0)
        picker.orientation = simd_quatf(angle: 0.5, axis: SIMD3(0, 1, 0))
        stage.addChild(picker)
        for (i, k) in ORDER.enumerated() {
            let d = SHAPES[k]!
            let b = Holo.button(icon: d.icon, label: d.n, w: 0.11, h: 0.075, color: UIColor(hex: color)) { [weak self] in self?.buildShape(k) }
            b.position = V(Float(i % 2) * 0.118 - 0.059, 0.5 - Float(i / 2) * 0.085, 0)
            picker.addChild(b)
        }

        // ауада сызу
        stage.addChild(draw)
        palette.position = V(0.42, 0.1, 0)
        palette.orientation = simd_quatf(angle: -0.5, axis: SIMD3(0, 1, 0))
        palette.isEnabled = false
        stage.addChild(palette)
        for (i, c) in [UInt32(0x5ff0ff), 0xff5ad7, 0xffd24d, 0x50ff90, 0xffffff].enumerated() {
            let b = Holo.button(label: "●", w: 0.07, h: 0.06, color: UIColor(hex: c)) { [weak self] in self?.strokeCol = c; self?.ctx.toast("Түс таңдалды") }
            b.position = V(0, 0.45 - Float(i) * 0.07, 0)
            palette.addChild(b)
        }
        let undo = Holo.button(icon: "↩️", label: "Кері", w: 0.07, h: 0.07, color: UIColor(hex: color)) { [weak self] in self?.draw.children.last?.removeFromParent() }
        undo.position = V(0, 0.07, 0)
        palette.addChild(undo)
        let clr = Holo.button(icon: "🧽", label: "Өшіру", w: 0.07, h: 0.07, color: UIColor(hex: color)) { [weak self] in self?.draw.children.removeAll() }
        clr.position = V(0, -0.01, 0)
        palette.addChild(clr)

        // калькулятор
        calc.position = V(0, 0.06, 0.25)
        calc.orientation = simd_quatf(angle: -0.35, axis: SIMD3(1, 0, 0))
        calc.isEnabled = false
        stage.addChild(calc)
        disp.position = V(0, 0.36, 0)
        calc.addChild(disp)
        drawDisp(nil)
        let keys = [["C", "⌫", "√", "÷"], ["7", "8", "9", "×"], ["4", "5", "6", "−"], ["1", "2", "3", "+"], ["0", ".", "x²", "="]]
        for (r, row) in keys.enumerated() {
            for (c, k) in row.enumerated() {
                let op = "÷×−+=".contains(k) || ["C", "⌫", "√", "x²"].contains(k)
                let col: UInt32 = k == "=" ? 0x50ff90 : op ? 0xff9a4d : color
                let b = Holo.button(label: k, w: 0.082, h: 0.062, color: UIColor(hex: col)) { [weak self] in self?.press(k) }
                b.position = V((Float(c) - 1.5) * 0.09, 0.28 - Float(r) * 0.068, 0)
                calc.addChild(b)
            }
        }

        // 3D график
        graph.position.y = 0.25
        graph.isEnabled = false
        stage.addChild(graph)
        surf.name = "dyn-surf"
        graph.add(surf, wire)
        let axes: [(SIMD3<Float>, SIMD3<Float>, UInt32, String)] = [(V(-0.25, 0, 0), V(0.25, 0, 0), 0xff5a5a, "x"), (V(0, -0.15, 0), V(0, 0.2, 0), 0x5aff8a, "z"), (V(0, 0, 0.25), V(0, 0, -0.25), 0x5a9dff, "y")]
        for (a, b, c, n) in axes {
            graph.addChild(mesh(MeshGen.segments([(a, b)], r: 0.0012), basicMat(c)))
            let l = Holo.label(n, size: 0.025, color: UIColor(hex: c), bg: nil)
            l.position = b * 1.1
            graph.addChild(l)
        }
        setGraphLabel()
        updGraph(0)
        let sb = surf.interactive(grab: true, collide: false)
        surf.collision = CollisionComponent(shapes: [.generateBox(width: 0.4, height: 0.12, depth: 0.4)])
        sb.grabTarget = graph
        sb.onTap = { [weak self] in
            guard let self else { return }
            self.fi = (self.fi + 1) % self.FN.count
            self.setGraphLabel()
            self.ctx.toast("Функция: " + self.FN[self.fi].n + " (келесісі — түртіңіз)")
        }

        ctx.setSubMenu([
            MenuItem(icon: "🧊", label: "Фигуралар") { [weak self] in self?.setView("shapes") },
            MenuItem(icon: "📦", label: "Жазба") { [weak self] in self?.setView("shapes"); self?.buildNet() },
            MenuItem(icon: "📏", label: "Сызықтар") { [weak self] in
                guard let self else { return }
                self.showLines.toggle(); self.lines?.isEnabled = self.showLines
                self.ctx.toast(self.showLines ? "Диагональдар, биіктік және радиус көрсетілді" : "Ішкі сызықтар жасырылды")
            },
            MenuItem(icon: "✂️", label: "Қима") { [weak self] in
                guard let self else { return }
                self.cutOn.toggle(); self.cutT = 0; self.cutQuad.isEnabled = self.cutOn
                if !self.cutOn { self.applyClip(1000) }
                self.ctx.toast(self.cutOn ? "Жазықтық фигураны қиып өтуде" : "Қима өшірілді")
            },
            MenuItem(icon: "✏️", label: "Сызу") { [weak self] in
                guard let self else { return }
                self.drawOn.toggle(); self.palette.isEnabled = self.drawOn
                self.ctx.toast(self.drawOn ? "✏️ Бос жерде шымшып, ауада сызыңыз немесе жазыңыз" : "Сызу режимі өшірілді")
            },
            MenuItem(icon: "🧮", label: "Калькулятор") { [weak self] in self?.calc.isEnabled.toggle() },
            MenuItem(icon: "📈", label: "3D график") { [weak self] in guard let self else { return }; self.setView(self.graph.isEnabled ? "shapes" : "graph") },
        ])
        buildShape("cube")

        // орта: қалқып жүрген формулалар
        let syms = ["π", "∑", "√x", "∞", "x²", "sin α", "a²+b²=c²", "∫", "Δ", "e^iπ", "n!", "log", "∠", "⅓πr²h"]
        for (i, s) in syms.enumerated() {
            let l = Holo.label(s, size: 0.035, color: UIColor(red: 1, green: 230 / 255, blue: 140 / 255, alpha: 0.75), bg: nil)
            let a = Float(i) / Float(syms.count) * .pi * 2
            let y = 0.1 + Float(i % 5) * 0.15
            l.position = V(cos(a) * 0.6, y, sin(a) * 0.6)
            stage.addChild(l)
            floaters.append((l, a, y))
        }
    }

    // ===== Фигура =====
    private func buildShape(_ key: String) {
        shapeKey = key
        let def = SHAPES[key]!
        shape?.removeFromParent()
        net?.removeFromParent(); net = nil
        let s = Entity()
        let level: Float = cutOn ? 0 : 1000
        let faceMat: RealityKit.Material = HoloMat.clip(UIColor(hex: color), level: level).map { $0 as RealityKit.Material } ?? stdMat(color, rough: 0.4, emissive: 0x332200, opacity: 0.28, doubleSided: true)
        let edgeMat: RealityKit.Material = HoloMat.clipLine(UIColor(hex: 0xfff2b0), level: level).map { $0 as RealityKit.Material } ?? basicMat(0xfff2b0)
        var verts: [SIMD3<Float>] = []
        var faceMesh: MeshResource
        var edgeSegs: [(SIMD3<Float>, SIMD3<Float>)] = []
        var vertEdges = Set<Int>()
        if let v = polyVerts(key) {
            verts = v
            let fcs = MeshGen.convexFaces(v)
            faceMesh = MeshGen.polyhedron(v, faces: fcs)
            for (a, b) in MeshGen.faceEdges(fcs) { edgeSegs.append((v[a], v[b])); vertEdges.insert(a * 100 + b) }
        } else if key == "cyl" {
            faceMesh = MeshGen.cylinder(r: A * 0.5, h: A * 1.1, segments: 48)
            for y in [-A * 0.55, A * 0.55] { let c = MeshGen.circlePoints(A * 0.5, n: 48, y: y); for j in 0..<48 { edgeSegs.append((c[j], c[j + 1])) } }
        } else if key == "cone" {
            faceMesh = MeshGen.cone(r: A * 0.55, h: A * 1.1, segments: 48)
            let c = MeshGen.circlePoints(A * 0.55, n: 48, y: -A * 0.55); for j in 0..<48 { edgeSegs.append((c[j], c[j + 1])) }
        } else {
            faceMesh = MeshGen.sphereSection(r: A * 0.6, w: 40, h: 28)
        }
        let f = ModelEntity(mesh: faceMesh, materials: [faceMat])
        f.name = "dyn-faces"
        s.addChild(f)
        faces = f
        if !edgeSegs.isEmpty {
            let e = ModelEntity(mesh: MeshGen.segments(edgeSegs, r: 0.0011), materials: [edgeMat])
            e.name = "dyn-edges"
            s.addChild(e)
            edges = e
        } else { edges = nil }
        let fb = f.interactive(info: (def.n, def.info), grab: true)
        fb.grabTarget = s
        s.interactive(info: (def.n, def.info), collide: false)
        // төбелер мен белгілер
        let dotM = basicMat(0xffffff)
        for (i, v) in verts.enumerated() {
            s.addChild(sphere(0.006, dotM).at(v.x, v.y, v.z))
            if verts.count <= 8 {
                let l = Holo.label(String(Character(UnicodeScalar(UInt8(65 + i)))), size: 0.024, color: UIColor(hex: 0xfff6c0), bg: nil)
                l.position = v * 1.18
                s.addChild(l)
            }
        }
        // ішкі сызықтар (диагональдар, биіктік, радиус)
        let ln = Entity()
        ln.isEnabled = showLines
        s.addChild(ln)
        var dashM: [(SIMD3<Float>, SIMD3<Float>)] = []
        var dashC: [(SIMD3<Float>, SIMD3<Float>)] = []
        if !verts.isEmpty && verts.count <= 8 {
            for i in 0..<verts.count { for j in (i + 1)..<verts.count where !vertEdges.contains(i * 100 + j) {
                dashM += MeshGen.dashed(verts[i], verts[j])
            } }
        }
        if ["pyr", "cone", "cyl", "prism"].contains(key) { dashC += MeshGen.dashed(V(0, -A * 0.55, 0), V(0, A * 0.55, 0), dash: 0.01, gap: 0.005) }
        if ["cone", "cyl"].contains(key) { dashC += MeshGen.dashed(V(0, -A * 0.55, 0), V(A * (key == "cone" ? 0.55 : 0.5), -A * 0.55, 0), dash: 0.01, gap: 0.005) }
        if key == "sphere" {
            dashC += MeshGen.dashed(V(0, 0, 0), V(A * 0.6, 0, 0), dash: 0.01, gap: 0.005)
            dashM += MeshGen.dashed(V(-A * 0.6, 0, 0), V(A * 0.6, 0, 0))
            let eq = mesh(MeshGen.torusArc(R: A * 0.6, r: 0.0015, tubular: 80, radial: 4), basicMat(0x5ff0ff))
            eq.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0))
            ln.addChild(eq)
        }
        if key == "pyr" { dashC += MeshGen.dashed(V(0, A * 0.55, 0), V(0, -A * 0.55, A * 0.5), dash: 0.01, gap: 0.005) }
        if !dashM.isEmpty { ln.addChild(mesh(MeshGen.segments(dashM, r: 0.0009, sides: 3), basicMat(0xff5ad7))) }
        if !dashC.isEmpty { ln.addChild(mesh(MeshGen.segments(dashC, r: 0.0009, sides: 3), basicMat(0x5ff0ff))) }
        lines = ln
        let nameL = Holo.label(def.n, size: 0.03)
        nameL.position = V(0, A * 0.85, 0)
        s.addChild(nameL)
        holder.addChild(s)
        shape = s
        ctx.tweens.scaleIn(s, dur: 0.5)
        ctx.info(def.n, def.info, holder)
    }

    private func applyClip(_ level: Float) {
        if let f = faces, let m = HoloMat.clip(UIColor(hex: color), level: level) { f.model?.materials = [m] }
        if let e = edges, let m = HoloMat.clipLine(UIColor(hex: 0xfff2b0), level: level) { e.model?.materials = [m] }
    }

    // ===== Жазба (развертка) =====
    private func faceEntity(_ pts: [SIMD2<Float>]) -> Entity {
        let g = Entity()
        g.addChild(mesh(MeshGen.polygonXZ(pts), stdMat(color, rough: 0.5, emissive: 0x332200, opacity: 0.4, doubleSided: true)))
        var segs: [(SIMD3<Float>, SIMD3<Float>)] = []
        for i in 0..<pts.count { let a = pts[i], b = pts[(i + 1) % pts.count]; segs.append((V(a.x, 0, a.y), V(b.x, 0, b.y))) }
        g.addChild(mesh(MeshGen.segments(segs, r: 0.0011), basicMat(0xfff2b0)))
        return g
    }

    private func buildNet() {
        guard shapeKey == "cube" || shapeKey == "pyr" else { ctx.toast("Жазба куб пен пирамида үшін көрсетіледі"); return }
        if let n = net, let set = netSet {
            // қайта жинау
            ctx.tweens.add(1.4, { k, _ in set(k) }, done: { [weak self] in n.removeFromParent(); self?.shape?.isEnabled = true; self?.net = nil })
            return
        }
        shape?.isEnabled = false
        let n = Entity()
        n.position.y = -A / 2
        holder.addChild(n)
        net = n
        let h = A / 2
        var hinges: [Entity] = []
        n.addChild(faceEntity([SIMD2(-h, -h), SIMD2(h, -h), SIMD2(h, h), SIMD2(-h, h)]))
        if shapeKey == "cube" {
            let sidePts = [SIMD2<Float>(-h, 0), SIMD2(h, 0), SIMD2(h, A), SIMD2(-h, A)]
            func mk(_ pos: SIMD3<Float>, _ rotY: Float) -> Entity {
                let p = Entity(); p.position = pos; p.orientation = simd_quatf(angle: rotY, axis: SIMD3(0, 1, 0))
                let q = Entity(); p.addChild(q); q.addChild(faceEntity(sidePts)); n.addChild(p)
                return q
            }
            let front = mk(V(0, 0, h), 0), back = mk(V(0, 0, -h), .pi), right = mk(V(h, 0, 0), .pi / 2), left = mk(V(-h, 0, 0), -.pi / 2)
            let topP = Entity(); topP.position.z = A
            let topQ = Entity(); topP.addChild(topQ); topQ.addChild(faceEntity(sidePts)); back.addChild(topP)
            hinges = [front, back, right, left, topQ]
            netSet = { k in for q in hinges { q.orientation = simd_quatf(angle: -(.pi / 2) * k, axis: SIMD3(1, 0, 0)) } }
        } else {
            let hgt = A * 1.1, slant = hypot(hgt, h), beta = atan2(hgt, h)
            for i in 0..<4 {
                let ang = Float(i) * .pi / 2
                let p = Entity(); p.position = V(sin(ang) * h, 0, cos(ang) * h); p.orientation = simd_quatf(angle: ang, axis: SIMD3(0, 1, 0))
                let q = Entity(); p.addChild(q); q.addChild(faceEntity([SIMD2(-h, 0), SIMD2(h, 0), SIMD2(0, slant)])); n.addChild(p)
                hinges.append(q)
            }
            netSet = { k in for q in hinges { q.orientation = simd_quatf(angle: -(.pi - beta) * k, axis: SIMD3(1, 0, 0)) } }
        }
        let set = netSet!
        set(1)
        ctx.tweens.add(1.6) { k, _ in set(1 - k) }
        ctx.toast("📦 Фигура жазбаға ашылды — қайта басып, жинаңыз")
        Sfx.whoosh()
        ctx.info("Фигураның жазбасы", shapeKey == "cube" ? "Кубтың жазбасы 6 бірдей шаршыдан тұрады. Толық бетінің ауданы S = 6a². Кубтың 11 түрлі жазбасы бар!" : "Пирамиданың жазбасы: табаны (шаршы) + 4 бүйір үшбұрыш. S_толық = a² + 4·(½·a·l), мұнда l — апофема.", holder)
    }

    // ===== Калькулятор =====
    private func drawDisp(_ res: String?) {
        let text = (res ?? expr).isEmpty ? "0" : (res ?? expr)
        Holo.setScreen(disp, px: (640, 128)) { x, s in
            x.setFillColor(UIColor(red: 30 / 255, green: 22 / 255, blue: 0, alpha: 0.85).cgColor); x.fill(CGRect(origin: .zero, size: s))
            x.setStrokeColor(UIColor(hex: 0xffd24d).cgColor); x.setLineWidth(4); x.stroke(CGRect(x: 2, y: 2, width: s.width - 4, height: s.height - 4))
            var fs: CGFloat = 52
            while Tex.width(text, Tex.font(fs, .bold, mono: true)) > s.width - 40 && fs > 18 { fs -= 2 }
            Tex.text(text, at: CGPoint(x: s.width - 24, y: 66), font: Tex.font(fs, .bold, mono: true), color: .white, align: .right)
        }
    }

    private func press(_ k: String) {
        switch k {
        case "C": expr = ""
        case "⌫": if !expr.isEmpty { expr.removeLast() }
        case "x²": expr += "²"
        case "=":
            if let r = Calc.evaluate(expr) {
                let rs = Calc.format(r)
                drawDisp("\(expr) = \(rs)")
                expr = rs
                let p = ctx.toStage(disp.position(relativeTo: nil))
                for _ in 0..<20 { ctx.particles.emit(p, randomDirection() * 0.2, 0x50ff90, life: 0.6, size: 0.01) }
            } else {
                drawDisp("Қате"); expr = ""
            }
            return
        default: expr += k
        }
        drawDisp(nil)
    }

    // ===== 3D график =====
    private func setGraphLabel() {
        gLabel?.removeFromParent()
        let l = Holo.label(FN[fi].n, size: 0.026)
        l.position.y = 0.26
        graph.addChild(l)
        gLabel = l
    }

    private func updGraph(_ t: Float) {
        let N = 40, S: Float = 0.4
        var pos: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = []
        pos.reserveCapacity((N + 1) * (N + 1))
        let f = FN[fi].f
        for i in 0...N { for j in 0...N {
            let px = -S / 2 + S * Float(j) / Float(N), pz = -S / 2 + S * Float(i) / Float(N)
            let x = px / (S / 2) * 1.6, y = pz / (S / 2) * 1.6
            let z = f(x, y, t) * 0.12
            pos.append(V(px, z, pz))
            uv.append(SIMD2(0.5, clampf((z / 0.12 + 1) / 2, 0, 1)))
        } }
        var nor = [SIMD3<Float>](repeating: V(0, 1, 0), count: pos.count)
        let row = N + 1
        for i in 0...N { for j in 0...N {
            let l = pos[i * row + max(0, j - 1)], r = pos[i * row + min(N, j + 1)]
            let d = pos[max(0, i - 1) * row + j], u = pos[min(N, i + 1) * row + j]
            let nn = simd_cross(u - d, r - l)
            nor[i * row + j] = simd_length(nn) > 0 ? simd_normalize(nn) : V(0, 1, 0)
        } }
        var idx: [UInt32] = []
        for i in 0..<N { for j in 0..<N {
            let a = UInt32(i * row + j), b = UInt32(i * row + j + 1), c = UInt32((i + 1) * row + j + 1), d = UInt32((i + 1) * row + j)
            idx.append(contentsOf: [a, c, b, a, d, c])
        } }
        surf.model?.mesh = MeshGen.build(pos, nor, uv, idx)
        // сирек тор сызықтары
        var segs: [(SIMD3<Float>, SIMD3<Float>)] = []
        for i in stride(from: 0, through: N, by: 4) {
            for j in 0..<N {
                segs.append((pos[i * row + j], pos[i * row + j + 1]))
                segs.append((pos[j * row + i], pos[(j + 1) * row + i]))
            }
        }
        wire.model?.mesh = MeshGen.segments(segs, r: 0.0005, sides: 3)
    }

    private func setView(_ v: String) {
        holder.isEnabled = v == "shapes"
        picker.isEnabled = v == "shapes"
        graph.isEnabled = v == "graph"
        if v == "graph" {
            ctx.info("3D функция графигі", "z = f(x, y) екі айнымалы функциясының графигі — кеңістіктегі бет. Түсі биіктікті көрсетеді: көк — төмен, қызыл — жоғары. Бетті түртсеңіз, келесі функцияға ауысады; шымшып айналдырыңыз.", graph)
        }
    }

    // ===== Ауада сызу =====
    private func rayPoint(_ o: SIMD3<Float>, _ d: SIMD3<Float>) -> SIMD3<Float> { ctx.toStage(o + d * drawDist) }

    private func rebuildStroke() {
        guard var s = stroke, s.pts.count >= 2 else { return }
        let m = MeshGen.tube(s.pts, r: 0.004, sides: 5, smooth: min(400, s.pts.count * 3))
        if let e = s.mesh { e.model?.mesh = m } else {
            let e = ModelEntity(mesh: m, materials: [basicMat(s.col)])
            draw.addChild(e)
            s.mesh = e
        }
        stroke = s
    }

    override func onEmptyPress(origin: SIMD3<Float>, dir: SIMD3<Float>) -> Bool {
        guard drawOn else { return false }
        drawDist = simd_distance(ctx.stage.position(relativeTo: nil), origin) * 0.85
        stroke = ([rayPoint(origin, dir)], strokeCol, nil)
        return true
    }

    override func onEmptyDrag(origin: SIMD3<Float>, dir: SIMD3<Float>) {
        guard stroke != nil else { return }
        let p = rayPoint(origin, dir)
        if simd_distance(p, stroke!.pts.last!) > 0.006 {
            stroke!.pts.append(p)
            frame += 1
            if frame % 2 == 0 { rebuildStroke() }
        }
    }

    override func onEmptyRelease() {
        if stroke != nil { rebuildStroke(); stroke = nil }
    }

    override func update(dt: Float, t: Float) {
        if cutOn, shape != nil {
            cutT += dt
            let y = cos(cutT * 0.8) * A * 0.6
            let wy = holder.convert(position: V(0, y, 0), to: nil).y
            applyClip(wy)
            cutQuad.position.y = y
        }
        if graph.isEnabled { updGraph(t) }
        for i in 0..<floaters.count {
            floaters[i].1 += dt * 0.08
            let (l, a, y) = floaters[i]
            l.position = V(cos(a) * 0.6, y + sin(t + Float(i)) * 0.03, sin(a) * 0.6)
        }
        if rnd() < 0.1 { ctx.soft.emit(V((rnd() - 0.5) * 1.2, 0, (rnd() - 0.5) * 1.2), V(0, 0.05, 0), 0xffd24d, life: 4, size: 0.01) }
        ctx.particles.update(dt); ctx.soft.update(dt)
    }
}

/// Қарапайым калькулятор талдағышы: + − × ÷, √, ², ондық бөлшек
enum Calc {
    static func evaluate(_ s: String) -> Double? {
        var chars = Array(s)
        var i = 0
        func peek() -> Character? { i < chars.count ? chars[i] : nil }
        func number() -> Double? {
            var t = ""
            while let c = peek(), c.isNumber || c == "." { t.append(c); i += 1 }
            return Double(t)
        }
        func factor() -> Double? {
            var v: Double
            if peek() == "√" { i += 1; guard let x = factor(), x >= 0 else { return nil }; v = x.squareRoot() }
            else if peek() == "−" { i += 1; guard let x = factor() else { return nil }; v = -x }
            else { guard let x = number() else { return nil }; v = x }
            while peek() == "²" { i += 1; v = v * v }
            return v
        }
        func term() -> Double? {
            guard var v = factor() else { return nil }
            while let c = peek(), c == "×" || c == "÷" {
                i += 1
                guard let r = factor() else { return nil }
                if c == "×" { v *= r } else { if r == 0 { return nil }; v /= r }
            }
            return v
        }
        func exprP() -> Double? {
            guard var v = term() else { return nil }
            while let c = peek(), c == "+" || c == "−" {
                i += 1
                guard let r = term() else { return nil }
                v = c == "+" ? v + r : v - r
            }
            return v
        }
        chars = chars.filter { $0 != " " }
        guard let v = exprP(), i == chars.count, v.isFinite else { return nil }
        return v
    }

    static func format(_ v: Double) -> String {
        let r = (v * 1e8).rounded() / 1e8
        if r == r.rounded() && abs(r) < 1e15 { return String(Int64(r)) }
        return String(r)
    }
}
