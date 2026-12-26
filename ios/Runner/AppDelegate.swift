import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let reminderIdentifier = "dillia_daily_reminder"
  private let testReminderIdentifier = "dillia_test_reminder"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Uygulama ön planda açıkken de yerel bildirimlerin baş üstü (banner + ses) görünmesini sağlar.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "com.dillia.dillia/system",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleSystemMethod(call: call, result: result)
    }
  }

  private func handleSystemMethod(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "openAppSettings":
      guard let url = URL(string: UIApplication.openSettingsURLString),
            UIApplication.shared.canOpenURL(url) else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { ok in
        result(ok)
      }

    case "openUrl":
      guard let args = call.arguments as? [String: Any],
            let raw = (args["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
            let url = URL(string: raw),
            let scheme = url.scheme?.lowercased(),
            ["https", "http", "mailto", "itms-apps"].contains(scheme),
            UIApplication.shared.canOpenURL(url) else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { ok in
        result(ok)
      }

    case "getAppVersion":
      let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
      let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
      result("\(shortVersion)+\(buildNumber)")

    case "areNotificationsEnabled":
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        DispatchQueue.main.async {
          result(ok)
        }
      }

    case "requestNotificationPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async {
          result(granted)
        }
      }

    case "scheduleDailyReminder":
      let args = call.arguments as? [String: Any]
      let hour = max(0, min(23, args?["hour"] as? Int ?? 20))
      let minute = max(0, min(59, args?["minute"] as? Int ?? 0))
      let title = args?["title"] as? String ?? "Dillia"
      let body = args?["body"] as? String ?? "Bugünkü kelimelerin ve tekrarların seni bekliyor."

      let center = UNUserNotificationCenter.current()
      center.getNotificationSettings { settings in
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
          DispatchQueue.main.async { result(false) }
          return
        }
        center.removePendingNotificationRequests(withIdentifiers: [self.reminderIdentifier])

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
          identifier: self.reminderIdentifier,
          content: content,
          trigger: trigger
        )
        center.add(request) { error in
          DispatchQueue.main.async {
            result(error == nil)
          }
        }
      }

    case "showTestNotification":
      let args = call.arguments as? [String: Any]
      let title = args?["title"] as? String ?? "Dillia"
      let body = args?["body"] as? String ?? "Bildirimler aktif! Günlük hatırlatman zamanında gelecek."

      let center = UNUserNotificationCenter.current()
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default

      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
      let request = UNNotificationRequest(
        identifier: testReminderIdentifier,
        content: content,
        trigger: trigger
      )
      center.add(request) { error in
        DispatchQueue.main.async {
          result(error == nil)
        }
      }

    case "cancelDailyReminder":
      UNUserNotificationCenter.current().removePendingNotificationRequests(
        withIdentifiers: [reminderIdentifier]
      )
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
