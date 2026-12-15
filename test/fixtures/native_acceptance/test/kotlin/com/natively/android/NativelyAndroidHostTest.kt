package com.natively.android

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Path
import android.graphics.drawable.GradientDrawable
import android.os.SystemClock
import android.os.Looper
import android.text.Spanned
import android.text.InputType
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.autofill.AutofillValue
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.TextView
import android.text.method.PasswordTransformationMethod
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Robolectric
import org.robolectric.Shadows
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implements
import org.robolectric.annotation.Implementation
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyAndroidHostTest {
    @org.junit.Test fun sheetMeasurementReturnsContentExtentWithoutShrinkingItsOffer() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        val sheet = NativelyViewGroup(context).apply { measuresSheetContent = true }
        val content = View(context)
        sheet.addView(content, NativelyViewGroup.LayoutParams(width = 300, height = 200))
        val width = View.MeasureSpec.makeMeasureSpec(300, View.MeasureSpec.EXACTLY)
        val height = View.MeasureSpec.makeMeasureSpec(700, View.MeasureSpec.AT_MOST)
        for (requested in listOf(200, 500, 100, 900)) {
            sheet.setChildFrame(content, 0, 0, 300, requested)
            sheet.measure(width, height)
            assertEquals(minOf(requested, 700), sheet.measuredHeight)
            assertEquals(300 to 700, sheet.sheetMeasureOffer)
        }
        sheet.measuresSheetContent = false
        sheet.requestLayout()
        sheet.measure(width, height)
        assertEquals("ordinary pages still fill the available bounds", 700, sheet.measuredHeight)
    }


    private lateinit var context: Context
    private lateinit var host: NativelyAndroidHost
    private lateinit var rootContainer: NativelyViewGroup

    private fun publicationOpenBatch(
        epoch: Long = host.navigationEpoch,
        publicationId: Long = 1L,
        generation: Long = 0L,
        oldRootId: Long = 2L,
        candidateRootId: Long = 20L,
        boundaryId: Long = 1L,
        additionalExitRootIds: List<Long> = emptyList(),
    ): ByteBuffer = ByteBuffer.allocate(73 + 8 * additionalExitRootIds.size).order(ByteOrder.LITTLE_ENDIAN).apply {
        putInt(NativelyWireDecoder.MAGIC)
        putInt(NativelyWireDecoder.ABI_VERSION)
        putInt(1)
        putInt(57 + 8 * additionalExitRootIds.size)
        put(0x0d)
        put(1)
        putInt(51 + 8 * additionalExitRootIds.size)
        putLong(epoch)
        putLong(boundaryId)
        putLong(publicationId)
        putLong(generation)
        putLong(candidateRootId)
        putLong(oldRootId)
        put(0)
        putShort(additionalExitRootIds.size.toShort())
        additionalExitRootIds.forEach(::putLong)
        flip()
    }

    private fun publicationStageBatch(
        revision: Long,
        mutations: List<NativelyCommand>,
        publicationId: Long = 1L,
        candidateRootId: Long = 20L,
        epoch: Long = host.navigationEpoch,
        boundaryId: Long = 1L,
        generation: Long = 0L,
        required: List<NativelyCommand.PublicationRequiredPresentation> = emptyList(),
    ): ByteBuffer {
        val nested = buildBatch(mutations)
        val records = ByteArray(nested.remaining() - 16)
        nested.position(16)
        nested.get(records)
        val bodyLength = 58 + 32 * required.size + records.size
        return ByteBuffer.allocate(16 + 6 + bodyLength).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(1)
            putInt(6 + bodyLength)
            put(0x0d)
            put(2)
            putInt(bodyLength)
            putLong(epoch)
            putLong(boundaryId)
            putLong(publicationId)
            putLong(generation)
            putLong(candidateRootId)
            putLong(revision)
            putShort(required.size.toShort())
            required.forEach {
                putLong(it.navigatorNodeId)
                putLong(it.presentationId)
                putLong(it.contentRootId)
                putLong(it.metricsGeneration)
            }
            putInt(mutations.size)
            putInt(records.size)
            put(records)
            flip()
        }
    }

    private fun publicationRecoveryBatch(
        action: Int,
        publicationId: Long = 1L,
        generation: Long = 0L,
        candidateRootId: Long = 20L,
        epoch: Long = host.navigationEpoch,
        reason: Int = 0,
        boundaryId: Long = 1L,
    ): ByteBuffer {
        val bodyLength = if (action == 4) 41 else 40
        return ByteBuffer.allocate(22 + bodyLength).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(1)
            putInt(6 + bodyLength)
            put(0x0d)
            put(action.toByte())
            putInt(bodyLength)
            putLong(epoch)
            putLong(boundaryId)
            putLong(publicationId)
            putLong(generation)
            putLong(candidateRootId)
            if (action == 4) put(reason.toByte())
            flip()
        }
    }

    private fun publicationPublishBatch(
        mutations: List<NativelyCommand>,
        candidateRootId: Long,
        epoch: Long,
        publicationId: Long = 1L,
        generation: Long = 0L,
        boundaryId: Long = 1L,
    ): ByteBuffer {
        val nested = buildBatch(mutations)
        val records = ByteArray(nested.remaining() - 16)
        nested.position(16)
        nested.get(records)
        val bodyLength = 56 + records.size
        return ByteBuffer.allocate(22 + bodyLength).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(1)
            putInt(6 + bodyLength)
            put(0x0d)
            put(3)
            putInt(bodyLength)
            putLong(epoch)
            putLong(boundaryId)
            putLong(publicationId)
            putLong(generation)
            putLong(candidateRootId)
            putLong(1L)
            putInt(mutations.size)
            putInt(records.size)
            put(records)
            flip()
        }
    }

    private fun publicationEventTagAndPhase(bytes: ByteArray): Pair<Int, Int> {
        assertEquals(60, bytes.size)
        return (bytes[2].toInt() and 0xff) to (bytes[55].toInt() and 0xff)
    }

    @Test
    fun noSlotPublicationRemovesOnlyOldChildAndReplaysTerminal() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        activity.setContentView(root)
        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIButton"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.RegisterEvent(2L, "onPressed"),
            NativelyCommand.RegisterEvent(3L, "onPressed"),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val boundary = stageHost.registry[1L] as NativelyViewGroup
        val old = stageHost.registry[2L]!!
        val sibling = stageHost.registry[3L]!!
        val exact = View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        boundary.measure(exact, exact)
        boundary.layout(0, 0, 200, 200)

        val events = mutableListOf<Pair<Int, Int>>()
        stageHost.eventDispatcher = { _, type, payload ->
            if (type == "publication" && payload != null) {
                events.add(publicationEventTagAndPhase(payload))
            }
        }
        val epoch = stageHost.navigationEpoch
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = epoch, candidateRootId = 0L)))
        assertSame(old, boundary.getChildAt(0))
        assertSame(sibling, boundary.getChildAt(1))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationStageBatch(
            1L, emptyList(), candidateRootId = 0L, epoch = epoch)))
        assertTrue(events.contains(1 to 2))
        assertEquals(2, boundary.childCount)
        assertEquals(200, boundary.layoutParams.height)
        assertEquals(100f * activity.resources.displayMetrics.density, sibling.y, 0.01f)

        val outsideGeometry = publicationPublishBatch(listOf(
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(999L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.UnregisterEvent(2L, "onPressed"),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        ), 0L, epoch)
        assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH,
            stageHost.applyMutations(outsideGeometry))
        assertEquals(200, boundary.layoutParams.height)
        assertSame(old, boundary.getChildAt(0))

        val outside = publicationPublishBatch(listOf(
            NativelyCommand.UnregisterEvent(3L, "onPressed"),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        ), 0L, epoch)
        assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH, stageHost.applyMutations(outside))
        assertSame(old, boundary.getChildAt(0))
        assertSame(sibling, boundary.getChildAt(1))
        assertEquals(2, stageHost.registeredEvents.size)

        val final = listOf(
            NativelyCommand.UnregisterEvent(2L, "onPressed"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        )
        val publish = publicationPublishBatch(final, 0L, epoch)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publish))
        assertFalse(stageHost.registry.containsKey(2L))
        assertEquals(1, stageHost.registeredEvents.size)
        assertSame(sibling, boundary.getChildAt(0))
        assertEquals(1, boundary.childCount)
        assertSame(boundary, stageHost.registry[1L])
        assertSame(sibling, stageHost.registry[3L])
        assertEquals(100, boundary.layoutParams.height)
        assertEquals(0f, sibling.y, 0.01f)
        assertNull(old.parent)
        assertFalse(old.hasOnClickListeners())
        assertTrue(sibling.hasOnClickListeners())
        assertTrue(events.contains(2 to 4))
        publish.rewind()
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publish))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationRecoveryBatch(
            action = 5, candidateRootId = 0L, epoch = epoch)))
        assertTrue(events.contains(5 to 4))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = epoch, publicationId = 2L, generation = 1L,
            oldRootId = 3L, candidateRootId = 30L)))
    }

    @Test
    fun noSlotScrollPublicationUsesRetainedContentOwner() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        activity.setContentView(root)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(1L, "ScrollView"),
            NativelyCommand.CreateNode(2L, "UIButton"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetProperty(1L, "contentHeight", NativelyValue.DoubleValue(200.0)),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.RegisterEvent(2L, "onPressed"),
            NativelyCommand.RegisterEvent(3L, "onPressed"),
        ))))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val scroll = stageHost.registry[1L] as NativelyScrollView
        val content = scroll.contentContainer
        val old = stageHost.registry[2L]!!
        val sibling = stageHost.registry[3L]!!
        val exact = View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        scroll.measure(exact, exact)
        scroll.layout(0, 0, 200, 200)
        old.isFocusableInTouchMode = true
        assertTrue(old.requestFocus())
        assertTrue(old.hasFocus())
        assertFalse(old.isPressed)
        val epoch = stageHost.navigationEpoch
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = epoch, candidateRootId = 0L)))
        assertFalse(old.hasFocus())
        assertFalse(old.isFocusable)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationStageBatch(
            1L, emptyList(), candidateRootId = 0L, epoch = epoch)))
        assertSame(old, content.getChildAt(0))
        assertEquals(100f * activity.resources.displayMetrics.density, sibling.y, 0.01f)

        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationPublishBatch(listOf(
            NativelyCommand.UnregisterEvent(2L, "onPressed"),
            NativelyCommand.SetProperty(1L, "contentHeight", NativelyValue.DoubleValue(100.0)),
            NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        ), 0L, epoch)))
        assertSame(scroll, stageHost.registry[1L])
        assertSame(content, scroll.contentContainer)
        assertSame(sibling, stageHost.registry[3L])
        assertSame(sibling, content.getChildAt(0))
        assertEquals(0f, sibling.y, 0.01f)
        assertNull(old.parent)
        assertFalse(old.hasOnClickListeners())
        assertTrue(sibling.hasOnClickListeners())
        assertEquals(1, stageHost.registeredEvents.size)
    }

    @Test
    fun nestedScrollEntriesPublishAtomicallyAndRejectForeignStructure() {
        runNestedScrollEntries(overlap = false)
        runNestedScrollEntries(overlap = true)
    }

    @Test
    fun declaredRetainedExitsRetireBeforeAtomicPublication() {
        runNestedScrollEntries(overlap = false, retainedExit = true)
    }

    private fun runNestedScrollEntries(overlap: Boolean, retainedExit: Boolean = false) {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val owner = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        owner.rootView = root
        activity.setContentView(root)
        assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIButton"),
            NativelyCommand.CreateNode(3L, "ScrollView"),
            NativelyCommand.CreateNode(6L, "UIButton"),
            NativelyCommand.CreateNode(7L, "UIButton"),
            NativelyCommand.CreateNode(99L, "UIView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 40.0),
            NativelyCommand.SetFrame(3L, 0.0, 40.0, 200.0, 160.0),
            NativelyCommand.SetFrame(6L, 0.0, 0.0, 200.0, 40.0),
            NativelyCommand.SetFrame(7L, 0.0, 40.0, 200.0, 40.0),
            NativelyCommand.SetProperty(3L, "contentHeight", NativelyValue.DoubleValue(400.0)),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.InsertChild(3L, 6L, 0),
            NativelyCommand.InsertChild(3L, 7L, 1),
            NativelyCommand.RegisterEvent(2L, "onPressed"),
            NativelyCommand.RegisterEvent(6L, "onPressed"),
        ))))
        assertEquals(NativelyWireError.OK, owner.mountContentRoot(1L))
        val boundary = owner.registry[1L] as android.view.ViewGroup
        val loading = owner.registry[2L]!!
        val scroll = owner.registry[3L] as NativelyScrollView
        val content = scroll.contentContainer
        val first = owner.registry[6L]!!
        val last = owner.registry[7L]!!
        first.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        first.isFocusable = true
        val epoch = owner.navigationEpoch
        if (retainedExit) {
            // An exit manifest is not permission to absorb arbitrary owners.
            for (invalid in listOf(999L, 99L, 1L, 2L, 3L)) {
                assertTrue("Invalid exit $invalid must reject before retirement",
                    owner.applyMutations(publicationOpenBatch(epoch = epoch,
                        candidateRootId = 0L, additionalExitRootIds = listOf(invalid))) != NativelyWireError.OK)
                assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_YES, first.importantForAccessibility)
                assertSame(boundary, loading.parent)
                assertSame(first, content.getChildAt(0))
                assertSame(last, content.getChildAt(1))
            }
            first.isPressed = true
            assertTrue(owner.applyMutations(publicationOpenBatch(epoch = epoch,
                candidateRootId = 0L, additionalExitRootIds = listOf(6L))) != NativelyWireError.OK)
            first.isPressed = false
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_YES, first.importantForAccessibility)
        }
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationOpenBatch(
            epoch = epoch, candidateRootId = 0L,
            additionalExitRootIds = if (retainedExit) listOf(6L) else emptyList())))
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationStageBatch(
            1L, emptyList(), candidateRootId = 0L, epoch = epoch)))
        if (retainedExit) {
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
                first.importantForAccessibility)
            val calls = mutableListOf<Long>()
            owner.eventDispatcher = { id, event, _ -> if (event == "onPressed") calls += id }
            first.performClick()
            assertTrue(calls.isEmpty())
            val removal = listOf(
                NativelyCommand.UnregisterEvent(2L, "onPressed"),
                NativelyCommand.UnregisterEvent(6L, "onPressed"),
                NativelyCommand.RemoveChild(1L, 2L),
                NativelyCommand.RemoveChild(3L, 6L),
                NativelyCommand.DeleteNode(2L),
                NativelyCommand.DeleteNode(6L),
                NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 200.0),
                NativelyCommand.SetFrame(7L, 0.0, 0.0, 200.0, 40.0),
                NativelyCommand.CreateNode(4L, "UIButton"),
                NativelyCommand.SetFrame(4L, 0.0, 40.0, 200.0, 40.0),
                NativelyCommand.RegisterEvent(4L, "onPressed"),
                NativelyCommand.InsertChild(3L, 4L, 1),
            )
            // Entire validation precedes effects, including entry construction.
            assertTrue(owner.applyMutations(publicationPublishBatch(removal +
                NativelyCommand.MoveChild(3L, 7L, 1), 0L, epoch)) != NativelyWireError.OK)
            assertSame(first, content.getChildAt(0))
            assertSame(last, content.getChildAt(1))
            assertNull(owner.registry[4L])
            assertSame(loading, owner.registry[2L])
            assertEquals(NativelyWireError.OK, owner.applyMutations(publicationRecoveryBatch(
                action = 4, reason = 1, epoch = epoch, candidateRootId = 0L)))
            first.performClick()
            assertTrue(calls.isEmpty())
            assertEquals(NativelyWireError.INVALID_PUBLICATION,
                owner.applyMutations(publicationPublishBatch(removal, 0L, epoch)))
            assertEquals(NativelyWireError.OK, owner.applyMutations(publicationOpenBatch(
                epoch = epoch, publicationId = 2L, candidateRootId = 0L,
                additionalExitRootIds = listOf(6L))))
            assertEquals(NativelyWireError.OK, owner.applyMutations(publicationStageBatch(
                1L, emptyList(), publicationId = 2L, candidateRootId = 0L, epoch = epoch)))
            assertEquals(NativelyWireError.OK,
                owner.applyMutations(publicationPublishBatch(removal, 0L, epoch, publicationId = 2L)))
            assertSame(scroll, owner.registry[3L])
            assertSame(last, content.getChildAt(0))
            assertSame(owner.registry[4L], content.getChildAt(1))
            assertNull(owner.registry[6L])
            assertNull(owner.registry[2L])
            owner.registry[4L]!!.performClick()
            assertEquals(listOf(4L), calls)
            return
        }
        // ABI 7 names only loading (2) at OPEN. Result (6) is necessarily
        // still a live sibling: declaring it an exit later cannot retire it now.
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
            loading.importantForAccessibility)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_YES, first.importantForAccessibility)
        assertTrue(first.isFocusable)
        assertTrue(first.hasOnClickListeners())
        val eventsBeforePublish = owner.registeredEvents.toSet()
        val removal = listOf(
            NativelyCommand.UnregisterEvent(2L, "onPressed"),
            NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        )
        val entry = listOf(
            NativelyCommand.CreateNode(4L, "UIButton"),
            NativelyCommand.SetFrame(4L, 0.0, 40.0, 200.0, 40.0),
            NativelyCommand.RegisterEvent(4L, "onPressed"),
        )
        var publicationId = 1L
        fun publish(commands: List<NativelyCommand>) = owner.applyMutations(
            publicationPublishBatch(commands, 0L, epoch, publicationId = publicationId))
        fun unchanged() {
            assertSame(loading, owner.registry[2L])
            assertSame(boundary, loading.parent)
            assertSame(boundary, scroll.parent)
            assertSame(content, first.parent)
            assertSame(first, content.getChildAt(0))
            assertSame(last, content.getChildAt(1))
            assertEquals(40f * activity.resources.displayMetrics.density, scroll.y, 0.01f)
            assertEquals(40f * activity.resources.displayMetrics.density, last.y, 0.01f)
            assertEquals(eventsBeforePublish, owner.registeredEvents)
            assertTrue(first.hasOnClickListeners())
            assertNull(owner.registry[4L])
        }
        val removeResult = listOf(
            NativelyCommand.UnregisterEvent(6L, "onPressed"),
            NativelyCommand.RemoveChild(3L, 6L),
            NativelyCommand.DeleteNode(6L),
            NativelyCommand.SetFrame(7L, 0.0, 0.0, 200.0, 40.0),
        )
        // Independent pre-extension compatibility proof for exits, not the
        // earlier proof for newly created entries. Rejection must be pre-effect.
        for ((name, commands) in listOf(
            "retained exit only" to (removal + removeResult),
            "retained exit with fresh entry" to (removal + removeResult + entry +
                NativelyCommand.InsertChild(3L, 4L, 0)),
        )) {
            assertEquals(name, NativelyWireError.PUBLICATION_SCOPE_MISMATCH, publish(commands))
            unchanged()
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_YES, first.importantForAccessibility)
            println("RETAINED_EXIT_PRECEDING_VALIDATOR: $name rejected before effects; overlap=$overlap")
        }
        val negatives = listOf(
            "foreign parent" to (removal + entry + NativelyCommand.InsertChild(99L, 4L, 0)),
            "ordinary parent" to (removal + entry + NativelyCommand.InsertChild(1L, 4L, 1)),
            "presentation owner" to (removal + listOf(
                NativelyCommand.CreateNode(4L, "AppBarSearch"),
                NativelyCommand.InsertChild(3L, 4L, 1))),
            "stale ID" to (removal + NativelyCommand.CreateNode(6L, "UIButton")),
            "retained reorder" to (removal + entry + NativelyCommand.InsertChild(3L, 4L, 1) +
                NativelyCommand.MoveChild(3L, 7L, 0)),
            "retained reparent" to (removal + entry + NativelyCommand.InsertChild(3L, 4L, 1) +
                NativelyCommand.InsertChild(99L, 6L, 0)),
            "boundary escape" to (removal + entry + NativelyCommand.SetFrame(99L, 0.0, 0.0, 100.0, 100.0)),
            "navigation entry" to (removal + entry + NativelyCommand.RegisterEvent(4L, "navigation") +
                NativelyCommand.InsertChild(3L, 4L, 1)),
            "failed shadow validation" to (removal + entry + NativelyCommand.InsertChild(3L, 4L, 8)),
        )
        for ((name, commands) in negatives) {
            assertTrue(name, publish(commands) != NativelyWireError.OK)
            unchanged()
        }
        if (overlap) {
            // A separately open descendant is not absorbed into the outer handoff.
            assertEquals(NativelyWireError.OK, owner.applyMutations(publicationOpenBatch(
                epoch = epoch, boundaryId = 3L, oldRootId = 6L, candidateRootId = 0L)))
            assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH,
                publish(removal + entry + NativelyCommand.InsertChild(3L, 4L, 1)))
            assertEquals(NativelyWireError.OK, owner.applyMutations(publicationRecoveryBatch(
                action = 4, reason = 1, epoch = epoch, boundaryId = 3L, candidateRootId = 0L)))
            unchanged()
            return
        }

        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationRecoveryBatch(
            action = 4, reason = 1, epoch = epoch, candidateRootId = 0L)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            publish(removal + entry + NativelyCommand.InsertChild(3L, 4L, 1)))
        unchanged()
        publicationId = 2L
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationOpenBatch(
            epoch = epoch, publicationId = publicationId, candidateRootId = 0L)))
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationStageBatch(
            1L, emptyList(), publicationId = publicationId, candidateRootId = 0L, epoch = epoch)))
        // All rejected attempts precede the successful handoff on the same hold.
        // This is also the incompatible older validator's before-effect oracle.
        assertEquals(NativelyWireError.OK, publish(removal + entry + listOf(
            NativelyCommand.SetProperty(3L, "contentHeight", NativelyValue.DoubleValue(440.0)),
            NativelyCommand.SetFrame(7L, 0.0, 80.0, 200.0, 40.0),
            NativelyCommand.InsertChild(3L, 4L, 1),
        )))
        assertSame(scroll, owner.registry[3L])
        assertSame(content, scroll.contentContainer)
        assertSame(boundary, scroll.parent)
        assertSame(first, content.getChildAt(0))
        assertSame(owner.registry[4L], content.getChildAt(1))
        assertSame(last, content.getChildAt(2))
        assertNull(owner.registry[2L])
        assertEquals(0f, scroll.y, 0.01f)
        assertTrue(first.hasOnClickListeners())
        assertTrue(owner.registry[4L]!!.hasOnClickListeners())
    }

    // ADR-0026 lazy-viewport entry amendment (accepted 2026-10-18).
    @Test
    fun noSlotScrollPublicationAdmitsTrailingLazyEntries() {
        runNoSlotEntryScenario(scrollBoundary = true)
    }

    @Test
    fun noSlotNonScrollPublicationRejectsEntries() {
        runNoSlotEntryScenario(scrollBoundary = false)
    }

    @Test
    fun emptyTextSemanticsExcludesDecorativeInitialsAndClears() {
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(1L, "UILabel"),
            NativelyCommand.SetProperty(1L, "text", NativelyValue.StringValue("AB")),
            NativelyCommand.SetProperty(1L, "semanticsLabel", NativelyValue.StringValue("")),
        ))))
        val label = host.registry[1L] as TextView
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, label.importantForAccessibility)
        for (value in listOf(NativelyValue.StringValue("Profile"), NativelyValue.NullValue)) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(1L, "semanticsLabel", value)))))
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO, label.importantForAccessibility)
        }
        assertEquals("AB", label.text.toString())
    }

    @Test
    fun hostedPreferredGeometryPublishesWithStatusRemoval() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val owner = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        owner.rootView = root
        activity.setContentView(root)
        assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(1L, "UIView"), NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 100.0, 40.0),
            NativelyCommand.SetFrame(2L, 0.0, 20.0, 100.0, 20.0),
            NativelyCommand.SetProperty(1L, "hostedPreferredWidth", NativelyValue.DoubleValue(100.0)),
            NativelyCommand.SetProperty(1L, "hostedPreferredHeight", NativelyValue.DoubleValue(40.0)),
            NativelyCommand.InsertChild(1L, 2L, 0),
        ))))
        assertEquals(NativelyWireError.OK, owner.mountContentRoot(1L))
        val retained = owner.registry[1L]
        val epoch = owner.navigationEpoch
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationOpenBatch(epoch = epoch, candidateRootId = 0L)))
        assertEquals(NativelyWireError.OK, owner.applyMutations(publicationStageBatch(1L, emptyList(), candidateRootId = 0L, epoch = epoch)))
        val removal = listOf(NativelyCommand.RemoveChild(1L, 2L), NativelyCommand.DeleteNode(2L))
        assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH,
            owner.applyMutations(publicationPublishBatch(removal + NativelyCommand.SetProperty(1L, "opacity", NativelyValue.DoubleValue(0.5)), 0L, epoch)))
        assertNotNull(owner.registry[2L])
        assertEquals(NativelyWireError.OK,
            owner.applyMutations(publicationPublishBatch(removal + NativelyCommand.SetProperty(1L, "hostedPreferredHeight", NativelyValue.DoubleValue(20.0)), 0L, epoch)))
        assertSame(retained, owner.registry[1L])
        assertNull(owner.registry[2L])
        assertEquals(20.0, (retained as NativelyViewGroup).hostedPreferredHeight!!, 0.0)
    }

    private fun runNoSlotEntryScenario(scrollBoundary: Boolean) {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        activity.setContentView(root)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(listOfNotNull(
            NativelyCommand.CreateNode(1L, if (scrollBoundary) "ScrollView" else "UIView"),
            NativelyCommand.CreateNode(2L, "UIButton"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            if (scrollBoundary) {
                NativelyCommand.SetProperty(1L, "contentHeight", NativelyValue.DoubleValue(200.0))
            } else null,
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.RegisterEvent(2L, "onPressed"),
            NativelyCommand.RegisterEvent(3L, "onPressed"),
        ))))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val boundary = stageHost.registry[1L]!!
        val owner = (boundary as? NativelyScrollView)?.contentContainer ?: boundary as android.view.ViewGroup
        val old = stageHost.registry[2L]!!
        val sibling = stageHost.registry[3L]!!
        val epoch = stageHost.navigationEpoch
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = epoch, candidateRootId = 0L)))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationStageBatch(
            1L, emptyList(), candidateRootId = 0L, epoch = epoch)))

        val removeOld = listOf(
            NativelyCommand.UnregisterEvent(2L, "onPressed"),
            NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.RemoveChild(1L, 2L),
            NativelyCommand.DeleteNode(2L),
        )
        val createEntry = listOf(
            NativelyCommand.CreateNode(4L, "UIView"),
            NativelyCommand.CreateNode(5L, "UIButton"),
            NativelyCommand.SetFrame(4L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.SetFrame(5L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.RegisterEvent(5L, "onPressed"),
        )
        val nestEntry = listOf(NativelyCommand.InsertChild(4L, 5L, 0))
        fun insertEntry(index: Int) = listOf(NativelyCommand.InsertChild(1L, 4L, index))
        fun publish(mutations: List<NativelyCommand>) =
            stageHost.applyMutations(publicationPublishBatch(mutations, 0L, epoch))
        fun assertUnchanged(name: String) {
            assertSame(name, owner, old.parent)
            assertSame(name, owner, sibling.parent)
            assertNull(name, stageHost.registry[4L])
            assertNull(name, stageHost.registry[5L])
        }

        if (!scrollBoundary) {
            assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH,
                publish(removeOld + createEntry + nestEntry + insertEntry(1)))
            assertUnchanged("non-scroll boundary")
            return
        }

        val negatives = listOf(
            Triple("leading entry", removeOld + createEntry + nestEntry + insertEntry(0),
                NativelyWireError.PUBLICATION_SCOPE_MISMATCH),
            Triple("entry beyond trailing slot", removeOld + createEntry + nestEntry + insertEntry(2),
                NativelyWireError.PUBLICATION_SCOPE_MISMATCH),
            Triple("unattached entry", removeOld + createEntry + insertEntry(1),
                NativelyWireError.INVALID_PUBLICATION),
            Triple("navigation event", removeOld + createEntry + nestEntry +
                listOf(NativelyCommand.RegisterEvent(4L, "navigation")) + insertEntry(1),
                NativelyWireError.PUBLICATION_SCOPE_MISMATCH),
            Triple("entry before removal", createEntry + nestEntry + insertEntry(2) + removeOld,
                NativelyWireError.PUBLICATION_SCOPE_MISMATCH),
            Triple("retained exit", removeOld + listOf(NativelyCommand.RemoveChild(1L, 3L)) +
                createEntry + nestEntry + insertEntry(0), NativelyWireError.PUBLICATION_SCOPE_MISMATCH),
            Triple("retained reorder", removeOld + createEntry + nestEntry + insertEntry(1) +
                listOf(NativelyCommand.MoveChild(1L, 3L, 1)), NativelyWireError.INVALID_PUBLICATION),
        )
        for ((name, mutations, expected) in negatives) {
            assertEquals(name, expected, publish(mutations))
            assertUnchanged(name)
        }

        assertEquals(NativelyWireError.OK, publish(removeOld + createEntry + nestEntry + insertEntry(1)))
        val entry = stageHost.registry[4L]!!
        val entryButton = stageHost.registry[5L]!!
        // The deleted button may be recycled as the entry's button.
        assertNull(stageHost.registry[2L])
        assertEquals(2, owner.childCount)
        assertSame(sibling, owner.getChildAt(0))
        assertSame(entry, owner.getChildAt(1))
        assertSame(entry, entryButton.parent)
        assertEquals(0f, sibling.y, 0.01f)
        assertEquals(100f * activity.resources.displayMetrics.density, entry.y, 0.01f)
        assertTrue(sibling.hasOnClickListeners())
        assertTrue(entryButton.hasOnClickListeners())
        assertEquals(setOf(3L, 5L), stageHost.registeredEvents.map { it.nodeId }.toSet())
    }

    @Test
    fun noSlotPublicationPreservesPressedButtonAndEditorFocus() {
        for (type in listOf("UIButton", "UITextField")) {
            val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
                .setup().visible().get()
            val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
            val root = NativelyViewGroup(activity)
            stageHost.rootView = root
            activity.setContentView(root)
            assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(listOf(
                NativelyCommand.CreateNode(1L, "UIView"),
                NativelyCommand.CreateNode(2L, type),
                NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 100.0),
                NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
                NativelyCommand.InsertChild(1L, 2L, 0),
            ))))
            assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
            val old = stageHost.registry.getValue(2L)
            old.isFocusableInTouchMode = true
            assertTrue(old.requestFocus())
            if (type == "UIButton") old.isPressed = true

            assertEquals(NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE,
                stageHost.applyMutations(publicationOpenBatch(
                    epoch = stageHost.navigationEpoch, candidateRootId = 0L)))
            assertTrue(old.hasFocus())
            assertTrue(old.isFocusable)
            assertEquals(type == "UIButton", old.isPressed)
            assertSame(old, (stageHost.registry.getValue(1L) as NativelyViewGroup).getChildAt(0))
            stageHost.reset()
        }
    }

    @Test
    fun zeroOldPublicationStagesAndInsertsWithoutAnOldView() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        activity.setContentView(root)

        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(3L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 3L, 0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val boundary = stageHost.registry[1L] as NativelyViewGroup
        val sibling = stageHost.registry[3L]!!
        val exact = View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        boundary.measure(exact, exact)
        boundary.layout(0, 0, 200, 200)

        val events = mutableListOf<Pair<Int, Int>>()
        stageHost.eventDispatcher = { _, type, payload ->
            if (type == "publication" && payload != null) {
                events.add(publicationEventTagAndPhase(payload))
            }
        }
        val epoch = stageHost.navigationEpoch
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = epoch, oldRootId = 0L, candidateRootId = 4L)))
        assertSame(sibling, boundary.getChildAt(0))

        val stageMutations = listOf(
            NativelyCommand.CreateNode(4L, "UIView"),
            NativelyCommand.SetFrame(4L, 0.0, 100.0, 200.0, 100.0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationStageBatch(
            1L, stageMutations, candidateRootId = 4L, epoch = epoch)))
        val candidate = stageHost.registry[4L]!!
        assertSame(sibling, boundary.getChildAt(0))
        assertFalse(candidate.parent === boundary)
        boundary.measure(exact, exact)
        boundary.layout(0, 0, 200, 200)
        candidate.viewTreeObserver.dispatchOnPreDraw()
        assertTrue(events.contains(1 to 2))

        val publish = publicationPublishBatch(listOf(
            NativelyCommand.CreateNode(4L, "UIView"),
            NativelyCommand.SetFrame(4L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 4L, 1),
        ), 4L, epoch)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publish))
        assertSame(sibling, boundary.getChildAt(0))
        assertSame(candidate, boundary.getChildAt(1))
        assertTrue(events.contains(2 to 4))
        publish.rewind()
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publish))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationRecoveryBatch(
            action = 5, candidateRootId = 4L, epoch = epoch)))
        assertTrue(events.contains(5 to 4))
    }

    @Test
    fun publicationAbortStatusReplayAndSuccessorKeepPublishedBaseline() {
        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(1L))
        val old = host.registry[2L]
        val boundary = host.registry[1L] as NativelyViewGroup
        val events = mutableListOf<Pair<Int, Int>>()
        var dropNextTerminal = false
        host.eventDispatcher = { id, type, payload ->
            if (id == 1L && type == "publication" && payload != null) {
                val event = publicationEventTagAndPhase(payload)
                if (dropNextTerminal && event.first == 3) {
                    dropNextTerminal = false
                } else {
                    events.add(event)
                }
            }
        }

        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch()))
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 5)))
        assertEquals(listOf(5 to 0), events)

        events.clear()
        dropNextTerminal = true
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 4, reason = 1)))
        assertTrue(events.isEmpty())
        assertSame(old, boundary.getChildAt(0))

        events.clear()
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 5)))
        assertEquals(listOf(5 to 6, 3 to 6), events)
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 4, reason = 1)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            host.applyMutations(publicationRecoveryBatch(action = 4, reason = 0)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            host.applyMutations(publicationStageBatch(1L, emptyList())))

        events.clear()
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 5,
                publicationId = 99L, candidateRootId = 99L)))
        assertEquals(listOf(5 to 8), events)

        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch(
            publicationId = 2L, generation = 0L, candidateRootId = 30L)))
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 4,
                publicationId = 2L, candidateRootId = 30L)))
        events.clear()
        assertEquals(NativelyWireError.OK,
            host.applyMutations(publicationRecoveryBatch(action = 5,
                publicationId = 2L, candidateRootId = 30L)))
        assertEquals(listOf(5 to 5, 3 to 5), events)
        assertEquals(NativelyWireError.PUBLICATION_BASELINE_MISMATCH,
            host.applyMutations(publicationOpenBatch(
                publicationId = 3L, generation = 1L, candidateRootId = 31L)))
        assertEquals(NativelyWireError.PUBLICATION_STALE_EPOCH,
            host.applyMutations(publicationRecoveryBatch(action = 5,
                epoch = host.navigationEpoch + 1)))
        assertSame(old, boundary.getChildAt(0))
        host.reset()
        assertEquals(NativelyWireError.PUBLICATION_STALE_EPOCH,
            host.applyMutations(publicationRecoveryBatch(action = 5,
                epoch = host.navigationEpoch - 1)))
    }

    @Test
    fun publicationStatusRecordsRealPreHandoffCandidateLossAsFault() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity },
            mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        stageHost.density = 2.0f
        activity.setContentView(root)

        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val old = stageHost.registry[2L]
        val boundary = stageHost.registry[1L] as NativelyViewGroup
        val events = mutableListOf<Pair<Int, Int>>()
        var dropNextFault = true
        stageHost.eventDispatcher = { id, type, payload ->
            if (id == 1L && type == "publication" && payload != null) {
                val event = publicationEventTagAndPhase(payload)
                if (dropNextFault && event.first == 4) {
                    dropNextFault = false
                } else {
                    events.add(event)
                }
            }
        }

        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationOpenBatch(epoch = stageHost.navigationEpoch)))
        val stage = listOf(
            NativelyCommand.CreateNode(20L, "UIView"),
            NativelyCommand.SetFrame(20L, 0.0, 0.0, 200.0, 100.0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationStageBatch(1L, stage, epoch = stageHost.navigationEpoch)))
        val candidate = stageHost.registry[20L]!!
        (candidate.parent as android.view.ViewGroup).removeView(candidate)

        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationRecoveryBatch(action = 5, epoch = stageHost.navigationEpoch)))
        assertEquals(listOf(5 to 7), events)
        assertFalse(dropNextFault)
        assertSame(old, boundary.getChildAt(0))
        assertEquals(NativelyWireError.INVALID_PUBLICATION, stageHost.applyMutations(
            publicationStageBatch(2L, emptyList(), epoch = stageHost.navigationEpoch)))
        events.clear()
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationRecoveryBatch(action = 5, epoch = stageHost.navigationEpoch)))
        assertEquals(listOf(5 to 7, 4 to 7), events)
        stageHost.reset()
    }

    @Test
    fun publicationAbortLeavesIndependentSiblingRequestOpen() {
        val initial = listOf(
            NativelyCommand.CreateNode(10L, "UIView"),
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.CreateNode(4L, "UIView"),
            NativelyCommand.CreateNode(5L, "UIView"),
            NativelyCommand.SetFrame(10L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(4L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.SetFrame(5L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(10L, 1L, 0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(10L, 4L, 1),
            NativelyCommand.InsertChild(4L, 5L, 0),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(10L))

        val events = mutableListOf<Triple<Long, Int, Int>>()
        host.eventDispatcher = { id, type, payload ->
            if (type == "publication" && payload != null) {
                val (tag, phase) = publicationEventTagAndPhase(payload)
                events.add(Triple(id, tag, phase))
            }
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch()))
        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch(
            boundaryId = 4L, oldRootId = 5L, candidateRootId = 40L)))
        assertEquals(NativelyWireError.OK, host.applyMutations(publicationRecoveryBatch(
            action = 4, reason = 1)))
        assertEquals(NativelyWireError.OK, host.applyMutations(publicationRecoveryBatch(
            action = 5, boundaryId = 4L, candidateRootId = 40L)))
        assertEquals(Triple(4L, 5, 0), events.last())
        assertSame(host.registry[5L], (host.registry[4L] as NativelyViewGroup).getChildAt(0))
    }

    @Test
    fun publicationAncestorAbortInvalidatesStagedDependent() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible().get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity },
            mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        stageHost.density = 2.0f
        activity.setContentView(root)

        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationOpenBatch(epoch = stageHost.navigationEpoch)))

        val nested = listOf(
            NativelyCommand.CreateNode(20L, "UIView"),
            NativelyCommand.CreateNode(21L, "UIView"),
            NativelyCommand.CreateNode(22L, "UIView"),
            NativelyCommand.SetFrame(20L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(21L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(22L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(20L, 21L, 0),
            NativelyCommand.InsertChild(21L, 22L, 0),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(
            publicationStageBatch(1L, nested, epoch = stageHost.navigationEpoch)))
        val events = mutableListOf<Triple<Long, Int, Int>>()
        stageHost.eventDispatcher = { id, type, payload ->
            if (type == "publication" && payload != null) {
                val (tag, phase) = publicationEventTagAndPhase(payload)
                events.add(Triple(id, tag, phase))
            }
        }
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = stageHost.navigationEpoch, boundaryId = 21L,
            oldRootId = 22L, candidateRootId = 23L)))
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationRecoveryBatch(
            action = 4, reason = 0, epoch = stageHost.navigationEpoch)))
        assertTrue(events.contains(Triple(21L, 3, 6)))
        events.clear()
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationRecoveryBatch(
            action = 5, boundaryId = 21L, candidateRootId = 23L,
            epoch = stageHost.navigationEpoch)))
        assertEquals(listOf(Triple(21L, 5, 6), Triple(21L, 3, 6)), events)
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(1L, emptyList(),
                boundaryId = 21L, candidateRootId = 23L,
                epoch = stageHost.navigationEpoch)))
        stageHost.reset()
    }

    @Test
    fun publicationStageKeepsRealCandidateInertAndSiblingLive() {
        val controller = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java)
            .setup().visible()
        val activity = controller.get()
        val stageHost = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val root = NativelyViewGroup(activity)
        stageHost.rootView = root
        stageHost.density = 2.0f
        activity.setContentView(root)
        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.RegisterEvent(3L, "onTap"),
        )
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, stageHost.mountContentRoot(1L))
        val boundary = stageHost.registry[1L] as NativelyViewGroup
        val old = stageHost.registry[2L]!!
        val b = stageHost.registry[3L] as Button
        val exact = View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY)
        boundary.measure(exact, exact)
        boundary.layout(0, 0, 400, 400)
        assertEquals(NativelyWireError.OK, stageHost.applyMutations(publicationOpenBatch(
            epoch = stageHost.navigationEpoch)))

        val invalidParentage = listOf(
            NativelyCommand.CreateNode(20L, "UIView"),
            NativelyCommand.CreateNode(22L, "UIView"),
            NativelyCommand.SetFrame(20L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.InsertChild(22L, 20L, 0),
        )
        assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH,
            stageHost.applyMutations(publicationStageBatch(1L, invalidParentage,
                epoch = stageHost.navigationEpoch)))
        assertFalse(stageHost.registry.containsKey(20L))
        assertFalse(stageHost.registry.containsKey(22L))
        assertEquals(2, boundary.childCount)
        assertSame(old, boundary.getChildAt(0))
        assertSame(b, boundary.getChildAt(1))

        val invalidFrame = listOf(
            NativelyCommand.CreateNode(20L, "UIView"),
            NativelyCommand.CreateNode(22L, "UIView"),
            NativelyCommand.SetFrame(20L, 0.0, 0.0, Double.NaN, 100.0),
        )
        assertEquals(NativelyWireError.INVALID_GEOMETRY,
            stageHost.applyMutations(publicationStageBatch(1L, invalidFrame,
                epoch = stageHost.navigationEpoch)))
        assertFalse(stageHost.registry.containsKey(20L))
        assertFalse(stageHost.registry.containsKey(22L))
        assertEquals(2, boundary.childCount)

        val stage = listOf(
            NativelyCommand.CreateNode(20L, "UIView"),
            NativelyCommand.CreateNode(21L, "UIButton"),
            NativelyCommand.SetFrame(20L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(21L, 0.0, 0.0, 100.0, 50.0),
            NativelyCommand.InsertChild(20L, 21L, 0),
            NativelyCommand.RegisterEvent(21L, "onTap"),
        )
        fun apply(revision: Long, commands: List<NativelyCommand> = stage,
                  publicationId: Long = 1L) = stageHost.applyMutations(
            publicationStageBatch(revision, commands, publicationId,
                epoch = stageHost.navigationEpoch))
        assertEquals(NativelyWireError.OK, apply(1L))
        val candidate = stageHost.registry[20L] as NativelyViewGroup
        val candidateButton = stageHost.registry[21L] as Button
        assertSame(old, boundary.getChildAt(0))
        assertSame(b, boundary.getChildAt(2))
        assertEquals(View.VISIBLE, old.visibility)
        assertEquals(View.INVISIBLE, (candidate.parent as View).visibility)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
            (candidate.parent as View).importantForAccessibility)
        assertEquals(android.view.ViewGroup.FOCUS_BLOCK_DESCENDANTS,
            (candidate.parent as android.view.ViewGroup).descendantFocusability)
        assertEquals(400, candidate.layoutParams.width)
        assertEquals(200, candidate.layoutParams.height)
        assertFalse(candidateButton.requestFocus())
        val events = mutableListOf<Pair<Long, String>>()
        stageHost.eventDispatcher = { id, type, _ -> events.add(id to type) }
        candidateButton.performClick()
        assertEquals(0, stageHost.triggerEvent(21L, "onTap"))
        assertFalse(events.contains(21L to "onTap"))
        b.performClick()
        assertTrue(events.contains(3L to "onTap"))
        assertEquals(NativelyWireError.OK, apply(1L))
        assertSame(candidate, stageHost.registry[20L])
        assertEquals(NativelyWireError.INVALID_PUBLICATION, apply(1L, emptyList()))
        assertEquals(NativelyWireError.INVALID_PUBLICATION, apply(3L, emptyList()))
        assertEquals(NativelyWireError.INVALID_PUBLICATION, apply(2L, emptyList(), 2L))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(2L, emptyList(),
                candidateRootId = 22L, epoch = stageHost.navigationEpoch)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(2L, emptyList(),
                boundaryId = 2L, epoch = stageHost.navigationEpoch)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(2L, emptyList(),
                generation = 1L, epoch = stageHost.navigationEpoch)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(1L, stage,
                required = listOf(NativelyCommand.PublicationRequiredPresentation(
                    20L, 1L, 21L, 1L)), epoch = stageHost.navigationEpoch)))
        assertEquals(NativelyWireError.PUBLICATION_STALE_EPOCH,
            stageHost.applyMutations(publicationStageBatch(2L, emptyList(),
                epoch = stageHost.navigationEpoch + 1)))
        assertEquals(NativelyWireError.OK, apply(2L, emptyList()))
        assertSame(candidate, stageHost.registry[20L])
        assertEquals(NativelyWireError.OK, apply(2L, emptyList()))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(publicationStageBatch(2L, listOf(
                NativelyCommand.SetProperty(21L, "text", NativelyValue.StringValue("changed"))),
                epoch = stageHost.navigationEpoch)))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            stageHost.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(21L, "text", NativelyValue.StringValue("published"))))))
        assertSame(old, boundary.getChildAt(0))

        controller.pause().saveInstanceState(android.os.Bundle())
        assertTrue(activity.supportFragmentManager.isStateSaved)
        assertEquals(NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE, apply(3L, emptyList()))
        val publishWhileSaved = ByteBuffer.allocate(78).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(1)
            putInt(62)
            put(0x0d)
            put(3)
            putInt(56)
            putLong(stageHost.navigationEpoch)
            putLong(1L)
            putLong(1L)
            putLong(0L)
            putLong(20L)
            putLong(2L)
            putInt(0)
            putInt(0)
            flip()
        }
        assertEquals(NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE,
            stageHost.applyMutations(publishWhileSaved))
        assertSame(candidate, stageHost.registry[20L])
        assertEquals(View.VISIBLE, old.visibility)
        b.performClick()
        assertTrue(events.contains(3L to "onTap"))
        stageHost.reset()
        publishWhileSaved.rewind()
        assertEquals(NativelyWireError.PUBLICATION_STALE_EPOCH,
            stageHost.applyMutations(publishWhileSaved))
    }

    @Test
    fun publicationOpenKeepsOldProjectionVisibleAndLocallyInert() {
        val events = mutableListOf<Pair<Long, String>>()
        host.eventDispatcher = { id, type, _ -> events.add(id to type) }
        val initial = listOf(
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.CreateNode(2L, "UIView"),
            NativelyCommand.CreateNode(3L, "UIButton"),
            NativelyCommand.CreateNode(4L, "UIButton"),
            NativelyCommand.CreateNode(5L, "UIScrollView"),
            NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 200.0),
            NativelyCommand.SetFrame(2L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetFrame(3L, 0.0, 100.0, 200.0, 100.0),
            NativelyCommand.SetFrame(4L, 0.0, 0.0, 200.0, 50.0),
            NativelyCommand.SetFrame(5L, 0.0, 50.0, 200.0, 50.0),
            NativelyCommand.InsertChild(1L, 2L, 0),
            NativelyCommand.InsertChild(1L, 3L, 1),
            NativelyCommand.InsertChild(2L, 4L, 0),
            NativelyCommand.InsertChild(2L, 5L, 1),
            NativelyCommand.RegisterEvent(3L, "onTap"),
            NativelyCommand.RegisterEvent(4L, "onTap"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(1L))

        val boundary = host.registry[1L] as NativelyViewGroup
        val old = host.registry[2L] as NativelyViewGroup
        val b = host.registry[3L] as Button
        val oldButton = host.registry[4L] as Button
        val oldScroll = host.registry[5L] as NativelyScrollView
        val oldFrame = old.layoutParams as NativelyViewGroup.LayoutParams
        val publishedFrame = listOf(oldFrame.x, oldFrame.y, oldFrame.width, oldFrame.height)
        val exact = View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY)
        boundary.measure(exact, exact)
        boundary.layout(0, 0, 400, 400)
        var acceptedTouches = 0
        oldButton.setOnTouchListener { _, _ -> acceptedTouches++; true }
        val acceptedDown = MotionEvent.obtain(0L, 0L, MotionEvent.ACTION_DOWN, 20f, 20f, 0)
        assertTrue(boundary.dispatchTouchEvent(acceptedDown))
        acceptedDown.recycle()

        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch()))
        val acceptedUp = MotionEvent.obtain(0L, 10L, MotionEvent.ACTION_UP, 20f, 20f, 0)
        assertTrue(boundary.dispatchTouchEvent(acceptedUp))
        acceptedUp.recycle()
        assertTrue(acceptedTouches >= 2)
        assertSame(old, boundary.getChildAt(0))
        assertSame(b, boundary.getChildAt(1))
        assertEquals(View.VISIBLE, old.visibility)
        assertEquals(publishedFrame, listOf(oldFrame.x, oldFrame.y, oldFrame.width, oldFrame.height))
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
            old.importantForAccessibility)
        assertEquals(android.view.ViewGroup.FOCUS_BLOCK_DESCENDANTS, old.descendantFocusability)

        assertTrue(oldButton.performClick())
        assertFalse(events.contains(4L to "onTap"))
        oldButton.performAccessibilityAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK, null)
        assertFalse(events.contains(4L to "onTap"))
        assertEquals(0, host.triggerEvent(4L, "onTap"))
        assertFalse(oldButton.requestFocus())
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(4L, "text", NativelyValue.StringValue("stale edit"))
            ))))
        assertTrue(b.performClick())
        assertTrue(events.contains(3L to "onTap"))

        var oldTouches = 0
        var oldScrollTouches = 0
        var bTouches = 0
        oldButton.setOnTouchListener { _, _ -> oldTouches++; true }
        oldScroll.setOnTouchListener { _, _ -> oldScrollTouches++; true }
        b.setOnTouchListener { _, _ -> bTouches++; true }
        fun touch(y: Float, move: Boolean = false) {
            val down = MotionEvent.obtain(0L, 0L, MotionEvent.ACTION_DOWN, 20f, y, 0)
            val dragged = MotionEvent.obtain(0L, 5L, MotionEvent.ACTION_MOVE, 20f, y - 15f, 0)
            val up = MotionEvent.obtain(0L, 10L, MotionEvent.ACTION_UP, 20f, y, 0)
            assertTrue(boundary.dispatchTouchEvent(down))
            if (move) assertTrue(boundary.dispatchTouchEvent(dragged))
            assertTrue(boundary.dispatchTouchEvent(up))
            down.recycle()
            dragged.recycle()
            up.recycle()
        }
        touch(20f)
        touch(120f, move = true)
        touch(250f)
        assertEquals(0, oldTouches)
        assertEquals(0, oldScrollTouches)
        assertTrue(bTouches > 0)

        assertEquals(NativelyWireError.OK, host.applyMutations(publicationOpenBatch()))
        assertEquals(NativelyWireError.INVALID_PUBLICATION,
            host.applyMutations(publicationOpenBatch(candidateRootId = 21L)))
        assertEquals(NativelyWireError.PUBLICATION_STALE_EPOCH,
            host.applyMutations(publicationOpenBatch(epoch = host.navigationEpoch + 1)))
        assertSame(old, boundary.getChildAt(0))
        assertSame(b, boundary.getChildAt(1))

        host.reset()
    }

    @Test
    fun unavailableNavigationRejectsWholeBatchBeforeCreatingNodes() {
        val creation = buildBatch(listOf(NativelyCommand.CreateNode(987L, "UIView")))
        val ordinary = ByteArray(creation.remaining() - 16)
        creation.position(16)
        creation.get(ordinary)
        val navigation = ByteBuffer.allocate(38).order(ByteOrder.LITTLE_ENDIAN)
            .put(0x0c).put(3).putInt(32)
            .putLong(1).putLong(2).putLong(3).putLong(0).array()
        val batch = ByteBuffer.allocate(16 + ordinary.size + navigation.size)
            .order(ByteOrder.LITTLE_ENDIAN)
            .putInt(0x5654414E).putInt(NativelyWireDecoder.ABI_VERSION).putInt(2)
            .putInt(ordinary.size + navigation.size).put(ordinary).put(navigation)
        batch.flip()
        assertEquals(NativelyWireError.NAVIGATION_UNAVAILABLE, host.applyMutations(batch))
        assertNull(host.registry[987L])
    }

    @Test
    fun formatterCorrectionPreservesEditableAndInputConnection() {
        host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(960L, "UITextField"),
            NativelyCommand.SetProperty(960L, "text", NativelyValue.StringValue("12a34")),
        )))
        val editor = host.registry[960L] as NativelyEditText
        val editable = editor.editableText
        val connection = editor.onCreateInputConnection(EditorInfo())!!
        editor.setSelection(3)
        host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(960L, "text", NativelyValue.StringValue("1234")),
            NativelyCommand.SetProperty(960L, "selectionBase", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(960L, "selectionExtent", NativelyValue.IntValue(2)),
        )))
        assertSame(editable, editor.editableText)
        assertEquals(2, editor.selectionStart)
        assertTrue(connection.commitText("5", 1))
        assertEquals("12534", editor.text.toString())
        assertEquals(3, editor.selectionStart)
    }

    @Test
    fun textOnlyCorrectionRetainsObservedNativeRanges() {
        host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(961L, "UITextField"),
            NativelyCommand.SetProperty(961L, "text", NativelyValue.StringValue("abcd")),
            NativelyCommand.SetProperty(961L, "selectionBase", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(961L, "selectionExtent", NativelyValue.IntValue(0)),
        )))
        val editor = host.registry[961L] as NativelyEditText
        editor.setSelection(2)
        host.dispatchTextEdit(961L, editor)
        host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(961L, "text", NativelyValue.StringValue("ABCD")),
        )))
        assertEquals(2, editor.selectionStart)
        assertEquals(2, editor.selectionEnd)
    }

    @Test
    fun themeRootV3LeavesRouteV2AndDisposesObservers() {
        val sample = NativelyEnvironmentSnapshot(400.0, 800.0, 2.0,
            platformBrightness = 1, highContrast = true, disableAnimations = true,
            appearanceAvailability = 7)
        val route = sample.encode()
        val root = sample.encodeRoot()
        assertEquals(176, route.size)
        assertEquals(192, root.size)
        assertEquals(2, ByteBuffer.wrap(route).order(ByteOrder.LITTLE_ENDIAN).getInt(4))
        assertEquals(3, ByteBuffer.wrap(root).order(ByteOrder.LITTLE_ENDIAN).getInt(4))
        assertTrue(route.copyOfRange(8, 176).contentEquals(root.copyOfRange(8, 176)))
        assertTrue(root.copyOfRange(176, 192).contentEquals(byteArrayOf(
            1, 0, 0, 0, 3, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0)))

        fun observer(): Any? = host.javaClass.getDeclaredField("motionObserver").apply {
            isAccessible = true
        }.get(host)
        host.sampleEnvironment()
        val first = observer()
        assertNotNull(first)
        host.sampleEnvironment()
        assertSame(first, observer())
        host.reset()
        assertNull(observer())
        host.sampleEnvironment()
        assertNotNull(observer())
        assertFalse(first === observer())
        host.rootView = null
        assertNull(observer())
    }

    @Test
    fun paragraphRefreshesNativeDefaultColorAndPreservesExplicitColor() {
        val implicitId = 21L
        val explicitId = 22L
        val nativeLabelId = 23L
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(implicitId, "NativeParagraph"),
            NativelyCommand.CreateNode(explicitId, "NativeParagraph"),
            NativelyCommand.CreateNode(nativeLabelId, "UILabel"),
            NativelyCommand.SetProperty(
                explicitId, "textColor", NativelyValue.ColorValue(0xffff00ffL),
            ),
        ))))
        val implicit = host.registry.getValue(implicitId) as NativelyParagraph
        val explicit = host.registry.getValue(explicitId) as NativelyParagraph
        val nativeLabel = host.registry.getValue(nativeLabelId) as TextView
        rootContainer.layout(0, 0, 400, 800)
        host.updateEnvironment()

        // Simulate a retained paint child whose colour still reflects the old appearance.
        implicit.textView.setTextColor(Color.MAGENTA)
        context.resources.configuration.uiMode = android.content.res.Configuration.UI_MODE_NIGHT_YES
        assertTrue(host.updateEnvironment())

        assertSame(implicit, host.registry[implicitId])
        assertNotEquals(Color.MAGENTA, nativeLabel.currentTextColor)
        assertEquals(nativeLabel.currentTextColor, implicit.textView.currentTextColor)
        assertEquals(Color.MAGENTA, explicit.textView.currentTextColor)
    }

    @Test
    @Config(sdk = [24])
    fun themeApi24UsesDocumentedMotionFallbackAndUnavailableContrast() {
        android.provider.Settings.Global.putFloat(context.contentResolver,
            android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        val configuration = context.resources.configuration
        configuration.uiMode = android.content.res.Configuration.UI_MODE_NIGHT_YES
        val snapshot = host.sampleEnvironment()
        assertEquals(0, snapshot.platformBrightness)
        assertFalse(snapshot.highContrast)
        assertTrue(snapshot.disableAnimations)
        assertEquals(5, snapshot.appearanceAvailability)
        host.reset()
        host.rootView = null
    }

    private fun appBarItem(id: Long, label: String): List<NativelyCommand> = listOf(
        NativelyCommand.CreateNode(id, "AppBarIconButton"),
        NativelyCommand.SetProperty(id, "buttonIconTag", NativelyValue.IntValue(2L)),
        NativelyCommand.SetProperty(id, "buttonIconSelector", NativelyValue.StringValue("")),
        NativelyCommand.SetProperty(id, "buttonIconCodePoint", NativelyValue.IntValue(0L)),
        NativelyCommand.SetProperty(id, "buttonIconFontWeight", NativelyValue.IntValue(0L)),
        NativelyCommand.SetProperty(id, "buttonIconSize", NativelyValue.DoubleValue(0.0)),
        NativelyCommand.SetProperty(id, "buttonIconMirror", NativelyValue.BoolValue(false)),
        NativelyCommand.SetProperty(id, "textDirection", NativelyValue.IntValue(1L)),
        NativelyCommand.SetProperty(id, "enabled", NativelyValue.BoolValue(true)),
        NativelyCommand.SetProperty(id, "buttonSelected", NativelyValue.BoolValue(false)),
        NativelyCommand.SetProperty(id, "semanticsLabel", NativelyValue.StringValue(label)),
        NativelyCommand.RegisterEvent(id, "onPressed")
    )

    private fun mountAppBar(): androidx.appcompat.widget.Toolbar {
        val commands = listOf(NativelyCommand.CreateNode(980L, "AppBar"),
            NativelyCommand.SetFrame(980L, 0.0, 0.0, 320.0, 56.0)) +
            appBarItem(981L, "Save") + appBarItem(982L, "Share") + appBarItem(983L, "Close") +
            listOf(NativelyCommand.InsertChild(980L, 981L, 0),
                NativelyCommand.InsertChild(980L, 982L, 1), NativelyCommand.InsertChild(980L, 983L, 2))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        return (host.registry.getValue(980L) as NativelyAppBar).toolbar
    }

    @Test
    fun hostedButtonsShareConstructionRetainControlsAndRouteOnlyOneActivation() {
        fun properties(variant: Int): Map<String, NativelyValue> {
            val values = configuredButtonProperties().toMutableMap()
            values["title"] = NativelyValue.StringValue(if (variant >= 3) "" else "Action $variant")
            values["semanticsLabel"] = NativelyValue.StringValue("Action $variant")
            values["buttonMappingVersion"] = NativelyValue.IntValue(3)
            values["buttonPaddingMode"] = NativelyValue.IntValue(0)
            for (edge in listOf("Left", "Top", "Right", "Bottom")) values["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
            values["buttonHostedControl"] = NativelyValue.IntValue(1)
            values["buttonHostedMinWidth"] = NativelyValue.DoubleValue(48.0)
            values["buttonHostedMinHeight"] = NativelyValue.DoubleValue(48.0)
            values["buttonFamily"] = NativelyValue.IntValue(if (variant >= 3) 2 else 1)
            values["buttonStyle"] = NativelyValue.IntValue(if (variant >= 3) (variant - 2).toLong() else 1)
            if (variant == 0) values["buttonHostedGeneric"] = NativelyValue.BoolValue(true)
            if (variant >= 2) values.putAll(mapOf(
                "buttonIconTag" to NativelyValue.IntValue(2),
                "buttonIconSelector" to NativelyValue.StringValue(""),
                "buttonIconCodePoint" to NativelyValue.IntValue(0),
                "buttonIconFontWeight" to NativelyValue.IntValue(0),
                "buttonIconSize" to NativelyValue.DoubleValue(0.0),
                "buttonIconGap" to NativelyValue.DoubleValue(4.0),
                "buttonIconPlacement" to NativelyValue.IntValue(0),
                "buttonIconMirror" to NativelyValue.BoolValue(false),
                "buttonSelected" to NativelyValue.BoolValue(false)))
            return values
        }
        val commands = mutableListOf<NativelyCommand>(NativelyCommand.CreateNode(980, "AppBar"),
            NativelyCommand.SetFrame(980, 0.0, 0.0, 1200.0, 56.0))
        for (variant in 0..6) {
            val id = 981L + variant
            commands += NativelyCommand.CreateNode(id, "AppBarIconButton")
            commands += properties(variant).map { NativelyCommand.SetProperty(id, it.key, it.value) }
            commands += NativelyCommand.RegisterEvent(id, "onPressed")
            commands += NativelyCommand.InsertChild(980, id, variant)
        }
        commands += NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(981))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val bar = (host.registry.getValue(980) as NativelyAppBar).toolbar
        val leading = (bar.parent as android.view.ViewGroup).let { row ->
            (0 until row.childCount).map(row::getChildAt).filterIsInstance<Button>().single()
        }
        val controls = listOf(leading) + (982L..987L).map { host.nativeItem(it)!!.actionView as Button }
        assertFalse(leading is com.google.android.material.button.MaterialButton)
        assertNull(bar.navigationIcon)
        assertEquals(6, bar.menu.size())
        for (id in 982L..987L) {
            val item = host.nativeItem(id) as androidx.appcompat.view.menu.MenuItemImpl
            assertTrue("Native presenter owns capacity and overflow", item.requestsActionButton())
            assertFalse(item.requiresActionButton())
        }
        for (control in controls) {
            if (control === leading) assertEquals(android.view.ViewGroup.LayoutParams.WRAP_CONTENT, control.layoutParams.width)
            else assertTrue(control.layoutParams.width >= 96)
            assertTrue(control.layoutParams.height >= 96)
            assertTrue(control.isEnabled)
        }
        var callback = "old"
        val events = mutableListOf<Pair<Long, String>>()
        host.eventDispatcher = { id, event, _ -> if (event == "onPressed") events += id to callback }
        controls.forEach { it.performClick() }
        assertEquals((981L..987L).map { it to "old" }, events)
        callback = "current"
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(982, "title", NativelyValue.StringValue("Updated")),
            NativelyCommand.SetProperty(983, "enabled", NativelyValue.BoolValue(false)),
            NativelyCommand.MoveChild(980, 987, 1)))))
        assertEquals("Updated", controls[1].text.toString())
        assertFalse(controls[2].isEnabled)
        controls[1].performClick()
        assertEquals(982L to "current", events.last())
        assertEquals(8, events.size)
        for (id in 982L..987L) assertSame(controls[(id - 981).toInt()], host.nativeItem(id)!!.actionView)
        // Every admitted constructor can move between actions and leading
        // without replacing its configured control.
        for (id in 981L..987L) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(id))))))
            val row = bar.parent as android.view.ViewGroup
            assertSame(controls[(id - 981).toInt()], row.getChildAt(0))
            assertSame(bar, row.getChildAt(1))
            assertNull(bar.navigationIcon)
            assertEquals(6, bar.menu.size())
            for (actionId in (981L..987L).filter { it != id }) {
                assertSame(controls[(actionId - 981).toInt()], host.nativeItem(actionId)!!.actionView)
            }
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(981))))))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(982, "buttonHostedMaxWidth", NativelyValue.DoubleValue(1.0))))))
        assertEquals("Updated", controls[1].text.toString())
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(987, "onPressed"), NativelyCommand.RemoveChild(980, 987),
            NativelyCommand.DeleteNode(987)))))
        assertEquals(5, bar.menu.size())
        assertNull(host.nativeItem(987))
    }

    @Test
    fun appBarPaintUpdatesKeepTheRetainedActionPressed() {
        val id = 981L
        val properties = configuredButtonProperties().toMutableMap().apply {
            this["title"] = NativelyValue.StringValue("")
            this["semanticsLabel"] = NativelyValue.StringValue("Notifications")
            this["buttonFamily"] = NativelyValue.IntValue(2)
            this["buttonStyle"] = NativelyValue.IntValue(4)
            this["buttonMappingVersion"] = NativelyValue.IntValue(3)
            this["buttonPaddingMode"] = NativelyValue.IntValue(0)
            for (edge in listOf("Left", "Top", "Right", "Bottom")) {
                this["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
            }
            this["buttonHostedControl"] = NativelyValue.IntValue(1)
            this["buttonHostedFixedWidth"] = NativelyValue.DoubleValue(58.0)
            this["buttonHostedFixedHeight"] = NativelyValue.DoubleValue(58.0)
            this["textColor"] = NativelyValue.ColorValue(0xffedf6ecL)
            this["buttonIconTag"] = NativelyValue.IntValue(2)
            this["buttonIconSelector"] = NativelyValue.StringValue("")
            this["buttonIconCodePoint"] = NativelyValue.IntValue(0)
            this["buttonIconFontWeight"] = NativelyValue.IntValue(0)
            this["buttonIconSize"] = NativelyValue.DoubleValue(25.0)
            this["buttonIconGap"] = NativelyValue.DoubleValue(0.0)
            this["buttonIconPlacement"] = NativelyValue.IntValue(0)
            this["buttonIconMirror"] = NativelyValue.BoolValue(false)
        }
        val commands = listOf(
            NativelyCommand.CreateNode(980L, "AppBar"),
            NativelyCommand.SetFrame(980L, 0.0, 0.0, 400.0, 64.0),
            NativelyCommand.CreateNode(id, "AppBarIconButton"),
        ) + properties.map { NativelyCommand.SetProperty(id, it.key, it.value) } +
            appBarItem(982L, "Neighbor") + listOf(
                NativelyCommand.RegisterEvent(id, "onPressed"),
                NativelyCommand.InsertChild(980L, id, 0),
                NativelyCommand.InsertChild(980L, 982L, 1),
            )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val toolbar = (host.registry.getValue(980L) as NativelyAppBar).toolbar
        toolbar.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(128, View.MeasureSpec.EXACTLY))
        toolbar.layout(0, 0, 800, 128)

        val item = host.nativeItem(id)!!
        val button = item.actionView as com.google.android.material.button.MaterialButton
        val background = button.background
        val ripple = button.rippleColor
        val placement = button.layoutParams
        assertTrue(button.parent is androidx.appcompat.widget.ActionMenuView)
        button.isPressed = true

        val overlay = 0x1aedf6ecL
        for (value in listOf(NativelyValue.ColorValue(overlay), NativelyValue.NullValue)) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(
                listOf(NativelyCommand.SetProperty(id, "buttonOverlay", value))
            )))
            assertTrue("The visible action still owns the in-progress press", button.isPressed)
            assertSame(item, host.nativeItem(id))
            assertSame(button, item.actionView)
            assertSame(background, button.background)
            assertSame(placement, button.layoutParams)
            assertEquals("Notifications", item.contentDescription)
            assertTrue(item.isEnabled)
            if (value is NativelyValue.ColorValue) {
                assertEquals(overlay.toInt(), button.rippleColor!!.defaultColor)
            } else {
                assertEquals(ripple?.defaultColor, button.rippleColor?.defaultColor)
            }
        }

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(id, "buttonHostedFixedWidth", NativelyValue.DoubleValue(56.0)),
        ))))
        assertSame(placement, button.layoutParams)
        toolbar.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(128, View.MeasureSpec.EXACTLY))
        toolbar.layout(0, 0, 800, 128)
        assertEquals(112, button.width)
        assertTrue(button.isPressed)

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(
            listOf(NativelyCommand.SetProperty(id, "enabled", NativelyValue.BoolValue(false)))
        )))
        assertFalse(item.isEnabled)
        assertFalse(button.isEnabled)
        assertFalse(button.isPressed)
    }

    @Test
    fun overflowRequiresCurrentPrimaryCallbackWithoutDisablingLongPressControl() {
        val values = configuredButtonProperties().toMutableMap().apply {
            this["title"] = NativelyValue.StringValue("Long press")
            this["buttonMappingVersion"] = NativelyValue.IntValue(3)
            this["buttonPaddingMode"] = NativelyValue.IntValue(0)
            for (edge in listOf("Left", "Top", "Right", "Bottom")) this["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
            this["buttonHostedControl"] = NativelyValue.IntValue(1)
            this["buttonHostedMinWidth"] = NativelyValue.DoubleValue(48.0)
            this["buttonHostedMinHeight"] = NativelyValue.DoubleValue(48.0)
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(
            listOf(NativelyCommand.CreateNode(980, "AppBar"),
                NativelyCommand.SetFrame(980, 0.0, 0.0, 320.0, 56.0),
                NativelyCommand.CreateNode(981, "AppBarIconButton")) +
                values.map { NativelyCommand.SetProperty(981, it.key, it.value) } +
                listOf(NativelyCommand.RegisterEvent(981, "onLongPress"), NativelyCommand.InsertChild(980, 981, 0)))))
        val bar = (host.registry.getValue(980) as NativelyAppBar).toolbar
        val item = host.nativeItem(981)!!
        val control = item.actionView as Button
        val events = mutableListOf<String>()
        var generation = "old"
        host.eventDispatcher = { _, event, _ -> events += "$event:$generation" }
        assertTrue(control.isEnabled)
        assertFalse(item.isEnabled)
        assertFalse(bar.menu.performIdentifierAction(item.itemId, 0))
        assertTrue(control.performLongClick())
        assertEquals(listOf("onLongPress:old"), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(NativelyCommand.RegisterEvent(981, "onPressed")))))
        assertSame(control, item.actionView)
        assertTrue(item.isEnabled)
        assertTrue(bar.menu.performIdentifierAction(item.itemId, 0))
        assertEquals("onPressed:old", events.last())
        generation = "current"
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(981, "onPressed"), NativelyCommand.RegisterEvent(981, "onPressed")))))
        assertTrue(bar.menu.performIdentifierAction(item.itemId, 0))
        assertEquals(listOf("onLongPress:old", "onPressed:old", "onPressed:current"), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(NativelyCommand.UnregisterEvent(981, "onPressed")))))
        assertFalse(item.isEnabled)
        assertTrue(control.isEnabled)
        assertFalse(bar.menu.performIdentifierAction(item.itemId, 0))
        assertTrue(control.performLongClick())
        assertEquals("onLongPress:current", events.last())
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.RegisterEvent(981, "onPressed"), NativelyCommand.SetProperty(981, "enabled", NativelyValue.BoolValue(false))))))
        assertFalse(item.isEnabled)
        assertFalse(control.isEnabled)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(981, "onPressed"), NativelyCommand.UnregisterEvent(981, "onLongPress"),
            NativelyCommand.RemoveChild(980, 981), NativelyCommand.DeleteNode(981)))))
        assertNull(host.nativeItem(981))
        assertEquals(0, bar.menu.size())
    }

    @Test
    fun crowdedToolbarFitsLeadingBesideNativeActionsInBothDirections() {
        val commands = mutableListOf<NativelyCommand>(NativelyCommand.CreateNode(980, "AppBar"),
            NativelyCommand.SetFrame(980, 0.0, 0.0, 320.0, 56.0))
        for (index in 0..5) {
            val id = 981L + index
            val values = configuredButtonProperties().toMutableMap().apply {
                this["title"] = NativelyValue.StringValue(if (index == 0) "Lead 1" else "Action $index")
                this["buttonMappingVersion"] = NativelyValue.IntValue(3)
                this["buttonPaddingMode"] = NativelyValue.IntValue(0)
                for (edge in listOf("Left", "Top", "Right", "Bottom")) this["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
                this["buttonHostedControl"] = NativelyValue.IntValue(1)
                this["buttonHostedMinWidth"] = NativelyValue.DoubleValue(48.0)
                this["buttonHostedMinHeight"] = NativelyValue.DoubleValue(48.0)
            }
            commands += NativelyCommand.CreateNode(id, "AppBarIconButton")
            commands += values.map { NativelyCommand.SetProperty(id, it.key, it.value) }
            commands += NativelyCommand.InsertChild(980, id, index)
        }
        commands += NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(981))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val appBar = host.registry.getValue(980) as NativelyAppBar
        val bar = appBar.toolbar
        val leading = (bar.parent as android.view.ViewGroup).let { row ->
            (0 until row.childCount).map(row::getChildAt).filterIsInstance<Button>().single()
        }
        for (direction in listOf(View.LAYOUT_DIRECTION_LTR, View.LAYOUT_DIRECTION_RTL)) {
            appBar.configure(0, "Chats", direction)
            appBar.measure(View.MeasureSpec.makeMeasureSpec(640, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(112, View.MeasureSpec.EXACTLY))
            appBar.layout(0, 0, 640, 112)
            val leadingBounds = android.graphics.Rect(leading.left, leading.top, leading.right, leading.bottom)
            assertTrue("Leading retains its 48 dp minimum hit width", leading.width >= 96)
            assertTrue(leading.left >= 0 && leading.right <= appBar.width)
            var visible = 0
            var overflow = 0
            for (index in 0 until bar.menu.size()) {
                val item = bar.menu.getItem(index) as androidx.appcompat.view.menu.MenuItemImpl
                if (!item.isActionButton) { overflow++; continue }
                visible++
                val control = item.actionView!!
                val bounds = android.graphics.Rect(0, 0, control.width, control.height)
                appBar.offsetDescendantRectToMyCoords(control, bounds)
                assertTrue("Action has a usable hit width", bounds.width() >= 96)
                assertTrue(bounds.left >= 0 && bounds.right <= appBar.width)
                assertFalse("Leading and action hit regions cannot overlap: $leadingBounds / $bounds",
                    android.graphics.Rect.intersects(leadingBounds, bounds))
            }
            assertTrue("Test exercises visible controls", visible > 0)
            assertTrue("Native presenter supplies overflow", overflow > 0)
        }
    }

    @Test
    fun appBarUnspecifiedTypographyKeepsNativeDefaultsAcrossUpdates() {
        val toolbar = mountAppBar()
        for (size in listOf(0L, 1L, 2L)) {
            fun update(extra: List<NativelyCommand> = emptyList()) {
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                    NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(size)),
                    NativelyCommand.SetProperty(980L, "appBarTitle.text", NativelyValue.StringValue("Native title"))
                ) + extra)))
                assertSame(toolbar, (host.registry.getValue(980L) as NativelyAppBar).toolbar)
            }
            fun fontSpans() = (toolbar.title as Spanned).getSpans(0, toolbar.title.length,
                android.text.style.MetricAffectingSpan::class.java)
            update()
            assertTrue("Unspecified font must keep the native theme, size=$size", fontSpans().isEmpty())
            update(listOf(NativelyCommand.SetProperty(980L, "appBarTitle.fontWeight", NativelyValue.IntValue(700))))
            assertEquals(1, fontSpans().size)
            assertTrue(fontSpans().none { it is AbsoluteSizeSpan })
            update(listOf(NativelyCommand.SetProperty(980L, "appBarTitle.fontWeight", NativelyValue.NullValue)))
            assertTrue("Clearing restores native typography", fontSpans().isEmpty())
        }
    }

    @Test
    fun expandedAppBarKeepsToolbarAndItemsAcrossSizeChanges() {
        val toolbar = mountAppBar()
        val item = host.nativeItem(982L)
        val leaf = host.registry.getValue(980L) as NativelyAppBar
        for ((size, height) in listOf(1L to 112.0, 2L to 120.0, 0L to 56.0)) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(size)),
                NativelyCommand.SetProperty(980L, "appBarTitle.text", NativelyValue.StringValue("Documents")),
                NativelyCommand.SetFrame(980L, 0.0, 0.0, 320.0, height)
            ))))
            assertSame(leaf, host.registry.getValue(980L))
            assertSame(toolbar, leaf.toolbar)
            assertSame(item, host.nativeItem(982L))
            assertEquals("Documents", toolbar.title.toString())
            assertEquals(size != 0L, (toolbar.parent as View).parent is com.google.android.material.appbar.CollapsingToolbarLayout)
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(3L))
        ))))
    }

    // An empty icon creates no native Toolbar navigation button to anchor a menu.
    private fun appBarMenuGlyph() = listOf<NativelyCommand>(
        NativelyCommand.SetProperty(981L, "buttonIconTag", NativelyValue.IntValue(1L)),
        NativelyCommand.SetProperty(981L, "buttonIconSelector", NativelyValue.StringValue("[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]")),
        NativelyCommand.SetProperty(981L, "buttonIconCodePoint", NativelyValue.IntValue(0xe047L)),
        NativelyCommand.SetProperty(981L, "buttonIconSize", NativelyValue.DoubleValue(24.0)),
        NativelyCommand.SetProperty(981L, "buttonIconFontWeight", NativelyValue.IntValue(400L)),
    )

    @Test
    fun appBarNavigationSlotKeepsTrailingItemsAndRoutesNativeClicks() {
        val bar = mountAppBar()
        val trailing = host.nativeItem(982L)
        val events = mutableListOf<Long>()
        host.eventDispatcher = { id, _, _ -> events.add(id) }
        val properties = appBarMenuGlyph() + listOf(
            NativelyCommand.SetProperty(980L, "appBarLeadingId", NativelyValue.IntValue(981L))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(properties)))
        assertEquals(2, bar.menu.size())
        assertSame(trailing, host.nativeItem(982L))
        assertNotNull(bar.navigationIcon)
        assertEquals("Save", bar.navigationContentDescription)
        fun navigationButton() = (0 until bar.childCount).map { bar.getChildAt(it) }
            .filterIsInstance<android.widget.ImageButton>().single { it.drawable === bar.navigationIcon }
        val button = navigationButton()
        fun layoutBar(direction: Int) {
            bar.layoutDirection = direction
            bar.measure(View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(56, View.MeasureSpec.EXACTLY))
            bar.layout(0, 0, 400, 56)
        }
        layoutBar(View.LAYOUT_DIRECTION_LTR)
        val left = button.left
        layoutBar(View.LAYOUT_DIRECTION_RTL)
        assertTrue(button.left > left)
        assertSame(button, navigationButton())
        layoutBar(View.LAYOUT_DIRECTION_LTR)
        button.performClick()
        assertEquals(listOf(981L), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(981L, "enabled", NativelyValue.BoolValue(false))
        ))))
        assertSame(button, navigationButton())
        assertFalse(button.isEnabled)
        button.performClick()
        assertEquals(listOf(981L), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarLeadingId", NativelyValue.NullValue),
            NativelyCommand.SetProperty(980L, "appBarImpliedUp", NativelyValue.BoolValue(true)),
            NativelyCommand.RegisterEvent(980L, "onPressed")
        ))))
        assertEquals(3, bar.menu.size())
        assertSame(trailing, host.nativeItem(982L))
        assertNotNull(bar.navigationIcon)
        assertEquals(bar.context.getString(androidx.appcompat.R.string.abc_action_bar_up_description), bar.navigationContentDescription)
        navigationButton().performClick()
        assertEquals(listOf(981L, 980L), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarImpliedUp", NativelyValue.BoolValue(false))
        ))))
        assertNull(bar.navigationIcon)
    }

    @Test
    fun appBarDefaultColoursFollowLiveNightModeAndKeepExplicitTint() {
        // Expected colours come from the fixed Material 3 Light/Dark themes,
        // not from the DayNight resolution under test.
        fun material(style: Int, attribute: Int) = com.google.android.material.color.MaterialColors.getColor(
            android.view.ContextThemeWrapper(context, style), attribute, 0)
        val light = com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar
        val dark = com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
        val onSurface = com.google.android.material.R.attr.colorOnSurface
        val onSurfaceVariant = com.google.android.material.R.attr.colorOnSurfaceVariant
        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        rootContainer.layout(0, 0, 800, 1600)
        host.rootView = rootContainer
        val bar = mountAppBar()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(982L, "textColor", NativelyValue.ColorValue(0xffcc0000L))))))
        val item = host.nativeItem(981L)!!
        val explicit = host.nativeItem(982L)!!

        assertEquals(material(light, onSurfaceVariant), item.iconTintList!!.defaultColor)
        assertEquals(0xffcc0000.toInt(), explicit.iconTintList!!.defaultColor)

        org.robolectric.RuntimeEnvironment.setQualifiers("night")
        host.updateEnvironment()
        assertSame(bar, (host.registry[980L] as NativelyAppBar).toolbar)
        assertSame(item, host.nativeItem(981L))
        assertEquals(material(dark, onSurfaceVariant), item.iconTintList!!.defaultColor)
        assertEquals(0xffcc0000.toInt(), explicit.iconTintList!!.defaultColor)
        bar.title = "Title"
        val titleView = (0 until bar.childCount).map { bar.getChildAt(it) }
            .filterIsInstance<TextView>().single { it.text.toString() == "Title" }
        assertEquals(material(dark, onSurface), titleView.currentTextColor)
        org.junit.Assert.assertNotEquals(material(light, onSurfaceVariant), material(dark, onSurfaceVariant))

        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        host.reset()
        host.rootView = null
    }

    @Test
    fun editorNativeColoursFollowNightModeWithoutChangingEditingState() {
        RuntimeEnvironment.setQualifiers("notnight")
        context = androidx.appcompat.view.ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        rootContainer.layout(0, 0, 800, 1600)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(991L, "UITextField"),
            NativelyCommand.SetProperty(991L, "text", NativelyValue.StringValue("retained")),
            NativelyCommand.SetProperty(991L, "placeholder", NativelyValue.StringValue("Hint"))
        ))))
        val editor = host.registry[991L] as NativelyEditText
        editor.setSelection(2, 5)
        val editable = editor.text
        host.updateEnvironment()
        val lightHint = editor.hintTextColors.defaultColor

        for (dark in listOf(true, false)) {
            RuntimeEnvironment.setQualifiers(if (dark) "night" else "notnight")
            val reference = android.widget.EditText(android.view.ContextThemeWrapper(context,
                if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar))
            host.updateEnvironment()
            for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                intArrayOf(android.R.attr.state_enabled, android.R.attr.state_focused),
                intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed), intArrayOf())) {
                assertEquals(reference.hintTextColors.getColorForState(state, 0),
                    editor.hintTextColors.getColorForState(state, 0))
                assertEquals(reference.textColors.getColorForState(state, 0),
                    editor.textColors.getColorForState(state, 0))
            }
            assertSame(editor, host.registry[991L])
            assertSame(editable, editor.text)
            assertEquals("retained", editor.text.toString())
            assertEquals(2, editor.selectionStart)
            assertEquals(5, editor.selectionEnd)
            if (dark) assertNotEquals(lightHint, editor.hintTextColors.defaultColor)
        }
    }

    @Test
    fun editorExplicitAppearanceClearsBackToNativeAcrossThemeChanges() {
        RuntimeEnvironment.setQualifiers("night")
        context = androidx.appcompat.view.ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        rootContainer.layout(0, 0, 800, 1600)
        fun apply(vararg commands: NativelyCommand) = assertEquals(NativelyWireError.OK,
            host.applyMutations(buildBatch(commands.toList())))
        apply(NativelyCommand.CreateNode(991L, "UITextField"),
            NativelyCommand.SetProperty(991L, "text", NativelyValue.StringValue("retained")),
            NativelyCommand.SetProperty(991L, "placeholder", NativelyValue.StringValue("Hint")))
        val editor = host.registry[991L] as NativelyEditText
        val editable = editor.text
        editor.setSelection(2, 5)

        fun pixels(drawable: android.graphics.drawable.Drawable, focused: Boolean): List<Int> {
            val bitmap = Bitmap.createBitmap(300, 100, Bitmap.Config.ARGB_8888)
            drawable.bounds = android.graphics.Rect(0, 0, 300, 100)
            drawable.state = if (focused) intArrayOf(android.R.attr.state_enabled, android.R.attr.state_focused)
                else intArrayOf(android.R.attr.state_enabled)
            drawable.jumpToCurrentState()
            drawable.draw(Canvas(bitmap))
            val values = IntArray(30000)
            bitmap.getPixels(values, 0, 300, 0, 0, 300, 100)
            bitmap.recycle()
            return values.toList()
        }

        for (dark in listOf(true, false, true)) {
            RuntimeEnvironment.setQualifiers(if (dark) "night" else "notnight")
            apply(NativelyCommand.SetProperty(991L, "borderWidth", NativelyValue.DoubleValue(2.0)),
                NativelyCommand.SetProperty(991L, "borderColor", NativelyValue.ColorValue(0xff000000L)),
                NativelyCommand.SetProperty(991L, "textColor", NativelyValue.ColorValue(0xff8844ccL)),
                NativelyCommand.SetProperty(991L, "placeholderColor", NativelyValue.ColorValue(0xff339966L)))
            host.updateEnvironment()
            assertEquals(0xff8844cc.toInt(), editor.currentTextColor)
            assertEquals(0xff339966.toInt(), (editor.hint as Spanned)
                .getSpans(0, editor.hint.length, ForegroundColorSpan::class.java).single().foregroundColor)
            assertEquals(0xff000000.toInt(), pixels(editor.background, false)[50 * 300])
            apply(NativelyCommand.SetProperty(991L, "borderWidth", NativelyValue.NullValue),
                NativelyCommand.SetProperty(991L, "borderColor", NativelyValue.NullValue),
                NativelyCommand.SetProperty(991L, "textColor", NativelyValue.NullValue),
                NativelyCommand.SetProperty(991L, "placeholderColor", NativelyValue.NullValue))
            val reference = android.widget.EditText(android.view.ContextThemeWrapper(context,
                if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar))
            for (focused in listOf(false, true)) {
                val expected = pixels(reference.background, focused)
                val actual = pixels(editor.background, focused)
                val mismatch = expected.indices.firstOrNull { expected[it] != actual[it] }
                assertTrue("Native background dark=$dark focused=$focused mismatch=$mismatch " +
                    "expected=${mismatch?.let { expected[it] }} actual=${mismatch?.let { actual[it] }} " +
                    "types=${reference.background.javaClass.simpleName}/${editor.background.javaClass.simpleName}",
                    mismatch == null)
            }
            apply(NativelyCommand.SetProperty(991L, "backgroundColor", NativelyValue.ColorValue(0xff224466L)))
            assertEquals("Explicit fill remains beneath the native underline", 0xff224466.toInt(),
                pixels(editor.background, false)[50 * 300 + 150])
            apply(NativelyCommand.SetProperty(991L, "backgroundColor", NativelyValue.NullValue))
            assertSame(editable, editor.text)
            assertEquals("retained", editor.text.toString())
            assertEquals(2, editor.selectionStart)
            assertEquals(5, editor.selectionEnd)
        }
        RuntimeEnvironment.setQualifiers("notnight")
    }

    @Test
    fun appBarReorderReplacesOnlyNecessaryNativeItemAndPreservesIdsAndCallbacks() {
        val bar = mountAppBar()
        val original = (981L..983L).associateWith { host.nativeItem(it)!! }
        val events = mutableListOf<Long>()
        host.eventDispatcher = { id, _, _ -> events.add(id) }
        val stableId = original.getValue(981L).itemId
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.MoveChild(980L, 981L, 2)))))
        assertSame(original[982L], host.nativeItem(982L))
        assertSame(original[983L], host.nativeItem(983L))
        assertFalse(original[981L] === host.nativeItem(981L))
        assertEquals(stableId, host.nativeItem(981L)!!.itemId)
        assertEquals(listOf(original.getValue(982L).itemId, original.getValue(983L).itemId, stableId),
            (0 until bar.menu.size()).map { bar.menu.getItem(it).itemId })
        assertEquals("Save", host.nativeItem(981L)!!.contentDescription)
        assertTrue(bar.menu.performIdentifierAction(stableId, 0))
        assertEquals(listOf(981L), events)
        // The detached previous item must not route a duplicate activation.
        (bar.menu as androidx.appcompat.view.menu.MenuBuilder).performItemAction(original[981L], 0)
        assertEquals(listOf(981L), events)
    }

    @Test
    fun appBarRecreatedItemKeepsCurrentStateTintAndAccessibility() {
        val bar = mountAppBar()
        val original = host.nativeItem(981L)!!
        val stableId = original.itemId
        val properties = listOf(
            NativelyCommand.SetProperty(981L, "semanticsLabel", NativelyValue.StringValue("Saved")),
            NativelyCommand.SetProperty(981L, "buttonSelected", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(981L, "enabled", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(981L, "textColor", NativelyValue.ColorValue(0xffcc0000L)),
            NativelyCommand.MoveChild(980L, 981L, 2)
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(properties)))
        val replacement = host.nativeItem(981L)!!
        assertFalse(original === replacement)
        assertEquals(stableId, replacement.itemId)
        assertSame(replacement, bar.menu.findItem(stableId))
        assertTrue(replacement.isChecked)
        assertFalse(replacement.isEnabled)
        assertEquals("Saved", replacement.contentDescription)
        assertEquals("Saved", replacement.tooltipText)
        assertEquals(0xffcc0000.toInt(), replacement.iconTintList!!.defaultColor)

        val events = mutableListOf<Long>()
        host.eventDispatcher = { id, _, _ -> events.add(id) }
        assertFalse(bar.menu.performIdentifierAction(stableId, 0))
        assertTrue(events.isEmpty())
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(981L, "enabled", NativelyValue.BoolValue(true))
        ))))
        assertSame(replacement, host.nativeItem(981L))
        assertTrue(bar.menu.performIdentifierAction(stableId, 0))
        assertEquals(listOf(981L), events)
    }

    @Test
    fun appBarOrdinaryUpdatesRetainMenuItemsAndRemovalReleasesActivation() {
        val bar = mountAppBar()
        val original = (981L..983L).associateWith { host.nativeItem(it)!! }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(emptyList())))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(981L, "semanticsLabel", NativelyValue.StringValue("Saved")),
            NativelyCommand.SetProperty(981L, "buttonSelected", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(981L, "textColor", NativelyValue.ColorValue(0xffcc0000L)),
            NativelyCommand.SetProperty(982L, "enabled", NativelyValue.BoolValue(false))
        ))))
        for (id in 981L..983L) assertSame(original[id], host.nativeItem(id))
        assertTrue(host.nativeItem(981L)!!.isChecked)
        assertFalse(host.nativeItem(982L)!!.isEnabled)
        assertEquals("Saved", host.nativeItem(981L)!!.contentDescription)
        val events = mutableListOf<Long>()
        host.eventDispatcher = { id, _, _ -> events.add(id) }
        assertTrue(bar.menu.performIdentifierAction(original.getValue(981L).itemId, 0))
        assertEquals(listOf(981L), events)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(981L, "onPressed"),
            NativelyCommand.RemoveChild(980L, 981L), NativelyCommand.DeleteNode(981L)
        ))))
        assertNull(host.nativeItem(981L))
        assertNull(bar.menu.findItem(original.getValue(981L).itemId))
        assertFalse(bar.menu.performIdentifierAction(original.getValue(981L).itemId, 0))
        assertEquals(listOf(981L), events)
        assertSame(original[982L], host.nativeItem(982L))
        host.reset()
        assertNull(host.nativeItem(982L))
    }

    /** ADR-0042 stage 2 envelope: AppBar 980 and body 991 inside envelope 990. */
    private fun mountEnvelope(size: Long = 2L, bodyHeight: Double = 536.0): NativelyAppBarEnvelope {
        mountAppBar()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(990L, "AppBarEnvelope"),
            NativelyCommand.SetFrame(990L, 0.0, 0.0, 320.0, 600.0),
            NativelyCommand.CreateNode(991L, "UIView"),
            NativelyCommand.InsertChild(990L, 980L, 0),
            NativelyCommand.SetFrame(991L, 0.0, 0.0, 320.0, bodyHeight),
            NativelyCommand.InsertChild(990L, 991L, 1),
            NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(size)),
            NativelyCommand.SetProperty(980L, "appBarTitle.text", NativelyValue.StringValue("Documents"))
        ))))
        return host.registry.getValue(990L) as NativelyAppBarEnvelope
    }

    /** Lays the envelope out at its Dart frame, in pixels at the host density. */
    private fun layOut(envelope: NativelyAppBarEnvelope) {
        val width = envelope.layoutParams.width
        val height = envelope.layoutParams.height
        envelope.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY)
        )
        envelope.layout(0, 0, width, height)
    }

    @Test
    fun largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java).setup().get()
        val descriptor = """{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Select","enabled":true,"checked":null,"icon":null,"iconColor":null}]}"""

        for (leading in listOf(true, false)) {
            host.reset()
            setUp()
            activity.setContentView(rootContainer)
            val envelope = mountEnvelope()
            rootContainer.addView(envelope)
            layOut(envelope)
            val bar = host.registry.getValue(980L) as NativelyAppBar
            val toolbar = bar.toolbar
            assertFalse(bar.isAttachedToWindow)
            assertTrue(toolbar.isAttachedToWindow)
            val commands = appBarMenuGlyph().toMutableList()
            if (leading) commands += NativelyCommand.SetProperty(980L, "appBarLeadingId", NativelyValue.IntValue(981))
            commands += listOf(
                NativelyCommand.SetProperty(981L, "menuAnchor", NativelyValue.StringValue(descriptor)),
                NativelyCommand.RegisterEvent(981L, "nativeMenuSelect"),
                NativelyCommand.RegisterEvent(981L, "nativeMenuLifecycle"),
                NativelyCommand.MenuActive(981L, 7L, true)
            )
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
            assertEquals("A visible large-title trigger must admit the explicit request", 981L, bar.applicationMenuOwner)
            assertTrue((0 until rootContainer.childCount).map(rootContainer::getChildAt)
                .filterIsInstance<androidx.compose.ui.platform.ComposeView>().single().isAttachedToWindow)
            val control = if (leading) (toolbar.parent as android.view.ViewGroup).getChildAt(0) else host.nativeItem(981L)
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(981L, "semanticsLabel", NativelyValue.StringValue("Current select"))
            ))))
            assertSame(control, if (leading) (toolbar.parent as android.view.ViewGroup).getChildAt(0) else host.nativeItem(981L))
            assertSame(toolbar, bar.toolbar)
            bar.disposeApplicationMenu()

            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(981L, "enabled", NativelyValue.BoolValue(false)),
                NativelyCommand.SetProperty(981L, "menuAnchor", NativelyValue.StringValue(descriptor.replace("\"enabled\":true", "\"enabled\":false"))),
                NativelyCommand.MenuActive(981L, 7L, true)
            ))))
            assertNull(bar.applicationMenuOwner)
            assertEquals(0, (0 until rootContainer.childCount).map(rootContainer::getChildAt)
                .filterIsInstance<androidx.compose.ui.platform.ComposeView>().size)

            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(981L, "enabled", NativelyValue.BoolValue(true)),
                NativelyCommand.SetProperty(981L, "menuAnchor", NativelyValue.StringValue(descriptor)),
                NativelyCommand.MenuActive(981L, 7L, true)
            ))))
            assertEquals(981L, bar.applicationMenuOwner)
            rootContainer.removeView(envelope)
            assertNull("Removing the actual chrome must dispose the root-hosted menu", bar.applicationMenuOwner)
            assertEquals(0, (0 until rootContainer.childCount).map(rootContainer::getChildAt)
                .filterIsInstance<androidx.compose.ui.platform.ComposeView>().size)
        }
        host.reset()
        activity.finish()
    }

    @Test
    fun appBarEnvelopeMountsCollapsingLayoutAndKeepsIdentity() {
        val envelope = mountEnvelope()
        val toolbar = (host.registry.getValue(980L) as NativelyAppBar).toolbar
        val item = host.nativeItem(982L)
        val bar = host.registry.getValue(980L) as NativelyAppBar
        val row = toolbar.parent as android.widget.LinearLayout
        val collapsing = row.parent as com.google.android.material.appbar.CollapsingToolbarLayout
        assertSame(envelope.appBarLayout, collapsing.parent)
        assertTrue(bar.isCollapsingMounted)
        assertSame(toolbar, bar.toolbar)
        assertSame(item, host.nativeItem(982L))
        val body = host.registry.getValue(991L)
        val params = body.layoutParams as androidx.coordinatorlayout.widget.CoordinatorLayout.LayoutParams
        assertTrue(params.behavior is com.google.android.material.appbar.AppBarLayout.ScrollingViewBehavior)
        assertEquals((536 * host.density).toInt(), params.height)
        // ADR-0041 retains the row and Toolbar inside the collapsing container.
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(1L))
        ))))
        assertSame(row, toolbar.parent)
        val updatedCollapsing = row.parent as com.google.android.material.appbar.CollapsingToolbarLayout
        assertSame(envelope.appBarLayout, updatedCollapsing.parent)
        assertTrue(bar.isCollapsingMounted)
        assertSame(toolbar, bar.toolbar)
        assertSame(item, host.nativeItem(982L))
    }

    @Test
    fun collapsingLabelsKeepTypographySpansWithoutOverridingNativeFadeOpacity() {
        val envelope = mountEnvelope()
        val collapsing = envelope.appBarLayout.getChildAt(0) as
            com.google.android.material.appbar.CollapsingToolbarLayout
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarTitle.textColor", NativelyValue.ColorValue(0xb0142648L)),
            NativelyCommand.SetProperty(980L, "appBarTitle.fontSize", NativelyValue.DoubleValue(24.0)),
            NativelyCommand.SetProperty(980L, "appBarSubtitle.text", NativelyValue.StringValue("Recent")),
            NativelyCommand.SetProperty(980L, "appBarSubtitle.textColor", NativelyValue.ColorValue(0xff56789aL)),
            NativelyCommand.SetProperty(980L, "appBarSubtitle.fontSize", NativelyValue.DoubleValue(16.0)),
        ))))

        assertSame(collapsing, envelope.appBarLayout.getChildAt(0))
        for (label in listOf(collapsing.title, collapsing.subtitle)) {
            val spans = label as Spanned
            assertEquals(0, spans.getSpans(0, spans.length, ForegroundColorSpan::class.java).size)
            assertEquals(1, spans.getSpans(0, spans.length, AbsoluteSizeSpan::class.java).size)
        }
    }

    @Test
    fun envelopeReattachmentKeepsTheDetachedDartFrameAndChecksBothDimensions() {
        val envelope = mountEnvelope()
        val body = host.registry.getValue(991L)
        val diagnostics = mutableListOf<String>()
        host.eventDispatcher = { _, type, payload ->
            if (type == "__natively_diagnostic__") diagnostics += String(payload ?: ByteArray(0), Charsets.UTF_8)
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.RemoveChild(990L, 991L),
            NativelyCommand.SetFrame(991L, 0.0, 0.0, 300.0, 536.0),
            NativelyCommand.InsertChild(990L, 991L, 1)
        ))))
        assertSame(body, host.registry.getValue(991L))
        assertEquals((300 * host.density).toInt(), body.layoutParams.width)
        assertEquals((536 * host.density).toInt(), body.layoutParams.height)
        layOut(envelope)
        assertEquals(1, diagnostics.size)
        assertTrue(diagnostics.single(), diagnostics.single().contains("Dart width ${(300 * host.density).toInt()}px"))
        diagnostics.clear()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetFrame(991L, 0.0, 0.0, 320.0, 536.0)
        ))))
        layOut(envelope)
        assertEquals((320 * host.density).toInt(), envelope.requestedBodyWidth)
        assertEquals((536 * host.density).toInt(), envelope.requestedBodyHeight)
        // Robolectric's toolbar resources can still produce a height mismatch;
        // the corrected width must now agree in every diagnostic.
        for (diagnostic in diagnostics) {
            assertTrue(diagnostic, diagnostic.contains("Dart width ${envelope.width}px, native width ${envelope.width}px"))
        }
    }

    @Test
    fun removingTheAppBarFromItsEnvelopeReturnsTheLayoutToTheBar() {
        val envelope = mountEnvelope()
        val toolbar = (host.registry.getValue(980L) as NativelyAppBar).toolbar
        val bar = host.registry.getValue(980L) as NativelyAppBar
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.RemoveChild(990L, 980L)
        ))))
        assertFalse(bar.isCollapsingMounted)
        assertSame(bar, ((toolbar.parent as View).parent as View).parent)
        assertEquals(0, envelope.appBarLayout.childCount)
    }

    @Test
    fun appBarEnvelopeAdmitsOneAppBarAndOneBody() {
        mountEnvelope()
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(992L, "UIView"),
            NativelyCommand.InsertChild(990L, 992L, 2)
        ))))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.RemoveChild(990L, 991L)
        ))))
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(993L, "AppBar"),
            NativelyCommand.InsertChild(990L, 993L, 1)
        ))))
    }

    @Test
    fun contentScrollViewControlsNestedScrolling() {
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(995L, "UIScrollView")
        ))))
        val scroll = host.registry.getValue(995L) as NativelyScrollView
        assertFalse(scroll.isNestedScrollingEnabled)
        for (enabled in listOf(true, false)) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(995L, "contentScrollView", NativelyValue.BoolValue(enabled))
            ))))
            assertEquals(enabled, scroll.isNestedScrollingEnabled)
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(995L, "contentScrollView", NativelyValue.IntValue(1L))
        ))))
    }

    @Test
    fun appBarEnvelopeReportsBodyHeightThatDisagreesWithMdc() {
        val diagnostics = mutableListOf<String>()
        host.eventDispatcher = { _, type, payload ->
            if (type == "__natively_diagnostic__") diagnostics += String(payload ?: ByteArray(0), Charsets.UTF_8)
        }
        val envelope = mountEnvelope(bodyHeight = 600.0)
        layOut(envelope)
        // Independent of Dart: MDC allocates the envelope minus the visible collapsed bar.
        val collapsed = envelope.appBarLayout.height - envelope.appBarLayout.totalScrollRange
        assertTrue("MDC reports a collapsing range", envelope.appBarLayout.totalScrollRange > 0)
        val allocated = envelope.height - collapsed
        assertEquals(1, diagnostics.size)
        assertTrue(diagnostics.single(), diagnostics.single().contains("MDC allocates ${allocated}px"))

        diagnostics.clear()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetFrame(991L, 0.0, 0.0, 320.0, allocated / host.density.toDouble())
        ))))
        layOut(envelope)
        assertTrue(diagnostics.toString(), diagnostics.isEmpty())
    }

    /** MDC's collapsed-title anchors: plain Views it adds to the Toolbar. */
    private fun titleAnchors(toolbar: androidx.appcompat.widget.Toolbar) =
        (0 until toolbar.childCount).count { toolbar.getChildAt(it).javaClass == View::class.java }

    /** The toolbar's top inside the envelope's AppBarLayout, in pixels. */
    private fun toolbarTop(envelope: NativelyAppBarEnvelope, toolbar: View): Int {
        val rect = android.graphics.Rect()
        toolbar.getDrawingRect(rect)
        envelope.appBarLayout.offsetDescendantRectToMyCoords(toolbar, rect)
        return rect.top
    }

    @Test
    fun appBarTopInsetExtendsTheBarSurfaceBehindTheStatusBar() {
        val envelope = mountEnvelope()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(990L, "appBarTopInset", NativelyValue.DoubleValue(24.0))
        ))))
        val inset = kotlin.math.round(24 * host.density).toInt()
        // Independent of Dart: MDC's published collapsed token plus the inset.
        val compact = context.resources.getDimensionPixelSize(
            com.google.android.material.R.dimen.m3_appbar_size_compact)
        val expanded = context.resources.getDimensionPixelSize(
            com.google.android.material.R.dimen.m3_comp_app_bar_large_flexible_container_height)
        layOut(envelope)
        val toolbar = (host.registry.getValue(980L) as NativelyAppBar).toolbar
        assertEquals("The bar's content sits below the inset", inset, toolbarTop(envelope, toolbar))
        // Flexible heights are minima: MDC may add title and margin space.
        assertTrue("The surface covers the inset and native expanded minimum",
            envelope.appBarLayout.height >= expanded + inset)
        assertEquals("The inset never scrolls away", compact + inset,
            envelope.appBarLayout.height - envelope.appBarLayout.totalScrollRange)
        assertEquals(envelope.height - inset - compact, envelope.nativeBodyHeight)

        assertEquals(1, titleAnchors(toolbar))
        // A rebuilt medium layout receives the inset too.
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarTitleSize", NativelyValue.IntValue(1L))
        ))))
        layOut(envelope)
        assertEquals(inset, toolbarTop(envelope, toolbar))
        assertEquals(envelope.height - inset - compact, envelope.nativeBodyHeight)
        assertEquals("One collapsed-title anchor after medium/large", 1, titleAnchors(toolbar))

        for (invalid in listOf(NativelyValue.DoubleValue(-1.0), NativelyValue.IntValue(24L))) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(990L, "appBarTopInset", invalid)
            ))))
        }
        layOut(envelope)
        assertEquals(inset, toolbarTop(envelope, toolbar))
    }

    @Test
    @Config(sdk = [24, 34])
    fun glassSurfaceKeepsNativeChildrenAndUpdatesItsDrawableInPlace() {
        fun apply(vararg commands: NativelyCommand) = host.applyMutations(buildBatch(commands.toList()))
        fun appearance(encoded: String?) = NativelyCommand.SetProperty(
            952L, "glassAppearance", encoded?.let { NativelyValue.StringValue(it) } ?: NativelyValue.NullValue
        )
        host.density = 2f
        assertEquals(NativelyWireError.OK, apply(
            NativelyCommand.CreateNode(951L, "UIView"),
            NativelyCommand.CreateNode(952L, "GlassContainer"),
            NativelyCommand.CreateNode(953L, "UIButton"),
            NativelyCommand.SetFrame(951L, 0.0, 0.0, 100.0, 70.0),
            NativelyCommand.SetFrame(952L, 5.0, 5.0, 72.0, 42.0),
            NativelyCommand.SetFrame(953L, 9.0, 6.0, 54.0, 30.0),
            NativelyCommand.InsertChild(951L, 952L, 0),
            NativelyCommand.InsertChild(952L, 953L, 0),
            NativelyCommand.RegisterEvent(953L, "onPressed"),
        ))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(951L))
        val layout = host.registry.getValue(951L) as NativelyViewGroup
        val surface = host.registry.getValue(952L) as NativelyGlassSurface
        val button = host.registry.getValue(953L) as Button
        val background = surface.background as GradientDrawable
        layout.layout(0, 0, 200, 140)

        val plain = background.color!!.defaultColor
        assertEquals(230, Color.alpha(plain))
        assertEquals(32f, background.cornerRadius, 0f)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, surface.importantForAccessibility)
        assertFalse(surface.isClickable)
        assertFalse(surface.clipToOutline)
        assertSame(surface, button.parent)
        assertEquals(18, button.left)
        assertEquals(12, button.top)

        assertEquals(NativelyWireError.OK, apply(appearance("[1,true,4294901760,[1,12]]")))
        assertEquals(0xa6ff0000.toInt(), background.color!!.defaultColor)
        assertEquals(24f, background.cornerRadius, 0f)
        assertEquals(NativelyWireError.OK, apply(appearance("[1,false,4294901760,[2,12,0,9,2]]")))
        org.junit.Assert.assertArrayEquals(floatArrayOf(24f, 24f, 0f, 0f, 18f, 18f, 4f, 4f),
            background.cornerRadii, 0f)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(
            appearance(null), appearance("[1,false,1.5,null]"),
        ))
        assertEquals(0xa6ff0000.toInt(), background.color!!.defaultColor)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(appearance("[1,1,null,null]")))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(appearance("[1,false,null,[1,\"3\"]]")))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(appearance("[1,false,null,[1,-3]]")))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(NativelyCommand.RegisterEvent(952L, "onTap")))

        surface.updateTone(Color.BLUE, highContrast = true)
        assertEquals(Color.BLUE, background.color!!.defaultColor)
        surface.updateTone(Color.GREEN, highContrast = false)
        assertEquals(0xa6ff0000.toInt(), background.color!!.defaultColor)
        assertEquals(NativelyWireError.OK, apply(appearance(null)))
        assertEquals(0xe600ff00.toInt(), background.color!!.defaultColor)
        assertEquals(32f, background.cornerRadius, 0f)
        assertSame(surface, host.registry[952L])
        assertSame(button, host.registry[953L])

        val actions = mutableListOf<Pair<Long, String>>()
        host.eventDispatcher = { id, event, _ -> actions.add(id to event) }
        assertTrue(button.performClick())
        assertEquals(listOf(953L to "onPressed"), actions)
    }

    @Test
    fun appBarEnvelopeFollowsLiveNightModeAndKeepsIdentity() {
        // Expected colours come from the fixed Material 3 Light/Dark themes.
        fun material(style: Int, attribute: Int) = com.google.android.material.color.MaterialColors.getColor(
            android.view.ContextThemeWrapper(context, style), attribute, 0)
        val dark = com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
        val light = com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar
        val onSurface = com.google.android.material.R.attr.colorOnSurface
        val surface = com.google.android.material.R.attr.colorSurface
        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        rootContainer.layout(0, 0, 800, 1600)
        host.rootView = rootContainer
        val envelope = mountEnvelope()
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(990L, "appBarTopInset", NativelyValue.DoubleValue(24.0))
        ))))
        val bar = host.registry.getValue(980L) as NativelyAppBar
        val toolbar = bar.toolbar
        val item = host.nativeItem(982L)
        fun surfaceColour() = (envelope.appBarLayout.background as
            com.google.android.material.shape.MaterialShapeDrawable).fillColor!!.defaultColor
        fun collapsing() = (toolbar.parent as View).parent as com.google.android.material.appbar.CollapsingToolbarLayout
        assertEquals(material(light, surface), surfaceColour())
        // MDC resolves the title colours from the layout's theme when it is created.
        fun titleTheme() = com.google.android.material.color.MaterialColors.getColor(collapsing(), onSurface)
        assertEquals(material(light, onSurface), titleTheme())
        val lightLayout = collapsing()

        org.robolectric.RuntimeEnvironment.setQualifiers("night")
        host.updateEnvironment()
        assertSame(toolbar, bar.toolbar)
        assertSame(item, host.nativeItem(982L))
        assertTrue(bar.isCollapsingMounted)
        assertSame(envelope.appBarLayout, collapsing().parent)
        layOut(envelope)
        assertEquals("The fresh layout keeps the inset", kotlin.math.round(24 * host.density).toInt(),
            toolbarTop(envelope, toolbar))
        assertEquals("Documents", collapsing().title.toString())
        assertEquals(material(dark, surface), surfaceColour())
        assertFalse("A fresh layout resolves the dark colours", lightLayout === collapsing())
        assertEquals("One collapsed-title anchor, from the current layout", 1, titleAnchors(toolbar))
        assertEquals(material(dark, onSurface), titleTheme())
        org.junit.Assert.assertNotEquals(material(light, surface), material(dark, surface))
        layOut(envelope)
        assertTrue(envelope.appBarLayout.totalScrollRange > 0)

        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        host.reset()
        host.rootView = null
    }

    @Test
    fun appBarRejectsItemFramesAndInvalidFinalParentBeforeReorder() {
        val bar = mountAppBar()
        val item = host.nativeItem(981L)
        assertNotNull(item)
        assertFalse(host.registry.containsKey(981L))
        assertTrue(host.registry.containsKey(980L))
        val order = (0 until bar.menu.size()).map { bar.menu.getItem(it) }
        assertEquals(NativelyWireError.INVALID_GEOMETRY, host.applyMutations(buildBatch(listOf(
            NativelyCommand.MoveChild(980L, 981L, 2), NativelyCommand.SetFrame(981L, 0.0, 0.0, 1.0, 1.0)
        ))))
        assertSame(item, host.nativeItem(981L))
        assertEquals(order, (0 until bar.menu.size()).map { bar.menu.getItem(it) })
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(buildBatch(listOf(
            NativelyCommand.RemoveChild(980L, 981L)
        ))))
        assertSame(item, host.nativeItem(981L))
    }

    @Test fun retainedSearchEntryChangeRejectsTheWholeBatchBeforeEffects() {
        val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java).setup().get()
        activity.setTheme(com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        val owner = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
        val viewport = NativelyViewGroup(activity)
        activity.setContentView(viewport)
        owner.rootView = viewport
        assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(90L, "AppBar"),
            NativelyCommand.CreateNode(91L, "AppBarSearch"),
            NativelyCommand.CreateNode(1L, "UIView"),
            NativelyCommand.SetProperty(91L, "resultsRoot", NativelyValue.IntValue(1L)),
            NativelyCommand.SetProperty(90L, "searchNode", NativelyValue.IntValue(91L)),
            NativelyCommand.InsertChild(90L, 91L, 0),
        ))))
        val search = owner.registry[91L] as NativelyAppBarSearch
        val editor = search.searchView.editText
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, owner.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(99L, "UIView"),
            NativelyCommand.SetProperty(91L, "hintText", NativelyValue.StringValue("Rejected")),
            NativelyCommand.SetProperty(91L, "searchEntry", NativelyValue.StringValue("none")),
        ))))
        assertNull(owner.registry[99L])
        assertNull(search.properties["hintText"])
        assertNull(search.properties["searchEntry"])
        assertSame(editor, search.searchView.editText)
        assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(91L, "hintText", NativelyValue.StringValue("Accepted")),
        ))))
        assertEquals(NativelyValue.StringValue("Accepted"), search.properties["hintText"])
        owner.reset()
    }

    @Test fun hiddenSearchCleanupIsReleaseOnlyAndSurvivesReopening() {
        for (ordering in listOf("noDismissal", "candidate", "beforeStage", "afterStage", "abort", "association", "teardown", "laterDismissal", "retirementLease")) {
            val activity = Robolectric.buildActivity(androidx.fragment.app.FragmentActivity::class.java).setup().get()
            activity.setTheme(com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
            val owner = NativelyAndroidHost(contextProvider = { activity }, mainThreadChecker = { true })
            val viewport = NativelyViewGroup(activity)
            activity.setContentView(viewport)
            owner.rootView = viewport
            val initial = listOf(
                NativelyCommand.CreateNode(90L, "AppBar"),
                NativelyCommand.CreateNode(91L, "AppBarSearch"),
                NativelyCommand.CreateNode(1L, "UIView"),
                NativelyCommand.CreateNode(2L, "UIView"),
                NativelyCommand.CreateNode(3L, "UIButton"),
                NativelyCommand.SetFrame(1L, 0.0, 0.0, 300.0, 600.0),
                NativelyCommand.SetFrame(2L, 0.0, 0.0, 300.0, 600.0),
                NativelyCommand.SetFrame(3L, 0.0, 0.0, 100.0, 40.0),
                NativelyCommand.InsertChild(1L, 2L, 0),
                NativelyCommand.InsertChild(2L, 3L, 0),
                NativelyCommand.SetProperty(91L, "resultsRoot", NativelyValue.IntValue(1L)),
                NativelyCommand.SetProperty(90L, "searchNode", NativelyValue.IntValue(91L)),
                NativelyCommand.InsertChild(90L, 91L, 0),
                NativelyCommand.RegisterEvent(3L, "onPressed"),
            )
            assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(initial)))
            val search = owner.registry[91L] as NativelyAppBarSearch
            val root = owner.registry[1L] as NativelyViewGroup
            val old = owner.registry[2L]!!
            search.attach(owner.registry[90L] as NativelyAppBar, viewport)
            search.attachResults(root)
            val epoch = owner.navigationEpoch
            var nextPublication = 1L
            fun open(id: Long = nextPublication) = owner.applyMutations(publicationOpenBatch(
                epoch = epoch, publicationId = id, candidateRootId = 0L))
            fun stage(commands: List<NativelyCommand> = emptyList(), id: Long = nextPublication) =
                owner.applyMutations(publicationStageBatch(1L, commands, epoch = epoch,
                    publicationId = id, candidateRootId = 0L))
            fun publish(commands: List<NativelyCommand>, id: Long = 1L) = owner.applyMutations(
                publicationPublishBatch(commands, 0L, epoch, publicationId = id))
            search.searchView.setVisible(true)
            assertNull("Initial active state is not completed dismissal", search.releaseFor(root, old))
            if (ordering == "noDismissal") {
                (root.parent as? android.view.ViewGroup)?.removeView(root)
                root.layout(0, 0, 300, 600)
                // Ordinary Android OPEN may hold a detached branch, but that is
                // not release authority and cannot make its empty STAGE ready.
                val result = open()
                if (result == NativelyWireError.OK) {
                    assertTrue(stage() != NativelyWireError.OK)
                }
                assertSame(old, owner.registry[2L])
                assertSame(root, old.parent)
                assertNull(owner.registry[50L])
                owner.reset()
                continue
            }
            search.searchView.setVisible(false)
            val release = search.releaseFor(root, old)!!
            (root.parent as? android.view.ViewGroup)?.removeView(root)
            root.layout(0, 0, 300, 600)
            if (ordering == "candidate") {
                val result = owner.applyMutations(publicationOpenBatch(
                    epoch = epoch, candidateRootId = 50L))
                if (result == NativelyWireError.OK) {
                    assertTrue(owner.applyMutations(publicationStageBatch(1L, emptyList(),
                        epoch = epoch, candidateRootId = 50L)) != NativelyWireError.OK)
                }
                assertSame(old, owner.registry[2L])
                assertNull(owner.registry[50L])
                owner.reset()
                continue
            }
            assertTrue(owner.applyMutations(publicationOpenBatch(epoch = epoch,
                candidateRootId = 0L, additionalExitRootIds = listOf(3L))) != NativelyWireError.OK)
            assertEquals(NativelyWireError.OK, open())
            assertTrue(open(3L) != NativelyWireError.OK)
            assertTrue(owner.applyMutations(publicationOpenBatch(epoch = epoch,
                publicationId = 2L, candidateRootId = 0L, boundaryId = 2L,
                oldRootId = 3L)) != NativelyWireError.OK)
            assertEquals(NativelyWireError.INVALID_PUBLICATION, stage(listOf(
                NativelyCommand.CreateNode(50L, "UIView"))))
            assertNull(owner.registry[50L])
            if (ordering == "beforeStage") search.searchView.setVisible(true)
            assertEquals(NativelyWireError.OK, stage())
            var publication = nextPublication
            if (ordering == "abort") {
                assertEquals(NativelyWireError.OK, owner.applyMutations(publicationRecoveryBatch(
                    action = 4, publicationId = 1L, generation = 0L, candidateRootId = 0L,
                    epoch = epoch, reason = 0, boundaryId = 1L)))
                assertSame(old, owner.registry[2L])
                assertNull(owner.registry[50L])
                assertFalse(release.consumed)
                publication = 2L
                assertEquals(NativelyWireError.OK, open(publication))
                assertEquals(NativelyWireError.OK, stage(id = publication))
            }
            // Reopening cannot turn the retired lifetime's release into drawable authority.
            search.searchView.setVisible(true)
            val removal = listOf(
                NativelyCommand.UnregisterEvent(3L, "onPressed"),
                NativelyCommand.RemoveChild(2L, 3L), NativelyCommand.DeleteNode(3L),
                NativelyCommand.RemoveChild(1L, 2L), NativelyCommand.DeleteNode(2L))
            if (ordering == "association" || ordering == "teardown") {
                if (ordering == "association") search.attachResults(NativelyViewGroup(activity))
                else search.teardown()
                assertTrue(publish(removal, publication) != NativelyWireError.OK)
                assertSame(old, owner.registry[2L])
                assertNull(owner.registry[50L])
                owner.reset()
                continue
            }
            val laterRelease = if (ordering == "laterDismissal") {
                search.searchView.setVisible(false)
                search.releaseFor(root, old)!!.also { assertNotSame(release, it) }
            } else null
            for (extra in listOf(
                NativelyCommand.CreateNode(50L, "UIView"),
                NativelyCommand.SetFrame(1L, 0.0, 0.0, 200.0, 300.0),
                NativelyCommand.DeleteNode(91L))) {
                assertTrue(publish(removal + extra, publication) != NativelyWireError.OK)
                assertSame(old, owner.registry[2L])
                assertSame(root, old.parent)
                assertNull(owner.registry[50L])
                assertFalse(release.consumed)
            }
            if (ordering == "retirementLease") {
                // Acquire the scoped native retirement owner after release-only
                // admission; PUBLISH must revalidate before any destructive effect.
                old.id = android.view.View.generateViewId()
                (root.parent as? android.view.ViewGroup)?.removeView(root)
                viewport.addView(root)
                NativelyPageNavigation(owner, old.id, epoch, 2L)
                viewport.removeView(root)
                val registrations = owner.registeredEvents.toSet()
                assertEquals(NativelyWireError.PUBLICATION_SCOPE_MISMATCH, publish(removal, publication))
                assertSame(old, owner.registry[2L])
                assertSame(root, old.parent)
                assertSame(old, owner.registry[3L]!!.parent)
                assertEquals(registrations, owner.registeredEvents)
                assertSame(release, search.releaseFor(root, old))
                assertFalse(release.consumed)
                assertTrue(owner.pageNavigators[2L]!!.retire(NativelyNavigationCommand(
                    6, NativelyNavigationIdentity(epoch, 2L, 1L, 0L))))
                assertNull(owner.pageNavigators[2L])
                // The same publication/baseline remains valid after legitimate release.
            }
            val control = owner.registry[3L]!!
            control.isPressed = true
            assertEquals(NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE, publish(removal, publication))
            assertSame(old, owner.registry[2L])
            assertFalse(release.consumed)
            control.isPressed = false
            assertEquals(NativelyWireError.OK, publish(removal, publication))
            assertTrue(release.consumed)
            assertTrue("Consumed release proof must not retain retired descendants", release.children.isEmpty())
            assertEquals(NativelyWireError.OK, publish(removal, publication))
            laterRelease?.let { assertFalse(it.consumed) }
            assertNull(owner.registry[2L])
            assertNull(owner.registry[3L])
            assertSame(root, owner.registry[1L])
            assertSame(search, owner.registry[91L])
            assertEquals(0, root.childCount)
            if (ordering == "retirementLease") {
                assertEquals(NativelyWireError.OK, owner.applyMutations(buildBatch(listOf(
                    NativelyCommand.CreateNode(4L, "UIButton"),
                    NativelyCommand.InsertChild(1L, 4L, 0),
                    NativelyCommand.RegisterEvent(4L, "onPressed")))))
                val fresh = owner.registry[4L]
                assertEquals(NativelyWireError.OK, publish(removal, publication))
                assertSame(fresh, owner.registry[4L])
                assertSame(root, fresh!!.parent)
                assertTrue(owner.registeredEvents.any { it.nodeId == 4L && it.eventType == "onPressed" })
            }
            search.teardown()
            owner.reset()
        }
    }

    @Test
    fun barFollowsAppBarDirectionWhileTitleDirectionStaysTextOnly() {
        val toolbar = mountAppBar()
        fun update(vararg commands: NativelyCommand) =
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands.toList())))
        update(NativelyCommand.SetProperty(980L, "appBarDirection", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(980L, "appBarTitle.text", NativelyValue.StringValue("Chats")))
        assertEquals(View.LAYOUT_DIRECTION_RTL, toolbar.layoutDirection)
        assertEquals("Chats", toolbar.title.toString())

        // Explicit LTR title under an RTL bar: an LTR embedding (U+202A..U+202C)
        // around the text only; the toolbar keeps the bar direction.
        update(NativelyCommand.SetProperty(980L, "appBarTitle.textDirection", NativelyValue.IntValue(1)))
        assertEquals(View.LAYOUT_DIRECTION_RTL, toolbar.layoutDirection)
        val wrapped = toolbar.title.toString()
        assertTrue(wrapped, wrapped.contains("\u202AChats\u202C"))

        update(NativelyCommand.SetProperty(980L, "appBarTitle.textDirection", NativelyValue.NullValue))
        assertEquals("Chats", toolbar.title.toString())
        update(NativelyCommand.SetProperty(980L, "appBarDirection", NativelyValue.IntValue(1)))
        assertEquals(View.LAYOUT_DIRECTION_LTR, toolbar.layoutDirection)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980L, "appBarDirection", NativelyValue.IntValue(2))))))
    }

    @Test
    fun hostedLeadingKeepsItsOwnSlotAcrossNativeNavigationChanges() {
        // The retained pinned row keeps rich leading separate from MDC's
        // Toolbar title placeholder, including after native-navigation hosting.
        fun hostedProperties() = configuredButtonProperties().toMutableMap().apply {
            this["title"] = NativelyValue.StringValue("More")
            this["buttonMappingVersion"] = NativelyValue.IntValue(3)
            this["buttonPaddingMode"] = NativelyValue.IntValue(0)
            for (edge in listOf("Left", "Top", "Right", "Bottom")) this["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
            this["buttonHostedControl"] = NativelyValue.IntValue(1)
            this["buttonHostedMinWidth"] = NativelyValue.DoubleValue(48.0)
            this["buttonHostedMinHeight"] = NativelyValue.DoubleValue(48.0)
        }
        fun hosted(id: Long) = listOf(NativelyCommand.CreateNode(id, "AppBarIconButton")) +
            hostedProperties().map { NativelyCommand.SetProperty(id, it.key, it.value) }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(
            listOf(NativelyCommand.CreateNode(980, "AppBar"),
                NativelyCommand.SetProperty(980, "appBarTitleSize", NativelyValue.IntValue(1)),
                NativelyCommand.SetProperty(980, "appBarTitle.text", NativelyValue.StringValue("Chats")),
                NativelyCommand.SetFrame(980, 0.0, 0.0, 320.0, 112.0)) +
                hosted(981) + hosted(982) +
                listOf(NativelyCommand.InsertChild(980, 981, 0), NativelyCommand.InsertChild(980, 982, 1),
                    NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(981))))))
        val appBar = host.registry.getValue(980) as NativelyAppBar
        val bar = appBar.toolbar
        assertTrue((bar.parent as View).parent is com.google.android.material.appbar.CollapsingToolbarLayout)

        fun assertHostedLeading(stage: String) {
            for (direction in listOf(View.LAYOUT_DIRECTION_LTR, View.LAYOUT_DIRECTION_RTL)) {
                appBar.configure(1, "Chats", direction)
                appBar.measure(View.MeasureSpec.makeMeasureSpec(640, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(224, View.MeasureSpec.EXACTLY))
                appBar.layout(0, 0, 640, 224)
                val row = bar.parent as android.view.ViewGroup
                val leading = (0 until row.childCount).map(row::getChildAt)
                    .filterIsInstance<Button>().single()
                assertTrue("$stage direction=$direction: hosted leading keeps its 48 dp width (${leading.width})",
                    leading.width >= 96)
                val action = bar.menu.getItem(0).actionView!!
                val actionBounds = android.graphics.Rect(0, 0, action.width, action.height)
                appBar.offsetDescendantRectToMyCoords(action, actionBounds)
                assertFalse("$stage direction=$direction: leading and action do not overlap",
                    android.graphics.Rect.intersects(
                        android.graphics.Rect(leading.left, leading.top, leading.right, leading.bottom),
                        actionBounds))
            }
        }
        assertHostedLeading("initial")

        // Hosted -> navigation slot -> a new hosted leading control.
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(appBarItem(983, "More") + listOf(
            NativelyCommand.RemoveChild(980, 981), NativelyCommand.DeleteNode(981),
            NativelyCommand.InsertChild(980, 983, 0),
            NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(983))))))
        assertTrue((0 until bar.childCount).map(bar::getChildAt).none { it is Button })
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(hosted(984) + listOf(
            NativelyCommand.UnregisterEvent(983, "onPressed"),
            NativelyCommand.RemoveChild(980, 983), NativelyCommand.DeleteNode(983),
            NativelyCommand.InsertChild(980, 984, 0),
            NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(984))))))
        assertHostedLeading("after navigation slot")
    }

    @Test
    fun configuredLeadingPrecedesTheTitleInBothDirectionsAndAllBarSizes() {
        val properties = configuredButtonProperties().toMutableMap().apply {
            this["title"] = NativelyValue.StringValue("Lead")
            this["buttonMappingVersion"] = NativelyValue.IntValue(3)
            this["buttonPaddingMode"] = NativelyValue.IntValue(0)
            for (edge in listOf("Left", "Top", "Right", "Bottom")) this["buttonPadding$edge"] = NativelyValue.DoubleValue(0.0)
            this["buttonHostedControl"] = NativelyValue.IntValue(1)
            this["buttonHostedMinWidth"] = NativelyValue.DoubleValue(48.0)
            this["buttonHostedMinHeight"] = NativelyValue.DoubleValue(48.0)
        }
        val create = listOf(NativelyCommand.CreateNode(980, "AppBar"),
            NativelyCommand.CreateNode(981, "AppBarIconButton")) +
            properties.map { NativelyCommand.SetProperty(981, it.key, it.value) } + listOf(
                NativelyCommand.InsertChild(980, 981, 0),
                NativelyCommand.SetProperty(980, "appBarLeadingId", NativelyValue.IntValue(981)))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(create)))
        val appBar = host.registry.getValue(980) as NativelyAppBar
        val toolbar = appBar.toolbar
        fun buttons(group: android.view.ViewGroup): List<Button> = (0 until group.childCount).flatMap {
            val child = group.getChildAt(it)
            if (child is Button) listOf(child)
            else if (child is android.view.ViewGroup) buttons(child) else emptyList()
        }
        val leading = buttons(appBar).single()
        for (size in 0..2) for (direction in 0..1) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(980, "appBarTitleSize", NativelyValue.IntValue(size.toLong())),
                NativelyCommand.SetProperty(980, "appBarDirection", NativelyValue.IntValue(direction.toLong())),
                NativelyCommand.SetProperty(980, "appBarTitle.text", NativelyValue.StringValue("Title")),
                NativelyCommand.SetProperty(980, "appBarTitle.textDirection", NativelyValue.IntValue(1)),
                NativelyCommand.SetProperty(980, "appBarSubtitle.text", NativelyValue.StringValue("Subtitle"))))))
            appBar.measure(View.MeasureSpec.makeMeasureSpec(640, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            appBar.layout(0, 0, 640, appBar.measuredHeight)
            val title = (0 until toolbar.childCount).map(toolbar::getChildAt)
                .filterIsInstance<TextView>().first { it.text.toString().contains("Title") }
            fun bounds(view: View) = android.graphics.Rect(0, 0, view.width, view.height).also {
                appBar.offsetDescendantRectToMyCoords(view, it)
            }
            val leadBounds = bounds(leading)
            val titleBounds = bounds(title)
            assertTrue("size=$size direction=$direction leading remains usable: $leadBounds", leading.width >= 96)
            assertTrue("size=$size direction=$direction logical leading precedes title: $leadBounds / $titleBounds",
                if (direction == 1) leadBounds.right <= titleBounds.left else leadBounds.left >= titleBounds.right)
            assertSame(leading, buttons(appBar).single())
            assertSame(toolbar, appBar.toolbar)
        }
    }

    @Test
    fun nestedToolbarTitleAnchorDoesNotExpandThePinnedLeadingRow() {
        for (size in listOf(1, 2)) for (leadingHeight in listOf(96, 240)) {
            val appBar = NativelyAppBar.create(context)
            val leading = com.google.android.material.button.MaterialButton(appBar.context).apply {
                text = "Lead"
                layoutParams = androidx.appcompat.widget.Toolbar.LayoutParams(120, leadingHeight)
            }
            appBar.setLeadingControl(leading)
            appBar.configure(size, "Title", View.LAYOUT_DIRECTION_RTL, "Subtitle")
            val reference = com.google.android.material.appbar.MaterialToolbar(appBar.context).apply {
                title = "Title"
                subtitle = "Subtitle"
            }
            reference.measure(View.MeasureSpec.makeMeasureSpec(520, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            val nativeCompact = context.resources.getDimensionPixelSize(
                com.google.android.material.R.dimen.m3_appbar_size_compact)
            val expected = maxOf(nativeCompact, reference.measuredHeight, leadingHeight)
            appBar.measure(View.MeasureSpec.makeMeasureSpec(640, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(expected + 300, View.MeasureSpec.EXACTLY))
            appBar.layout(0, 0, 640, appBar.measuredHeight)
            val row = appBar.toolbar.parent as android.view.ViewGroup
            assertEquals("native pinned row, not expanded height; size=$size request=$leadingHeight",
                expected, row.height)
            assertEquals(leadingHeight, leading.height)
            assertTrue(row.height < appBar.height)
        }
    }

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        rootContainer = NativelyViewGroup(context)
        host = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { true } // Default to UI thread in tests
        )
        host.rootView = rootContainer
        host.density = 2.0f // Explicit 2.0x density (xhdpi) for tests
    }

    private fun configuredButtonProperties(): Map<String, NativelyValue> {
        val current = NativelyMeasurementHost.currentButtonContext(context)
        return mapOf("title" to NativelyValue.StringValue("Continue"), "enabled" to NativelyValue.BoolValue(true),
            "buttonFamily" to NativelyValue.IntValue(1), "buttonStyle" to NativelyValue.IntValue(1),
            "buttonMappingVersion" to NativelyValue.IntValue(1), "buttonMetricContext" to NativelyValue.IntValue(current.serial),
            "buttonDensity" to NativelyValue.DoubleValue(current.density),
            "buttonResourceIdentity" to NativelyValue.StringValue(current.resource), "buttonLocale" to NativelyValue.StringValue(current.locale),
            "buttonFontSize" to NativelyValue.DoubleValue(14.0), "buttonTextScale" to NativelyValue.DoubleValue(1.0),
            "buttonFontWeight" to NativelyValue.IntValue(400), "buttonFontStyle" to NativelyValue.IntValue(0),
            "textDirection" to NativelyValue.IntValue(1), "buttonAlignment" to NativelyValue.IntValue(0),
            "buttonLinePolicy" to NativelyValue.IntValue(0), "buttonBrightness" to NativelyValue.IntValue(1))
    }

    @Test
    fun testNativeTypographyMergedValidationAndInheritedRunUpdates() {
        fun apply(commands: List<NativelyCommand>) = host.applyMutations(buildBatch(commands))
        val settings = configuredButtonProperties().toMutableMap().apply {
            put("buttonMappingVersion", NativelyValue.IntValue(3))
            put("buttonTypographyVersion", NativelyValue.IntValue(1))
            put("buttonFontSize", NativelyValue.DoubleValue(0.0))
            put("buttonFontWeight", NativelyValue.IntValue(0))
            put("buttonFontStyle", NativelyValue.IntValue(255))
            put("buttonPaddingMode", NativelyValue.IntValue(0))
            for (edge in listOf("Left", "Top", "Right", "Bottom")) put("buttonPadding$edge", NativelyValue.DoubleValue(0.0))
            put("buttonAttributedTitle", NativelyValue.AttributedTextValue(NativelyAttributedText("Continue",
                listOf(NativelyTextRun(0, 8, 0.0, 0, 255, null, null)))))
        }
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(901, "TextButton")) +
            settings.entries.reversed().map { NativelyCommand.SetProperty(901, it.key, it.value) } +
            listOf(NativelyCommand.SetFrame(901, 0.0, 0.0, 180.0, 60.0), NativelyCommand.RegisterEvent(901, "onPressed"))))
        val button = host.registry.getValue(901) as com.google.android.material.button.MaterialButton
        val background = button.background
        val nativeWeight = button.typeface.weight
        var calls = 0
        host.eventDispatcher = { _, event, _ -> if (event == "onPressed") calls++ }
        for (weight in listOf(400L, 700L, 0L)) {
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.SetProperty(901, "buttonFontWeight", NativelyValue.IntValue(weight)))))
            assertSame(button, host.registry[901]); assertSame(background, button.background)
            val paint = android.text.TextPaint(button.paint)
            val text = button.text as android.text.Spanned
            text.getSpans(0, 8, android.text.style.MetricAffectingSpan::class.java).forEach { it.updateMeasureState(paint) }
            assertEquals(if (weight == 0L) nativeWeight else weight.toInt(), paint.typeface.weight)
            button.performClick()
        }
        assertEquals(3, calls)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(
            NativelyCommand.SetFrame(901, 99.0, 99.0, 1.0, 1.0),
            NativelyCommand.SetProperty(901, "buttonTypographyVersion", NativelyValue.IntValue(2)))))
        assertEquals(0, button.left)
        assertSame(button, host.registry[901])
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(
            NativelyCommand.CreateNode(902, "Text"),
            NativelyCommand.SetProperty(902, "attributedText", settings.getValue("buttonAttributedTitle")))))
        assertNull(host.registry[902])
    }

    @Test
    fun testAndroidButtonShapeOverridesRejectAtomicallyWithoutReplacingNativeDefaults() {
        fun apply(commands: List<NativelyCommand>) = host.applyMutations(buildBatch(commands))
        val settings = configuredButtonProperties().map { NativelyCommand.SetProperty(901, it.key, it.value) }
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(901, "TextButton")) + settings +
            listOf(NativelyCommand.SetFrame(901, 10.0, 20.0, 180.0, 60.0))))
        val button = host.registry.getValue(901) as com.google.android.material.button.MaterialButton
        val background = button.background
        val originalFrame = listOf(button.left, button.top, button.width, button.height)

        for ((property, value) in listOf(
            "buttonShape" to NativelyValue.IntValue(1),
            "buttonShape" to NativelyValue.IntValue(2),
            "buttonCornerRadius" to NativelyValue.DoubleValue(8.0)
        )) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(
                NativelyCommand.SetFrame(901, 90.0, 90.0, 20.0, 12.0),
                NativelyCommand.SetProperty(901, property, value))))
            assertSame(button, host.registry[901])
            assertSame(background, button.background)
            assertEquals(originalFrame, listOf(button.left, button.top, button.width, button.height))
        }
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.SetProperty(901, "buttonBorderWidth", NativelyValue.DoubleValue(2.0)),
            NativelyCommand.SetProperty(901, "buttonBorderColor", NativelyValue.ColorValue(0xff008800)))))
        assertSame(button, host.registry[901])
        assertSame(background, button.background)
    }

    @Test
    fun testConfiguredButtonAdmissionPreparationAndRetainedUpdates() {
        fun apply(commands: List<NativelyCommand>) = host.applyMutations(buildBatch(commands))
        val settings = configuredButtonProperties().map { NativelyCommand.SetProperty(901, it.key, it.value) }
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(901, "TextButton")) + settings +
            listOf(NativelyCommand.SetFrame(901, 10.0, 20.0, 180.0, 60.0), NativelyCommand.RegisterEvent(901, "onPressed"))))
        val button = host.registry.getValue(901) as com.google.android.material.button.MaterialButton
        val background = button.background
        assertEquals("Continue", button.text.toString())
        val before = listOf(button.left, button.top, button.width, button.height)
        var calls = 0
        host.eventDispatcher = { _, event, _ -> if (event == "onPressed") calls++ }
        button.performClick()
        assertEquals(1, calls)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(
            NativelyCommand.SetFrame(901, 90.0, 90.0, 20.0, 12.0),
            NativelyCommand.SetProperty(901, "buttonFontSize", NativelyValue.DoubleValue(Double.NaN)))))
        assertEquals(before, listOf(button.left, button.top, button.width, button.height))
        assertEquals("Continue", button.text.toString())
        for ((name, value) in listOf("unknown" to NativelyValue.NullValue,
            "buttonFontSize" to NativelyValue.NullValue, "buttonMetricContext" to NativelyValue.IntValue(0))) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(NativelyCommand.SetProperty(901, name, value))))
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(NativelyCommand.CreateNode(902, "TextButton"))))
        assertNull(host.registry[902])
        assertEquals(NativelyWireError.INVALID_PARENT, apply(listOf(NativelyCommand.CreateNode(903, "UILabel"),
            NativelyCommand.InsertChild(901, 903, 0))))
        assertNull(host.registry[903])
        button.isPressed = true
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.SetProperty(901, "title", NativelyValue.StringValue("Updated")),
            NativelyCommand.SetProperty(901, "buttonFontSize", NativelyValue.NullValue),
            NativelyCommand.SetProperty(901, "buttonFontSize", NativelyValue.DoubleValue(28.0)),
            NativelyCommand.SetProperty(901, "textColor", NativelyValue.ColorValue(0xffff0000)),
            NativelyCommand.SetProperty(901, "textColor", NativelyValue.NullValue),
            NativelyCommand.SetProperty(901, "semanticsLabel", NativelyValue.StringValue("Next step")),
            NativelyCommand.SetProperty(901, "enabled", NativelyValue.BoolValue(false)),
            NativelyCommand.UnregisterEvent(901, "onPressed"))))
        assertSame(button, host.registry[901])
        assertSame(background, button.background)
        assertFalse(button.isEnabled)
        assertEquals("Updated", button.text.toString())
        assertEquals("Next step", button.contentDescription)
        val reference = NativelyMeasurementHost.makeConfiguredButton(context,
            NativelyMeasurementHost.ButtonConfiguration("Updated", fontSize = 28.0)).apply { isEnabled = false }
        assertEquals(reference.currentTextColor, button.currentTextColor)
        assertEquals(reference.textSize, button.textSize, 0.001f)
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.SetProperty(901, "enabled", NativelyValue.BoolValue(true)),
            NativelyCommand.RegisterEvent(901, "onPressed"))))
        button.performClick()
        assertEquals(2, calls)
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.UnregisterEvent(901, "onPressed"),
            NativelyCommand.DeleteNode(901), NativelyCommand.CreateNode(904, "UIButton"))))
        assertFalse(host.registry[904] === button)
        assertNull(host.registry[901])
        val transient = configuredButtonProperties().map { NativelyCommand.SetProperty(905, it.key, it.value) }
        assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(905, "TextButton")) + transient +
            listOf(NativelyCommand.DeleteNode(905), NativelyCommand.CreateNode(905, "TextButton")) + transient +
            listOf(NativelyCommand.DeleteNode(905), NativelyCommand.CreateNode(905, "UIButton"))))
        assertFalse(host.registry[905] is com.google.android.material.button.MaterialButton)
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(
            NativelyCommand.CreateNode(906, "TextButton"), NativelyCommand.DeleteNode(906))))
        assertNull(host.registry[906])
    }

    @Test
    fun testMeasurementConfigurationIngressUsesEqualGeometryEnvironment() {
        val previous = NativelyAndroidHost.shared
        NativelyAndroidHost.shared = host
        try {
            rootContainer.layout(0, 0, 400, 800)
            val events = mutableListOf<ByteArray>()
            host.eventDispatcher = { _, event, payload -> if (event == "__natively_environment__") events.add(requireNotNull(payload)) }
            host.updateEnvironment()
            val initialCount = events.size
            val current = NativelyMeasurementHost.currentButtonContext(context)
            assertEquals(initialCount, events.size)
            rootContainer.dispatchConfigurationChanged(android.content.res.Configuration(context.resources.configuration))
            assertEquals(initialCount + 1, events.size)
            val last = events.last()
            rootContainer.onWindowFocusChanged(true)
            assertEquals(initialCount + 2, events.size)
            assertTrue(last.contentEquals(events.last()))
            assertEquals(current, NativelyMeasurementHost.currentButtonContext(context))
            host.reset()
            val afterReset = NativelyMeasurementHost.currentButtonContext(context)
            assertTrue(afterReset.serial > current.serial)
        } finally {
            NativelyAndroidHost.shared = previous
        }
    }

    private fun buildCounterBatch(count: Int): ByteBuffer {
        val payload = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)

        // 1. CREATE_NODE(0, "UIView")
        payload.put(0x01)
        payload.putLong(0)
        payload.putShort(6)
        payload.put("UIView".toByteArray(Charsets.UTF_8))

        // 2. CREATE_NODE(1, "UILabel")
        payload.put(0x01)
        payload.putLong(1)
        payload.putShort(7)
        payload.put("UILabel".toByteArray(Charsets.UTF_8))

        // 3. CREATE_NODE(2, "UIButton")
        payload.put(0x01)
        payload.putLong(2)
        payload.putShort(8)
        payload.put("UIButton".toByteArray(Charsets.UTF_8))

        // 4. SET_FRAME(0, 0, 0, 200, 120)
        payload.put(0x06)
        payload.putLong(0)
        payload.putDouble(0.0)
        payload.putDouble(0.0)
        payload.putDouble(200.0)
        payload.putDouble(120.0)

        // 5. SET_FRAME(1, 0, 0, 200, 50)
        payload.put(0x06)
        payload.putLong(1)
        payload.putDouble(0.0)
        payload.putDouble(0.0)
        payload.putDouble(200.0)
        payload.putDouble(50.0)

        // 6. SET_FRAME(2, 0, 70, 200, 50)
        payload.put(0x06)
        payload.putLong(2)
        payload.putDouble(0.0)
        payload.putDouble(70.0)
        payload.putDouble(200.0)
        payload.putDouble(50.0)

        // 7. SET_PROPERTY(1, "text", "Count: $count")
        val textStr = "Count: $count"
        val textBytes = textStr.toByteArray(Charsets.UTF_8)
        payload.put(0x07)
        payload.putLong(1)
        payload.putShort(4)
        payload.put("text".toByteArray(Charsets.UTF_8))
        payload.put(0x04)
        payload.putShort(textBytes.size.toShort())
        payload.put(textBytes)

        // 8. SET_PROPERTY(2, "title", "Increment")
        payload.put(0x07)
        payload.putLong(2)
        payload.putShort(5)
        payload.put("title".toByteArray(Charsets.UTF_8))
        payload.put(0x04)
        payload.putShort(9)
        payload.put("Increment".toByteArray(Charsets.UTF_8))

        // 9. REGISTER_EVENT(2, "onPressed")
        payload.put(0x08)
        payload.putLong(2)
        payload.putShort(9)
        payload.put("onPressed".toByteArray(Charsets.UTF_8))

        // 10. INSERT_CHILD(0, 1, 0)
        payload.put(0x03)
        payload.putLong(0)
        payload.putLong(1)
        payload.putInt(0)

        // 11. INSERT_CHILD(0, 2, 1)
        payload.put(0x03)
        payload.putLong(0)
        payload.putLong(2)
        payload.putInt(1)

        payload.flip()
        val payloadLen = payload.remaining()

        val fullBuf = ByteBuffer.allocate(16 + payloadLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x5654414E) // 'NATV'
        fullBuf.putInt(NativelyWireDecoder.ABI_VERSION) // Current mutation ABI
        fullBuf.putInt(11)
        fullBuf.putInt(payloadLen)
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    private fun buildTextUpdateBatch(nodeId: Long, newText: String): ByteBuffer {
        val payload = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN)
        val textBytes = newText.toByteArray(Charsets.UTF_8)

        // SET_PROPERTY(nodeId, "text", newText)
        payload.put(0x07)
        payload.putLong(nodeId)
        payload.putShort(4)
        payload.put("text".toByteArray(Charsets.UTF_8))
        payload.put(0x04)
        payload.putShort(textBytes.size.toShort())
        payload.put(textBytes)

        payload.flip()
        val payloadLen = payload.remaining()

        val fullBuf = ByteBuffer.allocate(16 + payloadLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x5654414E)
        fullBuf.putInt(NativelyWireDecoder.ABI_VERSION)
        fullBuf.putInt(1)
        fullBuf.putInt(payloadLen)
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    @Test
    fun testCounterInitialBatchAndMounting() {
        val batch = buildCounterBatch(0)
        val result = host.applyMutations(batch)
        assertEquals(NativelyWireError.OK, result)

        assertEquals(3, host.registry.size)
        assertTrue(host.registry[0] is NativelyViewGroup)
        assertTrue(host.registry[1] is TextView)
        assertTrue(host.registry[2] is Button)

        val textView = host.registry[1] as TextView
        val button = host.registry[2] as Button
        assertEquals("Count: 0", textView.text.toString())
        assertEquals("Increment", button.text.toString())

        // Mount content root to platform container
        val mountResult = host.mountContentRoot(0)
        assertEquals(NativelyWireError.OK, mountResult)
        assertEquals(1, rootContainer.childCount)
        assertSame(host.registry[0], rootContainer.getChildAt(0))

        // Check child hierarchy in NativelyViewGroup
        val group = host.registry[0] as NativelyViewGroup
        assertEquals(2, group.childCount)
        assertSame(textView, group.getChildAt(0))
        assertSame(button, group.getChildAt(1))
    }

    @Test
    fun testStableTextViewIdentitySurvivesCompatibleUpdates() {
        // Initial setup at Count: 0
        host.applyMutations(buildCounterBatch(0))
        host.mountContentRoot(0)

        val initialTextView = host.registry[1] as TextView
        assertNotNull(initialTextView)
        assertEquals("Count: 0", initialTextView.text.toString())

        // Apply compatible text-property update: "Count: 1"
        val updateBatch = buildTextUpdateBatch(1, "Count: 1")
        val updateResult = host.applyMutations(updateBatch)
        assertEquals(NativelyWireError.OK, updateResult)

        // Native TextView identity MUST remain stable - NO recreation!
        val updatedTextView = host.registry[1] as TextView
        assertSame("TextView instance must survive compatible property updates", initialTextView, updatedTextView)
        assertEquals("Count: 1", updatedTextView.text.toString())

        // Compatible update to "Count: 2"
        host.applyMutations(buildTextUpdateBatch(1, "Count: 2"))
        val secondUpdatedTextView = host.registry[1] as TextView
        assertSame("TextView instance must remain identical across multiple updates", initialTextView, secondUpdatedTextView)
        assertEquals("Count: 2", secondUpdatedTextView.text.toString())
    }

    @Test
    fun testDartOwnedStructuralGeometry() {
        host.applyMutations(buildCounterBatch(0))

        // In density 2.0:
        // Text: (0, 0, 200, 50) -> (0, 0, 400, 100)
        // Button: (0, 70, 200, 50) -> (0, 140, 400, 100)
        val textView = host.registry[1] as TextView
        val button = host.registry[2] as Button

        val textLp = textView.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(0, textLp.x)
        assertEquals(0, textLp.y)
        assertEquals(400, textLp.width)
        assertEquals(100, textLp.height)

        val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(0, buttonLp.x)
        assertEquals(140, buttonLp.y)
        assertEquals(400, buttonLp.width)
        assertEquals(100, buttonLp.height)
    }

    @Test
    fun testEnforcesMainThreadMutations() {
        var isMainThread = false
        val offThreadHost = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { isMainThread }
        )
        offThreadHost.rootView = rootContainer

        // Off thread execution must fail with THREAD_VIOLATION
        val result = offThreadHost.applyMutations(buildCounterBatch(0))
        assertEquals(NativelyWireError.THREAD_VIOLATION, result)
        assertEquals(0, offThreadHost.registry.size)

        // Switch to main thread
        isMainThread = true
        val mainResult = offThreadHost.applyMutations(buildCounterBatch(0))
        assertEquals(NativelyWireError.OK, mainResult)
        assertEquals(3, offThreadHost.registry.size)
    }

    @Test
    fun testStartupReadinessGuard() {
        val notReadyHost = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { true }
        )
        // rootView is null, host is not ready
        assertEquals(false, notReadyHost.isHostReady)

        val result = notReadyHost.applyMutations(buildCounterBatch(0))
        assertEquals(NativelyWireError.HOST_NOT_READY, result)
        assertEquals(0, notReadyHost.registry.size)

        val mountResult = notReadyHost.mountContentRoot(0)
        assertEquals(NativelyWireError.HOST_NOT_READY, mountResult)

        // Set root view -> host is now ready
        notReadyHost.rootView = rootContainer
        assertEquals(true, notReadyHost.isHostReady)

        val successResult = notReadyHost.applyMutations(buildCounterBatch(0))
        assertEquals(NativelyWireError.OK, successResult)
        assertEquals(3, notReadyHost.registry.size)
    }

    @Test
    fun testTwoPhaseCommitAtomicity() {
        // Construct a batch where an invalid mutation occurs at the end
        val payload = ByteBuffer.allocate(512).order(ByteOrder.LITTLE_ENDIAN)

        // Valid: Create node 10
        payload.put(0x01)
        payload.putLong(10)
        payload.putShort(6)
        payload.put("UIView".toByteArray(Charsets.UTF_8))

        // Invalid: Duplicate create node 10!
        payload.put(0x01)
        payload.putLong(10)
        payload.putShort(6)
        payload.put("UIView".toByteArray(Charsets.UTF_8))

        payload.flip()
        val payloadLen = payload.remaining()

        val fullBuf = ByteBuffer.allocate(16 + payloadLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x5654414E)
        fullBuf.putInt(NativelyWireDecoder.ABI_VERSION)
        fullBuf.putInt(2)
        fullBuf.putInt(payloadLen)
        fullBuf.put(payload)
        fullBuf.flip()

        val result = host.applyMutations(fullBuf)
        assertEquals(NativelyWireError.DUPLICATE_NODE_ID, result)

        // Atomicity: Phase A validation failure leaves registry completely untouched!
        assertEquals(0, host.registry.size)
    }

    @Test
    fun testRetainedFrameAndFillCommitAtomically() {
        host.density = 1f
        val parent = 91L
        val start = 92L
        val end = 93L
        val active = NativelyValue.ColorValue(0xff004466L)
        val inactive = NativelyValue.ColorValue(0xffaabbccL)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(parent, "UIView"),
            NativelyCommand.CreateNode(start, "UIView"),
            NativelyCommand.CreateNode(end, "UIView"),
            NativelyCommand.InsertChild(parent, start, 0),
            NativelyCommand.InsertChild(parent, end, 1),
            NativelyCommand.SetFrame(start, 0.0, 0.0, 24.0, 8.0),
            NativelyCommand.SetFrame(end, 28.0, 0.0, 8.0, 8.0),
            NativelyCommand.SetProperty(start, "backgroundColor", active),
            NativelyCommand.SetProperty(end, "backgroundColor", inactive),
        ))))
        val first = host.registry.getValue(start)
        val second = host.registry.getValue(end)

        val transition = listOf(
            NativelyCommand.SetFrame(start, 0.0, 0.0, 16.0, 8.0),
            NativelyCommand.SetFrame(end, 20.0, 0.0, 16.0, 8.0),
            NativelyCommand.SetProperty(start, "backgroundColor", inactive),
            NativelyCommand.SetProperty(end, "backgroundColor", active),
        )
        val invalid = transition.dropLast(1) +
            NativelyCommand.SetProperty(end, "backgroundColor", NativelyValue.BoolValue(true))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(invalid)))
        assertEquals(24, first.width)
        assertEquals(28, second.left)
        assertEquals(0xff004466.toInt(), (first.background as NativelyBoxDecorationDrawable).backgroundColor)
        assertEquals(0xffaabbcc.toInt(), (second.background as NativelyBoxDecorationDrawable).backgroundColor)

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(transition)))
        assertSame(first, host.registry[start])
        assertSame(second, host.registry[end])
        assertEquals(16, first.width)
        assertEquals(20, second.left)
        assertEquals(16, second.width)
        assertEquals(0xffaabbcc.toInt(), (first.background as NativelyBoxDecorationDrawable).backgroundColor)
        assertEquals(0xff004466.toInt(), (second.background as NativelyBoxDecorationDrawable).backgroundColor)
    }

    @Test
    fun testButtonEnabledUsesExistingPropertyAndEventLifetime() {
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(20L, "UIButton"),
            NativelyCommand.CreateNode(21L, "UITextField"),
            NativelyCommand.SetProperty(20L, "title", NativelyValue.StringValue("Save")),
            NativelyCommand.SetProperty(20L, "enabled", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(21L, "enabled", NativelyValue.BoolValue(false)),
            NativelyCommand.RegisterEvent(20L, "onPressed"),
        ))))
        val button = host.registry[20L] as Button
        val editor = host.registry[21L]!!
        var calls = 0
        host.eventDispatcher = { _, _, _ -> calls++ }
        assertEquals(0, host.triggerEvent(20L, "onPressed"))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(20L, "onPressed"),
            NativelyCommand.SetProperty(20L, "enabled", NativelyValue.BoolValue(false)),
        ))))
        assertSame(button, host.registry[20L])
        assertFalse(button.isEnabled)
        assertFalse(button.hasOnClickListeners())
        assertFalse(editor.isEnabled)
        assertEquals(-1, host.triggerEvent(20L, "onPressed"))
        assertEquals(1, calls)

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(20L, "enabled", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(20L, "title", NativelyValue.StringValue("Saved")),
            NativelyCommand.SetProperty(21L, "enabled", NativelyValue.NullValue),
            NativelyCommand.RegisterEvent(20L, "onPressed"),
        ))))
        assertSame(button, host.registry[20L])
        assertTrue(button.isEnabled)
        assertTrue(button.hasOnClickListeners())
        assertTrue(editor.isEnabled)
        assertEquals("Saved", button.text.toString())
        assertEquals(0, host.triggerEvent(20L, "onPressed"))
        assertEquals(2, calls)
    }

    @Test
    fun testButtonEnabledValidationRemainsAtomicAndControlSpecific() {
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(20L, "UIButton"),
            NativelyCommand.SetProperty(20L, "title", NativelyValue.StringValue("Save")),
            NativelyCommand.SetProperty(20L, "enabled", NativelyValue.BoolValue(true)),
        ))))
        val button = host.registry[20L] as Button
        for (value in listOf(NativelyValue.StringValue("false"), NativelyValue.IntValue(0L), NativelyValue.DoubleValue(0.0))) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(20L, "title", NativelyValue.StringValue("Must not apply")),
                NativelyCommand.SetProperty(20L, "enabled", value),
            ))))
            assertSame(button, host.registry[20L])
            assertEquals("Save", button.text.toString())
            assertTrue(button.isEnabled)
        }
        for (type in listOf("UIView", "UILabel")) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(listOf(
                NativelyCommand.CreateNode(22L, type),
                NativelyCommand.SetProperty(22L, "enabled", NativelyValue.BoolValue(false)),
            ))))
            assertNull(host.registry[22L])
        }
    }

    @Test
    fun testNativeButtonEventDispatchesToDart() {
        host.applyMutations(buildCounterBatch(0))
        host.mountContentRoot(0)

        val dispatchedEvents = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { nodeId, eventType, payload ->
            dispatchedEvents.add(Triple(nodeId, eventType, payload))
        }

        val button = host.registry[2] as Button
        assertNotNull(button)

        // Trigger native Android button click
        button.performClick()

        // Verify event reached the dispatcher with correct node ID and event name
        assertTrue(dispatchedEvents.any { it.first == 2L && it.second == "onPressed" })

        // Trigger programmatically via triggerEvent
        dispatchedEvents.clear()
        val triggerResult = host.triggerEvent(2, "onPressed")
        assertEquals(0, triggerResult)
        assertEquals(1, dispatchedEvents.size)
        assertEquals(2L, dispatchedEvents[0].first)
        assertEquals("onPressed", dispatchedEvents[0].second)
    }

    @Test
    fun testHostReset() {
        host.applyMutations(buildCounterBatch(0))
        host.mountContentRoot(0)
        assertEquals(3, host.registry.size)
        assertEquals(1, rootContainer.childCount)

        host.reset()

        assertEquals(0, host.registry.size)
        assertEquals(0, host.childrenMap.size)
        assertEquals(0, host.nodeParents.size)
        assertEquals(0, host.registeredEvents.size)
        assertEquals(0, rootContainer.childCount)
    }

    @Test
    @Config(shadows = [EventBridgeShadow::class])
    fun testStartupResetPreservesBridgeAndDispatchesClick() {
        val previousHost = NativelyAndroidHost.shared
        NativelyAndroidHost.shared = host
        EventBridgeShadow.events.clear()
        try {
            NativelyAndroidBridge.init(host)
            // Run the real bridge reset without replacing its restored callback.
            NativelyAndroidBridge.reset()
            assertNotNull(host.eventDispatcher)
            assertTrue(host.isHostReady)
            assertEquals(NativelyWireError.OK, host.applyMutations(buildCounterBatch(0)))
            assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

            (host.registry[2] as Button).performClick()
            assertEquals(listOf(2L to "onPressed"), EventBridgeShadow.events)
        } finally {
            host.reset()
            NativelyAndroidHost.shared = previousHost
            EventBridgeShadow.events.clear()
        }
    }

    @Test
    fun testRootRemovalAfterResetRejectsWorkUntilReattached() {
        host.reset()
        assertTrue(host.isHostReady)
        host.rootView = null
        assertEquals(false, host.isHostReady)
        assertEquals(NativelyWireError.HOST_NOT_READY, host.applyMutations(buildCounterBatch(0)))
        assertEquals(NativelyWireError.HOST_NOT_READY, host.mountContentRoot(0))
        assertTrue(host.registry.isEmpty())
        host.rootView = rootContainer
        assertEquals(NativelyWireError.OK, host.applyMutations(buildCounterBatch(0)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(0))
    }

    @Test
    fun testRejectsAncestorCycleBeforeChangingLiveHierarchy() {
        // Independent wire fixture: two containers and A -> B, then B -> A.
        val payload = ByteBuffer.allocate(128).order(ByteOrder.LITTLE_ENDIAN)
        for (id in listOf(10L, 11L)) {
            payload.put(1.toByte()).putLong(id).putShort(6.toShort())
            payload.put("UIView".toByteArray(Charsets.UTF_8))
        }
        payload.put(3.toByte()).putLong(10).putLong(11).putInt(0)
        payload.put(3.toByte()).putLong(11).putLong(10).putInt(0)
        val batch = ByteBuffer.allocate(16 + payload.position()).order(ByteOrder.LITTLE_ENDIAN)
        batch.putInt(0x5654414e).putInt(NativelyWireDecoder.ABI_VERSION).putInt(4).putInt(payload.position())
        payload.flip()
        batch.put(payload).flip()
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(batch))
        assertTrue(host.registry.isEmpty())
        assertTrue(host.nodeParents.isEmpty())
        assertTrue(host.childrenMap.isEmpty())
        assertEquals(0, rootContainer.childCount)
    }

    @Test
    fun testRejectsInsertChildIntoNonContainerParent() {
        // Create a TextView (node 1) and attempt to insert another node into it
        val payload = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN)

        // CREATE_NODE(1, "TextView")
        payload.put(0x01)
        payload.putLong(1)
        payload.putShort(8)
        payload.put("TextView".toByteArray(Charsets.UTF_8))

        // CREATE_NODE(2, "Button")
        payload.put(0x01)
        payload.putLong(2)
        payload.putShort(6)
        payload.put("Button".toByteArray(Charsets.UTF_8))

        // INSERT_CHILD(parentId: 1, childId: 2, index: 0) -> parent is a TextView, NOT a container!
        payload.put(0x03)
        payload.putLong(1)
        payload.putLong(2)
        payload.putInt(0)

        val header = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        header.put(0x4E.toByte())
        header.put(0x41.toByte())
        header.put(0x54.toByte())
        header.put(0x56.toByte())
        header.putInt(NativelyWireDecoder.ABI_VERSION)
        header.putInt(3)
        header.putInt(payload.position())

        val fullBuf = ByteBuffer.allocate(16 + payload.position()).order(ByteOrder.LITTLE_ENDIAN)
        header.flip()
        payload.flip()
        fullBuf.put(header)
        fullBuf.put(payload)
        fullBuf.flip()

        val result = host.applyMutations(fullBuf)
        // Must reject during Phase A validation with INVALID_PARENT
        assertEquals(NativelyWireError.INVALID_PARENT, result)
        // Host state must remain untouched
        assertEquals(0, host.registry.size)
    }

    @Test
    fun testStackNativeLayoutAcceptance() {
        host.density = 1.0f

        // Binary wire batch produced by Dart Stack layout kernel and BinaryMutationBatchEncoder
        val initialBatch = byteArrayOf(
            78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 21.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 71.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 86.toByte(), 105.toByte(), 101.toByte(), 119.toByte(), 1.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 66.toByte(), 117.toByte(), 116.toByte(), 116.toByte(), 111.toByte(), 110.toByte(), 6.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 105.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 84.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 32.toByte(), 103.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-128).toByte(), 109.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 70.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 116.toByte(), 105.toByte(), 116.toByte(), 108.toByte(), 101.toByte(), 4.toByte(), 6.toByte(), 0.toByte(), 84.toByte(), 97.toByte(), 112.toByte(), 32.toByte(), 77.toByte(), 101.toByte(), 8.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 111.toByte(), 110.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 115.toByte(), 115.toByte(), 101.toByte(), 100.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte()
        )

        val initialBuf = ByteBuffer.wrap(initialBatch.copyOf()).order(ByteOrder.LITTLE_ENDIAN)
        initialBuf.putInt(4, NativelyWireDecoder.ABI_VERSION)
        initialBuf.position(0)
        val initialRes = host.applyMutations(initialBuf)
        assertEquals(NativelyWireError.OK, initialRes)
        assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

        // Virtualization: exactly 4 native nodes exist (Stack and Positioned produce 0 native views)
        assertEquals(4, host.registry.size)
        val root = host.registry[0] as NativelyViewGroup
        val background = host.registry[1] as TextView
        val overlay = host.registry[2] as TextView
        val button = host.registry[3] as Button

        // Overlapping child order in ViewGroup: [background, overlay, button]
        assertEquals(3, root.childCount)
        assertSame(background, root.getChildAt(0))
        assertSame(overlay, root.getChildAt(1))
        assertSame(button, root.getChildAt(2))

        // Verify exact Dart-computed Stack frames:
        val bgLp = background.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(50, bgLp.x)
        assertEquals(100, bgLp.y)
        assertEquals(200, bgLp.width)
        assertEquals(100, bgLp.height)
        assertEquals("Background Layer: 0", background.text.toString())

        val overlayLp = overlay.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(20, overlayLp.x)
        assertEquals(50, overlayLp.y)
        assertEquals(80, overlayLp.width)
        assertEquals(20, overlayLp.height)
        assertEquals("Overlay: 0", overlay.text.toString())

        val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(185, buttonLp.x)
        assertEquals(236, buttonLp.y)
        assertEquals(100, buttonLp.width)
        assertEquals(44, buttonLp.height)
        assertEquals("Tap Me", button.text.toString())

        // Verify button click event
        var eventFired = false
        host.eventDispatcher = { nodeId, eventType, _ ->
            if (nodeId == 3L && eventType == "onPressed") {
                eventFired = true
            }
        }
        assertTrue(button.performClick())
        assertTrue(eventFired)

        // Apply update batch: text updates on Background and Overlay
        val updateBatch = byteArrayOf(
            78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 65.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 49.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 49.toByte()
        )
        val updateBuf = ByteBuffer.wrap(updateBatch.copyOf()).order(ByteOrder.LITTLE_ENDIAN)
        updateBuf.putInt(4, NativelyWireDecoder.ABI_VERSION)
        updateBuf.position(0)
        val updateRes = host.applyMutations(updateBuf)
        assertEquals(NativelyWireError.OK, updateRes)

        // Verify view retention (0 recreations)
        assertSame(root, host.registry[0])
        assertSame(background, host.registry[1])
        assertSame(overlay, host.registry[2])
        assertSame(button, host.registry[3])
        assertEquals(4, host.registry.size)

        // Verify updated text while frames remain untouched
        assertEquals("Background Layer: 1", background.text.toString())
        assertEquals("Overlay: 1", overlay.text.toString())

        val buttonLpAfter = button.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(185, buttonLpAfter.x)
        assertEquals(236, buttonLpAfter.y)
        assertEquals(100, buttonLpAfter.width)
        assertEquals(44, buttonLpAfter.height)

        val bgLpAfter = background.layoutParams as NativelyViewGroup.LayoutParams
        assertEquals(50, bgLpAfter.x)
        assertEquals(100, bgLpAfter.y)
        assertEquals(200, bgLpAfter.width)
        assertEquals(100, bgLpAfter.height)

        host.reset()
    }

    @Test fun subtitleRejectsUnadmittedFieldsAndInvalidPartialMetricsAtomically() {
        for ((name, value) in listOf(
            "textAlign" to NativelyValue.IntValue(1), "text" to NativelyValue.IntValue(1),
            "fontSize" to NativelyValue.DoubleValue(Double.POSITIVE_INFINITY),
            "fontSize" to NativelyValue.DoubleValue(4097.0),
            "fontWeight" to NativelyValue.IntValue(450), "textDirection" to NativelyValue.IntValue(2)
        )) {
            val result = host.applyMutations(buildBatch(listOf(
                NativelyCommand.CreateNode(901L, "AppBar"),
                NativelyCommand.SetProperty(901L, "appBarSubtitle.$name", value)
            )))
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, result)
            assertNull(host.registry[901L])
        }
    }

    private fun buildBatch(commands: List<NativelyCommand>): ByteBuffer {
        val payload = ByteBuffer.allocate(32768).order(ByteOrder.LITTLE_ENDIAN)
        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.MenuActive -> {
                    payload.put(0x10)
                    payload.putLong(cmd.id)
                    payload.putLong(cmd.owner)
                    payload.put(if (cmd.active) 1.toByte() else 0.toByte())
                }
                is NativelyCommand.SearchActive -> {
                    payload.put(0x0f)
                    payload.putLong(cmd.id)
                    payload.put(if (cmd.active) 1.toByte() else 0.toByte())
                }
                is NativelyCommand.Navigation -> error("Use literal navigation ABI fixtures")
                is NativelyCommand.PublicationOpen -> error("Use literal publication ABI fixtures")
                is NativelyCommand.PublicationStage -> error("Use literal publication ABI fixtures")
                is NativelyCommand.PublicationPublish -> error("Use literal publication ABI fixtures")
                is NativelyCommand.PublicationAbort -> error("Use literal publication ABI fixtures")
                is NativelyCommand.PublicationQueryStatus -> error("Use literal publication ABI fixtures")
                is NativelyCommand.CreateNode -> {
                    payload.put(0x01)
                    payload.putLong(cmd.id)
                    val bytes = cmd.type.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.DeleteNode -> {
                    payload.put(0x02)
                    payload.putLong(cmd.id)
                }
                is NativelyCommand.InsertChild -> {
                    payload.put(0x03)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.index)
                }
                is NativelyCommand.RemoveChild -> {
                    payload.put(0x05)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                }
                is NativelyCommand.SetFrame -> {
                    payload.put(0x06)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.x)
                    payload.putDouble(cmd.y)
                    payload.putDouble(cmd.width)
                    payload.putDouble(cmd.height)
                }
                is NativelyCommand.SetProperty -> {
                    payload.put(0x07)
                    payload.putLong(cmd.id)
                    val nBytes = cmd.name.toByteArray(Charsets.UTF_8)
                    payload.putShort(nBytes.size.toShort())
                    payload.put(nBytes)
                    when (val v = cmd.value) {
                        is NativelyValue.ExtendedColorValue -> error("Legacy test encoder requires an explicit ADR-0078 color fixture")
                        is NativelyValue.NullValue -> payload.put(0x00)
                        is NativelyValue.BoolValue -> {
                            payload.put(0x01)
                            payload.put(if (v.value) 1.toByte() else 0.toByte())
                        }
                        is NativelyValue.IntValue -> {
                            payload.put(0x02)
                            payload.putLong(v.value)
                        }
                        is NativelyValue.DoubleValue -> {
                            payload.put(0x03)
                            payload.putDouble(v.value)
                        }
                        is NativelyValue.StringValue -> {
                            payload.put(0x04)
                            val sBytes = v.value.toByteArray(Charsets.UTF_8)
                            payload.putShort(sBytes.size.toShort())
                            payload.put(sBytes)
                        }
                        is NativelyValue.RectValue -> {
                            payload.put(0x05)
                            payload.putDouble(v.x)
                            payload.putDouble(v.y)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.SizeValue -> {
                            payload.put(0x06)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.ColorValue -> {
                            payload.put(0x07)
                            payload.putInt(v.argb.toInt())
                        }
                        is NativelyValue.AttributedTextValue -> {
                            payload.put(0x08)
                            val tBytes = v.value.text.toByteArray(Charsets.UTF_8)
                            payload.putShort(tBytes.size.toShort())
                            payload.put(tBytes)
                            payload.putShort(v.value.runs.size.toShort())
                            for (r in v.value.runs) {
                                payload.putInt(r.start.toInt())
                                payload.putInt(r.end.toInt())
                                payload.putDouble(r.fontSize)
                                payload.putShort(r.fontWeight.toShort())
                                payload.put(r.fontStyle.toByte())
                                if (r.color != null) {
                                    payload.put(1.toByte())
                                    payload.putInt(r.color.toInt())
                                } else {
                                    payload.put(0.toByte())
                                }
                                val famBytes = r.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
                                payload.putShort(famBytes.size.toShort())
                                payload.put(famBytes)
                            }
                        }
                    }
                }
                is NativelyCommand.MoveChild -> {
                    payload.put(0x04)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.newIndex)
                }
                is NativelyCommand.RegisterEvent -> {
                    payload.put(0x08)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.UnregisterEvent -> {
                    payload.put(0x09)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.ScrollTo -> {
                    payload.put(0x0A)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.offset)
                    payload.put(if (cmd.animated) 1.toByte() else 0.toByte())
                    if (cmd.animated) {
                        payload.putInt(cmd.durationMicros.toInt())
                        payload.put(cmd.curveId.toByte())
                    }
                }
                is NativelyCommand.CorrectScrollOffset -> {
                    payload.put(0x0E)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.delta)
                }
                is NativelyCommand.EnsureVisible -> {
                    payload.put(0x0B)
                    payload.putLong(cmd.id)
                    listOf(
                        cmd.descendantX,
                        cmd.descendantY,
                        cmd.descendantWidth,
                        cmd.descendantHeight,
                        cmd.paddingLeft,
                        cmd.paddingTop,
                        cmd.paddingRight,
                        cmd.paddingBottom,
                        cmd.viewportInsetLeft,
                        cmd.viewportInsetTop,
                        cmd.viewportInsetRight,
                        cmd.viewportInsetBottom
                    ).forEach(payload::putDouble)
                    payload.put(if (cmd.animated) 1.toByte() else 0.toByte())
                    if (cmd.animated) {
                        payload.putInt(cmd.durationMicros.toInt())
                        payload.put(cmd.curveId.toByte())
                    }
                }
            }
        }
        payload.flip()
        val payloadLen = payload.remaining()
        val fullBuf = ByteBuffer.allocate(16 + payloadLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x5654414E)
        fullBuf.putInt(NativelyWireDecoder.ABI_VERSION)
        fullBuf.putInt(commands.size)
        fullBuf.putInt(payloadLen)
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    @Test
    fun retainedActionSubtreeKeepsItsNativeParentLayoutParams() {
        val commands = listOf(
            NativelyCommand.CreateNode(980, "AppBar"),
            NativelyCommand.CreateNode(981, "AppBarIconButton"),
            NativelyCommand.CreateNode(982, "UIView"),
            NativelyCommand.SetProperty(981, "hostedSubtreeRoot", NativelyValue.IntValue(982)),
            NativelyCommand.SetProperty(981, "hostedSubtreeMode", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(981, "hostedStatusText", NativelyValue.StringValue("Status")),
            NativelyCommand.SetProperty(982, "hostedPreferredWidth", NativelyValue.DoubleValue(32.0)),
            NativelyCommand.SetProperty(982, "hostedPreferredHeight", NativelyValue.DoubleValue(32.0)),
            NativelyCommand.RegisterEvent(982, "hostedBounds"),
            NativelyCommand.InsertChild(980, 981, 0),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val bar = host.registry.getValue(980) as NativelyAppBar
        val slot = host.nativeItem(981)!!.actionView!!
        fun layoutBar() {
            bar.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(240, View.MeasureSpec.AT_MOST))
            bar.layout(0, 0, bar.measuredWidth, bar.measuredHeight)
        }
        layoutBar()
        val parent = slot.parent
        val placement = slot.layoutParams
        assertTrue(parent is androidx.appcompat.widget.ActionMenuView)
        assertTrue(placement is androidx.appcompat.widget.ActionMenuView.LayoutParams)

        // An unrelated commit must not replace the layout contract installed
        // by the native action-menu presenter for this retained child.
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetFrame(982, 0.0, 0.0, 32.0, 32.0),
        ))))
        assertSame(slot, host.nativeItem(981)!!.actionView)
        assertSame(parent, slot.parent)
        assertSame(placement, slot.layoutParams)
        layoutBar()
    }

    @Test
    fun subtreeAssociationsRejectMalformedFinalGraphsBeforeEffects() {
        val initial = listOf(
            NativelyCommand.CreateNode(980, "AppBar"),
            NativelyCommand.CreateNode(981, "UIView"),
            NativelyCommand.CreateNode(982, "UILabel"),
            NativelyCommand.InsertChild(981, 982, 0),
            NativelyCommand.RegisterEvent(981, "hostedBounds"),
            NativelyCommand.SetProperty(980, "appBarTitleRoot", NativelyValue.IntValue(981)))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        val root = host.registry.getValue(981)
        val invalid = listOf(
            listOf(NativelyCommand.SetProperty(981, "hostedPreferredWidth", NativelyValue.DoubleValue(32.0))),
            listOf(NativelyCommand.SetProperty(980, "appBarTitleSize", NativelyValue.IntValue(2))),
            listOf(NativelyCommand.SetProperty(980, "appBarTitle.text", NativelyValue.StringValue("Conflict"))),
            listOf(NativelyCommand.SetProperty(980, "appBarTitleRoot", NativelyValue.IntValue(999))),
            listOf(NativelyCommand.RegisterEvent(982, "onTap")),
            listOf(NativelyCommand.CreateNode(983, "AppBar"),
                NativelyCommand.SetProperty(983, "appBarTitleRoot", NativelyValue.IntValue(981))),
            listOf(NativelyCommand.SetProperty(981, "hostedPreferredWidth", NativelyValue.DoubleValue(Double.NaN)),
                NativelyCommand.SetProperty(981, "hostedPreferredHeight", NativelyValue.DoubleValue(32.0))))
        for (commands in invalid) {
            assertNotEquals(NativelyWireError.OK, host.applyMutations(buildBatch(
                listOf(NativelyCommand.SetFrame(982, 7.0, 8.0, 9.0, 10.0)) + commands)))
            assertSame(root, host.registry[981])
            assertEquals(0, host.registry.getValue(982).width)
            assertNull(host.registry[983])
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(980, "appBarTitleRoot", NativelyValue.NullValue),
            NativelyCommand.UnregisterEvent(981, "hostedBounds"),
            NativelyCommand.RemoveChild(981, 982),
            NativelyCommand.DeleteNode(982), NativelyCommand.DeleteNode(981)))))
        assertNull(root.parent)
    }

    @Test
    fun avatarImageReplacementFailureAndLateRemovalUseCurrentNode() {
        val server = java.net.ServerSocket(0, 4, java.net.InetAddress.getLoopbackAddress())
        val requests = java.util.concurrent.LinkedBlockingQueue<java.net.Socket>()
        val listener = Thread {
            try {
                repeat(4) {
                    val socket = server.accept()
                    val reader = socket.getInputStream().bufferedReader()
                    while (reader.readLine()?.isNotEmpty() == true) { }
                    requests.put(socket)
                }
            } catch (_: java.net.SocketException) { }
        }.apply { isDaemon = true; start() }
        val png = java.util.Base64.getDecoder().decode(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYPj/HwADAgH/5ncLrgAAAABJRU5ErkJggg==")
        fun response(
            socket: java.net.Socket,
            bytes: ByteArray,
            status: Int = 200,
            mayBeCancelled: Boolean = false,
        ) {
            try {
                socket.use {
                    val output = it.getOutputStream()
                    val header = ("HTTP/1.1 $status Result\r\nContent-Type: image/png\r\n" +
                        "Content-Length: ${bytes.size}\r\nConnection: close\r\n\r\n").toByteArray()
                    output.write(header + bytes)
                    output.flush()
                }
            } catch (error: java.net.SocketException) {
                // Replacement or removal may close the old connection before this write.
                if (!mayBeCancelled) throw error
            }
        }
        fun await(condition: () -> Boolean) {
            val deadline = System.nanoTime() + java.util.concurrent.TimeUnit.SECONDS.toNanos(5)
            while (!condition() && System.nanoTime() < deadline) {
                Thread.sleep(10)
                Shadows.shadowOf(Looper.getMainLooper()).idle()
            }
            assertTrue(condition())
        }
        fun provider(path: String) {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(189L, "imageUri",
                    NativelyValue.StringValue("http://127.0.0.1:${server.localPort}/$path"))))))
        }
        fun pending() = checkNotNull(requests.poll(5, java.util.concurrent.TimeUnit.SECONDS))
        try {
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                NativelyCommand.CreateNode(189L, "UIView"),
                NativelyCommand.SetFrame(189L, 0.0, 0.0, 32.0, 32.0)))))
            val view = host.registry[189L]
            provider("slow")
            val slow = pending()
            val state = host.getDecorationState(189L)!!
            assertNull(state.bitmap)
            provider("current")
            response(pending(), png)
            await { state.bitmap != null }
            val current = state.bitmap
            response(slow, "stale invalid bytes".toByteArray(), mayBeCancelled = true)
            Thread.sleep(100)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertSame(current, state.bitmap)
            assertNull(state.imageError)
            assertSame(view, host.registry[189L])
            provider("failure")
            assertNull(state.bitmap)
            response(pending(), byteArrayOf(), 503)
            await { state.imageError != null }
            assertTrue(state.imageError!!.contains("503"))
            provider("removed")
            val removed = pending()
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(NativelyCommand.DeleteNode(189L)))))
            response(removed, png, mayBeCancelled = true)
            Thread.sleep(100)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertNull(host.registry[189L])
            assertNull(state.bitmap)
        } finally {
            server.close()
            listener.join(1000)
        }
    }

    @Test
    fun testInvalidDecorationAssetRecordsActionableImageError() {
        var diagnosticType: String? = null
        var diagnosticPayload: ByteArray? = null
        // reset() intentionally clears the native-to-Dart dispatcher, so install
        // the test callback only after resetting host state.
        host.reset()
        host.eventDispatcher = { _, eventType, payload ->
            diagnosticType = eventType
            diagnosticPayload = payload
        }

        val commands = listOf(
            NativelyCommand.CreateNode(190L, "UIView"),
            NativelyCommand.SetFrame(190L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(
                190L,
                "imageUri",
                NativelyValue.StringValue("asset://definitely_missing_phase9_asset.png")
            )
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val state = host.getDecorationState(190L)
        assertNotNull(state)
        assertEquals(null, state?.bitmap)
        assertNotNull(state?.imageError)
        assertTrue(state!!.imageError!!.contains("definitely_missing_phase9_asset.png"))
        assertTrue(state.imageError!!.contains("natively.assets"))
        assertEquals("__natively_diagnostic__", diagnosticType)
        assertTrue(
            diagnosticPayload?.toString(Charsets.UTF_8)?.contains("definitely_missing_phase9_asset.png") == true
        )
    }

    @Test
    fun testInvalidDecorationMemoryImageRecordsActionableImageError() {
        host.reset()
        val commands = listOf(
            NativelyCommand.CreateNode(191L, "UIView"),
            NativelyCommand.SetFrame(191L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(
                191L,
                "imageUri",
                NativelyValue.StringValue("memory:not-valid-base64@@")
            )
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val state = host.getDecorationState(191L)
        assertNotNull(state)
        assertEquals(null, state?.bitmap)
        assertNotNull(state?.imageError)
        assertTrue(state!!.imageError!!.contains("MemoryImage"))
    }

    @Test
    fun testInvalidDecorationFileImageRecordsActionableImageError() {
        host.reset()
        val missingPath = "/definitely/missing/natively-phase9-image.png"
        val commands = listOf(
            NativelyCommand.CreateNode(192L, "UIView"),
            NativelyCommand.SetFrame(192L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(
                192L,
                "imageUri",
                NativelyValue.StringValue("file://$missingPath")
            )
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val state = host.getDecorationState(192L)
        assertNotNull(state)
        assertEquals(null, state?.bitmap)
        assertNotNull(state?.imageError)
        assertTrue(state!!.imageError!!.contains("FileImage"))
        assertTrue(state.imageError!!.contains(missingPath))
    }

    @Test
    fun testAndroidLinearRadialSweepGradientsAndTransforms() {
        host.reset()

        val commands = listOf(
            NativelyCommand.CreateNode(200L, "UIView"),
            NativelyCommand.SetFrame(200L, 0.0, 0.0, 200.0, 100.0),
            NativelyCommand.SetProperty(200L, "gradientType", NativelyValue.StringValue("linear,-1.0,0.0,1.0,0.0,0,1.5707963267948966")),
            NativelyCommand.SetProperty(200L, "gradientColors", NativelyValue.StringValue("4294901760,4278190335")),
            NativelyCommand.SetProperty(200L, "gradientStops", NativelyValue.StringValue("0.0,1.0"))
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)

        val state = host.getDecorationState(200L)
        assertNotNull(state)
        val drawable = state?.decorationDrawable
        assertNotNull(drawable)
        assertEquals("linear,-1.0,0.0,1.0,0.0,0,1.5707963267948966", drawable?.gradientType)
        assertEquals(2, drawable?.gradientColors?.size)

        // Radial update
        val radialCmds = listOf(
            NativelyCommand.SetProperty(200L, "gradientType", NativelyValue.StringValue("radial,0.0,0.0,0.5,0.0,0.0,0.0,0"))
        )
        host.applyMutations(buildBatch(radialCmds))
        assertEquals("radial,0.0,0.0,0.5,0.0,0.0,0.0,0", drawable?.gradientType)

        // Sweep update
        val sweepCmds = listOf(
            NativelyCommand.SetProperty(200L, "gradientType", NativelyValue.StringValue("sweep,0.0,0.0,0.0,6.283185307179586,0"))
        )
        host.applyMutations(buildBatch(sweepCmds))
        assertEquals("sweep,0.0,0.0,0.0,6.283185307179586,0", drawable?.gradientType)
    }

    @Test
    fun testAndroidMultipleShadowsAndSpread() {
        host.reset()

        val commands = listOf(
            NativelyCommand.CreateNode(201L, "UIView"),
            NativelyCommand.SetFrame(201L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(201L, "shadows", NativelyValue.StringValue("4278190080,2.0,4.0,8.0,1.0,0;4286578816,-2.0,-4.0,10.0,2.0,0"))
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)

        val state = host.getDecorationState(201L)
        assertNotNull(state)
        assertEquals(2, state?.shadows?.size)
        assertEquals(2.0, state?.shadows?.get(0)?.dx ?: 0.0, 0.001)
        assertEquals(4.0, state?.shadows?.get(0)?.dy ?: 0.0, 0.001)
        assertEquals(8.0, state?.shadows?.get(0)?.blur ?: 0.0, 0.001)
        assertEquals(1.0, state?.shadows?.get(0)?.spread ?: 0.0, 0.001)
        assertEquals(-2.0, state?.shadows?.get(1)?.dx ?: 0.0, 0.001)
        assertEquals(-4.0, state?.shadows?.get(1)?.dy ?: 0.0, 0.001)
    }

    @Test
    fun testAndroidAsymmetricBordersAndAsymmetricRadii() {
        host.reset()

        val commands = listOf(
            NativelyCommand.CreateNode(202L, "UIView"),
            NativelyCommand.SetFrame(202L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(202L, "borders", NativelyValue.StringValue("1.0,4294901760,1;2.0,4278190335,1;3.0,4278255360,1;4.0,4294967040,1")),
            NativelyCommand.SetProperty(202L, "borderRadiusCorners", NativelyValue.StringValue("4.0,4.0,8.0,8.0,12.0,12.0,16.0,16.0"))
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)

        val state = host.getDecorationState(202L)
        assertNotNull(state)
        assertEquals(4, state?.perSideBorders?.size)
        assertEquals(8, state?.borderRadiusCorners?.size)
    }

    @Test
    fun testNativelyViewGroupDefaultsToNoImplicitChildClipping() {
        val group = NativelyViewGroup(context)

        assertEquals(0, group.clipBehavior)
        assertTrue("Transparent Natively wrappers must not clip by default", !group.clipChildren)
        assertTrue("Padding must not introduce implicit clipping", !group.clipToPadding)

        group.clipBehavior = 1
        assertTrue(
            "Explicit geometry clipping must use dispatchDraw/customClipPath, not Android's rectangular clipChildren",
            !group.clipChildren
        )
        assertTrue(!group.clipToPadding)

        group.clipBehavior = 0
        assertTrue(!group.clipChildren)
        assertTrue(!group.clipToPadding)
    }

    @Test
    fun testClipNoneAllowsOverflowAndGeometryClipConstrainsIt() {
        fun render(clip: Boolean): Bitmap {
            val root = NativelyViewGroup(context)
            val parent = NativelyViewGroup(context)
            val child = View(context).apply {
                setBackgroundColor(Color.RED)
            }

            root.addView(
                parent,
                NativelyViewGroup.LayoutParams(
                    x = 20,
                    y = 20,
                    width = 100,
                    height = 100
                )
            )
            parent.addView(
                child,
                NativelyViewGroup.LayoutParams(
                    x = -20,
                    y = -20,
                    width = 80,
                    height = 80
                )
            )

            if (clip) {
                parent.customClipPath = Path().apply {
                    addRoundRect(
                        0f,
                        0f,
                        100f,
                        100f,
                        20f,
                        20f,
                        Path.Direction.CW
                    )
                }
                parent.clipBehavior = 1
            } else {
                parent.clipBehavior = 0
            }

            val exact140 = View.MeasureSpec.makeMeasureSpec(140, View.MeasureSpec.EXACTLY)
            root.measure(exact140, exact140)
            root.layout(0, 0, 140, 140)

            return Bitmap.createBitmap(140, 140, Bitmap.Config.ARGB_8888).also {
                root.draw(Canvas(it))
            }
        }

        val none = render(clip = false)
        val clipped = render(clip = true)

        // Child occupies global [0, 0]..[80, 80] while its parent starts at
        // [20, 20]. With Clip.none, pixels outside the parent's own bounds must
        // still be visible.
        assertEquals(Color.RED, none.getPixel(5, 5))

        // Explicit clipping must remove that overflow.
        assertEquals(Color.TRANSPARENT, clipped.getPixel(5, 5))

        // Content safely inside the clip remains visible.
        assertEquals(Color.RED, clipped.getPixel(60, 60))
    }

    @Test
    fun testAndroidUniformRoundedBorderPaintsAsInsideFilledRing() {
        val drawable = NativelyBoxDecorationDrawable(density = 1.0f).apply {
            backgroundColor = Color.WHITE
            borderColor = Color.BLUE
            borderWidth = 4.0f
            borderStyle = 1
            borderRadius = 16.0f
            setBounds(0, 0, 100, 60)
        }

        val bitmap = Bitmap.createBitmap(100, 60, Bitmap.Config.ARGB_8888)
        drawable.draw(Canvas(bitmap))

        fun isBlue(pixel: Int): Boolean =
            Color.blue(pixel) > 180 &&
                Color.red(pixel) < 100 &&
                Color.green(pixel) < 160

        fun isWhite(pixel: Int): Boolean =
            Color.red(pixel) > 220 &&
                Color.green(pixel) > 220 &&
                Color.blue(pixel) > 220

        // Flutter's default BorderSide is inside-aligned. The entire first
        // 4 px of the top edge should therefore be border colour.
        assertTrue(isBlue(bitmap.getPixel(50, 1)))
        assertTrue(isBlue(bitmap.getPixel(50, 3)))

        // Immediately after the 4 px ring we should be back in the white fill.
        assertTrue(isWhite(bitmap.getPixel(50, 5)))
        assertTrue(isWhite(bitmap.getPixel(50, 7)))
    }

    @Test
    fun testAndroidForegroundDecoration() {
        host.reset()

        val commands = listOf(
            NativelyCommand.CreateNode(203L, "UIView"),
            NativelyCommand.SetFrame(203L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(203L, "backgroundColor", NativelyValue.ColorValue(0x88FF0000)),
            NativelyCommand.SetProperty(203L, "isForeground", NativelyValue.BoolValue(true))
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)

        val view = host.registry[203L]
        assertNotNull(view)
        assertTrue(view?.foreground is NativelyBoxDecorationDrawable)
    }

    @Test
    fun testAndroidBackgroundBlendModesAreDeferred() {
        host.reset()
        val create = listOf(
            NativelyCommand.CreateNode(206L, "UIView"),
            NativelyCommand.SetFrame(206L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(206L, "backgroundColor", NativelyValue.ColorValue(0xFFFF0000)),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(create)))

        for (mode in 0L..28L) {
            val unsupported = listOf(
                NativelyCommand.SetProperty(206L, "backgroundBlendMode", NativelyValue.IntValue(mode)),
            )
            assertEquals(
                NativelyWireError.INVALID_PROPERTY_TYPE,
                host.applyMutations(buildBatch(unsupported)),
            )
        }
    }

    @Test
    fun testAndroidTransformRotationPivotAlignmentAndOrigin() {
        host.reset()
        host.density = 2.0f

        // 90-degree rotation matrix
        val matrixString = "0.0,1.0,0.0,0.0,-1.0,0.0,0.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,0.0,1.0"
        val commands = listOf(
            NativelyCommand.CreateNode(204L, "UIView"),
            NativelyCommand.SetFrame(204L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(204L, "transform", NativelyValue.StringValue(matrixString)),
            NativelyCommand.SetProperty(204L, "transformAlignment", NativelyValue.StringValue("0.0,0.0"))
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)

        val view = host.registry[204L]
        assertNotNull(view)
        // 90 degrees rotation
        assertEquals(90.0f, view?.rotation ?: 0f, 0.1f)
        // Scale must NOT collapse to zero!
        assertEquals(1.0f, view?.scaleX ?: 0f, 0.01f)
        assertEquals(1.0f, view?.scaleY ?: 0f, 0.01f)
        // Pivot at center: width = 200px (100 * density 2.0) -> pivotX = 100px
        assertEquals(100.0f, view?.pivotX ?: 0f, 0.1f)
        assertEquals(100.0f, view?.pivotY ?: 0f, 0.1f)
    }

    @Test
    fun testAndroidResourceCleanupOnNodeDeletion() {
        host.reset()

        val commands = listOf(
            NativelyCommand.CreateNode(205L, "UIView"),
            NativelyCommand.SetFrame(205L, 0.0, 0.0, 100.0, 100.0),
            NativelyCommand.SetProperty(205L, "gradientType", NativelyValue.StringValue("linear,-1.0,0.0,1.0,0.0,0")),
            NativelyCommand.DeleteNode(205L)
        )
        val res = host.applyMutations(buildBatch(commands))
        assertEquals(NativelyWireError.OK, res)
        org.junit.Assert.assertNull(host.getDecorationState(205L))
    }

    @Test
    fun testEnvironmentSnapshotEncoding() {
        val snapshot = NativelyEnvironmentSnapshot(
            logicalWidth = 360.0,
            logicalHeight = 640.0,
            devicePixelRatio = 2.0,
            paddingLeft = 0.0,
            paddingTop = 24.0,
            paddingRight = 0.0,
            paddingBottom = 16.0,
            viewPaddingLeft = 0.0,
            viewPaddingTop = 24.0,
            viewPaddingRight = 0.0,
            viewPaddingBottom = 16.0,
            viewInsetsLeft = 0.0,
            viewInsetsTop = 0.0,
            viewInsetsRight = 0.0,
            viewInsetsBottom = 0.0,
            systemGestureInsetsLeft = 8.0,
            systemGestureInsetsTop = 0.0,
            systemGestureInsetsRight = 8.0,
            systemGestureInsetsBottom = 16.0,
            textScaleFactor = 1.2,
            orientation = 0,
            textDirection = 1
        )
        val bytes = snapshot.encode()
        assertEquals(176, bytes.size)

        val buf = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(0x4554414E, buf.getInt(0))
        assertEquals(2, buf.getInt(4))
        assertEquals(360.0, buf.getDouble(8), 0.001)
        assertEquals(640.0, buf.getDouble(16), 0.001)
        assertEquals(2.0, buf.getDouble(24), 0.001)
        assertEquals(24.0, buf.getDouble(40), 0.001)
        assertEquals(16.0, buf.getDouble(56), 0.001)
        assertEquals(0, buf.getInt(128))
        assertEquals(1, buf.getInt(132))
        assertEquals(8.0, buf.getDouble(136), 0.001)
        assertEquals(8.0, buf.getDouble(152), 0.001)
        assertEquals(16.0, buf.getDouble(160), 0.001)
        assertEquals(1.2, buf.getDouble(168), 0.001)
    }

    @Test
    fun testPresentationMetricsDoNotReplaceApplicationRoot() {
        host.reset()
        host.density = 2.0f
        rootContainer.layout(0, 0, 800, 1600)
        host.rootView = rootContainer
        val cached = host.lastEnvironmentSnapshot
        val sheet = android.view.View(rootContainer.context)
        rootContainer.addView(sheet)
        sheet.layout(0, 1000, 800, 1600)

        val metrics = host.sampleEnvironment(sheet)
        assertEquals(400.0, metrics.logicalWidth, 0.001)
        assertEquals(300.0, metrics.logicalHeight, 0.001)
        assertEquals(1, metrics.orientation)
        org.junit.Assert.assertSame(rootContainer, host.rootView)
        assertEquals(cached, host.lastEnvironmentSnapshot)
        assertEquals(800.0, host.sampleEnvironment().logicalHeight, 0.001)
    }

    @Test
    fun presentationInsetsBelongToItsContainingWindow() {
        host.reset()
        host.density = 1f
        rootContainer.layout(0, 0, 400, 800)
        host.rootView = rootContainer
        fun insets(ime: Int) = android.view.WindowInsets.Builder()
            .setInsets(android.view.WindowInsets.Type.ime(), android.graphics.Insets.of(0, 0, 0, ime))
            .setVisible(android.view.WindowInsets.Type.ime(), ime > 0).build()
        host.currentWindowInsets = insets(300)
        var dialogInsets = insets(200)
        val dialogRoute = object : View(rootContainer.context) {
            override fun getRootWindowInsets() = dialogInsets
        }.apply { layout(0, 0, 400, 600) }
        assertEquals(200.0, host.sampleEnvironment(dialogRoute).viewInsetsBottom, 0.0)
        dialogInsets = insets(0)
        assertEquals(0.0, host.sampleEnvironment(dialogRoute).viewInsetsBottom, 0.0)
        assertEquals(300.0, host.sampleEnvironment().viewInsetsBottom, 0.0)
    }

    @Test
    fun testAndroidSampleEnvironmentAndDeduplication() {
        host.reset()
        var eventCount = 0
        var receivedEventType = ""
        var receivedPayloadSize = 0

        host.eventDispatcher = { nodeId, eventType, payload ->
            eventCount++
            receivedEventType = eventType
            receivedPayloadSize = payload?.size ?: 0
        }

        // Setting a measured rootView
        rootContainer.layout(0, 0, 800, 1600)
        host.density = 2.0f
        host.rootView = rootContainer

        assertEquals(1, eventCount)
        assertEquals("__natively_environment__", receivedEventType)
        // Application-root events use 192-byte NATE v3 (ADR-0016 Phase 15A).
        assertEquals(192, receivedPayloadSize)

        // Duplicate update should not emit an event
        val updated = host.updateEnvironment()
        org.junit.Assert.assertFalse(updated)
        assertEquals(1, eventCount)

        // Resizing rootContainer should emit an event
        rootContainer.layout(0, 0, 1600, 800)
        val updated2 = host.updateEnvironment()
        org.junit.Assert.assertTrue(updated2)
        assertEquals(2, eventCount)

        val snapshot = host.sampleEnvironment()
        assertEquals(800.0, snapshot.logicalWidth, 0.001)
        assertEquals(400.0, snapshot.logicalHeight, 0.001)
        assertEquals(1, snapshot.orientation) // Landscape
    }

    @Test
    fun testEndToEndEnvironmentLifecycleAcceptance() {
        host.reset()
        var eventCount = 0
        var receivedEventType = ""
        var receivedPayload: ByteArray? = null

        host.eventDispatcher = { nodeId, eventType, payload ->
            eventCount++
            receivedEventType = eventType
            receivedPayload = payload
        }

        // 1. Initial portrait layout: 360 x 780 dp (720 x 1560 px at density 2.0)
        rootContainer.layout(0, 0, 720, 1560)
        host.density = 2.0f
        host.rootView = rootContainer

        assertEquals(1, eventCount)
        assertEquals("__natively_environment__", receivedEventType)
        assertNotNull(receivedPayload)
        assertEquals(192, receivedPayload!!.size)

        // 2. Mount native view hierarchy: root container (5000) and child view (5001)
        // In portrait: child at x: 0, y: 48, width: 100, height: 100 dp
        val initialCommands = listOf(
            NativelyCommand.CreateNode(5000L, "UIView"),
            NativelyCommand.CreateNode(5001L, "UIView"),
            NativelyCommand.InsertChild(5000L, 5001L, 0),
            NativelyCommand.SetFrame(5000L, 0.0, 0.0, 360.0, 780.0),
            NativelyCommand.SetFrame(5001L, 0.0, 48.0, 100.0, 100.0),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initialCommands)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(5000L))

        val initialChildView = host.registry[5001L]
        assertNotNull(initialChildView)
        // In px: x: 0, y: 48 * 2 = 96, width: 200, height: 200
        assertEquals(0, initialChildView!!.left)
        assertEquals(96, initialChildView.top)
        assertEquals(200, initialChildView.width)
        assertEquals(200, initialChildView.height)

        // 3. Transition native host environment to landscape (780 x 360 dp = 1560 x 720 px)
        rootContainer.layout(0, 0, 1560, 720)
        val didUpdate = host.updateEnvironment()
        assertTrue(didUpdate)
        assertEquals(2, eventCount)
        assertEquals("__natively_environment__", receivedEventType)

        val buf = ByteBuffer.wrap(receivedPayload!!).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(1, buf.getInt(128)) // Landscape orientation

        // 4. In response to landscape event, frame mutations are applied
        // In landscape: child placed at x: 48, y: 0, width: 100, height: 100 dp
        val updateCommands = listOf(
            NativelyCommand.SetFrame(5000L, 0.0, 0.0, 780.0, 360.0),
            NativelyCommand.SetFrame(5001L, 48.0, 0.0, 100.0, 100.0),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(updateCommands)))

        // 5. Retained native View identity remains unchanged!
        val updatedChildView = host.registry[5001L]
        assertSame(initialChildView, updatedChildView)
        // In px: x: 48 * 2 = 96, y: 0, width: 200, height: 200
        assertEquals(96, updatedChildView!!.left)
        assertEquals(0, updatedChildView.top)

        host.reset()
    }

    @Test
    fun testAndroidBridgeGetEnvironment() {
        host.reset()
        rootContainer.layout(0, 0, 720, 1280)
        host.density = 2.0f
        host.rootView = rootContainer
        NativelyAndroidHost.shared = host

        // Root queries reserve 192-byte NATE v3; a legacy v2-sized buffer is rejected.
        assertEquals(-2, NativelyAndroidBridge.getEnvironment(ByteBuffer.allocateDirect(176)))
        val buf = ByteBuffer.allocateDirect(192).order(ByteOrder.LITTLE_ENDIAN)
        val res = NativelyAndroidBridge.getEnvironment(buf)
        assertEquals(0, res)

        assertEquals(0x4554414E, buf.getInt(0))
        assertEquals(3, buf.getInt(4))
        assertEquals(0, buf.getInt(188))
        assertEquals(360.0, buf.getDouble(8), 0.001)
        assertEquals(640.0, buf.getDouble(16), 0.001)
        assertEquals(2.0, buf.getDouble(24), 0.001)

        val smallBuf = ByteBuffer.allocateDirect(100)
        val errRes = NativelyAndroidBridge.getEnvironment(smallBuf)
        assertEquals(-2, errRes)
    }

    // ADR-0018: CORRECT_SCROLL_OFFSET is relative to the live offset and applies
    // after the batch's geometry; invalid targets are rejected before applying.
    @Test
    fun correctScrollOffsetIsRelativeAndRejectsInvalidTargets() {
        host.reset()
        host.density = 2.0f
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(9300L, "UIScrollView"),
            NativelyCommand.SetFrame(9300L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9300L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9300L, "contentHeight", NativelyValue.DoubleValue(5000.0)),
            NativelyCommand.CreateNode(9301L, "UIView")
        ))))
        val scroll = host.registry[9300L] as NativelyScrollView
        scroll.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scroll.layout(0, 0, 780, 1688)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.ScrollTo(9300L, 1000.0, false)
        ))))
        // The live offset moved since Dart's last observation: the shift still lands.
        scroll.scrollTo(0, 2080)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CorrectScrollOffset(9300L, 112.0),
            NativelyCommand.SetProperty(9300L, "contentHeight", NativelyValue.DoubleValue(5112.0)),
            NativelyCommand.CorrectScrollOffset(9300L, -12.0)
        ))))
        assertEquals((1040 + 100) * 2, scroll.scrollY)

        assertEquals(NativelyWireError.UNKNOWN_NODE_ID, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CorrectScrollOffset(9999L, 1.0)))))
        assertEquals(NativelyWireError.UNSUPPORTED_VIEW_TYPE, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CorrectScrollOffset(9301L, 1.0)))))
        assertEquals(NativelyWireError.INVALID_GEOMETRY, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CorrectScrollOffset(9300L, Double.NaN)))))
        assertEquals((1040 + 100) * 2, scroll.scrollY)
        host.reset()
    }

    @Test
    fun geometryBeforeCorrectionUsesThePreBatchLiveLogicalOffset() {
        for (horizontal in listOf(false, true)) {
            for (reverse in listOf(false, true)) {
                for (rtl in listOf(false, true)) {
                    for (delta in listOf(-100.0, 100.0)) {
                        host.reset()
                        host.density = 1.0f
                        val extent = if (horizontal) "contentWidth" else "contentHeight"
                        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                            NativelyCommand.CreateNode(9300L, "UIScrollView"),
                            NativelyCommand.SetFrame(9300L, 0.0, 0.0, 200.0, 200.0),
                            NativelyCommand.SetProperty(9300L, "scrollDirection", NativelyValue.IntValue(if (horizontal) 1L else 0L)),
                            NativelyCommand.SetProperty(9300L, "reverse", NativelyValue.BoolValue(reverse)),
                            NativelyCommand.SetProperty(9300L, "textDirection", NativelyValue.IntValue(if (rtl) 0L else 1L)),
                            NativelyCommand.SetProperty(9300L, "contentWidth", NativelyValue.DoubleValue(if (horizontal) 1200.0 else 200.0)),
                            NativelyCommand.SetProperty(9300L, "contentHeight", NativelyValue.DoubleValue(if (horizontal) 200.0 else 1200.0))
                        ))))
                        val scroll = host.registry.getValue(9300L) as NativelyScrollView
                        scroll.measure(View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY),
                            View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY))
                        scroll.layout(0, 0, 200, 200)
                        val reversed = if (horizontal) rtl != reverse else reverse
                        // Live logical 400, independently mapped with the old maximum 1000.
                        val physical = if (reversed) 600 else 400
                        scroll.scrollTo(if (horizontal) physical else 0, if (horizontal) 0 else physical)
                        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(9300L, extent, NativelyValue.DoubleValue(1200.0 + delta)),
                            NativelyCommand.CorrectScrollOffset(9300L, delta)
                        ))))
                        // New logical 400 + delta; a reverse extent change cancels physically.
                        val expected = if (reversed) 600 else (400 + delta).toInt()
                        assertEquals("horizontal=$horizontal reverse=$reverse rtl=$rtl delta=$delta",
                            expected, if (horizontal) scroll.scrollX else scroll.scrollY)
                    }
                }
            }
        }
    }

    @Test
    fun leadingCorrectionTranslatesPendingPreparedDestination() {
        for (horizontal in listOf(false, true)) {
            for (reverse in listOf(false, true)) {
                for (rtl in listOf(false, true)) {
                    val scroll = NativelyScrollView(context)
                    scroll.density = 1.0f
                    scroll.scrollDirection = if (horizontal) 1 else 0
                    scroll.isReverse = reverse
                    scroll.logicalTextDirection = if (rtl) 0 else 1
                    scroll.contentWidth = if (horizontal) 1000000.0 else 200.0
                    scroll.contentHeight = if (horizontal) 200.0 else 1000000.0
                    scroll.measure(View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY))
                    scroll.layout(0, 0, 200, 200)

                    // Independent oracle: content extent minus viewport is 999800.
                    // RTL and reverse each invert the horizontal axis once.
                    val reversed = if (horizontal) rtl != reverse else reverse
                    val maximum = 999800
                    val origin = if (reversed) maximum else 0
                    scroll.scrollTo(if (horizontal) origin else 0, if (horizontal) 0 else origin)
                    scroll.preparedScrollMin = 0.0
                    scroll.preparedScrollMax = 500.0

                    for ((requested, delta) in listOf(20000.0 to 300.0, 80000.0 to -300.0,
                        15000.0 to 500.0, 4000.0 to -400.0)) {
                        val context = "horizontal=$horizontal reverse=$reverse rtl=$rtl request=$requested delta=$delta"
                        val physicalRequest = (if (reversed) maximum - requested else requested).toInt()
                        scroll.scrollTo(if (horizontal) physicalRequest else 0, if (horizontal) 0 else physicalRequest)
                        assertTrue("Async gate must hold: $context", scroll.currentLogicalOffset() != requested)

                        val corrected = requested + delta
                        val expectedPhysical = (if (reversed) maximum - corrected else corrected).toInt()
                        scroll.beginHostBatchUpdate()
                        scroll.preparedScrollMin = corrected - 250.0
                        scroll.preparedScrollMax = corrected + 250.0
                        scroll.correctOffset(delta / 2)
                        scroll.correctOffset(delta / 2)
                        scroll.endHostBatchUpdate(false)
                        assertEquals(context, corrected, scroll.currentLogicalOffset(), 0.001)
                        assertEquals(context, expectedPhysical, if (horizontal) scroll.scrollX else scroll.scrollY)

                        scroll.beginHostBatchUpdate()
                        scroll.endHostBatchUpdate(false)
                        assertEquals(context, corrected, scroll.currentLogicalOffset(), 0.001)
                        assertEquals(context, expectedPhysical, if (horizontal) scroll.scrollX else scroll.scrollY)
                    }
                }
            }
        }
    }

    @Test
    fun testScrollingNodeCreationAndJumpTo() {
        host.reset()
        host.density = 2.0f
        // 1. Create UIScrollView (id 9000), child UIView (id 9001), grandchild UIButton (id 9002)
        val initialBatch = listOf(
            NativelyCommand.CreateNode(9000L, "UIScrollView"),
            NativelyCommand.SetFrame(9000L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9000L, "scrollDirection", NativelyValue.IntValue(0L)),
            NativelyCommand.SetProperty(9000L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9000L, "contentHeight", NativelyValue.DoubleValue(2200.0)),
            NativelyCommand.CreateNode(9001L, "UIView"),
            NativelyCommand.SetFrame(9001L, 0.0, 0.0, 390.0, 2200.0),
            NativelyCommand.InsertChild(9000L, 9001L, 0),
            NativelyCommand.CreateNode(9002L, "UIButton"),
            NativelyCommand.SetFrame(9002L, 20.0, 1000.0, 350.0, 50.0),
            NativelyCommand.InsertChild(9001L, 9002L, 0)
        )
        val err = host.applyMutations(buildBatch(initialBatch))
        assertEquals(NativelyWireError.OK, err)

        val scrollView = host.registry[9000L] as? NativelyScrollView
        assertNotNull(scrollView)
        assertEquals(390.0, scrollView!!.contentWidth, 0.001)
        assertEquals(2200.0, scrollView.contentHeight, 0.001)

        val contentChild = host.registry[9001L]
        assertNotNull(contentChild)
        assertSame(contentChild, scrollView.contentContainer.getChildAt(0))

        val button = host.registry[9002L] as? Button
        assertNotNull(button)

        // Layout the scrollView viewport: 390 x 844 dp at 2.0x density = 780 x 1688 px
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        // 2. Test ScrollTo mutation (programmatic jump)
        val jumpBatch = listOf(
            NativelyCommand.ScrollTo(9000L, 250.0, false)
        )
        val jumpErr = host.applyMutations(buildBatch(jumpBatch))
        assertEquals(NativelyWireError.OK, jumpErr)

        // At 2.0x density, 250.0 dp = 500 px
        assertEquals(500, scrollView.scrollY)
        assertEquals(250.0, scrollView.currentLogicalOffset(), 0.001)

        // 3. A physical user scroll updates the native/logical offset immediately.
        // Scroll callback cadence/coalescing is covered by the dedicated native
        // drag test below; this creation/jump test must not depend on frame timing.
        scrollView.scrollTo(0, 800)
        assertEquals(800, scrollView.scrollY)
        assertEquals(400.0, scrollView.currentLogicalOffset(), 0.001)
        // 4. Retained identity: contentChild and button are still identical instances
        assertSame(contentChild, host.registry[9001L])
        assertSame(button, host.registry[9002L])

        host.reset()
    }

    @Test
    fun testEnsureVisibleUsesNativeOffsetAndTemporaryKeyboardRange() {
        host.reset()
        host.density = 2.0f
        val setup = listOf(
            NativelyCommand.CreateNode(9050L, "UIScrollView"),
            NativelyCommand.SetFrame(9050L, 0.0, 0.0, 100.0, 200.0),
            NativelyCommand.SetProperty(9050L, "contentWidth", NativelyValue.DoubleValue(100.0)),
            NativelyCommand.SetProperty(9050L, "contentHeight", NativelyValue.DoubleValue(320.0)),
            NativelyCommand.ScrollTo(9050L, 100.0, false)
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(setup)))
        val scrollView = host.registry[9050L] as NativelyScrollView
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 200, 400)
        scrollView.jumpTo(100.0, animated = false)
        scrollView.preparedScrollMin = 0.0
        scrollView.preparedScrollMax = 120.0

        val alreadyVisible = NativelyCommand.EnsureVisible(
            id = 9050L,
            descendantX = 0.0,
            descendantY = 120.0,
            descendantWidth = 100.0,
            descendantHeight = 40.0,
            paddingLeft = 20.0,
            paddingTop = 20.0,
            paddingRight = 20.0,
            paddingBottom = 20.0,
            viewportInsetLeft = 0.0,
            viewportInsetTop = 0.0,
            viewportInsetRight = 0.0,
            viewportInsetBottom = 80.0,
            animated = false
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(alreadyVisible))))
        assertEquals(200, scrollView.scrollY)
        assertEquals(0.0, scrollView.keyboardExtraEndRange, 0.001)

        val obscuredAtEnd = alreadyVisible.copy(descendantY = 280.0)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(obscuredAtEnd))))
        assertEquals(440, scrollView.scrollY)
        assertEquals(100.0, scrollView.keyboardExtraEndRange, 0.001)
        assertEquals(440, scrollView.maxScrollY)

        // Prepared content already reaches the physical end. Ordinary native
        // scrolling must be able to return through the temporary reveal range.
        scrollView.scrollTo(0, 0)
        scrollView.scrollTo(0, 440)
        assertEquals(440, scrollView.scrollY)
        assertEquals(100.0, scrollView.keyboardExtraEndRange, 0.001)

        // A partially prepared tail remains gated even with keyboard range.
        scrollView.preparedScrollMax = 80.0
        scrollView.scrollTo(0, 400)
        assertEquals(160, scrollView.scrollY)

        // Reverse offsets use the effective extent while backing stays physical.
        scrollView.isReverse = true
        scrollView.preparedScrollMax = 120.0
        scrollView.scrollTo(0, 440)
        scrollView.scrollTo(0, 0)
        assertEquals(0, scrollView.scrollY)
        scrollView.preparedScrollMin = 40.0
        scrollView.preparedScrollMax = 80.0
        scrollView.scrollTo(0, 440)
        assertEquals(160, scrollView.scrollY)
        scrollView.scrollTo(0, 0)
        assertEquals(80, scrollView.scrollY)

        scrollView.isReverse = false
        scrollView.preparedScrollMin = 0.0
        scrollView.preparedScrollMax = 120.0
        scrollView.scrollTo(0, 440)

        scrollView.clearKeyboardRangeWhenHidden()
        assertEquals(0.0, scrollView.keyboardExtraEndRange, 0.001)
        assertEquals(240, scrollView.scrollY)
        assertEquals(240, scrollView.maxScrollY)
    }

    @Test
    fun testManualOnDragAndInteractiveFallbackAfterTouchSlop() {
        for (policy in 0..2) {
            host.reset()
            val scrollView = NativelyScrollView(context).apply {
                density = 1.0f
                contentWidth = 100.0
                contentHeight = 400.0
                keyboardDismissBehavior = policy
            }
            scrollView.measure(
                View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
            )
            scrollView.layout(0, 0, 100, 200)
            var dismissals = 0
            scrollView.imeDismissHandler = { dismissals++ }

            val downTime = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(downTime, downTime, MotionEvent.ACTION_DOWN, 50f, 100f, 0)
            val smallMove = MotionEvent.obtain(downTime, downTime + 10, MotionEvent.ACTION_MOVE, 50f, 99f, 0)
            val dragMove = MotionEvent.obtain(downTime, downTime + 20, MotionEvent.ACTION_MOVE, 50f, 0f, 0)
            try {
                assertTrue(scrollView.onTouchEvent(down))
                assertTrue(scrollView.onTouchEvent(smallMove))
                assertEquals(0, dismissals)
                assertTrue(scrollView.onTouchEvent(dragMove))
                assertEquals(if (policy == 0) 0 else 1, dismissals)
                assertEquals(if (policy == 0) 0 else 1, scrollView.imeDismissRequestCount)
            } finally {
                down.recycle()
                smallMove.recycle()
                dragMove.recycle()
            }
        }
    }

    @Test
    fun testEnsureVisibleDuringActiveTouchInteractionIsDropped() {
        val scrollView = NativelyScrollView(context).apply {
            density = 1.0f
            contentWidth = 100.0
            contentHeight = 400.0
        }
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 100, 200)
        val request = NativelyEnsureVisibleRequest(
            descendantX = 0.0,
            descendantY = 300.0,
            descendantWidth = 100.0,
            descendantHeight = 40.0,
            paddingLeft = 20.0,
            paddingTop = 20.0,
            paddingRight = 20.0,
            paddingBottom = 20.0,
            viewportInsetLeft = 0.0,
            viewportInsetTop = 0.0,
            viewportInsetRight = 0.0,
            viewportInsetBottom = 80.0,
            animated = false,
            durationMicros = 250_000,
            curveId = 3
        )

        val downTime = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(downTime, downTime, MotionEvent.ACTION_DOWN, 50f, 100f, 0)
        val up = MotionEvent.obtain(downTime, downTime + 10, MotionEvent.ACTION_UP, 50f, 100f, 0)
        try {
            scrollView.onTouchEvent(down)
            scrollView.ensureVisible(request)
            assertEquals(0, scrollView.scrollY)
            scrollView.onTouchEvent(up)
            assertEquals(0, scrollView.scrollY)
        } finally {
            down.recycle()
            up.recycle()
        }
    }

    @Test
    fun testUserDragDoesNotReplayPreviousEnsureVisibleIntent() {
        val scrollView = NativelyScrollView(context).apply {
            density = 1.0f
            contentWidth = 100.0
            contentHeight = 400.0
        }
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 100, 200)
        val request = NativelyEnsureVisibleRequest(
            descendantX = 0.0,
            descendantY = 300.0,
            descendantWidth = 100.0,
            descendantHeight = 40.0,
            paddingLeft = 20.0,
            paddingTop = 20.0,
            paddingRight = 20.0,
            paddingBottom = 20.0,
            viewportInsetLeft = 0.0,
            viewportInsetTop = 0.0,
            viewportInsetRight = 0.0,
            viewportInsetBottom = 80.0,
            animated = false,
            durationMicros = 250_000,
            curveId = 3
        )
        scrollView.ensureVisible(request)
        assertEquals(240, scrollView.scrollY)

        val downTime = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(downTime, downTime, MotionEvent.ACTION_DOWN, 50f, 100f, 0)
        val move = MotionEvent.obtain(downTime, downTime + 500, MotionEvent.ACTION_MOVE, 50f, 260f, 0)
        val cancel = MotionEvent.obtain(downTime, downTime + 1000, MotionEvent.ACTION_CANCEL, 50f, 260f, 0)
        try {
            assertTrue(scrollView.onTouchEvent(down))
            assertTrue(scrollView.onTouchEvent(move))
            val userOffset = scrollView.scrollY
            assertTrue(userOffset < 240)
            assertTrue(scrollView.onTouchEvent(cancel))
            assertEquals(userOffset, scrollView.scrollY)
        } finally {
            down.recycle()
            move.recycle()
            cancel.recycle()
        }
    }

    @Test
    fun testRejectsNegativeScrollToMutation() {
        host.reset()
        val setupBatch = listOf(
            NativelyCommand.CreateNode(9100L, "UIScrollView"),
            NativelyCommand.SetFrame(9100L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9100L, "contentHeight", NativelyValue.DoubleValue(2000.0))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(setupBatch)))

        // Negative offset
        val negBatch = listOf(NativelyCommand.ScrollTo(9100L, -10.0, false))
        assertEquals(NativelyWireError.INVALID_GEOMETRY, host.applyMutations(buildBatch(negBatch)))

        // NaN offset
        val nanBatch = listOf(NativelyCommand.ScrollTo(9100L, Double.NaN, false))
        assertEquals(NativelyWireError.INVALID_GEOMETRY, host.applyMutations(buildBatch(nanBatch)))

        // Positive Infinity offset
        val infBatch = listOf(NativelyCommand.ScrollTo(9100L, Double.POSITIVE_INFINITY, false))
        assertEquals(NativelyWireError.INVALID_GEOMETRY, host.applyMutations(buildBatch(infBatch)))

        host.reset()
    }

    @Test
    fun testAnimatedScrollToExecutionAndEventDispatch() {
        host.reset()
        host.density = 2.0f
        var endReceivedOffset: Double? = null
        host.eventDispatcher = { nodeId, eventType, payload ->
            if (nodeId == 9300L && eventType == "scrollAnimationEnd" && payload != null) {
                val buf = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
                endReceivedOffset = buf.getDouble(0)
            }
        }

        val initialBatch = listOf(
            NativelyCommand.CreateNode(9300L, "UIScrollView"),
            NativelyCommand.SetFrame(9300L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9300L, "scrollDirection", NativelyValue.IntValue(0L)),
            NativelyCommand.SetProperty(9300L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9300L, "contentHeight", NativelyValue.DoubleValue(2000.0)),
            NativelyCommand.RegisterEvent(9300L, "scrollAnimationEnd")
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initialBatch)))

        val scrollView = host.registry[9300L] as NativelyScrollView
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        // Queue animated scrollTo with duration 0 (immediate jump)
        val animZeroBatch = listOf(
            NativelyCommand.ScrollTo(9300L, 200.0, true, 0L, 0)
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(animZeroBatch)))
        assertEquals(400, scrollView.scrollY)
        assertEquals(200.0, endReceivedOffset!!, 0.001)

        // Test non-zero duration sets active animator and reaches target
        scrollView.jumpTo(300.0, true, 200000L, 4)
        assertNotNull(scrollView.activeAnimator)
        // Immediate jumpTo cancels animator
        scrollView.jumpTo(100.0, false)
        assertEquals(null, scrollView.activeAnimator)
        assertEquals(100.0, scrollView.currentLogicalOffset(), 0.001)

        host.reset()
    }

    @Test
    fun testScrollAnimationInterruptionReportsActualOffsetExactlyOnce() {
        host.reset()
        host.density = 2.0f

        val scrollView = NativelyScrollView(context).apply {
            density = 2.0f
            contentWidth = 390.0
            contentHeight = 2000.0
            measure(
                View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(1600, View.MeasureSpec.EXACTLY)
            )
            layout(0, 0, 780, 1600)
        }
        val completions = mutableListOf<Double>()
        scrollView.onScrollAnimationEnd = { completions.add(it) }

        scrollView.jumpTo(600.0, true, 500_000L, 1)
        scrollView.scrollTo(0, 250)
        scrollView.cancelActiveAnimation(interruptedByUser = true)
        scrollView.cancelActiveAnimation(interruptedByUser = true)

        assertEquals(1, completions.size)
        assertEquals(125.0, completions.single(), 0.001)
        assertEquals(125.0, scrollView.currentLogicalOffset(), 0.001)

        host.reset()
    }

    @Test
    fun testProgrammaticAnimationReplacementCancelsSupersededAnimationSilently() {
        host.reset()
        host.density = 2.0f

        val scrollView = NativelyScrollView(context).apply {
            density = 2.0f
            contentWidth = 390.0
            contentHeight = 2000.0
            measure(
                View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(1600, View.MeasureSpec.EXACTLY)
            )
            layout(0, 0, 780, 1600)
        }
        var completionCount = 0
        scrollView.onScrollAnimationEnd = { completionCount++ }

        scrollView.jumpTo(300.0, true, 500_000L, 1)
        scrollView.jumpTo(600.0, true, 500_000L, 2)

        assertEquals(0, completionCount)
        scrollView.cancelActiveAnimation(interruptedByUser = false)
        assertEquals(0, completionCount)

        host.reset()
    }

    @Test
    fun testAnimatedScrollToRejectsInvalidCurve() {
        host.reset()
        val setupBatch = listOf(
            NativelyCommand.CreateNode(9400L, "UIScrollView"),
            NativelyCommand.SetFrame(9400L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9400L, "contentHeight", NativelyValue.DoubleValue(2000.0))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(setupBatch)))

        val invalidCurveBatch = listOf(
            NativelyCommand.ScrollTo(9400L, 300.0, true, 300000L, 99)
        )
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(buildBatch(invalidCurveBatch)))

        host.reset()
    }

    @Test
    fun testAndroidScrollViewTouchInterceptionAndDrag() {
        host.reset()
        host.density = 2.0f
        var receivedOffset: Double? = null
        host.eventDispatcher = { nodeId, eventType, payload ->
            if (nodeId == 9200L && eventType == "scroll" && payload != null) {
                val buf = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
                receivedOffset = buf.getDouble(0)
            }
        }

        val batch = listOf(
            NativelyCommand.CreateNode(9200L, "UIScrollView"),
            NativelyCommand.SetFrame(9200L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9200L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9200L, "contentHeight", NativelyValue.DoubleValue(2000.0)),
            NativelyCommand.RegisterEvent(9200L, "scroll")
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(batch)))

        val scrollView = host.registry[9200L] as? NativelyScrollView
        assertNotNull(scrollView)

        // Viewport: 390x844 dp at 2.0x density = 780x1688 px
        scrollView!!.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        val downTime = SystemClock.uptimeMillis()
        var eventTime = downTime

        // 1. ACTION_DOWN at (400f, 600f)
        val downEvent = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 400f, 600f, 0)
        scrollView.dispatchTouchEvent(downEvent)
        downEvent.recycle()

        assertEquals(0, scrollView.scrollY)

        // 2. ACTION_MOVE dragging upward by 150px (well exceeds touch slop)
        eventTime += 20
        val moveEvent = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 400f, 450f, 0)
        scrollView.dispatchTouchEvent(moveEvent)
        moveEvent.recycle()

        // scrollView.scrollY should have scrolled by ~150px
        assertTrue("Expected scrollY > 0 after native drag, got ${scrollView.scrollY}", scrollView.scrollY > 0)
        assertNotNull(receivedOffset)
        assertEquals(scrollView.scrollY / 2.0, receivedOffset!!, 0.5)

        // 3. ACTION_UP completes drag
        eventTime += 20
        val upEvent = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 400f, 450f, 0)
        scrollView.dispatchTouchEvent(upEvent)
        upEvent.recycle()

        host.reset()
    }

    @Test
    fun testAndroidScrollViewTouchArbitrationTapVsDrag() {
        host.reset()
        host.density = 2.0f
        val batch = listOf(
            NativelyCommand.CreateNode(9300L, "UIScrollView"),
            NativelyCommand.SetFrame(9300L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9300L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9300L, "contentHeight", NativelyValue.DoubleValue(2000.0)),
            NativelyCommand.CreateNode(9301L, "UIView"),
            NativelyCommand.SetFrame(9301L, 0.0, 0.0, 390.0, 2000.0),
            NativelyCommand.InsertChild(9300L, 9301L, 0),
            NativelyCommand.CreateNode(9302L, "UIButton"),
            NativelyCommand.SetFrame(9302L, 50.0, 100.0, 200.0, 60.0),
            NativelyCommand.InsertChild(9301L, 9302L, 0),
            NativelyCommand.CreateNode(9303L, "UITextField"),
            NativelyCommand.SetFrame(9303L, 50.0, 200.0, 200.0, 60.0),
            NativelyCommand.InsertChild(9301L, 9303L, 1)
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(batch)))

        val scrollView = host.registry[9300L] as? NativelyScrollView
        assertNotNull(scrollView)
        val button = host.registry[9302L] as? Button
        assertNotNull(button)
        val editor = host.registry[9303L] as? NativelyEditText
        assertNotNull(editor)

        var buttonClicked = false
        button!!.setOnClickListener {
            buttonClicked = true
        }

        // Layout viewport: 780x1688 px (density 2.0)
        scrollView!!.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        // Case A: A tap-sized gesture must not be intercepted by the scroll host.
        // Robolectric does not reliably synthesise a nested Button click from raw
        // parent-level MotionEvents for this unattached hierarchy, so keep this
        // unit test focused on the scroll host's arbitration decision and verify
        // the Button's click path independently. Real hierarchy gesture delivery
        // remains covered by Android instrumentation acceptance.
        var downTime = SystemClock.uptimeMillis()
        var eventTime = downTime
        val tapDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 200f, 250f, 0)
        assertFalse(
            "Tap ACTION_DOWN must not be intercepted by the scroll view",
            scrollView.onInterceptTouchEvent(tapDown)
        )
        tapDown.recycle()

        eventTime += 10
        val tapUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 200f, 250f, 0)
        assertFalse(
            "Tap ACTION_UP must not be intercepted by the scroll view",
            scrollView.onInterceptTouchEvent(tapUp)
        )
        tapUp.recycle()

        assertEquals("Tap should not scroll the view", 0, scrollView.scrollY)
        assertTrue("Button click path should remain active", button.performClick())
        assertTrue("Button click should reach its listener", buttonClicked)

        // Case B: Drag starting on button (movement > touch slop)
        buttonClicked = false
        downTime = SystemClock.uptimeMillis()
        eventTime = downTime
        val dragDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 200f, 250f, 0)
        scrollView.dispatchTouchEvent(dragDown)
        dragDown.recycle()

        // The first move crosses touch slop and transfers gesture ownership from
        // the Button to the scroll host. Android does not require that same
        // interception event to also move the viewport; the next move is the
        // first normal drag update owned by the scroll view.
        eventTime += 20
        val interceptMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 200f, 50f, 0)
        scrollView.dispatchTouchEvent(interceptMove)
        interceptMove.recycle()

        eventTime += 20
        val dragMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 200f, 20f, 0)
        scrollView.dispatchTouchEvent(dragMove)
        dragMove.recycle()

        assertTrue("Scroll view must intercept drag and scroll", scrollView.scrollY > 0)

        eventTime += 20
        val dragUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 200f, 20f, 0)
        scrollView.dispatchTouchEvent(dragUp)
        dragUp.recycle()

        assertFalse("Drag gesture must NOT trigger button click (touch arbitration)", buttonClicked)

        // Case C: a vertical drag that starts over the genuine native editor is
        // still owned by the native scroll parent once it exceeds touch slop.
        // The framework does not install a competing Dart gesture recognizer.
        scrollView.scrollTo(0, 0)
        downTime = SystemClock.uptimeMillis()
        eventTime = downTime
        val editorDragDown = MotionEvent.obtain(
            downTime,
            eventTime,
            MotionEvent.ACTION_DOWN,
            200f,
            450f,
            0
        )
        scrollView.dispatchTouchEvent(editorDragDown)
        editorDragDown.recycle()

        eventTime += 20
        val editorInterceptMove = MotionEvent.obtain(
            downTime,
            eventTime,
            MotionEvent.ACTION_MOVE,
            200f,
            250f,
            0
        )
        scrollView.dispatchTouchEvent(editorInterceptMove)
        editorInterceptMove.recycle()

        eventTime += 20
        val editorDragMove = MotionEvent.obtain(
            downTime,
            eventTime,
            MotionEvent.ACTION_MOVE,
            200f,
            200f,
            0
        )
        scrollView.dispatchTouchEvent(editorDragMove)
        editorDragMove.recycle()

        assertTrue("A drag starting on the editor must scroll its native parent", scrollView.scrollY > 0)
        assertSame("Scroll transfer must not recreate the editor", editor, host.registry[9303L])

        eventTime += 20
        val editorDragUp = MotionEvent.obtain(
            downTime,
            eventTime,
            MotionEvent.ACTION_UP,
            200f,
            200f,
            0
        )
        scrollView.dispatchTouchEvent(editorDragUp)
        editorDragUp.recycle()

        host.reset()
    }

    @Test
    fun testAndroidScrollViewMultiPointerTracking() {
        host.reset()
        host.density = 2.0f
        val batch = listOf(
            NativelyCommand.CreateNode(9400L, "UIScrollView"),
            NativelyCommand.SetFrame(9400L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9400L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9400L, "contentHeight", NativelyValue.DoubleValue(2000.0))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(batch)))

        val scrollView = host.registry[9400L] as? NativelyScrollView
        assertNotNull(scrollView)

        scrollView!!.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        val downTime = SystemClock.uptimeMillis()
        var eventTime = downTime

        // Pointer 0 down at y=600
        val p0Down = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 400f, 600f, 0)
        scrollView.dispatchTouchEvent(p0Down)
        p0Down.recycle()

        // Move pointer 0 to drag
        eventTime += 20
        val p0Move = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 400f, 500f, 0)
        scrollView.dispatchTouchEvent(p0Move)
        p0Move.recycle()
        val scrollYAfterP0 = scrollView.scrollY
        assertTrue("scrollY should be positive after drag", scrollYAfterP0 > 0)

        // Pointer 1 down (ACTION_POINTER_DOWN)
        val pointerProperties = arrayOf(
            MotionEvent.PointerProperties().apply { id = 0 },
            MotionEvent.PointerProperties().apply { id = 1 }
        )
        val pointerCoords = arrayOf(
            MotionEvent.PointerCoords().apply { x = 400f; y = 500f },
            MotionEvent.PointerCoords().apply { x = 450f; y = 700f }
        )
        eventTime += 20
        val p1Down = MotionEvent.obtain(
            downTime, eventTime,
            MotionEvent.ACTION_POINTER_DOWN or (1 shl MotionEvent.ACTION_POINTER_INDEX_SHIFT),
            2, pointerProperties, pointerCoords, 0, 0, 1f, 1f, 0, 0, 0, 0
        )
        scrollView.dispatchTouchEvent(p1Down)
        p1Down.recycle()

        // Pointer 1 moves to y=650 (drag up by 50px)
        pointerCoords[1].y = 650f
        eventTime += 20
        val p1Move = MotionEvent.obtain(
            downTime, eventTime,
            MotionEvent.ACTION_MOVE,
            2, pointerProperties, pointerCoords, 0, 0, 1f, 1f, 0, 0, 0, 0
        )
        scrollView.dispatchTouchEvent(p1Move)
        p1Move.recycle()

        // Pointer 1 goes up (ACTION_POINTER_UP)
        eventTime += 20
        val p1Up = MotionEvent.obtain(
            downTime, eventTime,
            MotionEvent.ACTION_POINTER_UP or (1 shl MotionEvent.ACTION_POINTER_INDEX_SHIFT),
            2, pointerProperties, pointerCoords, 0, 0, 1f, 1f, 0, 0, 0, 0
        )
        scrollView.dispatchTouchEvent(p1Up)
        p1Up.recycle()

        // Pointer 0 up
        eventTime += 20
        val p0Up = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 400f, 500f, 0)
        scrollView.dispatchTouchEvent(p0Up)
        p0Up.recycle()

        assertTrue("Scroll view must survive multi-pointer gesture without crash and maintain valid scrollY", scrollView.scrollY >= 0)
        host.reset()
    }

    @Test
    fun testAndroidScrollViewReverseAndRtlMapping() {
        host.reset()
        host.density = 2.0f
        val batch = listOf(
            NativelyCommand.CreateNode(9500L, "UIScrollView"),
            NativelyCommand.SetFrame(9500L, 0.0, 0.0, 390.0, 844.0),
            NativelyCommand.SetProperty(9500L, "contentWidth", NativelyValue.DoubleValue(390.0)),
            NativelyCommand.SetProperty(9500L, "contentHeight", NativelyValue.DoubleValue(2200.0)),
            NativelyCommand.SetProperty(9500L, "reverse", NativelyValue.BoolValue(true))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(batch)))

        val scrollView = host.registry[9500L] as? NativelyScrollView
        assertNotNull(scrollView)

        // Viewport: 390 x 844 dp -> 780 x 1688 px. Content: 390 x 2200 dp -> 780 x 4400 px.
        // Max scrollY px = 4400 - 1688 = 2712 px (1356 dp).
        scrollView!!.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        // Logical offset 0 on reverse: true should physically be at max (2712 px)
        assertEquals(0.0, scrollView.currentLogicalOffset(), 0.001)
        assertEquals(2712, scrollView.scrollY)

        // Jump to logical 100.0
        val jumpBatch = listOf(NativelyCommand.ScrollTo(9500L, 100.0, false))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(jumpBatch)))

        assertEquals(100.0, scrollView.currentLogicalOffset(), 0.001)
        // Physical scrollY = 2712 - (100 * 2) = 2512
        assertEquals(2512, scrollView.scrollY)

        // Switch reverse: true -> false at runtime
        val switchBatch = listOf(NativelyCommand.SetProperty(9500L, "reverse", NativelyValue.BoolValue(false)))
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(switchBatch)))

        // Logical offset 100.0 should be preserved!
        assertEquals(100.0, scrollView.currentLogicalOffset(), 0.001)
        // In normal (non-reverse) mode, physical scrollY = 100 * 2 = 200
        assertEquals(200, scrollView.scrollY)

        // Switch the same mounted scroll host to horizontal LTR. The logical
        // offset must be preserved on the new active axis and the old vertical
        // physical offset must be cleared.
        val horizontalBatch = listOf(
            NativelyCommand.SetProperty(9500L, "scrollDirection", NativelyValue.IntValue(1L)),
            NativelyCommand.SetProperty(9500L, "contentWidth", NativelyValue.DoubleValue(2000.0)),
            NativelyCommand.SetProperty(9500L, "contentHeight", NativelyValue.DoubleValue(844.0)),
            NativelyCommand.SetProperty(9500L, "textDirection", NativelyValue.IntValue(1L))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(horizontalBatch)))
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1688, View.MeasureSpec.EXACTLY)
        )
        scrollView.layout(0, 0, 780, 1688)

        assertEquals(100.0, scrollView.currentLogicalOffset(), 0.001)
        assertEquals(0, scrollView.scrollY)
        assertEquals(200, scrollView.scrollX)

        // Runtime LTR -> RTL must preserve logical 100 while remapping the
        // horizontal physical coordinate.
        val rtlBatch = listOf(
            NativelyCommand.SetProperty(9500L, "textDirection", NativelyValue.IntValue(0L))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(rtlBatch)))
        assertEquals(100.0, scrollView.currentLogicalOffset(), 0.001)
        assertEquals(0, scrollView.scrollY)
        assertEquals(scrollView.maxScrollX - 200, scrollView.scrollX)

        host.reset()
    }

    @Test
    fun testSelectableTextViewCreationAndProperties() {
        host.reset()

        var tapCount = 0
        host.eventDispatcher = { nodeId, eventType, _ ->
            if (nodeId == 701L && eventType == "onTap") tapCount++
        }

        val commands = listOf(
            NativelyCommand.CreateNode(701L, "UITextView"),
            NativelyCommand.SetFrame(701L, 0.0, 0.0, 250.0, 80.0),
            NativelyCommand.SetProperty(701L, "text", NativelyValue.StringValue("Android Selectable Text")),
            NativelyCommand.SetProperty(701L, "textColor", NativelyValue.ColorValue(-65536)),
            NativelyCommand.SetProperty(701L, "fontSize", NativelyValue.DoubleValue(18.0)),
            NativelyCommand.SetProperty(701L, "fontWeight", NativelyValue.IntValue(600L)),
            NativelyCommand.SetProperty(701L, "textAlign", NativelyValue.IntValue(2L)),
            NativelyCommand.SetProperty(701L, "interactiveSelectionEnabled", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(701L, "semanticsLabel", NativelyValue.StringValue("Selectable accessibility")),
            NativelyCommand.RegisterEvent(701L, "onTap")
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val view1 = host.registry[701L]
        assertNotNull(view1)
        assertTrue("Node 701 must keep the stable selectable native type", view1 is NativelySelectableTextView)
        val textView = view1 as TextView
        assertFalse("interactiveSelectionEnabled=false must disable native selection", textView.isTextSelectable)
        assertTrue("onTap must remain clickable while selection is disabled", textView.isClickable)
        assertEquals("Selectable accessibility", textView.contentDescription)
        assertEquals("Android Selectable Text", textView.text.toString())
        assertTrue(textView.performClick())
        assertEquals(1, tapCount)
        assertEquals(0, textView.paddingLeft)
        assertEquals(0, textView.paddingRight)
        assertEquals(0, textView.paddingTop)
        assertEquals(0, textView.paddingBottom)
        assertFalse(textView.includeFontPadding)

        // Compatible property update on same node
        val updateCmds = listOf(
            NativelyCommand.SetProperty(701L, "text", NativelyValue.StringValue("Updated Selectable Text")),
            NativelyCommand.SetProperty(701L, "textAlign", NativelyValue.IntValue(1L)),
            NativelyCommand.SetProperty(701L, "textDirection", NativelyValue.IntValue(0L)),
            NativelyCommand.SetProperty(701L, "interactiveSelectionEnabled", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(701L, "semanticsLabel", NativelyValue.StringValue("Updated accessibility"))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(updateCmds)))

        val view2 = host.registry[701L]
        assertSame("Compatible property update must preserve identical TextView instance", view1, view2)
        assertEquals("Updated Selectable Text", textView.text.toString())
        assertTrue(textView.isTextSelectable)
        assertEquals("Updated accessibility", textView.contentDescription)

        val clearSemantics = listOf(
            NativelyCommand.SetProperty(701L, "semanticsLabel", NativelyValue.NullValue)
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(clearSemantics)))
        assertNull(textView.contentDescription)

        val disableAgain = listOf(
            NativelyCommand.SetProperty(701L, "interactiveSelectionEnabled", NativelyValue.BoolValue(false))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(disableAgain)))
        assertFalse(textView.isTextSelectable)
        assertTrue("existing onTap must survive a true -> false selection toggle", textView.isClickable)
        assertTrue(textView.performClick())
        assertEquals(2, tapCount)

        // Robolectric does not reliably expose resolved TextView paragraph or
        // layout direction for this host-created view. The mutation succeeding
        // while retaining the same TextView proves the host update path; actual
        // RTL paragraph behaviour is covered by the device/emulator acceptance
        // surface where Android resolves the native view hierarchy.
        assertEquals(Gravity.RIGHT, textView.gravity and Gravity.HORIZONTAL_GRAVITY_MASK)

        // Delete node
        val deleteCmds = listOf(
            NativelyCommand.UnregisterEvent(701L, "onTap"),
            NativelyCommand.DeleteNode(701L)
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(deleteCmds)))
        assertEquals(null, host.registry[701L])
    }

    @Test
    fun testAttributedTextPropertyOnTextViewAndUITextView() {
        host.reset()
        host.density = 2.0f

        val attrText1 = NativelyAttributedText(
            text = "Hello Natively",
            runs = listOf(
                NativelyTextRun(
                    start = 0L,
                    end = 5L,
                    fontSize = 14.0,
                    fontWeight = 400,
                    fontStyle = 0,
                    color = 0xFF0000FFL, // blue
                    fontFamily = null
                ),
                NativelyTextRun(
                    start = 6L,
                    end = 14L,
                    fontSize = 22.0,
                    fontWeight = 700,
                    fontStyle = 1,
                    color = 0xFFFF0000L, // red
                    fontFamily = null
                )
            )
        )

        // Create UILabel (TextView) and UITextView (selectable TextView) with attributed text
        val commands = listOf(
            NativelyCommand.CreateNode(801L, "UILabel"),
            NativelyCommand.SetFrame(801L, 0.0, 0.0, 200.0, 50.0),
            NativelyCommand.SetProperty(801L, "text", NativelyValue.AttributedTextValue(attrText1)),
            NativelyCommand.SetProperty(801L, "textAlign", NativelyValue.IntValue(2L)),
            NativelyCommand.SetProperty(801L, "textDirection", NativelyValue.IntValue(0L)),
            NativelyCommand.SetProperty(801L, "semanticsLabel", NativelyValue.StringValue("Accessible rich label")),
            NativelyCommand.CreateNode(802L, "UITextView"),
            NativelyCommand.SetFrame(802L, 0.0, 60.0, 200.0, 50.0),
            NativelyCommand.SetProperty(802L, "text", NativelyValue.AttributedTextValue(attrText1))
        )

        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))

        val labelView = host.registry[801L] as? TextView
        val textView = host.registry[802L] as? TextView
        assertNotNull(labelView)
        assertNotNull(textView)

        assertFalse("UILabel is not selectable", labelView!!.isTextSelectable)
        assertTrue("UITextView is selectable", textView!!.isTextSelectable)
        assertEquals("Accessible rich label", labelView.contentDescription)

        // Verify labelView text is Spanned and has expected runs
        val labelSpanned = labelView.text as? Spanned
        assertNotNull("UILabel text must be Spanned", labelSpanned)
        assertEquals("Hello Natively", labelSpanned.toString())

        val labelSizes = labelSpanned!!.getSpans(0, labelSpanned.length, AbsoluteSizeSpan::class.java)
        assertEquals(2, labelSizes.size)
        // In density 2.0: 14.0 * 2 = 28px, 22.0 * 2 = 44px
        assertEquals(28, labelSizes[0].size)
        assertEquals(44, labelSizes[1].size)

        val labelColors = labelSpanned.getSpans(0, labelSpanned.length, ForegroundColorSpan::class.java)
        assertEquals(2, labelColors.size)
        assertEquals(0xFF0000FF.toInt(), labelColors[0].foregroundColor)
        assertEquals(0xFFFF0000.toInt(), labelColors[1].foregroundColor)

        // Verify textView text is Spanned
        val textSpanned = textView.text as? Spanned
        assertNotNull("UITextView text must be Spanned", textSpanned)
        assertEquals("Hello Natively", textSpanned.toString())

        // The same logical `text` property must support rich -> plain without
        // recreating the native controls or relying on property clear ordering.
        val plainCommands = listOf(
            NativelyCommand.SetProperty(801L, "text", NativelyValue.StringValue("Plain Again")),
            NativelyCommand.SetProperty(802L, "text", NativelyValue.StringValue("Plain Again"))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(plainCommands)))
        assertSame(labelView, host.registry[801L])
        assertSame(textView, host.registry[802L])
        assertEquals("Plain Again", (host.registry[801L] as TextView).text.toString())
        assertEquals("Plain Again", (host.registry[802L] as TextView).text.toString())

        // Compatible rich-text update: update node 801 and 802
        val attrText2 = NativelyAttributedText(
            text = "Updated Rich",
            runs = listOf(
                NativelyTextRun(
                    start = 0L,
                    end = 12L,
                    fontSize = 18.0,
                    fontWeight = 600,
                    fontStyle = 0,
                    color = 0xFF00FF00L, // green
                    fontFamily = null
                )
            )
        )

        val updateCommands = listOf(
            NativelyCommand.SetProperty(801L, "text", NativelyValue.AttributedTextValue(attrText2)),
            NativelyCommand.SetProperty(802L, "text", NativelyValue.AttributedTextValue(attrText2))
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(updateCommands)))

        val updatedLabel = host.registry[801L] as? TextView
        val updatedTextView = host.registry[802L] as? TextView

        assertSame("UILabel instance must be preserved across rich-text updates", labelView, updatedLabel)
        assertSame("UITextView instance must be preserved across rich-text updates", textView, updatedTextView)

        assertEquals("Updated Rich", updatedLabel!!.text.toString())
        assertEquals("Updated Rich", updatedTextView!!.text.toString())
        assertTrue("UITextView must remain selectable after rich-text update", updatedTextView.isTextSelectable)
    }

    @Test
    fun testClipboardBridgeUsesSystemClipboardWithoutStaleShadowState() {
        val previousHost = NativelyAndroidHost.shared
        NativelyAndroidHost.shared = host
        try {
            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            val testText = "Android Clipboard Text 🚀"

            assertEquals(0, NativelyAndroidBridge.clipboardSetText(testText))
            assertEquals(testText, clipboard.primaryClip?.getItemAt(0)?.text?.toString())
            assertEquals(1, NativelyAndroidBridge.clipboardHasText())
            assertEquals(testText, NativelyAndroidBridge.clipboardGetText())

            // External clipboard changes must be observed immediately.
            clipboard.setPrimaryClip(ClipData.newPlainText("external", "External Content"))
            assertEquals("External Content", NativelyAndroidBridge.clipboardGetText())

            // External clearing must not reveal a stale process-local cached value.
            clipboard.clearPrimaryClip()
            assertEquals(0, NativelyAndroidBridge.clipboardHasText())
            assertEquals(null, NativelyAndroidBridge.clipboardGetText())

            // Natively empty text follows the public clear contract.
            assertEquals(0, NativelyAndroidBridge.clipboardSetText(""))
            assertEquals(0, NativelyAndroidBridge.clipboardHasText())
            assertEquals(null, NativelyAndroidBridge.clipboardGetText())
        } finally {
            NativelyAndroidHost.shared = previousHost
        }
    }

    @Test
    fun testNativeEditableTextLifecycleAndUtf16Payload() {
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val commands = listOf(
            NativelyCommand.CreateNode(900L, "UITextField"),
            NativelyCommand.SetProperty(900L, "text", NativelyValue.StringValue("start")),
            NativelyCommand.SetProperty(900L, "keyboardType", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(900L, "numberSigned", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(900L, "textCapitalization", NativelyValue.IntValue(0)),
            NativelyCommand.RegisterEvent(900L, "edit"),
            NativelyCommand.RegisterEvent(900L, "submit"),
            NativelyCommand.RegisterEvent(900L, "focusChange"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val editor = host.registry[900L] as NativelyEditText
        assertEquals("start", editor.text.toString())
        assertTrue(editor.inputType and InputType.TYPE_NUMBER_FLAG_SIGNED != 0)

        events.clear()
        editor.setText("A😀")
        editor.setSelection(editor.text.length)
        events.clear()
        editor.afterTextChanged(editor.text)
        assertTrue(events.any { it.second == "edit" })
        val payload = events.last { it.second == "edit" }.third!!
        val bytes = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
        val utf8Length = bytes.int
        bytes.position(4 + utf8Length)
        assertEquals(3, bytes.int) // UTF-16 offset: A (1) + 😀 (2).

        editor.onEditorAction(EditorInfo.IME_ACTION_DONE)
        assertTrue(events.any { it.second == "submit" })

        val update = listOf(
            NativelyCommand.SetProperty(900L, "keyboardType", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(900L, "textCapitalization", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(900L, "textInputAction", NativelyValue.IntValue(4)),
            NativelyCommand.SetProperty(900L, "selectionBase", NativelyValue.IntValue(3)),
            NativelyCommand.SetProperty(900L, "selectionExtent", NativelyValue.IntValue(3)),
            NativelyCommand.SetProperty(900L, "composingStart", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(900L, "composingEnd", NativelyValue.IntValue(3)),
            NativelyCommand.SetProperty(900L, "obscureText", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(900L, "readOnly", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(900L, "enabled", NativelyValue.BoolValue(false)),
        )
        for (command in update) {
            assertEquals(command.toString(), NativelyWireError.OK, host.applyMutations(buildBatch(listOf(command))))
        }
        assertSame(editor, host.registry[900L])
        assertTrue(editor.inputType and InputType.TYPE_TEXT_FLAG_CAP_WORDS != 0)
        assertEquals(EditorInfo.IME_ACTION_SEARCH, editor.imeOptions)
        assertEquals(3, editor.selectionStart)
        assertEquals(1, BaseInputConnection.getComposingSpanStart(editor.text))
        assertEquals(3, BaseInputConnection.getComposingSpanEnd(editor.text))
        assertTrue(editor.transformationMethod is PasswordTransformationMethod)
        assertNull(editor.keyListener)
        assertFalse(editor.isEnabled)

        val delete = listOf(
            NativelyCommand.UnregisterEvent(900L, "edit"),
            NativelyCommand.UnregisterEvent(900L, "submit"),
            NativelyCommand.UnregisterEvent(900L, "focusChange"),
            NativelyCommand.DeleteNode(900L),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(delete)))
        assertNull(host.registry[900L])
        assertNull(editor.nodeId)
        assertNull(editor.host)
    }

    @Test
    fun testNextPreviousImeActionsTransferFocusWithoutRecreatingEditors() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup().visible()
        activityController.get().setContentView(rootContainer)
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val commands = listOf(
            NativelyCommand.CreateNode(925L, "UITextField"),
            NativelyCommand.CreateNode(926L, "UITextField"),
            NativelyCommand.SetProperty(925L, "text", NativelyValue.StringValue("first")),
            NativelyCommand.SetProperty(925L, "selectionBase", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(925L, "selectionExtent", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(925L, "textInputAction", NativelyValue.IntValue(6)),
            NativelyCommand.SetProperty(926L, "text", NativelyValue.StringValue("second")),
            NativelyCommand.SetProperty(926L, "selectionBase", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(926L, "selectionExtent", NativelyValue.IntValue(4)),
            NativelyCommand.SetProperty(926L, "textInputAction", NativelyValue.IntValue(7)),
            NativelyCommand.RegisterEvent(925L, "submit"),
            NativelyCommand.RegisterEvent(926L, "submit"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val first = host.registry[925L] as NativelyEditText
        val second = host.registry[926L] as NativelyEditText
        rootContainer.addView(first)
        rootContainer.addView(second)
        assertEquals(EditorInfo.IME_ACTION_NEXT, first.imeOptions)
        assertEquals(EditorInfo.IME_ACTION_PREVIOUS, second.imeOptions)

        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(buildBatch(listOf(
                NativelyCommand.SetProperty(925L, "isFocused", NativelyValue.BoolValue(true)),
                NativelyCommand.SetProperty(925L, "selectionBase", NativelyValue.IntValue(2)),
                NativelyCommand.SetProperty(925L, "selectionExtent", NativelyValue.IntValue(2)),
            ))),
        )
        assertTrue(first.hasFocus())
        assertEquals(2, first.selectionStart)
        events.clear()
        first.onEditorAction(EditorInfo.IME_ACTION_NEXT)
        assertTrue(events.any { it.first == 925L && it.second == "submit" })

        val forwardTransfer = listOf(
            NativelyCommand.SetProperty(926L, "isFocused", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(925L, "isFocused", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(926L, "selectionBase", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(926L, "selectionExtent", NativelyValue.IntValue(4)),
        )
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(buildBatch(forwardTransfer)),
        )
        assertSame(first, host.registry[925L])
        assertSame(second, host.registry[926L])
        assertFalse(first.hasFocus())
        assertTrue(second.hasFocus())
        assertEquals(2, first.selectionStart)
        assertEquals(1, second.selectionStart)
        assertEquals(4, second.selectionEnd)

        events.clear()
        second.onEditorAction(EditorInfo.IME_ACTION_PREVIOUS)
        assertTrue(events.any { it.first == 926L && it.second == "submit" })
        val reverseTransfer = listOf(
            NativelyCommand.SetProperty(925L, "isFocused", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(926L, "isFocused", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(925L, "selectionBase", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(925L, "selectionExtent", NativelyValue.IntValue(2)),
        )
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(buildBatch(reverseTransfer)),
        )
        assertTrue(first.hasFocus())
        assertFalse(second.hasFocus())
        assertEquals(2, first.selectionStart)
        assertEquals(1, second.selectionStart)
        assertEquals(4, second.selectionEnd)
        activityController.pause().stop().destroy()
    }

    @Test
    fun testNativeAutofillHintsLifecycleAndEditEventPath() {
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val commands = listOf(
            NativelyCommand.CreateNode(930L, "UIView"),
            NativelyCommand.CreateNode(931L, "UITextField"),
            NativelyCommand.InsertChild(930L, 931L, 0),
            NativelyCommand.SetProperty(931L, "autofillEnabled", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(
                931L,
                "autofillHints",
                NativelyValue.StringValue("[\"username\",\"email\"]")
            ),
            NativelyCommand.SetProperty(
                931L,
                "autofillGroupId",
                NativelyValue.StringValue("account")
            ),
            NativelyCommand.RegisterEvent(931L, "edit"),
            NativelyCommand.SetProperty(
                930L,
                "finishAutofillContext",
                NativelyValue.StringValue("commit")
            ),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val editor = host.registry[931L] as NativelyEditText
        assertEquals(listOf("username", "email"), editor.nativelyAutofillHints)
        assertEquals("account", editor.nativelyAutofillGroupId)
        assertTrue(editor.autofillHints!!.contentEquals(arrayOf("username", "emailAddress")))
        assertEquals(View.IMPORTANT_FOR_AUTOFILL_YES, editor.importantForAutofill)
        assertEquals("commit", host.lastAutofillContextAction)

        events.clear()
        editor.autofill(AutofillValue.forText("native-fill"))
        assertEquals("native-fill", editor.text.toString())
        assertEquals(1, events.count { it.first == 931L && it.second == "edit" })

        val disable = listOf(
            NativelyCommand.SetProperty(931L, "autofillEnabled", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(931L, "autofillHints", NativelyValue.NullValue),
            NativelyCommand.SetProperty(931L, "autofillGroupId", NativelyValue.NullValue),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(disable)))
        assertEquals(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS, editor.importantForAutofill)
        assertNull(editor.autofillHints)
        assertNull(editor.nativelyAutofillGroupId)
    }

    @Test
    fun testMultilinePaddingAndHintBeforeScrolling() {
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(910L, "NativelyTextView"),
            NativelyCommand.SetProperty(910L, "placeholder", NativelyValue.StringValue("Message")),
            NativelyCommand.SetProperty(910L, "contentPaddingLeft", NativelyValue.DoubleValue(24.0)),
            NativelyCommand.SetProperty(910L, "contentPaddingTop", NativelyValue.DoubleValue(18.0)),
            NativelyCommand.SetProperty(910L, "contentPaddingRight", NativelyValue.DoubleValue(30.0)),
            NativelyCommand.SetProperty(910L, "contentPaddingBottom", NativelyValue.DoubleValue(22.0)),
        ))))
        val editor = host.registry[910L] as NativelyEditText
        val density = host.density
        assertEquals((24 * density).toInt(), editor.paddingLeft)
        assertEquals((18 * density).toInt(), editor.paddingTop)
        assertEquals((30 * density).toInt(), editor.paddingRight)
        assertEquals((22 * density).toInt(), editor.paddingBottom)
        assertEquals("Message", editor.hint.toString())
        assertEquals("", editor.text.toString())
        editor.setText("Short text")
        assertEquals(0, editor.scrollY)
        assertEquals(Gravity.TOP, editor.gravity and Gravity.VERTICAL_GRAVITY_MASK)
        assertEquals((18 * density).toInt(), editor.compoundPaddingTop)
        assertEquals("Message", editor.hint.toString())
    }

    @Test
    fun testNativeTextFieldStylingPreservesEditorIdentityAndEditingState() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup().visible()
        activityController.get().setContentView(rootContainer)
        val initial = listOf(
            NativelyCommand.CreateNode(901L, "UITextField"),
            NativelyCommand.SetProperty(901L, "text", NativelyValue.StringValue("editing")),
            NativelyCommand.SetProperty(901L, "selectionBase", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(901L, "selectionExtent", NativelyValue.IntValue(5)),
            NativelyCommand.SetProperty(901L, "composingStart", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(901L, "composingEnd", NativelyValue.IntValue(7)),
            NativelyCommand.SetProperty(901L, "isFocused", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(901L, "placeholder", NativelyValue.StringValue("Hint")),
            NativelyCommand.SetProperty(901L, "placeholderColor", NativelyValue.ColorValue(0xFF506070)),
            NativelyCommand.SetProperty(901L, "placeholderFontSize", NativelyValue.DoubleValue(12.0)),
            NativelyCommand.SetProperty(901L, "placeholderFontWeight", NativelyValue.IntValue(600)),
            NativelyCommand.SetProperty(901L, "placeholderFontStyle", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(901L, "placeholderFontFamily", NativelyValue.StringValue("sans-serif")),
            NativelyCommand.SetProperty(901L, "contentPaddingLeft", NativelyValue.DoubleValue(11.0)),
            NativelyCommand.SetProperty(901L, "contentPaddingTop", NativelyValue.DoubleValue(7.0)),
            NativelyCommand.SetProperty(901L, "contentPaddingRight", NativelyValue.DoubleValue(13.0)),
            NativelyCommand.SetProperty(901L, "contentPaddingBottom", NativelyValue.DoubleValue(9.0)),
            NativelyCommand.SetProperty(901L, "backgroundColor", NativelyValue.ColorValue(0xFFF0F1F2)),
            NativelyCommand.SetProperty(901L, "borderWidth", NativelyValue.DoubleValue(2.0)),
            NativelyCommand.SetProperty(901L, "borderColor", NativelyValue.ColorValue(0xFF112233)),
            NativelyCommand.SetProperty(901L, "borderRadius", NativelyValue.DoubleValue(8.0)),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        val editor = host.registry[901L] as NativelyEditText
        rootContainer.addView(editor)
        assertEquals("editing", editor.text.toString())
        assertEquals(1, editor.selectionStart)
        assertEquals(5, editor.selectionEnd)
        assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
        assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))
        assertTrue(editor.hasFocus())
        assertEquals("Hint", editor.hint.toString())
        assertEquals(0xFF506070, editor.nativelyPlaceholderColor)
        assertEquals(12.0, editor.nativelyPlaceholderFontSize!!, 0.0)
        assertEquals(600, editor.nativelyPlaceholderFontWeight)
        assertEquals(1, editor.nativelyPlaceholderFontStyle)
        assertEquals("sans-serif", editor.nativelyPlaceholderFontFamily)
        assertEquals(11.0, editor.nativelyContentPaddingLeft, 0.0)
        assertEquals(7.0, editor.nativelyContentPaddingTop, 0.0)
        assertEquals(13.0, editor.nativelyContentPaddingRight, 0.0)
        assertEquals(9.0, editor.nativelyContentPaddingBottom, 0.0)
        assertEquals(0xFFF0F1F2, host.getDecorationState(901L)?.backgroundColor)
        assertEquals(0xFF112233, host.getDecorationState(901L)?.borderColor)

        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(
                            901L,
                            "borderColor",
                            NativelyValue.ColorValue(0xFF334455),
                        ),
                        NativelyCommand.SetProperty(901L, "contentPaddingLeft", NativelyValue.DoubleValue(0.0)),
                        NativelyCommand.SetProperty(901L, "contentPaddingTop", NativelyValue.DoubleValue(0.0)),
                        NativelyCommand.SetProperty(901L, "contentPaddingRight", NativelyValue.DoubleValue(0.0)),
                        NativelyCommand.SetProperty(901L, "contentPaddingBottom", NativelyValue.DoubleValue(0.0)),
                    )
                )
            )
        )
        assertSame(editor, host.registry[901L])
        assertEquals("editing", editor.text.toString())
        assertEquals(1, editor.selectionStart)
        assertEquals(5, editor.selectionEnd)
        assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
        assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))
        assertTrue(editor.hasFocus())
        assertEquals(0, editor.paddingLeft)
        assertEquals(0, editor.paddingTop)
        assertEquals(0, editor.paddingRight)
        assertEquals(0, editor.paddingBottom)
        assertEquals(0xFF334455, host.getDecorationState(901L)?.borderColor)
        activityController.pause().stop().destroy()
    }

    @Test
    fun testNativeEditableSelectionOnlyChangeDispatchesEdit() {
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val commands = listOf(
            NativelyCommand.CreateNode(920L, "UITextField"),
            NativelyCommand.SetProperty(920L, "text", NativelyValue.StringValue("hello")),
            NativelyCommand.RegisterEvent(920L, "edit"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val editor = host.registry[920L] as NativelyEditText

        events.clear()
        editor.setSelection(2)

        val edit = events.lastOrNull { it.second == "edit" }
        assertNotNull(edit)
        val payload = edit!!.third!!
        val buffer = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
        val utf8Length = buffer.int
        buffer.position(4 + utf8Length)
        assertEquals(2, buffer.int)
        assertEquals(2, buffer.int)
    }

    @Test
    fun testNativeEditableReadOnlySurvivesTraitRebuildAndCanBeRestored() {
        val commands = listOf(
            NativelyCommand.CreateNode(921L, "UITextField"),
            NativelyCommand.SetProperty(921L, "readOnly", NativelyValue.BoolValue(true)),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val editor = host.registry[921L] as NativelyEditText
        assertNull(editor.keyListener)

        // Rebuilding keyboard/input traits must not accidentally make a
        // read-only editor writable again.
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(921L, "keyboardType", NativelyValue.IntValue(2)),
                        NativelyCommand.SetProperty(921L, "numberSigned", NativelyValue.BoolValue(true)),
                    )
                )
            )
        )
        assertNull(editor.keyListener)
        assertTrue(editor.inputType and InputType.TYPE_NUMBER_FLAG_SIGNED != 0)

        // Turning readOnly back off must restore the native editing path.
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(921L, "readOnly", NativelyValue.BoolValue(false)),
                    )
                )
            )
        )
        assertNotNull(editor.keyListener)

        // TextInputType.none may temporarily use TYPE_NULL, but returning to a
        // normal keyboard must not lose the editor's native key listener.
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(921L, "keyboardType", NativelyValue.IntValue(10)),
                    )
                )
            )
        )
        assertEquals(InputType.TYPE_NULL, editor.inputType and InputType.TYPE_MASK_CLASS)
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(921L, "keyboardType", NativelyValue.IntValue(0)),
                    )
                )
            )
        )
        assertNotNull(editor.keyListener)
    }

    @Test
    fun testClearingFocusedNativeEditableDismissesSoftKeyboard() {
        val commands = listOf(
            NativelyCommand.CreateNode(924L, "UITextField"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val editor = host.registry[924L] as NativelyEditText
        assertTrue(editor.requestFocus())
        assertTrue(editor.hasFocus())

        val inputMethodManager =
            context.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        val shadowInputMethodManager = Shadows.shadowOf(inputMethodManager)
        inputMethodManager.showSoftInput(editor, InputMethodManager.SHOW_IMPLICIT)
        assertTrue(shadowInputMethodManager.isSoftInputVisible)

        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetProperty(
                            924L,
                            "isFocused",
                            NativelyValue.BoolValue(false),
                        ),
                    )
                )
            )
        )

        assertFalse(editor.hasFocus())
        assertFalse(shadowInputMethodManager.isSoftInputVisible)
    }

    @Test
    fun testReplacementEditorRetainsFocusAfterInsertion() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup().visible()
        val activity = activityController.get()
        val container = NativelyViewGroup(activity)
        activity.setContentView(container)
        val attachedHost = NativelyAndroidHost(
            contextProvider = { activity },
            mainThreadChecker = { true },
        )
        attachedHost.rootView = container
        val focusEvents = mutableListOf<Pair<Long, Boolean>>()
        attachedHost.eventDispatcher = { id, event, payload ->
            if (event == "focusChange") {
                focusEvents.add(id to (payload?.firstOrNull() == 1.toByte()))
            }
        }
        assertEquals(NativelyWireError.OK, attachedHost.applyMutations(buildBatch(listOf(
            NativelyCommand.CreateNode(940L, "UIScrollView"),
            NativelyCommand.CreateNode(939L, "UITextField"),
            NativelyCommand.CreateNode(941L, "NativelyTextView"),
            NativelyCommand.SetFrame(940L, 0.0, 0.0, 300.0, 500.0),
            NativelyCommand.SetFrame(939L, 0.0, 0.0, 300.0, 48.0),
            NativelyCommand.SetFrame(941L, 0.0, 60.0, 300.0, 150.0),
            NativelyCommand.RegisterEvent(939L, "focusChange"),
            NativelyCommand.RegisterEvent(941L, "focusChange"),
            NativelyCommand.InsertChild(940L, 939L, 0),
            NativelyCommand.InsertChild(940L, 941L, 1),
        ))))
        assertEquals(NativelyWireError.OK, attachedHost.mountContentRoot(940L))
        fun layoutContainer() {
            container.measure(
                View.MeasureSpec.makeMeasureSpec(300, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(500, View.MeasureSpec.EXACTLY),
            )
            container.layout(0, 0, 300, 500)
        }
        layoutContainer()
        val original = attachedHost.registry[941L] as NativelyEditText
        original.setNativeFocus(true)
        Shadows.shadowOf(Looper.getMainLooper()).idle()
        assertTrue(original.hasFocus())
        focusEvents.clear()

        // Canonical differ ordering applies properties before inserting children.
        assertEquals(NativelyWireError.OK, attachedHost.applyMutations(buildBatch(listOf(
            NativelyCommand.UnregisterEvent(941L, "focusChange"),
            NativelyCommand.RemoveChild(940L, 941L),
            NativelyCommand.DeleteNode(941L),
            NativelyCommand.CreateNode(942L, "UITextField"),
            NativelyCommand.SetFrame(942L, 0.0, 60.0, 300.0, 48.0),
            NativelyCommand.SetProperty(942L, "autocorrect", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(942L, "autofillEnabled", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "composingEnd", NativelyValue.IntValue(-1)),
            NativelyCommand.SetProperty(942L, "composingStart", NativelyValue.IntValue(-1)),
            NativelyCommand.SetProperty(942L, "enableSuggestions", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(942L, "enabled", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(942L, "isFocused", NativelyValue.BoolValue(true)),
            NativelyCommand.SetProperty(942L, "keyboardType", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(942L, "numberDecimal", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "numberSigned", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "obscureText", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "readOnly", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "selectAllOnFocus", NativelyValue.BoolValue(false)),
            NativelyCommand.SetProperty(942L, "selectionBase", NativelyValue.IntValue(2)),
            NativelyCommand.SetProperty(942L, "selectionExtent", NativelyValue.IntValue(8)),
            NativelyCommand.SetProperty(942L, "text", NativelyValue.StringValue("hello world")),
            NativelyCommand.SetProperty(942L, "textAlign", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(942L, "textCapitalization", NativelyValue.IntValue(3)),
            NativelyCommand.SetProperty(942L, "textDirection", NativelyValue.IntValue(1)),
            NativelyCommand.SetProperty(942L, "textInputAction", NativelyValue.IntValue(2)),
            NativelyCommand.RegisterEvent(942L, "focusChange"),
            NativelyCommand.InsertChild(940L, 942L, 1),
        ))))
        layoutContainer()
        Shadows.shadowOf(Looper.getMainLooper()).idle()
        val replacement = attachedHost.registry[942L] as NativelyEditText
        assertTrue(replacement.isAttachedToWindow)
        assertTrue(replacement.hasFocus())
        assertFalse((attachedHost.registry[939L] as NativelyEditText).hasFocus())
        var observedFocusedId: Long? = 942L // Dart requested this replacement.
        for ((id, focused) in focusEvents) {
            if (focused) observedFocusedId = id
            else if (observedFocusedId == id) observedFocusedId = null
        }
        assertEquals("Focus event sequence: $focusEvents", 942L, observedFocusedId)
        assertEquals(2, replacement.selectionStart)
        assertEquals(8, replacement.selectionEnd)
        activityController.pause().stop().destroy()
    }

    @Test
    fun testFocusingNativeEditableKeepsSoftKeyboardActive() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup().visible()
        val activity = activityController.get()
        val editor = NativelyEditText(activity)
        activity.setContentView(editor)
        val inputMethodManager =
            activity.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        val shadowInputMethodManager = Shadows.shadowOf(inputMethodManager)

        editor.setNativeFocus(true)
        Shadows.shadowOf(Looper.getMainLooper()).idle()

        assertTrue(editor.hasFocus())
        assertTrue(shadowInputMethodManager.isSoftInputVisible)
        activityController.pause().stop().destroy()
    }

    @Test
    fun testDetachedFocusRequestCanBeCancelledBeforeAttachment() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup().visible()
        val activity = activityController.get()
        val container = NativelyViewGroup(activity)
        val current = NativelyEditText(activity)
        container.addView(current, NativelyViewGroup.LayoutParams(0, 0, 300, 48))
        activity.setContentView(container)
        container.measure(
            View.MeasureSpec.makeMeasureSpec(300, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(500, View.MeasureSpec.EXACTLY),
        )
        container.layout(0, 0, 300, 500)
        current.setNativeFocus(true)
        assertTrue(current.hasFocus())

        for (cleanedUp in listOf(false, true)) {
            val pending = NativelyEditText(activity)
            pending.setNativeFocus(true)
            assertFalse(pending.hasFocus())
            if (cleanedUp) pending.cleanup() else pending.setNativeFocus(false)
            container.addView(pending, NativelyViewGroup.LayoutParams(0, 60, 300, 48))
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertTrue(current.hasFocus())
            assertFalse(pending.hasFocus())
        }
        activityController.pause().stop().destroy()
    }

    @Test
    fun testNativeEditableNewlineSubmitSemanticsMatchSingleAndMultilineControls() {
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val commands = listOf(
            NativelyCommand.CreateNode(922L, "NativelyTextView"),
            NativelyCommand.RegisterEvent(922L, "submit"),
            NativelyCommand.CreateNode(923L, "UITextField"),
            NativelyCommand.SetProperty(923L, "textInputAction", NativelyValue.IntValue(12)),
            NativelyCommand.RegisterEvent(923L, "submit"),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
        val multiline = host.registry[922L] as NativelyEditText
        val singleLine = host.registry[923L] as NativelyEditText

        events.clear()
        multiline.onEditorAction(EditorInfo.IME_ACTION_NONE)
        assertFalse(events.any { it.first == 922L && it.second == "submit" })

        singleLine.onEditorAction(EditorInfo.IME_ACTION_NONE)
        assertTrue(events.any { it.first == 923L && it.second == "submit" })
    }

    @Test
    fun testMultilineTouchScrollInsideOuterScrollView() {
        val activityController = Robolectric.buildActivity(Activity::class.java).setup()
        val activity = activityController.get()
        val outer = NativelyScrollView(activity).apply {
            density = 1f
            contentWidth = 400.0
            contentHeight = 1600.0
        }
        val editor = NativelyEditText(activity).apply {
            nativelySingleLine = false
            nativelyKeyboardType = 1
            rebuildInputType()
            gravity = Gravity.TOP
            setText((1..100).joinToString("\n") { "Paragraph $it: native scrolling" })
        }
        outer.contentContainer.addView(editor, NativelyViewGroup.LayoutParams(0, 0, 400, 200))
        activity.setContentView(outer)
        outer.measure(
            View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(600, View.MeasureSpec.EXACTLY),
        )
        outer.layout(0, 0, 400, 600)
        editor.requestFocus()
        editor.setSelection(0)
        editor.scrollTo(0, 0)
        val originalText = editor.text.toString()
        assertTrue(editor.canScrollVertically(1))

        val downTime = SystemClock.uptimeMillis()
        fun touch(action: Int, y: Float, elapsed: Long) {
            val event = MotionEvent.obtain(downTime, downTime + elapsed, action, 100f, y, 0)
            outer.dispatchTouchEvent(event)
            event.recycle()
        }
        touch(MotionEvent.ACTION_DOWN, 170f, 0)
        touch(MotionEvent.ACTION_MOVE, 120f, 20)
        touch(MotionEvent.ACTION_MOVE, 60f, 40)
        touch(MotionEvent.ACTION_UP, 60f, 60)
        assertTrue("The native editor must receive the drag", editor.scrollY > 0)
        assertEquals("The outer viewport must not steal the editor drag", 0, outer.scrollY)
        assertEquals(originalText, editor.text.toString())
        assertSame(editor, outer.contentContainer.getChildAt(0))

        val scrolledY = editor.scrollY
        touch(MotionEvent.ACTION_DOWN, 60f, 100)
        touch(MotionEvent.ACTION_MOVE, 120f, 120)
        touch(MotionEvent.ACTION_MOVE, 170f, 140)
        touch(MotionEvent.ACTION_CANCEL, 170f, 160)
        assertTrue("The editor must also scroll toward its beginning", editor.scrollY < scrolledY)
        assertEquals(0, outer.scrollY)

        // A cancelled editor gesture must not trap later gestures on the list.
        touch(MotionEvent.ACTION_DOWN, 550f, 200)
        touch(MotionEvent.ACTION_MOVE, 450f, 220)
        touch(MotionEvent.ACTION_MOVE, 350f, 240)
        touch(MotionEvent.ACTION_CANCEL, 350f, 260)
        assertTrue(outer.scrollY > 0)

        editor.setText("Short text")
        outer.scrollTo(0, 0)
        editor.scrollTo(0, 0)
        outer.measure(
            View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(600, View.MeasureSpec.EXACTLY),
        )
        outer.layout(0, 0, 400, 600)
        assertFalse(editor.canScrollVertically(1))
        touch(MotionEvent.ACTION_DOWN, 170f, 300)
        touch(MotionEvent.ACTION_MOVE, 120f, 320)
        touch(MotionEvent.ACTION_MOVE, 60f, 340)
        touch(MotionEvent.ACTION_CANCEL, 60f, 360)
        assertTrue("Short editors must not block list scrolling", outer.scrollY > 0)
        activityController.pause().stop().destroy()
    }

    @Test
    fun testFixedMultilineEditorKeepsNativeScrollableOverflowInSameView() {
        val initial = listOf(
            NativelyCommand.CreateNode(946L, "NativelyTextView"),
            NativelyCommand.SetFrame(946L, 0.0, 0.0, 200.0, 72.0),
            NativelyCommand.SetProperty(
                946L,
                "text",
                NativelyValue.StringValue("One\nTwo\nThree\nFour\nFive"),
            ),
            NativelyCommand.SetProperty(946L, "fontSize", NativelyValue.DoubleValue(20.0)),
            NativelyCommand.SetProperty(946L, "selectionBase", NativelyValue.IntValue(23L)),
            NativelyCommand.SetProperty(946L, "selectionExtent", NativelyValue.IntValue(23L)),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))

        val editor = host.registry[946L] as NativelyEditText
        val width = 400
        val height = 144
        editor.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        editor.layout(0, 0, width, height)

        assertFalse(editor.nativelySingleLine)
        assertEquals(Gravity.TOP, editor.gravity and Gravity.VERTICAL_GRAVITY_MASK)
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
            NativelyCommand.SetProperty(946L, "textAlign", NativelyValue.IntValue(2L)),
        ))))
        assertEquals(Gravity.TOP, editor.gravity and Gravity.VERTICAL_GRAVITY_MASK)
        assertEquals(Gravity.CENTER_HORIZONTAL, editor.gravity and Gravity.HORIZONTAL_GRAVITY_MASK)
        assertTrue(editor.lineCount >= 5)
        assertTrue(editor.layout.height > editor.height)
        assertEquals(23, editor.selectionStart)
        assertEquals(23, editor.selectionEnd)
        assertTrue(editor.canScrollVertically(1))

        editor.bringPointIntoView(editor.text.length)
        assertTrue(editor.scrollY > 0)

        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(
                buildBatch(
                    listOf(
                        NativelyCommand.SetFrame(946L, 0.0, 0.0, 200.0, 72.0),
                    )
                )
            )
        )
        assertSame(editor, host.registry[946L])
        assertEquals(23, editor.selectionStart)
        assertEquals(23, editor.selectionEnd)
        assertTrue(editor.scrollY > 0)
    }

    @Test
    fun testGenericNativeHierarchyRetainsEditorStateDuringSiblingChanges() {
        val events = mutableListOf<Triple<Long, String, ByteArray?>>()
        host.eventDispatcher = { id, type, payload -> events.add(Triple(id, type, payload)) }
        val initial = listOf(
            NativelyCommand.CreateNode(940L, "UIView"),
            NativelyCommand.CreateNode(941L, "UILabel"),
            NativelyCommand.CreateNode(942L, "UILabel"),
            NativelyCommand.CreateNode(943L, "UITextField"),
            NativelyCommand.CreateNode(944L, "UIButton"),
            NativelyCommand.CreateNode(945L, "UILabel"),
            NativelyCommand.SetFrame(940L, 0.0, 0.0, 300.0, 48.0),
            NativelyCommand.SetFrame(941L, 0.0, 0.0, 48.0, 48.0),
            NativelyCommand.SetFrame(942L, 48.0, 0.0, 32.0, 48.0),
            NativelyCommand.SetFrame(943L, 80.0, 0.0, 140.0, 48.0),
            NativelyCommand.SetFrame(944L, 220.0, 0.0, 32.0, 48.0),
            NativelyCommand.SetFrame(945L, 252.0, 0.0, 48.0, 48.0),
            NativelyCommand.SetProperty(943L, "text", NativelyValue.StringValue("editing")),
            NativelyCommand.SetProperty(943L, "selectionBase", NativelyValue.IntValue(1L)),
            NativelyCommand.SetProperty(943L, "selectionExtent", NativelyValue.IntValue(5L)),
            NativelyCommand.SetProperty(943L, "composingStart", NativelyValue.IntValue(0L)),
            NativelyCommand.SetProperty(943L, "composingEnd", NativelyValue.IntValue(7L)),
            NativelyCommand.RegisterEvent(940L, "onTap"),
            NativelyCommand.RegisterEvent(944L, "onPressed"),
            NativelyCommand.InsertChild(940L, 941L, 0),
            NativelyCommand.InsertChild(940L, 942L, 1),
            NativelyCommand.InsertChild(940L, 943L, 2),
            NativelyCommand.InsertChild(940L, 944L, 3),
            NativelyCommand.InsertChild(940L, 945L, 4),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
        assertEquals(NativelyWireError.OK, host.mountContentRoot(940L))

        val container = host.registry[940L] as NativelyViewGroup
        val editor = host.registry[943L] as NativelyEditText
        val prefixIcon = host.registry[941L]
        val suffixButton = host.registry[944L] as Button
        val suffixIcon = host.registry[945L]
        assertEquals(5, container.childCount)
        assertSame(prefixIcon, container.getChildAt(0))
        assertSame(editor, container.getChildAt(2))
        assertSame(suffixButton, container.getChildAt(3))
        assertSame(suffixIcon, container.getChildAt(4))
        assertEquals("editing", editor.text.toString())
        assertEquals(1, editor.selectionStart)
        assertEquals(5, editor.selectionEnd)

        assertTrue(suffixButton.performClick())
        assertTrue(events.any { it.first == 944L && it.second == "onPressed" })

        val replacement = listOf(
            NativelyCommand.RemoveChild(940L, 942L),
            NativelyCommand.DeleteNode(942L),
            NativelyCommand.CreateNode(946L, "UILabel"),
            NativelyCommand.SetFrame(946L, 48.0, 0.0, 32.0, 48.0),
            NativelyCommand.InsertChild(940L, 946L, 1),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(replacement)))
        assertSame(editor, host.registry[943L])
        assertSame(prefixIcon, host.registry[941L])
        assertSame(suffixButton, host.registry[944L])
        assertSame(suffixIcon, host.registry[945L])
        assertNull(host.registry[942L])
        assertSame(host.registry[946L], container.getChildAt(1))
        assertEquals("editing", editor.text.toString())
        assertEquals(1, editor.selectionStart)
        assertEquals(5, editor.selectionEnd)

        val removal = listOf(
            NativelyCommand.RemoveChild(940L, 946L),
            NativelyCommand.DeleteNode(946L),
        )
        assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(removal)))
        assertEquals(4, container.childCount)
        assertSame(prefixIcon, container.getChildAt(0))
        assertSame(editor, container.getChildAt(1))
        assertSame(suffixButton, container.getChildAt(2))
        assertSame(suffixIcon, container.getChildAt(3))
        assertSame(editor, host.registry[943L])
    }
}

/** Replaces only the native endpoint; bridge init/reset and host dispatch remain real. */
@Implements(NativelyAndroidBridge::class)
class EventBridgeShadow {
    companion object {
        val events = mutableListOf<Pair<Long, String>>()

        @Implementation
        @JvmStatic
        fun nativeDispatchEvent(nodeId: Long, eventType: String, payload: ByteArray?) {
            events.add(nodeId to eventType)
        }
    }
}
