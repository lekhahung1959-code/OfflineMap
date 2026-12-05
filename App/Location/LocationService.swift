import Foundation
import CoreLocation
import UIKit

@MainActor
final class LocationService: NSObject, @preconcurrency CLLocationManagerDelegate, ObservableObject {
    private let manager = CLLocationManager()
    private var oneShotContinuation: CheckedContinuation<GPSFix?, Never>?
    private var oneShotTimer: Timer?
    private var backgroundTestRunning = false
    private var backgroundTestActive = false
    private var backgroundTestDidObserve = false
    private var updating = false
    private var stopAfterOneShot = true

    var onFix: (@MainActor (GPSFix) -> Void)?
    var onAuthorizationChange: (@MainActor (CLAuthorizationStatus) -> Void)?
    var onHeading: (@MainActor (CLHeading) -> Void)?
    var onError: (@MainActor (String) -> Void)?
    var fixCount: Int = 0
    var backgroundFixCount: Int = 0
    private(set) var lastHeading: CLHeading?

    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }
    var accuracyAuthorization: CLAccuracyAuthorization { manager.accuracyAuthorization }
    var servicesEnabled: Bool { CLLocationManager.locationServicesEnabled() }
    var isTracking: Bool { updating }
    var backgroundUpdatesConfigured: Bool { manager.allowsBackgroundLocationUpdates }
    var backgroundTestObserved: Bool { backgroundTestDidObserve }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.headingFilter = 2
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.backgroundTestActive else { return }
                self.backgroundTestRunning = true
                self.backgroundTestDidObserve = true
            }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.backgroundTestRunning = false }
        }
    }

    func configure(background: Bool, activity: CLActivityType = .automotiveNavigation) {
        manager.activityType = activity
        manager.allowsBackgroundLocationUpdates = background
        manager.showsBackgroundLocationIndicator = background
    }

    func start(background: Bool, activity: CLActivityType = .automotiveNavigation) {
        configure(background: background, activity: activity)
        guard servicesEnabled else {
            onError?(NSLocalizedString("location.services_off", comment: ""))
            return
        }
        switch authorizationStatus {
        case .notDetermined:
            updating = true
            manager.requestWhenInUseAuthorization()
        case .restricted, .denied:
            updating = false
            onError?(NSLocalizedString("location.permission_denied", comment: ""))
        case .authorizedAlways, .authorizedWhenInUse:
            updating = true
            manager.startUpdatingLocation()
            if background, authorizationStatus != .authorizedAlways {
                manager.requestAlwaysAuthorization()
            }
            manager.startUpdatingHeading()
        @unknown default:
            updating = false
        }
    }

    func requestAlways() {
        switch authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    func requestFullAccuracy() {
        guard accuracyAuthorization == .reducedAccuracy else { return }
        manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "MapNavigation")
    }

    func stop() {
        updating = false
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
        finishOneShot(nil)
    }

    func requestOneShot(timeout: TimeInterval = 15, stopAfter: Bool = true) async -> GPSFix? {
        guard servicesEnabled else { return nil }
        guard authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse else {
            if authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
            return nil
        }
        stopAfterOneShot = stopAfter
        updating = true
        manager.startUpdatingLocation()
        return await withCheckedContinuation { continuation in
            if let previous = oneShotContinuation {
                oneShotContinuation = nil
                oneShotTimer?.invalidate()
                previous.resume(returning: nil)
            }
            oneShotContinuation = continuation
            oneShotTimer?.invalidate()
            oneShotTimer = Timer.scheduledTimer(withTimeInterval: timeout, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.finishOneShot(nil) }
            }
        }
    }

    func beginBackgroundTest() {
        backgroundFixCount = 0
        backgroundTestActive = true
        backgroundTestDidObserve = UIApplication.shared.applicationState == .background
        backgroundTestRunning = backgroundTestDidObserve
        start(background: true)
    }

    func endBackgroundTest() {
        backgroundTestActive = false
        backgroundTestRunning = false
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorizationChange?(manager.authorizationStatus)
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            if updating {
                manager.startUpdatingLocation()
                manager.startUpdatingHeading()
            }
        case .denied, .restricted:
            updating = false
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        fixCount += 1
        if backgroundTestActive && (backgroundTestRunning || UIApplication.shared.applicationState == .background) { backgroundFixCount += 1 }
        let fix = GPSFix(location: location)
        onFix?(fix)
        finishOneShot(fix)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        onError?(error.localizedDescription)
        finishOneShot(nil)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        lastHeading = newHeading
        onHeading?(newHeading)
    }

    private func finishOneShot(_ fix: GPSFix?) {
        guard let continuation = oneShotContinuation else { return }
        oneShotContinuation = nil
        oneShotTimer?.invalidate()
        oneShotTimer = nil
        continuation.resume(returning: fix)
        if stopAfterOneShot {
            updating = false
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
        }
    }
}
