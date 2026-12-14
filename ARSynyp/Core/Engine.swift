import RealityKit
import UIKit
import AVFoundation
import simd

// MARK: - Математика көмекшілері

@inline(__always) func clampf(_ v: Float, _ a: Float, _ b: Float) -> Float { max(a, min(b, v)) }
@inline(__always) func lerpf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
@inline(__always) func easeOut(_ t: Float) -> Float { 1 - pow(1 - t, 3) }
@inline(__always) func easeInOut(_ t: Float) -> Float { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
@inline(__always) func rnd() -> Float { Float.random(in: 0..<1) }
@inline(__always) func lerp3(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }

func randomDirection() -> SIMD3<Float> {
    let u = (rnd() - 0.5) * 2
    let t = rnd() * 2 * .pi
    let f = sqrt(max(0, 1 - u * u))
    return SIMD3(f * cos(t), u, f * sin(t))
}

/// three.js Euler (XYZ реті) → кватернион
func euler(_ x: Float, _ y: Float, _ z: Float) -> simd_quatf {
    simd_quatf(angle: x, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: y, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: z, axis: SIMD3(0, 0, 1))
}
/// YXZ реті
func eulerYXZ(_ x: Float, _ y: Float, _ z: Float) -> simd_quatf {
    simd_quatf(angle: y, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: x, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: z, axis: SIMD3(0, 0, 1))
}
let qIdentity = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))

/// +Z осі камераға қарайтын бағыт (жазық панельдер үшін)
func facing(from p: SIMD3<Float>, to c: SIMD3<Float>) -> simd_quatf {
    var d = c - p
    if simd_length(d) < 1e-5 { return qIdentity }
    d = simd_normalize(d)
    let yaw = atan2(d.x, d.z)
    let pitch = -asin(clampf(d.y, -1, 1))
    return simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0))
}

extension UIColor {
    static func hsl(_ h: CGFloat, _ s: CGFloat, _ l: CGFloat) -> UIColor {
        let hh = h - floor(h)
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q
        func f(_ t0: CGFloat) -> CGFloat {
            var t = t0
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1 / 6 { return p + (q - p) * 6 * t }
            if t < 1 / 2 { return q }
            if t < 2 / 3 { return p + (q - p) * (2 / 3 - t) * 6 }
            return p
        }
        return UIColor(red: f(hh + 1 / 3), green: f(hh), blue: f(hh - 1 / 3), alpha: 1)
    }
    var hslSaturation: CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let mx = max(r, g, b), mn = min(r, g, b)
        let l = (mx + mn) / 2
        if mx == mn { return 0 }
        let d = mx - mn
        return l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
    }
    func scaled(_ k: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: min(1, r * k), green: min(1, g * k), blue: min(1, b * k), alpha: a)
    }
}

// MARK: - Tweens (сайттағыдай)

@MainActor
final class Tweens {
    private struct T { var t: Float; let dur: Float; let fn: (Float, Float) -> Void; let done: (() -> Void)? }
    private var list: [T] = []

    func add(_ dur: Float, _ fn: @escaping (Float, Float) -> Void, done: (() -> Void)? = nil) {
        list.append(T(t: 0, dur: dur, fn: fn, done: done))
    }
    func update(_ dt: Float) {
        var i = list.count - 1
        while i >= 0 {
            if i >= list.count { i -= 1; continue }
            list[i].t += dt
            let tw = list[i]
            let k = min(1, tw.t / tw.dur)
            tw.fn(easeInOut(k), k)
            if k >= 1 {
                if i < list.count { list.remove(at: i) }
                tw.done?()
            }
            i -= 1
        }
    }
    func moveTo(_ e: Entity, _ p: SIMD3<Float>, dur: Float = 0.8, done: (() -> Void)? = nil) {
        let from = e.position
        add(dur, { k, _ in e.position = lerp3(from, p, k) }, done: done)
    }
    func scaleIn(_ e: Entity, dur: Float = 0.6, ease: Bool = false) {
        e.scale = SIMD3(repeating: 0.01)
        add(dur) { k, raw in let v = ease ? easeOut(raw) : k; e.scale = SIMD3(repeating: max(0.01, v)) }
    }
    func clear() { list.removeAll() }
}

// MARK: - Бөлшектер жүйесі (камераға қараған жарқыл квадраттары)

@MainActor
final class Particles {
    /// Әр кадрда Classroom жаңартады (әлемдік координатада)
    static var camRight = SIMD3<Float>(1, 0, 0)
    static var camUp = SIMD3<Float>(0, 1, 0)

    private struct P { var p: SIMD3<Float>; var v: SIMD3<Float>; var key: Int; var life: Float; var maxLife: Float; var size: Float; var grav: Float; var drag: Float }
    let root = Entity()
    private var list: [P] = []
    private let maxCount: Int
    private let baseSize: Float
    private let soft: Bool
    private var buckets: [Int: ModelEntity] = [:]
    private var colors: [Int: UIColor] = [:]

