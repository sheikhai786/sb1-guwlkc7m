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

let landscape = PreviewTransform(rect: [100,50,400,200], flip: false)
check(landscape.point([100,50])[0] < landscape.point([500,250])[0], "landscape preserves left and right")
check(landscape.point([100,50])[1] < landscape.point([500,250])[1], "landscape preserves top and bottom")
let flipped = PreviewTransform(rect: [100,50,400,200], flip: true)
check(flipped.point([100,50])[0] > flipped.point([500,250])[0], "optional 180 degree flip applies to all geometry")
let portrait = PreviewTransform(rect: [50,100,200,400], flip: false)
check(portrait.point([150,100])[0] > portrait.point([150,500])[0], "portrait photo and geometry share clockwise mapping")
check(abs(portrait.point([150,300])[0]-320)<0.001 && abs(portrait.point([150,300])[1]-164)<0.001, "crop center maps to photo center")
print("TOTAL: \(count) presentation and mapping checks passed")
func recommendationFrame(score: Double = 80, scratch: Bool = false, type: String = "direct") -> Frame {
    let json = """
    {"valid":true,"reason":"fixture","prediction":[{"a":[0,0],"b":[10,0],"role":0}],"shots":[{"type":"\(type)","score":\(score),"effort":1,"scratch":\(scratch),"ball":1,"pocket":0,"lines":[{"a":[0,0],"b":[10,-10],"role":3}]}]}
    """
    return try! JSONDecoder().decode(Frame.self,from:Data(json.utf8))
}
let suggested = recommendationFrame()
check(displaySuggestion(suggested,advanced:false) != nil,"clear direct suggestion can display")
check(displaySuggestion(recommendationFrame(score:12),advanced:false) == nil,"low ranked candidate cannot be presented as useful advice")
check(displaySuggestion(recommendationFrame(scratch:true),advanced:true) == nil,"scratch-prone candidate suppressed")
check(displaySuggestion(recommendationFrame(type:"bank"),advanced:false) == nil,"experimental banks off by default")
check(displaySuggestion(recommendationFrame(type:"bank"),advanced:true) != nil,"banks require explicit advanced setting")
check(abs(alignmentDegrees(frame:suggested,shot:suggested.shots![0])! + 45) < 0.001,"alignment compares actual cue direction with proposed direction")
print("TOTAL: \(count) presentation, mapping and suggestion checks passed")
