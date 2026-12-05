import SwiftUI
import UIKit

@MainActor
struct LogViewerView: View {
    @State private var lines: [String] = []
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Group {
                if lines.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "doc.text").font(.largeTitle).foregroundStyle(.secondary)
                        Text(NSLocalizedString("logs.empty", comment: "")).foregroundStyle(.secondary)
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                Text(line)
                                    .font(.system(.caption2, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(12)
                    }
                }
            }
            .navigationTitle(NSLocalizedString("logs.title", comment: ""))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("common.close", comment: "")) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 16) {
                        Button(action: copy) {
                            Image(systemName: "doc.on.doc")
                        }
                        .accessibilityLabel(NSLocalizedString("selftest.copy", comment: ""))
                        Button(action: refresh) {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityLabel(NSLocalizedString("settings.rescan", comment: ""))
                    }
                }
            }
            .onAppear { refresh() }
            .overlay(alignment: .bottom) {
                if copied {
                    Text(NSLocalizedString("selftest.copied", comment: ""))
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color(.systemBackground).opacity(0.95), in: Capsule())
                        .padding(.bottom, 12)
                }
            }
        }
    }

    private func refresh() { lines = RotatingLog.shared.recentLines(limit: 500) }

    private func copy() {
        UIPasteboard.general.string = lines.joined(separator: "\n")
        copied = true
    }
}
