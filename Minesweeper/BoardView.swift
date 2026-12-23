import SwiftUI
import UIKit

// 盤面の表示。
// マスごとに部品を作ると 64×64(4,096マス)で重くなるため、
// 盤面は 1 枚のビューにまとめて描き、しかも「画面に見えている範囲」だけを描く。
// スクロールは UIKit の UIScrollView、拡大縮小は二本指のピンチで行う。
// VoiceOver 用には、マスごとの読み上げ要素を必要になったときだけ作る。

struct BoardView: View {
    @ObservedObject var game: GameModel
    @AppStorage(TouchSettings.longPressKey) private var longPressDuration = TouchSettings.defaultLongPress
    @AppStorage(CellSizeOption.key) private var cellSizeOption = CellSizeOption.fit
    @AppStorage(AppTheme.key) private var theme = AppTheme.modern

    var body: some View {
        BoardRepresentable(
            theme: theme,
            board: game.board,
            flagMode: game.flagMode,
            minimumCellSize: cellSizeOption.minimumSize,
            longPressDuration: longPressDuration,
            onTap: { game.tap($0) },
            onLongPress: { game.longPress($0) }
        )
    }
}

private struct BoardRepresentable: UIViewRepresentable {
    let theme: AppTheme
    let board: Board
    let flagMode: Bool
    let minimumCellSize: CGFloat
    let longPressDuration: Double
    let onTap: (Int) -> Void
    let onLongPress: (Int) -> Void

    func makeUIView(context: Context) -> BoardScrollView {
        BoardScrollView()
    }

    func updateUIView(_ view: BoardScrollView, context: Context) {
        view.setTheme(theme)
        view.onTap = onTap
        view.onLongPress = onLongPress
        view.flagMode = flagMode
        view.longPressDuration = longPressDuration
        view.update(board: board, minimumCellSize: minimumCellSize)
    }
}

// MARK: - スクロール・拡大縮小・操作

final class BoardScrollView: UIScrollView {
    var onTap: ((Int) -> Void)?
    var onLongPress: ((Int) -> Void)?
    var flagMode = false
    var longPressDuration: Double {
        get { longPress.minimumPressDuration }
        set { longPress.minimumPressDuration = newValue }
    }

    /// マスどうしのすき間(レトロはすき間なく並べる)
    var spacing: CGFloat { theme.palette.isBeveled ? 0 : 2 }
    let padding: CGFloat = 8
    private(set) var board: Board?
    /// 実際に描くマスの大きさ(= 100% のときの大きさ × 拡大率)
    private(set) var cellSize: CGFloat = 20

    private let canvas = BoardCanvasView()
    private let tap = UITapGestureRecognizer()
    private let longPress = UILongPressGestureRecognizer()
    private let pinch = UIPinchGestureRecognizer()
    private var minimumCellSize: CGFloat = 0
    private var laidOutWidth: CGFloat = -1

    // 拡大縮小
    /// 100% のときのマスの大きさ(画面幅と設定の「マスの大きさ」から決まる)
    private var baseCellSize: CGFloat = 20
    /// 拡大率。1.0 が 100%
    private var zoom: CGFloat = 1
    private static let smallestCell: CGFloat = 4
    private static let largestCell: CGFloat = 96
    /// ピンチ開始時の拡大率
    private var pinchStartZoom: CGFloat = 1
    /// ピンチの指の開き具合の基準(100% で止めたあと、ここから測り直す)
    private var pinchReferenceScale: CGFloat = 1
    /// 100% で止まっている間は、止まった瞬間の指の開き具合を持つ
    private var holdScale: CGFloat?
    /// 100% から抜け出すのに必要な指の動き(約 12%)
    private static let holdThreshold: CGFloat = 0.12

    // VoiceOver
    private var accessibilityCells: [Int: BoardCellAccessibilityElement] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        alwaysBounceVertical = false
        alwaysBounceHorizontal = false
        contentInsetAdjustmentBehavior = .never
        // 二本指はピンチに使うので、スクロールは一本指で行う
        panGestureRecognizer.maximumNumberOfTouches = 1

