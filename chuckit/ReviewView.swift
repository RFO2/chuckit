// RFO2 — ReviewView.swift
// RFO2 — Keeps an editable copy of the scan results for the checkboxes.
// RFO2 — Displays real macOS categories, confidence badges, running-app status,
// RFO2 — search/filter/sort, Quick Look and Reveal in Finder before confirmation.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

/// RFO2 — Shows the case file and waits for the verdict. Nothing here deletes
/// RFO2 — anything — it just reports back which files the user kept checked.
struct ReviewView: View {
    let result: ScanResult
    var queuedCount: Int = 0
    /// RFO2 — Called with the checked files when the user pulls the trigger.
    var onChuck: ([RelatedFile]) -> Void
    var onBack: () -> Void
    var onRescan: (() -> Void)? = nil

    enum FilterMode: String, CaseIterable {
        case all = "All"
        case selected = "Selected"
        case review = "Needs Review"
    }

    enum SortMode: String, CaseIterable {
        case size = "Largest"
        case name = "Name"
        case category = "Category"
    }

    @State private var files: [RelatedFile]
    @State private var pendingDeletion: DeletionSelection?
    @State private var showingFullDiskAccessSetup = false
    @State private var filterMode: FilterMode = .all
    @State private var sortMode: SortMode = .size
    @State private var searchQuery = ""
    @State private var isAppRunning = false
    @State private var hoveredRowID: UUID?
    @FocusState private var searchFocused: Bool
    @AppStorage(ChuckMotion.quickChuckDefaultsKey) private var quickChuck = false

    private let homePath = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path

    init(
        result: ScanResult,
        queuedCount: Int = 0,
        onChuck: @escaping ([RelatedFile]) -> Void,
        onBack: @escaping () -> Void,
        onRescan: (() -> Void)? = nil
    ) {
        self.result = result
        self.queuedCount = queuedCount
        self.onChuck = onChuck
        self.onBack = onBack
        self.onRescan = onRescan
        _files = State(initialValue: result.files)
    }

    private var selected: [RelatedFile] { files.filter(\.isSelected) }
    private var selectedBytes: Int64 { selected.reduce(0) { $0 + $1.sizeBytes } }
    private var totalBytes: Int64 { files.reduce(0) { $0 + $1.sizeBytes } }
    // RFO2: Include exact name-only matches so the Needs Review filter matches unchecked rows.
    private var needsReviewCount: Int {
        files.filter { $0.confidence == .nameMatch || $0.confidence == .exactName || $0.confidence == .sharedGroup }.count
    }

