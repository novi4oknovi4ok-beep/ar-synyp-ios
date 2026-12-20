import ARKit
import RealityKit
import Combine
import UIKit
import simd

/// ARSession делегаты (main кезекте шақырылады)
final class SessionDelegate: NSObject, ARSessionDelegate {
    var onFrame: ((ARFrame) -> Void)?
    var onTracking: ((ARCamera.TrackingState) -> Void)?

    func session(_ session: ARSession, didUpdate frame: ARFrame) { onFrame?(frame) }
    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) { onTracking?(camera.trackingState) }
}

@MainActor let SUBJECTS: [SubjectDef] = [Biology.def, Chemistry.def, Physics.def, Informatics.def, MathSubject.def]

/// Сайттағы app.js қозғалтқышының нативті нұсқасы (ARKit/RealityKit)
@MainActor
final class Classroom: NSObject, UIGestureRecognizerDelegate {
    let model: AppModel
    let arView: ARView
    private let sessionDelegate = SessionDelegate()
    private let hands = HandTracker()

    // Сахна
    private let worldAnchor = AnchorEntity(world: matrix_identity_float4x4)
    private var placeAnchor: AnchorEntity?
    private let reticle = Entity()
    private let surfacePlane: ModelEntity
    private let pedestal = Entity()
    private let stageBase = Entity()
    private var stage: Entity?
    private var subMenu: Entity?
    private var subMenuTilt: Float = -0.55
    private let menu = Entity()
    private var infoPanel: Entity?
    private var infoTimer: Float = 0
    private let tweens = Tweens()
    private var time: Float = 0
    private var updateSub: Cancellable?
    private var running = false

    // Пән
    private(set) var subject: SubjectDef?
    private var inst: SubjectInstance?
    private var ctx: Ctx?

    // Енгізу
    struct Pointer { var active = false; var down = false; var pt: CGPoint = .zero; var source = 0; var scale: Float = 0; var roll: Float = 0 }  // source: 1 touch, 2 hand
    private(set) var pointer = Pointer()
    private var touch = (active: false, down: false, pending: false, pt: CGPoint.zero)
    private var touchEnd: Date? = nil
    private var wheelScale: Float = 1
    private var hand: HandSample?
    private var lastHand = Date.distantPast
    private var fistTime: Double = 0

    private struct Hit { let obj: Entity; let point: SIMD3<Float>; let distance: Float }
    private enum GrabKind { case object, tapOnly, custom, stage }
    private struct Grab {
        var kind: GrabKind
        var obj: Entity? = nil
        var dist: Float = 0
        var offset = SIMD3<Float>(0, 0, 0)
        var scale0: Float = 0
        var roll0: Float = 0
        var ndc0 = SIMD2<Float>(0, 0)
        var s0: Float = 1
        var moved = false
        var wq0 = qIdentity
        var ry0: Float = 0
        var rx0: Float = 0
    }
    private var hovered: Entity?
    private var grab: Grab?
    private var wasDown = false
    private var press: (t: Date, ndc: SIMD2<Float>, obj: Entity?, button: Bool)?
    private var stageYaw: Float = 0
    private var stagePitch: Float = 0
    private var highlightSaved: [ObjectIdentifier: [RealityKit.Material]] = [:]

