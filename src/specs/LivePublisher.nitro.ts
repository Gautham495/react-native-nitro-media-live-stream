import type { HybridObject } from 'react-native-nitro-modules';
import type { LivePublisherState } from '../types/LivePublisherState';
import type { LivePublisherError } from '../types/LivePublisherError';
import type { LiveListenerSubscription } from '../types/LiveListenerSubscription';

/**
 * Publishes the camera and microphone of an Anvil output to one RTMP or SRT server.
 *
 * It has its own encoder, fed by the same capture pipeline as Anvil's recorder. So it
 * runs with or without a recording, and its bit rate does not affect the recording.
 *
 * Create one with `MediaLiveStream.createPublisher(output, config)`.
 */
export interface LivePublisher
  extends HybridObject<{
    ios: 'swift';
    android: 'kotlin';
  }> {
  /**
   * Current lifecycle state.
   */
  readonly state: LivePublisherState;

  /**
   * Connects and starts sending. Resolves when the server accepted the stream.
   *
   * The output must be attached to a running camera. Rejects when the publisher is
   * `connecting` or `live`, or when the connection fails; the state is then `failed`.
   */
  start(): Promise<void>;
  /**
   * Stops sending and closes the connection. Resolves when that is done. Safe to call
   * in any state.
   */
  stop(): Promise<void>;

  /**
   * The state changed.
   */
  addStateListener(
    listener: (state: LivePublisherState) => void
  ): LiveListenerSubscription;
  /**
   * The stream failed after it was started.
   */
  addErrorListener(
    listener: (error: LivePublisherError) => void
  ): LiveListenerSubscription;
}
