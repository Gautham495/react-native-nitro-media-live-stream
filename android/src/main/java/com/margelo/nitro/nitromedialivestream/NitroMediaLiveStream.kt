package com.margelo.nitro.nitromedialivestream
  
import com.facebook.proguard.annotations.DoNotStrip

@DoNotStrip
class NitroMediaLiveStream : HybridNitroMediaLiveStreamSpec() {
  override fun multiply(a: Double, b: Double): Double {
    return a * b
  }
}
