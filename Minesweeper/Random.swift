import Foundation

/// 地雷の配置に使う乱数生成器:xoshiro512**(Blackman & Vigna, 2018)
///
/// - 64 ビットの数を 8 つ(合計 512 ビット)持つ状態から、速く質の高い 64 ビット乱数を作る
/// - 周期は 2^512 − 1、7 次元まで均等に分布する
/// - 「シード」(64 ビットの数 1 つ)が同じなら、同じ乱数の列になる。
///   シードは端末の安全な乱数源から毎回新しく取るので、盤面は毎回変わる
///   (シードが 64 ビットなので、出てくる盤面の種類は最大 2^64 通り)
/// - 暗号用ではない(ゲームの盤面づくりには十分)
struct Xoshiro512StarStar: RandomNumberGenerator {
    private var s0, s1, s2, s3, s4, s5, s6, s7: UInt64

    init(seed: UInt64) {
        // シード 1 つから 8 つの状態を作る(作者推奨の SplitMix64 を使う。全部 0 になることもない)
        var mixer = SplitMix64(state: seed)
        s0 = mixer.next()
        s1 = mixer.next()
        s2 = mixer.next()
        s3 = mixer.next()
        s4 = mixer.next()
        s5 = mixer.next()
        s6 = mixer.next()
        s7 = mixer.next()
    }

    /// 8 つの状態をそのまま与える(動作確認用。全部 0 は不可)
    init(state: (UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64)) {
        (s0, s1, s2, s3, s4, s5, s6, s7) = state
    }

    @inline(__always)
    private static func rotateLeft(_ x: UInt64, _ k: UInt64) -> UInt64 {
        (x << k) | (x >> (64 - k))
    }

    mutating func next() -> UInt64 {
        let result = Self.rotateLeft(s1 &* 5, 7) &* 9
        let t = s1 << 11
        s2 ^= s0
        s5 ^= s1
        s1 ^= s2
        s7 ^= s3
        s3 ^= s4
        s4 ^= s5
        s0 ^= s6
        s6 ^= s7
        s6 ^= t
        s7 = Self.rotateLeft(s7, 21)
        return result
    }
}

/// シードを広げるための SplitMix64(Steele, Lea & Flood, 2014)
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension UInt64 {
    /// 新しいゲーム用のシード(端末の安全な乱数源から取る)
    static func freshSeed() -> UInt64 {
        var system = SystemRandomNumberGenerator()
        return system.next()
    }

    /// 表示用:16 桁の 16 進数を 4 桁ずつ区切る(例:1A2B-3C4D-5E6F-7081)
    var seedText: String {
        let hex = String(self, radix: 16, uppercase: true)
        let padded = String(repeating: "0", count: 16 - hex.count) + hex
        return stride(from: 0, to: 16, by: 4).map { i in
            let start = padded.index(padded.startIndex, offsetBy: i)
            return String(padded[start..<padded.index(start, offsetBy: 4)])
        }.joined(separator: "-")
    }
}

// MARK: - バッチ乱数による部分シャッフル
//
// 混ぜ方は Fisher–Yates 法(1938/1964)の枠組みのまま、乱数の作り方を新しい方式にしている。
//
// 1. Lemire の「ほぼ割り算なし」の範囲内乱数(2019, ACM TOMACS)
//    64 ビット乱数 r と上限 b の 128 ビット積の上位 64 ビットを答えにする。
//    下位 64 ビットが小さいときだけ偏りを消すための割り算と引き直しをする。
// 2. Brackett-Rozinsky & Lemire の「バッチ乱数」(2024, Software: Practice and Experience)
//    1 のあまり(下位 64 ビット)に次の上限を掛ければ、次の乱数がまた取れる。
//    上限の積が 2^64 以下なら、1 回の 64 ビット乱数から何個もまとめて偏りなく作れる。
// 3. 部分シャッフル
//    地雷を置くマスの数だけ前から決めれば十分なので、残りは混ぜない。
//
// 手順を自前で固定しているので、どの端末・どの iOS でも同じシードなら同じ配置になる。

