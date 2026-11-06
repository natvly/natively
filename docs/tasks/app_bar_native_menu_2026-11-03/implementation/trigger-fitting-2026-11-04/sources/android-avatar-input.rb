require 'open3'
require 'fileutils'
ROOT='/tmp/natively-menu-geometry-20261104'
PKG='dev.natively.menuacceptance'
def adb(*args)
  out,err,status=Open3.capture3('adb','-s','emulator-5554',*args)
  raise out+err unless status.success?
  out
end
def views
  dump=adb('shell','dumpsys','activity','top')
  own=dump.split(/  ACTIVITY dev.natively.menuacceptance\/\.MainActivity/).last
  raise 'Own native activity absent' unless own
  stack=[]; entries=[]
  own.each_line do |line|
    m=line.match(/^(\s+)([\w.$]+)\{[^}]*? (-?\d+),(-?\d+)-(-?\d+),(-?\d+)([^}]*)\}/)
    next unless m
    depth=m[1].length
    stack.pop while stack.last && stack.last[:depth]>=depth
    x,y,r,b=m[3..6].map(&:to_i); p=stack.last
    n={depth:depth,klass:m[2],x:x+(p ? p[:x] : 0),y:y+(p ? p[:y] : 0),w:r-x,h:b-y,extra:m[7],parents:stack.map{|v|v[:klass]}}
    stack<<n; entries<<n
  end
  entries
end
def body(index)
  views.select{|n|n[:klass].end_with?('NativelyConfiguredButton') && n[:parents].none?{|p|p.include?('MaterialToolbar')}}[index]
end
def actions
  views.select{|n|n[:parents].any?{|p|p.include?('MaterialToolbar')} && (n[:klass].end_with?('ActionMenuItemView') || n[:klass].end_with?('NativelyConfiguredButton'))}
end
def tap(n)
  raise 'Missing input target' unless n
  adb('shell','input','tap',(n[:x]+n[:w]/2).to_s,(n[:y]+n[:h]/2).to_s)
  sleep 0.4
end
def capture(name)
  File.write("#{ROOT}/#{name}.views.txt",adb('shell','dumpsys','activity','top'))
  File.binwrite("#{ROOT}/#{name}.png",adb('exec-out','screencap','-p'))
  puts "#{name}: #{actions.inspect}"
end
raise 'Occupied target' unless adb('shell','dumpsys','activity','activities')[/topResumedActivity=.*$/]&.include?(PKG)
adb('shell','am','force-stop',PKG)
adb('shell','am','start','-n',PKG+'/.MainActivity')
sleep 3
pid=adb('shell','pidof',PKG).strip
tap(body(6))
capture('android-avatar-current-idle')
original = adb('shell','dumpsys','activity','top').scan(/NativelyConfiguredButton\{([a-f0-9]+)/)
tap(actions.first); capture('android-avatar-current-open')
adb('shell','input','keyevent','20'); adb('shell','input','keyevent','66'); sleep 0.5
capture('android-avatar-current-selected')
tap(body(1)); tap(actions.first); capture('android-avatar-cleared')
tap(body(1)); tap(body(2)); tap(actions.first)
adb('shell','input','keyevent','20'); adb('shell','input','keyevent','66'); sleep 0.5
capture('android-avatar-restored-current')
retained = adb('shell','dumpsys','activity','top').scan(/NativelyConfiguredButton\{([a-f0-9]+)/)
raise 'Configured native controls replaced' unless original == retained
File.write(ROOT+'/android-avatar-identity.txt',"before=#{original.inspect}\nafter=#{retained.inspect}\n")
File.write(ROOT+'/android-avatar-events.txt',adb('logcat','-d','--pid',pid,'-v','brief','-s','flutter:I'))
