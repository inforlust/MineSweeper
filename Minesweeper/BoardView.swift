import SwiftUI
import UIKit

// 盤面の表示。
// マスごとに部品を作ると 64×64(4,096マス)で重くなるため、
// 盤面は 1 枚のビューにまとめて描き、しかも「画面に見えている範囲」だけを描く。
// スクロールは UIKit の UIScrollView にまかせる。

struct BoardView: View {
    @ObservedObject var game: GameModel
    @AppStorage(TouchSettings.longPressKey) private var longPressDuration = TouchSettings.defaultLongPress
    @AppStorage(CellSizeOption.key) private var cellSizeOption = CellSizeOption.fit

    var body: some View {
        BoardRepresentable(
            board: game.board,
            minimumCellSize: cellSizeOption.minimumSize,
            longPressDuration: longPressDuration,
            onTap: { game.tap($0) },
            onLongPress: { game.longPress($0) }
        )
    }
}

private struct BoardRepresentable: UIViewRepresentable {
    let board: Board
    let minimumCellSize: CGFloat
    let longPressDuration: Double
    let onTap: (Int) -> Void
    let onLongPress: (Int) -> Void

    func makeUIView(context: Context) -> BoardScrollView {
        BoardScrollView()
    }

    func updateUIView(_ view: BoardScrollView, context: Context) {
        view.onTap = onTap
        view.onLongPress = onLongPress
        view.longPressDuration = longPressDuration
        view.update(board: board, minimumCellSize: minimumCellSize)
    }
}

// MARK: - スクロールと操作

final class BoardScrollView: UIScrollView {
    var onTap: ((Int) -> Void)?
    var onLongPress: ((Int) -> Void)?
    var longPressDuration: Double {
        get { longPress.minimumPressDuration }
        set { longPress.minimumPressDuration = newValue }
    }

    let spacing: CGFloat = 2
    let padding: CGFloat = 8
    private(set) var board: Board?
    private(set) var cellSize: CGFloat = 20

    private let canvas = BoardCanvasView()
    private let tap = UITapGestureRecognizer()
    private let longPress = UILongPressGestureRecognizer()
    private var minimumCellSize: CGFloat = 0
    private var laidOutWidth: CGFloat = -1

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        alwaysBounceVertical = false
        alwaysBounceHorizontal = false
        contentInsetAdjustmentBehavior = .never

        canvas.owner = self
        canvas.isUserInteractionEnabled = false
        canvas.isOpaque = false
        canvas.backgroundColor = .clear
        addSubview(canvas)

