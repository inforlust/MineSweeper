import SwiftUI

struct ContentView: View {
    @StateObject private var game = GameModel()
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Picker("難易度", selection: $game.difficulty) {
                    ForEach(Difficulty.allCases) { d in
                        Text(d.label).tag(d)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.title3)
                }
                .accessibilityLabel("設定")
            }
            .padding(.horizontal)

            HeaderView(game: game)
                .padding(.horizontal)

            BoardView(game: game)

            ControlsView(game: game)
                .padding(.horizontal)
        }
        .padding(.vertical)
        .background(Color(.systemGroupedBackground))
        .overlay {
            if game.status == .won || game.status == .lost {
                ResultBanner(game: game)
            }
        }
        .animation(.easeOut(duration: 0.25), value: game.status)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.medium])
        }
    }
}

// MARK: - 設定(タッチ感度)

enum TouchSettings {
    static let longPressKey = "longPressDuration"
    static let defaultLongPress = 0.3
    static let range: ClosedRange<Double> = 0.15...1.0
}

struct SettingsView: View {
    @AppStorage(TouchSettings.longPressKey) private var longPressDuration = TouchSettings.defaultLongPress
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("長押しの長さ")
                            Spacer()
                            Text(String(format: "%.2f 秒", longPressDuration))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $longPressDuration, in: TouchSettings.range, step: 0.05) {
                            Text("長押しの長さ")
                        } minimumValueLabel: {
                            Text("敏感").font(.caption)
                        } maximumValueLabel: {
                            Text("ゆっくり").font(.caption)
                        }
                    }
                } header: {
                    Text("タッチ感度")
                } footer: {
                    Text("短くすると素早く旗(旗モードでは開く)の操作になりますが、タップのつもりが長押しと判定されやすくなります。")
                }

                Section {
                    Button("初期値に戻す") {
                        longPressDuration = TouchSettings.defaultLongPress
                    }
                    .disabled(abs(longPressDuration - TouchSettings.defaultLongPress) < 0.001)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }
}

// MARK: - ヘッダー(残り地雷・顔ボタン・タイマー)

struct HeaderView: View {
    @ObservedObject var game: GameModel

    var body: some View {
        HStack {
            Counter(systemImage: "flag.fill", value: game.board.remainingMines, tint: .red)
            Spacer()
            Button(action: game.newGame) {
                Text(face)
                    .font(.system(size: 34))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
            }
            .accessibilityLabel("新しいゲーム")
            Spacer()
            Counter(systemImage: "timer", value: game.elapsed, tint: .blue)
        }
    }

    private var face: String {
        switch game.status {
        case .won: return "😎"
        case .lost: return "😵"
        default: return "🙂"
        }
    }
}

struct Counter: View {
    let systemImage: String
    let value: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(tint)
            Text(String(format: "%03d", max(min(value, 999), -99)))
                .font(.system(.title2, design: .monospaced).weight(.bold))
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemGroupedBackground)))
    }
}

// MARK: - 盤面

struct BoardView: View {
    @ObservedObject var game: GameModel
    @AppStorage(TouchSettings.longPressKey) private var longPressDuration = TouchSettings.defaultLongPress
    private let spacing: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let board = game.board
            let size = cellSize(width: geo.size.width - 16, columns: board.columns)
            let gridHeight = CGFloat(board.rows) * (size + spacing)

            ScrollView(.vertical, showsIndicators: gridHeight > geo.size.height) {
                VStack(spacing: spacing) {
                    ForEach(0..<board.rows, id: \.self) { r in
                        HStack(spacing: spacing) {
                            ForEach(0..<board.columns, id: \.self) { c in
                                let index = r * board.columns + c
                                CellView(cell: board.cells[index],
                                         exploded: board.explodedIndex == index,
                                         gameOver: board.status == .lost,
                                         size: size)
                                    .gesture(
                                        LongPressGesture(minimumDuration: longPressDuration)
                                            .onEnded { _ in game.longPress(index) }
                                            .exclusively(before: TapGesture().onEnded { game.tap(index) })
                                    )
                            }
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity)
            }
            .scrollDisabled(gridHeight <= geo.size.height)
        }
    }

    private func cellSize(width: CGFloat, columns: Int) -> CGFloat {
        let fit = (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        return min(fit, 40)
    }
}

struct CellView: View {
    let cell: Cell
    let exploded: Bool
    let gameOver: Bool
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.18)
                .fill(background)
            content
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .accessibilityLabel(accessibilityText)
    }

    private var background: Color {
        switch cell.state {
        case .hidden, .flagged:
            return Color(red: 0.36, green: 0.55, blue: 0.86)
        case .revealed:
            if exploded { return .red }
            return Color(.secondarySystemGroupedBackground)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch cell.state {
        case .hidden:
            EmptyView()
        case .flagged:
            if gameOver && !cell.isMine {
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.55, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: "flag.fill")
                    .font(.system(size: size * 0.5))
                    .foregroundStyle(.orange)
            }
        case .revealed:
            if cell.isMine {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: size * 0.55))
                    .foregroundStyle(exploded ? .white : .primary)
            } else if cell.adjacentMines > 0 {
                Text("\(cell.adjacentMines)")
                    .font(.system(size: size * 0.6, weight: .heavy, design: .rounded))
                    .foregroundStyle(numberColor(cell.adjacentMines))
            }
        }
    }

    private func numberColor(_ n: Int) -> Color {
        switch n {
        case 1: return .blue
        case 2: return .green
        case 3: return .red
        case 4: return .purple
        case 5: return .brown
        case 6: return .teal
        case 7: return .pink
        default: return .gray
        }
    }

    private var accessibilityText: String {
        switch cell.state {
        case .hidden: return "未開封"
        case .flagged: return "旗"
        case .revealed: return cell.isMine ? "地雷" : "\(cell.adjacentMines)"
        }
    }
}

// MARK: - 操作パネル

struct ControlsView: View {
    @ObservedObject var game: GameModel

    var body: some View {
        VStack(spacing: 8) {
            Picker("操作", selection: $game.flagMode) {
                Text("👆 開く").tag(false)
                Text("🚩 旗を立てる").tag(true)
            }
            .pickerStyle(.segmented)

            Text(game.flagMode ? "タップで旗 / 長押しで開く" : "タップで開く / 長押しで旗")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - 結果表示

struct ResultBanner: View {
    @ObservedObject var game: GameModel

    var body: some View {
        VStack(spacing: 10) {
            Text(game.status == .won ? "クリア!" : "ゲームオーバー")
                .font(.title.bold())
            if game.status == .won {
                Text("タイム: \(game.elapsed) 秒")
                if game.isNewRecord {
                    Text("🏆 ベスト記録更新!").foregroundStyle(.orange).bold()
                }
            }
            if let best = game.bestTime(for: game.difficulty) {
                Text("\(game.difficulty.label)のベスト: \(best) 秒")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button("もう一度", action: game.newGame)
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .shadow(radius: 10)
        .transition(.scale.combined(with: .opacity))
    }
}

#Preview {
    ContentView()
}
