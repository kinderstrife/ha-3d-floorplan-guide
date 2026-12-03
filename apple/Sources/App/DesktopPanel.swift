#if os(macOS)
import AppKit
import ServiceManagement
import SwiftUI

/// Transparent panel on the desktop, behind every window. Clicks pass straight through unless you're moving it.
@MainActor final class PanelModel: ObservableObject {
    @Published var snap = Snapshot(error: "Loading…")
    @Published var moving = false
    @Published var medium = UserDefaults.standard.bool(forKey: "panelMedium")
    var frame: NSSize { medium ? NSSize(width: 345, height: 163) : NSSize(width: 345, height: 372) }
}

struct PanelView: View {
    @ObservedObject var model: PanelModel
    var body: some View {
        HomeWidgetView(s: model.snap, size: model.medium ? .medium : .large, ink: .white, clear: true).padding(16).frame(width: model.frame.width, height: model.frame.height)
            .shadow(color: .black.opacity(model.snap.error == nil ? 0 : 0.6), radius: 3)
            .background { if model.moving { RoundedRectangle(cornerRadius: 22).fill(.black.opacity(0.25)).overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))) } }
    }
}

@MainActor final class PanelController: NSObject, NSApplicationDelegate, ObservableObject {
    let model = PanelModel()
    private var window: NSPanel?
    private var timer: Timer?
    @Published var loginOn = SMAppService.mainApp.status == .enabled
    @Published var loginNote = ""

    func applicationDidFinishLaunching(_ n: Notification) {
        let w = NSPanel(contentRect: NSRect(origin: NSPoint(x: 60, y: 120), size: model.frame), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.hidesOnDeactivate = false; w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        w.contentView = NSHostingView(rootView: PanelView(model: model))
        window = w
        if !w.setFrameUsingName("FloorplanPanel"), let v = NSScreen.main?.visibleFrame { w.setFrameOrigin(NSPoint(x: v.maxX - 385, y: v.midY - 186)) }
        w.setFrameAutosaveName("FloorplanPanel")
        // one-off placement: open Floorplan.app --args -panelTopLeft "x,y" (points from the main screen's top left)
        if let t = UserDefaults.standard.string(forKey: "panelTopLeft")?.split(separator: ",").compactMap({ Double($0) }), t.count == 2, let f = NSScreen.screens.first?.frame {
            w.setFrameTopLeftPoint(NSPoint(x: f.minX + t[0], y: f.maxY - t[1]))
        }
        fit()
        setMoving(false)
        w.orderFrontRegardless()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.refresh() } }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.refresh() } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.keepOnScreen() } }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { false }
    func application(_ a: NSApplication, open urls: [URL]) { openFloorplan() }
    func refresh() { Task { model.snap = await HA.load() } }
    func setMoving(_ on: Bool) {
        model.moving = on
        guard let w = window else { return }
        w.ignoresMouseEvents = !on
        w.isMovableByWindowBackground = on
        w.level = on ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)     // above the wallpaper, below icons and windows
        w.orderFrontRegardless()
        if !on { w.saveFrame(usingName: "FloorplanPanel") }
    }
    func setMedium(_ on: Bool) {
        model.medium = on
        UserDefaults.standard.set(on, forKey: "panelMedium")
        fit()
    }
    private func fit() {                       // keep the top-left corner where it is
        guard let w = window else { return }
        let top = w.frame.maxY, s = model.frame
        w.setFrame(NSRect(x: w.frame.minX, y: top - s.height, width: s.width, height: s.height), display: true)
        keepOnScreen()
        w.saveFrame(usingName: "FloorplanPanel")
    }
    private func keepOnScreen() {
        guard let w = window, let v = NSScreen.main?.visibleFrame, !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(w.frame) }) else { return }
        w.setFrameOrigin(NSPoint(x: v.maxX - 385, y: v.midY - 186))
    }
    func setLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginNote = "" } catch { loginNote = "Couldn't change Open at Login" }
        loginOn = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval { loginNote = "Allow it in System Settings → Login Items" }
    }
    func openFloorplan() {
        let ws = NSWorkspace.shared
        if let app = URL(string: "homeassistant://navigate" + Config.shared.dashboard), ws.urlForApplication(toOpen: app) != nil { ws.open(app) }
        else if let b = Store.get("url"), let u = URL(string: b + Config.shared.dashboard) { ws.open(u) }
    }
}

struct PanelMenu: View {
    @ObservedObject var panel: PanelController
    @ObservedObject var model: PanelModel
    @Environment(\.openWindow) var openWindow
    init(panel: PanelController) { self.panel = panel; model = panel.model }
    var body: some View {
        Button("Open floorplan") { panel.openFloorplan() }
        Button("Refresh now") { panel.refresh() }
        Button(model.moving ? "Done moving" : "Move panel…") { panel.setMoving(!model.moving) }
        Picker("Size", selection: Binding(get: { model.medium }, set: { panel.setMedium($0) })) { Text("Medium").tag(true); Text("Large").tag(false) }.pickerStyle(.inline)
        Divider()
        Toggle("Open at login", isOn: Binding(get: { panel.loginOn }, set: { panel.setLogin($0) }))
        if !panel.loginNote.isEmpty { Text(panel.loginNote) }
        Button("Settings…") { openWindow(id: "setup"); NSApp.activate(ignoringOtherApps: true) }
        Divider()
        Button("Quit \(Config.shared.name)") { NSApp.terminate(nil) }
    }
}
#endif
