import ARKit
import RealityKit
import Combine
import UIKit
import AudioToolbox
import SwiftUI
import simd

/// ARSession делегаты (main кезекте шақырылады)
final class SessionDelegate: NSObject, ARSessionDelegate {
    var onFrame: ((ARFrame) -> Void)?
    var onTracking: ((ARCamera.TrackingState) -> Void)?

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        onFrame?(frame)
    }
    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        onTracking?(camera.trackingState)
    }
}

/// AR сыныптың барлық логикасы: орналастыру, мәзір, пәндер, енгізу (саусақ және қол)
@MainActor
final class Classroom: NSObject, UIGestureRecognizerDelegate {
    let model: AppModel
    let arView: ARView
    private let sessionDelegate = SessionDelegate()
    private let hands = HandTracker()

    private var anchor: AnchorEntity?
    let root = Entity()                // орналастырылған сынып (масштабталады)
    private let reticle = Entity()
    private var menu: HoloMenu?
    private var space: SubjectSpace?
    private(set) var subject: Subject?
    private var updateSub: Cancellable?
    private var time: Float = 0
    private var placedScale: Float = 1
    private var lastFrameTime: TimeInterval = 0

    // енгізу күйі
    private var downPoint: CGPoint = .zero
    private var downEntity: Entity?
    private var moved = false
    private var dragEntity: Entity?
    private var dragDist: Float = 0
    private var dragOffset = SIMD3<Float>(0, 0, 0)
    private var hoverEntity: Entity?
    private var handPinching = false
    private var smoothPoint: CGPoint?
    private var fistTime: Double = 0
    private var lastHandTime = Date()

