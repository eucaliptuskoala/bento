import AppKit
import UserNotifications

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private var isPrepared = false
    private var didRequestAuthorization = false
    private var activeSound: NSSound?

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    func prepare() {
        guard !isPrepared, isBundledApp else { return }
        isPrepared = true
        UNUserNotificationCenter.current().delegate = self
    }

    func requestAuthorization() {
        guard !didRequestAuthorization, isBundledApp else { return }
        didRequestAuthorization = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func post(title: String, body: String) {
        guard isBundledApp else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    func playChime(soundName: String = "Glass") {
        let sound = NSSound(named: NSSound.Name(soundName))
            ?? NSSound(named: NSSound.Name("Glass"))
        guard let sound else { return }
        activeSound = sound
        sound.volume = 0.45
        sound.play()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
