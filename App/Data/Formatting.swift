import Foundation
import MachO
import Darwin

enum AppFormatting {
    static func coordinate(_ value: Double, exact: Bool) -> String {
        exact ? String(format: "%.6f", value) : String(format: "%.2f", value)
    }

    static func location(_ fix: GPSFix, exact: Bool) -> String {
        "\(coordinate(fix.latitude, exact: exact)), \(coordinate(fix.longitude, exact: exact))"
    }

    static func hasVietnameseDiacritics(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x0102...0x0103, 0x0110...0x0111, 0x0128...0x0129,
                 0x0168...0x0169, 0x01A0...0x01B0, 0x1EA0...0x1EF9,
                 0x0300...0x036F:
                return true
            default:
                return false
            }
        }
    }

    static func bytes(_ count: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: count), countStyle: .file)
    }

    static func physicalFootprint() -> UInt64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return info.phys_footprint
    }
}
