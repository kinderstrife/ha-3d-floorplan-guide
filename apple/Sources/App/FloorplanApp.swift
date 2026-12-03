import SwiftUI
import WidgetKit

@main struct FloorplanApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(PanelController.self) var panel
    var body: some Scene {
        MenuBarExtra(Config.shared.name, systemImage: "house.fill") { PanelMenu(panel: panel) }
        Window(Config.shared.name, id: "setup") { SetupView() }.defaultLaunchBehavior(.suppressed).handlesExternalEvents(matching: [])
    }
    #else
    var body: some Scene { WindowGroup { SetupView() } }
    #endif
}

struct SetupView: View {
    @Environment(\.openURL) var openURL
    @State private var url = Store.get("url") ?? ""
    @State private var token = ""
    @State private var snap: Snapshot?
    @State private var note = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HomeWidgetView(s: snap ?? .sample, size: .large).padding(16).frame(width: 340, height: 356).background(backdrop, in: RoundedRectangle(cornerRadius: 22))
                if snap == nil { Text("Sample data").font(.caption).foregroundStyle(.secondary) }
                TextField("Home Assistant address", text: $url).autocorrectionDisabled()
                SecureField(Store.get("token") == nil ? "Long-lived token" : "Token saved (paste to replace)", text: $token)
                HStack {
                    Button("Save") { save() }.buttonStyle(.borderedProminent)
                    Button("Open floorplan") { open() }
                    Button("Forget", role: .destructive) {
                        Store.set("url", ""); Store.set("token", ""); url = ""; token = ""; snap = nil; note = "Removed from this device."
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }.textFieldStyle(.roundedBorder).frame(maxWidth: 380).padding()
        }
        .task { if Store.get("token") != nil { snap = await HA.load() } }
        .onOpenURL { _ in open() }
    }
    func open() {
        openURL(URL(string: "homeassistant://navigate" + Config.shared.dashboard)!) { ok in
            if !ok, let b = Store.get("url"), let u = URL(string: b + Config.shared.dashboard) { openURL(u) }
        }
    }
    func save() {
        var u = url.trimmingCharacters(in: .whitespacesAndNewlines)
        while u.hasSuffix("/") { u.removeLast() }
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Store.set("url", u), t.isEmpty || Store.set("token", t) else { note = "Couldn't save to the Keychain."; return }
        token = ""
        Task { let s = await HA.load(); snap = s; note = s.error ?? (s.stale ? "Saved, but Home Assistant didn't answer." : "Connected."); WidgetCenter.shared.reloadAllTimelines() }
    }
}
