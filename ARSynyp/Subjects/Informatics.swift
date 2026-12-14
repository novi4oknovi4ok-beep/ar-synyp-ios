import RealityKit
import UIKit
import simd

/// ИНФОРМАТИКА: жүйелік блок — ажырату, құрастыру ойыны, қосу; екілік санау жүйесі
@MainActor
final class InformaticsSubject: Subject {
    static let INFO: [String: (String, String)] = [
        "case": ("Корпус", "Барлық бөлшектерді ұстап, қорғайтын қорап. Ішінде ауа айналымы үшін желдеткіштер орнатылады."),
        "mobo": ("Аналық (жүйелік) плата", "Компьютердің «жүйке жүйесі»: барлық бөлшекті бір-бірімен байланыстырады. Онда процессор ұясы (сокет), жад слоттары, PCIe слоттары және чипсет орналасқан."),
        "cpu": ("Процессор (CPU)", "Компьютердің «миы». Секундына миллиардтаған амал орындайды. Негізгі сипаттамалары: ядро саны, жиілігі (ГГц), кэш көлемі."),
        "cooler": ("Салқындатқыш (кулер)", "Процессордың жылуын радиатор қабырғаларына беріп, желдеткішпен үрлеп шығарады. Онсыз процессор бірнеше секундта қызып кетеді."),
        "ram": ("Жедел жад (RAM)", "Қазір жұмыс істеп тұрған бағдарламалар мен деректер уақытша сақталатын жылдам жад. Қуат сөнгенде ақпарат өшеді. Көлемі: 8, 16, 32 ГБ."),
        "gpu": ("Бейнекарта (GPU)", "Кескін мен 3D графиканы өңдейді. Мыңдаған шағын ядросы бар, сондықтан ойындарда және жасанды интеллектте қолданылады."),
        "psu": ("Қуат блогы (PSU)", "Розеткадағы 220 В айнымалы токты компьютерге қажет 12 В, 5 В, 3,3 В тұрақты токқа түрлендіреді. Қуаты ваттпен (W) өлшенеді."),
        "ssd": ("SSD M.2 жинақтағышы", "Флеш-жадқа негізделген тұрақты жад. Қозғалмалы бөлшегі жоқ, HDD-дан 10–50 есе жылдам. Операциялық жүйе осында орнатылады."),
        "hdd": ("Қатты диск (HDD)", "Деректер айналатын магниттік дискілерде сақталады. Арзан әрі көлемі үлкен, бірақ SSD-ден баяу."),
        "fan": ("Корпус желдеткіші", "Корпусқа салқын ауаны алдынан кіргізіп, ыстық ауаны артқа шығарады."),
    ]
    static let ORDER = ["mobo", "cpu", "cooler", "ram", "gpu", "ssd", "psu", "hdd", "fan"]

    private let pc = Entity()
    private var parts: [String: Entity] = [:]
    private var homes: [String: SIMD3<Float>] = [:]
    private var fans: [Entity] = []
    private var rgb: [ModelEntity] = []
    private var screen: ModelEntity!
    private var screenOn: TextureResource?
    private var screenOff: TextureResource?
    private var power = false
    private var mode: Mode = .assembled
    private var placed = Set<String>()
    private var bits = [Bool](repeating: false, count: 8)
    private var bitEntities: [ModelEntity] = []
    private var bitLabel: ModelEntity?
    private let bitBoard = Entity()

    private enum Mode { case assembled, exploded, game }

    override var welcome: (String, String)? {
        ("💻 Компьютер ішінде", "Жүйелік блоктың бөлшектерін түртіп, қызметін біліңіз. «Ажырату» — бөлшектерді бөлек көру, «Ойын» — шашылған бөлшектерді өз орнына апарып, компьютерді жинаңыз! Сосын «Қосу» түймесін басыңыз.")
    }

