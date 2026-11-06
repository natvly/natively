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
$stdout.sync = true
['Schedule callback update','Schedule action removal','Schedule menu disable','Schedule owner removal'].each_with_index do |label,index|
  adb('shell','am','force-stop','dev.natively.menuacceptance')
  adb('shell','am','start','-W','-n','dev.natively.menuacceptance/.MainActivity')
  expect('Calls 0 · generation 0 · checked false')
  4.times do
    break if find(tree,label)
    adb('shell','input','swipe','640','1800','640','700','350')
  end
  tap_label(label)
  tap_label('Task Options')
  sleep 9
  doc=capture("retained-#{index}")
  row=find(doc,'Show Completed')
  if index < 2 && row
    tap_label('Show Completed')
  else
    adb('shell','input','keyevent','4') if row
  end
  adb('shell','input','swipe','640','650','640','2000','350')
  expect(index == 0 ? 'Calls 1 · generation 1 · checked true' : 'Calls 0 · generation 0 · checked false')
  raise 'orphan trigger' if index == 3 && find(tree,'Task Options')
end
puts 'PASS retained native snapshot/current-action sequence'
