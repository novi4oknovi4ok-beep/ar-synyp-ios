import RealityKit
import UIKit
import simd

// ФИЗИКА: Ньютон бесігі, плазма шары, призма (дисперсия), гравитация (сайттағы physics.js)

@MainActor
final class Physics: SubjectInstance {
    static let def = SubjectDef(id: "phys", name: "Физика", icon: "⚛️", tagline: "Тәжірибелер · Wow!", color: 0x5f9dff,
                                hint: "Шетіндегі шарды шымшып тартып жіберіңіз") { Physics(ctx: $0) }

    private var exps: [String: Entity] = [:]
    private var updaters: [String: (Float, Float) -> Void] = [:]
    private var cur = ""
    private var orbs: [(e: Entity, sp: Float)] = []

    override init(ctx: Ctx) {
        super.init(ctx: ctx)
        buildCradle()
        buildPlasma()
        buildPrism()
        buildGravity()
        for e in exps.values { e.isEnabled = false; ctx.stage.addChild(e) }
        ctx.setSubMenu([
            MenuItem(icon: "⚪", label: "Ньютон бесігі") { [weak self] in self?.show("cradle") },
            MenuItem(icon: "⚡", label: "Плазма шары") { [weak self] in self?.show("plasma") },
            MenuItem(icon: "🌈", label: "Призма") { [weak self] in self?.show("prism") },
            MenuItem(icon: "🪐", label: "Гравитация") { [weak self] in self?.show("gravity") },
        ])
        show("cradle")
        // орта: атом электрондары
        let atom = Entity()
        atom.position.y = 0.55
        ctx.stage.addChild(atom)
        for i in 0..<3 {
            let fi = Float(i)
            let o = mesh(MeshGen.torusArc(R: 0.42, r: 0.0015, tubular: 96, radial: 4), holoMat(0x5f9dff, 0.15))
            o.orientation = euler(.pi / 2 + (fi - 1) * 0.5, fi * 1.05, 0)
            atom.addChild(o)
            let e = sphere(0.008, basicMat(0x9fd0ff))
            o.addChild(e)
            orbs.append((e, 0.8 + fi * 0.3))
        }
    }

    private func show(_ name: String) {
        for (k, v) in exps { v.isEnabled = k == name }
        cur = name
        ctx.hideInfo()
        if let v = exps[name] { ctx.tweens.scaleIn(v, dur: 0.6) }
        Sfx.whoosh()
        ctx.particles.clear()
        let hints = ["cradle": "Шеткі шарды шымшып, сыртқа тартып жіберіңіз", "plasma": "Саусағыңызды плазма шарына жақындатыңыз ⚡",
                     "prism": "Призманы шымшып бұрыңыз — түстер жылжиды", "gravity": "Планетаны шымшып алып, лақтырыңыз"]
        ctx.toast(hints[name] ?? "")
    }