    override func build() {
        pc.position = V(-0.12, 0.3, -0.05)
        root.addChild(pc)
        let ped = Make.model(MeshGen.cylinder(r: 0.3, h: 0.3, segments: 48), Mat.pbr(UIColor(hex: 0x101a36), rough: 0.25, metal: 0.6))
        ped.position = V(-0.12, 0.15, -0.05)
        root.addChild(ped)
        let pring = Make.model(MeshGen.torus(R: 0.3, r: 0.004, segments: 64, minor: 6), Mat.glow(kind.color))
        pring.position = V(-0.12, 0.3, -0.05)
        root.addChild(pring)
        buildCase()
        buildParts()
        buildMonitor()
        buildBinary()
    }

    override func buttons() -> [ButtonSpec] {
        [
            ButtonSpec(icon: "🔧", title: "Ажырату") { [weak self] in self?.explode() },
            ButtonSpec(icon: "🧩", title: "Құрастыру") { [weak self] in self?.assemble() },
            ButtonSpec(icon: "🎮", title: "Ойын") { [weak self] in self?.startGame() },
            ButtonSpec(icon: "⏻", title: "Қосу/Өшіру") { [weak self] in self?.togglePower() },
            ButtonSpec(icon: "🔢", title: "Екілік код") { [weak self] in
                self?.info("Екілік санау жүйесі", "Компьютер тек 0 мен 1-ді «түсінеді» (ток жоқ / бар). 8 бит = 1 байт, ол 0-ден 255-ке дейінгі санды сақтайды. Оң жақтағы шамдарды түртіп, сан құрастырыңыз: мысалы 01000001 = 65 = «A» әрпі (ASCII).")
            },
        ]
    }

    // MARK: Корпус

    private let W: Float = 0.42, H: Float = 0.44, D: Float = 0.21

    private func buildCase() {
        let m = Mat.pbr(UIColor(hex: 0x1c1f26), rough: 0.35, metal: 0.6)
        let t: Float = 0.008
        let back = Make.box(W, H, t, m); back.position = V(0, H / 2, -D / 2)
        let bottom = Make.box(W, t, D, m); bottom.position = V(0, t / 2, 0)
        let top = Make.box(W, t, D, m); top.position = V(0, H - t / 2, 0)
        let left = Make.box(t, H, D, m); left.position = V(-W / 2, H / 2, 0)
        let right = Make.box(t, H, D, m); right.position = V(W / 2, H / 2, 0)
        let caseG = Entity()
        for p in [back, bottom, top, left, right] { caseG.addChild(p) }
        Interact.set(caseG, title: Self.INFO["case"]!.0, info: Self.INFO["case"]!.1, key: "case")
        pc.addChild(caseG)
        // шыны қақпақ (коллизиясыз)
        let glass = Make.box(W, H, 0.004, Mat.glass(UIColor(hex: 0xaad8ff), opacity: 0.12))
        glass.position = V(0, H / 2, D / 2)
        pc.addChild(glass)
        // RGB жолақ
        let strip = Make.box(W - 0.02, 0.006, 0.006, Mat.glow(kind.color))
        strip.position = V(0, H - 0.015, D / 2 - 0.01)
        pc.addChild(strip)
        rgb.append(strip)
        // қуат түймесі
        let btn = Make.model(MeshGen.cylinder(r: 0.012, h: 0.006), Mat.glow(UIColor(hex: 0x555555)))
        btn.position = V(W / 2 - 0.04, H + 0.002, D / 4)
        btn.name = "powerLed"
        Interact.set(btn, title: "Қуат түймесі", info: "Компьютерді қосу/өшіру.", key: "power", button: false) { [weak self] in self?.togglePower() }
        pc.addChild(btn)
        rgb.append(btn)
    }

