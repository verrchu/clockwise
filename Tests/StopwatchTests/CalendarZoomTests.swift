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

@Test(arguments: [CGFloat(518), 622])
func calendarZoomKeepsBoundaryLabelsWholeWithoutCrowdingTheClock(height: CGFloat) {
    let first = CGFloat(0)...height
    let last = (23 * height)...(24 * height)
    func offset(_ y: CGFloat, pinned: ClosedRange<CGFloat>?, marker: CGFloat? = nil) -> CGFloat? {
        TimelineScale.labelOffset(at: y, spacing: height / 12, marker: marker, pinned: pinned)
    }
    #expect(offset(0, pinned: first) == 8)
    #expect(offset(height, pinned: first) == nil)
    #expect(offset(height, pinned: nil) == 0)
    #expect(offset(last.lowerBound, pinned: last) == 8)
    #expect(offset(last.lowerBound, pinned: last, marker: last.lowerBound + 24) == nil)
    #expect(offset(last.lowerBound + height / 4, pinned: last) == 0)
    #expect(
        TimelineScale.labelOffset(at: 0, spacing: height / 24, marker: nil, pinned: first) == nil)
}
