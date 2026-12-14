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


// MARK: - Қосымша мэштер (three.js аналогтары)

@MainActor
extension MeshGen {
    /// Торус доғасы (three.js TorusGeometry(R, r, radial, tubular, arc)): XY жазықтығында, Z — ось
    static func torusArc(R: Float, r: Float, arc: Float = 2 * .pi, tubular: Int = 48, radial: Int = 8) -> MeshResource {
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        for j in 0...radial {
            for i in 0...tubular {
                let u = Float(i) / Float(tubular) * arc
                let v = Float(j) / Float(radial) * 2 * .pi
                let c = SIMD3<Float>(R * cos(u), R * sin(u), 0)
                let p = SIMD3<Float>((R + r * cos(v)) * cos(u), (R + r * cos(v)) * sin(u), r * sin(v))
                pos.append(p); nor.append(simd_normalize(p - c))
                uv.append(SIMD2(Float(i) / Float(tubular), Float(j) / Float(radial)))
            }
        }
        let row = tubular + 1
        for j in 1...radial {
            for i in 1...tubular {
                let a = UInt32(row * j + i - 1), b = UInt32(row * (j - 1) + i - 1)
                let c = UInt32(row * (j - 1) + i), d = UInt32(row * j + i)
                idx.append(contentsOf: [a, b, d, b, c, d])
            }
        }
        return build(pos, nor, uv, idx)
    }

    /// Сфера бөлігі (three.js SphereGeometry(r, w, h, phiStart, phiLength, thetaStart, thetaLength))
    static func sphereSection(r: Float, w: Int = 32, h: Int = 20, phiStart: Float = 0, phiLength: Float = 2 * .pi, thetaStart: Float = 0, thetaLength: Float = .pi) -> MeshResource {
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        for iy in 0...h {
            let v = Float(iy) / Float(h)
            for ix in 0...w {
                let u = Float(ix) / Float(w)
                let x = -r * cos(phiStart + u * phiLength) * sin(thetaStart + v * thetaLength)
                let y = r * cos(thetaStart + v * thetaLength)
                let z = r * sin(phiStart + u * phiLength) * sin(thetaStart + v * thetaLength)
                let p = SIMD3<Float>(x, y, z)
                pos.append(p); nor.append(simd_length(p) > 0 ? simd_normalize(p) : SIMD3(0, 1, 0))
                uv.append(SIMD2(u, 1 - v))
            }
        }
        let row = w + 1
        for iy in 0..<h {
            for ix in 0..<w {
                let a = UInt32(iy * row + ix + 1), b = UInt32(iy * row + ix)
                let c = UInt32((iy + 1) * row + ix), d = UInt32((iy + 1) * row + ix + 1)
                idx.append(contentsOf: [a, b, d, b, c, d])
            }
        }
        return build(pos, nor, uv, idx)
    }

    /// Catmull-Rom қисығы бойынша нүктелер
    static func catmull(_ p: [SIMD3<Float>], samples: Int) -> [SIMD3<Float>] {
        guard p.count > 2 else { return p }
        var out: [SIMD3<Float>] = []
        let n = p.count - 1
        for s in 0...samples {
            let t = Float(s) / Float(samples) * Float(n)
            let i = min(n - 1, Int(t))
            let f = t - Float(i)
            let p0 = p[max(0, i - 1)], p1 = p[i], p2 = p[i + 1], p3 = p[min(n, i + 2)]
            let f2 = f * f, f3 = f2 * f
            let a = 2 * p1
            let b = (p2 - p0) * f
            let c = (2 * p0 - 5 * p1 + 4 * p2 - p3) * f2
            let d = (3 * p1 - p0 - 3 * p2 + p3) * f3
            out.append(0.5 * (a + b + c + d))
        }
        return out
    }