        canvas.owner = self
        canvas.isUserInteractionEnabled = false
        canvas.isOpaque = false
        canvas.backgroundColor = .clear
        canvas.isAccessibilityElement = false
        canvas.accessibilityElementsHidden = true
        addSubview(canvas)

        tap.addTarget(self, action: #selector(handleTap(_:)))
        longPress.addTarget(self, action: #selector(handleLongPress(_:)))
        pinch.addTarget(self, action: #selector(handlePinch(_:)))
        longPress.minimumPressDuration = TouchSettings.defaultLongPress
        // 指を離した時点で長押しが成立していなければタップとして扱う
        tap.require(toFail: longPress)
        addGestureRecognizer(tap)
        addGestureRecognizer(longPress)
        addGestureRecognizer(pinch)

        isAccessibilityElement = false
        accessibilityLabel = "盤面"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// 見た目のテーマ
    private(set) var theme: AppTheme = .modern
    var palette: ThemePalette { theme.palette }

    func setTheme(_ newTheme: AppTheme) {
        guard newTheme != theme else { return }
        theme = newTheme
        relayoutBoard()
        canvas.themeDidChange()
    }

    func update(board newBoard: Board, minimumCellSize newMinimum: CGFloat) {
        let old = board
        board = newBoard
        let shapeChanged = old?.rows != newBoard.rows || old?.columns != newBoard.columns
        let sizeSettingChanged = newMinimum != minimumCellSize
        minimumCellSize = newMinimum

        if shapeChanged || sizeSettingChanged {
            // 難易度やマスの大きさの設定が変わったら 100% に戻す
            zoom = 1
            relayoutBoard()
            setContentOffset(CGPoint(x: -contentInset.left, y: 0), animated: false)
        }
        if shapeChanged || old?.gameID != newBoard.gameID {
            accessibilityCells.removeAll()
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
        // タイマーが進んだだけ(盤面は同じ)のときは描き直さない
        if shapeChanged || sizeSettingChanged || old?.gameID != newBoard.gameID || old?.version != newBoard.version {
            canvas.setNeedsDisplay()
        }
    }

    private func relayoutBoard() {
        guard let board, bounds.width > 0 else { return }
        let columns = CGFloat(board.columns)
        let fit = min((bounds.width - padding * 2 - spacing * (columns - 1)) / columns, 40)
        // 大きい盤面でも指で押せる大きさ(20pt)を 100% とし、はみ出す分はスクロール
        baseCellSize = max(fit, minimumCellSize, 20)
        laidOutWidth = bounds.width
        applyZoom()
    }

    /// 今の拡大率でマスの大きさと盤面の広さを決め直す
    private func applyZoom() {
        guard let board else { return }
        zoom = clampedZoom(zoom)
        cellSize = baseCellSize * zoom
        if palette.isBeveled {
            // レトロ:マスを画素の整数倍にして、どのマスの縁も同じ太さにする
            let scale = max(window?.screen.scale ?? traitCollection.displayScale, 1)
            cellSize = max(floor(cellSize * scale), 1) / scale
        }

        let pitch = cellSize + spacing
        contentSize = CGSize(
            width: CGFloat(board.columns) * pitch - spacing + padding * 2,
            height: CGFloat(board.rows) * pitch - spacing + padding * 2
        )
        // 盤面が画面より小さいときは真ん中に置く
        let insetX = max((bounds.width - contentSize.width) / 2, 0)
        let insetY = max((bounds.height - contentSize.height) / 2, 0)
        contentInset = UIEdgeInsets(top: insetY, left: insetX, bottom: insetY, right: insetX)
        canvas.setNeedsDisplay()
        setNeedsLayout()
    }

    private func clampedZoom(_ value: CGFloat) -> CGFloat {
        let minZoom = Self.smallestCell / baseCellSize
        let maxZoom = Self.largestCell / baseCellSize
        return min(max(value, minZoom), maxZoom)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != laidOutWidth {
            relayoutBoard()
        }
        // 描画用ビューは常に「見えている範囲」にだけ置く(メモリも描画量も画面1枚分で済む)
        let content = CGRect(origin: .zero, size: contentSize)
        let visible = bounds.intersection(content)
        let target = visible.isNull ? .zero : visible.integral
        if canvas.frame != target {
            canvas.frame = target
            canvas.setNeedsDisplay()
        }
    }

    // MARK: 座標

    /// スクロールビュー内の座標(=盤面の座標)からマス番号を求める
    private func cellIndex(at point: CGPoint) -> Int? {
        guard let board else { return nil }
        let pitch = cellSize + spacing
        let x = point.x - padding, y = point.y - padding
        guard x >= 0, y >= 0 else { return nil }
        let column = Int(x / pitch), row = Int(y / pitch)
        guard column < board.columns, row < board.rows else { return nil }
        return row * board.columns + column
    }

    /// マスの位置(盤面の座標)
    func rect(forCell index: Int) -> CGRect {
        guard let board else { return .zero }
        let pitch = cellSize + spacing
        let row = index / board.columns, column = index % board.columns
        return CGRect(x: padding + CGFloat(column) * pitch, y: padding + CGFloat(row) * pitch,
                      width: cellSize, height: cellSize)
    }

    // MARK: タップ・長押し

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        if let index = cellIndex(at: gesture.location(in: self)) {
            onTap?(index)
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let index = cellIndex(at: gesture.location(in: self)) else { return }
        onLongPress?(index)
    }

    // MARK: ピンチで拡大縮小(100% を通るときに一瞬止まる)

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            pinchStartZoom = zoom
            pinchReferenceScale = gesture.scale
            holdScale = nil
        case .changed:
            let raw = gesture.scale
            var newZoom: CGFloat

            if let hold = holdScale {
                // 100% で止まっている:指を一定以上動かすまでは 100% のまま
                if abs(log(raw / hold)) < Self.holdThreshold {
                    newZoom = 1
                } else {
                    // 抜け出す:ここから測り直すので、拡大率は 100% から途切れずに続く
                    holdScale = nil
                    pinchStartZoom = 1
                    pinchReferenceScale = raw
                    newZoom = 1
                }
            } else {
                newZoom = clampedZoom(pinchStartZoom * raw / pinchReferenceScale)
                // 100% をまたいだら、100% で止める
                let crossedUp = zoom < 1 && newZoom >= 1
                let crossedDown = zoom > 1 && newZoom <= 1
                if crossedUp || crossedDown {
                    newZoom = 1
                    holdScale = raw
                    Haptics.snap()
                }
            }
            setZoom(newZoom, focus: gesture.location(in: self))
        default:
            holdScale = nil
        }
    }

    /// 指の間の点が同じマスの上に残るように拡大縮小する
    private func setZoom(_ newZoom: CGFloat, focus: CGPoint) {
        guard newZoom != zoom else { return }
        let oldPitch = cellSize + spacing
        let onScreen = CGPoint(x: focus.x - contentOffset.x, y: focus.y - contentOffset.y)
        let boardX = (focus.x - padding) / oldPitch
        let boardY = (focus.y - padding) / oldPitch

        zoom = newZoom
        applyZoom()

        let newPitch = cellSize + spacing
        var offset = CGPoint(x: padding + boardX * newPitch - onScreen.x,
                             y: padding + boardY * newPitch - onScreen.y)
        let minX = -contentInset.left, minY = -contentInset.top
        let maxX = max(contentSize.width + contentInset.right - bounds.width, minX)
        let maxY = max(contentSize.height + contentInset.bottom - bounds.height, minY)
        offset.x = min(max(offset.x, minX), maxX)
        offset.y = min(max(offset.y, minY), maxY)
        contentOffset = offset
    }

    // MARK: VoiceOver(マスごとに読み上げ)

    override func accessibilityElementCount() -> Int {
        guard let board else { return 0 }
        return board.rows * board.columns
    }

    override func accessibilityElement(at index: Int) -> Any? {
        guard let board, index >= 0, index < board.cells.count else { return nil }
        if let element = accessibilityCells[index] { return element }
        let element = BoardCellAccessibilityElement(container: self, index: index)
        accessibilityCells[index] = element
        return element
    }

    override func index(ofAccessibilityElement element: Any) -> Int {
        (element as? BoardCellAccessibilityElement)?.index ?? NSNotFound
    }

    func accessibilityLabel(forCell index: Int) -> String {
        guard let board else { return "" }
        let cell = board.cells[index]
        let position = "\(index / board.columns + 1)行\(index % board.columns + 1)列"
        let state: String
        switch cell.state {
        case .hidden:
            state = "未開封"
        case .flagged:
            state = (board.status == .lost && !cell.isMine) ? "旗、間違い" : "旗"
        case .revealed:
            if cell.isMine {
                state = board.explodedIndex == index ? "地雷、踏んだ" : "地雷"
            } else {
                state = cell.adjacentMines > 0 ? "\(cell.adjacentMines)" : "空白"
            }
        }
        return "\(state)、\(position)"
    }

    func accessibilityHint(forCell index: Int) -> String? {
        guard let board, board.status == .ready || board.status == .playing else { return nil }
        switch board.cells[index].state {
        case .hidden: return flagMode ? "ダブルタップで旗を立てます" : "ダブルタップで開きます"
        case .flagged: return flagMode ? "ダブルタップで旗を外します" : nil
        case .revealed: return board.cells[index].adjacentMines > 0 ? "ダブルタップで周りをまとめて開きます" : nil
        }
    }

    /// 「開く」「旗」のどちらも、操作モードに関係なくアクションから選べるようにする
    func accessibilityActions(forCell index: Int) -> [UIAccessibilityCustomAction] {
        guard let board, board.status == .ready || board.status == .playing,
              board.cells[index].state != .revealed else { return [] }
        let isFlagged = board.cells[index].state == .flagged
        // ダブルタップ(=タップ)と逆の操作(=長押し)を、アクションとして追加する
        let name = flagMode ? "開く" : (isFlagged ? "旗を外す" : "旗を立てる")
        let action = UIAccessibilityCustomAction(name: name) { [weak self] _ in
            self?.onLongPress?(index)
            return true
        }
        return [action]
    }

    func activateCell(_ index: Int) {
        onTap?(index)
    }

    /// VoiceOver で選ばれたマスが画面外なら、見えるところまでスクロールする
    func scrollCellToVisible(_ index: Int) {
        scrollRectToVisible(rect(forCell: index).insetBy(dx: -padding, dy: -padding), animated: false)
    }
}

/// VoiceOver で 1 マスを表す要素。中身は毎回 盤面から読み直すので、常に今の状態を読み上げる
final class BoardCellAccessibilityElement: UIAccessibilityElement {
    let index: Int
    private weak var owner: BoardScrollView?

    init(container: BoardScrollView, index: Int) {
        self.index = index
        self.owner = container
        super.init(accessibilityContainer: container)
        accessibilityTraits = .button
    }

    override var accessibilityLabel: String? {
        get { owner?.accessibilityLabel(forCell: index) }
        set {}
    }

    override var accessibilityHint: String? {
        get { owner?.accessibilityHint(forCell: index) }
        set {}
    }

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get { owner?.accessibilityActions(forCell: index) }
        set {}
    }

    override var accessibilityFrameInContainerSpace: CGRect {
        get { owner?.rect(forCell: index) ?? .zero }
        set {}
    }

    override func accessibilityActivate() -> Bool {
        owner?.activateCell(index)
        return true
    }

    override func accessibilityElementDidBecomeFocused() {
        owner?.scrollCellToVisible(index)
    }
}

// MARK: - 描画

final class BoardCanvasView: UIView {
    weak var owner: BoardScrollView?

