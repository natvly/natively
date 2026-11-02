package com.natively.android

import android.view.ContextThemeWrapper
import android.view.KeyEvent
import android.view.inputmethod.EditorInfo
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * ADR-0044: the current onSubmitted runs once per native submit. A hardware
 * Enter reaches the editor as key events and, for a single-line search editor,
 * as the framework's synthesized search action; both describe one submit.
 */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarSearchSubmitTest {
    private fun search(): Pair<NativelyAppBarSearch, MutableList<String>> {
        val context = ContextThemeWrapper(RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        val search = NativelyAppBarSearch(context)
        val submits = mutableListOf<String>()
        search.emit = { name, bytes ->
            if (name == "submit") submits.add(String(bytes, 4, bytes.size - 4, Charsets.UTF_8))
        }
        search.searchView.editText.setText("abc")
        return search to submits
    }

    @Test fun hardwareEnterSubmitsOnce() {
        val (search, submits) = search()
        val editor = search.searchView.editText
        editor.dispatchKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_ENTER))
        editor.dispatchKeyEvent(KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_ENTER))
        assertEquals(listOf("abc"), submits)
    }

    @Test fun keyboardSearchActionSubmitsOnce() {
        val (search, submits) = search()
        search.searchView.editText.onEditorAction(EditorInfo.IME_ACTION_SEARCH)
        assertEquals(listOf("abc"), submits)
    }

}
