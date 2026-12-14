import RealityKit
import UIKit
import simd

/// БИОЛОГИЯ: адам қаңқасы, жануар жасушасы, ДНҚ
@MainActor
final class BiologySubject: Subject {
    static let INFO: [String: (String, String)] = [
        "skull": ("Бас сүйек", "Миды қорғайтын 23 сүйектен тұрады. Ми сауыты мен бет бөлімінен құралады. Сүйектері тігіс арқылы қозғалмай байланысқан."),
        "jaw": ("Төменгі жақ сүйегі", "Бас сүйектің жалғыз қозғалмалы сүйегі. Шайнау және сөйлеу кезінде қозғалады. Тістер осы сүйекке бекиді."),
        "spine": ("Омыртқа жотасы", "33–34 омыртқадан тұрады: мойын (7), кеуде (12), бел (5), сегізкөз (5) және құйымшақ. Жұлынды қорғайды, денені тік ұстайды. S-тәрізді иілісі соққыны жұмсартады."),
        "rib": ("Қабырғалар", "12 жұп қабырға жүрек пен өкпені қорғайтын кеуде қуысын түзеді. Алғашқы 7 жұбы төс сүйегіне тікелей бекиді."),
        "sternum": ("Төс сүйек", "Кеуденің алдыңғы ортасындағы жалпақ сүйек. Қабырғалар шеміршек арқылы осы сүйекке бекиді."),
        "clavicle": ("Бұғана", "Иықты кеудемен байланыстыратын S-тәрізді сүйек. Ең жиі сынатын сүйектердің бірі."),
        "scapula": ("Жауырын", "Арқадағы үшбұрышты жалпақ сүйек. Иық буынының бір бөлігі, көптеген бұлшықеттер бекиді."),
        "humerus": ("Тоқпан жілік", "Иық пен шынтақ арасындағы ұзын түтікті сүйек. Жоғарғы басы жауырынмен шар тәрізді буын түзеді."),
        "forearm": ("Кәрі жілік пен шынтақ сүйегі", "Білекте екі сүйек бар. Кәрі жілік шынтақ сүйегінің айналасында бұрылып, алақанды төмен-жоғары бұруға мүмкіндік береді."),
        "hand": ("Қол басы", "27 сүйектен тұрады: білезік (8), алақан (5), саусақ буындары (14). Нәзік қимылдар жасауға бейімделген."),
        "pelvis": ("Жамбас сүйектері", "Омыртқа жотасын аяқпен байланыстырады, іш қуысы ағзаларын ұстап тұрады. Дененің салмағын аяққа таратады."),
        "femur": ("Ортан жілік", "Адам денесіндегі ең ұзын әрі ең берік сүйек. Ұзындығы бойдың шамамен 1/4 бөлігіне тең."),
        "patella": ("Тізе тобығы", "Тізе буынын алдынан қорғайтын кішкентай сүйек, сіңірдің ішінде орналасқан."),
        "shin": ("Асықты жілік пен шыбық сүйек", "Сирақтағы екі сүйек. Асықты жілік — негізгі салмақ көтеретін сүйек."),
        "foot": ("Аяқ басы", "26 сүйектен тұрады. Табан күмбезі жүру мен жүгіру кезінде серіппе сияқты жұмыс істейді."),
        "membrane": ("Жасуша мембранасы", "Жасушаны қоршап тұратын жұқа қабық. Фосфолипидтердің қос қабатынан тұрады, қай заттың кіріп-шығатынын бақылайды (жартылай өткізгіш)."),
        "nucleus": ("Ядро", "Жасушаның «басқару орталығы». Ішінде ДНҚ сақталады. Ядро қабықшасындағы саңылаулар арқылы РНҚ шығады."),
        "nucleolus": ("Ядрошық", "Ядроның ішіндегі тығыз бөлік. Мұнда рибосомалардың бөліктері жасалады."),
        "mito": ("Митохондрия", "Жасушаның «электр станциясы». Глюкозаны тотықтырып, АТФ түріндегі энергия өндіреді. Өзінің ДНҚ-сы бар."),
        "er": ("Эндоплазмалық тор (ЭПТ)", "Ядроны қоршаған жарғақтар жүйесі. Бұдырлы ЭПТ-да рибосомалар белок синтездейді, тегіс ЭПТ майларды түзеді."),
        "golgi": ("Гольджи кешені", "Жасушаның «пошта бөлімі»: белоктар мен майларды өңдеп, қапшықтарға салып, керекті жерге жібереді."),
        "lyso": ("Лизосома", "Ас қорыту ферменттері бар көпіршік. Ескірген органоидтар мен бөгде заттарды ыдыратады."),
        "ribo": ("Рибосомалар", "Белок синтездейтін ең кішкентай органоидтар. ЭПТ бетінде және цитоплазмада орналасады."),
        "centro": ("Центриольдер", "Жасуша бөлінген кезде хромосомаларды тартатын жіпшелерді (ұршықты) құрастырады."),
        "dna": ("ДНҚ — дезоксирибонуклеин қышқылы", "Тұқым қуалайтын ақпаратты сақтайтын қос спираль. Екі тізбекті азоттық негіздер байланыстырады: А–Т (2 сутектік байланыс), Г–Ц (3 сутектік байланыс). Бір жасушадағы ДНҚ-ның ұзындығы шамамен 2 метр!"),
    ]

