import MetalKit
import SwiftUI

/// Pools of red light drifting behind every page. All pages read one clock, so moving between them never
/// makes the light jump.
struct Glow: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var phase
  /// Set to hold the light at one moment.
  @Environment(\.glowTime) private var fixed

  var body: some View {
    let isStill =
      reduceMotion || phase == .background || ProcessInfo.processInfo.isLowPowerModeEnabled
    Group {
      if let light = Light.shared {
        if let fixed, let image = light.image(at: fixed) {
          Image(decorative: image, scale: 2).resizable()
        } else {
          GlowSurface(light: light, isStill: isStill)
        }
      } else {
        LinearGradient(
          colors: [Color(0xB00A22), Color(0x2A0209)], startPoint: .top, endPoint: .bottom)
      }
    }
    .background(Color(0x2A0209))
    .accessibilityHidden(true)
  }
}

extension EnvironmentValues {
  @Entry var glowTime: Double?
}

/// Draws the light. Compiled when the app starts, because building it ahead of time needs a separate Xcode
/// download.
@MainActor
final class Light {
  static let shared = Light()
  static let format = MTLPixelFormat.bgra8Unorm
  let device: any MTLDevice
  private let queue: any MTLCommandQueue
  private let pipeline: any MTLRenderPipelineState

  private init?() {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
      let library = try? device.makeLibrary(source: Self.source, options: nil)
    else { return nil }
    let drawing = MTLRenderPipelineDescriptor()
    drawing.vertexFunction = library.makeFunction(name: "page")
    drawing.fragmentFunction = library.makeFunction(name: "glow")
    drawing.colorAttachments[0].pixelFormat = Self.format
    guard let pipeline = try? device.makeRenderPipelineState(descriptor: drawing) else {
      return nil
    }
    self.device = device
    self.queue = queue
    self.pipeline = pipeline
  }

  func draw(
    at time: Double, in pass: MTLRenderPassDescriptor, size: CGSize, to drawable: (any MTLDrawable)?
  )
    -> (any MTLCommandBuffer)?
  {
    guard let buffer = queue.makeCommandBuffer(),
      let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
    else { return nil }
    let pools = Pool.drifted(Float(time))
    var about = SIMD4<Float>(
      Float(size.width), Float(size.height), Float(time), Float(pools.count))
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentBytes(
      pools, length: pools.count * MemoryLayout<Pool>.stride, index: 0)
    encoder.setFragmentBytes(&about, length: MemoryLayout.size(ofValue: about), index: 1)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    if let drawable { buffer.present(drawable) }
    buffer.commit()
    return buffer
  }

