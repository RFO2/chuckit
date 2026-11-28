// RFO2 — MatchEngine.swift
// RFO2 — Produces matching evidence without moving or deleting files.
// RFO2 — A candidate can be suggested without being checked. The scanner applies
// RFO2 — scope and selection rules after receiving this evidence.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import Foundation

enum MatchEngine {
    struct Evidence {
        let reason: String
        let selected: Bool
        let confidence: MatchConfidence
    }

    /// RFO2 — Extensions and standard helper suffixes an app commonly appends to its own identifier.
    static let knownIdentifierSuffixes: Set<String> = [
        "plist", "savedstate", "binarycookies", "helper", "lockfile", "lock",
        "log", "logs", "db", "sqlite", "sqlite-wal", "sqlite-shm", "wal", "shm",
        "json", "xml", "txt", "cache", "dat", "crash", "ips", "diag", "sfl2", "sfl3",
        "tmp", "bak", "backup", "list", "settings", "storedata", "cookies", "data",
        "lssharedfilelist", "shipit", "updater", "autoupdate", "loginitem", "launcher",
        "agent", "daemon", "service", "xpc", "renderer", "gpu", "plugin", "widget",
        "extension", "quicklook", "spotlight", "crashreporter"
    ]

    /// RFO2 — Generic folder names that must never be auto-selected by app name alone.
    private static let genericAppNames: Set<String> = [
        "apple", "system", "library", "default", "common", "shared", "helper", "agent",
        "updater", "installer", "launcher", "notes", "mail", "music", "photos", "videos",
        "books", "files", "docs", "data", "cache", "caches", "temp", "test", "demo",
        "app", "apps", "home", "user", "public", "local", "config", "settings", "backup",
        "media", "cloud", "drive", "store", "tools", "utils", "core", "base", "code",
        "work", "logs", "sync", "chat", "meet", "calendar", "contacts", "preview", "finder"
    ]

    /// RFO2 — Recognizes hardware-UUID segments used in ~/Library/Preferences/ByHost/<id>.<UUID>.plist.
    private static func isByHostHostToken(_ token: Substring) -> Bool {
        if UUID(uuidString: String(token)) != nil { return true }
        // Legacy macOS ByHost MAC-address tokens (12 hex characters).
        if token.count == 12, token.allSatisfy({ $0.isHexDigit }) { return true }
        return false
    }

    // RFO2 — Accept the exact identifier, or the identifier followed only by known file
    // RFO2 — extensions or a ByHost hardware UUID + plist. A dotted sibling product
    // RFO2 — (com.foo.app.other) is not this app; embedded helpers match only when listed explicitly.
    static func identifierMatches(_ name: String, identifier: String) -> Bool {
        let name = name.lowercased(), id = identifier.lowercased()
        if name == id { return true }
        guard name.hasPrefix(id + ".") else { return false }
        let suffixes = name.dropFirst(id.count + 1).split(separator: ".", omittingEmptySubsequences: false)
        guard !suffixes.isEmpty else { return false }
        return suffixes.allSatisfy { segment in
            knownIdentifierSuffixes.contains(String(segment)) || isByHostHostToken(segment)
        }
    }

    /// RFO2 — Exact app-folder or app-plist name match inside dedicated macOS app-data drawers
    /// RFO2 — (e.g. ~/Library/Application Support/Spotify, ~/Library/Caches/Discord).
    /// RFO2 — Rejects short or generic names so ambiguous folders remain unchecked for manual review.
    static func isExactAppDataNameMatch(_ fileName: String, target: AppTarget) -> Bool {
        let lower = fileName.lowercased()
        let allowedExts: Set<String> = ["plist", "log", "savedstate", "binarycookies", "cache", "db", "sqlite"]
        for variant in target.nameVariants {
            let trimmed = variant.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard trimmed.count >= 4, !genericAppNames.contains(trimmed) else { continue }
            if lower == trimmed { return true }
            if lower.hasPrefix(trimmed + ".") {
                let ext = String(lower.dropFirst(trimmed.count + 1))
                if allowedExts.contains(ext) { return true }
            }
        }
        return false
    }

