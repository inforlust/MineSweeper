# MineSweeper
Do not push mine and open the rest of the blocks. If, ever, you can pick a flag.


## 機能
- 難易度(5段階):Very Easy 9×9・地雷10 / Easy 16×16・地雷40 / Standard 16×30・地雷99 / Hard 32×32・地雷199 / Ultra 64×64・地雷799(画面に収まらない盤面は上下左右にスクロール)
- 最初のタップでは必ず地雷を踏まない(周囲8マスも安全)
- タップで開く、長押しで旗(「旗を立てる」モードに切り替えると逆)
- 二本指で拡大縮小(100% を通るときに一瞬止まる)、一本指でスクロール
- VoiceOver でマスごとに読み上げ(ダブルタップで操作、旗の付け外しはアクションから)
- 数字マスをタップすると、周りの旗の数が数字以上なら、旗のないマスを一括で開く
- 右上の歯車から設定:マスの大きさ(標準・大・特大、はみ出す盤面はスクロール)、長押しの長さ(0.15〜1.0 秒)、振動の強さ(オフ・弱・標準・強)
- タイマー、残り地雷数、難易度ごとのベストタイム保存
- 地雷の配置には乱数生成器 xoshiro512**(2018年、512ビットの状態)と、Brackett-Rozinsky & Lemire のバッチ乱数(2024年)による部分シャッフルを使用。シードは毎回端末の安全な乱数源から取る
- 盤面コード(例:S-1A2B-3C4D-5E6F-7081-5.12 =難易度・シード・最初に開いたマス)を結果画面に表示。右上の # ボタンから入力すると同じ地雷の配置を再現(再現したゲームはベスト記録の対象外)

## 実行方法(Mac + Xcode 15 以降が必要)

### A. XcodeGen を使う
```bash
brew install xcodegen
```
```bash
cd Minesweeper && xcodegen generate && open Minesweeper.xcodeproj
```

### B. 手動
1. Xcode で File > New > Project > iOS App(Interface: SwiftUI)を作り、名前を `Minesweeper` にする
2. 自動で作られた `ContentView.swift` と `MinesweeperApp.swift` を削除
3. `Minesweeper/` フォルダ内の 7 つの .swift ファイルをプロジェクトにドラッグ

### iPhone 実機で動かす
iPhone を Mac に接続 → Signing & Capabilities で自分の Apple ID の Team を選ぶ → 実行先を iPhone にして ▶。
iPhone 側で「設定 > 一般 > VPNとデバイス管理」から開発者を信頼し、「デベロッパモード」をオンにします。
