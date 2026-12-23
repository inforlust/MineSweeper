import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var game = GameModel()
    @AppStorage(AppTheme.key) private var theme = AppTheme.modern
    @State private var showSettings = false
    @State private var showCodeInput = false
    @State private var codeInput = ""
    @State private var codeError = false

    var body: some View {
        let palette = theme.palette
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
                            .foregroundStyle(Color(palette.text))
                        Text(game.difficulty.detail)
                            .font(.subheadline)
                            .foregroundStyle(Color(palette.secondaryText))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption)
                            .foregroundStyle(Color(palette.accent))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .themedPanel(palette)
                }
                .accessibilityLabel("難易度: \(game.difficulty.label)")

                Spacer()

                Button {
                    codeInput = ""
                    showCodeInput = true
                } label: {
                    ScrollIcon(palette: palette)
                        .neonGlow(palette, color: palette.accent, radius: 4)
                }
                .accessibilityLabel("盤面コードを入力")

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.title3)
                        .neonGlow(palette, color: palette.accent, radius: 4)
                }
                .accessibilityLabel("設定")
            }
            .padding(.horizontal)
            .alert("盤面コードが読み取れません", isPresented: $codeError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("例のような形(S-1A2B-3C4D-5E6F-7081-5.12)か、16 桁までのシードを入力してください。")
            }

            HeaderView(game: game, palette: palette)
                .padding(.horizontal)

            BoardView(game: game)

            ControlsView(game: game, palette: palette)
                .padding(.horizontal)
        }
        .padding(.vertical)
        .background(ThemedBackground(palette: palette))
        .tint(Color(palette.accent))
        .preferredColorScheme(palette.colorScheme)
        .overlay {
            if game.isFinished && game.showsResult {
                ResultBanner(game: game, palette: palette)
            }
        }
        .animation(.easeOut(duration: 0.25), value: game.status)
        .animation(.easeOut(duration: 0.25), value: game.showsResult)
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
                .preferredColorScheme(palette.colorScheme)
                .tint(Color(palette.accent))
        }
    }
}

// MARK: - ヘッダー(残り地雷・顔ボタン・タイマー)

struct HeaderView: View {
    @ObservedObject var game: GameModel
    let palette: ThemePalette

