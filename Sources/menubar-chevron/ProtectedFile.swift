import AppKit

/// A settings file that macOS only opens to an app once the user picks it.
@MainActor
final class ProtectedFile: NSObject {
    static let allowList = ProtectedFile("group.com.apple.controlcenter", container: "group.com.apple.controlcenter")
    static let order = ProtectedFile("com.apple.MenuBar", container: "com.apple.MenuBar")

    let url: URL
    private let bookmarkKey: String
    private var watched: UserDefaults?
    private var watchedKey: String?
    private var onChange: (() -> Void)?

    private init(_ name: String, container: String) {
        url = URL(filePath: NSHomeDirectory())
            .appending(path: "Library/Group Containers/\(container)/Library/Preferences/\(name).plist")
        bookmarkKey = "bookmark.\(name)"
    }

    // MARK: Access

    var isAccessible: Bool {
        let file = open(url.path, O_RDONLY)
        guard file >= 0 else { return false }
        close(file)
        return true
    }

    /// macOS remembers the choice. The bookmark is there in case it doesn't.
    func renewAccess() {
        guard !isAccessible, let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        var isStale = false
        let url = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &isStale)
        // Never stopped: the app needs the file for as long as it runs.
        _ = url?.startAccessingSecurityScopedResource()
    }

    /// Asks the user for the file, in a panel where it's the only one to choose.
    func requestAccess() {
        let panel = NSOpenPanel()
        panel.delegate = self
        panel.directoryURL = url
        panel.message = "Choose \(url.lastPathComponent), then click Allow."
        panel.prompt = "Allow"
        NSApp.activate()
        guard panel.runModal() == .OK, let picked = panel.url, picked.path == url.path else { return }
        if let bookmark = try? picked.bookmarkData(options: .withSecurityScope) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }
    }

    // MARK: Values

    /// Reading and writing goes through the preferences system, which tells the menu bar about changes.
    private var domain: CFString { url.deletingPathExtension().path as CFString }

    func value(_ key: String) -> Any? {
        // Without this it could be an old copy, and writing that back would undo what macOS changed since.
        guard CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) else { return nil }
        return CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    func set(_ value: CFPropertyList, for key: String) -> Bool {
        CFPreferencesSetValue(key as CFString, value, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    func watch(_ key: String, onChange: @escaping () -> Void) {
        guard watched == nil else { return }
        self.onChange = onChange
        watchedKey = key
        watched = UserDefaults(suiteName: domain as String)
        watched?.addObserver(self, forKeyPath: key, context: nil)
    }

    nonisolated override func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        Task { @MainActor in onChange?() }
    }
}

extension ProtectedFile: NSOpenSavePanelDelegate {
    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        url.path == self.url.path || self.url.path.hasPrefix(url.path + "/")
    }
}
