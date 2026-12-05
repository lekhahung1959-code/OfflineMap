import Foundation

@MainActor
final class RotatingLog {
    static let shared = RotatingLog()

    private let directoryURL: URL
    private let fileURL: URL
    private let maxFileBytes = 96 * 1024
    private let maxFiles = 4

    private init() {
        directoryURL = FileLocator.documentsDirectory.appendingPathComponent("logs", isDirectory: true)
        fileURL = directoryURL.appendingPathComponent("offline-map.log")
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    func log(_ message: String) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        do {
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                try data.write(to: fileURL, options: .atomic)
            } else {
                let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
                let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                if size + UInt64(data.count) > maxFileBytes { rotate() }
                let handle = try FileHandle(forWritingTo: fileURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: data)
            }
        } catch {
            // Logging must never crash the map or self-test.
        }
    }

    func recentLines(limit: Int = 200) -> [String] {
        var lines: [String] = []
        for index in stride(from: maxFiles - 1, through: 0, by: -1) {
            let url = index == 0 ? fileURL : directoryURL.appendingPathComponent("offline-map.\(index).log")
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            lines.append(contentsOf: text.split(separator: "\n").map(String.init))
        }
        return lines.suffix(limit).map { $0 }
    }

    func clear() {
        for index in 0..<maxFiles {
            let url = index == 0 ? fileURL : directoryURL.appendingPathComponent("offline-map.\(index).log")
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func rotate() {
        for index in stride(from: maxFiles - 1, through: 1, by: -1) {
            let source = index == 1 ? fileURL : directoryURL.appendingPathComponent("offline-map.\(index - 1).log")
            let destination = directoryURL.appendingPathComponent("offline-map.\(index).log")
            try? FileManager.default.removeItem(at: destination)
            try? FileManager.default.moveItem(at: source, to: destination)
        }
    }
}
