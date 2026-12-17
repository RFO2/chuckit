// RFO2 — FullDiskAccess.swift
// RFO2 — Full Disk Access status detection, Settings deep-links and streamlined onboarding.
// RFO2 — Detection only probes files readable with Full Disk Access and silently denied
// RFO2 — without it, so checking never raises a macOS prompt. Only the user can grant access.

import AppKit
import Combine
import SwiftUI

enum FullDiskAccess {
    static let skippedKey = "fullDiskAccessOnboardingSkipped"
    /// RFO2 — Set when chuckit relaunched itself to pick up a fresh grant, so it never loops.
    static let relaunchedKey = "fullDiskAccessRelaunched"
    static let showNotification = Notification.Name("chuckitShowFullDiskAccess")
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
    static let automationURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!
    static let appManagementURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!
    static let privacyRootURL = URL(string: "x-apple.systempreferences:com.apple.preference.security")!

    /// RFO2 — True when protected stores are readable. Uses open(), which fails quietly
    /// RFO2 — with EPERM when access is off; these locations never show a prompt.
    static var isGranted: Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let tccCandidates = [
            home.appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db").path,
            "/Library/Application Support/com.apple.TCC/TCC.db"
        ]
        for tcc in tccCandidates {
            if let handle = FileHandle(forReadingAtPath: tcc) {
                try? handle.close()
                return true
            }
        }
        let safari = home.appendingPathComponent("Library/Safari").path
        return (try? FileManager.default.contentsOfDirectory(atPath: safari)) != nil
    }

    /// RFO2 — Onboarding is due before a scan when access is off and the user hasn't chosen "Not now".
    static var needsOnboarding: Bool {
        !isGranted && !UserDefaults.standard.bool(forKey: skippedKey)
    }

    /// RFO2 — Record the scan mode: without access, prompt-prone folders are skipped.
    static func prepareScan() {
        UserDefaults.standard.set(!isGranted, forKey: PrivacyGuard.defaultsKey)
    }

    /// RFO2 — macOS often applies a new grant only to a fresh process.
    static func relaunch() {
        UserDefaults.standard.set(true, forKey: relaunchedKey)
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 0.7; /usr/bin/open \"$0\"", Bundle.main.bundleURL.path]
        try? task.run()
        NSApp.terminate(nil)
    }
}

