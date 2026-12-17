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
struct Board {
    let rows: Int
    let columns: Int
    let mineCount: Int
    private(set) var cells: [Cell]
    private(set) var status: GameStatus = .ready
    private(set) var explodedIndex: Int?

    init(rows: Int, columns: Int, mines: Int) {
        self.rows = rows
        self.columns = columns
        self.mineCount = min(mines, rows * columns - 1)
        self.cells = (0..<(rows * columns)).map { Cell(id: $0) }
    }

    var flagCount: Int { cells.filter { $0.state == .flagged }.count }
    var remainingMines: Int { mineCount - flagCount }

    func neighbors(of index: Int) -> [Int] {
        let r = index / columns, c = index % columns
        var result: [Int] = []
        for dr in -1...1 {
            for dc in -1...1 where !(dr == 0 && dc == 0) {
                let nr = r + dr, nc = c + dc
                if nr >= 0, nr < rows, nc >= 0, nc < columns {
                    result.append(nr * columns + nc)
                }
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
        let candidates = cells.indices.filter { !excluded.contains($0) }.shuffled()
        for i in candidates.prefix(mineCount) {
            cells[i].isMine = true
        }
        for i in cells.indices {
            cells[i].adjacentMines = neighbors(of: i).filter { cells[$0].isMine }.count
        }
    }

    /// マスを開く。戻り値は状態が変わったかどうか
    @discardableResult
    mutating func reveal(_ index: Int) -> Bool {
        guard status == .ready || status == .playing else { return false }
        if status == .ready {
            placeMines(avoiding: index)
            status = .playing
        }
        let cell = cells[index]
        switch cell.state {
        case .flagged:
            return false
        case .revealed:
            return chord(index)
        case .hidden:
            if cell.isMine {
                explode(at: index)
                return true
            }
            floodReveal(from: index)
            checkWin()
            return true
        }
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
            if cells[i].adjacentMines == 0 {
                stack.append(contentsOf: neighbors(of: i).filter { cells[$0].state == .hidden })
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
        let allSafeRevealed = cells.allSatisfy { $0.isMine || $0.state == .revealed }
        if allSafeRevealed {
            status = .won
            for i in cells.indices where cells[i].isMine {
                cells[i].state = .flagged
            }
        }
    }

    /// 旗の付け外し
    @discardableResult
    mutating func toggleFlag(_ index: Int) -> Bool {
        guard status == .ready || status == .playing else { return false }
        switch cells[index].state {
        case .hidden: cells[index].state = .flagged
        case .flagged: cells[index].state = .hidden
        case .revealed: return false
        }
        return true
    }
}
