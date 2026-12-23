import XCTest

/// 画面を実際に操作して確かめるテスト。GitHub Actions で動き、撮った画面は 1 枚の画像にまとめられる。
///
/// 盤面コードで毎回同じ配置にする(* は地雷、0 と数字は最初に開くマス、. は閉じたままの安全なマス):
/// ```
///   . . . . * 1 0 0 0
///   * . . . 2 1 0 0 0
///   . . . * 1 0 0 0 0
///   . 1 1 1 1 0 0 1 1
///   * 1 0 0 0 0 0 1 *
///   . 1 0 0 0 0 0 2 .
///   . 1 1 2 1 1 0 1 *
///   . . * . * 2 1 2 .
///   . . . . * . . * .
/// ```
@MainActor
final class PlayTests: XCTestCase {
    private let code = "VE-1A2B-3C4D-5E6F-7081-5.5"
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    // MARK: 操作の部品

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 読み上げの文字でマスを探す(例:「旗、3行4列」)
    private func cell(_ state: String, _ row: Int, _ column: Int) -> XCUIElement {
        app.buttons["\(state)、\(row)行\(column)列"]
    }

    private func expect(_ element: XCUIElement, _ message: String, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), message, line: line)
    }

    private func press(_ element: XCUIElement, for duration: TimeInterval? = nil, line: UInt = #line) {
        expect(element, "\(element) が見つからない", line: line)
        let center = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        if let duration { center.press(forDuration: duration) } else { center.tap() }
    }

    private func setTheme(_ label: String, shotName: String) {
        press(app.buttons["設定"])
        press(app.buttons[label])
        expect(app.buttons["完了"], "設定画面が閉じてしまった")
        XCTAssertTrue(app.buttons[label].isSelected, "\(label)が選ばれていない")
        shot(shotName)
        press(app.buttons["完了"])
        XCTAssertTrue(app.buttons["完了"].waitForNonExistence(timeout: 15))
    }

    private func enterCode(_ text: String, shotName: String? = nil) {
        press(app.buttons["盤面コードを入力"])
        let field = app.alerts.textFields.firstMatch
        press(field)
        field.typeText(text)
        if let shotName { shot(shotName) }
        press(app.alerts.buttons["再現する"])
    }

    private func viewBoard(title: String, shotName: String) {
        press(app.buttons["盤面を見る"])
        XCTAssertTrue(app.staticTexts[title].waitForNonExistence(timeout: 15), "結果の枠が消えない")
        expect(app.buttons["結果を表示"], "結果に戻るボタンがない")
        shot(shotName)
    }

    // MARK: テスト

    func testModernPlay() { play(theme: "モダン", name: "modern") }
    func testRetroPlay() { play(theme: "レトロ", name: "retro") }

    private func play(theme: String, name: String) {
        setTheme(theme, shotName: "\(name)-1-settings")
        enterCode(code, shotName: "\(name)-2-code")

        // コードどおりの盤面が開いた状態で始まる
        expect(cell("空白", 5, 5), "最初のマスが開いていない")
        expect(cell("1", 4, 2), "数字が合わない")
        expect(cell("2", 6, 8), "数字が合わない")

        // 長押しで旗
        press(cell("未開封", 3, 4), for: 1)
        expect(cell("旗", 3, 4), "長押しで旗が立たない")
        // 旗モードではタップで旗
        press(app.buttons["🚩 旗を立てる"])
        press(cell("未開封", 1, 5))
        expect(cell("旗", 1, 5), "旗モードのタップで旗が立たない")
        press(app.buttons["👆 開く"])
        // 周りの旗がそろった数字をタップすると、残りがまとめて開く
        press(cell("2", 2, 5))
        expect(cell("1", 1, 4), "数字のタップでまとめて開かない")
        expect(cell("2", 2, 4), "数字のタップでまとめて開かない")
        shot("\(name)-3-playing")

        // 間違った旗を立ててから地雷を踏む
        press(cell("未開封", 1, 1), for: 1)
        expect(cell("旗", 1, 1), "旗が立たない")
        press(cell("未開封", 2, 1))
        expect(app.staticTexts["ゲームオーバー"], "ゲームオーバーにならない")
        expect(cell("旗、間違い", 1, 1), "間違った旗が示されない")
        expect(cell("地雷、踏んだ", 2, 1), "踏んだ地雷が示されない")
        sleep(1)
        shot("\(name)-4-gameover")

        // 結果の枠を閉じて盤面を眺めている間も、そのまま次のゲームを始められる
        viewBoard(title: "ゲームオーバー", shotName: "\(name)-7-view")
        press(app.buttons["もう一度"])
        expect(cell("未開封", 5, 5), "新しいゲームが始まらない")
        expect(app.buttons["👆 開く"], "操作パネルが元に戻らない")
    }

    func testWin() {
        setTheme("レトロ", shotName: "retro-1-settings")
        enterCode(code)
        expect(cell("空白", 5, 5), "最初のマスが開いていない")
        let closed: [(Int, [Int])] = [
            (1, [1, 2, 3, 4]), (2, [2, 3, 4]), (3, [1, 2, 3]), (4, [1]), (6, [1, 9]),
            (7, [1]), (8, [1, 2, 4, 9]), (9, [1, 2, 3, 4, 6, 7, 9]),
        ]
        for (row, columns) in closed {
            for column in columns {
                // 0 のマスから広がって、もう開いていることがある
                let target = cell("未開封", row, column)
                if target.exists { press(target) }
            }
        }
        expect(app.staticTexts["クリア!"], "クリアにならない")
        sleep(1)
        shot("retro-5-win")

        // 結果の枠を閉じて盤面を眺め、また結果に戻る
        viewBoard(title: "クリア!", shotName: "retro-6-view")
        press(app.buttons["結果を表示"])
        expect(app.staticTexts["クリア!"], "結果に戻らない")
        press(app.buttons["もう一度"])
        expect(cell("未開封", 5, 5), "新しいゲームが始まらない")
    }

    func testInvalidCodeDifficultyAndPinch() {
        setTheme("モダン", shotName: "modern-1-settings")
        enterCode("ZZ")
        expect(app.alerts["盤面コードが読み取れません"], "間違ったコードの案内が出ない")
        press(app.alerts.buttons["OK"])

        // 二本指で広げると大きく、縮めると小さくなる
        let first = cell("未開封", 5, 5)
        expect(first, "盤面がない")
        let original = first.frame.width
        // 指が盤面の外から始まらないよう、画面全体ではなく盤面の上でつまむ
        let board = app.scrollViews.firstMatch.exists ? app.scrollViews.firstMatch : first
        board.pinch(withScale: 2, velocity: 2)
        sleep(1)
        let enlarged = first.frame.width
        XCTAssertGreaterThan(enlarged, original * 1.2, "拡大されない")
        shot("modern-5-zoomed")
        board.pinch(withScale: 0.4, velocity: -2)
        sleep(1)
        XCTAssertLessThan(first.frame.width, enlarged * 0.9, "縮小されない(つまんだ範囲: \(board.frame))")

        // 難易度を変える
        press(app.buttons["難易度: Very Easy"])
        press(app.buttons["Easy(16×16・地雷40)"])
        expect(app.buttons["難易度: Easy"], "難易度が変わらない")
        expect(cell("未開封", 16, 16), "盤面の大きさが変わらない")
        shot("modern-6-easy")
        press(app.buttons["難易度: Easy"])
        press(app.buttons["Very Easy(9×9・地雷10)"])
        expect(app.buttons["難易度: Very Easy"], "難易度が戻らない")
    }
}
