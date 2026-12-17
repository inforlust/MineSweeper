package com.example.minesweeper.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.minesweeper.GameViewModel
import com.example.minesweeper.game.BoardCode
import com.example.minesweeper.game.Difficulty
import com.example.minesweeper.game.GameStatus

@Composable
fun GameScreen(vm: GameViewModel) {
    val colors = LocalGameColors.current
    var showSettings by remember { mutableStateOf(false) }
    var showCodeInput by remember { mutableStateOf(false) }
    var codeError by remember { mutableStateOf(false) }
    val talkBack = rememberTalkBackEnabled()
    val status = vm.status

    Box(
        Modifier
            .fillMaxSize()
            .background(colors.background)
            .windowInsetsPadding(WindowInsets.safeDrawing),
    ) {
        Column(
            Modifier.fillMaxSize().padding(vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            // 難易度・盤面コード・設定
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                DifficultyMenu(vm.difficulty, onSelect = vm::selectDifficulty)
                Spacer(Modifier.weight(1f))
                IconButton(
                    onClick = { showCodeInput = true },
                    modifier = Modifier.semantics { contentDescription = "盤面コードを入力" },
                ) {
                    Text("#", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                }
                IconButton(onClick = { showSettings = true }) {
                    Icon(Icons.Filled.Settings, contentDescription = "設定", tint = MaterialTheme.colorScheme.primary)
                }
            }

            Header(vm, Modifier.padding(horizontal = 16.dp))

            val boardModifier = Modifier.weight(1f).fillMaxWidth()
            if (talkBack) {
                AccessibleBoard(
                    board = vm.board,
                    boardVersion = vm.boardVersion,
                    flagMode = vm.flagMode,
                    onTap = vm::tap,
                    onLongPress = vm::longPress,
                    modifier = boardModifier,
                )
            } else {
                BoardCanvas(
                    board = vm.board,
                    boardVersion = vm.boardVersion,
                    minimumCellDp = vm.settings.cellSize.minimumDp,
                    longPressSeconds = vm.settings.longPressSeconds,
                    onTap = vm::tap,
                    onLongPress = vm::longPress,
                    onZoomSnap = vm::zoomSnapped,
                    modifier = boardModifier,
                )
            }

            Controls(vm, Modifier.padding(horizontal = 16.dp))
        }

        AnimatedVisibility(
            visible = status == GameStatus.WON || status == GameStatus.LOST,
            modifier = Modifier.align(Alignment.Center),
            enter = scaleIn(initialScale = 0.8f) + fadeIn(),
            exit = scaleOut(targetScale = 0.8f) + fadeOut(),
        ) {
            ResultBanner(vm)
        }
    }

    if (showCodeInput) {
        CodeInputDialog(
            onDismiss = { showCodeInput = false },
            onSubmit = { text ->
                showCodeInput = false
                val code = BoardCode.parse(text)
                if (code == null || !vm.play(code)) codeError = true
            },
        )
    }
    if (codeError) {
        AlertDialog(
            onDismissRequest = { codeError = false },
            confirmButton = { TextButton(onClick = { codeError = false }) { Text("OK") } },
            title = { Text("盤面コードが読み取れません") },
            text = { Text("例のような形(S-1A2B-3C4D-5E6F-7081-5.12)か、16 桁までのシードを入力してください。") },
        )
    }
    if (showSettings) {
        SettingsSheet(
            settings = vm.settings,
            onHapticChanged = vm::previewHaptic,
            onDismiss = { showSettings = false },
        )
    }
}

// MARK: 難易度(5段階あるので、横に並べず一覧から選ぶ)

@Composable
private fun DifficultyMenu(selected: Difficulty, onSelect: (Difficulty) -> Unit) {
    val colors = LocalGameColors.current
    var expanded by remember { mutableStateOf(false) }
    Box {
        Surface(
            onClick = { expanded = true },
            shape = RoundedCornerShape(10.dp),
            color = colors.surface,
            modifier = Modifier.semantics { contentDescription = "難易度: ${selected.label}" },
        ) {
            Row(
                Modifier.padding(start = 12.dp, end = 6.dp, top = 8.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(selected.label, fontWeight = FontWeight.SemiBold, fontSize = 17.sp)
                Text(selected.detail, color = colors.secondaryText, fontSize = 15.sp)
                Icon(Icons.Filled.ArrowDropDown, contentDescription = null)
            }
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            Difficulty.entries.forEach { d ->
                DropdownMenuItem(
                    text = { Text("${d.label}(${d.detail})") },
                    onClick = {
                        expanded = false
                        if (d != selected) onSelect(d)
                    },
                    leadingIcon = {
                        if (d == selected) Icon(Icons.Filled.Check, contentDescription = null)
                        else Spacer(Modifier.width(24.dp))
                    },
                )
            }
        }
    }
}

// MARK: ヘッダー(残り地雷・顔ボタン・タイマー)

@Composable
private fun Header(vm: GameViewModel, modifier: Modifier = Modifier) {
    val colors = LocalGameColors.current
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Counter("🚩", vm.remainingMines, colors.counterFlag, "残りの地雷")
        Spacer(Modifier.weight(1f))
        val face = when (vm.status) {
            GameStatus.WON -> "😎"
            GameStatus.LOST -> "😵"
            else -> "🙂"
        }
        Surface(
            onClick = vm::newGame,
            shape = CircleShape,
            color = colors.surface,
            modifier = Modifier.size(56.dp).semantics { contentDescription = "新しいゲーム" },
        ) {
            Box(contentAlignment = Alignment.Center) { Text(face, fontSize = 30.sp) }
        }
        Spacer(Modifier.weight(1f))
        Counter("⏱", vm.elapsed, colors.counterTimer, "経過時間")
    }
}

@Composable
private fun Counter(symbol: String, value: Int, tint: androidx.compose.ui.graphics.Color, description: String) {
    val colors = LocalGameColors.current
    Surface(shape = RoundedCornerShape(10.dp), color = colors.surface) {
        Row(
            Modifier
                .padding(horizontal = 12.dp, vertical = 8.dp)
                .semantics(mergeDescendants = true) { contentDescription = "$description $value" },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Text(symbol, color = tint, fontSize = 17.sp)
            Text(
                "%03d".format(value.coerceIn(-999, 99_999)),
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                fontSize = 22.sp,
            )
        }
    }
}

// MARK: 操作パネル

@Composable
private fun Controls(vm: GameViewModel, modifier: Modifier = Modifier) {
    val colors = LocalGameColors.current
    Column(modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
            listOf(false to "👆 開く", true to "🚩 旗を立てる").forEachIndexed { i, (mode, label) ->
                SegmentedButton(
                    selected = vm.flagMode == mode,
                    onClick = { vm.flagMode = mode },
                    shape = SegmentedButtonDefaults.itemShape(i, 2),
                    colors = segmentColors(),
                    icon = {},
                ) { Text(label) }
            }
        }
        Text(
            if (vm.flagMode) "タップで旗 / 長押しで開く" else "タップで開く / 長押しで旗",
            fontSize = 13.sp,
            color = colors.secondaryText,
        )
    }
}

