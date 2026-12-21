import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let overnightChannelName = "com.somnosense/overnight"
  private let overnightAlertNotificationId = "somnosense_overnight_alert"
  private var overnightChannel: FlutterMethodChannel?
  private var isOvernightRecording = false
  private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let messenger = self.registrar(forPlugin: "SomnoSenseOvernightChannel")?.messenger()
      ?? (window?.rootViewController as? FlutterViewController)?.binaryMessenger
    {
      setupOvernightChannel(messenger: messenger)
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleDidEnterBackground),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleWillEnterForeground),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  @objc private func handleDidEnterBackground() {
    if isOvernightRecording {
      beginFlushBackgroundTask(UIApplication.shared)
    }
  }

  @objc private func handleWillEnterForeground() {
    endFlushBackgroundTask()
  }

  private func beginFlushBackgroundTask(_ application: UIApplication) {
    endFlushBackgroundTask()
    backgroundTask = application.beginBackgroundTask(withName: "SomnoSenseCsvFlush") { [weak self] in
      self?.endFlushBackgroundTask()
    }
  }

  private func endFlushBackgroundTask() {
    if backgroundTask != .invalid {
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }
  }

  private func setupOvernightChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: overnightChannelName,
      binaryMessenger: messenger
    )
    self.overnightChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "DEALLOCATED", message: "AppDelegate unavailable", details: nil))
        return
      }

      switch call.method {
      case "startForegroundService":
        // iOS uses UIBackgroundModes (bluetooth-central) in Info.plist to keep
        // Movesense BLE callbacks & 1-Hz CSV logging alive while the screen is locked.
        self.isOvernightRecording = true
        result(true)

      case "updateForegroundNotification":
        let args = call.arguments as? [String: Any]
        let title = (args?["title"] as? String) ?? "SomnoSense AI"
        let text = (args?["text"] as? String) ?? ""
        // Avoid waking the iPhone screen on routine 15-second tick updates;
        // only notify on real warnings (e.g. Lead-off) while app is in background.
        if title.hasPrefix("⚠") && UIApplication.shared.applicationState != .active {
          self.postOvernightAlertNotification(title: title, body: text)
        }
        result(true)

      case "stopForegroundService":
        self.isOvernightRecording = false
        self.endFlushBackgroundTask()
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [self.overnightAlertNotificationId])
        center.removeDeliveredNotifications(withIdentifiers: [self.overnightAlertNotificationId])
        result(true)

      case "getRecordingsDir":
        do {
          let dir = try self.recordingsDirectory()
          result(dir.path)
        } catch {
          result(
            FlutterError(
              code: "DIR_ERROR",
              message: "ไม่สามารถสร้างโฟลเดอร์เก็บไฟล์บน iOS ได้: \(error.localizedDescription)",
              details: nil
            )
          )
        }

      case "shareCsvFile":
        let args = call.arguments as? [String: Any]
        guard let path = args?["path"] as? String, !path.isEmpty else {
          result(FlutterError(code: "INVALID_PATH", message: "CSV path is empty", details: nil))
          return
        }
        let subject = (args?["subject"] as? String) ?? "SomnoSense AI Sleep CSV"
        self.shareCsvFile(path: path, subject: subject, result: result)

      case "saveCopyToDownloads":
        let args = call.arguments as? [String: Any]
        guard let path = args?["path"] as? String, !path.isEmpty else {
          result(FlutterError(code: "INVALID_PATH", message: "CSV path is empty", details: nil))
          return
        }
        let fileName = args?["fileName"] as? String
        do {
          let savedLabel = try self.copyCsvToFilesApp(sourcePath: path, desiredName: fileName)
          result(savedLabel)
        } catch {
          result(
            FlutterError(
              code: "SAVE_FILES_FAILED",
              message: error.localizedDescription,
              details: nil
            )
          )
        }

      case "isIgnoringBatteryOptimizations":
        // On iOS, Low Power Mode throttles background activity; treat Low Power Mode OFF as ready.
        result(!ProcessInfo.processInfo.isLowPowerModeEnabled)

      case "requestIgnoreBatteryOptimizations":
        DispatchQueue.main.async {
          if let settingsUrl = URL(string: UIApplication.openSettingsURLString),
             UIApplication.shared.canOpenURL(settingsUrl)
          {
            UIApplication.shared.open(settingsUrl, options: [:]) { success in
              result(success)
            }
          } else {
            result(false)
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func recordingsDirectory() throws -> URL {
    guard let docsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      throw NSError(
        domain: "SomnoSense",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Documents directory unavailable"]
      )
    }
    let dir = docsUrl.appendingPathComponent("sleep_recordings", isDirectory: true)
    if !FileManager.default.fileExists(atPath: dir.path) {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    return dir
  }

  private func copyCsvToFilesApp(sourcePath: String, desiredName: String?) throws -> String {
    let fm = FileManager.default
    guard fm.fileExists(atPath: sourcePath) else {
      throw NSError(
        domain: "SomnoSense",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "ไม่พบไฟล์ต้นฉบับ"]
      )
    }
    guard let docsUrl = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
      throw NSError(
        domain: "SomnoSense",
        code: 3,
        userInfo: [NSLocalizedDescriptionKey: "ไม่สามารถเข้าถึงโฟลเดอร์ Documents ได้"]
      )
    }
    let exportDir = docsUrl.appendingPathComponent("SomnoSense", isDirectory: true)
    if !fm.fileExists(atPath: exportDir.path) {
      try fm.createDirectory(at: exportDir, withIntermediateDirectories: true)
    }

    let sourceUrl = URL(fileURLWithPath: sourcePath)
    let rawName = (desiredName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let targetName = rawName.isEmpty ? sourceUrl.lastPathComponent : rawName
    let destUrl = exportDir.appendingPathComponent(targetName)

    if fm.fileExists(atPath: destUrl.path) {
      try fm.removeItem(at: destUrl)
    }
    try fm.copyItem(at: sourceUrl, to: destUrl)
    return "Files > SomnoSense AI/SomnoSense/\(targetName)"
  }

  private func shareCsvFile(path: String, subject: String, result: @escaping FlutterResult) {
    guard FileManager.default.fileExists(atPath: path) else {
      result(FlutterError(code: "NOT_FOUND", message: "ไม่พบไฟล์ CSV: \(path)", details: nil))
      return
    }
    let fileUrl = URL(fileURLWithPath: path)

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let presenter = self.topViewController() else {
        result(
          FlutterError(
            code: "NO_PRESENTER",
            message: "ไม่พบหน้าต่างสำหรับแสดงหน้าแชร์ไฟล์",
            details: nil
          )
        )
        return
      }

      let activityVC = UIActivityViewController(activityItems: [fileUrl], applicationActivities: nil)
      activityVC.setValue(subject, forKey: "subject")

      if let popover = activityVC.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(
          x: presenter.view.bounds.midX,
          y: presenter.view.bounds.midY,
          width: 0,
          height: 0
        )
        popover.permittedArrowDirections = []
      }

      presenter.present(activityVC, animated: true) {
        result(true)
      }
    }
  }

  private func postOvernightAlertNotification(title: String, body: String) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { [weak self] settings in
      guard let self = self else { return }
      guard settings.authorizationStatus == .authorized
        || settings.authorizationStatus == .provisional
      else {
        return
      }
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default
      let request = UNNotificationRequest(
        identifier: self.overnightAlertNotificationId,
        content: content,
        trigger: nil
      )
      center.add(request, withCompletionHandler: nil)
    }
  }

  private func topViewController() -> UIViewController? {
    let keyWindow: UIWindow?
    if #available(iOS 13.0, *) {
      keyWindow = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap { $0.windows }
        .first { $0.isKeyWindow } ?? window
    } else {
      keyWindow = UIApplication.shared.keyWindow ?? window
    }
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
