package com.natively.android

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.fragment.app.Fragment

/** Native containment for one mounted Navigator's FragmentManager back stack. */
internal class NativelyNavigatorOwnerFragment : Fragment() {
    companion object {
        private const val CONTAINER_ID = "natively.routeContainerId"
        private const val EPOCH = "natively.epoch"
        private const val NAVIGATOR = "natively.navigator"

        fun create(epoch: Long, navigator: Long) = NativelyNavigatorOwnerFragment().apply {
            arguments = Bundle().apply {
                putLong(EPOCH, epoch)
                putLong(NAVIGATOR, navigator)
            }
        }
    }

    var routeContainerId: Int = View.NO_ID
        private set

    // An Android-restored instance has no in-memory session binding. Its saved
    // identity is diagnostic only; it never grants navigation authority.
    val savedSessionIdentity: Pair<Long, Long>?
        get() = arguments?.takeIf { it.containsKey(EPOCH) && it.containsKey(NAVIGATOR) }
            ?.let { it.getLong(EPOCH) to it.getLong(NAVIGATOR) }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putInt(CONTAINER_ID, routeContainerId)
        super.onSaveInstanceState(outState)
    }

    override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View {
        return NativelyViewGroup(inflater.context).also { container ->
            container.id = state?.getInt(CONTAINER_ID)?.takeIf { it != View.NO_ID }
                ?: View.generateViewId()
            routeContainerId = container.id
            if (parent is NativelyViewGroup) {
                container.layoutParams = NativelyViewGroup.LayoutParams().apply {
                    fillsPresentationBounds = true
                }
            }
        }
    }
}
