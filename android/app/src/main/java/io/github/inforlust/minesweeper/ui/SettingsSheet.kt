package io.github.inforlust.minesweeper.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.inforlust.minesweeper.AppSettings
import io.github.inforlust.minesweeper.AppTheme
import io.github.inforlust.minesweeper.CellSizeOption
import io.github.inforlust.minesweeper.HapticLevel
import io.github.inforlust.minesweeper.TouchSettings
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/** 設定(iPhone 版の設定画面と同じ項目) */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsSheet(settings: AppSettings, onHapticChanged: () -> Unit, onDismiss: () -> Unit) {
    val colors = LocalGameColors.current
    val sheetState = rememberModalBottomSheetState()
    val scope = rememberCoroutineScope()

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState, containerColor = colors.background) {
        Column(
            Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("設定", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                TextButton(onClick = { scope.launch { sheetState.hide() }.invokeOnCompletion { onDismiss() } }) {
                    Text("完了", fontWeight = FontWeight.SemiBold)
                }
            }

            Section(title = "テーマ", footer = "モダンは緑のネオン、レトロは昔のパソコン風の見た目です。") {
                ThemedSegments(
                    options = AppTheme.entries.map { it to it.label },
                    selected = settings.theme,
                    onSelect = { settings.theme = it },
                )
            }

            Section(title = "マスの大きさ", footer = "「大」「特大」では、画面に収まらない盤面を上下左右にスクロールして遊びます。") {
                ThemedSegments(
                    options = CellSizeOption.entries.map { it to it.label },
                    selected = settings.cellSize,
                    onSelect = { settings.cellSize = it },
                )
            }

            Section(
                title = "タッチ感度",
                footer = "短くすると素早く旗(旗モードでは開く)の操作になりますが、タップのつもりが長押しと判定されやすくなります。",
            ) {
                Row {
                    Text("長押しの長さ", modifier = Modifier.weight(1f))
                    Text("%.2f 秒".format(settings.longPressSeconds), color = colors.secondaryText)
                }
                val range = TouchSettings.RANGE
                Slider(
                    value = settings.longPressSeconds,
                    onValueChange = { settings.longPressSeconds = (it / TouchSettings.STEP).roundToInt() * TouchSettings.STEP },
                    valueRange = range,
                    steps = ((range.endInclusive - range.start) / TouchSettings.STEP).roundToInt() - 1,
                )
                Row {
                    Text("敏感", fontSize = 12.sp, color = colors.secondaryText)
                    Spacer(Modifier.weight(1f))
                    Text("ゆっくり", fontSize = 12.sp, color = colors.secondaryText)
                }
            }

            Section(title = "振動") {
                ThemedSegments(
                    options = HapticLevel.entries.map { it to it.label },
                    selected = settings.hapticLevel,
                    onSelect = {
                        settings.hapticLevel = it
                        onHapticChanged() // 選んだ強さを試しに鳴らす
                    },
                )
            }

            Box(Modifier.fillMaxWidth().themedPanel(colors)) {
                TextButton(onClick = settings::resetAll, modifier = Modifier.padding(4.dp)) {
                    Text("すべて初期値に戻す", color = colors.accent)
                }
            }
            Spacer(Modifier.padding(8.dp))
        }
    }
}

@Composable
private fun Section(title: String, footer: String? = null, content: @Composable () -> Unit) {
    val colors = LocalGameColors.current
    Column(Modifier.padding(top = 8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title, fontSize = 13.sp, color = colors.secondaryText, modifier = Modifier.padding(horizontal = 4.dp))
        Column(
            Modifier.fillMaxWidth().themedPanel(colors).padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) { content() }
        if (footer != null) {
            Text(footer, fontSize = 12.sp, color = colors.secondaryText, modifier = Modifier.padding(horizontal = 4.dp))
        }
    }
}
