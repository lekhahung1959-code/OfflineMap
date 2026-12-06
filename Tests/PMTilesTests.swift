import XCTest
@testable import OfflineMap

final class PMTilesTests: XCTestCase {
    func testBundledVietnamArchiveIsPresent() throws {
        let url = try bundledURL()
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        XCTAssertEqual(values.fileSize, 503_793_055)
        let header = try PMTilesHeaderParser.parse(fileURL: url)
        XCTAssertEqual(header.minZoom, 0)
        XCTAssertEqual(header.maxZoom, 15)
    }

    func testBundledArchiveIsSelectedFirst() throws {
        let bundled = try bundledURL()
        let preferred = try XCTUnwrap(FileLocator.preferredArchive())
        XCTAssertEqual(preferred.url, bundled)
        XCTAssertTrue(preferred.isValid)
    }

    func testHilbertTileIDsMatchSpecExamples() {
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 0, x: 0, y: 0), 0)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 1, x: 0, y: 0), 1)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 1, x: 0, y: 1), 2)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 1, x: 1, y: 1), 3)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 1, x: 1, y: 0), 4)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 2, x: 0, y: 0), 5)
        XCTAssertEqual(PMTilesDiagnostics.hilbertTileID(z: 12, x: 3423, y: 1763), 19_078_479)
    }

    func testTileXY() {
        let hanoi = PMTilesDiagnostics.tileXY(latitude: 21.0285, longitude: 105.8542, z: 10)
        XCTAssertEqual(hanoi.x, 813)
        XCTAssertEqual(hanoi.y, 450)
    }

    func testHeaderParserAcceptsMinimalValidHeader() throws {
        let url = try makeHeaderFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let header = try PMTilesHeaderParser.parse(fileURL: url)
        XCTAssertEqual(header.minZoom, 0)
        XCTAssertEqual(header.maxZoom, 0)
        XCTAssertEqual(header.tileType, 1)
        XCTAssertEqual(header.fileSize, 127)
    }

    func testHeaderCenterPositionUses32BitCoordinates() throws {
        let url = try makeHeaderFile(centerLongitude: 1_057_861_815, centerLatitude: 159_642_335)
        defer { try? FileManager.default.removeItem(at: url) }
        let header = try PMTilesHeaderParser.parse(fileURL: url)
        XCTAssertEqual(header.centerLongitude, 105.7861815, accuracy: 0.0000001)
        XCTAssertEqual(header.centerLatitude, 15.9642335, accuracy: 0.0000001)
    }

    func testHeaderParserRejectsBadMagic() throws {
        let url = try makeHeaderFile(magic: "NOTPMT!")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try PMTilesHeaderParser.parse(fileURL: url))
    }

    func testHeaderParserRejectsWrongVersion() throws {
        let url = try makeHeaderFile(version: 2)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try PMTilesHeaderParser.parse(fileURL: url))
    }

    func testMVTLayerNameParser() {
        var layer = Data([0x0A, 0x05])
        layer.append(Data("roads".utf8))
        var tile = Data([0x1A, UInt8(layer.count)])
        tile.append(layer)
        XCTAssertEqual(PMTilesDiagnostics.parseMVTLayerNames(tile), ["roads"])
    }

    private func bundledURL() throws -> URL {
        try XCTUnwrap(FileLocator.bundledArchiveURL, FileLocator.bundledArchiveDiagnostics)
    }

    private func makeHeaderFile(magic: String = "PMTiles", version: UInt8 = 3, centerLongitude: Int32 = 0, centerLatitude: Int32 = 0) throws -> URL {
        var data = Data(magic.utf8)
        if data.count != 7 { data = Data("PMTiles".utf8) }
        data.append(version)
        func appendU64(_ value: UInt64) {
            for i in 0..<8 { data.append(UInt8((value >> (8 * i)) & 0xFF)) }
        }
        func appendI32(_ value: Int32) {
            let bits = UInt32(bitPattern: value)
            for i in 0..<4 { data.append(UInt8((bits >> (8 * i)) & 0xFF)) }
        }
        appendU64(127) // root directory offset
        appendU64(0)   // root directory length
        appendU64(0)   // metadata offset
        appendU64(0)   // metadata length
        appendU64(0)   // leaf directories offset
        appendU64(0)   // leaf directories length
        appendU64(127) // tile data offset
        appendU64(0)   // tile data length
        appendU64(0)   // addressed tiles
        appendU64(0)   // entries
        appendU64(0)   // contents
        data.append(contentsOf: [1, 1, 1, 1, 0, 0]) // clustered, compression, tile type, min/max zoom
        data.append(contentsOf: [UInt8](repeating: 0, count: 16)) // bounds
        data.append(0) // center zoom
        appendI32(centerLongitude)
        appendI32(centerLatitude)
        XCTAssertEqual(data.count, 127)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pmtiles")
        try data.write(to: url)
        return url
    }
}
