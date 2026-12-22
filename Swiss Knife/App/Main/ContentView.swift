import Darwin
import SwiftUI
import UniformTypeIdentifiers

nonisolated enum ExploitEngine: String, CaseIterable, Identifiable {
    case darkSword = "DarkSword"
    case macDirtyCow = "MacDirtyCow"
    case kfd = "KFD"
    case escape = "Escape"
    case worseQuery = "WorseQuery"
    case hotd0g = "hotd0g"
    case jailbreak = "Jailbreak"
    case airlift = "Airlift"
    case sparseRestore = "SparseRestore"
    case bookRestore = "BookRestore"
    case posterRestore = "PosterRestore"
    case dopamine = "Dopamine"
    var id: String { self.rawValue }
}

nonisolated enum ExploitFeature: CaseIterable {
    case resolution
    case passcode
    case wallpapers
    case fonts
    case lockscreenFootnote
    case mobileGestalt
    case walletCard
}

extension ExploitEngine {
    nonisolated func supports(_ feature: ExploitFeature, sandboxReady: Bool = true) -> Bool {
        let dopamineRooted = self == .dopamine && DopamineEngine.isRooted
        if feature == .resolution { return self == .hotd0g || self == .jailbreak || dopamineRooted }
        if feature == .mobileGestalt { return self == .hotd0g || self == .jailbreak || dopamineRooted }
        if self == .jailbreak { return true }
        if self == .dopamine { return dopamineRooted }
        if self == .bookRestore { return feature == .passcode }

        switch feature {
        case .mobileGestalt:
            return self == .hotd0g || self == .jailbreak
        case .resolution:
            return self == .hotd0g
        case .passcode:
            switch self {
            case .darkSword, .airlift, .sparseRestore, .macDirtyCow, .hotd0g, .kfd:
                return true
            case .escape, .worseQuery, .bookRestore, .posterRestore, .jailbreak, .dopamine:
                return false
            }
        case .wallpapers:
            switch self {
            case .darkSword, .airlift, .escape, .worseQuery, .hotd0g, .posterRestore:
                return true
            case .sparseRestore, .bookRestore, .macDirtyCow, .kfd, .jailbreak, .dopamine:
                return false
            }
        case .fonts:
            switch self {
            case .darkSword, .macDirtyCow, .kfd:
                return true
            case .airlift, .sparseRestore, .bookRestore, .escape, .worseQuery, .hotd0g, .posterRestore, .jailbreak, .dopamine:
                return false
            }
        case .lockscreenFootnote:
            switch self {
            case .darkSword, .kfd, .macDirtyCow:
                return true
            case .airlift, .sparseRestore, .bookRestore, .escape, .worseQuery, .hotd0g, .posterRestore, .jailbreak, .dopamine:
                return false
            }
        case .walletCard:
            switch self {
            case .hotd0g:
                return true
            case .darkSword, .macDirtyCow, .kfd, .escape, .worseQuery, .airlift, .sparseRestore, .bookRestore, .posterRestore, .jailbreak, .dopamine:
                return false
            }
        }
    }

    static var selected: ExploitEngine {
        ExploitEngine(rawValue: UserDefaults.standard.string(forKey: "selectedExploitEngine") ?? "") ?? .darkSword
    }
}

enum FluidSpring {
    static let pressExpand = Animation.spring(response: 0.13, dampingFraction: 0.90, blendDuration: 0)
    static let interactive = Animation.spring(response: 0.16, dampingFraction: 1.0, blendDuration: 0)
    static let snappy = Animation.spring(response: 0.26, dampingFraction: 1.0, blendDuration: 0)
    static let smooth = Animation.spring(response: 0.36, dampingFraction: 1.0, blendDuration: 0)
    static let liquid = Animation.spring(response: 0.34, dampingFraction: 0.72, blendDuration: 0)
}

enum Metrics {
    static let tileSize: CGFloat = 30
    static let tileRadiusRatio: CGFloat = 0.28
    static let cardRadius: CGFloat = 16
    static let formRowInsets = EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
}

func tileGradient(_ color: Color) -> LinearGradient {
    LinearGradient(
        colors: [color.opacity(0.85), color],
        startPoint: .top,
        endPoint: .bottom
    )
}

struct FluidPressButtonStyle: ButtonStyle {
    var scaleAmount: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scaleAmount : 1.0)
            .opacity(configuration.isPressed ? 0.84 : 1.0)
            .animation(FluidSpring.interactive, value: configuration.isPressed)
    }
}

struct AdaptivePalette {
    let isDark: Bool
    var accent: Color { .accentColor }
    var canvasBackground: Color { Color(.systemGroupedBackground) }
    var cardBackground: Color { Color(.secondarySystemGroupedBackground) }
    var borderColor: Color { Color(.separator) }
}

