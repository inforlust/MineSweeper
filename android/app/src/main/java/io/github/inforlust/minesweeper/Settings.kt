package io.github.inforlust.minesweeper

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

// MARK: タッチ感度・マスの大きさ・振動(iPhone 版 Settings.swift と同じ選択肢)

object TouchSettings {
    const val DEFAULT_LONG_PRESS = 0.3f
    val RANGE = 0.15f..1.0f
    const val STEP = 0.05f
}

enum class CellSizeOption(val label: String, /** マスの最小サイズ(dp)。0 は画面に合わせる */ val minimumDp: Float) {
    FIT("標準", 0f),
    LARGE("大", 36f),
    EXTRA_LARGE("特大", 46f),
}

enum class HapticLevel(val label: String) {
    OFF("オフ"),
    WEAK("弱"),
    NORMAL("標準"),
    STRONG("強"),
}

/** 見た目のテーマ */
enum class AppTheme(val label: String) {
    MODERN("モダン"),
    RETRO("レトロ"),
}

/** 設定。画面が変化を追えるように Compose の状態として持ち、変わったら端末に保存する */
class AppSettings(private val prefs: SharedPreferences) {
    private var longPressState by mutableFloatStateOf(prefs.getFloat(KEY_LONG_PRESS, TouchSettings.DEFAULT_LONG_PRESS))
    private var cellSizeState by mutableStateOf(
        CellSizeOption.entries.getOrElse(prefs.getInt(KEY_CELL_SIZE, 0)) { CellSizeOption.FIT },
    )
    private var hapticState by mutableStateOf(
        HapticLevel.entries.getOrElse(prefs.getInt(KEY_HAPTIC, HapticLevel.NORMAL.ordinal)) { HapticLevel.NORMAL },
    )

    private var themeState by mutableStateOf(
        AppTheme.entries.getOrElse(prefs.getInt(KEY_THEME, 0)) { AppTheme.MODERN },
    )

    var theme: AppTheme
        get() = themeState
        set(value) {
            themeState = value
            prefs.edit().putInt(KEY_THEME, value.ordinal).apply()
        }

    /** 長押しと判定されるまでの秒数 */
    var longPressSeconds: Float
        get() = longPressState
        set(value) {
            longPressState = value
            prefs.edit().putFloat(KEY_LONG_PRESS, value).apply()
        }

    var cellSize: CellSizeOption
        get() = cellSizeState
        set(value) {
            cellSizeState = value
            prefs.edit().putInt(KEY_CELL_SIZE, value.ordinal).apply()
        }

    var hapticLevel: HapticLevel
        get() = hapticState
        set(value) {
            hapticState = value
            prefs.edit().putInt(KEY_HAPTIC, value.ordinal).apply()
        }

    fun resetAll() {
        longPressSeconds = TouchSettings.DEFAULT_LONG_PRESS
        cellSize = CellSizeOption.FIT
        hapticLevel = HapticLevel.NORMAL
        theme = AppTheme.MODERN
    }

    private companion object {
        const val KEY_LONG_PRESS = "longPressDuration"
        const val KEY_CELL_SIZE = "cellSize"
        const val KEY_HAPTIC = "hapticLevel"
        const val KEY_THEME = "appTheme"
    }
}

/** 振動。強さは設定の「振動」に合わせる */
class Haptics(context: Context, private val level: () -> HapticLevel) {
    private val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Vibrator::class.java)
        }

    /** マスを開いたとき */
    fun open() = when (level()) {
        HapticLevel.OFF -> Unit
        HapticLevel.WEAK -> oneShot(6, 50)
        HapticLevel.NORMAL -> predefined(VibrationEffect.EFFECT_TICK, 10, 120)
        HapticLevel.STRONG -> predefined(VibrationEffect.EFFECT_CLICK, 20, 255)
    }

    /** 旗を立てた/外したとき */
    fun flag() = when (level()) {
        HapticLevel.OFF -> Unit
        HapticLevel.WEAK -> predefined(VibrationEffect.EFFECT_TICK, 10, 90)
        HapticLevel.NORMAL -> predefined(VibrationEffect.EFFECT_CLICK, 18, 180)
        HapticLevel.STRONG -> predefined(VibrationEffect.EFFECT_HEAVY_CLICK, 30, 255)
    }

    /** 拡大縮小が 100% で止まったとき */
    fun snap() {
        if (level() != HapticLevel.OFF) predefined(VibrationEffect.EFFECT_TICK, 8, 100)
    }

    /** クリア/ゲームオーバー */
    fun result(won: Boolean) {
        val strong = when (level()) {
            HapticLevel.OFF -> return
            HapticLevel.STRONG -> true
            else -> false
        }
        val amplitude = if (strong) 255 else 160
        val timings = if (won) longArrayOf(0, 30, 80, 30) else longArrayOf(0, 60, 60, 120)
        val amplitudes = intArrayOf(0, amplitude, 0, amplitude)
        vibrate(VibrationEffect.createWaveform(timings, amplitudes, -1))
    }

    /** 設定画面で選んだ強さを試しに鳴らす */
    fun preview() = flag()

    private fun predefined(effect: Int, fallbackMillis: Long, fallbackAmplitude: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            vibrate(VibrationEffect.createPredefined(effect))
        } else {
            oneShot(fallbackMillis, fallbackAmplitude)
        }
    }

    private fun oneShot(millis: Long, amplitude: Int) {
        val amp = if (vibrator?.hasAmplitudeControl() == true) amplitude else VibrationEffect.DEFAULT_AMPLITUDE
        vibrate(VibrationEffect.createOneShot(millis, amp))
    }

    private fun vibrate(effect: VibrationEffect) {
        val v = vibrator ?: return
        if (v.hasVibrator()) v.vibrate(effect)
    }
}
