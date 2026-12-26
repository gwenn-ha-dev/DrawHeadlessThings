import NNC
import XCTest

@testable import _MediaGenerationKit
@testable import dht_server

/// Regression tests for issue #2: the first live preview of an LTX-2.3
/// generation trapped (SIGTRAP) and took the whole server down.
final class LivePreviewTests: XCTestCase {
  private func zeroLatent(frames: Int, height: Int, width: Int, channels: Int) -> Tensor<Float16> {
    var latent = Tensor<Float16>(.CPU, .NHWC(frames, height, width, channels))
    latent.withUnsafeMutableBytes { _ = $0.initializeMemory(as: UInt8.self, repeating: 0) }
    return latent
  }

  func testUndecodableLTXPreviewIsNilNotATrap() {
    // 512×384 at 32× spatial compression, plus packed audio rows.
    for frames in [1, 5] {
      let latent = zeroLatent(frames: frames, height: 14, width: 16, channels: 128)
      XCTAssertNil(encodePreviewPNG(.init(tensor: latent, version: .ltx2)))
      XCTAssertNil(encodePreviewPNG(.init(tensor: latent, version: .ltx2_3)))
    }
  }

  func testDecodablePreviewStillYieldsPNG() throws {
    let latent = zeroLatent(frames: 1, height: 64, width: 64, channels: 16)
    let png = try XCTUnwrap(encodePreviewPNG(.init(tensor: latent, version: .zImage)))
    XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
  }
}
