package io.github.inforlust.minesweeper.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.inforlust.minesweeper.GameViewModel
import io.github.inforlust.minesweeper.game.BoardCode
import io.github.inforlust.minesweeper.game.Difficulty
import io.github.inforlust.minesweeper.game.GameStatus

/** ネオンの光(モダンのときだけ)。文字に光る影を付ける */
internal fun neonStyle(c: GameColors, color: Color, blur: Float = 16f): TextStyle =
    if (c.glow) TextStyle(shadow = Shadow(color = color.copy(alpha = 0.9f), blurRadius = blur)) else TextStyle.Default

@Composable
fun GameScreen(vm: GameViewModel) {
    val colors = LocalGameColors.current
    var showSettings by remember { mutableStateOf(false) }
    var showCodeInput by remember { mutableStateOf(false) }
    var codeError by remember { mutableStateOf(false) }
    val talkBack = rememberTalkBackEnabled()

    Box(Modifier.fillMaxSize()) {
        ThemedBackground()
        Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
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
                        ScrollIcon(colors)
                    }
                    IconButton(onClick = { showSettings = true }) {
                        Icon(Icons.Filled.Settings, contentDescription = "設定", tint = colors.accent)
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
                visible = vm.isFinished && vm.showsResult,
                modifier = Modifier.align(Alignment.Center),
                enter = scaleIn(initialScale = 0.8f) + fadeIn(),
                exit = scaleOut(targetScale = 0.8f) + fadeOut(),
            ) {
                ResultBanner(vm)
            }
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
        Row(
            Modifier
                .themedPanel(colors)
                .clickable(role = Role.Button) { expanded = true }
                .semantics { contentDescription = "難易度: ${selected.label}" }
                .padding(start = 12.dp, end = 6.dp, top = 8.dp, bottom = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Text(selected.label, fontWeight = FontWeight.SemiBold, fontSize = 17.sp, color = colors.text)
            Text(selected.detail, color = colors.secondaryText, fontSize = 15.sp)
            Icon(Icons.Filled.ArrowDropDown, contentDescription = null, tint = colors.accent)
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
                        if (d == selected) Icon(Icons.Filled.Check, contentDescription = null, tint = colors.accent)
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
        Counter({ Text("🚩", fontSize = 17.sp) }, vm.remainingMines, "残りの地雷")
        Spacer(Modifier.weight(1f))
        val face = when (vm.status) {
            GameStatus.WON -> "😎"
            GameStatus.LOST -> "😵"
            else -> "🙂"
        }
        Box(
            Modifier
                .size(56.dp)
                .themedPanel(colors, circle = true)
                .clickable(role = Role.Button, onClick = vm::newGame)
                .semantics { contentDescription = "新しいゲーム" },
            contentAlignment = Alignment.Center,
        ) {
            if (colors.isBeveled) {
                // レトロ:ドット絵の顔
                val art = when (vm.status) {
                    GameStatus.WON -> PixelGlyphs.faceWon
                    GameStatus.LOST -> PixelGlyphs.faceLost
                    else -> PixelGlyphs.faceSmile
                }
                PixelImage(art, dot = 2.dp) { ch ->
                    when (ch) {
                        'Y' -> FaceYellow
                        'W' -> Color.White
                        else -> colors.mine
                    }
                }
            } else {
                Text(face, fontSize = 30.sp)
            }
        }
        Spacer(Modifier.weight(1f))
        Counter({ TimerIcon(colors) }, vm.elapsed, "経過時間")
    }
}

/** 電光表示風のカウンター(モダンは緑に光り、レトロは琥珀色) */
@Composable
private fun Counter(symbol: @Composable () -> Unit, value: Int, description: String) {
    val colors = LocalGameColors.current
    if (colors.isBeveled) {
        // レトロ:ドットで組んだ電光表示(消えている棒もうっすら見える)
        Box(
            Modifier
                .themedPanel(colors, fill = colors.counterBackground, sunken = true)
                .padding(horizontal = 8.dp, vertical = 7.dp)
                .semantics(mergeDescendants = true) { contentDescription = "$description $value" },
        ) {
            SegmentDisplay("%03d".format(value.coerceIn(-99, 99_999)), colors.counterText)
        }
        return
    }
    Row(
        Modifier
            .themedPanel(colors, fill = colors.counterBackground, sunken = true)
            .padding(horizontal = 12.dp, vertical = 8.dp)
            .semantics(mergeDescendants = true) { contentDescription = "$description $value" },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        symbol()
        Text(
            "%03d".format(value.coerceIn(-999, 99_999)),
            fontFamily = FontFamily.Monospace,
            fontWeight = FontWeight.Bold,
            fontSize = 22.sp,
            color = colors.counterText,
            style = TextStyle(shadow = Shadow(colors.counterText.copy(alpha = if (colors.glow) 0.9f else 0.5f), blurRadius = if (colors.glow) 18f else 6f)),
        )
    }
}

// MARK: 操作パネル

@Composable
private fun Controls(vm: GameViewModel, modifier: Modifier = Modifier) {
    val colors = LocalGameColors.current
    Column(modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        val viewing = vm.isFinished && !vm.showsResult
        if (viewing) {
            // 結果の枠を閉じて盤面を眺めている間。盤面が動かないよう、高さは切り替えボタンと同じにする
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                PanelButton("結果を表示", Modifier.weight(1f), wide = true) { vm.showsResult = true }
                PanelButton("もう一度", Modifier.weight(1f), prominent = true, wide = true, onClick = vm::newGame)
            }
        } else {
            ThemedSegments(
                options = listOf(false to "👆 開く", true to "🚩 旗を立てる"),
                selected = vm.flagMode,
                onSelect = { vm.flagMode = it },
            )
        }
        Text(
            when {
                viewing -> "二本指で拡大・縮小 / 一本指で移動"
                vm.flagMode -> "タップで旗 / 長押しで開く"
                else -> "タップで開く / 長押しで旗"
            },
            fontSize = 13.sp,
            color = colors.secondaryText,
        )
    }
}

