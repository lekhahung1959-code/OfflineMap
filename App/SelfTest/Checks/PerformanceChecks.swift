import Foundation
import UIKit

struct FPSCheck: SelfTestCheck {
    let id = "performance.fps"
    let title = "FPS khi camera di chuyển"
    let group = SelfTestGroup.performance
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        context.model.performanceSample = nil
        guard context.model.hasUsableMap else {
            return result(status: .fail, message: "Bản đồ dữ liệu chưa vẽ xong nên chưa thể đo FPS.", fixHint: "Chép file bản đồ và chạy nhóm Offline & vẽ bản đồ trước, rồi chạy lại bài FPS.")
        }
        context.model.startPerformanceProbe()
        try? await Task.sleep(nanoseconds: 10_300_000_000)
        guard let sample = context.model.performanceSample else {
            return result(status: .fail, message: "Không thu được mẫu hiệu năng.", fixHint: "Chạy lại khi bản đồ đã tải xong.")
        }
        let status: SelfTestStatus = sample.averageFPS >= 45 ? .pass : (sample.averageFPS >= 30 ? .warning : .fail)
        return result(
            status: status,
            message: "Trung bình \(Int(sample.averageFPS)) FPS; thấp nhất \(Int(sample.minimumFPS)) FPS.",
            fixHint: status == .pass ? nil : "Đóng app khác, giảm độ phân giải hoặc báo lại vì iPhone XS/XR có thể bị giới hạn hiệu năng.",
            metrics: ["Trung bình": String(format: "%.1f", sample.averageFPS), "Thấp nhất": String(format: "%.1f", sample.minimumFPS)]
        )
    }
}

struct MemoryCheck: SelfTestCheck {
    let id = "performance.memory"
    let title = "Bộ nhớ sau bài đo"
    let group = SelfTestGroup.performance
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        guard let sample = context.model.performanceSample, let before = sample.memoryBefore, let after = sample.memoryAfter else {
            return result(status: .warning, message: "Chưa có mẫu bộ nhớ trước/sau.", fixHint: "Chạy bài FPS trước rồi chạy lại bài này.")
        }
        let delta = Int64(after) - Int64(before)
        let status: SelfTestStatus = delta > 100 * 1024 * 1024 ? .warning : .pass
        return result(status: status, message: "phys_footprint: \(AppFormatting.bytes(before)) → \(AppFormatting.bytes(after)) (đổi \(delta >= 0 ? "+" : "")\(AppFormatting.bytes(UInt64(abs(delta))))).", fixHint: status == .pass ? nil : "Bộ nhớ tăng bất thường; hãy báo lại với báo cáo này.")
    }
}

struct DocumentsWriteCheck: SelfTestCheck {
    let id = "performance.documents_write"
    let title = "Ghi/đọc thử trong Documents"
    let group = SelfTestGroup.performance
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let url = FileLocator.documentsDirectory.appendingPathComponent(".selftest-\(UUID().uuidString)")
        let text = "offline-map-selftest"
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            let read = try String(contentsOf: url, encoding: .utf8)
            try FileManager.default.removeItem(at: url)
            guard read == text else { return result(status: .fail, message: "Nội dung đọc lại không khớp.", fixHint: "Kiểm tra dung lượng trống và quyền truy cập Tệp.") }
            if let archive = context.model.selectedArchive, !FileManager.default.fileExists(atPath: archive.url.path) {
                return result(status: .fail, message: "File bản đồ không còn sau bài ghi/đọc.", fixHint: "Chép lại file bản đồ; không gỡ app.")
            }
            return result(status: .pass, message: "Ghi, đọc và xóa đúng file thử thành công; file bản đồ vẫn còn.")
        } catch {
            try? FileManager.default.removeItem(at: url)
            return result(status: .fail, message: error.localizedDescription, fixHint: "Kiểm tra iPhone còn dung lượng trống.")
        }
    }
}

struct IdleTimerCheck: SelfTestCheck {
    let id = "performance.idle_timer"
    let title = "Giữ màn hình sáng"
    let group = SelfTestGroup.performance
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let actual = UIApplication.shared.isIdleTimerDisabled
        let expected = context.model.navigationActive && context.model.keepAwake
        if actual == expected { return result(status: .pass, message: "isIdleTimerDisabled=\(actual), đúng với chế độ đi đường.") }
        return result(status: .warning, message: "isIdleTimerDisabled=\(actual), kỳ vọng \(expected).", fixHint: "Bật/tắt chế độ đi đường hoặc tùy chọn giữ màn hình sáng rồi chạy lại.")
    }
}
