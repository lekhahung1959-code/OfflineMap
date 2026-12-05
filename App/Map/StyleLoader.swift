import Foundation

enum MapTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    var id: String { rawValue }
    var title: String { self == .light ? NSLocalizedString("theme.light", comment: "") : NSLocalizedString("theme.dark", comment: "") }
}

struct StyleSnapshot {
    var sourceIDs: Set<String>
    var layerIDs: Set<String>
    var layerSourceIDs: Set<String>
    var layerSourceLayers: Set<String>
    var externalURLs: [String]
    var has3D: Bool
    var hasMask: Bool
    var glyphs: String?
    var sprite: String?
}

enum StyleLoader {
    static let placeholderJSON = #"""
    {"version":8,"name":"Bản Đồ Offline – chờ dữ liệu","sources":{},"layers":[{"id":"background","type":"background","paint":{"background-color":"#eef2f5"}}]}
    """#

    static func placeholderURL(bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "placeholder", withExtension: "json", subdirectory: "styles")
    }

    static func styleURL(theme: MapTheme, archiveURL: URL, bundle: Bundle = .main) throws -> URL {
        guard let sourceURL = bundle.url(forResource: "style-\(theme.rawValue)", withExtension: "json", subdirectory: "styles") else {
            throw NSError(domain: "StyleLoader", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy style \(theme.rawValue)."])
        }
        var text = try String(contentsOf: sourceURL, encoding: .utf8)
        let bundleURL = bundle.resourceURL ?? bundle.bundleURL
        text = text.replacingOccurrences(of: "{{BUNDLE}}", with: bundleURL.absoluteString)
        text = text.replacingOccurrences(of: "{{MAP_FILE}}", with: archiveURL.absoluteString)
        _ = try JSONSerialization.jsonObject(with: Data(text.utf8))
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Styles", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var archiveHash: UInt64 = 14_695_981_039_346_656_037
        for byte in archiveURL.absoluteString.utf8 {
            archiveHash ^= UInt64(byte)
            archiveHash = archiveHash &* 1_099_511_628_211
        }
        let destination = directory.appendingPathComponent("style-\(theme.rawValue)-\(String(archiveHash, radix: 16)).json")
        try text.write(to: destination, atomically: true, encoding: .utf8)
        return destination
    }

    static func snapshot(theme: MapTheme, archiveURL: URL? = nil, bundle: Bundle = .main) throws -> StyleSnapshot {
        guard let url = bundle.url(forResource: "style-\(theme.rawValue)", withExtension: "json", subdirectory: "styles") else {
            throw NSError(domain: "StyleLoader", code: 2, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy style \(theme.rawValue)."])
        }
        let data = try Data(contentsOf: url)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "StyleLoader", code: 3, userInfo: [NSLocalizedDescriptionKey: "Style JSON không hợp lệ."])
        }
        let sources = object["sources"] as? [String: Any] ?? [:]
        let layers = object["layers"] as? [[String: Any]] ?? []
        var external: [String] = []
        collectExternalURLs(object, path: "$", into: &external)
        let layerSourceIDs = Set(layers.compactMap { $0["source"] as? String })
        let layerSourceLayers = Set(layers.compactMap { layer -> String? in
            guard layer["source"] as? String == "protomaps" else { return nil }
            return layer["source-layer"] as? String
        })
        return StyleSnapshot(
            sourceIDs: Set(sources.keys),
            layerIDs: Set(layers.compactMap { $0["id"] as? String }),
            layerSourceIDs: layerSourceIDs,
            layerSourceLayers: layerSourceLayers,
            externalURLs: external,
            has3D: layers.contains { $0["id"] as? String == "buildings-3d" && $0["type"] as? String == "fill-extrusion" },
            hasMask: layers.contains { $0["id"] as? String == "outside-vietnam-mask" },
            glyphs: object["glyphs"] as? String,
            sprite: object["sprite"] as? String
        )
    }

    private static func collectExternalURLs(_ value: Any, path: String, into output: inout [String]) {
        if let string = value as? String {
            let lower = string.lowercased()
            if lower.contains("http://") || lower.contains("https://") {
                let host = URL(string: string)?.host?.lowercased()
                let local = host == "127.0.0.1" || host == "localhost"
                if !local { output.append("\(path)=\(string)") }
            }
        } else if let array = value as? [Any] {
            for (index, item) in array.enumerated() { collectExternalURLs(item, path: "\(path)[\(index)]", into: &output) }
        } else if let dictionary = value as? [String: Any] {
            for (key, item) in dictionary { collectExternalURLs(item, path: "\(path).\(key)", into: &output) }
        }
    }
}
