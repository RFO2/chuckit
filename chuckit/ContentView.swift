// RFO2 — ContentView.swift
// RFO2 — Owns the application workflow and screen transitions.
// RFO2 — Views communicate through callbacks; services perform inspection, scanning
// RFO2 — and Trash work. Phase keeps the state needed by the currently visible screen.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import Combine
import SwiftUI

/// RFO2 — Where the user is in the story.
private enum Phase {
    case drop
    case scanning(AppTarget, ScanScope)
    case review(ScanResult, ScanScope)
    case deleting(target: AppTarget, progress: DeleteProgressBridge)
    case done(target: AppTarget, trashed: [RelatedFile], failed: [DeletionService.Failure], trashedBytes: Int64, notices: [String], restorable: [URL: URL], restorableIdentities: [URL: DeletionService.FileIdentity])
}

private extension Phase {
    /// RFO2 — Identity for screen transitions.
    var key: Int {
        switch self {
        case .drop: 0
        case .scanning: 1
        case .review: 2
        case .deleting: 3
        case .done: 4
        }
    }
}

/// RFO2 — A tiny bridge so the detached deletion engine can report progress and victory beats.
@MainActor
final class DeleteProgressBridge: ObservableObject {
    @Published var value: Double = 0
    @Published var status: String = "Preparing selected items…"
    @Published var startedAt: Date = Date()
    @Published var workCompletedAt: Date? = nil
    @Published var isVictory: Bool = false
    @Published var victoryHeadline: String? = nil
    @Published var victorySubline: String? = nil

    func set(_ newValue: Double, status newStatus: String? = nil) {
        value = newValue
        if let newStatus { status = newStatus }
    }

    func markWorkCompleted() {
        value = 1.0
        if workCompletedAt == nil { workCompletedAt = Date() }
    }

    func celebrateComplete(appName: String, itemCount: Int) {
        value = 1.0
        isVictory = true
        victoryHeadline = "COMPLETE!!!"
        victorySubline = "WINNER! \(itemCount) \(itemCount == 1 ? "item" : "items") moved cleanly to Trash"
        status = "\(appName) munched cleanly!"
    }
}

/// RFO2 — Tracks cinematic 120Hz scan completion and the green ALL FOUND! victory beat.
@MainActor
final class ScanStageState: ObservableObject {
    @Published var startedAt: Date = Date()
    @Published var workCompletedAt: Date? = nil
    @Published var isVictory: Bool = false
    @Published var victoryHeadline: String? = nil
    @Published var victorySubline: String? = nil
    var onSkipCelebration: (() -> Void)? = nil

    func reset() {
        startedAt = Date()
        workCompletedAt = nil
        isVictory = false
        victoryHeadline = nil
        victorySubline = nil
        onSkipCelebration = nil
    }

    func markWorkCompleted() {
        if workCompletedAt == nil { workCompletedAt = Date() }
    }

    func celebrateFound(itemCount: Int) {
        isVictory = true
        victoryHeadline = "ALL FOUND!"
        victorySubline = "Here’s what we found — \(itemCount) \(itemCount == 1 ? "item" : "items") ready to review"
    }
}

struct ContentView: View {
    static let showHistoryNotification = Notification.Name("chuckitShowHistory")

    @State private var phase: Phase = .drop
    @State private var appQueue: [URL] = []
    @State private var activeScope: ScanScope = .appData
    @State private var invalidAppMessage: String?
    @State private var investigation: Task<Void, Never>?
    @State private var showingAccessFromMenu = false
    @State private var showingHistory = false
    @AppStorage(ChuckTheme.defaultsKey) private var themeRaw = ChuckTheme.classicStudio.rawValue
    @StateObject private var scanner = RelatedFileScanner()
    // RFO2 — Coordinates smooth 120Hz scan pacing and the green ALL FOUND! victory banner.
    @StateObject private var scanStage = ScanStageState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var activeTheme: ChuckTheme { ChuckTheme(rawValue: themeRaw) ?? .classicStudio }

