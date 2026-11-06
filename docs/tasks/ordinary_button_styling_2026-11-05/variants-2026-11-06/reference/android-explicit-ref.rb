require 'open3'
require 'rexml/document'
require 'json'
require 'fileutils'

ROOT = File.dirname(__FILE__)
OUT = File.join(ROOT, 'android-reference')
FileUtils.mkdir_p(OUT)

def adb(*args)
  output, status = Open3.capture2e('adb', '-s', 'emulator-5554', *args)
  raise "adb #{args.inspect}: #{output}" unless status.success?
  output
end

def snapshot(name)
  adb('shell', 'uiautomator', 'dump', '/sdcard/window.xml')
  xml = adb('shell', 'cat', '/sdcard/window.xml')
  File.write(File.join(OUT, name + '.xml'), xml)
  REXML::Document.new(xml)
end

def node(doc, label)
  REXML::XPath.match(doc, '//node').find { |n| (n.attributes['text'].to_s.casecmp(label) == 0 || n.attributes['content-desc'].to_s.casecmp(label) == 0) } or raise "missing #{label}"
end

def press_control(doc, label)
  n = node(doc, label)
  coords = n.attributes['bounds'].scan(/\d+/).map(&:to_i)
  adb('shell', 'input', 'tap', ((coords[0] + coords[2]) / 2).to_s, ((coords[1] + coords[3]) / 2).to_s)
end

def verify(doc, text)
  raise "missing state #{text}" unless REXML::XPath.match(doc, '//node').any? { |n| n.attributes['text'] == text }
end

def capture(name)
  png, status = Open3.capture2('adb', '-s', 'emulator-5554', 'exec-out', 'screencap', '-p', binmode: true)
  raise 'screenshot failed' unless status.success?
  File.binwrite(File.join(OUT, name + '.png'), png)
end

results = []
[['reference-light', 'IconReferenceActivity'], ['reference-dark', 'DarkIconReferenceActivity'], ['reference-large', 'LargeIconReferenceActivity']].each do |name, activity|
  adb('shell', 'am', 'force-stop', 'dev.natively.bodymenu')
  adb('shell', 'am', 'start', '-W', '-n', "dev.natively.bodymenu/.#{activity}")
  doc = snapshot(name + '-explicit-start')
  3.times { press_control(doc, 'Next style'); doc = snapshot(name + '-explicit-next-style') }
  (1..4).each do |profile|
    verify(doc, "Calls 0; profile #{profile}; mode 3")
    capture("#{name}-p#{profile}-m3")
    press_control(doc, 'Next variant')
    doc = snapshot("#{name}-p#{profile}-explicit-next")
    puts "PASS explicit public insets #{name} profile#{profile}"; STDOUT.flush
  end
  results << { name: name, mode: 3, profiles: 4, explicit_padding: 'managed vertical insets zero; ceil pixel conversion', callbacks: 'unchanged paths covered by prior reference driver' }
end
File.write(File.join(OUT, 'explicit-insets-results.json'), JSON.pretty_generate(results))
