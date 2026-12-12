package com.natively.android

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.StandardCharsets

/**
 * Host error codes matching docs/FFI_ABI.md and protocol.dart.
 */
enum class NativelyWireError(val code: Int) {
    OK(0),
    NULL_BUFFER(-1),
    INVALID_LENGTH(-2),
    INVALID_MAGIC(-3),
    UNSUPPORTED_VERSION(-4),
    TRUNCATED_BUFFER(-5),
    UNKNOWN_OPCODE(-6),
    UNKNOWN_NODE_ID(-7),
    DUPLICATE_NODE_ID(-8),
    INVALID_PARENT(-9),
    INVALID_CHILD_INDEX(-10),
    UNSUPPORTED_VIEW_TYPE(-11),
    INVALID_PROPERTY_TYPE(-12),
    INVALID_GEOMETRY(-13),
    THREAD_VIOLATION(-14),
    TRAILING_BYTES(-15),
    MALFORMED_UTF8(-16),
    SELF_PARENTING(-17),
    ACTIVE_EVENT_REGISTRATIONS(-18),
    HOST_NOT_READY(-19),
    INVALID_NAVIGATION(-20),
    NAVIGATION_UNAVAILABLE(-21),
    NAVIGATION_FAILED(-22),
    INVALID_PUBLICATION(-23),
    PUBLICATION_STALE_EPOCH(-24),
    PUBLICATION_SCOPE_MISMATCH(-25),
    PUBLICATION_BASELINE_MISMATCH(-26),
    PUBLICATION_GEOMETRY_MISMATCH(-27),
    PUBLICATION_PLATFORM_UNAVAILABLE(-28),
    PUBLICATION_STAGE_FAILED(-29),
    PUBLICATION_NOT_DRAWABLE(-30);

    companion object {
        fun fromCode(code: Int): NativelyWireError =
            entries.find { it.code == code } ?: UNKNOWN_OPCODE
    }
}

class NativelyWireException(val error: NativelyWireError, message: String? = null) :
    Exception(message ?: "Natively wire protocol error: ${error.name} (${error.code})")

data class NativelyTextRun(
    val start: Long,
    val end: Long,
    val fontSize: Double,
    val fontWeight: Int,
    val fontStyle: Int,
    val color: Long?,
    val fontFamily: String?,
    val colorValue: NativelyColor? = null
)

data class NativelyAttributedText(
    val text: String,
    val runs: List<NativelyTextRun>
)

/**
 * Decoded property values matching docs/FFI_ABI.md typed property value tags.
 */
sealed class NativelyValue {
    object NullValue : NativelyValue()
    data class BoolValue(val value: Boolean) : NativelyValue()
    data class IntValue(val value: Long) : NativelyValue()
    data class DoubleValue(val value: Double) : NativelyValue()
    data class StringValue(val value: String) : NativelyValue()
    data class RectValue(val x: Double, val y: Double, val width: Double, val height: Double) : NativelyValue()
    data class SizeValue(val width: Double, val height: Double) : NativelyValue()
    data class ColorValue(val argb: Long) : NativelyValue()
    data class ExtendedColorValue(val value: NativelyColor) : NativelyValue()
    data class AttributedTextValue(val value: NativelyAttributedText) : NativelyValue()
}

/**
 * Decoded mutation commands matching docs/FFI_ABI.md record opcodes.
 */
sealed class NativelyCommand {
    data class PublicationOpen(
        val sessionEpoch: Long,
        val boundaryNodeId: Long,
        val publicationId: Long,
        val expectedPublishedGeneration: Long,
        val candidateRootId: Long,
        val oldRootId: Long,
        val scopeKind: Int,
        val additionalExitRootIds: List<Long> = emptyList()
    ) : NativelyCommand()

    data class PublicationRequiredPresentation(
        val navigatorNodeId: Long,
        val presentationId: Long,
        val contentRootId: Long,
        val metricsGeneration: Long
    )

    data class PublicationStage(
        val sessionEpoch: Long,
        val boundaryNodeId: Long,
        val publicationId: Long,
        val expectedPublishedGeneration: Long,
        val candidateRootId: Long,
        val stageRevision: Long,
        val required: List<PublicationRequiredPresentation>,
        val mutations: List<NativelyCommand>,
        val mutationBytes: ByteArray
    ) : NativelyCommand()

    data class PublicationPublish(
        val sessionEpoch: Long,
        val boundaryNodeId: Long,
        val publicationId: Long,
        val expectedPublishedGeneration: Long,
        val candidateRootId: Long,
        val stageRevision: Long,
        val mutations: List<NativelyCommand>,
        val mutationBytes: ByteArray
    ) : NativelyCommand()

    data class PublicationAbort(
        val sessionEpoch: Long,
        val boundaryNodeId: Long,
        val publicationId: Long,
        val expectedPublishedGeneration: Long,
        val candidateRootId: Long,
        val reason: Int
    ) : NativelyCommand()

    data class PublicationQueryStatus(
        val sessionEpoch: Long,
        val boundaryNodeId: Long,
        val publicationId: Long,
        val expectedPublishedGeneration: Long,
        val candidateRootId: Long
    ) : NativelyCommand()