    private var screenTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.985))
    }

    var body: some View {
        Group {
            switch phase {
            case .drop:
                DropView { appURLs, scope in
                    enqueueAndInvestigate(appURLs, scope: scope)
                }

            case .scanning(let target, _):
                ScanProgressView(target: target, scanner: scanner, stage: scanStage) {
                    scanner.cancel()
                    investigation?.cancel()
                    scanStage.reset()
                    appQueue.removeAll()
                    phase = .drop
                }

            case .review(let result, let scope):
                ReviewView(
                    result: result,
                    queuedCount: appQueue.count,
                    onChuck: { selected in chuck(result: result, selected: selected) },
                    onBack: {
                        appQueue.removeAll()
                        phase = .drop
                    },
                    onRescan: { investigate(result.target.url, scope: scope) }
                )

            case .deleting(let target, let bridge):
                DeleteProgressView(target: target, bridge: bridge)

            case .done(let target, let trashed, let failed, let movedBytes, let notices, let restorable, let restorableIdentities):
                DoneView(
                    target: target,
                    trashed: trashed,
                    failed: failed,
                    trashedBytes: movedBytes,
                    notices: notices,
                    restorable: restorable,
                    restorableIdentities: restorableIdentities,
                    nextQueuedAppName: appQueue.first?.deletingPathExtension().lastPathComponent,
                    queuedCount: appQueue.count,
                    onNextQueued: { advanceQueue() },
                    onAgain: {
                        appQueue.removeAll()
                        phase = .drop
                    }
                )
            }
        }
        .transition(screenTransition)
        .animation(reduceMotion ? ChuckMotion.fade : ChuckMotion.screen, value: phase.key)
        .frame(minWidth: 560, idealWidth: 620, minHeight: 650, idealHeight: 700)
        .background(ChuckItPalette.surround)
        .background(WindowAppearanceSync(theme: activeTheme))
        .overlay {
            // RFO2 — Ambient Antigravity-style snowfall shown exclusively during Christmas week (Dec 20–26).
            ChristmasSnowOverlay()
        }
        .preferredColorScheme(activeTheme.colorScheme)
        .id(themeRaw)
        .alert("Cannot uninstall this item", isPresented: Binding(get: { invalidAppMessage != nil }, set: { if !$0 { invalidAppMessage = nil } })) {
            Button("OK") { invalidAppMessage = nil }
        } message: { Text(invalidAppMessage ?? "") }
        .toolbar {
            principalWordmarkItem
            ToolbarItem(placement: .automatic) {
                Menu {
                    ForEach(ChuckTheme.allCases) { theme in
                        Button {
                            themeRaw = theme.rawValue
                        } label: {
                            if activeTheme == theme {
                                Label(theme.rawValue, systemImage: "checkmark")
                            } else {
                                Text(theme.rawValue)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "paintbrush.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ChuckItPalette.inkSecondary)
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel("Switch AppMuncher theme")
                .help("Switch theme (\(activeTheme.rawValue))")
            }
        }
        .toolbarBackground(ChuckItPalette.titlebar, for: .windowToolbar)
        .toolbarColorScheme(activeTheme.colorScheme, for: .windowToolbar)
        .modifier(HideWindowTitleModifier())
        .sheet(isPresented: $showingAccessFromMenu) {
            FullDiskAccessOnboarding { _ in showingAccessFromMenu = false }
        }
        .sheet(isPresented: $showingHistory) {
            ChuckHistorySheet()
        }
        .onReceive(NotificationCenter.default.publisher(for: FullDiskAccess.showNotification)) { _ in
            showingAccessFromMenu = true
        }
        .onReceive(NotificationCenter.default.publisher(for: Self.showHistoryNotification)) { _ in
            showingHistory = true
        }
        .onReceive(NotificationCenter.default.publisher(for: ChuckItAppDelegate.openAppsNotification)) { note in
            guard let urls = note.object as? [URL], !urls.isEmpty else { return }
            let allowed = urls.filter { InternalDrivePolicy.allows($0) }
            guard !allowed.isEmpty else {
                invalidAppMessage = "Choose an app on this Mac's internal startup drive. External drives and network volumes are excluded."
                return
            }
            enqueueAndInvestigate(allowed, scope: .appData)
        }
    }

    @ToolbarContentBuilder
    private var principalWordmarkItem: some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .principal) {
                ChuckItWordmark(size: 16, weight: .bold)
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .principal) {
                ChuckItWordmark(size: 16, weight: .bold)
            }
        }
    }

    private func enqueueAndInvestigate(_ urls: [URL], scope: ScanScope) {
        guard let first = urls.first else { return }
        activeScope = scope
        appQueue = Array(urls.dropFirst())
        investigate(first, scope: scope)
    }

    private func advanceQueue() {
        guard !appQueue.isEmpty else {
            phase = .drop
            return
        }
        let next = appQueue.removeFirst()
        investigate(next, scope: activeScope)
    }

    // MARK: - The story beats

    private func investigate(_ appURL: URL, scope: ScanScope) {
        guard let target = BundleInspector.inspect(appURL: appURL) else {
            invalidAppMessage = RemovalPolicy.rejectionReason(for: appURL)
                ?? Bundle(url: appURL).flatMap { ProtectedLocations.appRefusal(bundleIdentifier: $0.bundleIdentifier, url: appURL) }
                ?? "Select a valid .app bundle with an executable or bundle identifier."
            return
        }
        FullDiskAccess.prepareScan()
        let limited = PrivacyGuard.isActive
        scanStage.reset()
        phase = .scanning(target, scope)
        investigation?.cancel()
        investigation = Task { @MainActor in
            var result = await scanner.scan(target: target, scope: scope)
            if limited {
                result.limitedByFullDiskAccess = true
                result.warnings.insert("Full Disk Access is off, so protected app containers were skipped. Enable it to scan everywhere without prompts.", at: 0)
            }
            guard !Task.isCancelled else { return }

            // RFO2 — Let Detective Chuck complete a full lookout, binocular-sweep & pile-grab cycle while the
            // RFO2 — 120Hz arcade health bar fills smoothly into ALL FOUND! (skipped when Reduce Motion is on).
            if !reduceMotion {
                scanStage.markWorkCompleted()
                let elapsed = Date().timeIntervalSince(scanStage.startedAt)
                let fillWait = max(0.32, 3.20 - elapsed)
                try? await Task.sleep(for: .seconds(fillWait))
                guard !Task.isCancelled else { return }

                scanStage.celebrateFound(itemCount: result.files.count)
                ChuckMotion.victoryFanfare()
                ChuckMotion.victoryTap()

                var skipped = false
                scanStage.onSkipCelebration = {
                    skipped = true
                    phase = .review(result, scope)
                }
                try? await Task.sleep(for: .seconds(1.20))
                guard !Task.isCancelled, !skipped else { return }
                scanStage.onSkipCelebration = nil
            }
            phase = .review(result, scope)
        }
    }

    private func chuck(result: ScanResult, selected: [RelatedFile]) {
        let target = result.target
        let bridge = DeleteProgressBridge()
        phase = .deleting(target: target, progress: bridge)
        Task {
            let outcome = await DeletionService.chuck(
                selected,
                target: target,
                progress: { value in
                    let statusText: String
                    if value < 0.2 {
                        statusText = "Checking running processes for \(target.name)…"
                    } else if value < 0.7 {
                        statusText = "Moving reviewed leftovers to Trash…"
                    } else if value < 1.0 {
                        statusText = "Moving \(target.name) to Trash…"
                    } else {
                        statusText = "Verifying Trash receipts…"
                    }
                    Task { await bridge.set(value, status: statusText) }
                },
                confirmForceQuit: { names in
                    let alert = NSAlert()
                    alert.messageText = "\(names.joined(separator: ", ")) is still running."
                    alert.informativeText = "It didn't quit within 10 seconds. Force quitting discards any unsaved changes."
                    alert.addButton(withTitle: "Force Quit")
                    alert.addButton(withTitle: "Cancel")
                    return alert.runModal() == .alertFirstButtonReturn
                }
            )
            let movedBytes = outcome.trashed.reduce(0) { $0 + $1.sizeBytes }

            // RFO2 — Celebrate clean sweeps with big-eyed munching beats & the green COMPLETE!!! victory banner.
            // RFO2 — Partial failures skip victory celebration and go straight to honest failure details.
            let cleanSweep = outcome.failed.isEmpty && !outcome.trashed.isEmpty
            if !reduceMotion && cleanSweep {
                await MainActor.run { bridge.markWorkCompleted() }
                let elapsed = await MainActor.run { Date().timeIntervalSince(bridge.startedAt) }
                let fillWait = max(0.32, 2.15 - elapsed)
                try? await Task.sleep(for: .seconds(fillWait))

                await MainActor.run {
                    bridge.celebrateComplete(appName: target.name, itemCount: outcome.trashed.count)
                    ChuckMotion.munchVictory()
                    ChuckMotion.victoryTap()
                }
                try? await Task.sleep(for: .seconds(1.30))
            }

            await MainActor.run {
                phase = .done(
                    target: target,
                    trashed: outcome.trashed,
                    failed: outcome.failed,
                    trashedBytes: movedBytes,
                    notices: outcome.notices,
                    restorable: outcome.restorable,
                    restorableIdentities: outcome.restorableIdentities
                )
            }
        }
    }
}

