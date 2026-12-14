import RealityKit
import UIKit
import simd

// ИНФОРМАТИКА: жүйелік блок — ажырату, құрастыру ойыны, қосу; екілік санау (сайттағы informatics.js)

private let INFO: [String: (String, String)] = [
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

@MainActor
private func pcbTexture() -> TextureResource? {
    Tex.make(512, 512, opaque: true) { x, s in
        let W = s.width, H = s.height
        x.setFillColor(UIColor(hex: 0x0f3a24).cgColor); x.fill(CGRect(x: 0, y: 0, width: W, height: H))
        x.setStrokeColor(UIColor(red: 120 / 255, green: 1, blue: 170 / 255, alpha: 0.35).cgColor); x.setLineWidth(2)
        for _ in 0..<70 {
            var px = CGFloat.random(in: 0..<W), py = CGFloat.random(in: 0..<H)
            x.move(to: CGPoint(x: px, y: py))
            for k in 0..<4 {
                if k % 2 == 1 { px += CGFloat.random(in: -100..<100) } else { py += CGFloat.random(in: -100..<100) }
                x.addLine(to: CGPoint(x: px, y: py))
            }
            x.strokePath()
        }
        x.setFillColor(UIColor(hex: 0xc9a24a).cgColor)
        for _ in 0..<120 { x.fill(CGRect(x: CGFloat.random(in: 0..<W), y: CGFloat.random(in: 0..<H), width: 4, height: 4)) }
        x.setFillColor(UIColor(hex: 0x222222).cgColor); x.fill(CGRect(x: W * 0.62, y: H * 0.62, width: 70, height: 70))
    }
}

@MainActor
private func fanMesh(_ r: Float, _ color: UInt32 = 0x222831) -> (Entity, Entity) {
    let g = Entity()
    let ring = mesh(MeshGen.torusArc(R: r, r: r * 0.08, tubular: 32, radial: 6), stdMat(color))
    Interact.ring(ring, R: r, r: r * 0.08)
    let hub = mesh(MeshGen.cylinder(r: r * 0.3, h: r * 0.2, segments: 16), stdMat(0x111111))
    hub.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0))
    let blades = Entity()
    for i in 0..<7 {
        let b = box(r * 0.65, r * 0.25, r * 0.03, stdMat(0x3a4048, opacity: 0.9)).at(r * 0.5, 0, 0)
        b.orientation = simd_quatf(angle: 0.5, axis: SIMD3(1, 0, 0))
        let p = Entity()
        p.addChild(b)
        p.orientation = simd_quatf(angle: Float(i) / 7 * .pi * 2, axis: SIMD3(0, 0, 1))
        blades.addChild(p)
    }
    g.add(ring, hub, blades)
    return (g, blades)
}

@MainActor
final class Informatics: SubjectInstance {
    static let def = SubjectDef(id: "info", name: "Информатика", icon: "💻", tagline: "Компьютер ішінде", color: 0x33e1ff,
                                hint: "Бөлшекті түртіп ақпарат алыңыз, «Ажырату» арқылы 3D-ге бөліңіз") { Informatics(ctx: $0) }

    private let pc = Entity()
    private var parts: [Entity] = []
    private var fans: [Entity] = []      // айналатын қалақтар
    private var rgb: [ModelEntity] = []
    private var powered = false, game = false
    private var placed = 0
    private let screen = Holo.screen(w: 0.34, h: 0.2)
    private var bootT: Float = 0
    private var lastDraw: Float = -1
    private let bin = Entity()
    private var bits = [Int](repeating: 0, count: 8)
    private var bulbs: [ModelEntity] = []
    private let binScr = Holo.screen(w: 0.4, h: 0.1)
    private var acc: Float = 0
    private var rgbOn = false

