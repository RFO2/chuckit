// RFO2 — FullDiskAccessSetup.swift
// RFO2 — Explains macOS removal permissions when a Trash move is refused by macOS.
// RFO2 — Opens the exact System Settings privacy pane; never requests or touches passwords.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

/// RFO2 — A failed Trash operation does not reveal which privacy switch is disabled.
// RFO2 — Access to read app data and permission to move an application are different
// RFO2 — decisions. The instructions distinguish app management from Finder automation.
struct RemovalPermissionSetup: View {
    let forApplication: Bool
    var forFinder = false
    @Environment(\.dismiss) private var dismiss

    private var targetPaneURL: URL {
        if forFinder { return FullDiskAccess.automationURL }
        if forApplication { return FullDiskAccess.appManagementURL }
        return FullDiskAccess.settingsURL
    }

    private var openPaneLabel: String {
        if forFinder { return "Open Automation Settings" }
        if forApplication { return "Open App Management Settings" }
        return "Open Full Disk Access Settings"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ChuckSpace.m) {
            HStack(spacing: ChuckSpace.s) {
                Image(systemName: "hand.raised.shield.fill")
                    .font(.system(size: 24))
                    .foregroundColor(ChuckItPalette.warningAmber)
                    .frame(width: 44, height: 44)
                    .background(ChuckItPalette.warningAmberSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Check removal permissions")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                    Text("macOS can require a separate permission to move protected apps or data.")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                if forFinder {
                    stepRow(1, "Open **System Settings → Privacy & Security → Automation**, expand **AppMuncher**, and enable **Finder**.")
                    stepRow(2, "Finder moves only your reviewed items to Trash and handles any administrator prompt directly.")
                } else if forApplication {
                    stepRow(1, "Open **System Settings → Privacy & Security → App Management**, add this copy of **AppMuncher** with **+**, and enable it.")
                    stepRow(2, "If the app belongs to another Mac user, click **Show in Finder** on the results screen and move it to Trash directly.")
                } else {
                    stepRow(1, "Check **System Settings → Privacy & Security → Full Disk Access** for this copy of **AppMuncher**.")
                    stepRow(2, "A locked file or item owned by another user can also be blocked — inspect it in Finder.")
                }
                stepRow(3, "Quit and reopen **AppMuncher** after changing a permission, then try again. macOS system files stay protected.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: ChuckSpace.m)

            HStack(spacing: ChuckSpace.s) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                } label: {
                    Label("Reveal this copy of AppMuncher", systemImage: "folder")
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .subtle, compact: true))
                Spacer()
            }

            Text("Current app: \(Bundle.main.bundleURL.path)")
                .font(.caption2)
                .foregroundColor(ChuckItPalette.inkTertiary)
                .textSelection(.enabled)
                .lineLimit(2)

            HStack {
                Button("Close") { dismiss() }
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite, compact: true))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(openPaneLabel) {
                    if !NSWorkspace.shared.open(targetPaneURL) {
                        NSWorkspace.shared.open(FullDiskAccess.privacyRootURL)
                    }
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed, compact: true))
                .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(ChuckSpace.l)
        .frame(width: 490)
        .background(ChuckItPalette.surround)
        .preferredColorScheme(ChuckTheme.current.colorScheme)
    }

    private func stepRow(_ number: Int, _ markdown: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(ChuckItPalette.warningAmber)
                .frame(width: 20, height: 20)
                .background(ChuckItPalette.warningAmberSoft, in: Circle())
            Text(.init(markdown))
                .font(.callout)
                .foregroundColor(ChuckItPalette.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
