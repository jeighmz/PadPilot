import AppKit
import GameController

final class Driver: ObservableObject {
    @Published var settings = UserDefaults.standard.data(forKey:"profile").flatMap {
        try? JSONDecoder().decode(Settings.self,from:$0)
    } ?? Settings() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(settings),forKey:"profile") }
    }
    @Published var enabled = true {
        didSet { UserDefaults.standard.set(!enabled,forKey:"paused"); reset() }
    }
    @Published var trusted = AXIsProcessTrusted()
    @Published var launchError: String?
    @Published var connected = false
    @Published var pressed = Set<Pad>()
    @Published var sticks = [CGPoint.zero, .zero]
    @Published var editing: Pad? { didSet { reset() } }
    private var pad: GCDualSenseGamepad?
    private var buttons = [Pad:GCControllerButtonInput]()
    private var edges = Edges()
    private var last = ProcessInfo.processInfo.systemUptime
    private var remainder = CGPoint.zero
    private var touch = TouchMotion()
    private var motion: Timer?
    private var running: Bool { enabled && trusted && editing == nil && connected }

    init() {
        enabled = !UserDefaults.standard.bool(forKey:"paused")
        GCController.shouldMonitorBackgroundEvents = true
        for name in [Notification.Name.GCControllerDidConnect,.GCControllerDidDisconnect] {
            NotificationCenter.default.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in self?.refresh() }
        }
        NotificationCenter.default.addObserver(forName:NSApplication.willTerminateNotification,object:nil,queue:.main) { [weak self] _ in self?.reset() }
        Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.refresh() }
        refresh()
    }

    func refresh() {
        let access = AXIsProcessTrusted()
        if trusted != access { trusted = access; reset() }
        let device = GCController.controllers().first { $0.extendedGamepad is GCDualSenseGamepad }
        let next = device?.extendedGamepad as? GCDualSenseGamepad
        guard pad !== next else { return }
        pad?.valueChangedHandler = nil
        motion?.invalidate()
        reset()
        pad = next
        connected = next != nil
        pressed = []
        sticks = [.zero,.zero]
        buttons = [:]
        edges = Edges()
        guard let p = next else { return }
        device?.handlerQueue = .main
        buttons = [.cross:p.buttonA,.circle:p.buttonB,.square:p.buttonX,.triangle:p.buttonY,
                   .l1:p.leftShoulder,.r1:p.rightShoulder,.l2:p.leftTrigger,.r2:p.rightTrigger,
                   .up:p.dpad.up,.down:p.dpad.down,.left:p.dpad.left,.right:p.dpad.right,
                   .touch:p.touchpadButton,.options:p.buttonMenu]
        buttons[.create] = p.buttonOptions
        buttons[.l3] = p.leftThumbstickButton
        buttons[.r3] = p.rightThumbstickButton
        sample()
        p.valueChangedHandler = { [weak self] _,_ in self?.sample() }
        let timer = Timer(timeInterval:1/120,repeats:true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer,forMode:.common)
        motion = timer
    }

    func reset() {
        edges.update(pressed,settings:settings,enabled:false,send:send)
        touch = TouchMotion()
        remainder = .zero
    }

    private func sample() {
        if running, settings.touchEnabled, let finger = pad?.touchpadPrimary {
            touch.sample(CGPoint(x:Double(finger.xAxis.value),y:Double(finger.yAxis.value)))
        } else { touch = TouchMotion() }
        let down = Set(buttons.compactMap { $0.value.isPressed ? $0.key : nil })
        if down != pressed {
            pressed = down
            edges.update(down,settings:settings,enabled:enabled && editing == nil && connected,send:send)
        }
    }

    private func tick() {
        guard let p = pad else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.03,now-last)
        last = now
        let axes = [p.leftThumbstick,p.rightThumbstick].map {
            response(CGPoint(x:Double($0.xAxis.value),y:Double($0.yAxis.value)),dead:settings.dead)
        }
        if sticks != axes { sticks = axes }
        guard running else { return }
        let move = axes[settings.swap ? 1 : 0], scroll = axes[settings.swap ? 0 : 1]
        let swipe = touch.take(speed:settings.touchSpeed)
        let dx = move.x * settings.speed * dt + swipe.x
        let dy = -move.y * settings.speed * dt - swipe.y
        if dx != 0 || dy != 0, var point = CGEvent(source:nil)?.location {
            point.x += dx
            point.y += dy
            let button = edges.held.last
            let type: CGEventType = button == .left ? .leftMouseDragged : button == .right ? .rightMouseDragged : button == .middle ? .otherMouseDragged : .mouseMoved
            let event = CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:point,mouseButton:button == .right ? .right : button == .middle ? .center : .left)
            event?.setIntegerValueField(.mouseEventDeltaX,value:Int64(dx.rounded()))
            event?.setIntegerValueField(.mouseEventDeltaY,value:Int64(dy.rounded()))
            event?.post(tap:.cghidEventTap)
        }
        let rate = settings.scroll * dt * (settings.reverse ? -1 : 1)
        remainder.x -= scroll.x * rate
        remainder.y += scroll.y * rate
        let x = Int32(remainder.x), y = Int32(remainder.y)
        if x != 0 || y != 0 {
            CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:2,wheel1:y,wheel2:x,wheel3:0)?.post(tap:.cghidEventTap)
            remainder.x -= Double(x); remainder.y -= Double(y)
        }
    }

    private func send(_ action: Action,_ down: Bool) {
        let button: CGMouseButton, type: CGEventType
        switch action {
        case .none: return
        case let .app(path):
            guard down, path.hasSuffix(".app") else { return }
            NSWorkspace.shared.openApplication(at:URL(fileURLWithPath:path),configuration:.init()) { [weak self] _, error in
                if let error {
                    DispatchQueue.main.async { self?.launchError = error.localizedDescription }
                }
            }
            return
        case let .website(address):
            guard down else { return }
            if let url = Action.webURL(address), NSWorkspace.shared.open(url) { return }
            launchError = "Check the website address and your default browser."
            return
        case let .key(code,flags,_):
            guard trusted else { return }
            for state in [true,false] {
                let event = CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:state)
                event?.flags = CGEventFlags(rawValue:flags)
                event?.post(tap:.cghidEventTap)
            }
            return
        case .left: button = .left; type = down ? .leftMouseDown : .leftMouseUp
        case .right: button = .right; type = down ? .rightMouseDown : .rightMouseUp
        case .middle: button = .center; type = down ? .otherMouseDown : .otherMouseUp
        }
        guard trusted || !down else { return }
        guard let point = CGEvent(source:nil)?.location else { return }
        CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:point,mouseButton:button)?.post(tap:.cghidEventTap)
    }
}
