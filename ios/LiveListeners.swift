import Foundation

/// Thread-safe list of JS listeners for one event type.
final class LiveListeners<Event> {
  private let lock = NSLock()
  private var listeners: [Int: (Event) -> Void] = [:]
  private var nextId = 0

  func add(_ listener: @escaping (Event) -> Void) -> LiveListenerSubscription {
    lock.lock()
    let id = nextId
    nextId += 1
    listeners[id] = listener
    lock.unlock()
    return LiveListenerSubscription(remove: { [weak self] in
      guard let self = self else { return }
      self.lock.lock()
      self.listeners.removeValue(forKey: id)
      self.lock.unlock()
    })
  }

  func emit(_ event: Event) {
    lock.lock()
    let snapshot = listeners.sorted { $0.key < $1.key }.map { $0.value }
    lock.unlock()
    for listener in snapshot {
      listener(event)
    }
  }
}
