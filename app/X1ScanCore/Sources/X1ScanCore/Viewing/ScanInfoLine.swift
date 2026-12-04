// SPDX-License-Identifier: MIT

/// What the line under the histogram says about the image shown (lot 3c,
/// step A): its holder, resolution and focus position, those known. The
/// focus position is the motor position the scan's window carried, as the
/// master records it, never a "correction" (user's decision of 2026-12-04:
/// its meaning relative to the holder is not decoded).
public struct ScanInfoLine: Sendable, Hashable {
    /// The holder's format ("6×7").
    public var holder: String?
    /// Pixels per inch.
    public var resolution: Int?
    public var focusPosition: Int?

    public init(holder: String? = nil, resolution: Int? = nil, focusPosition: Int? = nil) {
        self.holder = holder.flatMap { $0.isEmpty ? nil : $0 }
        self.resolution = resolution
        self.focusPosition = focusPosition
    }

    public var isEmpty: Bool { holder == nil && resolution == nil && focusPosition == nil }
}
