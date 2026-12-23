package io.github.inforlust.minesweeper.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.unit.dp

/** レトロの巻物の紙の色 */
internal val ParchmentColor = Color(0xFFF3E3B3)

/**
 * 盤面コード(唱えると同じ盤面がよみがえる呪文)のアイコン。文字の書かれた巻物と、きらめき。
 * モダンは光る線画、レトロはドット絵。iPhone 版(PixelArt.swift の ScrollIcon)と同じ形
 */
@Composable
internal fun ScrollIcon(c: GameColors, modifier: Modifier = Modifier) {
    if (c.isBeveled) {
        PixelImage(PixelGlyphs.scroll, modifier) { ch ->
            when (ch) {
                'P' -> ParchmentColor
                'S' -> c.accent
                else -> c.mine
            }
        }
        return
    }
    Canvas(modifier.size(26.dp)) {
        // 24×24 の座標で描く
        scale(size.width / 24f, size.height / 24f, pivot = Offset.Zero) {
            val lines = Path().apply {
                addRoundRect(RoundRect(Rect(2f, 2.5f, 17f, 6.5f), CornerRadius(2f)))
                addRoundRect(RoundRect(Rect(2f, 17.5f, 17f, 21.5f), CornerRadius(2f)))
                moveTo(4f, 6.5f); lineTo(4f, 17.5f)
                moveTo(15f, 6.5f); lineTo(15f, 17.5f)
                moveTo(7f, 10.2f); lineTo(12f, 10.2f)
                moveTo(7f, 13.8f); lineTo(10.5f, 13.8f)
            }
            val sparkle = Path().apply {
                moveTo(19.5f, 7.5f)
                quadraticTo(19.9f, 11.6f, 23.5f, 12f)
                quadraticTo(19.9f, 12.4f, 19.5f, 16.5f)
                quadraticTo(19.1f, 12.4f, 15.5f, 12f)
                quadraticTo(19.1f, 11.6f, 19.5f, 7.5f)
                close()
            }
            if (c.glow) {
                val halo = Stroke(4f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                drawPath(lines, c.accent.copy(alpha = 0.18f), style = halo)
                drawPath(sparkle, c.accent.copy(alpha = 0.25f), style = halo)
            }
            drawPath(lines, c.accent, style = Stroke(1.6f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            drawPath(sparkle, c.accent)
        }
    }
}

/** モダンのカウンターに付けるストップウォッチ(絵文字は暗い背景で見えない機種があるため、光る線で描く) */
@Composable
internal fun TimerIcon(c: GameColors, modifier: Modifier = Modifier) {
    Canvas(modifier.size(20.dp)) {
        // 24×24 の座標で描く
        scale(size.width / 24f, size.height / 24f, pivot = Offset.Zero) {
            val path = Path().apply {
                addOval(Rect(4f, 5.5f, 20f, 21.5f))
                moveTo(9.5f, 2.5f); lineTo(14.5f, 2.5f)
                moveTo(12f, 2.5f); lineTo(12f, 5.5f)
                moveTo(12f, 13.5f); lineTo(12f, 9f)
                moveTo(18.5f, 5.5f); lineTo(20f, 7f)
            }
            if (c.glow) drawPath(path, c.counterText.copy(alpha = 0.2f), style = Stroke(5f, cap = StrokeCap.Round))
            drawPath(path, c.counterText, style = Stroke(2f, cap = StrokeCap.Round))
        }
    }
}
