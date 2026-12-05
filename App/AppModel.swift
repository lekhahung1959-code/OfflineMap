import Foundation
import SwiftUI
import Combine
import CoreLocation
import MapLibre
import UIKit
import QuartzCore

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return NSLocalizedString("theme.system", comment: "")
        case .light: return NSLocalizedString("theme.light", comment: "")
        case .dark: return NSLocalizedString("theme.dark", comment: "")
        }
    }
}

enum ActivityMode: String, CaseIterable, Identifiable {
    case automotive
    case fitness
    case other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automotive: return NSLocalizedString("activity.automotive", comment: "")
        case .fitness: return NSLocalizedString("activity.fitness", comment: "")
        case .other: return NSLocalizedString("activity.other", comment: "")
        }
    }
    var clActivityType: CLActivityType {
        switch self {
        case .automotive: return .automotiveNavigation
        case .fitness: return .fitness
        case .other: return .otherNavigation
        }
    }
}

struct MapProbeResult: Sendable {
    var rendered: Bool
    var hanoiBuildingCount: Int
    var haiPhongBuildingCount: Int
    var labelSamples: [String]
    var error: String?

    var buildingCount: Int { hanoiBuildingCount + haiPhongBuildingCount }
}

struct PerformanceSample: Sendable {
    var averageFPS: Double
    var minimumFPS: Double
    var memoryBefore: UInt64?
    var memoryAfter: UInt64?
    var seconds: Double
}

@MainActor
final class AppModel: ObservableObject {
    @Published var archives: [MapArchive] = []
    @Published var selectedArchive: MapArchive?
    @Published var themeMode: ThemeMode = .system {
        didSet { UserDefaults.standard.set(themeMode.rawValue, forKey: "themeMode") }
    }
    @Published var theme: MapTheme = .light
    @Published var followEnabled = true
    @Published var courseUp = true
    @Published var show3D = true
    @Published var autoFollow = true {
        didSet { UserDefaults.standard.set(autoFollow, forKey: "autoFollow") }
    }
    @Published var keepAwake = true {
        didSet {
            UserDefaults.standard.set(keepAwake, forKey: "keepAwake")
            updateIdleTimer()
        }
    }
    @Published var backgroundGPS = false {
        didSet {
            UserDefaults.standard.set(backgroundGPS, forKey: "backgroundGPS")
            locationService.configure(background: backgroundGPS, activity: activityMode.clActivityType)
            if navigationActive, backgroundGPS { locationService.requestAlways() }
        }
    }
    @Published var activityMode: ActivityMode = .automotive {
        didSet {
            UserDefaults.standard.set(activityMode.rawValue, forKey: "activityMode")
            if navigationActive { locationService.configure(background: backgroundGPS, activity: activityMode.clActivityType) }
        }
    }
    @Published var navigationActive = false
    @Published var simulationActive = false
    @Published var latestFix: GPSFix?
    private var lastRealFix: GPSFix?
    @Published var gpsMessage = NSLocalizedString("gps.not_started", comment: "")
    @Published var mapFullyRendered = false
    @Published var mapStyleLoaded = false
    @Published var mapError: String?
    @Published var glyphErrors: [String] = []
    @Published var spriteErrors: [String] = []
    @Published var performanceSample: PerformanceSample?

    private(set) var mapView: MLNMapView?
    private var requestedStyleURL: URL?
    private var placeholderActive = false
    private(set) var displayFix: GPSFix?
    private let locationService = LocationService()
    private var simulatedGPS: SimulatedGPS!
    private var interpolator = GPSInterpolator()
    private var smoothedHeading: Double = 0
    private var lastFollowFix: GPSFix?
    private var autoFollowTask: Task<Void, Never>?
    private var simulationStopTask: Task<Void, Never>?
    private var simulationFixCount = 0
    private var simulationMaxStepMeters = 0.0
    private var simulationStartCoordinate: CLLocationCoordinate2D?
    private var simulationCourseChanged = false
    private var previousSimulationCoordinate: CLLocationCoordinate2D?
    private var previousSimulationCourse: Double?
    private var simulationStartCourse: Double?
    private var simulationHeadingChange = 0.0
    private var simulationCameraSamples = 0
    private var simulationCameraGoodSamples = 0
    private var mapProbeContinuation: CheckedContinuation<Void, Never>?
    private var mapProbeTimeout: Task<Void, Never>?
    private var cachedMapProbe: MapProbeResult?
    private var cachedMapProbeDate: Date?
    private var lastFrameTime: CFTimeInterval?
    private var frameIntervals: [Double] = []
    private var performanceProbeActive = false
    private var performanceProbeStart: Date?
    private var performanceProbePreviousFollow = true
    private var performanceCamera: (center: CLLocationCoordinate2D, zoom: Double, direction: Double, pitch: CGFloat)?
    private var performanceMemoryBefore: UInt64?
    private var vietnamGeometry: VietnamGeometry?
    private var scopedArchiveURL: URL?
    private var lastMapSize: CGSize?

