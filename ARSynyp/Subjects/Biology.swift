import RealityKit
import UIKit
import simd

// БИОЛОГИЯ: адам қаңқасы, жануар жасушасы, ДНҚ спиралі (сайттағы biology.js)

private let BONE: UInt32 = 0xf1e6cf

private let INFO: [String: (String, String)] = [
    "skull": ("Бас сүйек (бассүйек)", "Миды қорғайтын 23 сүйектен тұрады. Ми сауыты мен бет бөлімінен құралады. Сүйектері тігіс арқылы қозғалмай байланысқан."),
    "jaw": ("Төменгі жақ сүйегі", "Бас сүйектің жалғыз қозғалмалы сүйегі. Шайнау және сөйлеу кезінде қозғалады. Тістер осы сүйекке бекиді."),
    "spine": ("Омыртқа жотасы", "33–34 омыртқадан тұрады: мойын (7), кеуде (12), бел (5), сегізкөз (5) және құйымшақ. Жұлынды қорғайды, денені тік ұстайды. S-тәрізді иілісі жүрген кезде соққыны жұмсартады."),
    "rib": ("Қабырғалар", "12 жұп қабырға жүрек пен өкпені қорғайтын кеуде қуысын түзеді. Алғашқы 7 жұбы төс сүйегіне тікелей бекиді."),
    "sternum": ("Төс сүйек", "Кеуденің алдыңғы ортасындағы жалпақ сүйек. Қабырғалар шеміршек арқылы осы сүйекке бекиді."),
    "clavicle": ("Бұғана", "Иықты кеудемен байланыстыратын S-тәрізді сүйек. Ең жиі сынатын сүйектердің бірі."),
    "scapula": ("Жауырын", "Арқадағы үшбұрышты жалпақ сүйек. Иық буынының бір бөлігі, көптеген бұлшықеттер бекиді."),
    "humerus": ("Тоқпан жілік (иық сүйегі)", "Иық пен шынтақ арасындағы ұзын түтікті сүйек. Жоғарғы басы жауырынмен шар тәрізді буын түзеді."),
    "forearm": ("Кәрі жілік пен шынтақ сүйегі", "Білекте екі сүйек бар. Кәрі жілік шынтақ сүйегінің айналасында бұрылып, алақанды төмен-жоғары бұруға мүмкіндік береді."),
    "hand": ("Қол басы", "27 сүйектен тұрады: білезік (8), алақан (5), саусақ буындары (14). Нәзік қимылдар жасауға бейімделген."),
    "pelvis": ("Жамбас сүйектері", "Омыртқа жотасын аяқпен байланыстырады, іш қуысы ағзаларын ұстап тұрады. Денің салмағын аяққа таратады."),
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

@MainActor
final class Biology: SubjectInstance {
    static let def = SubjectDef(id: "bio", name: "Биология", icon: "🧬", tagline: "Қаңқа · Жасуша · ДНҚ", color: 0x4dff9a,
                                hint: "Сүйекті шымшып тартыңыз, түртсеңіз — ақпарат шығады") { Biology(ctx: $0) }

    private var views: [String: Entity] = [:]
    private var current = ""
    private var exploded = false
    private var parts: [(obj: Entity, view: String)] = []
    private var spinners: [Entity] = []
    private var wobblers: [(Entity, Float)] = []
    private var strandA = Entity(), strandB = Entity()
    private var acc: Float = 0
    private var unzip: Float = 0
    private let softCols: [UIColor] = [0.36, 0.4, 0.44, 0.48].map { UIColor.hsl($0, 0.8, 0.6) }

    override init(ctx: Ctx) {
        super.init(ctx: ctx)
        views["skeleton"] = buildSkeleton()
        views["cell"] = buildCell()
        views["dna"] = buildDNA()
        for v in views.values { v.isEnabled = false; ctx.stage.addChild(v) }
        ctx.setSubMenu([
            MenuItem(icon: "💀", label: "Қаңқа") { [weak self] in self?.show("skeleton") },
            MenuItem(icon: "🦠", label: "Жасуша") { [weak self] in self?.show("cell") },
            MenuItem(icon: "🧬", label: "ДНҚ") { [weak self] in self?.show("dna") },
            MenuItem(icon: "💥", label: "Ажырату") { [weak self] in self?.explode() },
            MenuItem(icon: "🔧", label: "Қалпына") { [weak self] in self?.exploded = false; self?.resetParts(false) },
        ])
        show("skeleton")
    }

    private func addPart(_ g: Entity, _ e: Entity, _ key: String, view: String, dirScale: Float = 1) {
        g.addChild(e)
        let b = e.interactive(info: INFO[key], grab: true)
        b.home = e.position; b.homeQ = e.orientation; b.dirScale = dirScale
        parts.append((e, view))
    }

    // ---------- Қаңқа ----------
    private func buildSkeleton() -> Entity {
        let g = Entity(); g.name = "skeleton"
        let mat = stdMat(BONE, rough: 0.65)
        let add = { (e: Entity, key: String, ds: Float) in self.addPart(g, e, key, view: "skeleton", dirScale: ds) }
        // Бас сүйек
        let skull = sphere(0.06, mat); skull.scale = SIMD3(0.85, 1, 1.05)
        let eyeM = stdMat(0x221a14)
        let e1 = sphere(0.014, eyeM).at(-0.022, 0, 0.052)
        let e2 = sphere(0.014, eyeM).at(0.022, 0, 0.052)
        let nose = mesh(MeshGen.cone(r: 0.008, h: 0.015, segments: 3), eyeM).at(0, -0.022, 0.056)
        nose.orientation = simd_quatf(angle: .pi, axis: SIMD3(1, 0, 0))
        let sk = Make.group([skull, e1, e2, nose]).at(0, 0.665, 0)
        add(sk, "skull", 1)
        let jaw = mesh(MeshGen.torusArc(R: 0.035, r: 0.009, arc: .pi, tubular: 20, radial: 8), mat)
        Interact.ring(jaw, R: 0.035, r: 0.009, arc: .pi)
        jaw.orientation = euler(.pi / 2 + 0.3, 0, .pi); jaw.position = V(0, 0.612, 0.018)
        add(jaw, "jaw", 1)
        // Омыртқалар
        for i in 0..<24 {
            let t = Float(i) / 23, y = 0.59 - t * 0.27
            let z = -0.02 + sin(t * .pi * 1.6) * 0.012
            let v = mesh(MeshGen.cylinder(r: 0.011 + t * 0.006, h: 0.008, segments: 10), mat)
            let sp = box(0.004, 0.006, 0.018, mat).at(0, 0, -0.014)
            add(Make.group([v, sp]).at(0, y, z), "spine", 1)
        }
        // Қабырғалар
        for i in 0..<10 {
            let y = 0.52 - Float(i) * 0.012
            let r = 0.05 + sin(Float(i) / 9 * .pi * 0.8) * 0.025
            let rib = mesh(MeshGen.torusArc(R: r, r: 0.0035, arc: .pi * 1.62, tubular: 32, radial: 6), mat)
            Interact.ring(rib, R: r, r: 0.0035, arc: .pi * 1.62)
            rib.orientation = euler(.pi / 2 + 0.25, 0, .pi / 2 + .pi * 0.19 + .pi)
            rib.scale = SIMD3(1, 0.8, 1)
            rib.position = V(0, y, 0.005)
            add(rib, "rib", 0.6)
        }
        add(box(0.018, 0.08, 0.008, mat).at(0, 0.48, 0.064), "sternum", 1)
        for s: Float in [-1, 1] {
            add(Make.cyl(V(0.012 * s, 0.527, 0.055), V(0.1 * s, 0.538, 0), 0.0055, mat), "clavicle", 1)
            let sc = mesh(MeshGen.cone(r: 0.035, h: 0.07, segments: 3), mat)
            sc.scale = SIMD3(1, 1, 0.25); sc.orientation = simd_quatf(angle: .pi, axis: SIMD3(0, 0, 1)); sc.position = V(0.065 * s, 0.5, -0.045)
            add(sc, "scapula", 1)
            add(Make.cyl(V(0.11 * s, 0.53, 0), V(0.135 * s, 0.39, 0), 0.0085, mat, r2: 0.0075), "humerus", 1)
            add(Make.group([Make.cyl(V(0.135 * s, 0.385, 0), V(0.15 * s, 0.26, 0.015), 0.005, mat),
                            Make.cyl(V(0.14 * s, 0.385, -0.006), V(0.158 * s, 0.262, 0), 0.0045, mat)]), "forearm", 1)
            var hand: [Entity] = [box(0.028, 0.036, 0.008, mat).at(0.155 * s, 0.238, 0.008)]
            for f in 0..<5 {
                let fx = 0.155 * s + Float(f - 2) * 0.006
                hand.append(Make.cyl(V(fx, 0.22, 0.008), V(fx + (f == 0 ? 0.012 * s : 0), f == 0 ? 0.205 : 0.188, 0.01), 0.0022, mat, segments: 6))
            }
            add(Make.group(hand), "hand", 1)
            add(Make.cyl(V(0.052 * s, 0.3, 0), V(0.056 * s, 0.16, 0.004), 0.01, mat, r2: 0.0085), "femur", 1)
            add(sphere(0.009, mat).at(0.056 * s, 0.158, 0.016), "patella", 1)
            add(Make.group([Make.cyl(V(0.056 * s, 0.152, 0.003), V(0.054 * s, 0.025, 0), 0.0075, mat),
                            Make.cyl(V(0.066 * s, 0.15, -0.004), V(0.064 * s, 0.028, -0.004), 0.0035, mat)]), "shin", 1)
            add(box(0.03, 0.014, 0.075, mat).at(0.056 * s, 0.01, 0.025), "foot", 1)
        }
        let pel = mesh(MeshGen.torusArc(R: 0.048, r: 0.014, tubular: 28, radial: 10), mat)
        Interact.ring(pel, R: 0.048, r: 0.014)
        pel.orientation = euler(.pi / 2 - 0.5, 0, 0); pel.scale = SIMD3(1.25, 1, 0.75); pel.position = V(0, 0.305, 0)
        add(pel, "pelvis", 1)
        return g
    }

    // ---------- Жасуша ----------
    private func buildCell() -> Entity {
        let g = Entity(); g.name = "cell"; g.position.y = 0.3
        let add = { (e: Entity, key: String) in self.addPart(g, e, key, view: "cell", dirScale: 1.6) }
        // мембрана — кесіп ашылған шар
        let memM = stdMat(0xff9fc6, rough: 0.3, emissive: 0x401028, ei: 0.5, opacity: 0.35, doubleSided: true)
        let mem = mesh(MeshGen.sphereSection(r: 0.24, w: 48, h: 32, phiStart: .pi * 0.15, phiLength: .pi * 1.55), memM)
        g.addChild(mem)
        let mb = mem.interactive(info: INFO["membrane"])
        mb.shell = true
        // жұқа «тор» сызықтары (сайттағы wireframe орнына)
        var wire: [(SIMD3<Float>, SIMD3<Float>)] = []
        for k in 1..<8 {
            let th = Float(k) / 8 * .pi
            let n = 40
            for j in 0..<n {
                let p0 = Float.pi * 0.15 + Float(j) / Float(n) * .pi * 1.55
                let p1 = Float.pi * 0.15 + Float(j + 1) / Float(n) * .pi * 1.55
                let a = V(-0.245 * cos(p0) * sin(th), 0.245 * cos(th), 0.245 * sin(p0) * sin(th))
                let b = V(-0.245 * cos(p1) * sin(th), 0.245 * cos(th), 0.245 * sin(p1) * sin(th))
                wire.append((a, b))
            }
        }
        g.addChild(mesh(MeshGen.segments(wire, r: 0.0006, sides: 3), basicMat(0xff6fb0, 0.18)))
        // ядро
        let nm = mesh(MeshGen.sphereSection(r: 0.07, w: 32, h: 24, phiStart: 0, phiLength: .pi * 1.6), stdMat(0x8a5cff, rough: 0.4, emissive: 0x220a55, opacity: 0.75, doubleSided: true))
        let chrom = mesh(MeshGen.torusKnot(R: 0.035, r: 0.004, tubular: 120, sides: 6, p: 3, q: 7), stdMat(0xd7a6ff, emissive: 0x401070))
        spinners.append(chrom)
        add(Make.group([nm, chrom]), "nucleus")
        add(sphere(0.022, stdMat(0x4b1d9a, emissive: 0x200050)).at(0.015, 0.01, 0.02), "nucleolus")
        // ЭПТ
        for i in 0..<4 {
            let R = 0.09 + Float(i) * 0.014
            let er = mesh(MeshGen.torusArc(R: R, r: 0.004, arc: .pi * 1.2, tubular: 60, radial: 6), stdMat(0x4aa8ff, emissive: 0x0a2850))
            Interact.ring(er, R: R, r: 0.004, arc: .pi * 1.2)
            er.orientation = euler(0.3 + Float(i) * 0.25, 0.2 * Float(i), .pi * 0.2 + Float(i) * 0.1)
            add(er, "er")
        }
        // Митохондриялар
        let mitoM = stdMat(0xff8a3d, emissive: 0x401800), crisM = stdMat(0xffd08a)
        for i in 0..<6 {
            let fi = Float(i)
            let body = mesh(MeshGen.capsule(r: 0.016, h: 0.045 + 0.032, segments: 14), mitoM)
            let cr = mesh(MeshGen.torusKnot(R: 0.009, r: 0.0025, tubular: 40, sides: 4, p: 1, q: 6), crisM)
            cr.scale = SIMD3(0.8, 2.2, 0.8)
            let m = Make.group([body, cr])
            let a = fi * 1.05 + 0.3, r: Float = 0.165
            m.position = V(cos(a) * r, sin(fi * 2.1) * 0.08, sin(a) * r * 0.9)
            m.orientation = euler(fi, fi * 0.7, fi * 1.3)
            wobblers.append((m, fi))
            add(m, "mito")
        }
        // Гольджи
        var cups: [Entity] = []
        for i in 0..<5 {
            let d = mesh(MeshGen.sphereSection(r: 0.06 - Float(i) * 0.004, w: 20, h: 6, thetaStart: 0, thetaLength: 0.5), stdMat(0xffe04d, emissive: 0x403000, doubleSided: true))
            d.position.y = -Float(i) * 0.008
            cups.append(d)
        }
        let gol = Make.group(cups)
        gol.position = V(-0.13, 0.08, 0.06); gol.orientation = euler(0.6, 0, 0.9)
        add(gol, "golgi")
        // Лизосомалар
        for i in 0..<4 {
            let fi = Float(i)
            add(sphere(0.014, stdMat(0x6dff7a, emissive: 0x104010)).at(cos(fi * 2.4) * 0.12, -0.12 + fi * 0.03, sin(fi * 2.4) * 0.11), "lyso")
        }
        // Центриольдер
        let c1 = mesh(MeshGen.cylinder(r: 0.006, h: 0.026, segments: 9), stdMat(0x00e0c0))
        let c2 = mesh(MeshGen.cylinder(r: 0.006, h: 0.026, segments: 9), stdMat(0x00e0c0))
        c2.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(0, 0, 1)); c2.position.x = 0.012
        add(Make.group([c1, c2]).at(0.09, 0.1, -0.1), "centro")
        // Рибосомалар (бір мэшке біріктірілген)
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        var shapes: [ShapeResource] = []
        let oct: [SIMD3<Float>] = [V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1)]
        let tri: [(Int, Int, Int)] = [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)]
        for _ in 0..<220 {
            let c = randomDirection() * (0.09 + rnd() * 0.13)
            let base = UInt32(pos.count)
            for v in oct { pos.append(c + v * 0.0038); nor.append(v); uv.append(SIMD2(0.5, 0.5)) }
            for t in tri { idx.append(contentsOf: [base + UInt32(t.0), base + UInt32(t.1), base + UInt32(t.2)]) }
            shapes.append(ShapeResource.generateSphere(radius: 0.006).offsetBy(translation: c))
        }
        let rib = mesh(MeshGen.build(pos, nor, uv, idx), stdMat(0x3a2a6a))
        g.addChild(rib)
        rib.interactive(info: INFO["ribo"], collide: false)
        rib.collision = CollisionComponent(shapes: shapes)
        return g
    }

    // ---------- ДНҚ ----------
    private func buildDNA() -> Entity {
        let g = Entity(); g.name = "dna"; g.position.y = 0.05
        g.add(strandA, strandB)
        let N = 26, H: Float = 0.62, R: Float = 0.07, turns: Float = 2.4
        var ptsA: [SIMD3<Float>] = [], ptsB: [SIMD3<Float>] = []
        for i in 0...80 {
            let t = Float(i) / 80, a = t * turns * .pi * 2, y = t * H
            ptsA.append(V(cos(a) * R, y, sin(a) * R)); ptsB.append(V(cos(a + .pi) * R, y, sin(a + .pi) * R))
        }
        let bbM = stdMat(0x9fd8ff, metal: 0.3, emissive: 0x103050)
        strandA.addChild(mesh(MeshGen.tube(ptsA, r: 0.008, sides: 8, smooth: 160), bbM))
        strandB.addChild(mesh(MeshGen.tube(ptsB, r: 0.008, sides: 8, smooth: 160), bbM))
        let colors: [Character: UInt32] = ["A": 0xff4d5e, "T": 0xffd23d, "G": 0x3dff8a, "C": 0x3d9dff]
        let names: [Character: String] = ["A": "Аденин", "T": "Тимин", "G": "Гуанин", "C": "Цитозин"]
        let pairs = ["AT", "TA", "GC", "CG"]
        for i in 0..<N {
            let t = (Float(i) + 0.5) / Float(N), a = t * turns * .pi * 2, y = t * H
            let pa = V(cos(a) * R, y, sin(a) * R), pb = V(cos(a + .pi) * R, y, sin(a + .pi) * R)
            let mid = (pa + pb) * 0.5
            let pr = Array(pairs[(i * 7 + (i >> 2)) % 4])
            let c0 = colors[pr[0]]!, c1 = colors[pr[1]]!
            let h1 = Make.cyl(pa, mid, 0.0055, stdMat(c0, emissive: c0, ei: 0.25))
            let h2 = Make.cyl(mid, pb, 0.0055, stdMat(c1, emissive: c1, ei: 0.25))
            let l0 = pr[0] == "C" ? "Ц" : pr[0] == "G" ? "Г" : String(pr[0])
            let txt = "\(names[pr[0]]!) (\(l0)) ↔ \(names[pr[1]]!). " + (pr.contains("A") ? "А–Т жұбы 2 сутектік байланыспен байланысқан." : "Г–Ц жұбы 3 сутектік байланыспен байланысқан, сондықтан берігірек.") + " Негіздердің реті — генетикалық код."
            strandA.addChild(h1); strandB.addChild(h2)
            for h in [h1, h2] { h.interactive(info: ("Негіздер жұбы", txt)) }
        }
        // бүкіл спираль (көрінбейтін цилиндр)
        let all = Entity()
        all.position.y = H / 2
        all.components.set(CollisionComponent(shapes: [.generateBox(width: 0.2, height: H, depth: 0.2)]))
        g.addChild(all)
        all.interactive(info: INFO["dna"], collide: false).shell = true
        let lb = Holo.label("ДНҚ қос спиралі", size: 0.035)
        lb.position = V(0, H + 0.06, 0)
        g.addChild(lb)
        return g
    }

    private func show(_ name: String) {
        exploded = false
        resetParts(true)
        for (k, v) in views { v.isEnabled = k == name }
        current = name
        ctx.hideInfo()
        if let v = views[name] { ctx.tweens.scaleIn(v, dur: 0.6) }
        Sfx.whoosh()
    }

    private func resetParts(_ instant: Bool) {
        for p in parts {
            guard let b = p.obj.beh else { continue }
            let o = p.obj
            if instant { o.position = b.home; o.orientation = b.homeQ; continue }
            let from = o.position, fq = o.orientation
            ctx.tweens.add(0.9) { e, _ in o.position = lerp3(from, b.home, e); o.orientation = simd_slerp(fq, b.homeQ, e) }
        }
    }

    private func explode() {
        exploded.toggle()
        if current == "dna" { ctx.toast(exploded ? "🧬 ДНҚ тізбектері ажырауда (репликация сияқты)" : "Тізбектер қайта қосылды"); return }
        if !exploded { resetParts(false); ctx.toast("Құрастырылды"); return }
        let center = current == "skeleton" ? V(0, 0.4, 0) : V(0, 0, 0)
        for p in parts where p.view == current {
            guard let b = p.obj.beh else { continue }
            let o = p.obj
            var dir = b.home - center
            if simd_length_squared(dir) < 1e-5 { dir = V(0, 1, 0.3) }
            let target = b.home + simd_normalize(dir) * (0.12 * b.dirScale * (0.8 + rnd() * 0.4))
            let from = o.position
            ctx.tweens.add(0.9) { e, _ in o.position = lerp3(from, target, e) }
        }
        ctx.toast("Бөлшектерге ажыратылды — кез келгенін шымшып алып қараңыз")
    }

    override func update(dt: Float, t: Float) {
        acc += dt
        if acc > 0.08 {
            acc = 0
            let a = rnd() * .pi * 2, r = 0.45 + rnd() * 0.35
            ctx.soft.emit(V(cos(a) * r, -0.6 + rnd() * 0.3, sin(a) * r), V(0, 0.06 + rnd() * 0.05, 0), softCols.randomElement()!, life: 9, size: 0.02 + rnd() * 0.04)
            ctx.particles.emit(V((rnd() - 0.5) * 0.9, rnd() * 0.8, (rnd() - 0.5) * 0.9), V(0, 0.01, 0), 0x7dffb0, life: 2.5, size: 0.008)
        }
        ctx.soft.update(dt); ctx.particles.update(dt)
        if current == "cell" {
            for s in spinners { s.orientation = simd_quatf(angle: 0.4 * dt, axis: SIMD3(0, 1, 0)) * s.orientation }
            for (m, w) in wobblers { m.orientation = m.orientation * simd_quatf(angle: sin(t + w) * 0.004, axis: SIMD3(1, 0, 0)) }
        }
        if current == "dna", let d = views["dna"] {
            d.orientation = simd_quatf(angle: dt * 0.5, axis: SIMD3(0, 1, 0)) * d.orientation
            unzip += ((exploded ? 1 : 0) - unzip) * min(1, dt * 2)
            strandA.position.x = -unzip * 0.12; strandB.position.x = unzip * 0.12
            strandA.orientation = simd_quatf(angle: unzip * 0.15, axis: SIMD3(0, 0, 1))
            strandB.orientation = simd_quatf(angle: -unzip * 0.15, axis: SIMD3(0, 0, 1))
        }
    }
}
