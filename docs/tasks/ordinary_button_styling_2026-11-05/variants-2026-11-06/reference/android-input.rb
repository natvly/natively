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
[['application-light', 'LightActivity'], ['application-dark', 'MainActivity'], ['application-large', 'LargeActivity']].each do |name, activity|
  adb('shell', 'am', 'force-stop', 'dev.natively.bodymenu')
  adb('shell', 'am', 'start', '-W', '-n', "dev.natively.bodymenu/.#{activity}")
  doc = snapshot(name + '-start')
  calls = 0
  (1..4).each do |profile|
    capture("#{name}-p#{profile}-m0")
    ['Body ordinary', 'Body menu', 'Leading menu', 'Action ordinary', 'Action menu', 'Avatar ordinary', 'Avatar menu'].each do |label|
      press_control(doc, label)
      if label.include?('menu')
        doc = snapshot("#{name}-p#{profile}-open-#{label.tr(' ', '-')}")
        press_control(doc, label + ' select')
      end
      calls += 1
      doc = snapshot("#{name}-p#{profile}-call#{calls}")
      verify(doc, "Calls #{calls}; profile #{profile}; mode 0; tick 0")
    end
    (1..5).each do |mode|
      press_control(doc, 'Next style')
      doc = snapshot("#{name}-p#{profile}-m#{mode}")
      capture("#{name}-p#{profile}-m#{mode}")
      if mode == 2
        press_control(doc, 'Body menu')
        doc = snapshot("#{name}-p#{profile}-styled-menu")
        press_control(doc, 'Body menu select')
        calls += 1
        doc = snapshot("#{name}-p#{profile}-styled-select")
        verify(doc, "Calls #{calls}; profile #{profile}; mode 2; tick 0")
      end
      if mode == 4
        ['Body ordinary', 'Body menu', 'Leading menu', 'Action ordinary', 'Action menu', 'Avatar ordinary', 'Avatar menu', 'Natively Button'].each do |label|
          raise "enabled #{label}" unless node(doc, label).attributes['enabled'] == 'false'
          press_control(doc, label)
        end
        doc = snapshot("#{name}-p#{profile}-disabled-input")
        verify(doc, "Calls #{calls}; profile #{profile}; mode 4; tick 0")
      end
    end
    press_control(doc, 'Next style')
    doc = snapshot("#{name}-p#{profile}-cleared")
    press_control(doc, 'Next variant')
    doc = snapshot("#{name}-p#{profile}-next")
    puts "PASS #{name} profile#{profile} #{calls} callbacks"; STDOUT.flush
  end
  press_control(doc, 'Update avatar')
  doc = snapshot(name + '-avatar-update')
  capture(name + '-avatar-update')
  press_control(doc, 'Toggle direction')
  doc = snapshot(name + '-rtl')
  capture(name + '-rtl')
  press_control(doc, 'Avatar menu')
  doc = snapshot(name + '-rtl-open')
  press_control(doc, 'Avatar menu select')
  calls += 1
  doc = snapshot(name + '-rtl-selection')
  press_control(doc, 'Natively Button')
  calls += 1
  doc = snapshot(name + '-final')
  verify(doc, "Calls #{calls}; profile 1; mode 0; tick 1")
  results << {name: name, callbacks: calls, disabled: 'eight triggers x four profiles no callbacks', states: 6, profiles: 4, rtl: true, live_avatar_update: true}
  File.write(File.join(OUT, 'results.json'), JSON.pretty_generate(results))
end
