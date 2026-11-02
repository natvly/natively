package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import androidx.appcompat.widget.Toolbar
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.search.SearchBar
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Independent public-MDC configuration; disposable arrangement comparison. */
class SearchArrangementProbeTest {
 @Test fun titleAndControlsBesideSearch() {
  val i=InstrumentationRegistry.getInstrumentation()
  val a=i.startActivitySync(Intent(i.targetContext,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
  lateinit var toolbar: MaterialToolbar
  lateinit var search: SearchBar
  lateinit var overlay: FrameLayout
  i.runOnMainSync {
   val c=ContextThemeWrapper(a,com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch)
   overlay=FrameLayout(c).apply { setPadding(0,a.window.decorView.rootWindowInsets?.systemWindowInsetTop ?: 0,0,0) }
   toolbar=MaterialToolbar(c).apply {
    title="Documents"; subtitle="Personal workspace"
    setNavigationIcon(android.R.drawable.ic_menu_view)
    menu.add("New").setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
   }
   search=SearchBar(c).apply { hint="Search documents" }
   val attributes=c.obtainStyledAttributes(null,intArrayOf(android.R.attr.layout_gravity,android.R.attr.layout_marginStart,android.R.attr.layout_marginEnd),com.google.android.material.R.attr.materialSearchBarStyle,0)
   val placement=Toolbar.LayoutParams(-1,-2,attributes.getInt(0,android.view.Gravity.CENTER)).apply {
    marginStart=attributes.getDimensionPixelSize(1,0)
    marginEnd=attributes.getDimensionPixelSize(2,0)
   }
   attributes.recycle()
   toolbar.addView(search,placement)
   overlay.addView(toolbar,FrameLayout.LayoutParams(-1,-2))
   (a.window.decorView as ViewGroup).addView(overlay,ViewGroup.LayoutParams(-1,-1))
  }
  SystemClock.sleep(800)
  i.runOnMainSync {
   fun visit(v:View,depth:Int) {
    android.util.Log.i("SEARCH_ARRANGEMENT", "${" ".repeat(depth)}${v.javaClass.simpleName} text=${(v as? TextView)?.text} frame=${v.left},${v.top},${v.width},${v.height} shown=${v.isShown}")
    if(v is ViewGroup) for(n in 0 until v.childCount) visit(v.getChildAt(n),depth+1)
   }
   visit(toolbar,0)
  }
  i.uiAutomation.takeScreenshot().let { b -> java.io.File(i.targetContext.getExternalFilesDir(null),"search-arrangement.png").outputStream().use{ b.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it) }; b.recycle() }
  i.runOnMainSync { (overlay.parent as ViewGroup).removeView(overlay) }
 }
}
