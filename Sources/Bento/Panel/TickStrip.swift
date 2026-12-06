import AppKit
import BentoCore
import Combine
import SwiftUI

private final class ScrubTracker: ObservableObject {
    var lastMinute: Int?
}

struct TickStrip: View {
    var progress: Double
    var isInteractive: Bool
    var onScrub: (Int) -> Void

    @StateObject private var scrub = ScrubTracker()

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let tickWidth: CGFloat = 1.2
                let gap: CGFloat = 2.2
                let count = max(1, Int(size.width / (tickWidth + gap)))
                let totalWidth = CGFloat(count) * tickWidth + CGFloat(count - 1) * gap
                let originX = (size.width - totalWidth) / 2
                let tickHeight = min(size.height, 10)
                let top = (size.height - tickHeight) / 2

                for index in 0..<count {
                    let x = originX + CGFloat(index) * (tickWidth + gap)
                    let rect = CGRect(x: x, y: top, width: tickWidth, height: tickHeight)
                    context.fill(Path(rect), with: .color(Palette.hairline))
                }

                let clamped = min(max(progress, 0), 1)
                let playheadX = originX + CGFloat(clamped) * totalWidth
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
                        let fraction = Double(value.location.x / max(proxy.size.width, 1))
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
