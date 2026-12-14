import RealityKit
import UIKit
import simd

/// ХИМИЯ: реактивтер сөресі, химиялық стакан, реакциялар (түс, көпіршік, тұнба, көбік, ұшқын)
@MainActor
final class ChemistrySubject: Subject {
    struct Reagent { let key: String; let f: String; let n: String; let color: UInt32; let info: String }
    static let R: [Reagent] = [
        Reagent(key: "H2O", f: "H₂O", n: "Су", color: 0x9fd8ff, info: "Ең әмбебап еріткіш. Көптеген реакциялар судағы ерітіндіде жүреді."),
        Reagent(key: "HCl", f: "HCl", n: "Тұз қышқылы", color: 0xe8fff0, info: "Күшті қышқыл. Асқазан сөлінде де бар. Терімен жанасуы қауіпті — нағыз зертханада қолғап киіңіз!"),
        Reagent(key: "NaOH", f: "NaOH", n: "Натрий гидроксиді", color: 0xf4f4ff, info: "Күшті сілті (күйдіргіш натр). Сабын жасауға қолданылады. Фенолфталеинді таңқурай түске бояйды."),
        Reagent(key: "PHPH", f: "Фенолфт.", n: "Фенолфталеин", color: 0xffffff, info: "Индикатор: қышқылды және бейтарап ортада түссіз, сілтілі ортада таңқурай түске боялады."),
        Reagent(key: "CuSO4", f: "CuSO₄", n: "Мыс сульфаты", color: 0x1e8cff, info: "Көгілдір түсті тұз ерітіндісі. Сілтімен әрекеттесіп, көк тұнба Cu(OH)₂ түзеді."),
        Reagent(key: "H2O2", f: "H₂O₂", n: "Сутек асқын тотығы", color: 0xdff7ff, info: "Оңай ыдырайтын зат. Катализатор (KI) қосса, оттегін тез бөліп шығарады — «піл тіс пастасы» тәжірибесі!"),
        Reagent(key: "KI", f: "KI", n: "Калий йодиді", color: 0xfff3b0, info: "H₂O₂ ыдырауын жылдамдататын катализатор. Өзі реакцияда жұмсалмайды."),
        Reagent(key: "AgNO3", f: "AgNO₃", n: "Күміс нитраты", color: 0xf0f0f0, info: "Хлорид иондарын анықтайтын реактив: ақ ірімшік тәрізді AgCl тұнбасын түзеді."),
        Reagent(key: "NaCl", f: "NaCl", n: "Ас тұзы ерітіндісі", color: 0xeaf6ff, info: "Натрий хлориді — күнделікті ас тұзы. Судағы ерітіндісінде Na⁺ және Cl⁻ иондары бар."),
        Reagent(key: "NaHCO3", f: "NaHCO₃", n: "Ас содасы", color: 0xffffff, info: "Натрий гидрокарбонаты. Қышқылмен әрекеттескенде көмірқышқыл газы CO₂ бөлінеді — көпіршіктер!"),
        Reagent(key: "CH3COOH", f: "CH₃COOH", n: "Сірке қышқылы", color: 0xfff8e0, info: "Әлсіз органикалық қышқыл. Тағам сіркесі — оның 9%-дық ерітіндісі."),
        Reagent(key: "Na", f: "Na", n: "Натрий металы", color: 0xc8c8c8, info: "Өте белсенді сілтілік металл. Сумен қатты әрекеттесіп, сутек бөледі және жалындайды. Керосин астында сақталады!"),
    ]

