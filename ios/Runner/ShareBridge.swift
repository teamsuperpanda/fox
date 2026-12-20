import Flutter
import UIKit

final class ShareBridge {
  private static let appGroup = "group.com.teamsuperpanda.fox"
  private static let pendingFileName = "pending-share.json"

  private var channel: FlutterMethodChannel?
  private var ready = false
  private var observer: NSObjectProtocol?

  func register(with messenger: FlutterBinaryMessenger) {
    let methodChannel = FlutterMethodChannel(
      name: "fox/share",
      binaryMessenger: messenger
    )
    channel = methodChannel
    methodChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "listen":
        self.ready = true
        result(self.drainPending())
      case "stop":
        self.ready = false
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    observer = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.flushPending()
    }
  }

  deinit {
    if let observer = observer {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  /// The share extension writes its items here so both processes agree on the
  /// same path. Caches keeps a pending share out of device backups.
  private func pendingURL() -> URL? {
    guard
      let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: ShareBridge.appGroup
      )
    else {
      return nil
    }
    return container
      .appendingPathComponent("Library/Caches", isDirectory: true)
      .appendingPathComponent(ShareBridge.pendingFileName)
  }

  private func drainPending() -> [[String: Any]] {
    guard let url = pendingURL(), FileManager.default.fileExists(atPath: url.path)
    else {
      return []
    }
    defer { try? FileManager.default.removeItem(at: url) }
    guard
      let data = try? Data(contentsOf: url),
      let items = try? JSONDecoder().decode([String].self, from: data),
      !items.isEmpty
    else {
      return []
    }
    return [["items": items]]
  }

  private func flushPending() {
    guard ready, let channel = channel else { return }
    for payload in drainPending() {
      channel.invokeMethod("share", arguments: payload)
    }
  }
}