    private enum Mode { case skeleton, cell, dna }
    private var mode: Mode = .skeleton
    private let skeleton = Entity()
    private let cell = Entity()
    private let cellSpin = Entity()
    private let dna = Entity()
    private var parts: [(Entity, SIMD3<Float>, SIMD3<Float>)] = []   // (ентити, бастапқы, ажыратылған)
    private var cellParts: [(Entity, SIMD3<Float>)] = []
    private var exploded = false

    override var welcome: (String, String)? {
        ("🧬 Биология", "Қаңқаның кез келген сүйегін түртіңіз немесе қолмен шымшыңыз — атауы мен қызметі шығады. «Ажырату» — сүйектерді бөлек көру. Сүйекті шымшып алып жылжытуға болады!")
    }

    override func build() {
        buildSkeleton()
        buildCell()
        buildDNA()
        root.addChild(skeleton)
        root.addChild(cell)
        root.addChild(dna)
        setMode(.skeleton, animated: false)
    }

    override func buttons() -> [ButtonSpec] {
        [
            ButtonSpec(icon: "🦴", title: "Қаңқа") { [weak self] in self?.setMode(.skeleton, animated: true) },
            ButtonSpec(icon: "🦠", title: "Жасуша") { [weak self] in self?.setMode(.cell, animated: true) },
            ButtonSpec(icon: "🧬", title: "ДНҚ") { [weak self] in self?.setMode(.dna, animated: true) },
            ButtonSpec(icon: "💥", title: "Ажырату") { [weak self] in self?.toggleExplode() },
            ButtonSpec(icon: "↩️", title: "Қалпына") { [weak self] in self?.reset() },
        ]
    }

    private func setMode(_ m: Mode, animated: Bool) {
        mode = m
        exploded = false
        let all: [(Entity, Mode)] = [(skeleton, .skeleton), (cell, .cell), (dna, .dna)]
        for (e, mm) in all {
            if mm == m {
                e.isEnabled = true
                if animated {
                    e.scale = SIMD3<Float>(repeating: 0.01)
                    var t = e.transform; t.scale = SIMD3<Float>(repeating: 1)
                    e.move(to: t, relativeTo: e.parent, duration: 0.5, timingFunction: .easeOut)
                }
            } else {
                e.isEnabled = false
            }
        }
        reset(animated: false)
        if animated {
            switch m {
            case .skeleton: info("🦴 Адам қаңқасы", "Ересек адамда 206 сүйек бар. Әр сүйекті түртіп, атауын біліңіз.")
            case .cell: info("🦠 Жануар жасушасы", "Органоидтарды түртіңіз. «Ажырату» — органоидтарды жасушадан шығарып, жақыннан көру.")
            case .dna: let d = Self.INFO["dna"]!; info(d.0, d.1)
            }
        }
    }

    private func toggleExplode() {
        exploded.toggle()
        switch mode {
        case .skeleton:
            for (e, a, b) in parts { e.animate(position: exploded ? b : a, duration: 0.8) }
        case .cell:
            for (e, a) in cellParts {
                let target = exploded ? a * 1.9 + V(0, 0, 0) : a
                e.animate(position: target, duration: 0.8)
            }
        case .dna:
            toast("ДНҚ үшін: спиральді түртіп, ақпарат алыңыз")
        }
    }

