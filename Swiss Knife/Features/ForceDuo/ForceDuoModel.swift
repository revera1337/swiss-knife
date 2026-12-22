//
//  ForceDuoModel.swift
//  Swiss Knife — Force Duo integration
//
//  Ported from ForceDuoApp (github.com/34306/ForceDuoApp) by 34306.
//  Drives FDEngine, which patches the LaunchServices cache so apps built with an older
//  SDK report the current one and adopt the modern (iPhone "Duo" / iOS 27) adaptive UI
//  instead of falling back to the iPad layout.
//
//  Differences from the original: uses ObservableObject (iOS 15 deployment target) and
//  the shared Swiss Knife sandbox engines via FDSandbox.
//

import SwiftUI
import Combine
import UIKit

struct FDSDKVersion: Comparable, Hashable, Codable, CustomStringConvertible {
    var major: Int, minor: Int, patch: Int
    static let target = FDSDKVersion(major: 27, minor: 1, patch: 0)
    /// Written when an app has to go back to the legacy interface but its real SDK is unknown.
    static let legacyFallback = FDSDKVersion(major: 26, minor: 0, patch: 0)

    static func < (a: FDSDKVersion, b: FDSDKVersion) -> Bool {
        (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch)
    }
    var description: String { patch == 0 ? "\(major).\(minor)" : "\(major).\(minor).\(patch)" }
    var triple: [NSNumber] { [major, minor, patch].map { NSNumber(value: $0) } }
}

struct FDInstalledApp: Identifiable, Hashable {
    let id: String
    let name: String
    let signer: String
    let storeSigned: Bool
    let sdk: FDSDKVersion
    let container: String

    init(_ r: FDAppRecord) {
        container = r.containerUUID
        id = r.bundleID
        name = r.name
        signer = r.signer
        storeSigned = r.storeSigned
        sdk = FDSDKVersion(major: r.sdkMajor, minor: r.sdkMinor, patch: r.sdkPatch)
    }
}

enum FDAppFilter: String, CaseIterable, Identifiable {
    case all, legacy, forced, native
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return L("Все")
        case .legacy: return L("Старый SDK")
        case .forced: return L("Включено")
        case .native: return L("Актуальные")
        }
    }
    var symbol: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .legacy: return "clock.arrow.circlepath"
        case .forced: return "bolt.fill"
        case .native: return "checkmark.seal"
        }
    }
}

/// The SDK an app had before it was forced. Kept for as long as that install of the app
/// exists (same bundle container), so a revert can always be repeated.
struct FDOriginalSDK: Codable, Hashable {
    var sdk: FDSDKVersion
    var container: String
    var guessed: Bool

    func matches(_ app: FDInstalledApp) -> Bool { container.isEmpty || container == app.container }
}

enum FDAppStatus {
    case native        // built with >= target SDK by its developer
    case forced        // we forced it and it's still forced
    case drifted       // we forced it but an update/rebuild reset it
    case revertPending // switched off, but the cache still (or again) holds the forced SDK
    case legacy        // old SDK, not forced

    var label: String {
        switch self {
        case .native: return L("Актуальный")
        case .forced: return L("Включено")
        case .drifted: return L("Нужно заново")
        case .revertPending: return L("Откат ожидает")
        case .legacy: return L("Старый SDK")
        }
    }
    var tint: Color {
        switch self {
        case .native: return .secondary
        case .forced: return .green
        case .drifted: return .orange
        case .revertPending: return .orange
        case .legacy: return .blue
        }
    }
}

/// Force Duo's own bookkeeping, kept in UserDefaults and mirrored in the keychain. The keychain
/// copy outlives deleting and reinstalling the app, which is when the defaults copy is lost.
private struct FDSavedState: Codable {
    var forced: [String]
    var originals: [String: FDOriginalSDK]
}

private enum FDStateStore {
    private static let service = "SwissKnife.ForceDuo.state"
    private static let account = "v2"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    private static func keychainLoad() -> FDSavedState? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(FDSavedState.self, from: data)
    }

    private static func keychainSave(_ data: Data) {
        let attributes: [String: Any] = [kSecValueData as String: data,
                                         kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
        }
    }

    static func load() -> FDSavedState {
        let defaults = UserDefaults.standard
        var state = FDSavedState(forced: [], originals: [:])
        if let data = defaults.data(forKey: "forceduo.state.v2"),
           let saved = try? JSONDecoder().decode(FDSavedState.self, from: data) {
            state = saved
        }
        if let kept = keychainLoad() {
            for (id, original) in kept.originals where state.originals[id] == nil { state.originals[id] = original }
            if state.forced.isEmpty { state.forced = kept.forced }
        }
        return state
    }

    static func save(_ state: FDSavedState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: "forceduo.state.v2")
        keychainSave(data)
    }
}

