import Foundation

struct PMTilesHeader: Equatable {
    var rootDirectoryOffset: UInt64
    var rootDirectoryLength: UInt64
    var metadataOffset: UInt64
    var metadataLength: UInt64
    var leafDirectoriesOffset: UInt64
    var leafDirectoriesLength: UInt64
    var tileDataOffset: UInt64
    var tileDataLength: UInt64
    var addressedTilesCount: UInt64
    var tileEntriesCount: UInt64
    var tileContentsCount: UInt64
    var clustered: Bool
    var internalCompression: UInt8
    var tileCompression: UInt8
    var tileType: UInt8
    var minZoom: UInt8
    var maxZoom: UInt8
    var minLongitude: Double
    var minLatitude: Double
    var maxLongitude: Double
    var maxLatitude: Double
    var centerZoom: UInt8
    var centerLongitude: Double
    var centerLatitude: Double
    var fileSize: UInt64

    var boundsDescription: String {
        String(format: "%.4f, %.4f → %.4f, %.4f", minLongitude, minLatitude, maxLongitude, maxLatitude)
    }
}

enum PMTilesError: LocalizedError {
    case tooShort
    case badMagic
    case unsupportedVersion(UInt8)
    case invalidOffset(String)
    case truncated(expected: UInt64, actual: UInt64)
    case invalidDirectory
    case unsupportedCompression(UInt8)
    case tileNotFound(z: Int, x: Int, y: Int)
    case invalidTile

    var errorDescription: String? {
        switch self {
        case .tooShort:
            return "File nhỏ hơn header PMTiles 127 byte."
        case .badMagic:
            return "Không phải file PMTiles: thiếu chữ ký 'PMTiles'."
        case .unsupportedVersion(let version):
            return "PMTiles phiên bản \(version) không được hỗ trợ; ứng dụng cần phiên bản 3."
        case .invalidOffset(let field):
            return "Offset \(field) nằm ngoài file."
        case .truncated(let expected, let actual):
            return "File bị cụt: header cần \(expected) byte nhưng file có \(actual) byte."
        case .invalidDirectory:
            return "Thư mục tile PMTiles bị hỏng."
        case .unsupportedCompression(let value):
            return "Kiểu nén PMTiles \(value) chưa được hỗ trợ."
        case .tileNotFound(let z, let x, let y):
            return "Không tìm thấy tile \(z)/\(x)/\(y)."
        case .invalidTile:
            return "Tile rỗng hoặc không phải vector tile hợp lệ."
        }
    }
}

enum PMTilesHeaderParser {
    static func parse(fileURL: URL) throws -> PMTilesHeader {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        let end = try handle.seekToEnd()
        guard end >= 127 else { throw PMTilesError.tooShort }
        try handle.seek(toFileOffset: 0)
        guard let data = try handle.read(upToCount: 127), data.count == 127 else {
            throw PMTilesError.tooShort
        }
        guard data.prefix(7) == Data("PMTiles".utf8) else { throw PMTilesError.badMagic }
        let version = data[7]
        guard version == 3 else { throw PMTilesError.unsupportedVersion(version) }

        func u64(_ offset: Int) -> UInt64 {
            var value: UInt64 = 0
            for i in 0..<8 { value |= UInt64(data[offset + i]) << (8 * i) }
            return value
        }
        func i32(_ offset: Int) -> Int32 {
            var value: UInt32 = 0
            for i in 0..<4 { value |= UInt32(data[offset + i]) << (8 * i) }
            return Int32(bitPattern: value)
        }
        let header = PMTilesHeader(
            rootDirectoryOffset: u64(8),
            rootDirectoryLength: u64(16),
            metadataOffset: u64(24),
            metadataLength: u64(32),
            leafDirectoriesOffset: u64(40),
            leafDirectoriesLength: u64(48),
            tileDataOffset: u64(56),
            tileDataLength: u64(64),
            addressedTilesCount: u64(72),
            tileEntriesCount: u64(80),
            tileContentsCount: u64(88),
            clustered: data[96] != 0,
            internalCompression: data[97],
            tileCompression: data[98],
            tileType: data[99],
            minZoom: data[100],
            maxZoom: data[101],
            minLongitude: Double(i32(102)) / 10_000_000,
            minLatitude: Double(i32(106)) / 10_000_000,
            maxLongitude: Double(i32(110)) / 10_000_000,
            maxLatitude: Double(i32(114)) / 10_000_000,
            centerZoom: data[118],
            centerLongitude: Double(i32(119)) / 10_000_000,
            centerLatitude: Double(i32(123)) / 10_000_000,
            fileSize: end
        )
        try header.validate()
        return header
    }
}

private extension PMTilesHeader {
    func validate() throws {
        func checkedEnd(_ offset: UInt64, _ length: UInt64, _ field: String) throws -> UInt64 {
            let (end, overflow) = offset.addingReportingOverflow(length)
            guard !overflow, end <= fileSize else { throw PMTilesError.invalidOffset(field) }
            return end
        }

        guard rootDirectoryOffset >= 127 else { throw PMTilesError.invalidOffset("root directory") }
        let rootEnd = try checkedEnd(rootDirectoryOffset, rootDirectoryLength, "root directory")
        guard rootEnd <= 16_384 else {
            throw PMTilesError.invalidOffset("root directory must fit in first 16 KiB")
        }
        _ = try checkedEnd(metadataOffset, metadataLength, "metadata")
        _ = try checkedEnd(leafDirectoriesOffset, leafDirectoriesLength, "leaf directories")
        let (expectedEnd, overflow) = tileDataOffset.addingReportingOverflow(tileDataLength)
        guard !overflow else { throw PMTilesError.invalidOffset("tile data") }
        guard expectedEnd <= fileSize else {
            throw PMTilesError.truncated(expected: expectedEnd, actual: fileSize)
        }
        guard minZoom <= maxZoom, maxZoom <= 30 else { throw PMTilesError.invalidOffset("zoom range") }
        guard internalCompression == 1 || internalCompression == 2 else {
            throw PMTilesError.unsupportedCompression(internalCompression)
        }
        guard tileCompression == 1 || tileCompression == 2 else {
            throw PMTilesError.unsupportedCompression(tileCompression)
        }
        guard tileType == 1 || tileType == 6 else { throw PMTilesError.invalidOffset("tile type is not MVT") }
        guard (-180...180).contains(minLongitude), (-180...180).contains(maxLongitude),
              (-90...90).contains(minLatitude), (-90...90).contains(maxLatitude),
              minLongitude <= maxLongitude, minLatitude <= maxLatitude else {
            throw PMTilesError.invalidOffset("bounds")
        }
    }
}