    private var visibleFileIDs: [UUID] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = files.filter { file in
            switch filterMode {
            case .all: break
            case .selected: if !file.isSelected { return false }
            case .review:
                if file.confidence != .nameMatch && file.confidence != .exactName && file.confidence != .sharedGroup { return false }
            }
            if query.isEmpty { return true }
            return file.displayName.lowercased().contains(query)
                || file.locationDescription.lowercased().contains(query)
                || file.url.path.lowercased().contains(query)
                || file.evidence.lowercased().contains(query)
        }
        let sorted = filtered.sorted { a, b in
            if a.url == result.target.url { return true }
            if b.url == result.target.url { return false }
            switch sortMode {
            case .size:
                if a.sizeBytes != b.sizeBytes { return a.sizeBytes > b.sizeBytes }
                return a.displayName.localizedStandardCompare(b.displayName) == .orderedAscending
            case .name:
                return a.displayName.localizedStandardCompare(b.displayName) == .orderedAscending
            case .category:
                if a.locationDescription != b.locationDescription {
                    return a.locationDescription.localizedStandardCompare(b.locationDescription) == .orderedAscending
                }
                return a.sizeBytes > b.sizeBytes
            }
        }
        return sorted.map(\.id)
    }

    var body: some View {
        VStack(spacing: ChuckSpace.s) {
            // App Identity Header Card
            headerCard
                .padding(.horizontal, ChuckSpace.l)
                .padding(.top, ChuckSpace.m)

            // Conditional Warnings Banner (FDA / Cancelled / Other)
            if result.limitedByFullDiskAccess || result.wasCancelled || !result.warnings.isEmpty {
                warningBanner
                    .padding(.horizontal, ChuckSpace.l)
            }

            // Filter, Search & Sort Controls
            controlsBar
                .padding(.horizontal, ChuckSpace.l)

            // Evidence List Card
            evidenceListCard
                .padding(.horizontal, ChuckSpace.l)

            // Action Footer
            footerBar
                .padding(.horizontal, ChuckSpace.l)
                .padding(.bottom, ChuckSpace.m)
        }
        .onAppear { refreshRunningState() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshRunningState()
        }
        .sheet(isPresented: $showingFullDiskAccessSetup) {
            FullDiskAccessOnboarding { granted in
                showingFullDiskAccessSetup = false
                if granted { onRescan?() }
            }
        }
        .sheet(item: $pendingDeletion) { selection in
            DeletionConfirmationSheet(
                appName: result.target.name,
                appURL: result.target.url,
                itemCount: selection.files.count,
                totalBytes: selection.files.reduce(0) { $0 + $1.sizeBytes },
                onCancel: { pendingDeletion = nil },
                onDelete: {
                    guard !selection.files.isEmpty else { return }
                    pendingDeletion = nil
                    onChuck(selection.files)
                }
            )
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        HStack(spacing: 14) {
            Image(nsImage: BundleInspector.icon(for: result.target.url))
                .resizable()
                .interpolation(.high)
                .frame(width: 52, height: 52)
                .shadow(color: Color.black.opacity(0.12), radius: 5, y: 2)

            VStack(alignment: .leading, spacing: 3) {
                // RFO2 — Seamless handoff badge tying the green ALL FOUND! screen directly into ReviewView.
                if !result.wasCancelled {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("ALL FOUND · HERE’S WHAT WE FOUND")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .tracking(0.8)
                    }
                    .foregroundColor(ChuckItPalette.successGreen)
                }
                HStack(spacing: 8) {
                    Text(result.target.name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                        .lineLimit(1)
                    if let version = result.target.version {
                        ChuckBadge(
                            text: "v\(version)",
                            tint: ChuckItPalette.inkSecondary,
                            background: ChuckItPalette.surfaceMuted
                        )
                    }
                    if isAppRunning {
                        HStack(spacing: 4) {
                            ChuckBadge(
                                text: "Running",
                                icon: "circle.fill",
                                tint: ChuckItPalette.successGreen,
                                background: ChuckItPalette.successGreenSoft
                            )
                            Button("Quit") {
                                quitTargetApp()
                            }
                            .buttonStyle(.link)
                            .font(.caption.weight(.medium))
                        }
                    }
                }

                HStack(spacing: 6) {
                    Text("\(files.count) \(files.count == 1 ? "item" : "items") · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))")
                        .font(.caption.weight(.medium))
                        .foregroundColor(ChuckItPalette.inkSecondary)
                    if let bundleID = result.target.bundleIdentifier {
                        Text("·")
                            .foregroundColor(ChuckItPalette.inkTertiary)
                        Text(bundleID)
                            .font(.caption)
                            .foregroundColor(ChuckItPalette.inkTertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

            Spacer(minLength: 8)

            if queuedCount > 0 {
                ChuckBadge(
                    text: "+\(queuedCount) queued",
                    icon: "square.stack.fill",
                    tint: ChuckItPalette.mascotBlue,
                    background: ChuckItPalette.mascotBlueSoft
                )
            }

            Button {
                onBack()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .bold))
                    Text("Back")
                }
            }
            .buttonStyle(ChuckPillButtonStyle(variant: .subtle, compact: true))
            .keyboardShortcut(.escape, modifiers: [])
        }
        .glassCard(padding: 14)
    }

    // MARK: - Warning Banner

    @ViewBuilder
    private var warningBanner: some View {
        let extraDetails = Array(result.warnings.dropFirst())
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: result.limitedByFullDiskAccess ? "lock.shield.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 15))
                .foregroundColor(ChuckItPalette.warningAmber)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 5) {
                Text(result.warnings.first ?? (result.limitedByFullDiskAccess
                     ? "Full Disk Access is off — protected containers were skipped."
                     : "Scan results may be incomplete."))
                    .font(.caption.weight(.medium))
                    .foregroundColor(ChuckItPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if !extraDetails.isEmpty {
                    DisclosureGroup("Details (\(extraDetails.count))") {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(extraDetails, id: \.self) { detail in
                                Text(detail)
                                    .font(.caption2)
                                    .foregroundColor(ChuckItPalette.inkSecondary)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.top, 2)
                    }
                    .font(.caption)
                }
            }

            Spacer(minLength: 8)

            if result.limitedByFullDiskAccess {
                Button("Enable & Rescan") {
                    showingFullDiskAccessSetup = true
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite, compact: true))
            } else if result.wasCancelled, let onRescan {
                Button("Rescan", action: onRescan)
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite, compact: true))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(ChuckItPalette.warningAmberSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ChuckItPalette.warningAmber.opacity(0.22), lineWidth: 1)
        }
    }

    // MARK: - Controls Bar

    private var controlsBar: some View {
        VStack(spacing: ChuckSpace.xs) {
            HStack(spacing: ChuckSpace.xs) {
                // Filter pills
                HStack(spacing: 3) {
                    filterPill(.all, count: files.count)
                    filterPill(.selected, count: selected.count)
                    if needsReviewCount > 0 {
                        filterPill(.review, count: needsReviewCount)
                    }
                }
                .padding(3)
                .background(ChuckItPalette.surfaceMuted, in: Capsule())

                Spacer(minLength: 6)

                // Compact search input
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(ChuckItPalette.inkTertiary)
                    TextField("Filter…", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .focused($searchFocused)
                        .frame(width: 112)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(ChuckItPalette.inkTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(ChuckItPalette.controlSurface, in: Capsule())
                .overlay { Capsule().strokeBorder(ChuckItPalette.hairline, lineWidth: 1) }

                // Sort menu
                Menu {
                    ForEach(SortMode.allCases, id: \.self) { mode in
                        Button {
                            sortMode = mode
                        } label: {
                            if sortMode == mode {
                                Label(mode.rawValue, systemImage: "checkmark")
                            } else {
                                Text(mode.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 10, weight: .semibold))
                        Text(sortMode.rawValue)
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(ChuckItPalette.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(ChuckItPalette.controlSurface, in: Capsule())
                    .overlay { Capsule().strokeBorder(ChuckItPalette.hairline, lineWidth: 1) }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // Quiet selection helper line
            HStack(spacing: ChuckSpace.s) {
                Text("Verified matches are pre-selected. Name matches and shared groups require your review.")
                    .font(.caption2)
                    .foregroundColor(ChuckItPalette.inkTertiary)
                    .lineLimit(1)
                Spacer()
                Button("Select all") { setAll(true) }
                    .buttonStyle(.link)
                    .font(.caption2.weight(.medium))
                Button("Select none") { setAll(false) }
                    .buttonStyle(.link)
                    .font(.caption2.weight(.medium))
            }
        }
    }

    private func filterPill(_ mode: FilterMode, count: Int) -> some View {
        let active = filterMode == mode
        return Button {
            withAnimation(.spring(duration: 0.2, bounce: 0)) {
                filterMode = mode
            }
        } label: {
            HStack(spacing: 4) {
                Text(mode.rawValue)
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(active ? ChuckItPalette.mascotBlue : ChuckItPalette.inkTertiary)
            }
            .foregroundColor(active ? ChuckItPalette.inkPrimary : ChuckItPalette.inkSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                if active {
                    Capsule().fill(ChuckItPalette.controlSurface)
                        .shadow(color: Color.black.opacity(ChuckTheme.current.isDark ? 0.24 : 0.07), radius: 2, y: 1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Evidence List

    private var evidenceListCard: some View {
        Group {
            let ids = visibleFileIDs
            if ids.isEmpty {
                VStack(spacing: ChuckSpace.xs) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 26))
                        .foregroundColor(ChuckItPalette.inkTertiary)
                    Text("No files match this filter")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(ChuckItPalette.inkSecondary)
                    Button("Clear filters") {
                        filterMode = .all
                        searchQuery = ""
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(ids, id: \.self) { id in
                            if let index = files.firstIndex(where: { $0.id == id }) {
                                evidenceRow(for: $files[index])
                                if id != ids.last {
                                    Divider()
                                        .overlay(ChuckItPalette.hairline.opacity(0.65))
                                        .padding(.leading, 48)
                                }
                            }
                        }
                    }
                    .padding(6)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard(padding: 0)
    }

    private func evidenceRow(for binding: Binding<RelatedFile>) -> some View {
        let file = binding.wrappedValue
        let isHovered = hoveredRowID == file.id

        return HStack(alignment: .center, spacing: 10) {
            Toggle("", isOn: binding.isSelected)
                .toggleStyle(.checkbox)
                .labelsHidden()

            CachedFileIcon(url: file.url, size: 26)
                .opacity(file.isSelected ? 1 : 0.45)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(file.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                        .opacity(file.isSelected ? 1 : 0.5)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    ChuckBadge(
                        text: file.locationDescription,
                        tint: ChuckItPalette.inkSecondary,
                        background: ChuckItPalette.surfaceMuted
                    )

                    confidenceChip(for: file.confidence)

                    if file.requiresAdmin {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10))
                            .foregroundColor(ChuckItPalette.inkTertiary)
                            .help("macOS may require administrator authorization to move this item to Trash")
                    }
                }

                HStack(spacing: 5) {
                    Text(abbreviatedPath(for: file.url.deletingLastPathComponent()))
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("·")
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary.opacity(0.6))
                    Text(friendlyEvidence(for: file))
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if isHovered {
                HStack(spacing: 4) {
                    Button {
                        QuickLookController.shared.preview(file.url)
                    } label: {
                        Image(systemName: "eye")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(ChuckItPalette.inkSecondary)
                            .frame(width: 24, height: 24)
                            .background(ChuckItPalette.controlSurface, in: Circle())
                            .overlay { Circle().strokeBorder(ChuckItPalette.hairline, lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                    .help("Quick Look item")

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([file.url])
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(ChuckItPalette.inkSecondary)
                            .frame(width: 24, height: 24)
                            .background(ChuckItPalette.controlSurface, in: Circle())
                            .overlay { Circle().strokeBorder(ChuckItPalette.hairline, lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                    .help("Reveal in Finder")
                }
                .transition(.opacity)
            }

            Text(file.formattedSize)
                .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                .foregroundColor(file.isSelected ? ChuckItPalette.inkPrimary : ChuckItPalette.inkTertiary)
                .frame(minWidth: 66, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovered ? ChuckItPalette.mascotBlue.opacity(0.045) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            binding.isSelected.wrappedValue.toggle()
        }
        .onHover { inside in
            hoveredRowID = inside ? file.id : (hoveredRowID == file.id ? nil : hoveredRowID)
        }
        .contextMenu {
            Button {
                QuickLookController.shared.preview(file.url)
            } label: {
                Label("Quick Look", systemImage: "eye")
            }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([file.url])
            } label: {
                Label("Reveal in Finder", systemImage: "folder")
            }
            Divider()
            Button(file.isSelected ? "Uncheck Item" : "Select Item") {
                binding.isSelected.wrappedValue.toggle()
            }
        }
    }

    @ViewBuilder
    private func confidenceChip(for confidence: MatchConfidence) -> some View {
        switch confidence {
        case .application:
            ChuckBadge(
                text: "App",
                tint: ChuckItPalette.mascotBlue,
                background: ChuckItPalette.mascotBlueSoft
            )
        case .verified:
            ChuckBadge(
                text: "Verified",
                icon: "checkmark",
                tint: ChuckItPalette.successGreen,
                background: ChuckItPalette.successGreenSoft
            )
        case .exactName:
            // RFO2: Mark exact name-only matches with warning styling since they require manual review.
            ChuckBadge(
                text: "Name Match",
                icon: "eye",
                tint: ChuckItPalette.warningAmber,
                background: ChuckItPalette.warningAmberSoft
            )
        case .sharedGroup:
            ChuckBadge(
                text: "Shared",
                icon: "person.2.fill",
                tint: ChuckItPalette.warningAmber,
                background: ChuckItPalette.warningAmberSoft
            )
        case .nameMatch:
            ChuckBadge(
                text: "Review",
                icon: "eye",
                tint: ChuckItPalette.warningAmber,
                background: ChuckItPalette.warningAmberSoft
            )
        }
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: ChuckSpace.m) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ByteCountFormatter.string(fromByteCount: selectedBytes, countStyle: .file))
                        .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(ChuckItPalette.inkPrimary)
                    Text("in \(selected.count) of \(files.count) \(files.count == 1 ? "item" : "items")")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                }
                HStack(spacing: 8) {
                    Text("Moves to Trash. Undo anytime.")
                        .font(.caption2)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                    Toggle("Quick Munch", isOn: $quickChuck)
                        .toggleStyle(.checkbox)
                        .controlSize(.mini)
                        .font(.caption2.weight(.medium))
                        .foregroundColor(ChuckItPalette.inkSecondary)
                        .accessibilityLabel("Quick Munch")
                        .accessibilityHint("Skips the extra confirmation sheet and moves checked items straight to recoverable Trash.")
                        .help("Skip the extra confirmation sheet and move checked items directly to recoverable Trash.")
                    if quickChuck {
                        ChuckBadge(
                            text: "Skips confirm",
                            icon: "bolt.fill",
                            tint: ChuckItPalette.warningAmber,
                            background: ChuckItPalette.warningAmberSoft
                        )
                    }
                }
            }

            Spacer()

            Button {
                guard !selected.isEmpty, !searchFocused else { return }
                if quickChuck {
                    onChuck(selected)
                } else {
                    pendingDeletion = DeletionSelection(files: selected)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: quickChuck ? "bolt.fill" : "trash.fill")
                        .font(.system(size: 12, weight: .semibold))
                    HStack(spacing: 0) {
                        Text("Munch")
                        Text(" It").opacity(0.88)
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, 8)
            }
            .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed))
            .disabled(selected.isEmpty)
            .keyboardShortcut(.delete, modifiers: .command)
            .accessibilityLabel(quickChuck ? "Quick Munch selected items to Trash" : "Review and move selected items to Trash")
        }
        .glassCard(padding: 14)
    }

    // MARK: - Helpers

    private func friendlyEvidence(for file: RelatedFile) -> String {
        switch file.evidence {
        case "Matches app or helper identifier":
            return "Verified match for this app's identifier"
        case "Shared app group — review before selecting":
            return "Shared group data - check before removing"
        case "Name match only — review before selecting":
            return "Name match only - review before removing"
        default:
            return file.evidence
        }
    }

    private func abbreviatedPath(for url: URL) -> String {
        let path = url.standardizedFileURL.path
        if path == homePath { return "~" }
        if path.hasPrefix(homePath + "/") {
            return "~" + path.dropFirst(homePath.count)
        }
        return path
    }

    private func setAll(_ value: Bool) {
        for i in files.indices { files[i].isSelected = value }
    }

    private func refreshRunningState() {
        isAppRunning = BundleInspector.isRunning(target: result.target)
    }

    private func quitTargetApp() {
        for app in BundleInspector.runningApplications(for: result.target) {
            app.terminate()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            refreshRunningState()
        }
    }
}

private struct DeletionSelection: Identifiable {
    let id = UUID()
    let files: [RelatedFile]
}
