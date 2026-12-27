import Foundation
import Testing

@testable import Stopwatch

@Test(arguments: [CGFloat(518), 622, 955.5, 1440])
func calendarZoomFitsOneHourOrOneDayAndResetsToDefault(height: CGFloat) {
    var scale = TimelineScale()
    let normal = max(52, height / 24)
    #expect(scale.hourHeight(in: height) == normal)
    scale.change(.magnify(0), height: height)
    #expect(scale.hourHeight(in: 622) == 52)
    scale.change(.magnify(10), height: height)
    #expect(scale.hourHeight(in: height) == height)
    #expect(scale.hourHeight(in: height + 75) == height + 75)
    scale.change(.magnify(-10), height: height)
    #expect(abs(scale.hourHeight(in: height) * 24 - height) < 0.0001)
    #expect(scale.hourHeight(in: height + 75) == (height + 75) / 24)
    scale.change(.reset, height: height)
    #expect(scale.hourHeight(in: height) == normal)
    #expect(scale.hourHeight(in: 622) == 52)
}

@Test(arguments: [CGFloat(0), 48, 311, 467.5, 622])
func calendarZoomKeepsTheTimeUnderThePointerAndReverses(anchor: CGFloat) {
    var scale = TimelineScale()
    let height: CGFloat = 622
    let original = scale.hourHeight(in: height)
    let time: CGFloat = 12 + 24.0 / 60 + (anchor - height / 2) / original
    for increment: CGFloat in [0.07, 0.13, 0.4, -0.4, -0.13, -0.07] {
        let before = scale.hourHeight(in: height)
        scale.change(.magnify(increment), height: height)
        let after = scale.hourHeight(in: height)
        #expect(increment > 0 ? after > before : after < before)
        let top = scale.origin(for: time, at: anchor, height: height)
        #expect(abs((top + anchor) / after - time) < 0.0001)
    }
    #expect(abs(scale.hourHeight(in: height) - original) < 0.0001)
}

@Test func calendarZoomClampsAtBothMidnightsWhileMovingTheAnchor() {
    var scale = TimelineScale()
    let height: CGFloat = 622
    for increment: CGFloat in [0, 0.5, 2, -0.75, -10] {
        scale.change(.magnify(increment), height: height)
        let last = scale.hourHeight(in: height) * 24 - height
        #expect(scale.origin(for: 0.01, at: height, height: height) == 0)
        #expect(scale.origin(for: 23.99, at: 0, height: height) == last)
        for anchor in stride(from: CGFloat(0), through: height, by: 31) {
            let origin = scale.origin(for: 6.25, at: anchor, height: height)
            #expect(origin >= 0 && origin <= last)
        }
    }
}

@Test func calendarZoomLabelsOnlyGetFinerWhenThereIsRoom() {
    #expect(TimelineScale.labelStep(hourHeight: 52) == 60)
    #expect(TimelineScale.labelStep(hourHeight: 100) == 30)
    #expect(TimelineScale.labelStep(hourHeight: 160) == 15)
    #expect(TimelineScale.labelStep(hourHeight: 622) == 5)
    for height in stride(from: CGFloat(21), through: 900, by: 3) {
        let step = TimelineScale.labelStep(hourHeight: height)
        #expect(60.isMultiple(of: step))
        #expect(CGFloat(step) * height / 60 >= 20)
    }
}

@Test(arguments: [(CGFloat(230), 3), (454, 2), (479.5, 2), (480, 1), (480.5, 1)])
func calendarZoomKeepsHourLabelsOnShortDisplays(height: CGFloat, interval: Int) {
    var scale = TimelineScale()
    scale.change(.magnify(-10), height: height)
    let hour = scale.hourHeight(in: height)
    #expect(abs(hour * 24 - height) < 0.0001)
    #expect(TimelineScale.labelStep(hourHeight: hour) == interval * 60)

    func labels(marker: CGFloat?) -> [Int] {
        (0..<24).filter {
            TimelineScale.labelOffset(
                at: $0 * 60, hourHeight: hour, marker: marker, pinned: 0...height
            ) != nil
        }
    }

    // Only the hourly examples above lack space to inset midnight below the header.
    let first = interval == 1 ? 1 : 0
    let expected = Array(stride(from: first, to: 24, by: interval))
    #expect(labels(marker: nil) == expected)
    #expect(labels(marker: height / 2) == expected.filter { $0 != 12 })
}

@Test(arguments: [CGFloat(518), 622])
func calendarZoomKeepsBoundaryLabelsWholeWithoutCrowdingTheClock(height: CGFloat) {
    let first = CGFloat(0)...height
    let last = (23 * height)...(24 * height)
    func offset(_ minute: Int, pinned: ClosedRange<CGFloat>?, marker: CGFloat? = nil) -> CGFloat? {
        TimelineScale.labelOffset(at: minute, hourHeight: height, marker: marker, pinned: pinned)
    }
    #expect(offset(0, pinned: first) == 8)
    #expect(offset(60, pinned: first) == nil)
    #expect(offset(60, pinned: nil) == 0)
    #expect(offset(23 * 60, pinned: last) == 8)
    #expect(offset(23 * 60, pinned: last, marker: last.lowerBound + 24) == nil)
    #expect(offset(23 * 60 + 15, pinned: last) == 0)
    #expect(
        TimelineScale.labelOffset(at: 0, hourHeight: height / 24, marker: nil, pinned: first) == nil
    )
}
