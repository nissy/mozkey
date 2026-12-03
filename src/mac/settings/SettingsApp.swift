// Copyright 2026 Mozkey contributors.
// SPDX-License-Identifier: BSD-3-Clause
import AppKit
import SwiftUI
import SettingsBridge

final class SettingsStore: ObservableObject {
    @Published var requestsExternalDictionary = false
    let client = MKSettingsClient()
    @Published private(set) var values: [String: Any] = [:]
    @Published var error: String?
    private var baseline: [String: Any] = [:]
    private var resetPending = false
    @Published private(set) var loaded = false

    init() { reload() }

    func reload() {
        guard let current = client.load() else {
            loaded = false
            error = "設定サーバーから読み込めませんでした。"
            return
        }
        accept(current)
    }
    private func accept(_ current: [String: Any]) {
        baseline = current
        values = current
        resetPending = false
        loaded = true
        error = nil
    }
    func reset() {
        baseline = client.defaults()
        values = baseline
        resetPending = true
    }
    private var changes: [String: Any] {
        values.filter { key, value in
            guard let previous = baseline[key] as? NSObject else { return true }
            return !previous.isEqual(value)
        }
    }
    var dirty: Bool { resetPending || !changes.isEmpty }
    @discardableResult func save() -> Bool {
        guard loaded else { return false }
        guard dirty else { return true }
        var patch = changes
        if patch["use_auto_conversion"] != nil && bool("use_auto_conversion") { patch["direct_commit_key"] = 0 }
        if patch["use_direct_commit"] != nil && bool("use_direct_commit") { patch["auto_conversion_key"] = 0 }
        if let failure = client.save(patch, reset: resetPending) {
            error = failure
            return false
        }
        accept(client.values())
        return true
    }
    func set(_ key: String, _ value: Any) {
        values[key] = value
        if value as? Bool == true {
            switch key {
            case "use_live_conversion": values["use_auto_conversion"] = false
            case "use_direct_commit":
                values["use_auto_conversion"] = false
            case "use_auto_conversion":
                values["use_live_conversion"] = false
                values["use_direct_commit"] = false
            default: break
            }
        }
    }
    func bool(_ key: String) -> Bool { (values[key] as? NSNumber)?.boolValue ?? false }
    func number(_ key: String) -> Int { (values[key] as? NSNumber)?.intValue ?? 0 }
    func string(_ key: String) -> String { values[key] as? String ?? "" }
    func rows(_ key: String) -> [[String: Any]] { values[key] as? [[String: Any]] ?? [] }
    func table(_ key: String) -> String { decodeTable(string(key)) }
    func toggle(_ key: String, inverted: Bool = false) -> Binding<Bool> {
        Binding(get: { self.bool(key) != inverted }, set: { self.set(key, $0 != inverted) })
    }
    func integer(_ key: String) -> Binding<Int> {
        Binding(get: { self.number(key) }, set: { self.set(key, $0) })
    }
    func text(_ key: String) -> Binding<String> {
        Binding(get: { self.string(key) }, set: { self.set(key, $0) })
    }
    func action(_ name: String) {
        if !client.performAction(name) { error = "操作を完了できませんでした。" }
    }
}

func decodeTable(_ encoded: String) -> String {
    Data(base64Encoded: encoded).flatMap { String(data: $0, encoding: .utf8) } ?? ""
}
func encodeTable(_ text: String) -> String { Data(text.utf8).base64EncodedString() }

@main
enum SettingsApplication {
    static func main() {
        MKInitialize()
        let app = NSApplication.shared
        let delegate = SettingsDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.finishLaunching()
        delegate.showWindow()
        withExtendedLifetime(delegate) { app.run() }
    }
}

private final class SettingsDelegate: NSObject, NSApplicationDelegate {
    private lazy var store = SettingsStore()
    private var pendingExternalDictionary = false
    private var window: NSWindow?
    func application(_ sender: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme == "mozkey-settings" && $0.host == "external-dictionary" }) else { return }
        pendingExternalDictionary = true
        if let window { store.requestsExternalDictionary = true; pendingExternalDictionary = false; window.makeKeyAndOrderFront(nil) }
    }
    func showWindow() {
        let bar = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "環境設定を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let appItem = NSMenuItem()
        bar.addItem(appItem)
        appItem.submenu = appMenu
        let edit = NSMenu(title: "編集")
        for (title, selector, key) in [("取り消す", "undo:", "z"), ("やり直す", "redo:", "Z"),
            ("カット", "cut:", "x"), ("コピー", "copy:", "c"), ("ペースト", "paste:", "v"), ("すべてを選択", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        let editItem = NSMenuItem()
        bar.addItem(editItem)
        editItem.submenu = edit
        appItem.submenu?.title = "Mozkey 環境設定"
        NSApp.mainMenu = bar
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 624),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Mozkey 環境設定"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(store: store, close: { [weak window] in window?.close() }))
        window.setContentSize(NSSize(width: 900, height: 624))
        window.contentMinSize = NSSize(width: 700, height: 400)
        window.center()
        self.window = window
        if pendingExternalDictionary { store.requestsExternalDictionary = true; pendingExternalDictionary = false }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window?.makeKeyAndOrderFront(nil)
        return true
    }
}
