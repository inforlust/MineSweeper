import SwiftUI
import UIKit

// 見た目のテーマ(Android 版 Theme.kt と同じ色)
// - モダン:暗い緑の地に六角形の模様、ネオンのように光る緑の線
// - レトロ:昔のパソコン風。浮き上がった灰色のマスと、琥珀色の電光表示(このアプリ独自のデザイン)

enum AppTheme: Int, CaseIterable, Identifiable {
    case modern, retro

    static let key = "appTheme"
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .modern: return "モダン"
        case .retro: return "レトロ"
        }
    }

    var palette: ThemePalette {
        switch self {
        case .modern: return .modern
        case .retro: return .retro
        }
    }
}

struct ThemePalette {
    let background: UIColor
    /// 背景の六角形の模様の線(nil なら模様なし)
    let pattern: UIColor?
    /// 背景の中央をほんのり明るくする色(nil ならなし)
    let glowCenter: UIColor?
    let panel: UIColor
    let panelBorder: UIColor
    /// 立体の縁(nil なら立体にしない)
    let bevelLight: UIColor?
    let bevelDark: UIColor?
    let text: UIColor
    let secondaryText: UIColor
    let accent: UIColor
    let onAccent: UIColor
    let counterText: UIColor
    let counterBackground: UIColor
    /// ネオンの光(マスの縁・数字・カウンター)
    let glow: Bool
    let hiddenCell: UIColor
    let hiddenBorder: UIColor
    let revealedCell: UIColor
    let revealedBorder: UIColor
    let exploded: UIColor
    let flag: UIColor
    let mine: UIColor
    let mineOnExploded: UIColor
    let wrongFlag: UIColor
    /// 数字 1〜8 の色
    let numbers: [UIColor]
    let segmentTrack: UIColor
    let segmentSelected: UIColor
    /// マスの角の丸み(マスの大きさに対する割合)
    let cornerRatio: CGFloat
    /// 盤面の数字を等幅の字体にする
    let monospacedNumbers: Bool
    let colorScheme: ColorScheme

    var isBeveled: Bool { bevelLight != nil && bevelDark != nil }

    static let modern = ThemePalette(
        background: UIColor(hex: 0x030D08),
        pattern: UIColor(hex: 0x0F3D24),
        glowCenter: UIColor(hex: 0x0B3A22),
        panel: UIColor(hex: 0x071A10),
        panelBorder: UIColor(hex: 0x2BFF88),
        bevelLight: nil,
        bevelDark: nil,
        text: UIColor(hex: 0xDFFFEA),
        secondaryText: UIColor(hex: 0x7DB898),
        accent: UIColor(hex: 0x39FF88),
        onAccent: UIColor(hex: 0x02140A),
        counterText: UIColor(hex: 0x4DFF9A),
        counterBackground: UIColor(hex: 0x010804),
        glow: true,
        hiddenCell: UIColor(hex: 0x0C2E1C),
        hiddenBorder: UIColor(hex: 0x2BFF88),
        revealedCell: UIColor(hex: 0x04120A),
        revealedBorder: UIColor(hex: 0x12452A),
        exploded: UIColor(hex: 0xFF2E55),
        flag: UIColor(hex: 0xFFE14D),
        mine: UIColor(hex: 0xB8FFD0),
        mineOnExploded: .white,
        wrongFlag: .white,
        numbers: [0x4DF3FF, 0x5CFF6E, 0xFF4D6D, 0xC77DFF, 0xFFB347, 0x2EF2C2, 0xFF6EC7, 0xD7E3DA].map { UIColor(hex: $0) },
        segmentTrack: UIColor(hex: 0x071A10),
        segmentSelected: UIColor(hex: 0x145C36),
        cornerRatio: 0.18,
        monospacedNumbers: false,
        colorScheme: .dark
    )

    static let retro = ThemePalette(
        background: UIColor(hex: 0xC4C0B6),
        pattern: nil,
        glowCenter: nil,
        panel: UIColor(hex: 0xD6D2C8),
        panelBorder: UIColor(hex: 0x8A857A),
        bevelLight: UIColor(hex: 0xF7F5EF),
        bevelDark: UIColor(hex: 0x77726A),
        text: UIColor(hex: 0x1E1C18),
        secondaryText: UIColor(hex: 0x4F4B44),
        accent: UIColor(hex: 0x1D4E9E),
        onAccent: .white,
        counterText: UIColor(hex: 0xFFB000),
        counterBackground: UIColor(hex: 0x1A1406),
        glow: false,
        hiddenCell: UIColor(hex: 0xD6D2C8),
        hiddenBorder: UIColor(hex: 0x8A857A),
        revealedCell: UIColor(hex: 0xB8B4AA),
        revealedBorder: UIColor(hex: 0x8E8A80),
        exploded: UIColor(hex: 0xE0442E),
        flag: UIColor(hex: 0xC8321E),
        mine: UIColor(hex: 0x1E1C18),
        mineOnExploded: UIColor(hex: 0x1E1C18),
        wrongFlag: UIColor(hex: 0xC8321E),
        numbers: [0x1F4FBF, 0x2E7D32, 0xC62828, 0x3F2A9E, 0x8D3B1F, 0x00838F, 0x6A1B9A, 0x424242].map { UIColor(hex: $0) },
        segmentTrack: UIColor(hex: 0xB8B4AA),
        segmentSelected: UIColor(hex: 0xE8E5DD),
        cornerRatio: 0,
        monospacedNumbers: true,
        colorScheme: .light
    )
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - 背景

struct ThemedBackground: View {
    let palette: ThemePalette

