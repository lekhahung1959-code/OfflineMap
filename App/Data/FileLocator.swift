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
    private static let appBundleIdentifier = "com.namson.offlinemap"
    private static let bundledArchiveURLValue: URL? = resolveBundledArchiveURL()

    // Bundle(for:) must use a class compiled into the app target, not a test class.
    // This also works when Xcode's test runner makes Bundle.main point at XCTest.
    private final class AppBundleMarker {}

    static var bundledArchiveURL: URL? {
        bundledArchiveURLValue
    }

    static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var bundledArchiveDiagnostics: String {
        let bundles = candidateBundles.map {
            "bundle id=\($0.bundleIdentifier ?? "nil") path=\($0.bundleURL.path) resource=\($0.resourceURL?.path ?? "nil")"
        }
        let roots = candidateBundleRoots().map { "root=\($0.path) exists=\(FileManager.default.fileExists(atPath: $0.path))" }
        return (bundles + roots).joined(separator: "\n")
    }

    private static func resolveBundledArchiveURL() -> URL? {
        let fm = FileManager.default
        let bundles = candidateBundles

        // Prefer normal Bundle resource lookup. It respects localized and
        // processed resources when the archive is added as a file resource.
        for bundle in bundles {
            if let url = bundle.url(forResource: bundledArchiveName, withExtension: "pmtiles", subdirectory: "Map"),
               isReadableFile(url) {
                return url
            }
            if let url = bundle.url(forResource: bundledArchiveName, withExtension: "pmtiles"),
               isReadableFile(url) {
                return url
            }
        }

        // The map is a folder reference, so it is copied as OfflineMap.app/Map.
        // Check both bundleURL and resourceURL because test runners can expose
        // different roots for the same installed host application.
        for root in candidateBundleRoots() {
            let inMap = root
                .appendingPathComponent("Map", isDirectory: true)
                .appendingPathComponent(bundledArchiveName)
            let atRoot = root.appendingPathComponent(bundledArchiveName)
            if isReadableFile(inMap) { return inMap }
            if isReadableFile(atRoot) { return atRoot }
        }

        // Last resort for a changed test-host layout. Restrict the search to
        // bundle directories and do not descend into frameworks or packages.
        for root in candidateBundleRoots() where root.pathExtension.lowercased() == "app" || root.pathExtension.lowercased() == "xctest" {
            guard let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }
            for case let url as URL in enumerator {
                if url.lastPathComponent == bundledArchiveName && isReadableFile(url) {
                    return url
                }
            }
        }
        return nil
    }

    private static func isReadableFile(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && !isDirectory.boolValue
    }

    private static var candidateBundles: [Bundle] {
        var bundles: [Bundle] = [Bundle(for: AppBundleMarker.self)]
        if let app = Bundle(identifier: appBundleIdentifier) {
            bundles.append(app)
        }
        bundles.append(Bundle.main)
        bundles.append(contentsOf: Bundle.allBundles)

        var seen = Set<String>()
        return bundles.filter { bundle in
            seen.insert(bundle.bundleURL.standardizedFileURL.path).inserted
        }
    }

    private static func candidateBundleRoots() -> [URL] {
        var roots: [URL] = []
        for bundle in candidateBundles {
            roots.append(bundle.bundleURL)
            if let resourceURL = bundle.resourceURL {
                roots.append(resourceURL)
            }
        }

        // If Bundle.main is an .xctest bundle, the host .app is normally a
        // sibling in BUILT_PRODUCTS_DIR. Include that app without relying on
        // any particular DerivedData directory name.
        for bundle in candidateBundles where bundle.bundleURL.pathExtension.lowercased() == "xctest" {
            let parent = bundle.bundleURL.deletingLastPathComponent()
            roots.append(parent)
            if let children = try? FileManager.default.contentsOfDirectory(
                at: parent,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) {
                for child in children where child.pathExtension.lowercased() == "app" {
                    roots.append(child)
                }
            }

            var ancestor = bundle.bundleURL
            for _ in 0..<4 {
                ancestor = ancestor.deletingLastPathComponent()
                roots.append(ancestor)
                if ancestor.pathExtension.lowercased() == "app" { break }
            }
        }
        if let executableDirectory = Bundle.main.executableURL?.deletingLastPathComponent() {
            roots.append(executableDirectory)
        }

        var seen = Set<String>()
        return roots.filter { seen.insert($0.standardizedFileURL.path).inserted }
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
            let lhsBundled = lhs.url.standardizedFileURL == bundled?.standardizedFileURL
            let rhsBundled = rhs.url.standardizedFileURL == bundled?.standardizedFileURL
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