typealias PasscodeFluidSpring = FluidSpring
typealias PosterFluidSpring = FluidSpring
typealias PasscodeFluidPressButtonStyle = FluidPressButtonStyle
typealias PosterFluidPressButtonStyle = FluidPressButtonStyle

struct IconTile<Glyph: View>: View {
    var tint: Color
    var size: CGFloat = Metrics.tileSize
    @ViewBuilder var glyph: () -> Glyph

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * Metrics.tileRadiusRatio, style: .continuous)
                .fill(tileGradient(tint))
            glyph()
        }
        .frame(width: size, height: size)
    }
}

struct ActionRowLabel: View {
    let title: String
    var subtitle: String? = nil
    let systemImage: String
    var tint: Color = .accentColor
    var titleColor: Color = .primary
    var isEmphasized: Bool = false
    var isBusy: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            IconTile(tint: tint) {
                if isBusy {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.7)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: Metrics.tileSize * 0.5, weight: .semibold))
                        .foregroundColor(.white)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.body.weight(isEmphasized ? .semibold : .regular))
                    .foregroundColor(titleColor)
                if let subtitle = subtitle, !subtitle.isEmpty {
                    Text(L(subtitle))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, subtitle == nil ? 2 : 4)
        .animation(FluidSpring.snappy, value: isBusy)
    }
}

struct CustomSectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(L(title))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)
        }
        .textCase(nil)
        .padding(.leading, 4)
        .padding(.bottom, 4)
    }
}

struct AppStyledIcon: View {
    let systemName: String
    let backgroundColor: Color
    var iconColor: Color = .white
    var size: CGFloat = 32

    var body: some View {
        IconTile(tint: backgroundColor, size: size) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundColor(iconColor)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var mgr: SwissKnifeManager
    @ObservedObject private var logger = globallogger
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("selectedMethod") private var selectedmethod: method = .hybrid

    @AppStorage("selectedExploitEngine") private var selectedExploitRaw: String = ExploitEngine.darkSword.rawValue
    @AppStorage("unlockAllExploits") private var unlockAllExploits: Bool = false
    @AppStorage("debugMockIOSVersion") private var debugMockIOSVersion: String = ""
    @AppStorage("selectedPasscodeLanguage") private var selectedLanguage: String = ""

    private var theme: AdaptivePalette {
        AdaptivePalette(isDark: colorScheme == .dark)
    }

    @State private var hasAppGroup: Bool = false
    @State private var activeNavigationRoute: ActiveRoute? = nil

    enum ActiveRoute: Hashable {
        case passcode
        case wallpaper
    }
    @State private var cachedEngines: [ExploitEngine] = []
    @State private var dlingkcache: Bool = false
    @State private var exploitErrorMessage: String? = nil
    @State private var hotd0gReady: Bool = false
    @State private var hotd0gBusy: Bool = false
    @State private var hotd0gErrorMessage: String? = nil
    @State private var kfdSupported: Bool = false
    @State private var kfdReady: Bool = false
    @State private var kfdBusy: Bool = false
    @State private var kfdErrorMessage: String? = nil
    @State private var dopamineSupported: Bool = false
    @State private var dopamineBusy: Bool = false
    @State private var dopamineErrorMessage: String? = nil
    @State private var dopamineLog: String? = nil

    private var activeEngines: [ExploitEngine] {
        unlockAllExploits ? ExploitEngine.allCases : cachedEngines
    }

    private var selectedExploit: ExploitEngine? {
        let engines = activeEngines
        if engines.contains(where: { $0.rawValue == selectedExploitRaw }) {
            return ExploitEngine(rawValue: selectedExploitRaw)
        }
        return engines.first
    }

    init() {
        globallogger.capture()
    }

    var body: some View {
        NavigationView {
            ZStack {
                theme.canvasBackground
                    .ignoresSafeArea()

                List {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Swiss Knife")
                            .font(.system(size: 34, weight: .bold))
                            .kerning(-0.7)
                            .foregroundColor(.primary)

                        AuthorBannerView()
                    }
                    .listRowBackground(Color.clear)
                    .hideRowSeparatorCompat()
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))

                    DeviceStatusHeaderView(mgr: mgr)
                        .listRowBackground(Color.clear)
                        .hideRowSeparatorCompat()
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))

                    exploitEngineSection

                    if selectedExploit == .darkSword {
                        manualExploitControlSection
                    }

                    if selectedExploit == .airlift || selectedExploit == .sparseRestore || selectedExploit == .bookRestore {
                        AirliftStatusView(mgr: mgr)
                    }

                    if selectedExploit == .hotd0g {
                        hotd0gExploitControlSection
                    }

                    if selectedExploit == .kfd {
                        kfdStatusSection
                    }

                    if selectedExploit == .dopamine {
                        dopamineControlSection
                    }

                    exploitStatusSection

                    if selectedExploit?.supports(.passcode, sandboxReady: mgr.sbxready) == true {
                        passcodeThemeSection
                    }

