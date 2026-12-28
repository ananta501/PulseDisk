import SwiftUI

public enum AppThemeMode: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    public var menuTitle: String {
        switch self {
        case .auto: return "Auto (System)"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum DashboardSection: String, CaseIterable, Identifiable {
    case health = "Health"
    case speedTest = "Speed Test"
    case details = "S.M.A.R.T."
    case activity = "Activity"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .health: return "waveform.path.ecg"
        case .speedTest: return "gauge.with.needle"
        case .details: return "list.bullet.rectangle.portrait"
        case .activity: return "chart.bar"
        }
    }

    public var headerPrompt: String {
        switch self {
        case .health: return "Is this SSD OK?"
        case .speedTest: return "Uncached read & write benchmark"
        case .details: return "S.M.A.R.T. attributes & wear snapshots"
        case .activity: return "Top app disk writers & unified memory swap"
        }
    }

    public var shortcutDigit: String {
        switch self {
        case .health: return "1"
        case .speedTest: return "2"
        case .details: return "3"
        case .activity: return "4"
        }
    }
}

public enum SettingsSheetTab: String, CaseIterable, Identifiable {
    case generalAndWidget = "General & Top Bar"
    case aboutAndMacCheck = "About & Mac Check"
    case forceInstallGuide = "Install & Safety"
    case licenseAndOSS = "Open Source & GPL"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .generalAndWidget: return "menubar.rectangle"
        case .aboutAndMacCheck: return "info.circle"
        case .forceInstallGuide: return "checkmark.shield"
        case .licenseAndOSS: return "doc.text"
        }
    }
}

/// Stacked 2-line Mac Top Bar widget styles (disabled by default until enabled in Settings).
public enum MenuBarMetricStyle: String, CaseIterable, Codable, Identifiable {
    case stackedSSDHealth = "SSD Health %"
    case stackedSSDUsed = "SSD Used %"
    case stackedLifeLeft = "Life Left %"
    case stackedNANDTemp = "NAND Temp °C"
    case stackedDailyPace = "Daily GB/d"
    case dualSSDAndTemp = "Dual: SSD + Temp"
    case iconOnly = "Icon Only"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? Self.stackedSSDHealth.rawValue
        self = MenuBarMetricStyle(rawValue: raw) ?? .stackedSSDHealth
    }
}

public struct AppPreferences: Codable, Equatable {
    public var themeMode: AppThemeMode = .auto
    /// Disabled by default! User enables explicitly from Settings (`⌘,`).
    public var enableTopBarWidget: Bool = false
    /// Disabled by default! User opts in from Settings (`⌘,`).
    public var enableHealthNotifications: Bool = false
    /// Disabled by default (strictly zero network calls unless user opts in or clicks Check for Updates).
    public var checkForUpdatesOnLaunch: Bool = false
    public var menuBarMetric: MenuBarMetricStyle = .stackedSSDHealth
    public var hideSerialNumbers: Bool = true
    public var freeSpaceWarningPercent: Double = 15.0
    public var tempWarningCelsius: Int = 65
    public var useCustomOwnedDays: Bool = false
    public var customOwnedDays: Double = 365.0
    public var useScenarioWriteOverride: Bool = false
    public var scenarioWriteGBPerDay: Double = 50.0
    public var useCustomRatedTBW: Bool = false
    public var customRatedTBW: Double = 600.0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themeMode = try c.decodeIfPresent(AppThemeMode.self, forKey: .themeMode) ?? .auto
        enableTopBarWidget = try c.decodeIfPresent(Bool.self, forKey: .enableTopBarWidget) ?? false
        enableHealthNotifications = try c.decodeIfPresent(Bool.self, forKey: .enableHealthNotifications) ?? false
        checkForUpdatesOnLaunch = try c.decodeIfPresent(Bool.self, forKey: .checkForUpdatesOnLaunch) ?? false
        menuBarMetric = try c.decodeIfPresent(MenuBarMetricStyle.self, forKey: .menuBarMetric) ?? .stackedSSDHealth
        hideSerialNumbers = try c.decodeIfPresent(Bool.self, forKey: .hideSerialNumbers) ?? true
        freeSpaceWarningPercent = try c.decodeIfPresent(Double.self, forKey: .freeSpaceWarningPercent) ?? 15.0
        tempWarningCelsius = try c.decodeIfPresent(Int.self, forKey: .tempWarningCelsius) ?? 65
        useCustomOwnedDays = try c.decodeIfPresent(Bool.self, forKey: .useCustomOwnedDays) ?? false
        customOwnedDays = try c.decodeIfPresent(Double.self, forKey: .customOwnedDays) ?? 365.0
        useScenarioWriteOverride = try c.decodeIfPresent(Bool.self, forKey: .useScenarioWriteOverride) ?? false
        scenarioWriteGBPerDay = try c.decodeIfPresent(Double.self, forKey: .scenarioWriteGBPerDay) ?? 50.0
        useCustomRatedTBW = try c.decodeIfPresent(Bool.self, forKey: .useCustomRatedTBW) ?? false
        customRatedTBW = try c.decodeIfPresent(Double.self, forKey: .customRatedTBW) ?? 600.0
    }

    private static let defaultsKey = "com.local.pulsedisk.preferences.v3"

    public static func load() -> AppPreferences {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(AppPreferences.self, from: data) else {
            return AppPreferences()
        }
        return decoded
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}
