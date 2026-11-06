require 'fileutils'
require 'time'
a='/Users/binemmanuel/.codex/tmp/natively-menu-item-styling-20261105/checks/state-colors-android'
FileUtils.mkdir_p(a)
def adb(*args)
  puts "#{Time.now.utc.iso8601(3)} adb #{args.join(' ')}"
  raise 'adb failed' unless system('adb','-s','emulator-5554',*args)
end
def press_control(x,y)
  adb('shell','input','tap',x.to_s,y.to_s)
  sleep 0.75
end
def snap(path)
  IO.popen(['adb','-s','emulator-5554','exec-out','screencap','-p'],'rb'){|io|File.binwrite(path,io.read)}
end
['light','dark'].each do |theme|
  adb('shell','am','force-stop','dev.natively.bodymenu')
  adb('shell','am','start','-n','dev.natively.bodymenu/.StateColorReferenceActivity','--ez','dark',(theme=='dark').to_s)
  sleep 2
  press_control(640,240);snap("#{a}/reference-#{theme}-styled.png")
  press_control(700,535);snap("#{a}/reference-#{theme}-disabled-tap.png")
  press_control(700,390);snap("#{a}/reference-#{theme}-selected.png")
  press_control(640,382);press_control(640,240);snap("#{a}/reference-#{theme}-enabled.png")
  press_control(700,535);snap("#{a}/reference-#{theme}-selected-enabled.png")
  press_control(640,382);press_control(640,528);press_control(640,240);snap("#{a}/reference-#{theme}-cleared.png")
  press_control(700,678);snap("#{a}/reference-#{theme}-selected-cleared.png")
end
