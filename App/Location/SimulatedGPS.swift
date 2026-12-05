import Foundation

@MainActor
final class SimulatedGPS {
    private let route: [(longitude: Double, latitude: Double)] = [
        (106.6881, 20.8449), (106.6892, 20.8453), (106.6894, 20.8463),
        (106.6884, 20.8466), (106.6877, 20.8475), (106.6868, 20.8482),
        (106.6881, 20.8449),
    ]
    private var timer: Timer?
    private var index = 0
    private var progress: Double = 0
    private let onFix: @MainActor (GPSFix) -> Void

    init(onFix: @escaping @MainActor (GPSFix) -> Void) { self.onFix = onFix }

    func start() {
        stop()
        index = 0
        progress = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard index + 1 < route.count else {
            index = 0
            progress = 0
            return
        }
        let a = route[index]
        let b = route[index + 1]
        let distance = haversine(a, b)
        progress += 8 / max(1, distance)
        if progress >= 1 {
            index += 1
            progress = 0
            return
        }
        onFix(GPSFix(
            latitude: a.latitude + (b.latitude - a.latitude) * progress,
            longitude: a.longitude + (b.longitude - a.longitude) * progress,
            accuracy: 3,
            speed: 8,
            course: bearing(a, b),
            altitude: 4,
            isSimulation: true
        ))
    }

    private func haversine(_ a: (longitude: Double, latitude: Double), _ b: (longitude: Double, latitude: Double)) -> Double {
        let lat1 = a.latitude * Double.pi / 180
        let lat2 = b.latitude * Double.pi / 180
        let dLat = (b.latitude - a.latitude) * Double.pi / 180
        let dLon = (b.longitude - a.longitude) * Double.pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 6_371_000 * 2 * atan2(sqrt(h), sqrt(max(0, 1 - h)))
    }

    private func bearing(_ a: (longitude: Double, latitude: Double), _ b: (longitude: Double, latitude: Double)) -> Double {
        let lat1 = a.latitude * Double.pi / 180
        let lat2 = b.latitude * Double.pi / 180
        let dLon = (b.longitude - a.longitude) * Double.pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (atan2(y, x) * 180 / Double.pi + 360).truncatingRemainder(dividingBy: 360)
    }
}