    init() {
        if let raw = UserDefaults.standard.string(forKey: "themeMode"), let mode = ThemeMode(rawValue: raw) { themeMode = mode }
        if let raw = UserDefaults.standard.string(forKey: "activityMode"), let mode = ActivityMode(rawValue: raw) { activityMode = mode }
        autoFollow = UserDefaults.standard.object(forKey: "autoFollow") as? Bool ?? true
        keepAwake = UserDefaults.standard.object(forKey: "keepAwake") as? Bool ?? true
        backgroundGPS = UserDefaults.standard.object(forKey: "backgroundGPS") as? Bool ?? false
        vietnamGeometry = try? VietnamGeometry()
        simulatedGPS = SimulatedGPS { [weak self] fix in self?.receive(fix) }
        locationService.onFix = { [weak self] fix in self?.receive(fix) }
        locationService.onAuthorizationChange = { [weak self] status in
            guard let self else { return }
            switch status {
            case .authorizedAlways, .authorizedWhenInUse:
                self.gpsMessage = status == .authorizedAlways ? NSLocalizedString("gps.always", comment: "") : NSLocalizedString("gps.when_in_use", comment: "")
            case .denied, .restricted:
                self.gpsMessage = NSLocalizedString("gps.denied", comment: "")
            case .notDetermined:
                self.gpsMessage = NSLocalizedString("gps.not_determined", comment: "")
            @unknown default: break
            }
            RotatingLog.shared.log("Location authorization changed: \(status.rawValue)")
        }
        locationService.onHeading = { [weak self] _ in self?.gpsMessage = NSLocalizedString("gps.tracking", comment: "") }
        locationService.onError = { [weak self] message in
            self?.gpsMessage = message
            RotatingLog.shared.log("Location error: \(message)")
        }
        refreshArchives()
        if let bookmarked = FileLocator.resolveBookmark() {
            if let match = archives.first(where: { $0.url == bookmarked }) {
                selectedArchive = match
            } else {
                let accessing = bookmarked.startAccessingSecurityScopedResource()
                let archive = makeArchive(from: bookmarked)
                if archive.header != nil {
                    archives.append(archive)
                    selectedArchive = archive
                    if accessing { scopedArchiveURL = bookmarked }
                } else if accessing {
                    bookmarked.stopAccessingSecurityScopedResource()
                }
            }
        }
        RotatingLog.shared.log("App launched; maps found=\(archives.count); selected=\(selectedArchive?.name ?? "none")")
    }

    var effectiveTheme: MapTheme {
        themeMode == .system ? theme : (themeMode == .light ? .light : .dark)
    }

    var location: LocationService { locationService }
    var hasUsableMap: Bool { selectedArchive?.isValid == true && !placeholderActive && mapStyleLoaded && mapFullyRendered }
    var vietnamCameraBoundsConfigured: Bool {
        guard let bounds = mapView?.maximumScreenBounds else { return false }
        return abs(bounds.sw.latitude - VietnamGeometry.southwest.latitude) < 0.00001
            && abs(bounds.sw.longitude - VietnamGeometry.southwest.longitude) < 0.00001
            && abs(bounds.ne.latitude - VietnamGeometry.northeast.latitude) < 0.00001
            && abs(bounds.ne.longitude - VietnamGeometry.northeast.longitude) < 0.00001
    }

