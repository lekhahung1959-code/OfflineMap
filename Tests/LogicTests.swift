import XCTest
@testable import OfflineMap

final class LogicTests: XCTestCase {
    func testInterpolationMidpoint() {
        let start = Date(timeIntervalSince1970: 100)
        var interpolator = GPSInterpolator()
        interpolator.push(GPSFix(latitude: 20, longitude: 105, accuracy: 5, speed: 0, course: 350, altitude: 0, timestamp: start), now: start)
        interpolator.push(GPSFix(latitude: 21, longitude: 106, accuracy: 5, speed: 10, course: 10, altitude: 4, timestamp: start.addingTimeInterval(1)), now: start.addingTimeInterval(1))
        let middle = interpolator.sample(now: start.addingTimeInterval(1.5))
        XCTAssertEqual(middle?.latitude ?? 0, 20.5, accuracy: 0.0001)
        XCTAssertEqual(middle?.longitude ?? 0, 105.5, accuracy: 0.0001)
        XCTAssertEqual(middle?.speed ?? 0, 5, accuracy: 0.0001)
        XCTAssertEqual(middle?.course ?? 0, 0, accuracy: 0.0001)
    }

    func testCameraPolicy() {
        XCTAssertEqual(CameraPolicy.zoom(speedMetersPerSecond: 0), 17.4, accuracy: 0.001)
        XCTAssertLessThan(CameraPolicy.zoom(speedMetersPerSecond: 20), 17.4)
        XCTAssertGreaterThanOrEqual(CameraPolicy.zoom(speedMetersPerSecond: 100), 15.8)
        XCTAssertFalse(CameraPolicy.shouldRotate(speedMetersPerSecond: 0.5, course: 90))
        XCTAssertTrue(CameraPolicy.shouldRotate(speedMetersPerSecond: 2, course: 90))
    }

    func testAngleSmoothingWraps() {
        let smoothed = CameraPolicy.smoothAngle(from: 350, to: 10, factor: 0.5)
        XCTAssertEqual(smoothed, 0, accuracy: 0.001)
    }

    func testCoordinatePrivacyRounding() {
        XCTAssertEqual(AppFormatting.coordinate(21.0285, exact: false), "21.03")
        XCTAssertEqual(AppFormatting.coordinate(21.0285, exact: true), "21.028500")
    }

    func testVietnameseDiacritics() {
        XCTAssertTrue(AppFormatting.hasVietnameseDiacritics("Nguyễn Trãi"))
        XCTAssertTrue(AppFormatting.hasVietnameseDiacritics("Đường Láng"))
        XCTAssertTrue(AppFormatting.hasVietnameseDiacritics("Phố Huế"))
        XCTAssertFalse(AppFormatting.hasVietnameseDiacritics("Ha Noi"))
    }

    func testVietnamGeometry() throws {
        let geometry = try VietnamGeometry(bundle: .main)
        XCTAssertTrue(geometry.contains(latitude: 21.0285, longitude: 105.8542))
        XCTAssertTrue(geometry.contains(latitude: 20.8449, longitude: 106.6881))
        XCTAssertFalse(geometry.contains(latitude: 17.9667, longitude: 102.6167))
    }

    func testStylesAreOfflineAndHave3DAndMask() throws {
        for theme in MapTheme.allCases {
            let snapshot = try StyleLoader.snapshot(theme: theme)
            XCTAssertTrue(snapshot.externalURLs.isEmpty)
            XCTAssertTrue(snapshot.has3D)
            XCTAssertTrue(snapshot.hasMask)
            XCTAssertTrue(snapshot.layerSourceIDs.isSubset(of: snapshot.sourceIDs))
            XCTAssertTrue(snapshot.layerSourceLayers.contains("buildings"))
            XCTAssertTrue(snapshot.layerSourceLayers.contains("roads"))
        }
    }

    func testBundledRuntimeStyleUsesPMTilesFileURL() throws {
        let archiveURL = try XCTUnwrap(FileLocator.bundledArchiveURL, FileLocator.bundledArchiveDiagnostics)
        let runtimeURL = try StyleLoader.styleURL(theme: .light, archiveURL: archiveURL)
        let data = try Data(contentsOf: runtimeURL)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = object?["sources"] as? [String: Any]
        let protomaps = sources?["protomaps"] as? [String: Any]
        XCTAssertEqual(protomaps?["url"] as? String, "pmtiles://\(archiveURL.absoluteString)")
        XCTAssertTrue(archiveURL.absoluteString.hasPrefix("file:///"))
    }

    func testRuntimeStyleURLsUseLocalFiles() throws {
        let archiveURL = FileManager.default.temporaryDirectory.appendingPathComponent("vietnam.pmtiles")
        for theme in MapTheme.allCases {
            let runtimeURL = try StyleLoader.styleURL(theme: theme, archiveURL: archiveURL)
            let data = try Data(contentsOf: runtimeURL)
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let glyphs = object?["glyphs"] as? String
            let sprite = object?["sprite"] as? String
            let sources = object?["sources"] as? [String: Any]
            let protomaps = sources?["protomaps"] as? [String: Any]
            let tileURL = protomaps?["url"] as? String

            XCTAssertTrue(glyphs?.hasPrefix("file://") == true)
            XCTAssertTrue(sprite?.hasPrefix("file://") == true)
            XCTAssertFalse(glyphs?.contains("file://file://") == true)
            XCTAssertFalse(sprite?.contains("file://file://") == true)
            XCTAssertEqual(tileURL, "pmtiles://\(archiveURL.absoluteString)")
            XCTAssertFalse(glyphs?.contains("{{") == true)
            XCTAssertFalse(sprite?.contains("{{") == true)
            XCTAssertFalse(tileURL?.contains("{{") == true)
        }
    }
}
