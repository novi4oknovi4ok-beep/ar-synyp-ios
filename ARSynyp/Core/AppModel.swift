import SwiftUI
import Combine

@MainActor
final class AppModel: ObservableObject {
    enum Phase { case scanning, menu, subject }
    enum Mode: String, CaseIterable { case move, rotate, scale }

    @Published var phase: Phase = .scanning
    @Published var subjectTitle: String? = nil
    @Published var mode: Mode = .move
    @Published var toast: String? = nil
    @Published var surfaceFound = false
    @Published var floorMode = true          // еден (биік тұғыр) / үстел
    @Published var showSettings = false

    // Қол басқару
    @Published var handEnabled = true
    @Published var handVisible = false
    @Published var handPoint: CGPoint = .zero
    @Published var handPinch = false
    @Published var pinchAmt: CGFloat = 0
    @Published var handJoints: [CGPoint] = []
    @Published var fistProgress: Double = 0
    @Published var hasLiDAR = false
    /// SABAQ Live-тан сұралған пән (беткей табылғанда бірден ашылады)
    var requestedSubject: String? = nil
    /// SABAQ Live ішінен ашылғанда — сабаққа оралу
    var exitAR: (() -> Void)? = nil

    private var toastWork: DispatchWorkItem?

    lazy var classroom: Classroom = Classroom(model: self)

    var title: String {
        if let s = subjectTitle { return s }
        return phase == .scanning ? "🔍 Беткейді іздеу" : "✨ AR СЫНЫП"
    }

    func showToast(_ s: String, seconds: Double = 3.2) {
        withAnimation(.easeOut(duration: 0.3)) { toast = s }
        toastWork?.cancel()
        let w = DispatchWorkItem { [weak self] in withAnimation(.easeIn(duration: 0.35)) { self?.toast = nil } }
        toastWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }
}
