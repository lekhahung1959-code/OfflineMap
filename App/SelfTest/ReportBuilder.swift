import Foundation
import UIKit
import Darwin

@MainActor
enum ReportBuilder {
    static func build(results: [SelfTestResult], model: AppModel, includeExactCoordinates: Bool) -> String {
        let statuses = results.map(\.status)
        let pass = statuses.filter { $0 == .pass }.count
        let warning = statuses.filter { $0 == .warning }.count
        let fail = statuses.filter { $0 == .fail }.count
        let skipped = statuses.filter { $0 == .skipped }.count
        var lines: [String] = []
        lines.append(NSLocalizedString("selftest.report_title", comment: ""))
        lines.append("Thời gian: \(SelfTestResultDateFormatter.string(from: Date()))")
        lines.append("Tóm tắt: ✅ \(pass)  ⚠️ \(warning)  ❌ \(fail)  ⏭ \(skipped)")
        lines.append("")
        lines.append("HỆ THỐNG")
        lines.append("App: \(DeviceInfo.appName) \(DeviceInfo.version) (\(DeviceInfo.build))")
        lines.append("Bundle ID: \(DeviceInfo.bundleID)")
        lines.append("Thiết bị: \(DeviceInfo.modelIdentifier) · iOS \(DeviceInfo.iOSVersion)")
        lines.append("RAM: \(DeviceInfo.ramDescription)")
        lines.append("Dung lượng trống: \(DeviceInfo.freeSpaceDescription)")
        lines.append("Chế độ nguồn thấp: \(ProcessInfo.processInfo.isLowPowerModeEnabled ? "Có" : "Không")")
        lines.append("Nhiệt: \(DeviceInfo.thermalDescription)")
        if let archive = model.selectedArchive {
            lines.append("Bản đồ: \(archive.name) · \(archive.sizeDescription)")
            if let header = archive.header {
                lines.append("PMTiles: v3 · zoom \(header.minZoom)–\(header.maxZoom) · \(header.tileEntriesCount) tile · \(header.boundsDescription)")
            }
        } else {
            lines.append("Bản đồ: chưa chọn")
        }
        if let fix = model.latestFix {
            let privacyLabel = includeExactCoordinates ? "tọa độ chính xác (bạn đã bật)" : "làm tròn 2 chữ số"
            let accuracyText = fix.accuracy >= 0 ? "\(Int(fix.accuracy)) m" : "không rõ"
            lines.append("Vị trí (\(privacyLabel)): \(AppFormatting.location(fix, exact: includeExactCoordinates)) · sai số \(accuracyText) · tuổi \(Int(fix.age)) giây")
        }
        lines.append("")
        lines.append("KẾT QUẢ")
        for group in SelfTestGroup.allCases {
            lines.append("")
            lines.append(group.title)
            for result in results.filter({ $0.group == group }) {
                lines.append("\(result.status.symbol) \(result.title) [\(result.status.title)] · \(String(format: "%.2f", result.duration)) giây")
                if !result.message.isEmpty { lines.append("   \(result.message)") }
                if let fix = result.fixHint { lines.append("   Cách sửa: \(fix)") }
                for (key, value) in result.metrics.sorted(by: { $0.key < $1.key }) { lines.append("   \(key): \(value)") }
            }
        }
        lines.append("")
        lines.append("LOG GẦN NHẤT (tối đa 200 dòng)")
        lines.append(contentsOf: RotatingLog.shared.recentLines(limit: 200))
        lines.append("")
        lines.append("Báo cáo chỉ được gửi khi bạn tự sao chép hoặc chia sẻ. Ứng dụng không tự tải dữ liệu lên mạng.")
        return lines.joined(separator: "\n")
    }

    static func writeShareFile(_ text: String) -> URL? {
        let directory = FileLocator.documentsDirectory.appendingPathComponent("reports", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = directory.appendingPathComponent("bao-cao-\(formatter.string(from: Date())).txt")
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}

@MainActor
private let SelfTestResultDateFormatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}()

@MainActor
enum DeviceInfo {
    static var appName: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Bản Đồ Offline" }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?" }
    static var bundleID: String { Bundle.main.bundleIdentifier ?? "?" }
    static var iOSVersion: String { UIDevice.current.systemVersion }
    static var modelIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        return mirror.children.reduce("") { output, element in
            guard let value = element.value as? CChar else { return output }
            return output + String(UnicodeScalar(UInt8(bitPattern: value)))
        }
    }
    static var ramDescription: String { AppFormatting.bytes(UInt64(ProcessInfo.processInfo.physicalMemory)) }
    static var freeSpaceDescription: String {
        guard let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let available = values.volumeAvailableCapacityForImportantUsage else { return "Không rõ" }
        return AppFormatting.bytes(UInt64(max(0, available)))
    }
    static var thermalDescription: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Bình thường"
        case .fair: return "Ấm vừa"
        case .serious: return "Nóng"
        case .critical: return "Nóng nghiêm trọng"
        @unknown default: return "Không rõ"
        }
    }
}
