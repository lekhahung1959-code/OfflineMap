import Foundation

struct ArchivePresenceCheck: SelfTestCheck {
    let id = "data.presence"
    let title = "Bản đồ Việt Nam tích hợp"
    let group = SelfTestGroup.data
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        context.model.refreshArchives()
        guard let archive = context.model.selectedArchive, archive.isValid else {
            let detail = context.model.selectedArchive?.headerError ?? "Không thấy data-vietnam-z15.pmtiles trong app bundle."
            return result(status: .fail, message: detail, fixHint: "Cài lại OfflineMap.ipa bản all-in-one mới nhất rồi chạy lại; không cần chép file bản đồ.")
        }
        let names = context.model.archives.map(\.name).joined(separator: ", ")
        return result(status: .pass, message: "Đã chọn \(archive.name), \(archive.sizeDescription).", metrics: ["Các file tìm thấy": names])
    }
}

struct HeaderIntegrityCheck: SelfTestCheck {
    let id = "data.header"
    let title = "Header PMTiles & độ toàn vẹn"
    let group = SelfTestGroup.data
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard let archive = context.model.selectedArchive else {
            return result(status: .fail, message: "Chưa có bản đồ tích hợp để đọc.", fixHint: "Cài lại OfflineMap.ipa bản all-in-one mới nhất.")
        }
        do {
            let header = try PMTilesHeaderParser.parse(fileURL: archive.url)
            var metrics = [
                "Kích thước": AppFormatting.bytes(header.fileSize),
                "Bounds": header.boundsDescription,
                "Tile entries": String(header.tileEntriesCount),
                "Tile contents": String(header.tileContentsCount),
                "Nén tile": header.tileCompression == 2 ? "gzip" : "\(header.tileCompression)",
            ]
            if let diagnostics = try? PMTilesDiagnostics(fileURL: archive.url),
               let metadata = try? diagnostics.metadata() {
                if let date = metadata["planetiler:osm:osmosisreplicationtime"] as? String { metrics["Ngày dữ liệu OSM"] = date }
                if let name = metadata["name"] as? String { metrics["Tên bộ dữ liệu"] = name }
            }
            return result(
                status: .pass,
                message: "PMTiles v3 hợp lệ; zoom \(header.minZoom)–\(header.maxZoom); \(header.tileEntriesCount) tile.",
                metrics: metrics
            )
        } catch {
            return result(status: .fail, message: error.localizedDescription, fixHint: "Bản đồ tích hợp bị hỏng. Hãy tải/cài lại OfflineMap.ipa và gửi báo cáo này.")
        }
    }
}

struct SampleTilesCheck: SelfTestCheck {
    let id = "data.sample_tiles"
    let title = "Đọc tile Hà Nội & Hải Phòng"
    let group = SelfTestGroup.data
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard let archive = context.model.selectedArchive else {
            return result(status: .fail, message: "Chưa có bản đồ tích hợp.", fixHint: "Cài lại OfflineMap.ipa bản all-in-one mới nhất.")
        }
        do {
            let reader = try PMTilesDiagnostics(fileURL: archive.url)
            var layers: Set<String> = []
            var totalBytes = 0
            var count = 0
            let points = [(lat: 21.0285, lon: 105.8542), (lat: 20.8449, lon: 106.6881)]
            for point in points {
                for zoom in [10, 14, min(15, Int(reader.header.maxZoom))] {
                    let xy = PMTilesDiagnostics.tileXY(latitude: point.lat, longitude: point.lon, z: zoom)
                    let sample = try reader.readSample(z: zoom, x: xy.x, y: xy.y)
                    layers.formUnion(sample.layerNames)
                    totalBytes += sample.tile.count
                    count += 1
                }
            }
            let required: Set<String> = ["buildings", "roads", "water", "places", "landuse", "boundaries"]
            let missing = required.subtracting(layers).sorted()
            let status: SelfTestStatus = missing.isEmpty ? .pass : .fail
            return result(
                status: status,
                message: missing.isEmpty ? "Đọc \(count) tile mẫu, giải nén OK; có đủ layer chính." : "Thiếu layer: \(missing.joined(separator: ", ")).",
                fixHint: missing.isEmpty ? nil : "Bản đồ tích hợp không đúng schema Protomaps. Hãy dùng OfflineMap.ipa chính thức và gửi báo cáo này.",
                metrics: ["Layer": layers.sorted().joined(separator: ", "), "Dữ liệu giải nén": AppFormatting.bytes(UInt64(totalBytes))]
            )
        } catch {
            return result(status: .fail, message: error.localizedDescription, fixHint: "Bản đồ tích hợp có thể bị hỏng. Hãy tải/cài lại OfflineMap.ipa và gửi báo cáo này.")
        }
    }
}

