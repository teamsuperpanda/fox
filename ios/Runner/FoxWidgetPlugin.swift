import Flutter
import Foundation
import WidgetKit

/// Receives the widget snapshot from Dart and stores it in the shared App Group
/// container. Widgets only ever read this snapshot; they never open Hive.
final class FoxWidgetPlugin: NSObject, FlutterPlugin {
  private static let channelName = "fox/home_widgets"
  private static let appGroup = "group.com.teamsuperpanda.fox"
  private static let snapshotKey = "snapshot"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = FoxWidgetPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "sync" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let json = call.arguments as? String else {
      result(
        FlutterError(
          code: "bad_args",
          message: "Expected a snapshot JSON string",
          details: nil
        )
      )
      return
    }
    guard let defaults = UserDefaults(suiteName: FoxWidgetPlugin.appGroup) else {
      result(
        FlutterError(
          code: "no_app_group",
          message: "App Group container unavailable",
          details: nil
        )
      )
      return
    }
    defaults.set(json, forKey: FoxWidgetPlugin.snapshotKey)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    result(nil)
  }
}
