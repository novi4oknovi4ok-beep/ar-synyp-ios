import RealityKit
import UIKit
import simd

struct ButtonSpec {
    let icon: String
    let title: String
    let action: () -> Void
}

enum SubjectKind: Int, CaseIterable {
    case biology, chemistry, physics, informatics, math

    var title: String {
        switch self {
        case .biology: return "Биология"
        case .chemistry: return "Химия"
        case .physics: return "Физика"
        case .informatics: return "Информатика"
        case .math: return "Математика"
        }
    }
    var icon: String {
        switch self {
        case .biology: return "🧬"
        case .chemistry: return "⚗️"
        case .physics: return "⚛️"
        case .informatics: return "💻"
        case .math: return "📐"
        }
    }
    var tagline: String {
        switch self {
        case .biology: return "Қаңқа · Жасуша · ДНҚ"
        case .chemistry: return "Реактивтер · Реакциялар"
        case .physics: return "Бесік · Призма · Орбита"
        case .informatics: return "Компьютер ішінде"
        case .math: return "Денелер · 3D график"
        }
    }
    var color: UIColor {
        switch self {
        case .biology: return UIColor(hex: 0x4dff9a)
        case .chemistry: return UIColor(hex: 0xff8a3d)
        case .physics: return UIColor(hex: 0x5f9dff)
        case .informatics: return UIColor(hex: 0x33e1ff)
        case .math: return UIColor(hex: 0xd36bff)
        }
    }

    @MainActor func make(_ room: Classroom) -> Subject {
        switch self {
        case .biology: return BiologySubject(room: room, kind: self)
        case .chemistry: return ChemistrySubject(room: room, kind: self)
        case .physics: return PhysicsSubject(room: room, kind: self)
        case .informatics: return InformaticsSubject(room: room, kind: self)
        case .math: return MathSubject(room: room, kind: self)
        }
    }
}

/// Әр пәннің негізгі класы
@MainActor
class Subject {
    let root = Entity()
    weak var room: Classroom?
    let kind: SubjectKind
    var time: Float = 0

    init(room: Classroom, kind: SubjectKind) {
        self.room = room
        self.kind = kind
        build()
    }

    func build() {}
    func buttons() -> [ButtonSpec] { [] }
    func update(dt: Float) {}
    func didTap(_ e: Entity) {}
    func didGrab(_ e: Entity) {}
    func didDrop(_ e: Entity) {}
    var welcome: (String, String)? { nil }

    func info(_ t: String, _ s: String) { room?.model.showInfo(t, s) }
    func toast(_ s: String) { room?.model.showToast(s) }

    /// Ентити позициясы осы пәннің түбір координатасында
    func localPos(_ e: Entity) -> SIMD3<Float> { e.position(relativeTo: root) }

    func pulse(_ e: Entity) { room?.pulse(e) }
}
