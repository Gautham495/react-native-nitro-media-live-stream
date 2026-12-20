package com.margelo.nitro.nitromedialivestream

import androidx.annotation.Keep
import com.facebook.proguard.annotations.DoNotStrip
import com.margelo.nitro.camera.HybridCameraOutputSpec
import com.margelo.nitro.core.Promise
import com.margelo.nitro.nitrovisioncameraanvil.capture.AnvilCaptureProvider

/** Autolinked root object, exported to JS as `MediaLiveStream`. */
@Keep
@DoNotStrip
class HybridMediaLiveStreamFactory : HybridMediaLiveStreamFactorySpec() {
  override fun createPublisher(output: HybridCameraOutputSpec, config: LivePublisherConfig): Promise<HybridLivePublisherSpec> {
    // The Anvil output is the shared capture core: it owns the StreamPack pipeline that
    // the camera and the microphone feed, and any library can add an output to it.
    val provider =
      output as? AnvilCaptureProvider
        ?: return Promise.rejected(IllegalArgumentException("output must come from VisionCameraAnvil.createOutput()"))
    val lowered = config.url.lowercase()
    if (!lowered.startsWith("rtmp://") && !lowered.startsWith("rtmps://") && !lowered.startsWith("srt://")) {
      return Promise.rejected(IllegalArgumentException("the URL must start with rtmp://, rtmps:// or srt://"))
    }
    return Promise.resolved(HybridLivePublisher(provider, config) as HybridLivePublisherSpec)
  }
}