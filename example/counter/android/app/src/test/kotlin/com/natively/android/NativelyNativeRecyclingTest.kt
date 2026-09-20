package com.natively.android

import android.content.Context
import android.view.View
import android.widget.Button
import android.widget.TextView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyNativeRecyclingTest {
    private lateinit var context: Context
    private lateinit var host: NativelyAndroidHost

    private sealed class Mutation {
        data class Create(val id: Long, val type: String) : Mutation()
        data class Delete(val id: Long) : Mutation()
        data class Insert(val parent: Long, val child: Long, val index: Int) : Mutation()
        data class Remove(val parent: Long, val child: Long) : Mutation()
        data class Frame(
            val id: Long,
            val x: Double,
            val y: Double,
            val width: Double,
            val height: Double,
        ) : Mutation()
        data class StringProperty(val id: Long, val name: String, val value: String) : Mutation()
        data class DoubleProperty(val id: Long, val name: String, val value: Double) : Mutation()
        data class BoolProperty(val id: Long, val name: String, val value: Boolean) : Mutation()
        data class ColorProperty(val id: Long, val name: String, val value: Long) : Mutation()
        data class Register(val id: Long, val eventType: String) : Mutation()
        data class Unregister(val id: Long, val eventType: String) : Mutation()
    }

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        host = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { true },
        )
        host.rootView = NativelyViewGroup(context)
        host.density = 2.0f
    }

    private fun putString(buffer: ByteBuffer, value: String) {
        val bytes = value.toByteArray(Charsets.UTF_8)
        buffer.putShort(bytes.size.toShort())
        buffer.put(bytes)
    }

    private fun buildBatch(mutations: List<Mutation>): ByteBuffer {
        val payload = ByteBuffer.allocate(16 * 1024).order(ByteOrder.LITTLE_ENDIAN)
        for (mutation in mutations) {
            when (mutation) {
                is Mutation.Create -> {
                    payload.put(0x01)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.type)
                }
                is Mutation.Delete -> {
                    payload.put(0x02)
                    payload.putLong(mutation.id)
                }
                is Mutation.Insert -> {
                    payload.put(0x03)
                    payload.putLong(mutation.parent)
                    payload.putLong(mutation.child)
                    payload.putInt(mutation.index)
                }
                is Mutation.Remove -> {
                    payload.put(0x05)
                    payload.putLong(mutation.parent)
                    payload.putLong(mutation.child)
                }
                is Mutation.Frame -> {
                    payload.put(0x06)
                    payload.putLong(mutation.id)
                    payload.putDouble(mutation.x)
                    payload.putDouble(mutation.y)
                    payload.putDouble(mutation.width)
                    payload.putDouble(mutation.height)
                }
                is Mutation.StringProperty -> {
                    payload.put(0x07)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.name)
                    payload.put(0x04)
                    putString(payload, mutation.value)
                }
                is Mutation.DoubleProperty -> {
                    payload.put(0x07)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.name)
                    payload.put(0x03)
                    payload.putDouble(mutation.value)
                }
                is Mutation.BoolProperty -> {
                    payload.put(0x07)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.name)
                    payload.put(0x01)
                    payload.put(if (mutation.value) 1.toByte() else 0.toByte())
                }
                is Mutation.ColorProperty -> {
                    payload.put(0x07)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.name)
                    payload.put(0x07)
                    payload.putInt(mutation.value.toInt())
                }
                is Mutation.Register -> {
                    payload.put(0x08)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.eventType)
                }
                is Mutation.Unregister -> {
                    payload.put(0x09)
                    payload.putLong(mutation.id)
                    putString(payload, mutation.eventType)
                }
            }
        }

        payload.flip()
        val payloadLength = payload.remaining()
        return ByteBuffer.allocate(16 + payloadLength)
            .order(ByteOrder.LITTLE_ENDIAN)
            .apply {
                putInt(NativelyWireDecoder.MAGIC)
                putInt(NativelyWireDecoder.ABI_VERSION)
                putInt(mutations.size)
                putInt(payloadLength)
                put(payload)
                flip()
            }
    }

    private fun apply(vararg mutations: Mutation) {
        assertEquals(
            NativelyWireError.OK,
            host.applyMutations(buildBatch(mutations.toList())),
        )
    }

    @Test
    fun canonicalRangeReplacementReusesAndScrubsCompatibleViews() {
        var dispatchedNodeId = -1L
        var dispatchedEventType = ""
        host.eventDispatcher = { nodeId, eventType, _ ->
            dispatchedNodeId = nodeId
            dispatchedEventType = eventType
        }

        apply(
            Mutation.Create(1L, "UIView"),
            Mutation.Create(2L, "UILabel"),
            Mutation.Create(3L, "UIButton"),
            Mutation.Frame(1L, 0.0, 0.0, 320.0, 640.0),
            Mutation.Frame(2L, 0.0, 0.0, 200.0, 50.0),
            Mutation.Frame(3L, 200.0, 0.0, 100.0, 50.0),
            Mutation.StringProperty(2L, "text", "old-label"),
            Mutation.DoubleProperty(2L, "opacity", 0.25),
            Mutation.BoolProperty(2L, "hidden", true),
            Mutation.ColorProperty(2L, "backgroundColor", 0xFFFF0000L),
            Mutation.StringProperty(3L, "title", "old-button"),
            Mutation.DoubleProperty(3L, "opacity", 0.40),
            Mutation.BoolProperty(3L, "hidden", true),
            Mutation.ColorProperty(3L, "backgroundColor", 0xFF0000FFL),
            Mutation.Register(3L, "onPressed"),
            Mutation.Insert(1L, 2L, 0),
            Mutation.Insert(1L, 3L, 1),
        )

        val oldLabel = host.registry[2L]
        val oldButton = host.registry[3L]
        assertNotNull(oldLabel)
        assertNotNull(oldButton)

        apply(
            Mutation.Unregister(3L, "onPressed"),
            Mutation.Remove(1L, 2L),
            Mutation.Remove(1L, 3L),
            Mutation.Delete(2L),
            Mutation.Delete(3L),
            Mutation.Create(4L, "UILabel"),
            Mutation.Create(5L, "UIButton"),
            Mutation.Frame(4L, 0.0, 64.0, 200.0, 50.0),
            Mutation.Frame(5L, 200.0, 64.0, 100.0, 50.0),
            Mutation.StringProperty(4L, "text", "fresh-label"),
            Mutation.StringProperty(5L, "title", "fresh-button"),
            Mutation.Register(5L, "onPressed"),
            Mutation.Insert(1L, 4L, 0),
            Mutation.Insert(1L, 5L, 1),
        )

        assertSame(oldLabel, host.registry[4L])
        assertSame(oldButton, host.registry[5L])
        assertEquals(0, host.lastMutationBatchCreatedViewCount)
        assertEquals(2, host.lastMutationBatchReusedViewCount)

        val label = host.registry[4L] as TextView
        val button = host.registry[5L] as Button
        assertEquals("fresh-label", label.text.toString())
        assertEquals(View.VISIBLE, label.visibility)
        assertEquals(1.0f, label.alpha, 0.0f)
        assertFalse(label.background is NativelyBoxDecorationDrawable)
        assertNull(host.getDecorationState(4L))

        assertEquals("fresh-button", button.text.toString())
        assertEquals(View.VISIBLE, button.visibility)
        assertEquals(1.0f, button.alpha, 0.0f)
        assertFalse(button.background is NativelyBoxDecorationDrawable)
        assertNull(host.getDecorationState(5L))

        button.performClick()
        assertEquals(5L, dispatchedNodeId)
        assertEquals("onPressed", dispatchedEventType)
        assertEquals(-1, host.triggerEvent(3L, "onPressed"))
    }

    @Test
    fun genericUIViewRecyclesButTypeMismatchDoesNotCrossPool() {
        apply(
            Mutation.Create(10L, "UIView"),
            Mutation.DoubleProperty(10L, "opacity", 0.2),
            Mutation.BoolProperty(10L, "hidden", true),
        )
        val oldView = host.registry[10L]

        apply(
            Mutation.Delete(10L),
            Mutation.Create(11L, "UIView"),
        )

        assertSame(oldView, host.registry[11L])
        assertEquals(0, host.lastMutationBatchCreatedViewCount)
        assertEquals(1, host.lastMutationBatchReusedViewCount)
        assertEquals(View.VISIBLE, host.registry[11L]?.visibility)
        assertEquals(1.0f, host.registry[11L]?.alpha ?: 0.0f, 0.0f)

        host.reset()
        host.rootView = NativelyViewGroup(context)
        host.density = 2.0f
        apply(Mutation.Create(20L, "UILabel"))
        val oldLabel = host.registry[20L]
        apply(
            Mutation.Delete(20L),
            Mutation.Create(21L, "UIButton"),
        )

        assertNotSame(oldLabel, host.registry[21L])
        assertEquals(1, host.lastMutationBatchCreatedViewCount)
        assertEquals(0, host.lastMutationBatchReusedViewCount)
    }

    @Test
    fun repeatedCompatibleRangeReplacementDoesNotAllocateAfterWarmup() {
        apply(
            Mutation.Create(100L, "UIView"),
            Mutation.Create(101L, "UILabel"),
            Mutation.Create(102L, "UIButton"),
            Mutation.Insert(100L, 101L, 0),
            Mutation.Insert(100L, 102L, 1),
        )

        val physicalLabel = host.registry[101L]
        val physicalButton = host.registry[102L]
        var currentLabelId = 101L
        var currentButtonId = 102L

        repeat(100) { step ->
            val nextLabelId = 1_000L + step * 2L
            val nextButtonId = nextLabelId + 1L
            apply(
                Mutation.Remove(100L, currentLabelId),
                Mutation.Remove(100L, currentButtonId),
                Mutation.Delete(currentLabelId),
                Mutation.Delete(currentButtonId),
                Mutation.Create(nextLabelId, "UILabel"),
                Mutation.Create(nextButtonId, "UIButton"),
                Mutation.Insert(100L, nextLabelId, 0),
                Mutation.Insert(100L, nextButtonId, 1),
            )

            assertEquals(0, host.lastMutationBatchCreatedViewCount)
            assertEquals(2, host.lastMutationBatchReusedViewCount)
            assertSame(physicalLabel, host.registry[nextLabelId])
            assertSame(physicalButton, host.registry[nextButtonId])
            currentLabelId = nextLabelId
            currentButtonId = nextButtonId
        }
    }

    @Test
    fun recyclePoolDoesNotPersistAcrossMutationTransactions() {
        apply(Mutation.Create(200L, "UILabel"))
        val first = host.registry[200L]
        apply(Mutation.Delete(200L))
        assertEquals(0, host.lastMutationBatchReusedViewCount)

        apply(Mutation.Create(201L, "UILabel"))
        assertNotSame(first, host.registry[201L])
        assertEquals(1, host.lastMutationBatchCreatedViewCount)
        assertEquals(0, host.lastMutationBatchReusedViewCount)
    }

    @Test
    fun scrollContainersAreNeverRecycled() {
        apply(Mutation.Create(30L, "UIScrollView"))
        val oldScroll = host.registry[30L]

        apply(
            Mutation.Delete(30L),
            Mutation.Create(31L, "UIScrollView"),
        )

        assertNotSame(oldScroll, host.registry[31L])
        assertTrue(host.registry[31L] is NativelyScrollView)
        assertEquals(1, host.lastMutationBatchCreatedViewCount)
        assertEquals(0, host.lastMutationBatchReusedViewCount)
    }
}
