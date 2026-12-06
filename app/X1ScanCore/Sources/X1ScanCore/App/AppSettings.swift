// SPDX-License-Identifier: MIT
import Foundation
import Observation

/// Interface language. Takes effect at the next launch.
public enum InterfaceLanguage: String, Sendable, Hashable, CaseIterable {
    case system
    case french
    case english

    /// Value written to the app's `AppleLanguages`; nil for the system language.
    public var appleLanguages: [String]? {
        switch self {
        case .system: nil
        case .french: ["fr"]
        case .english: ["en"]
        }
    }
}

public enum AppearanceSetting: String, Sendable, Hashable, CaseIterable {
    case system
    case light
    case dark
}

/// An sRGB colour, components 0...1.
public struct SRGBColor: Sendable, Hashable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        func clamp(_ value: Double) -> Double { value.isFinite ? min(max(value, 0), 1) : 0 }
        self.red = clamp(red)
        self.green = clamp(green)
        self.blue = clamp(blue)
    }
}

/// Background around the image.
public enum CanvasBackground: Sendable, Hashable {
    /// Middle grey: 18 % reflectance, L* 50, sRGB 119/119/119. Default.
    case neutralGray
    case black
    case white
    /// Chosen with the system colour panel.
    case custom(SRGBColor)

    public static let presets: [CanvasBackground] = [.neutralGray, .black, .white]

    public var color: SRGBColor {
        switch self {
        case .neutralGray: SRGBColor(red: 119.0 / 255, green: 119.0 / 255, blue: 119.0 / 255)
        case .black: SRGBColor(red: 0, green: 0, blue: 0)
        case .white: SRGBColor(red: 1, green: 1, blue: 1)
        case .custom(let color): color
        }
    }

    /// Saved form: `neutralGray`, `black`, `white` or `custom:r,g,b`.
    public var storedValue: String {
        switch self {
        case .neutralGray: "neutralGray"
        case .black: "black"
        case .white: "white"
        case .custom(let c): "custom:\(c.red),\(c.green),\(c.blue)"
        }
    }

    public init?(storedValue: String) {
        switch storedValue {
        case "neutralGray": self = .neutralGray
        case "black": self = .black
        case "white": self = .white
        default:
            guard storedValue.hasPrefix("custom:") else { return nil }
            let parts = storedValue.dropFirst("custom:".count).split(separator: ",").compactMap { Double($0) }
            guard parts.count == 3 else { return nil }
            self = .custom(SRGBColor(red: parts[0], green: parts[1], blue: parts[2]))
        }
    }
}

/// Zoom mode when the app opens.
public enum StartupZoom: String, Sendable, Hashable, CaseIterable {
    case fit
    case actualSize
}

/// Scanner source when the app opens.
public enum StartupSource: String, Sendable, Hashable, CaseIterable {
    case virtual
    case real
    /// The source used when the app was last quit.
    case last
}

/// Opening an old 3F (lot 4): whether its FlexColor settings are taken.
public enum FlexColorRepriseSetting: String, Sendable, Hashable, CaseIterable {
    case always
    case ask
    case never
}

