package com.natively.android

/** Captured native presentation work, never an independent logical route stack.
 * The host retains this through settlement acknowledgement and native release.
 */
internal class NativelyNavigationTransaction(
    val identity: NativelyNavigationIdentity,
    before: List<NativelyNavigationPresentation>,
    desired: List<NativelyNavigationPresentation>,
) {
    val before = before.toList()
    val desired = desired.toList()
    private val incoming = this.desired.filter { next ->
        next.sheetOptions?.stockDialog == null && this.before.none { it.presentation == next.presentation }
    }.map { it.presentation }.toSet()
    private val generations = mutableMapOf<Long, Long>()
    private val ready = mutableMapOf<Long, Long>()
    private val laidOut = mutableMapOf<Long, Long>()
    private var beginRequested = false
    var phase = 0
        private set
    private var terminalOutcome: Int? = null
    private var terminalBytes: ByteArray? = null
    private var releasedBytes: ByteArray? = null
    private var terminalProjection: List<NativelyNavigationPresentation>? = null
    private var terminalPickerResult: NativelyPickerResult? = null

    val terminalEvidence: ByteArray? get() = terminalBytes?.copyOf()
    val releaseEvidence: ByteArray? get() = releasedBytes?.copyOf()

    fun measured(presentation: Long, generation: Long) {
        check(phase == 0 && presentation in incoming && generation > (generations[presentation] ?: 0))
        generations[presentation] = generation
        ready.remove(presentation)
        laidOut.remove(presentation)
    }

    fun contentReady(id: NativelyNavigationIdentity, presentation: Long, generation: Long): Boolean {
        if (id != identity || phase != 0 || presentation !in incoming ||
            generations[presentation] != generation) return false
        ready[presentation] = generation
        return true
    }

    fun acceptsBegin(id: NativelyNavigationIdentity): Boolean =
        id == identity && phase == 0 && !beginRequested

    fun requestBegin(id: NativelyNavigationIdentity): Boolean {
        if (!acceptsBegin(id)) return false
        beginRequested = true
        return true
    }

    fun contentLaidOut(presentation: Long, generation: Long) {
        if (phase == 0 && ready[presentation] == generation) laidOut[presentation] = generation
    }

    fun begin(id: NativelyNavigationIdentity): ByteArray? {
        if (id != identity || phase != 0 || !beginRequested || incoming.any {
                generations[it] == null || ready[it] != generations[it] || laidOut[it] != generations[it]
            }) return null
        phase = 1
        return NativelyNavigationEvents.began(identity)
    }

    /** Called from a native terminal observation, with the actual owned roots. */
    fun settle(outcome: Int, actual: List<NativelyNavigationPresentation>, error: Int = 0,
               pickerResult: NativelyPickerResult? = null): ByteArray {
        check(phase in 0..2)
        terminalBytes?.let {
            check(outcome == terminalOutcome && actual == terminalProjection && pickerResult == terminalPickerResult)
            return it.copyOf()
        }
        check(outcome in 0..2 && (outcome == 2 || phase == 1))
        check(actual == if (outcome == 0) desired else before)
        val revision = identity.revision + if (outcome == 0) 1L else 0L
        val bytes = NativelyNavigationEvents.settled(identity, outcome, revision, error, actual, pickerResult)
        terminalOutcome = outcome
        terminalProjection = actual.toList()
        terminalPickerResult = pickerResult
        terminalBytes = bytes
        phase = 2
        return bytes.copyOf()
    }

    /** Exact presentation owners that may be released after a matching ack. */
    fun acknowledge(command: NativelyNavigationCommand): List<Long>? {
        if (command.action != 4 || command.identity != identity || phase != 2 ||
            command.outcome != terminalOutcome || command.actualRevision !=
            identity.revision + if (terminalOutcome == 0) 1L else 0L) return null
        val retained = requireNotNull(terminalProjection).map { it.presentation }.toSet()
        return (before + desired).map { it.presentation }.distinct().filter { it !in retained }
    }

    /** Emit only after the adapter has relinquished the acknowledged owners. */
    fun released(command: NativelyNavigationCommand, actualReleased: List<Long>): ByteArray? {
        val expected = acknowledge(command) ?: return null
        if (actualReleased != expected) return null
        val bytes = NativelyNavigationEvents.released(identity, expected)
        releasedBytes = bytes.copyOf()
        phase = 3
        return bytes
    }
}
