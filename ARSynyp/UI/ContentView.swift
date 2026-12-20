import SwiftUI
import RealityKit
import ARKit

struct ARContainer: UIViewRepresentable {
    let classroom: Classroom
    func makeUIView(context: Context) -> ARView { classroom.arView }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

/// Сайттағы «.glass» стилі
struct Glass: ViewModifier {
    var radius: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .background(Material.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(Color(red: 4 / 255, green: 14 / 255, blue: 26 / 255).opacity(0.55), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color(red: 95 / 255, green: 240 / 255, blue: 1).opacity(0.35), lineWidth: 1))
            .shadow(color: Color(red: 95 / 255, green: 240 / 255, blue: 1).opacity(0.18), radius: 9)
    }
}
extension View { func glass(_ r: CGFloat = 16) -> some View { modifier(Glass(radius: r)) } }

let neon = Color(red: 95 / 255, green: 240 / 255, blue: 1)
let violet = Color(red: 154 / 255, green: 123 / 255, blue: 1)

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var started = false
    /// SABAQ Live-тан ашылғанда бастау экраны көрсетілмейді
    var autoStart = false

    var body: some View {
        ZStack {
            ARContainer(classroom: model.classroom)
                .ignoresSafeArea()

            HandOverlay()
                .allowsHitTesting(false)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                TopBar()
                if let t = model.toast {
                    Text(t)
                        .font(.system(size: 14))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .glass()
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
                Spacer()
                BottomBar()
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 10)

            if model.phase == .scanning && started {
                ScanHint()
                    .offset(y: 90)
                    .allowsHitTesting(false)
            }

            if model.showSettings {
                VStack {
                    HStack { Spacer(); SettingsPanel() }
                    Spacer()
                }
                .padding(.top, 60).padding(.horizontal, 10)
                .transition(.opacity)
            }

            if !started && !autoStart {
                StartScreen { withAnimation(.easeOut(duration: 0.5)) { started = true }; model.classroom.start() }
                    .transition(.opacity)
            }
        }
        .onAppear { if autoStart && !started { started = true; model.classroom.start() } }
        .onChange(of: scenePhase) { _, p in
            guard started else { return }
            if p == .active { model.classroom.start() } else if p == .background { model.classroom.pause() }
        }
    }
}

struct TopBar: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack(spacing: 8) {
            if let exit = model.exitAR {
                IconButton(text: "← Сабақ") { exit() }.accessibilityLabel("Сабаққа оралу")
            }
            Text(model.title)
                .font(.system(size: 15, weight: .bold))
                .lineLimit(1)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass()
            if model.phase == .subject {
                IconButton(text: "🏠") { model.classroom.goHome() }.accessibilityLabel("Мәзір")
            }
            IconButton(text: "📍") { model.classroom.replace() }.accessibilityLabel("Қайта орналастыру")
            IconButton(text: "⚙️") { withAnimation { model.showSettings.toggle() } }.accessibilityLabel("Баптау")
        }
    }
}

struct IconButton: View {
    let text: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.system(size: 16, weight: .semibold))
                .frame(minWidth: 44, minHeight: 40)
                .glass()
        }
        .buttonStyle(.plain)
    }
}

struct BottomBar: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(spacing: 8) {
            if model.phase == .subject {
                HStack(spacing: 4) {
                    ModeButton(mode: .move, title: "✋ Жылжыту")
                    ModeButton(mode: .rotate, title: "🔄 Айналдыру")
                    ModeButton(mode: .scale, title: "⤢ Өлшем")
                }
                .padding(4)
                .glass()
            }
            Text(handText)
                .font(.system(size: 13))
                .foregroundStyle(model.handVisible ? Color(red: 159 / 255, green: 1, blue: 208 / 255) : Color(red: 1, green: 214 / 255, blue: 160 / 255))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .glass()
        }
    }
    var handText: String {
        if !model.handEnabled { return "👆 Экранды түртіп басқарыңыз" }
        if model.handVisible { return model.handPinch ? "🤏 Шымшу" : "✋ Қол көрінеді" }
        return "✋ Қолды камераға көрсетіңіз"
    }
}

struct ModeButton: View {
    @EnvironmentObject var model: AppModel
    let mode: AppModel.Mode
    let title: String
    var body: some View {
        let on = model.mode == mode
        Button {
            model.mode = mode
            Sfx.click()
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(on ? .white : Color(red: 207 / 255, green: 239 / 255, blue: 1))
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [neon.opacity(0.35), violet.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: neon.opacity(0.45), radius: 6)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

struct ScanHint: View {
    var body: some View {
        (Text("Телефонды ") + Text("еденге").foregroundColor(neon).bold() + Text(" немесе ") + Text("үстелге").foregroundColor(neon).bold()
         + Text(" бағыттаңыз.\nБелгі пайда болғанда экранды ") + Text("түртіңіз").foregroundColor(neon).bold()
         + Text(" немесе қолмен ") + Text("🤏 шымшыңыз").foregroundColor(neon).bold() + Text("."))
            .font(.system(size: 14))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: 320)
            .glass()
    }
}

struct SettingsPanel: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("⚙️ Баптаулар").bold()
            Toggle("Қолмен басқару", isOn: $model.handEnabled).tint(neon)
            HStack {
                Text("Беткей")
                Spacer()
                Button(model.floorMode ? "⬇ Еден" : "▭ Үстел") { model.classroom.toggleSurface() }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .glass(12)
            }
            Text(model.hasLiDAR ? "✅ LiDAR: беттер дәл табылады, объектілер орнында бекітіледі (6DoF)." : "ARKit: беттер камера арқылы табылады (6DoF).")
                .font(.footnote).foregroundStyle(Color(red: 0.6, green: 0.8, blue: 0.8))
            Text("Бос жерді шымшып, солға-оңға тартсаңыз — көрме айналады. Екі саусақпен — үлкейту. ✊ Жұдырықты 1 секунд ұстасаңыз — мәзірге оралу.")
                .font(.footnote).foregroundStyle(Color(red: 0.6, green: 0.8, blue: 0.8))
            Button("Жабу") { withAnimation { model.showSettings = false } }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .glass(12)
        }
        .font(.system(size: 14))
        .padding(14)
        .frame(width: 300)
        .glass()
    }
}

