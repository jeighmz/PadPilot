import SwiftUI

let mint = Color(red:0.39,green:0.91,blue:0.78)
let panel = Color(red:0.115,green:0.13,blue:0.17)

@main struct PadPilot: App {
    @StateObject var driver = Driver()
    var body: some Scene {
        Window("PadPilot",id:"main") {
            Dashboard(d:driver).preferredColorScheme(.dark)
        }.windowResizability(.contentSize).windowStyle(.hiddenTitleBar)
        MenuBarExtra("PadPilot",systemImage:driver.enabled ? "gamecontroller.fill" : "pause.circle") {
            Tray(d:driver)
        }
    }
}

struct Tray: View {
    @ObservedObject var d: Driver
    @Environment(\.openWindow) var open
    var body: some View {
        Text(d.connected ? "DualSense connected" : "Waiting for DualSense")
        Button("Show PadPilot") { open(id:"main"); NSApp.activate(ignoringOtherApps:true) }
        Button(d.enabled ? "Pause" : "Resume") { d.enabled.toggle() }
        Divider()
        Button("Quit PadPilot") { NSApp.terminate(nil) }
    }
}

struct Dashboard: View {
    @ObservedObject var d: Driver
    @State var confirm = false
    func link(_ pane:String) {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:"+pane)!)
    }
    var body: some View {
        VStack(spacing:16) {
            HStack(spacing:10) {
                Image(systemName:"gamecontroller.fill").font(.title).foregroundStyle(mint)
                Text("PadPilot").font(.system(size:24,weight:.bold,design:.rounded))
                Spacer()
                Circle().fill(d.connected ? mint : Color.orange).frame(width:8)
                Text(d.connected ? "DualSense connected" : "Waiting for DualSense")
                Toggle(d.enabled ? "Enabled" : "Paused",isOn:$d.enabled).toggleStyle(.switch).padding(.leading,16)
            }.fixedSize(horizontal:false,vertical:true)
            if !d.trusted {
                HStack {
                    Image(systemName:"lock.open").foregroundStyle(.orange)
                    Text("Allow PadPilot in Accessibility to control the pointer and send shortcuts.")
                    Spacer()
                    Button("Open Accessibility") {
                        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
                        link("com.apple.preference.security?Privacy_Accessibility")
                    }
                }.padding(12).background(.orange.opacity(0.1),in:.rect(cornerRadius:12))
            }
            HStack(spacing:16) {
                VStack(spacing:16) {
                    VStack(spacing:10) {
                        Controller(d:d)
                        if d.connected {
                            Text("Press a button to see it light up. Click it here to edit.").foregroundStyle(.secondary)
                        } else {
                            HStack {
                                Text("Connect via USB or hold Create + PS until the lights flash.").font(.caption)
                                Button("Bluetooth") { link("com.apple.BluetoothSettings") }
                            }
                        }
                    }.frame(maxWidth:.infinity).padding(16).background(panel,in:.rect(cornerRadius:18))
                    VStack(spacing:12) {
                        HStack {
                            Text("Motion controls").font(.headline)
                            Spacer()
                            Toggle("Swap sticks",isOn:$d.settings.swap)
                        }
                        row(d.settings.swap ? "Right · Pointer" : "Left · Pointer",$d.settings.speed,200...2400)
                        row(d.settings.swap ? "Left · Scroll" : "Right · Scroll",$d.settings.scroll,100...2000)
                        row("Dead zone",$d.settings.dead,0.04...0.4,true)
                        row("Touch speed",$d.settings.touchSpeed,200...2000).disabled(!d.settings.touchEnabled)
                        HStack {
                            Toggle("Touchpad pointer",isOn:$d.settings.touchEnabled)
                            Spacer()
                            Toggle("Reverse scrolling",isOn:$d.settings.reverse)
                        }
                    }.padding(20).background(panel,in:.rect(cornerRadius:18))
                }.frame(width:450)
                VStack(spacing:0) {
                    HStack {
                        Text("Button shortcuts").font(.headline)
                        Spacer()
                        Button("Reset all") { confirm = true }.buttonStyle(.link)
                    }.padding(18)
                    Divider()
                    ScrollView {
                        VStack(spacing:2) {
                            ForEach(Pad.allCases) { pad in
                                Button { d.editing = pad } label: {
                                    HStack {
                                        Text(pad.symbol).bold().frame(width:30,height:26).background(.white.opacity(0.08),in:.rect(cornerRadius:7))
                                        Text(pad.rawValue)
                                        Spacer()
                                        Text(d.settings[pad].label).lineLimit(1).truncationMode(.middle).foregroundStyle(d.settings[pad] == .none ? Color.secondary : mint)
                                        Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
                                    }.padding(8).background(d.pressed.contains(pad) ? mint.opacity(0.18) : .clear,in:.rect(cornerRadius:9)).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }.padding(8)
                    }
                }.frame(width:310,height:562).background(panel,in:.rect(cornerRadius:18))
            }.fixedSize(horizontal:false,vertical:true)
        }.padding(22).padding(.top,12).background(Color(red:0.065,green:0.075,blue:0.105)).tint(mint)
        .alert("Couldn’t open shortcut",isPresented:Binding(get:{ d.launchError != nil },set:{ if !$0 { d.launchError = nil } })) {
            Button("OK") { d.launchError = nil }
        } message: { Text(d.launchError ?? "") }
        .sheet(item:$d.editing) { pad in Editor(d:d,pad:pad) }
        .alert("Reset all shortcuts and stick settings?",isPresented:$confirm) {
            Button("Reset",role:.destructive) { d.reset(); d.settings = Settings() }
            Button("Cancel",role:.cancel) {}
        }
    }

    func row(_ title:String,_ value:Binding<Double>,_ range:ClosedRange<Double>,_ percent:Bool = false) -> some View {
        HStack {
            Text(title).frame(width:100,alignment:.leading)
            Slider(value:value,in:range)
            Text(percent ? "\(Int((100*value.wrappedValue).rounded()))%" : "\(Int(value.wrappedValue))").monospacedDigit().frame(width:47,alignment:.trailing)
        }
    }
}

struct Controller: View {
    @ObservedObject var d: Driver
    func key(_ pad:Pad,_ x:Double,_ y:Double,_ w:Double = 29,_ h:Double = 29) -> some View {
        Button { d.editing = pad } label: {
            Text(pad.symbol).font(.system(size:w > 30 ? 12 : 17,weight:.semibold))
                .foregroundStyle(d.pressed.contains(pad) ? Color.black : Color.white)
                .frame(width:w,height:h).background(d.pressed.contains(pad) ? mint : Color(white:0.18),in:.rect(cornerRadius:min(h/2,13)))
                .overlay(RoundedRectangle(cornerRadius:min(h/2,13)).stroke(.white.opacity(0.18)))
        }.buttonStyle(.plain).help(pad.rawValue+" · "+d.settings[pad].label).position(x:x,y:y)
    }
    var body: some View {
        ZStack {
            Path { path in
                path.move(to:CGPoint(x:86,y:55))
                path.addCurve(to:CGPoint(x:15,y:220),control1:CGPoint(x:40,y:55),control2:CGPoint(x:15,y:149))
                path.addCurve(to:CGPoint(x:104,y:191),control1:CGPoint(x:15,y:306),control2:CGPoint(x:77,y:230))
                path.addLine(to:CGPoint(x:296,y:191))
                path.addCurve(to:CGPoint(x:385,y:220),control1:CGPoint(x:323,y:230),control2:CGPoint(x:385,y:306))
                path.addCurve(to:CGPoint(x:314,y:55),control1:CGPoint(x:385,y:149),control2:CGPoint(x:360,y:55))
                path.closeSubpath()
            }.fill(LinearGradient(colors:[Color(white:0.94),Color(white:0.58)],startPoint:.top,endPoint:.bottom))
            Capsule().fill(Color(white:0.1)).frame(width:192,height:74).position(x:200,y:166)
            key(.touch,200,91,112,58)
            key(.create,127,79,19,27); key(.options,273,79,19,27)
            key(.l2,85,13,52,23); key(.r2,315,13,52,23)
            key(.l1,85,41,65,23); key(.r1,315,41,65,23)
            key(.up,80,87); key(.down,80,149); key(.left,49,118); key(.right,111,118)
            key(.triangle,320,87); key(.cross,320,149); key(.square,289,118); key(.circle,351,118)
            ForEach(0..<2,id:\.self) { i in
                let x = i == 0 ? 144.0 : 256.0
                Circle().stroke(mint.opacity(0.65),lineWidth:2).frame(width:62,height:62).position(x:x,y:166)
                key(i == 0 ? .l3 : .r3,x+10*d.sticks[i].x,166-10*d.sticks[i].y,44,44)
                Text((i == 0) != d.settings.swap ? "Pointer" : "Scroll").font(.caption.bold()).foregroundStyle(mint).position(x:x,y:220)
            }
        }.frame(width:400,height:256)
    }
}