    private func reset() { reset(animated: true) }
    private func reset(animated: Bool) {
        exploded = false
        for (e, a, _) in parts {
            if animated { e.animate(position: a, rotation: simd_quatf(angle: 0, axis: V(0, 1, 0)), duration: 0.6) } else { e.position = a }
        }
        for (e, a) in cellParts {
            if animated { e.animate(position: a, duration: 0.6) } else { e.position = a }
        }
    }

    // MARK: Қаңқа

    private func addPart(_ key: String, _ build: (Entity, RealityKit.Material) -> Void, explode: SIMD3<Float>) {
        let g = Entity()
        build(g, Mat.pbr(UIColor(hex: 0xf1e6cf), rough: 0.6))
        let center = V(0, 0, 0)
        g.position = center
        Interact.set(g, title: Self.INFO[key]!.0, info: Self.INFO[key]!.1, grab: true, key: key)
        skeleton.addChild(g)
        parts.append((g, center, center + explode))
    }

    private func buildSkeleton() {
        let s: Float = 1.0
        func p(_ x: Float, _ y: Float, _ z: Float = 0) -> SIMD3<Float> { V(x * s, y * s + 0.04, z * s) }

        addPart("skull", { g, m in
            let sk = Make.sphere(0.085, m); sk.position = p(0, 1.04); sk.scale = V(0.9, 1.05, 1.05); g.addChild(sk)
            let eyeM = Mat.pbr(UIColor(hex: 0x2a1a10))
            for x in [-0.03, 0.03] as [Float] { let e = Make.sphere(0.018, eyeM); e.position = p(x, 1.04, 0.075); g.addChild(e) }
        }, explode: V(0, 0.25, 0))
        addPart("jaw", { g, m in
            let j = Make.box(0.09, 0.035, 0.07, m, radius: 0.015); j.position = p(0, 0.95, 0.035); g.addChild(j)
        }, explode: V(0, 0.12, 0.18))
        addPart("spine", { g, m in
            for i in 0..<20 {
                let t = Float(i) / 19
                let y: Float = 0.52 + t * 0.4
                let z: Float = -0.035 + 0.02 * sin(t * Float.pi * 2)
                let v = Make.box(0.035, 0.015, 0.03, m, radius: 0.005); v.position = p(0, y, z); g.addChild(v)
            }
        }, explode: V(0, 0, -0.3))
        addPart("rib", { g, m in
            for i in 0..<7 {
                let y: Float = 0.66 + Float(i) * 0.03
                let R: Float = 0.08 + 0.025 * sin(Float(i) / 6 * Float.pi)
                let rib = Interact.ring(Make.model(MeshGen.torus(R: R, r: 0.006, segments: 32, minor: 6), m), R: R, r: 0.006)
                rib.position = p(0, y, 0.0)
                rib.scale = V(1.2, 1, 0.85)
                g.addChild(rib)
            }
        }, explode: V(0, 0, 0.35))
        addPart("sternum", { g, m in
            let st = Make.box(0.03, 0.15, 0.015, m, radius: 0.006); st.position = p(0, 0.78, 0.075); g.addChild(st)
        }, explode: V(0, 0.05, 0.55))
        addPart("clavicle", { g, m in
            for sx in [-1, 1] as [Float] { g.addChild(Make.rod(from: p(0.02 * sx, 0.87, 0.06), to: p(0.17 * sx, 0.88, 0.0), r: 0.008, m)) }
        }, explode: V(0, 0.2, 0.2))
        addPart("scapula", { g, m in
            for sx in [-1, 1] as [Float] {
                let sc = Make.box(0.08, 0.1, 0.01, m, radius: 0.01); sc.position = p(0.1 * sx, 0.8, -0.075); sc.orientation = simd_quatf(angle: 0.25 * sx, axis: V(0, 1, 0)); g.addChild(sc)
            }
        }, explode: V(0, 0.1, -0.35))
        addPart("humerus", { g, m in
            for sx in [-1, 1] as [Float] {
                g.addChild(Make.rod(from: p(0.19 * sx, 0.86), to: p(0.22 * sx, 0.6), r: 0.015, m))
                let h = Make.sphere(0.022, m); h.position = p(0.19 * sx, 0.86); g.addChild(h)
            }
        }, explode: V(0, 0, 0.25))
        addPart("forearm", { g, m in
            for sx in [-1, 1] as [Float] {
                g.addChild(Make.rod(from: p(0.22 * sx, 0.6, 0.008), to: p(0.24 * sx, 0.38, 0.015), r: 0.01, m))
                g.addChild(Make.rod(from: p(0.215 * sx, 0.6, -0.01), to: p(0.225 * sx, 0.38, -0.005), r: 0.008, m))
            }
        }, explode: V(0, -0.05, 0.4))
        addPart("hand", { g, m in
            for sx in [-1, 1] as [Float] {
                let palm = Make.box(0.05, 0.06, 0.015, m, radius: 0.006); palm.position = p(0.24 * sx, 0.34, 0.01); g.addChild(palm)
                for k in 0..<4 {
                    let fx = 0.24 * sx + (Float(k) - 1.5) * 0.012
                    g.addChild(Make.rod(from: p(fx, 0.31, 0.01), to: p(fx, 0.25, 0.015), r: 0.0045, m))
                }
            }
        }, explode: V(0, -0.1, 0.55))
        addPart("pelvis", { g, m in
            let pv = Make.model(MeshGen.torus(R: 0.085, r: 0.025, segments: 32, minor: 10), m)
            pv.position = p(0, 0.5); pv.scale = V(1.25, 0.8, 0.8); g.addChild(pv)
        }, explode: V(0, 0, 0.3))
        addPart("femur", { g, m in
            for sx in [-1, 1] as [Float] {
                g.addChild(Make.rod(from: p(0.09 * sx, 0.48), to: p(0.1 * sx, 0.24), r: 0.017, m))
                let h = Make.sphere(0.022, m); h.position = p(0.09 * sx, 0.48); g.addChild(h)
                let k = Make.sphere(0.02, m); k.position = p(0.1 * sx, 0.24); g.addChild(k)
            }
        }, explode: V(0, 0, 0.45))
        addPart("patella", { g, m in
            for sx in [-1, 1] as [Float] { let pt = Make.sphere(0.012, m); pt.position = p(0.1 * sx, 0.24, 0.022); g.addChild(pt) }
        }, explode: V(0, 0, 0.7))
        addPart("shin", { g, m in
            for sx in [-1, 1] as [Float] {
                g.addChild(Make.rod(from: p(0.1 * sx, 0.23), to: p(0.1 * sx, 0.05), r: 0.013, m))
                g.addChild(Make.rod(from: p(0.12 * sx, 0.22, -0.01), to: p(0.115 * sx, 0.06, -0.01), r: 0.007, m))
            }
        }, explode: V(0, 0, 0.6))
        addPart("foot", { g, m in
            for sx in [-1, 1] as [Float] { let f = Make.box(0.05, 0.025, 0.12, m, radius: 0.01); f.position = p(0.105 * sx, 0.02, 0.03); g.addChild(f) }
        }, explode: V(0, 0, 0.8))
    }

