require 'open3'
require 'fileutils'
OUT='/tmp/natively-menu-anchor-android-configurations'
FileUtils.mkdir_p(OUT)
def adb(*args)
 o,e,s=Open3.capture3('adb','-s','emulator-5554',*args);raise e+o unless s.success?;o
end
def views
 s=adb('shell','dumpsys','activity','top').split(/  ACTIVITY dev.natively.menuacceptance\/\.MainActivity/).last
 stack=[]; entries=[]
 s.each_line do |line|
  m=line.match(/^(\s+)([\w.$]+)\{[^}]*? (-?\d+),(-?\d+)-(-?\d+),(-?\d+)([^}]*)\}/);next unless m
  depth=m[1].length
  stack.pop while stack.last && stack.last[:depth]>=depth
  x,y,r,b=m[3..6].map(&:to_i);parent=stack.last
  node={depth:depth,klass:m[2],x:x+(parent ? parent[:x] : 0),y:y+(parent ? parent[:y] : 0),w:r-x,h:b-y,extra:m[7],parents:stack.map{|n|n[:klass]}}
  entries<<node;stack<<node
 end
 entries
end
def tap(node)
 raise 'missing native node' unless node
 adb('shell','input','tap',(node[:x]+node[:w]/2+($window_left || 0)).to_s,(node[:y]+node[:h]/2).to_s);sleep 0.5
end
def icon;views.find{|n|n[:klass].end_with?('NativelyConfiguredButton')&&n[:extra].match?(/ #4\b/)};end
def body(index);views.select{|n|n[:klass].end_with?('NativelyConfiguredButton')&&n[:parents].any?{|p|p.end_with?('NativelyScrollView')}}[index];end
def capture(name)
 File.write("#{OUT}/#{name}.views.txt",adb('shell','dumpsys','activity','top').split(/  ACTIVITY dev.natively.menuacceptance\/\.MainActivity/).last)
 File.binwrite("#{OUT}/#{name}.png",adb('exec-out','screencap','-p'))
end
[['large-narrow-corrected','2.0','false','true']].each do |name,font,dark,narrow|
 adb('shell','am','force-stop','dev.natively.menuacceptance')
 adb('shell','am','start','-W','-n','dev.natively.menuacceptance/.MainActivity','--ef','menuFontScale',font,'--ez','menuDark',dark,'--ez','menuNarrow',narrow)
 sleep 3
 win=adb("shell","dumpsys","window","windows").split(/Window\{[^\n]*dev.natively.menuacceptance\/dev.natively.menuacceptance.MainActivity\}:/).last
 $window_left=win[/Frames:.*? frame=\[(\d+),/,1].to_i
 tap(body(5)) if name=='rtl'
 tap(icon)
 capture(name+'-icon')
 adb('shell','input','keyevent','20');adb('shell','input','keyevent','66');sleep 0.5
 capture(name+'-selected')
 puts "Completed native input #{name}"
end
puts adb('logcat','-d','-v','brief','-s','flutter:I').lines.grep(/MENU/).last(30)
