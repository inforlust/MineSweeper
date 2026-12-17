package com.example.minesweeper.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/** iPhone 版と同じ見た目になるよう、iOS の標準色に合わせた色 */
@Immutable
data class GameColors(
    val background: Color,
    val surface: Color,
    val hiddenCell: Color,
    val revealedCell: Color,
    val exploded: Color,
    val flag: Color,
    val mine: Color,
    val counterFlag: Color,
    val counterTimer: Color,
    val secondaryText: Color,
    /** 数字 1〜8 の色 */
    val numbers: List<Color>,
)

private val LightGameColors = GameColors(
    background = Color(0xFFF2F2F7),
    surface = Color(0xFFFFFFFF),
    hiddenCell = Color(0xFF5C8CDB),
    revealedCell = Color(0xFFFFFFFF),
    exploded = Color(0xFFFF3B30),
    flag = Color(0xFFFF9500),
    mine = Color(0xFF000000),
    counterFlag = Color(0xFFFF3B30),
    counterTimer = Color(0xFF007AFF),
    secondaryText = Color(0x993C3C43),
    numbers = listOf(
        Color(0xFF007AFF), Color(0xFF34C759), Color(0xFFFF3B30), Color(0xFFAF52DE),
        Color(0xFFA2845E), Color(0xFF30B0C7), Color(0xFFFF2D55), Color(0xFF8E8E93),
    ),
)

private val DarkGameColors = GameColors(
    background = Color(0xFF000000),
    surface = Color(0xFF1C1C1E),
    hiddenCell = Color(0xFF5C8CDB),
    revealedCell = Color(0xFF1C1C1E),
    exploded = Color(0xFFFF453A),
    flag = Color(0xFFFF9F0A),
    mine = Color(0xFFFFFFFF),
    counterFlag = Color(0xFFFF453A),
    counterTimer = Color(0xFF0A84FF),
    secondaryText = Color(0x99EBEBF5),
    numbers = listOf(
        Color(0xFF0A84FF), Color(0xFF30D158), Color(0xFFFF453A), Color(0xFFBF5AF2),
        Color(0xFFAC8E68), Color(0xFF40C8E0), Color(0xFFFF375F), Color(0xFF98989D),
    ),
)

val LocalGameColors = staticCompositionLocalOf { LightGameColors }

@Composable
fun MinesweeperTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    val scheme = if (dark) {
        darkColorScheme(primary = Color(0xFF0A84FF), background = Color.Black, surface = Color(0xFF1C1C1E))
    } else {
        lightColorScheme(primary = Color(0xFF007AFF), background = Color(0xFFF2F2F7), surface = Color.White)
    }
    CompositionLocalProvider(LocalGameColors provides if (dark) DarkGameColors else LightGameColors) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}