                    if selectedExploit?.supports(.wallpapers, sandboxReady: mgr.sbxready) == true || selectedExploit == .darkSword {
                        wallpaperSection
                    }

                    if selectedExploit?.supports(.resolution, sandboxReady: mgr.sbxready) == true {
                        resolutionSection
                    }

                    if selectedExploit?.supports(.lockscreenFootnote, sandboxReady: mgr.sbxready) == true {
                        lockscreenFootnoteSection
                    }

                    if selectedExploit?.supports(.fonts, sandboxReady: mgr.sbxready) == true {
                        fontSection
                    }

                    if selectedExploit?.supports(.mobileGestalt, sandboxReady: mgr.sbxready) == true {
                        mobileGestaltSection
                    }

                    if selectedExploit?.supports(.walletCard, sandboxReady: mgr.sbxready) == true {
                        walletCardSection
                    }

                    if selectedExploit == .worseQuery || selectedExploit == .hotd0g {
                        forceDuoSection
                    }

                    dataCenterSection

                    actionsSection

                    systemLogsSection
                }
                .listStyle(.insetGrouped)
                .environment(\.defaultMinListHeaderHeight, 10)
                .scrollBackgroundHiddenCompat()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if selectedLanguage.isEmpty {
                    selectedLanguage = AppLocalization.systemPasscodeLanguageCode
                }
                recomputeEnginesAsync()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SwissKnifeOpenImportedFile"))) { notification in
                if let url = notification.object as? URL {
                    let ext = notification.userInfo?["type"] as? String ?? url.pathExtension.lowercased()
                    if ext == "passthm" {
                        activeNavigationRoute = .passcode
                        _Concurrency.Task {
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            NotificationCenter.default.post(name: NSNotification.Name("SwissKnifeApplyPassthmFile"), object: url)
                        }
                    } else if ext == "tendies" {
                        activeNavigationRoute = .wallpaper
                        _Concurrency.Task {
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            NotificationCenter.default.post(name: NSNotification.Name("SwissKnifeApplyTendiesFile"), object: url)
                        }
                    }
                }
            }
            .compatibleOnChange(of: unlockAllExploits) { _, _ in
                recomputeEnginesAsync()
            }
            .compatibleOnChange(of: debugMockIOSVersion) { _, _ in
                recomputeEnginesAsync()
            }
            .compatibleOnChange(of: selectedExploitRaw) { oldValue, newValue in
                ExploitLog.info("Swiss Knife", "Выбран движок: \(newValue).", category: .app)
                if oldValue == ExploitEngine.kfd.rawValue, newValue != oldValue {
                    KFDEngine.shutdown()
                    kfdReady = false
                    kfdBusy = false
                    kfdErrorMessage = nil
                }
            }
            .compatibleOnChange(of: mgr.dsready) { _, ready in
                if ready { handleKernelReady() }
            }
            .compatibleOnChange(of: mgr.hasOffsets) { _, hasOffsets in
                if hasOffsets && mgr.dsready { initializeSystemIfNeeded() }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func recomputeEnginesAsync() {
        let forceUnlockAll = unlockAllExploits
        let mockVersion = debugMockIOSVersion
        let bundleID = Bundle.main.bundleIdentifier ?? "com.werpon.swissknife"
        let sysOS = ProcessInfo.processInfo.operatingSystemVersion

        DispatchQueue.global(qos: .userInitiated).async {
            let appGroupAvailable = Self.checkAppGroupAvailability(bundleID: bundleID)
            let os = Self.resolveOSVersion(mockVersion: mockVersion, fallback: sysOS)
            let machine = DeviceIdentityReader.pairingValues(keys: ["ProductType"])
                .first(where: { $0.hasPrefix("iPhone") || $0.hasPrefix("iPad") })
                ?? Self.readSysctlString("hw.machine")
            let localBuild = Self.readSysctlString("kern.osversion")
            let pairingBuild = Self.readPairingBuildVersion()
            let airliftBuild = pairingBuild ?? localBuild

            var engines: [ExploitEngine] = []
            if Self.isDarkSwordSupported(os: os, machine: machine) { engines.append(.darkSword) }
            if Self.isMacDirtyCowSupported(os: os) { engines.append(.macDirtyCow) }
            if Self.isEscapeSupported(os: os) { engines.append(.escape) }
            if Self.isWorseQuerySupported(os: os, build: localBuild, hasAppGroup: appGroupAvailable) { engines.append(.worseQuery) }
            if Self.isJailbreakSupported() { engines.append(.jailbreak) }
            if Self.isAirLiftSupported(os: os, build: airliftBuild) { engines.append(.airlift) }
            if SparseRestoreEngine.isSupported(os: os, build: airliftBuild) { engines.append(.sparseRestore) }
            if BookRestoreEngine.isSupported(os: os, build: airliftBuild) { engines.append(.bookRestore) }
            if Hotd0gEngine.isSupported(os: os) { engines.append(.hotd0g) }
            let kfdSupported = KFDEngine.isSupported
            if kfdSupported { engines.append(.kfd) }
            if PosterRestoreEngine.isSupported(os: os) { engines.append(.posterRestore) }
            let dopamineSupported = DopamineEngine.isSupported
            if dopamineSupported { engines.append(.dopamine) }

            let availableEngines = engines
            let finalEngines = forceUnlockAll ? ExploitEngine.allCases : availableEngines
            ExploitLog.info(
                "Swiss Knife",
                "Проверка движков завершена: доступно \(availableEngines.map(\.rawValue).joined(separator: ", ")); показано \(finalEngines.map(\.rawValue).joined(separator: ", ")).",
                category: .app
            )

            DispatchQueue.main.async {
                self.hasAppGroup = appGroupAvailable
                self.cachedEngines = availableEngines
                self.kfdSupported = kfdSupported
                self.kfdReady = KFDEngine.isReady
                self.dopamineSupported = dopamineSupported
                if !finalEngines.contains(where: { $0.rawValue == self.selectedExploitRaw }),
                   let first = finalEngines.first {
                    self.selectedExploitRaw = first.rawValue
                }
            }
        }
    }

    private var enginePicker: some View {
        Picker("Эксплойт", selection: $selectedExploitRaw) {
            ForEach(activeEngines) { engine in
                Text(engine == .macDirtyCow ? "MDC" : engine.rawValue).tag(engine.rawValue)
            }
        }
    }

    private var exploitEngineSection: some View {
        Section(header: CustomSectionHeader(title: "Движок эксплойта", icon: "cpu")) {
            if activeEngines.isEmpty {
                ActionRowLabel(
                    title: "Нет подтверждённого движка",
                    subtitle: "Для этой версии iOS или конфигурации устройства нет поддерживаемого эксплойта",
                    systemImage: "exclamationmark.triangle.fill",
                    tint: .orange
                )
                .padding(.vertical, 6)
            } else {
                Group {
                    if activeEngines.count > 4 {
                        enginePicker.pickerStyle(.menu)
                    } else {
                        enginePicker.pickerStyle(.segmented)
                    }
                }
                .padding(.vertical, 6)
            }

            Toggle(isOn: $unlockAllExploits.animation(FluidSpring.snappy)) {
                ActionRowLabel(
                    title: "Открыть все эксплойты",
                    subtitle: "Показывать все движки без проверки прав и версии iOS",
                    systemImage: "lock.open.fill",
                    tint: .orange
                )
            }
        }
    }

    private var manualExploitControlSection: some View {
        Section(header: CustomSectionHeader(title: "Управление эксплойтом", icon: "checkmark.shield")) {
            let isRunning = mgr.dsrunning || mgr.vfsrunning || mgr.sbxrunning || dlingkcache
            let isReady = (mgr.vfsready && mgr.sbxready) || (mgr.dsready && mgr.hasOffsets)

            if isReady {
                ActionRowLabel(
                    title: "Эксплойт активен",
                    subtitle: "Система успешно подготовлена",
                    systemImage: "checkmark.shield.fill",
                    tint: .green,
                    titleColor: .green
                )
            } else if isRunning {
                ActionRowLabel(
                    title: "Выполнение...",
                    subtitle: currentStageDescription,
                    systemImage: "gearshape.fill",
                    isBusy: true
                )
            } else {
                Button(action: { startExploitManually() }) {
                    ActionRowLabel(
                        title: "Запустить эксплойт",
                        subtitle: "Нажмите для инициализации движка DarkSword",
                        systemImage: "play.circle.fill"
                    )
                }
            }
        }
    }

    private static func resolveOSVersion(mockVersion: String, fallback: OperatingSystemVersion) -> (major: Int, minor: Int, patch: Int) {
        if !mockVersion.isEmpty {
            let parts = mockVersion.split(separator: ".").map { Int($0) ?? 0 }
            let major = parts.count > 0 ? parts[0] : 0
            let minor = parts.count > 1 ? parts[1] : 0
            let patch = parts.count > 2 ? parts[2] : 0
            if major > 0 {
                return (major, minor, patch)
            }
        }
        return (fallback.majorVersion, fallback.minorVersion, fallback.patchVersion)
    }

    private static func checkAppGroupAvailability(bundleID: String) -> Bool {
        let fm = FileManager.default
        var identifiers: [String] = [
            "group.com.jbdotparty.Erosion.WQ",
            "group.\(bundleID)",
            "group.com.jbdotparty.Erosion"
        ]

        if let task = SecTaskCreateFromSelf(nil),
           let entitledGroups = SecTaskCopyValueForEntitlement(task, "com.apple.security.application-groups" as CFString, nil) as? [String] {
            identifiers = entitledGroups + identifiers
        }

        var seen = Set<String>()
        for groupID in identifiers where !groupID.isEmpty && seen.insert(groupID).inserted {
            if fm.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil {
                return true
            }
        }
        return false
    }

    private static func readSysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let value = String(cString: buffer).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private static func readPairingBuildVersion() -> String? {
        let path = PairingController.pairingFilePath()
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let build = (plist["BuildVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !build.isEmpty else { return nil }
        return build
    }

    private static func isWorseQuerySupported(
        os: (major: Int, minor: Int, patch: Int),
        build: String?,
        hasAppGroup: Bool
    ) -> Bool {
        guard hasAppGroup else { return false }
        if os.major == 26 {
            return os.minor < 7 || (os.minor == 7 && os.patch <= 3)
        }
        guard os.major == 27 else { return false }
        if os.minor < 2 { return true }
        if os.minor == 2 { return os.patch <= 1 }
        return os.minor == 3 && build?.caseInsensitiveCompare("24C5037i") == .orderedSame
    }

    private static func isJailbreakSupported() -> Bool {
        let fm = FileManager.default

        if geteuid() == 0 || getuid() == 0 { return true }
        if fm.fileExists(atPath: "/var/jb") || fm.fileExists(atPath: "/private/var/jb") { return true }

        if let task = SecTaskCreateFromSelf(nil) {
            for key in ["platform-application", "com.apple.private.security.no-sandbox"] {
                if let value = SecTaskCopyValueForEntitlement(task, key as CFString, nil) as? Bool, value {
                    return true
                }
            }
        }

        if (try? fm.contentsOfDirectory(atPath: "/private/var/mobile/Containers/Data/Application")) != nil { return true }
        if (try? fm.contentsOfDirectory(atPath: "/private/var/mobile/Library/Preferences")) != nil { return true }
        if (try? fm.contentsOfDirectory(atPath: "/var/mobile/Containers/Data/Application")) != nil { return true }

        return false
    }

    private static func isMacDirtyCowSupported(os: (major: Int, minor: Int, patch: Int)) -> Bool {
        if os.major == 15 { return true }
        guard os.major == 16 else { return false }
        return os.minor == 0 || (os.minor == 1 && os.patch <= 2)
    }

    private static func isEscapeSupported(os: (major: Int, minor: Int, patch: Int)) -> Bool {
        if os.major == 26 { return true }
        guard os.major == 27 else { return false }
        return os.minor < 2 || (os.minor == 2 && os.patch == 0)
    }

    private static func isDarkSwordSupported(
        os: (major: Int, minor: Int, patch: Int),
        machine: String?
    ) -> Bool {
        if let machine, machine.hasPrefix("iPhone18,") || machine.hasPrefix("iPad17,") {
            return false
        }
        if os.major == 17 { return true }
        if os.major == 18 {
            return os.minor < 7 || (os.minor == 7 && os.patch <= 1)
        }
        return os.major == 26 && os.minor == 0 && os.patch <= 1
    }

    private static func isAirLiftSupported(
        os: (major: Int, minor: Int, patch: Int),
        build: String?
    ) -> Bool {
        if (18...26).contains(os.major) { return true }
        guard os.major == 27 else { return false }
        if os.minor == 0 { return os.patch <= 1 }
        guard os.minor == 2, let build else { return false }
        return ["24B5084k", "24B5089g"].contains(where: {
            $0.caseInsensitiveCompare(build) == .orderedSame
        })
    }

    private func startExploitManually() {
        guard !isdebugged() else {
            ExploitLog.warning("DarkSword", "Запуск заблокирован: приложение под отладчиком.")
            return
        }
        let isReady = (mgr.vfsready && mgr.sbxready) || mgr.dsready
        if isReady {
            if mgr.dsready { handleKernelReady() }
            return
        }
        guard !mgr.dsrunning else { return }
        ExploitLog.info("DarkSword", "Ручной запуск эксплойта из главного экрана.")
        DispatchQueue.global(qos: .userInitiated).async {
            offsets_init()
            DispatchQueue.main.async { self.mgr.run() }
        }
    }

    private func handleKernelReady() {
        guard !mgr.hasOffsets else {
            initializeSystemIfNeeded()
            return
        }
        guard !dlingkcache else { return }
        dlingkcache = true
        DispatchQueue.global(qos: .userInitiated).async {
            let fetched = fetchkcache()
            let dlkc = fetched ? dlkcache() : false
            DispatchQueue.main.async {
                self.mgr.hasOffsets = dlkc
                self.dlingkcache = false
                if dlkc { self.initializeSystemIfNeeded() }
            }
        }
    }

    private func initializeSystemIfNeeded() {
        guard mgr.dsready && mgr.hasOffsets else { return }
        if !mgr.vfsready && !mgr.vfsrunning { mgr.vfsinit() }
        if !mgr.sbxready && !mgr.sbxrunning { mgr.sbxescape() }
    }

    @ViewBuilder
    private var exploitStatusSection: some View {
        let isRunning = mgr.dsrunning || mgr.vfsrunning || mgr.sbxrunning || dlingkcache
        let isReady = (mgr.vfsready && mgr.sbxready) || (mgr.dsready && mgr.hasOffsets)

        if isRunning || (!isReady && mgr.dsrunning) {
            Section(header: CustomSectionHeader(title: "Подготовка системы", icon: "gearshape.2")) {
                RunningProgressBar(
                    isSuccess: isReady,
                    isError: exploitErrorMessage != nil,
                    errorMessage: exploitErrorMessage,
                    customStatus: currentStageDescription,
                    fraction: mgr.dsrunning ? mgr.dsprogress / 100 : nil
                )
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            }
        }
    }

    private var currentStageDescription: String {
        if !mgr.dsready { return L("Обход ограничений песочницы...") }
        else if !mgr.hasOffsets || dlingkcache { return L("Загрузка смещений кэша ядра...") }
        else { return L("Инициализация доступа к файловой системе...") }
    }

    private var hotd0gExploitControlSection: some View {
        Section(header: CustomSectionHeader(title: "Управление эксплойтом", icon: "checkmark.shield")) {
            if hotd0gReady {
                ActionRowLabel(
                    title: "Эксплойт активен",
                    subtitle: "Система успешно подготовлена",
                    systemImage: "checkmark.shield.fill",
                    tint: .green,
                    titleColor: .green
                )
            } else if hotd0gBusy {
                ActionRowLabel(
                    title: "Выполнение...",
                    subtitle: "Запуск hotd0g...",
                    systemImage: "gearshape.fill",
                    isBusy: true
                )
            } else {
                Button(action: startHotd0g) {
                    ActionRowLabel(
                        title: "Запустить эксплойт",
                        subtitle: "Нажмите для инициализации движка hotd0g",
                        systemImage: "play.circle.fill"
                    )
                }
            }

            if let hotd0gErrorMessage, !hotd0gErrorMessage.isEmpty {
                Text(hotd0gErrorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func startHotd0g() {
        guard !hotd0gBusy, !hotd0gReady else { return }
        hotd0gBusy = true
        hotd0gErrorMessage = nil
        ExploitLog.info("hotd0g", "Ручной запуск hotd0g из главного экрана.")
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try Hotd0gEngine.prepare()
                DispatchQueue.main.async {
                    self.hotd0gReady = true
                    self.hotd0gBusy = false
                }
            } catch {
                let message = error.localizedDescription
                ExploitLog.error("hotd0g", "Запуск не удался: \(message)")
                DispatchQueue.main.async {
                    self.hotd0gReady = false
                    self.hotd0gBusy = false
                    self.hotd0gErrorMessage = message
                }
            }
        }
    }

    private var kfdStatusSection: some View {
        Section(header: CustomSectionHeader(title: "Состояние KFD", icon: "cpu")) {
            ActionRowLabel(
                title: kfdReady ? "KFD запущен" : (kfdSupported ? "KFD готов к ручному запуску" : "KFD несовместим с этим устройством"),
                subtitle: kfdSupported
                    ? L("Устройство: %@. Точные offsets найдены. Доступны код-пароль, подпись SpringBoard и системные шрифты с проверкой размера и откатом; обои отключены.", KFDEngine.deviceDescription)
                    : "Нет полного точного совпадения модели iPhone, сборки iOS и версии ядра. Запуск заблокирован до начала эксплойта.",
                systemImage: kfdReady ? "checkmark.shield.fill" : (kfdSupported ? "play.shield.fill" : "xmark.shield.fill"),
                tint: kfdReady ? .green : (kfdSupported ? .orange : .red),
                titleColor: kfdReady ? .green : .primary,
                isBusy: kfdBusy
            )

            if let kfdErrorMessage, !kfdErrorMessage.isEmpty {
                Text(kfdErrorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: kfdReady ? stopKFD : startKFD) {
                ActionRowLabel(
                    title: kfdReady ? "Остановить KFD" : "Запустить KFD",
                    subtitle: kfdReady ? "Закрыть сеанс ядра после завершения операций" : "Запуск выполняется только по вашей команде и может занять некоторое время",
                    systemImage: kfdReady ? "stop.circle.fill" : "play.circle.fill",
                    tint: kfdReady ? .red : .accentColor
                )
            }
            .disabled(kfdBusy || (!kfdSupported && !kfdReady))
        }
    }

    private func startKFD() {
        guard kfdSupported, !kfdBusy, !kfdReady else { return }
        kfdBusy = true
        kfdErrorMessage = nil
        ExploitLog.info("KFD", "Ручной запуск KFD из главного экрана.")
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try KFDEngine.prepare()
                DispatchQueue.main.async {
                    self.kfdReady = true
                    self.kfdBusy = false
                }
            } catch {
                let message = error.localizedDescription
                ExploitLog.error("KFD", "Запуск не удался: \(message)")
                DispatchQueue.main.async {
                    self.kfdReady = false
                    self.kfdBusy = false
                    self.kfdErrorMessage = message
                }
            }
        }
    }

    private func stopKFD() {
        guard !kfdBusy else { return }
        kfdBusy = true
        kfdErrorMessage = nil
        ExploitLog.info("KFD", "Остановка KFD из главного экрана.")
        DispatchQueue.global(qos: .userInitiated).async {
            KFDEngine.shutdown()
            DispatchQueue.main.async {
                self.kfdReady = false
                self.kfdBusy = false
            }
        }
    }

    private var dopamineControlSection: some View {
        Section {
            ActionRowLabel(
                title: dopamineBusy
                    ? "Выполнение kernel-эксплойта…"
                    : (dopamineSupported ? "Dopamine готов к запуску" : "Dopamine не поддерживается"),
                subtitle: dopamineSupported
                    ? L("Эксплойт: %@ · %@", DopamineEngine.preferredExploitName ?? "—", DopamineEngine.deviceDescription)
                    : "Нет kernel-эксплойта для этой модели, версии iOS и сборки.",
                systemImage: dopamineBusy ? "gearshape.fill" : (dopamineSupported ? "checkmark.shield.fill" : "xmark.shield.fill"),
                tint: dopamineSupported ? .green : .red,
                titleColor: dopamineSupported ? .green : .primary,
                isBusy: dopamineBusy
            )

            if !DopamineEngine.hasKernelcache {
                Text(L("Нужен kernelcache: Настройки → Кэш ядра (Kernelcache) → Импортировать файл."))
                    .font(.footnote)
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let dopamineErrorMessage, !dopamineErrorMessage.isEmpty {
                Text(dopamineErrorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let dopamineLog, !dopamineLog.isEmpty {
                DisclosureGroup("Журнал Dopamine") {
                    Text(dopamineLog)
                        .font(.caption.monospaced())
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Button(action: startDopamine) {
                ActionRowLabel(
                    title: "Запустить Dopamine и получить Root",
                    subtitle: "Kernel exploit → XPF offsets → root + no-sandbox + platform binary",
                    systemImage: "play.circle.fill",
                    tint: .accentColor
                )
            }
            .disabled(dopamineBusy || !dopamineSupported || !DopamineEngine.runtimeBundled || !DopamineEngine.hasKernelcache)
        } header: {
            CustomSectionHeader(title: "Dopamine Root", icon: "bolt.shield")
        } footer: {
            Text(L("Используются kernel-эксплойты Dopamine. После успешного запуска приложение переключится в режим Root/Jailbreak, и функции станут доступны напрямую. Права действуют до перезапуска приложения."))
        }
    }

    private func startDopamine() {
        guard !dopamineBusy, dopamineSupported else { return }
        guard DopamineEngine.runtimeBundled else {
            dopamineErrorMessage = DopamineEngineError.runtimeMissing.localizedDescription
            return
        }
        guard let kernelcache = DopamineEngine.kernelcachePath,
              FileManager.default.fileExists(atPath: kernelcache) else {
            dopamineErrorMessage = DopamineEngineError.kernelcacheMissing.localizedDescription
            return
        }

        dopamineBusy = true
        dopamineErrorMessage = nil
        dopamineLog = nil
        ExploitLog.info("Dopamine", "Запуск kernel-эксплойта: \(DopamineEngine.preferredExploitName ?? "—").")

        DispatchQueue.global(qos: .userInitiated).async {
            let result = DopamineEngine.run(kernelcachePath: kernelcache)
            DispatchQueue.main.async {
                self.dopamineBusy = false
                switch result {
                case .success(let log):
                    self.dopamineLog = log
                    self.dopamineErrorMessage = nil
                    ExploitLog.success("Dopamine", "Права root получены, переключаюсь в режим Root/Jailbreak.")
                    if !self.cachedEngines.contains(.jailbreak) {
                        self.cachedEngines.append(.jailbreak)
                    }
                    self.selectedExploitRaw = ExploitEngine.jailbreak.rawValue
                case .failure(let error):
                    self.dopamineErrorMessage = error.localizedDescription
                    ExploitLog.error("Dopamine", "Запуск не удался: \(error.localizedDescription)")
                }
            }
        }
    }

    private var forceDuoSection: some View {
        Section(header: CustomSectionHeader(title: "iPhone Duo / iOS 27", icon: "iphone.gen3.radiowaves.left.and.right")) {
            NavigationLink { ForceDuoView(mgr: mgr) } label: {
                ActionRowLabel(
                    title: "Force Duo (интерфейс iOS 27)",
                    subtitle: "Заставить приложения использовать новый адаптивный интерфейс iPhone Duo вместо iPad-раскладки",
                    systemImage: "iphone.gen3.radiowaves.left.and.right", tint: .pink
                )
            }
        }
    }

    private var resolutionSection: some View {
        let isJailbreakResolution = selectedExploit == .jailbreak
        return Section(header: CustomSectionHeader(
            title: isJailbreakResolution ? "Кастомное разрешение" : "Разрешение экрана",
            icon: "rectangle.dashed"
        )) {
            NavigationLink { ResolutionView(mgr: mgr) } label: {
                ActionRowLabel(
                    title: isJailbreakResolution ? "Кастомное разрешение" : "Настройка разрешения",
                    subtitle: "Пресеты дисплеев и ручной ввод ширины и высоты",
                    systemImage: "rectangle.dashed", tint: .teal
                )
            }
        }
    }

    private var passcodeThemeSection: some View {
        Section(header: CustomSectionHeader(title: "Код-пароль", icon: "lock.shield")) {
            NavigationLink(destination: PasscodeView(mgr: mgr), tag: ActiveRoute.passcode, selection: $activeNavigationRoute) {
                ActionRowLabel(
                    title: "Темы экрана пароля",
                    subtitle: "Создавайте свой стиль кнопок код-пароля",
                    systemImage: "circle.grid.3x3.fill"
                )
            }
        }
    }

    private var wallpaperSection: some View {
        Section(header: CustomSectionHeader(title: "Обои .tendies", icon: "photo.on.rectangle.angled")) {
            NavigationLink(destination: PosterView(mgr: mgr), tag: ActiveRoute.wallpaper, selection: $activeNavigationRoute) {
                ActionRowLabel(
                    title: "Анимированные обои",
                    subtitle: "Импорт пакетов .tendies и сброс коллекций",
                    systemImage: "photo.stack.fill", tint: .purple
                )
            }
        }
    }

    private var lockscreenFootnoteSection: some View {
        Section(header: CustomSectionHeader(title: "Экран блокировки", icon: "text.cursor")) {
            NavigationLink { LockscreenFootnoteView(mgr: mgr) } label: {
                ActionRowLabel(
                    title: "Нижняя подпись",
                    subtitle: "Кастомный текст над индикатором Home Bar",
                    systemImage: "character.cursor.ibeam", tint: .green
                )
            }
        }
    }

    private var fontSection: some View {
        Section(header: CustomSectionHeader(title: "Типографика", icon: "textformat")) {
            NavigationLink { FontCustomizerView(mgr: mgr) } label: {
                ActionRowLabel(
                    title: "Системный шрифт",
                    subtitle: "Замена шрифтов интерфейса iOS",
                    systemImage: "textformat.size", tint: .orange
                )
            }
        }
    }

    private var mobileGestaltSection: some View {
        Section(header: CustomSectionHeader(title: "MobileGestalt", icon: "slider.horizontal.3")) {
            NavigationLink {
                GestaltEditorView()
            } label: {
                ActionRowLabel(
                    title: "Gestalt Editor",
                    subtitle: "Редактирование скрытых функций через MobileGestalt",
                    systemImage: "slider.horizontal.3",
                    tint: .purple
                )
            }
        }
    }

    private var walletCardSection: some View {
        Section(header: CustomSectionHeader(title: "Кошелёк", icon: "creditcard")) {
            NavigationLink { WalletCardView(mgr: mgr) } label: {
                ActionRowLabel(
                    title: "Карты кошелька",
                    subtitle: "Замена изображения карт и пропусков в приложении «Кошелёк»",
                    systemImage: "creditcard.fill", tint: .indigo
                )
            }
        }
    }

    private var dataCenterSection: some View {
        Section(header: CustomSectionHeader(title: "Библиотека", icon: "tray.full")) {
            NavigationLink { DataCenterView() } label: {
                ActionRowLabel(
                    title: "Мои данные",
                    subtitle: "Темы, обои, резервные копии и управление хранилищем",
                    systemImage: "tray.full.fill",
                    tint: .pink
                )
            }
        }
    }

    private var actionsSection: some View {
        Section(header: CustomSectionHeader(title: "Действия", icon: "arrow.clockwise")) {
            Button(action: { mgr.respring() }) {
                ActionRowLabel(
                    title: "Быстрый перезапуск (Respring)",
                    systemImage: "arrow.clockwise.circle.fill",
                    titleColor: theme.accent
                )
            }
        }
    }

    private var systemLogsSection: some View {
        Section(header: CustomSectionHeader(title: "Диагностика", icon: "doc.text")) {
            NavigationLink { LogsView(logger: logger) } label: {
                ActionRowLabel(
                    title: "Системный журнал",
                    subtitle: "Просмотр и экспорт логов работы приложения",
                    systemImage: "text.alignleft", tint: .indigo
                )
            }
        }
    }
}
