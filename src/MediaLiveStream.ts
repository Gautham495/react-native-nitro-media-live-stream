import { NitroModules } from 'react-native-nitro-modules';

import type { MediaLiveStreamFactory } from './specs/MediaLiveStreamFactory.nitro';

/**
 * Entry point of `react-native-nitro-media-live-stream`.
 */
export const MediaLiveStream =
  NitroModules.createHybridObject<MediaLiveStreamFactory>(
    'MediaLiveStreamFactory'
  );