    /// マスの大きさやテーマが変わったときだけ作り直す、数字と記号の画像
    private var cachedSize: CGFloat = -1
    private var numberImages: [UIImage] = []
    private var flagImage: UIImage?
    private var wrongFlagImage: UIImage?
    private var mineImage: UIImage?
    private var explodedMineImage: UIImage?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func themeDidChange() {
        cachedSize = -1
        pixelKey = nil
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let owner, let board = owner.board, let context = UIGraphicsGetCurrentContext() else { return }
        let palette = owner.palette
        let size = owner.cellSize
        let pitch = size + owner.spacing
        let padding = owner.padding
        if palette.isBeveled {
            drawPixelBoard(rect, board: board, palette: palette, context: context)
            return
        }
        prepareImages(for: size, palette: palette)

        // 盤面の座標で描く
        let origin = frame.origin
        context.translateBy(x: -origin.x, y: -origin.y)
        let area = rect.offsetBy(dx: origin.x, dy: origin.y)

        let firstColumn = max(Int(floor((area.minX - padding) / pitch)), 0)
        let lastColumn = min(Int(floor((area.maxX - padding) / pitch)), board.columns - 1)
        let firstRow = max(Int(floor((area.minY - padding) / pitch)), 0)
        let lastRow = min(Int(floor((area.maxY - padding) / pitch)), board.rows - 1)
        guard firstColumn <= lastColumn, firstRow <= lastRow else { return }

        let radius = size * palette.cornerRatio
        func add(_ path: CGMutablePath, _ r: CGRect) {
            if radius > 0 {
                path.addRoundedRect(in: r, cornerWidth: radius, cornerHeight: radius)
            } else {
                path.addRect(r)
            }
        }

        let hiddenPath = CGMutablePath()
        let revealedPath = CGMutablePath()
        // レトロの立体の縁(左上が明るく、右下が暗い)
        let bevelLightPath = CGMutablePath()
        let bevelDarkPath = CGMutablePath()
        let bevel = max(1.5, size * 0.12)
        var explodedRect: CGRect?
        var symbols: [(UIImage, CGRect)] = []
        let gameOver = board.status == .lost
        // 縮小してマスがとても小さいときは、数字や記号を省いて色だけで描く(軽さ優先)
        let showSymbols = size >= 9

        for row in firstRow...lastRow {
            for column in firstColumn...lastColumn {
                let index = row * board.columns + column
                let cell = board.cells[index]
                let cellRect = CGRect(x: padding + CGFloat(column) * pitch,
                                      y: padding + CGFloat(row) * pitch,
                                      width: size, height: size)
                switch cell.state {
                case .hidden, .flagged:
                    add(hiddenPath, cellRect)
                    if palette.isBeveled {
                        Self.addBevel(light: bevelLightPath, dark: bevelDarkPath, rect: cellRect, width: bevel)
                    }
                    if cell.state == .flagged, showSymbols {
                        let image = (gameOver && !cell.isMine) ? wrongFlagImage : flagImage
                        if let image { symbols.append((image, cellRect)) }
                    }
                case .revealed:
                    if board.explodedIndex == index {
                        explodedRect = cellRect
                        if showSymbols, let explodedMineImage { symbols.append((explodedMineImage, cellRect)) }
                    } else {
                        add(revealedPath, cellRect)
                        guard showSymbols else { continue }
                        if cell.isMine {
                            if let mineImage { symbols.append((mineImage, cellRect)) }
                        } else if cell.adjacentMines > 0 {
                            symbols.append((numberImages[cell.adjacentMines - 1], cellRect))
                        }
                    }
                }
            }
        }

        // 同じ色のマスはまとめて 1 回で塗る
        context.addPath(revealedPath)
        context.setFillColor(palette.revealedCell.cgColor)
        context.fillPath()
        context.addPath(revealedPath)
        context.setStrokeColor(palette.revealedBorder.cgColor)
        context.setLineWidth(max(0.5, size * 0.03))
        context.strokePath()

        context.addPath(hiddenPath)
        context.setFillColor(palette.hiddenCell.cgColor)
        context.fillPath()
        if palette.isBeveled, let light = palette.bevelLight, let dark = palette.bevelDark {
            context.addPath(bevelLightPath)
            context.setFillColor(light.cgColor)
            context.fillPath()
            context.addPath(bevelDarkPath)
            context.setFillColor(dark.cgColor)
            context.fillPath()
        } else if palette.glow {
            // ネオン:太く薄い線の上に、細く明るい線を重ねて光って見せる(影の処理より軽い)
            context.addPath(hiddenPath)
            context.setStrokeColor(palette.hiddenBorder.withAlphaComponent(0.22).cgColor)
            context.setLineWidth(max(1, size * 0.14))
            context.strokePath()
            context.addPath(hiddenPath)
            context.setStrokeColor(palette.hiddenBorder.withAlphaComponent(0.9).cgColor)
            context.setLineWidth(max(0.75, size * 0.045))
            context.strokePath()
        }

        if let explodedRect {
            let path = CGMutablePath()
            add(path, explodedRect)
            context.addPath(path)
            context.setFillColor(palette.exploded.cgColor)
            context.fillPath()
        }

        for (image, cellRect) in symbols {
            let s = image.size
            image.draw(in: CGRect(x: cellRect.midX - s.width / 2, y: cellRect.midY - s.height / 2,
                                  width: s.width, height: s.height))
        }
    }

