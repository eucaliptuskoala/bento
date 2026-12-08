import AppKit
import BentoCore
import UserNotifications

if CommandLine.arguments.contains("--notification-status") {
    guard Bundle.main.bundleURL.pathExtension == "app" else {
        print("Run --notification-status from Bento.app")
        exit(1)
    }
    MainActor.assumeIsolated {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.finishLaunching()

        final class Box: @unchecked Sendable {
            var value = -1
        }
        let box = Box()
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            box.value = settings.authorizationStatus.rawValue
        }
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        print("notificationAuthorization=\(box.value) (0=notDetermined 1=denied 2=authorized 3=provisional)")
    }
    exit(0)
}

if CommandLine.arguments.contains("--self-test") {
    MainActor.assumeIsolated {
        let application = NSApplication.shared
        let delegate = SelfTestDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
    exit(0)
}

if CommandLine.arguments.contains("--login-item-status")
    || CommandLine.arguments.contains("--login-item-register")
    || CommandLine.arguments.contains("--login-item-unregister") {
    guard Bundle.main.bundleURL.pathExtension == "app" else {
        print("Run login-item diagnostics from Bento.app")
        exit(1)
    }
    MainActor.assumeIsolated {
        let loginItem = SMAppServiceLoginItem()
        if CommandLine.arguments.contains("--login-item-register") {
            do {
                try loginItem.register()
            } catch {
                print("register error: \(error)")
            }
        }
        if CommandLine.arguments.contains("--login-item-unregister") {
            do {
                try loginItem.unregister()
            } catch {
                print("unregister error: \(error)")
            }
        }
        print("loginItemStatus=\(loginItem.status)")
    }
    exit(0)
}

if CommandLine.arguments.contains("--usb-dump") {
    let stats = USBEnumerator.debugStats()
    let devices = USBEnumerator.snapshot()
    print("USB matched=\(stats.matched) rootHubs=\(stats.rootHubs) visible=\(stats.visible) topLevel=\(devices.count)")
    func dump(_ device: USBDevice, depth: Int) {
        let indent = String(repeating: "  ", count: depth)
        print("\(indent)- \(device.name) [\(device.subtitle)] \(device.badge ?? "—")")
        for child in device.children {
            dump(child, depth: depth + 1)
        }
    }
    for device in devices {
        dump(device, depth: 0)
    }
    exit(0)
}

if CommandLine.arguments.contains("--volume-dump") {
    let devices = USBEnumerator.snapshot()
    let volumes = USBVolumeEnumerator.snapshot()
    print("USB devices=\(devices.count) volumes=\(volumes.count)")
    for volume in volumes {
        let deviceID = USBVolumeMatcher.deviceID(for: volume, in: devices)
        print("- \(volume.name) \(volume.id) disk=\(volume.wholeDiskBSDName) device=\(deviceID ?? "unmatched")")
        print("  path=\(volume.devicePath)")
    }
    exit(0)
}

if let index = CommandLine.arguments.firstIndex(of: "--hold-awake") {
    let seconds = CommandLine.arguments.indices.contains(index + 1)
        ? (Double(CommandLine.arguments[index + 1]) ?? 10)
        : 10
    MainActor.assumeIsolated {
        let awake = AwakeModel(assertion: SleepAssertion())
        awake.setDuration(1)
        print("HOLDING \(Int(seconds))s pid=\(getpid()) assertion=\(awake.debugAssertionActive)")
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        awake.turnOffManual()
        print("RELEASED assertion=\(awake.debugAssertionActive)")
    }
    exit(0)
}

if let index = CommandLine.arguments.firstIndex(of: "--render-icon") {
    let path = CommandLine.arguments.indices.contains(index + 1)
        ? CommandLine.arguments[index + 1]
        : "build/icon"
    MainActor.assumeIsolated {
        renderAppIcon(to: path)
    }
    exit(0)
}

if let index = CommandLine.arguments.firstIndex(of: "--render-panel") {
    let path = CommandLine.arguments.indices.contains(index + 1)
        ? CommandLine.arguments[index + 1]
        : "build/preview"
    MainActor.assumeIsolated {
        renderPanelPreviews(to: path)
    }
    exit(0)
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) {
        application.run()
    }
}
