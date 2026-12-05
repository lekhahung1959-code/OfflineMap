import Foundation
import CoreLocation

struct VietnamGeometry {
    static let southwest = CLLocationCoordinate2D(latitude: 8.583252, longitude: 102.127441)
    static let northeast = CLLocationCoordinate2D(latitude: 23.345215, longitude: 109.444922)
    static let defaultCenter = CLLocationCoordinate2D(latitude: 16.2, longitude: 106.5)

    private let polygons: [[[CLLocationCoordinate2D]]]

    init(bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: "vietnam", withExtension: "geojson", subdirectory: "geo"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let geometry = object["geometry"] as? [String: Any],
              let type = geometry["type"] as? String,
              let coordinates = geometry["coordinates"] as? [Any] else {
            throw NSError(domain: "VietnamGeometry", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không đọc được ranh giới Việt Nam."])
        }
        let rawPolygons: [[Any]]
        if type == "Polygon" {
            rawPolygons = [coordinates]
        } else {
            rawPolygons = coordinates as? [[Any]] ?? []
        }
        polygons = rawPolygons.compactMap { polygon in
            guard let rings = polygon as? [[Any]] else { return nil }
            return rings.compactMap { ring in
                guard let points = ring as? [[Double]], points.count >= 3 else { return nil }
                return points.map { CLLocationCoordinate2D(latitude: $0[1], longitude: $0[0]) }
            }
        }
    }

    func contains(latitude: Double, longitude: Double) -> Bool {
        for polygon in polygons {
            guard let outer = polygon.first, contains(latitude: latitude, longitude: longitude, in: outer) else { continue }
            var insideHole = false
            for hole in polygon.dropFirst() {
                if contains(latitude: latitude, longitude: longitude, in: hole) {
                    insideHole = true
                    break
                }
            }
            if !insideHole { return true }
        }
        return false
    }

    private func contains(latitude: Double, longitude: Double, in ring: [CLLocationCoordinate2D]) -> Bool {
        var inside = false
        var j = ring.count - 1
        for i in 0..<ring.count {
            let a = ring[i]
            let b = ring[j]
            let intersects = ((a.latitude > latitude) != (b.latitude > latitude)) &&
                (longitude < (b.longitude - a.longitude) * (latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude)
            if intersects { inside.toggle() }
            j = i
        }
        return inside
    }
}
