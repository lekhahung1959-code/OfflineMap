import SwiftUI
import UIKit

@MainActor
struct ContentView: View {
    @StateObject private var model: AppModel
    @StateObject private var runner: SelfTestRunner
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @State private var showSelfTest = false
    @State private var showPicker = false
    @State private var showMapError = false

    init() {
        let model = AppModel()
        _model = StateObject(wrappedValue: model)
        _runner = StateObject(wrappedValue: SelfTestRunner(model: model))
    }

    var body: some View {
        ZStack(alignment: .top) {
            NativeMapView(model: model)
                .ignoresSafeArea()

            VStack {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        StatusPill(symbol: model.simulationActive ? "sparkles" : "location.fill", text: model.simulationActive ? NSLocalizedString("gps.simulation", comment: "") : gpsStatusText, color: model.fixIsStale && !model.simulationActive ? .orange : .green)
                        if let fix = model.latestFix, fix.accuracy >= 0 {
                            StatusPill(symbol: "speedometer", text: "\(Int(fix.speedKmh)) km/h\(fix.hasValidCourse ? " · \(Int(fix.course))°" : "") · ±\(Int(fix.accuracy)) m", color: .primary)
                        }
                    }
                    Spacer()
                    mapControls
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer()

                if model.selectedArchive?.isValid != true {
                    ScrollView {
                        OnboardingView(onChooseFile: { showPicker = true }, onOpenFiles: { model.openFilesApp() }, onSelfTest: { showSelfTest = true })
                    }
                }

                if model.selectedArchive?.isValid == true && !model.mapFullyRendered && model.mapError == nil {
                    ProgressView(NSLocalizedString("map.loading", comment: ""))
                        .padding(10)
                        .background(Color(.systemBackground).opacity(0.9), in: Capsule())
                }

                VStack(spacing: 8) {
                    Button(action: { model.showAttribution() }) {
                        Text(NSLocalizedString("map.attribution", comment: ""))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color(.systemBackground).opacity(0.78), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 10) {
                        RoundControlButton(symbol: model.followEnabled ? "location.fill" : "location", label: model.followEnabled ? NSLocalizedString("control.follow_on", comment: "") : NSLocalizedString("control.follow_off", comment: ""), tint: model.followEnabled ? .green : .primary) { model.recenter() }
                        RoundControlButton(symbol: model.simulationActive ? "stop.fill" : "sparkles", label: model.simulationActive ? NSLocalizedString("control.stop_simulation", comment: "") : NSLocalizedString("control.simulate", comment: ""), tint: model.simulationActive ? .orange : .primary) { model.toggleSimulation() }
                        RoundControlButton(symbol: model.navigationActive ? "pause.fill" : "play.fill", label: model.navigationActive ? NSLocalizedString("control.stop_gps", comment: "") : NSLocalizedString("control.start_gps", comment: ""), tint: model.navigationActive ? .red : .green) {
                            if model.navigationActive { model.stopNavigation() } else { model.startNavigation() }
                        }
                        RoundControlButton(symbol: "checklist.shield", label: NSLocalizedString("control.self_test", comment: ""), tint: badgeColor) { showSelfTest = true }
                            .overlay(Circle().fill(badgeColor).frame(width: 10, height: 10).offset(x: 17, y: -17))
                    }
                }
                .padding(.bottom, 10)
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView(model: model) }
        .sheet(isPresented: $showSelfTest) { SelfTestView(runner: runner, model: model) }
        .sheet(isPresented: $showPicker) {
            DocumentPicker(onPick: { url in model.importArchive(from: url); showPicker = false }, onCancel: { showPicker = false })
        }
        .onAppear { model.updateSystemTheme(colorScheme) }
        .onChange(of: colorScheme) { newValue in model.updateSystemTheme(newValue) }
        .onChange(of: scenePhase) { newValue in
            if newValue == .active {
                model.refreshArchives()
                runner.completeBackgroundTestIfDue()
            }
        }
        .task { await runner.runQuickIfNeeded() }
        .alert(NSLocalizedString("map.error", comment: ""), isPresented: $showMapError) {
            Button(NSLocalizedString("control.self_test", comment: "")) { showSelfTest = true }
            Button(NSLocalizedString("common.close", comment: ""), role: .cancel) {}
        } message: {
            Text(model.mapError ?? "")
        }
        .onChange(of: model.mapError) { newValue in if newValue != nil { showMapError = true } }
    }

    @ViewBuilder
    private var mapControls: some View {
        if verticalSizeClass == .compact {
            HStack(spacing: 8) { controlButtons }
        } else {
            VStack(spacing: 8) { controlButtons }
        }
    }

    @ViewBuilder
    private var controlButtons: some View {
        RoundControlButton(symbol: "plus", label: NSLocalizedString("control.zoom_in", comment: "")) { model.zoomIn() }
        RoundControlButton(symbol: "minus", label: NSLocalizedString("control.zoom_out", comment: "")) { model.zoomOut() }
        RoundControlButton(symbol: model.show3D ? "building.2.fill" : "building.2", label: NSLocalizedString("control.3d", comment: ""), tint: model.show3D ? .red : .primary) { model.toggle3D() }
        RoundControlButton(symbol: model.courseUp ? "location.north.line.fill" : "location.north.line", label: NSLocalizedString("control.north", comment: "")) { model.northUp() }
        RoundControlButton(symbol: model.effectiveTheme == .dark ? "sun.max.fill" : "moon.fill", label: NSLocalizedString("control.theme", comment: "")) {
            model.setThemeMode(model.effectiveTheme == .dark ? .light : .dark)
        }
        RoundControlButton(symbol: "gearshape.fill", label: NSLocalizedString("control.settings", comment: "")) { showSettings = true }
    }

    private var gpsStatusText: String {
        if model.fixIsStale, model.latestFix != nil { return NSLocalizedString("gps.stale", comment: "") }
        return model.gpsMessage
    }

    private var badgeColor: Color {
        switch runner.overallStatus {
        case .fail: return .red
        case .warning, .running: return .orange
        case .pass: return .green
        case .skipped: return .gray
        }
    }
}
