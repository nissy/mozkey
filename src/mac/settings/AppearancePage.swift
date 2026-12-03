// Copyright 2026 Mozkey contributors.
// SPDX-License-Identifier: BSD-3-Clause
import AppKit
import SwiftUI

private struct PaletteField {
    let key: String, title: String
    let light: Int, dark: Int
    init(_ key: String, _ title: String, _ light: Int, _ dark: Int) {
        self.key = key; self.title = title; self.light = light; self.dark = dark
    }
}
private let palette = [
    PaletteField("background_color","背景色",0xffffff,0x181b20), PaletteField("text_color","文字色",0,0xe6edf3),
    PaletteField("selected_background_color","選択行の背景色",0xd1eaff,0x242b34), PaletteField("selected_border_color","選択行の枠線色",0x7facdd,0x3f4b59),
    PaletteField("border_color","枠線色",0x969696,0x323840), PaletteField("shortcut_text_color","ショートカットの文字色",0x777777,0x96a0aa),
    PaletteField("shortcut_background_color","ショートカットの背景色",0xf3f4ff,0x181b20), PaletteField("description_text_color","説明文の文字色",0x888888,0x8b949e),
    PaletteField("footer_text_color","フッターの文字色",0x4c4c4c,0xb7c0c9), PaletteField("footer_background_color","フッターの背景色",0xffffff,0x161a1f),
    PaletteField("footer_border_color","フッターの枠線色",0x606060,0x2a3037), PaletteField("scrollbar_background_color","スクロールバーの背景色",0xe0e0e0,0x1d2228),
    PaletteField("scrollbar_indicator_color","スクロールバーのつまみ色",0x7590b8,0x4b5766)]
