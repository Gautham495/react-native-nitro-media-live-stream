package com.margelo.nitro.medialivestream

import android.net.Uri
import androidx.annotation.Keep
import com.facebook.proguard.annotations.DoNotStrip
import com.margelo.nitro.core.Promise
import com.margelo.nitro.visioncameraanvil.capture.AnvilCaptureProvider
import io.github.thibaultbee.streampack.core.configuration.mediadescriptor.UriMediaDescriptor
import io.github.thibaultbee.streampack.core.elements.encoders.AudioCodecConfig
import io.github.thibaultbee.streampack.core.elements.encoders.VideoCodecConfig
import io.github.thibaultbee.streampack.core.pipelines.outputs.encoding.IConfigurableAudioVideoEncodingPipelineOutput
import io.github.thibaultbee.streampack.core.utils.InternalStreamPackApi
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Publishes an Anvil output's camera and microphone to an RTMP or SRT server.
 *
 * It adds a second encoding output to the StreamPack pipeline the Anvil output owns.
 * StreamPack's default endpoint picks RTMP or SRT from the URL; the `streampack-rtmp`
 * and `streampack-srt` artifacts this library depends on provide the implementations.
 */
@Keep
@DoNotStrip
@OptIn(InternalStreamPackApi::class)
class HybridLivePublisher internal constructor(
  private val provider: AnvilCaptureProvider,
  private val config: LivePublisherConfig,
) : HybridLivePublisherSpec() {
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
  private val mutex = Mutex()

  // Guarded by mutex.
  private var liveOutput: IConfigurableAudioVideoEncodingPipelineOutput? = null
  private var monitorJob: Job? = null

  @Volatile private var currentState = LivePublisherState.IDLE

  private val stateListeners = LiveListeners<LivePublisherState>()
  private val errorListeners = LiveListeners<LivePublisherError>()

  override val state: LivePublisherState
    get() = currentState

  private fun setState(newState: LivePublisherState) {
    if (currentState == newState) return
    currentState = newState
    stateListeners.emit(newState)
  }

  override fun start(): Promise<Unit> =
    Promise.async(scope) {
      mutex.withLock {
        if (currentState == LivePublisherState.CONNECTING || currentState == LivePublisherState.LIVE) {
          throw IllegalStateException("start() is not valid while connecting or live")
        }
        if (!provider.isAttachedToCamera) {
          throw IllegalStateException("the output is not attached to an active Camera")
        }
        setState(LivePublisherState.CONNECTING)
        try {
          val output = createOutput()
          liveOutput = output
          // Opens the connection and starts the encoder. Throws when the server
          // refuses or cannot be reached.
          output.startStream(UriMediaDescriptor(Uri.parse(targetUrl())))
          monitorJob =
            scope.launch {
              output.throwableFlow.drop(1).filterNotNull().collect { error -> fail(error.message ?: error.toString()) }
            }
          setState(LivePublisherState.LIVE)
        } catch (error: Throwable) {
          releaseOutput()
          setState(LivePublisherState.FAILED)
          throw error
        }
        Unit
      }
    }

  override fun stop(): Promise<Unit> =
    Promise.async(scope) {
      mutex.withLock {
        releaseOutput()
        setState(LivePublisherState.IDLE)
      }
    }

  override fun addStateListener(listener: (state: LivePublisherState) -> Unit): LiveListenerSubscription =
    stateListeners.add(listener)

  override fun addErrorListener(listener: (error: LivePublisherError) -> Unit): LiveListenerSubscription =
    errorListeners.add(listener)

  /**
   * Adds an encoding output for the live stream. It uses the resolution, frame rate and
   * codec of Anvil's recorder, because StreamPack cannot change the source configuration
   * while another output is streaming. Only the bit rates differ.
   */
  private suspend fun createOutput(): IConfigurableAudioVideoEncodingPipelineOutput {
    val recordVideo = provider.videoCodecConfig
    val recordAudio = provider.audioCodecConfig
    if (recordAudio != null) provider.prepareAudio()
    val pipeline = provider.awaitPipeline()
    val output =
      pipeline.createEncodingOutput(
        withAudio = recordAudio != null,
        withVideo = true,
        targetRotation = provider.targetRotation,
      )
    try {
      if (recordAudio != null) {
        output.setAudioCodecConfig(
          AudioCodecConfig(
            mimeType = recordAudio.mimeType,
            startBitrate = (config.audioBitRate ?: 128_000.0).roundToInt(),
            sampleRate = recordAudio.sampleRate,
            channelConfig = recordAudio.channelConfig,
            byteFormat = recordAudio.byteFormat,
          ),
        )
      }
      output.setVideoCodecConfig(
        VideoCodecConfig(
          mimeType = recordVideo.mimeType,
          startBitrate = (config.videoBitRate ?: 2_500_000.0).roundToInt(),
          resolution = recordVideo.resolution,
          fps = recordVideo.fps,
          gopDurationInS = 2f,
        ),
      )
    } catch (error: Throwable) {
      runCatching { pipeline.removeOutput(output) }
      runCatching { output.release() }
      throw error
    }
    return output
  }

  /** RTMP servers take the stream key as the last path component of the URL. */
  private fun targetUrl(): String {
    val url = config.url
    val key = config.streamKey
    val isRtmp = url.lowercase().startsWith("rtmp")
    return if (isRtmp && !key.isNullOrEmpty()) url.trimEnd('/') + "/" + key else url
  }

  /** Stops, closes and removes the live output. Call with the mutex held. */
  private suspend fun releaseOutput() {
    monitorJob?.cancel()
    monitorJob = null
    val output = liveOutput ?: return
    liveOutput = null
    runCatching { output.stopStream() }
    runCatching { output.close() }
    runCatching { provider.awaitPipeline().removeOutput(output) }
    runCatching { output.release() }
  }

  /** The connection was lost after the stream had started. */
  private fun fail(message: String) {
    scope.launch {
      mutex.withLock {
        if (currentState != LivePublisherState.LIVE) return@withLock
        releaseOutput()
        setState(LivePublisherState.FAILED)
        errorListeners.emit(LivePublisherError(message))
      }
    }
  }

  override fun dispose() {
    super.dispose()
    scope.launch {
      mutex.withLock { releaseOutput() }
    }
  }
}
