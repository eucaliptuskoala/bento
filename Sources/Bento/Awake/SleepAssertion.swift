import BentoCore
import IOKit.pwr_mgt

final class SleepAssertion: SleepAsserting {
    private var assertionID: IOPMAssertionID = 0

    var isActive: Bool {
        assertionID != 0
    }

    @discardableResult
    func acquire(reason: String) -> Bool {
        guard assertionID == 0 else { return true }

        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &id
        )

        guard result == kIOReturnSuccess else { return false }
        assertionID = id
        return true
    }

    func release() {
        guard assertionID != 0 else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
    }

    deinit {
        release()
    }
}