// MARK: - The scanning room

/// RFO2 — Computes a continuous 120Hz cinematic health-bar charge from start time, live progress,
/// RFO2 — and completion timestamp so the bar glides smoothly without staircase jumps.
private func cinematicHealthProgress(
    now: Date,
    startedAt: Date,
    completedAt: Date?,
    realProgress: Double,
    minDuration: TimeInterval,
    isVictory: Bool
) -> Double {
    if isVictory { return 1.0 }
    let elapsed = max(0, now.timeIntervalSince(startedAt))
    let creep: (TimeInterval) -> Double = { t in
        0.88 * (1.0 - exp(-t / 1.15))
    }
    if let doneAt = completedAt {
        let doneElapsed = max(0, doneAt.timeIntervalSince(startedAt))
        let baseAtDone = min(0.92, max(creep(doneElapsed), realProgress * 0.92))
        let finishAt = max(doneAt.addingTimeInterval(0.32), startedAt.addingTimeInterval(minDuration))
        let span = max(0.05, finishAt.timeIntervalSince(doneAt))
        let frac = max(0, min(1, now.timeIntervalSince(doneAt) / span))
        let eased = 1.0 - pow(1.0 - frac, 3)
        return min(1.0, baseAtDone + (1.0 - baseAtDone) * eased)
    }
    return min(0.92, max(0.04, max(creep(elapsed), realProgress * 0.92)))
}

