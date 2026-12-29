import SwiftUI

/// A Day or Week column. Drawing and hit testing use the same local time scale as the ruler.
struct TimelineWork: View {
    let blocks: [TimelineBlock]
    let calendar: Calendar
    let now: Date

    var body: some View {
        GeometryReader { area in
            let hour = area.size.height / 24
            ForEach(blocks) { block in
                let frame = block.frame(width: area.size.width, hourHeight: hour)
                SessionCard(
                    block: block, calendar: calendar, now: now, size: frame.size,
                    badgeAbove: area.size.height - frame.maxY < 24
                ) {
                    block.inspectionGroup(among: blocks, width: area.size.width, hourHeight: hour)
                }
                .position(x: frame.midX, y: frame.midY)
                .zIndex(frame.height < TimelineBlock.minimumTarget ? 1 : 0)
            }
        }
    }
}

private struct SessionCard: View {
    let block: TimelineBlock
    let calendar: Calendar
    let now: Date
    let size: CGSize
    let badgeAbove: Bool
    let inspectionGroup: () -> [TimelineBlock]

    private final class Interaction: ObservableObject {
        @Published var hover = false
        @Published var inspect = false
    }

    @StateObject private var interaction = Interaction()

    private var item: WorkSession { block.session }
    private var accent: Color { block.live ? CalendarColors.live : item.taskColor }
    private var strip: Bool { size.height < 18 || size.width < 32 }
    private var wide: Bool { size.width > 230 }
    private var narrow: Bool { size.width < 102 }
    private var targetHeight: CGFloat { max(TimelineBlock.minimumTarget, size.height) }
    private var selected: Bool { interaction.hover || interaction.inspect }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: min(7, size.height * 0.3), style: .continuous)
    }
    private var elapsed: String {
        Duration.seconds(item.elapsedSeconds(at: now)).timerDisplay
    }

    var body: some View {
        Button {
            interaction.inspect.toggle()
        } label: {
            tile
                .frame(width: size.width, height: targetHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { interaction.hover = $0 }
        .accessibilityLabel(details(item))
        .help(details(item))
        .overlay(alignment: .bottomTrailing) {
            // Until the session can fit a title, label its hairline from outside.
            // Flip the badge above the strip at the bottom of the day.
            if strip && block.live && size.width >= 32 {
                liveBadge.offset(y: badgeAbove ? -targetHeight - 4 : 24)
            }
        }
        .popover(isPresented: $interaction.inspect) {
            let entries = inspectionGroup()
            ViewThatFits(in: .vertical) {
                info(entries)
                ScrollView { info(entries) }
            }
            .frame(width: 290)
            .frame(maxHeight: 310)
            .environment(\.colorScheme, .dark)
        }
    }

    private var tile: some View {
        let emphasized = selected || block.live
        let border: Color = selected ? .white : accent.opacity(block.live ? 0.95 : 0.42)
        return ZStack(alignment: .leading) {
            if strip {
                accent.opacity(0.9)
            } else {
                Color(white: 0.115).opacity(0.85)
                LinearGradient(
                    colors: [accent.opacity(0.32), accent.opacity(block.live ? 0.15 : 0.20)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                Capsule().fill(accent).frame(width: 2.5)
                    .padding(.vertical, 4)
                    .padding(.leading, 3)
                caption
            }
        }
        .frame(width: size.width, height: max(1, size.height))
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(border, lineWidth: emphasized ? 1.25 : 0.7)
        }
    }

    private var liveBadge: some View {
        Button {
            interaction.inspect.toggle()
        } label: {
            HStack(spacing: 5) {
                waveform
                if size.width >= 56 { Text(item.name).lineLimit(1) }
                if size.width >= 136 {
                    Text(elapsed).monospacedDigit().fixedSize()
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(accent)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(Color(white: 0.12), in: Capsule())
            .overlay { Capsule().strokeBorder(accent.opacity(0.65)) }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: min(360, size.width), alignment: .trailing)
        .accessibilityHidden(true)
    }

    private var waveform: some View {
        Image(systemName: "waveform")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(accent)
    }

    private var caption: some View {
        let multi = size.height >= (wide ? 46 : 36)
        let trailing = wide || (!multi && size.width > 155)
        let pad: CGFloat = narrow ? 4 : (wide ? 12 : 8)
        // A long running session can begin well above the viewport at close zoom.
        // Keep its name and elapsed reading next to the current-time line.
        let followNow = block.live && size.height > 240
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if block.live { waveform }
                Text(item.name)
                    .font(.system(size: wide ? 15 : (narrow ? 11.5 : 13), weight: .semibold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.88)
                if trailing {
                    Spacer(minLength: 2)
                    Text(block.live ? elapsed : duration)
                        .font(.system(size: wide ? 13 : 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(block.live ? accent : .white.opacity(0.8))
                        .fixedSize()
                }
            }
            if multi {
                HStack(spacing: 4) {
                    if block.live {
                        if size.width >= 124 {
                            Text("LIVE").font(.system(size: 10, weight: .bold)).tracking(0.65)
                        }
                        if trailing {
                            Text("Since " + time(item.start))
                        } else if size.width >= 92 {
                            Text(elapsed)
                        } else {
                            Text("Live")
                        }
                    } else {
                        if size.width >= 106 { Text(block.clockRange) }
                        if !trailing && (size.width >= 150 || size.width < 106) {
                            if size.width >= 150 { Text("·") }
                            ViewThatFits(in: .horizontal) {
                                Text(duration).fixedSize()
                                Text(compactDuration)
                                    .font(.system(size: 10, design: .rounded))
                                    .monospacedDigit()
                                    .fixedSize()
                                Color.clear.frame(width: 0, height: 0)
                            }
                        }
                    }
                }
                .font(.system(size: wide ? 13 : 11.5))
                .monospacedDigit()
                .foregroundStyle(block.live ? accent : .white.opacity(0.8))
                .minimumScaleFactor(0.82)
            }
        }
        .lineLimit(1)
        .padding(.leading, pad + 4)
        .padding(.trailing, pad)
        .padding(.vertical, size.height > 44 ? (wide ? 6 : 5) : 1)
        .frame(
            maxWidth: .infinity, maxHeight: .infinity,
            alignment: followNow ? .bottomLeading : (size.height >= 43 ? .topLeading : .leading))
    }

    private var seconds: Int64 { item.elapsedSeconds(in: block.interval, at: now) }

    private var compactDuration: String {
        guard seconds >= 3600 else { return duration }
        return String(format: "%lld:%02lld", seconds / 3600, seconds / 60 % 60)
    }

    private var duration: String {
        if seconds < 60 { return "\(seconds)s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m" }
        return "\(minutes / 60)h" + (minutes % 60 == 0 ? "" : " \(minutes % 60)m")
    }

    private func time(_ date: Date) -> String {
        String(
            format: "%02d:%02d", calendar.component(.hour, from: date),
            calendar.component(.minute, from: date))
    }

    private func range(_ entry: WorkSession) -> String {
        func stamp(_ date: Date) -> String {
            let day = date.formatted(calendar.dateStyle.month(.abbreviated).day())
            let seconds = String(format: "%02d", calendar.component(.second, from: date))
            return "\(day)  \(time(date)):\(seconds)"
        }
        return stamp(entry.start) + " – " + (entry.end.map(stamp) ?? "now")
    }

    private func details(_ entry: WorkSession) -> String {
        "\(entry.name)\n\(range(entry))  ·  \(Duration.seconds(entry.elapsedSeconds(at: now)).timerDisplay)"
    }

    private func info(_ entries: [TimelineBlock]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(entries) { session in
                let entry = session.session
                if session.id != entries.first?.id { Divider() }
                HStack {
                    Circle().fill(entry.taskColor).frame(width: 8, height: 8)
                    Text(entry.end == nil ? "Running" : "Work session")
                        .foregroundStyle(
                            entry.end == nil ? CalendarColors.live : CalendarColors.quiet)
                    Spacer()
                    Text(Duration.seconds(entry.elapsedSeconds(at: now)).timerDisplay)
                        .monospacedDigit()
                }
                .font(.system(size: 12, weight: .medium))
                Text(entry.name).font(.system(size: 16, weight: .semibold))
                Text(range(entry)).font(.system(size: 12)).monospacedDigit()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
    }
}
