import SwiftUI
import UIKit

/// レトロテーマ用のドット絵(このアプリのために描いたもの)。
/// 1 文字が 1 ドット。"." は透明、それ以外の文字はドットの色の種類を表す。
/// Android 版(PixelArt.kt)と同じデータ。
enum PixelArt {
    /// 数字 1〜8(7×9 ドット、縦の線は 2 ドットの太さ)
    static let digits: [[String]] = [
        ["..##...", ".###...", "####...", "..##...", "..##...", "..##...", "..##...", "..##...", "######."],
        [".#####.", "##...##", ".....##", "....##.", "..###..", ".##....", "##.....", "##.....", "#######"],
        ["######.", ".....##", ".....##", "..####.", ".....##", ".....##", ".....##", "##...##", ".#####."],
        ["...###.", "..####.", ".##.##.", "##..##.", "##..##.", "#######", "....##.", "....##.", "....##."],
        ["#######", "##.....", "##.....", "######.", ".....##", ".....##", ".....##", "##...##", ".#####."],
        ["..####.", ".##....", "##.....", "######.", "##...##", "##...##", "##...##", "##...##", ".#####."],
        ["#######", "##...##", ".....##", "....##.", "...##..", "..##...", "..##...", "..##...", "..##..."],
        [".#####.", "##...##", "##...##", ".#####.", "##...##", "##...##", "##...##", "##...##", ".#####."],
    ]

    /// 旗(F:布、P:棒と台)
    static let flag = [
        "...FFF...",
        "...FFFFF.",
        "...FFFFFF",
        "...FFFFF.",
        "...FFF...",
        "...PP....",
        "...PP....",
        ".PPPPPP..",
        "PPPPPPPP.",
    ]

    /// 地雷(M:本体、W:光)
    static let mine = [
        "....M....",
        ".M.MMM.M.",
        "..MMMMM..",
        ".MMWWMMM.",
        "MMMWWMMMM",
        ".MMMMMMM.",
        "..MMMMM..",
        ".M.MMM.M.",
        "....M....",
    ]

    /// 間違った旗の×(X)
    static let cross = [
        "##.....##",
        "###...###",
        ".###.###.",
        "..#####..",
        "...###...",
        "..#####..",
        ".###.###.",
        "###...###",
        "##.....##",
    ]

