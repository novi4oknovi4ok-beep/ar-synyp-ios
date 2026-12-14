import ARKit
import Vision
import UIKit

struct HandSample {
    var point: CGPoint      // экрандағы нүкте (бас бармақ пен сұқ саусақтың ортасы)
    var pinching: Bool      // шымшу 🤏
    var fist: Bool          // жұдырық ✊
}

/// Apple Vision арқылы артқы камерадағы қолды тану
final class HandTracker {
    var onResult: ((HandSample?) -> Void)?

    private let queue = DispatchQueue(label: "kz.arsynyp.hand", qos: .userInteractive)
    private var busy = false
    private var lastTime: TimeInterval = 0
    private var pinching = false
    private let request: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 1
        return r
    }()

    /// Main кезектен шақырылады
    func process(frame: ARFrame, viewSize: CGSize) {
        guard !busy, frame.timestamp - lastTime > 1.0 / 20.0, viewSize.width > 0 else { return }
        busy = true
        lastTime = frame.timestamp
        let pb = frame.capturedImage
        let t = frame.displayTransform(for: .portrait, viewportSize: viewSize)
        let w = CGFloat(CVPixelBufferGetWidth(pb))
        let h = CGFloat(CVPixelBufferGetHeight(pb))
        queue.async { [weak self] in
            guard let self else { return }
            let res = self.detect(pb, w: w, h: h, transform: t, viewSize: viewSize)
            DispatchQueue.main.async {
                self.busy = false
                self.onResult?(res)
            }
        }
    }

    private func detect(_ pb: CVPixelBuffer, w: CGFloat, h: CGFloat, transform: CGAffineTransform, viewSize: CGSize) -> HandSample? {
        // Сурет телефон тік ұсталғанда .right бағытында
        let handler = VNImageRequestHandler(cvPixelBuffer: pb, orientation: .right, options: [:])
        do { try handler.perform([request]) } catch { return nil }
        guard let obs = request.results?.first, obs.confidence > 0.4,
              let pts = try? obs.recognizedPoints(.all) else {
            pinching = false
            return nil
        }
        // Бағытталған (тік) суреттегі пиксель координаталары: ені = h, биіктігі = w
        func P(_ j: VNHumanHandPoseObservation.JointName, _ minConf: Float = 0.3) -> CGPoint? {
            guard let q = pts[j], q.confidence > minConf else { return nil }
            return CGPoint(x: q.location.x * h, y: q.location.y * w)
        }
        func D(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

        guard let thumb = P(.thumbTip), let index = P(.indexTip), let wrist = P(.wrist), let mid = P(.middleMCP) else {
            pinching = false
            return nil
        }
        let size = D(wrist, mid)
        guard size > 8 else { return nil }

        // Жұдырық: барлық саусақ ұштары алақанға жақын
        var fist = false
        if let mt = P(.middleTip, 0.2), let rt = P(.ringTip, 0.2), let lt = P(.littleTip, 0.2),
           let im = P(.indexMCP, 0.2), let rm = P(.ringMCP, 0.2), let lm = P(.littleMCP, 0.2) {
            let c1 = D(index, wrist) < D(im, wrist) * 1.15
            let c2 = D(mt, wrist) < D(mid, wrist) * 1.15
            let c3 = D(rt, wrist) < D(rm, wrist) * 1.15
            let c4 = D(lt, wrist) < D(lm, wrist) * 1.15
            fist = c1 && c2 && c3 && c4
        }

        let ratio = D(thumb, index) / size
        if fist { pinching = false }
        else if pinching { if ratio > 0.5 { pinching = false } }
        else if ratio < 0.3 { pinching = true }

        // Курсор: бас бармақ пен сұқ саусақ ортасы → экран координатасы
        let cx = (thumb.x + index.x) / 2 / h      // Vision нормаланған (тік сурет)
        let cy = (thumb.y + index.y) / 2 / w
        let native = CGPoint(x: 1 - cy, y: 1 - cx) // камераның өз (альбомдық) кескіні, сол жақ жоғарғы бұрыштан
        let n = native.applying(transform)
        let screen = CGPoint(x: n.x * viewSize.width, y: n.y * viewSize.height)
        return HandSample(point: screen, pinching: pinching, fist: fist)
    }
}
