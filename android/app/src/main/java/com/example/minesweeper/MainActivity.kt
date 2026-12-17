package com.example.minesweeper

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.lifecycle.viewmodel.compose.viewModel
import com.example.minesweeper.ui.GameScreen
import com.example.minesweeper.ui.MinesweeperTheme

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
