import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppleSignInButton") {
      registrar.register(
        AppleSignInButtonFactory(),
        withId: "flutter_starter/apple_sign_in_button"
      )
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppleCredential") {
      AppleCredentialChannel.register(with: registrar.messenger())
    }
  }
}

/// Answers `AuthAppleDataSource` (lib/data/auth/data_source/): the state of an
/// Apple credential, and an event for each revoked credential
/// (doc/spec/implementation/auth.md, Apple credential state).
enum AppleCredentialChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "flutter_starter/apple_credential", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "getCredentialState" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let userId = (call.arguments as? [String: Any])?["userId"] as? String else {
          result(FlutterError(code: "bad-arguments", message: nil, details: nil))
          return
        }
        ASAuthorizationAppleIDProvider().getCredentialState(forUserID: userId) { state, error in
          // The docs name no thread for the completion; channel replies go on
          // the main thread.
          DispatchQueue.main.async {
            if let error = error as NSError? {
              result(FlutterError(code: "\(error.domain) \(error.code)", message: nil, details: nil))
            } else {
              result(name(of: state))
            }
          }
        }
      }
    FlutterEventChannel(
      name: "flutter_starter/apple_credential_revoked",
      binaryMessenger: messenger
    ).setStreamHandler(RevocationStreamHandler())
  }

  private static func name(of state: ASAuthorizationAppleIDProvider.CredentialState) -> String {
    switch state {
    case .authorized: return "authorized"
    case .revoked: return "revoked"
    case .notFound: return "notFound"
    case .transferred: return "transferred"
    @unknown default: return "unknown"
    }
  }
}

/// Sends an event for each `credentialRevokedNotification` while Dart listens.
private final class RevocationStreamHandler: NSObject, FlutterStreamHandler {
  private var observer: NSObjectProtocol?

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    observer = NotificationCenter.default.addObserver(
      forName: ASAuthorizationAppleIDProvider.credentialRevokedNotification,
      object: nil,
      queue: .main
    ) { _ in events(true) }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer {
      NotificationCenter.default.removeObserver(observer)
    }
    observer = nil
    return nil
  }
}

/// Creates Apple's system "Continue with Apple" button for the Flutter
/// `AppleSignInButton` widget (lib/presentation/auth/widget/). The button
/// takes no touches: the Flutter widget handles the tap and the screen reader
/// label.
final class AppleSignInButtonFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    AppleSignInButtonView(frame: frame, arguments: args as? [String: Any] ?? [:])
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class AppleSignInButtonView: NSObject, FlutterPlatformView {
  private let button: ASAuthorizationAppleIDButton

  init(frame: CGRect, arguments: [String: Any]) {
    let style: ASAuthorizationAppleIDButton.Style =
      arguments["style"] as? String == "white" ? .white : .whiteOutline
    button = ASAuthorizationAppleIDButton(type: .continue, style: style)
    button.frame = frame
    if let radius = arguments["cornerRadius"] as? Double {
      button.cornerRadius = CGFloat(radius)
    }
    button.isUserInteractionEnabled = false
    button.isAccessibilityElement = false
    super.init()
  }

  func view() -> UIView {
    button
  }
}
