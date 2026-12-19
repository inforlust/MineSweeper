package io.github.inforlust.minesweeper.game

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BoardTest {

    /** xoshiro512** の作者の C 実装で出した値(rand_xoshiro のテストに載っているもの) */
    @Test
    fun xoshiro512MatchesReference() {
        val g = Xoshiro512StarStar.fromState(longArrayOf(1, 2, 3, 4, 5, 6, 7, 8))
        val expected = listOf(
            11520uL, 0uL, 23040uL, 23667840uL, 144955163520uL, 303992986974289920uL,
            25332796375735680uL, 296904390158016uL, 13911081092387501979uL, 15304787717237593024uL,
        )
        assertEquals(expected, List(10) { g.next() })
    }

    @Test
    fun splitMix64MatchesReference() {
        val sm = SplitMix64(0)
        assertEquals(0xe220a8397b1dcdafuL, sm.next().toULong())
        assertEquals(0x6e789e6aa1b965f4uL, sm.next().toULong())
    }

    /**
     * iPhone 版(Swift)と同じ手順で計算した配置と一致すること。
     * 同じ盤面コードなら iPhone と Android で同じ配置になる
     */
    @Test
    fun layoutsMatchIphoneVersion() {
        data class Case(val difficulty: Difficulty, val seed: ULong, val first: Int, val hash: Int, val head: List<Int>)
        val cases = listOf(
            Case(Difficulty.VERY_EASY, 0x1A2B3C4D5E6F7081uL, 40, -521609364, listOf(4, 9, 21, 36, 44, 62)),
            Case(Difficulty.STANDARD, 0xFFFFFFFFFFFFFFFFuL, 0, -1288280220, listOf(4, 12, 13, 14, 24, 28)),
            Case(Difficulty.ULTRA, 0x0123456789ABCDEFuL, 2080, 1748224977, listOf(10, 12, 17, 27, 32, 39)),
            Case(Difficulty.HARD, 42uL, 1023, -938216391, listOf(8, 12, 14, 20, 24, 29)),
        )
        for (c in cases) {
            val board = Board(c.difficulty.rows, c.difficulty.columns, c.difficulty.mines, c.seed)
            board.reveal(c.first)
            val mines = (0 until board.cellCount).filter { board.isMine(it) }
            assertEquals(c.difficulty.mines, mines.size)
            assertEquals(c.head, mines.take(6))
            assertEquals(c.hash, mines.hashCode())
        }
    }

    @Test
    fun firstTapAndNeighborsAreSafeAndOpeningAllSafeCellsWins() {
        for (s in 1..200) {
            val d = Difficulty.entries[s % Difficulty.entries.size]
            val board = Board(d.rows, d.columns, d.mines, s.toULong())
            board.reveal(s % board.cellCount)
            val first = board.firstIndex!!
            assertFalse(board.isMine(first))
            assertTrue(board.neighbors(first).none { board.isMine(it) })
            for (i in 0 until board.cellCount) if (!board.isMine(i)) board.reveal(i)
            assertEquals(GameStatus.WON, board.status)
            assertEquals(0, board.remainingMines)
        }
    }

    @Test
    fun openingAMineLoses() {
        val board = Board(9, 9, 10, 7uL)
        board.reveal(0)
        val mine = (0 until 81).first { board.isMine(it) }
        board.reveal(mine)
        assertEquals(GameStatus.LOST, board.status)
        assertEquals(mine, board.explodedIndex)
    }

    @Test
    fun boardCodeRoundTripAndLooseInput() {
        val code = BoardCode.of(Difficulty.STANDARD, 0x1A2B3C4D5E6F7081uL, 4 * 16 + 11)
        assertEquals("S-1A2B-3C4D-5E6F-7081-5.12", code.text)
        assertEquals(code, BoardCode.parse(code.text!!))
        assertEquals(code, BoardCode.parse(" s-1a2b 3c4d-5e6f-7081 - 5.12 "))
        val seedOnly = BoardCode.parse("1A2B3C4D5E6F7081")!!
        assertNull(seedOnly.difficulty)
        assertNull(seedOnly.firstRow)
        for (bad in listOf("", "ZZ", "S-1234-0.3", "12345678901234567", "S-12-5.")) {
            assertNull(bad, BoardCode.parse(bad))
        }
    }
}
