import Flutter
import UIKit
import os

typealias DartCallback = @convention(c) () -> Void

class SpikeHost {
  static let shared = SpikeHost()
  weak var viewController: SpikeViewController?
  var clickCallback: DartCallback?
  var resetHookCalled = false

  func handleButtonClick() {
    let threadId = natively_spike_get_thread_id()
    let isMain = Thread.isMainThread
    print("[iOS Host] UIButton tapped on thread=\(threadId), isMain=\(isMain)")
    if let callback = clickCallback {
      print("[iOS Host] Invoking registered Dart callback pointer...")
      callback()
      print("[iOS Host] Dart callback returned to native caller.")
    } else {
      print("[iOS Host] Error: No Dart click callback registered!")
    }
  }
}

class SpikeViewController: UIViewController {
  let label = UILabel()
  let button = UIButton(type: .system)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    label.translatesAutoresizingMaskIntoConstraints = false
    label.text = "Counter: 0"
    label.textAlignment = .center
    label.font = UIFont.systemFont(ofSize: 32, weight: .bold)
    label.textColor = .label
    view.addSubview(label)

    button.translatesAutoresizingMaskIntoConstraints = false
    button.setTitle("Increment", for: .normal)
    button.titleLabel?.font = UIFont.systemFont(ofSize: 22, weight: .semibold)
    button.backgroundColor = .systemBlue
    button.setTitleColor(.white, for: .normal)
    button.layer.cornerRadius = 14
    button.contentEdgeInsets = UIEdgeInsets(top: 14, left: 32, bottom: 14, right: 32)
    button.addTarget(self, action: #selector(onButtonTapped), for: .touchUpInside)
    view.addSubview(button)

    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -60),
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 30),
      button.widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
      button.heightAnchor.constraint(equalToConstant: 54),
    ])
  }

  @objc func onButtonTapped() {
    SpikeHost.shared.handleButtonClick()
  }
}

@_cdecl("natively_spike_set_text")
func natively_spike_set_text(_ cString: UnsafePointer<CChar>?) {
  guard let cString = cString else { return }
  let text = String(cString: cString)
  let tid = natively_spike_get_thread_id()
  let isMain = Thread.isMainThread
  print("[iOS Host ABI] natively_spike_set_text('\(text)') called on thread=\(tid), isMain=\(isMain)")

  let updateBlock = {
    SpikeHost.shared.viewController?.label.text = text
  }
  if Thread.isMainThread {
    updateBlock()
  } else {
    DispatchQueue.main.sync(execute: updateBlock)
  }
}

@_cdecl("natively_spike_register_click_callback")
func natively_spike_register_click_callback(_ callback: DartCallback?) {
  let tid = natively_spike_get_thread_id()
  let isMain = Thread.isMainThread
  print("[iOS Host ABI] natively_spike_register_click_callback called on thread=\(tid), isMain=\(isMain)")
  SpikeHost.shared.clickCallback = callback
}

@_cdecl("natively_spike_trigger_click")
func natively_spike_trigger_click() {
  print("[iOS Host ABI] natively_spike_trigger_click programmatically invoking button tap")
  SpikeHost.shared.handleButtonClick()
}

@_cdecl("natively_spike_reset")
func natively_spike_reset() {
  let tid = natively_spike_get_thread_id()
  let isMain = Thread.isMainThread
  print("[iOS Host ABI] natively_spike_reset called on thread=\(tid), isMain=\(isMain)")
  SpikeHost.shared.clickCallback = nil
  SpikeHost.shared.resetHookCalled = true
  let resetBlock = {
    SpikeHost.shared.viewController?.label.text = "Counter: 0"
  }
  if Thread.isMainThread {
    resetBlock()
  } else {
    DispatchQueue.main.sync(execute: resetBlock)
  }
}

@_cdecl("natively_spike_get_thread_id")
func natively_spike_get_thread_id() -> UInt64 {
  var tid: UInt64 = 0
  pthread_threadid_np(nil, &tid)
  return tid
}

@_cdecl("natively_spike_is_main_thread")
func natively_spike_is_main_thread() -> Bool {
  return Thread.isMainThread
}

@_cdecl("natively_spike_test_reentrancy")
func natively_spike_test_reentrancy() {
  let tid = natively_spike_get_thread_id()
  print("[iOS Host ABI] natively_spike_test_reentrancy START on thread=\(tid)")
  SpikeHost.shared.handleButtonClick()
  print("[iOS Host ABI] natively_spike_test_reentrancy END on thread=\(tid)")
}

@main
@objc class AppDelegate: FlutterAppDelegate {
  var engine: FlutterEngine?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    print("[iOS Host] AppDelegate didFinishLaunchingWithOptions starting Flutter Zero engine...")
    engine = FlutterEngine(name: "natively_spike_engine", project: nil)
    GeneratedPluginRegistrant.register(with: engine!)
    engine?.run(withEntrypoint: nil)

    // Fallback if scenes are not used
    if self.window == nil {
      let win = UIWindow(frame: UIScreen.main.bounds)
      let vc = SpikeViewController()
      SpikeHost.shared.viewController = vc
      win.rootViewController = vc
      self.window = win
      win.makeKeyAndVisible()
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
