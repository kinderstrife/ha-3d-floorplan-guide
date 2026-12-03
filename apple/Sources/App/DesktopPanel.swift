#if os(macOS)
import AppKit
import ServiceManagement
import SwiftUI

/// Where the panel can snap to. The raw values are also the names used for "position" in the config.
enum Spot: String, CaseIterable {
    case topLeft = "top-left", top, topRight = "top-right", left, center, right, bottomLeft = "bottom-left", bottom, bottomRight = "bottom-right"
    var title: String { rawValue.replacingOccurrences(of: "-", with: " ").capitalized }
    /// Bottom-left origin inside the area left over by the menu bar and Dock.
    func origin(_ s: NSSize, in v: NSRect, margin m: CGFloat) -> NSPoint {
        let n = rawValue
        let x = n.contains("left") ? v.minX + m : n.contains("right") ? v.maxX - s.width - m : v.midX - s.width / 2
        let y = n.hasPrefix("top") ? v.maxY - s.height - m : n.hasPrefix("bottom") ? v.minY + m : v.midY - s.height / 2
        return NSPoint(x: x.rounded(), y: y.rounded())
    }
}

/// Transparent panel on the desktop, behind every window. Clicks pass straight through unless you're moving it.
@MainActor final class PanelModel: ObservableObject {
    @Published var snap = Snapshot(error: "Loading…")
    @Published var moving = false
    @Published var medium = UserDefaults.standard.object(forKey: "panelMedium") as? Bool ?? (Config.shared.panel?.size == "medium")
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
    private(set) var window: NSPanel?
    private var timer: Timer?
    @Published var loginOn = SMAppService.mainApp.status == .enabled
    @Published var loginNote = ""

    func applicationDidFinishLaunching(_ n: Notification) {
        let w = NSPanel(contentRect: NSRect(origin: NSPoint(x: 60, y: 120), size: model.frame), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.hidesOnDeactivate = false; w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        w.contentView = NSHostingView(rootView: PanelView(model: model))
        window = w
        if !w.setFrameUsingName("FloorplanPanel") { placeDefault() }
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
        guard let w = window, !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(w.frame) }) else { return }
        place(Spot(rawValue: Config.shared.panel?.position ?? "") ?? .right, on: NSScreen.screens.first)
    }
    /// Snap to a corner, edge or the middle of a display (the one the panel is on, unless given).
    func place(_ spot: Spot, on screen: NSScreen? = nil) {
        guard let w = window, let v = (screen ?? w.screen ?? NSScreen.screens.first)?.visibleFrame else { return }
        w.setFrameOrigin(spot.origin(w.frame.size, in: v, margin: CGFloat(Config.shared.panel?.margin ?? 24)))
        w.saveFrame(usingName: "FloorplanPanel")
    }
    /// The config's x, y (points from the main display's top left), else its position, else the right-hand side.
    func placeDefault() {
        guard let w = window, let f = NSScreen.screens.first else { return }
        guard let x = Config.shared.panel?.x, let y = Config.shared.panel?.y else { return place(Spot(rawValue: Config.shared.panel?.position ?? "") ?? .right, on: f) }
        w.setFrameTopLeftPoint(NSPoint(x: f.frame.minX + x, y: f.frame.maxY - y))
        keepOnScreen()
        w.saveFrame(usingName: "FloorplanPanel")
    }
    /// Ready to paste into the config's "panel".
    var positionText: String {
        guard let w = window, let f = NSScreen.screens.first?.frame else { return "" }
        return "\"x\": \(Int(w.frame.minX - f.minX)), \"y\": \(Int(f.maxY - w.frame.maxY))"
    }
    func copyPosition() { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(positionText, forType: .string) }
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
        Menu("Position") {
            ForEach(Spot.allCases, id: \.self) { s in Button(s.title) { panel.place(s) } }
            if NSScreen.screens.count > 1 {
                Divider()
                ForEach(NSScreen.screens, id: \.self) { d in Menu(d.localizedName) { ForEach(Spot.allCases, id: \.self) { s in Button(s.title) { panel.place(s, on: d) } } } }
            }
            Divider()
            Button("Reset to default") { panel.placeDefault() }
            Button("Copy position") { panel.copyPosition() }
        }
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