    func isInsideVietnam(latitude: Double, longitude: Double) -> Bool {
        vietnamGeometry?.contains(latitude: latitude, longitude: longitude) ?? false
    }

    var gpsSpeedKmh: Double { latestFix?.speedKmh ?? 0 }
    var gpsAccuracy: Double { latestFix?.accuracy ?? 0 }
    var fixIsStale: Bool { latestFix.map { $0.age > 10 } ?? true }
    var fixOutsideVietnam: Bool {
        guard let fix = latestFix else { return false }
        return vietnamGeometry?.contains(latitude: fix.latitude, longitude: fix.longitude) == false
    }

    func updateSystemTheme(_ colorScheme: ColorScheme) {
        let next: MapTheme = colorScheme == .dark ? .dark : .light
        guard next != theme else { return }
        theme = next
        if themeMode == .system { reloadStyle() }
    }

    func refreshArchives() {
        let previousHeaderError = selectedArchive?.headerError
        let previousArchiveURL = selectedArchive?.url
        let previousWasValid = selectedArchive?.isValid == true
        let documents = FileLocator.scanDocuments()
        archives = documents
        if let selectedArchive {
            if let match = documents.first(where: { $0.url == selectedArchive.url }) {
                self.selectedArchive = match
            } else if isExternalArchive(selectedArchive.url), FileManager.default.fileExists(atPath: selectedArchive.url.path) {
                if !archives.contains(where: { $0.url == selectedArchive.url }) { archives.append(selectedArchive) }
            } else {
                if let old = scopedArchiveURL { old.stopAccessingSecurityScopedResource(); scopedArchiveURL = nil }
                self.selectedArchive = documents.first
            }
        } else {
            selectedArchive = documents.first
        }
        if let selectedArchive, !selectedArchive.isValid {
            mapError = selectedArchive.headerError
        } else if mapError != nil, mapError == previousHeaderError {
            mapError = nil
        }
        let selectionChanged = selectedArchive?.url != previousArchiveURL
            || previousWasValid != (selectedArchive?.isValid == true)
        if selectionChanged, let mapView {
            if selectedArchive?.isValid == true {
                reloadStyle()
            } else {
                loadPlaceholderStyle(on: mapView)
            }
        }
    }

    func selectArchive(_ archive: MapArchive) {
        guard archive.isValid else { return }
        if let old = scopedArchiveURL, old != archive.url {
            old.stopAccessingSecurityScopedResource()
            scopedArchiveURL = nil
        }
        if isExternalArchive(archive.url), scopedArchiveURL != archive.url {
            if archive.url.startAccessingSecurityScopedResource() { scopedArchiveURL = archive.url }
        }
        selectedArchive = archive
        FileLocator.saveBookmark(archive.url)
        reloadStyle()
        RotatingLog.shared.log("Selected map: \(archive.name), \(archive.sizeDescription)")
    }

    func importArchive(from url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        let archive = makeArchive(from: url)
        if !archives.contains(where: { $0.url == archive.url }) { archives.append(archive) }
        if archive.isValid {
            if accessing { url.stopAccessingSecurityScopedResource() }
            selectArchive(archive)
        } else {
            if accessing { url.stopAccessingSecurityScopedResource() }
            mapError = archive.headerError
        }
    }