    override init(ctx: Ctx) {
        super.init(ctx: ctx)
        let stage = ctx.stage
        pc.position.y = 0.01
        stage.addChild(pc)
        let W: Float = 0.42, H: Float = 0.44, D: Float = 0.2

        // Корпус
        let caseG = Entity()
        let frameM = stdMat(0x1c2128, rough: 0.35, metal: 0.7)
        let panels: [ModelEntity] = [
            box(W, H, 0.006, frameM).at(0, H / 2, -D / 2),
            box(W, 0.006, D, frameM).at(0, H, 0),
            box(W, 0.006, D, frameM).at(0, 0.003, 0),
            box(0.006, H, D, frameM).at(-W / 2, H / 2, 0),
            box(0.006, H, D, glassMat(0x88ccff, 0.15)).at(W / 2, H / 2, 0),
        ]
        for p in panels { caseG.addChild(p); p.interactive(info: INFO["case"]).shell = true }
        caseG.addChild(plane(W, H, glassMat(0x99ddff, 0.08)).at(0, H / 2, D / 2))
        caseG.addChild(boxEdges(W, H, D, r: 0.0012, basicMat(0x33e1ff, 0.6)).at(0, H / 2, 0))
        pc.addChild(caseG)

        // Аналық плата
        let pcbMat: RealityKit.Material = pcbTexture().map { Mat.litTexture($0, rough: 0.6) as RealityKit.Material } ?? stdMat(0x0f3a24)
        var mob: [Entity] = [box(0.3, 0.3, 0.006, pcbMat)]
        for i in 0..<2 { mob.append(box(0.006, 0.14, 0.008, stdMat(0x111111)).at(0.075 + Float(i) * 0.016, 0.05, 0.006)) }
        mob.append(box(0.17, 0.008, 0.008, stdMat(0x111111)).at(-0.02, -0.05, 0.006))
        mob.append(box(0.04, 0.09, 0.03, stdMat(0x777f88, metal: 0.8)).at(-0.13, 0.08, 0.018))
        part("mobo", Make.group(mob), V(-0.04, 0.27, -D / 2 + 0.01), V(0, 0.05, -0.12))

        // Процессор
        let cpuLbl = Holo.label("CPU", size: 0.012, color: UIColor(hex: 0x333333), bg: nil)
        cpuLbl.position.z = 0.007
        part("cpu", Make.group([box(0.042, 0.042, 0.004, stdMat(0x1d6b3a)), box(0.034, 0.034, 0.004, stdMat(0xd9dde2, rough: 0.2, metal: 0.95)).at(0, 0, 0.004), cpuLbl]),
             V(-0.04, 0.32, -D / 2 + 0.017), V(0, 0.02, 0.32))

        // Кулер
        var cool: [Entity] = []
        for i in 0..<14 { cool.append(box(0.07, 0.0015, 0.06, stdMat(0xc0c8d0, rough: 0.25, metal: 0.9)).at(0, -0.035 + Float(i) * 0.0055, 0.04)) }
        for i in 0..<3 { cool.append(mesh(MeshGen.cylinder(r: 0.003, h: 0.08, segments: 8), stdMat(0xb87333, metal: 0.9)).at(-0.02 + Float(i) * 0.02, 0, 0.04)) }
        let (cf, cfb) = fanMesh(0.035)
        cf.position = V(0, 0, 0.075)
        cool.append(cf); fans.append(cfb)
        part("cooler", Make.group(cool), V(-0.04, 0.32, -D / 2 + 0.02), V(0, 0.05, 0.2))

        // RAM
        for i in 0..<2 {
            var ram: [Entity] = [box(0.004, 0.13, 0.032, stdMat(0x0b5a3a))]
            for k in 0..<4 { ram.append(box(0.006, 0.022, 0.016, stdMat(0x111111)).at(0, -0.045 + Float(k) * 0.03, 0)) }
            let led = box(0.006, 0.13, 0.005, stdMat(0x222222)).at(0, 0, 0.018)
            led.name = "dyn-led"
            ram.append(led); rgb.append(led)
            part("ram", Make.group(ram), V(0.035 + Float(i) * 0.016, 0.32, -D / 2 + 0.028), V(0.05 + Float(i) * 0.03, 0.18, 0.15))
        }

        // GPU
        var gpu: [Entity] = [box(0.25, 0.045, 0.11, stdMat(0x22262c, metal: 0.6)), box(0.25, 0.006, 0.11, stdMat(0x3a4250, metal: 0.7)).at(0, -0.025, 0)]
        for i in 0..<2 {
            let (f, fb) = fanMesh(0.036)
            f.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0))
            f.position = V(-0.06 + Float(i) * 0.12, -0.03, 0)
            gpu.append(f); fans.append(fb)
        }
        let gstrip = box(0.22, 0.004, 0.004, stdMat(0x222222)).at(0, 0, 0.057)
        gstrip.name = "dyn-strip"
        gpu.append(gstrip); rgb.append(gstrip)
        let gl = Holo.label("GPU", size: 0.016, color: UIColor(hex: 0x99eeee), bg: nil)
        gl.position = V(0.08, 0, 0.058)
        gpu.append(gl)
        part("gpu", Make.group(gpu), V(-0.06, 0.2, -D / 2 + 0.065), V(0, -0.02, 0.3))

        // SSD
        part("ssd", Make.group([box(0.075, 0.02, 0.003, stdMat(0x0d4f8f)), box(0.05, 0.016, 0.002, stdMat(0x111111)).at(0, 0, 0.002)]),
             V(-0.06, 0.255, -D / 2 + 0.016), V(-0.12, 0.08, 0.25))

        // PSU
        let (pf, pfb) = fanMesh(0.04)
        pf.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0)); pf.position.y = 0.044
        fans.append(pfb)
        let pl = Holo.label("650W", size: 0.016, color: UIColor(hex: 0xffd27a), bg: nil)
        pl.position = V(0, 0, 0.071)
        part("psu", Make.group([box(0.15, 0.085, 0.14, stdMat(0x15181c, metal: 0.6)), pf, pl]), V(-0.12, 0.048, 0), V(-0.12, 0, 0.32))

        // HDD
        let hl = plane(0.06, 0.08, stdMat(0xffffff))
        hl.orientation = simd_quatf(angle: -.pi / 2, axis: SIMD3(1, 0, 0)); hl.position.y = 0.0135
        part("hdd", Make.group([box(0.1, 0.026, 0.14, stdMat(0x9aa3ad, rough: 0.3, metal: 0.9)), hl]), V(0.12, 0.04, 0), V(0.2, 0.05, 0.3))

        // Корпус желдеткіштері (алдыңғы)
        for i in 0..<2 {
            let (f, fb) = fanMesh(0.055, 0x1a1f25)
            f.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(0, 1, 0))
            fans.append(fb)
            let ring = mesh(MeshGen.torusArc(R: 0.055, r: 0.003, tubular: 40, radial: 6), stdMat(0x222222))
            ring.name = "dyn-ring"
            f.addChild(ring); rgb.append(ring)
            part("fan", f, V(W / 2 - 0.015, 0.2 + Float(i) * 0.13, 0), V(0.18, 0, 0))
        }

        // монитор голограммасы
        screen.position = V(0, H + 0.15, 0)
        screen.isEnabled = false
        stage.addChild(screen)

        // ---- Екілік санау ----
        bin.position = V(0, 0.02, 0.28)
        bin.isEnabled = false
        stage.addChild(bin)
        binScr.position = V(0, 0.22, 0)
        bin.addChild(binScr)
        for i in 0..<8 {
            let x = (Float(i) - 3.5) * 0.05
            let m = sphere(0.018, stdMat(0x333a40)).at(x, 0.1, 0)
            m.name = "dyn-bulb"
            bin.addChild(m); bulbs.append(m)
            let l = Holo.label(String(1 << (7 - i)), size: 0.016)
            l.position = V(x, 0.06, 0)
            bin.addChild(l)
            let b = m.interactive()
            b.isButton = true
            b.onPress = { [weak self] in self?.bits[i] ^= 1; self?.drawBin() }
        }
        drawBin()
        let binInfo = Holo.button(icon: "ℹ️", label: "Екілік код", w: 0.1, h: 0.07) { [weak self] in
            guard let self else { return }
            self.ctx.info("Екілік санау жүйесі", "Компьютер тек 0 мен 1-ді «түсінеді» (ток жоқ / бар). 8 бит = 1 байт, ол 0-ден 255-ке дейінгі санды сақтайды. Шамдарды түртіп, сан құрастырыңыз: мысалы 01000001 = 65 = «A» әрпі (ASCII).", self.bin)
        }
        binInfo.position = V(0.27, 0.1, 0)
        bin.addChild(binInfo)

        ctx.setSubMenu([
            MenuItem(icon: "💥", label: "Ажырату") { [weak self] in self?.game = false; self?.setExploded(true); self?.ctx.toast("Бөлшектерге ажыратылды — әрқайсысын ұстап, айналдырып қараңыз") },
            MenuItem(icon: "🔧", label: "Құрастыру") { [weak self] in self?.game = false; self?.setExploded(false) },
            MenuItem(icon: "🎮", label: "Ойын") { [weak self] in self?.startGame() },
            MenuItem(icon: "⚡", label: "Қосу/Өшіру") { [weak self] in guard let self else { return }; self.setPower(!self.powered) },
            MenuItem(icon: "🔢", label: "Екілік код") { [weak self] in guard let self else { return }; self.bin.isEnabled.toggle() },
        ])
    }

    private func part(_ key: String, _ obj: Entity, _ home: SIMD3<Float>, _ off: SIMD3<Float>) {
        obj.position = home
        pc.addChild(obj)
        let b = obj.interactive(info: INFO[key], grab: true)
        b.home = home; b.exp = home + off; b.key = key; b.placed = true
        b.onRelease = { [weak self, weak obj] in if let obj { self?.trySnap(obj) } }
        parts.append(obj)
    }

    private func setExploded(_ on: Bool, dur: Float = 1.0) {
        for p in parts {
            guard let b = p.beh else { continue }
            let from = p.position, to = on ? b.exp : b.home, fq = p.orientation
            ctx.tweens.add(dur) { e, _ in p.position = lerp3(from, to, e); p.orientation = simd_slerp(fq, qIdentity, e) }
            b.placed = !on
        }
    }

    private func trySnap(_ p: Entity) {
        guard game, let b = p.beh, !b.placed else { return }
        if simd_distance(p.position, b.home) < 0.08 {
            b.placed = true
            placed += 1
            let from = p.position, fq = p.orientation
            ctx.tweens.add(0.3) { e, _ in p.position = lerp3(from, b.home, e); p.orientation = simd_slerp(fq, qIdentity, e) }
            let hp = b.home + pc.position
            for _ in 0..<30 { ctx.particles.emit(hp, randomDirection() * 0.25, 0x50ff90, life: 0.6, size: 0.012) }
            Sfx.ok()
            if placed >= parts.count {
                game = false
                ctx.info("🎉 Компьютер жиналды!", "Барлық бөлшек өз орнында. Енді «Қосу» түймесін басып, компьютерді іске қосыңыз!", screen)
                setPower(true)
            } else {
                ctx.toast("✅ \(b.info?.0 ?? "") орнатылды (\(placed)/\(parts.count))")
            }
        } else {
            ctx.toast("Жақынырақ әкеліңіз — бөлшек өз орнына «тартылады»")
        }
    }

    private func startGame() {
        game = true; placed = 0
        setPower(false)
        for (i, p) in parts.enumerated() {
            let a = Float(i) / Float(parts.count) * .pi * 1.6 - .pi * 0.8 + .pi / 2
            let to = V(cos(a) * 0.45, 0.1 + Float(i % 3) * 0.12, sin(a) * 0.3 + 0.12)
            let from = p.position
            ctx.tweens.add(1) { e, _ in p.position = lerp3(from, to, e) }
            p.beh?.placed = false
        }
        ctx.info("🎮 Құрастыру ойыны", "Бөлшектер шашылып кетті! Әр бөлшекті шымшып алып, корпустағы өз орнына апарыңыз. Дұрыс орынға жақындағанда бөлшек өзі бекиді. Ретін ойлаңыз: алдымен аналық плата, кейін процессор, кулер, жад…", nil)
    }

    private func setPower(_ on: Bool) {
        powered = on
        screen.isEnabled = on
        bootT = 0; lastDraw = -1
        if on { Sfx.ok(); ctx.toast("⚡ Қуат берілді — желдеткіштер айналуда") }
    }

    private func drawScreen() {
        let lines = ["AR-BIOS v2.6 … OK", "CPU: 8 ядро @ 4.2 ГГц … OK", "RAM: 2 × 16 ГБ … OK", "GPU: 12 ГБ … OK", "SSD: 1 ТБ NVMe … OK", "Жүйе жүктелуде …", "✔ Компьютер жұмыс істеп тұр!"]
        let n = min(lines.count, Int(bootT * 2))
        let prog = min(1, max(0, (bootT - 3.5) / 2))
        Holo.setScreen(screen, px: (512, 300)) { x, s in
            x.setFillColor(UIColor(red: 0, green: 25 / 255, blue: 40 / 255, alpha: 0.85).cgColor); x.fill(CGRect(origin: .zero, size: s))
            x.setStrokeColor(UIColor(hex: 0x33e1ff).cgColor); x.setLineWidth(4); x.stroke(CGRect(x: 2, y: 2, width: s.width - 4, height: s.height - 4))
            for i in 0..<n {
                Tex.text(lines[i], at: CGPoint(x: 20, y: 34 + CGFloat(i) * 36), font: Tex.font(22, mono: true), color: UIColor(hex: 0x7fffd0), align: .left)
            }
            if n >= lines.count {
                x.setFillColor(UIColor(hex: 0x33e1ff).cgColor)
                x.fill(CGRect(x: 20, y: s.height - 30, width: (s.width - 40) * CGFloat(prog), height: 10))
            }
        }
    }

    private func drawBin() {
        let n = bits.enumerated().reduce(0) { $0 + $1.element * (1 << (7 - $1.offset)) }
        for (i, b) in bulbs.enumerated() {
            b.model?.materials = [bits[i] == 1 ? stdMat(0xffe066, emissive: 0xffaa00, ei: 1.5) : stdMat(0x333a40)]
        }
        let ch = n >= 32 && n < 127 ? " = '\(Character(UnicodeScalar(UInt8(n))))'" : ""
        let s = bits.map(String.init).joined() + "₂ = \(n)₁₀" + ch
        Holo.setScreen(binScr, px: (512, 128)) { x, sz in
            x.setFillColor(UIColor(red: 0, green: 25 / 255, blue: 40 / 255, alpha: 0.85).cgColor); x.fill(CGRect(origin: .zero, size: sz))
            x.setStrokeColor(UIColor(hex: 0x33e1ff).cgColor); x.setLineWidth(3); x.stroke(CGRect(x: 2, y: 2, width: sz.width - 4, height: sz.height - 4))
            Tex.text(s, at: CGPoint(x: 20, y: 64), font: Tex.font(34, .bold, mono: true), color: .white, align: .left)
        }
    }

    override func update(dt: Float, t: Float) {
        acc += dt
        if powered {
            for f in fans { f.orientation = simd_quatf(angle: dt * 25, axis: SIMD3(0, 0, 1)) * f.orientation }
        }
        for (i, m) in rgb.enumerated() {
            if powered {
                let c = UIColor.hsl(CGFloat((t * 0.2 + Float(i) * 0.12).truncatingRemainder(dividingBy: 1)), 1, 0.5)
                m.model?.materials = [Mat.pbr(c, rough: 0.5, metal: 0.1, emit: c, emitI: 1.5)]
            } else if rgbOn {
                m.model?.materials = [stdMat(0x222222)]
            }
        }
        rgbOn = powered
        if powered {
            bootT += dt
            if bootT - lastDraw > 0.1 && bootT < 6.5 { lastDraw = bootT; drawScreen() }
            // деректер ағыны: SSD → RAM → CPU → GPU
            if acc > 0.06 {
                let keys = ["ssd", "ram", "cpu", "gpu"]
                let path = keys.compactMap { k in parts.first { $0.beh?.key == k } }
                if path.count == 4 {
                    let k = Int(rnd() * 3) % 3
                    var a = path[k].position + pc.position, b = path[k + 1].position + pc.position
                    a.z += 0.03; b.z += 0.03
                    ctx.particles.emit(a, (b - a) * 2.2, [UInt32(0x33e1ff), 0x50ff90, 0xffd24d][k], life: 0.45, size: 0.01)
                }
            }
        }
        // орта: «екілік жаңбыр»
        if acc > 0.06 {
            acc = 0
            let a = rnd() * .pi * 2, r = 0.5 + rnd() * 0.3
            ctx.soft.emit(V(cos(a) * r, 0.9, sin(a) * r), V(0, -0.18, 0), rnd() < 0.5 ? 0x33e1ff : 0x50ff90, life: 5, size: 0.012)
        }
        ctx.particles.update(dt); ctx.soft.update(dt)
    }
}
