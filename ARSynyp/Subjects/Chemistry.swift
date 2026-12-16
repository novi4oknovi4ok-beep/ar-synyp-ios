import RealityKit
import UIKit
import simd

// ХИМИЯ: виртуалды зертхана — реактивтер, ұстау, құю, араластыру, реакциялар (сайттағы chemistry.js)

private struct Reagent { let f: String; let n: String; let c: UInt32; let a: Float; var solid = false; let info: String }

private let R: [String: Reagent] = [
    "H2O": Reagent(f: "H₂O", n: "Су", c: 0x9fd8ff, a: 0.25, info: "Ең әмбебап еріткіш. Көптеген реакциялар судағы ерітіндіде жүреді."),
    "HCl": Reagent(f: "HCl", n: "Тұз қышқылы", c: 0xe8fff0, a: 0.25, info: "Күшті қышқыл. Асқазан сөлінде де бар. Терімен жанасуы қауіпті — нағыз зертханада қолғап киіңіз!"),
    "NaOH": Reagent(f: "NaOH", n: "Натрий гидроксиді", c: 0xf4f4ff, a: 0.25, info: "Күшті сілті (күйдіргіш натр). Сабын жасауға қолданылады. Фенолфталеинді таңқурай түске бояйды."),
    "PHPH": Reagent(f: "Фенолфт.", n: "Фенолфталеин", c: 0xffffff, a: 0.2, info: "Индикатор: қышқылды және бейтарап ортада түссіз, сілтілі ортада таңқурай (күлгін-қызғылт) түске боялады."),
    "CuSO4": Reagent(f: "CuSO₄", n: "Мыс сульфаты", c: 0x1e8cff, a: 0.7, info: "Көгілдір түсті тұз ерітіндісі. Сілтімен әрекеттесіп, көк тұнба Cu(OH)₂ түзеді."),
    "H2O2": Reagent(f: "H₂O₂", n: "Сутек асқын тотығы", c: 0xdff7ff, a: 0.25, info: "Оңай ыдырайтын зат. Катализатор (KI) қосса, оттегін тез бөліп шығарады — «піл тіс пастасы» тәжірибесі!"),
    "KI": Reagent(f: "KI", n: "Калий йодиді", c: 0xfff3b0, a: 0.4, info: "H₂O₂ ыдырауын жылдамдататын катализатор. Өзі реакцияда жұмсалмайды."),
    "AgNO3": Reagent(f: "AgNO₃", n: "Күміс нитраты", c: 0xf0f0f0, a: 0.25, info: "Хлорид иондарын анықтайтын реактив: ақ ірімшік тәрізді AgCl тұнбасын түзеді."),
    "NaCl": Reagent(f: "NaCl", n: "Ас тұзы ерітіндісі", c: 0xeaf6ff, a: 0.25, info: "Натрий хлориді — күнделікті ас тұзы. Судағы ерітіндісінде Na⁺ және Cl⁻ иондары бар."),
    "NaHCO3": Reagent(f: "NaHCO₃", n: "Ас содасы", c: 0xffffff, a: 0.35, info: "Натрий гидрокарбонаты. Қышқылмен әрекеттескенде көмірқышқыл газы CO₂ бөлінеді — көпіршіктер!"),
    "CH3COOH": Reagent(f: "CH₃COOH", n: "Сірке қышқылы", c: 0xfff8e0, a: 0.25, info: "Әлсіз органикалық қышқыл. Тағам сіркесі — оның 9%-дық ерітіндісі."),
    "Na": Reagent(f: "Na", n: "Натрий металы", c: 0xc8c8c8, a: 1, solid: true, info: "Өте белсенді сілтілік металл. Сумен қатты әрекеттесіп, сутек бөледі және жалындайды. Керосин астында сақталады!"),
]
private let KEYS = ["H2O", "HCl", "NaOH", "PHPH", "CuSO4", "H2O2", "KI", "AgNO3", "NaCl", "NaHCO3", "CH3COOH", "Na"]

private func rgbOf(_ hex: UInt32) -> SIMD3<Float> {
    SIMD3(Float((hex >> 16) & 0xff) / 255, Float((hex >> 8) & 0xff) / 255, Float(hex & 0xff) / 255)
}
private func colorOfRGB(_ c: SIMD3<Float>) -> UIColor { UIColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1) }

@MainActor
private final class Vessel {
    let kind: String
    let r: Float, h: Float, cap: Float
    var contents: [String: Float] = [:]
    var done = Set<String>()
    var foam: Float = 0, na: Float = 0, fizz: Float = 0, heat: Float = 0
    var precip: (c: UInt32, t: Float)? = nil
    var precipMesh: ModelEntity? = nil
    let group = Entity()
    let profile: [SIMD2<Float>]
    let liquid: ModelEntity
    var liqColor = rgbOf(0x9fd8ff)
    var liqOpacity: Float = 0.6
    var level: Float = 0
    var meshLevel: Float = -1
    var solidPiece: ModelEntity? = nil
    var name = ""
    var reagent: String? = nil
    var held = false
    var pourT: Float = 0
    // шайқау және толқын
    var lastN = SIMD3<Float>(0, 1, 0)
    var waveAmp: Float = 0
    var wavePh: Float = 0
    var waveDir = SIMD2<Float>(1, 0)
    var sampleT: Float = 0
    var lastSample: SIMD3<Float>? = nil
    var lastV = SIMD3<Float>(0, 0, 0)
    var strokes: [Float] = []
    var shakeMixed = false
    var pouring = false
    var pink = false
    var lastEq: String? = nil

