import Foundation

struct MapArchive: Identifiable, Equatable {
    var id: URL { url }
    var url: URL
    var name: String
    var size: UInt64
    var modified: Date
    var header: PMTilesHeader?
    var headerError: String?

    var sizeDescription: String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: size), countStyle: .file)
    }

    var isValid: Bool { header != nil }
}

enum FileLocator {
    static let bundledArchiveName = "data-vietnam-z15.pmtiles"

    static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var bundledArchiveURL: URL? {
        let url = Bundle.main.bundleURL
            .appendingPathComponent("Map", isDirectory: true)
            .appendingPathComponent(bundledArchiveName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func scanArchives() -> [MapArchive] {
        let fm = FileManager.default
        var archives: [MapArchive] = []
        if let bundled = bundledArchiveURL {
            archives.append(makeArchive(from: bundled))
        }
        guard let enumerator = fm.enumerator(at: documentsDirectory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
            return sortArchives(archives)
        }
        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "pmtiles" else { continue }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            archives.append(makeArchive(from: url, resourceValues: values))
        }
        return sortArchives(archives)
    }

    private static func makeArchive(from url: URL, resourceValues: URLResourceValues? = nil) -> MapArchive {
        let values = resourceValues ?? (try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]))
        let size = UInt64(max(0, values?.fileSize ?? 0))
        let parsedHeader: PMTilesHeader?
        let parseError: String?
        do {
            parsedHeader = try PMTilesHeaderParser.parse(fileURL: url)
            parseError = nil
        } catch {
            parsedHeader = nil
            parseError = error.localizedDescription
        }
        return MapArchive(
            url: url,
            name: url.lastPathComponent,
            size: size,
            modified: values?.contentModificationDate ?? Date.distantPast,
            header: parsedHeader,
            headerError: parseError
        )
    }

    private static func sortArchives(_ archives: [MapArchive]) -> [MapArchive] {
        let bundled = bundledArchiveURL
        return archives.sorted { lhs, rhs in
            let lhsBundled = lhs.url == bundled
            let rhsBundled = rhs.url == bundled
            if lhsBundled != rhsBundled { return lhsBundled }
            if lhs.isValid != rhs.isValid { return lhs.isValid }
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    static func preferredArchive() -> MapArchive? {
        scanArchives().first
    }
}

