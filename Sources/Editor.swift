import SwiftUI
import UniformTypeIdentifiers

struct Editor: View {
    @ObservedObject var d: Driver
    let pad: Pad
    @State var monitor: Any?
    @State var selected = Action.none

    @FocusState private var typingURL: Bool
    private var valid: Bool {
        if case let .website(text) = selected { return Action.webURL(text) != nil }
        return true
    }

    func chooseApp() {
        stop()
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.directoryURL = URL(fileURLWithPath:"/Applications")
        picker.allowsMultipleSelection = false
        if picker.runModal() == .OK, let url = picker.url { selected = .app(url.path) }
    }

    var body: some View {
        VStack(spacing:18) {
            Text(pad.rawValue).font(.title2.bold())
            Text(selected.label).lineLimit(1).truncationMode(.middle).font(.title3.monospaced()).frame(maxWidth:.infinity).padding().background(.quaternary,in:.rect(cornerRadius:12))
            HStack {
                ForEach([Action.left,.right,.middle,.none],id:\.label) { action in
                    Button(action.label) { stop(); selected = action }
                }
            }
            Button(monitor == nil ? "Record keyboard shortcut" : "Press a key or combination…") {
                if monitor != nil { stop(); return }
                monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { event in
                    guard NSApp.keyWindow?.sheetParent != nil else { return event }
                    selected = shortcut(event)
                    stop()
                    return nil
                }
            }
            Divider()
            HStack {
                Button("Open app…") { chooseApp() }
                Button("Terminal") { stop(); selected = .terminal }
                Button("Open website") {
                    stop()
                    if case .website = selected {} else { selected = .website("") }
                    typingURL = true
                }
            }
            if case let .website(text) = selected {
                TextField("example.com or https://example.com/page",text:Binding(get:{ text },set:{ selected = .website($0) }))
                    .textFieldStyle(.roundedBorder).focused($typingURL)
                if !valid && !text.isEmpty {
                    Text("Enter an HTTP or HTTPS website address.").foregroundStyle(.orange)
                }
            }
            Text("Controller output pauses while editing.").foregroundStyle(.secondary)
            Divider()
            HStack {
                Button("Use default") { stop(); selected = pad.initial }
                Spacer()
                Button("Cancel") { stop(); d.editing = nil }.keyboardShortcut(.cancelAction)
                Button("Save") { stop(); d.settings[pad] = selected; d.editing = nil }.keyboardShortcut(.defaultAction).disabled(monitor != nil || !valid)
            }
        }.padding(24).frame(width:445).onAppear { selected = d.settings[pad] }.onDisappear { stop() }
    }
    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
    func shortcut(_ e:NSEvent) -> Action {
        let mods = e.modifierFlags.intersection([.control,.option,.shift,.command])
        var label = ""
        if mods.contains(.control) { label += "⌃" }
        if mods.contains(.option) { label += "⌥" }
        if mods.contains(.shift) { label += "⇧" }
        if mods.contains(.command) { label += "⌘" }
        let names:[UInt16:String] = [36:"Return",48:"Tab",49:"Space",51:"Delete",53:"Esc",123:"←",124:"→",125:"↓",126:"↑",115:"Home",119:"End",116:"Page Up",121:"Page Down",117:"⌦"]
        let chars = e.characters(byApplyingModifiers:[])?.uppercased() ?? ""
        let fallback = chars.isEmpty || chars.unicodeScalars.first!.value >= 0xf700 ? "Key \(e.keyCode)" : chars
        label += names[e.keyCode] ?? fallback
        return .key(e.keyCode,UInt64(mods.rawValue),label)
    }
}
