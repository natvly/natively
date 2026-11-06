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
  REXML::XPath.match(doc, '//node').find { |n| n.attributes['text'].to_s.casecmp(label) == 0 || n.attributes['content-desc'].to_s.casecmp(label) == 0 } or raise "missing #{label}"
end

def press(doc, label)
  xy = node(doc, label).attributes['bounds'].scan(/\d+/).map(&:to_i)
  adb('shell', 'input', 'tap', ((xy[0] + xy[2]) / 2).to_s, ((xy[1] + xy[3]) / 2).to_s)
end

def capture(name)
  bytes, status = Open3.capture2('adb', '-s', 'emulator-5554', 'exec-out', 'screencap', '-p', binmode: true)
  raise 'capture failed' unless status.success?
  File.binwrite(File.join(OUT, name + '.png'), bytes)
end

results = []
[false, true].each do |reference|
  [false, true].each do |dark|
    name = "#{reference ? 'reference' : 'application'}-#{dark ? 'dark' : 'light'}"
    adb('shell', 'am', 'force-stop', 'dev.natively.bodymenu')
    activity = reference ? 'DestructiveReferenceActivity' : dark ? 'MainActivity' : 'LightActivity'
    args = ['shell', 'am', 'start', '-W', '-n', "dev.natively.bodymenu/.#{activity}"]
    args += ['--ez', 'dark', dark.to_s] if reference
    adb(*args)
    doc = snapshot(name + '-start')
    calls = 0
    (0..3).each do |mode|
      press(doc, 'Body menu')
      doc = snapshot("#{name}-m#{mode}")
      capture("#{name}-m#{mode}")
      ['Disabled delete', 'Disabled styled'].each { |label| n = node(doc, label); n = n.parent while n.is_a?(REXML::Element) && n.attributes['enabled'] != 'false'; raise "enabled #{label}" unless n.is_a?(REXML::Element) && n.attributes['enabled'] == 'false' }
      press(doc, 'Disabled delete')
      doc = snapshot("#{name}-m#{mode}-disabled-input")
      node(doc, 'Delete')
      press(doc, 'Styled delete')
      calls += 1
      doc = snapshot("#{name}-m#{mode}-selected")
      node(doc, "Selections #{calls}; mode #{mode}; tick 0")
      unless reference
        ['Leading menu', 'Action avatar', 'Body avatar'].each do |label|
          press(doc, label)
          doc = snapshot("#{name}-m#{mode}-#{label.tr(' ', '-')}")
          press(doc, 'Delete')
          calls += 1
          doc = snapshot("#{name}-m#{mode}-calls#{calls}")
          node(doc, "Selections #{calls}; mode #{mode}; tick 0")
        end
      end
      press(doc, 'Body menu')
      doc = snapshot("#{name}-m#{mode}-branch")
      press(doc, 'More')
      doc = snapshot("#{name}-m#{mode}-submenu")
      capture("#{name}-m#{mode}-submenu")
      press(doc, 'Nested delete')
      calls += 1
      doc = snapshot("#{name}-m#{mode}-nested-selected")
      node(doc, "Selections #{calls}; mode #{mode}; tick 0")
      press(doc, 'Next mode')
      doc = snapshot("#{name}-next#{mode}")
      puts "PASS #{name} mode#{mode} #{calls} callbacks"; STDOUT.flush
    end
    unless reference
      press(doc, 'Update avatar')
      doc = snapshot(name + '-avatar-updated')
      press(doc, 'Action avatar')
      doc = snapshot(name + '-avatar-menu')
      press(doc, 'Explicit icon')
      calls += 1
      doc = snapshot(name + '-final')
      node(doc, "Selections #{calls}; mode 0; tick 1")
    end
    capture(name + '-final')
    results << {name: name, callbacks: calls, modes: 4, disabled_inputs: 4, real_input: 'public adb taps'}
    File.write(File.join(OUT, 'results.json'), JSON.pretty_generate(results))
  end
end
