import Foundation
import CoreGraphics
var s = Settings()
var edges = Edges()
var log = [String]()
func press(_ keys:Set<Pad>,_ active:Bool = true) {
    edges.update(keys,settings:s,enabled:active) { log.append($0.label+($1 ? "+" : "-")) }
}
press([.cross]); press([.cross,.r2]); press([.r2]); press([])
assert(log == ["Left click+","Left click-"])
log = []
press([.circle]); press([.circle],false); press([.circle]); press([])
assert(log == ["Right click+","Right click-"])
log = []
press([.touch]); press([],false)
assert(log == ["Middle click+","Middle click-"])
s[.cross] = .key(8,1<<20,"⌘C")
s[.circle] = .none
let decoded = try JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(s))
assert(decoded.bindings == s.bindings)
log = []
press([.cross]); press([.cross,.circle]); press([])
assert(log == ["⌘C+"])
assert(response(CGPoint(x:0.1,y:0.1),dead:s.dead) == .zero)
let diagonal = response(CGPoint(x:1,y:1),dead:s.dead)
assert(abs(hypot(diagonal.x,diagonal.y)-1) < 0.0001)
print("Input and settings tests passed")
var finger = TouchMotion()
finger.sample(CGPoint(x:0.4,y:0.7))
assert(finger.take(speed:800) == .zero)
finger.sample(CGPoint(x:0.5,y:0.5))
finger.sample(.zero)
finger.sample(CGPoint(x:-0.9,y:-0.9))
let swipe = finger.take(speed:800)
assert(abs(swipe.x-80)<0.01 && abs(swipe.y+84.8)<0.01)
assert(finger.take(speed:800) == .zero)
print("Touch movement and lift tests passed")
assert(Action.webURL(" example.com/a?q=2 ")?.absoluteString == "https://example.com/a?q=2")
for invalid in ["", "file:///tmp/test", "javascript:alert(1)", "not a url", "https://", "ftp://example.com"] {
    assert(Action.webURL(invalid) == nil, invalid)
}
s[.create] = .terminal
s[.options] = .website("example.com")
log = []
press([.create]); press([.create]); press([]); press([.options]); press([])
assert(log == ["Open Terminal+","example.com+"])
let restored = try JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(s))
assert(restored.bindings == s.bindings)
print("Launch shortcuts passed")
