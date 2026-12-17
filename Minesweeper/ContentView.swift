import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var game = GameModel()
    @State private var showSettings = false
    @State private var showCodeInput = false
    @State private var codeInput = ""
    @State private var codeError = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                // 5段階あるので、横に並べず一覧から選ぶ形にする
                Menu {
                    Picker("難易度", selection: $game.difficulty) {
                        ForEach(Difficulty.allCases) { d in
                            Text("\(d.label)(\(d.detail))").tag(d)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(game.difficulty.label).font(.headline)
                        Text(game.difficulty.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemGroupedBackground)))
                }
                .accessibilityLabel("難易度: \(game.difficulty.label)")

                Spacer()

                Button {
                    codeInput = ""
                    showCodeInput = true
                } label: {
                    Image(systemName: "number.square")
                        .font(.title3)
                }
                .accessibilityLabel("盤面コードを入力")

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.title3)
                }
                .accessibilityLabel("設定")
            }
            .padding(.horizontal)
            .alert("盤面コードが読み取れません", isPresented: $codeError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("例のような形(S-1A2B-3C4D-5E6F-7081-5.12)か、16 桁までのシードを入力してください。")
            }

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
        .alert("盤面コードを入力", isPresented: $showCodeInput) {
            TextField("S-1A2B-3C4D-5E6F-7081-5.12", text: $codeInput)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.body.monospaced())
            Button("再現する") {
                if let code = BoardCode(parsing: codeInput), game.play(code: code) {
                    return
                }
                codeError = true
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("結果画面の盤面コードを入れると、同じ地雷の配置で遊べます。シードだけ入れた場合は今の難易度で、最初にタップしたマスから配置が決まります。")
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.medium, .large])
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
            Text(String(format: "%03d", max(min(value, 99_999), -999)))
                .font(.system(.title2, design: .monospaced).weight(.bold))
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemGroupedBackground)))
    }
}

// 盤面は BoardView.swift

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
    @State private var copied = false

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
            if game.isReplay {
                Text("盤面コードから再現したため、ベスト記録には数えません")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let code = game.boardCode {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("盤面コード").font(.caption2).foregroundStyle(.secondary)
                        Text(code).font(.caption.monospaced()).textSelection(.enabled)
                    }
                    Button {
                        UIPasteboard.general.string = code
                        copied = true
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    }
                    .accessibilityLabel(copied ? "コピーしました" : "盤面コードをコピー")
                }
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
