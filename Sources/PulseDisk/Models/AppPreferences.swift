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
        case .light: return "Light Atelier"
        case .dark: return "Dark Atelier"
        }
    }
}

public enum WorkspaceFocusMode: String, CaseIterable, Identifiable {
    case monitor = "Monitor"
    case simulator = "Simulator"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .monitor: return "waveform.path.ecg"
        case .simulator: return "chart.line.uptrend.xyaxis"
        }
    }
}

public enum DashboardSection: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case trajectory = "Trajectory"
    case smartTable = "SMART"
    case writersAndSwap = "Writers & Swap"
    case trendsAndGuide = "Trends & Guide"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.67percent"
        case .trajectory: return "hourglass.bottomhalf.filled"
        case .smartTable: return "list.bullet.rectangle.portrait"
        case .writersAndSwap: return "memorychip"
        case .trendsAndGuide: return "chart.xyaxis.line"
        }
    }

    public var shortcutDigit: String {
        switch self {
        case .overview: return "1"
        case .trajectory: return "2"
        case .smartTable: return "3"
        case .writersAndSwap: return "4"
        case .trendsAndGuide: return "5"
        }
    }
}

public enum MenuBarMetricStyle: String, CaseIterable, Codable, Identifiable {
    case healthPercent = "Health %"
    case lifetimeLeft = "Life Left %"
    case dailyWriteRate = "Daily GB/d"
    case temperature = "Temp °C"
    case iconOnly = "Icon Only"

    public var id: String { rawValue }
}

public struct AppPreferences: Codable, Equatable {
    public var themeMode: AppThemeMode = .auto
    public var hideSerialNumbers: Bool = true
    public var showVideoReferenceProfiles: Bool = true
    public var menuBarMetric: MenuBarMetricStyle = .healthPercent
    public var freeSpaceWarningPercent: Double = 15.0
    public var tempWarningCelsius: Int = 65
    public var useCustomOwnedDays: Bool = false
    public var customOwnedDays: Double = 365.0
    public var useScenarioWriteOverride: Bool = false
    public var scenarioWriteGBPerDay: Double = 50.0

    private static let defaultsKey = "com.local.pulsedisk.preferences.v1"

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
