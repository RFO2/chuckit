// RFO2 — ChuckItApp.swift
// RFO2 — The SwiftUI application entry point.
// RFO2 — Creates the main window, sets its bundled icon, exposes menu shortcuts
// RFO2 — and accepts the widget open URL. All investigation lives in ContentView.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

final class ChuckItAppDelegate: NSObject, NSApplicationDelegate {
    static let openAppsNotification = Notification.Name("chuckitOpenDroppedApps")

    /// RFO2 — Supports dragging one or more .app bundles straight onto Chuckit's Dock icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        let apps = urls
            .map { (try? URL(resolvingAliasFileAt: $0)) ?? $0 }
            .filter { $0.isFileURL && $0.pathExtension.lowercased() == "app" }
        guard !apps.isEmpty else { return }
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: Self.openAppsNotification, object: apps)
    }
}

@main
struct ChuckItApp: App {
    @NSApplicationDelegateAdaptor(ChuckItAppDelegate.self) private var appDelegate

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
                QuickChuckToggle()
                SoundEffectsToggle()
                ThemeMenuPicker()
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

                Button("View AppMuncher History…") {
                    NotificationCenter.default.post(name: ContentView.showHistoryNotification, object: nil)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
    }
}

/// RFO2 — App menu › Sound Effects. On by default; stored in UserDefaults.
private struct SoundEffectsToggle: View {
    @AppStorage(ChuckMotion.soundDefaultsKey) private var enabled = true
    var body: some View { Toggle("Sound Effects", isOn: $enabled) }
}

/// RFO2 — App menu › Quick Chuck (1-click move to recoverable Trash).
private struct QuickChuckToggle: View {
    @AppStorage(ChuckMotion.quickChuckDefaultsKey) private var enabled = false
    var body: some View { Toggle("Quick Munch (Skip Extra Confirm)", isOn: $enabled) }
}

/// RFO2 — App menu › Theme submenu for switching AppMuncher's 4 studio finishes (Classic Studio light default).
private struct ThemeMenuPicker: View {
    @AppStorage(ChuckTheme.defaultsKey) private var selected = ChuckTheme.classicStudio.rawValue
    private var activeTheme: ChuckTheme { ChuckTheme(rawValue: selected) ?? .classicStudio }
    var body: some View {
        Menu("Theme") {
            ForEach(ChuckTheme.allCases) { theme in
                Button {
                    selected = theme.rawValue
                } label: {
                    if activeTheme == theme {
                        Label(theme.rawValue, systemImage: "checkmark")
                    } else {
                        Text(theme.rawValue)
                    }
                }
            }
        }
    }
}
