package io.github.inforlust.minesweeper.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import io.github.inforlust.minesweeper.game.Board
import io.github.inforlust.minesweeper.game.CellState
import io.github.inforlust.minesweeper.game.GameStatus
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * レトロテーマ用のドット絵(このアプリのために描いたもの)。
 * 1 文字が 1 ドット。'.' は透明、それ以外の文字はドットの色の種類を表す。
 * iPhone 版(PixelArt.swift)と同じデータ。
 */
internal object PixelGlyphs {
    /** 数字 1〜8(7×9 ドット、縦の線は 2 ドットの太さ) */
    val digits: List<List<String>> = listOf(
        listOf("..##...", ".###...", "####...", "..##...", "..##...", "..##...", "..##...", "..##...", "######."),
        listOf(".#####.", "##...##", ".....##", "....##.", "..###..", ".##....", "##.....", "##.....", "#######"),
        listOf("######.", ".....##", ".....##", "..####.", ".....##", ".....##", ".....##", "##...##", ".#####."),
        listOf("...###.", "..####.", ".##.##.", "##..##.", "##..##.", "#######", "....##.", "....##.", "....##."),
        listOf("#######", "##.....", "##.....", "######.", ".....##", ".....##", ".....##", "##...##", ".#####."),
        listOf("..####.", ".##....", "##.....", "######.", "##...##", "##...##", "##...##", "##...##", ".#####."),
        listOf("#######", "##...##", ".....##", "....##.", "...##..", "..##...", "..##...", "..##...", "..##..."),
        listOf(".#####.", "##...##", "##...##", ".#####.", "##...##", "##...##", "##...##", "##...##", ".#####."),
    )

    /** 旗(F:布、P:棒と台) */
    val flag = listOf(
        "...FFF...",
        "...FFFFF.",
        "...FFFFFF",
        "...FFFFF.",
        "...FFF...",
        "...PP....",
        "...PP....",
        ".PPPPPP..",
        "PPPPPPPP.",
    )

    /** 地雷(M:本体、W:光) */
    val mine = listOf(
        "....M....",
        ".M.MMM.M.",
        "..MMMMM..",
        ".MMWWMMM.",
        "MMMWWMMMM",
        ".MMMMMMM.",
        "..MMMMM..",
        ".M.MMM.M.",
        "....M....",
    )

    /** 間違った旗の×(X) */
    val cross = listOf(
        "##.....##",
        "###...###",
        ".###.###.",
        "..#####..",
        "...###...",
        "..#####..",
        ".###.###.",
        "###...###",
        "##.....##",
    )

