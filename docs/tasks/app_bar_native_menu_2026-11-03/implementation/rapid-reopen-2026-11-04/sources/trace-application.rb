# Diagnostic logging in a disposable generated SDK only; no presentation changes.
require 'fileutils'
root, app = ARGV
abort 'usage: trace-application.rb REPOSITORY GENERATED_APP' unless root && app
native = 'native/ios/Sources/NativelyIos'
%w[NativelyIosHost.swift NativelyMeasurementHost.swift].each do |name|
  FileUtils.cp(File.join(root, native, name), File.join(app, 'natively_sdk', native, name))
end
p = File.join(app, 'natively_sdk', native, 'NativelyMeasurementHost.swift')
s = File.read(p).sub('import UIKit', <<~'SWIFT')
import UIKit
func rapidLog(_ event: String) {
    let line = String(format: "%.6f %@\n", Date().timeIntervalSince1970, event)
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("rapid-native.log")
    if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
}
SWIFT
s = s.sub('if let menuRequestAllowed, !menuRequestAllowed() { return nil }', <<~'SWIFT'.strip)
let allowed = menuRequestAllowed?() ?? true
        rapidLog("configuration allowed=\(allowed) label=\(accessibilityLabel ?? "")")
        if !allowed { return nil }
SWIFT
s = s.sub('if let configuration { menuConfigured?(configuration) }', 'if let configuration { rapidLog("configured \(ObjectIdentifier(configuration))"); menuConfigured?(configuration) }')
s = s.sub('menuDisplayed?(configuration)', 'rapidLog("display \(ObjectIdentifier(configuration))"); menuDisplayed?(configuration)')
s = s.sub('menuEnding?(configuration)', 'rapidLog("willEnd \(ObjectIdentifier(configuration))"); menuEnding?(configuration)')
s = s.sub('animator.addCompletion { ended?(configuration) }', 'animator.addCompletion { rapidLog("completion \(ObjectIdentifier(configuration))"); ended?(configuration) }')
File.write(p, s)
p = File.join(app, 'natively_sdk/native/ios/Sources/NativelyIos/NativelyIosHost.swift')
s = File.read(p).sub('@objc private func handleButtonTap(_ sender: UIButton) {', '@objc private func handleButtonTap(_ sender: UIButton) { rapidLog("input \(sender.accessibilityLabel ?? "")")')
s = s.sub('func setMenuActive(id: UInt64, owner: UInt64, active: Bool) {', 'func setMenuActive(id: UInt64, owner: UInt64, active: Bool) { rapidLog("command id=\(id) active=\(active) held=\(menuPresentations.count)")')
s = s.sub('private func finishMenu(_ presentation: NativelyMenuPresentation) {', 'private func finishMenu(_ presentation: NativelyMenuPresentation) { rapidLog("finish \(presentation.id) current=\(menuPresentations[presentation.id] === presentation)")')
File.write(p, s)
p = File.join(app, 'lib/main.dart')
s = File.read(p).sub("import 'package:natively/natively.dart';", <<~'DART')
import 'package:natively/natively.dart';
import 'dart:io';
void rapidLog(String event) {
  File('${Directory.systemTemp.path}/rapid-dart.log').writeAsStringSync('${DateTime.now().microsecondsSinceEpoch / 1000000} $event\n', mode: FileMode.append);
}
DART
s = s.gsub('onOpen: () => setState(() => opens++),', "onOpen: () { rapidLog('onOpen'); setState(() => opens++); },")
s = s.gsub('onClose: () => setState(() => closes++),', "onClose: () { rapidLog('onClose'); setState(() => closes++); },")
s = s.sub('onAttempt();', "rapidLog('callback avatar=$avatar isOpen=${controller.isOpen}');\n              onAttempt();")
s = s.sub('controller.open();', "rapidLog('controller.open');\n                controller.open();")
File.write(p, s)