    init(model: AppModel) {
        self.model = model
        InteractComponent.registerComponent()
        FaceCameraComponent.registerComponent()
        arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        surfacePlane = ModelEntity(mesh: .generatePlane(width: 8, depth: 8), materials: [HoloMat.grid(UIColor(hex: 0x33e1ff))])
        super.init()
        arView.renderOptions.insert(.disableMotionBlur)
        arView.renderOptions.insert(.disableDepthOfField)
        arView.scene.addAnchor(worldAnchor)
        setupReticle()
        worldAnchor.addChild(surfacePlane)
        surfacePlane.isEnabled = false
        worldAnchor.addChild(menu)
        menu.isEnabled = false
        buildMenu()
        setupGestures()

        sessionDelegate.onFrame = { [weak self] frame in MainActor.assumeIsolated { _ = self?.onFrame(frame) } }
        sessionDelegate.onTracking = { [weak self] st in MainActor.assumeIsolated { _ = self?.onTracking(st) } }
        arView.session.delegate = sessionDelegate
        hands.onResult = { [weak self] s in
            MainActor.assumeIsolated { _ = self?.handResult(s) }
        }
        updateSub = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] e in
            let dt = Float(min(0.05, e.deltaTime))
            MainActor.assumeIsolated { _ = self?.loop(dt) }
        }
    }

    // MARK: - Сессия

    func start() {
        guard !running else { return }
        running = true
        let c = ARWorldTrackingConfiguration()
        c.planeDetection = [.horizontal]
        c.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            // LiDAR бар: бөлме мэші + нақты заттар голограмманы жабады (окклюзия)
            c.sceneReconstruction = .mesh
            model.hasLiDAR = true
            arView.environment.sceneUnderstanding.options.insert(.occlusion)
        }
        arView.session.run(c)
        Synth.shared.start()
        model.showToast("Телефонды еденге (немесе үстелге) бағыттаңыз", seconds: 4)
    }

    func pause() { arView.session.pause(); running = false }

    private func onFrame(_ frame: ARFrame) {
        if model.handEnabled { hands.process(frame: frame, viewSize: arView.bounds.size) }
    }

    private func onTracking(_ st: ARCamera.TrackingState) {
        switch st {
        case .limited(.excessiveMotion): model.showToast("Телефонды баяуырақ қозғаңыз")
        case .limited(.insufficientFeatures): model.showToast("Жарығы жақсырақ, бедері бар бетке бағыттаңыз")
        default: break
        }
    }

    // MARK: - Белгі және тұғыр

    private func setupReticle() {
        let ring = ModelEntity(mesh: MeshGen.ring(inner: 0.09, outer: 0.11, segments: 48), materials: [HoloMat.holo(UIColor(hex: 0x5ff0ff), 0.9)])
        let dot = ModelEntity(mesh: MeshGen.ring(inner: 0, outer: 0.02, segments: 24), materials: [HoloMat.holo(.white, 0.9)])
        reticle.addChild(ring); reticle.addChild(dot)
        worldAnchor.addChild(reticle)
        reticle.isEnabled = false
    }

    var stageHeight: Float { model.floorMode ? 0.85 : 0.02 }

    private func buildPedestal(_ color: UIColor) {
        pedestal.children.removeAll()
        let h = stageHeight
        for i in 0..<3 {
            let r = ModelEntity(mesh: MeshGen.ring(inner: 0.34 - Float(i) * 0.05, outer: 0.35 - Float(i) * 0.05, segments: 64), materials: [HoloMat.holo(color, 0.6)])
            r.position.y = 0.005 + Float(i) * 0.002
            r.name = "spin|\((i % 2 == 1 ? -1 : 1) * (0.3 + Float(i) * 0.2))"
            pedestal.addChild(r)
        }
        if h > 0.1 {
            let beam = ModelEntity(mesh: MeshGen.lathe([SIMD2(0.33, 0), SIMD2(0.3, h)], segments: 48), materials: [HoloMat.beam(color)])
            pedestal.addChild(beam)
            let top = ModelEntity(mesh: MeshGen.ring(inner: 0.28, outer: 0.3, segments: 64), materials: [HoloMat.holo(color, 0.6)])
            top.position.y = h
            pedestal.addChild(top)
        }
        stageBase.position.y = h
    }

    private func placeAt(_ m: simd_float4x4) {
        let p = SIMD3<Float>(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        let c = arView.cameraTransform.translation
        let yaw = atan2(c.x - p.x, c.z - p.z)
        var t = Transform()
        t.translation = p
        t.rotation = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
        placeAnchor?.removeFromParent()
        let a = AnchorEntity(world: t.matrix)
        a.addChild(pedestal)
        a.addChild(stageBase)
        let light = DirectionalLight()
        light.light.intensity = 2200
        light.orientation = simd_quatf(angle: -0.9, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: 0.5, axis: SIMD3(0, 1, 0))
        a.addChild(light)
        arView.scene.addAnchor(a)
        placeAnchor = a
        surfacePlane.isEnabled = true
        surfacePlane.position = p + SIMD3(0, 0.002, 0)
        buildPedestal(subject?.uiColor ?? UIColor(hex: 0x33e1ff))
    }

    func toggleSurface() {
        model.floorMode.toggle()
        buildPedestal(subject?.uiColor ?? UIColor(hex: 0x33e1ff))
        if let sm = subMenu { sm.position.y = stageHeight - 0.06 }
        model.showToast(model.floorMode ? "⬇ Еден: көрме биік тұғырда" : "▭ Үстел: көрме үстел бетінде")
    }

    // MARK: - Голограммалы мәзір (айнала доға)

    private func buildMenu() {
        menu.children.removeAll()
        let title = Holo.button(label: "AR СЫНЫП", sub: "Пәнді таңдаңыз — шымшыңыз немесе түртіңіз", w: 0.62, h: 0.13, color: UIColor(hex: 0x9a7bff))
        title.components.remove(InteractComponent.self)
        title.collision = nil
        title.position = SIMD3(0, 0.2, -1.0)
        menu.addChild(title)
        let n = SUBJECTS.count, R: Float = 1.0, span: Float = 0.92
        for (i, sub) in SUBJECTS.enumerated() {
            let a = (Float(i) - Float(n - 1) / 2) * (span / Float(n - 1))
            let b = Holo.button(icon: sub.icon, label: sub.name, sub: sub.tagline, w: 0.17, h: 0.21, color: sub.uiColor) { [weak self] in self?.openSubject(sub) }
            b.position = SIMD3(sin(a) * R, -0.02, -cos(a) * R)
            b.orientation = simd_quatf(angle: -a, axis: SIMD3(0, 1, 0))
            b.name = "bob|\(i)"
            menu.addChild(b)
        }
        for i in 0..<2 {
            let ring = ModelEntity(mesh: MeshGen.torusArc(R: 0.9 + Float(i) * 0.06, r: 0.003, arc: .pi * 0.9, tubular: 128, radial: 6), materials: [HoloMat.holo(UIColor(hex: 0x5ff0ff), 0.6)])
            ring.position = SIMD3(0, -0.2 - Float(i) * 0.03, 0)
            ring.name = "mspin|\(i == 1 ? 0.15 : -0.1)|\(Float.pi * 1.05)"
            ring.orientation = euler(.pi / 2, 0, .pi * 1.05)
            menu.addChild(ring)
        }
    }

    func showMenu() {
        model.phase = .menu
        closeSubject()
        let c = arView.cameraTransform
        var f = -SIMD3<Float>(c.matrix.columns.2.x, c.matrix.columns.2.y, c.matrix.columns.2.z)
        f.y = 0
        if simd_length(f) < 1e-4 { f = SIMD3(0, 0, -1) }
        f = simd_normalize(f)
        menu.position = c.translation - SIMD3(0, 0.08, 0)
        menu.orientation = simd_quatf(angle: atan2(-f.x, -f.z), axis: SIMD3(0, 1, 0))
        menu.isEnabled = true
        tweens.scaleIn(menu, dur: 0.6)
        Sfx.whoosh()
    }

    // MARK: - Пәндер

    private func closeSubject() {
        inst = nil; ctx = nil; subject = nil
        model.subjectTitle = nil
        stage?.removeFromParent(); stage = nil
        subMenu?.removeFromParent(); subMenu = nil
        grab = nil; hovered = nil; highlightSaved.removeAll()
        hideInfo()
    }

    func openSubject(_ sub: SubjectDef) {
        Sfx.ok()
        closeSubject()
        subject = sub
        model.phase = .subject
        model.subjectTitle = "\(sub.icon) \(sub.name)"
        tweens.add(0.35, { [weak self] k, _ in self?.menu.scale = SIMD3(repeating: max(0.01, 1 - k)) }, done: { [weak self] in
            if self?.model.phase == .subject { self?.menu.isEnabled = false }
        })
        buildPedestal(sub.uiColor)
        stageYaw = 0; stagePitch = 0
        stageBase.orientation = qIdentity
        let st = Entity()
        stageBase.addChild(st)
        stage = st
        tweens.scaleIn(st, dur: 0.9, ease: true)
        model.mode = .move
        let c = Ctx(stage: st, tweens: tweens, color: sub.uiColor, room: self)
        ctx = c
        inst = sub.create(c)
        model.showToast(sub.hint)
    }

    /// SABAQ Live мұғалімі ашқан пән: беткей әлі табылмаса — кейін, табылса — бірден ашылады.
    func request(subject id: String?) {
        model.requestedSubject = id
        if model.phase != .scanning { openRequestedSubject() }
    }

    func openRequestedSubject() {
        guard let id = model.requestedSubject, let sub = SUBJECTS.first(where: { $0.id == id }) else { return }
        model.requestedSubject = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            self?.openSubject(sub)
        }
    }

    func goHome() {
        guard model.phase == .subject else { return }
        Sfx.click()
        showMenu()
    }

    func replace() {
        closeSubject()
        menu.isEnabled = false
        placeAnchor?.removeFromParent(); placeAnchor = nil
        surfacePlane.isEnabled = false
        model.phase = .scanning
    }

    func buildSubMenu(_ items: [MenuItem], _ color: UIColor) {
        subMenu?.removeFromParent()
        let sm = Entity()
        let n = Float(items.count)
        let w = min(0.15, 0.74 / n - 0.012), gap: Float = 0.012
        let total = n * w + (n - 1) * gap
        for (i, it) in items.enumerated() {
            var btn: ModelEntity!
            btn = Holo.button(icon: it.icon, label: it.label, w: w, h: 0.1, color: it.color ?? color) { [weak self] in
                it.onPress()
                self?.markActive(btn)
            }
            btn.position = SIMD3(-total / 2 + w / 2 + Float(i) * (w + gap), 0, 0)
            sm.addChild(btn)
        }
        sm.position = SIMD3(0, stageHeight - 0.06, 0.42)
        placeAnchor?.addChild(sm)
        subMenu = sm
    }

    private func markActive(_ b: Entity) {
        guard let sm = subMenu else { return }
        for c in sm.children { c.beh?.active = c === b }
    }

    // MARK: - 3D ақпарат панелі

    func showInfo(_ title: String, _ text: String, _ obj: Entity?, _ color: UIColor) {
        hideInfo()
        let panel = Holo.infoPanel(title, text, w: 0.42, color: color)
        let b = Behavior()
        b.isButton = true
        b.onPress = { [weak self] in self?.hideInfo() }
        panel.components.set(InteractComponent(b: b))
        panel.generateCollisionShapes(recursive: false)
        var p: SIMD3<Float>
        if let obj { p = obj.position(relativeTo: nil) }
        else if let a = placeAnchor { p = a.position(relativeTo: nil) + SIMD3(0, stageHeight + 0.4, 0) }
        else { p = arView.cameraTransform.translation + SIMD3(0, 0, -1) }
        let c = arView.cameraTransform.translation
        var dir = c - p
        let dist = simd_length(dir)
        dir = dist > 0 ? dir / dist : SIMD3(0, 0, 1)
        p += dir * min(0.35, dist * 0.35)
        p.y += 0.16
        var right = simd_cross(SIMD3<Float>(0, 1, 0), dir)
        right = simd_length(right) > 1e-4 ? simd_normalize(right) : SIMD3(1, 0, 0)
        p += right * 0.22
        panel.position = p
        panel.orientation = facing(from: p, to: c)
        worldAnchor.addChild(panel)
        infoPanel = panel
        infoTimer = 14
        tweens.scaleIn(panel, dur: 0.3)
        Sfx.click()
    }

    func hideInfo() {
        infoPanel?.removeFromParent()
        infoPanel = nil
    }

    // MARK: - Басты цикл

    private func loop(_ dt: Float) {
        time += dt
        let camT = arView.cameraTransform
        let cam = camT.translation
        let m = camT.matrix
        Particles.camRight = simd_normalize(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z))
        Particles.camUp = simd_normalize(SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z))

        // қол жоғалса
        if hand != nil && Date().timeIntervalSince(lastHand) > 0.35 { handResult(nil) }
        handleInteraction(dt)

        if model.phase == .scanning { updateReticle() } else { reticle.isEnabled = false }

        // мәзір анимациясы
        if menu.isEnabled {
            for c in menu.children {
                let parts = c.name.split(separator: "|")
                if parts.first == "bob", parts.count == 2, let i = Float(parts[1]) {
                    c.position.y = -0.02 + sin(time * 1.4 + i) * 0.012
                } else if parts.first == "mspin", parts.count == 3, let sp = Float(parts[1]), let z0 = Float(parts[2]) {
                    c.orientation = euler(.pi / 2, 0, z0 + sp * time)
                }
            }
        }
        // субменю: активті түйме жарығы және камераға бұрылу (тек Y)
        if let sm = subMenu, let a = placeAnchor {
            for c in sm.children {
                if let b = c.beh, let h = b.holo, c !== hovered { h.setHover(b.active ? 0.6 : 0) }
            }
            let lc = a.convert(position: cam, from: nil)
            sm.orientation = eulerYXZ(subMenuTilt, atan2(lc.x - sm.position.x, lc.z - sm.position.z), 0)
        }
        for c in pedestal.children {
            let parts = c.name.split(separator: "|")
            if parts.first == "spin", parts.count == 2, let sp = Float(parts[1]) {
                c.orientation = simd_quatf(angle: sp * time, axis: SIMD3(0, 1, 0))
            }
        }
        if infoPanel != nil { infoTimer -= dt; if infoTimer < 0 { hideInfo() } }

        // екі саусақпен масштаб
        if wheelScale != 1, let st = stage {
            let target = (grab?.kind == .object ? grab?.obj : nil) ?? st
            let s = clampf(target.scale.x * wheelScale, 0.2, 6)
            target.scale = SIMD3(repeating: s)
            wheelScale = 1
        }
        tweens.update(dt)
        inst?.update(dt: dt, t: time)

        // камераға қарайтын жазулар
        let q = EntityQuery(where: .has(FaceCameraComponent.self))
        for e in arView.scene.performQuery(q) {
            guard e.isEnabled, let fc = e.components[FaceCameraComponent.self] else { continue }
            let p = e.position(relativeTo: nil)
            if fc.yawOnly {
                let d = cam - p
                e.setOrientation(simd_quatf(angle: atan2(d.x, d.z), axis: SIMD3(0, 1, 0)), relativeTo: nil)
            } else {
                e.setOrientation(facing(from: p, to: cam), relativeTo: nil)
            }
        }
    }

    private func surfaceHit(at p: CGPoint) -> ARRaycastResult? {
        if let r = arView.raycast(from: p, allowing: .existingPlaneGeometry, alignment: .horizontal).first { return r }
        return arView.raycast(from: p, allowing: .estimatedPlane, alignment: .horizontal).first
    }

    private func updateReticle() {
        let p = pointer.active && pointer.source == 2 ? pointer.pt : CGPoint(x: arView.bounds.midX, y: arView.bounds.midY)
        if let hit = surfaceHit(at: p) {
            let m = hit.worldTransform
            let pos = SIMD3<Float>(m.columns.3.x, m.columns.3.y, m.columns.3.z)
            reticle.isEnabled = true
            reticle.position = pos + SIMD3(0, 0.003, 0)
            reticle.scale = SIMD3(repeating: 0.8 + 0.1 * sin(time * 5))
            surfacePlane.isEnabled = true
            surfacePlane.position = pos + SIMD3(0, 0.001, 0)
            if !model.surfaceFound { model.surfaceFound = true }
            // еден не үстел: камерадан биіктігі бойынша
            let h = arView.cameraTransform.translation.y - pos.y
            let floor = h > 0.95
            if floor != model.floorMode { model.floorMode = floor }
        } else {
            reticle.isEnabled = false
        }
    }

    // MARK: - Енгізу (сенсор + қол) — сайттағы handleInteraction

    private func ndc(_ p: CGPoint) -> SIMD2<Float> {
        let b = arView.bounds
        guard b.width > 0 else { return .zero }
        return SIMD2(Float(p.x / b.width) * 2 - 1, -(Float(p.y / b.height) * 2 - 1))
    }

    func pointerRay() -> (SIMD3<Float>, SIMD3<Float>)? {
        guard pointer.active, let r = arView.ray(through: pointer.pt) else { return nil }
        return (r.origin, r.direction)
    }

    private func readInput() {
        if touch.active {
            pointer.active = true; pointer.source = 1
            pointer.down = touch.down || touch.pending
            touch.pending = false
            pointer.pt = touch.pt; pointer.scale = 0; pointer.roll = 0
            if !touch.down, let e = touchEnd, Date().timeIntervalSince(e) > 0.12 { touch.active = false }
        } else if let h = hand, model.handEnabled {
            pointer.active = true; pointer.source = 2
            pointer.down = h.pinching
            pointer.pt = h.point; pointer.scale = h.scale; pointer.roll = h.roll
        } else {
            pointer.active = false; pointer.down = false; pointer.source = 0
        }
    }

    private func pick() -> Hit? {
        let hits = arView.hitTest(pointer.pt, query: .all, mask: .all).sorted { $0.distance < $1.distance }
        var best: Hit? = nil
        var shell: Hit? = nil
        for h in hits {
            guard let it = h.entity.interactiveAncestor, it.visibleDeep() else { continue }
            let hit = Hit(obj: it, point: h.position, distance: h.distance)
            if it.beh?.isButton == true { return hit }
            if it.beh?.shell == true { if shell == nil { shell = hit }; continue }
            if best == nil { best = hit }
        }
        return best ?? shell
    }

    private func setHover(_ e: Entity?) {
        if hovered === e { return }
        if let o = hovered { highlight(o, false) }
        hovered = e
        if let e { highlight(e, true) }
    }

    private func highlight(_ e: Entity, _ on: Bool) {
        if let h = e.beh?.holo { h.setHover(on ? 1 : 0); return }
        func walk(_ x: Entity) {
            if let m = x as? ModelEntity, var mc = m.model, !m.name.hasPrefix("dyn") {
                let id = ObjectIdentifier(m)
                if on {
                    highlightSaved[id] = mc.materials
                    mc.materials = mc.materials.map { mat -> RealityKit.Material in
                        if var p = mat as? PhysicallyBasedMaterial {
                            p.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: UIColor(hex: 0x2a7090))
                            p.emissiveIntensity = 1
                            return p
                        }
                        return mat
                    }
                    m.model = mc
                } else if let saved = highlightSaved[id] {
                    mc.materials = saved
                    m.model = mc
                    highlightSaved[id] = nil
                }
            }
            for c in x.children { walk(c) }
        }
        walk(e)
    }

    private func handleInteraction(_ dt: Float) {
        readInput()
        if !pointer.active {
            setHover(nil)
            if grab != nil { endGrab() }
            wasDown = false
            return
        }
        let p: Hit? = (grab == nil && model.phase != .scanning) ? pick() : nil
        if grab == nil { setHover(p?.obj) }
        let down = pointer.down
        if down && !wasDown { onPressStart(p) }
        else if down && grab != nil { onDrag() }
        else if !down && wasDown { onPressEnd() }
        wasDown = down
    }

    private func onPressStart(_ p: Hit?) {
        press = (Date(), ndc(pointer.pt), p?.obj, false)
        if model.phase == .scanning {
            if reticle.isEnabled {
                var t = Transform()
                t.translation = reticle.position - SIMD3(0, 0.003, 0)
                placeAt(t.matrix)
                Sfx.ok(); haptic(.medium)
                showMenu()
                openRequestedSubject()
            }
            return
        }
        if let p, let b = p.obj.beh, b.isButton {
            Sfx.click(); haptic(.light)
            press?.button = true
            b.onPress?()
            return
        }
        if let p, let b = p.obj.beh, b.grab || b.grabTarget != nil {
            let target = b.grabTarget ?? p.obj
            let wp = target.position(relativeTo: nil)
            var g = Grab(kind: .object)
            g.obj = target
            g.dist = p.distance
            g.offset = wp - p.point
            g.scale0 = pointer.scale; g.roll0 = pointer.roll
            g.ndc0 = ndc(pointer.pt)
            g.s0 = target.scale.x
            g.wq0 = target.orientation(relativeTo: nil)
            grab = g
            if model.mode == .move { Sfx.grab(); haptic(.light); target.beh?.onGrab?() }
            return
        }
        if let p { grab = Grab(kind: .tapOnly, obj: p.obj); return }
        // бос кеңістік: пәннің өз әрекеті (ауада сызу) немесе көрмені айналдыру
        if let inst, let r = arView.ray(through: pointer.pt), inst.onEmptyPress(origin: r.origin, dir: r.direction) {
            grab = Grab(kind: .custom); return
        }
        if let st = stage {
            var g = Grab(kind: .stage)
            g.ndc0 = ndc(pointer.pt); g.ry0 = stageYaw; g.s0 = st.scale.x; g.rx0 = stagePitch
            grab = g
        }
    }

    private func onDrag() {
        guard var g = grab else { return }
        let n = ndc(pointer.pt)
        let dx = n.x - g.ndc0.x, dy = n.y - g.ndc0.y
        switch g.kind {
        case .stage:
            guard let st = stage else { return }
            if model.mode == .scale { st.scale = SIMD3(repeating: clampf(g.s0 * exp(dy * 1.5), 0.3, 3)) }
            else {
                stageYaw = g.ry0 + dx * 3.2
                stageBase.orientation = simd_quatf(angle: stageYaw, axis: SIMD3(0, 1, 0))
                if model.mode == .rotate {
                    stagePitch = clampf(g.rx0 - dy * 2, -1.2, 1.2)
                    st.orientation = simd_quatf(angle: stagePitch, axis: SIMD3(1, 0, 0))
                }
            }
            return
        case .custom:
            if let r = arView.ray(through: pointer.pt) { inst?.onEmptyDrag(origin: r.origin, dir: r.direction) }
            return
        case .tapOnly:
            return
        case .object:
            break
        }
        guard let o = g.obj, let ud = o.beh else { return }
        if hypot(dx, dy) > 0.02 { g.moved = true; grab = g }
        let camQ = arView.cameraTransform.rotation
        if model.mode == .move && !ud.noMove {
            var dist = g.dist
            if pointer.source == 2 && g.scale0 > 0 && pointer.scale > 0 {
                // қол камераға жақындаса — объект жақындайды
                dist = g.dist * clampf(pow(g.scale0 / pointer.scale, 1.6), 0.35, 2.6)
            }
            guard let r = arView.ray(through: pointer.pt) else { return }
            var v = r.origin + r.direction * dist + g.offset
            ud.constrain?(&v)
            o.setPosition(v, relativeTo: nil)
            if pointer.source == 2 && !ud.noRoll {
                var dr = pointer.roll - g.roll0
                dr = atan2(sin(dr), cos(dr))
                let fwd = camQ.act(SIMD3<Float>(0, 0, -1))
                o.setOrientation(simd_quatf(angle: -dr * ud.rollGain, axis: fwd) * g.wq0, relativeTo: nil)
            }
            ud.onDrag?()
        } else if model.mode == .rotate || (model.mode == .move && ud.noMove) {
            let right = camQ.act(SIMD3<Float>(1, 0, 0))
            let qa = simd_quatf(angle: dx * 4, axis: SIMD3(0, 1, 0))
            let qb = simd_quatf(angle: ud.yawOnly ? 0 : -dy * 4, axis: simd_normalize(right))
            o.setOrientation(qa * qb * g.wq0, relativeTo: nil)
            ud.onDrag?()
        } else if model.mode == .scale {
            o.scale = SIMD3(repeating: clampf(g.s0 * exp(dy * 2), 0.2, 6))
        }
    }

    private func onPressEnd() {
        let dt = press.map { Date().timeIntervalSince($0.t) } ?? 10
        let moved = press.map { simd_distance($0.ndc, ndc(pointer.pt)) } ?? 1
        let isTap = press != nil && press?.button == false && dt < 0.45 && moved < 0.05
        if grab?.kind == .custom { inst?.onEmptyRelease() }
        if let g = grab, g.kind == .object, let o = g.obj, model.mode == .move {
            o.beh?.onRelease?()
            if g.moved { Sfx.drop() }
        }
        if isTap, let o = press?.obj, let ud = o.beh {
            var tgt: Entity = o
            if ud.onTap == nil, let gt = ud.grabTarget, gt.beh?.onTap != nil { tgt = gt }
            if let tap = tgt.beh?.onTap { tap() }
            else if let info = ud.info { showInfo(info.0, info.1, o, subject?.uiColor ?? .cyan) }
        } else if isTap && press?.obj == nil && infoPanel != nil {
            hideInfo()
        }
        grab = nil; press = nil
    }

    private func endGrab() {
        if let g = grab, g.kind == .object { g.obj?.beh?.onRelease?() }
        if grab?.kind == .custom { inst?.onEmptyRelease() }
        grab = nil
    }

    // MARK: - Сенсорлы экран

    private func setupGestures() {
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(onTouch(_:)))
        lp.minimumPressDuration = 0
        lp.allowableMovement = .greatestFiniteMagnitude
        lp.delegate = self
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(onPinch(_:)))
        pinch.delegate = self
        arView.addGestureRecognizer(lp)
        arView.addGestureRecognizer(pinch)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }

    @objc private func onTouch(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: arView)
        switch g.state {
        case .began:
            touch.active = true; touch.down = true; touch.pending = true; touch.pt = p; touchEnd = nil
        case .changed:
            if g.numberOfTouches == 1 { touch.pt = p }
        case .ended, .cancelled, .failed:
            touch.down = false; touchEnd = Date()
        default: break
        }
    }

    @objc private func onPinch(_ g: UIPinchGestureRecognizer) {
        guard g.state == .changed else { return }
        wheelScale *= Float(g.scale)
        g.scale = 1
    }

    // MARK: - Қол (Apple Vision)

    private func handResult(_ s: HandSample?) {
        guard model.handEnabled, let s else {
            if hand != nil { hand = nil }
            if model.handVisible { model.handVisible = false; model.handPinch = false; model.fistProgress = 0; model.handJoints = [] }
            fistTime = 0
            return
        }
        hand = s
        lastHand = Date()
        model.handVisible = true
        model.handPoint = s.point
        model.handPinch = s.pinching
        model.pinchAmt = s.pinchAmt
        model.handJoints = s.joints
        // жұдырықты ұстау → мәзірге оралу
        if s.fist && model.phase == .subject && grab == nil {
            fistTime += 1.0 / 24.0
            model.fistProgress = min(1, fistTime / 1.2)
            if fistTime >= 1.2 { fistTime = 0; model.fistProgress = 0; goHome() }
        } else if fistTime != 0 {
            fistTime = 0; model.fistProgress = 0
        }
    }

    func haptic(_ s: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: s).impactOccurred()
    }
}