    enum Effect { case none, bubbles, foam, precipitate(UInt32), sparks, heat }
    struct Reaction { let id: String; let needs: [String]; let title: String; let eq: String; let effect: Effect; let adds: [String] }
    static let RX: [Reaction] = [
        Reaction(id: "na", needs: ["Na", "H2O"], title: "🔥 Натрий + су", eq: "2Na + 2H₂O → 2NaOH + H₂↑\nНатрий су бетінде жүгіріп, сутек бөледі. Ерітінді сілтілі болады — енді фенолфталеин қосып көріңіз!", effect: .sparks, adds: ["NaOH"]),
        Reaction(id: "cu", needs: ["CuSO4", "NaOH"], title: "🔵 Көк тұнба", eq: "CuSO₄ + 2NaOH → Cu(OH)₂↓ + Na₂SO₄\nМыс(II) гидроксидінің көк тұнбасы түзілді.", effect: .precipitate(0x2a6bff), adds: []),
        Reaction(id: "foam", needs: ["H2O2", "KI"], title: "🐘 Піл тіс пастасы!", eq: "2H₂O₂ —(KI)→ 2H₂O + O₂↑\nКатализатор әсерінен сутек асқын тотығы тез ыдырап, оттегі көбікті жоғары итереді.", effect: .foam, adds: []),
        Reaction(id: "co2a", needs: ["NaHCO3", "CH3COOH"], title: "🫧 Көмірқышқыл газы", eq: "NaHCO₃ + CH₃COOH → CH₃COONa + H₂O + CO₂↑\nСода мен сірке — көпіршіктер CO₂ газы.", effect: .bubbles, adds: []),
        Reaction(id: "co2b", needs: ["NaHCO3", "HCl"], title: "🫧 Көмірқышқыл газы", eq: "NaHCO₃ + HCl → NaCl + H₂O + CO₂↑", effect: .bubbles, adds: []),
        Reaction(id: "agcl", needs: ["AgNO3", "NaCl"], title: "⚪ Ақ тұнба", eq: "AgNO₃ + NaCl → AgCl↓ + NaNO₃\nКүміс хлоридінің ақ ірімшік тәрізді тұнбасы — хлорид ионына сапалық реакция.", effect: .precipitate(0xf4f4f4), adds: []),
        Reaction(id: "agcl2", needs: ["AgNO3", "HCl"], title: "⚪ Ақ тұнба", eq: "AgNO₃ + HCl → AgCl↓ + HNO₃", effect: .precipitate(0xf4f4f4), adds: []),
        Reaction(id: "neutral", needs: ["HCl", "NaOH"], title: "🌡 Бейтараптану", eq: "HCl + NaOH → NaCl + H₂O\nҚышқыл мен сілті тұз бен су түзеді. Ерітінді жылиды.", effect: .heat, adds: []),
        Reaction(id: "phph", needs: ["PHPH", "NaOH"], title: "🌸 Индикатор түсі өзгерді", eq: "Сілтілі ортада (pH > 8,2) фенолфталеин таңқурай түске боялады. Енді қышқыл қосып көріңіз — түсі жоғалады!", effect: .none, adds: []),
    ]

    private let tableY: Float = 0.45
    private let beaker = Entity()
    private let liquidPivot = Entity()
    private var liquid: ModelEntity!
    private var bottles: [String: Entity] = [:]
    private var homes: [String: SIMD3<Float>] = [:]
    private var contents: [String] = []
    private var fired = Set<String>()
    private var flame: ModelEntity!
    private var heating = false

    private struct Particle { let e: ModelEntity; var v: SIMD3<Float>; var life: Float; let settle: Bool; let pop: Bool; let gravity: Bool }
    private var particles: [Particle] = []
    private var foam: ModelEntity?
    private var foamT: Float = 0
    private var bubbleTimer: Float = 0
    private var sparkTimer: Float = 0
    private var steamTimer: Float = 0

    override var welcome: (String, String)? {
        ("⚗️ Химия зертханасы", "Реактив құтысын шымшып (немесе саусақпен) алып, ортадағы химиялық стаканға апарыңыз — реактив құйылады. Реакцияларды бақылаңыз! Құтыны жай түртсеңіз — ол туралы ақпарат шығады.")
    }

