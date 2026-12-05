import Foundation
import SwiftUI

@MainActor
final class SelfTestRunner: ObservableObject {
    @Published private(set) var results: [String: SelfTestResult] = [:]
    @Published private(set) var isRunning = false
    @Published private(set) var runningCheckID: String?
    @Published private(set) var backgroundTestInProgress = false
    @Published var includeExactCoordinates = false {
        didSet { UserDefaults.standard.set(includeExactCoordinates, forKey: "includeExactCoordinates") }
    }

    private let model: AppModel
    private let context: SelfTestContext
    private var backgroundTestTask: Task<Void, Never>?
    let checks: [SelfTestCheck]

    init(model: AppModel) {
        self.model = model
        self.context = SelfTestContext(model: model, includeExactCoordinates: UserDefaults.standard.bool(forKey: "includeExactCoordinates"))
        self.includeExactCoordinates = UserDefaults.standard.bool(forKey: "includeExactCoordinates")
        self.checks = [
            SystemInfoCheck(),
            ArchivePresenceCheck(), HeaderIntegrityCheck(), SampleTilesCheck(), FontsSpritesCheck(), StyleIntegrityCheck(),
            RemoteURLCheck(), NetworkStateCheck(), LoopbackCheck(), MapRenderCheck(),
            Buildings3DCheck(), VietnameseLabelsCheck(), MaskBoundsCheck(),
            LocationServicesCheck(), PermissionCheck(), OneShotLocationCheck(), UpdateFrequencyCheck(), HeadingCheck(), BackgroundConfigCheck(), Background60Check(), Simulation20Check(),
            FPSCheck(), MemoryCheck(), DocumentsWriteCheck(), IdleTimerCheck(),
        ]
        for check in checks { results[check.id] = .placeholder(id: check.id, title: check.title, group: check.group, status: .skipped) }
    }

    var orderedResults: [SelfTestResult] { checks.map { results[$0.id] ?? .placeholder(id: $0.id, title: $0.title, group: $0.group, status: .skipped) } }

    var overallStatus: SelfTestStatus {
        let statuses = orderedResults.map(\.status)
        if statuses.contains(.fail) { return .fail }
        if statuses.contains(.warning) { return .warning }
        if statuses.contains(.running) { return .running }
        if statuses.allSatisfy({ $0 == .skipped }) { return .skipped }
        return .pass
    }

    func run(group: SelfTestGroup? = nil, checkID: String? = nil) async {
        guard !isRunning else { return }
        isRunning = true
        context.includeExactCoordinates = includeExactCoordinates
        let deadline = Date().addingTimeInterval(110)
        for check in checks where (group == nil || check.group == group) && (checkID == nil || check.id == checkID) {
            guard !Task.isCancelled else { break }
            runningCheckID = check.id
            results[check.id] = .placeholder(id: check.id, title: check.title, group: check.group)
            let start = Date()
            let remaining = deadline.timeIntervalSince(start)
            var result: SelfTestResult
            if remaining <= 0.1 {
                result = check.result(status: .skipped, message: "Bỏ qua vì đã hết thời gian 110 giây của lượt kiểm tra.", fixHint: "Chạy lại từng nhóm để kiểm tra tiếp.")
            } else {
                result = await runWithTimeout(check, timeout: min(20, remaining))
            }
            result.duration = Date().timeIntervalSince(start)
            results[check.id] = result
            RotatingLog.shared.log("Self-test \(check.id): \(result.status.rawValue) – \(result.message)")
        }
        runningCheckID = nil
        isRunning = false
        UserDefaults.standard.set(includeExactCoordinates, forKey: "includeExactCoordinates")
    }

    func runQuickIfNeeded() async {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        let key = "quick-test-\(version)-\(build)"
        guard UserDefaults.standard.string(forKey: key) != "done", !isRunning,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
              NSClassFromString("XCTestCase") == nil else { return }
        isRunning = true
        context.includeExactCoordinates = includeExactCoordinates
        let deadline = Date().addingTimeInterval(110)
        for check in checks where check.isQuick {
            runningCheckID = check.id
            results[check.id] = .placeholder(id: check.id, title: check.title, group: check.group)
            let start = Date()
            let remaining = deadline.timeIntervalSince(start)
            var result: SelfTestResult
            if remaining <= 0.1 {
                result = check.result(status: .skipped, message: "Bỏ qua vì đã hết thời gian kiểm tra nhanh.")
            } else {
                result = await runWithTimeout(check, timeout: min(20, remaining))
            }
            result.duration = Date().timeIntervalSince(start)
            results[check.id] = result
        }
        runningCheckID = nil
        isRunning = false
        UserDefaults.standard.set("done", forKey: key)
    }

    func beginBackgroundTest() {
        if model.simulationActive { model.stopSimulation() }
        context.backgroundTestStart = Date()
        context.backgroundTestCompleted = false
        backgroundTestInProgress = true
        model.location.beginBackgroundTest()
        backgroundTestTask?.cancel()
        backgroundTestTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.completeBackgroundTestIfDue()
        }
    }

    func completeBackgroundTestIfDue() {
        guard backgroundTestInProgress, let start = context.backgroundTestStart else { return }
        if Date().timeIntervalSince(start) >= 60 {
            context.backgroundTestCompleted = true
            backgroundTestInProgress = false
            backgroundTestTask?.cancel()
            backgroundTestTask = nil
            model.location.endBackgroundTest()
            if model.navigationActive {
                model.location.configure(background: model.backgroundGPS, activity: model.activityMode.clActivityType)
            } else {
                model.location.stop()
            }
        }
    }

    private func runWithTimeout(_ check: SelfTestCheck, timeout: TimeInterval) async -> SelfTestResult {
        await AsyncTimeout.run(
            seconds: timeout,
            operation: { await check.run(self.context) },
            onTimeout: {
                check.result(
                    status: .fail,
                    message: String(format: "Bài kiểm tra vượt quá %.1f giây.", timeout),
                    fixHint: "Hãy chạy lại. Nếu vẫn lỗi, gửi báo cáo này cho người làm app."
                )
            }
        )
    }
}