/// Settings window (⌘,), saved in UserDefaults. The export settings are in
/// `AppModel.exportSettings`, shared with the Output section of the settings panel.
@MainActor
@Observable
public final class AppSettings {
    public var language: InterfaceLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Keys.language)
            if let languages = language.appleLanguages {
                defaults.set(languages, forKey: Keys.appleLanguages)
            } else {
                defaults.removeObject(forKey: Keys.appleLanguages)
            }
        }
    }
    /// The serial number is personal data (CLAUDE.md): masked unless the user turns this off.
    public var hidesSerialNumber: Bool {
        didSet { defaults.set(hidesSerialNumber, forKey: Keys.hidesSerialNumber) }
    }
    public var appearance: AppearanceSetting {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }
    public var canvasBackground: CanvasBackground {
        didSet { defaults.set(canvasBackground.storedValue, forKey: Keys.canvasBackground) }
    }
    public var startupZoom: StartupZoom {
        didSet { defaults.set(startupZoom.rawValue, forKey: Keys.startupZoom) }
    }
    public var startupSource: StartupSource {
        didSet { defaults.set(startupSource.rawValue, forKey: Keys.startupSource) }
    }
    /// Unit of the RGB values in the bottom bar. 0-255 by default.
    public var rgbUnit: RGBUnit {
        didSet { defaults.set(rgbUnit.rawValue, forKey: Keys.rgbUnit) }
    }
    /// Settings › Display (lot 3c, the user's tests of 2026-12-05): a
    /// diagnostic journal of the Straightening Rule's drag (pointer, edge
    /// zone, scrolling timer, button state), written to
    /// ~/Library/Logs/X1 Scan/rule-trace.log. Off by default; also on for
    /// one launch with the option `-RuleTrace YES` (argument domain).
    public var ruleTrace: Bool {
        didSet { defaults.set(ruleTrace, forKey: Keys.ruleTrace) }
    }
    /// Settings › Develop (lot 3b): the share of the analysis area's pixels
    /// Auto puts under black, per channel (0.1 % by default); kept within
    /// `blackPercentileRange`.
    public var autoBlackPercentile: Double {
        get { storedBlackPercentile }
        set {
            storedBlackPercentile = Self.clampPercentile(newValue, Self.blackPercentileRange, ConversionSettings.defaultBlackPercentile)
            defaults.set(storedBlackPercentile, forKey: Keys.autoBlackPercentile)
        }
    }
    /// The share Auto keeps under white, per channel (99.9 % by default);
    /// kept within `whitePercentileRange`.
    public var autoWhitePercentile: Double {
        get { storedWhitePercentile }
        set {
            storedWhitePercentile = Self.clampPercentile(newValue, Self.whitePercentileRange, ConversionSettings.defaultWhitePercentile)
            defaults.set(storedWhitePercentile, forKey: Keys.autoWhitePercentile)
        }
    }
    /// Settings › Develop (lot 4): take a 3F's FlexColor settings when it
    /// is opened without a recipe of its own; ask by default.
    public var flexColorReprise: FlexColorRepriseSetting {
        didSet { defaults.set(flexColorReprise.rawValue, forKey: Keys.flexColorReprise) }
    }
    /// Develop › Conversion › Preset: every film type's presets, not only
    /// the image's (user's request of 2026-12-06); off by default.
    public var flexColorPresetsAllTypes: Bool {
        didSet { defaults.set(flexColorPresetsAllTypes, forKey: Keys.flexColorPresetsAllTypes) }
    }
    /// The assistant was opened once at launch for FlexColor presets (user's
    /// decision of 2026-12-06: once only, with Later).
    public var flexColorPresetsOffered: Bool {
        didSet { defaults.set(flexColorPresetsOffered, forKey: Keys.flexColorPresetsOffered) }
    }
    /// Settings › Presets (lot 2c): the films starred and hidden.
    public var flexColorPresetMarks: FlexColorPresetMarks {
        didSet {
            if let data = try? JSONEncoder().encode(flexColorPresetMarks) {
                defaults.set(data, forKey: Keys.flexColorPresetMarks)
            }
        }
    }
    private var storedBlackPercentile: Double
    private var storedWhitePercentile: Double
    /// Bounds of Auto's percentiles, as fractions: 0 to 2 %, 98 to 100 %.
    public static let blackPercentileRange: ClosedRange<Double> = 0...0.02
    public static let whitePercentileRange: ClosedRange<Double> = 0.98...1

    static func clampPercentile(_ value: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return (min(max(value, range.lowerBound), range.upperBound) * 100_000).rounded() / 100_000
    }

    private let defaults: UserDefaults

    enum Keys {
        static let language = "InterfaceLanguage"
        static let appleLanguages = "AppleLanguages"
        static let hidesSerialNumber = "HidesSerialNumber"
        static let appearance = "Appearance"
        static let canvasBackground = "CanvasBackground"
        static let startupZoom = "StartupZoom"
        static let startupSource = "StartupSource"
        static let rgbUnit = "RGBUnit"
        static let ruleTrace = "RuleTrace"
        static let autoBlackPercentile = "AutoBlackPercentile"
        static let autoWhitePercentile = "AutoWhitePercentile"
        static let flexColorReprise = "FlexColorReprise"
        static let flexColorPresetsAllTypes = "FlexColorPresetsAllTypes"
        static let flexColorPresetsOffered = "FlexColorPresetsOffered"
        static let flexColorPresetMarks = "FlexColorPresetMarks"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = Self.value(defaults, Keys.language, InterfaceLanguage.system)
        hidesSerialNumber = defaults.object(forKey: Keys.hidesSerialNumber) as? Bool ?? true
        appearance = Self.value(defaults, Keys.appearance, AppearanceSetting.system)
        canvasBackground = defaults.string(forKey: Keys.canvasBackground).flatMap(CanvasBackground.init(storedValue:))
            ?? .neutralGray
        startupZoom = Self.value(defaults, Keys.startupZoom, StartupZoom.fit)
        startupSource = Self.value(defaults, Keys.startupSource, StartupSource.last)
        rgbUnit = Self.value(defaults, Keys.rgbUnit, RGBUnit.eightBit)
        ruleTrace = defaults.bool(forKey: Keys.ruleTrace)
        flexColorReprise = Self.value(defaults, Keys.flexColorReprise, FlexColorRepriseSetting.ask)
        flexColorPresetsAllTypes = defaults.bool(forKey: Keys.flexColorPresetsAllTypes)
        flexColorPresetsOffered = defaults.bool(forKey: Keys.flexColorPresetsOffered)
        flexColorPresetMarks = defaults.data(forKey: Keys.flexColorPresetMarks)
            .flatMap { try? JSONDecoder().decode(FlexColorPresetMarks.self, from: $0) } ?? FlexColorPresetMarks()
        storedBlackPercentile = Self.clampPercentile(
            defaults.object(forKey: Keys.autoBlackPercentile) as? Double ?? ConversionSettings.defaultBlackPercentile,
            Self.blackPercentileRange, ConversionSettings.defaultBlackPercentile)
        storedWhitePercentile = Self.clampPercentile(
            defaults.object(forKey: Keys.autoWhitePercentile) as? Double ?? ConversionSettings.defaultWhitePercentile,
            Self.whitePercentileRange, ConversionSettings.defaultWhitePercentile)
    }

    private static func value<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, _ fallback: T) -> T {
        guard let raw = defaults.string(forKey: key), let value = T(rawValue: raw) else { return fallback }
        return value
    }

    /// The serial number as it should be shown.
    public func displayedSerial(_ serial: String) -> String {
        SerialMasking.display(serial, revealed: !hidesSerialNumber)
    }
}
