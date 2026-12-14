import RealityKit
import UIKit
import simd

// MARK: - Кішкентай көмекшілер

@inline(__always) func V(_ x: Float, _ y: Float, _ z: Float) -> SIMD3<Float> { SIMD3<Float>(x, y, z) }

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xff) / 255
        let g = CGFloat((hex >> 8) & 0xff) / 255
        let b = CGFloat(hex & 0xff) / 255
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
    func mixed(with other: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: a1 + (a2 - a1) * t)
    }
}

// MARK: - Материалдар

@MainActor
enum Mat {
    static func pbr(_ c: UIColor, rough: Float = 0.45, metal: Float = 0, emit: UIColor? = nil, emitI: Float = 1, opacity: Float = 1) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = PhysicallyBasedMaterial.BaseColor(tint: c)
        m.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: rough)
        m.metallic = PhysicallyBasedMaterial.Metallic(floatLiteral: metal)
        if let e = emit {
            m.emissiveColor = PhysicallyBasedMaterial.EmissiveColor(color: e)
            m.emissiveIntensity = emitI
        }
        if opacity < 1 {
            m.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        }
        return m
    }

    static func glass(_ c: UIColor = UIColor(white: 0.9, alpha: 1), opacity: Float = 0.22) -> PhysicallyBasedMaterial {
        pbr(c, rough: 0.05, metal: 0.0, opacity: opacity)
    }

    static func glow(_ c: UIColor, opacity: Float = 1) -> UnlitMaterial {
        var m = UnlitMaterial(color: c)
        if opacity < 1 {
            m.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        }
        return m
    }

    static func texture(_ tex: TextureResource, opacity: Float = 1) -> UnlitMaterial {
        var m = UnlitMaterial()
        m.color = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        if opacity < 1 {
            m.blending = .transparent(opacity: PhysicallyBasedMaterial.Opacity(floatLiteral: opacity))
        }
        return m
    }

    static func litTexture(_ tex: TextureResource, rough: Float = 0.5) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = PhysicallyBasedMaterial.BaseColor(tint: .white, texture: MaterialParameters.Texture(tex))
        m.roughness = PhysicallyBasedMaterial.Roughness(floatLiteral: rough)
        return m
    }
}

// MARK: - Мэш генераторы (iOS 17-де цилиндр/конус жоқ, сондықтан өзіміз жасаймыз)

@MainActor
enum MeshGen {
    static func build(_ pos: [SIMD3<Float>], _ nor: [SIMD3<Float>], _ uv: [SIMD2<Float>], _ idx: [UInt32]) -> MeshResource {
        var d = MeshDescriptor(name: "mesh")
        d.positions = MeshBuffers.Positions(pos)
        d.normals = MeshBuffers.Normals(nor)
        d.textureCoordinates = MeshBuffers.TextureCoordinates(uv)
        d.primitives = .triangles(idx)
        if let m = try? MeshResource.generate(from: [d]) { return m }
        return MeshResource.generateBox(size: 0.01)
    }

    /// Айналу денесі. profile: (радиус, биіктік) төменнен жоғары қарай.
    /// Өткір қыр керек болса, нүктені екі рет қайталаңыз.
    static func lathe(_ profile: [SIMD2<Float>], segments n: Int = 36, phase: Float = 0) -> MeshResource {
        let m = profile.count
        var segN: [SIMD2<Float>] = []
        for i in 0..<(m - 1) {
            let d = profile[i + 1] - profile[i]
            let l = simd_length(d)
            segN.append(l < 1e-6 ? SIMD2<Float>(0, 0) : SIMD2<Float>(d.y, -d.x) / l)
        }
        var pos: [SIMD3<Float>] = []
        var nor: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        for i in 0..<m {
            var nn = SIMD2<Float>(0, 0)
            if i > 0 { nn += segN[i - 1] }
            if i < m - 1 { nn += segN[i] }
            if simd_length(nn) < 1e-6 { nn = SIMD2<Float>(0, 1) } else { nn = simd_normalize(nn) }
            for j in 0...n {
                let t = phase + Float(j) / Float(n) * 2 * Float.pi
                let s = sin(t), c = cos(t)
                pos.append(SIMD3<Float>(profile[i].x * s, profile[i].y, profile[i].x * c))
                nor.append(SIMD3<Float>(nn.x * s, nn.y, nn.x * c))
                uv.append(SIMD2<Float>(Float(j) / Float(n), 1 - Float(i) / Float(max(1, m - 1))))
            }
        }
        var idx: [UInt32] = []
        let row = n + 1
        for i in 0..<(m - 1) {
            for j in 0..<n {
                let a = UInt32(i * row + j)
                let b = UInt32(i * row + j + 1)
                let c = UInt32((i + 1) * row + j + 1)
                let d = UInt32((i + 1) * row + j)
                idx.append(contentsOf: [a, b, c, a, c, d])
            }
        }
        return build(pos, nor, uv, idx)
    }

