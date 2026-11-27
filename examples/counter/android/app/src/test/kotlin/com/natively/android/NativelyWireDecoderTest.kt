package com.natively.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder

class NativelyWireDecoderTest {

    @Test fun sheetOfferMetricsHaveIndependentVersionAndExactTail() {
        val identity = NativelyNavigationIdentity(1, 2, 3, 0)
        val environment = NativelyEnvironmentSnapshot(logicalWidth = 300.0, logicalHeight = 100.0)
        val legacy = NativelyNavigationEvents.metrics(identity, 4, 1, environment)
        val extended = NativelyNavigationEvents.metrics(identity, 4, 1, environment, 300.0 to 700.0)
        assertEquals(231, legacy.size)
        assertEquals(1, legacy[0].toInt())
        assertEquals(247, extended.size)
        val bytes = ByteBuffer.wrap(extended).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(2, bytes.getShort(0).toInt())
        assertEquals(240, bytes.getInt(3))
        assertEquals(300.0, bytes.getDouble(231), 0.0)
        assertEquals(700.0, bytes.getDouble(239), 0.0)
        assertTrue(legacy.copyOfRange(7, 231).contentEquals(extended.copyOfRange(7, 231)))
    }

    private val decoder = NativelyWireDecoder()

    @Test
    fun projectionReplacementRetainsRootAndRequiresMatchingRevision() {
        val page = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val detail = NativelyNavigationPresentation(2, 2, 20, 0, 0)
        val sheet = NativelyNavigationPresentation(2, 3, 20, 1, 2)
        val committed = listOf(page, detail)
        val command = NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 5, 3, 2),
            listOf(NativelyNavigationEdit(2, 1, oldPresentation = 2, incoming = sheet)))
        assertEquals(listOf(page, sheet), command.project(committed, 2) { it == 10L || it == 20L })
        assertEquals(listOf(page, detail), committed)
        for (invalid in listOf(command.copy(identity = command.identity.copy(revision = 1)),
            command.copy(edits = listOf(command.edits.single().copy(incoming = sheet.copy(root = 99)))),
            command.copy(edits = listOf(command.edits.single().copy(incoming = sheet.copy(presenter = 99)))))) {
            try {
                invalid.project(committed, 2) { true }
                fail("Accepted invalid ownership/revision")
            } catch (error: NativelyWireException) {
                assertEquals(NativelyWireError.INVALID_NAVIGATION, error.error)
            }
        }
        try {
            command.project(committed, 2) { false }
            fail("Accepted missing materialized root")
        } catch (error: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_NAVIGATION, error.error)
        }
    }

    @Test
    fun navigationEventUsesCanonicalFrame() {
        val expected = """
            01 00 03 20 00 00 00
            01 00 00 00 00 00 00 00
            02 00 00 00 00 00 00 00
            03 00 00 00 00 00 00 00
            00 00 00 00 00 00 00 00
        """.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        org.junit.Assert.assertArrayEquals(expected,
            NativelyNavigationEvents.began(NativelyNavigationIdentity(1, 2, 3, 0)))
    }

    @Test(expected = IllegalArgumentException::class)
    fun cancellationCannotAdvanceRevision() {
        NativelyNavigationEvents.settled(NativelyNavigationIdentity(1, 2, 4, 1),
            1, 2, 0, listOf(NativelyNavigationPresentation(1, 1, 10, 0, 0)))
    }

    @Test(expected = IllegalArgumentException::class)
    fun releaseCannotRepeatPresentationIdentity() {
        NativelyNavigationEvents.released(NativelyNavigationIdentity(1, 2, 3, 0), listOf(5, 5))
    }

    @Test
    fun navigationBeginUsesCanonicalIdentityAndRejectsEveryTruncation() {
        // Literal ABI-v9 fixture, independent of the production encoder.
        val bytes = """
            4e 41 54 56 09 00 00 00 01 00 00 00 26 00 00 00
            0c 03 20 00 00 00
            01 00 00 00 00 00 00 00
            02 00 00 00 00 00 00 00
            03 00 00 00 00 00 00 00
            00 00 00 00 00 00 00 00
        """.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        val command = decoder.decode(ByteBuffer.wrap(bytes)).single() as NativelyCommand.Navigation
        assertEquals(3, command.command.action)
        assertEquals(1L, command.command.identity.epoch)
        assertEquals(2L, command.command.identity.navigator)
        assertEquals(3L, command.command.identity.transaction)
        assertEquals(0L, command.command.identity.revision)
        for (length in 0 until bytes.size) {
            try {
                decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                fail("Accepted truncated navigation fixture at $length")
            } catch (_: NativelyWireException) {
                // Every prefix is invalid, regardless of the framing layer detecting it.
            }
        }
    }

    @Test
    fun zeroEditPrepareLiteralFrameRejectsInvalidIdentityAndTruncation() {
        val bytes = """
            4e 41 54 56 09 00 00 00 01 00 00 00 28 00 00 00
            0c 01 22 00 00 00
            01 00 00 00 00 00 00 00
            02 00 00 00 00 00 00 00
            03 00 00 00 00 00 00 00
            00 00 00 00 00 00 00 00
            00 00
        """.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        val decoded = decoder.decode(ByteBuffer.wrap(bytes)).single() as NativelyCommand.Navigation
        assertEquals(1, decoded.command.action)
        assertTrue(decoded.command.edits.isEmpty())
        assertEquals(3L, decoded.command.identity.transaction)

        val invalid = bytes.copyOf().apply { this[38] = 2 }
        try {
            decoder.decode(ByteBuffer.wrap(invalid))
            fail("Accepted even transaction ID in action 1")
        } catch (_: NativelyWireException) {
            // Prepare commands require a Dart-origin odd transaction ID.
        }
        for (length in 0 until bytes.size) {
            try {
                decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                fail("Accepted truncated navigation fixture at $length")
            } catch (_: NativelyWireException) {
                // Framing or navigation decoding rejects every prefix.
            }
        }
    }

    @Test
    fun publicationOpenMatchesLiteralDartFixtureAndRejectsTruncation() {
        // Same literal bytes as packages/natively_ffi/test/fixtures/publication_open_v9.hex:
        // v8 adds a u16 count of additional exit roots after the scope kind.
        val bytes = """
            4e 41 54 56 09 00 00 00 01 00 00 00 39 00 00 00
            0d 01 33 00 00 00
            01 00 00 00 00 00 00 00
            02 00 00 00 00 00 00 00
            03 00 00 00 00 00 00 00
            00 00 00 00 00 00 00 00
            04 00 00 00 00 00 00 00
            05 00 00 00 00 00 00 00
            00
            00 00
        """.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        val open = decoder.decode(ByteBuffer.wrap(bytes)).single() as NativelyCommand.PublicationOpen
        assertTrue(open.additionalExitRootIds.isEmpty())
        assertEquals(1L, open.sessionEpoch)
        assertEquals(2L, open.boundaryNodeId)
        assertEquals(3L, open.publicationId)
        assertEquals(0L, open.expectedPublishedGeneration)
        assertEquals(4L, open.candidateRootId)
        assertEquals(5L, open.oldRootId)
        assertEquals(0, open.scopeKind)
        for (length in 0 until bytes.size) {
            try {
                decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                fail("Accepted truncated publication OPEN at $length")
            } catch (_: NativelyWireException) {
                // Framing or publication decoding must reject every prefix.
            }
        }
    }

    @Test
    fun publicationStageMatchesLiteralDartFixtureAndRejectsMalformedBodies() {
        val hex = javaClass.getResourceAsStream("/publication_stage_v9.hex")!!
            .bufferedReader().use { it.readText() }
        val bytes = hex.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        val stage = decoder.decode(ByteBuffer.wrap(bytes)).single() as NativelyCommand.PublicationStage
        assertEquals(1L, stage.sessionEpoch)
        assertEquals(2L, stage.boundaryNodeId)
        assertEquals(3L, stage.publicationId)
        assertEquals(4L, stage.candidateRootId)
        assertEquals(1L, stage.stageRevision)
        assertEquals(1, stage.required.size)
        assertEquals(4L, stage.required.single().navigatorNodeId)
        assertEquals(7L, stage.required.single().presentationId)
        assertEquals(8L, stage.required.single().contentRootId)
        assertEquals(1L, stage.required.single().metricsGeneration)
        assertEquals(2, stage.mutations.size)
        assertTrue(stage.mutations.first() is NativelyCommand.CreateNode)
        assertTrue(stage.mutations.last() is NativelyCommand.SetFrame)

        for (length in 0 until bytes.size) {
            try {
                decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                fail("Accepted truncated publication STAGE at $length")
            } catch (_: NativelyWireException) {
                // All incomplete prefixes must fail at framing or record validation.
            }
        }
        fun reject(offset: Int, value: Byte) {
            val malformed = bytes.copyOf().also { it[offset] = value }
            try {
                decoder.decode(ByteBuffer.wrap(malformed))
                fail("Accepted malformed STAGE at byte $offset")
            } catch (_: NativelyWireException) {}
        }
        reject(17, 3) // Unsupported action.
        reject(70, 2) // Manifest count exceeds body.
        reject(104, 0) // Mutation count differs from nested record stream.
        reject(108, 0) // Nested byte length differs from body.
        reject(72, 0) // Required navigator ID must be positive.
    }

    @Test
    fun publicationPublishMatchesLiteralDartFixtureAndRejectsMalformedBodies() {
        val hex = javaClass.getResourceAsStream("/publication_publish_v9.hex")!!
            .bufferedReader().use { it.readText() }
        val bytes = hex.trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        val publish = decoder.decode(ByteBuffer.wrap(bytes)).single() as NativelyCommand.PublicationPublish
        assertEquals(1L, publish.sessionEpoch)
        assertEquals(2L, publish.boundaryNodeId)
        assertEquals(3L, publish.publicationId)
        assertEquals(0L, publish.expectedPublishedGeneration)
        assertEquals(4L, publish.candidateRootId)
        assertEquals(1L, publish.stageRevision)
        assertEquals(4, publish.mutations.size)
        assertTrue(publish.mutations[0] is NativelyCommand.RemoveChild)
        assertTrue(publish.mutations[1] is NativelyCommand.DeleteNode)
        assertTrue(publish.mutations[2] is NativelyCommand.CreateNode)
        assertTrue(publish.mutations[3] is NativelyCommand.InsertChild)

        for (length in 0 until bytes.size) {
            try {
                decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                fail("Accepted truncated publication PUBLISH at $length")
            } catch (_: NativelyWireException) {
                // Framing or record validation must reject every incomplete prefix.
            }
        }
        fun reject(offset: Int, value: Byte) {
            val malformed = bytes.copyOf().also { it[offset] = value }
            try {
                decoder.decode(ByteBuffer.wrap(malformed))
                fail("Accepted malformed PUBLISH at byte $offset")
            } catch (_: NativelyWireException) {}
        }
        reject(17, 2) // Wrong action and body shape.
        reject(18, 0) // Wrong record length.
        reject(70, 5) // Mutation count does not match nested records.
        reject(74, 0) // Nested byte count does not match body.
        reject(22, 0) // Epoch must be positive.
    }

    @Test
    fun publicationRecoveryActionsMatchSharedFixturesAndRejectMalformedBodies() {
        fun fixture(name: String): ByteArray = javaClass.getResourceAsStream("/$name.hex")!!
            .bufferedReader().use { it.readText() }
            .trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()

        val abortBytes = fixture("publication_abort_v9")
        val abort = decoder.decode(ByteBuffer.wrap(abortBytes)).single() as NativelyCommand.PublicationAbort
        assertEquals(1L, abort.sessionEpoch)
        assertEquals(2L, abort.boundaryNodeId)
        assertEquals(3L, abort.publicationId)
        assertEquals(0L, abort.expectedPublishedGeneration)
        assertEquals(4L, abort.candidateRootId)
        assertEquals(1, abort.reason)

        val queryBytes = fixture("publication_query_status_v9")
        val query = decoder.decode(ByteBuffer.wrap(queryBytes)).single() as NativelyCommand.PublicationQueryStatus
        assertEquals(1L, query.sessionEpoch)
        assertEquals(2L, query.boundaryNodeId)
        assertEquals(3L, query.publicationId)
        assertEquals(0L, query.expectedPublishedGeneration)
        assertEquals(4L, query.candidateRootId)

        for (bytes in listOf(abortBytes, queryBytes)) {
            for (length in 0 until bytes.size) {
                try {
                    decoder.decode(ByteBuffer.wrap(bytes.copyOf(length)))
                    fail("Accepted truncated publication recovery action at $length")
                } catch (_: NativelyWireException) {
                    // The framing layer or exact body length must reject every prefix.
                }
            }
            try {
                decoder.decode(ByteBuffer.wrap(bytes + 0.toByte()))
                fail("Accepted trailing publication recovery bytes")
            } catch (_: NativelyWireException) {}
        }
        val invalidReason = abortBytes.copyOf().also { it[it.lastIndex] = 3 }
        try {
            decoder.decode(ByteBuffer.wrap(invalidReason))
            fail("Accepted invalid ABORT reason")
        } catch (_: NativelyWireException) {}
    }

    private fun header(mutationCount: Int, payloadLength: Int): ByteBuffer {
        val buf = ByteBuffer.allocate(16 + payloadLength).order(ByteOrder.LITTLE_ENDIAN)
        buf.putInt(0x5654414E) // 'NATV'
        buf.putInt(NativelyWireDecoder.ABI_VERSION) // Current mutation ABI
        buf.putInt(mutationCount)
        buf.putInt(payloadLength)
        return buf
    }

    @Test
    fun correctScrollOffsetDecodesAndRejectsNonFiniteDeltas() {
        fun record(delta: Double): ByteBuffer {
            val buf = header(1, 17)
            buf.put(0x0E)
            buf.putLong(77L)
            buf.putDouble(delta)
            buf.flip()
            return buf
        }
        assertEquals(
            NativelyCommand.CorrectScrollOffset(77L, -560.5),
            decoder.decode(record(-560.5)).single()
        )
        for (delta in listOf(Double.NaN, Double.POSITIVE_INFINITY)) {
            try {
                decoder.decode(record(delta))
                fail("Accepted non-finite delta $delta")
            } catch (_: NativelyWireException) {}
        }
    }

    @Test
    fun testDecodeEmptyBatch() {
        val buf = header(0, 0)
        buf.flip()
        val commands = decoder.decode(buf)
        assertTrue(commands.isEmpty())
    }

    @Test
    fun testRejectsInvalidMagic() {
        val buf = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        buf.putInt(0x12345678)
        buf.putInt(NativelyWireDecoder.ABI_VERSION)
        buf.putInt(0)
        buf.putInt(0)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_MAGIC")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_MAGIC, e.error)
        }
    }

    @Test
    fun previousAbiVersionFrameIsRejected() {
        // A well-formed ABI v6 frame is refused by the v9 decoder at the header
        // rather than reinterpreted under the newer layout.
        val bytes = javaClass.getResourceAsStream("/publication_stage_v6.hex")!!
            .bufferedReader().use { it.readText() }
            .trim().split(Regex("\\s+")).map { it.toInt(16).toByte() }.toByteArray()
        try {
            decoder.decode(ByteBuffer.wrap(bytes))
            fail("Accepted an ABI v6 frame")
        } catch (error: NativelyWireException) {
            assertEquals(NativelyWireError.UNSUPPORTED_VERSION, error.error)
        }
    }

    @Test
    fun testRejectsUnsupportedVersion() {
        val buf = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        buf.putInt(0x5654414E)
        buf.putInt(99) // Unsupported version
        buf.putInt(0)
        buf.putInt(0)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected UNSUPPORTED_VERSION")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.UNSUPPORTED_VERSION, e.error)
        }
    }

    @Test
    fun testRejectsHeaderPayloadLengthMismatch() {
        val buf = ByteBuffer.allocate(20).order(ByteOrder.LITTLE_ENDIAN)
        buf.putInt(0x5654414E)
        buf.putInt(NativelyWireDecoder.ABI_VERSION)
        buf.putInt(0)
        buf.putInt(10) // Claims 10 bytes payload, but only 4 provided
        buf.putInt(0)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_LENGTH")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_LENGTH, e.error)
        }
    }

    @Test
    fun testRejectsTruncatedBuffer() {
        val buf = ByteBuffer.allocate(10).order(ByteOrder.LITTLE_ENDIAN)
        buf.putInt(0x5654414E)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_LENGTH")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_LENGTH, e.error)
        }
    }

    @Test
    fun testDecodeCanonicalCounterBatch() {
        // Construct canonical Phase 4/5 initial Counter batch:
        // CREATE_NODE(0, "UIView")
        // CREATE_NODE(1, "UILabel")
        // CREATE_NODE(2, "UIButton")
        // SET_FRAME(0, 0, 0, 200, 120)
        // SET_FRAME(1, 0, 0, 200, 50)
        // SET_FRAME(2, 0, 70, 200, 50)
        // SET_PROPERTY(1, "text", StringValue("Count: 0"))
        // SET_PROPERTY(2, "title", StringValue("Increment"))
        // REGISTER_EVENT(2, "onPressed")
        // INSERT_CHILD(0, 1, 0)
        // INSERT_CHILD(0, 2, 1)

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

        // 7. SET_PROPERTY(1, "text", "Count: 0")
        payload.put(0x07)
        payload.putLong(1)
        payload.putShort(4)
        payload.put("text".toByteArray(Charsets.UTF_8))
        payload.put(0x04) // String tag
        payload.putShort(8)
        payload.put("Count: 0".toByteArray(Charsets.UTF_8))

        // 8. SET_PROPERTY(2, "title", "Increment")
        payload.put(0x07)
        payload.putLong(2)
        payload.putShort(5)
        payload.put("title".toByteArray(Charsets.UTF_8))
        payload.put(0x04) // String tag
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

        val fullBuf = header(11, payloadLen)
        fullBuf.put(payload)
        fullBuf.flip()

        val commands = decoder.decode(fullBuf)
        assertEquals(11, commands.size)

        assertEquals(NativelyCommand.CreateNode(0, "UIView"), commands[0])
        assertEquals(NativelyCommand.CreateNode(1, "UILabel"), commands[1])
        assertEquals(NativelyCommand.CreateNode(2, "UIButton"), commands[2])
        assertEquals(NativelyCommand.SetFrame(0, 0.0, 0.0, 200.0, 120.0), commands[3])
        assertEquals(NativelyCommand.SetFrame(1, 0.0, 0.0, 200.0, 50.0), commands[4])
        assertEquals(NativelyCommand.SetFrame(2, 0.0, 70.0, 200.0, 50.0), commands[5])
        assertEquals(NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue("Count: 0")), commands[6])
        assertEquals(NativelyCommand.SetProperty(2, "title", NativelyValue.StringValue("Increment")), commands[7])
        assertEquals(NativelyCommand.RegisterEvent(2, "onPressed"), commands[8])
        assertEquals(NativelyCommand.InsertChild(0, 1, 0), commands[9])
        assertEquals(NativelyCommand.InsertChild(0, 2, 1), commands[10])
    }

    @Test
    fun testRejectsNegativeFrameDimensions() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x06) // SET_FRAME
        payload.putLong(1)
        payload.putDouble(0.0)
        payload.putDouble(0.0)
        payload.putDouble(-100.0) // Negative width!
        payload.putDouble(50.0)
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_GEOMETRY")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_GEOMETRY, e.error)
        }
    }

    @Test
    fun testRejectsNaNAndInfFrame() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x06) // SET_FRAME
        payload.putLong(1)
        payload.putDouble(Double.NaN)
        payload.putDouble(0.0)
        payload.putDouble(100.0)
        payload.putDouble(50.0)
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_GEOMETRY")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_GEOMETRY, e.error)
        }
    }

    @Test
    fun testRejectsNonCanonicalBoolean() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x07) // SET_PROPERTY
        payload.putLong(1)
        payload.putShort(6)
        payload.put("hidden".toByteArray(Charsets.UTF_8))
        payload.put(0x01) // BOOL tag
        payload.put(0x02) // Non-canonical byte (must be 0 or 1)
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_PROPERTY_TYPE")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, e.error)
        }
    }

    @Test
    fun testRejectsUnknownOpcode() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0xFF.toByte()) // Unknown opcode
        payload.putLong(1)
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected UNKNOWN_OPCODE")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.UNKNOWN_OPCODE, e.error)
        }
    }

    @Test
    fun testRejectsTrailingBytes() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x02) // DELETE_NODE
        payload.putLong(1)
        payload.put(0x00) // Extraneous trailing byte!
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected TRAILING_BYTES")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.TRAILING_BYTES, e.error)
        }
    }

    @Test
    fun testRejectsHugeMutationCountWithoutOOM() {
        val buf = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        buf.put(0x4E.toByte()) // 'N'
        buf.put(0x41.toByte()) // 'A'
        buf.put(0x54.toByte()) // 'T'
        buf.put(0x56.toByte()) // 'V'
        buf.putInt(NativelyWireDecoder.ABI_VERSION) // Current mutation ABI
        buf.putInt(Int.MAX_VALUE) // Huge mutation count: 2147483647
        buf.putInt(0)          // Zero payload length
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected TRUNCATED_BUFFER or INVALID_LENGTH")
        } catch (e: NativelyWireException) {
            assertTrue(
                e.error == NativelyWireError.TRUNCATED_BUFFER ||
                e.error == NativelyWireError.INVALID_LENGTH
            )
        }
    }

    @Test
    fun testRejectsNegativeScrollToOffset() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x0A) // SCROLL_TO
        payload.putLong(100L)
        payload.putDouble(-25.0) // Negative offset!
        payload.put(0.toByte()) // animated: false
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_GEOMETRY")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_GEOMETRY, e.error)
        }
    }

    @Test
    fun testDecodeAnimatedScrollTo() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x0A) // SCROLL_TO
        payload.putLong(200L)
        payload.putDouble(450.5)
        payload.put(1.toByte()) // animated: true
        payload.putInt(350000)  // 350ms in microseconds
        payload.put(4.toByte()) // curveId = 4 (easeInOut)
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        val commands = decoder.decode(buf)
        assertEquals(1, commands.size)
        assertTrue(commands[0] is NativelyCommand.ScrollTo)
        val cmd = commands[0] as NativelyCommand.ScrollTo
        assertEquals(200L, cmd.id)
        assertEquals(450.5, cmd.offset, 0.0001)
        assertTrue(cmd.animated)
        assertEquals(350000L, cmd.durationMicros)
        assertEquals(4, cmd.curveId)
    }

    @Test
    fun testRejectsTruncatedAnimatedScrollTo() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x0A) // SCROLL_TO
        payload.putLong(200L)
        payload.putDouble(450.5)
        payload.put(1.toByte()) // animated: true, but missing duration/curve!
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected TRUNCATED_BUFFER")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.TRUNCATED_BUFFER, e.error)
        }
    }

    @Test
    fun testRejectsInvalidCurveIdInScrollTo() {
        val payload = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x0A) // SCROLL_TO
        payload.putLong(200L)
        payload.putDouble(450.5)
        payload.put(1.toByte()) // animated: true
        payload.putInt(350000)
        payload.put(99.toByte()) // Invalid curveId > 4
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_PROPERTY_TYPE")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, e.error)
        }
    }

    @Test
    fun testDecodeEnsureVisible() {
        val payload = ByteBuffer.allocate(128).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x0B)
        payload.putLong(200L)
        listOf(
            1.0, 280.0, 98.0, 40.0,
            20.0, 20.0, 20.0, 20.0,
            0.0, 0.0, 0.0, 80.0
        ).forEach(payload::putDouble)
        payload.put(1.toByte())
        payload.putInt(250_000)
        payload.put(3.toByte())
        payload.flip()

        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        val command = decoder.decode(buf).single() as NativelyCommand.EnsureVisible
        assertEquals(200L, command.id)
        assertEquals(280.0, command.descendantY, 0.001)
        assertEquals(20.0, command.paddingBottom, 0.001)
        assertEquals(80.0, command.viewportInsetBottom, 0.001)
        assertTrue(command.animated)
        assertEquals(250_000L, command.durationMicros)
        assertEquals(3, command.curveId)
    }

    @Test
    fun testDecodeAttributedTextProperty() {
        val text = "Hello Rich"
        val textBytes = text.toByteArray(Charsets.UTF_8)
        val payload = ByteBuffer.allocate(128).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x07) // SET_PROPERTY
        payload.putLong(101L) // node id
        payload.putShort(4.toShort()) // name length
        payload.put("text".toByteArray(Charsets.UTF_8))
        payload.put(0x08) // TAG_ATTRIBUTED_TEXT
        payload.putShort(textBytes.size.toShort())
        payload.put(textBytes)
        payload.putShort(2.toShort()) // 2 runs

        // Run 0: 0..5, fontSize: 16.0, weight: 400, style: 0, no color, no family
        payload.putInt(0)
        payload.putInt(5)
        payload.putDouble(16.0)
        payload.putShort(400.toShort())
        payload.put(0.toByte())
        payload.put(0.toByte()) // hasColor = 0
        payload.putShort(0.toShort()) // familyLen = 0

        // Run 1: 5..10, fontSize: 24.0, weight: 700, style: 1, color: 0xFFFF0000, no family
        payload.putInt(5)
        payload.putInt(10)
        payload.putDouble(24.0)
        payload.putShort(700.toShort())
        payload.put(1.toByte()) // italic
        payload.put(1.toByte()) // hasColor = 1
        payload.putInt(0xFFFF0000.toInt())
        payload.putShort(0.toShort())

        payload.flip()
        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        val commands = decoder.decode(buf)
        assertEquals(1, commands.size)
        val cmd = commands[0] as NativelyCommand.SetProperty
        assertEquals(101L, cmd.id)
        assertEquals("text", cmd.name)
        assertTrue(cmd.value is NativelyValue.AttributedTextValue)
        val attr = (cmd.value as NativelyValue.AttributedTextValue).value
        assertEquals("Hello Rich", attr.text)
        assertEquals(2, attr.runs.size)
        assertEquals(0L, attr.runs[0].start)
        assertEquals(5L, attr.runs[0].end)
        assertEquals(16.0, attr.runs[0].fontSize, 0.001)
        assertEquals(400, attr.runs[0].fontWeight)
        assertEquals(null, attr.runs[0].color)

        assertEquals(5L, attr.runs[1].start)
        assertEquals(10L, attr.runs[1].end)
        assertEquals(24.0, attr.runs[1].fontSize, 0.001)
        assertEquals(700, attr.runs[1].fontWeight)
        assertEquals(1, attr.runs[1].fontStyle)
        assertEquals(0xFFFF0000L, attr.runs[1].color)
    }

    @Test
    fun testRejectsAttributedTextInvalidBounds() {
        val text = "Short"
        val textBytes = text.toByteArray(Charsets.UTF_8)
        val payload = ByteBuffer.allocate(128).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(0x07) // SET_PROPERTY
        payload.putLong(102L)
        payload.putShort(4.toShort())
        payload.put("text".toByteArray(Charsets.UTF_8))
        payload.put(0x08) // TAG_ATTRIBUTED_TEXT
        payload.putShort(textBytes.size.toShort())
        payload.put(textBytes)
        payload.putShort(1.toShort()) // 1 run

        // Run with end > text.length (0..10 for "Short" of length 5)
        payload.putInt(0)
        payload.putInt(10) // out of bounds!
        payload.putDouble(16.0)
        payload.putShort(400.toShort())
        payload.put(0.toByte())
        payload.put(0.toByte())
        payload.putShort(0.toShort())

        payload.flip()
        val buf = header(1, payload.remaining())
        buf.put(payload)
        buf.flip()

        try {
            decoder.decode(buf)
            fail("Expected INVALID_PROPERTY_TYPE for out of bounds span")
        } catch (e: NativelyWireException) {
            assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, e.error)
        }
    }
}