    // RFO2 — RFO3 — Embedded helpers from shared frameworks (e.g. Sparkle's updater,
    // RFO2 — org.sparkle-project.*) appear inside many apps, so their files are not this
    // RFO2 — app's alone. Keep only helpers from the same vendor as the main app.
    static func ownedHelperIdentifiers(_ helpers: [String], mainIdentifier: String?) -> [String] {
        guard let main = mainIdentifier?.lowercased() else { return [] }
        let parts = main.split(separator: ".")
        guard parts.count >= 2 else { return helpers.filter { $0.lowercased().hasPrefix(main + ".") } }
        let vendor = parts.prefix(2).joined(separator: ".") + "."
        return helpers.filter { let h = $0.lowercased(); return h.hasPrefix(vendor) && !h.hasPrefix("com.apple.") }
    }

    static func matches(fileName: String, target: AppTarget) -> Bool {
        evidence(fileName: fileName, target: target) != nil
    }

    // RFO2 — Known app/helper IDs get strong evidence; app groups and name-only evidence
    // RFO2 — need review. The scanner can still leave a strong match unchecked by scope.
    static func evidence(fileName: String, target: AppTarget) -> Evidence? {
        let ids = [target.bundleIdentifier].compactMap { $0 } + target.helperBundleIdentifiers
        if ids.contains(where: { !$0.isEmpty && identifierMatches(fileName, identifier: $0) }) {
            return Evidence(reason: "Matches app or helper identifier", selected: true, confidence: .verified)
        }
        if target.groupIdentifiers.contains(fileName) {
            return Evidence(reason: "Shared app group — review before selecting", selected: false, confidence: .sharedGroup)
        }
        for variant in target.nameVariants where variant.count >= 3 {
            if containsWord(haystack: fileName.lowercased(), needle: variant.lowercased()) {
                return Evidence(reason: "Name match only — review before selecting", selected: false, confidence: .nameMatch)
            }
        }
        return nil
    }

    // RFO2 — Some launch services and UUID containers are identified by plist metadata
    // RFO2 — rather than a useful filename. Read these only after traversal policy checks.
    static func evidence(at url: URL, target: AppTarget) -> Evidence? {
        if let result = evidence(fileName: url.lastPathComponent, target: target) { return result }
        if ["Containers", "Group Containers"].contains(url.deletingLastPathComponent().lastPathComponent),
           let metadata = plist(at: url.appendingPathComponent(".com.apple.containermanagerd.metadata.plist")),
           let id = metadata["MCMMetadataIdentifier"] as? String,
           let result = evidence(fileName: id, target: target) {
            return result
        }
        // RFO2 — launchd labels and executables sometimes do not match the app filename.
        if url.pathExtension == "plist",
           ["LaunchAgents", "LaunchDaemons"].contains(url.deletingLastPathComponent().lastPathComponent),
           let dict = plist(at: url) {
            let program = dict["Program"] as? String ?? (dict["ProgramArguments"] as? [String])?.first
            if let program, RemovalPolicy.contains(URL(fileURLWithPath: program), in: target.url) {
                return Evidence(reason: "Launch service executes code inside this app", selected: true, confidence: .verified)
            }
            if let label = dict["Label"] as? String, let result = evidence(fileName: label, target: target) { return result }
        }
        return nil
    }

    // RFO2 — Limit metadata reads to one megabyte so a candidate plist cannot trigger
    // RFO2 — an unbounded read during a scan. Invalid or oversized metadata is ignored.
    private static func plist(at url: URL) -> [String: Any]? {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber,
              size.intValue <= 1_048_576, let data = try? Data(contentsOf: url) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    // RFO2 — Word boundaries prevent a short app name from matching inside another word.
    // RFO2 — Punctuation can separate names; letter and number neighbors cannot.
    private static func containsWord(haystack: String, needle: String) -> Bool {
        var start = haystack.startIndex
        while start < haystack.endIndex,
              let range = haystack.range(of: needle, range: start..<haystack.endIndex) {
            let before = range.lowerBound == haystack.startIndex || !haystack[haystack.index(before: range.lowerBound)].isLetter && !haystack[haystack.index(before: range.lowerBound)].isNumber
            let after = range.upperBound == haystack.endIndex || !haystack[range.upperBound].isLetter && !haystack[range.upperBound].isNumber
            if before && after { return true }
            start = range.upperBound
        }
        return false
    }
}
