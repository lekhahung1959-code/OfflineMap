import Foundation

struct GPSInterpolator {
    private var from: GPSFix?
    private var to: GPSFix?
    private var startedAt: Date = .distantPast
    private var duration: TimeInterval = 1

    mutating func push(_ fix: GPSFix, now: Date = Date()) {
        guard to?.timestamp != fix.timestamp || to?.isSimulation != fix.isSimulation else { return }
        from = sample(now: now) ?? fix
        to = fix
        startedAt = now
        let interval = from.map { fix.timestamp.timeIntervalSince($0.timestamp) } ?? 1
        duration = min(2, max(0.25, interval.isFinite && interval > 0 ? interval : 1))
    }

    mutating func sample(now: Date = Date()) -> GPSFix? {
        guard let target = to else { return nil }
        guard let source = from else { return target }
        let t = min(1, max(0, now.timeIntervalSince(startedAt) / duration))
        return GPSFix(
            latitude: lerp(source.latitude, target.latitude, t),
            longitude: lerp(source.longitude, target.longitude, t),
            accuracy: lerp(source.accuracy, target.accuracy, t),
            speed: lerp(source.speed, target.speed, t),
            course: lerpAngle(source.course, target.course, t),
            altitude: lerp(source.altitude, target.altitude, t),
            timestamp: target.timestamp,
            isSimulation: target.isSimulation
        )
    }

    mutating func reset() {
        from = nil
        to = nil
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    private func lerpAngle(_ a: Double, _ b: Double, _ t: Double) -> Double {
        guard a >= 0, b >= 0 else { return b >= 0 ? b : a }
        let delta = ((b - a + 540).truncatingRemainder(dividingBy: 360)) - 180
        return (a + delta * t + 360).truncatingRemainder(dividingBy: 360)
    }
}

enum CameraPolicy {
    static func zoom(speedMetersPerSecond: Double) -> Double {
        min(17.4, max(15.8, 17.4 - max(0, speedMetersPerSecond - 5) * 0.12))
    }

    static func shouldRotate(speedMetersPerSecond: Double, course: Double) -> Bool {
        speedMetersPerSecond >= 1 && course >= 0 && course < 360
    }

    static func smoothAngle(from: Double, to: Double, factor: Double = 0.12) -> Double {
        let delta = ((to - from + 540).truncatingRemainder(dividingBy: 360)) - 180
        return (from + delta * factor + 360).truncatingRemainder(dividingBy: 360)
    }
}
