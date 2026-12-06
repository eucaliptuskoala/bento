import AppKit
import BentoCore

@MainActor
final class ScreenColorSampler {
    private var sampler: NSColorSampler?

    func sample(completion: @escaping @MainActor (BentoColor?) -> Void) {
        guard sampler == nil else { return }
        let sampler = NSColorSampler()
        self.sampler = sampler
        sampler.show { [weak self] color in
            MainActor.assumeIsolated {
                self?.sampler = nil
                guard let color, let sample = BentoColor(nsColor: color) else {
                    completion(nil)
                    return
                }
                completion(sample)
            }
        }
    }
}
