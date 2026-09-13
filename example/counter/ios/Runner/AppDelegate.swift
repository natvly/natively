import Flutter
import UIKit

/// Only platform/window infrastructure lives in Runner. Controls come from mutations.
class SpikeViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    NativelyIosHost.shared.rootView = view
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
@_cdecl("natively_spike_is_main_thread")
func natively_spike_is_main_thread() -> Bool { Thread.isMainThread }

@main
@objc class AppDelegate: FlutterAppDelegate {
  var engine: FlutterEngine?
  override func application(_ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    let win = UIWindow(frame: UIScreen.main.bounds)
    let vc = SpikeViewController()
    win.rootViewController = vc
    self.window = win
    win.makeKeyAndVisible()
    vc.loadViewIfNeeded()
    engine = FlutterEngine(name: "natively_spike_engine", project: nil)
    GeneratedPluginRegistrant.register(with: engine!)
    engine?.run(withEntrypoint: nil)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