    // MARK: Жасуша

    private func addOrganelle(_ key: String, _ e: Entity, at pos: SIMD3<Float>) {
        e.position = pos
        Interact.set(e, title: Self.INFO[key]!.0, info: Self.INFO[key]!.1, key: key)
        cellSpin.addChild(e)
        cellParts.append((e, pos))
    }

    private func buildCell() {
        cell.position = V(0, 0.62, 0)
        cell.addChild(cellSpin)
        let mem = Make.sphere(0.34, Mat.pbr(UIColor(hex: 0xff9ec7), rough: 0.3, opacity: 0.18))
        mem.scale = V(1.1, 0.85, 1.0)
        Interact.set(mem, title: Self.INFO["membrane"]!.0, info: Self.INFO["membrane"]!.1, key: "membrane", collision: false)
        cellSpin.addChild(mem)
        let rim = Interact.ring(Make.model(MeshGen.torus(R: 0.37, r: 0.006, segments: 64), Mat.glow(UIColor(hex: 0xff9ec7), opacity: 0.8)), R: 0.37, r: 0.01)
        rim.scale = V(1.0, 1, 0.92)
        cellSpin.addChild(rim)
        Interact.set(rim, title: Self.INFO["membrane"]!.0, info: Self.INFO["membrane"]!.1, key: "membrane")

        let nuc = Entity()
        let nshell = Make.sphere(0.1, Mat.pbr(UIColor(hex: 0x8a5cff), rough: 0.35, opacity: 0.75)); nuc.addChild(nshell)
        let nucleolus = Make.sphere(0.04, Mat.pbr(UIColor(hex: 0x3d1d99), emit: UIColor(hex: 0x6b3dff), emitI: 0.4))
        Interact.set(nucleolus, title: Self.INFO["nucleolus"]!.0, info: Self.INFO["nucleolus"]!.1, key: "nucleolus")
        nuc.addChild(nucleolus)
        addOrganelle("nucleus", nuc, at: V(0, 0, 0))

        let mitoM = Mat.pbr(UIColor(hex: 0xff6b3d), rough: 0.4)
        let mitoPos: [SIMD3<Float>] = [V(0.2, 0.05, 0.08), V(-0.2, -0.06, 0.1), V(0.05, -0.15, -0.18), V(-0.1, 0.15, -0.16)]
        for (i, pp) in mitoPos.enumerated() {
            let mt = Entity()
            let cap = Make.model(MeshGen.capsule(r: 0.025, h: 0.11), mitoM)
            cap.orientation = simd_quatf(angle: Float.pi / 2 + Float(i), axis: V(0, 0, 1))
            mt.addChild(cap)
            let crista = Make.model(MeshGen.torus(R: 0.018, r: 0.003, segments: 16, minor: 5), Mat.pbr(UIColor(hex: 0xffd0a0)))
            crista.orientation = cap.orientation * simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0))
            mt.addChild(crista)
            addOrganelle("mito", mt, at: pp)
        }

        let er = Entity()
        for i in 0..<3 {
            let t = Interact.ring(Make.model(MeshGen.torus(R: 0.14 + Float(i) * 0.025, r: 0.006, segments: 40, minor: 6), Mat.pbr(UIColor(hex: 0x4dd0ff), rough: 0.4)), R: 0.14 + Float(i) * 0.025, r: 0.006)
            t.scale = V(1, 0.5, 1)
            t.orientation = simd_quatf(angle: 0.3 * Float(i), axis: V(1, 0, 0))
            er.addChild(t)
            for k in 0..<10 {
                let a = Float(k) / 10 * 2 * Float.pi + Float(i)
                let r = Make.sphere(0.005, Mat.pbr(UIColor(hex: 0x1b3a8a)))
                r.position = V(sin(a) * (0.14 + Float(i) * 0.025), 0, cos(a) * (0.14 + Float(i) * 0.025))
                t.addChild(r)
            }
        }
        addOrganelle("er", er, at: V(0, 0, 0))

        let golgi = Entity()
        for i in 0..<5 {
            let d = Make.model(MeshGen.capsule(r: 0.012, h: 0.12 - Float(i) * 0.012), Mat.pbr(UIColor(hex: 0xffd84d), rough: 0.35))
            d.orientation = simd_quatf(angle: Float.pi / 2, axis: V(0, 0, 1))
            d.position = V(0, Float(i) * 0.02, 0)
            golgi.addChild(d)
        }
        addOrganelle("golgi", golgi, at: V(-0.22, 0.02, -0.02))

        for pp in [V(0.18, 0.12, -0.1), V(-0.15, -0.14, 0.14), V(0.12, -0.12, 0.17)] {
            addOrganelle("lyso", Make.sphere(0.025, Mat.pbr(UIColor(hex: 0x6bff6b), rough: 0.3)), at: pp)
        }
        let ribo = Entity()
        for _ in 0..<40 {
            let r = Make.sphere(0.006, Mat.pbr(UIColor(hex: 0x223399)))
            let a = Float.random(in: 0..<(2 * Float.pi)), b = Float.random(in: -1...1), rr = Float.random(in: 0.15...0.3)
            r.position = V(cos(a) * sqrt(1 - b * b) * rr, b * rr * 0.8, sin(a) * sqrt(1 - b * b) * rr)
            ribo.addChild(r)
        }
        addOrganelle("ribo", ribo, at: V(0, 0, 0))
        let centro = Entity()
        let cm = Mat.pbr(UIColor(hex: 0xff4d8a))
        let c1 = Make.model(MeshGen.cylinder(r: 0.01, h: 0.04), cm)
        let c2 = Make.model(MeshGen.cylinder(r: 0.01, h: 0.04), cm); c2.orientation = simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0)); c2.position = V(0.02, 0, 0)
        centro.addChild(c1); centro.addChild(c2)
        addOrganelle("centro", centro, at: V(0.12, 0.17, 0.05))
    }

    // MARK: ДНҚ

    private func buildDNA() {
        dna.position = V(0, 0.08, 0)
        let helix = Entity()
        helix.name = "helix"
        let n = 34
        let H: Float = 1.0, R: Float = 0.1
        let colors: [(UIColor, UIColor)] = [
            (UIColor(hex: 0xff4d4d), UIColor(hex: 0x4d7bff)),   // А–Т
            (UIColor(hex: 0x4dff88), UIColor(hex: 0xffd84d)),   // Г–Ц
        ]
        let back1 = Mat.pbr(UIColor(hex: 0xd8e6ff), rough: 0.3, metal: 0.2)
        let back2 = Mat.pbr(UIColor(hex: 0xffd8f0), rough: 0.3, metal: 0.2)
        var prev1: SIMD3<Float>? = nil, prev2: SIMD3<Float>? = nil
        for i in 0..<n {
            let t = Float(i) / Float(n - 1)
            let a = t * Float.pi * 6
            let y = t * H
            let p1 = V(sin(a) * R, y, cos(a) * R)
            let p2 = V(sin(a + Float.pi) * R, y, cos(a + Float.pi) * R)
            let s1 = Make.sphere(0.014, back1); s1.position = p1; helix.addChild(s1)
            let s2 = Make.sphere(0.014, back2); s2.position = p2; helix.addChild(s2)
            if let q1 = prev1, let q2 = prev2 {
                helix.addChild(Make.rod(from: q1, to: p1, r: 0.006, back1, segments: 8))
                helix.addChild(Make.rod(from: q2, to: p2, r: 0.006, back2, segments: 8))
            }
            prev1 = p1; prev2 = p2
            let pair = colors[i % 3 == 0 ? 1 : 0]
            let flip = i % 2 == 0
            let mid = (p1 + p2) / 2
            let b1 = Make.rod(from: p1, to: mid, r: 0.008, Mat.pbr(flip ? pair.0 : pair.1), segments: 8)
            let b2 = Make.rod(from: mid, to: p2, r: 0.008, Mat.pbr(flip ? pair.1 : pair.0), segments: 8)
            let isAT = i % 3 != 0
            let txt = isAT ? "Аденин (А) – Тимин (Т): 2 сутектік байланыс." : "Гуанин (Г) – Цитозин (Ц): 3 сутектік байланыс, сондықтан берігірек."
            Interact.set(b1, title: "Негіздер жұбы", info: txt)
            Interact.set(b2, title: "Негіздер жұбы", info: txt)
            helix.addChild(b1); helix.addChild(b2)
        }
        dna.addChild(helix)
        let lab = Holo.label("ДНҚ қос спиралі", height: 0.045, accent: UIColor(hex: 0x4dff9a))
        lab.position = V(0, 1.12, 0)
        dna.addChild(lab)
        let info = Self.INFO["dna"]!
        let legend = Holo.label("А–Т  ·  Г–Ц", height: 0.04, accent: UIColor(hex: 0xffd84d))
        legend.position = V(0, 1.06, 0)
        Interact.set(legend, title: info.0, info: info.1)
        dna.addChild(legend)
    }

    override func update(dt: Float) {
        switch mode {
        case .cell:
            cellSpin.orientation = simd_quatf(angle: time * 0.2, axis: V(0, 1, 0))
        case .dna:
            if let h = dna.findEntity(named: "helix") { h.orientation = simd_quatf(angle: time * 0.5, axis: V(0, 1, 0)) }
        case .skeleton:
            break
        }
    }
}
