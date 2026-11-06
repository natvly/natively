require 'fileutils'
require 'time'
a='/Users/binemmanuel/.codex/tmp/natively-menu-item-styling-20261105/checks/state-colors-android'
FileUtils.mkdir_p(a)
def adb(*args)
  puts "#{Time.now.utc.iso8601(3)} adb #{args.join(' ')}"
  raise 'adb failed' unless system('adb','-s','emulator-5554',*args)
end
def tap(x,y); adb('shell','input','tap',x.to_s,y.to_s); sleep 0.75; end
def snap(path); IO.popen(['adb','-s','emulator-5554','exec-out','screencap','-p'],'rb'){|io|File.binwrite(path,io.read)}; end
# Start fresh; first launch inputs are issued after the fixture appears.
['LightActivity','MainActivity'].each do |activity|
  theme=activity=='LightActivity' ? 'light' : 'dark'
  adb('shell','am','start','-S','-n',"dev.natively.bodymenu/.#{activity}");sleep 2
  tap(640,470);snap("#{a}/application-#{theme}-styled.png")
  tap(800,765);snap("#{a}/application-#{theme}-disabled-tap.png")
  tap(800,620);snap("#{a}/application-#{theme}-selected.png")
  tap(640,1070);tap(640,470);snap("#{a}/application-#{theme}-enabled.png")
  tap(800,765);snap("#{a}/application-#{theme}-selected-enabled.png")
  tap(640,1070);tap(640,780);tap(640,470);snap("#{a}/application-#{theme}-cleared.png")
  tap(800,910);snap("#{a}/application-#{theme}-selected-cleared.png")
end
