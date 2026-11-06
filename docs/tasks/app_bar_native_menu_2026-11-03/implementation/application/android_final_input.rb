require 'open3'
require 'fileutils'
OUT='/tmp/natively-menu-anchor-final-android'
FileUtils.mkdir_p(OUT)
PKG='dev.natively.menuacceptance'
def adb(*a)
 o,e,s=Open3.capture3('adb','-s','emulator-5554',*a);raise e+o unless s.success?;o
end
def views
 s=adb('shell','dumpsys','activity','top').split(/  ACTIVITY dev.natively.menuacceptance\/\.MainActivity/).last
 raise 'Own native activity absent' unless s
 stack=[];entries=[]
 s.each_line do |line|
  m=line.match(/^(\s+)([\w.$]+)\{[^}]*? (-?\d+),(-?\d+)-(-?\d+),(-?\d+)([^}]*)\}/);next unless m
  depth=m[1].length; stack.pop while stack.last && stack.last[:depth]>=depth
  x,y,r,b=m[3..6].map(&:to_i);p=stack.last
  n={depth:depth,klass:m[2],x:x+(p ? p[:x] : 0),y:y+(p ? p[:y] : 0),w:r-x,h:b-y,extra:m[7],parents:stack.map{|v|v[:klass]}}
  entries<<n;stack<<n
 end
 entries
end
def tap(n)
 raise 'Missing native View' unless n
 raise 'Outside current native viewport' unless n[:x]>=0 && n[:y]>=0 && n[:y]+n[:h]<=2856
 adb('shell','input','tap',(n[:x]+n[:w]/2).to_s,(n[:y]+n[:h]/2).to_s);sleep 0.3
end
def body(i)
 views.select{|n|n[:klass].end_with?('NativelyConfiguredButton')&&n[:parents].any?{|p|p.end_with?('NativelyScrollView')}}[i]
end
def icon; views.find{|n|n[:klass].end_with?('NativelyConfiguredButton')&&n[:extra].match?(/ #4\b/)};end
def capture(name)
 File.write("#{OUT}/#{name}.views.txt",adb('shell','dumpsys','activity','top'))
 File.binwrite("#{OUT}/#{name}.png",adb('exec-out','screencap','-p'))
end
def key(code);adb('shell','input','keyevent',code.to_s);sleep 0.3;end
def events
 adb('logcat','-d','--pid',$pid,'-v','brief','-s','flutter:I')
end
def assert_events(pattern)
 raise "Missing event #{pattern}" unless events.match?(pattern)
end
resumed=adb('shell','dumpsys','activity','activities')[/topResumedActivity=.*$/]
raise "Occupied by another app: #{resumed}" unless resumed&.include?(PKG)
adb('install','-r','/tmp/natively-menu-integration-20261103/menu_acceptance/build/app/outputs/flutter-apk/app-debug.apk')
adb('shell','am','force-stop',PKG)
adb('shell','am','start','-W','-n',"#{PKG}/.MainActivity")
sleep 3
$pid=adb('shell','pidof',PKG).strip
capture('initial')
record=Process.spawn('adb','-s','emulator-5554','shell','screenrecord','--time-limit','35','--size','720x1280','--bit-rate','4000000','/sdcard/natively-menu-anchor-final.mp4',out:"#{OUT}/record.log",err:[:child,:out])
tap(icon);capture('icon-open');assert_events(/MENULIFE icon true/)
key(20);key(66);capture('checked');assert_events(/calls=1 checked=true/)
tap(icon);sleep 0.5;key(4);capture('back-dismissed');assert_events(/MENULIFE icon false/)
tap(body(12));tap(icon);sleep 8.5;capture('updated-while-open');assert_events(/generation=1 calls=1/)
key(20);key(66);assert_events(/MENUPROFILE generation=1/);assert_events(/generation=1 calls=2 checked=true/)
capture('current-callback-selected')
Process.wait(record)
adb('pull','/sdcard/natively-menu-anchor-final.mp4',"#{OUT}/native-flow.mp4")
# The owner-removal fixture changes only this app's State after eight seconds.
tap(body(15));tap(icon);sleep 8.5;capture('owner-removed');assert_events(/owner=false/)
raise 'Retired trigger remains' if icon
File.write("#{OUT}/events.txt",events)
puts 'PASS: native input, check, Back, retained callback replacement, owner removal; no UiAutomation access'