    /** 顔ボタン(#:線、Y:顔、K:サングラス、W:光)。ふつう・クリア・ゲームオーバー */
    val faceSmile = listOf(
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#YYY#YYY#YYY#.",
        "#YYYY#YYY#YYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYY#YYYYY#YYY#",
        ".#YYY#####YYY#.",
        ".#YYYYYYYYYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    )
    val faceWon = listOf(
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#############.",
        "#YKKWKYYYKKWKY#",
        "#YYKKYYYYYKKYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYY#YYYYY#YYY#",
        ".#YYY#####YYY#.",
        ".#YYYYYYYYYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    )
    val faceLost = listOf(
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#Y#Y#YYY#Y#Y#.",
        "#YYY#YYYYY#YYY#",
        "#YY#Y#YYY#Y#YY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYY###YYYYY#",
        ".#YYY#YYY#YYY#.",
        ".#YYYY###YYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    )

    /** 盤面コードの巻物(#:線、P:紙、I:書かれた文字、S:きらめき) */
    val scroll = listOf(
        ".#########.....",
        "#PPPPPPPPP#....",
        ".#########..S..",
        ".#PPPPPPP#..S..",
        ".#PIIIIIP#.SSS.",
        ".#PPPPPPP#SSSSS",
        ".#PIIIIPP#.SSS.",
        ".#PPPPPPP#..S..",
        ".#PIIIIIP#..S..",
        ".#PPPPPPP#.....",
        ".#########.....",
        "#PPPPPPPPP#....",
        ".#########.....",
    )

    /**
     * 電光表示の数字。9×15 ドットの 7 つの棒(a〜g)を、点いている棒だけ明るく塗る。
     * 棒ごとのドットの位置(列, 行)
     */
    val segments: Map<Char, List<Pair<Int, Int>>> = buildMap {
        fun row(r: Int, from: Int, to: Int) = (from..to).map { it to r }
        fun col(c: Int, from: Int, to: Int) = (from..to).map { c to it }
        put('a', row(0, 1, 7) + row(1, 2, 6))
        put('b', col(8, 1, 6) + col(7, 2, 5))
        put('c', col(8, 8, 13) + col(7, 9, 12))
        put('d', row(14, 1, 7) + row(13, 2, 6))
        put('e', col(0, 8, 13) + col(1, 9, 12))
        put('f', col(0, 1, 6) + col(1, 2, 5))
        put('g', row(6, 2, 6) + row(7, 1, 7) + row(8, 2, 6))
    }
    const val SEGMENT_COLUMNS = 9
    const val SEGMENT_ROWS = 15

    val segmentsOn: Map<Char, String> = mapOf(
        '0' to "abcdef", '1' to "bc", '2' to "abged", '3' to "abgcd", '4' to "fgbc",
        '5' to "afgcd", '6' to "afgedc", '7' to "abc", '8' to "abcdefg", '9' to "abcdfg", '-' to "g",
    )
}

/** ドット絵を、指定したドットの大きさで画像にする */
internal fun pixelSprite(art: List<String>, dot: Float, colorOf: (Char) -> Color): ImageBitmap {
    val d = max(1, dot.roundToInt())
    val image = ImageBitmap(art[0].length * d, art.size * d)
    val canvas = androidx.compose.ui.graphics.Canvas(image)
    val paint = Paint().apply { isAntiAlias = false }
    art.forEachIndexed { y, line ->
        line.forEachIndexed { x, ch ->
            if (ch != '.') {
                paint.color = colorOf(ch)
                canvas.drawRect((x * d).toFloat(), (y * d).toFloat(), ((x + 1) * d).toFloat(), ((y + 1) * d).toFloat(), paint)
            }
        }
    }
    return image
}

/** レトロの盤面用のドット絵。マスの大きさや色が変わったときだけ作り直す */
internal class PixelSprites {
    private var dotKey = -1f
    private var colorsKey: GameColors? = null
    var numbers: List<ImageBitmap> = emptyList(); private set
    var flag: ImageBitmap? = null; private set
    var cross: ImageBitmap? = null; private set
    var mine: ImageBitmap? = null; private set
    var explodedMine: ImageBitmap? = null; private set

    fun prepare(dot: Float, colors: GameColors) {
        if (dot == dotKey && colors == colorsKey) return
        dotKey = dot
        colorsKey = colors
        val light = colors.bevelLight ?: Color.White
        numbers = PixelGlyphs.digits.mapIndexed { i, art -> pixelSprite(art, dot) { colors.numbers[i] } }
        flag = pixelSprite(PixelGlyphs.flag, dot) { if (it == 'F') colors.flag else colors.mine }
        // 間違った旗:地雷の上に × を重ねる
        cross = pixelSprite(PixelGlyphs.mine, dot) { if (it == 'W') light else colors.mine }.also { image ->
            val over = pixelSprite(PixelGlyphs.cross, dot) { colors.wrongFlag }
            androidx.compose.ui.graphics.Canvas(image).drawImage(over, Offset.Zero, Paint())
        }
        mine = pixelSprite(PixelGlyphs.mine, dot) { if (it == 'W') light else colors.mine }
        explodedMine = pixelSprite(PixelGlyphs.mine, dot) { if (it == 'W') light else colors.mineOnExploded }
    }
}

/** マスの大きさから、ドット絵の 1 ドットの大きさ(画面の画素の整数倍)を決める。1 マス = 14 ドット */
internal fun pixelDot(cell: Float): Float = max(1f, floor(cell / 14f))

/** 立体の縁の太さ(ドット数) */
internal const val BEVEL_DOTS = 2

/**
 * レトロの盤面。見えている範囲だけを、同じ色ごとにまとめて塗る。
 * 開いていないマス:明るい面 + 2 ドットの階段の縁。開いたマス:平らな面 + 上と左の 1 ドットの線
 */
internal fun DrawScope.drawPixelBoard(board: Board, viewport: BoardViewport, colors: GameColors, sprites: PixelSprites, density: Density) {
    val cell = viewport.cell
    val pitch = viewport.pitch
    val padding = viewport.padding
    val ox = viewport.offsetX
    val oy = viewport.offsetY
    val firstColumn = max(floor((ox - padding) / pitch).toInt(), 0)
    val lastColumn = min(floor((ox + size.width - padding) / pitch).toInt(), board.columns - 1)
    val firstRow = max(floor((oy - padding) / pitch).toInt(), 0)
    val lastRow = min(floor((oy + size.height - padding) / pitch).toInt(), board.rows - 1)
    if (firstColumn > lastColumn || firstRow > lastRow) return

    val dot = pixelDot(cell)
    val showSymbols = cell >= 9f * density.density
    if (showSymbols) sprites.prepare(dot, colors)
    val light = colors.bevelLight ?: Color.White
    val dark = colors.bevelDark ?: Color.Gray

    val hidden = Path()
    val revealed = Path()
    val exploded = Path()
    val grid = Path()
    val lightPath = Path()
    val darkPath = Path()
    val gameOver = board.status == GameStatus.LOST

    translate(-ox, -oy) {
        for (row in firstRow..lastRow) {
            for (column in firstColumn..lastColumn) {
                val index = row * board.columns + column
                val l = padding + column * pitch
                val t = padding + row * pitch
                val rect = Rect(l, t, l + cell, t + cell)
                when (board.state(index)) {
                    CellState.HIDDEN, CellState.FLAGGED -> {
                        hidden.addRect(rect)
                        pixelBevel(lightPath, darkPath, rect.left, rect.top, rect.right, rect.bottom, dot, BEVEL_DOTS)
                    }
                    CellState.REVEALED -> {
                        (if (board.explodedIndex == index) exploded else revealed).addRect(rect)
                        grid.addRect(Rect(l, t, l + cell, t + dot))
                        grid.addRect(Rect(l, t, l + dot, t + cell))
                    }
                }
            }
        }
        drawPath(revealed, colors.revealedCell)
        drawPath(exploded, colors.exploded)
        drawPath(grid, colors.revealedBorder)
        drawPath(hidden, colors.hiddenCell)
        drawPath(lightPath, light)
        drawPath(darkPath, dark)
        if (!showSymbols) return@translate
        for (row in firstRow..lastRow) {
            for (column in firstColumn..lastColumn) {
                val index = row * board.columns + column
                val l = padding + column * pitch
                val t = padding + row * pitch
                drawPixelCellSymbol(board, index, Rect(l, t, l + cell, t + cell), sprites, gameOver)
            }
        }
    }
}

/** 1 マスだけを描く(読み上げ用の盤面で使う) */
internal fun DrawScope.drawPixelCell(board: Board, index: Int, colors: GameColors, sprites: PixelSprites) {
    val rect = Rect(0f, 0f, size.width, size.height)
    val dot = pixelDot(size.width)
    sprites.prepare(dot, colors)
    when (board.state(index)) {
        CellState.HIDDEN, CellState.FLAGGED -> {
            drawRect(colors.hiddenCell)
            val lightPath = Path()
            val darkPath = Path()
            pixelBevel(lightPath, darkPath, 0f, 0f, size.width, size.height, dot, BEVEL_DOTS)
            drawPath(lightPath, colors.bevelLight ?: Color.White)
            drawPath(darkPath, colors.bevelDark ?: Color.Gray)
        }
        CellState.REVEALED -> {
            drawRect(if (board.explodedIndex == index) colors.exploded else colors.revealedCell)
            drawRect(colors.revealedBorder, Offset.Zero, Size(size.width, dot))
            drawRect(colors.revealedBorder, Offset.Zero, Size(dot, size.height))
        }
    }
    drawPixelCellSymbol(board, index, rect, sprites, board.status == GameStatus.LOST)
}

/** ドット絵の中身(数字・旗・地雷・×)を、マスの中央に画素の位置をそろえて描く */
internal fun DrawScope.drawPixelCellSymbol(board: Board, index: Int, rect: Rect, sprites: PixelSprites, gameOver: Boolean) {
    val image = when (board.state(index)) {
        CellState.HIDDEN -> null
        CellState.FLAGGED -> if (gameOver && !board.isMine(index)) sprites.cross else sprites.flag
        CellState.REVEALED ->
            if (board.isMine(index)) {
                if (board.explodedIndex == index) sprites.explodedMine else sprites.mine
            } else {
                val n = board.adjacentMines(index)
                if (n > 0) sprites.numbers.getOrNull(n - 1) else null
            }
    } ?: return
    drawImage(
        image,
        topLeft = Offset(
            (rect.center.x - image.width / 2f).roundToInt().toFloat(),
            (rect.center.y - image.height / 2f).roundToInt().toFloat(),
        ),
    )
}

/**
 * ドットの階段になった立体の縁。左上(明るい側)と右下(暗い側)を別々の Path に足す。
 * 角の斜めの部分は 1 ドットずつの階段になる
 */
internal fun pixelBevel(light: Path, dark: Path, left: Float, top: Float, right: Float, bottom: Float, dot: Float, dots: Int) {
    for (i in 0 until dots) {
        val o = i * dot
        // 上の i 段目と左の i 列目(右端・下端の i ドット手前まで)
        light.addRect(Rect(left, top + o, right - o, top + o + dot))
        light.addRect(Rect(left + o, top, left + o + dot, bottom - o))
        // 下の i 段目と右の i 列目
        dark.addRect(Rect(left + o + dot, bottom - o - dot, right, bottom - o))
        dark.addRect(Rect(right - o - dot, top + o + dot, right - o, bottom))
    }
}

/**
 * ドットで組んだ 7 つの棒の電光表示(レトロのカウンター)。
 * 消えている棒もうっすら見せて、電光掲示板らしくする
 */
@Composable
internal fun SegmentDisplay(text: String, color: Color, modifier: Modifier = Modifier, dot: Dp = 2.dp) {
    val gap = 2
    val columns = text.length * PixelGlyphs.SEGMENT_COLUMNS + (text.length - 1) * gap
    Canvas(modifier.size(dot * columns, dot * PixelGlyphs.SEGMENT_ROWS)) {
        val d = dot.toPx()
        val dim = color.copy(alpha = 0.16f)
        text.forEachIndexed { i, ch ->
            val on = PixelGlyphs.segmentsOn[ch] ?: ""
            val x0 = i * (PixelGlyphs.SEGMENT_COLUMNS + gap) * d
            for ((name, dots) in PixelGlyphs.segments) {
                val c = if (name in on) color else dim
                for ((x, y) in dots) {
                    drawRect(c, Offset(x0 + x * d, y * d), Size(d, d))
                }
            }
        }
    }
}

/** 顔のドット絵の色 */
internal val FaceYellow = Color(0xFFF2C21B)

/** ドット絵を 1 枚描く(顔ボタンなど、盤面の外で使う) */
@Composable
internal fun PixelImage(art: List<String>, modifier: Modifier = Modifier, dot: Dp = 2.dp, colorOf: (Char) -> Color) {
    Canvas(modifier.size(dot * art[0].length, dot * art.size)) {
        val d = dot.toPx()
        art.forEachIndexed { y, line ->
            line.forEachIndexed { x, ch ->
                if (ch != '.') drawRect(colorOf(ch), Offset(x * d, y * d), Size(d, d))
            }
        }
    }
}
