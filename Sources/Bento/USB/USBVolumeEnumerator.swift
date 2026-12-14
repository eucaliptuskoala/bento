import BentoCore
import DiskArbitration
import Foundation
import IOKit

/// Finds mounted volumes that belong to USB storage devices and can be ejected
/// with DiskArbitration.
enum USBVolumeEnumerator {
    static func snapshot() -> [USBVolume] {
        guard let session = DASessionCreate(kCFAllocatorDefault) else { return [] }
        guard let matching = IOServiceMatching("IOMedia") else { return [] }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault,
            matching,
            &iterator
        ) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        let protected = protectedPaths
        var volumes: [USBVolume] = []
        var entry = IOIteratorNext(iterator)

        while entry != 0 {
            defer {
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }

            guard let bsdName = registryString(entry, "BSD Name"),
                  !bsdName.isEmpty,
                  let mediaPath = registryPath(of: entry),
                  usbAncestorExists(of: entry),
                  let disk = bsdName.withCString({
                      DADiskCreateFromBSDName(kCFAllocatorDefault, session, $0)
                  }),
                  let description = DADiskCopyDescription(disk) as? [String: Any]
            else {
                continue
            }

            guard let volumeURL = description[kDADiskDescriptionVolumePathKey as String] as? URL
            else {
                continue
            }
            let volumePath = volumeURL.path
            guard !USBVolumeSafety.isProtected(
                volumePath: volumePath,
                protectedPaths: protected
            ) else {
                continue
            }

            if description[kDADiskDescriptionDeviceInternalKey as String] as? Bool == true {
                continue
            }
            if description[kDADiskDescriptionVolumeNetworkKey as String] as? Bool == true {
                continue
            }

            let wholeBSDName: String
            if let whole = DADiskCopyWholeDisk(disk),
               let wholeDescription = DADiskCopyDescription(whole) as? [String: Any],
               let name = wholeDescription[
                   kDADiskDescriptionMediaBSDNameKey as String
               ] as? String {
                wholeBSDName = name
            } else {
                wholeBSDName = bsdName
            }

            let name = description[kDADiskDescriptionVolumeNameKey as String] as? String
            volumes.append(USBVolume(
                id: volumePath,
                name: name ?? volumeURL.lastPathComponent,
                wholeDiskBSDName: wholeBSDName,
                devicePath: mediaPath
            ))
        }

        return volumes.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    static var protectedPaths: [String] {
        [
            "/",
            FileManager.default.homeDirectoryForCurrentUser.path,
            Bundle.main.bundleURL.path
        ]
    }

    /// True when the IOMedia node sits below a USB device in the IO registry.
    private static func usbAncestorExists(of entry: io_registry_entry_t) -> Bool {
        var current = entry
        IOObjectRetain(current)

        while true {
            if IOObjectConformsTo(current, "IOUSBHostDevice") != 0
                || IOObjectConformsTo(current, "IOUSBDevice") != 0 {
                IOObjectRelease(current)
                return true
            }

            var parent: io_registry_entry_t = 0
            let result = IORegistryEntryGetParentEntry(
                current,
                kIOServicePlane,
                &parent
            )
            IOObjectRelease(current)
            guard result == KERN_SUCCESS else { return false }
            current = parent
        }
    }

    private static func registryPath(of entry: io_registry_entry_t) -> String? {
        guard let path = IORegistryEntryCopyPath(entry, kIOServicePlane) else {
            return nil
        }
        return path.takeRetainedValue() as String
    }

    private static func registryString(
        _ entry: io_registry_entry_t,
        _ key: String
    ) -> String? {
        guard let value = IORegistryEntryCreateCFProperty(
            entry,
            key as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? String
        else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

@MainActor
final class DiskArbitrationEjector: DiskEjecting {
    func eject(wholeDiskBSDName: String) async -> EjectOutcome {
        await withCheckedContinuation { continuation in
            guard let session = DASessionCreate(kCFAllocatorDefault) else {
                continuation.resume(returning: .failed(L10n.t("Eject is unavailable")))
                return
            }
            DASessionScheduleWithRunLoop(
                session,
                CFRunLoopGetMain(),
                CFRunLoopMode.defaultMode.rawValue
            )

            guard let disk = wholeDiskBSDName.withCString({
                DADiskCreateFromBSDName(kCFAllocatorDefault, session, $0)
            }) else {
                DASessionUnscheduleFromRunLoop(
                    session,
                    CFRunLoopGetMain(),
                    CFRunLoopMode.defaultMode.rawValue
                )
                continuation.resume(returning: .failed(L10n.t("Disk not found")))
                return
            }

            let whole = DADiskCopyWholeDisk(disk) ?? disk
            let box = EjectBox(continuation: continuation, session: session)
            let context = Unmanaged.passRetained(box).toOpaque()

            DADiskEject(
                whole,
                DADiskEjectOptions(kDADiskEjectOptionDefault),
                { _, dissenter, context in
                    guard let context else { return }
                    let box = Unmanaged<EjectBox>
                        .fromOpaque(context)
                        .takeRetainedValue()
                    box.finish(dissenter: dissenter)
                },
                context
            )
        }
    }
}

private final class EjectBox {
    private let continuation: CheckedContinuation<EjectOutcome, Never>
    private let session: DASession

    init(
        continuation: CheckedContinuation<EjectOutcome, Never>,
        session: DASession
    ) {
        self.continuation = continuation
        self.session = session
    }

    func finish(dissenter: DADissenter?) {
        DASessionUnscheduleFromRunLoop(
            session,
            CFRunLoopGetMain(),
            CFRunLoopMode.defaultMode.rawValue
        )

        guard let dissenter else {
            continuation.resume(returning: .ejected)
            return
        }

        let status = DADissenterGetStatus(dissenter)
        if status == kDAReturnBusy || status == kDAReturnExclusiveAccess {
            continuation.resume(returning: .busy)
            return
        }

        let message = DADissenterGetStatusString(dissenter) as String?
            ?? L10n.t("The disk could not be ejected")
        continuation.resume(returning: .failed(message))
    }
}
