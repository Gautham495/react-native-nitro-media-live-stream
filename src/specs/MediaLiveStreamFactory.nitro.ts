import type { HybridObject } from 'react-native-nitro-modules';
import type { CameraOutput } from 'react-native-vision-camera';
import type { LivePublisher } from './LivePublisher.nitro';
import type { LivePublisherConfig } from '../types/LivePublisherConfig';

/**
 * Root object of `react-native-nitro-media-live-stream`. Exported from the package as
 * `MediaLiveStream`.
 */
export interface MediaLiveStreamFactory
  extends HybridObject<{
    ios: 'swift';
    android: 'kotlin';
  }> {
  /**
   * Creates a publisher on an Anvil camera output.
   *
   * `output` must come from `VisionCameraAnvil.createOutput(...)` of
   * `react-native-nitro-vision-camera-anvil`. The same output can record and publish at
   * the same time.
   *
   * Rejects when `output` is not an Anvil output or the URL is not `rtmp://`,
   * `rtmps://` or `srt://`.
   */
  createPublisher(
    output: CameraOutput,
    config: LivePublisherConfig
  ): Promise<LivePublisher>;
}
