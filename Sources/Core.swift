import Foundation
import CoreGraphics

enum Pad: String, CaseIterable, Identifiable {
    case cross = "Cross", circle = "Circle", square = "Square", triangle = "Triangle"
    case l1 = "L1", r1 = "R1", l2 = "L2", r2 = "R2"
    case up = "D-pad up", down = "D-pad down", left = "D-pad left", right = "D-pad right"
    case l3 = "L3", r3 = "R3", touch = "Touchpad click", options = "Options", create = "Create"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .cross: return "✕"
        case .circle: return "○"
        case .triangle: return "△"
        case .square: return "□"
        case .up: return "↑"
        case .down: return "↓"
        case .left: return "←"
        case .right: return "→"
        case .touch: return "•••"
        case .options: return "≡"
        case .create: return "⁝"
        default: return rawValue
        }
    }
    var initial: Action {
        switch self {
        case .cross, .r2: return .left
        case .circle, .l2: return .right
        case .square: return .key(49,0,"Space")
        case .triangle: return .key(53,0,"Esc")
        case .l1: return .key(33,1<<20,"⌘[")
        case .r1: return .key(30,1<<20,"⌘]")
        case .up: return .key(126,0,"↑")
        case .down: return .key(125,0,"↓")
        case .left: return .key(123,0,"←")
        case .right: return .key(124,0,"→")
        case .touch: return .middle
        default: return .none
        }
    }
}

enum Action: Codable, Equatable {
    case none, left, right, middle, key(UInt16, UInt64, String)
    case app(String), website(String)
    static let terminal = Action.app("/System/Applications/Utilities/Terminal.app")

    static func webURL(_ input: String) -> URL? {
        let text = input.trimmingCharacters(in:.whitespacesAndNewlines)
        let address = text.contains("://") ? text : "https://" + text
        guard !text.isEmpty, !text.hasPrefix("/"),
              let url = URL(string:address),
              ["https","http"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty, !host.contains(" "),
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    var label: String {
        switch self {
        case let .app(path): return "Open " + URL(fileURLWithPath:path).deletingPathExtension().lastPathComponent
        case let .website(address): return Self.webURL(address)?.host ?? "Website"
        case .none: return "Unassigned"
        case .left: return "Left click"
        case .right: return "Right click"
        case .middle: return "Middle click"
        case let .key(_,_,name): return name
        }
    }
}

struct Settings: Codable {
    var bindings = [String:Action]()
    var speed = 1100.0, scroll = 750.0, dead = 0.15
    private var touchSensitivity: Double?
    private var tracking: Bool?
    var touchSpeed: Double {
        get { touchSensitivity ?? 850 }
        set { touchSensitivity = newValue }
    }
    var touchEnabled: Bool {
        get { tracking ?? true }
        set { tracking = newValue }
    }
    var swap = false, reverse = false
    subscript(_ pad: Pad) -> Action {
        get { bindings[pad.id] ?? pad.initial }
        set { bindings[pad.id] = newValue }
    }
}

func response(_ input: CGPoint, dead: Double) -> CGPoint {
    let radius = hypot(input.x,input.y)
    guard radius > dead else { return .zero }
    let fraction = (min(radius,1)-dead)/(1-dead)
    let scale = fraction * (0.18 + 0.82*fraction) / radius
    return CGPoint(x:input.x*scale,y:input.y*scale)
}

struct Edges {
    var previous = Set<Pad>()
    var held = [Action]()
    mutating func update(_ pressed: Set<Pad>, settings: Settings, enabled: Bool,
                        send: (Action,Bool)->Void) {
        let active = enabled ? pressed.map { settings[$0] } : []
        for action in held where !active.contains(action) { send(action,false) }
        held.removeAll { !active.contains($0) }
        if enabled {
            for pad in pressed.subtracting(previous) {
                let action = settings[pad]
                switch action {
                case .none: break
                case .app, .website, .key: send(action,true)
                default:
                    if !held.contains(action) { held.append(action); send(action,true) }
                }
            }
        }
        previous = pressed
    }
}

struct TouchMotion {
    private var previous: CGPoint?
    private var pending = CGPoint.zero

    mutating func sample(_ point: CGPoint) {
        guard point != .zero else { previous = nil; return }
        defer { previous = point }
        guard let last = previous else { return }
        let dx = point.x-last.x, dy = point.y-last.y
        guard hypot(dx,dy) < 0.55 else { return }
        pending.x += dx
        pending.y += dy * 0.53
    }

    mutating func take(speed: Double) -> CGPoint {
        defer { pending = .zero }
        return CGPoint(x:pending.x*speed,y:pending.y*speed)
    }
}
