import AppKit
import Combine
import UserNotifications

@MainActor
final class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus

    private var isPrepared = false
    private var activeSound: NSSound?

    init(authorizationStatus: UNAuthorizationStatus = .notDetermined) {
        self.authorizationStatus = authorizationStatus
        super.init()
    }

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    var isDenied: Bool {
        authorizationStatus == .denied
    }

    static func canDeliver(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional
    }

    func prepare() {
        guard !isPrepared, isBundledApp else { return }
        isPrepared = true
        UNUserNotificationCenter.current().delegate = self
        refreshAuthorizationStatus()
    }

    func requestAuthorization() {
        guard isBundledApp else { return }

        Task { [weak self] in
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            self?.update(settings.authorizationStatus)

            guard settings.authorizationStatus == .notDetermined else { return }
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            let updated = await center.notificationSettings()
            self?.update(updated.authorizationStatus)
        }
    }

    func refreshAuthorizationStatus() {
        guard isBundledApp else { return }

        Task { [weak self] in
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            self?.update(settings.authorizationStatus)
        }
    }

    /// Posts a system notification and reports whether macOS accepted it.
    /// When it returns false the caller must show an in-app fallback.
    @discardableResult
    func post(title: String, body: String) async -> Bool {
        guard isBundledApp else { return false }

        let center = UNUserNotificationCenter.current()
        var status = await center.notificationSettings().authorizationStatus

        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            status = await center.notificationSettings().authorizationStatus
        }
        update(status)

        guard NotificationService.canDeliver(status) else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    func playChime(soundName: String = "Glass") {
        let sound = NSSound(named: NSSound.Name(soundName))
            ?? NSSound(named: NSSound.Name("Glass"))
        guard let sound else { return }
        activeSound = sound
        sound.volume = 0.45
        sound.play()
    }

    func openSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension",
            "x-apple.systempreferences:com.apple.preference.notifications"
        ]
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    private func update(_ status: UNAuthorizationStatus) {
        guard authorizationStatus != status else { return }
        authorizationStatus = status
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