private struct ScanProgressView: View {
    let target: AppTarget
    @ObservedObject var scanner: RelatedFileScanner
    @ObservedObject var stage: ScanStageState
    var onCancel: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: ChuckSpace.l) {
            Spacer()

            VStack(spacing: ChuckSpace.m) {
                ChuckItSearchingCan(
                    mode: .scanning,
                    targetIcon: BundleInspector.icon(for: target.url),
                    foundCount: scanner.foundCount,
                    progress: scanner.progress,
                    isVictory: stage.isVictory,
                    victoryHeadline: stage.victoryHeadline,
                    victorySubline: stage.victorySubline
                )

                HStack(spacing: 10) {
                    Image(nsImage: BundleInspector.icon(for: target.url))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 28, height: 28)
                        .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
                    Text(stage.isVictory ? "Here’s what we found for \(target.name)!" : "Investigating \(target.name)…")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(stage.isVictory ? ChuckItPalette.successGreen : ChuckItPalette.inkPrimary)
                }

                VStack(spacing: 12) {
                    TimelineView(.animation(paused: reduceMotion)) { context in
                        let displayValue = reduceMotion
                            ? scanner.progress
                            : cinematicHealthProgress(
                                now: context.date,
                                startedAt: stage.startedAt,
                                completedAt: stage.workCompletedAt,
                                realProgress: scanner.progress,
                                minDuration: 3.20,
                                isVictory: stage.isVictory
                            )
                        ChuckArcadeHealthBar(
                            progress: displayValue,
                            mode: .scanning,
                            isVictory: stage.isVictory,
                            rightBadge: stage.isVictory ? "READY" : nil
                        )
                    }

                    HStack(spacing: 8) {
                        ChuckBadge(
                            text: stage.isVictory ? "Scan complete" : scanner.currentDrawer,
                            icon: stage.isVictory ? "checkmark.circle.fill" : "folder.fill",
                            tint: stage.isVictory ? ChuckItPalette.successGreen : ChuckItPalette.mascotBlue,
                            background: stage.isVictory ? ChuckItPalette.successGreenSoft : ChuckItPalette.mascotBlueSoft
                        )
                        ChuckBadge(
                            text: "\(scanner.foundCount) \(scanner.foundCount == 1 ? "item" : "items")",
                            tint: ChuckItPalette.inkSecondary,
                            background: ChuckItPalette.surfaceMuted
                        )
                        if scanner.foundBytes > 0 {
                            ChuckBadge(
                                text: ByteCountFormatter.string(fromByteCount: scanner.foundBytes, countStyle: .file),
                                tint: ChuckItPalette.inkSecondary,
                                background: ChuckItPalette.surfaceMuted
                            )
                        }
                    }

                    Text(stage.isVictory ? "Opening review list…" : scanner.statusMessage)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                        .frame(maxWidth: 360)
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .glassCard(padding: 0, cornerRadius: 24)

            if stage.isVictory {
                Button("See What We Found →") {
                    stage.onSkipCelebration?()
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .primaryBlue, compact: true))
            } else {
                Button("Cancel Scan", action: onCancel)
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite, compact: true))
                    .keyboardShortcut(.cancelAction)
            }

            Spacer()
        }
        .padding(ChuckSpace.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Moving to Trash

private struct DeleteProgressView: View {
    let target: AppTarget
    @ObservedObject var bridge: DeleteProgressBridge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: ChuckSpace.l) {
            Spacer()

            VStack(spacing: ChuckSpace.m) {
                ChuckItSearchingCan(
                    mode: .trashing,
                    targetIcon: BundleInspector.icon(for: target.url),
                    progress: bridge.value,
                    isVictory: bridge.isVictory,
                    victoryHeadline: bridge.victoryHeadline,
                    victorySubline: bridge.victorySubline
                )

                HStack(spacing: 10) {
                    Image(nsImage: BundleInspector.icon(for: target.url))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 28, height: 28)
                        .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
                    Text(bridge.isVictory ? "\(target.name) Munched!" : "Moving \(target.name) to Trash…")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(bridge.isVictory ? ChuckItPalette.successGreen : ChuckItPalette.inkPrimary)
                }

                VStack(spacing: 10) {
                    TimelineView(.animation(paused: reduceMotion)) { context in
                        let displayValue = reduceMotion
                            ? bridge.value
                            : cinematicHealthProgress(
                                now: context.date,
                                startedAt: bridge.startedAt,
                                completedAt: bridge.workCompletedAt,
                                realProgress: bridge.value,
                                minDuration: 2.15,
                                isVictory: bridge.isVictory
                            )
                        ChuckArcadeHealthBar(
                            progress: displayValue,
                            mode: .trashing,
                            isVictory: bridge.isVictory,
                            rightBadge: bridge.isVictory ? "WINNER!" : nil
                        )
                    }

                    Text(bridge.status)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(bridge.isVictory ? ChuckItPalette.successGreen : ChuckItPalette.inkSecondary)

                    if !bridge.isVictory {
                        Text("macOS may ask for an administrator password for protected items.")
                            .font(.caption2)
                            .foregroundColor(ChuckItPalette.inkTertiary)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .glassCard(padding: 0, cornerRadius: 24)

            Spacer()
        }
        .padding(ChuckSpace.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - The aftermath

private struct DoneView: View {
    let target: AppTarget
    let trashed: [RelatedFile]
    let failed: [DeletionService.Failure]
    let trashedBytes: Int64
    let notices: [String]
    let restorable: [URL: URL]
    // RFO2: Verified Trash-destination identities forwarded to Undo.
    let restorableIdentities: [URL: DeletionService.FileIdentity]
    var nextQueuedAppName: String? = nil
    var queuedCount: Int = 0
    var onNextQueued: (() -> Void)? = nil
    let onAgain: () -> Void

    @State private var showingPermissionHelp = false
    @State private var showMovedItems = false
    @State private var undoMessage: String?
    @State private var undoFailures: [(url: URL, reason: String)] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownBytes: Double = 0
    @State private var wobble = 0
    @State private var puff = 0
    @State private var lidOpen: Double = 0
    @State private var undoIcon: NSImage?
    @State private var iconOut = false

    private var trashedCount: Int { trashed.count }

    private var trashedAppURL: URL? {
        restorable.first { $0.key.pathExtension.lowercased() == "app" }?.value
    }

    private var can: some View {
        let donePose: ChuckMonsterPose = lidOpen > 0.25
            ? .gobbleOpen
            : ((failed.isEmpty && trashedCount > 0) ? .victory : .idle)
        return ChuckMonsterFigure(pose: donePose, size: 96)
            .keyframeAnimator(initialValue: 0.0, trigger: wobble) { content, angle in
                content.rotationEffect(.degrees(angle), anchor: .bottom)
            } keyframes: { _ in
                SpringKeyframe(-6, duration: 0.12, spring: .snappy)
                SpringKeyframe(4.5, duration: 0.14, spring: .snappy)
                SpringKeyframe(-2.5, duration: 0.14, spring: .snappy)
                SpringKeyframe(0, duration: 0.3, spring: .smooth)
            }
            .overlay(alignment: .top) { DustPuffs(trigger: puff).offset(y: 12) }
            .overlay(alignment: .top) {
                if let undoIcon {
                    FlyingAppIcon(image: undoIcon)
                        .scaleEffect(iconOut ? 0.75 : 0.2)
                        .offset(y: iconOut ? -54 : 18)
                        .opacity(iconOut ? 1 : 0)
                }
            }
            .padding(.top, 4)
    }

    private func undo() {
        undoIcon = trashedAppURL.map { NSWorkspace.shared.icon(forFile: $0.path) }
        let result = DeletionService.restore(restorable, expectedIdentities: restorableIdentities)
        let finish = {
            undoFailures = result.failed
            undoMessage = "\(result.restored.count) of \(restorable.count) items restored to their original locations." + (result.failed.isEmpty ? "" : " These couldn't be restored:")
        }
        guard !reduceMotion else { withAnimation(ChuckMotion.fade, finish); undoIcon = nil; return }
        ChuckMotion.tap()
        withAnimation(ChuckMotion.lidOpen) { lidOpen = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.spring(duration: 0.5, bounce: 0.28)) { iconOut = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(ChuckMotion.lidSnap) { lidOpen = 0 }
            ChuckMotion.thunk()
            withAnimation(ChuckMotion.screen, finish)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(ChuckMotion.fade) { iconOut = false }
        }
    }

    private var needsPermissionHelp: Bool { failed.contains { $0.permissionHelp != nil } }
    private var needsFinderAuthorization: Bool { failed.contains { $0.permissionHelp == .finderAutomation } }
    private var hasBlockedApplication: Bool { failed.contains { $0.permissionHelp == .application } }

    var body: some View {
        ScrollView {
            VStack(spacing: ChuckSpace.m) {
                // Hero Receipt Card
                VStack(spacing: ChuckSpace.s) {
                    can

                    // RFO2 — Radiant green COMPLETE!!! winner banner on clean sweeps.
                    if failed.isEmpty && trashedCount > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 13, weight: .black))
                            Text("COMPLETE!!!")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .tracking(1.2)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.08, green: 0.78, blue: 0.40),
                                        Color(red: 0.05, green: 0.60, blue: 0.30)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                        .shadow(color: ChuckItPalette.successGreen.opacity(0.38), radius: 10, y: 3)
                    }

                    VStack(spacing: 3) {
                        RollingBytes(bytes: shownBytes)
                        Text("moved to Trash")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(ChuckItPalette.inkSecondary)
                    }
                    .accessibilityElement(children: .combine)

                    HStack(spacing: 7) {
                        Image(systemName: failed.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(failed.isEmpty ? ChuckItPalette.successGreen : ChuckItPalette.warningAmber)
                        Text(failed.isEmpty ? "\(target.name) moved cleanly to Trash." : "\(target.name) didn't go quietly.")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(ChuckItPalette.inkPrimary)
                    }
                    .padding(.top, 2)

                    Text("\(trashedCount) \(trashedCount == 1 ? "item" : "items") moved to recoverable Trash. Empty Trash in the Dock when you're ready to reclaim disk space.")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if !trashed.isEmpty {
                        Divider().overlay(ChuckItPalette.hairline).padding(.vertical, 4)
                        DisclosureGroup(isExpanded: $showMovedItems) {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(trashed) { item in
                                    HStack(spacing: 8) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption2)
                                            .foregroundColor(ChuckItPalette.successGreen)
                                        Text(item.displayName)
                                            .font(.caption.weight(.medium))
                                            .foregroundColor(ChuckItPalette.inkPrimary)
                                            .lineLimit(1)
                                        ChuckBadge(
                                            text: item.locationDescription,
                                            tint: ChuckItPalette.inkSecondary,
                                            background: ChuckItPalette.surfaceMuted
                                        )
                                        Spacer()
                                        Text(item.formattedSize)
                                            .font(.caption2.monospacedDigit())
                                            .foregroundColor(ChuckItPalette.inkTertiary)
                                    }
                                }
                            }
                            .padding(.top, 6)
                        } label: {
                            Text("Receipt (\(trashedCount) \(trashedCount == 1 ? "item" : "items"))")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(ChuckItPalette.inkSecondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .glassCard(padding: ChuckSpace.l, cornerRadius: 22)

                // Permission Help Card (if needed)
                if needsPermissionHelp {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.raised.shield.fill")
                                .foregroundColor(ChuckItPalette.warningAmber)
                            Text("Check removal permissions")
                                .font(.subheadline.bold())
                                .foregroundColor(ChuckItPalette.inkPrimary)
                        }
                        Text(needsFinderAuthorization
                             ? "Allow AppMuncher to control Finder so Finder can move your reviewed items to Trash and handle administrator prompts."
                             : hasBlockedApplication
                                ? "Removing apps may require App Management permission or an administrator."
                                : "macOS denied a move. Check file permissions and access to the selected app data.")
                            .font(.caption)
                            .foregroundColor(ChuckItPalette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Open Permission Instructions…") { showingPermissionHelp = true }
                            .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed, compact: true))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: ChuckSpace.m)
                }

                // Failures Card
                if !failed.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Couldn't move to Trash (\(failed.count))")
                            .font(.caption.bold())
                            .foregroundColor(ChuckItPalette.brandRed)
                        ForEach(failed, id: \.file.id) { failure in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(failure.file.displayName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(ChuckItPalette.inkPrimary)
                                    Spacer()
                                    Button("Show in Finder") {
                                        NSWorkspace.shared.activateFileViewerSelecting([failure.file.url])
                                    }
                                    .buttonStyle(.link)
                                    .font(.caption2.weight(.medium))
                                }
                                Text(failure.file.url.path)
                                    .font(.caption2)
                                    .foregroundColor(ChuckItPalette.inkTertiary)
                                    .textSelection(.enabled)
                                Text(failure.reason)
                                    .font(.caption2)
                                    .foregroundColor(ChuckItPalette.inkSecondary)
                                    .textSelection(.enabled)
                            }
                            if failure.file.id != failed.last?.file.id {
                                Divider().overlay(ChuckItPalette.hairline)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: ChuckSpace.m)
                }

                // Non-blocking notices
                if !notices.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(notices, id: \.self) { notice in
                            Text("• " + notice)
                                .font(.caption2)
                                .foregroundColor(ChuckItPalette.inkSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: ChuckSpace.s)
                }

                // Undo result or actions
                if let undoMessage {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: undoFailures.isEmpty ? "arrow.uturn.backward.circle.fill" : "exclamationmark.circle.fill")
                                .foregroundColor(undoFailures.isEmpty ? ChuckItPalette.successGreen : ChuckItPalette.warningAmber)
                            Text(undoMessage)
                                .font(.caption.weight(.medium))
                                .foregroundColor(ChuckItPalette.inkPrimary)
                        }
                        ForEach(undoFailures, id: \.url) { failure in
                            Text("• \(failure.url.path): \(failure.reason)")
                                .font(.caption2)
                                .foregroundColor(ChuckItPalette.inkSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: ChuckSpace.s)
                }

                // Action buttons
                HStack(spacing: ChuckSpace.s) {
                    if undoMessage == nil && !restorable.isEmpty {
                        Button {
                            undo()
                        } label: {
                            Label("Undo Last Munch", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite))
                    }

                    Button {
                        let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
                        NSWorkspace.shared.open(trashURL)
                    } label: {
                        Label("Open Trash", systemImage: "trash")
                    }
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite))

                    if let nextName = nextQueuedAppName, let onNextQueued {
                        Button(action: onNextQueued) {
                            Label("Next: \(nextName)" + (queuedCount > 1 ? " (+\(queuedCount - 1))" : ""), systemImage: "arrow.right.circle.fill")
                        }
                        .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed))
                    } else {
                        Button(action: onAgain) {
                            Label("Munch Another App", systemImage: "plus")
                        }
                        .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed))
                    }
                }
                .padding(.top, ChuckSpace.xs)
            }
            .padding(.horizontal, ChuckSpace.l)
            .padding(.vertical, ChuckSpace.l)
        }
        .onAppear {
            // RFO2 — Avoid double chime when DeleteProgressView just played victoryFanfare on clean sweep.
            if trashedCount > 0 && (reduceMotion || !failed.isEmpty) { ChuckMotion.chime() }
            guard !reduceMotion else { shownBytes = Double(trashedBytes); return }
            withAnimation(ChuckMotion.roll.delay(0.15)) { shownBytes = Double(trashedBytes) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                guard trashedCount > 0 else { return }
                wobble += 1
                puff += 1
            }
        }
        .sheet(isPresented: $showingPermissionHelp) {
            RemovalPermissionSetup(forApplication: hasBlockedApplication, forFinder: needsFinderAuthorization)
        }
    }
}