@MainActor
final class FDAppCatalog: ObservableObject {
    @Published var apps: [FDInstalledApp] = []
    @Published var loading = false
    @Published var applying = false
    @Published var errorMessage: String?
    @Published var resultMessage: String?
    @Published var storePath: String?
    @Published var engineLog = ""
    @Published var icons: [String: UIImage] = [:]

    /// What the user wants enabled (UI toggles).
    @Published var selection: Set<String> = []
    /// Apps the user has switched on, as persisted after a successful apply.
    @Published private(set) var forced: Set<String>
    /// Original SDK of each app before we touched it. Never dropped while that install exists.
    @Published private(set) var originals: [String: FDOriginalSDK]

    @Published var reloading = false
    @Published var reloadMessage: String?
    @Published var reloadSucceeded = false

    private var scannedBackups = ""

    init() {
        let state = FDStateStore.load()
        forced = Set(state.forced)
        originals = state.originals
        selection = Set(state.forced)
    }

    private func original(of app: FDInstalledApp) -> FDOriginalSDK? {
        guard let record = originals[app.id], record.matches(app) else { return nil }
        return record
    }

    func status(of app: FDInstalledApp) -> FDAppStatus {
        if original(of: app) != nil || forced.contains(app.id) {
            if app.sdk == .target { return forced.contains(app.id) ? .forced : .revertPending }
            if app.sdk < .target { return forced.contains(app.id) ? .drifted : .legacy }
            return .native
        }
        return app.sdk >= .target ? .native : .legacy
    }

    func canToggle(_ app: FDInstalledApp) -> Bool { status(of: app) != .native }

    /// An app that sits exactly on the forced SDK with no record of ours: either really built with
    /// it, or forced by a copy whose data is gone. Only the user can tell.
    func canMarkLegacy(_ app: FDInstalledApp) -> Bool {
        app.sdk == .target && original(of: app) == nil && !forced.contains(app.id)
    }

    func canUnmarkLegacy(_ app: FDInstalledApp) -> Bool {
        app.sdk == .target && original(of: app)?.guessed == true && !forced.contains(app.id)
    }

    var unknownTargetApps: [FDInstalledApp] { apps.filter(canMarkLegacy) }

    func markLegacy(_ list: [FDInstalledApp]) {
        for app in list where canMarkLegacy(app) {
            originals[app.id] = FDOriginalSDK(sdk: .legacyFallback, container: app.container, guessed: true)
            selection.remove(app.id)
        }
        persist()
    }

    func unmarkLegacy(_ app: FDInstalledApp) {
        guard canUnmarkLegacy(app) else { return }
        originals[app.id] = nil
        persist()
    }

    func apps(for filter: FDAppFilter, search: String) -> [FDInstalledApp] {
        apps.filter { app in
            let s = status(of: app)
            let passes: Bool
            switch filter {
            case .all: passes = true
            case .legacy: passes = (s == .legacy || s == .drifted)
            case .forced: passes = (s == .forced || s == .drifted || s == .revertPending)
            case .native: passes = (s == .native)
            }
            guard passes else { return false }
            guard !search.isEmpty else { return true }
            return app.name.localizedCaseInsensitiveContains(search) || app.id.localizedCaseInsensitiveContains(search)
        }
    }

    func count(_ filter: FDAppFilter) -> Int { apps(for: filter, search: "").count }

    /// bundleID -> desired SDK for every record that has to change.
    var pendingChanges: [String: FDSDKVersion] {
        var changes: [String: FDSDKVersion] = [:]
        for app in apps {
            let wanted = selection.contains(app.id)
            if wanted, app.sdk < .target {
                changes[app.id] = .target
            } else if !wanted, app.sdk == .target, let record = original(of: app), record.sdk < .target {
                changes[app.id] = record.sdk
            } else if !wanted, app.sdk == .target, forced.contains(app.id), original(of: app) == nil {
                changes[app.id] = .legacyFallback
            }
        }
        return changes
    }

    func binding(for app: FDInstalledApp) -> Binding<Bool> {
        Binding(
            get: { self.selection.contains(app.id) },
            set: { on in
                if on { self.selection.insert(app.id) } else { self.selection.remove(app.id) }
            })
    }

