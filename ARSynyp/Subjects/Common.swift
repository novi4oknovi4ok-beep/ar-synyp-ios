import RealityKit
import UIKit
import simd

// Сайттағы lib.js материалдарының аналогтары

/// MeshStandardMaterial
@MainActor func stdMat(_ hex: UInt32, rough: Float = 0.5, metal: Float = 0.1, emissive: UInt32? = nil, ei: Float = 1, opacity: Float = 1, doubleSided: Bool = false) -> RealityKit.Material {
    var m = Mat.pbr(UIColor(hex: hex), rough: rough, metal: metal, emit: emissive.map { UIColor(hex: $0) }, emitI: ei, opacity: opacity)
    if doubleSided { m.faceCulling = .none }
    return m
}

/// Шыны (glassMat)
@MainActor func glassMat(_ hex: UInt32 = 0xbfe9ff, _ opacity: Float = 0.22) -> RealityKit.Material {
    var m = Mat.pbr(UIColor(hex: hex), rough: 0.05, metal: 0, emit: UIColor(hex: 0x112233), emitI: 0.3, opacity: opacity)
    m.faceCulling = .none
    return m
}

/// MeshBasicMaterial (жарықсыз)
@MainActor func basicMat(_ hex: UInt32, _ opacity: Float = 1) -> RealityKit.Material {
    var m = Mat.glow(UIColor(hex: hex), opacity: opacity)
    m.faceCulling = .none
    return m
}

/// holoMat (жарқыраған мөлдір)
@MainActor func holoMat(_ hex: UInt32 = 0x33e1ff, _ opacity: Float = 0.35) -> RealityKit.Material {
    var m = Mat.glow(UIColor(hex: hex), opacity: min(1, opacity * 1.5))
    m.faceCulling = .none
    return m
}

@MainActor func mesh(_ m: MeshResource, _ mat: RealityKit.Material) -> ModelEntity { ModelEntity(mesh: m, materials: [mat]) }

@MainActor func sphere(_ r: Float, _ mat: RealityKit.Material) -> ModelEntity { ModelEntity(mesh: .generateSphere(radius: r), materials: [mat]) }

@MainActor func box(_ w: Float, _ h: Float, _ d: Float, _ mat: RealityKit.Material) -> ModelEntity {
    ModelEntity(mesh: .generateBox(width: w, height: h, depth: d), materials: [mat])
}

@MainActor func plane(_ w: Float, _ h: Float, _ mat: RealityKit.Material) -> ModelEntity {
    ModelEntity(mesh: .generatePlane(width: w, height: h), materials: [mat])
}

/// Жиектер (EdgesGeometry) — қорап қырлары
@MainActor func boxEdges(_ w: Float, _ h: Float, _ d: Float, r: Float = 0.0012, _ mat: RealityKit.Material) -> ModelEntity {
    let x = w / 2, y = h / 2, z = d / 2
    let c: [SIMD3<Float>] = [V(-x, -y, -z), V(x, -y, -z), V(x, y, -z), V(-x, y, -z), V(-x, -y, z), V(x, -y, z), V(x, y, z), V(-x, y, z)]
    let e = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
    return ModelEntity(mesh: MeshGen.segments(e.map { (c[$0.0], c[$0.1]) }, r: r), materials: [mat])
}

extension Entity {
    @MainActor func add(_ children: Entity...) { for c in children { addChild(c) } }
    @MainActor func at(_ x: Float, _ y: Float, _ z: Float) -> Self { position = SIMD3(x, y, z); return self }
}