    static func cylinder(r: Float, h: Float, segments: Int = 32, phase: Float = 0) -> MeshResource {
        let b = -h / 2, t = h / 2
        return lathe([SIMD2(0, b), SIMD2(r, b), SIMD2(r, b), SIMD2(r, t), SIMD2(r, t), SIMD2(0, t)], segments: segments, phase: phase)
    }

    static func cone(r: Float, h: Float, segments: Int = 32, phase: Float = 0) -> MeshResource {
        let b = -h / 2, t = h / 2
        return lathe([SIMD2(0, b), SIMD2(r, b), SIMD2(r, b), SIMD2(0, t)], segments: segments, phase: phase)
    }

    static func frustum(r1: Float, r2: Float, h: Float, segments: Int = 32) -> MeshResource {
        let b = -h / 2, t = h / 2
        return lathe([SIMD2(0, b), SIMD2(r1, b), SIMD2(r1, b), SIMD2(r2, t), SIMD2(r2, t), SIMD2(0, t)], segments: segments)
    }

    static func capsule(r: Float, h: Float, segments: Int = 24) -> MeshResource {
        let half = max(0, h / 2 - r)
        var p: [SIMD2<Float>] = []
        let k = 8
        for i in 0...k {
            let a = -Float.pi / 2 + Float(i) / Float(k) * Float.pi / 2
            p.append(SIMD2(r * cos(a), -half + r * sin(a)))
        }
        for i in 0...k {
            let a = Float(i) / Float(k) * Float.pi / 2
            p.append(SIMD2(r * cos(a), half + r * sin(a)))
        }
        return lathe(p, segments: segments)
    }

    static func torus(R: Float, r: Float, segments: Int = 48, minor: Int = 14) -> MeshResource {
        var p: [SIMD2<Float>] = []
        for i in 0...minor {
            let a = -Float.pi + Float(i) / Float(minor) * 2 * Float.pi
            p.append(SIMD2(R + r * cos(a), r * sin(a)))
        }
        return lathe(p, segments: segments)
    }

    /// Жалпақ сақина (жоғары қарайды)
    static func ring(inner: Float, outer: Float, segments: Int = 64) -> MeshResource {
        lathe([SIMD2(outer, 0), SIMD2(inner, 0)], segments: segments)
    }

