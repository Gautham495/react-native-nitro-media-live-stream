import AVFoundation
import CoreMedia
import Foundation
import HaishinKit
import RTMPHaishinKit
import SRTHaishinKit

/// One connection to a streaming server. HaishinKit encodes and sends; this protocol
/// hides whether it does so over RTMP or SRT.
protocol LiveTransport: AnyObject {
  func configure(video: VideoCodecSettings, audio: AudioCodecSettings) async throws
  /// Connects and asks the server to accept the stream. Throws when either fails.
  func connect() async throws
  /// Hands HaishinKit a camera frame or a microphone buffer.
  func append(_ sampleBuffer: CMSampleBuffer) async
  func close() async
  /// Finishes when the connection is lost, with what the server reported. Never
  /// finishes for transports that cannot observe that.
  func waitForFailure() async -> String?
}

struct LiveStreamError: Error, LocalizedError, CustomStringConvertible {
  let message: String

  init(_ message: String) {
    self.message = message
  }

  var description: String { message }
  var errorDescription: String? { message }
}

final class RTMPTransport: LiveTransport {
  private let connection = RTMPConnection()
  private let stream: RTMPStream
  private let serverURL: String
  private let streamKey: String

  /// `url` is `rtmp(s)://host[:port]/app`. When no key is given, the last path
  /// component of the URL is the key.
  init(url: String, streamKey: String?) throws {
    if let key = streamKey, !key.isEmpty {
      self.serverURL = url.hasSuffix("/") ? String(url.dropLast()) : url
      self.streamKey = key
    } else {
      guard let slash = url.lastIndex(of: "/"), url.distance(from: url.startIndex, to: slash) > "rtmps://".count
      else {
        throw LiveStreamError("the RTMP URL has no stream key; pass streamKey or append it to the URL")
      }
      self.serverURL = String(url[..<slash])
      self.streamKey = String(url[url.index(after: slash)...])
      guard !self.streamKey.isEmpty else {
        throw LiveStreamError("the RTMP URL has no stream key; pass streamKey or append it to the URL")
      }
    }
    self.stream = RTMPStream(connection: connection)
  }

  func configure(video: VideoCodecSettings, audio: AudioCodecSettings) async throws {
    try await stream.setVideoSettings(video)
    try await stream.setAudioSettings(audio)
  }

  func connect() async throws {
    _ = try await connection.connect(serverURL)
    _ = try await stream.publish(streamKey)
  }

  func append(_ sampleBuffer: CMSampleBuffer) async {
    await stream.append(sampleBuffer)
  }

  func close() async {
    _ = try? await stream.close()
    try? await connection.close()
  }

  func waitForFailure() async -> String? {
    for await status in await connection.status {
      // Status codes are the classic NetConnection strings.
      if status.level == "error" || status.code == "NetConnection.Connect.Closed" {
        return status.description.isEmpty ? status.code : "\(status.code): \(status.description)"
      }
    }
    return nil
  }
}

final class SRTTransport: LiveTransport {
  private let connection = SRTConnection()
  private let stream: SRTStream
  private let url: URL

  init(url: String) throws {
    guard let parsed = URL(string: url) else {
      throw LiveStreamError("the SRT URL is not valid")
    }
    self.url = parsed
    self.stream = SRTStream(connection: connection)
  }

  func configure(video: VideoCodecSettings, audio: AudioCodecSettings) async throws {
    try await stream.setVideoSettings(video)
    try await stream.setAudioSettings(audio)
  }

  func connect() async throws {
    try await connection.connect(url)
    await stream.publish()
  }

  func append(_ sampleBuffer: CMSampleBuffer) async {
    await stream.append(sampleBuffer)
  }

  func close() async {
    await stream.close()
    await connection.close()
  }

  func waitForFailure() async -> String? {
    // HaishinKit's SRT connection does not publish a status stream. Wait until
    // cancelled.
    while !Task.isCancelled {
      try? await Task.sleep(nanoseconds: 1_000_000_000)
    }
    return nil
  }
}