extension Xoshiro512StarStar {
    /// 上限 top, top−1, …, top−count+1 の乱数を、1 回の 64 ビット乱数からまとめて作る。
    /// product は上限の積(2^64 以下であること)
    mutating func boundedDescendingBatch(top: Int, count: Int, product: UInt64, into results: inout [Int]) {
        var leftover = drawBatch(top: top, count: count, into: &results)
        if leftover < product {
            // 2^64 を product で割ったあまり。これより小さい leftover は偏りの元なので引き直す
            let threshold = (0 &- product) % product
            while leftover < threshold {
                leftover = drawBatch(top: top, count: count, into: &results)
            }
        }
    }

    private mutating func drawBatch(top: Int, count: Int, into results: inout [Int]) -> UInt64 {
        results.removeAll(keepingCapacity: true)
        var r = next()
        for t in 0..<count {
            let (high, low) = r.multipliedFullWidth(by: UInt64(top - t))
            results.append(Int(high))
            r = low
        }
        return r
    }
}

extension Array {
    /// まとめる乱数の上限の積の上限。2^48 にしておくと、引き直しになる確率は 6.5 万回に 1 回未満
    private static var batchProductLimit: UInt64 { 1 << 48 }

    /// 前から k 個だけ、偏りなくランダムに選んで並べる(残りの並びは問わない)
    mutating func batchedPartialShuffle(first k: Int, using generator: inout Xoshiro512StarStar) {
        let n = count
        let k = Swift.min(k, n - 1)
        guard k > 0 else { return }
        var results: [Int] = []
        results.reserveCapacity(16)
        var i = 0
        while i < k {
            // 上限 n−i, n−i−1, … を、積が限度を超えない数だけまとめる
            var product: UInt64 = 1
            var batch = 0
            while i + batch < k {
                let (next, overflow) = product.multipliedReportingOverflow(by: UInt64(n - i - batch))
                if overflow || next > Self.batchProductLimit { break }
                product = next
                batch += 1
            }
            if batch == 0 {
                batch = 1
                product = UInt64(n - i)
            }
            generator.boundedDescendingBatch(top: n - i, count: batch, product: product, into: &results)
            for t in 0..<batch {
                swapAt(i + t, i + t + results[t])
            }
            i += batch
        }
    }
}

// MARK: - 盤面コード

/// 地雷の配置を再現するためのコード。例:S-1A2B-3C4D-5E6F-7081-5.12
/// 「難易度 - シード(16 進 16 桁)- 最初に開いたマス(行.列)」
struct BoardCode {
    var difficulty: Difficulty?
    var seed: UInt64
    /// 最初に開いたマス(0 始まり)。シードだけ入力したときは nil
    var firstRow: Int?
    var firstColumn: Int?

    init(difficulty: Difficulty, seed: UInt64, firstIndex: Int) {
        self.difficulty = difficulty
        self.seed = seed
        self.firstRow = firstIndex / difficulty.columns
        self.firstColumn = firstIndex % difficulty.columns
    }

    /// 入力された文字を読む。区切りの「-」や空白、大文字小文字の違いは気にしない。
    /// シードだけ(例:1A2B3C4D5E6F7081)の入力も受け付ける
    init?(parsing input: String) {
        var text = input.uppercased()
        for (from, to) in [(" ", ""), ("ー", "-"), ("−", "-"), ("‐", "-"), ("・", "-"), ("。", ".")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        var tokens = text.split(separator: "-").map(String.init)
        guard !tokens.isEmpty else { return nil }

        if tokens.count > 1, let difficulty = Difficulty.allCases.first(where: { $0.code == tokens[0] }) {
            self.difficulty = difficulty
            tokens.removeFirst()
        }
        if let last = tokens.last, last.contains(".") {
            let parts = last.split(separator: ".")
            guard parts.count == 2, let row = Int(parts[0]), let column = Int(parts[1]),
                  row >= 1, column >= 1 else { return nil }
            firstRow = row - 1
            firstColumn = column - 1
            tokens.removeLast()
        }
        let hex = tokens.joined()
        guard (1...16).contains(hex.count), let seed = UInt64(hex, radix: 16) else { return nil }
        self.seed = seed
    }

    /// 表示用の文字(難易度と最初のマスが分かっているときだけ)
    var text: String? {
        guard let difficulty, let firstRow, let firstColumn else { return nil }
        return "\(difficulty.code)-\(seed.seedText)-\(firstRow + 1).\(firstColumn + 1)"
    }
}
