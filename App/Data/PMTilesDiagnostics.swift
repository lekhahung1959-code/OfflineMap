import Foundation
import zlib

struct PMTilesDirectoryEntry {
    var tileID: UInt64
    var offset: UInt64
    var length: UInt64
    var runLength: UInt64
}

enum PMTilesCodec {
    static func decompress(_ data: Data, compression: UInt8) throws -> Data {
        switch compression {
        case 1:
            return data
        case 2:
            return try gunzip(data)
        default:
            throw PMTilesError.unsupportedCompression(compression)
        }
    }

    private static func gunzip(_ input: Data) throws -> Data {
        let source = [UInt8](input)
        guard !source.isEmpty else { throw PMTilesError.invalidDirectory }
        return try source.withUnsafeBufferPointer { sourceBuffer in
            var stream = z_stream()
            let status = inflateInit2_(&stream, 16 + MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
            guard status == Z_OK else { throw PMTilesError.invalidDirectory }
            defer { inflateEnd(&stream) }

            stream.next_in = UnsafeMutablePointer(mutating: sourceBuffer.baseAddress!)
            stream.avail_in = uInt(sourceBuffer.count)
            var output = Data()
            let bufferSize = 65_536
            while true {
                var buffer = [UInt8](repeating: 0, count: bufferSize)
                let result: Int32 = buffer.withUnsafeMutableBytes { raw in
                    stream.next_out = raw.baseAddress?.assumingMemoryBound(to: Bytef.self)
                    stream.avail_out = uInt(bufferSize)
                    return inflate(&stream, Z_NO_FLUSH)
                }
                guard result >= Z_OK else { throw PMTilesError.invalidDirectory }
                let before = output.count
                output.append(contentsOf: buffer.prefix(Int(stream.total_out) - before))
                if result == Z_STREAM_END { return output }
                if result == Z_OK, stream.avail_in == 0, output.count == before {
                    throw PMTilesError.invalidDirectory
                }
                if output.count > 128 * 1024 * 1024 { throw PMTilesError.invalidDirectory }
            }
        }
    }
}

struct PMTilesSampleTile {
    var tile: Data
    var compressedBytes: Int
    var layerNames: Set<String>
}

final class PMTilesDiagnostics {
    let fileURL: URL
    let header: PMTilesHeader
    private let handle: FileHandle

    init(fileURL: URL) throws {
        self.fileURL = fileURL
        self.header = try PMTilesHeaderParser.parse(fileURL: fileURL)
        self.handle = try FileHandle(forReadingFrom: fileURL)
    }

    deinit { try? handle.close() }

    func metadata() throws -> [String: Any] {
        guard header.metadataLength > 0 else { return [:] }
        guard header.metadataLength <= UInt64(Int.max) else { throw PMTilesError.invalidDirectory }
        try handle.seek(toFileOffset: header.metadataOffset)
        guard let data = try handle.read(upToCount: Int(header.metadataLength)) else { return [:] }
        let decoded = try PMTilesCodec.decompress(data, compression: header.internalCompression)
        guard let object = try JSONSerialization.jsonObject(with: decoded) as? [String: Any] else { return [:] }
        return object
    }

    func vectorLayers() throws -> Set<String> {
        let value = try metadata()["vector_layers"]
        if let dictionary = value as? [String: Any] { return Set(dictionary.keys) }
        if let layers = value as? [[String: Any]] {
            return Set(layers.compactMap { $0["id"] as? String })
        }
        return []
    }

    func readSample(z: Int, x: Int, y: Int) throws -> PMTilesSampleTile {
        guard z >= 0, x >= 0, y >= 0 else { throw PMTilesError.invalidTile }
        let effectiveZ = min(z, Int(header.maxZoom))
        let shift = z - effectiveZ
        guard shift < 63 else { throw PMTilesError.invalidTile }
        let effectiveX = x >> shift
        let effectiveY = y >> shift
        let tilesPerSide = 1 << effectiveZ
        guard effectiveX < tilesPerSide, effectiveY < tilesPerSide else { throw PMTilesError.invalidTile }
        let tileID = PMTilesDiagnostics.hilbertTileID(z: effectiveZ, x: effectiveX, y: effectiveY)
        let root = try readDirectory(offset: header.rootDirectoryOffset, length: header.rootDirectoryLength)
        guard let entry = try findEntry(tileID: tileID, in: root, depth: 0) else {
            throw PMTilesError.tileNotFound(z: z, x: x, y: y)
        }
        let (absolute, offsetOverflow) = header.tileDataOffset.addingReportingOverflow(entry.offset)
        let (expectedEnd, lengthOverflow) = absolute.addingReportingOverflow(entry.length)
        guard !offsetOverflow, !lengthOverflow, expectedEnd <= header.fileSize else {
            throw PMTilesError.truncated(expected: expectedEnd, actual: header.fileSize)
        }
        guard entry.length <= UInt64(Int.max) else { throw PMTilesError.invalidTile }
        try handle.seek(toFileOffset: absolute)
        guard let compressed = try handle.read(upToCount: Int(entry.length)) else { throw PMTilesError.tileNotFound(z: z, x: x, y: y) }
        let tile = try PMTilesCodec.decompress(compressed, compression: header.tileCompression)
        guard !tile.isEmpty else { throw PMTilesError.invalidTile }
        let layers = Self.parseMVTLayerNames(tile)
        return PMTilesSampleTile(tile: tile, compressedBytes: compressed.count, layerNames: layers)
    }