        tap.addTarget(self, action: #selector(handleTap(_:)))
        longPress.addTarget(self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = TouchSettings.defaultLongPress
        // 指を離した時点で長押しが成立していなければタップとして扱う
        tap.require(toFail: longPress)
        addGestureRecognizer(tap)
        addGestureRecognizer(longPress)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func update(board newBoard: Board, minimumCellSize newMinimum: CGFloat) {
        let old = board
        board = newBoard
        let shapeChanged = old?.rows != newBoard.rows
            || old?.columns != newBoard.columns
            || newMinimum != minimumCellSize
        minimumCellSize = newMinimum

        if shapeChanged {
            relayoutBoard()
            setContentOffset(CGPoint(x: -contentInset.left, y: 0), animated: false)
        }
        // タイマーが進んだだけ(盤面は同じ)のときは描き直さない
        if shapeChanged || old?.gameID != newBoard.gameID || old?.version != newBoard.version {
            canvas.setNeedsDisplay()
        }
    }

    private func relayoutBoard() {
        guard let board, bounds.width > 0 else { return }
        let columns = CGFloat(board.columns)
        let fit = min((bounds.width - padding * 2 - spacing * (columns - 1)) / columns, 40)
        // 大きい盤面でも指で押せる大きさ(20pt)は確保し、はみ出す分はスクロール
        cellSize = max(fit, minimumCellSize, 20)

        let pitch = cellSize + spacing
        contentSize = CGSize(
            width: CGFloat(board.columns) * pitch - spacing + padding * 2,
            height: CGFloat(board.rows) * pitch - spacing + padding * 2
        )
        let insetX = max((bounds.width - contentSize.width) / 2, 0)
        contentInset = UIEdgeInsets(top: 0, left: insetX, bottom: 0, right: insetX)
        laidOutWidth = bounds.width
        canvas.setNeedsDisplay()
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

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        if let index = cellIndex(at: gesture.location(in: self)) {
            onTap?(index)
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let index = cellIndex(at: gesture.location(in: self)) else { return }
        onLongPress?(index)
    }
}

// MARK: - 描画

final class BoardCanvasView: UIView {
    weak var owner: BoardScrollView?

    private static let hiddenColor = UIColor(red: 0.36, green: 0.55, blue: 0.86, alpha: 1)
    private static let numberColors: [UIColor] = [
        .systemBlue, .systemGreen, .systemRed, .systemPurple,
        .systemBrown, .systemTeal, .systemPink, .systemGray,
    ]

    /// マスの大きさが変わったときだけ作り直す、数字と記号の画像
    private var cachedSize: CGFloat = -1
    private var numberImages: [UIImage] = []
    private var flagImage: UIImage?
    private var wrongFlagImage: UIImage?
    private var mineImage: UIImage?
    private var explodedMineImage: UIImage?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: BoardCanvasView, _) in
            view.cachedSize = -1
            view.setNeedsDisplay()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func draw(_ rect: CGRect) {
        guard let owner, let board = owner.board, let context = UIGraphicsGetCurrentContext() else { return }
        let size = owner.cellSize
        let pitch = size + owner.spacing
        let padding = owner.padding
        prepareImages(for: size)

        // 盤面の座標で描く
        let origin = frame.origin
        context.translateBy(x: -origin.x, y: -origin.y)
        let area = rect.offsetBy(dx: origin.x, dy: origin.y)

        let firstColumn = max(Int(floor((area.minX - padding) / pitch)), 0)
        let lastColumn = min(Int(floor((area.maxX - padding) / pitch)), board.columns - 1)
        let firstRow = max(Int(floor((area.minY - padding) / pitch)), 0)
        let lastRow = min(Int(floor((area.maxY - padding) / pitch)), board.rows - 1)
        guard firstColumn <= lastColumn, firstRow <= lastRow else { return }

        let radius = size * 0.18
        let hiddenPath = CGMutablePath()
        let revealedPath = CGMutablePath()
        var explodedRect: CGRect?
        var symbols: [(UIImage, CGRect)] = []
        let gameOver = board.status == .lost

        for row in firstRow...lastRow {
            for column in firstColumn...lastColumn {
                let index = row * board.columns + column
                let cell = board.cells[index]
                let cellRect = CGRect(x: padding + CGFloat(column) * pitch,
                                      y: padding + CGFloat(row) * pitch,
                                      width: size, height: size)
                switch cell.state {
                case .hidden:
                    hiddenPath.addRoundedRect(in: cellRect, cornerWidth: radius, cornerHeight: radius)
                case .flagged:
                    hiddenPath.addRoundedRect(in: cellRect, cornerWidth: radius, cornerHeight: radius)
                    let image = (gameOver && !cell.isMine) ? wrongFlagImage : flagImage
                    if let image { symbols.append((image, cellRect)) }
                case .revealed:
                    if board.explodedIndex == index {
                        explodedRect = cellRect
                        if let explodedMineImage { symbols.append((explodedMineImage, cellRect)) }
                    } else {
                        revealedPath.addRoundedRect(in: cellRect, cornerWidth: radius, cornerHeight: radius)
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
        context.addPath(hiddenPath)
        context.setFillColor(Self.hiddenColor.cgColor)
        context.fillPath()
        context.addPath(revealedPath)
        context.setFillColor(UIColor.secondarySystemGroupedBackground.cgColor)
        context.fillPath()
        if let explodedRect {
            context.addPath(CGPath(roundedRect: explodedRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setFillColor(UIColor.systemRed.cgColor)
            context.fillPath()
        }

        for (image, cellRect) in symbols {
            let s = image.size
            image.draw(in: CGRect(x: cellRect.midX - s.width / 2, y: cellRect.midY - s.height / 2,
                                  width: s.width, height: s.height))
        }
    }

    /// 数字と記号を、今のマスの大きさ・ライト/ダークに合わせて一度だけ画像にしておく
    private func prepareImages(for size: CGFloat) {
        guard size != cachedSize else { return }
        cachedSize = size

        let font = UIFont.systemFont(ofSize: size * 0.6, weight: .heavy)
        let rounded = font.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size * 0.6) } ?? font
        numberImages = (1...8).map { n in
            let text = NSAttributedString(string: "\(n)", attributes: [
                .font: rounded,
                .foregroundColor: Self.numberColors[n - 1].resolvedColor(with: traitCollection),
            ])
            let renderer = UIGraphicsImageRenderer(size: text.size())
            return renderer.image { _ in text.draw(at: .zero) }
        }

        func symbol(_ name: String, scale: CGFloat, color: UIColor, weight: UIImage.SymbolWeight = .regular) -> UIImage? {
            let config = UIImage.SymbolConfiguration(pointSize: size * scale, weight: weight)
            return UIImage(systemName: name, withConfiguration: config)?
                .withTintColor(color.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal)
        }
        flagImage = symbol("flag.fill", scale: 0.5, color: .systemOrange)
        wrongFlagImage = symbol("xmark", scale: 0.55, color: .white, weight: .bold)
        mineImage = symbol("circle.hexagongrid.fill", scale: 0.55, color: .label)
        explodedMineImage = symbol("circle.hexagongrid.fill", scale: 0.55, color: .white)
    }
}
