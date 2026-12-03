// SPDX-License-Identifier: MIT
import Foundation

/// The neutral grey pipette (lot 3b, step D3): the global C/M/Y points
/// that make a measured area grey, the other settings kept.
public enum NeutralPipette {
    /// An area this close to black or white in any channel tells nothing
    /// about its colour: refused.
    public static let darkest = 0.002
    public static let lightest = 0.98
    /// Passes of the correction: the ranges' weights follow the luminance,
    /// which the correction moves a little.
    static let passes = 4

    public enum Failure: Error, Sendable, Equatable {
        /// The area is clipped (black or white) in some channel.
        case clipped
        /// The correction needs more than ±20 points in some channel.
        case outOfRange
        /// The image is still being measured: click again in a moment.
        case notMeasured
    }

    /// The global points that make the area of mean transmissions `t` (raw,
    /// before the conversion) neutral under `parameters` (measured, with the
    /// tones) and `color` (its ranges and saturation kept; its global points
    /// replaced). To the tenth, within ±20.
    public static func globalPoints(for t: (Double, Double, Double), parameters: ConversionParameters,
                                    color: ColorSettings) -> Result<PrinterPoints, Failure> {
        var trial = color
        var points = [color.global.cyan, color.global.magenta, color.global.yellow]
        trial.saturation = 0  // a grey stays grey whatever the saturation; it would only hide the cast
        var exceeded = false
        for pass in 0..<passes {
            trial.global = PrinterPoints(cyan: points[0], magenta: points[1], yellow: points[2])
            var p = parameters
            p.color = ColorParameters(trial)
            let light = p.apply(t)
            let values = [light.0, light.1, light.2]
            // Judged on the area as it is: a correction that lifts a channel later is not a clip.
            if pass == 0, !values.allSatisfy({ $0 > darkest && $0 < lightest }) { return .failure(.clipped) }
            guard values.allSatisfy({ $0 > 0 }) else { return .failure(.clipped) }
            let densities = values.map { -log10($0) }
            let target = densities.reduce(0, +) / 3
            for c in 0..<3 { points[c] += (target - densities[c]) / DevelopRanges.pointDensity }
            // Only the differences matter: centred, so that the image's lightness stays.
            let mean = points.reduce(0, +) / 3
            points = points.map { $0 - mean }
            exceeded = points.contains { abs($0) > DevelopRanges.points.upperBound }
        }
        guard !exceeded else { return .failure(.outOfRange) }
        var result = PrinterPoints(cyan: points[0], magenta: points[1], yellow: points[2])
        result.clampValues()
        return .success(result)
    }

    /// The cast of an output: the spread of its densities, max − min, in D.
    public static func cast(_ light: (Double, Double, Double)) -> Double {
        let d = [light.0, light.1, light.2].map { -log10(max($0, 1e-6)) }
        return (d.max() ?? 0) - (d.min() ?? 0)
    }
}