private func rgb(_ n: Int) -> Color {
    Color(.sRGB, red: Double(n >> 16 & 255)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}
private func colorRow(_ label: String, _ key: String, _ store: SettingsStore) -> some View {
    ColorPicker(label, selection: Binding(get: { rgb(store.number(key)) }, set: { color in
        guard let c = NSColor(color).usingColorSpace(.sRGB) else { return }
        store.set(key, Int(round(c.redComponent * 255)) << 16 | Int(round(c.greenComponent * 255)) << 8 | Int(round(c.blueComponent * 255)))
    }), supportsOpacity: false)
}
private let families = NSFontManager.shared.availableFontFamilies.sorted()
private func fontRow(_ key: String, _ store: SettingsStore) -> some View {
    SettingRow("フォント") {
        Picker("フォント", selection: store.text(key)) {
            Text("既定（OS標準）").tag("")
            let saved = store.string(key)
            if !saved.isEmpty && !families.contains(saved) { Text(saved).tag(saved) }
            ForEach(families, id: \.self) { Text($0).tag($0) }
        }.labelsHidden().frame(maxWidth: 220)
    }
}
struct AppearancePage: View {
    @ObservedObject var store: SettingsStore
    @State private var window = "candidate"
    @State private var selectedStatusPreset: Int?
    @State private var statusPresets: [[String: NSObject]] = []
    @Environment(\.colorScheme) private var scheme
    private var prefix: String { window + "_window_" }
    private var ruby: Bool { window == "ruby" }
    private var fields: [PaletteField] { ruby ? [palette[0],palette[1],palette[4]] : palette }
    private let status = "conversion_status_indicator_style."
    private var currentStatusStyle: [String: NSObject] {
        store.values.filter { $0.key.hasPrefix(status) }.compactMapValues { $0 as? NSObject }
    }
    private func loadStatusPresets() {
        let defaults = store.client.appearanceDefaults().filter { $0.key.hasPrefix(status) }
            .compactMapValues { $0 as? NSObject }
        let overrides = [[:], ["shape":1,"label":2,"height":14,"opacity_percent":90,
                               "shadow_size":0,"shadow_opacity_percent":0,"shadow_distance":0],
                         ["width":84,"height":27,"font_size":13]]
        statusPresets = overrides.map { fields in
            var preset = defaults
            for (key, value) in fields { preset[status + key] = NSNumber(value: value) }
            return preset
        }
    }
    private func resolved(_ f: PaletteField, window: String) -> Int {
        let base = window + "_window_"
        switch store.number(base + "color_theme") {
        case 0: return f.light
        case 1: return f.dark
        case 2: return store.number(base + "custom_color_palette." + f.key)
        case 3 where window != "candidate": return resolved(f, window: "candidate")
        default: return scheme == .dark ? f.dark : f.light
        }
    }
    private func tint(_ i: Int) -> Color { rgb(resolved(palette[i], window: window)) }
    private var sample: some View {
        let scale = CGFloat(store.number(prefix+"size_percent"))/100
        let fontName = store.string(prefix+"font_name")
        let size = 13 * scale
        let font = fontName.isEmpty ? Font.system(size: size) : .custom(fontName, size: size)
        let radius = CGFloat(store.number(prefix+"custom_corner_radius"))
        let angle = Double(store.number(prefix+"shadow_angle_degrees")) * .pi / 180
        let distance = CGFloat(store.number(prefix+"shadow_distance"))
        let weights: [Int:Font.Weight] = [100:.ultraLight,200:.thin,300:.light,400:.regular,500:.medium,600:.semibold,700:.bold,800:.heavy,900:.black]
        let weight = weights[store.number(prefix+"font_weight")] ?? .regular
        let content = sampleContent.padding(6).frame(maxWidth: ruby ? 240 : 300)
            .foregroundColor(tint(1)).font(font.weight(weight))
        let shape = RoundedRectangle(cornerRadius: radius)
        let styled = content.background(shape.fill(tint(0))).overlay(shape.stroke(tint(4)))
        let opacity = Double(store.number(prefix+"opacity_percent")) / 100.0
        let shadowColor = Color.black.opacity(Double(store.number(prefix+"shadow_opacity_percent")) / 100.0)
        let blur = CGFloat(store.number(prefix+"shadow_size")) / 2.0
        let dx = CGFloat(Darwin.cos(angle)) * distance
        let dy = CGFloat(Darwin.sin(angle)) * distance
        return styled.opacity(opacity).shadow(color: shadowColor, radius: blur, x: dx, y: dy)
            .frame(maxWidth: .infinity, minHeight: 135)
    }
    private var sampleContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            if ruby { Text("きょうはいいてんきです").padding(.horizontal, CGFloat(store.number("ruby_window_horizontal_padding")))
                    .padding(.vertical, CGFloat(store.number("ruby_window_vertical_padding"))) }
            else {
                ForEach(0..<3, id: \.self) { i in
                    HStack {
                        Text("\(i + 1)").foregroundColor(tint(5)).padding(.horizontal, 4).background(tint(6))
                        Text(["今日はいい天気です","今日もいい天気です","今日は良い天気"][i])
                        Spacer()
                        if i == 0 { Text("変換").font(.caption).foregroundColor(tint(7)) }
                        Rectangle().fill(i == 0 ? tint(12) : tint(11)).frame(width: 3)
                    }.padding(3).background(i == 0 ? tint(2) : .clear)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(i == 0 ? tint(3) : .clear))
                }
                HStack { Text("変換候補").font(.caption); Spacer(); Text("1 / 3").font(.caption) }
                    .padding(.horizontal, 3).foregroundColor(tint(8)).background(tint(9))
                    .overlay(Rectangle().fill(tint(10)).frame(height: 1), alignment: .top)
            }
        }
    }
    var body: some View {
        Card("候補・サジェスト・ルビウィンドウの外観") {
            HStack { Spacer(); Button("初期化") {
                let defaults = store.client.appearanceDefaults()
                for (key,value) in defaults where ["candidate_window_","suggest_window_","ruby_window_"].contains(where: key.hasPrefix) { store.set(key,value) }
            }}
            Picker("ウィンドウ",selection: $window) {
                Text("候補ウィンドウ").tag("candidate"); Text("サジェストウィンドウ").tag("suggest"); Text("ルビウィンドウ").tag("ruby")
            }.labelsHidden().pickerStyle(.segmented)
            Text("プレビュー（表示例）").font(.caption)
            sample
            Divider()
            Text("外観").font(.headline)
            SettingRow("配色テーマ") {
                Picker("配色テーマ", selection: store.integer(prefix+"color_theme")) {
                    if window != "candidate" { Text("候補ウィンドウに合わせる").tag(3) }
                    Text("自動（システムテーマに合わせる）").tag(4); Text("ライト").tag(0); Text("ダーク").tag(1); Text("カスタム").tag(2)
                }.labelsHidden().fixedSize()
            }
            Group {
                NumberRow("表示サイズ",store.integer(prefix+"size_percent"),80...300,"%")
                NumberRow("角丸",store.integer(prefix+"custom_corner_radius"),0...24,"px")
                NumberRow("透明度",store.integer(prefix+"opacity_percent"),20...100,"%")
                fontRow(prefix+"font_name",store)
                SettingRow("フォントの太さ") {
                    Picker("フォントの太さ", selection: store.integer(prefix+"font_weight")) {
                        ForEach(1...9,id: \.self) { Text(["Thin","Extra Light","Light","Regular","Medium","Semi Bold","Bold","Extra Bold","Black"][$0-1]+" (\($0*100))").tag($0*100) }
                    }.labelsHidden()
                }
            }
            shadow
            if ruby { rubyPlacement }
            customPalette
        }
        indicator
    }
    @ViewBuilder private var shadow: some View {
        Divider(); Text("影").font(.headline)
        NumberRow("広がり",store.integer(prefix+"shadow_size"),0...96,"px")
        NumberRow("濃さ",store.integer(prefix+"shadow_opacity_percent"),0...100,"%")
        NumberRow("角度",store.integer(prefix+"shadow_angle_degrees"),0...359,"°")
        NumberRow("距離",store.integer(prefix+"shadow_distance"),0...96,"px")
        SettingRow("方向") {
            ForEach(Array(["↖","↑","↗","←","●","→","↙","↓","↘"].enumerated()),id: \.offset) { index,label in
                Button(label) {
                    if index == 4 { store.set(prefix+"shadow_distance",0) }
                    else {
                        store.set(prefix+"shadow_angle_degrees",[225,270,315,180,0,0,135,90,45][index])
                        if store.number(prefix+"shadow_distance")==0 { store.set(prefix+"shadow_distance",ruby ? 3 : 6) }
                    }
                }.controlSize(.small)
            }
        }
    }
    @ViewBuilder private var rubyPlacement: some View {
        Divider(); Text("ルビの余白").font(.headline)
        NumberRow("左右の余白",store.integer("ruby_window_horizontal_padding"),0...40,"px")
        NumberRow("上下の余白",store.integer("ruby_window_vertical_padding"),0...24,"px")
        NumberRow("入力文字との間隔",store.integer("ruby_window_composition_gap"),0...32,"px")
        Divider(); Text("ルビウィンドウの位置").font(.headline)
        ChoiceRow("表示方式",["入力文字に追従","入力中の画面に固定"],store.integer("ruby_window_placement_mode"))
        Group {
            NumberRow("横方向の中心",store.integer("ruby_window_fixed_x_percent"),0...100,"%")
            NumberRow("縦方向の中心",store.integer("ruby_window_fixed_y_percent"),0...100,"%")
            NumberRow("横方向の微調整",store.integer("ruby_window_fixed_offset_x"),-400...400,"px")
            NumberRow("縦方向の微調整",store.integer("ruby_window_fixed_offset_y"),-400...400,"px")
            SettingRow("定位置") { ForEach([("中央上",20),("中央",50),("中央下",70)], id: \.1) { name,y in
                Button(name) { store.set("ruby_window_fixed_x_percent",50); store.set("ruby_window_fixed_y_percent",y)
                    store.set("ruby_window_fixed_offset_x",0); store.set("ruby_window_fixed_offset_y",0) }
            }}
            NumberRow("ルビの最大幅",store.integer("ruby_window_fixed_wrap_width_percent"),40...100,"%")
        }.disabled(store.number("ruby_window_placement_mode")==0)
    }
    private var customPalette: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider(); Text("カスタム配色").font(.headline)
            ForEach(fields, id: \.key) { field in colorRow(field.title,prefix+"custom_color_palette."+field.key,store) }
            HStack {
                Button("ライト配色を読み込む") { for f in fields { store.set(prefix+"custom_color_palette."+f.key,f.light) } }
                Button("ダーク配色を読み込む") { for f in fields { store.set(prefix+"custom_color_palette."+f.key,f.dark) } }
                if window != "candidate" { Button("候補の配色を読み込む") { for f in fields { store.set(prefix+"custom_color_palette."+f.key,resolved(f, window:"candidate")) } } }
            }
        }.disabled(store.number(prefix+"color_theme") != 2)
    }
    private let statusColors = [("Mozc","mozc_color"),("Zenz処理中","zenz_pending_color"),("Zenz適用済み","zenz_color"),("入力中","reading_color"),("文字","text_color"),("枠線","border_color")]
    private let geometry: [(String,String,ClosedRange<Int>,String)] = [
        ("最小幅","width",12...240,"px"),("高さ","height",12...100,"px"),("文字サイズ","font_size",8...24,"pt"),
        ("透明度","opacity_percent",20...100,"%"),("角丸","corner_radius",0...50,"px"),("枠線の太さ","border_width",0...5,"px")]
    private let detail: [(String,String,ClosedRange<Int>,String)] = [
        ("影のぼかし","shadow_size",0...24,"px"),("影の濃さ","shadow_opacity_percent",0...100,"%"),("影の方向","shadow_angle_degrees",0...359,"°"),
        ("影の距離","shadow_distance",0...24,"px"),("水平方向の補正","offset_x",-100...100,"px"),("垂直方向の補正","offset_y",-100...100,"px"),("文字との間隔","gap",0...60,"px")]
    private func chip(_ i: Int) -> some View {
        let circle = store.number(status+"shape") == 1
        let height = CGFloat(store.number(status+"height"))
        let radius = store.number(status+"shape") == 2 ? CGFloat(store.number(status+"corner_radius")) : height / 2
        let label = store.number(status+"label")
        let text = label == 2 ? "" : (circle || label == 1 ? ["M","…","Z","あ"][i] : ["Mozc","Zenz…","Zenz","入力中"][i])
        let size = CGFloat(store.number(status+"font_size"))
        let family = store.string(status+"font_family")
        let shape = RoundedRectangle(cornerRadius: radius)
        let angle = Double(store.number(status+"shadow_angle_degrees")) * .pi / 180.0
        let distance = Double(store.number(status+"shadow_distance"))
        let color = Color.black.opacity(Double(store.number(status+"shadow_opacity_percent")) / 100.0)
        return Text(text).font(family.isEmpty ? .system(size: size, weight: .medium) : .custom(family, size: size))
            .foregroundColor(rgb(store.number(status+"text_color")))
            .frame(minWidth: circle ? height : CGFloat(store.number(status+"width")), minHeight: height)
            .background(shape.fill(rgb(store.number(status+statusColors[i].1))))
            .overlay(shape.strokeBorder(rgb(store.number(status+"border_color")), lineWidth: CGFloat(store.number(status+"border_width"))))
            .opacity(Double(store.number(status+"opacity_percent"))/100.0)
            .shadow(color: color, radius: CGFloat(store.number(status+"shadow_size")) / 2,
                    x: CGFloat(Darwin.cos(angle)*distance), y: CGFloat(Darwin.sin(angle)*distance))
    }
    private var indicator: some View {
        Card("変換状態インジケータ") {
            Toggle("未確定文字の近くに表示する",isOn: store.toggle("show_conversion_status_indicator"))
            Text("プレビュー").font(.caption)
            HStack {
                ForEach([3,0,1,2], id: \.self) { i in
                    VStack {
                        Text(statusColors[i].0).font(.caption).foregroundStyle(.secondary)
                        chip(i)
                    }.frame(maxWidth: .infinity)
                }
            }.padding(.vertical, 8)
            VStack(alignment: .leading,spacing: 10) {
                Divider(); Text("基本").font(.headline)
                SettingRow("プリセット") {
                    let preset = selectedStatusPreset ?? statusPresets.firstIndex(of: currentStatusStyle) ?? -1
                    Picker("プリセット", selection: Binding(get: { preset }, set: { selectedStatusPreset = $0 })) {
                        Text("カスタム").tag(-1); Text("標準").tag(0); Text("ミニマル").tag(1); Text("詳細").tag(2)
                    }.labelsHidden()
                    Button("適用") {
                        if statusPresets.indices.contains(preset) {
                            for (key, value) in statusPresets[preset] { store.set(key, value) }
                            selectedStatusPreset = nil
                        }
                    }.disabled(!statusPresets.indices.contains(preset))
                }
                ChoiceRow("形状",["カプセル","円形","角丸四角形"],store.integer(status+"shape"))
                ChoiceRow("ラベル",["名称を表示","記号のみ","色のみ"],store.integer(status+"label"))
                ChoiceRow("表示位置",["自動（重なりを回避）","ルビの横","ルビの上","未確定文字の上","未確定文字の下"],store.integer(status+"placement"))
                fontRow(status+"font_family",store)
                Group {
                    Divider(); Text("状態別の色").font(.headline)
                    ForEach(statusColors,id: \.1) { name,key in colorRow(name,status+key,store) }
                    Divider(); Text("サイズと外観").font(.headline)
                    ForEach(geometry,id: \.1) { label,key,range,unit in NumberRow(label,store.integer(status+key),range,unit) }
                    Divider(); Text("影と位置の微調整").font(.headline)
                    ForEach(detail,id: \.1) { label,key,range,unit in NumberRow(label,store.integer(status+key),range,unit) }
                }
            }.disabled(!store.bool("show_conversion_status_indicator"))
        }.onAppear(perform: loadStatusPresets)
            .onChange(of: currentStatusStyle) { _ in selectedStatusPreset = nil }
    }
}
