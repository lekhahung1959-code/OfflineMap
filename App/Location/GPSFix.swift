import Foundation
import CoreLocation

struct GPSFix: Equatable, Sendable {
    var latitude: Double
    var longitude: Double
    var accuracy: Double
    var speed: Double
    var course: Double
    var altitude: Double
    var timestamp: Date
    var isSimulation: Bool = false

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var age: TimeInterval { Date().timeIntervalSince(timestamp) }
    var speedKmh: Double { max(0, speed * 3.6) }
    var hasValidCourse: Bool { course >= 0 && course < 360 }

    init(location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        accuracy = location.horizontalAccuracy
        speed = max(0, location.speed)
        course = location.course >= 0 ? location.course : -1
        altitude = location.altitude
        timestamp = location.timestamp
    }

    init(latitude: Double, longitude: Double, accuracy: Double, speed: Double, course: Double, altitude: Double, timestamp: Date = Date(), isSimulation: Bool = false) {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracy = accuracy
        self.speed = speed
        self.course = course
        self.altitude = altitude
        self.timestamp = timestamp
        self.isSimulation = isSimulation
    }
}
