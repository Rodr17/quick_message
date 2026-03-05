import Flutter
import UIKit
import FirebaseCore

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("AIzaSyA8NFQzOMBUo-5mtiYxdDjMOrrupkCXgZ4")
    GeneratedPluginRegistrant.register(with: self)
    FirebaseApp.configure()
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
