// SPDX-License-Identifier: MIT
import Foundation
import Metal
import X1Image

/// The conversion on the GPU (lot 3a): one compute kernel, in 32-bit
/// floats, reading and writing RGB 16-bit samples, so that the screen and
/// the export run the same code (the export at full resolution, the screen
/// on a level of `ImagePyramid`). `ConversionParameters.apply` is its CPU
/// reference: the tests compare both (2 steps of 16 bits at most).
///
/// The shader source is compiled when the engine is created
/// (`makeLibrary(source:)`), so that the Swift package needs no Metal build
/// step. Without a Metal device (some CI runners), `Conversion.render`
/// falls back on `ConversionCPU`.
public final class RenderEngine: @unchecked Sendable {
    /// The engine of the system's default device; nil without Metal, or if
    /// the kernel does not compile.
    public static let shared: RenderEngine? = RenderEngine()

    private let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLComputePipelineState
    /// One conversion at a time: the queue is shared by the screen and the export.
    private let lock = NSLock()

    public init?(device: (any MTLDevice)? = MTLCreateSystemDefaultDevice()) {
        guard let device, let queue = device.makeCommandQueue() else { return nil }
        do {
            let library = try device.makeLibrary(source: Self.source, options: nil)
            guard let function = library.makeFunction(name: "x1_convert") else { return nil }
            pipeline = try device.makeComputePipelineState(function: function)
        } catch {
            return nil
        }
        self.device = device
        self.queue = queue
    }

    /// The layout of the parameters as the kernel reads them (`X1ConvertParams`).
    struct Uniforms {
        var mode: Int32
        var pixelCount: UInt32
        var pad0: UInt32 = 0
        var pad1: UInt32 = 0
        var base: SIMD4<Float>
        var low: SIMD4<Float>
        var high: SIMD4<Float>
        /// Tones (lot 3b): 1 when the tones do something, 1 when there is a curve.
        var toned: Int32 = 0
        var hasCurve: Int32 = 0
        var exposureGain: Float = 1
        var midtoneExponent: Float = 1
        /// Soft toe and shoulder (lot 3b, step C), and the knee's half width.
        var softShadows: Int32 = 0
        var softHighlights: Int32 = 0
        var softKnee: Float = 0
        /// Colour (lot 3b, step D): 1 when it does something; the saturation's factor;
        /// the C/M/Y points per channel R G B, global and per range.
        var colored: Int32 = 0
        var saturation: Float = 1
        /// D of one printer point (`DevelopRanges.pointDensity`), so that the kernel never drifts from it.
        var pointDensity: Float = 0.025
        var globalPoints = SIMD4<Float>(repeating: 0)
        var shadowPoints = SIMD4<Float>(repeating: 0)
        var midtonePoints = SIMD4<Float>(repeating: 0)
        var highlightPoints = SIMD4<Float>(repeating: 0)
        /// FlexColor's levels (lot 4): 1 when used; per channel, the exponent
        /// from the stretched value to linear light.
        var flexLevels: Int32 = 0
        var pad2: Int32 = 0
        var pad3: Int32 = 0
        var pad4: Int32 = 0
        var levelExponents = SIMD4<Float>(repeating: 1)
    }

