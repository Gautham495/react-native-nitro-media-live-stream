import Foundation
import NitroModules
import NitroVisionCameraAnvil
import VisionCamera

/// Autolinked root object, exported to JS as `MediaLiveStream`.
final class HybridMediaLiveStreamFactory: HybridMediaLiveStreamFactorySpec {
  func createPublisher(output: any HybridCameraOutputSpec, config: LivePublisherConfig) throws
    -> Promise<any HybridLivePublisherSpec>
  {
    // The Anvil output is the shared capture core: it hands out camera frames and
    // microphone buffers to any number of consumers.
    guard let source = output as? any AnvilCaptureSource else {
      return Promise.rejected(
        withError: LiveStreamError("output must come from VisionCameraAnvil.createOutput()"))
    }
    let lowered = config.url.lowercased()
    guard lowered.hasPrefix("rtmp://") || lowered.hasPrefix("rtmps://") || lowered.hasPrefix("srt://") else {
      return Promise.rejected(
        withError: LiveStreamError("the URL must start with rtmp://, rtmps:// or srt://"))
    }
    let publisher: any HybridLivePublisherSpec = HybridLivePublisher(source: source, config: config)
    return Promise.resolved(withResult: publisher)
  }
}