// MARK: - Local Chuck History Viewer

private struct ChuckHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var logText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: ChuckSpace.m) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("AppMuncher History")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                    Text(ChuckHistory.logURL.path)
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(ChuckItPalette.inkSecondary)
                        .frame(width: 26, height: 26)
                        .background(ChuckItPalette.surfaceMuted, in: Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }

            Group {
                if logText.isEmpty {
                    VStack(spacing: ChuckSpace.xs) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 26))
                            .foregroundColor(ChuckItPalette.inkTertiary)
                        Text("No uninstall history recorded yet.")
                            .font(.subheadline)
                            .foregroundColor(ChuckItPalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        Text(logText)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(ChuckItPalette.inkPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(12)
                    }
                }
            }
            .frame(height: 320)
            .glassCard(padding: 0)

            HStack {
                Button {
                    if FileManager.default.fileExists(atPath: ChuckHistory.logURL.path) {
                        NSWorkspace.shared.activateFileViewerSelecting([ChuckHistory.logURL])
                    } else {
                        NSWorkspace.shared.open(ChuckHistory.logURL.deletingLastPathComponent())
                    }
                } label: {
                    Label("Reveal Log in Finder", systemImage: "folder")
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .subtle, compact: true))
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(ChuckPillButtonStyle(variant: .primaryBlue, compact: true))
            }
        }
        .padding(ChuckSpace.l)
        .frame(width: 540)
        .background(ChuckItPalette.surround)
        .preferredColorScheme(ChuckTheme.current.colorScheme)
        .onAppear {
            logText = (try? String(contentsOf: ChuckHistory.logURL, encoding: .utf8)) ?? ""
        }
    }
}

// RFO2 — Syncs native NSWindow appearance and titlebar chrome to the active ChuckTheme so dark themes never leave a light titlebar.
private struct WindowAppearanceSync: NSViewRepresentable {
    let theme: ChuckTheme

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(to: nsView.window) }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        window.appearance = NSAppearance(named: theme.isDark ? .darkAqua : .aqua)
        window.backgroundColor = NSColor(ChuckItPalette.titlebar)
        window.title = "AppMuncher"
    }
}

// RFO2 — Guard macOS 15+ window toolbar modifiers so macOS 14 deployment target compiles cleanly under Xcode 27 SDK.
private struct HideWindowTitleModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
                .toolbar(removing: .title)
        } else {
            content
        }
    }
}