    /// 顔ボタン(#:線、Y:顔、K:サングラス、W:光)。ふつう・クリア・ゲームオーバー
    static let faceSmile = [
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#YYY#YYY#YYY#.",
        "#YYYY#YYY#YYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYY#YYYYY#YYY#",
        ".#YYY#####YYY#.",
        ".#YYYYYYYYYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    ]
    static let faceWon = [
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#############.",
        "#YKKWKYYYKKWKY#",
        "#YYKKYYYYYKKYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYY#YYYYY#YYY#",
        ".#YYY#####YYY#.",
        ".#YYYYYYYYYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    ]
    static let faceLost = [
        ".....#####.....",
        "...##YYYYY##...",
        "..#YYYYYYYYY#..",
        ".#YYYYYYYYYYY#.",
        ".#Y#Y#YYY#Y#Y#.",
        "#YYY#YYYYY#YYY#",
        "#YY#Y#YYY#Y#YY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYYYYYYYYYY#",
        "#YYYYY###YYYYY#",
        ".#YYY#YYY#YYY#.",
        ".#YYYY###YYYY#.",
        "..#YYYYYYYYY#..",
        "...##YYYYY##...",
        ".....#####.....",
    ]

    /// 盤面コードの巻物(#:線、P:紙、I:書かれた文字、S:きらめき)
    static let scroll = [
        ".#########.....",
        "#PPPPPPPPP#....",
        ".#########..S..",
        ".#PPPPPPP#..S..",
        ".#PIIIIIP#.SSS.",
        ".#PPPPPPP#SSSSS",
        ".#PIIIIPP#.SSS.",
        ".#PPPPPPP#..S..",
        ".#PIIIIIP#..S..",
        ".#PPPPPPP#.....",
        ".#########.....",
        "#PPPPPPPPP#....",
        ".#########.....",
    ]

    /// 巻物の紙の色
    static let parchment = UIColor(hex: 0xF3E3B3)

    /// 顔のドット絵の色
    static let faceYellow = UIColor(hex: 0xF2C21B)

    /// 1 マス = 14 ドット、立体の縁 = 2 ドット
    static let cellDots: CGFloat = 14
    static let bevelDots = 2

    /// マスの大きさから、1 ドットの大きさ(画面の画素の整数倍)を決める
    static func dot(forCell size: CGFloat, scale: CGFloat) -> CGFloat {
        max(1, floor(size * scale / cellDots)) / scale
    }

    /// ドット絵を画像にする(拡大してもぼやけないよう、画素の位置にそろえて塗る)
    static func image(_ art: [String], dot: CGFloat, scale: CGFloat, color: (Character) -> UIColor) -> UIImage {
        let columns = art.map(\.count).max() ?? 0
        let size = CGSize(width: CGFloat(columns) * dot, height: CGFloat(art.count) * dot)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cg = context.cgContext
            cg.setShouldAntialias(false)
            for (y, line) in art.enumerated() {
                for (x, ch) in line.enumerated() where ch != "." {
                    cg.setFillColor(color(ch).cgColor)
                    cg.fill(CGRect(x: CGFloat(x) * dot, y: CGFloat(y) * dot, width: dot, height: dot))
                }
            }
        }
    }

    /// 2 枚の画像を重ねる(間違った旗:地雷の上に ×)
    static func overlay(_ base: UIImage, _ top: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = base.scale
        return UIGraphicsImageRenderer(size: base.size, format: format).image { _ in
            base.draw(at: .zero)
            top.draw(at: .zero)
        }
    }

    /// ドットの階段になった立体の縁。左上(明るい側)と右下(暗い側)を別々の Path に足す
    static func addBevel(light: CGMutablePath, dark: CGMutablePath, rect r: CGRect, dot: CGFloat, dots: Int) {
        for i in 0..<dots {
            let o = CGFloat(i) * dot
            // 上の i 段目と左の i 列目(右端・下端の i ドット手前まで)
            light.addRect(CGRect(x: r.minX, y: r.minY + o, width: r.width - o, height: dot))
            light.addRect(CGRect(x: r.minX + o, y: r.minY, width: dot, height: r.height - o))
            // 下の i 段目と右の i 列目
            dark.addRect(CGRect(x: r.minX + o + dot, y: r.maxY - o - dot, width: r.width - o - dot, height: dot))
            dark.addRect(CGRect(x: r.maxX - o - dot, y: r.minY + o + dot, width: dot, height: r.height - o - dot))
        }
    }

    // MARK: 電光表示

    /// 9×15 ドットの 7 つの棒(a〜g)。棒ごとのドットの位置(列, 行)
    static let segments: [(Character, [(Int, Int)])] = {
        func row(_ r: Int, _ from: Int, _ to: Int) -> [(Int, Int)] { (from...to).map { ($0, r) } }
        func col(_ c: Int, _ from: Int, _ to: Int) -> [(Int, Int)] { (from...to).map { (c, $0) } }
        return [
            ("a", row(0, 1, 7) + row(1, 2, 6)),
            ("b", col(8, 1, 6) + col(7, 2, 5)),
            ("c", col(8, 8, 13) + col(7, 9, 12)),
            ("d", row(14, 1, 7) + row(13, 2, 6)),
            ("e", col(0, 8, 13) + col(1, 9, 12)),
            ("f", col(0, 1, 6) + col(1, 2, 5)),
            ("g", row(6, 2, 6) + row(7, 1, 7) + row(8, 2, 6)),
        ]
    }()
    static let segmentColumns = 9
    static let segmentRows = 15
    static let segmentsOn: [Character: String] = [
        "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc",
        "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g",
    ]
}

/// ドットで組んだ 7 つの棒の電光表示(レトロのカウンター)。消えている棒もうっすら見せる
struct SegmentDisplay: View {
    let text: String
    let color: UIColor
    var dot: CGFloat = 2

