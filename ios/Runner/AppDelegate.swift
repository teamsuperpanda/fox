import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let shareBridge = ShareBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Runs before the Flutter engine starts, so the flag is set before Hive
    // opens any box. Fox List promises its data never leaves the device, and both
    // Hive's Documents directory and Application Support are otherwise part of
    // iCloud/iTunes device backups.
    AppDelegate.excludeFoxDataFromBackup()
    UNUserNotificationCenter.current().delegate =
      self as? UNUserNotificationCenterDelegate
    if let shortcutItem =
      launchOptions?[.shortcutItem] as? UIApplicationShortcutItem
    {
      FoxShortcutBridge.shared.receive(shortcutItem.type)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FoxWidgetPlugin") {
      FoxWidgetPlugin.register(with: registrar)
    }
    shareBridge.register(with: engineBridge.applicationRegistrar.messenger())
    FoxShortcutBridge.shared.configure(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }

  override func application(
    _ application: UIApplication,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    FoxShortcutBridge.shared.receive(shortcutItem.type)
    completionHandler(true)
  }

  private static func excludeFoxDataFromBackup() {
    let fileManager = FileManager.default
    let directories: [FileManager.SearchPathDirectory] = [
      .documentDirectory,
      .applicationSupportDirectory,
    ]
    for directory in directories {
      guard let url = fileManager.urls(for: directory, in: .userDomainMask).first else {
        continue
      }
      do {
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try mutableURL.setResourceValues(values)
      } catch {
        NSLog("Fox: could not exclude \(url.path) from backup: \(error)")
      }
    }
  }
}

/// Bridges iOS app-icon shortcuts into the Dart `fox://` link stream.
///
/// Shortcut items arrive before Dart listens on a cold start, so they are
/// queued until Dart asks for them with `getPendingShortcuts`. After that,
/// every item is delivered on the `shortcut` method call.
final class FoxShortcutBridge {
  static let shared = FoxShortcutBridge()
  private static let channelName = "com.teamsuperpanda.fox/shortcuts"

  private var channel: FlutterMethodChannel?
  private var pending: [String] = []
  private var dartReady = false

  private init() {}

  func configure(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: FoxShortcutBridge.channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard call.method == "getPendingShortcuts" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.dartReady = true
      let shortcuts = self.pending
      self.pending.removeAll()
      result(shortcuts)
    }
    self.channel = channel
  }

  func receive(_ shortcutItemType: String) {
    guard dartReady, let channel = channel else {
      // A cold launch and its performAction callback can report the same item
      // twice before Dart starts; keep one copy.
      if pending.last != shortcutItemType {
        pending.append(shortcutItemType)
      }
      return
    }
    channel.invokeMethod("shortcut", arguments: shortcutItemType)
  }
}
