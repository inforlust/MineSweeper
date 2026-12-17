import SwiftUI
import UIKit

@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var board: Board
    @Published private(set) var elapsed = 0
    @Published private(set) var isNewRecord = false
    @Published var flagMode = false
    @Published var difficulty: Difficulty {
        didSet {
            UserDefaults.standard.set(difficulty.rawValue, forKey: "difficulty")
            newGame()
        }
    }

    private var timerTask: Task<Void, Never>?

    init() {
        let saved = UserDefaults.standard.string(forKey: "difficulty")
        let diff = saved.flatMap(Difficulty.init(rawValue:)) ?? .beginner
        difficulty = diff
        board = Board(rows: diff.rows, columns: diff.columns, mines: diff.mines)
    }

    var status: GameStatus { board.status }

    func bestTime(for difficulty: Difficulty) -> Int? {
        let value = UserDefaults.standard.integer(forKey: "best_\(difficulty.rawValue)")
        return value > 0 ? value : nil
    }

    func newGame() {
        stopTimer()
        elapsed = 0
        isNewRecord = false
        flagMode = false
        board = Board(rows: difficulty.rows, columns: difficulty.columns, mines: difficulty.mines)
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
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func flag(_ index: Int) {
        guard board.toggleFlag(index) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func handleStatusChange() {
        switch board.status {
        case .won:
            stopTimer()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            let key = "best_\(difficulty.rawValue)"
            let best = UserDefaults.standard.integer(forKey: key)
            if best == 0 || elapsed < best {
                UserDefaults.standard.set(max(elapsed, 1), forKey: key)
                isNewRecord = true
            }
        case .lost:
            stopTimer()
            UINotificationFeedbackGenerator().notificationOccurred(.error)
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
                if self.elapsed < 999 { self.elapsed += 1 }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }
}