    data class Navigation(val command: NativelyNavigationCommand) : NativelyCommand()
    data class CreateNode(val id: Long, val type: String) : NativelyCommand()
    data class DeleteNode(val id: Long) : NativelyCommand()
    data class InsertChild(val parentId: Long, val childId: Long, val index: Int) : NativelyCommand()
    data class MoveChild(val parentId: Long, val childId: Long, val newIndex: Int) : NativelyCommand()
    data class RemoveChild(val parentId: Long, val childId: Long) : NativelyCommand()
    data class SetFrame(val id: Long, val x: Double, val y: Double, val width: Double, val height: Double) : NativelyCommand()
    data class SetProperty(val id: Long, val name: String, val value: NativelyValue) : NativelyCommand()
    data class RegisterEvent(val id: Long, val eventType: String) : NativelyCommand()
    data class UnregisterEvent(val id: Long, val eventType: String) : NativelyCommand()
    data class ScrollTo(val id: Long, val offset: Double, val animated: Boolean, val durationMicros: Long = 0L, val curveId: Int = 0) : NativelyCommand()
    /** ADR-0018: relative, momentum-preserving logical offset correction. */
    data class MenuActive(val id: Long, val owner: Long, val active: Boolean) : NativelyCommand()
    data class SearchActive(val id: Long, val active: Boolean) : NativelyCommand()
    data class CorrectScrollOffset(val id: Long, val delta: Double) : NativelyCommand()
    data class EnsureVisible(
        val id: Long,
        val descendantX: Double,
        val descendantY: Double,
        val descendantWidth: Double,
        val descendantHeight: Double,
        val paddingLeft: Double,
        val paddingTop: Double,
        val paddingRight: Double,
        val paddingBottom: Double,
        val viewportInsetLeft: Double,
        val viewportInsetTop: Double,
        val viewportInsetRight: Double,
        val viewportInsetBottom: Double,
        val animated: Boolean,
        val durationMicros: Long = 0L,
        val curveId: Int = 0
    ) : NativelyCommand()
}

/**
 * Canonical Little-Endian binary wire protocol decoder (ABI v5).
 */
class NativelyWireDecoder {
    companion object {
        const val MAGIC = 0x5654414E // 'NATV' in Little-Endian
        const val ABI_VERSION = 9
        const val HEADER_SIZE = 16

        const val OPCODE_CREATE_NODE: Byte = 0x01
        const val OPCODE_DELETE_NODE: Byte = 0x02
        const val OPCODE_INSERT_CHILD: Byte = 0x03
        const val OPCODE_MOVE_CHILD: Byte = 0x04
        const val OPCODE_REMOVE_CHILD: Byte = 0x05
        const val OPCODE_SET_FRAME: Byte = 0x06
        const val OPCODE_SET_PROPERTY: Byte = 0x07
        const val OPCODE_REGISTER_EVENT: Byte = 0x08
        const val OPCODE_UNREGISTER_EVENT: Byte = 0x09
        const val OPCODE_SCROLL_TO: Byte = 0x0A
        const val OPCODE_ENSURE_VISIBLE: Byte = 0x0B
        const val OPCODE_CORRECT_SCROLL_OFFSET: Byte = 0x0E

        const val TAG_NULL: Byte = 0x00
        const val TAG_BOOL: Byte = 0x01
        const val TAG_INT: Byte = 0x02
        const val TAG_DOUBLE: Byte = 0x03
        const val TAG_STRING: Byte = 0x04
        const val TAG_RECT: Byte = 0x05
        const val TAG_SIZE: Byte = 0x06
        const val TAG_COLOR: Byte = 0x07
        const val TAG_ATTRIBUTED_TEXT: Byte = 0x08
        const val TAG_COLOR_VALUE: Byte = 0x09
        const val TAG_ATTRIBUTED_TEXT_VALUE: Byte = 0x0A
    }

