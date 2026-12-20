/**
 * Where and how to publish.
 *
 * Resolution, frame rate, codec and whether there is audio come from the Anvil output
 * the publisher is created on. Only the bit rates are set here, because a live stream
 * usually needs a lower bit rate than a recording.
 */
export interface LivePublisherConfig {
  /**
   * Server URL.
   *
   * - RTMP: `rtmp://host[:port]/app` or `rtmps://...`. Put the stream key in
   *   `streamKey`, or append it as the last path component and leave `streamKey` out.
   * - SRT: `srt://host:port`, with options such as `streamid` and `passphrase` as query
   *   parameters.
   */
  url: string;
  /**
   * RTMP stream key (stream name). Ignored for SRT.
   */
  streamKey?: string;
  /**
   * Video bit rate in bits per second.
   *
   * @default 2500000
   */
  videoBitRate?: number;
  /**
   * Audio bit rate in bits per second.
   *
   * @default 128000
   */
  audioBitRate?: number;
}
