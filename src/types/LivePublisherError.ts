/**
 * Emitted by `addErrorListener` when a live stream fails after it was started.
 * Failures of `start()` itself reject its promise instead.
 */
export interface LivePublisherError {
  /**
   * What the transport reported.
   */
  message: string;
}
