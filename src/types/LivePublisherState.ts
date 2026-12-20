/**
 * Lifecycle state of a publisher.
 *
 * - `idle`: created, or stopped and ready to start again
 * - `connecting`: `start()` is in progress
 * - `live`: connected and sending
 * - `failed`: the connection could not be made or was lost. Call `start()` to try
 *   again. There is no automatic reconnect.
 */
export type LivePublisherState = 'idle' | 'connecting' | 'live' | 'failed';