    /// `samples` (RGB 16-bit, interleaved) converted; nil if the GPU could not
    /// run it (the caller then uses the CPU reference).
    public func convert(_ samples: [UInt16], parameters: ConversionParameters) -> [UInt16]? {
        guard parameters.mode != .off else { return samples }
        guard parameters.base.count == 3, parameters.low.count == 3, parameters.high.count == 3 else { return nil }
        let pixels = samples.count / 3
        guard pixels > 0, samples.count * 2 <= device.maxBufferLength else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let length = samples.count * MemoryLayout<UInt16>.stride
        guard let input = samples.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: length,
                                                                       options: .storageModeShared) }),
              let output = device.makeBuffer(length: length, options: .storageModeShared),
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeComputeCommandEncoder() else { return nil }
        func vector(_ values: [Double]) -> SIMD4<Float> {
            SIMD4(Float(values[0]), Float(values[1]), Float(values[2]), 0)
        }
        let tones = parameters.tones
        var uniforms = Uniforms(mode: parameters.mode.rawValue, pixelCount: UInt32(pixels),
                                base: vector(parameters.base), low: vector(parameters.low), high: vector(parameters.high),
                                toned: tones.isIdentity ? 0 : 1, hasCurve: tones.curve == nil ? 0 : 1,
                                exposureGain: Float(tones.exposureGain), midtoneExponent: Float(tones.midtoneExponent),
                                softShadows: tones.softShadows ? 1 : 0, softHighlights: tones.softHighlights ? 1 : 0,
                                softKnee: Float(ToneParameters.softKnee))
        let color = parameters.color
        uniforms.colored = color.isIdentity ? 0 : 1
        uniforms.saturation = Float(color.saturationFactor)
        uniforms.pointDensity = Float(DevelopRanges.pointDensity)
        uniforms.globalPoints = vector(color.global)
        uniforms.shadowPoints = vector(color.shadows)
        uniforms.midtonePoints = vector(color.midtones)
        uniforms.highlightPoints = vector(color.highlights)
        if let exponents = parameters.levelExponents {
            guard exponents.count == 3 else { return nil }
            uniforms.flexLevels = 1
            uniforms.levelExponents = vector(exponents)
        }
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input, offset: 0, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.setBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 2)
        // The curve's table (4 096 floats, 16 KiB: more than setBytes takes, so a buffer).
        // The kernel reads `ToneCurve.size` values: any other table goes to the CPU reference.
        if let curve = tones.curve, curve.count != ToneCurve.size { return nil }
        let curve = tones.curve ?? [0, 1]
        guard let table = curve.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count,
                                                                     options: .storageModeShared) }) else { return nil }
        encoder.setBuffer(table, offset: 0, index: 3)
        let width = pipeline.threadExecutionWidth
        encoder.dispatchThreads(MTLSize(width: pixels, height: 1, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: width, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        guard commands.status == .completed else { return nil }
        let pointer = output.contents().bindMemory(to: UInt16.self, capacity: samples.count)
        return Array(UnsafeBufferPointer(start: pointer, count: samples.count))
    }

    /// The kernel: the same steps as `ConversionParameters.apply` and `toned`.
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct X1ConvertParams {
        int mode;          // 1 positive, 2 colour negative, 3 black and white negative
        uint pixelCount;
        uint pad0;
        uint pad1;
        float4 base;       // base transmissions, R G B
        float4 low;        // working value mapped to black, per channel
        float4 high;       // working value mapped to white, per channel
        int toned;         // lot 3b: the tones do something
        int hasCurve;      // the curve's table is in buffer 3
        float exposureGain;
        float midtoneExponent;
        int softShadows;   // lot 3b, step C: soft toe and shoulder
        int softHighlights;
        float softKnee;
        int colored;       // lot 3b, step D: the colour does something
        float saturation;  // 1 + saturation / 100
        float pointDensity;  // D of one printer point
        float4 globalPoints;    // C/M/Y points per channel R G B
        float4 shadowPoints;
        float4 midtonePoints;
        float4 highlightPoints;
        int flexLevels;    // lot 4: FlexColor's levels
        int pad2;
        int pad3;
        int pad4;
        float4 levelExponents;  // per channel, stretched value to linear light
    };

    constant int curveSize = 4096;

    constant float minimumTransmission = 1.0f / 65535.0f;

    static float srgbDecode(float v) {
        float x = clamp(v, 0.0f, 1.0f);
        return x <= 0.04045f ? x / 12.92f : pow((x + 0.055f) / 1.055f, 2.4f);
    }

    static float srgbEncode(float v) {
        float x = clamp(v, 0.0f, 1.0f);
        return x <= 0.0031308f ? x * 12.92f : 1.055f * pow(x, 1.0f / 2.4f) - 0.055f;
    }

    static float curveAt(device const float *table, float v) {
        float x = clamp(v, 0.0f, 1.0f) * float(curveSize - 1);
        int i = min(int(x), curveSize - 2);
        float f = x - float(i);
        return table[i] + (table[i + 1] - table[i]) * f;
    }

    // One channel's stretched value n (0...1) to linear light (ConversionParameters.toned):
    // FlexColor's levels raise it to the channel's exponent (lot 4).
    static float toned(float n, bool positive, float exponent, constant X1ConvertParams &p, device const float *table) {
        bool flex = p.flexLevels != 0;
        float linear = flex ? pow(max(n, 0.0f), exponent) : (positive ? n : srgbDecode(n));
        if (p.toned == 0) { return linear; }
        float light = linear;
        float encoded = flex ? srgbEncode(linear) : (positive ? srgbEncode(n) : n);
        if (p.exposureGain != 1.0f) {
            light = min(light * p.exposureGain, 1.0f);
            encoded = srgbEncode(light);
        }
        if (p.hasCurve != 0) {
            light = srgbDecode(curveAt(table, encoded));
        }
        if (p.midtoneExponent != 1.0f) {
            light = pow(light, p.midtoneExponent);
        }
        return light;
    }

    // The soft toe and shoulder (ToneParameters.softened).
    static float softened(float n, constant X1ConvertParams &p) {
        float k = p.softKnee;
        if (p.softHighlights != 0 && n > 1.0f - k) {
            return n >= 1.0f + k ? 1.0f : n - (n - (1.0f - k)) * (n - (1.0f - k)) / (4.0f * k);
        }
        if (p.softShadows != 0 && n < k) {
            return n <= -k ? 0.0f : n + (k - n) * (k - n) / (4.0f * k);
        }
        return n;
    }

    // The colour on linear light (ColorParameters.apply).
    static float3 colored(float3 light, constant X1ConvertParams &p) {
        if (p.colored == 0) { return light; }
        const float3 luminance = float3(0.2126f, 0.7152f, 0.0722f);
        float x = clamp(srgbEncode(dot(light, luminance)), 0.0f, 1.0f);
        float c = cos(M_PI_F * x), s = sin(M_PI_F * x);
        float ws = x <= 0.5f ? c * c : 0.0f;
        float wh = x <= 0.5f ? 0.0f : c * c;
        float wm = s * s;
        float3 points = p.globalPoints.rgb + ws * p.shadowPoints.rgb + wm * p.midtonePoints.rgb + wh * p.highlightPoints.rgb;
        float3 out = min(light * pow(10.0f, -p.pointDensity * points), 1.0f);
        if (p.saturation != 1.0f) {
            float grey = dot(out, luminance);
            out = clamp(grey + p.saturation * (out - grey), 0.0f, 1.0f);
        }
        return out;
    }

    kernel void x1_convert(device const ushort *input [[buffer(0)]],
                           device ushort *output [[buffer(1)]],
                           constant X1ConvertParams &p [[buffer(2)]],
                           device const float *table [[buffer(3)]],
                           uint index [[thread_position_in_grid]]) {
        if (index >= p.pixelCount) { return; }
        uint i = index * 3;
        float3 t = float3(input[i], input[i + 1], input[i + 2]) / 65535.0f;
        float3 w;
        if (p.flexLevels != 0) {
            // FlexColor's encoded value (ConversionParameters.flexColorWorking).
            float3 value = p.mode == 3 ? float3((t.r + t.g + t.b) / 3.0f) : t;
            float3 root = sqrt(clamp(value, 0.0f, 1.0f));
            w = p.mode == 1 ? root : 1.0f - root;
        } else if (p.mode == 1) {
            w = t;
        } else if (p.mode == 2) {
            w = log10(p.base.rgb / max(t, minimumTransmission));
        } else {
            float mean = (t.r + t.g + t.b) / 3.0f;
            float baseMean = (p.base.r + p.base.g + p.base.b) / 3.0f;
            w = float3(log10(baseMean / max(mean, minimumTransmission)));
        }
        float3 span = max(p.high.rgb - p.low.rgb, 1e-6f);
        float3 n = clamp(float3(softened((w.r - p.low.r) / span.r, p), softened((w.g - p.low.g) / span.g, p),
                                softened((w.b - p.low.b) / span.b, p)), 0.0f, 1.0f);
        bool positive = p.mode == 1;
        float3 v = colored(float3(toned(n.r, positive, p.levelExponents.r, p, table),
                                  toned(n.g, positive, p.levelExponents.g, p, table),
                                  toned(n.b, positive, p.levelExponents.b, p, table)), p);
        output[i] = ushort(rint(v.r * 65535.0f));
        output[i + 1] = ushort(rint(v.g * 65535.0f));
        output[i + 2] = ushort(rint(v.b * 65535.0f));
    }
    """
}

/// The conversion of an image: on the GPU when there is one, otherwise the
/// CPU reference. The same function for the screen and the export.
public enum Conversion {
    public static func render(_ image: RGB16Image, parameters: ConversionParameters,
                              engine: RenderEngine? = RenderEngine.shared) -> RGB16Image {
        guard parameters.mode != .off else { return image }
        if let engine, let samples = engine.convert(image.samples, parameters: parameters) {
            return RGB16Image(width: image.width, height: image.height, samples: samples)
        }
        return ConversionCPU.render(image, parameters: parameters)
    }
}
