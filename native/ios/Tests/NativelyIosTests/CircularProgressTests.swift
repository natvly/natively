import XCTest

#if canImport(UIKit)
  import UIKit
  @testable import NativelyIos

  final class CircularProgressTests: XCTestCase {
    private func properties(_ serial: UInt64, dark: Bool = false) -> [String: NativelyValue] {
      [
        "progressMappingVersion": .intValue(1),
        "progressMetricContextSerial": .intValue(Int64(serial)),
        "progressBrightness": .intValue(dark ? 0 : 1), "progressDirection": .intValue(1),
      ]
    }

    @MainActor
    func testNativeStyleTransitionsClearingAndConstraints() throws {
      let host = NativelyIosHost.shared
      let previous = host.rootView
      let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
      window.rootViewController = UIViewController()
      window.makeKeyAndVisible()
      host.rootView = window.rootViewController!.view
      defer {
        host.rootView = previous
        window.isHidden = true
      }
      let serial = try NativelyMeasurementHost.currentButtonContext().serial
      let actual = NativelyCircularProgress()
      let identity = ObjectIdentifier(actual)
      for dark in [false, true, false] {
        for selected in ["medium", "large", "medium", "large"] {
          var next = properties(serial, dark: dark)
          next["progressMappingVersion"] = .intValue(2)
          next["progressIOSStyle"] = .stringValue(selected)
          next["semanticsLabel"] = .stringValue("Uploading")
          next["semanticsValue"] = .stringValue("Three files")
          try NativelyCircularProgress.validate(next)
          actual.configure(next)
          let reference = UIActivityIndicatorView(style: selected == "large" ? .large : .medium)
          reference.overrideUserInterfaceStyle = dark ? .dark : .light
          XCTAssertEqual(actual.style, reference.style)
          XCTAssertEqual(actual.intrinsicContentSize, reference.intrinsicContentSize)
          XCTAssertEqual(actual.transform, .identity)
          for size: CGFloat in [0, 1, 12, 48, 200] {
            XCTAssertEqual(
              actual.sizeThatFits(CGSize(width: size, height: size)),
              reference.sizeThatFits(CGSize(width: size, height: size)))
          }
          XCTAssertFalse(actual.isAnimating)
          XCTAssertEqual(actual.accessibilityLabel, "Uploading")
          XCTAssertEqual(actual.accessibilityValue, "Three files")
          host.rootView!.addSubview(actual)
          actual.frame.size = actual.intrinsicContentSize
          actual.updateActivity()
          XCTAssertTrue(actual.isAnimating)
          actual.isHidden = true
          actual.updateActivity()
          XCTAssertFalse(actual.isAnimating)
          actual.isHidden = false
          actual.updateActivity()
          XCTAssertTrue(actual.isAnimating)
          actual.removeFromSuperview()
          XCTAssertFalse(actual.isAnimating)
          next["progressColor"] = .colorValue(0xffcc_2200)
          actual.configure(next)
          XCTAssertEqual(actual.color, UIColor(red: 0.8, green: 34.0 / 255, blue: 0, alpha: 1))
          next.removeValue(forKey: "progressColor")
          actual.configure(next)
          XCTAssertEqual(
            actual.color?.resolvedColor(with: reference.traitCollection),
            reference.color?.resolvedColor(with: reference.traitCollection))
          XCTAssertEqual(ObjectIdentifier(actual), identity)
        }
        actual.configure(properties(serial, dark: dark))
        XCTAssertEqual(actual.style, .medium)
      }
      var bad = properties(serial)
      bad["progressIOSStyle"] = .stringValue("large")
      XCTAssertThrowsError(try NativelyCircularProgress.validate(bad))
      bad["progressMappingVersion"] = .intValue(2)
      bad["progressAndroidVariant"] = .stringValue("wavy")
      XCTAssertThrowsError(try NativelyCircularProgress.validate(bad))
    }

    @MainActor
    func testNativeDefaultsClearThemeFittingAndAttachmentLifecycle() throws {
      let host = NativelyIosHost.shared
      let previous = host.rootView
      let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
      window.rootViewController = UIViewController()
      window.makeKeyAndVisible()
      host.rootView = window.rootViewController!.view
      defer {
        host.rootView = previous
        window.isHidden = true
      }
      let context = try NativelyMeasurementHost.currentButtonContext()
      let actual = NativelyCircularProgress()
      for dark in [false, true, false] {
        let reference = UIActivityIndicatorView(style: .medium)
        reference.overrideUserInterfaceStyle = dark ? .dark : .light
        var styled = properties(context.serial, dark: dark)
        styled["progressColor"] = .colorValue(0xffcc_2200)
        actual.configure(styled)
        XCTAssertEqual(actual.color, UIColor(red: 0.8, green: 34.0 / 255, blue: 0, alpha: 1))
        actual.configure(properties(context.serial, dark: dark))
        XCTAssertEqual(
          actual.color?.resolvedColor(with: reference.traitCollection),
          reference.color?.resolvedColor(with: reference.traitCollection))
        XCTAssertFalse(actual.isAnimating, "Detached controls must not animate")
        for direction in [UISemanticContentAttribute.forceLeftToRight, .forceRightToLeft] {
          actual.semanticContentAttribute = direction
          reference.semanticContentAttribute = direction
          for size: CGFloat in [0, 1, 12, 48, 200] {
            XCTAssertEqual(
              actual.sizeThatFits(CGSize(width: size, height: size)),
              reference.sizeThatFits(CGSize(width: size, height: size)))
          }
        }
      }
      let container = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
      host.rootView!.addSubview(container)
      container.addSubview(actual)
      XCTAssertTrue(actual.isAnimating)
      container.isHidden = true
      actual.updateActivity()
      XCTAssertFalse(actual.isAnimating)
      container.isHidden = false
      actual.updateActivity()
      XCTAssertTrue(actual.isAnimating)
      window.isHidden = true
      XCTAssertFalse(actual.isAnimating, "Window notification needs no layout or manual refresh")
      window.isHidden = false
      XCTAssertTrue(actual.isAnimating)
      actual.removeFromSuperview()
      XCTAssertFalse(actual.isAnimating)
    }

    @MainActor
    func testNoncanonicalNativePropertiesAndStaleContextFailWithoutChangingControl() throws {
      let host = NativelyIosHost.shared
      let oldRoot = host.rootView
      let root = UIView()
      host.rootView = root
      defer { host.rootView = oldRoot }
      let context = try NativelyMeasurementHost.currentButtonContext()
      let actual = NativelyCircularProgress()
      let good = properties(context.serial)
      try NativelyCircularProgress.validate(good)
      actual.configure(good)
      for (key, value) in [
        ("progressValue", NativelyValue.doubleValue(0)), ("progressStrokeWidth", .doubleValue(2)),
        ("progressTrackGap", .doubleValue(1)), ("progressTrackColor", .colorValue(0xff00_0000)),
        ("progressMetricContextSerial", .intValue(Int64(context.serial + 1))),
      ] {
        var invalid = good
        invalid[key] = value
        XCTAssertThrowsError(try NativelyCircularProgress.validate(invalid))
        XCTAssertEqual(actual.properties, good)
        XCTAssertFalse(actual.isAnimating)
      }
    }
    @MainActor
    func testRetainedMutationUpdatesAndInvalidFinalPropertiesRejectBeforeEffects() throws {
      let host = NativelyIosHost.shared
      let previous = host.rootView
      let root = UIView()
      host.rootView = root
      defer { host.rootView = previous }
      let serial = try NativelyMeasurementHost.currentButtonContext().serial
      let id: UInt64 = 984600

      // Independent ABI-9 create/property/delete fixture, not the production encoder.
      func batch(_ create: Bool, _ properties: [String: NativelyValue]) -> Data {
        var payload = Data()
        func number<T: FixedWidthInteger>(_ value: T) {
          var little = value.littleEndian
          withUnsafeBytes(of: &little) { payload.append(contentsOf: $0) }
        }
        func string(_ value: String) {
          number(UInt16(value.utf8.count))
          payload.append(contentsOf: value.utf8)
        }
        if create {
          payload.append(1)
          number(id)
          string("NativeCircularProgress")
        }
        for (name, value) in properties.sorted(by: { $0.key < $1.key }) {
          payload.append(7)
          number(id)
          string(name)
          switch value {
          case .intValue(let n):
            payload.append(2)
            number(n)
          case .doubleValue(let n):
            payload.append(3)
            number(n.bitPattern)
          case .stringValue(let text):
            payload.append(4)
            string(text)
          case .nullValue: payload.append(0)
          default: fatalError("Fixture value not needed")
          }
        }
        var result = Data()
        for n: UInt32 in [
          0x5654_414e, 9, UInt32(properties.count + (create ? 1 : 0)), UInt32(payload.count),
        ] {
          var little = n.littleEndian
          withUnsafeBytes(of: &little) { result.append(contentsOf: $0) }
        }
        result.append(payload)
        return result
      }
      func apply(_ data: Data) -> NativelyWireError {
        data.withUnsafeBytes { host.applyMutations(buffer: $0) }
      }

      XCTAssertEqual(apply(batch(true, properties(serial))), .ok)
      let retained = try XCTUnwrap(host.nativeView(id) as? NativelyCircularProgress)
      defer {
        var deletion: [UInt8] = [0x4e, 0x41, 0x54, 0x56, 9, 0, 0, 0, 1, 0, 0, 0, 9, 0, 0, 0, 2]
        var little = id.littleEndian
        withUnsafeBytes(of: &little) { deletion.append(contentsOf: $0) }
        _ = deletion.withUnsafeBytes { host.applyMutations(buffer: $0) }
      }
      XCTAssertEqual(apply(batch(false, ["semanticsLabel": .stringValue("Loading")])), .ok)
      XCTAssertTrue(host.nativeView(id) === retained)
      XCTAssertEqual(retained.accessibilityLabel, "Loading")
      XCTAssertEqual(apply(batch(false, ["semanticsLabel": .stringValue("")])), .ok)
      XCTAssertTrue(retained.accessibilityElementsHidden)
      let before = retained.properties
      XCTAssertEqual(
        apply(
          batch(
            false,
            [
              "semanticsLabel": .stringValue("Must not apply"),
              "progressValue": .doubleValue(0.5),
            ])), .invalidPropertyType)
      XCTAssertEqual(retained.properties, before)
      XCTAssertTrue(retained.accessibilityElementsHidden)
    }
    @MainActor
    func testIndependentV20WireFittingAndMalformedBatchHasNoPartialOutput() throws {
      let host = NativelyIosHost.shared
      let previous = host.rootView
      let root = UIView()
      host.rootView = root
      defer { host.rootView = previous }
      let context = try NativelyMeasurementHost.currentButtonContext()
      func record(_ min: Double = 0, _ max: Double = -1, style: UInt8 = 0) -> [UInt8] {
        var b: [UInt8] = []
        func n<T: FixedWidthInteger>(_ value: T) {
          var little = value.littleEndian
          withUnsafeBytes(of: &little) { b.append(contentsOf: $0) }
        }
        func text(_ value: String) {
          n(UInt16(value.utf8.count))
          b += value.utf8
        }
        n(UInt32((style == 0 ? 88 : 92) + context.resource.utf8.count + context.locale.utf8.count))
        n(UInt16(4))
        n(UInt16(0))
        n(UInt32(style == 0 ? 1 : 2))
        n(context.serial)
        text(context.resource)
        text(context.locale)
        n(context.density.bitPattern)
        b += [1, 1, 0, 0]
        n(UInt32(0))
        n(UInt64(0))
        n(UInt64(0))
        for _ in 0..<2 {
          n(min.bitPattern)
          n(max.bitPattern)
        }
        if style != 0 { b += [0, style, 0, 0] }
        return b
      }
      func exchange(_ records: [[UInt8]], version: UInt32 = 20) -> (Int32, UInt64, [UInt8]) {
        let body = records.flatMap { $0 }
        var request: [UInt8] = []
        for value: UInt32 in [0x4d54_414e, version, UInt32(records.count), UInt32(body.count)] {
          var little = value.littleEndian
          withUnsafeBytes(of: &little) { request += $0 }
        }
        request += body
        var output = [UInt8](repeating: 0x5a, count: 256)
        var length: UInt64 = 999
        let result = request.withUnsafeBufferPointer { input in
          output.withUnsafeMutableBufferPointer { out in
            NativelyMeasurementHost.measureBatch(
              requestBytes: input.baseAddress!, requestLen: UInt64(input.count),
              responseBytes: out.baseAddress!, responseCapacity: UInt64(out.count),
              outResponseLen: &length)
          }
        }
        return (result, length, output)
      }
      for style: UInt8 in [1, 2] {
        let reference = UIActivityIndicatorView(style: style == 2 ? .large : .medium)
        for (minimum, maximum) in [(0.0, -1.0), (0, 0), (0, 1), (12, 12), (80, 200)] {
          let good = record(minimum, maximum, style: style)
          let (status, length, output) = exchange([good], version: 22)
          XCTAssertEqual(status, 0)
          XCTAssertEqual(length, 68)
          let data = Data(output)
          let width = data.withUnsafeBytes {
            Double(
              bitPattern: UInt64(
                littleEndian: $0.loadUnaligned(fromByteOffset: 28, as: UInt64.self)))
          }
          let expected = min(
            maximum == -1 ? .greatestFiniteMagnitude : maximum,
            max(minimum, reference.sizeThatFits(.zero).width))
          XCTAssertEqual(width, expected)
          for offset in [8, good.count - 4, good.count - 3, good.count - 2, good.count - 1] {
            var bad = good
            bad[offset] = 7
            let rejected = exchange([good, bad], version: 22)
            XCTAssertNotEqual(rejected.0, 0)
            XCTAssertTrue(rejected.2.allSatisfy { $0 == 0x5a })
          }
          XCTAssertNotEqual(exchange([good]).0, 0)
        }
      }
      let reference = UIActivityIndicatorView(style: .medium)
      for (min, max): (Double, Double) in [(0, -1), (0, 0), (0, 1), (12, 12), (80, 200)] {
        let result = exchange([record(min, max)])
        XCTAssertEqual(result.0, 0)
        XCTAssertEqual(result.1, 68)
        let width = result.2[28..<36].enumerated().reduce(UInt64(0)) {
          $0 | UInt64($1.element) << ($1.offset * 8)
        }
        XCTAssertEqual(
          Double(bitPattern: width),
          Swift.min(
            max == -1 ? .infinity : max,
            Swift.max(min, Double(reference.intrinsicContentSize.width))))
      }
      let good = record()
      let environmentEnd = 24 + context.resource.utf8.count + context.locale.utf8.count
      for offset in [
        0, 4, 6, 8, 12, environmentEnd + 8, environmentEnd + 9,
        environmentEnd + 10, environmentEnd + 11, environmentEnd + 12, environmentEnd + 20,
      ] {
        var bad = good
        bad[offset] ^= 0x40
        let result = exchange([good, bad])
        XCTAssertNotEqual(result.0, 0, "offset \(offset)")
        XCTAssertEqual(result.1, 0)
        XCTAssertTrue(result.2.allSatisfy { $0 == 0x5a }, "No partial native response")
      }
      XCTAssertEqual(natively_ios_circular_progress_abi_version(), 2)
      XCTAssertEqual(natively_ios_passive_app_bar_actions_abi_version(), 1)
    }

    @MainActor
    func testPassiveNavigationItemsAgainstIndependentUIKitControls() throws {
      for style in [UIActivityIndicatorView.Style.medium, .large] {
        for width: CGFloat in [100, 260, 440] {
          for direction in [UISemanticContentAttribute.forceLeftToRight, .forceRightToLeft] {
            for category in [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge] {
              let reference = UIActivityIndicatorView(style: style)
              reference.hidesWhenStopped = false
              let actual = NativelyCircularProgress()
              actual.style = style
              let slot = NativelySubtreeSlot()
              slot.attach(actual, decorative: true)
              slot.preferred = reference.intrinsicContentSize
              var allocations: [CGSize] = []

              // Independent bars put both candidates in the same native role.
              // Leading/trailing items have different compression priorities.
              let nativeContainer = IndependentProgressContainer(reference)
              for view in [nativeContainer, slot] {
                let page = UIViewController()
                let navigation = UINavigationController(rootViewController: page)
                let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 600))
                window.rootViewController = navigation
                window.makeKeyAndVisible()
                let item = UIBarButtonItem(customView: view)
                item.isEnabled = false
                navigation.navigationBar.semanticContentAttribute = direction
                page.navigationItem.leftBarButtonItem = item
                navigation.setOverrideTraitCollection(
                  UITraitCollection(preferredContentSizeCategory: category), forChild: page)
                navigation.view.setNeedsLayout()
                navigation.view.layoutIfNeeded()
                view.layoutIfNeeded()
                allocations.append(view.bounds.size)
                XCTAssertNil(item.target)
                XCTAssertNil(item.action)
                window.isHidden = true
              }

              XCTAssertEqual(allocations[1], allocations[0], "width=\(width), category=\(category)")
              XCTAssertEqual(
                actual.bounds.size,
                CGSize(
                  width: Swift.min(slot.bounds.width, reference.intrinsicContentSize.width),
                  height: Swift.min(slot.bounds.height, reference.intrinsicContentSize.height)))
              XCTAssertNil(slot.button)
              XCTAssertFalse(actual.isUserInteractionEnabled)
              XCTAssertFalse(actual.isAnimating)

              for extent: CGFloat in [0, 1, 12, 48] {
                let offer = CGSize(width: extent, height: extent)
                let intrinsic = reference.intrinsicContentSize
                XCTAssertEqual(
                  slot.sizeThatFits(offer),
                  CGSize(
                    width: Swift.min(extent, intrinsic.width),
                    height: Swift.min(extent, intrinsic.height)))
              }
            }
          }
        }
      }
    }

    @MainActor
    func testNativeReferenceVisualAndNonMetricPropertiesDoNotChangeExtent() throws {
      let host = NativelyIosHost.shared
      let previous = host.rootView
      let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 360, height: 150))
      window.rootViewController = UIViewController()
      window.makeKeyAndVisible()
      host.rootView = window.rootViewController!.view
      defer {
        host.rootView = previous
        window.isHidden = true
      }
      let serial = try NativelyMeasurementHost.currentButtonContext().serial
      let actual = NativelyCircularProgress()
      let reference = UIActivityIndicatorView(style: .medium)
      reference.hidesWhenStopped = false
      let root = window.rootViewController!.view!
      for (x, text) in [(15.0, "Natively / UIKit"), (195.0, "Independent UIKit")] {
        let label = UILabel(frame: CGRect(x: x, y: 10, width: 150, height: 30))
        label.font = .systemFont(ofSize: 13)
        label.text = text
        root.addSubview(label)
      }
      root.addSubview(actual)
      root.addSubview(reference)
      for selected in ["medium", "large"] {
        for (index, dark) in [false, true, false].enumerated() {
          window.overrideUserInterfaceStyle = dark ? .dark : .light
          root.backgroundColor = .systemBackground
          var next = properties(serial, dark: dark)
          next["progressMappingVersion"] = .intValue(2)
          next["progressIOSStyle"] = .stringValue(selected)
          next["semanticsLabel"] = .stringValue("Uploading")
          actual.configure(next)
          reference.style = selected == "large" ? .large : .medium
          reference.overrideUserInterfaceStyle = dark ? .dark : .light
          let defaults = UIActivityIndicatorView(style: reference.style)
          defaults.overrideUserInterfaceStyle = reference.overrideUserInterfaceStyle
          reference.color = defaults.color
          XCTAssertEqual(actual.intrinsicContentSize, reference.intrinsicContentSize)
          XCTAssertNil(actual.accessibilityValue, "UIKit activity must not infer percentage")
          next["semanticsValue"] = .stringValue("4 of 10 files")
          next["progressColor"] = .colorValue(0xffbb_2200)
          actual.configure(next)
          XCTAssertEqual(actual.accessibilityValue, "4 of 10 files")
          XCTAssertEqual(actual.intrinsicContentSize, reference.intrinsicContentSize)
          actual.configure(
            properties(serial, dark: dark).merging([
              "progressMappingVersion": .intValue(2), "progressIOSStyle": .stringValue(selected),
            ]) { _, value in value })
          XCTAssertNil(actual.accessibilityValue)
          actual.frame = CGRect(origin: CGPoint(x: 70, y: 75), size: reference.intrinsicContentSize)
          reference.frame = CGRect(
            origin: CGPoint(x: 250, y: 75), size: reference.intrinsicContentSize)
          reference.startAnimating()
          actual.updateActivity()
          root.layoutIfNeeded()
          XCTAssertTrue(actual.isAnimating)
          RunLoop.main.run(until: Date().addingTimeInterval(0.15))
          let image = UIGraphicsImageRenderer(size: root.bounds.size).image { context in
            root.layer.render(in: context.cgContext)
          }
          let attachment = XCTAttachment(image: image)
          attachment.name = "native-reference-uikit-\(selected)-theme-\(index)"
          attachment.lifetime = .keepAlways
          add(attachment)
        }
      }
      reference.stopAnimating()
      actual.removeFromSuperview()
      XCTAssertFalse(actual.isAnimating)
    }

  }

  /// Plain UIKit container: independent counterpart to the generic hosted slot.
  /// UIKit can allocate a bare activity indicator differently from a UIView wrapper.
  private final class IndependentProgressContainer: UIView {
    let indicator: UIActivityIndicatorView

    init(_ indicator: UIActivityIndicatorView) {
      self.indicator = indicator
      super.init(frame: CGRect(origin: .zero, size: indicator.intrinsicContentSize))
      translatesAutoresizingMaskIntoConstraints = false
      addSubview(indicator)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: CGSize { indicator.intrinsicContentSize }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
      let intrinsic = indicator.intrinsicContentSize
      return CGSize(
        width: min(size.width, intrinsic.width), height: min(size.height, intrinsic.height))
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      indicator.frame = CGRect(origin: .zero, size: sizeThatFits(bounds.size))
    }
  }
#endif
