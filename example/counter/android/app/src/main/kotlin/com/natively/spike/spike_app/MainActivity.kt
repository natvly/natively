package com.natively.spike.spike_app

import android.app.Activity
import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.util.Log
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class MainActivity : Activity() {
    companion object {
        const val TAG = "NativelyMainActivity"
        init {
            try {
                System.loadLibrary("natively_spike")
                Log.i(TAG, "Successfully loaded libnatively_spike.so")
            } catch (e: UnsatisfiedLinkError) {
                Log.e(TAG, "Failed to load libnatively_spike.so", e)
            }
        }
    }

    private external fun nativeInit()
    private external fun nativeButtonClicked()

    private lateinit var textView: TextView
    private lateinit var button: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.i(TAG, "onCreate: creating native Android UI hierarchy")

        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#121212"))
            setPadding(48, 48, 48, 48)
        }

        textView = TextView(this).apply {
            text = "Counter: 0"
            textSize = 32f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = 60
            }
        }
        layout.addView(textView)

        button = Button(this).apply {
            text = "Increment"
            textSize = 20f
            setBackgroundColor(Color.parseColor("#1976D2"))
            setTextColor(Color.WHITE)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = Gravity.CENTER_HORIZONTAL
            }
            setOnClickListener {
                Log.i(TAG, "Button tapped! Invoking nativeButtonClicked JNI method...")
                nativeButtonClicked()
            }
        }
        layout.addView(button)

        setContentView(layout)

        // Register Activity reference with C++ JNI shim
        nativeInit()
    }

    // Called from C++ JNI to update UI
    fun updateTextView(newText: String) {
        runOnUiThread {
            Log.i(TAG, "updateTextView: '$newText' on main thread")
            textView.text = newText
        }
    }
}