    override func build() {
        // Голограммалық үстел
        let top = Make.box(1.1, 0.03, 0.62, Mat.pbr(UIColor(hex: 0x16213f), rough: 0.15, metal: 0.4, opacity: 0.85), radius: 0.01)
        top.position = V(0, tableY - 0.015, -0.02)
        root.addChild(top)
        let edge = Make.box(1.12, 0.006, 0.64, Mat.glow(kind.color, opacity: 0.8), radius: 0.003)
        edge.position = V(0, tableY - 0.032, -0.02)
        root.addChild(edge)
        for x in [-0.5, 0.5] as [Float] { for z in [-0.28, 0.24] as [Float] {
            let leg = Make.model(MeshGen.cylinder(r: 0.015, h: tableY - 0.03), Mat.pbr(UIColor(hex: 0x2a3550), metal: 0.8))
            leg.position = V(x, (tableY - 0.03) / 2 + 0.03, z)
            root.addChild(leg)
        } }

        // Химиялық стакан
        beaker.position = V(0, tableY, 0.08)
        let r: Float = 0.075, h: Float = 0.17
        let glass = Make.model(MeshGen.lathe([SIMD2(0, 0), SIMD2(r, 0), SIMD2(r, 0), SIMD2(r, h), SIMD2(r + 0.006, h + 0.004), SIMD2(r - 0.004, h), SIMD2(r - 0.004, 0.006), SIMD2(0, 0.006)], segments: 40), Mat.glass(opacity: 0.25))
        beaker.addChild(glass)
        for i in 1...4 {
            let mark = Make.box(0.02, 0.002, 0.002, Mat.glow(.white, opacity: 0.7))
            mark.position = V(0, Float(i) * 0.035, r + 0.001)
            beaker.addChild(mark)
        }
        liquidPivot.position = V(0, 0.007, 0)
        liquid = Make.model(MeshGen.cylinder(r: r - 0.006, h: 1, segments: 40), Mat.pbr(UIColor(hex: 0xbfe6ff), rough: 0.1, opacity: 0.55))
        liquid.position = V(0, 0.5, 0)
        liquidPivot.addChild(liquid)
        liquidPivot.scale = V(1, 0.0001, 1)
        beaker.addChild(liquidPivot)
        Interact.set(beaker, title: "Химиялық стакан", info: "Бос ыдыс. Реактив құтысын осында апарыңыз.", key: "beaker")
        root.addChild(beaker)

        // Жанарғы
        let burner = Make.model(MeshGen.cylinder(r: 0.03, h: 0.02), Mat.pbr(UIColor(hex: 0x555b66), rough: 0.3, metal: 0.9))
        burner.position = V(0, tableY + 0.01, 0.08)
        flame = Make.model(MeshGen.cone(r: 0.02, h: 0.05), Mat.glow(UIColor(hex: 0x4da6ff), opacity: 0.8))
        flame.position = V(0, tableY + 0.03, 0.08)
        flame.isEnabled = false
        // стакан жанарғы үстінде тұруы үшін аздап көтереміз
        beaker.position.y = tableY + 0.06
        let stand = Make.model(MeshGen.torus(R: 0.07, r: 0.004, segments: 32, minor: 6), Mat.pbr(UIColor(hex: 0x888888), metal: 0.9))
        stand.position = V(0, tableY + 0.058, 0.08)
        root.addChild(stand)
        for i in 0..<3 {
            let a = Float(i) / 3 * 2 * Float.pi
            root.addChild(Make.rod(from: V(sin(a) * 0.07, tableY, 0.08 + cos(a) * 0.07), to: V(sin(a) * 0.07, tableY + 0.058, 0.08 + cos(a) * 0.07), r: 0.003, Mat.pbr(UIColor(hex: 0x888888), metal: 0.9)))
        }
        root.addChild(burner); root.addChild(flame)

        // Реактив құтылары
        let n = Self.R.count
        for (i, rg) in Self.R.enumerated() {
            let t = Float(i) / Float(n - 1)
            let a = -1.25 + t * 2.5
            let pos = V(sin(a) * 0.46, tableY, -cos(a) * 0.2 - 0.06)
            let b = makeBottle(rg)
            b.position = pos
            Interact.set(b, title: "\(rg.f) — \(rg.n)", info: rg.info, grab: true, key: rg.key)
            root.addChild(b)
            bottles[rg.key] = b
            homes[rg.key] = pos
        }
        updateLiquid()
    }

