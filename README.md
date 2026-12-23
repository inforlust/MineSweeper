# MineSweeper
Do not push mine and open the rest of the blocks. If, ever, you can pick a flag.

iPhone 版(SwiftUI)と Android 版(Kotlin / Jetpack Compose)があり、遊び方・画面・設定は同じです。

| | 場所 |
|---|---|
| iPhone 版 | `Minesweeper/`、`project.yml` |
| Android 版 | `android/` |

## 機能(iPhone・Android 共通)
- 難易度(5段階):Very Easy 9×9・地雷10 / Easy 16×16・地雷40 / Standard 16×30・地雷99 / Hard 32×32・地雷199 / Ultra 64×64・地雷799(画面に収まらない盤面は上下左右にスクロール)
- 最初のタップでは必ず地雷を踏まない(周囲8マスも安全)
- タップで開く、長押しで旗(「旗を立てる」モードに切り替えると逆)
- 二本指で拡大縮小(100% を通るときに一瞬止まる)、一本指でスクロール
- 画面読み上げ(iPhone は VoiceOver、Android は TalkBack)でマスごとに読み上げ(ダブルタップで操作、逆の操作はアクションから)
- 数字マスをタップすると、周りの旗の数が数字以上なら、旗のないマスを一括で開く
- 右上の歯車から設定:テーマ(モダン・レトロ)、マスの大きさ(標準・大・特大、はみ出す盤面はスクロール)、長押しの長さ(0.15〜1.0 秒)、振動の強さ(オフ・弱・標準・強)
- 見た目は 2 種類から選べます:**モダン**(暗い緑に六角形の模様、ネオンのように光る緑のマスと数字)と **レトロ**(荒いドット絵の数字と記号、ドットの階段になった立体的なマス、ドット絵の顔ボタン、ドットで組んだ縦長の赤い電光カウンターの、昔のパソコン風。ドット絵と配色はこのアプリ独自のもの)。設定の「テーマ」で切り替えます
- タイマー、残り地雷数、難易度ごとのベストタイム保存
- 地雷の配置には乱数生成器 xoshiro512**(2018年、512ビットの状態)と、Brackett-Rozinsky & Lemire のバッチ乱数(2024年)による部分シャッフルを使用。シードは毎回端末の安全な乱数源から取る
- 終わったあとは、結果画面の「盤面を見る」で枠を閉じて盤面を眺められる(拡大・縮小と移動もできる。「結果を表示」で戻る)
- 盤面コード(例:S-1A2B-3C4D-5E6F-7081-5.12 =難易度・シード・最初に開いたマス)を結果画面に表示。右上の巻物のボタンから入力すると同じ地雷の配置を再現(再現したゲームはベスト記録の対象外)。同じ盤面コードなら iPhone と Android で同じ配置になる

## iPhone 版の実行方法(Mac + Xcode 15 以降が必要)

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
3. `Minesweeper/` フォルダ内の 9 つの .swift ファイルをプロジェクトにドラッグ

### Mac がない場合(GitHub Actions)
iPhone 版のコードをプッシュすると、GitHub の Mac が自動でビルドし、シミュレーターで実際に操作するテスト(`MinesweeperUITests/`)をして、両方のテーマの画面を撮ります。
「Actions」タブの「iOS」から結果を見られ、画像は実行ページ下の `ios-build` からダウンロードできます(`all.png` に全画面をまとめています)。

### iPhone 実機で動かす
iPhone を Mac に接続 → Signing & Capabilities で自分の Apple ID の Team を選ぶ → 実行先を iPhone にして ▶。
iPhone 側で「設定 > 一般 > VPNとデバイス管理」から開発者を信頼し、「デベロッパモード」をオンにします。

## Android 版の実行方法(Android 8.0 以降の端末で動作)

### Android Studio を使う
1. Android Studio(Windows・Mac・Linux)で `android/` フォルダを開く
2. 必要なものが自動でダウンロードされるのを待つ
3. 実行先にエミュレーターか、USB でつないだ Android 端末を選んで ▶

### コマンドで APK を作る(Android SDK が必要)
```bash
cd android && ./gradlew assembleDebug
```
できた `android/app/build/outputs/apk/debug/app-debug.apk` を端末に入れて起動します。

### ゲームの中身のテスト
```bash
cd android && ./gradlew test
```

### Google Play に公開する
アプリ ID は `io.github.inforlust.minesweeper` です。署名鍵の作り方、公開用ファイル(.aab)の作り方、Play Console での手順は [android/RELEASE.md](android/RELEASE.md) にまとめています。
ストアの掲載文と画像は `android/store/`、プライバシーポリシーは [docs/privacy-policy.md](docs/privacy-policy.md) にあります。
