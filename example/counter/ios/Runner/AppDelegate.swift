import Flutter
import UIKit

/// Only platform/window infrastructure lives in Runner. Controls come from mutations.
class NativelyViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    precondition(NativelyIosHost.shared.setPresentationController(self) == .ok)
    NativelyIosHost.shared.rootView = view
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    NativelyIosHost.shared.updateEnvironment()
  }

  override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    NativelyIosHost.shared.updateEnvironment()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    NativelyIosHost.shared.updateEnvironment()
  }

  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    NativelyIosHost.shared.updateEnvironment()
  }
}

// Acceptance instrumentation; separate from the rendering ABI.
var phase4CommitCount: Int64 = 0
var phase4MaterializedCount: Int64 = 0
@_cdecl("natively_phase4_report")
func natively_phase4_report(_ commits: Int64, _ materialized: Int64) {
  phase4CommitCount = commits
  phase4MaterializedCount = materialized
}

@main
@objc class AppDelegate: FlutterAppDelegate {
  var engine: FlutterEngine?
  private var engineStarted = false

  func startEngineIfNeeded() {
    guard !engineStarted, let engine else { return }
    engineStarted = true
    engine.run(withEntrypoint: nil)
  }

  override func application(_ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    if ProcessInfo.processInfo.arguments.contains("--natively-gate-d-publication") {
      return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
    if ProcessInfo.processInfo.arguments.contains("-NativelyAcceptanceRTL") {
      UIView.appearance().semanticContentAttribute = .forceRightToLeft
    }
    engine = FlutterEngine(name: "natively_engine", project: nil)
    GeneratedPluginRegistrant.register(with: engine!)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
