package io.github.inforlust.minesweeper

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.lifecycle.viewmodel.compose.viewModel
import io.github.inforlust.minesweeper.ui.GameScreen
import io.github.inforlust.minesweeper.ui.MinesweeperTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        setContent {
            val vm = viewModel<GameViewModel>()
            MinesweeperTheme(vm.settings.theme) {
                GameScreen(vm)
            }
        }
    }
}
