import Foundation
import Observation

@MainActor
@Observable
public final class AppModel {
    public let pomodoro = PomodoroEngine()
    public let awake: AwakeModel
    public let usb: USBModel
    public let settings: SettingsStore
    public let color: ColorModel
    public var loginItem: LoginItemModel?
    public var updater: UpdaterSettingsModel?
    public var expandedDeviceIDs: Set<String> = []
    public var volumes: [USBVolume] = []
    public private(set) var ejectingDeviceIDs: Set<String> = []
    public var notice: PanelNotice? {
        didSet {
            if notice != oldValue {
                onLayoutChange?()
            }
        }
    }

    public var onPhaseFinished: (@MainActor (PomodoroEngine.Phase) -> Void)?
    public var onLayoutChange: (@MainActor () -> Void)?
    public var onFeaturesChanged: (@MainActor () -> Void)?
    public var onUSBEvent: (@MainActor (USBChange) -> Void)?
    public var onEjectReport: (@MainActor (EjectReport) -> Void)?

    private let volumeProvider: (@MainActor () -> [USBVolume])?
    private let ejector: any DiskEjecting

    public init(
        usb: USBModel,
        sleepAssertion: any SleepAsserting,
        settings: SettingsStore,
        color: ColorModel,
        volumeProvider: (@MainActor () -> [USBVolume])? = nil,
        ejector: (any DiskEjecting)? = nil
    ) {
        self.usb = usb
        self.settings = settings
        self.color = color
        self.volumeProvider = volumeProvider
        self.ejector = ejector ?? NoopDiskEjector()
        self.awake = AwakeModel(assertion: sleepAssertion)
        self.volumes = volumeProvider?() ?? []

        pomodoro.onSessionStateChange = { [weak self] in
            guard let self else { return }
            let focusActive = self.settings.isFeatureEnabled(.focus)
                && self.settings.isFeatureEnabled(.awake)
                && self.pomodoro.phase == .focus
                && self.pomodoro.isRunning
            self.awake.setFocusActive(focusActive)
        }
        pomodoro.onPhaseFinished = { [weak self] phase in
            self?.onPhaseFinished?(phase)
        }
        self.usb.onDevicesChange = { [weak self] in
            guard let self else { return }
            if self.settings.isFeatureEnabled(.devices) {
                self.refreshVolumes()
            }
            self.onLayoutChange?()
        }
        self.usb.onUSBChange = { [weak self] change in
            self?.onUSBEvent?(change)
        }

        applyFocusSettings()
        settings.onFocusSettingsChange = { [weak self] in
            self?.applyFocusSettings()
        }
        settings.onFeaturesChange = { [weak self] in
            self?.applyFeatures()
            self?.onFeaturesChanged?()
        }
        applyFeatures()
    }

    public func isExpanded(_ id: String) -> Bool {
        expandedDeviceIDs.contains(id)
    }

    public func toggleExpansion(_ id: String) {
        if expandedDeviceIDs.contains(id) {
            expandedDeviceIDs.remove(id)
        } else {
            expandedDeviceIDs.insert(id)
        }
        onLayoutChange?()
    }

    public var hasEjectableVolumes: Bool {
        !ejectableMatches.isEmpty
    }

    public var isEjectingAny: Bool {
        !ejectingDeviceIDs.isEmpty
    }

    public func canEject(deviceID: String) -> Bool {
        !volumes(for: deviceID).isEmpty
    }

    public func isEjecting(deviceID: String) -> Bool {
        ejectingDeviceIDs.contains(deviceID)
    }

    public func volumes(for deviceID: String) -> [USBVolume] {
        USBVolumeMatcher.volumes(
            for: deviceID,
            devices: usb.devices,
            volumes: volumes
        )
    }

    public func refreshVolumes() {
        guard let volumeProvider else { return }
        let next = volumeProvider()
        guard next != volumes else { return }
        volumes = next
    }

    public func clearNotice() {
        notice = nil
    }

    @discardableResult
    public func eject(deviceID: String) async -> EjectReport {
        guard !ejectingDeviceIDs.contains(deviceID),
              let device = device(withID: deviceID, in: usb.devices)
        else {
            return EjectReport()
        }

        let matched = volumes(for: deviceID)
        guard !matched.isEmpty else { return EjectReport() }

        ejectingDeviceIDs.insert(deviceID)
        defer { ejectingDeviceIDs.remove(deviceID) }
        usb.suppressChanges(for: 6)

        var report = EjectReport()
        var busy = false
        var failure: String?

        for disk in uniqueDisks(matched) {
            switch await ejector.eject(wholeDiskBSDName: disk) {
            case .ejected:
                break
            case .busy:
                busy = true
            case .failed(let message):
                if failure == nil { failure = message }
            }
        }

        if busy {
            report.busy.append(device.name)
        } else if let failure {
            report.failed.append("\(device.name): \(failure)")
        } else {
            report.ejected.append(device.name)
        }

        refreshVolumes()
        onEjectReport?(report)
        return report
    }

