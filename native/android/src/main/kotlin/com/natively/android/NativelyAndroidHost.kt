package com.natively.android

import android.content.Context
import android.graphics.Color
import android.os.Build
import android.os.Looper
import android.text.Layout
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import java.nio.ByteBuffer

/**
 * Event key identifying an event registration by node ID and event type name.
 */
data class EventKey(val nodeId: Long, val eventType: String)

/**
 * Android Native Host managing the platform view registry, two-phase mutation
 * commits, Dart layout application, and native-to-Dart event dispatching.
 *
 * Invariants:
 * - Threading: All View mutations and event dispatches execute on the Android UI thread.
 * - Two-phase commit: Phase A pre-validates complete batch against shadow state.
 *   If any check fails, zero changes are made to live views.
 * - Dart-owned layout: Structural geometry comes strictly from Dart layout calculations,
 *   converted to device pixels via [NativelyDensity]. Android layout systems (LinearLayout,
 *   ConstraintLayout) never determine Natively structural geometry.
 * - Identity preservation: Retained controls preserve their underlying View instances
 *   across compatible property updates.
 * - Clean event teardown: Events must be unregistered before deleting an owning node.
 */
class NativelyAndroidHost(
    val contextProvider: () -> Context?,
    private val mainThreadChecker: () -> Boolean = {
        Looper.myLooper() != null && Looper.myLooper() == Looper.getMainLooper()
    }
) {
    val context: Context? get() = contextProvider()
    companion object {
        @JvmStatic
        var shared: NativelyAndroidHost = NativelyAndroidHost({ null })
    }

    /**
     * Active platform view registry mapping logical NativeNodeId to live Android Views.
     */
    val registry = LinkedHashMap<Long, View>()

    /**
     * Parent-child relationship tracking in the native host.
     */
    val childrenMap = HashMap<Long, MutableList<Long>>()
    val nodeParents = HashMap<Long, Long>()

    /**
     * Registered event listeners and keys.
     */
    val registeredEvents = HashSet<EventKey>()

    data class TextViewStyle(
        var family: String? = null,
        var size: Double = 14.0,
        var weight: Int = 400,
        var style: Int = 0
    )
    val textStyles = HashMap<Long, TextViewStyle>()

    /**
     * Externally owned platform container root view, held weakly or directly.
     */
    var rootView: NativelyViewGroup? = null
        set(value) {
            field = value
            val id = mountedContentRoot
            if (id != null && value != null) {
                val view = registry[id]
                if (view != null) {
                    (view.parent as? ViewGroup)?.removeView(view)
                    value.addView(view)
                }
            }
        }

    /**
     * Readiness follows the currently attached platform container.
     */
    val isHostReady: Boolean
        get() = rootView != null

    private var explicitDensity: Float? = null

    /**
     * Screen density for converting Dart logical units (dp) to device pixels.
     */
    var density: Float
        get() = explicitDensity ?: (contextProvider()?.resources?.displayMetrics?.density ?: 1.0f)
        set(value) {
            explicitDensity = value
        }

    /**
     * Currently mounted logical content root.
     */
    var mountedContentRoot: Long? = null
        private set

    /**
     * Event dispatcher callback into C++/Dart runtime:
     * (nodeId: Long, eventType: String, payload: ByteArray?) -> Unit
     */
    var eventDispatcher: ((Long, String, ByteArray?) -> Unit)? = null

    private val decoder = NativelyWireDecoder()

    // -------------------------------------------------------------------------
    // Content Root Mounting
    // -------------------------------------------------------------------------

    fun mountContentRoot(nodeId: Long): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }
        val view = registry[nodeId] ?: return NativelyWireError.UNKNOWN_NODE_ID
        if (nodeParents[nodeId] != null) {
            return NativelyWireError.INVALID_PARENT
        }

        val previous = mountedContentRoot
        if (previous != null && previous != nodeId) {
            val prevView = registry[previous]
            (prevView?.parent as? ViewGroup)?.removeView(prevView)
        }
        mountedContentRoot = nodeId

        val root = rootView
        if (root != null) {
            (view.parent as? ViewGroup)?.removeView(view)
            root.addView(view)
        }
        return NativelyWireError.OK
    }

    // -------------------------------------------------------------------------
    // Mutation Application (Two-Phase Commit)
    // -------------------------------------------------------------------------

    fun applyMutations(buffer: ByteBuffer): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }

        val commands: List<NativelyCommand>
        try {
            commands = decoder.decode(buffer)
        } catch (e: NativelyWireException) {
            return e.error
        } catch (e: Exception) {
            return NativelyWireError.TRUNCATED_BUFFER
        }

        // Shadow state for Phase A validation
        val shadowNodes = HashSet(registry.keys)
        val shadowTypes = HashMap<Long, String>()
        for ((id, view) in registry) {
            shadowTypes[id] = when (view) {
                is TextView -> if (view is Button) "UIButton" else "UILabel"
                is NativelyViewGroup -> "UIView"
                else -> "UIView"
            }
        }
        val shadowParents = HashMap(nodeParents)
        val shadowChildren = HashMap<Long, MutableList<Long>>()
        for ((id, list) in childrenMap) {
            shadowChildren[id] = ArrayList(list)
        }
        val shadowEvents = HashSet(registeredEvents)

        // ---------------------------------------------------------------------
        // Phase A: Validate complete batch against shadow state
        // ---------------------------------------------------------------------
        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.CreateNode -> {
                    val type = cmd.type
                    if (!isSupportedViewType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.DUPLICATE_NODE_ID
                    }
                    shadowNodes.add(cmd.id)
                    shadowTypes[cmd.id] = type
                    shadowChildren[cmd.id] = ArrayList()
                }

                is NativelyCommand.DeleteNode -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.id] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if ((shadowChildren[cmd.id] ?: emptyList()).isNotEmpty()) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowEvents.any { it.nodeId == cmd.id }) {
                        return NativelyWireError.ACTIVE_EVENT_REGISTRATIONS
                    }
                    shadowNodes.remove(cmd.id)
                    shadowTypes.remove(cmd.id)
                    shadowChildren.remove(cmd.id)
                }

                is NativelyCommand.InsertChild -> {
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || !isContainerType(parentType)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    // Validate against earlier operations in this batch as well
                    // as the committed hierarchy before touching Android Views.
                    var ancestor: Long? = cmd.parentId
                    while (ancestor != null) {
                        if (ancestor == cmd.childId) {
                            return NativelyWireError.INVALID_PARENT
                        }
                        ancestor = shadowParents[ancestor]
                    }
                    val list = shadowChildren[cmd.parentId] ?: ArrayList()
                    if (list.contains(cmd.childId) || cmd.index < 0 || cmd.index > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.index, cmd.childId)
                    shadowChildren[cmd.parentId] = list
                    shadowParents[cmd.childId] = cmd.parentId
                }

                is NativelyCommand.RemoveChild -> {
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    if (!list.remove(cmd.childId)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    shadowParents.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || !isContainerType(parentType)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    val oldIndex = list.indexOf(cmd.childId)
                    if (oldIndex == -1) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    list.removeAt(oldIndex)
                    if (cmd.newIndex < 0 || cmd.newIndex > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (!cmd.x.isFinite() || !cmd.y.isFinite() || !cmd.width.isFinite() || !cmd.height.isFinite() ||
                        cmd.width < 0.0 || cmd.height < 0.0) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                }

                is NativelyCommand.SetProperty -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!validatePropertyType(type, cmd.name, cmd.value)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }

                is NativelyCommand.RegisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.add(key)
                }

                is NativelyCommand.UnregisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (!shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.remove(key)
                }
            }
        }

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live Android Views (committed)
        // ---------------------------------------------------------------------
        val context = contextProvider() ?: return NativelyWireError.HOST_NOT_READY
        val currentDensity = density

        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.CreateNode -> {
                    val view: View = when {
                        isTextType(cmd.type) -> TextView(context).apply {
                            setPadding(0, 0, 0, 0)
                            includeFontPadding = false
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                                hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                            }
                        }
                        isButtonType(cmd.type) -> Button(context).apply {
                            setPadding(0, 0, 0, 0)
                        }
                        else -> NativelyViewGroup(context)
                    }
                    registry[cmd.id] = view
                    childrenMap[cmd.id] = ArrayList()
                }

                is NativelyCommand.DeleteNode -> {
                    val view = registry.remove(cmd.id)
                    (view?.parent as? ViewGroup)?.removeView(view)
                    childrenMap.remove(cmd.id)
                    textStyles.remove(cmd.id)
                    if (mountedContentRoot == cmd.id) {
                        mountedContentRoot = null
                    }
                }

                is NativelyCommand.InsertChild -> {
                    val parent = registry[cmd.parentId] as? ViewGroup ?: continue
                    val child = registry[cmd.childId] ?: continue
                    (child.parent as? ViewGroup)?.removeView(child)
                    parent.addView(child, cmd.index)
                    nodeParents[cmd.childId] = cmd.parentId
                    val list = childrenMap.getOrPut(cmd.parentId) { ArrayList() }
                    list.add(cmd.index, cmd.childId)
                }

                is NativelyCommand.RemoveChild -> {
                    val parent = registry[cmd.parentId] as? ViewGroup
                    val child = registry[cmd.childId]
                    if (parent != null && child != null) {
                        parent.removeView(child)
                    }
                    nodeParents.remove(cmd.childId)
                    childrenMap[cmd.parentId]?.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    val parent = registry[cmd.parentId] as? ViewGroup ?: continue
                    val child = registry[cmd.childId] ?: continue
                    parent.removeView(child)
                    parent.addView(child, cmd.newIndex)
                    val list = childrenMap[cmd.parentId] ?: continue
                    list.remove(cmd.childId)
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    val view = registry[cmd.id] ?: continue
                    val rect = NativelyDensity.toDeviceRect(cmd.x, cmd.y, cmd.width, cmd.height, currentDensity)
                    val parent = view.parent as? NativelyViewGroup
                    if (parent != null) {
                        parent.setChildFrame(view, rect.x, rect.y, rect.width, rect.height)
                    } else {
                        val lp = (view.layoutParams as? NativelyViewGroup.LayoutParams)
                            ?: NativelyViewGroup.LayoutParams()
                        lp.x = rect.x
                        lp.y = rect.y
                        lp.width = rect.width
                        lp.height = rect.height
                        view.layoutParams = lp
                        view.layout(rect.x, rect.y, rect.x + rect.width, rect.y + rect.height)
                    }
                }

                is NativelyCommand.SetProperty -> {
                    val view = registry[cmd.id] ?: continue
                    applyProperty(view, cmd.id, cmd.name, cmd.value)
                }

                is NativelyCommand.RegisterEvent -> {
                    registerEvent(cmd.id, cmd.eventType)
                }

                is NativelyCommand.UnregisterEvent -> {
                    unregisterEvent(cmd.id, cmd.eventType)
                }
            }
        }

        return NativelyWireError.OK
    }

    // -------------------------------------------------------------------------
    // Property Validation & Application
    // -------------------------------------------------------------------------

    private fun isSupportedViewType(type: String): Boolean =
        isTextType(type) || isButtonType(type) || isContainerType(type)

    private fun isTextType(type: String): Boolean =
        type == "UILabel" || type == "TextView" || type == "Text"

    private fun isButtonType(type: String): Boolean =
        type == "UIButton" || type == "Button"

    private fun isContainerType(type: String): Boolean =
        type == "UIView" || type == "ViewGroup" || type == "FrameLayout" || type == "View"

    private fun isValidEventForType(type: String?, eventType: String): Boolean {
        if (eventType == "onTap") return true
        if (eventType == "onPressed" && type != null && isButtonType(type)) return true
        return false
    }

    private fun validatePropertyType(viewType: String?, name: String, value: NativelyValue): Boolean {
        return when (name) {
            "backgroundColor" -> value is NativelyValue.ColorValue || value is NativelyValue.NullValue
            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> value.value in 0.0..1.0
                is NativelyValue.NullValue -> true
                else -> false
            }
            "hidden" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "text" -> (viewType == null || isTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "title" -> (viewType == null || isButtonType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "textColor" -> (viewType == null || isTextType(viewType)) &&
                    (value is NativelyValue.ColorValue || value is NativelyValue.NullValue)
            "fontSize" -> (viewType == null || isTextType(viewType)) &&
                    ((value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue)
            "fontWeight" -> (viewType == null || isTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value in 100..900) || value is NativelyValue.NullValue)
            "fontStyle" -> (viewType == null || isTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "fontFamily" -> (viewType == null || isTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            else -> false
        }
    }

    private fun applyProperty(view: View, nodeId: Long, name: String, value: NativelyValue) {
        when (name) {
            "backgroundColor" -> when (value) {
                is NativelyValue.ColorValue -> view.setBackgroundColor(value.argb.toInt())
                is NativelyValue.NullValue -> view.setBackgroundColor(Color.TRANSPARENT)
                else -> {}
            }

            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> view.alpha = value.value.toFloat()
                is NativelyValue.NullValue -> view.alpha = 1.0f
                else -> {}
            }

            "hidden" -> when (value) {
                is NativelyValue.BoolValue -> view.visibility = if (value.value) View.INVISIBLE else View.VISIBLE
                is NativelyValue.NullValue -> view.visibility = View.VISIBLE
                else -> {}
            }

            "text" -> when (value) {
                is NativelyValue.StringValue -> (view as? TextView)?.text = value.value
                is NativelyValue.NullValue -> (view as? TextView)?.text = ""
                else -> {}
            }

            "title" -> when (value) {
                is NativelyValue.StringValue -> (view as? Button)?.text = value.value
                is NativelyValue.NullValue -> (view as? Button)?.text = ""
                else -> {}
            }

            "textColor" -> when (value) {
                is NativelyValue.ColorValue -> (view as? TextView)?.setTextColor(NativelyTextStyleResolver.resolveColor(value.argb))
                is NativelyValue.NullValue -> (view as? TextView)?.setTextColor(Color.BLACK)
                else -> {}
            }

            "fontSize" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = 14.0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontWeight" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = 400
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontStyle" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = 0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontFamily" -> when (value) {
                is NativelyValue.StringValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = null
                    updateTextViewFont(view, style)
                }
                else -> {}
            }
        }
    }

    private fun updateTextViewFont(view: View, style: TextViewStyle) {
        val textView = view as? TextView ?: return
        NativelyTextStyleResolver.applyMetricStyle(
            textView = textView,
            context = contextProvider(),
            fontFamily = style.family,
            fontSize = style.size,
            fontWeight = style.weight,
            fontStyle = style.style,
            density = density
        )
    }

    // -------------------------------------------------------------------------
    // Event Registration & Dispatch
    // -------------------------------------------------------------------------

    private fun registerEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        if (!registeredEvents.add(key)) return
        val view = registry[nodeId] ?: return

        view.setOnClickListener {
            // Dispatches logical onPressed and legacy onTap
            dispatch(nodeId, "onPressed")
            dispatch(nodeId, "onTap")
        }
    }

    private fun unregisterEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        registeredEvents.remove(key)

        val hasRemainingEvents = registeredEvents.any { it.nodeId == nodeId }
        if (!hasRemainingEvents) {
            registry[nodeId]?.setOnClickListener(null)
        }
    }

    fun dispatch(nodeId: Long, eventType: String, payload: ByteArray? = null) {
        val key = EventKey(nodeId, eventType)
        if (registeredEvents.contains(key)) {
            eventDispatcher?.invoke(nodeId, eventType, payload)
        }
    }

    /**
     * Programmatically injects an event for test verification.
     */
    fun triggerEvent(nodeId: Long, eventType: String): Int {
        val key = EventKey(nodeId, eventType)
        if (!registry.containsKey(nodeId) || !registeredEvents.contains(key) || eventDispatcher == null) {
            return -1
        }
        dispatch(nodeId, eventType)
        return 0
    }

    /**
     * Resets all host state (views, hierarchy, events, dispatcher).
     */
    fun reset() {
        for (key in ArrayList(registeredEvents)) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for (view in registry.values) {
            (view.parent as? ViewGroup)?.removeView(view)
        }
        registry.clear()
        childrenMap.clear()
        nodeParents.clear()
        textStyles.clear()
        mountedContentRoot = null
        eventDispatcher = null
        explicitDensity = null
    }
}
