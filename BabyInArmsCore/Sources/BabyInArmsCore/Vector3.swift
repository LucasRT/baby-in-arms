import Foundation

public struct Vector3: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public var length: Double { (x * x + y * y + z * z).squareRoot() }

    /// Angle to another vector, in degrees.
    func angle(to other: Vector3) -> Double {
        let lengths = length * other.length
        guard lengths > 1e-12 else { return 0 }
        let cosine = (x * other.x + y * other.y + z * other.z) / lengths
        return acos(min(1, max(-1, cosine))) * 180 / .pi
    }

    /// One step of an exponential moving average towards `target`.
    func eased(to target: Vector3, dt: Double, tau: Double) -> Vector3 {
        let k = 1 - exp(-dt / tau)
        return Vector3(x + (target.x - x) * k, y + (target.y - y) * k, z + (target.z - z) * k)
    }
}
