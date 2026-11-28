import Foundation
var count = 0
func check(_ condition: Bool, _ name: String) {
    precondition(condition, name); count += 1; print("PASS: \(name)")
}
func frame(_ t: Double, _ valid: Bool = true, _ x: Double = 100, _ reason: String = "Approximate geometry; uncalibrated") -> Frame {
    let json = """
    {"valid":\(valid),"reason":"\(reason)","table":[0,0,200,400],"balls":[{"p":[\(x),300],"r":5,"kind":1},{"p":[100,150],"r":5,"kind":2}],"capturedAt":\(t),"shots":[],"prediction":[]}
    """
    return try! JSONDecoder().decode(Frame.self, from: Data(json.utf8))
}
var display = LivePresentation()
display.ingest(frame(10))
check(!display.canGuide(at: 10) && display.map(at: 10) == nil, "single detection cannot flash a map or advice")
display.ingest(frame(10.125));display.ingest(frame(10.25))
check(display.canGuide(at: 10.25), "three consistent frames enable advice")
display.ingest(frame(10.375, false))
check(!display.canGuide(at: 10.375), "invalid frame immediately removes all advice")
check(display.map(at: 10.375) != nil, "brief dropout retains only paused map")
for i in 0..<12 {
    display.ingest(frame(10.5+Double(i)*0.125, i % 2 == 0))
    check(!display.canGuide(at: 10.5+Double(i)*0.125), "alternating detector states never flicker advice")
}
check(display.map(at: 13) == nil, "retained map expires after two seconds")
display.ingest(frame(14));display.ingest(frame(14.125));display.ingest(frame(14.25))
check(display.canGuide(at: 14.25), "sustained recovery resumes guidance")
check(!display.canGuide(at: 15.1), "stale transport hides advice without a new message")
display.ingest(frame(14.375, true, 112))
check(!display.canGuide(at: 14.375), "moving ball removes advice")
display.ingest(frame(14.5, true, 112));display.ingest(frame(14.625, true, 112, "Waiting for balls to settle"))
check(!display.canGuide(at: 14.625), "capture-side movement gate also respected")
print("RESULT: \(count) presentation checks passed")