    fun decode(buffer: ByteBuffer): List<NativelyCommand> {
        val le = buffer.duplicate().order(ByteOrder.LITTLE_ENDIAN)

        if (le.remaining() < HEADER_SIZE) {
            throw NativelyWireException(NativelyWireError.INVALID_LENGTH)
        }

        val magic = le.getInt()
        if (magic != MAGIC) {
            throw NativelyWireException(NativelyWireError.INVALID_MAGIC)
        }

        val version = le.getInt()
        if (version != ABI_VERSION) {
            throw NativelyWireException(NativelyWireError.UNSUPPORTED_VERSION)
        }

        val mutationCount = le.getInt()
        if (mutationCount < 0) {
            throw NativelyWireException(NativelyWireError.INVALID_LENGTH)
        }

        val payloadLength = le.getInt()
        if (payloadLength < 0 || le.remaining() != payloadLength) {
            throw NativelyWireException(NativelyWireError.INVALID_LENGTH)
        }

        // Guard against unbounded allocation from malicious/corrupt mutation count.
        // Each valid mutation record requires at least 9 bytes (e.g. DELETE_NODE: 1 byte opcode + 8 byte id).
        val maxPossibleMutations = payloadLength / 9
        val initialCapacity = minOf(mutationCount, maxPossibleMutations)
        val commands = ArrayList<NativelyCommand>(initialCapacity)

        for (i in 0 until mutationCount) {
            if (!le.hasRemaining()) {
                throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
            }

            val opcode = le.get()
            when (opcode) {
                OPCODE_CREATE_NODE -> {
                    if (le.remaining() < 8 + 2) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val type = readString(le)
                    commands.add(NativelyCommand.CreateNode(id, type))
                }

                OPCODE_DELETE_NODE -> {
                    if (le.remaining() < 8) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    commands.add(NativelyCommand.DeleteNode(id))
                }

                OPCODE_INSERT_CHILD -> {
                    if (le.remaining() < 8 + 8 + 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val parentId = le.getLong()
                    val childId = le.getLong()
                    val index = le.getInt()
                    if (index < 0) throw NativelyWireException(NativelyWireError.INVALID_CHILD_INDEX)
                    commands.add(NativelyCommand.InsertChild(parentId, childId, index))
                }

                OPCODE_MOVE_CHILD -> {
                    if (le.remaining() < 8 + 8 + 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val parentId = le.getLong()
                    val childId = le.getLong()
                    val newIndex = le.getInt()
                    if (newIndex < 0) throw NativelyWireException(NativelyWireError.INVALID_CHILD_INDEX)
                    commands.add(NativelyCommand.MoveChild(parentId, childId, newIndex))
                }

                OPCODE_REMOVE_CHILD -> {
                    if (le.remaining() < 8 + 8) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val parentId = le.getLong()
                    val childId = le.getLong()
                    commands.add(NativelyCommand.RemoveChild(parentId, childId))
                }

                OPCODE_SET_FRAME -> {
                    if (le.remaining() < 8 + 8 * 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val x = le.getDouble()
                    val y = le.getDouble()
                    val width = le.getDouble()
                    val height = le.getDouble()

                    if (!x.isFinite() || !y.isFinite() || !width.isFinite() || !height.isFinite() ||
                        width < 0.0 || height < 0.0) {
                        throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                    }

                    commands.add(NativelyCommand.SetFrame(id, x, y, width, height))
                }

                OPCODE_SET_PROPERTY -> {
                    if (le.remaining() < 8 + 2) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val name = readString(le)
                    val value = readValue(le)
                    commands.add(NativelyCommand.SetProperty(id, name, value))
                }

                OPCODE_REGISTER_EVENT -> {
                    if (le.remaining() < 8 + 2) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val eventType = readString(le)
                    commands.add(NativelyCommand.RegisterEvent(id, eventType))
                }

                OPCODE_UNREGISTER_EVENT -> {
                    if (le.remaining() < 8 + 2) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val eventType = readString(le)
                    commands.add(NativelyCommand.UnregisterEvent(id, eventType))
                }

                0x10.toByte() -> {
                    if (le.remaining() < 17) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.long
                    val owner = le.long
                    val active = le.get().toInt()
                    if (owner <= 0 || active !in 0..1) throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    commands.add(NativelyCommand.MenuActive(id, owner, active == 1))
                }

                0x0F.toByte() -> {
                    if (le.remaining() < 9) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.long
                    val active = le.get().toInt()
                    if (active !in 0..1) throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    commands.add(NativelyCommand.SearchActive(id, active == 1))
                }

                OPCODE_CORRECT_SCROLL_OFFSET -> {
                    if (le.remaining() < 8 + 8) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val delta = le.getDouble()
                    if (!delta.isFinite()) throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                    commands.add(NativelyCommand.CorrectScrollOffset(id, delta))
                }

                OPCODE_SCROLL_TO -> {
                    if (le.remaining() < 8 + 8 + 1) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val id = le.getLong()
                    val offset = le.getDouble()
                    val animatedByte = le.get()
                    if (!offset.isFinite() || offset < 0.0) {
                        throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                    }
                    if (animatedByte != 0.toByte() && animatedByte != 1.toByte()) {
                        throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val animated = animatedByte == 1.toByte()
                    var durationMicros = 0L
                    var curveId = 0
                    if (animated) {
                        if (le.remaining() < 4 + 1) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                        val rawDuration = le.getInt()
                        durationMicros = rawDuration.toLong() and 0xFFFFFFFFL
                        val curveByte = le.get().toInt() and 0xFF
                        if (curveByte > 4) {
                            throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                        }
                        curveId = curveByte
                    }
                    commands.add(NativelyCommand.ScrollTo(id, offset, animated, durationMicros, curveId))
                }

                OPCODE_ENSURE_VISIBLE -> {
                    if (le.remaining() < 8 + 12 * 8 + 1) {
                        throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    }
                    val id = le.getLong()
                    val values = DoubleArray(12) { le.getDouble() }
                    if (values.any { !it.isFinite() } || values[2] < 0.0 || values[3] < 0.0 ||
                        values.copyOfRange(4, 12).any { it < 0.0 }) {
                        throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                    }
                    val animatedByte = le.get()
                    if (animatedByte != 0.toByte() && animatedByte != 1.toByte()) {
                        throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val animated = animatedByte == 1.toByte()
                    var durationMicros = 0L
                    var curveId = 0
                    if (animated) {
                        if (le.remaining() < 5) {
                            throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                        }
                        durationMicros = le.getInt().toLong() and 0xFFFFFFFFL
                        curveId = le.get().toInt() and 0xFF
                        if (curveId > 4) {
                            throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                        }
                    }
                    commands.add(
                        NativelyCommand.EnsureVisible(
                            id,
                            values[0], values[1], values[2], values[3],
                            values[4], values[5], values[6], values[7],
                            values[8], values[9], values[10], values[11],
                            animated, durationMicros, curveId
                        )
                    )
                }

                0x0C.toByte() -> {
                    if (le.remaining() < 5) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val action = le.get().toInt() and 0xff
                    val length = le.int.toLong() and 0xffffffffL
                    if (length > le.remaining()) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val body = le.slice().order(ByteOrder.LITTLE_ENDIAN)
                    body.limit(length.toInt())
                    commands.add(NativelyCommand.Navigation(decodeNavigation(action, body)))
                    le.position(le.position() + length.toInt())
                }
                0x0D.toByte() -> {
                    if (le.remaining() < 5) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    val action = le.get().toInt() and 0xff
                    val length = le.int.toLong() and 0xffffffffL
                    if (le.remaining() < length) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    when (action) {
                        1 -> {
                            if (length < 51L) throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            val values = LongArray(6) { le.long }
                            val scopeKind = le.get().toInt() and 0xff
                            if (values.any { it < 0L } || values[0] == 0L || values[2] == 0L ||
                                (values[4] == 0L && values[5] == 0L) ||
                                values[4] == values[5] ||
                                scopeKind !in 0..1 ||
                                (scopeKind == 0 && values[1] == 0L) ||
                                (scopeKind == 1 && values[1] != 0L)) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val count = le.short.toInt() and 0xffff
                            if (length != 51L + count * 8L) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val exits = List(count) { le.long }
                            var prior = 0L
                            for (root in exits) {
                                if (root <= prior || root == values[5] || values[4] != 0L || scopeKind != 0) {
                                    throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                                }
                                prior = root
                            }
                            commands.add(NativelyCommand.PublicationOpen(
                                values[0], values[1], values[2], values[3], values[4], values[5], scopeKind, exits
                            ))
                        }
                        2 -> {
                            if (length < 58L) throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            val body = le.slice().order(ByteOrder.LITTLE_ENDIAN)
                            body.limit(length.toInt())
                            val values = LongArray(6) { body.long }
                            if (values.any { it < 0L } || values[0] == 0L || values[1] == 0L ||
                                values[2] == 0L || values[5] == 0L) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val requiredCount = body.short.toInt() and 0xffff
                            if (length < 58L + requiredCount.toLong() * 32L) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val required = ArrayList<NativelyCommand.PublicationRequiredPresentation>(requiredCount)
                            var previousNavigator = 0L
                            var previousPresentation = 0L
                            repeat(requiredCount) {
                                val navigator = body.long
                                val presentation = body.long
                                val contentRoot = body.long
                                val generation = body.long
                                if (navigator <= 0L || presentation <= 0L || contentRoot <= 0L ||
                                    generation <= 0L || navigator < previousNavigator ||
                                    (navigator == previousNavigator && presentation <= previousPresentation)) {
                                    throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                                }
                                required.add(NativelyCommand.PublicationRequiredPresentation(
                                    navigator, presentation, contentRoot, generation
                                ))
                                previousNavigator = navigator
                                previousPresentation = presentation
                            }
                            val mutationCount = body.int.toLong() and 0xffffffffL
                            val mutationLength = body.int.toLong() and 0xffffffffL
                            if (length != 58L + requiredCount.toLong() * 32L + mutationLength ||
                                mutationCount > Int.MAX_VALUE || mutationLength > Int.MAX_VALUE) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val nestedBytes = ByteArray(mutationLength.toInt())
                            body.get(nestedBytes)
                            val nestedPacket = ByteBuffer.allocate(HEADER_SIZE + nestedBytes.size)
                                .order(ByteOrder.LITTLE_ENDIAN)
                            nestedPacket.putInt(MAGIC)
                            nestedPacket.putInt(ABI_VERSION)
                            nestedPacket.putInt(mutationCount.toInt())
                            nestedPacket.putInt(nestedBytes.size)
                            nestedPacket.put(nestedBytes)
                            nestedPacket.flip()
                            val nested = decode(nestedPacket)
                            if (nested.any { it is NativelyCommand.PublicationOpen ||
                                    it is NativelyCommand.PublicationStage ||
                                    it is NativelyCommand.PublicationPublish ||
                                    it is NativelyCommand.PublicationAbort ||
                                    it is NativelyCommand.PublicationQueryStatus }) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            commands.add(NativelyCommand.PublicationStage(
                                values[0], values[1], values[2], values[3], values[4], values[5],
                                required, nested, nestedBytes
                            ))
                            le.position(le.position() + length.toInt())
                        }
                        3 -> {
                            if (length < 56L) throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            val body = le.slice().order(ByteOrder.LITTLE_ENDIAN)
                            body.limit(length.toInt())
                            val values = LongArray(6) { body.long }
                            if (values.any { it < 0L } || values[0] == 0L || values[1] == 0L ||
                                values[2] == 0L || values[5] == 0L) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val mutationCount = body.int.toLong() and 0xffffffffL
                            val mutationLength = body.int.toLong() and 0xffffffffL
                            if (length != 56L + mutationLength ||
                                mutationCount > Int.MAX_VALUE || mutationLength > Int.MAX_VALUE) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            val nestedBytes = ByteArray(mutationLength.toInt())
                            body.get(nestedBytes)
                            val nestedPacket = ByteBuffer.allocate(HEADER_SIZE + nestedBytes.size)
                                .order(ByteOrder.LITTLE_ENDIAN)
                            nestedPacket.putInt(MAGIC)
                            nestedPacket.putInt(ABI_VERSION)
                            nestedPacket.putInt(mutationCount.toInt())
                            nestedPacket.putInt(nestedBytes.size)
                            nestedPacket.put(nestedBytes)
                            nestedPacket.flip()
                            val nested = decode(nestedPacket)
                            if (nested.any { it is NativelyCommand.PublicationOpen ||
                                    it is NativelyCommand.PublicationStage ||
                                    it is NativelyCommand.PublicationPublish ||
                                    it is NativelyCommand.PublicationAbort ||
                                    it is NativelyCommand.PublicationQueryStatus }) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            commands.add(NativelyCommand.PublicationPublish(
                                values[0], values[1], values[2], values[3], values[4], values[5],
                                nested, nestedBytes
                            ))
                            le.position(le.position() + length.toInt())
                        }
                        4 -> {
                            if (length != 41L) throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            val values = LongArray(5) { le.long }
                            val reason = le.get().toInt() and 0xff
                            if (values.any { it < 0L } || values[0] == 0L || values[2] == 0L ||
                                reason !in 0..2) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            commands.add(NativelyCommand.PublicationAbort(
                                values[0], values[1], values[2], values[3], values[4], reason
                            ))
                        }
                        5 -> {
                            if (length != 40L) throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            val values = LongArray(5) { le.long }
                            if (values.any { it < 0L } || values[0] == 0L || values[2] == 0L) {
                                throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                            }
                            commands.add(NativelyCommand.PublicationQueryStatus(
                                values[0], values[1], values[2], values[3], values[4]
                            ))
                        }
                        else -> throw NativelyWireException(NativelyWireError.INVALID_PUBLICATION)
                    }
                }
                else -> throw NativelyWireException(NativelyWireError.UNKNOWN_OPCODE)
            }
        }

        if (le.hasRemaining()) {
            throw NativelyWireException(NativelyWireError.TRAILING_BYTES)
        }

        return commands
    }

    private fun readString(buffer: ByteBuffer): String {
        if (buffer.remaining() < 2) {
            throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
        }
        val len = buffer.getShort().toInt() and 0xFFFF
        if (buffer.remaining() < len) {
            throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
        }
        val bytes = ByteArray(len)
        buffer.get(bytes)
        return try {
            // Strict UTF-8 decoder: reject malformed UTF-8 sequences
            val decoder = StandardCharsets.UTF_8.newDecoder()
            decoder.decode(ByteBuffer.wrap(bytes)).toString()
        } catch (e: Exception) {
            throw NativelyWireException(NativelyWireError.MALFORMED_UTF8)
        }
    }

    private fun readValue(buffer: ByteBuffer): NativelyValue {
        if (!buffer.hasRemaining()) {
            throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
        }
        val tag = buffer.get()
        return when (tag) {
            TAG_NULL -> NativelyValue.NullValue

            TAG_BOOL -> {
                if (!buffer.hasRemaining()) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val b = buffer.get()
                if (b != 0.toByte() && b != 1.toByte()) {
                    throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                }
                NativelyValue.BoolValue(b == 1.toByte())
            }

            TAG_INT -> {
                if (buffer.remaining() < 8) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                NativelyValue.IntValue(buffer.getLong())
            }

            TAG_DOUBLE -> {
                if (buffer.remaining() < 8) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val d = buffer.getDouble()
                if (!d.isFinite()) {
                    throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                }
                NativelyValue.DoubleValue(d)
            }

            TAG_STRING -> {
                NativelyValue.StringValue(readString(buffer))
            }

            TAG_RECT -> {
                if (buffer.remaining() < 32) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val x = buffer.getDouble()
                val y = buffer.getDouble()
                val width = buffer.getDouble()
                val height = buffer.getDouble()
                if (!x.isFinite() || !y.isFinite() || !width.isFinite() || !height.isFinite() ||
                    width < 0.0 || height < 0.0) {
                    throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                }
                NativelyValue.RectValue(x, y, width, height)
            }

            TAG_SIZE -> {
                if (buffer.remaining() < 16) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val width = buffer.getDouble()
                val height = buffer.getDouble()
                if (!width.isFinite() || !height.isFinite() || width < 0.0 || height < 0.0) {
                    throw NativelyWireException(NativelyWireError.INVALID_GEOMETRY)
                }
                NativelyValue.SizeValue(width, height)
            }

            TAG_COLOR -> {
                if (buffer.remaining() < 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val argb = buffer.getInt().toLong() and 0xFFFFFFFFL
                NativelyValue.ColorValue(argb)
            }

            TAG_COLOR_VALUE -> NativelyValue.ExtendedColorValue(readColor(buffer))

            TAG_ATTRIBUTED_TEXT, TAG_ATTRIBUTED_TEXT_VALUE -> {

                val text = readString(buffer)
                if (buffer.remaining() < 2) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                val runCount = buffer.getShort().toInt() and 0xFFFF
                if (buffer.remaining() < runCount * 22) {
                    throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                }
                val runs = ArrayList<NativelyTextRun>(runCount)
                val utf16Count = text.length
                for (r in 0 until runCount) {
                    if (buffer.remaining() < 4 + 4 + 8 + 2 + 1 + 1 + 2) {
                        throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                    }
                    val start = buffer.getInt().toLong() and 0xFFFFFFFFL
                    val end = buffer.getInt().toLong() and 0xFFFFFFFFL
                    if (start > end || end > utf16Count) {
                        throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val fontSize = buffer.getDouble()
                    if (!fontSize.isFinite() || fontSize < 0.0) {
                        throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val fontWeight = buffer.getShort().toInt() and 0xFFFF
                    val fontStyle = buffer.get().toInt() and 0xFF
                    if (fontStyle !in listOf(0, 1, 255)) {
                        throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val hasColor = buffer.get().toInt() and 0xFF
                    var colorValue: NativelyColor? = null
                    val color = when (hasColor) {
                        1 -> {
                            if (buffer.remaining() < 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                            if (tag == TAG_ATTRIBUTED_TEXT_VALUE) {
                                colorValue = readColor(buffer)
                                null
                            } else buffer.getInt().toLong() and 0xFFFFFFFFL

                        }
                        0 -> null
                        else -> throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
                    }
                    val familyLen = buffer.getShort().toInt() and 0xFFFF
                    val fontFamily = if (familyLen > 0) {
                        if (buffer.remaining() < familyLen) {
                            throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
                        }
                        val famBytes = ByteArray(familyLen)
                        buffer.get(famBytes)
                        try {
                            String(famBytes, StandardCharsets.UTF_8)
                        } catch (e: Exception) {
                            throw NativelyWireException(NativelyWireError.MALFORMED_UTF8)
                        }
                    } else null

                    runs.add(
                        NativelyTextRun(
                            start = start,
                            end = end,
                            fontSize = fontSize,
                            fontWeight = fontWeight,
                            fontStyle = fontStyle,
                            color = color,
                            fontFamily = fontFamily,
                            colorValue = colorValue
                        )
                    )
                }
                NativelyValue.AttributedTextValue(NativelyAttributedText(text, runs))
            }

            else -> throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE)
        }
    }
    private fun readColor(buffer: ByteBuffer): NativelyColor {
        if (buffer.remaining() < 4) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
        val length = buffer.int.toLong() and 0xffffffffL
        if (length > buffer.remaining().toLong()) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER)
        val bytes = ByteArray(length.toInt())
        buffer.get(bytes)
        val encoded = try {
            StandardCharsets.UTF_8.newDecoder()
                .onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
                .onUnmappableCharacter(java.nio.charset.CodingErrorAction.REPORT)
                .decode(ByteBuffer.wrap(bytes)).toString()
        } catch (_: Exception) { throw NativelyWireException(NativelyWireError.MALFORMED_UTF8) }
        return try { NativelyColor.decode(encoded) }
        catch (_: Exception) { throw NativelyWireException(NativelyWireError.INVALID_PROPERTY_TYPE) }
    }

}

/** Owned decoded values; no incoming direct ByteBuffer is retained. */
/** Event payloads use the existing dispatcher; progress intentionally has no encoding. */
object NativelyNavigationEvents {
    private fun frame(identity: NativelyNavigationIdentity, tag: Int, size: Int, version: Int = 1,
                      write: (ByteBuffer) -> Unit): ByteArray {
        require(identity.epoch > 0 && identity.navigator > 0 && identity.transaction > 0 && identity.revision >= 0)
        val buffer = ByteBuffer.allocate(39 + size).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putShort(version.toShort()).put(tag.toByte()).putInt(32 + size)
        buffer.putLong(identity.epoch).putLong(identity.navigator)
            .putLong(identity.transaction).putLong(identity.revision)
        write(buffer)
        check(!buffer.hasRemaining())
        return buffer.array()
    }

    fun began(id: NativelyNavigationIdentity) = frame(id, 3, 0) {}

    fun start(id: NativelyNavigationIdentity, lifetime: Long, presentation: Long): ByteArray {
        require(id.transaction % 2L == 0L && lifetime > 0 && presentation > 0)
        return frame(id, 1, 16) { it.putLong(lifetime).putLong(presentation) }
    }

    fun status(id: NativelyNavigationIdentity, phase: Int): ByteArray {
        require(phase in 0..5)
        return frame(id, 7, 1) { it.put(phase.toByte()) }
    }

    fun fault(id: NativelyNavigationIdentity, error: Int): ByteArray {
        require(error < 0)
        return frame(id, 6, 4) { it.putInt(error) }
    }

    fun released(id: NativelyNavigationIdentity, presentations: List<Long>): ByteArray {
        require(presentations.size <= 65535 && presentations.toSet().size == presentations.size)
        require(presentations.all { it > 0 })
        return frame(id, 5, 2 + presentations.size * 8) { buffer ->
            buffer.putShort(presentations.size.toShort())
            presentations.forEach { buffer.putLong(it) }
        }
    }

    fun navigatorReleased(id: NativelyNavigationIdentity, presentations: List<Long>): ByteArray {
        require(presentations.size <= 65535 && presentations.toSet().size == presentations.size)
        require(presentations.all { it > 0 } && presentations == presentations.sorted())
        return frame(id, 8, 2 + presentations.size * 8) { buffer ->
            buffer.putShort(presentations.size.toShort())
            presentations.forEach { buffer.putLong(it) }
        }
    }

    fun metrics(id: NativelyNavigationIdentity, presentation: Long, generation: Long,
                environment: NativelyEnvironmentSnapshot, layoutOffer: Pair<Double, Double>? = null): ByteArray {
        require(presentation > 0 && generation > 0)
        val bytes = environment.encode()
        val values = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        // NATE v2 puts its direction/orientation pair between the inset groups.
        for (offset in (8..120 step 8) + (136..168 step 8)) {
            val value = values.getDouble(offset)
            require(value.isFinite() && value >= 0)
        }
        require(environment.logicalWidth > 0 && environment.logicalHeight > 0 &&
            environment.devicePixelRatio > 0 && environment.textScaleFactor > 0)
        require(environment.orientation in 0..1 && environment.textDirection in 0..1)
        layoutOffer?.let { require(it.first.isFinite() && it.first > 0 && it.second.isFinite() && it.second > 0) }
        return frame(id, 2, 192 + if (layoutOffer == null) 0 else 16, if (layoutOffer == null) 1 else 2) {
            it.putLong(presentation).putLong(generation).put(bytes)
            layoutOffer?.let { offer -> it.putDouble(offer.first).putDouble(offer.second) }
        }
    }

    fun settled(id: NativelyNavigationIdentity, outcome: Int, revision: Long,
                error: Int, projection: List<NativelyNavigationPresentation>,
                pickerResult: NativelyPickerResult? = null): ByteArray {
        require(outcome in 0..2)
        require(outcome != 0 || id.revision < Long.MAX_VALUE)
        require(revision == id.revision + if (outcome == 0) 1L else 0L)
        require(if (outcome == 2) error < 0 else error == 0)
        require(projection.size <= 65535 && (projection.isNotEmpty() || (outcome == 2 && id.revision == 0L)))
        val lifetimes = mutableSetOf<Long>(); val presentations = mutableSetOf<Long>(); val roots = mutableSetOf<Long>()
        projection.forEachIndexed { index, p ->
            require(p.lifetime > 0 && p.presentation > 0 && p.root > 0 && p.kind in 0..2)
            require(lifetimes.add(p.lifetime) && presentations.add(p.presentation) && roots.add(p.root))
            require(if (p.kind == 0) p.presenter == 0L else
                index > 0 && index == projection.lastIndex && p.presenter == projection[index - 1].presentation)
        }
        pickerResult?.let {
            require(outcome == 0 && id.transaction % 2L == 0L && it.presentation > 0 &&
                it.presentation !in presentations && it.value.isValid)
        }
        val configured = pickerResult != null || projection.any { it.sheetOptions != null }
        val extra = if (configured) projection.sumOf { 4 + (it.sheetOptions?.bytes?.size ?: 4) } else 0
        val input = (pickerResult?.value as? NativelyStockDialogSelection)?.input?.toByteArray()
        val version = when (pickerResult?.value) {
            is NativelyPickerTime -> 5
            is NativelyPickerDate -> 6
            is NativelyStockDialogSelection -> if (input == null) 7 else 8
            null -> if (configured) 3 else 1
        }
        val resultSize = when (version) { 5, 7 -> 10; 6 -> 12; 8 -> 14 + requireNotNull(input).size; else -> 0 }
        return frame(id, 4, 15 + projection.size * 33 + extra + resultSize, version) { buffer ->
            buffer.put(outcome.toByte()).putLong(revision).putInt(error).putShort(projection.size.toShort())
            projection.forEach { p ->
                buffer.putLong(p.lifetime).putLong(p.presentation).putLong(p.root)
                    .putLong(p.presenter).put(p.kind.toByte())
                if (configured) {
                    val bytes = p.sheetOptions?.bytes ?: byteArrayOf(0, 0, 0, 0)
                    buffer.putInt(bytes.size).put(bytes)
                }
            }
            pickerResult?.let {
                buffer.putLong(it.presentation)
                when (val value = it.value) {
                    is NativelyPickerTime -> buffer.put(value.hour.toByte()).put(value.minute.toByte())
                    is NativelyPickerDate -> buffer.putInt(value.day)
                    is NativelyStockDialogSelection -> {
                        buffer.putShort(value.action.toShort())
                        if (input != null) buffer.putInt(input.size).put(input)
                    }
                }
            }
        }
    }
}

data class NativelyNavigationIdentity(val epoch: Long, val navigator: Long, val transaction: Long, val revision: Long)
sealed interface NativelyPickerValue { val isValid: Boolean }
data class NativelyPickerTime(val hour: Int, val minute: Int) : NativelyPickerValue {
    override val isValid get() = hour in 0..23 && minute in 0..59
}
data class NativelyPickerDate(val day: Int) : NativelyPickerValue {
    override val isValid get() = day in NATIVELY_FIRST_GREGORIAN_DAY..NATIVELY_LAST_CIVIL_DAY
}
data class NativelyStockDialogSelection(val action: Int, val input: String? = null) : NativelyPickerValue {
    override val isValid get() = action in 0 until 65535
}
data class NativelyPickerResult(val presentation: Long, val value: NativelyPickerValue)

internal const val NATIVELY_FIRST_GREGORIAN_DAY = -141427
internal const val NATIVELY_LAST_CIVIL_DAY = 100000000

internal data class NativelyDatePickerOptions(val first: Int, val last: Int, val initial: Int?, val open: Int) {
    val isValid get() = first >= NATIVELY_FIRST_GREGORIAN_DAY && last <= NATIVELY_LAST_CIVIL_DAY &&
        open in first..last && (initial == null || initial in first..last)
}
data class NativelyNavigationPresentation(val lifetime: Long, val presentation: Long, val root: Long, val presenter: Long, val kind: Int, internal val sheetOptions: NativelySheetOptions? = null)
internal val NativelyNavigationPresentation.isStockPicker: Boolean
    get() = sheetOptions?.let { it.timePicker != null || it.datePicker != null } == true
internal val NativelyNavigationPresentation.isStockOverlay: Boolean
    get() = isStockPicker || sheetOptions?.stockDialog != null
data class NativelyNavigationEdit(val kind: Int, val index: Long, val lifetime: Long = 0, val oldPresentation: Long = 0, val incoming: NativelyNavigationPresentation? = null)
data class NativelyNavigationCommand(
    val action: Int, val identity: NativelyNavigationIdentity,
    val edits: List<NativelyNavigationEdit> = emptyList(),
    val presentation: Long = 0, val generation: Long = 0,
    val outcome: Int = 0, val actualRevision: Long = 0
)

/** Validates a decoded delta against committed ownership without mutating it. */
fun NativelyNavigationCommand.project(
    committed: List<NativelyNavigationPresentation>,
    committedRevision: Long,
    rootAvailable: (Long) -> Boolean,
): List<NativelyNavigationPresentation> {
    fun valid(condition: Boolean) {
        if (!condition) throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION)
    }
    valid(action == 1 && identity.revision == committedRevision)
    val next = committed.toMutableList()
    val oldLifetimes = committed.map { it.lifetime }.toSet()
    val oldPresentations = committed.map { it.presentation }.toSet()
    val oldRoots = committed.map { it.root }.toSet()
    for (edit in edits) {
        valid(edit.index >= 0 && edit.index <= next.size)
        val index = edit.index.toInt()
        when (edit.kind) {
            0 -> {
                valid(index < next.size)
                val old = next[index]
                valid(old.lifetime == edit.lifetime && old.presentation == edit.oldPresentation)
                next.removeAt(index)
            }
            1 -> {
                val incoming = edit.incoming ?: throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION)
                valid(incoming.lifetime !in oldLifetimes && incoming.presentation !in oldPresentations && incoming.root !in oldRoots)
                next.add(index, incoming)
            }
            2 -> {
                valid(index < next.size)
                val old = next[index]
                val incoming = edit.incoming ?: throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION)
                valid(old.presentation == edit.oldPresentation && old.lifetime == incoming.lifetime && old.root == incoming.root)
                valid(incoming.presentation !in oldPresentations)
                next[index] = incoming
            }
            else -> valid(false)
        }
    }
    valid(next.isNotEmpty() && next.size <= 65535)
    valid(next.map { it.lifetime }.toSet().size == next.size &&
        next.map { it.presentation }.toSet().size == next.size &&
        next.map { it.root }.toSet().size == next.size)
    next.forEachIndexed { index, p ->
        valid(p.lifetime > 0 && p.presentation > 0 && p.root > 0 && rootAvailable(p.root))
        valid(p.kind in 0..2 && if (p.kind == 0) p.presenter == 0L else
            index > 0 && index == next.lastIndex && p.presenter == next[index - 1].presentation)
    }
    return next.toList()
}

private fun decodeNavigation(action: Int, body: ByteBuffer): NativelyNavigationCommand {
    fun valid(condition: Boolean) { if (!condition) throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION) }
    fun need(count: Int) { if (body.remaining() < count) throw NativelyWireException(NativelyWireError.TRUNCATED_BUFFER) }
    fun u8(): Int { need(1); return body.get().toInt() and 0xff }
    fun u16(): Int { need(2); return body.short.toInt() and 0xffff }
    fun u32(): Long { need(4); return body.int.toLong() and 0xffffffffL }
    fun id(allowZero: Boolean = false): Long { need(8); val value = body.long; valid(if (allowZero) value >= 0 else value > 0); return value }
    fun presentation(): NativelyNavigationPresentation {
        var p = NativelyNavigationPresentation(id(), id(), id(), id(true), u8())
        if (action == 8) {
            val count = u32(); valid(count <= 16384); need(count.toInt())
            val bytes = ByteArray(count.toInt()); body.get(bytes)
            p = p.copy(sheetOptions = NativelySheetOptions.decode(bytes, p.kind).takeUnless { bytes.contentEquals(byteArrayOf(0, 0, 0, 0)) })
        }
        valid(p.kind in 0..2 && if (p.kind == 0) p.presenter == 0L else p.presenter > 0 && p.presenter != p.presentation)
        return p
    }
    valid(action in 1..8)
    val identity = NativelyNavigationIdentity(id(), id(), id(), id(true))
    val result = when (action) {
        1, 8 -> {
            valid(identity.transaction % 2L == 1L)
            val count = u16(); need(count * 21)
            val edits = ArrayList<NativelyNavigationEdit>()
            var additions = false; var previousRemove = 0x100000000L; var previousAdd = -1L
            val incoming = HashSet<Long>(); val outgoing = HashSet<Long>(); val lifetimes = HashSet<Long>(); val roots = HashSet<Long>()
            repeat(count) {
                val kind = u8(); valid(kind in 0..2); val index = u32()
                if (kind == 0) {
                    valid(!additions && index < previousRemove); previousRemove = index
                    val lifetime = id(); val old = id(); valid(outgoing.add(old))
                    edits.add(NativelyNavigationEdit(kind, index, lifetime, old))
                } else {
                    additions = true; valid(index > previousAdd); previousAdd = index
                    val old = if (kind == 2) id() else 0L
                    val p = presentation()
                    valid(incoming.add(p.presentation) && lifetimes.add(p.lifetime) && roots.add(p.root))
                    if (kind == 2) valid(old != p.presentation && outgoing.add(old))
                    edits.add(NativelyNavigationEdit(kind, index, oldPresentation = old, incoming = p))
                }
            }
            valid(incoming.intersect(outgoing).isEmpty())
            NativelyNavigationCommand(1, identity, edits.toList())
        }
        2 -> NativelyNavigationCommand(action, identity, presentation = id(), generation = id())
        7 -> {
            valid(identity.transaction % 2L == 1L)
            NativelyNavigationCommand(action, identity, presentation = id(), generation = id())
        }
        4 -> {
            val outcome = u8(); valid(outcome in 0..2); val revision = id(true)
            valid(outcome != 0 || identity.revision < Long.MAX_VALUE)
            valid(revision == identity.revision + if (outcome == 0) 1L else 0L)
            NativelyNavigationCommand(action, identity, outcome = outcome, actualRevision = revision)
        }
        else -> {
            if (action == 6) valid(identity.transaction % 2L == 1L)
            NativelyNavigationCommand(action, identity)
        }
    }
    valid(!body.hasRemaining())
    return result
}