    /// Жазық жақтары бар көпжақ. Жақтардың бағыты автоматты түзетіледі.
    static func polyhedron(_ v: [SIMD3<Float>], faces: [[Int]]) -> MeshResource {
        var center = SIMD3<Float>(0, 0, 0)
        for p in v { center += p }
        center /= Float(v.count)
        var pos: [SIMD3<Float>] = []
        var nor: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        var idx: [UInt32] = []
        for f in faces {
            var face = f
            var n = simd_cross(v[face[1]] - v[face[0]], v[face[2]] - v[face[0]])
            var fc = SIMD3<Float>(0, 0, 0)
            for i in face { fc += v[i] }
            fc /= Float(face.count)
            if simd_dot(n, fc - center) < 0 { face.reverse(); n = -n }
            n = simd_normalize(n)
            let base = UInt32(pos.count)
            for (k, i) in face.enumerated() {
                pos.append(v[i]); nor.append(n)
                let a = Float(k) / Float(face.count) * 2 * Float.pi
                uv.append(SIMD2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
            }
            for k in 1..<(face.count - 1) {
                idx.append(contentsOf: [base, base + UInt32(k), base + UInt32(k + 1)])
            }
        }
        return build(pos, nor, uv, idx)
    }

    /// Екі жақты бет: y = f(x, z), x,z ∈ [-1, 1]. uv.y = биіктік (градиент текстура үшін)
    static func surface(n: Int = 40, size: Float, heightScale: Float, f: (Float, Float) -> Float) -> MeshResource {
        var ys: [Float] = []
        var minY = Float.greatestFiniteMagnitude, maxY = -Float.greatestFiniteMagnitude
        for i in 0...n { for j in 0...n {
            let x = -1 + 2 * Float(j) / Float(n), z = -1 + 2 * Float(i) / Float(n)
            let y = f(x, z)
            ys.append(y); minY = min(minY, y); maxY = max(maxY, y)
        } }
        let range = max(0.0001, maxY - minY)
        var pos: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        for i in 0...n { for j in 0...n {
            let x = -1 + 2 * Float(j) / Float(n), z = -1 + 2 * Float(i) / Float(n)
            let y = ys[i * (n + 1) + j]
            pos.append(SIMD3(x * size, y * heightScale, z * size))
            uv.append(SIMD2(0.5, 1 - (y - minY) / range))
        } }
        // нормальдар
        var nor = [SIMD3<Float>](repeating: SIMD3(0, 1, 0), count: pos.count)
        for i in 0...n { for j in 0...n {
            let c = i * (n + 1) + j
            let l = pos[i * (n + 1) + max(0, j - 1)], r = pos[i * (n + 1) + min(n, j + 1)]
            let d = pos[max(0, i - 1) * (n + 1) + j], u = pos[min(n, i + 1) * (n + 1) + j]
            let nn = simd_cross(u - d, r - l)
            nor[c] = simd_length(nn) > 0 ? simd_normalize(nn) : SIMD3(0, 1, 0)
        } }
        var idx: [UInt32] = []
        let row = n + 1
        for i in 0..<n { for j in 0..<n {
            let a = UInt32(i * row + j), b = UInt32(i * row + j + 1)
            let c = UInt32((i + 1) * row + j + 1), d = UInt32((i + 1) * row + j)
            idx.append(contentsOf: [a, c, b, a, d, c])
        } }
        // артқы жағы
        let count = UInt32(pos.count)
        let pos2 = pos, uv2 = uv
        pos.append(contentsOf: pos2); uv.append(contentsOf: uv2)
        nor.append(contentsOf: nor.map { -$0 })
        for i in 0..<n { for j in 0..<n {
            let a = count + UInt32(i * row + j), b = count + UInt32(i * row + j + 1)
            let c = count + UInt32((i + 1) * row + j + 1), d = count + UInt32((i + 1) * row + j)
            idx.append(contentsOf: [a, b, c, a, c, d])
        } }
        return build(pos, nor, uv, idx)
    }
}

// MARK: - Ентити жасау көмекшілері

@MainActor
enum Make {
    static func model(_ mesh: MeshResource, _ mat: RealityKit.Material, name: String = "") -> ModelEntity {
        let e = ModelEntity(mesh: mesh, materials: [mat])
        e.name = name
        return e
    }

    static func sphere(_ r: Float, _ mat: RealityKit.Material) -> ModelEntity {
        ModelEntity(mesh: .generateSphere(radius: r), materials: [mat])
    }

    static func box(_ w: Float, _ h: Float, _ d: Float, _ mat: RealityKit.Material, radius: Float = 0) -> ModelEntity {
        ModelEntity(mesh: .generateBox(width: w, height: h, depth: d, cornerRadius: radius), materials: [mat])
    }

    /// Екі нүкте арасындағы цилиндр (сүйек, таяқша, қыр)
    static func rod(from a: SIMD3<Float>, to b: SIMD3<Float>, r: Float, _ mat: RealityKit.Material, segments: Int = 14) -> ModelEntity {
        let d = b - a
        let len = max(0.0001, simd_length(d))
        let e = ModelEntity(mesh: MeshGen.cylinder(r: r, h: len, segments: segments), materials: [mat])
        e.position = a + d * 0.5
        e.orientation = simd_quatf(from: SIMD3<Float>(0, 1, 0), to: d / len)
        return e
    }

    static func light(intensity: Float = 1800) -> Entity {
        let l = DirectionalLight()
        l.light.intensity = intensity
        l.light.color = .white
        l.orientation = simd_quatf(angle: -0.9, axis: SIMD3<Float>(1, 0, 0)) * simd_quatf(angle: 0.6, axis: SIMD3<Float>(0, 1, 0))
        return l
    }
}

extension Entity {
    /// Ең жақын InteractComponent бар ата-ентити
    var interactiveAncestor: Entity? {
        var e: Entity? = self
        while let cur = e {
            if cur.components.has(InteractComponent.self) { return cur }
            e = cur.parent
        }
        return nil
    }

    @MainActor func animate(to t: Transform, duration: TimeInterval = 0.6) {
        move(to: t, relativeTo: parent, duration: duration, timingFunction: .easeInOut)
    }

    @MainActor func animate(position p: SIMD3<Float>, scale s: SIMD3<Float>? = nil, rotation r: simd_quatf? = nil, duration: TimeInterval = 0.6) {
        var t = transform
        t.translation = p
        if let s { t.scale = s }
        if let r { t.rotation = r }
        move(to: t, relativeTo: parent, duration: duration, timingFunction: .easeInOut)
    }
}
