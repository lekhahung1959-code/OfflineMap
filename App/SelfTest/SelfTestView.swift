import SwiftUI
import UIKit

@MainActor
struct SelfTestView: View {
    @ObservedObject var runner: SelfTestRunner
    @ObservedObject var model: AppModel
    @State private var shareURL: URL?
    @State private var showShare = false
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 14) {
                        Text(runner.overallStatus.symbol).font(.largeTitle)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(NSLocalizedString("selftest.title", comment: "")).font(.headline)
                            Text(summary).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if runner.isRunning { ProgressView() }
                    }
                    HStack {
                        Button(action: { Task { await runner.run() } }) {
                            Label(NSLocalizedString("selftest.run_all", comment: ""), systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(runner.isRunning)
                        Button(action: copyReport) {
                            Label(NSLocalizedString("selftest.copy", comment: ""), systemImage: "doc.on.doc")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        Button(action: shareReport) {
                            Label(NSLocalizedString("selftest.share", comment: ""), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .font(.caption.weight(.semibold))
                    Toggle(NSLocalizedString("settings.exact_coordinates", comment: ""), isOn: $runner.includeExactCoordinates)
                    if copied { Text(NSLocalizedString("selftest.copied", comment: "")).font(.caption).foregroundStyle(.green) }
                }

                ForEach(SelfTestGroup.allCases) { group in
                    Section {
                        ForEach(runner.orderedResults.filter({ $0.group == group })) { result in
                            ResultRow(result: result, model: model) {
                                Task { await runner.run(checkID: result.id) }
                            }
                        }
                        Button(String(format: NSLocalizedString("selftest.run_group", comment: ""), group.title)) { Task { await runner.run(group: group) } }
                            .font(.footnote)
                            .disabled(runner.isRunning)
                    } header: {
                        HStack {
                            Text(group.title)
                            Spacer()
                            if let runningID = runner.runningCheckID,
                               runner.checks.first(where: { $0.id == runningID })?.group == group {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                }

                Section(NSLocalizedString("selftest.background_section", comment: "")) {
                    Text(NSLocalizedString("selftest.background_instruction", comment: ""))
                        .font(.footnote)
                    Button(action: { runner.beginBackgroundTest() }) {
                        Label(runner.backgroundTestInProgress ? NSLocalizedString("selftest.background_running", comment: "") : NSLocalizedString("selftest.background_start", comment: ""), systemImage: "lock.iphone")
                    }
                    .disabled(runner.backgroundTestInProgress || runner.isRunning)
                }
            }
            .navigationTitle(NSLocalizedString("selftest.title", comment: ""))
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(NSLocalizedString("common.close", comment: "")) { dismiss() } } }
            .onAppear {
                runner.includeExactCoordinates = UserDefaults.standard.bool(forKey: "includeExactCoordinates")
                runner.completeBackgroundTestIfDue()
            }
            .sheet(isPresented: $showShare) {
                if let shareURL { ShareSheet(items: [shareURL]) }
            }
        }
    }

    private var summary: String {
        let results = runner.orderedResults
        let pass = results.filter { $0.status == .pass }.count
        let warning = results.filter { $0.status == .warning }.count
        let fail = results.filter { $0.status == .fail }.count
        return "✅ \(pass) · ⚠️ \(warning) · ❌ \(fail)"
    }

    private func reportText() -> String {
        ReportBuilder.build(results: runner.orderedResults, model: model, includeExactCoordinates: runner.includeExactCoordinates)
    }

    private func copyReport() {
        UIPasteboard.general.string = reportText()
        copied = true
    }

    private func shareReport() {
        shareURL = ReportBuilder.writeShareFile(reportText())
        showShare = shareURL != nil
    }
}

@MainActor
private struct ResultRow: View {
    let result: SelfTestResult
    @ObservedObject var model: AppModel
    let onRun: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Text(result.status.symbol)
                VStack(alignment: .leading, spacing: 3) {
                    Text(result.title).font(.subheadline.weight(.semibold))
                    Text("\(result.status.title) · \(String(format: NSLocalizedString("selftest.duration", comment: ""), result.duration))")
                        .font(.caption2)
                        .foregroundStyle(color)
                }
                Spacer()
            }
            if !result.message.isEmpty { Text(result.message).font(.footnote).foregroundStyle(.secondary) }
            if let hint = result.fixHint {
                let hintText = "\(NSLocalizedString("selftest.fix", comment: "")): \(hint)"
                if result.id.hasPrefix("gps.") {
                    Button(action: { model.openAppSettings() }) {
                        Text(hintText).font(.footnote.weight(.medium)).foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                } else if result.id.hasPrefix("data.") {
                    Button(action: { model.openFilesApp() }) {
                        Text(hintText).font(.footnote.weight(.medium)).foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(hintText).font(.footnote.weight(.medium)).foregroundStyle(.orange)
                }
            }
            ForEach(result.metrics.keys.sorted(), id: \.self) { key in
                Text("\(key): \(result.metrics[key] ?? "")").font(.caption2).foregroundStyle(.secondary)
            }
            Button(NSLocalizedString("selftest.rerun", comment: ""), action: onRun).font(.caption2.weight(.semibold))
            if result.id.hasPrefix("gps.") && (result.status == .fail || result.status == .warning) {
                Button(NSLocalizedString("selftest.open_settings", comment: "")) { model.openAppSettings() }
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.vertical, 3)
    }

    private var color: Color {
        switch result.status {
        case .pass: return .green
        case .warning: return .orange
        case .fail: return .red
        case .running: return .blue
        case .skipped: return .secondary
        }
    }
}