struct FontsSpritesCheck: SelfTestCheck {
    let id = "data.fonts_sprites"
    let title = "Font tiếng Việt & sprite sáng/tối"
    let group = SelfTestGroup.data
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let bundle = Bundle.main
        let fonts = ["Noto Sans Regular", "Noto Sans Medium", "Noto Sans Italic"]
        let ranges = ["0-255", "256-511", "768-1023", "7680-7935", "8192-8447"]
        var missing: [String] = []
        for font in fonts {
            for range in ranges {
                let url = bundle.url(forResource: range, withExtension: "pbf", subdirectory: "fonts/\(font)")
                if url == nil { missing.append("\(font)/\(range).pbf") }
            }
        }
        for theme in ["light", "dark"] {
            for scale in ["", "@2x"] {
                for ext in ["json", "png"] {
                    let name = "\(theme)\(scale).\(ext)"
                    if bundle.url(forResource: "\(theme)\(scale)", withExtension: ext, subdirectory: "sprites") == nil {
                        missing.append("sprites/\(name)")
                    }
                }
            }
        }
        if missing.isEmpty {
            return result(status: .pass, message: "Đủ 3 fontstack, 5 dải glyph tiếng Việt và sprite sáng/tối (@1x, @2x).")
        }
        return result(status: .fail, message: "Thiếu \(missing.count) tài nguyên: \(missing.prefix(8).joined(separator: ", ")).", fixHint: "Ứng dụng thiếu file font/sprite. Hãy báo lại với báo cáo này.")
    }
}

struct StyleIntegrityCheck: SelfTestCheck {
    let id = "data.style"
    let title = "Style sáng/tối hợp lệ"
    let group = SelfTestGroup.data
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        var messages: [String] = []
        var valid = true
        var availableVectorLayers: Set<String>?
        if let archive = context.model.selectedArchive, archive.isValid,
           let diagnostics = try? PMTilesDiagnostics(fileURL: archive.url),
           let layers = try? diagnostics.vectorLayers() {
            availableVectorLayers = layers
        }
        for theme in MapTheme.allCases {
            do {
                let snapshot = try StyleLoader.snapshot(theme: theme)
                let missingSources = snapshot.layerSourceIDs.subtracting(snapshot.sourceIDs)
                if !missingSources.isEmpty { messages.append("\(theme.rawValue): thiếu source \(missingSources.sorted().joined(separator: ","))"); valid = false }
                if let availableVectorLayers {
                    let missingVectorLayers = snapshot.layerSourceLayers.subtracting(availableVectorLayers)
                    if !missingVectorLayers.isEmpty {
                        messages.append("\(theme.rawValue): thiếu source-layer \(missingVectorLayers.sorted().joined(separator: ","))")
                        valid = false
                    }
                }
                if !snapshot.has3D || !snapshot.hasMask { messages.append("\(theme.rawValue): thiếu layer 3D hoặc mặt nạ"); valid = false }
                if snapshot.externalURLs.isEmpty == false { messages.append("\(theme.rawValue): có URL ngoài"); valid = false }
            } catch {
                valid = false
                messages.append("\(theme.rawValue): \(error.localizedDescription)")
            }
        }
        let successMessage = availableVectorLayers == nil
            ? "Cả hai style parse được; mọi layer có source; không có URL ngoài. Chưa có archive để đối chiếu source-layer."
            : "Cả hai style parse được; mọi layer có source/source-layer; không có URL ngoài."
        return result(status: valid ? .pass : .fail, message: valid ? successMessage : messages.joined(separator: " | "), fixHint: valid ? nil : "Ứng dụng thiếu tài nguyên style hoặc file bản đồ không đúng schema. Hãy gửi báo cáo này để sửa.")
    }
}
