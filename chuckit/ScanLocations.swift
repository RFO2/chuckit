// RFO2 — ScanLocations.swift
// RFO2 — Defines where each scan mode starts.
// RFO2 — Normal mode uses app-data drawers and known containers. Wider mode adds
// RFO2 — internal-drive roots. Choosing a scope does not authorize a removal.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import Darwin
import Foundation

// RFO2 — The user chooses the search scope before an investigation starts.
// RFO2 — Keeping root selection here makes scope behavior independent of the views.
enum ScanScope: Equatable, Sendable {
    case appData
    case expanded

    func locations(for target: AppTarget) -> [ScanLocation] {
        switch self {
        case .appData: return ScanLocation.appData(for: target)
        case .expanded: return ScanLocation.all
        }
    }
}

/// RFO2 — Known system-service trees never contribute uninstall candidates.
/// RFO2 — Match whole path components, including the APFS Data alias.
enum ScanExclusions {
    static let systemTrees = [
        "/Library/Application Support/Apple/AssetCache",
        "/Library/Application Support/Apple/ParentalControls/Users",
        "/Library/Application Support/ApplePushService",
        "/Library/Application Support/com.apple.TCC",
        "/Library/Caches/Desktop Pictures",
        "/Library/Caches/com.apple.amsengagementd.classicdatavault",
        "/Library/Caches/com.apple.aned",
        "/Library/Caches/com.apple.aneuserd"
    ]

    static func contains(_ url: URL) -> Bool {
        var path = url.standardizedFileURL.path
        let dataPrefix = "/System/Volumes/Data"
        if path.hasPrefix(dataPrefix + "/") { path.removeFirst(dataPrefix.count) }
        return systemTrees.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
}

struct ScanLocation {
    let description: String
    let url: URL
    var includesRootCandidate = false
    // RFO2 — True for the validated app-data drawers and containers. Review
    // RFO2 — preselection follows this flag, never a "/Library/" substring in the path.
    var isAppData = false

