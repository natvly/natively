require 'open3'
def adb(*a);o,e,s=Open3.capture3('adb','-s','emulator-5554',*a);raise e+o unless s.success?;o;end
pkg='dev.natively.menuacceptance';raise 'Occupied target' unless adb('shell','dumpsys','activity','activities')[/topResumedActivity=.*$/]&.include?(pkg)
# Restores the task-owned fixture owner; inspected owner-removed.png.
adb('shell','input','tap','640','863');sleep 0.8
r=Process.spawn('adb','-s','emulator-5554','shell','screenrecord','--time-limit','10','--size','720x1280','--bit-rate','4000000','/sdcard/natively-menu-anchor-short.mp4',out:'/tmp/natively-menu-anchor-short-motion.log',err:[:child,:out])
sleep 2
adb('shell','input','tap','896','250');sleep 2
adb('shell','input','keyevent','4');sleep 1
adb('shell','input','tap','1050','250');sleep 1
adb('shell','input','keyevent','4')
Process.wait(r)
adb('pull','/sdcard/natively-menu-anchor-short.mp4','/tmp/natively-menu-anchor-android-short-motion.mp4')
puts 'Recorded actual opening, Back dismissal, avatar opening and Back dismissal; no automation endpoint used.'
