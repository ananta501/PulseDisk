import SwiftUI

public enum AppThemeMode: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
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
    case health = "Summary"
    case speedTest = "Speed Test"
    case details = "S.M.A.R.T."
    case activity = "Activity"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .health: return "waveform.path.ecg"
        case .speedTest: return "gauge.with.needle"
        case .details: return "list.bullet.rectangle.portrait"
        case .activity: return "chart.bar.fill"
        }
    }

    public var headerPrompt: String {
        switch self {
        case .health: return "SSD health summary, lifespan trajectory & check list"
        case .speedTest: return "Uncached F_NOCACHE Read/Write benchmark tools & test results"
        case .details: return "Full S.M.A.R.T. register list, wear snapshots & report decoder"
        case .activity: return "Top app disk writers, unified memory swap & Mac runtime"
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
        case .aboutAndMacCheck: return "info.circle.fill"
        case .forceInstallGuide: return "checkmark.shield.fill"
        case .licenseAndOSS: return "doc.text.fill"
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
    public var menuBarMetric: MenuBarMetricStyle = .stackedSSDHealth
    public var hideSerialNumbers: Bool = true
    public var freeSpaceWarningPercent: Double = 15.0
    public var tempWarningCelsius: Int = 65
    public var useCustomOwnedDays: Bool = false
    public var customOwnedDays: Double = 365.0
    public var useScenarioWriteOverride: Bool = false
    public var scenarioWriteGBPerDay: Double = 50.0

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
