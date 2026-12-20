import Flutter
import UIKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // Plugins (sqflite, shared_preferences, …) auch im Hintergrund-Isolate verfügbar machen
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }

    // Periodischer Hintergrund-Sync. Der Identifier muss mit `periodicSyncTaskName`
    // in lib/main.dart und BGTaskSchedulerPermittedIdentifiers in Info.plist übereinstimmen.
    // iOS entscheidet selbst, wann der Task tatsächlich läuft (keine Garantie für 3 h).
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "divera_3h_sync",
      earliestBeginInSeconds: NSNumber(value: 3 * 60 * 60)
    )

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