    var body: some View {
        ZStack {
            Color(palette.background)
            if let glow = palette.glowCenter {
                RadialGradient(colors: [Color(glow), .clear], center: .center, startRadius: 0, endRadius: 520)
            }
            if let pattern = palette.pattern {
                HexPattern(radius: 22)
                    .stroke(Color(pattern), lineWidth: 1)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// 六角形を敷き詰めた模様(頂点が上の六角形)
struct HexPattern: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = sqrt(3) * radius
        let rowStep = radius * 1.5
        let rows = Int(rect.height / rowStep) + 2
        let columns = Int(rect.width / width) + 2
        for row in 0..<rows {
            let y = CGFloat(row) * rowStep
            let shift = row.isMultiple(of: 2) ? 0 : width / 2
            for column in 0..<columns {
                let cx = CGFloat(column) * width + shift
                for k in 0..<6 {
                    let angle = CGFloat.pi / 3 * CGFloat(k) - .pi / 2
                    let point = CGPoint(x: cx + radius * cos(angle), y: y + radius * sin(angle))
                    if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
            }
        }
        return path
    }
}

// MARK: - パネル(カウンター・ボタン・結果表示の下地)

/// 立体の縁。raised で浮き上がり、そうでなければへこみ
struct BevelEdge: Shape {
    let topLeft: Bool
    let width: CGFloat

    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = width
        if topLeft {
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - w, y: r.minY + w))
            p.addLine(to: CGPoint(x: r.minX + w, y: r.minY + w))
            p.addLine(to: CGPoint(x: r.minX + w, y: r.maxY - w))
        } else {
            p.move(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + w, y: r.maxY - w))
            p.addLine(to: CGPoint(x: r.maxX - w, y: r.maxY - w))
            p.addLine(to: CGPoint(x: r.maxX - w, y: r.minY + w))
        }
        p.closeSubpath()
        return p
    }
}

struct ThemedPanel: ViewModifier {
    let palette: ThemePalette
    var fill: UIColor?
    var cornerRadius: CGFloat = 10
    var circle = false
    /// レトロでへこませる(カウンターなど)
    var sunken = false

    private var shape: AnyShape {
        if palette.isBeveled { return AnyShape(Rectangle()) }
        if circle { return AnyShape(Circle()) }
        return AnyShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    func body(content: Content) -> some View {
        let base = Color(fill ?? palette.panel)
        content
            .background(shape.fill(base))
            .overlay {
                if let light = palette.bevelLight, let dark = palette.bevelDark {
                    ZStack {
                        BevelEdge(topLeft: true, width: 3).fill(Color(sunken ? dark : light))
                        BevelEdge(topLeft: false, width: 3).fill(Color(sunken ? light : dark))
                    }
                    .allowsHitTesting(false)
                } else {
                    shape.stroke(Color(palette.panelBorder).opacity(0.75), lineWidth: 1)
                        .shadow(color: Color(palette.panelBorder).opacity(palette.glow ? 0.6 : 0), radius: 6)
                        .allowsHitTesting(false)
                }
            }
    }
}

extension View {
    func themedPanel(_ palette: ThemePalette, fill: UIColor? = nil, cornerRadius: CGFloat = 10,
                     circle: Bool = false, sunken: Bool = false) -> some View {
        modifier(ThemedPanel(palette: palette, fill: fill, cornerRadius: cornerRadius, circle: circle, sunken: sunken))
    }

    /// ネオンの光(モダンのときだけ)
    func neonGlow(_ palette: ThemePalette, color: UIColor, radius: CGFloat = 6) -> some View {
        shadow(color: Color(color).opacity(palette.glow ? 0.9 : 0), radius: palette.glow ? radius : 0)
    }
}

// MARK: - 切り替えボタン(テーマに合わせて描く)

struct ThemedSegments<Value: Hashable>: View {
    let palette: ThemePalette
    let options: [(value: Value, label: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(selected && palette.glow ? palette.accent : palette.text))
                        .neonGlow(palette, color: palette.accent, radius: selected ? 4 : 0)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            // モダン:選ばれている側だけ光る / レトロ:どれも出っ張ったボタンで、選ばれている側がへこむ
                            if selected || palette.isBeveled {
                                Color.clear.themedPanel(palette, fill: selected ? palette.segmentSelected : palette.panel,
                                                        cornerRadius: 8, sunken: selected)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .themedPanel(palette, fill: palette.segmentTrack, cornerRadius: 10, sunken: true)
    }
}
