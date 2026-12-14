import SwiftUI
import RealityKit
import ARKit

struct ARContainer: UIViewRepresentable {
    let classroom: Classroom
    func makeUIView(context: Context) -> ARView { classroom.arView }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            ARContainer(classroom: model.classroom)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                TopBar()
                if !model.hint.isEmpty && model.phase == .scanning {
                    HintBanner(text: model.hint)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if let t = model.toast {
                    Text(t)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .transition(.opacity)
                }
                Spacer()
                if let title = model.infoTitle {
                    InfoCard(title: title, text: model.infoText, color: model.subjectColor) { model.closeInfo() }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .animation(.easeInOut(duration: 0.25), value: model.toast)
            .animation(.easeInOut(duration: 0.25), value: model.phase)

            HandCursor()
                .allowsHitTesting(false)
        }
        .sheet(isPresented: $model.showHelp) { HelpView() }
        .onAppear { model.classroom.start() }
        .onChange(of: scenePhase) { _, p in
            if p == .active { model.classroom.start() } else if p == .background { model.classroom.pause() }
        }
    }
}

struct TopBar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            if model.phase == .subject {
                CircleButton(system: "house.fill") { model.classroom.goHome() }
                    .accessibilityLabel("Мәзірге оралу")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(model.subjectTitle ?? "AR Сынып")
                    .font(.headline.weight(.bold))
                Text(statusText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            CircleButton(system: model.handEnabled ? "hand.raised.fill" : "hand.raised.slash", tint: model.handEnabled ? .cyan : .gray) {
                model.handEnabled.toggle()
                model.showToast(model.handEnabled ? "Қолмен басқару қосылды ✋" : "Қолмен басқару өшірілді")
            }
            .accessibilityLabel("Қолмен басқару")
            if model.phase != .scanning {
                CircleButton(system: "arrow.triangle.2.circlepath") { model.classroom.replace() }
                    .accessibilityLabel("Орнын ауыстыру")
            }
            CircleButton(system: "questionmark") { model.showHelp = true }
                .accessibilityLabel("Көмек")
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.top, 6)
    }

    var statusText: String {
        var s = model.hasLiDAR ? "LiDAR · 6DoF" : "ARKit · 6DoF"
        if model.handEnabled { s += model.handVisible ? " · ✋ қол көрінеді" : " · ✋ қолды көрсетіңіз" }
        return s
    }
}

struct CircleButton: View {
    let system: String
    var tint: Color = .white
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.12), in: Circle())
        }
        .buttonStyle(.plain)
    }
}

struct HintBanner: View {
    let text: String
    var body: some View {
        HStack(spacing: 10) {
            ProgressView().tint(.cyan)
            Text(text).font(.subheadline.weight(.medium))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct InfoCard: View {
    let title: String
    let text: String
    let color: Color
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(color)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Жабу")
            }
            ScrollView {
                Text(text)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 190)
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(color.opacity(0.6), lineWidth: 1.5))
    }
}

struct HandCursor: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        GeometryReader { _ in
            if model.handEnabled && model.handVisible {
                ZStack {
                    Circle()
                        .stroke(model.handPinch ? Color.yellow : Color.cyan, lineWidth: 3)
                        .frame(width: model.handPinch ? 26 : 40, height: model.handPinch ? 26 : 40)
                    Circle()
                        .fill(model.handPinch ? Color.yellow : Color.white)
                        .frame(width: 8, height: 8)
                    if model.fistProgress > 0 {
                        Circle()
                            .trim(from: 0, to: model.fistProgress)
                            .stroke(Color.orange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 58, height: 58)
                        Text("🏠").font(.caption).offset(y: -44)
                    }
                }
                .shadow(color: .cyan.opacity(0.8), radius: 6)
                .position(model.handPoint)
                .animation(.easeOut(duration: 0.08), value: model.handPoint)
            }
        }
        .ignoresSafeArea()
    }
}

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Бастау") {
                    Label("Телефонды еденге не үстелге бағыттап, баяу жылжытыңыз. Жарқыраған сақина пайда болғанда экранды түртіңіз.", systemImage: "viewfinder")
                    Label("Еденге қойсаңыз — толық өлшем, үстелге қойсаңыз — кішірейтілген сынып.", systemImage: "square.3.layers.3d")
                    Label("Объектілер нақты бетке бекітілген: айналып жүріп, жақындап көре аласыз.", systemImage: "figure.walk")
                }
                Section("Қол қимылдары ✋") {
                    Label("Бір қолыңызды камера алдына көрсетіңіз — экранда курсор пайда болады.", systemImage: "hand.raised")
                    Label("🤏 Шымшу (бас бармақ + сұқ саусақ) — түйме басу, бөлшекті таңдау.", systemImage: "hand.pinch")
                    Label("🤏 Шымшып тұрып жылжыту — объектіні алып жүру.", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    Label("✊ Жұдырықты 1 секунд ұстау — мәзірге оралу.", systemImage: "house")
                }
                Section("Саусақпен") {
                    Label("Түрту — таңдау, сүйреу — жылжыту.", systemImage: "hand.tap")
                    Label("Екі саусақпен шымшу — үлкейту/кішірейту, бұрау — айналдыру.", systemImage: "arrow.up.left.and.arrow.down.right")
                }
            }
            .navigationTitle("Көмек")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Жабу") { dismiss() } } }
        }
    }
}
