import Foundation

enum SelfTestGroup: String, CaseIterable, Identifiable, Sendable {
    case system
    case data
    case offline
    case map
    case gps
    case performance

    var id: String { rawValue }
    var title: String { NSLocalizedString("selftest.group.\(rawValue)", comment: "") }
}

enum SelfTestStatus: String, Sendable {
    case running
    case pass
    case warning
    case fail
    case skipped

    var symbol: String {
        switch self {
        case .running: return "⏳"
        case .pass: return "✅"
        case .warning: return "⚠️"
        case .fail: return "❌"
        case .skipped: return "⏭"
        }
    }

    var title: String { NSLocalizedString("selftest.status.\(rawValue)", comment: "") }
    var rank: Int {
        switch self {
        case .fail: return 4
        case .warning: return 3
        case .running: return 2
        case .skipped: return 1
        case .pass: return 0
        }
    }
}

struct SelfTestResult: Identifiable, Equatable, Sendable {
    var id: String
    var title: String
    var group: SelfTestGroup
    var status: SelfTestStatus
    var message: String
    var fixHint: String?
    var metrics: [String: String]
    var duration: TimeInterval

    static func placeholder(id: String, title: String, group: SelfTestGroup, status: SelfTestStatus = .running) -> SelfTestResult {
        SelfTestResult(id: id, title: title, group: group, status: status, message: "", fixHint: nil, metrics: [:], duration: 0)
    }
}

@MainActor
protocol SelfTestCheck {
    var id: String { get }
    var title: String { get }
    var group: SelfTestGroup { get }
    var isQuick: Bool { get }
    func run(_ context: SelfTestContext) async -> SelfTestResult
}

@MainActor
final class SelfTestContext {
    let model: AppModel
    var includeExactCoordinates: Bool
    var backgroundTestStart: Date?
    var backgroundTestCompleted: Bool

    init(model: AppModel, includeExactCoordinates: Bool) {
        self.model = model
        self.includeExactCoordinates = includeExactCoordinates
        self.backgroundTestCompleted = false
    }
}

extension SelfTestCheck {
    func result(status: SelfTestStatus, message: String, fixHint: String? = nil, metrics: [String: String] = [:]) -> SelfTestResult {
        SelfTestResult(id: id, title: title, group: group, status: status, message: message, fixHint: fixHint, metrics: metrics, duration: 0)
    }
}
