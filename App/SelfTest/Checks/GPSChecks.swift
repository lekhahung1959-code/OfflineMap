import Foundation
import CoreLocation

struct LocationServicesCheck: SelfTestCheck {
    let id = "gps.services"
    let title = "Dịch vụ định vị hệ thống"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard context.model.location.servicesEnabled else {
            return result(status: .fail, message: "Dịch vụ định vị đang tắt.", fixHint: "Mở Cài đặt > Quyền riêng tư & Bảo mật > Định vị và bật Dịch vụ định vị.")
        }
        return result(status: .pass, message: "Dịch vụ định vị đang bật.")
    }
}

struct PermissionCheck: SelfTestCheck {
    let id = "gps.permission"
    let title = "Quyền vị trí & độ chính xác"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let status = context.model.location.authorizationStatus
        let accuracy = context.model.location.accuracyAuthorization
        let accuracyText = accuracy == .fullAccuracy ? "chính xác" : "gần đúng"
        switch status {
        case .authorizedAlways:
            return result(status: accuracy == .fullAccuracy ? .pass : .warning, message: "Quyền Luôn luôn, vị trí \(accuracyText).", fixHint: accuracy == .fullAccuracy ? nil : "Chạm nút Xin vị trí chính xác hoặc bật trong Cài đặt.")
        case .authorizedWhenInUse:
            return result(status: .warning, message: "Chỉ có quyền Khi dùng ứng dụng, vị trí \(accuracyText).", fixHint: "Nếu cần GPS chạy nền, chạm Xin quyền Luôn luôn.")
        case .denied, .restricted:
            return result(status: .fail, message: "Quyền vị trí bị từ chối hoặc bị hạn chế.", fixHint: "Mở Cài đặt > Bản Đồ Offline > Vị trí, chọn Khi dùng ứng dụng hoặc Luôn luôn.")
        case .notDetermined:
            return result(status: .warning, message: "Ứng dụng chưa được hỏi quyền vị trí.", fixHint: "Bật GPS rồi chọn Cho phép khi dùng ứng dụng.")
        @unknown default:
            return result(status: .fail, message: "Không xác định được quyền vị trí.", fixHint: "Mở Cài đặt ứng dụng và kiểm tra lại.")
        }
    }
}

struct OneShotLocationCheck: SelfTestCheck {
    let id = "gps.one_shot"
    let title = "Lấy vị trí ngay"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        if context.model.simulationActive { return result(status: .skipped, message: "Đang dùng GPS giả lập; hãy tắt giả lập để thử GPS thật.") }
        guard let fix = await context.model.requestOneShot() else {
            return result(status: .fail, message: "Không nhận được fix GPS trong 15 giây.", fixHint: "Ra ngoài trời, bật định vị chính xác và chạy lại.")
        }
        guard fix.accuracy >= 0 else {
            return result(status: .fail, message: "Fix GPS không có sai số hợp lệ.", fixHint: "Ra ngoài trời, bật định vị chính xác và chạy lại.")
        }
        let inside = context.model.isInsideVietnam(latitude: fix.latitude, longitude: fix.longitude)
        let status: SelfTestStatus = fix.accuracy > 50 || !inside ? .warning : .pass
        return result(
            status: status,
            message: "\(AppFormatting.location(fix, exact: context.includeExactCoordinates)) · sai số \(Int(fix.accuracy)) m · tốc độ \(Int(fix.speedKmh)) km/h · tuổi \(Int(fix.age)) giây.",
            fixHint: fix.accuracy > 50 ? "Trong nhà GPS thường yếu; hãy ra ngoài trời và thử lại." : (inside ? nil : "Vị trí đang ngoài Việt Nam; bản đồ này chỉ hỗ trợ Việt Nam."),
            metrics: ["Trong Việt Nam": inside ? "Có" : "Không", "Độ cao": String(format: "%.0f m", fix.altitude), "Hướng": fix.hasValidCourse ? String(format: "%.0f°", fix.course) : "Không rõ"]
        )
    }
}

struct UpdateFrequencyCheck: SelfTestCheck {
    let id = "gps.frequency"
    let title = "Tần suất cập nhật GPS"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        if context.model.simulationActive { return result(status: .skipped, message: "Đang dùng GPS giả lập.") }
        guard context.model.location.authorizationStatus == .authorizedAlways || context.model.location.authorizationStatus == .authorizedWhenInUse else {
            return result(status: .fail, message: "Chưa có quyền vị trí nên không thể đếm fix.", fixHint: "Cấp quyền vị trí rồi chạy lại.")
        }
        let shouldStopAfter = !context.model.navigationActive
        if shouldStopAfter { context.model.location.start(background: false) }
        let before = context.model.location.fixCount
        try? await Task.sleep(nanoseconds: 10_000_000_000)
        let count = context.model.location.fixCount - before
        if shouldStopAfter { context.model.location.stop() }
        if count >= 5 { return result(status: .pass, message: "Nhận \(count) fix trong 10 giây (~\(Double(count) / 10) Hz).") }
        if count > 0 { return result(status: .warning, message: "Chỉ nhận \(count) fix trong 10 giây.", fixHint: "Ra ngoài trời, bật định vị chính xác và giữ app ở foreground.") }
        return result(status: .fail, message: "Không nhận fix mới trong 10 giây.", fixHint: "Kiểm tra quyền vị trí, dịch vụ định vị và thử ra ngoài trời.")
    }
}

