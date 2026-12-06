// SPDX-License-Identifier: MIT
import Foundation

/// The rendering curve drawn over the rendered histogram (lot 3c, step A):
/// what the tones (rendering, Exposure, Contrast, Highlights, Shadows,
/// Whites, Blacks, Midtones, the soft ends) do to a neutral grey, on the
/// histogram's axes. x: the encoded value lot 3a's rendering gives
/// (identity tones); y: the encoded value of the output. The identity tones
/// draw the diagonal. The window, Density and the colour are not in it: the
/// window and Density choose what is stretched to x, the colour is not neutral.
public enum RenderingCurve {
    /// `count` values of y for x = i / (count − 1); nil without a conversion.
    public static func values(_ parameters: ConversionParameters, count: Int = Histogram.binCount) -> [Double]? {
        guard parameters.mode != .off, count >= 2 else { return nil }
        let positive = parameters.mode == .positive
        if parameters.usesFlexColorLevels {
            // FlexColor's levels (lot 4): the identity rendering differs per channel; x is
            // taken as the identity's encoded output and the tones drawn from there.
            return (0..<count).map { (i: Int) -> Double in
                let x = Double(i) / Double(count - 1)
                return FilmMath.srgbEncode(parameters.tonedLight(FilmMath.srgbDecode(x), encoded: x))
            }
        }
        return (0..<count).map { (i: Int) -> Double in
            let x = Double(i) / Double(count - 1)
            // The stretched value whose identity rendering is x: a negative's is read as
            // encoded already, a positive's is linear.
            let n = positive ? FilmMath.srgbDecode(x) : x
            let softened = min(max(parameters.tones.softened(n), 0), 1)
            return FilmMath.srgbEncode(parameters.toned(softened))
        }
    }
}