    private func findEntry(tileID: UInt64, in directory: [PMTilesDirectoryEntry], depth: Int) throws -> PMTilesDirectoryEntry? {
        guard depth < 4 else { throw PMTilesError.invalidDirectory }
        guard let index = directory.lastIndex(where: { $0.tileID <= tileID }) else { return nil }
        let entry = directory[index]
        if entry.runLength > 0 {
            let (end, overflow) = entry.tileID.addingReportingOverflow(entry.runLength)
            return !overflow && tileID < end ? entry : nil
        }
        let (leafOffset, offsetOverflow) = header.leafDirectoriesOffset.addingReportingOverflow(entry.offset)
        guard !offsetOverflow else { throw PMTilesError.invalidDirectory }
        let leaf = try readDirectory(offset: leafOffset, length: entry.length)
        return try findEntry(tileID: tileID, in: leaf, depth: depth + 1)
    }

    private func readDirectory(offset: UInt64, length: UInt64) throws -> [PMTilesDirectoryEntry] {
        let (end, overflow) = offset.addingReportingOverflow(length)
        guard length > 0, length < 64 * 1024 * 1024, !overflow, end <= header.fileSize else {
            throw PMTilesError.invalidDirectory
        }
        try handle.seek(toFileOffset: offset)
        guard let compressed = try handle.read(upToCount: Int(length)) else { throw PMTilesError.invalidDirectory }
        let data = try PMTilesCodec.decompress(compressed, compression: header.internalCompression)
        var reader = VarintReader(data)
        let count = try reader.readVarint()
        guard count > 0, count < 5_000_000 else { throw PMTilesError.invalidDirectory }
        var ids: [UInt64] = []
        ids.reserveCapacity(Int(count))
        var previousID: UInt64 = 0
        for _ in 0..<Int(count) {
            let (nextID, overflow) = previousID.addingReportingOverflow(try reader.readVarint())
            guard !overflow else { throw PMTilesError.invalidDirectory }
            previousID = nextID
            ids.append(previousID)
        }
        var runs: [UInt64] = []
        runs.reserveCapacity(Int(count))
        for _ in 0..<Int(count) { runs.append(try reader.readVarint()) }
        var lengths: [UInt64] = []
        lengths.reserveCapacity(Int(count))
        for _ in 0..<Int(count) {
            let value = try reader.readVarint()
            guard value > 0 else { throw PMTilesError.invalidDirectory }
            lengths.append(value)
        }
        var offsets: [UInt64] = []
        offsets.reserveCapacity(Int(count))
        var previousOffset: UInt64 = 0
        var previousLength: UInt64 = 0
        for index in 0..<Int(count) {
            let encoded = try reader.readVarint()
            if encoded == 0 {
                let (nextOffset, overflow) = previousOffset.addingReportingOverflow(previousLength)
                guard !overflow else { throw PMTilesError.invalidDirectory }
                offsets.append(nextOffset)
            } else {
                offsets.append(encoded - 1)
            }
            previousOffset = offsets[index]
            previousLength = lengths[index]
        }
        var entries: [PMTilesDirectoryEntry] = []
        entries.reserveCapacity(ids.count)
        for index in 0..<ids.count {
            entries.append(PMTilesDirectoryEntry(tileID: ids[index], offset: offsets[index], length: lengths[index], runLength: runs[index]))
        }
        return entries
    }

