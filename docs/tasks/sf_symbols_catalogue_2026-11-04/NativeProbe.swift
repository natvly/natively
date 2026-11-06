import CryptoKit
import UIKit

// Disposable public-API evidence. Compiled with the production host sources.
@main
final class SymbolApp: UIResponder, UIApplicationDelegate {}

final class SymbolProbe: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  let host = NativelyIosHost.shared
  var owner: NativelyPageNavigation?
  var records: [[String: Any]] = []
  var failures: [String] = []
  var pairs: [(String, UIView, UIView)] = []
  var actualLabels: [UILabel] = []
  var actualButtons: [UIButton] = []
  var actualItems: [UIBarButtonItem] = []
  var references: [(UILabel, UIButton, UIBarButtonItem)] = []
  var bars: [UINavigationBar] = []
  let names = ["checkmark.bubble", "checkmark.bubble.rtl", "chevron.backward",
    "arrow.left", "0.circle.ar", "person.crop.circle.fill.badge.questionmark", "icloud", "arrow.right"]

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    let controller = UIViewController()
    controller.view.backgroundColor = .white
    window.rootViewController = controller
    window.overrideUserInterfaceStyle = .light
    self.window = window
    window.makeKeyAndVisible()
    UIView.setAnimationsEnabled(false)
    host.rootView = controller.view
    do {
      require(host.setPresentationController(controller) == .ok, "Presentation controller")
      try sweep()
      try build(in: controller.view)
      DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
        self.runCase(0)
      }
    } catch { failures.append(String(describing: error)); finish() }
  }

  func runCase(_ index: Int) {
    guard index < 8 else { finish(); return }
    let direction: Int64 = index % 2 == 0 ? 1 : 0 // Existing wire: 0 RTL, 1 LTR.
    let overrideTraits = index >= 4
    do {
      try update(direction: direction, overrideTraits: overrideTraits)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
        self.compare(direction: direction, overrideTraits: overrideTraits)
        self.runCase(index + 1)
      }
    } catch { failures.append(String(describing: error)); finish() }
  }

  func require(_ condition: Bool, _ message: String) {
    if !condition { failures.append(message) }
  }

  func sweep() throws {
    let os = ProcessInfo.processInfo.operatingSystemVersion
    let actualVersion = [os.majorVersion, os.minorVersion, os.patchVersion]
    var resolved = 0, unavailable = 0, directResolved = 0
    var unexpected: [String] = []
    for name in NativelySymbolCatalogue.introduced.keys.sorted() {
      autoreleasepool {
        let version = NativelySymbolCatalogue.introduced[name]!.split(separator: ".").map { Int($0)! }
        let required = version + Array(repeating: 0, count: 3 - version.count)
        let expectedAvailable = !actualVersion.lexicographicallyPrecedes(required)
        let direct = UIImage(systemName: name, withConfiguration:
          UIImage.SymbolConfiguration(pointSize: 24, weight: .regular, scale: .medium))
        if direct != nil { directResolved += 1 }
        do {
          let native = try NativelyTextStyleResolver.systemSymbol(name: name, size: 24, weight: 400)
          if !expectedAvailable || direct == nil || native.size != direct!.size || !native.isSymbolImage {
            unexpected.append(name)
          }
          resolved += 1
        } catch {
          if expectedAvailable { unexpected.append(name) }
          else { unavailable += 1 }
        }
      }
    }
    require(unexpected.isEmpty, "Unexpected catalogue resolution failures: \(unexpected)")
    records.append(["kind": "catalogue", "total": NativelySymbolCatalogue.introduced.count,
      "resolved": resolved, "unavailableByMetadata": unavailable,
      "directUIKitResolved": directResolved, "unexpected": unexpected])
    // Pure boundary checks supplement actual runtime results; they are not an older OS run.
    for (name, minimum) in [("checkmark.bubble", 15), ("checkmark.bubble.rtl", 17)] {
      for major in [minimum - 1, minimum] {
        do {
          try NativelyTextStyleResolver.validateSymbolAvailability(name: name,
            running: OperatingSystemVersion(majorVersion: major, minorVersion: 0, patchVersion: 0))
          require(major >= minimum, "Boundary unexpectedly accepted \(name) at \(major)")
        } catch { require(major < minimum, "Boundary unexpectedly rejected \(name) at \(major)") }
      }
    }
  }

  func build(in root: UIView) throws {
    let title = UILabel(frame: CGRect(x: 12, y: 60, width: root.bounds.width - 24, height: 75))
    title.numberOfLines = 3
    title.font = .systemFont(ofSize: 14)
    title.text = "Natively / direct UIKit pairs\nAttachment | configured button | bar item\nRetained direction changes; final native trait RTL"
    root.addSubview(title)
    try apply([node(1, "UIView")])
    let owner = try NativelyPageNavigation(host: host, container: root, epoch: 1, navigator: 9)
    self.owner = owner
    try owner.prepare(.init(action: 1,
      identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
      edits: [.init(kind: 1, index: 0, incoming:
        .init(lifetime: 1, presentation: 1, root: 1, presenter: 0, kind: 0))]))
    owner.controller.view.isHidden = true
    var commands = [node(2, "AppBar"), insert(1, 2, 0)]
    for (index, name) in names.enumerated() {
      let id = UInt64(10 + index * 3)
      commands += [node(id, "UILabel"), node(id + 1, "IconButton"), node(id + 2, "AppBarIconButton")]
      commands.append(insert(2, id + 2, UInt32(index)))
      commands += [property(id, "systemSymbol", .stringValue("[\"\(name)\",24,400]")),
        property(id, "textColor", .colorValue(0xff000000))]
      for (key, value) in try buttonProperties(name) { commands.append(property(id + 1, key, value)) }
      for (key, value) in itemProperties(name) { commands.append(property(id + 2, key, value)) }
    }
    try apply(commands)
    host.nativeAppBar(2)?.setRightBarButtonItems(nil, animated: false)
    let width = floor(root.bounds.width / 6)
    for (index, name) in names.enumerated() {
      let id = UInt64(10 + index * 3)
      guard let label = host.nativeView(id) as? UILabel,
        let button = host.nativeView(id + 1) as? UIButton,
        let item = host.nativeItem(id + 2) else { throw ProbeError.missing }
      actualLabels.append(label); actualButtons.append(button); actualItems.append(item)
      let refLabel = UILabel()
      let attachment = NSTextAttachment(image: direct(name))
      attachment.bounds = CGRect(origin: .zero, size: attachment.image!.size)
      let text = NSMutableAttributedString(attachment: attachment)
      text.addAttribute(.font, value: UIFont.systemFont(ofSize: 0), range: NSRange(location: 0, length: text.length))
      refLabel.attributedText = text
      refLabel.textAlignment = .center
      refLabel.textColor = .black
      var config = UIButton.Configuration.plain()
      config.image = direct(name)
      config.baseForegroundColor = .black
      config.contentInsets = .zero
      let refButton = UIButton(configuration: config)
      let refItem = UIBarButtonItem(image: direct(name), style: .plain, target: nil, action: nil)
      references.append((refLabel, refButton, refItem))
      let heading = UILabel(frame: CGRect(x: 12, y: 145 + CGFloat(index) * 90, width: root.bounds.width - 24, height: 20))
      heading.text = name == "icloud" ? "icloud — Apple’s iCloud service" : name
      heading.font = .systemFont(ofSize: 11)
      root.addSubview(heading)
      var containers: [UIView] = [label, refLabel, button, refButton]
      for barItem in [item, refItem] {
        let bar = UINavigationBar()
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        appearance.shadowColor = .clear
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        let navItem = UINavigationItem()
        navItem.rightBarButtonItem = barItem
        bar.setItems([navItem], animated: false)
        bars.append(bar)
        containers.append(bar)
      }
      for (column, view) in containers.enumerated() {
        view.frame = CGRect(x: CGFloat(column) * width, y: 169 + CGFloat(index) * 90, width: width, height: 54)
        view.backgroundColor = .white
        view.tintColor = .black
        root.addSubview(view)
      }
      pairs += [("\(name)/attachment", label, refLabel), ("\(name)/button", button, refButton),
        ("\(name)/bar", containers[4], containers[5])]
    }
  }

  func direct(_ name: String) -> UIImage {
    UIImage(systemName: name, withConfiguration:
      UIImage.SymbolConfiguration(pointSize: 24, weight: .regular, scale: .medium))!.withRenderingMode(.alwaysTemplate)
  }

  func update(direction: Int64, overrideTraits: Bool) throws {
    var commands: [Data] = []
    for index in names.indices {
      let id = UInt64(10 + index * 3)
      for offset: UInt64 in [0, 1, 2] { commands.append(property(id + offset, "textDirection", .intValue(direction))) }
    }
    try apply(commands)
    // UIKit items have one displaying owner. Release the managed projection
    // before attaching the actual production item to its isolated comparison bar.
    host.nativeAppBar(2)?.setRightBarButtonItems(nil, animated: false)
    for index in names.indices {
      bars[index * 2].topItem?.rightBarButtonItem = nil
      bars[index * 2].topItem?.rightBarButtonItem = actualItems[index]
    }
    let trait: UITraitEnvironmentLayoutDirection = direction == 1 ? .leftToRight : .rightToLeft
    let semantic: UISemanticContentAttribute = direction == 1 ? .forceLeftToRight : .forceRightToLeft
    for (key, actual, reference) in pairs {
      if !key.hasSuffix("/bar") { reference.semanticContentAttribute = semantic }
      if overrideTraits {
        // Experimental controls on both sides, never production trait overrides.
        actual.traitOverrides.layoutDirection = trait
        reference.traitOverrides.layoutDirection = trait
        actual.semanticContentAttribute = semantic
        reference.semanticContentAttribute = semantic
      }
      actual.layoutIfNeeded(); reference.layoutIfNeeded()
    }
    for index in names.indices {
      let id = UInt64(10 + index * 3)
      require(host.nativeView(id) === actualLabels[index], "Label identity")
      require(host.nativeView(id + 1) === actualButtons[index], "Button identity")
      require(host.nativeItem(id + 2) === actualItems[index], "Bar item identity")
    }
  }

  func compare(direction: Int64, overrideTraits: Bool) {
    for (key, actual, reference) in pairs {
      let a = ink(actual), b = ink(reference)
      let difference = distance(a, b)
      let matches = !a.isEmpty && !b.isEmpty && difference < 0.03
      require(matches, "\(key) direction \(direction) differs from direct UIKit")
      records.append(["kind": "comparison", "sample": key, "direction": direction,
        "traitControl": overrideTraits,
        "equal": matches, "difference": difference,
        "actual": digest(Data(a)), "reference": digest(Data(b))])
    }
    let left = ink(references[3].1), right = ink(references[7].1)
    require(!left.isEmpty && !right.isEmpty && distance(left, right) > 0.1,
      "Wrong-direction negative control must be distinguishable")
  }

  // Compare symbol ink, not NativelyLabel's top alignment or bar glass/padding.
  // Analysis only: dark ink bounding box, nearest-neighbor 64x64 binary mask.
  // Thresholds are declared before the verified runs: <3% error, >10% wrong arrow.
  func ink(_ view: UIView) -> [UInt8] {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    let image = UIGraphicsImageRenderer(size: view.bounds.size, format: format).image { _ in
      view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
    }.cgImage!
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 255, count: width * height * 4)
    let context = CGContext(data: &pixels, width: width, height: height,
      bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    var minX = width, minY = height, maxX = -1, maxY = -1, count = 0
    func dark(_ x: Int, _ y: Int) -> Bool {
      let offset = (y * width + x) * 4
      return pixels[offset + 3] > 128 && max(pixels[offset], pixels[offset + 1], pixels[offset + 2]) < 128
    }
    for y in 0..<height { for x in 0..<width where dark(x, y) {
      minX = min(minX, x); maxX = max(maxX, x)
      minY = min(minY, y); maxY = max(maxY, y); count += 1
    } }
    guard count >= 50 else { return [] }
    return (0..<4096).map { index in
      let x = minX + (index % 64) * (maxX - minX + 1) / 64
      let y = minY + (index / 64) * (maxY - minY + 1) / 64
      return dark(x, y) ? 255 : 0
    }
  }

  func distance(_ a: [UInt8], _ b: [UInt8]) -> Double {
    guard a.count == 4096, b.count == 4096 else { return 1 }
    return Double(zip(a, b).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }) / 4096
  }

  func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

  func finish() {
    let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let report: [String: Any] = ["os": UIDevice.current.systemVersion,
      "osBuild": ProcessInfo.processInfo.operatingSystemVersionString,
      "windowDirection": window?.traitCollection.layoutDirection.rawValue ?? -1,
      "language": Locale.preferredLanguages.first ?? "", "records": records, "failures": failures]
    try! JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
      .write(to: folder.appendingPathComponent("probe.json"))
  }

  enum ProbeError: Error { case missing, apply(NativelyWireError) }

  func buttonProperties(_ name: String) throws -> [String: NativelyValue] {
    let context = try NativelyMeasurementHost.currentButtonContext()
    var result = itemProperties(name)
    result.merge([
      "title": .stringValue(""), "buttonFamily": .intValue(2), "buttonStyle": .intValue(1),
      "buttonIOSNativeStyle": .boolValue(true), "buttonIOSAppearance": .intValue(1),
      "buttonMappingVersion": .intValue(7),
      "buttonMetricContext": .intValue(Int64(context.serial)), "buttonDensity": .doubleValue(context.density),
      "buttonResourceIdentity": .stringValue(context.resource), "buttonLocale": .stringValue(context.locale),
      "buttonFontSize": .doubleValue(14), "buttonTextScale": .doubleValue(1),
      "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
      "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0), "buttonBrightness": .intValue(1),
      "buttonPaddingMode": .intValue(1), "textColor": .colorValue(0xff000000),
      "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0)
    ], uniquingKeysWith: { _, new in new })
    for edge in ["Left", "Top", "Right", "Bottom"] { result["buttonPadding" + edge] = .doubleValue(0) }
    return result
  }

  func itemProperties(_ name: String) -> [String: NativelyValue] {
    ["buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
      "buttonIconSymbol": .stringValue(name), "buttonIconCodePoint": .intValue(0),
      "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(24),
      "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
      "buttonSelected": .boolValue(false), "textDirection": .intValue(0)]
  }

  // Minimal independent wire fixture for existing production mutation paths.
  func put<T: FixedWidthInteger>(_ value: T, _ bytes: inout Data) {
    var little = value.littleEndian
    withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
  }
  func string(_ value: String, _ bytes: inout Data) { put(UInt16(value.utf8.count), &bytes); bytes.append(contentsOf: value.utf8) }
  func node(_ id: UInt64, _ type: String) -> Data { var b = Data([1]); put(id, &b); string(type, &b); return b }
  func insert(_ parent: UInt64, _ child: UInt64, _ index: UInt32) -> Data {
    var b = Data([3]); put(parent, &b); put(child, &b); put(index, &b); return b
  }
  func property(_ id: UInt64, _ name: String, _ value: NativelyValue) -> Data {
    var b = Data([7]); put(id, &b); string(name, &b)
    switch value {
    case .intValue(let v): b.append(2); put(v, &b)
    case .doubleValue(let v): b.append(3); put(v.bitPattern, &b)
    case .boolValue(let v): b.append(contentsOf: [1, v ? 1 : 0])
    case .stringValue(let v): b.append(4); string(v, &b)
    case .colorValue(let v): b.append(7); put(v, &b)
    default: preconditionFailure("Unsupported probe property")
    }
    return b
  }
  func apply(_ bodies: [Data]) throws {
    var b = Data(); put(UInt32(0x5654414e), &b); put(UInt32(NativelyWireDecoder.abiVersion), &b)
    put(UInt32(bodies.count), &b); put(UInt32(bodies.reduce(0) { $0 + $1.count }), &b)
    bodies.forEach { b.append($0) }
    let result = b.withUnsafeBytes { host.applyMutations(buffer: $0) }
    if result != .ok { throw ProbeError.apply(result) }
  }
}