// MARK: 結果表示

@Composable
private fun ResultBanner(vm: GameViewModel) {
    val colors = LocalGameColors.current
    val clipboard = LocalClipboardManager.current
    var copied by remember(vm.board.gameId) { mutableStateOf(false) }
    val won = vm.status == GameStatus.WON

    Surface(
        shape = RoundedCornerShape(20.dp),
        color = colors.surface.copy(alpha = 0.96f),
        // 半透明の背景だと文字色が自動で決まらないので、明示する(ダークモードで文字が見えなくなるのを防ぐ)
        contentColor = MaterialTheme.colorScheme.onSurface,
        modifier = Modifier.padding(24.dp).shadow(10.dp, RoundedCornerShape(20.dp)),
    ) {
        Column(
            Modifier.padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text(if (won) "クリア!" else "ゲームオーバー", fontSize = 28.sp, fontWeight = FontWeight.Bold)
            if (won) {
                Text("タイム: ${vm.elapsed} 秒")
                if (vm.isNewRecord) Text("🏆 ベスト記録更新!", color = colors.flag, fontWeight = FontWeight.Bold)
            }
            vm.bestTime(vm.difficulty)?.let {
                Text("${vm.difficulty.label}のベスト: $it 秒", fontSize = 13.sp, color = colors.secondaryText)
            }
            if (vm.isReplay) {
                Text("盤面コードから再現したため、ベスト記録には数えません", fontSize = 12.sp, color = colors.secondaryText)
            }
            vm.boardCode?.let { code ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Column {
                        Text("盤面コード", fontSize = 11.sp, color = colors.secondaryText)
                        SelectionContainer { Text(code, fontFamily = FontFamily.Monospace, fontSize = 13.sp) }
                    }
                    TextButton(onClick = {
                        clipboard.setText(AnnotatedString(code))
                        copied = true
                    }) { Text(if (copied) "✓ コピー済み" else "コピー") }
                }
            }
            Button(onClick = vm::newGame, modifier = Modifier.padding(top = 4.dp)) { Text("もう一度") }
        }
    }
}

// MARK: 盤面コードの入力

@Composable
private fun CodeInputDialog(onDismiss: () -> Unit, onSubmit: (String) -> Unit) {
    var text by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("盤面コードを入力") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("結果画面の盤面コードを入れると、同じ地雷の配置で遊べます。シードだけ入れた場合は今の難易度で、最初にタップしたマスから配置が決まります。")
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    placeholder = { Text("S-1A2B-3C4D-5E6F-7081-5.12", fontFamily = FontFamily.Monospace) },
                    singleLine = true,
                    textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
                    keyboardOptions = KeyboardOptions(
                        capitalization = KeyboardCapitalization.Characters,
                        autoCorrectEnabled = false,
                    ),
                )
            }
        },
        confirmButton = { TextButton(onClick = { onSubmit(text) }) { Text("再現する") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("キャンセル") } },
    )
}

/** iOS の切り替えボタンに近い色(選ばれている側が白く浮く) */
@Composable
internal fun segmentColors(): androidx.compose.material3.SegmentedButtonColors {
    val colors = LocalGameColors.current
    val text = MaterialTheme.colorScheme.onSurface
    return SegmentedButtonDefaults.colors(
        activeContainerColor = colors.segmentSelected,
        activeContentColor = text,
        activeBorderColor = colors.segmentTrack,
        inactiveContainerColor = colors.segmentTrack,
        inactiveContentColor = text,
        inactiveBorderColor = colors.segmentTrack,
    )
}
