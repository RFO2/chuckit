// RFO2 — ChuckItApp.swift
// RFO2 — The SwiftUI application entry point.
// RFO2 — Creates the main window, sets its bundled icon, exposes menu shortcuts
// RFO2 — and accepts the widget open URL. All investigation lives in ContentView.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

@main
struct ChuckItApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    // RFO2 — Reassert the bundled icon when macOS retains an older Dock tile.
                    if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
                       let icon = NSImage(contentsOf: iconURL) {
                        NSApplication.shared.applicationIconImage = icon
                    }
                }
                // RFO2 — The widget sends chuckit://open only to bring the app forward.
                // RFO2 — A deep link never selects files or triggers an uninstall.
                .onOpenURL { url in
                    guard url.scheme == "chuckit", url.host == "open" else { return }
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .commands {
            CommandGroup(after: .appSettings) {
                Button("Full Disk Access…") {
                    NotificationCenter.default.post(name: FullDiskAccess.showNotification, object: nil)
                }
                LidSoundToggle()
            }
            CommandGroup(replacing: .newItem) {
                Button("Installed Applications…") {
                    NotificationCenter.default.post(name: DropView.installedAppsNotification, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Browse Application…") {
                    NotificationCenter.default.post(name: DropView.browseNotification, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("View Chuck History…") {
                    NotificationCenter.default.post(name: ContentView.showHistoryNotification, object: nil)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
    }
}

/// RFO2 — App menu › Lid Sound. On by default; stored in UserDefaults.
private struct LidSoundToggle: View {
    @AppStorage(ChuckMotion.soundDefaultsKey) private var enabled = true
    var body: some View { Toggle("Lid Sound", isOn: $enabled) }
}
