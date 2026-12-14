import SwiftUI
import Combine

@MainActor
final class AppModel: ObservableObject {
    enum Phase { case scanning, menu, subject }

    @Published var phase: Phase = .scanning
    @Published var subjectTitle: String? = nil
    @Published var subjectColor: Color = .cyan
    @Published var infoTitle: String? = nil
    @Published var infoText: String = ""
    @Published var toast: String? = nil
    @Published var hint: String = "Телефонды еденге немесе үстелге бағыттап, баяу жылжытыңыз…"
    @Published var surfaceFound = false

    // Қол басқару
    @Published var handEnabled = true
    @Published var handVisible = false
    @Published var handPoint: CGPoint = .zero
    @Published var handPinch = false
    @Published var fistProgress: Double = 0
    @Published var hasLiDAR = false
    @Published var showHelp = false

    private var toastWork: DispatchWorkItem?

    lazy var classroom: Classroom = Classroom(model: self)

    func showToast(_ s: String) {
        toast = s
        toastWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.toast = nil }
        toastWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: w)
    }

    func showInfo(_ title: String, _ text: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            infoTitle = title
            infoText = text
        }
    }

    func closeInfo() {
        withAnimation(.easeOut(duration: 0.2)) { infoTitle = nil }
    }
}
