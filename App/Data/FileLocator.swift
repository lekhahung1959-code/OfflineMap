import Foundation
import UniformTypeIdentifiers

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
    static let bookmarkKey = "selected-map-bookmark"

    static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func scanDocuments() -> [MapArchive] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: documentsDirectory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var archives: [MapArchive] = []
        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "pmtiles" else { continue }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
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
            archives.append(MapArchive(
                url: url,
                name: url.lastPathComponent,
                size: size,
                modified: values?.contentModificationDate ?? Date.distantPast,
                header: parsedHeader,
                headerError: parseError
            ))
        }
        return archives.sorted { lhs, rhs in
            if lhs.isValid != rhs.isValid { return lhs.isValid }
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    static func preferredArchive() -> MapArchive? {
        scanDocuments().first
    }

    static func resolveBookmark() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        do {
            let url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            if stale { saveBookmark(url) }
            return url
        } catch {
            return nil
        }
    }

    static func saveBookmark(_ url: URL) {
        do {
            let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(data, forKey: bookmarkKey)
        } catch {
            // A normal Documents copy does not need a bookmark; the picker fallback may still work this session.
        }
    }
}