    init(kind: String, r: Float, h: Float, cap: Float) {
        self.kind = kind; self.r = r; self.h = h; self.cap = cap
        profile = kind == "flask"
            ? [SIMD2(0, 0), SIMD2(r, 0), SIMD2(r, 0.01), SIMD2(r * 0.34, h * 0.72), SIMD2(r * 0.34, h), SIMD2(r * 0.42, h + 0.004)]
            : [SIMD2(0, 0), SIMD2(r, 0), SIMD2(r, h), SIMD2(r * 1.1, h + 0.006)]
        let glass = ModelEntity(mesh: MeshGen.lathe(profile, segments: 32), materials: [glassMat()])
        let top = profile[profile.count - 1]
        let rim = ModelEntity(mesh: MeshGen.torusArc(R: top.x, r: 0.0018, tubular: 32, radial: 6), materials: [basicMat(0xd8f6ff, 0.7)])
        rim.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0)); rim.position.y = top.y
        liquid = ModelEntity(mesh: MeshGen.cylinder(r: 0.01, h: 0.001, segments: 24), materials: [stdMat(0x9fd8ff, opacity: 0.6, doubleSided: true)])
        liquid.name = "dyn-liquid"
        group.add(liquid, glass, rim)
        for i in 1...4 {
            let y = (h * 0.8 * Float(i)) / 4
            let m = ModelEntity(mesh: .generatePlane(width: 0.012, height: 0.0015), materials: [basicMat(0xffffff, 0.6)])
            m.position = V(0, y * (kind == "flask" ? 0.8 : 1), radiusAt(y) + 0.001)
            group.addChild(m)
        }
    }

    func radiusAt(_ y: Float) -> Float {
        let p = profile
        for i in 1..<p.count where y <= p[i].y || i == p.count - 1 {
            let a = p[i - 1], b = p[i]
            let t: Float = b.y == a.y ? 1 : min(1, max(0, (y - a.y) / (b.y - a.y)))
            return a.x + (b.x - a.x) * t
        }
        return p[p.count - 1].x
    }
    func total() -> Float { contents.values.reduce(0, +) }
    func has(_ k: String, _ m: Float = 0.02) -> Bool { (contents[k] ?? 0) > m }
    func add(_ k: String, _ v: Float) { contents[k, default: 0] += v }
    func take(_ v: Float) -> [String: Float] {
        let t = total()
        guard t > 0 else { return [:] }
        let f = min(1, v / t)
        var out: [String: Float] = [:]
        for (k, val) in contents {
            out[k] = val * f
            contents[k] = val - val * f
            if contents[k]! < 1e-4 { contents[k] = nil }
        }
        return out
    }
    func mouthLocal() -> SIMD3<Float> { V(0, h + 0.004, 0) }

    /// Әлемдік «жоғары» бағыт ыдыстың жергілікті координатасында
    func localUp() -> SIMD3<Float> {
        simd_normalize(group.orientation(relativeTo: nil).inverse.act(SIMD3<Float>(0, 1, 0)))
    }

    /// Сұйықтық мэші: беті әрқашан көлденең (әлемге қатысты), толқуы мүмкін
    func liquidMesh(n: SIMD3<Float>, lv: Float, t: Float) -> MeshResource {
        let N = 28, K = 4
        let ny = max(n.y, 0.25)
        let rTop = max(0.001, radiusAt(lv) * 0.93)
        func plane(_ x: Float, _ z: Float) -> Float { lv - (n.x * x + n.z * z) / ny }
        func wave(_ x: Float, _ z: Float) -> Float { waveAmp * sin((x * waveDir.x + z * waveDir.y) / rTop * 2.2 + wavePh) }
        func clampY(_ y: Float) -> Float { min(max(y, 0.0006), h * 0.98) }
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        // қабырға
        var tops: [Float] = []
        for j in 0...N {
            let a = Float(j) / Float(N) * 2 * .pi
            let sx = sin(a), cz = cos(a)
            let ht = clampY(plane(rTop * sx, rTop * cz) + wave(rTop * sx, rTop * cz))
            tops.append(ht)
            for k in 0...K {
                let y = ht * Float(k) / Float(K)
                let r = radiusAt(y) * 0.93
                pos.append(SIMD3(r * sx, y, r * cz)); nor.append(SIMD3(sx, 0, cz)); uv.append(SIMD2(Float(j) / Float(N), Float(k) / Float(K)))
            }
        }
        let row = UInt32(K + 1)
        for j in 0..<UInt32(N) { for k in 0..<UInt32(K) {
            let a = j * row + k, b = (j + 1) * row + k
            idx.append(contentsOf: [a, b, b + 1, a, b + 1, a + 1])
        } }
        // бет (ортадан 3 шеңбер)
        let nn = simd_normalize(SIMD3(n.x, ny, n.z))
        let c0 = UInt32(pos.count)
        pos.append(SIMD3(0, clampY(plane(0, 0) + wave(0, 0)), 0)); nor.append(nn); uv.append(SIMD2(0.5, 0.5))
        let M = 3
        for m in 1...M {
            let f = Float(m) / Float(M)
            for j in 0...N {
                let a = Float(j) / Float(N) * 2 * .pi
                let rr = radiusAt(tops[j]) * 0.93 * f
                let x = rr * sin(a), z = rr * cos(a)
                let y = m == M ? tops[j] : clampY(plane(x, z) + wave(x, z))
                pos.append(SIMD3(x, y, z)); nor.append(nn); uv.append(SIMD2(0.5, 0.5))
            }
        }
        let rw = UInt32(N + 1)
        for j in 0..<UInt32(N) { idx.append(contentsOf: [c0, c0 + 1 + j + 1, c0 + 1 + j]) }
        for m in 0..<UInt32(M - 1) {
            let r0 = c0 + 1 + m * rw, r1 = r0 + rw
            for j in 0..<UInt32(N) { idx.append(contentsOf: [r0 + j, r0 + j + 1, r1 + j + 1, r0 + j, r1 + j + 1, r1 + j]) }
        }
        // түбі
        let b0 = UInt32(pos.count)
        pos.append(SIMD3(0, 0.0006, 0)); nor.append(SIMD3(0, -1, 0)); uv.append(SIMD2(0.5, 0.5))
        let rb = radiusAt(0) * 0.93
        for j in 0...N {
            let a = Float(j) / Float(N) * 2 * .pi
            pos.append(SIMD3(rb * sin(a), 0.0006, rb * cos(a))); nor.append(SIMD3(0, -1, 0)); uv.append(SIMD2(0.5, 0.5))
        }
        for j in 0..<UInt32(N) { idx.append(contentsOf: [b0, b0 + 1 + j, b0 + 1 + j + 1]) }
        return MeshGen.build(pos, nor, uv, idx)
    }

    func updateLiquid(_ ov: (c: UInt32, a: Float)?, t: Float) {
        let liq = contents.filter { !(R[$0.key]?.solid ?? false) }
        let vol = liq.values.reduce(0, +)
        let lv = min(h * 0.9, (vol / cap) * h * 0.85)
        level = lv
        let n = localUp()
        if abs(lv - meshLevel) > 0.0006 || simd_distance(n, lastN) > 0.004 || waveAmp > 0.0003 {
            meshLevel = lv; lastN = n
            liquid.model?.mesh = liquidMesh(n: n, lv: max(0.0008, lv), t: t)
            liquid.position.y = 0.001
        }
        liquid.isEnabled = vol > 0.005
        var col = SIMD3<Float>(0, 0, 0)
        var alpha: Float = 0
        for (k, v) in liq { col += rgbOf(R[k]!.c) * v; alpha += R[k]!.a * v }
        if vol > 0 { col /= vol; alpha /= vol }
        if let o = ov { col = rgbOf(o.c); alpha = o.a }
        let newC = lerp3(liqColor, col, 0.15)
        let newO = liqOpacity + (min(0.92, 0.3 + alpha) - liqOpacity) * 0.15
        if simd_distance(newC, liqColor) > 0.002 || abs(newO - liqOpacity) > 0.002 || heat > 0 {
            liqColor = newC; liqOpacity = newO
            let em = heat > 0 ? UIColor(hex: 0x552200) : colorOfRGB(liqColor * 0.18)
            var m = Mat.pbr(colorOfRGB(liqColor), rough: 0.15, metal: 0, emit: em, emitI: 1, opacity: liqOpacity)
            m.faceCulling = .none
            liquid.model?.materials = [m]
        }
    }
}