    init(max: Int = 600, size: Float = 0.02, soft: Bool = false) {
        maxCount = max; baseSize = size; self.soft = soft
    }

    var count: Int { list.count }

    func emit(_ p: SIMD3<Float>, _ v: SIMD3<Float>, _ color: UIColor, life: Float = 1.5, size: Float? = nil, gravity: Float = 0, drag: Float = 0) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let key = (Int(r * 15.99) << 8) | (Int(g * 15.99) << 4) | Int(b * 15.99)
        if colors[key] == nil { colors[key] = color }
        let item = P(p: p, v: v, key: key, life: life, maxLife: life, size: size ?? baseSize, grav: gravity, drag: drag)
        if list.count < maxCount { list.append(item) } else { list[Int.random(in: 0..<maxCount)] = item }
    }
    func emit(_ p: SIMD3<Float>, _ v: SIMD3<Float>, _ hex: UInt32, life: Float = 1.5, size: Float? = nil, gravity: Float = 0, drag: Float = 0) {
        emit(p, v, UIColor(hex: hex), life: life, size: size, gravity: gravity, drag: drag)
    }

    func update(_ dt: Float) {
        var i = 0
        while i < list.count {
            list[i].life -= dt
            if list[i].life <= 0 { list.swapAt(i, list.count - 1); list.removeLast(); continue }
            let d = 1 - list[i].drag * dt
            list[i].v.x *= d
            list[i].v.y = list[i].v.y * d - list[i].grav * dt
            list[i].v.z *= d
            list[i].p += list[i].v * dt
            i += 1
        }
        render()
    }

    func clear() { list.removeAll(); render() }

    private func render() {
        // камера осьтерін жергілікті координатаға аудару
        var right = root.convert(direction: Particles.camRight, from: nil)
        var up = root.convert(direction: Particles.camUp, from: nil)
        if simd_length(right) < 1e-6 { right = SIMD3(1, 0, 0) } else { right = simd_normalize(right) }
        if simd_length(up) < 1e-6 { up = SIMD3(0, 1, 0) } else { up = simd_normalize(up) }
        var groups: [Int: [Int]] = [:]
        for (i, p) in list.enumerated() { groups[p.key, default: []].append(i) }
        for (key, e) in buckets where groups[key] == nil { e.isEnabled = false }
        for (key, idxs) in groups {
            var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], ind: [UInt32] = []
            pos.reserveCapacity(idxs.count * 4)
            for i in idxs {
                let p = list[i]
                let f = p.life / p.maxLife
                let s = p.size * 0.6 * min(1, f * 3) * 0.5
                let r = right * s, u = up * s
                let b = UInt32(pos.count)
                pos.append(p.p - r - u); pos.append(p.p + r - u); pos.append(p.p + r + u); pos.append(p.p - r + u)
                uv.append(SIMD2(0, 0)); uv.append(SIMD2(1, 0)); uv.append(SIMD2(1, 1)); uv.append(SIMD2(0, 1))
                for _ in 0..<4 { nor.append(SIMD3(0, 0, 1)) }
                ind.append(contentsOf: [b, b + 1, b + 2, b, b + 2, b + 3])
            }
            let mesh = MeshGen.build(pos, nor, uv, ind)
            if let e = buckets[key] {
                e.model?.mesh = mesh
                e.isEnabled = true
            } else {
                let c = colors[key] ?? .white
                let e = ModelEntity(mesh: mesh, materials: [HoloMat.glow(c, opacity: soft ? 0.75 : 1)])
                buckets[key] = e
                root.addChild(e)
            }
        }
    }
}

/// Найзағай нүктелері
func lightningPoints(_ a: SIMD3<Float>, _ b: SIMD3<Float>, segs: Int = 14, jitter: Float = 0.03) -> [SIMD3<Float>] {
    var pts: [SIMD3<Float>] = []
    for i in 0...segs {
        let t = Float(i) / Float(segs)
        var p = lerp3(a, b, t)
        if i > 0 && i < segs {
            let j = jitter * sin(.pi * t)
            p += SIMD3((rnd() - 0.5) * j, (rnd() - 0.5) * j, (rnd() - 0.5) * j)
        }
        pts.append(p)
    }
    return pts
}

// MARK: - Дыбыс (сайттағы осциллятор «шертулері»)

final class Synth: @unchecked Sendable {
    static let shared = Synth()
    private let engine = AVAudioEngine()
    private var node: AVAudioSourceNode!
    private let lock = NSLock()
    private struct Voice { var freq: Double; var phase: Double; var t: Double; var dur: Double; var type: Int; var vol: Double }
    private var voices: [Voice] = []
    private var sr: Double = 44100
    private var started = false