    private static func addBevel(light: CGMutablePath, dark: CGMutablePath, rect r: CGRect, width w: CGFloat) {
        light.addLines(between: [
            CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
            CGPoint(x: r.maxX - w, y: r.minY + w), CGPoint(x: r.minX + w, y: r.minY + w), CGPoint(x: r.minX + w, y: r.maxY - w),
        ])
        light.closeSubpath()
        dark.addLines(between: [
            CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY),
            CGPoint(x: r.minX + w, y: r.maxY - w), CGPoint(x: r.maxX - w, y: r.maxY - w), CGPoint(x: r.maxX - w, y: r.minY + w),
        ])
        dark.closeSubpath()
    }

    /// 数字と記号を、今のマスの大きさ・テーマに合わせて一度だけ画像にしておく
    private func prepareImages(for size: CGFloat, palette: ThemePalette) {
        guard size != cachedSize else { return }
        cachedSize = size

        let fontSize = size * 0.6
        let font: UIFont
        if palette.monospacedNumbers {
            font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .black)
        } else {
            let base = UIFont.systemFont(ofSize: fontSize, weight: .heavy)
            font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: fontSize) } ?? base
        }
        // モダンは数字もネオンのように光らせる(画像に焼き込むので描画は軽いまま)
        let glowRadius = palette.glow ? size * 0.12 : 0
        numberImages = (1...8).map { n in
            let color = palette.numbers[n - 1]
            var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
            if glowRadius > 0 {
                let shadow = NSShadow()
                shadow.shadowColor = color.withAlphaComponent(0.9)
                shadow.shadowBlurRadius = glowRadius
                shadow.shadowOffset = .zero
                attributes[.shadow] = shadow
            }
            let text = NSAttributedString(string: "\(n)", attributes: attributes)
            let textSize = text.size()
            let canvas = CGSize(width: textSize.width + glowRadius * 4, height: textSize.height + glowRadius * 4)
            let renderer = UIGraphicsImageRenderer(size: canvas)
            return renderer.image { _ in text.draw(at: CGPoint(x: glowRadius * 2, y: glowRadius * 2)) }
        }

        func symbol(_ name: String, scale: CGFloat, color: UIColor, weight: UIImage.SymbolWeight = .regular) -> UIImage? {
            let config = UIImage.SymbolConfiguration(pointSize: size * scale, weight: weight)
            return UIImage(systemName: name, withConfiguration: config)?
                .withTintColor(color, renderingMode: .alwaysOriginal)
        }
        flagImage = symbol("flag.fill", scale: 0.5, color: palette.flag)
        wrongFlagImage = symbol("xmark", scale: 0.55, color: palette.wrongFlag, weight: .bold)
        mineImage = symbol("circle.hexagongrid.fill", scale: 0.55, color: palette.mine)
        explodedMineImage = symbol("circle.hexagongrid.fill", scale: 0.55, color: palette.mineOnExploded)
    }

    // MARK: レトロ(ドット絵)

    private var pixelKey: (dot: CGFloat, scale: CGFloat)?
    private var pixelNumbers: [UIImage] = []
    private var pixelFlag: UIImage?
    private var pixelCross: UIImage?
    private var pixelMine: UIImage?
    private var pixelExplodedMine: UIImage?

    private func preparePixelImages(dot: CGFloat, scale: CGFloat, palette: ThemePalette) {
        if let key = pixelKey, key.dot == dot, key.scale == scale { return }
        pixelKey = (dot, scale)
        let light = palette.bevelLight ?? .white
        pixelNumbers = PixelArt.digits.enumerated().map { i, art in
            PixelArt.image(art, dot: dot, scale: scale) { _ in palette.numbers[i] }
        }
        pixelFlag = PixelArt.image(PixelArt.flag, dot: dot, scale: scale) { $0 == "F" ? palette.flag : palette.mine }
        pixelMine = PixelArt.image(PixelArt.mine, dot: dot, scale: scale) { $0 == "W" ? light : palette.mine }
        pixelExplodedMine = PixelArt.image(PixelArt.mine, dot: dot, scale: scale) { $0 == "W" ? light : palette.mineOnExploded }
        if let pixelMine {
            pixelCross = PixelArt.overlay(pixelMine, PixelArt.image(PixelArt.cross, dot: dot, scale: scale) { _ in palette.wrongFlag })
        }
    }

    /// レトロの盤面:開いていないマスは 2 ドットの階段の縁、開いたマスは平らな面と上・左の 1 ドットの線
    private func drawPixelBoard(_ rect: CGRect, board: Board, palette: ThemePalette, context: CGContext) {
        guard let owner else { return }
        let size = owner.cellSize
        let pitch = size + owner.spacing
        let padding = owner.padding
        let scale = window?.screen.scale ?? traitCollection.displayScale
        let dot = PixelArt.dot(forCell: size, scale: max(scale, 1))
        let showSymbols = size >= 9
        if showSymbols { preparePixelImages(dot: dot, scale: max(scale, 1), palette: palette) }

        let origin = frame.origin
        context.translateBy(x: -origin.x, y: -origin.y)
        let area = rect.offsetBy(dx: origin.x, dy: origin.y)
        let firstColumn = max(Int(floor((area.minX - padding) / pitch)), 0)
        let lastColumn = min(Int(floor((area.maxX - padding) / pitch)), board.columns - 1)
        let firstRow = max(Int(floor((area.minY - padding) / pitch)), 0)
        let lastRow = min(Int(floor((area.maxY - padding) / pitch)), board.rows - 1)
        guard firstColumn <= lastColumn, firstRow <= lastRow else { return }

        let hidden = CGMutablePath()
        let revealed = CGMutablePath()
        let exploded = CGMutablePath()
        let grid = CGMutablePath()
        let light = CGMutablePath()
        let dark = CGMutablePath()
        var symbols: [(UIImage, CGRect)] = []
        let gameOver = board.status == .lost

        for row in firstRow...lastRow {
            for column in firstColumn...lastColumn {
                let index = row * board.columns + column
                let cell = board.cells[index]
                let r = CGRect(x: padding + CGFloat(column) * pitch, y: padding + CGFloat(row) * pitch, width: size, height: size)
                switch cell.state {
                case .hidden, .flagged:
                    hidden.addRect(r)
                    PixelArt.addBevel(light: light, dark: dark, rect: r, dot: dot, dots: PixelArt.bevelDots)
                    if cell.state == .flagged, showSymbols {
                        let image = (gameOver && !cell.isMine) ? pixelCross : pixelFlag
                        if let image { symbols.append((image, r)) }
                    }
                case .revealed:
                    (board.explodedIndex == index ? exploded : revealed).addRect(r)
                    grid.addRect(CGRect(x: r.minX, y: r.minY, width: size, height: dot))
                    grid.addRect(CGRect(x: r.minX, y: r.minY, width: dot, height: size))
                    guard showSymbols else { continue }
                    if cell.isMine {
                        let image = board.explodedIndex == index ? pixelExplodedMine : pixelMine
                        if let image { symbols.append((image, r)) }
                    } else if cell.adjacentMines > 0 {
                        symbols.append((pixelNumbers[cell.adjacentMines - 1], r))
                    }
                }
            }
        }

        func fill(_ path: CGPath, _ color: UIColor?) {
            guard let color else { return }
            context.addPath(path)
            context.setFillColor(color.cgColor)
            context.fillPath()
        }
        context.setShouldAntialias(false)
        fill(revealed, palette.revealedCell)
        fill(exploded, palette.exploded)
        fill(grid, palette.revealedBorder)
        fill(hidden, palette.hiddenCell)
        fill(light, palette.bevelLight)
        fill(dark, palette.bevelDark)
        context.interpolationQuality = .none
        for (image, r) in symbols {
            let s = image.size
            // 画素の位置にそろえて、ドットがにじまないようにする
            let x = (round((r.midX - s.width / 2) * scale)) / scale
            let y = (round((r.midY - s.height / 2) * scale)) / scale
            image.draw(in: CGRect(x: x, y: y, width: s.width, height: s.height))
        }
    }
}