@MainActor
final class Chemistry: SubjectInstance {
    static let def = SubjectDef(id: "chem", name: "Химия", icon: "⚗️", tagline: "Реактивтер · Реакциялар", color: 0xff8a3d,
                                hint: "Сөреден реактив алыңыз → колбаны ұстап, қолды бұрып құйыңыз, шайқап араластырыңыз") { Chemistry(ctx: $0) }

    private var vessels: [Vessel] = []
    private var spawned: [Vessel] = []
    private var heatOn = false
    private var stirT: Float = 0
    private var coil: ModelEntity!
    private var beaker: Vessel!
    private var rod: ModelEntity!
    private var mols: [(Entity, Float)] = []
    private var slotI = 0
    private var acc: Float = 0
    private let slots: [SIMD3<Float>] = [V(0.15, 0, 0.1), V(0.2, 0, -0.04), V(0.1, 0, 0.2), V(-0.02, 0, 0.21), V(0.24, 0, 0.1), V(0.17, 0, -0.16)]

    override init(ctx: Ctx) {
        super.init(ctx: ctx)
        let stage = ctx.stage
        // үстел беті
        let tray = mesh(MeshGen.cylinder(r: 0.34, h: 0.008, segments: 64), stdMat(0x1a2630, rough: 0.3, metal: 0.4, opacity: 0.55))
        tray.position.y = -0.004
        stage.addChild(tray)
        // қыздырғыш тақта
        let pb = mesh(MeshGen.frustum(r1: 0.075, r2: 0.07, h: 0.018, segments: 32), stdMat(0x333a40, metal: 0.6))
        coil = mesh(MeshGen.torusArc(R: 0.045, r: 0.004, tubular: 40, radial: 6), stdMat(0x441111))
        coil.name = "dyn-coil"
        coil.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0)); coil.position.y = 0.0095
        let plate = Make.group([pb, coil]).at(0, 0.009, 0)
        stage.addChild(plate)

        beaker = makeVessel("beaker", r: 0.055, h: 0.12, cap: 3, pos: V(0, 0.018, 0), name: "Үлкен стақан")
        _ = makeVessel("flask", r: 0.05, h: 0.13, cap: 2, pos: V(-0.15, 0, 0.1), name: "Колба")
        beaker.add("H2O", 0.8)
        let lbl = Holo.label("Үлкен стақан", size: 0.022)
        lbl.position = V(0, 0.16, 0)
        beaker.group.addChild(lbl)

        // реактив сөресі (голограммалы мәзір)
        let shelf = Entity()
        shelf.position = V(-0.4, 0.02, -0.02)
        shelf.orientation = simd_quatf(angle: 0.6, axis: SIMD3(0, 1, 0))
        stage.addChild(shelf)
        let head = Holo.label("🧪 Реактивтер", size: 0.03)
        head.position = V(0, 0.47, 0)
        shelf.addChild(head)
        for (i, k) in KEYS.enumerated() {
            let r = R[k]!
            let col = i % 3, row = i / 3
            let bcol: UInt32 = UIColor(hex: r.c).hslSaturation < 0.2 ? 0x5ff0ff : r.c
            var b: ModelEntity!
            b = Holo.button(label: r.f, sub: r.n, w: 0.12, h: 0.075, color: UIColor(hex: bcol)) { [weak self] in self?.spawn(k, b) }
            b.position = V(Float(col - 1) * 0.128, 0.4 - Float(row) * 0.085, 0)
            shelf.addChild(b)
        }

        ctx.setSubMenu([
            MenuItem(icon: "🥄", label: "Араластыру") { [weak self] in
                guard let self else { return }
                self.stirT = 2.5; self.react(self.beaker); self.ctx.toast("Шыны таяқшамен араластырылуда…")
            },
            MenuItem(icon: "🔥", label: "Қыздыру") { [weak self] in
                guard let self else { return }
                self.heatOn.toggle()
                self.ctx.toast(self.heatOn ? "Қыздырғыш қосылды — стақанды тақтаға қойыңыз" : "Қыздырғыш сөндірілді")
            },
            MenuItem(icon: "📖", label: "Тәжірибелер") { [weak self] in
                self?.ctx.info("Не істеп көруге болады?", "1) H₂O₂ + KI → «піл тіс пастасы» 🐘\n2) NaOH + фенолфталеин → таңқурай түс, кейін HCl → түссіз\n3) CuSO₄ + NaOH → көк тұнба\n4) AgNO₃ + NaCl → ақ тұнба\n5) Сода + сірке қышқылы → CO₂ көпіршіктері\n6) Na металын суға салу → жалын! 🔥\n\nКолбаны шымшып ұстап, қолыңызды бұрсаңыз — колба қисайып, сұйықтық төгіледі: стақанға түссе — құйылады, үстелге түссе — шалшық болады. Колбаны тез шайқасаңыз — ерітінді араласады.", nil)
            },
            MenuItem(icon: "🧹", label: "Тазалау") { [weak self] in self?.cleanAll() },
        ])

        // шыны таяқша
        rod = mesh(MeshGen.cylinder(r: 0.003, h: 0.18, segments: 8), glassMat(0xffffff, 0.6))
        rod.isEnabled = false
        stage.addChild(rod)

        // орта: жоғары көтерілетін молекулалар
        for i in 0..<8 {
            let fi = Float(i)
            let m = Entity()
            m.addChild(mesh(MeshGen.torusArc(R: 0.03, r: 0.0015, tubular: 6, radial: 4), holoMat(0xff9a4d, 0.5)))
            for j in 0..<6 {
                let a = sphere(0.004, holoMat(j % 2 == 1 ? 0xffffff : 0xff9a4d, 0.8))
                a.position = V(cos(Float(j) * .pi / 3) * 0.03, sin(Float(j) * .pi / 3) * 0.03, 0)
                m.addChild(a)
            }
            m.position = V(cos(fi * 0.8) * 0.55, rnd() * 0.8, sin(fi * 0.8) * 0.55 - 0.1)
            stage.addChild(m)
            mols.append((m, 0.03 + rnd() * 0.03))
        }
    }

    private func makeVessel(_ kind: String, r: Float, h: Float, cap: Float, pos: SIMD3<Float>, name: String) -> Vessel {
        let v = Vessel(kind: kind, r: r, h: h, cap: cap)
        v.group.position = pos
        v.name = name
        ctx.stage.addChild(v.group)
        let b = v.group.interactive(grab: true)
        b.rollGain = 1.6          // қолды бұрсаңыз — ыдыс қисаяды (құю)
        b.onGrab = { [weak v] in v?.held = true; v?.strokes = []; v?.lastSample = nil }
        b.onRelease = { [weak self, weak v] in
            guard let self, let v else { return }
            v.held = false
            // үстелге «түседі»
            let g = v.group
            let from = g.position
            var to = from
            to.y = abs(from.x) < 0.07 && abs(from.z) < 0.07 ? 0.018 : 0
            let hd = hypot(to.x, to.z)
            if hd > 0.36 { to.x *= 0.3 / hd; to.z *= 0.3 / hd; to.y = 0 }
            // басқа ыдыстың ішіне түсіп кетпеу үшін жанына ысыру
            for _ in 0..<3 {
                for o in self.vessels where o !== v {
                    let op = o.group.position
                    let dx = to.x - op.x, dz = to.z - op.z
                    let d = hypot(dx, dz), need = v.r + o.r + 0.012
                    if d < need {
                        let a = d > 1e-4 ? atan2(dz, dx) : rnd() * 6.28
                        to.x = op.x + cos(a) * need; to.z = op.z + sin(a) * need; to.y = 0
                    }
                }
            }
            let fq = g.orientation
            self.ctx.tweens.add(0.35) { e, _ in g.position = lerp3(from, to, e); g.orientation = simd_slerp(fq, qIdentity, e) }
        }
        b.onTap = { [weak self, weak v] in if let v { self?.describe(v) } }
        vessels.append(v)
        return v
    }

    private func describe(_ v: Vessel) {
        if let k = v.reagent, let r = R[k] { ctx.info("\(r.f) — \(r.n)", r.info, v.group); return }
        let ks = KEYS.filter { (v.contents[$0] ?? 0) > 0.01 }
        let txt = ks.isEmpty ? "Бос ыдыс. Реактив құйыңыз." :
            "Ішінде: " + ks.map { "\(R[$0]!.f) (\(R[$0]!.n))" }.joined(separator: ", ") + (v.lastEq.map { "\n\nСоңғы реакция:\n" + $0 } ?? "")
        ctx.info(v.name, txt, v.group)
    }

    private func spawn(_ k: String, _ btn: Entity) {
        let r = R[k]!
        let v = r.solid ? makeVessel("beaker", r: 0.025, h: 0.05, cap: 0.5, pos: .zero, name: r.n)
                        : makeVessel("flask", r: 0.032, h: 0.095, cap: 1, pos: .zero, name: r.n)
        v.reagent = k
        v.add(k, r.solid ? 0.25 : 0.8)
        if r.solid {
            let piece = box(0.016, 0.012, 0.014, stdMat(0xd0d0d0, rough: 0.25, metal: 0.9))
            piece.position.y = 0.008
            v.group.addChild(piece)
            v.solidPiece = piece
        }
        let lb = Holo.label(r.f, size: 0.018)
        lb.position = V(0, v.h + 0.03, 0)
        v.group.addChild(lb)
        v.group.generateCollisionShapes(recursive: true)
        let start = ctx.toStage(btn.position(relativeTo: nil))
        v.group.position = start
        v.group.scale = SIMD3(repeating: 0.01)
        var to = slots[slotI % slots.count]
        slotI += 1
        for s in spawned where simd_distance(s.group.position, to) < 0.05 { to.x += 0.06 }
        let g = v.group
        ctx.tweens.add(0.8) { e, _ in
            var p = lerp3(start, to, e)
            p.y += sin(e * .pi) * 0.12
            g.position = p
            g.scale = SIMD3(repeating: max(0.01, e))
        }
        spawned.append(v)
        Sfx.whoosh()
        let pc: UInt32 = r.c == 0xffffff ? 0x5ff0ff : r.c
        for _ in 0..<25 { ctx.particles.emit(start, V((rnd() - 0.5) * 0.3, rnd() * 0.2, (rnd() - 0.5) * 0.3), pc, life: 0.8, size: 0.012) }
        if spawned.count > 6 {
            let old = spawned.removeFirst()
            old.group.removeFromParent()
            vessels.removeAll { $0 === old }
        }
        ctx.toast("\(r.f) әкелінді. Колбаны шымшып ұстап, стақанның үстіне апарыңыз")
    }

    private func cleanAll() {
        for v in spawned { v.group.removeFromParent(); vessels.removeAll { $0 === v } }
        spawned.removeAll()
        for v in vessels {
            v.contents = [:]; v.done.removeAll(); v.foam = 0; v.na = 0; v.fizz = 0; v.heat = 0; v.precip = nil
            v.precipMesh?.removeFromParent(); v.precipMesh = nil
            v.pink = false; v.lastEq = nil
        }
        for pd in puddles { pd.e.removeFromParent() }
        puddles.removeAll()
        beaker.add("H2O", 0.8)
        ctx.particles.clear(); ctx.soft.clear(); ctx.hideInfo()
        ctx.toast("Зертхана тазартылды")
    }

    // ---- реакциялар ----
    private func react(_ v: Vessel) {
        let has = { (k: String) in v.has(k) }
        func fire(_ id: String, _ title: String, _ eq: String, _ fx: (() -> Void)? = nil) {
            if v.done.contains(id) { return }
            v.done.insert(id); v.lastEq = eq
            ctx.info(title, eq, v.group); Sfx.ok(); fx?()
        }
        if has("H2O2") && has("KI") { fire("foam", "🐘 «Піл тіс пастасы»!", "2H₂O₂ → 2H₂O + O₂↑\nKI — катализатор. Оттегі көп мөлшерде тез бөлініп, көбікті жоғары итереді. Реакция экзотермиялық — ыдыс қызады.") { v.foam = 7 } }
        if has("Na") && (has("H2O") || has("NaCl") || has("CuSO4")) { fire("na", "🔥 Натрий + су", "2Na + 2H₂O → 2NaOH + H₂↑\nНатрий су бетінде жүгіріп, сутек бөледі, жылу әсерінен сутек жанады. Ерітінді сілтілі болады — фенолфталеин қосып көріңіз!") { v.na = 5 } }
        if has("CuSO4") && has("NaOH") { fire("cu", "🔵 Көк тұнба", "CuSO₄ + 2NaOH → Cu(OH)₂↓ + Na₂SO₄\nМыс(II) гидроксидінің көк тұнбасы түзіледі. Бұл — алмасу реакциясы.") { v.precip = (0x2a6cff, 6) } }
        if has("AgNO3") && (has("NaCl") || has("HCl")) { fire("ag", "⚪ Ақ тұнба", (has("NaCl") ? "AgNO₃ + NaCl → AgCl↓ + NaNO₃" : "AgNO₃ + HCl → AgCl↓ + HNO₃") + "\nКүміс хлоридінің ақ, ірімшік тәрізді тұнбасы. Хлорид иондарына сапалық реакция.") { v.precip = (0xffffff, 6) } }
        if has("NaHCO3") && (has("CH3COOH") || has("HCl")) { fire("co2", "🫧 Көмірқышқыл газы", (has("HCl") ? "NaHCO₃ + HCl → NaCl + H₂O + CO₂↑" : "NaHCO₃ + CH₃COOH → CH₃COONa + H₂O + CO₂↑") + "\nГаз көпіршіктері бөлінеді — сода «сөнеді».") { v.fizz = 6 } }
        if has("HCl") && has("NaOH") { fire("neut", "🌡️ Бейтараптану", "HCl + NaOH → NaCl + H₂O\nҚышқыл мен сілті бірін-бірі бейтараптайды, тұз бен су түзіледі, жылу бөлінеді.") { v.heat = 3 } }
        let acid = (v.contents["HCl"] ?? 0) + (v.contents["CH3COOH"] ?? 0) * 0.6
        let base = v.contents["NaOH"] ?? 0
        let pink = has("PHPH") && base > acid + 0.02
        if pink && !v.pink {
            v.pink = true
            fire("pink\(v.done.count)", "💗 Индикатор өзгерді", "Фенолфталеин сілтілі ортада таңқурай түске боялды.\npH > 8,2. Енді қышқыл (HCl) қосып, түсін жойып көріңіз!")
        }
        if !pink && v.pink {
            v.pink = false
            fire("unpink\(v.done.count)", "🤍 Түс жоғалды", "Орта бейтарап/қышқыл болды — фенолфталеин қайтадан түссіз.\nHCl + NaOH → NaCl + H₂O")
        }
    }

    private func colorOf(_ v: Vessel) -> (c: UInt32, a: Float)? {
        if v.pink { return (0xff1f8f, 0.75) }
        if v.done.contains("cu") { return (0x5aa0ff, 0.7) }
        if v.done.contains("ag") { return (0xf2f2f2, 0.85) }
        if v.done.contains("foam") { return (0xffc94d, 0.75) }
        return nil
    }

    // ---- құю: ыдыстың нақты қисаюына байланысты, сұйықтық кез келген жерге төгіледі ----
    private func pourLogic(_ v: Vessel, _ dt: Float) {
        let n = v.localUp()
        let tiltA = acos(clampf(n.y, -1, 1))
        let rimR = v.radiusAt(v.h)
        let solid = v.reagent.flatMap { R[$0]?.solid } ?? false
        let thr: Float = solid ? 1.25 : atan2(max(0.002, v.h - v.level), rimR)
        guard v.total() > 0.001, tiltA > thr else {
            if v.pouring { v.pouring = false }
            return
        }
        // ең төмен ернеу нүктесі (ыдыстың ауызы)
        var dl = SIMD2<Float>(-n.x, -n.z)
        dl = simd_length(dl) > 1e-4 ? simd_normalize(dl) : SIMD2(1, 0)
        let mouthL = V(rimR * dl.x, v.h + 0.004, rimR * dl.y)
        let mouth = v.group.convert(position: mouthL, to: ctx.stage)
        let outW = ctx.stage.convert(direction: v.group.convert(direction: V(dl.x, 0, dl.y), to: nil), from: nil)
        var outH = SIMD2<Float>(outW.x, outW.z)
        outH = simd_length(outH) > 1e-4 ? simd_normalize(outH) : SIMD2(1, 0)
        let rate = clampf((tiltA - thr) / 0.6, 0.15, 1) * (solid ? 2 : 0.6)
        let got = v.take(min(v.total(), dt * rate))
        if let sp = v.solidPiece, v.total() < 0.01 { sp.isEnabled = false }
        // ағын қай жерге түседі
        var land = SIMD2<Float>(mouth.x, mouth.z) + outH * 0.015
        var target: Vessel? = nil
        for o in vessels where o !== v {
            let op = o.group.position
            let open = o.radiusAt(o.h) * 0.95
            if o.localUp().y > 0.85 && hypot(land.x - op.x, land.y - op.z) < open && mouth.y > op.y + o.h * 0.6 { target = o; break }
        }
        let key = v.reagent ?? got.keys.first ?? "H2O"
        var col = UIColor(hex: R[key]?.c ?? 0x9fd8ff)
        if col.hslSaturation < 0.15 { col = UIColor(hex: 0xbfe8ff) }
        for _ in 0..<3 {
            ctx.particles.emit(mouth, V(outH.x * 0.12 + (rnd() - 0.5) * 0.02, -0.05, outH.y * 0.12 + (rnd() - 0.5) * 0.02), col, life: 0.6, size: 0.011, gravity: 1.6)
        }
        if rnd() < 0.12 { Sfx.click() }
        if let tg = target {
            for (k, val) in got { tg.add(k, val) }
            tg.waveAmp = max(tg.waveAmp, 0.003)
            react(tg)
        } else {
            // үстелге төгілді: шалшық
            if hypot(land.x, land.y) > 0.33 { land *= 0.33 / hypot(land.x, land.y) }
            spill(land, got.values.reduce(0, +), col, solid: solid)
            if !v.pouring { ctx.toast(solid ? "Натрий үстелге түсіп кетті!" : "🫗 Сұйықтық үстелге төгілді!") }
        }
        v.pouring = true
    }

    private var puddles: [(e: ModelEntity, p: SIMD2<Float>, vol: Float)] = []
    private func spill(_ at: SIMD2<Float>, _ vol: Float, _ col: UIColor, solid: Bool) {
        guard vol > 0, !solid else { return }
        if let i = puddles.firstIndex(where: { simd_distance($0.p, at) < 0.04 }) {
            puddles[i].vol += vol
            let r = min(0.09, 0.015 + sqrt(puddles[i].vol) * 0.08)
            puddles[i].e.scale = SIMD3(r, 1, r)
            return
        }
        let e = ModelEntity(mesh: MeshGen.ring(inner: 0, outer: 1, segments: 28), materials: [Mat.pbr(col, rough: 0.1, metal: 0, opacity: 0.55)])
        e.position = V(at.x, 0.0015, at.y)
        let r = 0.015 + sqrt(vol) * 0.08
        e.scale = SIMD3(r, 1, r)
        ctx.stage.addChild(e)
        puddles.append((e, at, vol))
        if puddles.count > 12 { puddles.removeFirst().e.removeFromParent() }
    }

    // ---- шайқау: қолмен тез алға-артқа қозғау ----
    private func shakeLogic(_ v: Vessel, _ dt: Float, _ t: Float) {
        v.wavePh += dt * 9
        v.waveAmp *= exp(-dt * 1.6)
        if v.waveAmp < 0.0002 { v.waveAmp = 0 }
        guard v.held else { v.lastSample = nil; v.strokes.removeAll(); v.shakeMixed = false; return }
        v.sampleT += dt
        guard v.sampleT >= 0.1 else { return }
        let p = v.group.position(relativeTo: nil)
        defer { v.lastSample = p; v.sampleT = 0 }
        guard let last = v.lastSample else { return }
        let vel = (p - last) / v.sampleT
        let sp = simd_length(vel)
        // қозғалғанда сұйықтық шайқалады
        if sp > 0.25 {
            let lv = v.group.convert(direction: vel, from: nil)
            let d = SIMD2<Float>(lv.x, lv.z)
            if simd_length(d) > 1e-4 { v.waveDir = simd_normalize(d) }
            v.waveAmp = min(v.h * 0.12, max(v.waveAmp, 0.002 + sp * 0.004))
        }
        if sp > 0.25 && simd_length(v.lastV) > 0.25 && simd_dot(vel, v.lastV) < 0 { v.strokes.append(t) }
        v.lastV = vel
        v.strokes.removeAll { t - $0 > 1.2 }
        if v.strokes.isEmpty { v.shakeMixed = false }
        if v.strokes.count >= 3 && !v.shakeMixed && v.total() > 0.01 {
            v.shakeMixed = true
            v.waveAmp = v.h * 0.12
            let liquidOnly = v.contents.keys.filter { !(R[$0]?.solid ?? false) }
            if liquidOnly.count > 1 || v.reagent == nil {
                ctx.toast("🔄 Шайқалды — ерітінді араласты")
                react(v)
            } else {
                ctx.toast("🔄 Шайқалуда…")
            }
            let top = v.group.convert(position: V(0, v.level, 0), to: ctx.stage)
            for _ in 0..<12 { ctx.particles.emit(top, V((rnd() - 0.5) * 0.1, 0.05 + rnd() * 0.08, (rnd() - 0.5) * 0.1), 0xdff4ff, life: 0.6, size: 0.007) }
        }
    }

    override func update(dt: Float, t: Float) {
        acc += dt
        let P = ctx.particles, S = ctx.soft
        for v in vessels {
            shakeLogic(v, dt, t)
            pourLogic(v, dt)
            v.updateLiquid(colorOf(v), t: t)
            let p = v.group.position
            let top = p.y + v.level
            // әсерлер
            if v.foam > 0 {
                v.foam -= dt
                for _ in 0..<6 {
                    S.emit(V(p.x + (rnd() - 0.5) * v.r, p.y + v.h, p.z + (rnd() - 0.5) * v.r), V((rnd() - 0.5) * 0.12, 0.35 + rnd() * 0.35, (rnd() - 0.5) * 0.12),
                           UIColor.hsl(0.13, 0.9, CGFloat(0.7 + Float(Int(rnd() * 3)) * 0.1)), life: 2.5, size: 0.04 + rnd() * 0.03, gravity: 0.25, drag: 1.2)
                }
            }
            if v.na > 0 {
                v.na -= dt
                let a = t * 6, sx = p.x + cos(a) * v.r * 0.5, sz = p.z + sin(a * 1.3) * v.r * 0.5
                for _ in 0..<5 { P.emit(V(sx, top, sz), V((rnd() - 0.5) * 0.4, 0.2 + rnd() * 0.5, (rnd() - 0.5) * 0.4), rnd() < 0.5 ? 0xffa020 : 0xffe060, life: 0.6, size: 0.014, gravity: 0.8) }
                if rnd() < 0.3 { Sfx.zap() }
                if v.na <= 0 { v.contents["NaOH", default: 0] += (v.contents["Na"] ?? 0) + 0.2; v.contents["Na"] = nil; react(v) }
            }
            if v.fizz > 0 {
                v.fizz -= dt
                for _ in 0..<3 { P.emit(V(p.x + (rnd() - 0.5) * v.r * 1.4, p.y + 0.005, p.z + (rnd() - 0.5) * v.r * 1.4), V(0, 0.12 + rnd() * 0.1, 0), 0xffffff, life: max(0.1, v.level / 0.15), size: 0.007) }
            }
            if var pr = v.precip, pr.t > 0 {
                pr.t -= dt
                v.precip = pr
                for _ in 0..<2 { S.emit(V(p.x + (rnd() - 0.5) * v.r * 1.4, top - 0.005, p.z + (rnd() - 0.5) * v.r * 1.4), V(0, -0.02, 0), pr.c, life: max(0.2, v.level / 0.02), size: 0.012) }
                if v.precipMesh == nil {
                    let pm = mesh(MeshGen.cylinder(r: v.r * 0.9, h: 0.012, segments: 24), stdMat(pr.c, rough: 0.9))
                    pm.position.y = 0.006; pm.scale.y = 0.01
                    v.group.addChild(pm)
                    v.precipMesh = pm
                }
                if let pm = v.precipMesh {
                    pm.scale.y = min(1, pm.scale.y + dt * 0.2)
                    pm.position.y = 0.006 * pm.scale.y
                }
            }
            if v.heat > 0 { v.heat -= dt }
        }
        // қыздыру
        let onPlate = hypot(beaker.group.position.x, beaker.group.position.z) < 0.06 && !beaker.held
        let ei: Float = heatOn ? 0.7 + sin(t * 8) * 0.2 : 0
        coil.model?.materials = [Mat.pbr(UIColor(hex: 0x441111), rough: 0.5, metal: 0.1, emit: UIColor(hex: heatOn ? 0xff3300 : 0x000000), emitI: ei * 2)]
        if heatOn && acc > 0.05 && onPlate && beaker.level > 0.005 {
            let p = beaker.group.position
            for _ in 0..<2 { P.emit(V(p.x + (rnd() - 0.5) * 0.08, p.y + 0.01, p.z + (rnd() - 0.5) * 0.08), V(0, 0.15, 0), 0xffffff, life: beaker.level / 0.15, size: 0.008) }
            S.emit(V(p.x + (rnd() - 0.5) * 0.05, p.y + beaker.h, p.z), V((rnd() - 0.5) * 0.03, 0.1, 0), 0xdde8f0, life: 2.5, size: 0.05)
        }
        if acc > 0.05 { acc = 0 }
        // араластыру
        if stirT > 0 {
            stirT -= dt
            rod.isEnabled = true
            beaker.waveDir = SIMD2(cos(t * 9), sin(t * 9)); beaker.waveAmp = max(beaker.waveAmp, 0.003)
            let p = beaker.group.position
            rod.position = V(p.x + cos(t * 9) * 0.025, p.y + 0.1, p.z + sin(t * 9) * 0.025)
            rod.orientation = euler(sin(t * 9) * 0.2, 0, -cos(t * 9) * 0.2)
            if rnd() < 0.3 { P.emit(V(p.x + (rnd() - 0.5) * 0.06, p.y + beaker.level * 0.5, p.z + (rnd() - 0.5) * 0.06), V(-sin(t * 9) * 0.1, 0.02, cos(t * 9) * 0.1), 0xbfe8ff, life: 0.5, size: 0.006) }
        } else { rod.isEnabled = false }
        for (m, sp) in mols {
            m.position.y += sp * dt
            m.orientation = simd_quatf(angle: dt * 0.6, axis: SIMD3(0, 1, 0)) * m.orientation * simd_quatf(angle: dt * 0.3, axis: SIMD3(1, 0, 0))
            if m.position.y > 0.95 { m.position.y = -0.3 }
        }
        P.update(dt); S.update(dt)
    }
}
