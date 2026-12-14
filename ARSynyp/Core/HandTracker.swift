import ARKit
import Vision
import UIKit

struct HandSample {
    var point: CGPoint      // экрандағы нүкте (бас бармақ пен сұқ саусақтың ортасы)
    var pinching: Bool      // шымшу 🤏
    var pinchAmt: CGFloat   // 0..1 — саусақтар қаншалық жақын
    var fist: Bool          // жұдырық ✊
    var scale: Float        // алақан өлшемі / экран биіктігі (қол жақындаса — үлкейеді)
    var roll: Float         // қолдың бұрылу бұрышы
    var joints: [CGPoint]   // 21 нүкте (MediaPipe ретімен), экран координатасы
}

/// Apple Vision арқылы артқы камерадағы қолды тану
final class HandTracker {
    var onResult: ((HandSample?) -> Void)?

    private let queue = DispatchQueue(label: "kz.arsynyp.hand", qos: .userInteractive)
    private var busy = false
    private var lastTime: TimeInterval = 0
    private var pinching = false
    private var smooth: (x: CGFloat, y: CGFloat, s: Float, r: Float)? = nil
    private var lost = 0
    private let request: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 1
        return r
    }()

    // MediaPipe ретіндегі буындар
    private static let order: [VNHumanHandPoseObservation.JointName] = [
        .wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip,
        .indexMCP, .indexPIP, .indexDIP, .indexTip,
        .middleMCP, .middlePIP, .middleDIP, .middleTip,
        .ringMCP, .ringPIP, .ringDIP, .ringTip,
        .littleMCP, .littlePIP, .littleDIP, .littleTip,
    ]

    /// Main кезектен шақырылады
    func process(frame: ARFrame, viewSize: CGSize) {
        guard !busy, frame.timestamp - lastTime > 1.0 / 24.0, viewSize.width > 0 else { return }
        busy = true
        lastTime = frame.timestamp
        let pb = frame.capturedImage
        let t = frame.displayTransform(for: .portrait, viewportSize: viewSize)
        queue.async { [weak self] in
            guard let self else { return }
            let res = self.detect(pb, transform: t, viewSize: viewSize)
            DispatchQueue.main.async {
                self.busy = false
                self.onResult?(res)
            }
        }
    }

    private func lose() -> HandSample? {
        lost += 1
        if lost > 3 { pinching = false; smooth = nil }
        return nil
    }

    private func detect(_ pb: CVPixelBuffer, transform: CGAffineTransform, viewSize: CGSize) -> HandSample? {
        // Сурет телефон тік ұсталғанда .right бағытында
        let handler = VNImageRequestHandler(cvPixelBuffer: pb, orientation: .right, options: [:])
        do { try handler.perform([request]) } catch { return lose() }
        guard let obs = request.results?.first, obs.confidence > 0.4,
              let pts = try? obs.recognizedPoints(.all) else { return lose() }

        // Vision нормаланған (тік сурет, төменгі сол бұрыштан) → экран нүктесі
        func S(_ q: VNRecognizedPoint) -> CGPoint {
            let native = CGPoint(x: 1 - q.location.y, y: 1 - q.location.x)
            let n = native.applying(transform)
            return CGPoint(x: n.x * viewSize.width, y: n.y * viewSize.height)
        }
        var J: [CGPoint] = []
        var conf: [Float] = []
        for j in HandTracker.order {
            if let q = pts[j] { J.append(S(q)); conf.append(q.confidence) } else { J.append(.zero); conf.append(0) }
        }
        func ok(_ i: Int, _ m: Float = 0.3) -> Bool { conf[i] > m }
        func D(_ a: Int, _ b: Int) -> CGFloat { hypot(J[a].x - J[b].x, J[a].y - J[b].y) }
        guard ok(0), ok(4), ok(8), ok(9) else { return lose() }
        let palm = D(0, 9) + 0.001
        let H = viewSize.height
        // Тек жақын қол: тым кішкентай (алыс) қол еленбейді
        guard palm / H > 0.12 * 0.45 else { return lose() }
        lost = 0

        // Жұдырық: барлық саусақ ұштары алақанға жақын
        var fist = false
        if ok(12, 0.2), ok(16, 0.2), ok(20, 0.2), ok(5, 0.2), ok(13, 0.2), ok(17, 0.2) {
            fist = D(8, 0) < D(5, 0) * 1.15 && D(12, 0) < D(9, 0) * 1.15 && D(16, 0) < D(13, 0) * 1.15 && D(20, 0) < D(17, 0) * 1.15
        }
        let ratio = D(4, 8) / palm
        if fist { pinching = false }
        else if pinching { if ratio > 0.5 { pinching = false } }
        else if ratio < 0.32 { pinching = true }
        let amt = max(0, min(1, (0.7 - ratio) / 0.4))

        let cx = (J[4].x + J[8].x) / 2, cy = (J[4].y + J[8].y) / 2
        let roll: Float = ok(5, 0.2) && ok(17, 0.2) ? Float(atan2(J[17].y - J[5].y, J[17].x - J[5].x)) : (smooth?.r ?? 0)
        let sc = Float(palm / H)
        if smooth == nil { smooth = (cx, cy, sc, roll) }
        var sm = smooth!
        let k: CGFloat = 0.55
        sm.x += (cx - sm.x) * k; sm.y += (cy - sm.y) * k; sm.s += (sc - sm.s) * 0.3
        var dr = roll - sm.r
        dr = atan2(sin(dr), cos(dr))
        sm.r += dr * 0.4
        smooth = sm
        return HandSample(point: CGPoint(x: sm.x, y: sm.y), pinching: pinching, pinchAmt: amt, fist: fist, scale: sm.s, roll: sm.r, joints: J.enumerated().map { conf[$0.offset] > 0.2 ? $0.element : .zero })
    }
}
