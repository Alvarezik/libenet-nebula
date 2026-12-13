import Flutter
import UIKit

final class LibeNetStreamHandler: NSObject, FlutterStreamHandler {
  private let onSink: (FlutterEventSink?) -> Void

  init(onSink: @escaping (FlutterEventSink?) -> Void) {
    self.onSink = onSink
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    onSink(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    onSink(nil)
    return nil
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var channels: [FlutterMethodChannel] = []
  private var eventChannels: [FlutterEventChannel] = []
  private var streamHandlers: [LibeNetStreamHandler] = []
  private var videoNote: LibeNetVideoNote?
  private var privacyCover: UIView?
  private let switcherShieldKey = "libenet_nebula_switcher_shield"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    LibeNetNotifications.shared.start()
    NotificationCenter.default.addObserver(
      self, selector: #selector(showPrivacyCover(_:)),
      name: UIApplication.willResignActiveNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(hidePrivacyCover(_:)),
      name: UIApplication.didBecomeActiveNotification, object: nil)

    if let controller = window?.rootViewController as? FlutterViewController {
      let messenger = controller.binaryMessenger
      registerAppIcon(messenger)
      registerVideo(messenger)
      registerVideoNote(messenger)
      registerNotifications(messenger)
      registerScreen(messenger)
      registerPrivacy(messenger)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func method(_ name: String, _ messenger: FlutterBinaryMessenger,
                      _ handler: @escaping FlutterMethodCallHandler) {
    let channel = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    channel.setMethodCallHandler(handler)
    channels.append(channel)
  }

  private func events(_ name: String, _ messenger: FlutterBinaryMessenger,
                      _ onSink: @escaping (FlutterEventSink?) -> Void) {
    let handler = LibeNetStreamHandler(onSink: onSink)
    let channel = FlutterEventChannel(name: name, binaryMessenger: messenger)
    channel.setStreamHandler(handler)
    streamHandlers.append(handler)
    eventChannels.append(channel)
  }

  private func registerAppIcon(_ messenger: FlutterBinaryMessenger) {
    method("app.libenet.nebula/app_icon", messenger) { call, result in
      switch call.method {
      case "getAppIcon":
        result(UIApplication.shared.alternateIconName)
      case "setAppIcon":
        let requested = (call.arguments as? [String: Any])?["name"] as? String
        let iconName: String? = (requested?.isEmpty ?? true) ? nil : requested
        guard UIApplication.shared.supportsAlternateIcons else {
          result(FlutterError(code: "UNSUPPORTED",
                              message: "Alternate icons are not supported",
                              details: nil))
          return
        }
        guard UIApplication.shared.alternateIconName != iconName else {
          result(nil)
          return
        }
        UIApplication.shared.setAlternateIconName(iconName) { error in
          DispatchQueue.main.async {
            if let error = error {
              result(FlutterError(code: "APPLY_FAILED",
                                  message: error.localizedDescription,
                                  details: nil))
            } else {
              result(nil)
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerVideo(_ messenger: FlutterBinaryMessenger) {
    method("app.libenet.nebula/video", messenger) { call, result in
      LibeNetVideo.shared.handle(call, result: result)
    }
  }

  private func registerVideoNote(_ messenger: FlutterBinaryMessenger) {
    guard let textures = registrar(forPlugin: "LibeNetVideoNote")?.textures() else { return }

    method("app.libenet.nebula/video_note", messenger) { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "permission":
        LibeNetVideoNote.requestPermission(result)
      case "init":
        let args = call.arguments as? [String: Any] ?? [:]
        self.videoNote?.dispose()
        let recorder = LibeNetVideoNote(registry: textures)
        self.videoNote = recorder
        recorder.initialize(
          front: (args["front"] as? NSNumber)?.boolValue ?? true,
          edge: (args["size"] as? NSNumber)?.intValue ?? 480,
          fps: (args["fps"] as? NSNumber)?.intValue ?? 30,
          result: result)
      case "start":
        self.withRecorder(result) { $0.start(result: result) }
      case "switch":
        self.withRecorder(result) { $0.switchCamera(result: result) }
      case "torch":
        let on = ((call.arguments as? [String: Any])?["on"] as? NSNumber)?.boolValue ?? false
        self.withRecorder(result) { $0.setTorch(on: on, result: result) }
      case "stop":
        self.withRecorder(result) { $0.stop(result: result) }
      case "dispose":
        self.videoNote?.dispose()
        self.videoNote = nil
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func withRecorder(_ result: @escaping FlutterResult,
                            _ body: (LibeNetVideoNote) -> Void) {
    guard let recorder = videoNote else {
      result(FlutterError(code: "NOT_READY", message: "recorder not initialized", details: nil))
      return
    }
    body(recorder)
  }

  private func registerScreen(_ messenger: FlutterBinaryMessenger) {
    method("app.libenet.nebula/screen", messenger) { call, result in
      switch call.method {
      case "setKeepAwake":
        let enabled = ((call.arguments as? [String: Any])?["enabled"] as? NSNumber)?.boolValue ?? false
        DispatchQueue.main.async {
          UIApplication.shared.isIdleTimerDisabled = enabled
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerNotifications(_ messenger: FlutterBinaryMessenger) {
    method("app.libenet.nebula/notifications", messenger) { call, result in
      LibeNetNotifications.shared.handle(call, result: result)
    }
    events("app.libenet.nebula/notification_events", messenger) { sink in
      LibeNetNotifications.shared.attach(sink)
    }
  }
  // This native cover is installed synchronously when UIKit resigns active.
  // A Flutter-only overlay can be too late for the OS app-switcher snapshot.
  @objc private func showPrivacyCover(_ notification: Notification) {
    guard (UserDefaults.standard.object(forKey: switcherShieldKey) as? Bool) ?? true else { return }
    guard privacyCover == nil, let appWindow = window else { return }

    let cover = UIView(frame: appWindow.bounds)
    cover.backgroundColor = UIColor(red: 4.0 / 255.0, green: 23.0 / 255.0,
                                    blue: 27.0 / 255.0, alpha: 1.0)
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.accessibilityLabel = "LibeNet Nebula — экран скрыт"
    let label = UILabel()
    label.translatesAutoresizingMaskIntoConstraints = false
    label.text = "LibeNet Nebula"
    label.font = .systemFont(ofSize: 25, weight: .semibold)
    label.textColor = UIColor(red: 0.19, green: 0.89, blue: 0.85, alpha: 1.0)
    cover.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: cover.centerYAnchor)
    ])
    appWindow.addSubview(cover)
    privacyCover = cover
  }

  @objc private func hidePrivacyCover(_ notification: Notification) {
    privacyCover?.removeFromSuperview()
    privacyCover = nil
  }

  private func registerPrivacy(_ messenger: FlutterBinaryMessenger) {
    method("app.libenet.nebula/privacy", messenger) { [weak self] call, result in
      guard let self = self else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "setSwitcherShield":
        guard let enabled = call.arguments as? Bool else {
          result(FlutterError(code: "INVALID_ARGUMENT", message: nil, details: nil))
          return
        }
        UserDefaults.standard.set(enabled, forKey: self.switcherShieldKey)
        if !enabled { self.hidePrivacyCover(Notification(name: UIApplication.didBecomeActiveNotification)) }
        result(nil)
      case "excludeVaultFromBackup":
        guard let path = call.arguments as? String else {
          result(FlutterError(code: "INVALID_ARGUMENT", message: nil, details: nil))
          return
        }
        let dir = URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).standardizedFileURL
        guard dir.path.hasPrefix(home.path + "/Library/Application Support/nebula_deleted_vault/account_"),
              FileManager.default.fileExists(atPath: dir.path) else {
          result(FlutterError(code: "INVALID_VAULT_PATH", message: nil, details: nil))
          return
        }
        do {
          var attributes = URLResourceValues()
          attributes.isExcludedFromBackup = true
          var target = dir
          try target.setResourceValues(attributes)
          result(true)
        } catch {
          result(FlutterError(code: "BACKUP_EXCLUSION_FAILED", message: nil, details: nil))
        }
      case "excludeDatabaseFromBackup":
        guard let path = call.arguments as? String else {
          result(FlutterError(code: "INVALID_ARGUMENT", message: nil, details: nil))
          return
        }
        let fileURL = URL(fileURLWithPath: path).standardizedFileURL
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).standardizedFileURL
        // Only the app's own database; reject arbitrary file paths.
        guard fileURL.path.hasPrefix(home.path + "/"),
              fileURL.lastPathComponent.hasPrefix("libenet"),
              fileURL.pathExtension == "db",
              FileManager.default.fileExists(atPath: fileURL.path) else {
          result(FlutterError(code: "INVALID_DB_PATH", message: nil, details: nil))
          return
        }
        do {
          var attributes = URLResourceValues()
          attributes.isExcludedFromBackup = true
          var file = fileURL
          try file.setResourceValues(attributes)
          // New -wal/-shm sidecars may appear *after* this call. For databases
          // kept under Application Support, exclude the containing directory
          // so future SQLite journals are excluded from iCloud backups too.
          if fileURL.path.contains("/Application Support/") {
            var parent = fileURL.deletingLastPathComponent()
            try parent.setResourceValues(attributes)
          }
          // Legacy databases in Documents retain file-level exclusions only;
          // migration to a private directory must be validated on-device.
          // Sidecar files can be recreated; cover those present right now.
          for suffix in ["-wal", "-shm"] {
            var sidecar = URL(fileURLWithPath: fileURL.path + suffix)
            if FileManager.default.fileExists(atPath: sidecar.path) {
              try sidecar.setResourceValues(attributes)
            }
          }
          result(true)
        } catch {
          result(FlutterError(code: "BACKUP_EXCLUSION_FAILED", message: nil, details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