    var body: some View {
        let gap = 2
        let characters = Array(text)
        let columns = characters.count * PixelArt.segmentColumns + max(characters.count - 1, 0) * gap
        Canvas { context, _ in
            let lit = Color(color)
            let dim = Color(color).opacity(0.16)
            for (i, ch) in characters.enumerated() {
                let on = PixelArt.segmentsOn[ch] ?? ""
                let x0 = CGFloat(i * (PixelArt.segmentColumns + gap)) * dot
                for (name, dots) in PixelArt.segments {
                    var path = Path()
                    for (x, y) in dots {
                        path.addRect(CGRect(x: x0 + CGFloat(x) * dot, y: CGFloat(y) * dot, width: dot, height: dot))
                    }
                    context.fill(path, with: .color(on.contains(name) ? lit : dim))
                }
            }
        }
        .frame(width: CGFloat(columns) * dot, height: CGFloat(PixelArt.segmentRows) * dot)
    }
}

// MARK: - 盤面コードのアイコン

/// 盤面コード(唱えると同じ盤面がよみがえる呪文)のアイコン。文字の書かれた巻物と、きらめき。
/// モダンは光る線画、レトロはドット絵。Android 版(ScrollIcon.kt)と同じ形
struct ScrollIcon: View {
    let palette: ThemePalette

    var body: some View {
        if palette.isBeveled {
            Image(uiImage: PixelArt.image(PixelArt.scroll, dot: 2, scale: UIScreen.main.scale) { ch in
                switch ch {
                case "P": return PixelArt.parchment
                case "S": return palette.accent
                default: return palette.mine
                }
            })
            .interpolation(.none)
        } else {
            ZStack {
                ScrollLines().stroke(style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                Sparkle().fill()
            }
            .foregroundStyle(Color(palette.accent))
            .frame(width: 26, height: 26)
        }
    }

    /// 巻物の線(24×24 の座標)
    private struct ScrollLines: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.addRoundedRect(in: CGRect(x: 2, y: 2.5, width: 15, height: 4), cornerSize: CGSize(width: 2, height: 2))
            p.addRoundedRect(in: CGRect(x: 2, y: 17.5, width: 15, height: 4), cornerSize: CGSize(width: 2, height: 2))
            p.move(to: CGPoint(x: 4, y: 6.5)); p.addLine(to: CGPoint(x: 4, y: 17.5))
            p.move(to: CGPoint(x: 15, y: 6.5)); p.addLine(to: CGPoint(x: 15, y: 17.5))
            p.move(to: CGPoint(x: 7, y: 10.2)); p.addLine(to: CGPoint(x: 12, y: 10.2))
            p.move(to: CGPoint(x: 7, y: 13.8)); p.addLine(to: CGPoint(x: 10.5, y: 13.8))
            return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
        }
    }

    /// きらめき(24×24 の座標)
    private struct Sparkle: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 19.5, y: 7.5))
            p.addQuadCurve(to: CGPoint(x: 23.5, y: 12), control: CGPoint(x: 19.9, y: 11.6))
            p.addQuadCurve(to: CGPoint(x: 19.5, y: 16.5), control: CGPoint(x: 19.9, y: 12.4))
            p.addQuadCurve(to: CGPoint(x: 15.5, y: 12), control: CGPoint(x: 19.1, y: 12.4))
            p.addQuadCurve(to: CGPoint(x: 19.5, y: 7.5), control: CGPoint(x: 19.1, y: 11.6))
            p.closeSubpath()
            return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
        }
    }
}