    private func makeArchive(from url: URL) -> MapArchive {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey])
        let parsed = try? PMTilesHeaderParser.parse(fileURL: url)
        return MapArchive(
            url: url,
            name: url.lastPathComponent,
            size: UInt64(max(0, values?.fileSize ?? 0)),
            modified: values?.contentModificationDate ?? Date(),
            header: parsed,
            headerError: parsed == nil ? NSLocalizedString("map.invalid_file", comment: "") : nil
        )
    }

    private func isExternalArchive(_ url: URL) -> Bool {
        !url.standardizedFileURL.path.hasPrefix(FileLocator.documentsDirectory.standardizedFileURL.path + "/")
    }

    func initialStyle() -> (url: URL?, isMapStyle: Bool) {
        if let archive = selectedArchive, archive.isValid,
           let url = try? StyleLoader.styleURL(theme: effectiveTheme, archiveURL: archive.url) {
            return (url, true)
        }
        return (StyleLoader.placeholderURL(), false)
    }

    func attachMap(_ map: MLNMapView, initialStyleURL: URL?, initialStyleIsMap: Bool) {
        mapView = map
        requestedStyleURL = initialStyleURL
        placeholderActive = !initialStyleIsMap
        mapStyleLoaded = false
        mapFullyRendered = false
        map.minimumZoomLevel = 4
        map.maximumZoomLevel = 18.5
        map.minimumPitch = 0
        map.maximumPitch = 70
        map.maximumScreenBounds = MLNCoordinateBounds(sw: VietnamGeometry.southwest, ne: VietnamGeometry.northeast)
        map.showsUserLocation = false
        map.showsLogoView = false
        map.showsCompassView = false
        map.showsAttributionButton = false
        map.setCenter(VietnamGeometry.defaultCenter, zoomLevel: 5, animated: false)
        updateCameraConstraints(size: map.bounds.size)
        if initialStyleIsMap {
            mapError = nil
            cachedMapProbe = nil
        } else if selectedArchive?.isValid == true {
            reloadStyle()
        }
    }

    func detachMap() {
        mapView = nil
        requestedStyleURL = nil
        placeholderActive = false
        lastMapSize = nil
        mapStyleLoaded = false
        mapFullyRendered = false
        autoFollowTask?.cancel()
    }

    func updateCameraConstraints(size: CGSize) {
        guard size.width > 1, size.height > 1, lastMapSize != size else { return }
        lastMapSize = size
        let longitudeSpan = VietnamGeometry.northeast.longitude - VietnamGeometry.southwest.longitude
        let mercatorSpan = (
            asinh(tan(VietnamGeometry.northeast.latitude * Double.pi / 180))
                - asinh(tan(VietnamGeometry.southwest.latitude * Double.pi / 180))
        ) * 180 / Double.pi
        let margin = 1.08
        let visibleLongitudeAtZero = 360 * size.width / 512
        let visibleMercatorAtZero = 360 * size.height / 512
        let zoomForWidth = log2(visibleLongitudeAtZero / (longitudeSpan * margin))
        let zoomForHeight = log2(visibleMercatorAtZero / (mercatorSpan * margin))
        let minimum = max(0, min(zoomForWidth, zoomForHeight))
        mapView?.minimumZoomLevel = minimum
        if let mapView, mapView.zoomLevel < minimum {
            mapView.setZoomLevel(minimum, animated: false)
        }
    }

    func reloadStyle() {
        guard let mapView else { return }
        guard let archive = selectedArchive, archive.isValid else {
            loadPlaceholderStyle(on: mapView)
            return
        }
        do {
            let url = try StyleLoader.styleURL(theme: effectiveTheme, archiveURL: archive.url)
            mapFullyRendered = false
            mapStyleLoaded = false
            mapError = nil
            cachedMapProbe = nil
            glyphErrors.removeAll()
            spriteErrors.removeAll()
            requestedStyleURL = url
            placeholderActive = false
            mapView.styleURL = url
            RotatingLog.shared.log("Loading \(effectiveTheme.rawValue) style for \(archive.name)")
        } catch {
            mapFullyRendered = false
            mapStyleLoaded = false
            mapError = error.localizedDescription
            RotatingLog.shared.log("Style load error: \(error.localizedDescription)")
        }
    }

    private func loadPlaceholderStyle(on map: MLNMapView) {
        mapFullyRendered = false
        mapStyleLoaded = false
        placeholderActive = true
        cachedMapProbe = nil
        if let placeholder = StyleLoader.placeholderURL() {
            requestedStyleURL = placeholder
            map.styleURL = placeholder
        } else {
            requestedStyleURL = nil
            map.styleJSON = StyleLoader.placeholderJSON
        }
    }

    func styleDidLoad(_ style: MLNStyle) {
        guard let mapView, mapView.styleURL == requestedStyleURL else { return }
        mapStyleLoaded = !placeholderActive
        style.layer(withIdentifier: "buildings-3d")?.isVisible = show3D
        if !placeholderActive { mapError = nil }
        RotatingLog.shared.log(placeholderActive ? "Placeholder style loaded" : "Map style loaded")
    }

    func mapDidRender() {
        guard mapStyleLoaded else { return }
        mapFullyRendered = true
        if let continuation = mapProbeContinuation {
            mapProbeContinuation = nil
            mapProbeTimeout?.cancel()
            continuation.resume()
        }
    }

    func mapDidFail(_ message: String) {
        mapError = message
        mapFullyRendered = false
        mapStyleLoaded = false
        RotatingLog.shared.log("Map render error: \(message)")
        if let continuation = mapProbeContinuation {
            mapProbeContinuation = nil
            mapProbeTimeout?.cancel()
            continuation.resume()
        }
    }

    func glyphDidError(fontStack: [String], range: NSRange) {
        let message = "\(fontStack.joined(separator: ",")) \(range.location)-\(range.location + range.length - 1)"
        if !glyphErrors.contains(message) { glyphErrors.append(message) }
        RotatingLog.shared.log("Glyph error: \(message)")
    }

    func spriteDidError(_ message: String) {
        if !spriteErrors.contains(message) { spriteErrors.append(message) }
        RotatingLog.shared.log("Sprite error: \(message)")
    }

    func userDidPan() {
        followEnabled = false
        autoFollowTask?.cancel()
        guard autoFollow else { return }
        autoFollowTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.followEnabled = true
            self.recenter(animated: true)
        }
    }

    func recenter(animated: Bool = true) {
        autoFollowTask?.cancel()
        followEnabled = true
        guard let mapView else { return }
        if let fix = displayFix ?? latestFix {
            mapView.setCenter(fix.coordinate, zoomLevel: CameraPolicy.zoom(speedMetersPerSecond: fix.speed), animated: animated)
            if courseUp, fix.hasValidCourse, fix.speed >= 1 { smoothedHeading = fix.course }
        } else {
            mapView.setCenter(VietnamGeometry.defaultCenter, zoomLevel: mapView.minimumZoomLevel + 0.4, animated: animated)
        }
    }

    func zoomIn() { mapView?.setZoomLevel(min(18.5, (mapView?.zoomLevel ?? 16) + 1), animated: true) }
    func zoomOut() { mapView?.setZoomLevel(max(mapView?.minimumZoomLevel ?? 4, (mapView?.zoomLevel ?? 16) - 1), animated: true) }

    func northUp() {
        let use3D = !(courseUp && show3D)
        courseUp = use3D
        show3D = use3D
        mapView?.style?.layer(withIdentifier: "buildings-3d")?.isVisible = use3D
        if use3D {
            if let fix = displayFix ?? latestFix, fix.hasValidCourse { smoothedHeading = fix.course }
            setPitch(60)
        } else {
            mapView?.setDirection(0, animated: true)
            setPitch(0)
        }
    }

    func toggle3D() {
        show3D.toggle()
        mapView?.style?.layer(withIdentifier: "buildings-3d")?.isVisible = show3D
        setPitch(show3D ? 60 : 0)
    }

    private func setPitch(_ pitch: CGFloat, animated: Bool = false) {
        guard let mapView else { return }
        let camera = mapView.camera
        camera.pitch = max(mapView.minimumPitch, min(mapView.maximumPitch, pitch))
        mapView.setCamera(camera, animated: animated)
    }

    func setThemeMode(_ mode: ThemeMode) {
        themeMode = mode
        reloadStyle()
    }

    func startNavigation() {
        if simulationActive { stopSimulation() }
        simulatedGPS.stop()
        simulationStopTask?.cancel()
        navigationActive = true
        followEnabled = true
        locationService.start(background: backgroundGPS, activity: activityMode.clActivityType)
        updateIdleTimer()
        RotatingLog.shared.log("Navigation started; background=\(backgroundGPS)")
    }

    func stopNavigation() {
        navigationActive = false
        if simulationActive { stopSimulation() }
        locationService.stop()
        updateIdleTimer()
        RotatingLog.shared.log("Navigation stopped")
    }

    func toggleSimulation(duration: TimeInterval? = nil) {
        if simulationActive {
            stopSimulation()
            return
        }
        locationService.stop()
        navigationActive = true
        simulationActive = true
        followEnabled = true
        courseUp = true
        show3D = true
        mapView?.style?.layer(withIdentifier: "buildings-3d")?.isVisible = true
        simulationFixCount = 0
        simulationMaxStepMeters = 0
        simulationCourseChanged = false
        previousSimulationCoordinate = nil
        previousSimulationCourse = nil
        simulationStartCourse = nil
        simulationHeadingChange = 0
        simulationCameraSamples = 0
        simulationCameraGoodSamples = 0
        simulatedGPS.start()
        updateIdleTimer()
        RotatingLog.shared.log("Simulated GPS started")
        simulationStopTask?.cancel()
        if let duration {
            simulationStopTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.stopSimulation()
            }
        }
    }

    func stopSimulation() {
        let wasActive = simulationActive
        simulatedGPS.stop()
        simulationActive = false
        simulationStopTask?.cancel()
        if wasActive {
            navigationActive = false
            restoreLastRealFix()
        }
        updateIdleTimer()
        RotatingLog.shared.log("Simulated GPS stopped; fixes=\(simulationFixCount); maxStep=\(Int(simulationMaxStepMeters))m")
    }

    private func restoreLastRealFix() {
        interpolator.reset()
        if let real = lastRealFix {
            latestFix = real
            interpolator.push(real)
            displayFix = interpolator.sample()
            gpsMessage = real.age < 10
                ? (fixOutsideVietnam ? NSLocalizedString("gps.outside", comment: "") : NSLocalizedString("gps.tracking", comment: ""))
                : NSLocalizedString("gps.stale", comment: "")
        } else {
            latestFix = nil
            displayFix = nil
            gpsMessage = NSLocalizedString("gps.not_started", comment: "")
        }
    }

    func requestAlwaysPermission() { locationService.requestAlways() }
    func requestFullAccuracy() { locationService.requestFullAccuracy() }
    func requestOneShot() async -> GPSFix? { await locationService.requestOneShot(stopAfter: !navigationActive) }
    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
    func openFilesApp() {
        guard let url = URL(string: "shareddocuments://") else { return }
        UIApplication.shared.open(url)
    }

    func showAttribution() {
        guard let mapView else { return }
        mapView.showAttribution(mapView)
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = navigationActive && keepAwake
    }

    private func receive(_ fix: GPSFix) {
        if !fix.isSimulation, simulationActive { return }
        latestFix = fix
        interpolator.push(fix)
        displayFix = interpolator.sample()
        if fix.isSimulation {
            simulationFixCount += 1
            if let previous = previousSimulationCoordinate {
                simulationMaxStepMeters = max(simulationMaxStepMeters, haversine(previous, fix.coordinate))
            } else {
                simulationStartCoordinate = fix.coordinate
            }
            if fix.hasValidCourse {
                if simulationStartCourse == nil { simulationStartCourse = fix.course }
                if let start = simulationStartCourse {
                    simulationHeadingChange = max(simulationHeadingChange, abs(angleDifference(fix.course, start)))
                }
                if let previous = previousSimulationCourse, abs(angleDifference(fix.course, previous)) > 5 {
                    simulationCourseChanged = true
                }
                previousSimulationCourse = fix.course
            }
            previousSimulationCoordinate = fix.coordinate
        } else {
            lastRealFix = fix
        }
        if fix.age < 10 {
            gpsMessage = fixOutsideVietnam ? NSLocalizedString("gps.outside", comment: "") : NSLocalizedString("gps.tracking", comment: "")
        }
    }

    func frameUpdate() {
        let now = CACurrentMediaTime()
        defer { lastFrameTime = now }
        displayFix = interpolator.sample()
        if performanceProbeActive { updatePerformanceCamera(now: now) }
        if followEnabled, let mapView, let fix = displayFix, fix.age < 15 {
            let targetZoom = CameraPolicy.zoom(speedMetersPerSecond: fix.speed)
            if courseUp {
                if CameraPolicy.shouldRotate(speedMetersPerSecond: fix.speed, course: fix.course) {
                    smoothedHeading = CameraPolicy.smoothAngle(from: smoothedHeading, to: fix.course)
                }
                mapView.direction = smoothedHeading
            }
            setPitch(show3D ? 60 : 0)
            mapView.setCenter(fix.coordinate, zoomLevel: targetZoom, animated: false)
            if simulationActive {
                simulationCameraSamples += 1
                let distance = haversine(mapView.centerCoordinate, fix.coordinate)
                let directionError = abs(angleDifference(mapView.direction, smoothedHeading))
                if distance < 25 && (!courseUp || directionError < 10) { simulationCameraGoodSamples += 1 }
            }
            lastFollowFix = fix
        }
        if performanceProbeActive, let previous = lastFrameTime {
            let interval = now - previous
            if interval > 0, interval < 1 { frameIntervals.append(interval) }
        }
        if performanceProbeActive, let start = performanceProbeStart, Date().timeIntervalSince(start) >= 10 {
            finishPerformanceProbe()
        }
    }

    func probeMap() async -> MapProbeResult {
        if let cached = cachedMapProbe, let date = cachedMapProbeDate, Date().timeIntervalSince(date) < 20 { return cached }
        guard let mapView, let archive = selectedArchive, archive.isValid else {
            return MapProbeResult(rendered: false, hanoiBuildingCount: 0, haiPhongBuildingCount: 0, labelSamples: [], error: NSLocalizedString("map.no_archive", comment: ""))
        }
        guard mapView.style != nil else {
            return MapProbeResult(rendered: false, hanoiBuildingCount: 0, haiPhongBuildingCount: 0, labelSamples: [], error: "Style chưa tải xong. Hãy đợi bản đồ hiện rồi chạy lại.")
        }
        let oldCenter = mapView.centerCoordinate
        let oldZoom = mapView.zoomLevel
        let oldDirection = mapView.direction
        let oldPitch = mapView.camera.pitch
        let oldFollow = followEnabled
        let buildingLayer = mapView.style?.layer(withIdentifier: "buildings-3d")
        let oldBuildingVisibility = buildingLayer?.isVisible
        followEnabled = false
        autoFollowTask?.cancel()
        buildingLayer?.isVisible = true
        let deadline = Date().addingTimeInterval(18)
        let labelLayers = ["roads_labels_major", "roads_labels_minor", "places_locality", "places_country", "water_label_lakes"]
        let rect = CGRect(x: mapView.bounds.midX - 90, y: mapView.bounds.midY - 90, width: 180, height: 180)

        mapFullyRendered = false
        mapView.setCenter(CLLocationCoordinate2D(latitude: 21.0285, longitude: 105.8542), zoomLevel: 16.5, animated: false)
        mapView.direction = 0
        setPitch(60)
        await waitForMapRender(deadline: deadline)
        let hanoiRendered = mapFullyRendered && mapError == nil
        let hanoiBuildings = mapView.visibleFeatures(in: rect, styleLayerIdentifiers: ["buildings-3d"]).count
        var samples = labelSamples(mapView: mapView, layers: labelLayers)

        mapFullyRendered = false
        mapView.setCenter(CLLocationCoordinate2D(latitude: 20.8449, longitude: 106.6881), zoomLevel: 16.5, animated: false)
        await waitForMapRender(deadline: deadline)
        let haiPhongRendered = mapFullyRendered && mapError == nil
        let haiPhongBuildings = mapView.visibleFeatures(in: rect, styleLayerIdentifiers: ["buildings-3d"]).count
        samples.append(contentsOf: labelSamples(mapView: mapView, layers: labelLayers))

        let result = MapProbeResult(
            rendered: hanoiRendered && haiPhongRendered,
            hanoiBuildingCount: hanoiBuildings,
            haiPhongBuildingCount: haiPhongBuildings,
            labelSamples: Array(Set(samples)).prefix(30).map { String($0) },
            error: mapError
        )
        mapView.setCenter(oldCenter, zoomLevel: oldZoom, animated: false)
        mapView.direction = oldDirection
        setPitch(oldPitch)
        buildingLayer?.isVisible = oldBuildingVisibility ?? show3D
        followEnabled = oldFollow
        cachedMapProbe = result
        cachedMapProbeDate = Date()
        RotatingLog.shared.log("Map probe: rendered=\(result.rendered); Hanoi=\(hanoiBuildings); HaiPhong=\(haiPhongBuildings); labels=\(result.labelSamples.count); archive=\(archive.name)")
        return result
    }

    private func waitForMapRender(deadline: Date) async {
        await withCheckedContinuation { continuation in
            mapProbeContinuation = continuation
            let remaining = max(0.1, deadline.timeIntervalSinceNow)
            mapProbeTimeout = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
                guard !Task.isCancelled, let self, self.mapProbeContinuation != nil else { return }
                self.mapProbeContinuation = nil
                continuation.resume()
            }
        }
    }

    private func labelSamples(mapView: MLNMapView, layers: [String]) -> [String] {
        mapView.visibleFeatures(in: mapView.bounds, styleLayerIdentifiers: Set(layers)).compactMap { feature -> String? in
            let attributes: [String: Any] = feature.attributes
            for key in ["name", "name:vi", "name_vn"] {
                if let value = attributes[key] as? String, !value.isEmpty { return value }
            }
            return nil
        }
    }

    func startPerformanceProbe() {
        performanceProbePreviousFollow = followEnabled
        followEnabled = false
        autoFollowTask?.cancel()
        if let mapView {
            performanceCamera = (mapView.centerCoordinate, mapView.zoomLevel, mapView.direction, mapView.camera.pitch)
        }
        performanceMemoryBefore = AppFormatting.physicalFootprint()
        performanceProbeStart = Date()
        performanceProbeActive = true
        frameIntervals.removeAll()
        mapView?.setCenter(CLLocationCoordinate2D(latitude: 21.0285, longitude: 105.8542), zoomLevel: 16.5, animated: false)
    }

    private func updatePerformanceCamera(now: CFTimeInterval) {
        guard let mapView, let start = performanceProbeStart else { return }
        let elapsed = Date().timeIntervalSince(start)
        let angle = elapsed * 0.35
        mapView.setCenter(CLLocationCoordinate2D(latitude: 21.0285 + sin(angle) * 0.004, longitude: 105.8542 + cos(angle) * 0.005), zoomLevel: 16.5 + sin(angle * 0.7) * 0.25, animated: false)
        mapView.direction = (angle * 180 / Double.pi).truncatingRemainder(dividingBy: 360)
        setPitch(60)
        _ = now
    }

    private func finishPerformanceProbe() {
        performanceProbeActive = false
        let memoryAfter = AppFormatting.physicalFootprint()
        let intervals = frameIntervals.filter { $0 > 0 }
        frameIntervals.removeAll()
        let averageInterval = intervals.isEmpty ? 0 : intervals.reduce(0, +) / Double(intervals.count)
        let maximumInterval = intervals.max() ?? 0
        performanceSample = PerformanceSample(
            averageFPS: averageInterval > 0 ? 1 / averageInterval : 0,
            minimumFPS: maximumInterval > 0 ? 1 / maximumInterval : 0,
            memoryBefore: performanceMemoryBefore,
            memoryAfter: memoryAfter,
            seconds: 10
        )
        RotatingLog.shared.log("Performance probe finished: \(Int(performanceSample?.averageFPS ?? 0)) fps")
        followEnabled = performanceProbePreviousFollow
        if followEnabled {
            recenter(animated: false)
        } else if let mapView, let camera = performanceCamera {
            mapView.setCenter(camera.center, zoomLevel: camera.zoom, animated: false)
            mapView.direction = camera.direction
            setPitch(camera.pitch)
        }
        performanceCamera = nil
    }

    var simulationMetrics: (count: Int, maxStep: Double, courseChanged: Bool, cameraFollowRatio: Double, headingChange: Double) {
        let ratio = simulationCameraSamples > 0 ? Double(simulationCameraGoodSamples) / Double(simulationCameraSamples) : 0
        return (simulationFixCount, simulationMaxStepMeters, simulationCourseChanged, ratio, simulationHeadingChange)
    }

    private func angleDifference(_ a: Double, _ b: Double) -> Double {
        let delta = ((a - b + 540).truncatingRemainder(dividingBy: 360)) - 180
        return abs(delta)
    }

    private func haversine(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * Double.pi / 180
        let lat2 = b.latitude * Double.pi / 180
        let dLat = (b.latitude - a.latitude) * Double.pi / 180
        let dLon = (b.longitude - a.longitude) * Double.pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 6_371_000 * 2 * atan2(sqrt(h), sqrt(max(0, 1 - h)))
    }
}
