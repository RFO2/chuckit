// RFO2 — DropView.swift
// RFO2 — Accepts an application through drag-and-drop, the in-app Installed Apps picker,
// RFO2 — or the native macOS Browse panel. All entry paths reach requestInvestigation.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// RFO2 — The front door. Handles drag-and-drop, quick app picking, scope choice,
/// RFO2 — Full Disk Access readiness and hands the validated URL up to ContentView.
struct DropView: View {
    static let browseNotification = Notification.Name("chuckitBrowseApplication")
    static let installedAppsNotification = Notification.Name("chuckitShowInstalledApps")

    /// RFO2 — Called with one or more dropped .app URLs when everything checks out.
    var onAppsDropped: ([URL], ScanScope) -> Void

    @State private var isTargeted = false
    @State private var errorMessage: String?
    @State private var showingFullDiskAccessSetup = false
    @State private var showingOnboarding = false
    @State private var showingInstalledApps = false
    @State private var awaitingAccess: [URL] = []
    @State private var selectedScope: ScanScope = .appData
    @State private var pendingExpandedApps: [URL] = []
    @State private var confirmingExpandedSearch = false
    @State private var hasFullDiskAccess = FullDiskAccess.isGranted
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lidOpen: Double = 0
    @State private var hoverTilt: Double = 0
    @State private var isHoveringCard = false
    @State private var dropIcon: NSImage?
    @State private var iconFallen = false
    @State private var isChucking = false
    // RFO2 — Drives the alive 120Hz idle breath and chomp dust puff on app drop.
    @State private var idleStartedAt = Date()
    @State private var dropPuffTrigger = 0
    @State private var dropSquash = false
    @AppStorage("hasSeenFullDiskAccessSetup") private var hasSeenFullDiskAccessSetup = false

