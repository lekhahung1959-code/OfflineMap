import SwiftUI
import CoreLocation

@MainActor
struct SettingsView: View {
    @ObservedObject var model: AppModel
    @AppStorage("includeExactCoordinates") private var includeExactCoordinates = false
    @State private var showPicker = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section(NSLocalizedString("settings.appearance", comment: "")) {
                    Picker(NSLocalizedString("settings.appearance", comment: ""), selection: Binding(
                        get: { model.themeMode },
                        set: { model.setThemeMode($0) }
                    )) {
                        ForEach(ThemeMode.allCases) { mode in Text(mode.title).tag(mode) }
                    }
                    .pickerStyle(.segmented)
                }

                Section(NSLocalizedString("settings.navigation", comment: "")) {
                    Toggle(NSLocalizedString("settings.auto_follow", comment: ""), isOn: $model.autoFollow)
                    Toggle(NSLocalizedString("settings.keep_awake", comment: ""), isOn: $model.keepAwake)
                    Toggle(NSLocalizedString("settings.background_gps", comment: ""), isOn: $model.backgroundGPS)
                    Text(NSLocalizedString("settings.background_note", comment: "")).font(.footnote).foregroundStyle(.secondary)
                    Button(NSLocalizedString("settings.request_always", comment: "")) { model.requestAlwaysPermission() }
                    Button(NSLocalizedString("settings.full_accuracy", comment: "")) { model.requestFullAccuracy() }
                    Picker(NSLocalizedString("settings.activity", comment: ""), selection: $model.activityMode) {
                        ForEach(ActivityMode.allCases) { mode in Text(mode.title).tag(mode) }
                    }
                }

                Section(NSLocalizedString("settings.data", comment: "")) {
                    ForEach(model.archives) { archive in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(archive.name).font(.headline)
                                Text(archiveSubtitle(archive))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if archive.url == model.selectedArchive?.url { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { model.selectArchive(archive) }
                    }
                    Button(NSLocalizedString("control.choose_map", comment: "")) { showPicker = true }
                    Button(NSLocalizedString("settings.rescan", comment: "")) { model.refreshArchives() }
                }

                Section(NSLocalizedString("settings.privacy", comment: "")) {
                    Toggle(NSLocalizedString("settings.exact_coordinates", comment: ""), isOn: $includeExactCoordinates)
                    Text(NSLocalizedString("settings.exact_note", comment: "")).font(.footnote).foregroundStyle(.secondary)
                }

                Section(NSLocalizedString("settings.about", comment: "")) {
                    NavigationLink(NSLocalizedString("settings.logs", comment: "")) { LogViewerView() }
                    Text("\(DeviceInfo.appName) \(DeviceInfo.version) (\(DeviceInfo.build))")
                    Text(NSLocalizedString("settings.licenses", comment: ""))
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(NSLocalizedString("settings.free_account", comment: ""))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(NSLocalizedString("settings.title", comment: ""))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(NSLocalizedString("settings.done", comment: "")) { dismiss() } }
            }
            .sheet(isPresented: $showPicker) {
                DocumentPicker(onPick: { url in model.importArchive(from: url); showPicker = false }, onCancel: { showPicker = false })
            }
        }
    }

    private func archiveSubtitle(_ archive: MapArchive) -> String {
        if let error = archive.headerError { return "\(archive.sizeDescription) · \(error)" }
        let detail = archive.header.map {
            String(format: NSLocalizedString("map.zoom_range", comment: ""), String($0.minZoom), String($0.maxZoom))
        } ?? NSLocalizedString("map.pmtiles_v3", comment: "")
        return "\(archive.sizeDescription) · \(detail)"
    }
}
