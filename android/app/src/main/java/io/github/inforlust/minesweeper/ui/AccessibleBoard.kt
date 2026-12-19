package io.github.inforlust.minesweeper.ui

import android.view.accessibility.AccessibilityManager
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.inforlust.minesweeper.game.Board
import io.github.inforlust.minesweeper.game.CellState
import io.github.inforlust.minesweeper.game.GameStatus

/** TalkBack(画面読み上げ)がオンかどうか。切り替えにも追従する */
@Composable
fun rememberTalkBackEnabled(): Boolean {
    val context = LocalContext.current
    val manager = remember(context) { context.getSystemService(AccessibilityManager::class.java) }
    var enabled by remember { mutableStateOf(manager?.isTouchExplorationEnabled == true) }
    DisposableEffect(manager) {
        val listener = AccessibilityManager.TouchExplorationStateChangeListener { enabled = it }
        manager?.addTouchExplorationStateChangeListener(listener)
        onDispose { manager?.removeTouchExplorationStateChangeListener(listener) }
    }
    return enabled
}

private val CellSize = 46.dp
private val CellGap = 2.dp

/**
 * TalkBack 用の盤面。マスを 1 つずつ部品にして、読み上げと操作ができるようにする。
 * 行は見えている分だけ作る(LazyColumn)ので、Ultra でも重くなりにくい。
 * 上下は一覧、左右は全体を横スクロール。TalkBack で選んだマスへは自動でスクロールする
 */
@Composable
fun AccessibleBoard(
    board: Board,
    boardVersion: Int,
    flagMode: Boolean,
    onTap: (Int) -> Unit,
    onLongPress: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val horizontal = rememberScrollState()
    val colors = LocalGameColors.current
    val measurer = rememberTextMeasurer()
    val glowPx = with(LocalDensity.current) { 10.dp.toPx() }
    val sprites = remember { PixelSprites() }
    val numbers = remember(colors, measurer) { measureNumbers(colors, 26.sp, measurer, glowPx) }
    val rowWidth = (CellSize + CellGap) * board.columns + 16.dp
    Box(modifier.horizontalScroll(horizontal)) {
        LazyColumn(Modifier.width(rowWidth).fillMaxHeight().padding(horizontal = 8.dp)) {
            items(board.rows) { row ->
                Row {
                    for (column in 0 until board.columns) {
                        AccessibleCell(board, boardVersion, row * board.columns + column, flagMode, numbers, sprites, onTap, onLongPress)
                    }
                }
            }
        }
    }
}

@Composable
private fun AccessibleCell(
    board: Board,
    boardVersion: Int,
    index: Int,
    flagMode: Boolean,
    numbers: List<TextLayoutResult>,
    sprites: PixelSprites,
    onTap: (Int) -> Unit,
    onLongPress: (Int) -> Unit,
) {
    val colors = LocalGameColors.current
    val label = cellLabel(board, index)
    val hint = cellHint(board, index, flagMode)
    val secondary = secondaryActionName(board, index, flagMode)

    Canvas(
        Modifier
            .padding(CellGap / 2)
            .size(CellSize)
            .clearAndSetSemantics {
                contentDescription = label
                role = Role.Button
                // ダブルタップ(=タップ)の操作。読み上げで「ダブルタップで〜」と案内される
                onClick(label = hint) {
                    onTap(index)
                    true
                }
                // その逆の操作(=長押し)を、アクションから選べるようにする
                if (secondary != null) {
                    customActions = listOf(
                        CustomAccessibilityAction(secondary) {
                            onLongPress(index)
                            true
                        },
                    )
                }
            },
    ) {
        boardVersion
        if (colors.isBeveled) {
            drawPixelCell(board, index, colors, sprites)
            return@Canvas
        }
        val rect = Rect(0f, 0f, size.width, size.height)
        val radius = CornerRadius(size.width * colors.cornerRatio)
        val path = Path().apply { addCell(rect, radius) }
        when (board.state(index)) {
            CellState.HIDDEN, CellState.FLAGGED -> {
                drawPath(path, colors.hiddenCell)
                val w = size.width * 0.12f
                drawHiddenEdges(
                    colors, size.width, path,
                    bevelPath(true, w, 0f, 0f, size.width, size.height),
                    bevelPath(false, w, 0f, 0f, size.width, size.height),
                )
            }
            CellState.REVEALED -> {
                drawPath(path, if (board.explodedIndex == index) colors.exploded else colors.revealedCell)
                drawPath(path, colors.revealedBorder, style = Stroke(width = 1.dp.toPx()))
            }
        }
        drawCellSymbol(board, index, rect, colors, numbers, board.status == GameStatus.LOST)
    }
}

/** 例:「3、5行12列」「旗、2行3列」「未開封、1行1列」(iPhone 版と同じ読み上げ) */
private fun cellLabel(board: Board, index: Int): String {
    val position = "${index / board.columns + 1}行${index % board.columns + 1}列"
    val state = when (board.state(index)) {
        CellState.HIDDEN -> "未開封"
        CellState.FLAGGED -> if (board.status == GameStatus.LOST && !board.isMine(index)) "旗、間違い" else "旗"
        CellState.REVEALED ->
            if (board.isMine(index)) {
                if (board.explodedIndex == index) "地雷、踏んだ" else "地雷"
            } else {
                val n = board.adjacentMines(index)
                if (n > 0) "$n" else "空白"
            }
    }
    return "$state、$position"
}

private fun cellHint(board: Board, index: Int, flagMode: Boolean): String? {
    if (!board.isActive) return null
    return when (board.state(index)) {
        CellState.HIDDEN -> if (flagMode) "旗を立てる" else "開く"
        CellState.FLAGGED -> if (flagMode) "旗を外す" else null
        CellState.REVEALED -> if (board.adjacentMines(index) > 0) "周りをまとめて開く" else null
    }
}

private fun secondaryActionName(board: Board, index: Int, flagMode: Boolean): String? {
    if (!board.isActive || board.state(index) == CellState.REVEALED) return null
    val flagged = board.state(index) == CellState.FLAGGED
    return if (flagMode) "開く" else if (flagged) "旗を外す" else "旗を立てる"
}
