package io.github.inforlust.minesweeper.game

import java.security.SecureRandom

// iPhone 版(Random.swift)と同じ手順。同じ盤面コードなら、iPhone と Android で同じ地雷の配置になる。

/**
 * 地雷の配置に使う乱数生成器:xoshiro512**(Blackman & Vigna, 2018)
 *
 * - 64 ビットの数を 8 つ(合計 512 ビット)持つ状態から、速く質の高い 64 ビット乱数を作る
 * - 周期は 2^512 − 1、7 次元まで均等に分布する
 * - シード(64 ビットの数 1 つ)が同じなら、同じ乱数の列になる
 * - 暗号用ではない(ゲームの盤面づくりには十分)
 *
 * Kotlin の Long は符号付きだが、足し算・掛け算・ビット演算の結果のビットは符号なしと同じになる。
 */
class Xoshiro512StarStar private constructor(private val s: LongArray) {

    /** シード 1 つから 8 つの状態を作る(作者推奨の SplitMix64 を使う。全部 0 になることもない) */
    constructor(seed: ULong) : this(SplitMix64(seed.toLong()).let { mixer -> LongArray(8) { mixer.next() } })

    companion object {
        /** 8 つの状態をそのまま与える(動作確認用。全部 0 は不可) */
        fun fromState(state: LongArray): Xoshiro512StarStar {
            require(state.size == 8 && state.any { it != 0L })
            return Xoshiro512StarStar(state.copyOf())
        }
    }

    fun next(): ULong {
        val result = (s[1] * 5).rotateLeft(7) * 9
        val t = s[1] shl 11
        s[2] = s[2] xor s[0]
        s[5] = s[5] xor s[1]
        s[1] = s[1] xor s[2]
        s[7] = s[7] xor s[3]
        s[3] = s[3] xor s[4]
        s[4] = s[4] xor s[5]
        s[0] = s[0] xor s[6]
        s[6] = s[6] xor s[7]
        s[6] = s[6] xor t
        s[7] = s[7].rotateLeft(21)
        return result.toULong()
    }

    /**
     * 上限 top, top−1, …, top−count+1 の乱数を、1 回の 64 ビット乱数からまとめて作る
     * (Brackett-Rozinsky & Lemire, 2024。Lemire, 2019 の「ほぼ割り算なし」の発展形)。
     * product は上限の積(2^64 以下であること)
     */
    fun boundedDescendingBatch(top: Int, count: Int, product: ULong, results: IntArray) {
        var leftover = drawBatch(top, count, results)
        if (leftover < product) {
            // 2^64 を product で割ったあまり。これより小さい leftover は偏りの元なので引き直す
            val threshold = (0uL - product) % product
            while (leftover < threshold) {
                leftover = drawBatch(top, count, results)
            }
        }
    }

    private fun drawBatch(top: Int, count: Int, results: IntArray): ULong {
        var r = next()
        for (t in 0 until count) {
            val bound = (top - t).toULong()
            results[t] = multiplyHigh(r, bound).toInt()
            r *= bound // 下位 64 ビット(あふれた分は自然に捨てられる)
        }
        return r
    }
}

/** シードを広げるための SplitMix64(Steele, Lea & Flood, 2014) */
class SplitMix64(private var state: Long) {
    fun next(): Long {
        state += -0x61c8864680b583ebL // 0x9E3779B97F4A7C15
        var z = state
        z = (z xor (z ushr 30)) * -0x40a7b892e31b1a47L // 0xBF58476D1CE4E5B9
        z = (z xor (z ushr 27)) * -0x6b2fb644ecceee15L // 0x94D049BB133111EB
        return z xor (z ushr 31)
    }
}

/** 64 ビット × 64 ビットの 128 ビット積の上位 64 ビット(符号なし) */
internal fun multiplyHigh(a: ULong, b: ULong): ULong {
    val mask = 0xFFFF_FFFFuL
    val aLo = a and mask
    val aHi = a shr 32
    val bLo = b and mask
    val bHi = b shr 32
    val lowLow = aLo * bLo
    val hiLow = aHi * bLo
    val lowHi = aLo * bHi
    val hiHi = aHi * bHi
    val cross = (lowLow shr 32) + (hiLow and mask) + lowHi
    return hiHi + (hiLow shr 32) + (cross shr 32)
}

/** まとめる乱数の上限の積の上限。2^48 にしておくと、引き直しになる確率は 6.5 万回に 1 回未満 */
private const val BATCH_PRODUCT_LIMIT: ULong = 0x1_0000_0000_0000uL // 2^48

/**
 * 前から k 個だけ、偏りなくランダムに選んで並べる(残りの並びは問わない)。
 * Fisher–Yates 法の枠組みで、乱数はバッチでまとめて作る。
 */
fun IntArray.batchedPartialShuffle(first: Int, generator: Xoshiro512StarStar) {
    val n = size
    val k = minOf(first, n - 1)
    if (k <= 0) return
    val results = IntArray(64)
    var i = 0
    while (i < k) {
        // 上限 n−i, n−i−1, … を、積が限度を超えない数だけまとめる
        var product = 1uL
        var batch = 0
        while (i + batch < k) {
            val bound = (n - i - batch).toULong()
            if (product > BATCH_PRODUCT_LIMIT / bound) break // 掛けると限度を超える
            product *= bound
            batch++
        }
        if (batch == 0) {
            batch = 1
            product = (n - i).toULong()
        }
        generator.boundedDescendingBatch(n - i, batch, product, results)
        for (t in 0 until batch) {
            val a = i + t
            val b = a + results[t]
            val tmp = this[a]; this[a] = this[b]; this[b] = tmp
        }
        i += batch
    }
}

/** 新しいゲーム用のシード(端末の安全な乱数源から取る) */
fun freshSeed(): ULong = SecureRandom().nextLong().toULong()

/** 表示用:16 桁の 16 進数を 4 桁ずつ区切る(例:1A2B-3C4D-5E6F-7081) */
fun ULong.seedText(): String =
    toString(16).uppercase().padStart(16, '0').chunked(4).joinToString("-")