    private func makeBottle(_ rg: Reagent) -> Entity {
        let g = Entity()
        let col = UIColor(hex: rg.color)
        let prof: [SIMD2<Float>] = [SIMD2(0, 0), SIMD2(0.032, 0), SIMD2(0.032, 0), SIMD2(0.032, 0.085), SIMD2(0.012, 0.11), SIMD2(0.012, 0.13), SIMD2(0, 0.13)]
        let glass = Make.model(MeshGen.lathe(prof, segments: 24), Mat.glass(UIColor(hex: 0xd8f0ff), opacity: 0.3))
        g.addChild(glass)
        if rg.key == "Na" {
            let ker = Make.model(MeshGen.cylinder(r: 0.028, h: 0.06), Mat.pbr(UIColor(hex: 0xfff4c0), opacity: 0.3))
            ker.position.y = 0.033; g.addChild(ker)
            let cube = Make.box(0.025, 0.02, 0.025, Mat.pbr(col, rough: 0.3, metal: 0.9))
            cube.position.y = 0.014; g.addChild(cube)
        } else {
            let liq = Make.model(MeshGen.cylinder(r: 0.028, h: 0.07), Mat.pbr(col, rough: 0.1, opacity: rg.color == 0xffffff ? 0.5 : 0.75))
            liq.position.y = 0.038
            g.addChild(liq)
        }
        let cap = Make.model(MeshGen.cylinder(r: 0.015, h: 0.018), Mat.pbr(col.mixed(with: UIColor(hex: 0x223355), 0.5), rough: 0.5))
        cap.position.y = 0.138
        g.addChild(cap)
        let lab = Holo.label(rg.f, height: 0.028, accent: kind.color)
        lab.position.y = 0.175
        g.addChild(lab)
        return g
    }

    override func buttons() -> [ButtonSpec] {
        [
            ButtonSpec(icon: "🧽", title: "Тазалау") { [weak self] in self?.clear() },
            ButtonSpec(icon: "🔥", title: "Қыздыру") { [weak self] in self?.toggleHeat() },
            ButtonSpec(icon: "📖", title: "Тәжірибелер") { [weak self] in
                self?.info("Не істеп көруге болады?", "1) H₂O₂ + KI → «піл тіс пастасы» 🐘\n2) NaOH + фенолфталеин → таңқурай түс, кейін HCl → түссіз\n3) CuSO₄ + NaOH → көк тұнба\n4) AgNO₃ + NaCl → ақ тұнба\n5) Ас содасы + сірке → CO₂ көпіршіктері\n6) Су + Na → ұшқын мен сутек 🔥\n\nКеңес: стаканды «Тазалау» арқылы босатыңыз.")
            },
        ]
    }

    // MARK: Логика

    override func didDrop(_ e: Entity) {
        guard let key = e.components[InteractComponent.self]?.key, let home = homes[key] else { return }
        let p = localPos(e)
        let bp = beaker.position(relativeTo: root)
        let dxz = simd_length(SIMD2<Float>(p.x - bp.x, p.z - bp.z))
        if dxz < 0.17 && p.y > tableY - 0.1 {
            pour(e, key: key, home: home)
        } else {
            e.animate(position: home, rotation: simd_quatf(angle: 0, axis: V(0, 1, 0)), duration: 0.5)
        }
    }

