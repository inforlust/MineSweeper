package io.github.inforlust.minesweeper.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import io.github.inforlust.minesweeper.AppTheme
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt

// 見た目のテーマ(iPhone 版 Theme.swift と同じ色)
// - モダン:暗い緑の地に六角形の模様、ネオンのように光る緑の線
// - レトロ:昔のパソコン風。浮き上がった灰色のマスと、琥珀色の電光表示(このアプリ独自のデザイン)

@Immutable
data class GameColors(
    val background: Color,
    /** 背景の六角形の模様の線(null なら模様なし) */
    val pattern: Color?,
    /** 背景の中央をほんのり明るくする色(null ならなし) */
    val glowCenter: Color?,
    val surface: Color,
    val panelBorder: Color,
    /** 立体の縁(null なら立体にしない) */
    val bevelLight: Color?,
    val bevelDark: Color?,
    val text: Color,
    val secondaryText: Color,
    val accent: Color,
    val onAccent: Color,
    val counterText: Color,
    val counterBackground: Color,
    /** ネオンの光(マスの縁・数字・カウンター) */
    val glow: Boolean,
    val hiddenCell: Color,
    val hiddenBorder: Color,
    val revealedCell: Color,
    val revealedBorder: Color,
    val exploded: Color,
    val flag: Color,
    val mine: Color,
    val mineOnExploded: Color,
    val wrongFlag: Color,
    /** 数字 1〜8 の色 */
    val numbers: List<Color>,
    val segmentTrack: Color,
    val segmentSelected: Color,
    /** マスの角の丸み(マスの大きさに対する割合) */
    val cornerRatio: Float,
    /** 盤面の数字を等幅の字体にする */
    val monospacedNumbers: Boolean,
    val dark: Boolean,
) {
    val isBeveled: Boolean get() = bevelLight != null && bevelDark != null
}

val ModernColors = GameColors(
    background = Color(0xFF030D08),
    pattern = Color(0xFF0F3D24),
    glowCenter = Color(0xFF0B3A22),
    surface = Color(0xFF071A10),
    panelBorder = Color(0xFF2BFF88),
    bevelLight = null,
    bevelDark = null,
    text = Color(0xFFDFFFEA),
    secondaryText = Color(0xFF7DB898),
    accent = Color(0xFF39FF88),
    onAccent = Color(0xFF02140A),
    counterText = Color(0xFF4DFF9A),
    counterBackground = Color(0xFF010804),
    glow = true,
    hiddenCell = Color(0xFF0C2E1C),
    hiddenBorder = Color(0xFF2BFF88),
    revealedCell = Color(0xFF04120A),
    revealedBorder = Color(0xFF12452A),
    exploded = Color(0xFFFF2E55),
    flag = Color(0xFFFFE14D),
    mine = Color(0xFFB8FFD0),
    mineOnExploded = Color.White,
    wrongFlag = Color.White,
    numbers = listOf(0xFF4DF3FF, 0xFF5CFF6E, 0xFFFF4D6D, 0xFFC77DFF, 0xFFFFB347, 0xFF2EF2C2, 0xFFFF6EC7, 0xFFD7E3DA).map { Color(it) },
    segmentTrack = Color(0xFF071A10),
    segmentSelected = Color(0xFF145C36),
    cornerRatio = 0.18f,
    monospacedNumbers = false,
    dark = true,
)

val RetroColors = GameColors(
    background = Color(0xFFB9BAB7),
    pattern = null,
    glowCenter = null,
    surface = Color(0xFFC7C8C5),
    panelBorder = Color(0xFF8A8B88),
    bevelLight = Color(0xFFFAFAF7),
    bevelDark = Color(0xFF6C6D6A),
    text = Color(0xFF191919),
    secondaryText = Color(0xFF4A4B48),
    accent = Color(0xFF1C3FD4),
    onAccent = Color.White,
    counterText = Color(0xFFFF1A0A),
    counterBackground = Color(0xFF160606),
    glow = false,
    hiddenCell = Color(0xFFC7C8C5),
    hiddenBorder = Color(0xFF8A8B88),
    revealedCell = Color(0xFFB4B5B2),
    revealedBorder = Color(0xFF8A8B88),
    exploded = Color(0xFFE5341F),
    flag = Color(0xFFD9271B),
    mine = Color(0xFF191919),
    mineOnExploded = Color(0xFF191919),
    wrongFlag = Color(0xFFD9271B),
    numbers = listOf(0xFF1C3FD4, 0xFF1B7A22, 0xFFD2271D, 0xFF16298A, 0xFF7D1913, 0xFF0E7D7B, 0xFF1A1A1A, 0xFF5C5D5E).map { Color(it) },
    segmentTrack = Color(0xFFB4B5B2),
    segmentSelected = Color(0xFFD4D5D2),
    cornerRatio = 0f,
    monospacedNumbers = true,
    dark = false,
)

val LocalGameColors = staticCompositionLocalOf { ModernColors }

fun AppTheme.colors(): GameColors = when (this) {
    AppTheme.MODERN -> ModernColors
    AppTheme.RETRO -> RetroColors
}

