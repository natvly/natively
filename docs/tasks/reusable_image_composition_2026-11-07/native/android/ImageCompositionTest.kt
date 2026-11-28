package com.natively.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Looper
import android.view.View
import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class ImageCompositionTest {
    private lateinit var host: NativelyAndroidHost
    private val events = ArrayList<JSONArray>()
    private val first = "000000000000000a"
    private val second = "000000000000000b"
    private val third = "000000000000000c"

    @Before fun setup() {
        host = NativelyAndroidHost({ RuntimeEnvironment.getApplication() }, { true })
        host.rootView = NativelyViewGroup(RuntimeEnvironment.getApplication())
        host.density = 1f
        host.eventDispatcher = { _, name, bytes -> if (name == "imageState") events.add(JSONArray(String(bytes!!))) }
    }

    private class Server : AutoCloseable {
        val server = ServerSocket(0, 8, InetAddress.getLoopbackAddress())
        val requests = LinkedBlockingQueue<Socket>()
        val listener = Thread {
            try { while (!server.isClosed) {
                val socket = server.accept()
                val reader = socket.getInputStream().bufferedReader()
                while (reader.readLine()?.isNotEmpty() == true) { }
                requests.put(socket)
            } } catch (_: java.net.SocketException) { }
        }.apply { isDaemon = true; start() }

        fun take(): Socket = checkNotNull(requests.poll(5, TimeUnit.SECONDS))
        fun respond(socket: Socket, bytes: ByteArray, status: Int = 200) {
            try { socket.use {
                it.getOutputStream().apply {
                    write(("HTTP/1.1 $status Result\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\n\r\n").toByteArray())
                    write(bytes); flush()
                }
            } } catch (_: java.net.SocketException) { /* A replaced request may already be closed. */ }
        }
        override fun close() { server.close(); listener.join(1000) }
    }

    private fun source(server: Server, token: String, path: String = "a") =
        NativelyValue.StringValue("[1,\"$token\",\"http://127.0.0.1:${server.server.localPort}/$path\",1]")

    private fun asset(token: String, name: String) =
        NativelyValue.StringValue("[1,\"$token\",\"asset://$name\",1]")

    private fun fixture(name: String = "wide.png") = File(checkNotNull(System.getProperty("natively.image.repo")),
        "examples/image_composition/assets/$name").readBytes()

    private fun await(condition: () -> Boolean) {
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(5)
        while (!condition() && System.nanoTime() < deadline) {
            Thread.sleep(10)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
        }
        assertTrue(condition())
    }

    @Test fun managedAssetReplacementAndRetirementOnlyPublishCurrentLoads() {
        var publishedOffMain = false
        host.eventDispatcher = { _, name, bytes ->
            if (name == "imageState") {
                publishedOffMain = publishedOffMain || Looper.myLooper() != Looper.getMainLooper()
                events.add(JSONArray(String(bytes!!)))
            }
        }
        val dispatch = host.eventDispatcher
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.CreateNode(1, "UIView"),
            NativelyCommand.SetProperty(1, "imageSource", asset(first, "missing.png")),
            NativelyCommand.RegisterEvent(1, "imageState"),
        )))
        val state = host.getDecorationState(1)!!
        val replaced = state.imageLoad!!
        assertNull(state.bitmap)
        assertTrue(events.isEmpty())

        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.SetProperty(1, "imageSource", asset(second, "wide.png")),
            NativelyCommand.CreateNode(2, "UIView"),
            NativelyCommand.SetProperty(2, "imageSource", asset(first, "wide.png")),
            NativelyCommand.RegisterEvent(2, "imageState"),
        )))
        assertTrue(replaced.cancelled)
        val removed = host.getDecorationState(2)!!.imageLoad!!
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.UnregisterEvent(2, "imageState"),
            NativelyCommand.DeleteNode(2),
        )))
        assertTrue(removed.cancelled)
        await { events.isNotEmpty() }
        val ready = events.single()
        assertEquals(second, ready.getString(1))
        assertEquals(1, ready.getInt(2))
        assertEquals(80, ready.getInt(3))
        assertEquals(40, ready.getInt(4))

        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.SetProperty(1, "imageSource", asset(third, "wide.png")),
        )))
        val reset = state.imageLoad!!
        host.reset()
        assertTrue(reset.cancelled)
        host.eventDispatcher = dispatch
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.CreateNode(1, "UIView"),
            NativelyCommand.SetProperty(1, "imageSource", asset(first, "missing.png")),
            NativelyCommand.RegisterEvent(1, "imageState"),
        )))
        await { events.size >= 2 }
        assertEquals(listOf(second, first), events.map { it.getString(1) })
        assertEquals(2, events[1].getInt(2))
        assertEquals("asset", events[1].getString(5))
        assertNull(host.getDecorationState(1)!!.bitmap)
        assertFalse(publishedOffMain)
        host.reset()
    }

    @Test fun bundledDecorationStillDecodesBeforeCommitReturns() {
        assertEquals(NativelyWireError.OK, apply(listOf(
            NativelyCommand.CreateNode(1, "UIView"),
            NativelyCommand.SetFrame(1, 0.0, 0.0, 100.0, 60.0),
            NativelyCommand.SetProperty(1, "imageUri", NativelyValue.StringValue("asset://wide.png")),
            NativelyCommand.SetProperty(1, "imageFit", NativelyValue.IntValue(0)),
            NativelyCommand.SetProperty(1, "imageCenterSlice", NativelyValue.StringValue("20,10,60,30")),
        )))
        val bitmap = host.getDecorationState(1)?.bitmap
        assertEquals(80, bitmap?.width)
        assertEquals(40, bitmap?.height)
        assertTrue(events.isEmpty())
        host.reset()
    }

    @Test fun acquisitionWithoutPixelsBindsNativeResultAndReportsFailure() {
        Server().use { server ->
            assertEquals(NativelyWireError.OK, apply(listOf(
                NativelyCommand.CreateNode(1, "UIView"),
                NativelyCommand.SetProperty(1, "imageSource", source(server, first)),
                NativelyCommand.RegisterEvent(1, "imageState"))))
            assertEquals(1, host.registry.size)
            server.respond(server.take(), fixture())
            await { events.size == 1 }
            assertEquals(first, events[0].getString(1))
            assertEquals(80, events[0].getInt(3))
            assertEquals(40, events[0].getInt(4))
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, host.registry[1]!!.importantForAccessibility)
            assertEquals(NativelyWireError.OK, apply(listOf(
                NativelyCommand.CreateNode(2, "UIImageView"),
                NativelyCommand.InsertChild(1, 2, 0),
                NativelyCommand.SetFrame(2, 0.0, 0.0, 48.0, 48.0),
                NativelyCommand.SetProperty(2, "imageOwner", NativelyValue.StringValue("[1,\"0000000000000001\",\"$first\"]")),
                NativelyCommand.SetProperty(2, "imageSemanticLabel", NativelyValue.StringValue("Profile")))))
            val view = host.registry[2] as NativelyImageView
            view.layout(0, 0, 48, 48)
            assertSame(host.getDecorationState(1)!!.bitmap, view.bitmap)
            assertEquals("Profile", view.contentDescription)
            val result = Bitmap.createBitmap(48, 48, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(result))
            assertEquals(Color.TRANSPARENT, result.getPixel(24, 2))
            assertEquals(Color.RED, result.getPixel(8, 24))
            assertEquals(Color.BLUE, result.getPixel(40, 24))
            assertEquals(NativelyWireError.OK, apply(listOf(
                NativelyCommand.SetProperty(2, "imageOwner", NativelyValue.NullValue),
                NativelyCommand.SetProperty(1, "imageSource", source(server, second, "failure")))))
            assertNull(view.bitmap)
            server.respond(server.take(), byteArrayOf(), 503)
            await { events.size == 2 }
            assertEquals(2, events[1].getInt(2))
            assertEquals("http", events[1].getString(5))
            assertEquals(NativelyWireError.OK, apply(listOf(
                NativelyCommand.SetProperty(2, "imageExcludeSemantics", NativelyValue.BoolValue(true)))))
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, view.importantForAccessibility)
        }
        host.reset()
    }

    @Test fun sameUriReplacementCancellationRemovalAndResetRejectStaleResults() {
        Server().use { server ->
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(1, "UIView"),
                NativelyCommand.SetProperty(1, "imageSource", source(server, first)),
                NativelyCommand.RegisterEvent(1, "imageState"))))
            val stale = server.take()
            val state = host.getDecorationState(1)!!
            val load = state.imageLoad!!
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.SetProperty(1, "imageSource", source(server, second, "b")))))
            val b = server.take()
            assertTrue(load.cancelled)
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.SetProperty(1, "imageSource", source(server, third)))))
            server.respond(server.take(), fixture())
            await { events.size == 1 }
            val current = state.bitmap
            server.respond(stale, "stale".toByteArray())
            server.respond(b, "stale".toByteArray())
            Thread.sleep(100)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertSame(current, state.bitmap)
            assertNull(state.imageError)
            assertEquals(third, events.single().getString(1))
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.SetProperty(1, "imageSource", source(server, second, "removed")))))
            val removed = server.take()
            val pending = state.imageLoad!!
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.UnregisterEvent(1, "imageState"), NativelyCommand.DeleteNode(1))))
            assertTrue(pending.cancelled)
            server.respond(removed, fixture())
            Thread.sleep(100)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertNull(state.bitmap)
            assertNull(host.registry[1])
            assertEquals(1, events.size)
            assertEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(3, "UIView"),
                NativelyCommand.SetProperty(3, "imageSource", source(server, first, "reset")),
                NativelyCommand.RegisterEvent(3, "imageState"))))
            val reset = server.take()
            host.reset()
            server.respond(reset, fixture())
            Thread.sleep(100)
            Shadows.shadowOf(Looper.getMainLooper()).idle()
            assertTrue(host.registry.isEmpty())
            assertEquals(1, events.size)
        }
        host.reset()
    }

    @Test fun allFitsMirroringDensityAndResizeRenderNativePixels() {
        val view = NativelyImageView(RuntimeEnvironment.getApplication())
        view.bitmap = android.graphics.BitmapFactory.decodeByteArray(fixture(), 0, fixture().size)
        view.density = 1f
        view.layout(0, 0, 48, 48)
        view.update()
        val reference = android.widget.ImageView(RuntimeEnvironment.getApplication())
        reference.setImageBitmap(view.bitmap)
        reference.scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        reference.layout(0, 0, 48, 48)
        val actualPixels = Bitmap.createBitmap(48, 48, Bitmap.Config.ARGB_8888)
        val referencePixels = Bitmap.createBitmap(48, 48, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(actualPixels))
        reference.draw(Canvas(referencePixels))
        assertTrue("Matched Android FIT_CENTER pixels", actualPixels.sameAs(referencePixels))
        // Independently reasoned full-source destination rectangles for 80×40 into 48×48.
        val expected = listOf(floatArrayOf(0f,0f,48f,48f), floatArrayOf(0f,12f,48f,24f),
            floatArrayOf(-24f,0f,96f,48f), floatArrayOf(0f,12f,48f,24f),
            floatArrayOf(-24f,0f,96f,48f), floatArrayOf(-16f,4f,80f,40f), floatArrayOf(0f,12f,48f,24f))
        for (fit in 0..6) {
            view.properties["imageFit"] = NativelyValue.IntValue(fit.toLong())
            view.update()
            val rect = android.graphics.RectF(0f,0f,80f,40f)
            view.imageMatrix.mapRect(rect)
            val r = expected[fit]
            assertEquals(android.graphics.RectF(r[0],r[1],r[0]+r[2],r[1]+r[3]), rect)
        }
        view.properties["imageFit"] = NativelyValue.IntValue(5)
        view.properties["imageAlignment"] = NativelyValue.StringValue("-1,0")
        view.properties["imageMirror"] = NativelyValue.BoolValue(true)
        view.update()
        val result = Bitmap.createBitmap(48,48,Bitmap.Config.ARGB_8888)
        view.draw(Canvas(result))
        assertEquals(Color.BLUE,result.getPixel(2,24))
        assertEquals(Color.RED,result.getPixel(44,24))
        view.layout(0,0,32,32)
        val rect = android.graphics.RectF(0f,0f,80f,40f)
        view.imageMatrix.mapRect(rect)
        assertEquals(android.graphics.RectF(-48f,-4f,32f,36f),rect)
        view.sourceScale = 2.0
        view.density = 2f
        view.update()
        val unchanged = android.graphics.RectF(0f,0f,80f,40f)
        view.imageMatrix.mapRect(unchanged)
        assertEquals(rect,unchanged)
    }

    @Test fun malformedMetadataAndBindingsRejectBeforeEffects() {
        for (value in listOf("[]", "[1,\"0000000000000000\",\"asset://a\",1]",
            "[1,\"$first\",\"asset://../a\",1]", "[1,\"$first\",\"file:///a\",1]",
            "[1,\"$first\",\"https://a.test/a\",0]")) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(NativelyCommand.CreateNode(1,"UIView"),
                NativelyCommand.SetProperty(1,"imageSource",NativelyValue.StringValue(value)))))
            assertNull(host.registry[1])
        }
        assertNotEquals(NativelyWireError.OK, apply(listOf(NativelyCommand.CreateNode(2,"UIImageView"),
            NativelyCommand.RegisterEvent(2,"onTap"))))
        assertNull(host.registry[2])
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(listOf(NativelyCommand.CreateNode(1,"UIView"),
            NativelyCommand.CreateNode(2,"UIImageView"),NativelyCommand.InsertChild(1,2,0),
            NativelyCommand.SetProperty(2,"imageOwner",NativelyValue.StringValue("[1,\"0000000000000001\",\"$first\"]")))))
        assertTrue(host.registry.isEmpty())
    }

    @Test fun orientedNetworkDimensions() {
        Server().use { server ->
            assertEquals(NativelyWireError.OK, apply(listOf(
                NativelyCommand.CreateNode(1, "UIView"),
                NativelyCommand.SetProperty(1, "imageSource", source(server, first)),
                NativelyCommand.RegisterEvent(1, "imageState"))))
            val bytes = File(System.getProperty("natively.image.repo"), "examples/image_composition/assets/rotated.jpg").readBytes()
            server.respond(server.take(), bytes)
            await { events.size == 1 }
            assertEquals(40, events[0].getInt(3))
            assertEquals(80, events[0].getInt(4))
        }
    }

    private fun apply(commands: List<NativelyCommand>): NativelyWireError {
        val payload = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
        fun text(value: String) { val bytes=value.toByteArray(); payload.putShort(bytes.size.toShort()); payload.put(bytes) }
        for (cmd in commands) when (cmd) {
            is NativelyCommand.CreateNode -> { payload.put(1); payload.putLong(cmd.id); text(cmd.type) }
            is NativelyCommand.DeleteNode -> { payload.put(2); payload.putLong(cmd.id) }
            is NativelyCommand.InsertChild -> { payload.put(3); payload.putLong(cmd.parentId); payload.putLong(cmd.childId); payload.putInt(cmd.index) }
            is NativelyCommand.SetFrame -> { payload.put(6); payload.putLong(cmd.id); listOf(cmd.x,cmd.y,cmd.width,cmd.height).forEach(payload::putDouble) }
            is NativelyCommand.SetProperty -> {
                payload.put(7); payload.putLong(cmd.id); text(cmd.name)
                when (val value=cmd.value) {
                    is NativelyValue.NullValue -> payload.put(0)
                    is NativelyValue.BoolValue -> { payload.put(1); payload.put(if(value.value) 1.toByte() else 0.toByte()) }
                    is NativelyValue.IntValue -> { payload.put(2); payload.putLong(value.value) }
                    is NativelyValue.StringValue -> { payload.put(4); text(value.value) }
                    else -> error("Not used by these independent fixtures")
                }
            }
            is NativelyCommand.RegisterEvent -> { payload.put(8); payload.putLong(cmd.id); text(cmd.eventType) }
            is NativelyCommand.UnregisterEvent -> { payload.put(9); payload.putLong(cmd.id); text(cmd.eventType) }
            else -> error("Not used by these independent fixtures")
        }
        payload.flip()
        val result = ByteBuffer.allocate(16 + payload.remaining()).order(ByteOrder.LITTLE_ENDIAN)
        result.putInt(NativelyWireDecoder.MAGIC)
        result.putInt(NativelyWireDecoder.ABI_VERSION)
        result.putInt(commands.size)
        result.putInt(payload.remaining())
        result.put(payload)
        result.flip()
        return host.applyMutations(result)
    }
}
