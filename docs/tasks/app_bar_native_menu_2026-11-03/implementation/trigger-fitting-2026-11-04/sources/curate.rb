require 'json'
require 'fileutils'
r='/tmp/natively-menu-geometry-20261104'
d=File.expand_path('docs/tasks/app_bar_native_menu_2026-11-03/implementation/trigger-fitting-2026-11-04')
def attachment(r,set,name)
  folder=r+'/'+set+'-attachments'
  item=JSON.parse(File.read(folder+'/manifest.json')).flat_map{|t|t['attachments']}.find{|a|a['suggestedHumanReadableName'].start_with?(name+'_')}
  raise name unless item
  folder+'/'+item['exportedFileName']
end
rows=[
 ['app27-final','matched-light-0-idle','Current production default: menu icon / ordinary icon / menu avatar / ordinary avatar'],
 ['reference27-decoration','reference-light-0-idle','Independent UIKit reference: same current mixed control types'],
 ['reference27-decoration','reference-light-1-idle','F2 PROBE ONLY: common configured icons; direct application menu; not implemented'],
 ['app27-final','matched-light-1-idle','Current production explicit plain: menu and ordinary configured pairs'],
 ['app27','matched-light-2-idle','BEFORE contrast correction: filled menu glyph black; ordinary glyph white'],
 ['app27-final','matched-light-2-idle','AFTER contrast correction: white glyphs; simple-icon fitting mismatch still open'],
 ['app27-final','matched-light-3-idle','Current production explicit glass: paired configured controls'],
 ['app27-final','matched-dark-0-idle','Current production default dark: paired avatars; simple-icon mismatch remains']
].map{|set,name,label|{file:attachment(r,set,name),label:label}}
File.write(r+'/matched-final.json',JSON.pretty_generate(rows))
system('swift',r+'/contact.swift',r+'/matched-final.json',d+'/evidence/matched-ios.png') or abort
[['app27-final','matched-light-2-idle','ios-filled-after.png'],['app27-final','matched-light-0-open','ios-avatar-open.png'],['app27-final','matched-dark-3-idle','ios-dark-glass.png'],['app27-final','matched-light-3-dismissed','ios-glass-dismissed.png'],['reference27-decoration','reference-light-1-Menu Icon-open','f2-native-icon-open.png']].each{|set,name,out|FileUtils.cp(attachment(r,set,name),d+'/evidence/'+out)}
android=[
 ['android-before-icon-0.png','Android BEFORE: menu forced configured control / ordinary native item'],
 ['android-after-icon-0.png','Android AFTER: menu and ordinary use same native toolbar item'],
 ['android-avatar-current-idle.png','Android AFTER: matched composed avatar pair; retained native identity'],
 ['android-avatar-current-open.png','Android application avatar menu open: official Compose Expressive']
].map{|file,label|{file:r+'/'+file,label:label,y:'150'}}
File.write(r+'/android-contact.json',JSON.pretty_generate(android))
system('swift',r+'/contact.swift',r+'/android-contact.json',d+'/evidence/matched-android.png') or abort
