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

  override func viewWillTransition(to size: CGSize,
    with coordinator: UIViewControllerTransitionCoordinator) {
    super.viewWillTransition(to: size, with: coordinator)
    coordinator.animate(alongsideTransition: { [weak self] _ in
      guard let self else { return }
      let host = NativelyIosHost.shared
      guard host.presentationController === self, host.rootView === self.view,
        self.view.bounds.size == size else { return }

      // UIKit has measured the target container here. Deliver its environment
      // first, then consume pending ordinary layout after that callback returns.
      // The resulting canonical frames participate in this UIKit animation
      // context; scheduling a timer alone would apply them outside it.
      host.updateEnvironment()
      "__natively_runtime_frame__".withCString {
        host.eventDispatcher?(0, $0, nil, 0)
      }

      // The first commit resizes Navigator containers. UIKit then measures
      // their route views and publishes route-local environments. Consume
      // that pending layout only after UIKit's callbacks have returned.
      self.view.layoutIfNeeded()
      "__natively_runtime_frame__".withCString {
        host.eventDispatcher?(0, $0, nil, 0)
      }
    })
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