/// Қол қаңқасы мен курсор (сайттағы hand canvas)
struct HandOverlay: View {
    @EnvironmentObject var model: AppModel
    static let conn: [(Int, Int)] = [(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(6,7),(7,8),(5,9),(9,10),(10,11),(11,12),(9,13),(13,14),(14,15),(15,16),(13,17),(17,18),(18,19),(19,20),(0,17)]

    var body: some View {
        Canvas { ctx, _ in
            guard model.handEnabled, model.handVisible else { return }
            let J = model.handJoints
            let col = model.handPinch ? Color(red: 1, green: 220 / 255, blue: 80 / 255).opacity(0.85) : Color(red: 80 / 255, green: 230 / 255, blue: 1).opacity(0.7)
            if J.count == 21 {
                var path = Path()
                for (a, b) in HandOverlay.conn where J[a] != .zero && J[b] != .zero {
                    path.move(to: J[a]); path.addLine(to: J[b])
                }
                ctx.stroke(path, with: .color(col), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                for i in [4, 8, 12, 16, 20] where J[i] != .zero {
                    ctx.fill(Path(ellipseIn: CGRect(x: J[i].x - 4, y: J[i].y - 4, width: 8, height: 8)), with: .color(.white.opacity(0.9)))
                }
            }
            let r = model.handPinch ? 10 : 18 - model.pinchAmt * 8
            let p = model.handPoint
            ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                       with: .color(model.handPinch ? Color(red: 1, green: 216 / 255, blue: 77 / 255) : neon), lineWidth: 3)
            if model.fistProgress > 0 {
                var arc = Path()
                arc.addArc(center: p, radius: 30, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * model.fistProgress), clockwise: false)
                ctx.stroke(arc, with: .color(.orange), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                ctx.draw(Text("🏠").font(.caption), at: CGPoint(x: p.x, y: p.y - 44))
            }
        }
        .shadow(color: neon.opacity(0.6), radius: 6)
    }
}

/// Бастапқы экран (сайттағы #start)
struct StartScreen: View {
    let onStart: () -> Void
    @State private var float = false

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 0x12 / 255, green: 0x35 / 255, blue: 0x52 / 255), Color(red: 5 / 255, green: 11 / 255, blue: 22 / 255), .black],
                           center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: 700)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Text("AR СЫНЫП")
                    .font(.system(size: 44, weight: .heavy))
                    .kerning(2)
                    .foregroundStyle(LinearGradient(colors: [neon, violet, Color(red: 1, green: 122 / 255, blue: 217 / 255)], startPoint: .leading, endPoint: .trailing))
                    .shadow(color: neon.opacity(0.5), radius: 18)
                HStack(spacing: 10) {
                    ForEach(Array(["🧬", "⚗️", "⚛️", "💻", "📐"].enumerated()), id: \.offset) { i, e in
                        Text(e).font(.system(size: 28))
                            .frame(width: 54, height: 54)
                            .background(neon.opacity(0.08), in: Circle())
                            .overlay(Circle().stroke(neon.opacity(0.4), lineWidth: 1))
                            .shadow(color: neon.opacity(0.3), radius: 7)
                            .offset(y: float ? -8 : 0)
                            .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true).delay(Double(i) * 0.3), value: float)
                    }
                }
                .padding(.top, 22).padding(.bottom, 8)
                Text("Биология, химия, физика, информатика және математика — сыныптың ішінде, кеңістікте. Объектілерді қолыңызбен ұстап, айналдырып, ажыратып көріңіз.")
                    .font(.system(size: 15))
                    .foregroundStyle(Color(red: 0xbf / 255, green: 0xe6 / 255, blue: 0xf5 / 255))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .padding(.vertical, 14)
                Button(action: onStart) {
                    Text("▶ Бастау")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 34).padding(.vertical, 15)
                        .background(LinearGradient(colors: [Color(red: 0x12 / 255, green: 0xd6 / 255, blue: 1), Color(red: 0x8a / 255, green: 0x5c / 255, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                        .shadow(color: neon.opacity(0.55), radius: 13)
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                VStack(alignment: .leading, spacing: 4) {
                    Text("📱 Телефонды бір қолмен ұстаңыз, екінші қолыңызды камераға көрсетіңіз.")
                    Text("🤏 **Шымшу** (бас бармақ + сұқ саусақ) — таңдау және ұстау.")
                    Text("↔️ Ұстап тұрып жылжытыңыз, қолды жақындатсаңыз — объект жақындайды.")
                    Text("🔄 Қолды бұрсаңыз — объект бұрылады.")
                    Text("👆 Экранды түртіп те басқаруға болады.")
                }
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0xa9 / 255, green: 0xd4 / 255, blue: 0xe3 / 255))
                .frame(maxWidth: 380, alignment: .leading)
                .padding(.top, 16)
            }
            .padding(24)
        }
        .onAppear { float = true }
    }
}
