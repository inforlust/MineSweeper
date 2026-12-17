import Foundation

/// 難易度(縦画面に合わせ、横長の盤面は「列 < 行」で持つ)
enum Difficulty: String, CaseIterable, Identifiable {
    case veryEasy, easy, standard, hard, ultra

    var id: String { rawValue }

    var label: String {
        switch self {
        case .veryEasy: return "Very Easy"
        case .easy: return "Easy"
        case .standard: return "Standard"
        case .hard: return "Hard"
        case .ultra: return "Ultra"
        }
    }

    /// 盤面コードで使う短い記号
    var code: String {
        switch self {
        case .veryEasy: return "VE"
        case .easy: return "E"
        case .standard: return "S"
        case .hard: return "H"
        case .ultra: return "U"
        }
    }

    /// 例:「16×30・地雷99」
    var detail: String { "\(columns)×\(rows)・地雷\(mines)" }

    var columns: Int {
        switch self {
        case .veryEasy: return 9
        case .easy: return 16
        case .standard: return 16
        case .hard: return 32
        case .ultra: return 64
        }
    }

    var rows: Int {
        switch self {
        case .veryEasy: return 9
        case .easy: return 16
        case .standard: return 30
        case .hard: return 32
        case .ultra: return 64
        }
    }

    var mines: Int {
        switch self {
        case .veryEasy: return 10
        case .easy: return 40
        case .standard: return 99
        case .hard: return 199
        case .ultra: return 799
        }
    }
}

enum CellState: Equatable {
    case hidden, flagged, revealed
}

struct Cell: Identifiable, Equatable {
    let id: Int
    var isMine = false
    var adjacentMines = 0
    var state: CellState = .hidden
}

enum GameStatus: Equatable {
    case ready, playing, won, lost
}

/// UI に依存しないゲームロジック
/// 旗の数・開いたマスの数は毎回数え直さず、カウンタで持つ(大きい盤面でも軽くするため)
struct Board {
    /// ゲームごとに変わる ID。新しいゲームになったことを画面側が見分けるのに使う
    let gameID = UUID()
    let rows: Int
    let columns: Int
    let mineCount: Int
    private(set) var cells: [Cell]
    private(set) var status: GameStatus = .ready
    private(set) var explodedIndex: Int?
    private(set) var flagCount = 0
    private(set) var revealedCount = 0
    /// 盤面が変わるたびに増える。画面側はこれが変わったときだけ描き直す
    private(set) var version = 0
    /// 最初に開いたマス(地雷の配置はシードとこのマスで決まる)
    private(set) var firstIndex: Int?

    /// 地雷の配置を決める乱数のシード(同じシード・同じ最初のマスなら同じ盤面になる)
    let seed: UInt64

    init(rows: Int, columns: Int, mines: Int, seed: UInt64 = .freshSeed()) {
        self.seed = seed
        self.rows = rows
        self.columns = columns
        self.mineCount = min(mines, rows * columns - 1)
        self.cells = (0..<(rows * columns)).map { Cell(id: $0) }
    }

    var remainingMines: Int { mineCount - flagCount }
    private var safeCellCount: Int { cells.count - mineCount }

    func neighbors(of index: Int) -> [Int] {
        let r = index / columns, c = index % columns
        var result: [Int] = []
        result.reserveCapacity(8)
        for nr in max(r - 1, 0)...min(r + 1, rows - 1) {
            for nc in max(c - 1, 0)...min(c + 1, columns - 1) where !(nr == r && nc == c) {
                result.append(nr * columns + nc)
            }
        }
        return result
    }

    /// 最初のタップ位置とその周囲には地雷を置かない
    private mutating func placeMines(avoiding index: Int) {
        var excluded = Set(neighbors(of: index) + [index])
        if cells.count - excluded.count < mineCount {
            excluded = [index] // 盤面が狭すぎる場合はタップ位置のみ除外
        }
        var generator = Xoshiro256StarStar(seed: seed)
        var candidates = cells.indices.filter { !excluded.contains($0) }
        candidates.batchedPartialShuffle(first: mineCount, using: &generator)
        for i in candidates.prefix(mineCount) {
            cells[i].isMine = true
            for n in neighbors(of: i) {
                cells[n].adjacentMines += 1
            }
        }
    }

    /// マスを開く。戻り値は状態が変わったかどうか
    @discardableResult
    mutating func reveal(_ index: Int) -> Bool {
        guard status == .ready || status == .playing else { return false }
        if status == .ready {
            firstIndex = index
            placeMines(avoiding: index)
            status = .playing
        }
        let changed: Bool
        let cell = cells[index]
        switch cell.state {
        case .flagged:
            changed = false
        case .revealed:
            changed = chord(index)
        case .hidden:
            if cell.isMine {
                explode(at: index)
            } else {
                floodReveal(from: index)
                checkWin()
            }
            changed = true
        }
        if changed { version += 1 }
        return changed
    }

    /// 数字マスをタップしたとき、周囲の旗の数が数字以上なら、旗のないマスを一括で開く
    /// (旗が多すぎる=どこかの旗が間違っている場合、地雷を開いてしまうことがある)
    private mutating func chord(_ index: Int) -> Bool {
        let cell = cells[index]
        guard cell.adjacentMines > 0 else { return false }
        let around = neighbors(of: index)
        let flags = around.filter { cells[$0].state == .flagged }.count
        guard flags >= cell.adjacentMines else { return false }
        var changed = false
        for n in around where cells[n].state == .hidden {
            if cells[n].isMine {
                explode(at: n)
                return true
            }
            floodReveal(from: n)
            changed = true
        }
        if changed { checkWin() }
        return changed
    }

    private mutating func floodReveal(from start: Int) {
        var stack = [start]
        while let i = stack.popLast() {
            guard cells[i].state == .hidden, !cells[i].isMine else { continue }
            cells[i].state = .revealed
            revealedCount += 1
            if cells[i].adjacentMines == 0 {
                for n in neighbors(of: i) where cells[n].state == .hidden {
                    stack.append(n)
                }
            }
        }
    }

    private mutating func explode(at index: Int) {
        explodedIndex = index
        status = .lost
        for i in cells.indices where cells[i].isMine && cells[i].state != .flagged {
            cells[i].state = .revealed
        }
    }

    private mutating func checkWin() {
        guard revealedCount == safeCellCount else { return }
        status = .won
        for i in cells.indices where cells[i].isMine && cells[i].state != .flagged {
            cells[i].state = .flagged
            flagCount += 1
        }
    }

    /// 旗の付け外し
    @discardableResult
    mutating func toggleFlag(_ index: Int) -> Bool {
        guard status == .ready || status == .playing else { return false }
        switch cells[index].state {
        case .hidden:
            cells[index].state = .flagged
            flagCount += 1
        case .flagged:
            cells[index].state = .hidden
            flagCount -= 1
        case .revealed:
            return false
        }
        version += 1
        return true
    }
}
