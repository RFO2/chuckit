// RFO2 — InstalledAppsSheet.swift
// RFO2 — Fast, searchable in-app picker for removable applications in /Applications
// RFO2 — and ~/Applications. Lists apps instantaneously and reads bundle sizes from
// RFO2 — Spotlight metadata (kMDItemFSSize) with a cancellable background fallback.

import AppKit
import CoreServices
import SwiftUI

struct InstalledAppEntry: Identifiable, Hashable, Sendable {
    let id: String
    let url: URL
    let name: String
    let bundleIdentifier: String?
    let version: String?
    var sizeBytes: Int64?
    let isRunning: Bool

    var formattedSize: String {
        guard let sizeBytes else { return "—" }
        return ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct InstalledAppsSheet: View {
    var onSelect: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    enum SortMode: String, CaseIterable {
        case name = "Name"
        case size = "Largest"
    }

    @State private var apps: [InstalledAppEntry] = []
    @State private var isLoading = true
    @State private var query = ""
    @State private var sortMode: SortMode = .name
    @State private var selectedID: String?

    private var filtered: [InstalledAppEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = trimmed.isEmpty ? apps : apps.filter {
            $0.name.lowercased().contains(trimmed)
                || ($0.bundleIdentifier?.lowercased().contains(trimmed) ?? false)
        }
        switch sortMode {
        case .name:
            return base.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .size:
            return base.sorted {
                let a = $0.sizeBytes ?? -1
                let b = $1.sizeBytes ?? -1
                if a != b { return a > b }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        }
    }

    var body: some View {
        VStack(spacing: ChuckSpace.m) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Installed Applications")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                    Text(isLoading ? "Loading /Applications…" : "\(filtered.count) removable apps on this Mac")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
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

            // Search & Sort bar
            HStack(spacing: ChuckSpace.s) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkTertiary)
                    TextField("Filter by app name or bundle ID…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.subheadline)
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundColor(ChuckItPalette.inkTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(ChuckItPalette.controlSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(ChuckItPalette.hairline, lineWidth: 1)
                }

                HStack(spacing: 2) {
                    ForEach(SortMode.allCases, id: \.self) { mode in
                        Button {
                            sortMode = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 11.5, weight: sortMode == mode ? .semibold : .medium))
                                .foregroundColor(sortMode == mode ? ChuckItPalette.inkPrimary : ChuckItPalette.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background {
                                    if sortMode == mode {
                                        Capsule().fill(ChuckItPalette.controlSurface)
                                            .shadow(color: Color.black.opacity(ChuckTheme.current.isDark ? 0.24 : 0.07), radius: 2, y: 1)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(ChuckItPalette.surfaceMuted, in: Capsule())
            }

            // List card
            Group {
                if isLoading {
                    VStack(spacing: ChuckSpace.s) {
                        ProgressView()
                            .controlSize(.regular)
                        Text("Loading installed apps…")
                            .font(.subheadline)
                            .foregroundColor(ChuckItPalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filtered.isEmpty {
                    VStack(spacing: ChuckSpace.xs) {
                        Image(systemName: "app.dashed")
                            .font(.system(size: 28))
                            .foregroundColor(ChuckItPalette.inkTertiary)
                        Text(query.isEmpty ? "No third-party apps found." : "No apps matching \"\(query)\"")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(ChuckItPalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filtered) { app in
                                appRow(app)
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .frame(height: 360)
            .glassCard(padding: 0)

            // Footer
            HStack {
                Text("Apple system apps and AppMuncher are hidden automatically.")
                    .font(.caption2)
                    .foregroundColor(ChuckItPalette.inkTertiary)
                Spacer()
                Button("Investigate") {
                    if let selectedID, let app = filtered.first(where: { $0.id == selectedID }) {
                        onSelect(app.url)
                    }
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .primaryBlue, compact: true))
                .disabled(selectedID == nil)
            }
        }
        .padding(ChuckSpace.l)
        .frame(width: 520)
        .background(ChuckItPalette.surround)
        .preferredColorScheme(ChuckTheme.current.colorScheme)
        .task {
            // Phase 1: Instant metadata + Spotlight cached sizes (~20–40 ms total).
            let discovered = await Self.discoverAppsFast()
            guard !Task.isCancelled else { return }
            apps = discovered
            isLoading = false

            // Phase 2: Fill in any missing Spotlight sizes quietly in the background.
            let missing = discovered.filter { $0.sizeBytes == nil }
            guard !missing.isEmpty else { return }
            for entry in missing {
                if Task.isCancelled { break }
                let computed = await Task.detached(priority: .utility) {
                    RelatedFileScanner.size(of: entry.url)
                }.value
                guard !Task.isCancelled else { break }
                if let index = apps.firstIndex(where: { $0.id == entry.id }) {
                    apps[index].sizeBytes = computed
                }
            }
        }
    }

    private func appRow(_ app: InstalledAppEntry) -> some View {
        let isSelected = selectedID == app.id
        return HStack(spacing: 12) {
            CachedFileIcon(url: app.url, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                        .lineLimit(1)
                    if let version = app.version {
                        Text("v\(version)")
                            .font(.caption2)
                            .foregroundColor(ChuckItPalette.inkTertiary)
                    }
                    if app.isRunning {
                        ChuckBadge(
                            text: "Running",
                            tint: ChuckItPalette.successGreen,
                            background: ChuckItPalette.successGreenSoft
                        )
                    }
                }
                Text(app.bundleIdentifier ?? app.url.deletingLastPathComponent().path)
                    .font(.caption2)
                    .foregroundColor(ChuckItPalette.inkTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Text(app.formattedSize)
                .font(.caption.monospacedDigit().weight(.medium))
                .foregroundColor(ChuckItPalette.inkSecondary)
            Button("Inspect") {
                onSelect(app.url)
            }
            .buttonStyle(ChuckPillButtonStyle(variant: isSelected ? .primaryBlue : .subtle, compact: true))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? ChuckItPalette.mascotBlueSoft : Color.clear)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(ChuckItPalette.mascotBlue.opacity(0.25), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onSelect(app.url) }
        .onTapGesture(count: 1) { selectedID = app.id }
        .hoverHighlight()
    }

    /// RFO2 — Instant O(1) Spotlight metadata lookup for a bundle's on-disk size.
    private nonisolated static func spotlightSize(for url: URL) -> Int64? {
        guard let item = MDItemCreateWithURL(kCFAllocatorDefault, url as CFURL) else { return nil }
        if let physical = MDItemCopyAttribute(item, "kMDItemPhysicalSize" as CFString) as? NSNumber {
            return physical.int64Value
        }
        if let logical = MDItemCopyAttribute(item, kMDItemFSSize) as? NSNumber {
            return logical.int64Value
        }
        return nil
    }

    private static func discoverAppsFast() async -> [InstalledAppEntry] {
        let runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let runningURLs = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.standardizedFileURL })
        let ownBundleID = Bundle.main.bundleIdentifier
        return await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let roots = [
                URL(fileURLWithPath: "/Applications", isDirectory: true),
                fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            ]
            var results: [InstalledAppEntry] = []
            var seen = Set<String>()
            for root in roots where fm.fileExists(atPath: root.path) {
                guard let contents = try? fm.contentsOfDirectory(
                    at: root,
                    includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }
                for item in contents where item.pathExtension.lowercased() == "app" {
                    let standardized = item.standardizedFileURL
                    guard seen.insert(standardized.path).inserted else { continue }
                    guard (try? standardized.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
                    guard RemovalPolicy.rejectionReason(for: standardized) == nil,
                          let bundle = Bundle(url: standardized),
                          bundle.executableURL != nil || bundle.bundleIdentifier != nil,
                          ProtectedLocations.appRefusal(bundleIdentifier: bundle.bundleIdentifier, url: standardized, ownBundleIdentifier: ownBundleID) == nil else { continue }
                    let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                    let bundleName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                    let name = displayName ?? bundleName ?? standardized.deletingPathExtension().lastPathComponent
                    let shortVer = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                    let buildVer = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
                    let version = [shortVer, buildVer].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
                    let isRunning = (bundle.bundleIdentifier.map { runningIDs.contains($0) } ?? false) || runningURLs.contains(standardized)
                    let fastSize = spotlightSize(for: standardized)
                    results.append(InstalledAppEntry(
                        id: standardized.path,
                        url: standardized,
                        name: name,
                        bundleIdentifier: bundle.bundleIdentifier,
                        version: version,
                        sizeBytes: fastSize,
                        isRunning: isRunning
                    ))
                }
            }
            return results
        }.value
    }
}