    /// RFO2 — Per-user Darwin cache folder (/var/folders/.../C/), where many apps store large caches.
    static func darwinUserCacheDirectory() -> URL? {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        let length = confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, buffer.count)
        guard length > 0, length < buffer.count else { return nil }
        let path = String(cString: buffer)
        guard !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true).resolvingSymlinksInPath()
    }

    // RFO2 — Only known app/helper/group containers are added as root candidates.
    // RFO2 — Avoid walking every container just because a Library directory is nearby.
    static func appData(for target: AppTarget,
                        home: URL = FileManager.default.homeDirectoryForCurrentUser,
                        systemLibrary: URL = URL(fileURLWithPath: "/Library"),
                        temporary: URL? = FileManager.default.temporaryDirectory) -> [ScanLocation] {
        // RFO2 — Do not enumerate the whole home, Library, other users, or volumes.
        // RFO2 — Container searches are restricted to identifiers supplied by this app.
        let drawers: [(folder: String, label: String)] = [
            ("Application Support", "Application Support"),
            ("Preferences", "Preferences"),
            ("Caches", "Caches"),
            ("Logs", "Logs"),
            ("Saved Application State", "Saved State"),
            ("LaunchAgents", "Launch Agent"),
            ("LaunchDaemons", "Launch Daemon"),
            ("PrivilegedHelperTools", "Privileged Helper"),
            ("Application Scripts", "App Scripts"),
            ("PreferencePanes", "Preference Pane"),
            ("QuickLook", "Quick Look"),
            ("Internet Plug-Ins", "Plug-In"),
            ("Services", "Service"),
            ("Spotlight", "Spotlight Plug-In"),
            ("Receipts", "Receipt")
        ]
        var namedRoots: [(url: URL, label: String)] = drawers.flatMap { drawer in
            [
                (home.appendingPathComponent("Library/" + drawer.folder), drawer.label),
                (systemLibrary.appendingPathComponent(drawer.folder), drawer.label)
            ]
        }
        if let temporary {
            namedRoots.append((temporary.resolvingSymlinksInPath(), "Temporary Files"))
        }
        if home.standardizedFileURL == FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL,
           let darwinCache = darwinUserCacheDirectory() {
            namedRoots.append((darwinCache, "System Cache"))
        }
        var locations = namedRoots
            .filter { !ScanExclusions.contains($0.url) && InternalDrivePolicy.allows($0.url) && FileManager.default.fileExists(atPath: $0.url.path) }
            .map { ScanLocation(description: $0.label, url: $0.url, isAppData: true) }

        let identifiers = Set([target.bundleIdentifier].compactMap { $0 } + target.helperBundleIdentifiers)
            .filter { !$0.isEmpty && !$0.contains("/") && $0 != "." && $0 != ".." }
        let groups = Set(target.groupIdentifiers)
            .filter { !$0.isEmpty && !$0.contains("/") && $0 != "." && $0 != ".." }
        let library = home.appendingPathComponent("Library")
        let containerKinds: [(folder: String, label: String)] = [
            ("Containers", "Container"),
            ("HTTPStorages", "HTTP Storage"),
            ("WebKit", "WebKit Data")
        ]
        var candidates: [(url: URL, label: String)] = identifiers.flatMap { identifier in
            containerKinds.map { kind in
                (library.appendingPathComponent(kind.folder).appendingPathComponent(identifier), kind.label)
            } + [
                (library.appendingPathComponent("HTTPStorages").appendingPathComponent(identifier + ".binarycookies"), "HTTP Storage")
            ]
        }
        candidates += groups.map {
            (library.appendingPathComponent("Group Containers").appendingPathComponent($0), "Group Container")
        }
        // RFO2 — Modern macOS also creates UUID-named sandbox containers identified by
        // RFO2 — .com.apple.containermanagerd.metadata.plist. Probe only when allowed
        // RFO2 — and add ONLY the specific matching container root (never unrelated containers).
        let containersDir = library.appendingPathComponent("Containers")
        if !PrivacyGuard.blocks(containersDir),
           InternalDrivePolicy.allows(containersDir),
           let entries = try? FileManager.default.contentsOfDirectory(at: containersDir, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: []) {
            for entry in entries {
                guard !identifiers.contains(entry.lastPathComponent),
                      (try? entry.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
                      MatchEngine.evidence(at: entry, target: target)?.confidence == .verified else { continue }
                candidates.append((entry, "Container"))
            }
        }
        locations += candidates
            .filter { !ScanExclusions.contains($0.url) && InternalDrivePolicy.allows($0.url) && FileManager.default.fileExists(atPath: $0.url.path) }
            .map { ScanLocation(description: $0.label, url: $0.url, includesRootCandidate: true, isAppData: true) }
        return locations
    }

    // RFO2 — Deep app-data scan roots aligned with ProtectedLocations: covers extended
    // RFO2 — Library folders, dotfiles/config, /Users/Shared, /usr/local, /opt and temp caches
    // RFO2 — on the internal startup drive without walking protected personal folders or other users.
    static var all: [ScanLocation] {
        let fm = FileManager.default, home = fm.homeDirectoryForCurrentUser
        var namedRoots: [(url: URL, label: String, includesRoot: Bool)] = [
            (home.appendingPathComponent("Library"), "User Library", false),
            (URL(fileURLWithPath: "/Library"), "System Library", false),
            (home.appendingPathComponent("Applications"), "User Applications", false),
            (URL(fileURLWithPath: "/Applications"), "Applications", false),
            (URL(fileURLWithPath: "/Users/Shared"), "Shared Data", false),
            (URL(fileURLWithPath: "/usr/local"), "CLI & Local", false),
            (URL(fileURLWithPath: "/opt"), "CLI & Local", false),
            (URL(fileURLWithPath: "/private/var/folders"), "Temporary Cache", false),
            (home.appendingPathComponent(".config"), "Config & Dotfiles", false),
            (home.appendingPathComponent(".local"), "Config & Dotfiles", false)
        ]
        // RFO2 — Hidden per-app dotfiles/folders directly in ~ (e.g. ~/.spotify), skipping protected credential stores.
        let excludedDotNames = Set(ProtectedLocations.sensitiveFolders.filter { $0.hasPrefix(".") })
        if let homeEntries = try? fm.contentsOfDirectory(at: home, includingPropertiesForKeys: [.isSymbolicLinkKey], options: []) {
            for entry in homeEntries {
                let name = entry.lastPathComponent
                guard name.hasPrefix("."), name.count > 1, !excludedDotNames.contains(name) else { continue }
                namedRoots.append((entry, "Config & Dotfiles", true))
            }
        }
        return namedRoots
            .filter { !ScanExclusions.contains($0.url) && InternalDrivePolicy.allows($0.url) && fm.fileExists(atPath: $0.url.path) }
            .map { ScanLocation(description: $0.label, url: $0.url, includesRootCandidate: $0.includesRoot, isAppData: false) }
    }
}

// RFO2 — Folders that make macOS raise a privacy prompt (Desktop, Documents,
// RFO2 — Downloads, media libraries, iCloud Drive, other apps' containers, mail and
// RFO2 — similar stores, other users' homes). Without Full Disk Access the app never
// RFO2 — opens them, so a limited scan raises no stacked "Allow" prompts. The app sets
// RFO2 — the defaults flag before each scan; tests leave it off.
enum PrivacyGuard {
    static let defaultsKey = "chuckitAvoidPrivacyPrompts"

    static var isActive: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }

    static func isPromptProne(_ url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let path = url.standardizedFileURL.path
        let homePath = home.standardizedFileURL.path
        let protected = ["Desktop", "Documents", "Downloads", "Pictures", "Movies", "Music", "Public",
                         "Library/Mobile Documents", "Library/CloudStorage", "Library/Containers",
                         "Library/Group Containers", "Library/Mail", "Library/Messages", "Library/Safari",
                         "Library/Calendars", "Library/Reminders", "Library/HomeKit", "Library/Suggestions",
                         "Library/Application Support/AddressBook", "Library/Application Support/CallHistoryDB",
                         "Library/Application Support/MobileSync", "Library/Application Support/com.apple.TCC",
                         "Library/Application Support/Knowledge", "Library/IdentityServices", "Library/Metadata",
                         "Library/Cookies", "Library/Accounts", "Library/Autosave Information"]
            .map { homePath + "/" + $0 }
        if protected.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { return true }
        // RFO2 — Other users' home folders and removable/network volumes.
        if path.hasPrefix("/Users/"), !path.hasPrefix(homePath), !path.hasPrefix("/Users/Shared") { return true }
        return path == "/Volumes" || path.hasPrefix("/Volumes/") || path.hasPrefix("/Network")
    }

    static func blocks(_ url: URL) -> Bool { isActive && isPromptProne(url) }
}
