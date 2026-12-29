import SwiftUI

/// Track elapsed time separately from the rounded frame so a reversal retraces the same curve.
struct BreakSlide {
    private static let duration: Duration = .milliseconds(240)
    private var elapsed: Duration

    init(onBreak: Bool) {
        elapsed = onBreak ? Self.duration : .zero
    }

    var size: CGSize {
        let t = elapsed / Self.duration
        let extra = (TimerShape.cupWidth * t * t * (3 - 2 * t)).rounded()
        return CGSize(width: TimerView.size.width + extra, height: TimerView.size.height)
    }

    /// Return true when the panel has reached the requested endpoint.
    mutating func advance(by delta: Duration, onBreak: Bool, reduceMotion: Bool) -> Bool {
        let step = reduceMotion ? Self.duration : delta
        if onBreak {
            elapsed = min(Self.duration, elapsed + step)
            return elapsed == Self.duration
        }
        elapsed = max(.zero, elapsed - step)
        return elapsed == .zero
    }
}

/// Extend the glass only on the left. A second layer under the readings changes their tint.
struct BreakCup: View {
    struct ExposedGlass: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path(rect)
            let timer = CGRect(
                x: rect.maxX - TimerView.size.width, y: rect.minY,
                width: TimerView.size.width, height: rect.height)
            path.addPath(TimerShape.enclosure.path(in: timer))
            return path
        }
    }

    var body: some View {
        GeometryReader { area in
            if area.size.width > TimerView.size.width {
                cup
                    // Carry the glass and cup together behind the main timer.
                    .frame(width: TimerShape.cupWidth + 112, alignment: .leading)
                    .modifier(TimerGlass(shape: TimerShape.enclosure))
                    .clipShape(TimerShape.enclosure)
                    .frame(
                        width: area.size.width, height: area.size.height, alignment: .bottomLeading
                    )
                    .clipShape(ExposedGlass(), style: FillStyle(eoFill: true))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var cup: some View {
        VStack(spacing: 0) {
            Steam()
                .frame(width: 42, height: 20)
                .offset(x: -3)
            Image(systemName: "cup.and.saucer.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 45)
                .foregroundStyle(.white)
        }
        .scaleEffect(1.14)
        .shadow(color: .black.opacity(0.26), radius: 1.8, y: 1)
        .frame(width: TimerShape.cupWidth, height: TimerView.size.height)
        .offset(x: 2)
    }
}

private struct Steam: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Only these three strokes need frames between the timer's one-second ticks.
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { tick in
            let seconds = tick.date.timeIntervalSinceReferenceDate
            let phase = reduceMotion ? 0.25 : seconds.truncatingRemainder(dividingBy: 4) / 4
            Canvas { context, size in
                for i in 0..<3 {
                    let x = CGFloat(i + 1) * size.width / 4
                    let drift = sin(phase * 2 * .pi + Double(i) * 1.5) * 2
                    var steam = Path()
                    steam.move(to: CGPoint(x: x, y: size.height - 2))
                    steam.addCurve(
                        to: CGPoint(x: x + drift, y: i == 1 ? 2 : 5),
                        control1: CGPoint(x: x + 6 + drift, y: size.height * 0.68),
                        control2: CGPoint(x: x - 6 + drift, y: size.height * 0.46)
                    )
                    context.stroke(
                        steam, with: .color(.white),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                }
            }
        }
    }
}