    var body: some View {
        VStack(spacing: ChuckSpace.l) {
            // Elevated Drop Canvas
            ZStack {
                let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                cardShape
                    .fill(isTargeted ? ChuckItPalette.dropTargeted : ChuckItPalette.dropArea)
                    .overlay {
                        cardShape.strokeBorder(
                            isTargeted ? ChuckItPalette.mascotBlue.opacity(0.75) : ChuckItPalette.hairline,
                            style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: isTargeted ? [8, 6] : [])
                        )
                    }
                    .shadow(
                        color: isTargeted ? ChuckItPalette.mascotBlue.opacity(0.22) : Color.black.opacity(ChuckTheme.current.isDark ? 0.30 : 0.05),
                        radius: isTargeted ? 24 : 18,
                        y: 6
                    )
                    .shadow(color: Color.black.opacity(0.03), radius: 2, y: 1)
                    .animation(ChuckMotion.hover, value: isTargeted)

                VStack(spacing: 14) {
                    // RFO2 — Interactive App Muncher mascot: actively looks around side-to-side, high and low
                    // RFO2 — with his hand over his eyes while waiting, opens wide on drag hover, and chomps on drop.
                    TimelineView(.animation(paused: reduceMotion || isTargeted || isChucking)) { context in
                        let t = max(0, context.date.timeIntervalSince(idleStartedAt))
                        let isLookoutActive = !reduceMotion && !isTargeted && !isChucking
                        let lookout = isLookoutActive
                            ? ChuckLookoutFrame.evaluate(elapsed: t)
                            : ChuckLookoutFrame(pose: .lookHighRight, offsetX: 0, offsetY: 0, tilt: 0, yaw: 0, pitch: 0, squashX: 1, squashY: 1)
                        let hoverNudge = (isHoveringCard && isLookoutActive) ? hoverTilt * 0.45 : 0
                        let effectiveTilt: Double = (isTargeted && !reduceMotion && !isChucking)
                            ? -4
                            : (isLookoutActive ? lookout.tilt + hoverNudge : 0)
                        let activePose: ChuckMonsterPose = dropSquash
                            ? .gobbleChomp
                            : ((isTargeted || (isChucking && lidOpen > 0.25))
                                ? .gobbleOpen
                                : (reduceMotion ? .lookHighRight : lookout.pose))
                        let activeOffsetX: CGFloat = isLookoutActive ? lookout.offsetX : 0
                        let activeOffsetY: CGFloat = isLookoutActive ? lookout.offsetY : 0
                        let shadowWidth: CGFloat = max(84, 102 + (isLookoutActive ? lookout.offsetY * 2.2 : 0))

                        ZStack(alignment: .bottom) {
                            Ellipse()
                                .fill(Color.black.opacity(ChuckTheme.current.isDark ? 0.36 : 0.11))
                                .frame(width: shadowWidth, height: 15)
                                .blur(radius: 5)
                                .offset(x: activeOffsetX * 0.85, y: 4)

                            ChuckMonsterFigure(
                                pose: activePose,
                                size: 152,
                                tilt: effectiveTilt,
                                yaw: isLookoutActive ? lookout.yaw : 0,
                                pitch: isLookoutActive ? lookout.pitch : 0,
                                squashX: dropSquash ? 1.15 : lookout.squashX,
                                squashY: dropSquash ? 0.86 : lookout.squashY,
                                mouthGlow: isTargeted ? ChuckItPalette.mascotBlue : (isChucking ? ChuckItPalette.brandRed : .clear),
                                mouthGlowStrength: activePose == .gobbleOpen ? 0.65 : 0
                            )
                            .offset(x: activeOffsetX, y: activeOffsetY)
                            .scaleEffect(isTargeted && !reduceMotion ? 1.07 : 1.0)
                            .animation(ChuckMotion.hover, value: isTargeted)
                            .animation(.spring(duration: 0.24, bounce: 0.48), value: dropSquash)
                            .overlay(alignment: .top) {
                                DustPuffs(trigger: dropPuffTrigger)
                                    .offset(y: 26)
                            }
                            .overlay(alignment: .top) {
                                if let dropIcon {
                                    FlyingAppIcon(image: dropIcon)
                                        .scaleEffect(iconFallen ? 0.18 : 1)
                                        .offset(y: iconFallen ? 32 : -58)
                                        .opacity(iconFallen ? 0 : 1)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 2)
                    .onChange(of: isTargeted) { _, targeted in
                        guard !isChucking, !reduceMotion else { return }
                        withAnimation(ChuckMotion.hover) { lidOpen = targeted ? 0.38 : 0 }
                    }

                    // Brand lockup
                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            ChuckItWordmark(size: 34, weight: .black)
                            if ChuckTheme.current == .appMuncher {
                                Text("APP MUNCHER")
                                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                                    .tracking(1.1)
                                    .foregroundColor(ChuckItPalette.mascotBlue)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(ChuckItPalette.mascotBlueSoft, in: Capsule())
                                    .overlay {
                                        Capsule().strokeBorder(ChuckItPalette.mascotBlue.opacity(0.32), lineWidth: 1)
                                    }
                            }
                        }

                        Text(isTargeted ? "Drop right in — Chuck’s ready to hunt leftovers!" : "Drop an app here to hunt down and safely munch its leftovers.")
                            .font(.subheadline)
                            .foregroundColor(isTargeted ? ChuckItPalette.mascotBlue : ChuckItPalette.inkSecondary)
                            .multilineTextAlignment(.center)
                            .animation(.easeOut(duration: 0.15), value: isTargeted)
                    }

                    // Crisp segmented scan scope selector
                    VStack(spacing: 6) {
                        HStack(spacing: 4) {
                            scopeSegment(title: "Standard Scan", icon: "sparkles", scope: .appData)
                            scopeSegment(title: "Deep Scan", icon: "magnifyingglass", scope: .expanded)
                        }
                        .padding(3)
                        .background(ChuckItPalette.surfaceMuted, in: Capsule())

                        Text(selectedScope == .appData
                             ? "Library, containers, caches, preferences & launch items"
                             : "Also checks hidden dotfiles, ~/.config, /usr/local & /opt")
                            .font(.caption2)
                            .foregroundColor(ChuckItPalette.inkTertiary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 4)

                    if let errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.caption)
                            Text(errorMessage)
                                .font(.caption.weight(.medium))
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundColor(ChuckItPalette.brandRed)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(ChuckItPalette.brandRedSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 34)
            }
            .onDrop(of: [.fileURL], isTargeted: $isTargeted, perform: handleDrop)
            .onContinuousHover { phase in
                guard !reduceMotion, !isChucking, !isTargeted else { return }
                switch phase {
                case .active(let location):
                    let normalized = ((location.x / 460.0) - 0.5) * 2.0
                    let clamped = max(-1.0, min(1.0, normalized))
                    withAnimation(.spring(duration: 0.25, bounce: 0.15)) {
                        isHoveringCard = true
                        hoverTilt = clamped * 4.5
                        lidOpen = 0.08
                    }
                case .ended:
                    withAnimation(ChuckMotion.hover) {
                        isHoveringCard = false
                        hoverTilt = 0
                        lidOpen = 0
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Drop zone for Mac applications")
            .accessibilityHint("Drag one or more .app bundles here to inspect their leftovers before moving them to Trash.")
            .frame(maxWidth: 460, maxHeight: 420)

            // Action Dock
            VStack(spacing: ChuckSpace.s) {
                HStack(spacing: ChuckSpace.s) {
                    Button {
                        showingInstalledApps = true
                    } label: {
                        Label("Installed Apps…", systemImage: "square.grid.2x2")
                    }
                    .buttonStyle(ChuckPillButtonStyle(variant: .primaryBlue))

                    Button {
                        browse()
                    } label: {
                        Label("Browse…", systemImage: "folder")
                    }
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite))
                }

                FullDiskAccessPill(isGranted: hasFullDiskAccess) {
                    showingFullDiskAccessSetup = true
                }
                .padding(.top, 2)

                if !hasFullDiskAccess {
                    Text("Without Full Disk Access, protected app containers are skipped during scans.")
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("100% offline · zero telemetry · moves to recoverable Trash")
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal, ChuckSpace.l)
        .padding(.top, ChuckSpace.m)
        .padding(.bottom, ChuckSpace.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showingFullDiskAccessSetup) {
            FullDiskAccessOnboarding { granted in
                hasFullDiskAccess = granted || FullDiskAccess.isGranted
                showingFullDiskAccessSetup = false
            }
        }
        // RFO2 — One-time ask before the first scan; the dropped app waits, untouched.
        .sheet(isPresented: $showingOnboarding, onDismiss: resumeAfterOnboarding) {
            FullDiskAccessOnboarding { granted in
                hasFullDiskAccess = granted || FullDiskAccess.isGranted
                showingOnboarding = false
            }
        }
        .sheet(isPresented: $showingInstalledApps) {
            InstalledAppsSheet { appURL in
                showingInstalledApps = false
                requestInvestigation(appURL, animated: true)
            }
        }
        .alert("Run Deep App-Data Scan?", isPresented: $confirmingExpandedSearch) {
            Button("Cancel", role: .cancel) { pendingExpandedApps = [] }
            if !hasFullDiskAccess {
                Button("Set Up Full Disk Access…") {
                    pendingExpandedApps = []
                    showingFullDiskAccessSetup = true
                }
            }
            Button("Start Deep Scan") {
                let apps = pendingExpandedApps
                guard !apps.isEmpty else { return }
                pendingExpandedApps = []
                onAppsDropped(apps, .expanded)
            }
        } message: {
            Text("Deep Scan searches extended Library folders, hidden dotfiles (~/.app, ~/.config, ~/.local), /Users/Shared, /usr/local, /opt and temporary caches on your internal drive. Personal folders (Desktop, Documents, Photos, iCloud, Keychains) and external drives remain protected. Deep matches start unchecked so you can review every item.")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            hasFullDiskAccess = FullDiskAccess.isGranted
        }
        .onReceive(NotificationCenter.default.publisher(for: Self.browseNotification)) { _ in
            browse()
        }
        .onReceive(NotificationCenter.default.publisher(for: Self.installedAppsNotification)) { _ in
            showingInstalledApps = true
        }
        .task {
            hasFullDiskAccess = FullDiskAccess.isGranted
            let relaunched = UserDefaults.standard.bool(forKey: FullDiskAccess.relaunchedKey)
            if !hasSeenFullDiskAccessSetup || relaunched {
                hasSeenFullDiskAccessSetup = true
                if hasFullDiskAccess {
                    UserDefaults.standard.set(false, forKey: FullDiskAccess.relaunchedKey)
                } else if FullDiskAccess.needsOnboarding {
                    showingOnboarding = true
                }
            }
        }
    }

    private func scopeSegment(title: String, icon: String, scope: ScanScope) -> some View {
        let active = selectedScope == scope
        return Button {
            withAnimation(.spring(duration: 0.22, bounce: 0.1)) {
                selectedScope = scope
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: active ? .semibold : .medium))
            }
            .foregroundColor(active ? ChuckItPalette.inkPrimary : ChuckItPalette.inkSecondary)
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background {
                if active {
                    Capsule()
                        .fill(ChuckItPalette.controlSurface)
                        .shadow(color: Color.black.opacity(ChuckTheme.current.isDark ? 0.25 : 0.08), radius: 3, y: 1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - The drop

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        errorMessage = nil
        guard !providers.isEmpty, !isChucking else { return false }
        var urls = [URL?](repeating: nil, count: providers.count)
        let group = DispatchGroup()
        for (index, provider) in providers.enumerated() {
            group.enter()
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
                let url = data.flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                DispatchQueue.main.async {
                    urls[index] = url
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) {
            let resolved = urls.compactMap { $0 }.map { (try? URL(resolvingAliasFileAt: $0)) ?? $0 }
            let apps = resolved.filter { $0.pathExtension.lowercased() == "app" }
            guard !apps.isEmpty else {
                withAnimation(ChuckMotion.hover) { lidOpen = 0 }
                errorMessage = "That's not an app - drop one or more .app bundles."
                return
            }
            requestInvestigation(apps, animated: true)
        }
        return true
    }

    /// RFO2 — Lid flips open, the icon drops in, the lid snaps shut, then the scan starts.
    private func playChuck(_ url: URL, then proceed: @escaping () -> Void) {
        ChuckMotion.tap()
        if reduceMotion {
            withAnimation(ChuckMotion.fade) { lidOpen = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: proceed)
            return
        }
        isChucking = true
        iconFallen = false
        dropIcon = NSWorkspace.shared.icon(forFile: url.path)
        withAnimation(ChuckMotion.lidOpen) { lidOpen = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(ChuckMotion.fall) { iconFallen = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(ChuckMotion.lidSnap) { lidOpen = 0 }
            // RFO2 — Tactile squash-and-stretch chomp recoil and dust puff on app drop.
            dropSquash = true
            dropPuffTrigger += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { ChuckMotion.thunk() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { dropSquash = false }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.50) {
            dropIcon = nil
            isChucking = false
            proceed()
        }
    }

    private func browse() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Investigate"
        panel.begin { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            requestInvestigation(panel.urls, animated: true)
        }
    }

    private func resumeAfterOnboarding() {
        hasFullDiskAccess = FullDiskAccess.isGranted
        let apps = awaitingAccess
        guard !apps.isEmpty else { return }
        awaitingAccess = []
        if !FullDiskAccess.needsOnboarding { requestInvestigation(apps, animated: true) }
    }

    private func requestInvestigation(_ url: URL, animated: Bool = false) {
        requestInvestigation([url], animated: animated)
    }

    // RFO2 — All input methods pass through the drive gate and scope decision.
    private func requestInvestigation(_ urls: [URL], animated: Bool = false) {
        var seen = Set<String>()
        let unique = urls.filter { seen.insert($0.standardizedFileURL.path).inserted }
        let allowed = unique.filter { InternalDrivePolicy.allows($0) }
        guard let first = allowed.first else {
            withAnimation(ChuckMotion.hover) { lidOpen = 0 }
            errorMessage = "Choose an app on this Mac's internal startup drive. External drives and network volumes are excluded."
            return
        }
        if FullDiskAccess.needsOnboarding {
            withAnimation(ChuckMotion.hover) { lidOpen = 0 }
            awaitingAccess = allowed
            showingOnboarding = true
            return
        }
        if animated {
            playChuck(first) { requestInvestigation(allowed) }
            return
        }
        if selectedScope == .expanded {
            pendingExpandedApps = allowed
            confirmingExpandedSearch = true
        } else {
            onAppsDropped(allowed, .appData)
        }
    }
}
