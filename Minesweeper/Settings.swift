import SwiftUI
import UIKit

// MARK: - タッチ感度

enum TouchSettings {
    static let longPressKey = "longPressDuration"
    static let defaultLongPress = 0.3
    static let range: ClosedRange<Double> = 0.15...1.0
}

// MARK: - マスの大きさ

enum CellSizeOption: Int, CaseIterable, Identifiable {
    case fit, large, extraLarge

    static let key = "cellSize"
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .fit: return "標準"
        case .large: return "大"
        case .extraLarge: return "特大"
        }
    }

    /// マスの最小サイズ(pt)。画面に収まらないときは盤面をスクロールする
    var minimumSize: CGFloat {
        switch self {
        case .fit: return 0
        case .large: return 36
        case .extraLarge: return 46
        }
    }
}

// MARK: - 振動

enum HapticLevel: Int, CaseIterable, Identifiable {
    case off, weak, normal, strong

    static let key = "hapticLevel"
    static var current: HapticLevel {
        let stored = UserDefaults.standard.object(forKey: key) as? Int
        return stored.flatMap(HapticLevel.init(rawValue:)) ?? .normal
    }

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .off: return "オフ"
        case .weak: return "弱"
        case .normal: return "標準"
        case .strong: return "強"
        }
    }
}

enum Haptics {
    /// マスを開いたとき
    static func open() {
        switch HapticLevel.current {
        case .off: return
        case .weak: UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.5)
        case .normal: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .strong: UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 1.0)
        }
    }

    /// 旗を立てた/外したとき
    static func flag() {
        switch HapticLevel.current {
        case .off: return
        case .weak: UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
        case .normal: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .strong: UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1.0)
        }
    }

    /// 拡大縮小が 100% で止まったとき(振動オフのときは鳴らさない)
    static func snap() {
        guard HapticLevel.current != .off else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// クリア/ゲームオーバー
    static func result(won: Bool) {
        let level = HapticLevel.current
        guard level != .off else { return }
        UINotificationFeedbackGenerator().notificationOccurred(won ? .success : .error)
        if level == .strong {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1.0)
        }
    }
}

// MARK: - 設定画面

struct SettingsView: View {
    @AppStorage(TouchSettings.longPressKey) private var longPressDuration = TouchSettings.defaultLongPress
    @AppStorage(CellSizeOption.key) private var cellSize = CellSizeOption.fit
    @AppStorage(HapticLevel.key) private var hapticLevel = HapticLevel.normal
    @AppStorage(AppTheme.key) private var theme = AppTheme.modern
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("テーマ", selection: $theme) {
                        ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("テーマ")
                } footer: {
                    Text("モダンは緑のネオン、レトロは昔のパソコン風の見た目です。")
                }

                Section {
                    Picker("マスの大きさ", selection: $cellSize) {
                        ForEach(CellSizeOption.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("マスの大きさ")
                } footer: {
                    Text("「大」「特大」では、画面に収まらない盤面を上下左右にスクロールして遊びます。")
                }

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
                    Picker("振動", selection: $hapticLevel) {
                        ForEach(HapticLevel.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: hapticLevel) {
                        Haptics.flag() // 選んだ強さを試しに鳴らす
                    }
                } header: {
                    Text("振動")
                }

                Section {
                    Button("すべて初期値に戻す") {
                        longPressDuration = TouchSettings.defaultLongPress
                        cellSize = .fit
                        hapticLevel = .normal
                        theme = .modern
                    }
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
