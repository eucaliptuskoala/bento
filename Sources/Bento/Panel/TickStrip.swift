import AppKit
import BentoCore
import Combine
import SwiftUI

private final class ScrubTracker: ObservableObject {
    var lastMinute: Int?
}

private struct TickLayout {
    let count = 91
    let tickWidth: CGFloat = 1.2
    let gap: CGFloat
    let originX: CGFloat
    let totalWidth: CGFloat

    init(size: CGSize) {
        let sideInset: CGFloat = 2
        let available = max(size.width - sideInset * 2, 1)
        let naturalGap = (available - CGFloat(count) * tickWidth) / CGFloat(count - 1)
        let gap = max(1, naturalGap)
        self.gap = gap
        let totalWidth = CGFloat(count) * tickWidth + CGFloat(count - 1) * gap
        self.totalWidth = totalWidth
        self.originX = (size.width - totalWidth) / 2
    }

    func x(forTick index: Int) -> CGFloat {
        originX + CGFloat(index) * (tickWidth + gap)
    }

    func x(forFraction fraction: Double) -> CGFloat {
        let clamped = min(max(fraction, 0), 1)
        return originX + CGFloat(clamped) * totalWidth
    }

    func fraction(forX x: CGFloat) -> Double {
        let clamped = min(max(x, originX), originX + totalWidth)
        return Double((clamped - originX) / max(totalWidth, 1))
    }
}

struct TickStrip: View {
    var progress: Double
    var isInteractive: Bool
    var onScrub: (Int) -> Void

    @StateObject private var scrub = ScrubTracker()

    var body: some View {
        GeometryReader { proxy in
            let layout = TickLayout(size: proxy.size)

            Canvas { context, size in
                let tickHeight = min(size.height, 10)
                let top = (size.height - tickHeight) / 2

                for index in 0..<layout.count {
                    let rect = CGRect(
                        x: layout.x(forTick: index),
                        y: top,
                        width: layout.tickWidth,
                        height: tickHeight
                    )
                    context.fill(Path(rect), with: .color(Palette.hairline))
                }

                let playheadX = layout.x(forFraction: progress)
                var line = Path()
                line.move(to: CGPoint(x: playheadX, y: 0))
                line.addLine(to: CGPoint(x: playheadX, y: size.height))
                context.stroke(line, with: .color(Palette.persimmon), lineWidth: 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard isInteractive else { return }
                        let fraction = layout.fraction(forX: value.location.x)
                        let minutes = TickScale.minutes(forFraction: fraction)
                        guard minutes != scrub.lastMinute else { return }
                        scrub.lastMinute = minutes
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        onScrub(minutes)
                    }
                    .onEnded { _ in
                        scrub.lastMinute = nil
                    }
            )
        }
        .frame(height: 16)
    }
}
