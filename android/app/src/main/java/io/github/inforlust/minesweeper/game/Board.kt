package io.github.inforlust.minesweeper.game

import java.util.UUID

/** 難易度(縦画面に合わせ、横長の盤面は「列 < 行」で持つ)。iPhone 版と同じ */
enum class Difficulty(
    val label: String,
    /** 盤面コードで使う短い記号 */
    val code: String,
    val columns: Int,
    val rows: Int,
    val mines: Int,
) {
    VERY_EASY("Very Easy", "VE", 9, 9, 10),
    EASY("Easy", "E", 16, 16, 40),
    STANDARD("Standard", "S", 16, 30, 99),
    HARD("Hard", "H", 32, 32, 199),
    ULTRA("Ultra", "U", 64, 64, 799);

    /** 例:「16×30・地雷99」 */
    val detail: String get() = "${columns}×${rows}・地雷$mines"
}

enum class CellState { HIDDEN, FLAGGED, REVEALED }

enum class GameStatus { READY, PLAYING, WON, LOST }

/**
 * UI に依存しないゲームロジック(iPhone 版 Board.swift と同じ規則)。
 * 大きい盤面でも軽いように、マスの情報は配列で持ち、旗の数・開いた数はカウンタで持つ。
 */
class Board(
    val rows: Int,
    val columns: Int,
    mines: Int,
    /** 地雷の配置を決める乱数のシード(同じシード・同じ最初のマスなら同じ盤面になる) */
    val seed: ULong = freshSeed(),
) {
    /** ゲームごとに変わる ID */
    val gameId: UUID = UUID.randomUUID()
    val mineCount: Int = minOf(mines, rows * columns - 1)
    val cellCount: Int get() = rows * columns

    private val mine = BooleanArray(rows * columns)
    private val adjacent = IntArray(rows * columns)
    private val state = Array(rows * columns) { CellState.HIDDEN }

    var status: GameStatus = GameStatus.READY
        private set
    var explodedIndex: Int? = null
        private set
    var flagCount: Int = 0
        private set
    var revealedCount: Int = 0
        private set
    /** 盤面が変わるたびに増える。画面側はこれが変わったときだけ描き直す */
    var version: Int = 0
        private set
    /** 最初に開いたマス(地雷の配置はシードとこのマスで決まる) */
    var firstIndex: Int? = null
        private set

    val remainingMines: Int get() = mineCount - flagCount
    private val safeCellCount: Int get() = cellCount - mineCount
    val isActive: Boolean get() = status == GameStatus.READY || status == GameStatus.PLAYING

    fun isMine(index: Int) = mine[index]
    fun adjacentMines(index: Int) = adjacent[index]
    fun state(index: Int) = state[index]

    fun neighbors(index: Int): IntArray {
        val r = index / columns
        val c = index % columns
        val result = IntArray(8)
        var n = 0
        for (nr in maxOf(r - 1, 0)..minOf(r + 1, rows - 1)) {
            for (nc in maxOf(c - 1, 0)..minOf(c + 1, columns - 1)) {
                if (nr == r && nc == c) continue
                result[n++] = nr * columns + nc
            }
        }
        return result.copyOf(n)
    }

    /** 最初のタップ位置とその周囲には地雷を置かない */
    private fun placeMines(index: Int) {
        var excluded = (neighbors(index) + index).toHashSet()
        if (cellCount - excluded.size < mineCount) {
            excluded = hashSetOf(index) // 盤面が狭すぎる場合はタップ位置のみ除外
        }
        val candidates = (0 until cellCount).filter { it !in excluded }.toIntArray()
        candidates.batchedPartialShuffle(mineCount, Xoshiro512StarStar(seed))
        for (k in 0 until mineCount) {
            val i = candidates[k]
            mine[i] = true
            for (n in neighbors(i)) adjacent[n]++
        }
    }

    /** マスを開く。戻り値は状態が変わったかどうか */
    fun reveal(index: Int): Boolean {
        if (!isActive) return false
        if (status == GameStatus.READY) {
            firstIndex = index
            placeMines(index)
            status = GameStatus.PLAYING
        }
        val changed = when (state[index]) {
            CellState.FLAGGED -> false
            CellState.REVEALED -> chord(index)
            CellState.HIDDEN -> {
                if (mine[index]) {
                    explode(index)
                } else {
                    floodReveal(index)
                    checkWin()
                }
                true
            }
        }
        if (changed) version++
        return changed
    }

    /**
     * 数字マスをタップしたとき、周囲の旗の数が数字以上なら、旗のないマスを一括で開く
     * (旗が多すぎる=どこかの旗が間違っている場合、地雷を開いてしまうことがある)
     */
    private fun chord(index: Int): Boolean {
        val number = adjacent[index]
        if (number <= 0) return false
        val around = neighbors(index)
        val flags = around.count { state[it] == CellState.FLAGGED }
        if (flags < number) return false
        var changed = false
        for (n in around) {
            if (state[n] != CellState.HIDDEN) continue
            if (mine[n]) {
                explode(n)
                return true
            }
            floodReveal(n)
            changed = true
        }
        if (changed) checkWin()
        return changed
    }

    private fun floodReveal(start: Int) {
        val stack = ArrayDeque<Int>()
        stack.addLast(start)
        while (stack.isNotEmpty()) {
            val i = stack.removeLast()
            if (state[i] != CellState.HIDDEN || mine[i]) continue
            state[i] = CellState.REVEALED
            revealedCount++
            if (adjacent[i] == 0) {
                for (n in neighbors(i)) {
                    if (state[n] == CellState.HIDDEN) stack.addLast(n)
                }
            }
        }
    }

    private fun explode(index: Int) {
        explodedIndex = index
        status = GameStatus.LOST
        for (i in 0 until cellCount) {
            if (mine[i] && state[i] != CellState.FLAGGED) state[i] = CellState.REVEALED
        }
    }

    private fun checkWin() {
        if (revealedCount != safeCellCount) return
        status = GameStatus.WON
        for (i in 0 until cellCount) {
            if (mine[i] && state[i] != CellState.FLAGGED) {
                state[i] = CellState.FLAGGED
                flagCount++
            }
        }
    }

    /** 旗の付け外し */
    fun toggleFlag(index: Int): Boolean {
        if (!isActive) return false
        when (state[index]) {
            CellState.HIDDEN -> {
                state[index] = CellState.FLAGGED
                flagCount++
            }
            CellState.FLAGGED -> {
                state[index] = CellState.HIDDEN
                flagCount--
            }
            CellState.REVEALED -> return false
        }
        version++
        return true
    }
}

