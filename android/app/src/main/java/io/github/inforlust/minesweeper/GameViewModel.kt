package io.github.inforlust.minesweeper

import android.app.Application
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import io.github.inforlust.minesweeper.game.Board
import io.github.inforlust.minesweeper.game.BoardCode
import io.github.inforlust.minesweeper.game.Difficulty
import io.github.inforlust.minesweeper.game.GameStatus
import io.github.inforlust.minesweeper.game.CellState
import io.github.inforlust.minesweeper.game.freshSeed
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** ゲームの進行(iPhone 版 GameModel.swift と同じ動き) */
class GameViewModel(app: Application) : AndroidViewModel(app) {
    private val prefs = app.getSharedPreferences("minesweeper", Context.MODE_PRIVATE)
    val settings = AppSettings(prefs)
    private val haptics = Haptics(app) { settings.hapticLevel }

    var difficulty by mutableStateOf(
        Difficulty.entries.firstOrNull { it.name == prefs.getString(KEY_DIFFICULTY, null) } ?: Difficulty.VERY_EASY,
    )
        private set

    var board by mutableStateOf(Board(difficulty.rows, difficulty.columns, difficulty.mines))
        private set

    /** 盤面の中身が変わるたびに増える。画面はこれを見て描き直す(Board 自体は中身を直接書き換えるため) */
    var boardVersion by mutableIntStateOf(0)
        private set

    var elapsed by mutableIntStateOf(0)
        private set
    var isNewRecord by mutableStateOf(false)
        private set
    /** 盤面コードから再現したゲームか(配置が分かっているので、ベスト記録には数えない) */
    var isReplay by mutableStateOf(false)
        private set
    var flagMode by mutableStateOf(false)
    /** 終わったあと、結果の枠を出しているか(false の間は枠を閉じて盤面を眺められる) */
    var showsResult by mutableStateOf(true)

    private var timerJob: Job? = null

    val status: GameStatus
        get() {
            boardVersion // 変化を追うために読む
            return board.status
        }

    val isFinished: Boolean
        get() = status == GameStatus.WON || status == GameStatus.LOST

    val remainingMines: Int
        get() {
            boardVersion
            return board.remainingMines
        }

    /** 今のゲームの盤面コード(最初のマスを開いたあとだけ) */
    val boardCode: String?
        get() {
            boardVersion
            val first = board.firstIndex ?: return null
            return BoardCode.of(difficulty, board.seed, first).text
        }

    fun bestTime(difficulty: Difficulty): Int? =
        prefs.getInt(bestKey(difficulty), 0).takeIf { it > 0 }

    fun selectDifficulty(newDifficulty: Difficulty) {
        difficulty = newDifficulty
        prefs.edit().putString(KEY_DIFFICULTY, newDifficulty.name).apply()
        newGame()
    }

    fun newGame() = startBoard(freshSeed())

    private fun startBoard(seed: ULong) {
        stopTimer()
        elapsed = 0
        isNewRecord = false
        isReplay = false
        flagMode = false
        showsResult = true
        board = Board(difficulty.rows, difficulty.columns, difficulty.mines, seed)
        boardVersion++
    }

    /**
     * 盤面コードの配置で遊ぶ。最初のマスが入っていれば、そこを自動で開いて同じ盤面にする。
     * 盤面の外のマスを指しているときは false
     */
    fun play(code: BoardCode): Boolean {
        val target = code.difficulty ?: difficulty
        var firstIndex: Int? = null
        if (code.firstRow != null && code.firstColumn != null) {
            if (code.firstRow >= target.rows || code.firstColumn >= target.columns) return false
            firstIndex = code.firstRow * target.columns + code.firstColumn
        }
        if (target != difficulty) {
            difficulty = target
            prefs.edit().putString(KEY_DIFFICULTY, target.name).apply()
        }
        startBoard(code.seed)
        isReplay = true
        firstIndex?.let { open(it) }
        return true
    }

    /** 通常タップ:旗モードなら旗、そうでなければ開く */
    fun tap(index: Int) {
        if (flagMode && board.state(index) != CellState.REVEALED) flag(index) else open(index)
    }

    /** 長押し:旗モードと逆の操作 */
    fun longPress(index: Int) {
        if (flagMode) open(index) else flag(index)
    }

    fun zoomSnapped() = haptics.snap()

    fun previewHaptic() = haptics.preview()

    private fun open(index: Int) {
        val before = board.status
        if (!board.reveal(index)) return
        boardVersion++
        if (before == GameStatus.READY && board.status == GameStatus.PLAYING) startTimer()
        when (board.status) {
            GameStatus.WON -> {
                stopTimer()
                haptics.result(won = true)
                val best = prefs.getInt(bestKey(difficulty), 0)
                if (!isReplay && (best == 0 || elapsed < best)) {
                    prefs.edit().putInt(bestKey(difficulty), maxOf(elapsed, 1)).apply()
                    isNewRecord = true
                }
            }
            GameStatus.LOST -> {
                stopTimer()
                haptics.result(won = false)
            }
            else -> haptics.open()
        }
    }

    private fun flag(index: Int) {
        if (!board.toggleFlag(index)) return
        boardVersion++
        haptics.flag()
    }

    private fun startTimer() {
        timerJob?.cancel()
        timerJob = viewModelScope.launch {
            while (isActive) {
                delay(1_000)
                if (elapsed < 99_999) elapsed++
            }
        }
    }

    private fun stopTimer() {
        timerJob?.cancel()
        timerJob = null
    }

    private fun bestKey(difficulty: Difficulty) = "best_${difficulty.name}"

    private companion object {
        const val KEY_DIFFICULTY = "difficulty"
    }
}
