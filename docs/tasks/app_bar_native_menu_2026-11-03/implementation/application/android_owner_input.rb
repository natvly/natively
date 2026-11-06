require 'open3'
def adb(*a);o,e,s=Open3.capture3('adb','-s','emulator-5554',*a);raise e+o unless s.success?;o;end
pkg='dev.natively.menuacceptance';raise 'Occupied target' unless adb('shell','dumpsys','activity','activities')[/topResumedActivity=.*$/]&.include?(pkg)
# Coordinates inspected from scrolled-fixture.png: own-app Schedule owner removal and actual icon.
adb('shell','input','tap','640','2710');sleep 0.3
adb('shell','input','tap','896','250');sleep 9
out='/tmp/natively-menu-anchor-final-android'
File.binwrite("#{out}/owner-removed.png",adb('exec-out','screencap','-p'))
pid=adb('shell','pidof',pkg).strip
s=adb('logcat','-d','--pid',pid,'-v','brief','-s','flutter:I');File.write("#{out}/events.txt",s)
raise 'Owner removal fixture not fired' unless s.match?(/owner=false/)
puts 'PASS: production-host owner removal while native menu open; inspect screenshot and final native lifecycle.'