/**
 * テーマに合わせた切り替えボタン。
 * モダン:選ばれている側だけ光る / レトロ:どれも出っ張ったボタンで、選ばれている側がへこむ
 */
@Composable
internal fun <T> ThemedSegments(options: List<Pair<T, String>>, selected: T, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalGameColors.current
    Row(
        modifier
            .fillMaxWidth()
            .themedPanel(colors, fill = colors.segmentTrack, sunken = true)
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        options.forEach { (value, label) ->
            val isSelected = value == selected
            val cell = Modifier.weight(1f)
            val decorated = if (isSelected || colors.isBeveled) {
                cell.themedPanel(
                    colors,
                    fill = if (isSelected) colors.segmentSelected else colors.surface,
                    cornerRadius = 8.dp,
                    sunken = isSelected,
                )
            } else {
                cell
            }
            Box(
                decorated
                    .selectable(selected = isSelected, role = Role.Tab) { onSelect(value) }
                    .padding(vertical = 8.dp),
                contentAlignment = Alignment.Center,
            ) {
                val textColor = if (isSelected && colors.glow) colors.accent else colors.text
                Text(
                    label,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 15.sp,
                    color = textColor,
                    style = if (isSelected) neonStyle(colors, colors.accent, 10f) else TextStyle.Default,
                )
            }
        }
    }
}

/** テーマに合わせた押しボタン。prominent は目立たせる側、wide は操作パネル用の横長 */
@Composable
private fun PanelButton(
    label: String,
    modifier: Modifier = Modifier,
    prominent: Boolean = false,
    wide: Boolean = false,
    onClick: () -> Unit,
) {
    val colors = LocalGameColors.current
    Box(
        modifier
            .themedPanel(colors, fill = if (prominent) colors.accent else colors.surface, cornerRadius = if (wide) 10.dp else 12.dp)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = if (wide) 0.dp else 18.dp, vertical = if (wide) 11.dp else 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label,
            color = if (prominent) colors.onAccent else colors.text,
            fontWeight = if (wide) FontWeight.SemiBold else FontWeight.Bold,
            fontSize = if (wide) 15.sp else 16.sp,
            style = TextStyle.Default, // 行の高さを切り替えボタンの文字とそろえる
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
    val titleColor = if (won) colors.accent else colors.exploded

    Column(
        Modifier
            .padding(24.dp)
            .shadow(12.dp, if (colors.isBeveled) RectangleShape else MaterialTheme.shapes.large)
            .themedPanel(colors, cornerRadius = 20.dp)
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(
            if (won) "クリア!" else "ゲームオーバー",
            fontSize = 28.sp,
            fontWeight = FontWeight.Bold,
            color = titleColor,
            style = neonStyle(colors, titleColor, 24f),
        )
        if (won) {
            Text("タイム: ${vm.elapsed} 秒", color = colors.text)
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
                    SelectionContainer { Text(code, fontFamily = FontFamily.Monospace, fontSize = 13.sp, color = colors.text) }
                }
                TextButton(onClick = {
                    clipboard.setText(AnnotatedString(code))
                    copied = true
                }) { Text(if (copied) "✓ コピー済み" else "コピー", color = colors.accent) }
            }
        }
        Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            PanelButton("盤面を見る") { vm.showsResult = false }
            PanelButton("もう一度", prominent = true, onClick = vm::newGame)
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
