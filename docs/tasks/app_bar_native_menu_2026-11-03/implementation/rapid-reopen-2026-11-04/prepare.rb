require 'fileutils'
base='/tmp/natively-menu-rapid-20261104'
app='/tmp/natively-menu-geometry-20261104/application'
%w[lib/main.dart natively_sdk/native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift natively_sdk/native/ios/Sources/NativelyIos/NativelyIosHost.swift].each { |p| FileUtils.cp("#{app}/#{p}", "#{base}/before-#{File.basename(p)}") }
p="#{app}/lib/main.dart"
s=File.read(p).sub("import 'package:natively/natively.dart';", "import 'package:natively/natively.dart';\nimport 'dart:io';\nvoid rapidLog(String event) {\n  File('${Platform.environment['HOME']}/Documents/rapid-dart.log').writeAsStringSync('${DateTime.now().microsecondsSinceEpoch / 1000000} $event\\n', mode: FileMode.append);\n}")
s=s.gsub('onOpen: () => setState(() => opens++),', "onOpen: () { rapidLog('onOpen'); setState(() => opens++); },").gsub('onClose: () => setState(() => closes++),', "onClose: () { rapidLog('onClose'); setState(() => closes++); },")
s=s.sub('onAttempt();', "rapidLog('callback avatar=$avatar isOpen=${controller.isOpen}');\n              onAttempt();")
s=s.sub('controller.open();', "rapidLog('controller.open');\n                controller.open();")
File.write(p,s)
p="#{app}/natively_sdk/native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift"
s=File.read(p).sub('import UIKit', "import UIKit\nfunc rapidLog(_ event: String) {\n    let line = String(format: \"%.6f %@\\n\", Date().timeIntervalSince1970, event)\n    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(\"rapid-native.log\")\n    if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }\n    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }\n}")
s=s.sub('if let menuRequestAllowed, !menuRequestAllowed() { return nil }', 'rapidLog("configuration allowed=\\(menuRequestAllowed?() ?? true) label=\\(accessibilityLabel ?? "")"); if let menuRequestAllowed, !menuRequestAllowed() { return nil }')
s=s.sub('menuDisplayed?(configuration)', 'rapidLog("display \\(ObjectIdentifier(configuration))"); menuDisplayed?(configuration)')
s=s.sub('let ended = menuEnded', 'rapidLog("willEnd \\(ObjectIdentifier(configuration))"); let ended = menuEnded')
s=s.sub('animator.addCompletion { ended?(configuration) }', 'animator.addCompletion { rapidLog("completion \\(ObjectIdentifier(configuration))"); ended?(configuration) }')
File.write(p,s)
p="#{app}/natively_sdk/native/ios/Sources/NativelyIos/NativelyIosHost.swift"
s=File.read(p).sub('@objc private func handleButtonTap(_ sender: UIButton) {', '@objc private func handleButtonTap(_ sender: UIButton) { rapidLog("input \\(sender.accessibilityLabel ?? "")")')
s=s.sub('private func setMenuActive(id: UInt64, owner: UInt64, active: Bool) {', 'private func setMenuActive(id: UInt64, owner: UInt64, active: Bool) { rapidLog("command id=\\(id) active=\\(active) held=\\(menuPresentations.count)")')
s=s.sub('private func finishMenu(_ presentation: NativelyMenuPresentation) {', 'private func finishMenu(_ presentation: NativelyMenuPresentation) { rapidLog("finish \\(presentation.id) current=\\(menuPresentations[presentation.id] === presentation)")')
File.write(p,s)