    private func fanMesh(_ r: Float) -> Entity {
        let g = Entity()
        let ring = Make.model(MeshGen.torus(R: r, r: r * 0.08, segments: 32, minor: 6), Mat.pbr(UIColor(hex: 0x222831), rough: 0.5))
        ring.orientation = simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0))
        g.addChild(ring)
        let blades = Entity()
        blades.name = "blades"
        let hub = Make.model(MeshGen.cylinder(r: r * 0.3, h: r * 0.2), Mat.pbr(UIColor(hex: 0x111111)))
        hub.orientation = simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0))
        blades.addChild(hub)
        for i in 0..<7 {
            let b = Make.box(r * 0.65, r * 0.25, r * 0.03, Mat.pbr(UIColor(hex: 0x3a4048), rough: 0.4, opacity: 0.9))
            b.position = V(r * 0.5, 0, 0)
            b.orientation = simd_quatf(angle: 0.5, axis: V(1, 0, 0))
            let p = Entity()
            p.orientation = simd_quatf(angle: Float(i) / 7 * 2 * Float.pi, axis: V(0, 0, 1))
            p.addChild(b)
            blades.addChild(p)
        }
        g.addChild(blades)
        fans.append(blades)
        return g
    }

    private func pcbTexture() -> TextureResource? {
        Tex.make(256, 256) { ctx, s in
            ctx.setFillColor(UIColor(hex: 0x0f3a24).cgColor); ctx.fill(CGRect(origin: .zero, size: s))
            ctx.setStrokeColor(UIColor(red: 0.47, green: 1, blue: 0.67, alpha: 0.35).cgColor); ctx.setLineWidth(1.5)
            for _ in 0..<50 {
                var p = CGPoint(x: CGFloat.random(in: 0...s.width), y: CGFloat.random(in: 0...s.height))
                ctx.move(to: p)
                for k in 0..<4 {
                    if k % 2 == 0 { p.x += CGFloat.random(in: -80...80) } else { p.y += CGFloat.random(in: -80...80) }
                    ctx.addLine(to: p)
                }
                ctx.strokePath()
            }
            ctx.setFillColor(UIColor(hex: 0xc9a24a).cgColor)
            for _ in 0..<80 { ctx.fill(CGRect(x: CGFloat.random(in: 0...s.width), y: CGFloat.random(in: 0...s.height), width: 3, height: 3)) }
        }
    }

    private func addPart(_ key: String, _ e: Entity, at p: SIMD3<Float>) {
        e.position = p
        Interact.set(e, title: Self.INFO[key]!.0, info: Self.INFO[key]!.1, grab: false, key: key)
        pc.addChild(e)
        parts[key] = e
        homes[key] = p
    }

    private func buildParts() {
        let zb = -D / 2 + 0.006
        // аналық плата
        let mobo = Entity()
        let board: ModelEntity
        if let tex = pcbTexture() { board = Make.box(0.3, 0.32, 0.004, Mat.litTexture(tex, rough: 0.6)) } else { board = Make.box(0.3, 0.32, 0.004, Mat.pbr(UIColor(hex: 0x0f3a24))) }
        mobo.addChild(board)
        for i in 0..<3 {
            let slot = Make.box(0.2, 0.008, 0.008, Mat.pbr(UIColor(hex: 0x111111)))
            slot.position = V(-0.02, -0.04 - Float(i) * 0.04, 0.005)
            mobo.addChild(slot)
        }
        let socket = Make.box(0.05, 0.05, 0.004, Mat.pbr(UIColor(hex: 0xc0c0c0), metal: 0.9))
        socket.position = V(-0.04, 0.07, 0.003)
        mobo.addChild(socket)
        addPart("mobo", mobo, at: V(-0.02, 0.25, zb + 0.004))

        let cpu = Make.box(0.04, 0.04, 0.006, Mat.pbr(UIColor(hex: 0xb8bcc4), rough: 0.25, metal: 1))
        addPart("cpu", cpu, at: V(-0.06, 0.32, zb + 0.012))

        let cooler = Entity()
        let fins = Make.box(0.08, 0.1, 0.09, Mat.pbr(UIColor(hex: 0xcfd4dc), rough: 0.3, metal: 0.9))
        fins.position = V(0, 0, 0.05)
        cooler.addChild(fins)
        for i in 0..<8 {
            let f = Make.box(0.082, 0.002, 0.092, Mat.pbr(UIColor(hex: 0x9aa0aa), metal: 0.9))
            f.position = V(0, -0.045 + Float(i) * 0.013, 0.05)
            cooler.addChild(f)
        }
        let cfan = fanMesh(0.045)
        cfan.position = V(0.046, 0, 0.05)
        cfan.orientation = simd_quatf(angle: Float.pi / 2, axis: V(0, 1, 0))
        cooler.addChild(cfan)
        addPart("cooler", cooler, at: V(-0.06, 0.32, zb + 0.012))

        let ram = Entity()
        for i in 0..<2 {
            let stick = Make.box(0.008, 0.13, 0.035, Mat.pbr(UIColor(hex: 0x1d1d24), rough: 0.4))
            stick.position = V(Float(i) * 0.016, 0, 0.018)
            ram.addChild(stick)
            let led = Make.box(0.009, 0.13, 0.004, Mat.glow(kind.color))
            led.position = V(Float(i) * 0.016, 0, 0.037)
            ram.addChild(led); rgb.append(led)
        }
        addPart("ram", ram, at: V(0.04, 0.3, zb + 0.004))

        let gpu = Entity()
        let gb = Make.box(0.26, 0.035, 0.12, Mat.pbr(UIColor(hex: 0x23262e), rough: 0.35, metal: 0.5))
        gpu.addChild(gb)
        for x in [-0.06, 0.06] as [Float] {
            let f = fanMesh(0.04)
            f.position = V(x, -0.019, 0)
            f.orientation = simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0))
            gpu.addChild(f)
        }
        let gled = Make.box(0.24, 0.004, 0.004, Mat.glow(kind.color)); gled.position = V(0, 0.018, 0.06)
        gpu.addChild(gled); rgb.append(gled)
        addPart("gpu", gpu, at: V(-0.02, 0.2, zb + 0.07))

        let ssd = Make.box(0.07, 0.022, 0.003, Mat.pbr(UIColor(hex: 0x0a0a0a), rough: 0.3))
        addPart("ssd", ssd, at: V(-0.03, 0.14, zb + 0.01))

        let psu = Entity()
        let pb = Make.box(0.15, 0.085, 0.15, Mat.pbr(UIColor(hex: 0x2a2d35), rough: 0.4, metal: 0.6))
        psu.addChild(pb)
        let pf = fanMesh(0.05); pf.position = V(0, 0.044, 0); pf.orientation = simd_quatf(angle: Float.pi / 2, axis: V(1, 0, 0))
        psu.addChild(pf)
        addPart("psu", psu, at: V(-0.12, 0.05, -0.01))

        let hdd = Make.box(0.1, 0.026, 0.07, Mat.pbr(UIColor(hex: 0x8d939e), rough: 0.3, metal: 0.9))
        addPart("hdd", hdd, at: V(0.13, 0.03, 0.0))

        let fan = fanMesh(0.06)
        fan.orientation = simd_quatf(angle: Float.pi / 2, axis: V(0, 1, 0))
        addPart("fan", fan, at: V(W / 2 - 0.02, 0.3, 0.0))
    }

    private func buildMonitor() {
        let g = Entity()
        g.position = V(0.38, 0.3, -0.12)
        g.orientation = simd_quatf(angle: -0.35, axis: V(0, 1, 0))
        root.addChild(g)
        let stand = Make.box(0.12, 0.01, 0.08, Mat.pbr(UIColor(hex: 0x23262e), metal: 0.6)); stand.position = V(0, 0.005, 0)
        g.addChild(stand)
        g.addChild(Make.rod(from: V(0, 0.01, -0.01), to: V(0, 0.12, -0.01), r: 0.008, Mat.pbr(UIColor(hex: 0x23262e), metal: 0.6)))
        let frame = Make.box(0.36, 0.22, 0.015, Mat.pbr(UIColor(hex: 0x111318), rough: 0.3)); frame.position = V(0, 0.2, 0)
        g.addChild(frame)
        screenOff = Tex.make(640, 384) { ctx, s in ctx.setFillColor(UIColor(hex: 0x050608).cgColor); ctx.fill(CGRect(origin: .zero, size: s)) }
        screenOn = Tex.make(640, 384) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            Tex.gradient(ctx, r, UIColor(hex: 0x0b3d91), UIColor(hex: 0x061a40))
            Tex.text("AR Сынып OS", in: CGRect(x: 0, y: 70, width: s.width, height: 80), size: 64, weight: .heavy)
            Tex.text("Сәлем, әлем! 👋", in: CGRect(x: 0, y: 160, width: s.width, height: 60), size: 40, weight: .medium)
            Tex.text("CPU 3,6 ГГц · RAM 16 ГБ · SSD 512 ГБ", in: CGRect(x: 0, y: 250, width: s.width, height: 50), size: 28, weight: .regular, color: UIColor(hex: 0x9fd8ff))
        }
        screen = Make.model(MeshResource.generatePlane(width: 0.34, height: 0.2), screenOff.map { Mat.texture($0) } ?? Mat.glow(.black))
        screen.position = V(0, 0.2, 0.0085)
        g.addChild(screen)
        Interact.set(screen, title: "Монитор", info: "Шығару құрылғысы: бейнекарта жасаған кескінді көрсетеді. Экран миллиондаған пикселден тұрады, әр пиксель — қызыл, жасыл, көк (RGB) нүктелердің қосындысы.", key: "monitor")
    }

    // MARK: Екілік код

    private func buildBinary() {
        bitBoard.position = V(0.25, 0.75, -0.35)
        bitBoard.components.set(FaceCameraComponent())
        root.addChild(bitBoard)
        for i in 0..<8 {
            let b = Make.sphere(0.022, Mat.pbr(UIColor(hex: 0x223044), rough: 0.3))
            b.position = V((Float(i) - 3.5) * 0.055, 0, 0)
            Interact.set(b, title: "", info: "", key: "bit\(i)", button: false) { [weak self] in self?.flip(i) }
            bitBoard.addChild(b)
            bitEntities.append(b)
            let w = Holo.label("\(1 << (7 - i))", height: 0.022, accent: kind.color, faceCamera: false)
            w.position = V((Float(i) - 3.5) * 0.055, -0.045, 0)
            bitBoard.addChild(w)
        }
        refreshBits()
    }

    private func flip(_ i: Int) {
        bits[i].toggle()
        refreshBits()
    }

    private func refreshBits() {
        var v = 0
        for (i, on) in bits.enumerated() {
            if on { v += 1 << (7 - i) }
            bitEntities[i].model?.materials = [on ? Mat.pbr(UIColor(hex: 0x33e1ff), emit: UIColor(hex: 0x33e1ff), emitI: 2) : Mat.pbr(UIColor(hex: 0x223044), rough: 0.3)]
        }
        bitLabel?.removeFromParent()
        let s = bits.map { $0 ? "1" : "0" }.joined()
        var ch = ""
        if v >= 32 && v < 127, let u = UnicodeScalar(v) { ch = " = «\(Character(u))»" }
        let lab = Holo.label("\(s)₂ = \(v)\(ch)", height: 0.04, accent: kind.color, faceCamera: false)
        lab.position = V(0, 0.06, 0)
        bitBoard.addChild(lab)
        bitLabel = lab
    }

    // MARK: Режимдер

    private func explodedPos(_ key: String) -> SIMD3<Float> {
        let i = Float(Self.ORDER.firstIndex(of: key) ?? 0)
        let col = Float(Int(i) % 3) - 1, row = Float(Int(i) / 3)
        return V(col * 0.2, 0.52 - row * 0.15, D / 2 + 0.25)
    }

    private func setGrab(_ on: Bool) {
        for (_, e) in parts { e.components[InteractComponent.self]?.grabbable = on }
    }

    private func explode() {
        mode = .exploded
        for (k, e) in parts { e.animate(position: explodedPos(k), duration: 0.8) }
        setGrab(true)
        toast("🔧 Бөлшектерді шымшып алып, айналдырып қараңыз")
    }

    private func assemble() {
        mode = .assembled
        for (k, e) in parts { e.animate(position: homes[k]!, rotation: simd_quatf(angle: 0, axis: V(0, 1, 0)) * baseRot(k), duration: 0.8) }
        setGrab(false)
        placed.removeAll()
    }

    private func baseRot(_ k: String) -> simd_quatf {
        if k == "fan" { return simd_quatf(angle: Float.pi / 2, axis: V(0, 1, 0)) }
        return simd_quatf(angle: 0, axis: V(0, 1, 0))
    }

    private func startGame() {
        mode = .game
        placed.removeAll()
        if power { togglePower() }
        for (_, e) in parts {
            let a = Float.random(in: -1.3...1.3)
            let r = Float.random(in: 0.45...0.6)
            let p = V(sin(a) * r + 0.12, Float.random(in: 0.0...0.25), cos(a) * r * 0.6 + 0.2)
            e.animate(position: p, rotation: simd_quatf(angle: Float.random(in: -0.6...0.6), axis: V(0, 1, 0)), duration: 0.9)
        }
        setGrab(true)
        info("🎮 Құрастыру ойыны", "Бөлшектер шашылып кетті! Әр бөлшекті шымшып алып, корпустағы өз орнына апарыңыз. Дұрыс орынға жақындағанда бөлшек өзі бекиді. Ретін ойлаңыз: алдымен аналық плата, кейін процессор, кулер, жад…")
    }

    override func didDrop(_ e: Entity) {
        guard mode == .game, let key = e.components[InteractComponent.self]?.key, let home = homes[key] else { return }
        let p = e.position(relativeTo: pc)
        if simd_length(p - home) < 0.09 {
            e.animate(position: home, rotation: baseRot(key), duration: 0.25)
            e.components[InteractComponent.self]?.grabbable = false
            placed.insert(key)
            room?.playClick(1057)
            room?.haptic(.heavy)
            if placed.count >= parts.count {
                mode = .assembled
                info("🎉 Компьютер жиналды!", "Барлық бөлшек өз орнында. Енді «Қосу» түймесін басып, компьютерді іске қосыңыз!")
                togglePower()
            } else {
                toast("✅ \(Self.INFO[key]!.0) орнатылды (\(placed.count)/\(parts.count))")
            }
        }
    }

    private func togglePower() {
        if !power && mode != .assembled {
            toast("⚠️ Алдымен компьютерді құрастырыңыз")
            return
        }
        power.toggle()
        if let t = power ? screenOn : screenOff { screen.model?.materials = [Mat.texture(t)] }
        if let led = pc.findEntity(named: "powerLed") as? ModelEntity {
            led.model?.materials = [Mat.glow(power ? UIColor(hex: 0x33ff77) : UIColor(hex: 0x555555))]
        }
        room?.playClick(power ? 1100 : 1101)
        toast(power ? "⏻ Компьютер қосылды — желдеткіштер айналып тұр" : "Компьютер өшірілді")
    }

    override func update(dt: Float) {
        if power {
            for f in fans { f.orientation = simd_quatf(angle: dt * 18, axis: V(0, 0, 1)) * f.orientation }
            let h = CGFloat((sin(time * 1.5) + 1) / 2)
            let c = UIColor(hue: h, saturation: 0.9, brightness: 1, alpha: 1)
            if Int(time * 10) % 2 == 0 { for r in rgb where r.name != "powerLed" { r.model?.materials = [Mat.glow(c)] } }
        }
    }
}