@Composable
fun MinesweeperTheme(theme: AppTheme, content: @Composable () -> Unit) {
    val c = theme.colors()
    val scheme = if (c.dark) {
        darkColorScheme(
            primary = c.accent, onPrimary = c.onAccent,
            background = c.background, surface = c.surface, onSurface = c.text, onSurfaceVariant = c.secondaryText,
            surfaceContainerLowest = c.surface, surfaceContainerLow = c.surface, surfaceContainer = c.surface,
            surfaceContainerHigh = c.surface, surfaceContainerHighest = c.segmentSelected,
            secondaryContainer = c.segmentSelected, onSecondaryContainer = c.text, outline = c.panelBorder,
        )
    } else {
        lightColorScheme(
            primary = c.accent, onPrimary = c.onAccent,
            background = c.background, surface = c.surface, onSurface = c.text, onSurfaceVariant = c.secondaryText,
            surfaceContainerLowest = c.surface, surfaceContainerLow = c.surface, surfaceContainer = c.surface,
            surfaceContainerHigh = c.surface, surfaceContainerHighest = c.segmentSelected,
            secondaryContainer = c.segmentSelected, onSecondaryContainer = c.text, outline = c.panelBorder,
        )
    }
    CompositionLocalProvider(LocalGameColors provides c) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}

// MARK: 背景

@Composable
fun ThemedBackground(modifier: Modifier = Modifier) {
    val c = LocalGameColors.current
    Box(modifier.fillMaxSize().background(c.background)) {
        Canvas(Modifier.fillMaxSize()) {
            c.glowCenter?.let {
                drawRect(Brush.radialGradient(listOf(it, Color.Transparent), center = center, radius = 520.dp.toPx()))
            }
            c.pattern?.let { drawHexPattern(it, 22.dp.toPx()) }
        }
    }
}

/** 六角形を敷き詰めた模様(頂点が上の六角形) */
private fun DrawScope.drawHexPattern(color: Color, radius: Float) {
    val width = sqrt(3f) * radius
    val rowStep = radius * 1.5f
    val rows = (size.height / rowStep).toInt() + 2
    val columns = (size.width / width).toInt() + 2
    val path = Path()
    for (row in 0 until rows) {
        val y = row * rowStep
        val shift = if (row % 2 == 0) 0f else width / 2
        for (column in 0 until columns) {
            val cx = column * width + shift
            for (k in 0 until 6) {
                val angle = Math.PI / 3 * k - Math.PI / 2
                val x = cx + radius * cos(angle).toFloat()
                val py = y + radius * sin(angle).toFloat()
                if (k == 0) path.moveTo(x, py) else path.lineTo(x, py)
            }
            path.close()
        }
    }
    drawPath(path, color, style = Stroke(width = 1.dp.toPx()))
}

// MARK: パネル(カウンター・ボタン・結果表示の下地)

/**
 * モダン:角丸の下地に、光る細い縁取り。
 * レトロ:四角い下地に立体の縁(sunken でへこみ)
 */
fun Modifier.themedPanel(
    c: GameColors,
    fill: Color = c.surface,
    cornerRadius: Dp = 10.dp,
    circle: Boolean = false,
    sunken: Boolean = false,
): Modifier {
    val shape: Shape = when {
        c.isBeveled -> RectangleShape
        circle -> CircleShape
        else -> RoundedCornerShape(cornerRadius)
    }
    val light = c.bevelLight
    val dark = c.bevelDark
    return if (light != null && dark != null) {
        this
            .background(fill, shape)
            .drawWithContent {
                drawContent()
                // ドットの階段になった太い縁(2 ドット)
                val dot = max(1f, kotlin.math.floor(2.dp.toPx()))
                val lightPath = Path()
                val darkPath = Path()
                pixelBevel(lightPath, darkPath, 0f, 0f, size.width, size.height, dot, 2)
                drawPath(lightPath, if (sunken) dark else light)
                drawPath(darkPath, if (sunken) light else dark)
            }
    } else {
        this
            .then(if (c.glow) Modifier.shadow(8.dp, shape, ambientColor = c.panelBorder, spotColor = c.panelBorder) else Modifier)
            .background(fill, shape)
            .border(1.dp, c.panelBorder.copy(alpha = 0.75f), shape)
    }
}

/** 立体の縁:左上と右下を別の色の台形で塗る */
internal fun DrawScope.drawBevel(
    topLeft: Color,
    bottomRight: Color,
    width: Float,
    left: Float = 0f,
    top: Float = 0f,
    right: Float = size.width,
    bottom: Float = size.height,
) {
    drawPath(bevelPath(true, width, left, top, right, bottom), topLeft)
    drawPath(bevelPath(false, width, left, top, right, bottom), bottomRight)
}

/** 立体の縁の片側(左上または右下)の形。盤面ではまとめて 1 本の Path に足して塗る */
internal fun bevelPath(
    topLeft: Boolean,
    w: Float,
    left: Float,
    top: Float,
    right: Float,
    bottom: Float,
    into: Path = Path(),
): Path = into.apply {
    if (topLeft) {
        moveTo(left, bottom); lineTo(left, top); lineTo(right, top)
        lineTo(right - w, top + w); lineTo(left + w, top + w); lineTo(left + w, bottom - w)
    } else {
        moveTo(right, top); lineTo(right, bottom); lineTo(left, bottom)
        lineTo(left + w, bottom - w); lineTo(right - w, bottom - w); lineTo(right - w, top + w)
    }
    close()
}
