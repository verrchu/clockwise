import SwiftUI
import Testing

@testable import Clockwise

@Test func breakSlideEasesInAndOutOver240Milliseconds() {
    var slide = BreakSlide(onBreak: false)
    #expect(slide.size == TimerView.size)
    for (onBreak, widths) in [(true, [14, 46, 78, 92]), (false, [78, 46, 14, 0])] {
        for (index, extra) in widths.enumerated() {
            let finished = slide.advance(
                by: .milliseconds(60), onBreak: onBreak, reduceMotion: false)
            #expect(finished == (index == 3))
            #expect(slide.size == CGSize(width: 484 + extra, height: 140))
        }
    }
}

@Test func aReversalRetracesEvenTheRoundedFrames() {
    var slide = BreakSlide(onBreak: true)
    #expect(slide.size == TimerView.breakSize)
    var samples = [slide.size]
    for _ in 1...177 {
        let finished = slide.advance(by: .milliseconds(1), onBreak: false, reduceMotion: false)
        #expect(!finished)
        samples.append(slide.size)
    }
    for (index, expected) in samples.dropLast().reversed().enumerated() {
        let finished = slide.advance(by: .milliseconds(1), onBreak: true, reduceMotion: false)
        #expect(finished == (index == 176))
        #expect(slide.size == expected)
    }
}

@Test(arguments: [true, false])
func reduceMotionAndLateFramesSettleTheCupImmediately(onBreak: Bool) {
    var slide = BreakSlide(onBreak: !onBreak)
    let halfway = slide.advance(by: .milliseconds(120), onBreak: onBreak, reduceMotion: false)
    #expect(!halfway)
    #expect(slide.size.width == 530)
    let settled = slide.advance(by: .zero, onBreak: onBreak, reduceMotion: true)
    #expect(settled)
    #expect(slide.size == (onBreak ? TimerView.breakSize : TimerView.size))
    let reversed = slide.advance(by: .seconds(2), onBreak: !onBreak, reduceMotion: false)
    #expect(reversed)
    #expect(slide.size == (onBreak ? TimerView.size : TimerView.breakSize))
}

@Test(arguments: [1, 46, 92] as [CGFloat], [0, 18, 72] as [CGFloat])
func theCupCutoutFollowsTheWholeTimerAtEveryWidth(extra: CGFloat, growth: CGFloat) {
    let size = CGSize(width: 484 + extra, height: 140 + growth)
    let cutout = BreakCup.ExposedGlass().path(in: CGRect(origin: .zero, size: size))
    #expect(cutout.contains(CGPoint(x: extra / 2, y: size.height - 70), eoFill: true))
    // At the old top corner, an expanded title must not get a second layer of glass.
    #expect(cutout.contains(CGPoint(x: extra + 12, y: growth + 5), eoFill: true) == (growth == 0))
    for x: CGFloat in [1, 44, 163, 361, 480] {
        #expect(!cutout.contains(CGPoint(x: extra + x, y: size.height - 48), eoFill: true))
    }
}

@Test func theCupClampsEachDisplayIndependentlyThroughoutTheSlide() {
    let screen = CGRect(x: -1200, y: 48, width: 1200, height: 760)
    var left = TimerPlacement(visibleFrame: screen)
    let other = TimerPlacement(visibleFrame: screen.offsetBy(dx: 1200, dy: -100))
    let origin = CGPoint(x: screen.minX + 13, y: 200)
    left.move(to: CGRect(origin: origin, size: TimerView.size))
    let right = other.origin(for: TimerView.size).x + TimerView.size.width
    var slide = BreakSlide(onBreak: false)
    for opening in [true, false] {
        for _ in 1...15 {
            _ = slide.advance(by: .milliseconds(16), onBreak: opening, reduceMotion: false)
            let size = slide.size
            let extra = size.width - TimerView.size.width
            let point = left.origin(for: size)
            #expect(point.x == max(screen.minX, origin.x - extra))
            #expect(point.y == origin.y)
            #expect(other.origin(for: size).x + size.width == right)
        }
    }
    #expect(left.origin(for: slide.size) == origin)
}

@MainActor
@Test func theTimerUsesTheLiveWindowBoundsInBothDirections() {
    let session = TimerSession()
    session.addTask("Prepare quarterly product review for the engineering team")
    session.perform(.choose)
    session.perform(.chooseBreak)
    let clock = WallClock()
    for action in [TimerState.Action.takeBreak, .start] {
        session.perform(action)
        let renderer = ImageRenderer(content: TimerView(session: session, clock: clock))
        for width in [484, 498, 530, 562, 576] {
            for height in [140, 185] {
                let proposed = CGSize(width: width, height: height)
                renderer.proposedSize = ProposedViewSize(proposed)
                var actual: CGSize?
                renderer.render { size, _ in actual = size }
                #expect(actual == proposed)
            }
        }
    }
}