    @discardableResult
    public func ejectAll() async -> EjectReport {
        let matches = ejectableMatches
        let ids = Set(matches.keys).subtracting(ejectingDeviceIDs)
        guard !ids.isEmpty else { return EjectReport() }

        let entries = ids.compactMap { id -> (USBDevice, [USBVolume])? in
            guard let device = device(withID: id, in: usb.devices),
                  let volumes = matches[id]
            else {
                return nil
            }
            return (device, volumes)
        }
        .sorted {
            $0.0.name.localizedStandardCompare($1.0.name) == .orderedAscending
        }

        ejectingDeviceIDs.formUnion(ids)
        defer { ejectingDeviceIDs.subtract(ids) }
        usb.suppressChanges(for: 6)

        var report = EjectReport()
        var processedDisks: Set<String> = []

        for (device, deviceVolumes) in entries {
            let disks = uniqueDisks(deviceVolumes).filter {
                !processedDisks.contains($0)
            }
            guard !disks.isEmpty else { continue }

            var busy = false
            var failure: String?

            for disk in disks {
                processedDisks.insert(disk)
                switch await ejector.eject(wholeDiskBSDName: disk) {
                case .ejected:
                    break
                case .busy:
                    busy = true
                case .failed(let message):
                    if failure == nil { failure = message }
                }
            }

            if busy {
                report.busy.append(device.name)
            } else if let failure {
                report.failed.append("\(device.name): \(failure)")
            } else {
                report.ejected.append(device.name)
            }
        }

        refreshVolumes()
        if !report.isEmpty {
            onEjectReport?(report)
        }
        return report
    }

    private var ejectableMatches: [String: [USBVolume]] {
        USBVolumeMatcher.matches(devices: usb.devices, volumes: volumes)
    }

    private func applyFocusSettings() {
        pomodoro.configure(
            breakMinutes: settings.breakMinutes,
            longBreakMinutes: settings.longBreakMinutes,
            longBreakEvery: settings.longBreakEvery,
            autoStartFocus: settings.autoStartFocus
        )
    }

    private func applyFeatures() {
        if !settings.isFeatureEnabled(.focus) {
            pomodoro.reset()
            pomodoro.resetCycles()
        }
        if !settings.isFeatureEnabled(.awake) {
            awake.turnOffManual()
            awake.setFocusActive(false)
        } else {
            let focusActive = settings.isFeatureEnabled(.focus)
                && pomodoro.phase == .focus
                && pomodoro.isRunning
            awake.setFocusActive(focusActive)
        }
        onLayoutChange?()
    }

    /// Clears all transient state and restores fresh-install settings, colors
    /// and shortcuts, turns off launch at login and stops active timers and
    /// sleep assertions. Used by Reset Bento.
    public func resetAll() {
        loginItem?.setEnabled(false)
        awake.reset()
        pomodoro.reset()
        pomodoro.setDuration(minutes: 25)
        pomodoro.resetCycles()
        color.reset()
        expandedDeviceIDs.removeAll()
        notice = nil
        settings.resetAll()
        refreshVolumes()
        onLayoutChange?()
    }

    private func uniqueDisks(_ volumes: [USBVolume]) -> [String] {
        var seen: Set<String> = []
        return volumes.compactMap { volume in
            seen.insert(volume.wholeDiskBSDName).inserted
                ? volume.wholeDiskBSDName
                : nil
        }
    }

    private func device(withID id: String, in devices: [USBDevice]) -> USBDevice? {
        for device in devices {
            if device.id == id { return device }
            if let match = self.device(withID: id, in: device.children) {
                return match
            }
        }
        return nil
    }
}

public enum PreviewMode {
    case idle
    case running
    case empty
}

extension AppModel {
    public static func preview(_ mode: PreviewMode) -> AppModel {
        let usb = mode == .empty
            ? USBModel(devices: [])
            : USBModel(devices: USBDevice.mock)
        let defaults = UserDefaults(suiteName: "Bento.PreviewDefaults") ?? .standard
        let color = ColorModel(defaults: defaults)
        color.clearHistory()
        for hex in ["#7C766B", "#4F6F4A", "#3E6F8E", "#E8C67A", "#1D1B18", "#C24A25"] {
            if let value = BentoColor(hex: hex) {
                color.select(value)
            }
        }
        let model = AppModel(
            usb: usb,
            sleepAssertion: NoopSleepAssertion(),
            settings: SettingsStore(defaults: defaults),
            color: color,
            volumeProvider: {
                mode == .empty ? [] : [USBVolume.mock]
            }
        )
        model.awake.setDuration(30)
        model.awake.remaining = 18 * 60
        model.expandedDeviceIDs = ["hub"]

        if mode == .running {
            model.pomodoro.remaining = 18 * 60 + 42
            model.pomodoro.isRunning = true
            model.pomodoro.cyclesCompleted = 2
        }

        return model
    }
}
