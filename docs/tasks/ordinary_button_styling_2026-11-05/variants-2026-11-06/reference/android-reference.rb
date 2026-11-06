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
  doc = snapshot(name + '-start')
  calls = 0
  (1..4).each do |profile|
    (0..5).each do |mode|
      capture("#{name}-p#{profile}-m#{mode}")
      if mode == 2
        ['Body ordinary', 'Body menu'].each { |label| press_control(doc, label); calls += 1 }
        doc = snapshot("#{name}-p#{profile}-selected")
        verify(doc, "Calls #{calls}; profile #{profile}; mode #{mode}")
      end
      if mode == 4
        ['Body ordinary', 'Body menu'].each do |label|
          raise 'disabled reference enabled' unless node(doc, label).attributes['enabled'] == 'false'
          press_control(doc, label)
        end
        doc = snapshot("#{name}-p#{profile}-disabled")
        verify(doc, "Calls #{calls}; profile #{profile}; mode #{mode}")
      end
      press_control(doc, 'Next style')
      doc = snapshot("#{name}-p#{profile}-next-mode#{(mode + 1) % 6}")
    end
    press_control(doc, 'Next variant')
    doc = snapshot("#{name}-p#{profile}-next")
    puts "PASS #{name} profile#{profile} calls#{calls}"; STDOUT.flush
  end
  results << {name: name, calls: calls, disabled: 'no callbacks', profiles: 4, modes: 6, reference: 'independent MDC button appearance/input; not a menu presenter'}
  File.write(File.join(OUT, 'results.json'), JSON.pretty_generate(results))
end
