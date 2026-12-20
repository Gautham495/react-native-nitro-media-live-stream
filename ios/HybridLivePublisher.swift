import AVFoundation
import CoreMedia
import Foundation
import HaishinKit
import NitroModules
import NitroVisionCameraAnvil
import VideoToolbox

/// Publishes an Anvil output's camera frames and microphone buffers with HaishinKit.
///
/// It is a consumer of the Anvil capture source, next to Anvil's recorder. The buffers
/// arrive on capture queues and are passed to HaishinKit, which encodes and sends them.
final class HybridLivePublisher: HybridLivePublisherSpec, AnvilSampleConsumer {
  let wantsAudio: Bool

  private let source: any AnvilCaptureSource
  private let config: LivePublisherConfig

  private let lock = NSLock()
  private var lockedState = LivePublisherState.idle
  private var stopRequested = false
  private var transport: (any LiveTransport)?
  private var continuation: AsyncStream<CMSampleBuffer>.Continuation?
  private var pump: Task<Void, Never>?
  private var monitor: Task<Void, Never>?

  private let stateListeners = LiveListeners<LivePublisherState>()
  private let errorListeners = LiveListeners<LivePublisherError>()

  init(source: any AnvilCaptureSource, config: LivePublisherConfig) {
    self.source = source
    self.config = config
    self.wantsAudio = source.isAudioEnabled
    super.init()
  }

  var state: LivePublisherState {
    lock.lock()
    defer { lock.unlock() }
    return lockedState
  }

  private func setState(_ newState: LivePublisherState) {
    lock.lock()
    let changed = lockedState != newState
    lockedState = newState
    lock.unlock()
    if changed { stateListeners.emit(newState) }
  }

  // MARK: - JS methods

  func start() throws -> Promise<Void> {
    return Promise.async { try await self.startPublishing() }
  }

  func stop() throws -> Promise<Void> {
    return Promise.async { await self.stopPublishing(failure: nil) }
  }

  func addStateListener(listener: @escaping (LivePublisherState) -> Void) throws -> LiveListenerSubscription {
    return stateListeners.add(listener)
  }

  func addErrorListener(listener: @escaping (LivePublisherError) -> Void) throws -> LiveListenerSubscription {
    return errorListeners.add(listener)
  }

  // MARK: - AnvilSampleConsumer

  func anvilCapture(didOutputVideo sampleBuffer: CMSampleBuffer) {
    yield(sampleBuffer)
  }

  func anvilCapture(didOutputAudio sampleBuffer: CMSampleBuffer) {
    yield(sampleBuffer)
  }

  private func yield(_ sampleBuffer: CMSampleBuffer) {
    lock.lock()
    let target = continuation
    lock.unlock()
    target?.yield(sampleBuffer)
  }

  // MARK: - Publishing

  private func startPublishing() async throws {
    lock.lock()
    let current = lockedState
    if current == .connecting || current == .live {
      lock.unlock()
      throw LiveStreamError("start() is not valid while connecting or live")
    }
    stopRequested = false
    lock.unlock()
    setState(.connecting)

    let newTransport: any LiveTransport
    do {
      // The encoded size must match the frames, or HaishinKit scales to its default.
      guard let videoSettings = source.recommendedVideoSettings(fileType: .mp4),
        let width = videoSettings[AVVideoWidthKey] as? NSNumber,
        let height = videoSettings[AVVideoHeightKey] as? NSNumber
      else {
        throw LiveStreamError("the output is not attached to an active Camera")
      }
      newTransport = try makeTransport()
      try await newTransport.configure(
        video: VideoCodecSettings(
          videoSize: CGSize(width: width.doubleValue, height: height.doubleValue),
          bitRate: Int(config.videoBitRate ?? 2_500_000),
          profileLevel: kVTProfileLevel_H264_High_AutoLevel as String,
          maxKeyFrameIntervalDuration: 2),
        audio: AudioCodecSettings(bitRate: Int(config.audioBitRate ?? 128_000)))
      try await newTransport.connect()
    } catch {
      setState(.failed)
      throw error
    }

    lock.lock()
    let cancelled = stopRequested
    lock.unlock()
    if cancelled {
      await newTransport.close()
      setState(.idle)
      throw LiveStreamError("stop() was called while connecting")
    }

    // One task drains the buffers in order. Yielding never blocks the capture queue;
    // when the network is slow the oldest waiting buffers are dropped.
    var newContinuation: AsyncStream<CMSampleBuffer>.Continuation?
    let buffers = AsyncStream<CMSampleBuffer>(bufferingPolicy: .bufferingNewest(120)) { continuation in
      newContinuation = continuation
    }
    let newPump = Task {
      for await buffer in buffers {
        await newTransport.append(buffer)
      }
    }
    let newMonitor = Task { [weak self] in
      let reason = await newTransport.waitForFailure()
      guard !Task.isCancelled, let self = self else { return }
      await self.stopPublishing(failure: reason ?? "the connection was closed")
    }

    lock.lock()
    transport = newTransport
    continuation = newContinuation
    pump = newPump
    monitor = newMonitor
    lock.unlock()

    source.addConsumer(self)
    setState(.live)
  }

  /// Detaches from the capture source and closes the connection. With `failure` set,
  /// the publisher ends in the `failed` state and reports the reason.
  private func stopPublishing(failure: String?) async {
    lock.lock()
    stopRequested = true
    let oldTransport = transport
    let oldContinuation = continuation
    let oldPump = pump
    let oldMonitor = monitor
    transport = nil
    continuation = nil
    pump = nil
    monitor = nil
    let wasConnecting = lockedState == .connecting
    lock.unlock()

    source.removeConsumer(self)
    oldContinuation?.finish()
    oldMonitor?.cancel()
    oldPump?.cancel()
    await oldTransport?.close()

    // While connecting, startPublishing() sees stopRequested and sets the state itself.
    if wasConnecting { return }
    if let failure {
      guard oldTransport != nil else { return }
      setState(.failed)
      errorListeners.emit(LivePublisherError(message: failure))
    } else {
      setState(.idle)
    }
  }

  private func makeTransport() throws -> any LiveTransport {
    let url = config.url
    let lowered = url.lowercased()
    if lowered.hasPrefix("rtmp://") || lowered.hasPrefix("rtmps://") {
      return try RTMPTransport(url: url, streamKey: config.streamKey)
    }
    if lowered.hasPrefix("srt://") {
      return try SRTTransport(url: url)
    }
    throw LiveStreamError("the URL must start with rtmp://, rtmps:// or srt://")
  }
}
