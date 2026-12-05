import Foundation

struct Buildings3DCheck: SelfTestCheck {
    let id = "map.buildings_3d"
    let title = "Tòa nhà 3D tại Hà Nội"
    let group = SelfTestGroup.map
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let probe = await context.model.probeMap()
        guard probe.rendered else { return result(status: .fail, message: "Chưa vẽ được bản đồ nên không thể kiểm tra 3D.", fixHint: "Sửa lỗi bản đồ ở nhóm C trước.") }
        guard probe.hanoiBuildingCount > 0, probe.haiPhongBuildingCount > 0 else {
            return result(status: .fail, message: "Chưa query đủ tòa nhà 3D ở cả Hà Nội và Hải Phòng.", fixHint: "Kiểm tra file có layer buildings, bật nút 3D rồi chạy lại.")
        }
        return result(status: .pass, message: "Query được tòa nhà 3D tại Hà Nội và Hải Phòng.", metrics: ["Hà Nội": String(probe.hanoiBuildingCount), "Hải Phòng": String(probe.haiPhongBuildingCount)])
    }
}

struct VietnameseLabelsCheck: SelfTestCheck {
    let id = "map.vietnamese_labels"
    let title = "Nhãn tiếng Việt & glyph"
    let group = SelfTestGroup.map
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let probe = await context.model.probeMap()
        let hasVietnamese = probe.labelSamples.contains { AppFormatting.hasVietnameseDiacritics($0) }
        if !probe.rendered { return result(status: .fail, message: "Chưa vẽ được bản đồ.", fixHint: "Sửa lỗi bản đồ ở nhóm C trước.") }
        if context.model.glyphErrors.isEmpty == false {
            return result(status: .warning, message: "Có lỗi glyph: \(context.model.glyphErrors.prefix(3).joined(separator: ", ")).", fixHint: "Font cục bộ có thể thiếu dải ký tự. Gửi báo cáo này để sửa.")
        }
        if hasVietnamese {
            return result(status: .pass, message: "Có nhãn tiếng Việt có dấu: \(probe.labelSamples.first { AppFormatting.hasVietnameseDiacritics($0) } ?? "OK").")
        }
        return result(status: .warning, message: "Chưa lấy được nhãn có dấu tại vùng mẫu.", fixHint: "Zoom vào Hà Nội/Hải Phòng và chạy lại; nếu vẫn thiếu dấu, gửi báo cáo.")
    }
}

struct MaskBoundsCheck: SelfTestCheck {
    let id = "map.mask_bounds"
    let title = "Chỉ hiện Việt Nam"
    let group = SelfTestGroup.map
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let inside = context.model.isInsideVietnam(latitude: 21.0285, longitude: 105.8542)
        let outside = context.model.isInsideVietnam(latitude: 17.9667, longitude: 102.6167)
        let hasMask = MapTheme.allCases.allSatisfy { (try? StyleLoader.snapshot(theme: $0).hasMask) == true }
        let hasBounds = context.model.vietnamCameraBoundsConfigured
        guard inside, !outside, hasMask, hasBounds else {
            return result(status: .fail, message: "Mặt nạ, phát hiện biên giới hoặc giới hạn camera chưa đúng.", fixHint: "Kiểm tra file geo/vietnam.geojson và style rồi báo lại.")
        }
        return result(status: .pass, message: "Hà Nội nằm trong Việt Nam; Vientiane bị che. Camera đã đặt maximumScreenBounds theo biên giới.")
    }
}