    static func tileXY(latitude: Double, longitude: Double, z: Int) -> (x: Int, y: Int) {
        let n = pow(2.0, Double(z))
        let lat = max(-85.05112878, min(85.05112878, latitude))
        let lon = max(-180.0, min(180.0, longitude))
        let x = Int((lon + 180.0) / 360.0 * n)
        let latRad = lat * Double.pi / 180.0
        let y = Int((1.0 - asinh(tan(latRad)) / Double.pi) / 2.0 * n)
        return (max(0, min(Int(n) - 1, x)), max(0, min(Int(n) - 1, y)))
    }

    static func hilbertTileID(z: Int, x: Int, y: Int) -> UInt64 {
        var x = x
        var y = y
        var d: UInt64 = 0
        let n = 1 << max(0, z)
        var s = n / 2
        while s > 0 {
            let rx = (x & s) > 0 ? 1 : 0
            let ry = (y & s) > 0 ? 1 : 0
            d += UInt64(s * s * ((3 * rx) ^ ry))
            rotate(n: s, x: &x, y: &y, rx: rx, ry: ry)
            s /= 2
        }
        // TileIDs are cumulative across zoom levels: z0 has 1 tile, z1 has 4, etc.
        var zoomOffset: UInt64 = 0
        var tilesAtLevel: UInt64 = 1
        for _ in 0..<max(0, z) {
            zoomOffset += tilesAtLevel
            tilesAtLevel *= 4
        }
        return d + zoomOffset
    }

    private static func rotate(n: Int, x: inout Int, y: inout Int, rx: Int, ry: Int) {
        if ry == 0 {
            if rx == 1 {
                x = n - 1 - x
                y = n - 1 - y
            }
            swap(&x, &y)
        }
    }

    static func parseMVTLayerNames(_ data: Data) -> Set<String> {
        var names: Set<String> = []
        var tileReader = ProtobufReader(data)
        do {
            while let field = try tileReader.nextField() {
                if field.number == 3, field.wireType == 2,
                   let layerData = try tileReader.readLengthDelimited() {
                    var layerReader = ProtobufReader(layerData)
                    while let layerField = try layerReader.nextField() {
                        if layerField.number == 1, layerField.wireType == 2,
                           let nameData = try layerReader.readLengthDelimited(),
                           let name = String(data: nameData, encoding: .utf8) {
                            names.insert(name)
                        } else {
                            try layerReader.skip(wireType: layerField.wireType)
                        }
                    }
                } else {
                    try tileReader.skip(wireType: field.wireType)
                }
            }
        } catch {
            return names
        }
        return names
    }
}

private struct VarintReader {
    let data: Data
    var index = 0

    init(_ data: Data) { self.data = data }

    mutating func readVarint() throws -> UInt64 {
        var value: UInt64 = 0
        var shift = 0
        while shift < 70 {
            guard index < data.count else { throw PMTilesError.invalidDirectory }
            let byte = data[index]
            index += 1
            value |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return value }
            shift += 7
        }
        throw PMTilesError.invalidDirectory
    }
}

private struct ProtobufField {
    let number: Int
    let wireType: Int
}

private struct ProtobufReader {
    let data: Data
    var index = 0

    init(_ data: Data) { self.data = data }

    mutating func nextField() throws -> ProtobufField? {
        guard index < data.count else { return nil }
        let key = try readVarint()
        return ProtobufField(number: Int(key >> 3), wireType: Int(key & 7))
    }

    mutating func readLengthDelimited() throws -> Data? {
        guard index < data.count else { return nil }
        let rawLength = try readVarint()
        guard rawLength <= UInt64(Int.max) else { throw PMTilesError.invalidTile }
        let length = Int(rawLength)
        guard length <= data.count - index else { throw PMTilesError.invalidTile }
        let result = data.subdata(in: index..<(index + length))
        index += length
        return result
    }

    mutating func readVarint() throws -> UInt64 {
        var value: UInt64 = 0
        var shift = 0
        while shift < 70 {
            guard index < data.count else { throw PMTilesError.invalidTile }
            let byte = data[index]
            index += 1
            value |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return value }
            shift += 7
        }
        throw PMTilesError.invalidTile
    }

    mutating func skip(wireType: Int) throws {
        switch wireType {
        case 0: _ = try readVarint()
        case 1: index += 8
        case 2:
            guard index < data.count else { throw PMTilesError.invalidTile }
            let rawLength = try readVarint()
            guard rawLength <= UInt64(Int.max) else { throw PMTilesError.invalidTile }
            let length = Int(rawLength)
            guard length <= data.count - index else { throw PMTilesError.invalidTile }
            index += length
        case 5: index += 4
        default: throw PMTilesError.invalidTile
        }
        guard index <= data.count else { throw PMTilesError.invalidTile }
    }
}