    func selectAllLegacy() {
        for app in apps where status(of: app) == .legacy || status(of: app) == .drifted { selection.insert(app.id) }
    }

    func deselectAll() { selection.removeAll() }

    func reload() async {
        loading = true
        errorMessage = nil
        defer { loading = false }
        let result: Result<[FDInstalledApp], Error> = await Task.detached {
            do {
                return .success(try FDEngine.shared.loadApps()
                    .filter { !($0.signer.isEmpty && $0.bundleID.hasPrefix("com.apple.")) }
                    .map(FDInstalledApp.init))
            } catch {
                return .failure(error)
            }
        }.value
        engineLog = FDEngine.shared.lastLog
        storePath = FDEngine.shared.storePath
        switch result {
        case .success(let list):
            apps = list
            reconcile()
            await recoverFromBackups()
            await loadIcons()
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func reconcile() {
        let byID = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        for (id, record) in originals {
            guard let app = byID[id] else { originals[id] = nil; continue }
            if !record.matches(app) {
                originals[id] = nil
                if app.sdk >= .target { forced.remove(id); selection.remove(id) }
            } else if record.container.isEmpty {
                originals[id]?.container = app.container
            }
        }
        forced = forced.filter { byID[$0] != nil }
        for app in apps where app.sdk < .target {
            if forced.contains(app.id) || (originals[app.id] != nil && originals[app.id]?.guessed == false) {
                originals[app.id] = FDOriginalSDK(sdk: app.sdk, container: app.container, guessed: false)
            }
        }
        selection = selection.filter { byID[$0] != nil }
        persist()
    }

    private func recoverFromBackups() async {
        let unknown = apps.filter { $0.sdk == .target && original(of: $0) == nil }
        guard !unknown.isEmpty else { return }
        let containers = Dictionary(uniqueKeysWithValues: unknown.map { ($0.id, $0.container) })
        let signature = FDEngine.shared.backupSignature() + "|" + containers.keys.sorted().joined(separator: ",")
        guard signature != scannedBackups else { return }
        scannedBackups = signature
        let found = await Task.detached { FDEngine.shared.backupSDKs(forContainers: containers) }.value
        var recovered = 0
        for app in unknown {
            guard let triple = found[app.id], triple.count == 3 else { continue }
            let sdk = FDSDKVersion(major: triple[0].intValue, minor: triple[1].intValue, patch: triple[2].intValue)
            guard sdk < .target else { continue }
            originals[app.id] = FDOriginalSDK(sdk: sdk, container: app.container, guessed: false)
            forced.insert(app.id)
            selection.insert(app.id)
            recovered += 1
        }
        if recovered > 0 {
            engineLog += "bk=\(recovered)\n"
            persist()
        }
    }

    func apply() async {
        let changes = pendingChanges
        guard !changes.isEmpty else { return }
        applying = true
        defer { applying = false }
        for app in apps where changes[app.id] == .target && original(of: app) == nil {
            originals[app.id] = FDOriginalSDK(sdk: app.sdk, container: app.container, guessed: false)
        }
        persist()
        let payload = changes.mapValues { $0.triple }
        let result: Result<String, Error> = await Task.detached {
            do { return .success(try FDEngine.shared.applyVersions(payload, dryRun: false)) } catch { return .failure(error) }
        }.value
        engineLog = FDEngine.shared.lastLog
        switch result {
        case .success(let summary):
            for (id, version) in changes where version != .target { forced.remove(id) }
            for (id, version) in changes where version == .target { forced.insert(id) }
            persist()
            await reloadLaunchServices()
            let applyLog = engineLog
            if reloadSucceeded {
                resultMessage = summary + "\n" + L("Нажмите Respring, чтобы приложения загрузили новый интерфейс. Перезагрузка не нужна.")
            } else {
                resultMessage = summary + "\n" + (reloadMessage ?? "") + "\n"
                    + L("Перезагрузите iPhone, чтобы приложения получили новый интерфейс.")
                    + "\n" + L("Если приложение не изменилось после перезагрузки — откройте Force Duo и примените ещё раз.")
            }
            engineLog = applyLog
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
        await reload()
    }

    func reloadLaunchServices() async {
        reloading = true
        defer { reloading = false }
        let result: Result<String, Error> = await Task.detached {
            do { return .success(try FDEngine.shared.reloadLaunchServices()) } catch { return .failure(error) }
        }.value
        engineLog += FDEngine.shared.lastLog
        switch result {
        case .success(let text): reloadMessage = text; reloadSucceeded = true
        case .failure(let error): reloadMessage = error.localizedDescription; reloadSucceeded = false
        }
    }

    private func persist() {
        FDStateStore.save(FDSavedState(forced: forced.sorted(), originals: originals))
    }
}

// MARK: - Icons

/// Fetches app icons by bundle ID from the public App Store lookup API and caches them on disk.
/// Sideloaded apps that are not on the App Store fall back to the letter avatar.
enum FDIconStore {
    private static let missKey = "forceduo.iconMisses"
    private static let retryAfter: TimeInterval = 3 * 24 * 3600

    static let directory: URL = {
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ForceDuoAppIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private static func file(_ id: String) -> URL {
        directory.appendingPathComponent(id.replacingOccurrences(of: "/", with: "_") + ".png")
    }

    static func cached(_ id: String) -> UIImage? { UIImage(contentsOfFile: file(id).path) }

    static func recentlyMissed(_ id: String) -> Bool {
        guard let misses = UserDefaults.standard.dictionary(forKey: missKey) as? [String: Double],
              let when = misses[id] else { return false }
        return Date().timeIntervalSince1970 - when < retryAfter
    }

    static func markMissed(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        var misses = UserDefaults.standard.dictionary(forKey: missKey) as? [String: Double] ?? [:]
        let now = Date().timeIntervalSince1970
        for id in ids { misses[id] = now }
        UserDefaults.standard.set(misses, forKey: missKey)
    }

    private struct Lookup: Decodable {
        struct Item: Decodable {
            let bundleId: String?
            let artworkUrl512: String?
            let artworkUrl100: String?
            let artworkUrl60: String?
        }
        let results: [Item]
    }

    private static var storefronts: [String] {
        var list: [String] = []
        if let region = Locale.current.regionCode?.lowercased() { list.append(region) }
        if !list.contains("us") { list.append("us") }
        return list
    }

    static func fetch(_ id: String) async -> UIImage? {
        let session = URLSession.shared
        for country in storefronts {
            var components = URLComponents(string: "https://itunes.apple.com/lookup")!
            components.queryItems = [
                URLQueryItem(name: "bundleId", value: id),
                URLQueryItem(name: "country", value: country),
                URLQueryItem(name: "entity", value: "software"),
            ]
            guard let url = components.url,
                  let (data, _) = try? await session.data(from: url),
                  let item = (try? JSONDecoder().decode(Lookup.self, from: data))?.results
                    .first(where: { $0.bundleId == nil || $0.bundleId?.caseInsensitiveCompare(id) == .orderedSame }),
                  var artwork = item.artworkUrl512 ?? item.artworkUrl100 ?? item.artworkUrl60
            else { continue }
            if let range = artwork.range(of: #"\d+x\d+bb\.(jpg|png)$"#, options: .regularExpression) {
                artwork.replaceSubrange(range, with: "180x180bb.png")
            }
            guard let imageURL = URL(string: artwork),
                  let (imageData, _) = try? await session.data(from: imageURL),
                  let image = UIImage(data: imageData) else { continue }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let icon = UIGraphicsImageRenderer(size: CGSize(width: 180, height: 180), format: format).image { _ in
                image.draw(in: CGRect(x: 0, y: 0, width: 180, height: 180))
            }
            if let png = icon.pngData() { try? png.write(to: file(id), options: .atomic) }
            return icon
        }
        return nil
    }
}

extension FDAppCatalog {
    func loadIcons() async {
        let ids = apps.map(\.id).filter { icons[$0] == nil }
        for id in ids {
            if let image = FDIconStore.cached(id) { icons[id] = image }
        }
        let remaining = ids.filter { icons[$0] == nil && !FDIconStore.recentlyMissed($0) }
        guard !remaining.isEmpty else { return }
        var misses: [String] = []
        await withTaskGroup(of: (String, UIImage?).self) { group in
            var queue = remaining.makeIterator()
            for _ in 0..<6 {
                guard let id = queue.next() else { break }
                group.addTask { (id, await FDIconStore.fetch(id)) }
            }
            while let (id, image) = await group.next() {
                if let image { icons[id] = image } else { misses.append(id) }
                if let next = queue.next() {
                    group.addTask { (next, await FDIconStore.fetch(next)) }
                }
            }
        }
        FDIconStore.markMissed(misses)
    }
}
