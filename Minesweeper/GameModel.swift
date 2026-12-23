import SwiftUI
import UIKit

@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var board: Board
    @Published private(set) var elapsed = 0
    @Published private(set) var isNewRecord = false
    @Published var flagMode = false
    /// 終わったあと、結果の枠を出しているか(false の間は枠を閉じて盤面を眺められる)
    @Published var showsResult = true
    /// 盤面コードから再現したゲームか(配置が分かっているので、ベスト記録には数えない)
    @Published private(set) var isReplay = false
    @Published var difficulty: Difficulty {
        didSet {
            UserDefaults.standard.set(difficulty.rawValue, forKey: "difficulty")
            newGame()
        }
    }

    private var timerTask: Task<Void, Never>?

    init() {
        let saved = UserDefaults.standard.string(forKey: "difficulty")
        let diff = saved.flatMap(Difficulty.init(rawValue:)) ?? .veryEasy
        difficulty = diff
        board = Board(rows: diff.rows, columns: diff.columns, mines: diff.mines)
    }

    var status: GameStatus { board.status }
    var isFinished: Bool { status == .won || status == .lost }

    func bestTime(for difficulty: Difficulty) -> Int? {
        let value = UserDefaults.standard.integer(forKey: "best_\(difficulty.rawValue)")
        return value > 0 ? value : nil
    }

    func newGame() {
        startBoard(seed: .freshSeed())
    }

    private func startBoard(seed: UInt64) {
        stopTimer()
        elapsed = 0
        isNewRecord = false
        isReplay = false
        flagMode = false
        showsResult = true
        board = Board(rows: difficulty.rows, columns: difficulty.columns, mines: difficulty.mines, seed: seed)
    }

    /// 今のゲームの盤面コード(最初のマスを開いたあとだけ)
    var boardCode: String? {
        guard let first = board.firstIndex else { return nil }
        return BoardCode(difficulty: difficulty, seed: board.seed, firstIndex: first).text
    }

    /// 盤面コードの配置で遊ぶ。最初のマスが入っていれば、そこを自動で開いて同じ盤面にする。
    /// 読み取れない・盤面の外のマスを指しているときは false
    func play(code: BoardCode) -> Bool {
        let target = code.difficulty ?? difficulty
        var firstIndex: Int?
        if let row = code.firstRow, let column = code.firstColumn {
            guard row < target.rows, column < target.columns else { return false }
            firstIndex = row * target.columns + column
        }
        if difficulty != target {
            difficulty = target
        }
        startBoard(seed: code.seed)
        isReplay = true
        if let firstIndex {
            open(firstIndex)
        }
        return true
    }

    /// 通常タップ:旗モードなら旗、そうでなければ開く
    func tap(_ index: Int) {
        if flagMode && board.cells[index].state != .revealed {
            flag(index)
        } else {
            open(index)
        }
    }

    /// 長押し:旗モードと逆の操作
    func longPress(_ index: Int) {
        if flagMode {
            open(index)
        } else {
            flag(index)
        }
    }

    private func open(_ index: Int) {
        let before = board.status
        guard board.reveal(index) else { return }
        if before == .ready && board.status == .playing { startTimer() }
        handleStatusChange()
        if board.status == .playing {
            Haptics.open()
        }
    }

    private func flag(_ index: Int) {
        guard board.toggleFlag(index) else { return }
        Haptics.flag()
    }

    private func handleStatusChange() {
        switch board.status {
        case .won:
            stopTimer()
            Haptics.result(won: true)
            let key = "best_\(difficulty.rawValue)"
            let best = UserDefaults.standard.integer(forKey: key)
            if !isReplay && (best == 0 || elapsed < best) {
                UserDefaults.standard.set(max(elapsed, 1), forKey: key)
                isNewRecord = true
            }
        case .lost:
            stopTimer()
            Haptics.result(won: false)
        default:
            break
        }
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                if self.elapsed < 99_999 { self.elapsed += 1 }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }
}
