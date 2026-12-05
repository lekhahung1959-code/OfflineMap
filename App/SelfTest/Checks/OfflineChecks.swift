import Foundation
import Network

struct RemoteURLCheck: SelfTestCheck {
    let id = "offline.remote_urls"
    let title = "Quét URL mạng ngoài"
    let group = SelfTestGroup.offline
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        var violations: [String] = []
        var errors: [String] = []
        for theme in MapTheme.allCases {
            do {
                let snapshot = try StyleLoader.snapshot(theme: theme)
                violations.append(contentsOf: snapshot.externalURLs)
            } catch {
                errors.append("\(theme.rawValue): \(error.localizedDescription)")
            }
        }
        if violations.isEmpty && errors.isEmpty {
            return result(status: .pass, message: "Style không có địa chỉ http/https ngoài; tile, font và sprite đều cục bộ.")
        }
        let details = (violations.prefix(5).map { "URL ngoài: \($0)" } + errors).joined(separator: " | ")
        return result(status: .fail, message: details, fixHint: "Báo lại cho người làm app; ứng dụng offline không được gọi mạng ngoài.")
    }
}

struct NetworkStateCheck: SelfTestCheck {
    let id = "offline.network_state"
    let title = "Trạng thái mạng hiện tại"
    let group = SelfTestGroup.offline
    let isQuick = true

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "selftest.network")
        monitor.start(queue: queue)
        try? await Task.sleep(nanoseconds: 400_000_000)
        let path = monitor.currentPath
        monitor.cancel()
        if path.status == .unsatisfied {
            return result(status: .pass, message: "Thiết bị đang offline. Hãy mở bản đồ và thử zoom để xác nhận.")
        }
        let kind = path.usesInterfaceType(.wifi) ? "Wi-Fi" : (path.usesInterfaceType(.cellular) ? "4G/5G" : "mạng khác")
        return result(status: .warning, message: "Thiết bị đang có \(kind), nên chưa chứng minh được chế độ offline.", fixHint: "Bật chế độ máy bay, tắt Wi-Fi rồi bấm Chạy lại.")
    }
}

struct LoopbackCheck: SelfTestCheck {
    let id = "offline.loopback"
    let title = "Máy chủ loopback"
    let group = SelfTestGroup.offline
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        result(status: .skipped, message: "Không dùng máy chủ loopback. MapLibre 7.1 đọc PMTiles cục bộ trực tiếp bằng pmtiles://file://.")
    }
}

struct MapRenderCheck: SelfTestCheck {
    let id = "offline.map_render"
    let title = "Bản đồ vẽ xong thật"
    let group = SelfTestGroup.offline
    let isQuick = false

    func run(_ context: SelfTestContext) async -> SelfTestResult {
        let probe = await context.model.probeMap()
        guard probe.rendered else {
            return result(status: .fail, message: probe.error ?? "MapLibre chưa báo vẽ xong trong 20 giây.", fixHint: "Kiểm tra file bản đồ, rồi chạy lại. Nếu vẫn lỗi, gửi báo cáo này.")
        }
        return result(status: .pass, message: "MapLibre đã vẽ xong bản đồ offline tại Hà Nội và Hải Phòng.", metrics: ["Tòa nhà Hà Nội": String(probe.hanoiBuildingCount), "Tòa nhà Hải Phòng": String(probe.haiPhongBuildingCount), "Nhãn lấy mẫu": String(probe.labelSamples.count)])
    }
}
