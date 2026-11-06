require 'open3'
require 'rexml/document'
require 'fileutils'
ADB = '/Users/binemmanuel/Library/Android/sdk/platform-tools/adb'
OUT = ARGV.fetch(0)
FileUtils.mkdir_p(OUT)
def adb(*args)
  out, err, status = Open3.capture3(ADB, '-s', 'emulator-5554', *args)
  raise "adb failed #{args}: #{err} #{out}" unless status.success?
  out
end
def tree
  adb('shell', 'uiautomator', 'dump', '/sdcard/natively-menu-test.xml')
  REXML::Document.new(adb('shell', 'cat', '/sdcard/natively-menu-test.xml'))
end
def find(doc, label)
  REXML::XPath.match(doc, '//node').find { |n| n.attributes['text'] == label || n.attributes['content-desc'] == label }
end
def actionable(node)
  node = node.parent while node && node.name == 'node' && node.attributes['clickable'] != 'true'
  node
end
def tap_label(label)
  node = find(tree, label) or raise "Missing #{label}"
  node = actionable(node) or raise "No action #{label}"
  raise "Disabled #{label}" unless node.attributes['enabled'] == 'true'
  x1,y1,x2,y2 = node.attributes['bounds'].scan(/\d+/).map(&:to_i)
  adb('shell','input','tap',((x1+x2)/2).to_s,((y1+y2)/2).to_s)
  sleep 0.4
end
def expect(label)
  found = false
  8.times do
    found = find(tree,label)
    break if found
    sleep 0.5
  end
  raise "Missing expected #{label}" unless found
  puts "PASS #{label}"
end
def capture(name)
  doc = tree
  File.write(File.join(OUT,name+'.xml'),doc.to_s)
  File.binwrite(File.join(OUT,name+'.png'), adb('exec-out','screencap','-p'))
  puts "CAPTURE #{name}"
  doc
end
$stdout.sync=true
adb('install','-r','/tmp/natively-menu-integration-20261103/menu_acceptance/build/app/outputs/flutter-apk/app-debug.apk')
[['light','1.0','false','false'],['large-narrow','2.0','false','true'],['dark','1.0','true','false']].each do |name,font,dark,narrow|
  adb('shell','am','force-stop','dev.natively.menuacceptance')
  adb('shell','am','start','-W','-n','dev.natively.menuacceptance/.MainActivity','--ef','menuFontScale',font,'--ez','menuDark',dark,'--ez','menuNarrow',narrow)
  expect('Task Options')
  tap_label('Task Options'); capture(name+'-icon')
  tap_label('Show Completed')
  expect('Calls 1 · generation 0 · checked true')
  tap_label('Account Status'); capture(name+'-avatar')
  adb('shell','input','keyevent','4')
end
# Native keyboard traversal and activation, with callback outcome as the oracle.
tap_label('Task Options')
adb('shell','input','keyevent','20')
adb('shell','input','keyevent','66')
sleep 0.5
capture('keyboard-selection')
raise 'D-pad/Enter did not activate a native row' unless find(tree,'Calls 2 · generation 0 · checked false') || find(tree,'Calls 2 · generation 0 · checked true')
tap_label('Task Options'); adb('shell','input','keyevent','111')
raise 'Escape did not dismiss' if find(tree,'Show Completed')
puts 'PASS native appearance configurations and keyboard/escape'
