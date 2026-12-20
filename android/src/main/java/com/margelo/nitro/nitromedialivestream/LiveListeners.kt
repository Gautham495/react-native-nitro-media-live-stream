package com.margelo.nitro.nitromedialivestream

import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicLong

/** Thread-safe list of JS listeners for one event type. */
internal class LiveListeners<Event> {
  private val listeners = CopyOnWriteArrayList<Pair<Long, (Event) -> Unit>>()
  private val nextId = AtomicLong(0)

  fun add(listener: (Event) -> Unit): LiveListenerSubscription {
    val id = nextId.incrementAndGet()
    listeners.add(Pair(id, listener))
    return LiveListenerSubscription { listeners.removeAll { it.first == id } }
  }

  fun emit(event: Event) {
    for (entry in listeners) {
      entry.second(event)
    }
  }
}