struct HeadingCheck: SelfTestCheck {
    let id = "gps.heading"
    let title = "La bàn / hướng"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard let heading = context.model.location.lastHeading else {
            return result(status: .warning, message: "Chưa nhận được CLHeading.", fixHint: "Ra ngoài trời và di chuyển vài mét để la bàn ổn định.")
        }
        guard Date().timeIntervalSince(heading.timestamp) < 10 else {
            return result(status: .warning, message: "Dữ liệu la bàn đã cũ.", fixHint: "Bật GPS và giữ máy ngoài trời vài giây rồi chạy lại.")
        }
        let status: SelfTestStatus = heading.headingAccuracy >= 0 && heading.headingAccuracy < 20 ? .pass : .warning
        return result(status: status, message: "Hướng \(Int(heading.trueHeading >= 0 ? heading.trueHeading : heading.magneticHeading))° · sai số \(Int(heading.headingAccuracy))°.", fixHint: status == .pass ? nil : "Ra ngoài trời, tránh gần nam châm và thử lại.")
    }
}

struct BackgroundConfigCheck: SelfTestCheck {
    let id = "gps.background_config"
    let title = "Cấu hình GPS chạy nền"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
        let hasMode = modes.contains("location")
        let configured = context.model.location.backgroundUpdatesConfigured
        let always = context.model.location.authorizationStatus == .authorizedAlways
        if hasMode && configured && always { return result(status: .pass, message: "Có UIBackgroundModes=location, đã bật cập nhật nền và có quyền Luôn luôn.") }
        return result(status: .warning, message: "Chưa đủ điều kiện chạy nền: mode=\(hasMode), cập nhật nền=\(configured), quyền Luôn luôn=\(always).", fixHint: "Bật GPS chạy nền trong Cài đặt, chạm Xin quyền Luôn luôn rồi chạy lại.")
    }
}

struct Background60Check: SelfTestCheck {
    let id = "gps.background_60"
    let title = "Thử chạy nền 60 giây"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard context.backgroundTestCompleted, let start = context.backgroundTestStart else {
            return result(status: .skipped, message: "Cần bạn tự khóa màn hình/chuyển app 60 giây. Không tính là lỗi nếu chưa thử.")
        }
        let elapsed = Date().timeIntervalSince(start)
        let fixes = context.model.location.backgroundFixCount
        guard context.model.location.backgroundTestObserved else {
            return result(status: .skipped, message: "Ứng dụng chưa thực sự vào nền trong 60 giây nên bỏ qua.")
        }
        guard elapsed >= 60 else { return result(status: .warning, message: "Bạn mới quay lại sau \(Int(elapsed)) giây.", fixHint: "Hãy thử lại và khóa màn hình ít nhất 60 giây.") }
        if fixes >= 2 { return result(status: .pass, message: "Nhận \(fixes) fix khi ứng dụng ở nền.") }
        return result(status: .fail, message: "Không nhận được fix nền đáng kể.", fixHint: "Kiểm tra quyền Luôn luôn, GPS chạy nền và pin; iOS có thể hạn chế nền.")
    }
}

struct Simulation20Check: SelfTestCheck {
    let id = "gps.simulation_20"
    let title = "GPS giả lập 20 giây"
    let group = SelfTestGroup.gps
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        context.model.stopSimulation()
        context.model.toggleSimulation(duration: 19.5)
        try? await Task.sleep(nanoseconds: 19_500_000_000)
        let metrics = context.model.simulationMetrics
        context.model.stopSimulation()
        let status: SelfTestStatus = metrics.count >= 15 && metrics.maxStep <= 50 && metrics.courseChanged && metrics.cameraFollowRatio >= 0.8 ? .pass : .warning
        return result(
            status: status,
            message: "\(metrics.count) fix giả lập; bước lớn nhất \(Int(metrics.maxStep)) m; camera theo \(Int(metrics.cameraFollowRatio * 100))%; đổi hướng \(Int(metrics.headingChange))°.",
            fixHint: status == .pass ? nil : "Nếu bước nhảy quá lớn hoặc camera không theo, gửi báo cáo này.",
            metrics: ["Số fix": String(metrics.count), "Bước lớn nhất": "\(Int(metrics.maxStep)) m", "Camera theo": "\(Int(metrics.cameraFollowRatio * 100))%", "Đổi hướng": "\(Int(metrics.headingChange))°"]
        )
    }
}
