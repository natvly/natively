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
adb('shell','am','force-stop','dev.natively.menuacceptance')
adb('shell','am','start','-W','-n','dev.natively.menuacceptance/.MainActivity')
expect('Calls 0 · generation 0 · checked false')
tap_label('Task Options')
doc = capture('icon-open')
raise 'disabled command exposed as enabled' unless actionable(find(doc,'Export Unavailable')).attributes['enabled'] == 'false'
tap_label('Show Completed')
expect('Calls 1 · generation 0 · checked true')
tap_label('Replace callbacks')
tap_label('Account Status')
doc = capture('avatar-checked')
raise 'check state absent' unless REXML::XPath.match(doc,'//node').any? { |n| n.attributes['checked']=='true' }
tap_label('Account Profile')
expect('Calls 2 · generation 1 · checked true')
tap_label('Remove restore action')
tap_label('Task Options')
raise 'removed row remains' if find(capture('removed-action'),'Show Completed')
adb('shell','input','keyevent','4')
tap_label('Remove restore action')
tap_label('Clear restore icon menu')
tap_label('Task Options')
expect('Calls 3 · generation 1 · checked true')
tap_label('Clear restore icon menu')
tap_label('Enable disable menus')
raise 'trigger still enabled' unless find(tree,'Task Options').attributes['enabled']=='false'
tap_label('Enable disable menus')
tap_label('Toggle RTL')
tap_label('Account Status')
capture('rtl-avatar')
adb('shell','input','keyevent','111')
tap_label('Toggle RTL')
tap_label('Remove restore owners')
raise 'owner still present' if find(capture('owners-removed'),'Task Options')
tap_label('Remove restore owners')
tap_label('Task Options')
capture('owner-restored')
adb('shell','input','keyevent','4')
tap_label('Open search')
expect('Native search coexistence')
capture('search-open')
adb('shell','input','keyevent','4')
puts 'PASS native application menu sequence'