    private func pour(_ e: Entity, key: String, home: SIMD3<Float>) {
        let bp = beaker.position(relativeTo: root)
        let above = bp + V(-0.07, 0.24, 0)
        e.animate(position: above, rotation: simd_quatf(angle: -1.9, axis: V(0, 0, 1)), duration: 0.45)
        let rg = Self.R.first { $0.key == key }!
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            // ағын
            let stream = Make.model(MeshGen.cylinder(r: 0.005, h: 0.2), Mat.pbr(UIColor(hex: rg.color), rough: 0.1, opacity: 0.7))
            stream.position = bp + V(-0.005, 0.17, 0)
            self.root.addChild(stream)
            self.room?.playClick(1306)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                stream.removeFromParent()
                self?.add(key)
                e.animate(position: home, rotation: simd_quatf(angle: 0, axis: V(0, 1, 0)), duration: 0.55)
            }
        }
    }

    private func add(_ key: String) {
        contents.append(key)
        var reacted: Reaction? = nil
        var changed = true
        while changed {
            changed = false
            for rx in Self.RX where !fired.contains(rx.id) {
                if rx.needs.allSatisfy({ contents.contains($0) }) {
                    if rx.id == "phph" && acidCount() >= baseCount() { continue }
                    fired.insert(rx.id)
                    contents.append(contentsOf: rx.adds)
                    reacted = rx
                    runEffect(rx.effect)
                    changed = true
                }
            }
        }
        updateLiquid()
        let rg = Self.R.first { $0.key == key }!
        if let rx = reacted {
            info(rx.title, rx.eq)
            room?.playClick(1025)
            room?.haptic(.heavy)
        } else if contents.contains("PHPH") && fired.contains("phph") && acidCount() >= baseCount() && (key == "HCl" || key == "CH3COOH") {
            info("⚪ Түс жоғалды", "Қышқыл сілтіні бейтараптады (pH ≈ 7) — фенолфталеин қайтадан түссіз.")
        } else {
            toast("➕ \(rg.f) (\(rg.n)) құйылды")
        }
        let names = contents.compactMap { k in Self.R.first { $0.key == k }?.f }
        beaker.components[InteractComponent.self]?.info = "Ішінде: " + names.joined(separator: ", ")
    }

    private func baseCount() -> Int { contents.filter { $0 == "NaOH" }.count }
    private func acidCount() -> Int { contents.filter { $0 == "HCl" || $0 == "CH3COOH" }.count }

    private func liquidColor() -> UIColor {
        if contents.contains("PHPH") && baseCount() > acidCount() { return UIColor(hex: 0xff2f96) }
        if fired.contains("cu") { return UIColor(hex: 0x9fc8ff) }
        if contents.contains("CuSO4") { return UIColor(hex: 0x1e8cff) }
        if contents.contains("KI") && !fired.contains("foam") { return UIColor(hex: 0xfff0a0) }
        return UIColor(hex: 0xbfe6ff)
    }

    private func updateLiquid() {
        let level = contents.isEmpty ? 0.0001 : min(0.15, 0.025 + Float(contents.count) * 0.018)
        var t = liquidPivot.transform
        t.scale = V(1, level, 1)
        liquidPivot.move(to: t, relativeTo: beaker, duration: 0.6, timingFunction: .easeInOut)
        liquid.model?.materials = [Mat.pbr(liquidColor(), rough: 0.1, emit: liquidColor(), emitI: 0.15, opacity: 0.62)]
    }

    private func clear() {
        contents.removeAll(); fired.removeAll()
        for p in particles { p.e.removeFromParent() }
        particles.removeAll()
        foam?.removeFromParent(); foam = nil
        bubbleTimer = 0; sparkTimer = 0; steamTimer = 0
        updateLiquid()
        beaker.components[InteractComponent.self]?.info = "Бос ыдыс. Реактив құтысын осында апарыңыз."
        toast("🧽 Стакан тазартылды")
    }

    private func toggleHeat() {
        heating.toggle()
        flame.isEnabled = heating
        if heating {
            if contents.isEmpty { info("🔥 Қыздыру", "Жанарғы қосылды. Стаканға су құйып көріңіз — қыздырғанда су буланады (100 °C-та қайнайды).") }
            else { info("🔥 Қыздыру", "Температура көтерілген сайын бөлшектердің қозғалысы жылдамдайды, реакциялар тездейді. Су 100 °C-та қайнайды.") }
        }
    }

    private func runEffect(_ e: Effect) {
        switch e {
        case .none: break
        case .bubbles: bubbleTimer = 4
        case .sparks: sparkTimer = 2.5; bubbleTimer = 3
        case .heat: steamTimer = 3
        case .foam: startFoam()
        case .precipitate(let c): spawnPrecipitate(UIColor(hex: c))
        }
    }

    private func liquidTop() -> Float { 0.007 + liquidPivot.scale.y }

    private func spawn(_ r: Float, _ mat: RealityKit.Material, at p: SIMD3<Float>, v: SIMD3<Float>, life: Float, settle: Bool = false, pop: Bool = false, gravity: Bool = false) {
        let e = Make.sphere(r, mat)
        e.position = p
        beaker.addChild(e)
        particles.append(Particle(e: e, v: v, life: life, settle: settle, pop: pop, gravity: gravity))
    }

    private func spawnPrecipitate(_ c: UIColor) {
        let mat = Mat.pbr(c, rough: 0.8)
        for _ in 0..<45 {
            let a = Float.random(in: 0..<(2 * Float.pi)), rr = Float.random(in: 0...0.055)
            spawn(Float.random(in: 0.004...0.008), mat, at: V(sin(a) * rr, liquidTop() - 0.01, cos(a) * rr), v: V(0, -Float.random(in: 0.02...0.06), 0), life: 999, settle: true)
        }
    }

    private func startFoam() {
        foam?.removeFromParent()
        let f = Make.model(MeshGen.capsule(r: 0.06, h: 0.4), Mat.pbr(UIColor(hex: 0xfff6e8), rough: 0.9))
        f.position = V(0, 0.17, 0)
        f.scale = V(0.3, 0.01, 0.3)
        beaker.addChild(f)
        foam = f
        foamT = 0
        steamTimer = 2
    }

    override func update(dt: Float) {
        let top = liquidTop()
        // үздіксіз эффектілер
        if bubbleTimer > 0 || (heating && !contents.isEmpty) {
            bubbleTimer = max(0, bubbleTimer - dt)
            for _ in 0..<2 {
                let a = Float.random(in: 0..<(2 * Float.pi)), rr = Float.random(in: 0...0.055)
                spawn(Float.random(in: 0.003...0.007), Mat.glass(.white, opacity: 0.6), at: V(sin(a) * rr, 0.012, cos(a) * rr), v: V(0, Float.random(in: 0.08...0.16), 0), life: 2, pop: true)
            }
        }
        if sparkTimer > 0 {
            sparkTimer -= dt
            for _ in 0..<3 {
                let v = V(Float.random(in: -0.4...0.4), Float.random(in: 0.3...0.8), Float.random(in: -0.4...0.4))
                spawn(0.004, Mat.glow(UIColor(hex: Bool.random() ? 0xffb340 : 0xfff06b)), at: V(Float.random(in: -0.03...0.03), top, Float.random(in: -0.03...0.03)), v: v, life: 0.6, gravity: true)
            }
        }
        if steamTimer > 0 || (heating && !contents.isEmpty) {
            steamTimer = max(0, steamTimer - dt)
            if Int.random(in: 0..<3) == 0 {
                spawn(Float.random(in: 0.015...0.03), Mat.glass(.white, opacity: 0.18), at: V(Float.random(in: -0.04...0.04), 0.18, Float.random(in: -0.04...0.04)), v: V(Float.random(in: -0.02...0.02), 0.12, Float.random(in: -0.02...0.02)), life: 1.6)
            }
        }
        // бөлшектерді жылжыту
        var alive: [Particle] = []
        for var p in particles {
            p.life -= dt
            if p.settle {
                if p.e.position.y > 0.012 { p.e.position += p.v * dt } else { p.v = .zero }
                alive.append(p)
                continue
            }
            if p.pop && p.e.position.y > top { p.life = 0 }   // көпіршік бетке шықты
            if p.life <= 0 { p.e.removeFromParent(); continue }
            if p.gravity { p.v.y -= 2.5 * dt }
            p.e.position += p.v * dt
            alive.append(p)
        }
        particles = alive
        // көбік
        if let f = foam {
            foamT += dt
            if foamT < 3 {
                let k = foamT / 3
                f.scale = V(0.6 + 0.6 * k, max(0.01, k), 0.6 + 0.6 * k)
                f.position.y = 0.12 + 0.2 * k
            } else if foamT > 9 {
                f.removeFromParent(); foam = nil
            }
        }
        flame.scale = V(1, 1 + 0.15 * sin(time * 20), 1)
    }
}
