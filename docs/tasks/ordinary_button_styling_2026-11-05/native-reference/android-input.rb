require 'open3'
require 'rexml/document'
require 'json'
require 'fileutils'

ROOT = File.dirname(__FILE__)
OUT = File.join(ROOT, 'android-input')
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
  REXML::XPath.match(doc, '//node').find { |n| n.attributes['clickable'] == 'true' && (n.attributes['text'] == label || n.attributes['content-desc'] == label) } or raise "missing #{label}"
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

results = File.exist?(File.join(OUT, 'results.json')) ? JSON.parse(File.read(File.join(OUT, 'results.json'))) : []
[
  ['application-light', 'LightActivity', false],
  ['application-dark', 'MainActivity', false],
  ['application-large', 'LargeActivity', false],
  ['reference-light', 'ButtonReferenceActivity', true],
  ['reference-dark', 'DarkButtonReferenceActivity', true],
  ['reference-large', 'LargeButtonReferenceActivity', true]
].each do |name, activity, reference|
  next if ARGV.include?('--references-only') && !reference
  adb('shell', 'am', 'force-stop', 'dev.natively.bodymenu')
  adb('shell', 'am', 'start', '-W', '-n', "dev.natively.bodymenu/.#{activity}")
  doc = snapshot(name + '-idle')
  verify(doc, 'Calls 0; mode 0')
  capture(name + '-idle')
  labels = ['Font20', 'Plus20', 'Red plus', 'Override', 'Children'] + (reference ? [] : ['L', 'A'])
  labels.each_with_index do |label, index|
    press_control(doc, label)
    doc = snapshot(name + "-call-#{index + 1}")
    verify(doc, "Calls #{index + 1}; mode 0")
  end
  3.times do |index|
    press_control(doc, 'Next style')
    suffix = ['updated', 'cleared', 'disabled'][index]
    doc = snapshot(name + '-' + suffix)
    verify(doc, "Calls #{labels.length}; mode #{index + 1}")
    capture(name + '-' + suffix)
  end
  raise 'disabled enabled' unless node(doc, 'Plus20').attributes['enabled'] == 'false'
  press_control(doc, 'Plus20')
  doc = snapshot(name + '-disabled-input')
  verify(doc, "Calls #{labels.length}; mode 3")
  press_control(doc, 'Next style')
  doc = snapshot(name + '-reenabled')
  press_control(doc, 'Toggle direction')
  doc = snapshot(name + '-rtl')
  capture(name + '-rtl')
  press_control(doc, 'Red plus')
  doc = snapshot(name + '-final')
  verify(doc, "Calls #{labels.length + 1}; mode 0")
  results << {name: name, calls: labels.length + 1, disabled_input: 'no callback', states: ['idle', 'updated', 'cleared', 'disabled', 'rtl']}
  File.write(File.join(OUT, 'results.json'), JSON.pretty_generate(results))
  puts "PASS #{name}: #{results.last}"
  STDOUT.flush
end
