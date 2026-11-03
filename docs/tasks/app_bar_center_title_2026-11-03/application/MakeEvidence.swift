import AppKit
let root = CommandLine.arguments[1]
let columns = 4
let width = 1360
let rowHeight = 240
let rows: [(String, String, [String])] = [
  ("Android plain + subtitle", "android", ["plain-null", "plain-true", "plain-false", "plain-cleared"]),
  ("Android composed root", "android", ["composed-null", "composed-true", "composed-false", "composed-cleared"]),
  ("iOS UIKit plain + subtitle", "ios", ["plain-null", "plain-true", "plain-false", "plain-cleared"]),
  ("iOS UIKit composed root", "ios", ["composed-null", "composed-true", "composed-false", "composed-cleared"])
]
let canvas = NSImage(size: NSSize(width: width, height: rowHeight * rows.count))
canvas.lockFocus()
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: width, height: rowHeight * rows.count).fill()
let font = NSFont.systemFont(ofSize: 14, weight: .semibold)
for (r, row) in rows.enumerated() {
 for (c, file) in row.2.enumerated() {
  let x = c * width / columns
  let y = rowHeight * (rows.count - r - 1)
  let caption = row.0 + " / " + ["null", "true", "false", "cleared"][c]
  caption.draw(at: NSPoint(x:x+10,y:y+210), withAttributes:[.font:font,.foregroundColor:NSColor.black])
  let path = root + "/" + row.1 + "/" + file + ".png"
  guard let img = NSImage(contentsOfFile:path) else { fatalError(path) }
  let crop = min(760.0, img.size.height)
  let w = Double(width / columns - 20)
  let h = w * crop / img.size.width
  img.draw(in: NSRect(x:Double(x+10),y:Double(y+202)-h,width:w,height:h), from:NSRect(x:0,y:img.size.height-crop,width:img.size.width,height:crop),operation:.sourceOver,fraction:1)
 }
}
canvas.unlockFocus()
let bitmap=NSBitmapImageRep(data:canvas.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:root+"/compact-comparison.png"))

let motionRows: [(String, String, [String])] = [
  ("Android", "android", ["large-expanded", "large-collapsed", "large-collapsed-retained-update", "large-expanded-after-update"]),
  ("iOS", "ios", ["large-expanded", "large-collapsed", "large-collapsed-retained-update", "large-expanded-after-update"]),
  ("Android integrated", "android-search", ["integrated-null", "integrated-true", "integrated-false", "integrated-cleared"]),
  ("Android active search", "android-search", ["integrated-search-open", "integrated-search-update-0", "integrated-search-update-1", "integrated-search-update-2"]),
  ("iOS active search", "ios", ["search-open", "search-retained-0", "search-retained-1", "search-retained-2"])
]
let motionHeight = 320
let motion = NSImage(size:NSSize(width:width,height:motionHeight * motionRows.count))
motion.lockFocus()
NSColor.white.setFill(); NSRect(x:0,y:0,width:width,height:motionHeight * motionRows.count).fill()
for (r, row) in motionRows.enumerated() {
 for (c,file) in row.2.enumerated() {
  let x = c * width / columns
  let y = motionHeight * (motionRows.count - r - 1)
  let state = r < 2 ? ["expanded", "collapsed", "update while collapsed", "after downward swipe"][c] : ["null", "true", "false", "cleared"][c]
  (row.0 + " / " + state).draw(at:NSPoint(x:x+10,y:y+290),withAttributes:[.font:font,.foregroundColor:NSColor.black])
  let path = root + "/" + row.1 + "/" + file + ".png"
  guard let img=NSImage(contentsOfFile:path) else { fatalError(path) }
  let crop=min(1050.0,img.size.height)
  let w=Double(width / columns - 20)
  let h=w * crop / img.size.width
  let sourceY = r == 4 ? 300 : img.size.height-crop
  img.draw(in:NSRect(x:Double(x+10),y:Double(y+282)-h,width:w,height:h),from:NSRect(x:0,y:sourceY,width:img.size.width,height:crop),operation:.sourceOver,fraction:1)
 }
}
motion.unlockFocus()
let motionBitmap=NSBitmapImageRep(data:motion.tiffRepresentation!)!
try motionBitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:root+"/collapse-search-comparison.png"))
