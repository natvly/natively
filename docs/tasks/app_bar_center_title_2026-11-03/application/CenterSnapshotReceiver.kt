package dev.natively.centertitleacceptance

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import com.natively.android.NativelyAndroidHost
import org.json.JSONArray
import org.json.JSONObject

/** Disposable observation only. Never sets scroll offsets or native properties. */
class CenterSnapshotReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val nodes = JSONArray()
        fun visit(view: View) {
            val location = IntArray(2)
            view.getLocationOnScreen(location)
            val record = JSONObject()
                .put("type", view.javaClass.simpleName)
                .put("identity", System.identityHashCode(view))
                .put("x", location[0]).put("y", location[1])
                .put("width", view.width).put("height", view.height)
                .put("left", view.left).put("top", view.top)
                .put("shown", view.isShown).put("clickable", view.isClickable)
                .put("text", (view as? TextView)?.text?.toString() ?: "")
                .put("description", view.contentDescription?.toString() ?: "")
            if (view is androidx.appcompat.widget.Toolbar) {
                record.put("title", view.title).put("subtitle", view.subtitle)
            }
            if (view is com.google.android.material.appbar.CollapsingToolbarLayout) {
                record.put("compactGravity", view.collapsedTitleGravity)
                record.put("expandedGravity", view.expandedTitleGravity)
            }
            nodes.put(record)
            if (view is ViewGroup) for (i in 0 until view.childCount) visit(view.getChildAt(i))
        }
        NativelyAndroidHost.shared.rootView?.let { visit(it) }
        java.io.File(context.filesDir, "center-snapshot.json").writeText(nodes.toString(2))
    }
}
