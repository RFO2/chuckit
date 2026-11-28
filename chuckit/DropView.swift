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

    /// RFO2 — Called with the dropped .app URL when everything checks out.
    var onAppDropped: (URL, ScanScope) -> Void

    @State private var isTargeted = false
    @State private var errorMessage: String?
    @State private var showingFullDiskAccessSetup = false
    @State private var showingOnboarding = false
    @State private var showingInstalledApps = false
    @State private var awaitingAccess: URL?
    @State private var selectedScope: ScanScope = .appData
    @State private var pendingExpandedApp: URL?
    @State private var confirmingExpandedSearch = false
    @State private var hasFullDiskAccess = FullDiskAccess.isGranted
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lidOpen: Double = 0
    @State private var dropIcon: NSImage?
    @State private var iconFallen = false
    @State private var isChucking = false
    @AppStorage("hasSeenFullDiskAccessSetup") private var hasSeenFullDiskAccessSetup = false

    var body: some View {
        VStack(spacing: ChuckSpace.l) {
            // Elevated Drop Canvas
            ZStack {
                let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                cardShape
                    .fill(isTargeted ? Color(red: 0.96, green: 0.98, blue: 1.0) : ChuckItPalette.dropArea)
                    .overlay {
                        cardShape.strokeBorder(
                            isTargeted ? ChuckItPalette.mascotBlue.opacity(0.65) : ChuckItPalette.hairline,
                            style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: isTargeted ? [8, 6] : [])
                        )
                    }
                    .shadow(
                        color: isTargeted ? ChuckItPalette.mascotBlue.opacity(0.14) : Color.black.opacity(0.05),
                        radius: isTargeted ? 22 : 18,
                        y: isTargeted ? 6 : 6
                    )
                    .shadow(color: Color.black.opacity(0.03), radius: 2, y: 1)
                    .animation(ChuckMotion.hover, value: isTargeted)

                VStack(spacing: 14) {
                    // Interactive mascot with grounded contact shadow
                    ZStack(alignment: .bottom) {
                        Ellipse()
                            .fill(Color.black.opacity(0.09))
                            .frame(width: 92, height: 14)
                            .blur(radius: 5)
                            .offset(y: 4)

                        ChuckCanFigure(
                            width: 120,
                            lidOpen: lidOpen,
                            tilt: (isTargeted && !reduceMotion && !isChucking) ? -4 : 0
                        )
                        .scaleEffect(isTargeted && !reduceMotion ? 1.045 : 1.0)
                        .animation(ChuckMotion.hover, value: isTargeted)
                        .overlay(alignment: .top) {
                            if let dropIcon {
                                FlyingAppIcon(image: dropIcon)
                                    .scaleEffect(iconFallen ? 0.18 : 1)
                                    .offset(y: iconFallen ? 18 : -64)
                                    .opacity(iconFallen ? 0 : 1)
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
                        ChuckItWordmark(size: 34, weight: .black)

                        Text(isTargeted ? "Release to investigate leftovers" : "Drop an app here to find and safely remove its leftovers.")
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

                Text("throw the baby out with the bath water")
                    .font(.caption2)
                    .foregroundColor(ChuckItPalette.inkTertiary)
                    .padding(.top, 2)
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
            Button("Cancel", role: .cancel) { pendingExpandedApp = nil }
            if !hasFullDiskAccess {
                Button("Set Up Full Disk Access…") {
                    pendingExpandedApp = nil
                    showingFullDiskAccessSetup = true
                }
            }
            Button("Start Deep Scan") {
                guard let url = pendingExpandedApp else { return }
                pendingExpandedApp = nil
                onAppDropped(url, .expanded)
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
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1)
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
            guard let app = resolved.first(where: { $0.pathExtension.lowercased() == "app" }) else {
                withAnimation(ChuckMotion.hover) { lidOpen = 0 }
                errorMessage = "That's not an app — drop a .app bundle."
                return
            }
            if providers.count > 1 {
                errorMessage = "One app at a time — investigating \(app.deletingPathExtension().lastPathComponent)."
            }
            requestInvestigation(app, animated: true)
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(ChuckMotion.fall) { iconFallen = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
            withAnimation(ChuckMotion.lidSnap) { lidOpen = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { ChuckMotion.thunk() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.86) {
            dropIcon = nil
            isChucking = false
            proceed()
        }
    }

    private func browse() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Investigate"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            requestInvestigation(url, animated: true)
        }
    }

    private func resumeAfterOnboarding() {
        hasFullDiskAccess = FullDiskAccess.isGranted
        guard let url = awaitingAccess else { return }
        awaitingAccess = nil
        if !FullDiskAccess.needsOnboarding { requestInvestigation(url, animated: true) }
    }

    // RFO2 — Both input methods pass through the drive gate and scope decision.
    private func requestInvestigation(_ url: URL, animated: Bool = false) {
        guard InternalDrivePolicy.allows(url) else {
            withAnimation(ChuckMotion.hover) { lidOpen = 0 }
            errorMessage = "Choose an app on this Mac's internal startup drive. External drives and network volumes are excluded."
            return
        }
        if FullDiskAccess.needsOnboarding {
            withAnimation(ChuckMotion.hover) { lidOpen = 0 }
            awaitingAccess = url
            showingOnboarding = true
            return
        }
        if animated {
            playChuck(url) { requestInvestigation(url) }
            return
        }
        if selectedScope == .expanded {
            pendingExpandedApp = url
            confirmingExpandedSearch = true
        } else {
            onAppDropped(url, .appData)
        }
    }
}