    /// Нүктелер бойымен түтік (TubeGeometry)
    static func tube(_ pts: [SIMD3<Float>], r: Float, sides: Int = 6, smooth: Int = 0) -> MeshResource {
        let path = smooth > 0 ? catmull(pts, samples: smooth) : pts
        guard path.count >= 2 else { return MeshResource.generateBox(size: 0.0001) }
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        var prevN: SIMD3<Float>? = nil
        for (i, p) in path.enumerated() {
            let a = path[max(0, i - 1)], b = path[min(path.count - 1, i + 1)]
            var t = b - a
            if simd_length(t) < 1e-7 { t = SIMD3(0, 1, 0) }
            t = simd_normalize(t)
            var n: SIMD3<Float>
            if let pn = prevN {
                n = pn - t * simd_dot(pn, t)
                if simd_length(n) < 1e-5 { n = abs(t.y) < 0.9 ? simd_cross(t, SIMD3(0, 1, 0)) : simd_cross(t, SIMD3(1, 0, 0)) }
            } else {
                n = abs(t.y) < 0.9 ? simd_cross(t, SIMD3(0, 1, 0)) : simd_cross(t, SIMD3(1, 0, 0))
            }
            n = simd_normalize(n); prevN = n
            let bn = simd_cross(t, n)
            for s in 0...sides {
                let ang = Float(s) / Float(sides) * 2 * .pi
                let d = n * cos(ang) + bn * sin(ang)
                pos.append(p + d * r); nor.append(d)
                uv.append(SIMD2(Float(s) / Float(sides), Float(i) / Float(path.count - 1)))
            }
        }
        let row = sides + 1
        for i in 0..<(path.count - 1) {
            for s in 0..<sides {
                let a = UInt32(i * row + s), b = UInt32(i * row + s + 1)
                let c = UInt32((i + 1) * row + s + 1), d = UInt32((i + 1) * row + s)
                idx.append(contentsOf: [a, d, b, b, d, c])
            }
        }
        return build(pos, nor, uv, idx)
    }

    /// Көп кесінді (LineSegments аналогы) — жіңішке призмалар бір мэште
    static func segments(_ segs: [(SIMD3<Float>, SIMD3<Float>)], r: Float, sides: Int = 4) -> MeshResource {
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        for (a, b) in segs {
            var t = b - a
            let len = simd_length(t)
            if len < 1e-7 { continue }
            t /= len
            let n = simd_normalize(abs(t.y) < 0.9 ? simd_cross(t, SIMD3(0, 1, 0)) : simd_cross(t, SIMD3(1, 0, 0)))
            let bn = simd_cross(t, n)
            let base = UInt32(pos.count)
            for end in [a, b] {
                for s in 0...sides {
                    let ang = Float(s) / Float(sides) * 2 * .pi
                    let d = n * cos(ang) + bn * sin(ang)
                    pos.append(end + d * r); nor.append(d); uv.append(SIMD2(Float(s) / Float(sides), end == a ? 0 : 1))
                }
            }
            let row = UInt32(sides + 1)
            for s in 0..<UInt32(sides) {
                let i0 = base + s, i1 = base + s + 1, j0 = base + row + s, j1 = base + row + s + 1
                idx.append(contentsOf: [i0, j0, i1, i1, j0, j1])
            }
        }
        if pos.isEmpty { return MeshResource.generateBox(size: 0.0001) }
        return build(pos, nor, uv, idx)
    }

    /// Үзік сызық: кесіндіні штрихтарға бөледі
    static func dashed(_ a: SIMD3<Float>, _ b: SIMD3<Float>, dash: Float = 0.01, gap: Float = 0.006) -> [(SIMD3<Float>, SIMD3<Float>)] {
        let len = simd_distance(a, b)
        guard len > 0 else { return [] }
        let d = (b - a) / len
        var out: [(SIMD3<Float>, SIMD3<Float>)] = []
        var s: Float = 0
        while s < len {
            let e = min(len, s + dash)
            out.append((a + d * s, a + d * e))
            s += dash + gap
        }
        return out
    }

    /// Торус түйіні (TorusKnotGeometry)
    static func torusKnot(R: Float, r: Float, tubular: Int = 120, sides: Int = 6, p: Float = 2, q: Float = 3) -> MeshResource {
        var pts: [SIMD3<Float>] = []
        for i in 0...tubular {
            let u = Float(i) / Float(tubular) * p * 2 * .pi
            let cu = cos(u), su = sin(u), quOverP = q / p * u, cs = cos(quOverP)
            pts.append(SIMD3(R * (2 + cs) * 0.5 * cu, R * (2 + cs) * su * 0.5, R * sin(quOverP) * 0.5))
        }
        return tube(pts, r: r, sides: sides)
    }