    var body: some View {
        HStack {
            Counter(systemImage: "flag.fill", value: game.board.remainingMines, palette: palette)
            Spacer()
            Button(action: game.newGame) {
                faceView
                    .frame(width: 56, height: 56)
                    .themedPanel(palette, circle: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("新しいゲーム")
            Spacer()
            Counter(systemImage: "timer", value: game.elapsed, palette: palette)
        }
    }

    @ViewBuilder private var faceView: some View {
        if palette.isBeveled {
            // レトロ:ドット絵の顔
            let art: [String] = switch game.status {
            case .won: PixelArt.faceWon
            case .lost: PixelArt.faceLost
            default: PixelArt.faceSmile
            }
            let ink = palette.mine
            Image(uiImage: PixelArt.image(art, dot: 2, scale: UIScreen.main.scale) { ch in
                switch ch {
                case "Y": PixelArt.faceYellow
                case "W": .white
                default: ink
                }
            })
            .interpolation(.none)
        } else {
            Text(face).font(.system(size: 34))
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

/// 電光表示風のカウンター(モダンは緑に光り、レトロはドットで組んだ赤い電光表示)
struct Counter: View {
    let systemImage: String
    let value: Int
    let palette: ThemePalette

    var body: some View {
        if palette.isBeveled {
            // レトロ:ドットで組んだ電光表示(消えている棒もうっすら見える)
            SegmentDisplay(text: String(format: "%03d", max(min(value, 99_999), -99)), color: palette.counterText)
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .themedPanel(palette, fill: palette.counterBackground, sunken: true)
                .accessibilityElement()
                .accessibilityLabel(systemImage == "timer" ? "経過時間" : "残りの地雷")
                .accessibilityValue("\(value)")
        } else {
            standard
        }
    }

    private var standard: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(Color(palette.counterText))
            Text(String(format: "%03d", max(min(value, 99_999), -999)))
                .font(.system(.title2, design: .monospaced).weight(.bold))
                .foregroundStyle(Color(palette.counterText))
                .contentTransition(.numericText())
        }
        .shadow(color: Color(palette.counterText).opacity(palette.glow ? 0.9 : 0.5), radius: palette.glow ? 6 : 2)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .themedPanel(palette, fill: palette.counterBackground, sunken: true)
    }
}

// 盤面は BoardView.swift

// MARK: - 操作パネル

struct ControlsView: View {
    @ObservedObject var game: GameModel
    let palette: ThemePalette

    private var isViewing: Bool { game.isFinished && !game.showsResult }

    private var hint: String {
        if isViewing { return "二本指で拡大・縮小 / 一本指で移動" }
        return game.flagMode ? "タップで旗 / 長押しで開く" : "タップで開く / 長押しで旗"
    }

    var body: some View {
        VStack(spacing: 8) {
            if isViewing {
                // 結果の枠を閉じて盤面を眺めている間。盤面が動かないよう、高さは切り替えボタンと同じにする
                HStack(spacing: 8) {
                    PanelButton(label: "結果を表示", palette: palette, wide: true) { game.showsResult = true }
                    PanelButton(label: "もう一度", palette: palette, prominent: true, wide: true, action: game.newGame)
                }
            } else {
                ThemedSegments(palette: palette,
                               options: [(false, "👆 開く"), (true, "🚩 旗を立てる")],
                               selection: $game.flagMode)
            }

            Text(hint)
                .font(.footnote)
                .foregroundStyle(Color(palette.secondaryText))
        }
    }
}

/// テーマに合わせた押しボタン。prominent は目立たせる側
struct PanelButton: View {
    let label: String
    let palette: ThemePalette
    var prominent = false
    /// 横幅いっぱいに広げる(操作パネル用)
    var wide = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(wide ? .subheadline.weight(.semibold) : .headline)
                .foregroundStyle(Color(prominent ? palette.onAccent : palette.text))
                .frame(maxWidth: wide ? .infinity : nil)
                .padding(.horizontal, wide ? 0 : 18)
                .padding(.vertical, wide ? 11 : 10)
                .themedPanel(palette, fill: prominent ? palette.accent : nil, cornerRadius: wide ? 10 : 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 結果表示

struct ResultBanner: View {
    @ObservedObject var game: GameModel
    let palette: ThemePalette
    @State private var copied = false

    var body: some View {
        VStack(spacing: 10) {
            Text(game.status == .won ? "クリア!" : "ゲームオーバー")
                .font(.title.bold())
                .foregroundStyle(Color(game.status == .won ? palette.accent : palette.exploded))
                .neonGlow(palette, color: game.status == .won ? palette.accent : palette.exploded, radius: 8)
            if game.status == .won {
                Text("タイム: \(game.elapsed) 秒")
                if game.isNewRecord {
                    Text("🏆 ベスト記録更新!").foregroundStyle(Color(palette.flag)).bold()
                }
            }
            if let best = game.bestTime(for: game.difficulty) {
                Text("\(game.difficulty.label)のベスト: \(best) 秒")
                    .font(.footnote)
                    .foregroundStyle(Color(palette.secondaryText))
            }
            if game.isReplay {
                Text("盤面コードから再現したため、ベスト記録には数えません")
                    .font(.caption)
                    .foregroundStyle(Color(palette.secondaryText))
            }
            if let code = game.boardCode {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("盤面コード").font(.caption2).foregroundStyle(Color(palette.secondaryText))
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
            HStack(spacing: 10) {
                PanelButton(label: "盤面を見る", palette: palette) { game.showsResult = false }
                PanelButton(label: "もう一度", palette: palette, prominent: true, action: game.newGame)
            }
            .padding(.top, 4)
        }
        .foregroundStyle(Color(palette.text))
        .padding(24)
        .themedPanel(palette, cornerRadius: 20)
        .shadow(color: .black.opacity(0.35), radius: 12)
        .transition(.scale.combined(with: .opacity))
    }
}

#Preview {
    ContentView()
}
