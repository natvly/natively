package com.natively.android

import org.junit.Assert.*
import org.junit.Test

class NativelyNavigationTransactionTest {
    private val id = NativelyNavigationIdentity(1, 9, 3, 1)
    private val home = NativelyNavigationPresentation(1, 1, 10, 0, 0)
    private val detail = NativelyNavigationPresentation(2, 2, 20, 0, 0)

    @Test
    fun pushWaitsForCurrentMetricsAndAcknowledgement() {
        val transaction = NativelyNavigationTransaction(id, listOf(home), listOf(home, detail))
        assertTrue(transaction.requestBegin(id))
        assertNull(transaction.begin(id))
        transaction.measured(2, 1)
        assertTrue(transaction.contentReady(id, 2, 1))
        transaction.measured(2, 2)
        assertNull(transaction.begin(id))
        assertFalse(transaction.contentReady(id, 2, 1))
        assertTrue(transaction.contentReady(id, 2, 2))
        transaction.contentLaidOut(2, 2)
        assertNotNull(transaction.begin(id))
        assertNull(transaction.begin(id))
        val settled = transaction.settle(0, listOf(home, detail))
        assertArrayEquals(settled, transaction.settle(0, listOf(home, detail)))
        val ack = NativelyNavigationCommand(4, id, outcome = 0, actualRevision = 2)
        assertNull(transaction.acknowledge(ack.copy(actualRevision = 1)))
        assertEquals(emptyList<Long>(), transaction.acknowledge(ack))
        assertNull(transaction.released(ack, listOf(1)))
        assertNotNull(transaction.released(ack, emptyList()))
        assertNull(transaction.released(ack, emptyList()))
    }

    @Test
    fun popReleasesOnlyRemovedPresentationAndCancelRetainsIt() {
        for (outcome in listOf(0, 1)) {
            val transaction = NativelyNavigationTransaction(id, listOf(home, detail), listOf(home))
            assertTrue(transaction.requestBegin(id))
            assertNotNull(transaction.begin(id))
            val actual = if (outcome == 0) listOf(home) else listOf(home, detail)
            transaction.settle(outcome, actual)
            val ack = NativelyNavigationCommand(4, id, outcome = outcome,
                actualRevision = if (outcome == 0) 2 else 1)
            assertEquals(if (outcome == 0) listOf(2L) else emptyList<Long>(), transaction.acknowledge(ack))
        }
    }

    @Test
    fun incorrectObservedOwnershipCannotSettle() {
        val transaction = NativelyNavigationTransaction(id, listOf(home), listOf(home, detail))
        assertTrue(transaction.requestBegin(id))
        transaction.measured(2, 1)
        transaction.contentReady(id, 2, 1)
        transaction.contentLaidOut(2, 1)
        transaction.begin(id)
        assertThrows(IllegalStateException::class.java) {
            transaction.settle(0, listOf(home, detail.copy(root = 999)))
        }
        assertEquals(1, transaction.phase)
    }
}