  func image(at time: Double, width: Int = 786, height: Int = 1_704) -> CGImage? {
    let wanted = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: Self.format, width: width, height: height, mipmapped: false)
    wanted.usage = .renderTarget
    wanted.storageMode = .shared
    guard let texture = device.makeTexture(descriptor: wanted) else { return nil }
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].storeAction = .store
    draw(at: time, in: pass, size: CGSize(width: width, height: height), to: nil)?
      .waitUntilCompleted()
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    texture.getBytes(
      &bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    return CGContext(
      data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    )?.makeImage()
  }

  private static let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct Pool { float4 place; float4 light; };
    static float noise(float2 p) {
      p = fract(p * float2(123.34, 456.21));
      p += dot(p, p + 45.32);
      return fract(p.x * p.y);
    }
    vertex float4 page(uint id [[vertex_id]]) {
      return float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0, 1);
    }
    fragment float4 glow(float4 at [[position]], constant Pool *pools [[buffer(0)]],
                         constant float4 &about [[buffer(1)]]) {
      float2 p = at.xy / about.xy;
      float time = about.z;
      // Two slow bends, the second riding on the first, so the light pours rather than slides.
      float2 q = p + float2(
        0.085 * sin(p.y * 4.6 + 1.3 + time * 0.42) + 0.035 * sin(p.y * 8.3 + p.x * 3 - time * 0.31),
        0.050 * sin(p.x * 3.9 + 0.6 - time * 0.37) + 0.020 * sin(p.x * 7.1 + p.y * 5 + time * 0.29));
      q += float2(0.040 * sin(q.y * 7.0 - time * 0.53), 0.028 * sin(q.x * 6.0 + time * 0.47));
      float3 c = float3(0.006, 0.001, 0.003);
      for (int i = 0; i < int(about.w); i++) {
        float2 d = (q - pools[i].place.xy) / pools[i].place.zw;
        float r = dot(d, d);
        float k = pools[i].light.a * (0.72 * exp(-r) + 0.28 / (1 + 2.4 * r) * exp(-r * 0.25));
        if (k > 0) c += pools[i].light.rgb * k; else c *= max(0.0, 1 + k);
      }
      // Holds the hue as it brightens, so red never turns pink.
      float m = max(c.r, max(c.g, c.b));
      c = mix(c / (1 + 0.9 * m), c / (1 + 0.9 * c), 0.25);
      c = select(1.055 * pow(c, 1 / 2.4) - 0.055, 12.92 * c, c < 0.0031308);
      float grain = noise(floor(at.xy)) + noise(floor(at.xy) + 37.7) - 1;
      return float4(saturate(c + grain * 0.011), 1);
    }
    """
}

/// One pool of light, or of dark where its strength is below zero. Laid out as the shader reads it.
private struct Pool {
  /// Across and down the page, then how wide and tall.
  var place: SIMD4<Float>
  let light: SIMD4<Float>

  private static let resting = [
    Pool(place: [0.80, 0.13, 0.70, 0.25], light: [1.60, 0.005, 0.036, 1.00]),
    Pool(place: [0.10, 0.36, 0.62, 0.24], light: [0.95, 0.003, 0.022, 0.80]),
    Pool(place: [0.10, 0.92, 0.60, 0.20], light: [0.50, 0.002, 0.016, 0.60]),
    Pool(place: [0.02, 0.05, 0.44, 0.13], light: [0, 0, 0, -0.78]),
    Pool(place: [0.62, 0.30, 0.30, 0.13], light: [1.50, 0.010, 0.050, 0.55]),
    Pool(place: [1.00, 0.46, 0.36, 0.14], light: [0, 0, 0, -0.75]),
    Pool(place: [0.30, 0.66, 0.40, 0.13], light: [0, 0, 0, -0.55]),
    Pool(place: [0.95, 0.80, 0.46, 0.17], light: [0.85, 0.003, 0.022, 0.70]),
  ]

  /// Each pool wanders on its own pair of rhythms, so the pattern never visibly repeats.
  static func drifted(_ time: Float) -> [Pool] {
    resting.enumerated().map { index, pool in
      let k = Float(index)
      var moved = pool
      moved.place.x += 0.37 * (sin(time * (0.40 + 0.041 * k) + k * 2.1) - sin(k * 2.1))
      moved.place.y += 0.17 * (cos(time * (0.33 + 0.033 * k) + k * 1.3) - cos(k * 1.3))
      return moved
    }
  }
}

private struct GlowSurface: UIViewRepresentable {
  let light: Light
  let isStill: Bool

  func makeCoordinator() -> Painter { Painter(light) }

  func makeUIView(context: Context) -> MTKView {
    let view = MTKView(frame: .zero, device: light.device)
    view.colorPixelFormat = Light.format
    view.delegate = context.coordinator
    view.preferredFramesPerSecond = 30
    view.isUserInteractionEnabled = false
    // The light is soft, so one pixel a point is plenty.
    view.contentScaleFactor = 1
    return view
  }

  func updateUIView(_ view: MTKView, context: Context) {
    view.isPaused = isStill
    view.enableSetNeedsDisplay = isStill
    if isStill { view.setNeedsDisplay() }
  }

  @MainActor
  final class Painter: NSObject, MTKViewDelegate {
    private static let started = CACurrentMediaTime()
    private let light: Light
    init(_ light: Light) { self.light = light }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
      guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else {
        return
      }
      _ = light.draw(
        at: view.isPaused ? 0 : CACurrentMediaTime() - Self.started, in: pass,
        size: view.drawableSize, to: drawable)
    }
  }
}
