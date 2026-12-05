import Foundation
import UIKit

struct SystemInfoCheck: SelfTestCheck {
    let id = "system.info"
    let title = "Thông tin hệ thống"
    let group = SelfTestGroup.system
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let message = "\(DeviceInfo.modelIdentifier) · iOS \(DeviceInfo.iOSVersion) · RAM \(DeviceInfo.ramDescription) · trống \(DeviceInfo.freeSpaceDescription)"
        let thermalWarning = ProcessInfo.processInfo.thermalState == .serious || ProcessInfo.processInfo.thermalState == .critical
        return result(
            status: lowPower || thermalWarning ? .warning : .pass,
            message: message,
            fixHint: lowPower ? "Chế độ nguồn thấp có thể hạn chế GPS nền. Hãy sạc và tắt Chế độ nguồn thấp khi thử đi đường." : (thermalWarning ? "Máy đang nóng; hãy để máy nguội trước khi đo hiệu năng." : nil),
            metrics: [
                "App": "\(DeviceInfo.appName) \(DeviceInfo.version) (\(DeviceInfo.build))",
                "Bundle ID": DeviceInfo.bundleID,
                "Nguồn thấp": lowPower ? "Có" : "Không",
                "Nhiệt": DeviceInfo.thermalDescription,
            ]
        )
    }
}
