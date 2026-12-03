// SPDX-License-Identifier: MIT
import Foundation

/// The arithmetic of a two-handle slider (`CompactRangeRow`, lot 3b step C),
/// apart from the view so that it is tested: positions on the track, a
/// handle moved inside the bounds and at least `minimumWidth` from the
/// other, on the step, and which handle a press takes.
public struct CompactRangeGeometry: Sendable, Hashable {
    public enum Handle: Sendable, Hashable { case lower, upper }

    public let bounds: ClosedRange<Double>
    public let minimumWidth: Double
    public let step: Double

    public init(bounds: ClosedRange<Double>, minimumWidth: Double, step: Double) {
        self.bounds = bounds
        self.minimumWidth = max(minimumWidth, 0)
        self.step = step > 0 ? step : 0.01
    }

    /// Where `value` sits on the track, 0...1.
    public func position(_ value: Double) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0, value.isFinite else { return 0 }
        return min(max((value - bounds.lowerBound) / span, 0), 1)
    }

    /// The value at a track position (0...1, clamped).
    public func value(atPosition fraction: Double) -> Double {
        let f = fraction.isFinite ? min(max(fraction, 0), 1) : 0
        return bounds.lowerBound + f * (bounds.upperBound - bounds.lowerBound)
    }

    /// `range` with one end moved to `target`: on the step, inside the
    /// bounds, at least `minimumWidth` from the other end, which stays.
    public func moved(_ range: ClosedRange<Double>, _ handle: Handle, to target: Double) -> ClosedRange<Double> {
        guard target.isFinite else { return range }
        let stepped = (target / step).rounded() * step
        switch handle {
        case .lower:
            let low = min(max(stepped, bounds.lowerBound), range.upperBound - minimumWidth)
            return low...range.upperBound
        case .upper:
            let high = max(min(stepped, bounds.upperBound), range.lowerBound + minimumWidth)
            return range.lowerBound...high
        }
    }

    /// The handle a press at track position `fraction` takes: the nearer
    /// one; when both sit at the same place (overlapping), the lower one
    /// left of them and the upper one right of them, so that either can
    /// always be caught.
    public func handle(at fraction: Double, in range: ClosedRange<Double>) -> Handle {
        let low = position(range.lowerBound), high = position(range.upperBound)
        let toLow = abs(fraction - low), toHigh = abs(fraction - high)
        if abs(toLow - toHigh) < 1e-9 { return fraction <= (low + high) / 2 ? .lower : .upper }
        return toLow < toHigh ? .lower : .upper
    }
}