    /// Шеңбер (сызық) — XZ жазықтығында
    static func circlePoints(_ r: Float, n: Int = 48, y: Float = 0) -> [SIMD3<Float>] {
        (0...n).map { i in let a = Float(i) / Float(n) * 2 * .pi; return SIMD3(cos(a) * r, y, sin(a) * r) }
    }

    /// Дөңес көпжақтың жақтары (төбелер бойынша)
    static func convexFaces(_ v: [SIMD3<Float>]) -> [[Int]] {
        var faces: [[Int]] = []
        var seen = Set<String>()
        let n = v.count
        for i in 0..<n { for j in (i + 1)..<n { for k in (j + 1)..<n {
            var nn = simd_cross(v[j] - v[i], v[k] - v[i])
            if simd_length(nn) < 1e-6 { continue }
            nn = simd_normalize(nn)
            let d = simd_dot(nn, v[i])
            var pos = false, neg = false
            var on: [Int] = []
            for m in 0..<n {
                let s = simd_dot(nn, v[m]) - d
                if abs(s) < 1e-4 { on.append(m) } else if s > 0 { pos = true } else { neg = true }
            }
            if pos && neg { continue }
            let key = on.sorted().map(String.init).joined(separator: ",")
            if seen.contains(key) { continue }
            seen.insert(key)
            // бұрыш бойынша сұрыптау
            var c = SIMD3<Float>(0, 0, 0)
            for m in on { c += v[m] }
            c /= Float(on.count)
            let ax = simd_normalize(v[on[0]] - c)
            let ay = simd_cross(nn, ax)
            let sorted = on.sorted { a, b in
                atan2(simd_dot(v[a] - c, ay), simd_dot(v[a] - c, ax)) < atan2(simd_dot(v[b] - c, ay), simd_dot(v[b] - c, ax))
            }
            faces.append(sorted)
        } } }
        return faces
    }

    /// Жақтардан қырлар
    static func faceEdges(_ faces: [[Int]]) -> [(Int, Int)] {
        var set = Set<Int>()
        var out: [(Int, Int)] = []
        for f in faces {
            for i in 0..<f.count {
                let a = f[i], b = f[(i + 1) % f.count]
                let k = min(a, b) * 1000 + max(a, b)
                if !set.contains(k) { set.insert(k); out.append((min(a, b), max(a, b))) }
            }
        }
        return out
    }

    /// Жазық көпбұрыш (XZ жазықтығы, екі жақты)
    static func polygonXZ(_ pts: [SIMD2<Float>]) -> MeshResource {
        var pos: [SIMD3<Float>] = [], nor: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = [], idx: [UInt32] = []
        for side in 0..<2 {
            let base = UInt32(pos.count)
            for p in pts { pos.append(SIMD3(p.x, 0, p.y)); nor.append(SIMD3(0, side == 0 ? 1 : -1, 0)); uv.append(SIMD2(0.5, 0.5)) }
            for k in 1..<(pts.count - 1) {
                if side == 0 { idx.append(contentsOf: [base, base + UInt32(k + 1), base + UInt32(k)]) }
                else { idx.append(contentsOf: [base, base + UInt32(k), base + UInt32(k + 1)]) }
            }
        }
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

    /// three.js cylBetween: a-дан b-ға дейін (r — a жақта, r2 — b жақта)
    static func cyl(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ r: Float, _ mat: RealityKit.Material, r2: Float? = nil, segments: Int = 10) -> ModelEntity {
        let d = b - a
        let len = max(0.0001, simd_length(d))
        let mesh = r2 == nil ? MeshGen.cylinder(r: r, h: len, segments: segments) : MeshGen.frustum(r1: r, r2: r2!, h: len, segments: segments)
        let e = ModelEntity(mesh: mesh, materials: [mat])
        e.position = a + d * 0.5
        e.orientation = simd_quatf(from: SIMD3<Float>(0, 1, 0), to: d / len)
        return e
    }

    static func group(_ children: [Entity]) -> Entity {
        let g = Entity()
        for c in children { g.addChild(c) }
        return g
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
