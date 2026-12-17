import Foundation

/// 地雷の配置に使う乱数生成器:xoshiro256**(Blackman & Vigna, 2018)
///
/// - 64 ビットの数を 4 つ持つ状態から、とても速く質の高い乱数を作る比較的新しい方式
/// - 周期は 2^256 − 1(事実上くり返さない)
/// - 「シード」(64 ビットの数 1 つ)が同じなら、同じ乱数の列になる。
///   シードは端末の安全な乱数源から毎回新しく取るので、盤面は毎回変わる
/// - 暗号用ではない(ゲームの盤面づくりには十分)
struct Xoshiro256StarStar: RandomNumberGenerator {
    private var s0, s1, s2, s3: UInt64

    init(seed: UInt64) {
        // シード 1 つから 4 つの状態を作る(作者推奨の SplitMix64 を使う。全部 0 になることもない)
        var mixer = SplitMix64(state: seed)
        s0 = mixer.next()
        s1 = mixer.next()
        s2 = mixer.next()
        s3 = mixer.next()
    }

    @inline(__always)
    private static func rotateLeft(_ x: UInt64, _ k: UInt64) -> UInt64 {
        (x << k) | (x >> (64 - k))
    }

    mutating func next() -> UInt64 {
        let result = Self.rotateLeft(s1 &* 5, 7) &* 9
        let t = s1 << 17
        s2 ^= s0
        s3 ^= s1
        s1 ^= s2
        s0 ^= s3
        s2 ^= t
        s3 = Self.rotateLeft(s3, 45)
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

// MARK: - どの端末・どの iOS でも同じ結果になる混ぜ方

extension Xoshiro256StarStar {
    /// 0 ..< bound の整数を偏りなく返す(はみ出す端の値は捨てて引き直す)
    mutating func nextInt(below bound: Int) -> Int {
        precondition(bound > 0)
        let n = UInt64(bound)
        let threshold = (0 &- n) % n
        while true {
            let r = next()
            if r >= threshold { return Int(r % n) }
        }
    }
}

extension Array {
    /// Fisher–Yates 法で混ぜる。標準の shuffled() は中身が将来変わるかもしれないので、
    /// 盤面コードで同じ配置を再現できるよう、手順を固定した自前の版を使う
    mutating func reproducibleShuffle(using generator: inout Xoshiro256StarStar) {
        guard count > 1 else { return }
        for i in stride(from: count - 1, to: 0, by: -1) {
            swapAt(i, generator.nextInt(below: i + 1))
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