    private init() {
        let fmt = engine.outputNode.inputFormat(forBus: 0)
        sr = fmt.sampleRate > 0 ? fmt.sampleRate : 44100
        let mono = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        node = AVAudioSourceNode(format: mono) { [unowned self] _, _, frameCount, abl -> OSStatus in
            let buf = UnsafeMutableAudioBufferListPointer(abl)
            guard let ptr = buf[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            self.lock.lock()
            for f in 0..<Int(frameCount) {
                var s = 0.0
                var i = 0
                while i < self.voices.count {
                    var v = self.voices[i]
                    // экспоненциалды сөну (сайттағы exponentialRampToValueAtTime)
                    let env = v.vol * pow(0.0001 / max(v.vol, 0.0001), v.t / v.dur)
                    let ph = v.phase
                    var w: Double
                    switch v.type {
                    case 1: w = 1 - 4 * abs(ph - 0.5)                    // triangle
                    case 2: w = 2 * ph - 1                               // sawtooth
                    default: w = sin(ph * 2 * .pi)
                    }
                    s += w * env
                    v.phase += v.freq / self.sr
                    if v.phase >= 1 { v.phase -= 1 }
                    v.t += 1 / self.sr
                    if v.t >= v.dur { self.voices.remove(at: i); continue }
                    self.voices[i] = v
                    i += 1
                }
                ptr[f] = Float(max(-1, min(1, s * 2.2)))
            }
            self.lock.unlock()
            for b in 1..<buf.count { if let d = buf[b].mData { memcpy(d, ptr, Int(buf[b].mDataByteSize)) } }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: mono)
    }

    func start() {
        guard !started else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        do { try engine.start(); started = true } catch { started = false }
    }

    func beep(_ freq: Double = 880, _ dur: Double = 0.08, _ type: Int = 0, _ vol: Double = 0.06) {
        if !started { start() }
        lock.lock()
        if voices.count < 16 { voices.append(Voice(freq: freq, phase: 0, t: 0, dur: dur, type: type, vol: vol)) }
        lock.unlock()
    }
}

enum Sfx {
    static func click() { Synth.shared.beep(1200, 0.05); Synth.shared.beep(1800, 0.06, 0, 0.03) }
    static func grab() { Synth.shared.beep(520, 0.07, 1) }
    static func drop() { Synth.shared.beep(330, 0.09, 1) }
    static func ok() {
        Synth.shared.beep(880, 0.1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { Synth.shared.beep(1320, 0.14) }
    }
    static func whoosh() { Synth.shared.beep(200, 0.25, 2, 0.02) }
    static func zap() { Synth.shared.beep(90 + Double.random(in: 0..<60), 0.12, 2, 0.03) }
}

// MARK: - Пән интерфейсі

struct MenuItem {
    var icon: String
    var label: String
    var color: UIColor? = nil
    var onPress: () -> Void
}

/// Пәннің іске қосылған данасы (сайттағы create() қайтаратын объект)
@MainActor
class SubjectInstance {
    let ctx: Ctx
    init(ctx: Ctx) { self.ctx = ctx }
    func update(dt: Float, t: Float) {}
    func onEmptyPress(origin: SIMD3<Float>, dir: SIMD3<Float>) -> Bool { false }
    func onEmptyDrag(origin: SIMD3<Float>, dir: SIMD3<Float>) {}
    func onEmptyRelease() {}
}

struct SubjectDef {
    let id: String
    let name: String
    let icon: String
    let tagline: String
    let color: UInt32
    let hint: String
    let create: @MainActor (Ctx) -> SubjectInstance
    var uiColor: UIColor { UIColor(hex: color) }
}

/// Пәнге берілетін контекст (сайттағы ctx)
@MainActor
final class Ctx {
    let stage: Entity
    let tweens: Tweens
    let particles: Particles
    let soft: Particles
    let color: UIColor
    unowned let room: Classroom

    init(stage: Entity, tweens: Tweens, color: UIColor, room: Classroom) {
        self.stage = stage; self.tweens = tweens; self.color = color; self.room = room
        particles = Particles(max: 900, size: 0.02)
        soft = Particles(max: 500, size: 0.03, soft: true)
        stage.addChild(particles.root)
        stage.addChild(soft.root)
    }

    func info(_ title: String, _ text: String, _ obj: Entity?) { room.showInfo(title, text, obj, color) }
    func hideInfo() { room.hideInfo() }
    func toast(_ s: String) { room.model.showToast(s) }
    func setSubMenu(_ items: [MenuItem]) { room.buildSubMenu(items, color) }
    func setMode(_ m: AppModel.Mode) { room.model.mode = m }
    var pointerActive: Bool { room.pointer.active }
    func cursorRay() -> (SIMD3<Float>, SIMD3<Float>)? { room.pointerRay() }
    var cameraPosition: SIMD3<Float> { room.arView.cameraTransform.translation }

    /// Әлемдік нүктені сахнаның жергілікті координатасына
    func toStage(_ world: SIMD3<Float>) -> SIMD3<Float> { stage.convert(position: world, from: nil) }
    func fromStage(_ local: SIMD3<Float>) -> SIMD3<Float> { stage.convert(position: local, to: nil) }
}
