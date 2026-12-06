import BentoCore

extension USBModel {
    static func live() -> USBModel {
        let model = USBModel(
            devices: USBEnumerator.snapshot(),
            snapshot: { USBEnumerator.snapshot() }
        )
        model.startPolling()
        return model
    }
}