    // ================= 1. НЬЮТОН БЕСІГІ =================
    private func buildCradle() {
        let g = Entity()
        let metal = stdMat(0xc9d3dc, rough: 0.15, metal: 0.95)
        let frameM = stdMat(0x2b3440, rough: 0.3, metal: 0.7)
        let W: Float = 0.34, H: Float = 0.34, D: Float = 0.14, L: Float = 0.2, r: Float = 0.025
        g.addChild(box(W + 0.06, 0.02, D + 0.04, frameM).at(0, 0.01, 0))
        for sx: Float in [-1, 1] { for sz: Float in [-1, 1] {
            g.addChild(mesh(MeshGen.cylinder(r: 0.005, h: H, segments: 8), metal).at(sx * W / 2, H / 2 + 0.02, sz * D / 2))
        } }
        for sz: Float in [-1, 1] {
            let b = mesh(MeshGen.cylinder(r: 0.005, h: W, segments: 8), metal).at(0, H + 0.02, sz * D / 2)
            b.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(0, 0, 1))
            g.addChild(b)
        }
        final class Sim { var th: [Float] = [-0.9, 0]; var w: [Float] = [0, 0]; var held = -1 }
        let sim = Sim()
        var pivs: [Entity] = []
        let strM = basicMat(0xffffff, 0.7)
        for i in 0..<5 {
            let piv = Entity()
            piv.position = V(Float(i - 2) * 2 * r, H + 0.02, 0)
            g.addChild(piv)
            let ball = sphere(r, metal)
            ball.position.y = -L
            piv.addChild(mesh(MeshGen.segments([(V(0, 0, -D / 2), V(0, -L, 0)), (V(0, -L, 0), V(0, 0, D / 2))], r: 0.0006, sides: 3), strM))
            piv.addChild(ball)
            let b = ball.interactive(info: ("Ньютон бесігі", "Импульс пен энергияның сақталу заңы. Бір шар соқтығысқанда оның импульсі ортадағы шарлар арқылы беріліп, ең шеткі шар дәл сондай жылдамдықпен ұшып шығады. Екі шарды тартсаңыз — екі шар ұшады!"))
            if i == 0 || i == 4 {
                b.grab = true; b.noRoll = true
                let j = i == 0 ? 0 : 1
                b.onGrab = { sim.held = i }
                b.onDrag = { [weak g, weak ball, weak piv] in
                    guard let g, let ball, let piv else { return }
                    let wp = g.convert(position: ball.position(relativeTo: nil), from: nil)
                    var a = atan2(wp.x - piv.position.x, -(wp.y - piv.position.y))
                    a = i == 0 ? min(0, max(-1.3, a)) : max(0, min(1.3, a))
                    sim.th[j] = a; sim.w[j] = 0
                    ball.position = V(0, -L, 0); ball.orientation = qIdentity
                    piv.orientation = simd_quatf(angle: a, axis: SIMD3(0, 0, 1))
                }
                b.onRelease = { [weak ball] in sim.held = -1; ball?.position = V(0, -L, 0) }
            }
            pivs.append(piv)
        }
        let lb = Holo.label("Ньютон бесігі — импульс сақталуы", size: 0.025)
        lb.position = V(0, H + 0.09, 0)
        g.addChild(lb)
        let P = ctx.particles
        let hit = {
            Sfx.click()
            let p = V(-r, H + 0.02 - L, 0)
            for _ in 0..<6 { P.emit(p + V((rnd() - 0.5) * 0.2, 0, 0), V((rnd() - 0.5) * 0.1, rnd() * 0.1, (rnd() - 0.5) * 0.1), 0x9fd0ff, life: 0.4, size: 0.006) }
        }
        updaters["cradle"] = { dt, _ in
            let k: Float = 9.8 / L
            let steps = 4
            let h = dt / Float(steps)
            for _ in 0..<steps {
                for j in 0..<2 {
                    if sim.held == (j == 1 ? 4 : 0) { continue }
                    sim.w[j] += -k * sin(sim.th[j]) * h
                    sim.w[j] *= 1 - 0.04 * h
                    sim.th[j] += sim.w[j] * h
                }
                // соқтығыс
                if sim.th[0] > 0 && sim.held != 0 { sim.w[1] += sim.w[0] * 0.985; sim.w[0] = 0; sim.th[0] = 0; hit() }
                if sim.th[1] < 0 && sim.held != 4 { sim.w[0] += sim.w[1] * 0.985; sim.w[1] = 0; sim.th[1] = 0; hit() }
            }
            pivs[0].orientation = simd_quatf(angle: sim.th[0], axis: SIMD3(0, 0, 1))
            pivs[4].orientation = simd_quatf(angle: sim.th[1], axis: SIMD3(0, 0, 1))
        }
        exps["cradle"] = g
    }

    // ================= 2. ПЛАЗМА ШАРЫ =================
    private func buildPlasma() {
        let g = Entity()
        let R0: Float = 0.13, cy: Float = 0.2
        g.addChild(mesh(MeshGen.frustum(r1: 0.09, r2: 0.06, h: 0.08, segments: 32), stdMat(0x111418, rough: 0.3, metal: 0.6)).at(0, 0.04, 0))
        let sph = sphere(R0, glassMat(0x9a7bff, 0.18)).at(0, cy, 0)
        g.addChild(sph)
        sph.interactive(info: ("Плазма шары (Тесла)", "Ортадағы электродқа жоғары жиілікті жоғары кернеу беріледі. Шыны ішіндегі сиретілген инертті газ иондалып, плазма жіпшелері пайда болады. Саусақты жақындатсаңыз — денеңіз жерге тұйықталу жолын жасайды, сондықтан разряд саусаққа қарай тартылады!"))
        g.addChild(sphere(0.018, basicMat(0xffb0ff)).at(0, cy, 0))
        let glow = Holo.glow(UIColor(hex: 0xc060ff), size: 0.16)
        glow.position.y = cy
        g.addChild(glow)
        struct Bolt { let m: ModelEntity; var th: Float; var ph: Float; let s1: Float; let s2: Float }
        var bolts: [Bolt] = []
        for _ in 0..<9 {
            let m = ModelEntity(mesh: MeshGen.tube([V(0, cy, 0), V(0, cy + 0.01, 0)], r: 0.001, sides: 3), materials: [basicMat(0xff8cff, 0.85)])
            m.name = "dyn-bolt"
            g.addChild(m)
            bolts.append(Bolt(m: m, th: rnd() * 6.28, ph: rnd() * 3.14, s1: 0.5 + rnd(), s2: 0.4 + rnd()))
        }
        let lb = Holo.label("Плазма шары — саусағыңызды жақындатыңыз ⚡", size: 0.022)
        lb.position = V(0, cy + R0 + 0.06, 0)
        g.addChild(lb)
        var frame = 0
        var lastTouch = false
        let matNormal = basicMat(0xff8cff, 0.85), matTouch = basicMat(0xffc8ff, 0.9)
        updaters["plasma"] = { [weak self] dt, t in
            guard let self else { return }
            frame += 1
            let center = V(0, cy, 0)
            // курсор сәулесі шарға жақын ба?
            var touch: SIMD3<Float>? = nil
            if self.ctx.pointerActive, let ray = self.ctx.cursorRay() {
                let o = ray.0, d = ray.1
                let lo = g.convert(position: o, from: nil)
                let ld = simd_normalize(g.convert(direction: d, from: nil))
                let tt = max(0, simd_dot(center - lo, ld))
                let cp = lo + ld * tt
                if simd_distance(cp, center) < R0 * 1.8 {
                    var dir = cp - center
                    if simd_length(dir) < 1e-5 { dir = -ld }
                    touch = center + simd_normalize(dir) * (R0 * 0.98)
                }
            }
            glow.scale = SIMD3(repeating: (0.15 + sin(t * 13) * 0.01) / 0.16)
            if frame % 2 == 1 { return }
            for i in 0..<bolts.count {
                bolts[i].th += dt * bolts[i].s1 * 2; bolts[i].ph += dt * bolts[i].s2 * 1.4
                let b = bolts[i]
                var end = V(sin(b.ph) * cos(b.th), cos(b.ph), sin(b.ph) * sin(b.th)) * (R0 * 0.97) + center
                let toFinger = touch != nil && i < 6
                if let tp = touch, i < 6 { end = tp + V((rnd() - 0.5) * 0.01, (rnd() - 0.5) * 0.01, (rnd() - 0.5) * 0.01) }
                let pts = lightningPoints(center, end, segs: 10, jitter: toFinger ? 0.035 : 0.05)
                b.m.model?.mesh = MeshGen.tube(pts, r: toFinger ? 0.0022 : 0.0014, sides: 3, smooth: 16)
            }
            if (touch != nil) != lastTouch {
                lastTouch = touch != nil
                for b in bolts { b.m.model?.materials = [lastTouch ? matTouch : matNormal] }
            }
            if let tp = touch {
                for _ in 0..<2 { self.ctx.particles.emit(self.ctx.toStage(g.convert(position: tp, to: nil)), V((rnd() - 0.5) * 0.15, (rnd() - 0.5) * 0.15, (rnd() - 0.5) * 0.15), 0xffd0ff, life: 0.3, size: 0.01) }
                if rnd() < 0.25 { Sfx.zap() }
            }
        }
        exps["plasma"] = g
    }

    // ================= 3. ПРИЗМА =================
    private func buildPrism() {
        let g = Entity()
        let cy: Float = 0.16
        let prism = mesh(MeshGen.cylinder(r: 0.06, h: 0.12, segments: 3), glassMat(0xddf4ff, 0.35)).at(0, cy, 0)
        g.addChild(prism)
        // қырлары
        var pts: [SIMD3<Float>] = []
        for k in 0..<3 { let a = Float(k) / 3 * 2 * .pi; pts.append(V(0.06 * sin(a), 0, 0.06 * cos(a))) }
        var segs: [(SIMD3<Float>, SIMD3<Float>)] = []
        for k in 0..<3 {
            let a = pts[k], b = pts[(k + 1) % 3]
            segs.append((a + V(0, -0.06, 0), b + V(0, -0.06, 0)))
            segs.append((a + V(0, 0.06, 0), b + V(0, 0.06, 0)))
            segs.append((a + V(0, -0.06, 0), a + V(0, 0.06, 0)))
        }
        prism.addChild(mesh(MeshGen.segments(segs, r: 0.0008), basicMat(0xbff4ff)))
        let pb = prism.interactive(info: ("Жарық дисперсиясы", "Ақ жарық — түрлі түсті сәулелердің қоспасы. Призмада әр түстің сыну көрсеткіші әртүрлі: күлгін сәуле көбірек, қызыл сәуле азырақ сынады. Сондықтан ақ жарық кемпірқосаққа жіктеледі (Ньютон, 1666). Призманы шымшып бұрып көріңіз!"), grab: true)
        pb.noMove = true; pb.yawOnly = true
        g.addChild(box(0.06, 0.04, 0.04, stdMat(0x333333, metal: 0.7)).at(-0.3, cy, 0))
        let inBeam = mesh(MeshGen.cylinder(r: 0.004, h: 0.27, segments: 8), basicMat(0xffffff, 0.9)).at(-0.15, cy, 0)
        inBeam.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(0, 0, 1))
        g.addChild(inBeam)
        let cols: [UInt32] = [0xff2020, 0xff8a00, 0xffee00, 0x30ff40, 0x00b8ff, 0x3030ff, 0x9a30ff]
        var rays: [ModelEntity] = []
        var spots: [ModelEntity] = []
        for c in cols {
            // 0.4 × 0.006 жолақ, басы нүктеде (x ∈ [0, 0.4])
            let m = ModelEntity(mesh: MeshGen.polygonXZ([SIMD2(0, -0.003), SIMD2(0.4, -0.003), SIMD2(0.4, 0.003), SIMD2(0, 0.003)]), materials: [basicMat(c, 0.85)])
            let holder = Entity()
            holder.position = V(0.02, cy, 0)
            m.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(1, 0, 0))   // тік жолақ (XY жазықтығы)
            holder.addChild(m)
            g.addChild(holder)
            rays.append(m)
            let s = Holo.glow(UIColor(hex: c), size: 0.05)
            g.addChild(s)
            spots.append(s)
        }
        g.addChild(plane(0.02, 0.22, basicMat(0x223344, 0.4)).at(0.38, cy, 0))
        let lb = Holo.label("Призма — ақ жарық кемпірқосаққа жіктеледі 🌈", size: 0.022)
        lb.position = V(0, cy + 0.17, 0)
        g.addChild(lb)
        updaters["prism"] = { [weak self] _, t in
            guard let self else { return }
            // призманың Y бойынша бұрылысы
            let q = prism.orientation
            let fwd = q.act(SIMD3<Float>(0, 0, 1))
            let phi = atan2(fwd.x, fwd.z)
            let off = atan2(sin(phi * 3), cos(phi * 3)) / 3
            let dev = 0.35 + 2.2 * off * off
            let spread = 0.035 * (1 + 4 * abs(off))
            for (i, m) in rays.enumerated() {
                let a = -(dev + Float(i) * spread)
                m.parent?.orientation = simd_quatf(angle: a, axis: SIMD3(0, 1, 0))
                spots[i].position = V(cos(a) * 0.4 + 0.02, cy, -sin(a) * 0.4)
                let s = (0.6 + sin(t * 3 + Float(i)) * 0.2) / 0.8
                spots[i].scale = SIMD3(repeating: s)
            }
            if rnd() < 0.4 {
                let i = Int(rnd() * 7) % 7
                let a = -(dev + Float(i) * spread), d = rnd() * 0.4
                self.ctx.particles.emit(V(cos(a) * d, cy, -sin(a) * d), V(0, 0.01, 0), cols[i], life: 0.6, size: 0.008)
            }
        }
        exps["prism"] = g
    }

    // ================= 4. ГРАВИТАЦИЯ =================
    private func buildGravity() {
        let g = Entity()
        let cy: Float = 0.25, GM: Float = 0.0085
        let sun = sphere(0.05, basicMat(0xffd24d)).at(0, cy, 0)
        g.addChild(sun)
        let corona = Holo.glow(UIColor(hex: 0xff9a20), size: 0.3)
        corona.position.y = cy
        g.addChild(corona)
        sun.interactive(info: ("Бүкіләлемдік тартылыс заңы", "F = G·m₁·m₂ / r²\nКүн планеталарды тартады, ал планеталардың жылдамдығы оларды құлап кетуден сақтайды — нәтижесінде орбита пайда болады. Планетаны шымшып алып, лақтырып көріңіз: баяу лақтырсаңыз — құлайды, тез лақтырсаңыз — ғарышқа ұшып кетеді!"))
        let defs: [(Float, UInt32, Float, String)] = [(0.09, 0x9a9a9a, 0.010, "Меркурий"), (0.14, 0xe0b070, 0.015, "Шолпан"), (0.2, 0x3d8bff, 0.017, "Жер"), (0.27, 0xff5a3d, 0.013, "Марс")]
        let dists = ["0,39", "0,72", "1", "1,52"]
        final class Planet {
            let m: ModelEntity; var pos: SIMD3<Float>; var vel = SIMD3<Float>(0, 0, 0); let r0: Float
            var held = false; var hist: [(t: Double, p: SIMD3<Float>)] = []; var trail: [SIMD3<Float>] = []; let tl: ModelEntity
            init(m: ModelEntity, pos: SIMD3<Float>, r0: Float, tl: ModelEntity) { self.m = m; self.pos = pos; self.r0 = r0; self.tl = tl }
        }
        var planets: [Planet] = []
        for (i, d) in defs.enumerated() {
            let (r, c, s, n) = d
            let m = sphere(s, stdMat(c, emissive: c, ei: 0.25))
            let a = Float(i) * 1.7
            let tl = ModelEntity(mesh: MeshGen.tube([V(0, 0, 0), V(0, 0.001, 0)], r: 0.0008, sides: 3), materials: [basicMat(c, 0.6)])
            tl.name = "dyn-trail"
            g.addChild(tl)
            let p = Planet(m: m, pos: V(cos(a) * r, cy, sin(a) * r), r0: r, tl: tl)
            let v = sqrt(GM / r)
            p.vel = V(-sin(a) * v, 0, cos(a) * v)
            m.position = p.pos
            g.addChild(m)
            let b = m.interactive(info: (n, "Күннен орташа қашықтығы \(dists[i]) а.б. Орбитада Күннің тартылыс күші мен планетаның инерциясы теңеседі."), grab: true)
            b.noRoll = true
            b.onGrab = { [weak p] in p?.held = true; p?.hist = [] }
            b.onRelease = { [weak self, weak p] in
                guard let p else { return }
                p.held = false; p.pos = p.m.position
                if p.hist.count > 2, let f = p.hist.first, let l = p.hist.last, l.t - f.t > 0 {
                    p.vel = (l.p - f.p) * Float(1 / (l.t - f.t) * 0.9)
                } else { p.vel = .zero }
                if simd_length(p.vel) > 1.2 { p.vel = simd_normalize(p.vel) * 1.2 }
                self?.ctx.toast("🚀 Лақтырылды! Орбитаны бақылаңыз")
            }
            planets.append(p)
        }
        // орбита торы
        var grid: [(SIMD3<Float>, SIMD3<Float>)] = []
        for k in 0...6 {
            let rr = 0.06 + Float(k) / 6 * 0.3
            let c = MeshGen.circlePoints(rr, n: 64, y: cy - 0.002)
            for j in 0..<(c.count - 1) { grid.append((c[j], c[j + 1])) }
        }
        for k in 0..<64 {
            let a = Float(k) / 64 * 2 * .pi
            grid.append((V(cos(a) * 0.06, cy - 0.002, sin(a) * 0.06), V(cos(a) * 0.36, cy - 0.002, sin(a) * 0.36)))
        }
        g.addChild(mesh(MeshGen.segments(grid, r: 0.0005, sides: 3), basicMat(0x5f9dff, 0.18)))
        let lb = Holo.label("Гравитация — планетаны лақтырып көріңіз 🪐", size: 0.022)
        lb.position = V(0, cy + 0.2, 0)
        g.addChild(lb)
        var frame = 0
        updaters["gravity"] = { [weak self] dt, _ in
            guard let self else { return }
            frame += 1
            let sc = V(0, cy, 0)
            for p in planets {
                if p.held {
                    p.hist.append((CACurrentMediaTime(), p.m.position))
                    if p.hist.count > 6 { p.hist.removeFirst() }
                    p.pos = p.m.position
                    continue
                }
                let steps = 6
                let h = dt / Float(steps)
                for _ in 0..<steps {
                    let d = sc - p.pos
                    let r2 = max(simd_length_squared(d), 0.0016)
                    p.vel += simd_normalize(d) * (GM / r2) * h
                    p.pos += p.vel * h
                }
                let dist = simd_distance(p.pos, sc)
                if dist < 0.05 || dist > 1.3 {
                    if dist < 0.05 {
                        for _ in 0..<40 { self.ctx.particles.emit(self.ctx.toStage(g.convert(position: sc, to: nil)), randomDirection() * (0.3 * rnd()), 0xffaa33, life: 0.8, size: 0.015) }
                        Sfx.zap()
                        self.ctx.toast("💥 Планета Күнге құлады! Жылдамырақ лақтырыңыз")
                    }
                    let a = rnd() * 6.28
                    p.pos = V(cos(a) * p.r0, cy, sin(a) * p.r0)
                    let v = sqrt(GM / p.r0)
                    p.vel = V(-sin(a) * v, 0, cos(a) * v)
                    p.trail = []
                }
                p.m.position = p.pos
                p.m.orientation = simd_quatf(angle: dt * 2, axis: SIMD3(0, 1, 0)) * p.m.orientation
            }
            for p in planets {
                p.trail.append(p.m.position)
                if p.trail.count > 150 { p.trail.removeFirst() }
                if frame % 2 == 0 && p.trail.count > 2 {
                    p.tl.model?.mesh = MeshGen.tube(p.trail, r: 0.0008, sides: 3)
                }
            }
            corona.orientation = simd_quatf(angle: 0, axis: SIMD3(0, 0, 1))
        }
        exps["gravity"] = g
    }

    override func update(dt: Float, t: Float) {
        updaters[cur]?(dt, t)
        for (i, o) in orbs.enumerated() {
            let a = t * o.sp + Float(i) * 2
            o.e.position = V(cos(a) * 0.42, sin(a) * 0.42, 0)
        }
        ctx.particles.update(dt); ctx.soft.update(dt)
    }
}
