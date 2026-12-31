import AppKit
import IOKit.ps

/// The menu bar icons of macOS itself. Each has its own setting; none needs a permission.
enum BuiltInItem: String, CaseIterable {
    case airDrop = "AirDrop"
    case battery = "Battery"
    case bluetooth = "Bluetooth"
    case display = "Display"
    case fastUserSwitching = "UserSwitcher"
    case focus = "FocusModes"
    case nowPlaying = "NowPlaying"
    case screenMirroring = "ScreenMirroring"
    case sound = "Sound"
    case spotlight = "Spotlight"
    case textInput = "TextInputMenu"
    case timeMachine = "TimeMachine"
    case timer = "Timer"
    case vpn = "VPN"
    case weather = "Weather"
    case wifi = "WiFi"

    /// The menu bar shows these for the items above.
    static let owners: Set<String> = [
        "com.apple.campo", "com.apple.TextInputMenuAgent", "com.apple.weather.menu",
    ]

    /// Control Center's values for its items.
    private static let hidden = 8, shown = 2, alwaysShown = 18

    var name: String {
        switch self {
        case .airDrop, .battery, .bluetooth, .display, .sound, .spotlight, .timer, .vpn, .weather: rawValue
        case .fastUserSwitching: "Fast User Switching"
        case .focus: "Focus"
        case .nowPlaying: "Now Playing"
        case .screenMirroring: "Screen Mirroring"
        case .textInput: "Text Input"
        case .timeMachine: "Time Machine"
        case .wifi: "Wi-Fi"
        }
    }

    private var symbol: String {
        switch self {
        case .airDrop: "dot.radiowaves.left.and.right"
        case .battery: "battery.75percent"
        case .bluetooth: "NSBluetoothTemplate"
        case .display: "display"
        case .fastUserSwitching: "person.crop.circle"
        case .focus: "moon"
        case .nowPlaying: "play.circle"
        case .screenMirroring: "rectangle.on.rectangle"
        case .sound: "speaker.wave.2"
        case .spotlight: "magnifyingglass"
        case .textInput: "keyboard"
        case .timeMachine: "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .timer: "timer"
        case .vpn: "network.badge.shield.half.filled"
        case .weather: "cloud.sun"
        case .wifi: "wifi"
        }
    }

    var image: NSImage? {
        NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage(named: symbol)
    }

    var id: String { "builtin:\(rawValue)" }

    init?(id: String) {
        guard id.hasPrefix("builtin:") else { return nil }
        self.init(rawValue: String(id.dropFirst("builtin:".count)))
    }

    var positionName: String {
        switch self {
        case .spotlight: "status:com.apple.campo::Item-0"
        case .textInput: "status:com.apple.TextInputMenuAgent::Item-0"
        case .weather: "status:com.apple.weather.menu::Item-0"
        default: "module:\(rawValue)"
        }
    }

    /// Whether macOS can also show it only while it's in use.
    private var canBeWhenActive: Bool {
        switch self {
        case .display, .focus, .nowPlaying, .screenMirroring, .sound, .timer: true
        default: false
        }
    }

    /// What macOS does without a setting.
    private var isOnByDefault: Bool {
        switch self {
        case .airDrop, .fastUserSwitching, .timeMachine, .vpn: false
        default: true
        }
    }

    var isAvailable: Bool {
        guard self == .battery else { return true }
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        return sources.contains { source in
            let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            return details?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
        }
    }

    var item: MenuBarItem {
        let value = setting.read()
        let isOn: Bool
        switch self {
        case .spotlight: isOn = value != 1
        case .textInput: isOn = value != 0
        // Its icon belongs to a helper app, which runs only while the icon is on.
        case .weather: isOn = Weather.isRunning
        default: isOn = value.map { $0 != Self.hidden } ?? isOnByDefault
        }
        let shownValue: Int
        switch self {
        case .spotlight: shownValue = 0
        case .textInput: shownValue = 1
        default: shownValue = canBeWhenActive ? Self.alwaysShown : Self.shown
        }
        return MenuBarItem(
            id: id, name: name, group: .builtIn, positionNames: [positionName], isOn: isOn,
            value: value, shownValue: shownValue,
            isOnlyWhenActive: isOn && canBeWhenActive && value != Self.alwaysShown)
    }

    func apply(_ change: Change) -> Bool {
        let off = switch self {
        case .spotlight: 1
        case .textInput: 0
        default: Self.hidden
        }
        let isSaved = setting.write(change.isOn ? change.value : off)
        if self == .weather { change.isOn ? Weather.start() : Weather.stop() }
        return isSaved
    }

    private var setting: Setting {
        switch self {
        case .spotlight:
            Setting(domain: "com.apple.Spotlight", key: "MenuItemHidden", isPerHost: true, isBoolean: true)
        case .textInput:
            Setting(domain: "com.apple.TextInputMenu", key: "visible", isPerHost: false, isBoolean: true)
        default:
            Setting(domain: "com.apple.controlcenter", key: rawValue, isPerHost: true, isBoolean: false)
        }
    }

    /// One value in the preferences of macOS.
    private struct Setting {
        let domain: String
        let key: String
        let isPerHost: Bool
        let isBoolean: Bool

        private var host: CFString { isPerHost ? kCFPreferencesCurrentHost : kCFPreferencesAnyHost }

        func read() -> Int? {
            CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, host)
            let value = CFPreferencesCopyValue(
                key as CFString, domain as CFString, kCFPreferencesCurrentUser, host)
            return (value as? NSNumber)?.intValue
        }

        func write(_ value: Int?) -> Bool {
            let stored = value.map { isBoolean ? NSNumber(value: $0 != 0) : NSNumber(value: $0) }
            CFPreferencesSetValue(
                key as CFString, stored, domain as CFString, kCFPreferencesCurrentUser, host)
            return CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, host)
        }
    }

    /// The helper app that draws the weather icon.
    private enum Weather {
        static let id = "com.apple.weather.menu"
        static let app = "/System/Applications/Weather.app/Contents/Library/LoginItems/WeatherMenu.app"

        static var isRunning: Bool {
            // The list can still have one that just quit.
            NSRunningApplication.runningApplications(withBundleIdentifier: id)
                .contains { kill($0.processIdentifier, 0) == 0 }
        }

        static func start() {
            if !isRunning { run("/usr/bin/open", "-g", "-j", app) }
        }

        static func stop() {
            // Started at login, it comes back unless launchd lets go of it.
            run("/bin/launchctl", "bootout", "gui/\(getuid())/\(id)")
            NSRunningApplication.runningApplications(withBundleIdentifier: id).forEach { $0.terminate() }
            for _ in 1...20 where isRunning { usleep(50_000) }
        }

        private static func run(_ path: String, _ arguments: String...) {
            let process = Process()
            process.executableURL = URL(filePath: path)
            process.arguments = arguments
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return }
            process.waitUntilExit()
        }
    }
}
