import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  // Cold start: the shortcut item is in the scene connection options.
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let shortcutItem = connectionOptions.shortcutItem {
      FoxShortcutBridge.shared.receive(shortcutItem.type)
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  // Warm start: the scene is already running when the shortcut is tapped.
  override func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    FoxShortcutBridge.shared.receive(shortcutItem.type)
    completionHandler(true)
  }
}