    init(model: AppModel) {
        self.model = model
        InteractComponent.registerComponent()
        FaceCameraComponent.registerComponent()
        arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        super.init()
        arView.renderOptions.insert(.disableMotionBlur)
        arView.renderOptions.insert(.disableDepthOfField)
        setupReticle()
        setupGestures()
        setupCoaching()

        sessionDelegate.onFrame = { [weak self] frame in
            MainActor.assumeIsolated { _ = self?.onFrame(frame) }
        }
        sessionDelegate.onTracking = { [weak self] st in
            MainActor.assumeIsolated { _ = self?.onTracking(st) }
        }
        arView.session.delegate = sessionDelegate
        hands.onResult = { [weak self] s in
            Task { @MainActor in self?.handUpdate(s) }
        }
        updateSub = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] e in
            let dt = Float(e.deltaTime)
            MainActor.assumeIsolated { _ = self?.update(dt: dt) }
        }
    }

    // MARK: - Сессия

    private var running = false

    func start() {
        guard !running else { return }
        running = true
        let c = ARWorldTrackingConfiguration()
        c.planeDetection = [.horizontal, .vertical]
        c.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            c.sceneReconstruction = .mesh
            model.hasLiDAR = true
            arView.environment.sceneUnderstanding.options.insert(.occlusion)
        }
        arView.session.run(c)
    }

    func pause() { arView.session.pause(); running = false }

    private func setupCoaching() {
        let coach = ARCoachingOverlayView()
        coach.session = arView.session
        coach.goal = .horizontalPlane
        coach.activatesAutomatically = true
        coach.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.addSubview(coach)
    }

    private func setupReticle() {
        let ring = Make.model(MeshGen.ring(inner: 0.085, outer: 0.1), Mat.glow(UIColor(hex: 0x33e1ff), opacity: 0.9))
        let dot = Make.model(MeshGen.ring(inner: 0.0, outer: 0.015), Mat.glow(.white, opacity: 0.9))
        let outer = Make.model(MeshGen.ring(inner: 0.14, outer: 0.15, segments: 48), Mat.glow(UIColor(hex: 0x33e1ff), opacity: 0.5))
        outer.name = "outer"
        reticle.addChild(ring); reticle.addChild(dot); reticle.addChild(outer)
        let a = AnchorEntity(world: matrix_identity_float4x4)
        a.addChild(reticle)
        reticle.isEnabled = false
        arView.scene.addAnchor(a)
    }

    // MARK: - Кадр және жаңарту

    private func onFrame(_ frame: ARFrame) {
        if model.handEnabled {
            hands.process(frame: frame, viewSize: arView.bounds.size)
        }
    }

    private func onTracking(_ st: ARCamera.TrackingState) {
        switch st {
        case .limited(.excessiveMotion): model.showToast("Телефонды баяуырақ қозғаңыз")
        case .limited(.insufficientFeatures): model.showToast("Жарығы жақсырақ, бедері бар бетке бағыттаңыз")
        default: break
        }
    }

    private func update(dt: Float) {
        time += dt
        let cam = arView.cameraTransform.translation

        if model.phase == .scanning { updateReticle() }

        // Камераға бұрылатын ентитилер
        let q = EntityQuery(where: .has(FaceCameraComponent.self))
        for e in arView.scene.performQuery(q) {
            guard e.isEnabled else { continue }
            let p = e.position(relativeTo: nil)
            let d = cam - p
            let yaw = atan2(d.x, d.z)
            e.setOrientation(simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0)), relativeTo: nil)
        }

        menu?.update(dt: dt, time: time)
        space?.update(dt: dt, time: time)
        subject?.time += dt
        subject?.update(dt: dt)

        // Қол көрінбей қалса
        if model.handVisible && Date().timeIntervalSince(lastHandTime) > 0.6 {
            handUpdate(nil)
        }
    }

    private func centerPoint() -> CGPoint { CGPoint(x: arView.bounds.midX, y: arView.bounds.midY) }

    private func surfaceHit(at p: CGPoint) -> ARRaycastResult? {
        if let r = arView.raycast(from: p, allowing: .existingPlaneGeometry, alignment: .horizontal).first { return r }
        return arView.raycast(from: p, allowing: .estimatedPlane, alignment: .horizontal).first
    }

    private func updateReticle() {
        let p = model.handVisible ? model.handPoint : centerPoint()
        if let hit = surfaceHit(at: p) {
            reticle.isEnabled = true
            reticle.setTransformMatrix(hit.worldTransform, relativeTo: nil)
            if let o = reticle.findEntity(named: "outer") {
                let s = 1 + 0.08 * sin(time * 4)
                o.scale = SIMD3<Float>(s, 1, s)
            }
            if !model.surfaceFound {
                model.surfaceFound = true
                model.hint = "Бет табылды! Сыныпты орналастыру үшін экранды түртіңіз немесе саусақпен шымшыңыз 🤏"
            }
        } else {
            reticle.isEnabled = false
        }
    }

    // MARK: - Орналастыру

    private func place(at p: CGPoint) {
        guard let hit = surfaceHit(at: p) ?? surfaceHit(at: centerPoint()) else {
            model.showToast("Бет әлі табылмады — телефонды баяу жылжытыңыз")
            return
        }
        let m = hit.worldTransform
        let pos = SIMD3<Float>(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        let cam = arView.cameraTransform.translation
        let height = cam.y - pos.y
        placedScale = height > 0.95 ? 1.0 : 0.45   // еден → толық өлшем, үстел → кішірейтілген
        let yaw = atan2(cam.x - pos.x, cam.z - pos.z)
        var t = Transform()
        t.translation = pos
        t.rotation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        anchor?.removeFromParent()
        let a = AnchorEntity(world: t.matrix)
        root.removeFromParent()
        root.scale = SIMD3<Float>(repeating: placedScale)
        root.addChild(Make.light())
        a.addChild(root)
        arView.scene.addAnchor(a)
        anchor = a
        reticle.isEnabled = false

        let menuY = min(1.6, max(0.35, (height - 0.2) / placedScale))
        let mnu = HoloMenu(height: menuY) { [weak self] kind in self?.open(kind) }
        root.addChild(mnu.root)
        menu = mnu
        mnu.show()
        model.phase = .menu
        model.hint = ""
        playClick(1113); haptic(.medium)
        model.showToast(placedScale < 1 ? "Үстел режимі: сынып кішірейтілді" : "Еден режимі: айналып жүріп көріңіз 🚶")
    }

    func replace() {
        closeSubject()
        menu?.root.removeFromParent(); menu = nil
        anchor?.removeFromParent(); anchor = nil
        root.children.removeAll()
        model.phase = .scanning
        model.surfaceFound = false
        model.closeInfo()
        model.hint = "Жаңа орынды таңдаңыз: телефонды бетке бағыттаңыз"
    }

    // MARK: - Пәндер

    func open(_ kind: SubjectKind) {
        guard model.phase == .menu else { return }
        playClick(1104); haptic(.medium)
        menu?.hide()
        let sp = SubjectSpace(kind: kind)
        let subj = kind.make(self)
        sp.content.addChild(subj.root)
        var specs = subj.buttons()
        specs.insert(ButtonSpec(icon: "🏠", title: "Мәзір", action: { [weak self] in self?.goHome() }), at: 0)
        sp.setButtons(specs)
        root.addChild(sp.root)
        sp.show()
        space = sp
        subject = subj
        model.phase = .subject
        model.subjectTitle = kind.title
        model.subjectColor = Color(uiColor: kind.color)
        if let w = subj.welcome { model.showInfo(w.0, w.1) } else { model.closeInfo() }
    }

    func goHome() {
        guard model.phase == .subject else { return }
        playClick(1104); haptic(.light)
        closeSubject()
        menu?.show()
        model.phase = .menu
    }

    private func closeSubject() {
        if let sp = space {
            sp.hide()
            let r = sp.root
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { r.removeFromParent() }
        }
        space = nil
        subject = nil
        dragEntity = nil
        model.subjectTitle = nil
        model.closeInfo()
    }

    // MARK: - Енгізу: ортақ логика

    private func interactive(at p: CGPoint) -> Entity? {
        let hits = arView.hitTest(p, query: .all, mask: .all).sorted { $0.distance < $1.distance }
        for h in hits {
            if let e = h.entity.interactiveAncestor, e.isEnabled, e.isActive { return e }
        }
        return nil
    }

    private func pointerDown(_ p: CGPoint) {
        downPoint = p
        moved = false
        downEntity = model.phase == .scanning ? nil : interactive(at: p)
        if let e = downEntity, let c = e.components[InteractComponent.self], c.grabbable {
            startDrag(e, at: p)
        }
    }

    private func pointerMove(_ p: CGPoint, threshold: CGFloat) {
        if hypot(p.x - downPoint.x, p.y - downPoint.y) > threshold { moved = true }
        if let e = dragEntity, moved, let ray = arView.ray(through: p) {
            e.setPosition(ray.origin + ray.direction * dragDist + dragOffset, relativeTo: nil)
        }
    }

    private func pointerUp(_ p: CGPoint) {
        if let e = dragEntity {
            dragEntity = nil
            if moved { subject?.didDrop(e); return }
        }
        if !moved { tap(at: p, entity: downEntity) }
        downEntity = nil
    }

    private func startDrag(_ e: Entity, at p: CGPoint) {
        guard let ray = arView.ray(through: p) else { return }
        let wp = e.position(relativeTo: nil)
        dragDist = simd_dot(wp - ray.origin, ray.direction)
        dragOffset = wp - (ray.origin + ray.direction * dragDist)
        dragEntity = e
        subject?.didGrab(e)
        haptic(.light)
    }

    private func tap(at p: CGPoint, entity: Entity?) {
        if model.phase == .scanning { place(at: p); return }
        guard let e = entity, let c = e.components[InteractComponent.self] else {
            model.closeInfo()
            return
        }
        pulse(e)
        if c.isButton { playClick(1104); haptic(.medium) } else { playClick(1105); haptic(.light) }
        if !c.title.isEmpty { model.showInfo(c.title, c.info) }
        if let a = c.action { a() }
        subject?.didTap(e)
    }

    func pulse(_ e: Entity) {
        let base = e.transform
        var big = base
        big.scale = base.scale * 1.12
        e.move(to: big, relativeTo: e.parent, duration: 0.1, timingFunction: .easeOut)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) { [weak e] in
            guard let e else { return }
            var t = e.transform
            t.scale = base.scale
            e.move(to: t, relativeTo: e.parent, duration: 0.12, timingFunction: .easeIn)
        }
    }

    // MARK: - Саусақпен басқару

    private func setupGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(onTap(_:)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(onPan(_:)))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(onPinch(_:)))
        let rot = UIRotationGestureRecognizer(target: self, action: #selector(onRotate(_:)))
        pinch.delegate = self; rot.delegate = self
        for g in [tap, pan, pinch, rot] as [UIGestureRecognizer] { arView.addGestureRecognizer(g) }
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }

    @objc private func onTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: arView)
        pointerDown(p); pointerUp(p)
    }

    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: arView)
        switch g.state {
        case .began:
            let tr = g.translation(in: arView)
            pointerDown(CGPoint(x: p.x - tr.x, y: p.y - tr.y))
            pointerMove(p, threshold: 6)
        case .changed: pointerMove(p, threshold: 6)
        case .ended, .cancelled, .failed: pointerUp(p)
        default: break
        }
    }

    @objc private func onPinch(_ g: UIPinchGestureRecognizer) {
        guard anchor != nil, g.state == .changed else { return }
        let s = min(2.5, max(0.15, root.scale.x * Float(g.scale)))
        root.scale = SIMD3<Float>(repeating: s)
        g.scale = 1
    }

    @objc private func onRotate(_ g: UIRotationGestureRecognizer) {
        guard anchor != nil, g.state == .changed else { return }
        root.orientation = simd_quatf(angle: -Float(g.rotation), axis: SIMD3<Float>(0, 1, 0)) * root.orientation
        g.rotation = 0
    }

    // MARK: - Қол қимылдарымен басқару (Apple Vision)

    private func handUpdate(_ s: HandSample?) {
        guard model.handEnabled, let s else {
            if handPinching { handPinching = false; pointerUp(model.handPoint) }
            if model.handVisible { model.handVisible = false; model.handPinch = false; model.fistProgress = 0 }
            setHover(nil)
            smoothPoint = nil
            fistTime = 0
            return
        }
        lastHandTime = Date()
        // тегістеу
        let a: CGFloat = 0.45
        let sp: CGPoint
        if let old = smoothPoint { sp = CGPoint(x: old.x + (s.point.x - old.x) * a, y: old.y + (s.point.y - old.y) * a) } else { sp = s.point }
        smoothPoint = sp
        model.handVisible = true
        model.handPoint = sp
        model.handPinch = s.pinching

        // жұдырық → мәзірге оралу
        if s.fist && model.phase == .subject {
            fistTime += 1.0 / 20.0
            model.fistProgress = min(1, fistTime / 1.2)
            if fistTime >= 1.2 { fistTime = 0; model.fistProgress = 0; goHome(); return }
        } else {
            fistTime = 0
            if model.fistProgress != 0 { model.fistProgress = 0 }
        }

        if s.pinching && !handPinching {
            handPinching = true
            setHover(nil)
            pointerDown(sp)
        } else if s.pinching && handPinching {
            pointerMove(sp, threshold: 40)
        } else if !s.pinching && handPinching {
            handPinching = false
            pointerUp(sp)
        } else if model.phase != .scanning {
            let e = interactive(at: sp)
            setHover(e)
        }
    }

    private func setHover(_ e: Entity?) {
        if hoverEntity === e { return }
        if let old = hoverEntity, old.components[InteractComponent.self]?.isButton == true {
            old.scale = SIMD3<Float>(repeating: 1)
        }
        hoverEntity = e
        if let e, e.components[InteractComponent.self]?.isButton == true {
            e.scale = SIMD3<Float>(repeating: 1.12)
            haptic(.soft)
        }
    }

    // MARK: - Дыбыс пен діріл

    func playClick(_ id: SystemSoundID) { AudioServicesPlaySystemSound(id) }

    func haptic(_ s: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: s).impactOccurred()
    }
}