/// RFO2 — Streamlined Full Disk Access sheet with live permission polling and direct System Settings link.
struct FullDiskAccessOnboarding: View {
    /// RFO2 — Called with true when access is confirmed, false for "Not now".
    var onResolved: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openedSettings = false
    @State private var granted = FullDiskAccess.isGranted
    @State private var lidOpen: Double = 0
    @State private var checkShown = false
    @State private var resolved = false
    @State private var relaunching = false
    @State private var relaunchTask: Task<Void, Never>?
    /// RFO2 — After a self-relaunch that still found no access, offer help instead of relaunching again.
    @State private var alreadyRelaunched = UserDefaults.standard.bool(forKey: FullDiskAccess.relaunchedKey)
    private let poll = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: ChuckSpace.l) {
            // Hero visual
            VStack(spacing: ChuckSpace.s) {
                ZStack {
                    Circle()
                        .fill(checkShown ? ChuckItPalette.successGreenSoft : ChuckItPalette.mascotBlueSoft)
                        .frame(width: 96, height: 96)
                    // RFO2 — Show Chuck the App Muncher in the Full Disk Access sheet instead of legacy bin art.
                    ChuckMonsterFigure(
                        pose: checkShown ? .victory : (lidOpen > 0.25 ? .gobbleOpen : .idle),
                        size: 76
                    )
                        .opacity(checkShown ? 0.2 : 1)
                    if checkShown {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 46))
                            .foregroundColor(ChuckItPalette.successGreen)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                    }
                }
                .frame(height: 98)

                if openedSettings && !checkShown && !relaunching {
                    ChuckBadge(
                        text: "Waiting for macOS permission…",
                        icon: "arrow.triangle.2.circlepath",
                        tint: ChuckItPalette.mascotBlue,
                        background: ChuckItPalette.mascotBlueSoft
                    )
                    .transition(.opacity)
                } else if checkShown {
                    ChuckBadge(
                        text: "Full Disk Access Active",
                        icon: "checkmark.shield.fill",
                        tint: ChuckItPalette.successGreen,
                        background: ChuckItPalette.successGreenSoft
                    )
                    .transition(.opacity)
                }
            }

            // Copy
            VStack(spacing: ChuckSpace.xs) {
                Text(headlineText)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundColor(ChuckItPalette.inkPrimary)
                    .contentTransition(.opacity)
                Text(subtitleText)
                    .font(.subheadline)
                    .foregroundColor(ChuckItPalette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }

            if relaunching {
                HStack(spacing: ChuckSpace.xs) {
                    ProgressView().controlSize(.small)
                    Text("Applying permission…")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                }
                .padding(.vertical, ChuckSpace.s)
            } else if !checkShown {
                // Crisp 3-step Apple/Google card
                VStack(alignment: .leading, spacing: 12) {
                    stepRow(1, "Open **Full Disk Access** in System Settings.")
                    stepRow(2, "Switch on **AppMuncher** in the list. Not listed? Drag the icon below into Settings or click **+**.")
                    stepRow(3, "Return here — AppMuncher detects access automatically.")

                    Divider().overlay(ChuckItPalette.hairline)

                    HStack(spacing: ChuckSpace.s) {
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 36, height: 36)
                            .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
                            .onDrag { NSItemProvider(contentsOf: Bundle.main.bundleURL) ?? NSItemProvider() }
                            .help("Drag AppMuncher into the Full Disk Access list")

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Drag this icon into Settings")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(ChuckItPalette.inkPrimary)
                            Text(Bundle.main.bundleURL.lastPathComponent)
                                .font(.caption2)
                                .foregroundColor(ChuckItPalette.inkTertiary)
                        }
                        Spacer(minLength: 0)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                        } label: {
                            Label("Reveal", systemImage: "folder")
                        }
                        .buttonStyle(ChuckPillButtonStyle(variant: .subtle, compact: true))
                    }
                }
                .glassCard(padding: ChuckSpace.m)
                .transition(.opacity)

                // Actions
                VStack(spacing: ChuckSpace.s) {
                    Button {
                        openedSettings = NSWorkspace.shared.open(FullDiskAccess.settingsURL)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.open.fill")
                            Text(openedSettings ? "Open Settings Again" : "Open Full Disk Access Settings")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed))
                    .keyboardShortcut(.defaultAction)

                    HStack(spacing: ChuckSpace.m) {
                        if openedSettings {
                            Button("Switched on? Relaunch") {
                                relaunchTask?.cancel()
                                FullDiskAccess.relaunch()
                            }
                            .buttonStyle(.link)
                            .font(.caption.weight(.medium))
                        }

                        Button("Not now") {
                            relaunchTask?.cancel()
                            UserDefaults.standard.set(true, forKey: FullDiskAccess.skippedKey)
                            UserDefaults.standard.set(false, forKey: FullDiskAccess.relaunchedKey)
                            finish(false)
                        }
                        .buttonStyle(.plain)
                        .font(.subheadline)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                        .keyboardShortcut(.cancelAction)
                    }
                    .padding(.top, 2)

                    Text("Read-only scan access. Nothing is moved until you review and confirm.")
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding(ChuckSpace.xl)
        .frame(width: 460)
        .background(ChuckItPalette.surround)
        .preferredColorScheme(ChuckTheme.current.colorScheme)
        .animation(reduceMotion ? ChuckMotion.fade : ChuckMotion.screen, value: openedSettings)
        .onReceive(poll) { _ in recheck() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            recheck()
            // RFO2 — Back from Settings and still not detected: macOS often requires a fresh
            // RFO2 — process. Relaunch once, cancellably, never looping or racing dismissal.
            guard openedSettings, !resolved, !alreadyRelaunched, !FullDiskAccess.isGranted else { return }
            relaunchTask?.cancel()
            withAnimation(ChuckMotion.fade) { relaunching = true }
            relaunchTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled, !resolved, !FullDiskAccess.isGranted else {
                    withAnimation(ChuckMotion.fade) { relaunching = false }
                    return
                }
                FullDiskAccess.relaunch()
            }
        }
        .onAppear {
            if granted { celebrate() }
        }
        .onDisappear {
            relaunchTask?.cancel()
        }
    }

    private var headlineText: String {
        if checkShown { return "You're all set." }
        if relaunching { return "Reopening AppMuncher…" }
        if alreadyRelaunched { return "Permission still off." }
        return "Find every leftover cleanly."
    }

    private var subtitleText: String {
        if checkShown { return "Full Disk Access is active. AppMuncher can now inspect protected app containers and preferences." }
        if relaunching { return "macOS applies Full Disk Access when an app reopens. One moment." }
        if alreadyRelaunched { return "AppMuncher reopened, but macOS hasn't granted access yet. Verify AppMuncher is switched on in System Settings, then return here." }
        return "Leftovers hide in protected containers and system caches. Granting Full Disk Access once lets AppMuncher scan thoroughly without repeated macOS prompts."
    }

    private func stepRow(_ number: Int, _ markdown: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(ChuckItPalette.mascotBlue)
                .frame(width: 20, height: 20)
                .background(ChuckItPalette.mascotBlueSoft, in: Circle())
            Text(.init(markdown))
                .font(.caption)
                .foregroundColor(ChuckItPalette.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func recheck() {
        guard !resolved, FullDiskAccess.isGranted else { return }
        relaunchTask?.cancel()
        relaunching = false
        granted = true
        celebrate()
    }

    /// RFO2 — Lid pops, check springs in, then the sheet steps aside.
    private func celebrate() {
        guard !resolved else { return }
        resolved = true
        relaunchTask?.cancel()
        UserDefaults.standard.set(false, forKey: FullDiskAccess.skippedKey)
        UserDefaults.standard.set(false, forKey: FullDiskAccess.relaunchedKey)
        ChuckMotion.tap()
        if reduceMotion {
            withAnimation(ChuckMotion.fade) { checkShown = true }
        } else {
            withAnimation(ChuckMotion.lidOpen) { lidOpen = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                withAnimation(ChuckMotion.lidSnap) { lidOpen = 0; checkShown = true }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15) { onResolved(true) }
    }

    private func finish(_ value: Bool) {
        guard !resolved else { return }
        resolved = true
        relaunchTask?.cancel()
        onResolved(value)
    }
}