/**
 * 地雷の配置を再現するためのコード。例:S-1A2B-3C4D-5E6F-7081-5.12
 * 「難易度 - シード(16 進 16 桁)- 最初に開いたマス(行.列)」。iPhone 版と同じ形式
 */
data class BoardCode(
    val difficulty: Difficulty?,
    val seed: ULong,
    /** 最初に開いたマス(0 始まり)。シードだけ入力したときは null */
    val firstRow: Int? = null,
    val firstColumn: Int? = null,
) {
    /** 表示用の文字(難易度と最初のマスが分かっているときだけ) */
    val text: String?
        get() {
            if (difficulty == null || firstRow == null || firstColumn == null) return null
            return "${difficulty.code}-${seed.seedText()}-${firstRow + 1}.${firstColumn + 1}"
        }

    companion object {
        fun of(difficulty: Difficulty, seed: ULong, firstIndex: Int) =
            BoardCode(difficulty, seed, firstIndex / difficulty.columns, firstIndex % difficulty.columns)

        /**
         * 入力された文字を読む。区切りの「-」や空白、大文字小文字の違いは気にしない。
         * シードだけ(例:1A2B3C4D5E6F7081)の入力も受け付ける
         */
        fun parse(input: String): BoardCode? {
            var text = input.uppercase()
            for ((from, to) in listOf(" " to "", "ー" to "-", "−" to "-", "‐" to "-", "・" to "-", "。" to ".")) {
                text = text.replace(from, to)
            }
            val tokens = text.split("-").filter { it.isNotEmpty() }.toMutableList()
            if (tokens.isEmpty()) return null

            var difficulty: Difficulty? = null
            if (tokens.size > 1) {
                Difficulty.entries.firstOrNull { it.code == tokens[0] }?.let {
                    difficulty = it
                    tokens.removeAt(0)
                }
            }
            var row: Int? = null
            var column: Int? = null
            val last = tokens.lastOrNull()
            if (last != null && last.contains(".")) {
                val parts = last.split(".")
                val r = parts.getOrNull(0)?.toIntOrNull()
                val c = parts.getOrNull(1)?.toIntOrNull()
                if (parts.size != 2 || r == null || c == null || r < 1 || c < 1) return null
                row = r - 1
                column = c - 1
                tokens.removeAt(tokens.size - 1)
            }
            val hex = tokens.joinToString("")
            if (hex.length !in 1..16) return null
            val seed = hex.toULongOrNull(16) ?: return null
            return BoardCode(difficulty, seed, row, column)
        }
    }
}
