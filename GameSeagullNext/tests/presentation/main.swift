import Foundation
var count = 0
func check(_ condition: Bool, _ name: String) {
    precondition(condition, name); count += 1; print("PASS: \(name)")
}
func frame(_ t: Double, _ valid: Bool = true, _ x: Double = 100, _ reason: String = "Approximate geometry; uncalibrated", _ kind: Int = 2) -> Frame {
    let json = """
    {"valid":\(valid),"reason":"\(reason)","table":[0,0,200,400],"balls":[{"p":[\(x),300],"r":5,"kind":1},{"p":[100,150],"r":5,"kind":\(kind)}],"capturedAt":\(t),"shots":[],"prediction":[]}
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
check(display.map(at: 13) != nil && !display.canGuide(at: 13), "photo remains stable after two seconds without expired guidance")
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
    {"valid":true,"reason":"fixture","guideConfidence":0.9,"railConfidence":0.8,"objectObserved":true,"guideBall":1,"objectPocket":0,"balls":[{"p":[0,0],"r":5,"kind":1},{"p":[10,0],"r":5,"kind":2}],"prediction":[{"a":[0,0],"b":[10,0],"role":0}],"shots":[{"type":"\(type)","score":\(score),"effort":1,"scratch":\(scratch),"ball":1,"pocket":0,"lines":[{"a":[0,0],"b":[10,-10],"role":3}]}]}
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

check(guideMatchesSuggestion(frame:suggested,shot:suggested.shots![0]),"matching game departure reaches selected pocket")
func altered(_ old: Frame, _ values: [String:Any]) -> Frame {
    var object: [String:Any] = ["valid":true,"reason":"fixture","guideConfidence":0.9,"railConfidence":0.8,"objectObserved":true,"guideBall":1,"objectPocket":0]
    for (key,value) in values { object[key]=value }
    return try! JSONDecoder().decode(Frame.self,from:JSONSerialization.data(withJSONObject:object))
}
check(!guideMatchesSuggestion(frame:altered(suggested,["objectPocket":-1]),shot:suggested.shots![0]),"aim proximity cannot confirm an outgoing path that misses")
check(!guideMatchesSuggestion(frame:altered(suggested,["guideBall":2]),shot:suggested.shots![0]),"hitting another object cannot confirm the selected shot")
check(!guideMatchesSuggestion(frame:altered(suggested,["objectObserved":false]),shot:suggested.shots![0]),"missing outgoing stub cannot confirm alignment")
check(!guideMatchesSuggestion(frame:altered(suggested,["guideConfidence":0.4]),shot:suggested.shots![0]),"weak game-guide detection cannot confirm alignment")
check(!guideMatchesSuggestion(frame:altered(suggested,["railConfidence":0]),shot:suggested.shots![0]),"unmeasured cushion geometry cannot confirm a pot path")
check(!guideMatchesSuggestion(frame:suggested,shot:recommendationFrame(type:"bank").shots![0]),"experimental bank cannot be labelled aligned from a direct guide")
check(displaySuggestion(altered(suggested,["railConfidence":0]),advanced:false)==nil,"unmeasured boundaries suppress suggestions")
print("TOTAL: \(count) presentation, mapping and guide alignment checks passed")

var changingColor=LivePresentation()
changingColor.ingest(frame(20,true,100,"fixture",2))
changingColor.ingest(frame(20.125,true,100,"fixture",3))
changingColor.ingest(frame(20.25,true,100,"fixture",2))
check(changingColor.canGuide(at:20.25),"solid/stripe color flicker cannot blank an otherwise stationary current aim")
print("TOTAL: \(count) presentation checks passed")

var obstruction = LivePresentation()
obstruction.ingest(frame(30));obstruction.ingest(frame(30.125));obstruction.ingest(frame(30.25))
obstruction.ingest(frame(30.375,false,100,"Viewer covers table - shrink or move it beside the rails"))
let blockedMessage = obstruction.pauseMessage(at:30.375)
check(blockedMessage.contains("Viewer covers"),"viewer obstruction gets a concrete action")
for i in 0..<18 {
    let t=30.5+Double(i)*0.125
    obstruction.ingest(frame(t,i % 3 != 2,100,i % 3 == 2 ? "Viewer covers table - shrink or move it beside the rails" : "fixture"))
    check(!obstruction.canGuide(at:t) && obstruction.pauseMessage(at:t)==blockedMessage,"intermittent frames cannot flash live advice or change obstruction message")
}
check(obstruction.map(at:90) != nil && !obstruction.canGuide(at:90),"old photo remains available while expired advice stays hidden")
check(obstruction.pauseMessage(at:90)=="Capture stopped updating","stopped transport has its own explanation")
obstruction.ingest(frame(91));obstruction.ingest(frame(91.125));obstruction.ingest(frame(91.25))
check(obstruction.canGuide(at:91.25),"three clear frames recover after an obstruction")

var motion = CaptureMotionGate()
func motionState(valid: Bool, x: Double = 100, reason: String = "fixture") -> [String:Any] {
    ["valid":valid,"reason":reason,"balls":[["p":[x,100.0]]],"prediction":[1],"shots":[1]]
}
var motionFrame=motionState(valid:true);motion.apply(to:&motionFrame)
check((motionFrame["shots"] as? [Int])?.isEmpty == true,"new motion stream starts without speculative advice")
motionFrame=motionState(valid:true);motion.apply(to:&motionFrame)
check((motionFrame["shots"] as? [Int])==[1],"stationary second sample preserves its analysis")
motionFrame=motionState(valid:false,reason:"Viewer covers table");motion.apply(to:&motionFrame)
check(motionFrame["reason"] as? String == "Viewer covers table","motion gate cannot erase the obstruction diagnosis")
motionFrame=motionState(valid:true);motion.apply(to:&motionFrame)
check(motionFrame["reason"] as? String == "Waiting for balls to settle","reacquisition resets old motion baseline")
motionFrame=motionState(valid:true,x:110);motion.apply(to:&motionFrame)
check((motionFrame["prediction"] as? [Int])?.isEmpty == true,"real movement still hides current and suggested predictions")

let lowCandidate=recommendationFrame(score:12)
let fallback=displayedLines(frame:lowCandidate,assisted:true,advanced:false)
check(fallback.count==1 && fallback.first?.role==0,"no eligible suggestion preserves current aim without invented green lines")
check(displayedLines(frame:suggested,assisted:true,advanced:false).count==2,"eligible suggestion includes the actual guide")

let compact=ViewerLayout(narrow:true)
check(compact.width/compact.height < 0.6,"side viewer emits a narrow video aspect ratio")
let viewport=compact.overview(portrait:false)
let sideMap=PreviewTransform(rect:[100,50,400,200],flip:false,viewport:viewport,rotatePortrait:false)
check(sideMap.point([100,50])[0]<sideMap.point([500,250])[0] && sideMap.point([100,50])[1]<sideMap.point([500,250])[1],"side panel preserves landscape table orientation")
let portraitMap=PreviewTransform(rect:[50,100,200,400],flip:false,viewport:compact.overview(portrait:true),rotatePortrait:false)
check(portraitMap.angle==0 && portraitMap.point([150,100])[1]<portraitMap.point([150,500])[1],"portrait table stays upright in side panel")
let crop=detailCrop(frame:frame(100),shot:nil,photoRect:[0,0,200,400])
check(crop[0]>=0 && crop[1]>=0 && crop[0]+crop[2]<=200 && crop[1]+crop[3]<=400,"contact crop stays within captured pixels")
let zoom=PreviewTransform(rect:crop,flip:false,viewport:compact.detail,rotatePortrait:false)
let center=[crop[0]+crop[2]/2,crop[1]+crop[3]/2]
check(abs(zoom.point(center)[0]-160)<0.001 && abs(zoom.point(center)[1]-344)<0.001,"close-up image and line center share identical mapping")
check(compact.detail[1]+compact.detail[3]<compact.statusY,"close-up cannot overlap status text")
print("TOTAL: \(count) presentation, capture and layout checks passed")

// Final audit: three genuinely fresh observations are required after a gap.
var gapRecovery=LivePresentation()
gapRecovery.ingest(frame(100));gapRecovery.ingest(frame(100.125));gapRecovery.ingest(frame(100.25))
check(gapRecovery.canGuide(at:100.25),"audit baseline has live guidance")
gapRecovery.ingest(frame(110))
check(!gapRecovery.canGuide(at:110),"one sample after a long capture gap cannot restore guidance")
gapRecovery.ingest(frame(110.125));gapRecovery.ingest(frame(110.25))
check(gapRecovery.canGuide(at:110.25),"three fresh post-gap samples restore guidance")
var duplicates=LivePresentation()
duplicates.ingest(frame(120));duplicates.ingest(frame(120));duplicates.ingest(frame(120))
check(!duplicates.canGuide(at:120),"duplicate timestamps cannot masquerade as three observations")
duplicates.ingest(frame(119))
check(!duplicates.canGuide(at:120),"out-of-order timestamp invalidates tracking")

gapRecovery.invalidate(reason:"Capture disconnected")
check(!gapRecovery.canGuide(at:110.25) && gapRecovery.pauseMessage(at:110.25)=="Capture disconnected","disconnect hides advice immediately with a clear status")
check(gapRecovery.map(at:110.25) != nil,"disconnect retains photo only")
gapRecovery.ingest(frame(110.375));gapRecovery.ingest(frame(110.5))
check(!gapRecovery.canGuide(at:110.5),"reconnect cannot reuse pre-disconnect stabilization")
gapRecovery.ingest(frame(110.625))
check(gapRecovery.canGuide(at:110.625),"reconnect succeeds after three fresh observations")
let combinationLines = [LineView(a:[10,80],b:[10,60],role:3),LineView(a:[10,50],b:[50,20],role:3),LineView(a:[50,10],b:[100,0],role:3)]
check(drawableLines(combinationLines).contains(where: { $0.b == [100,0] }),"combination viewer includes the final object-to-pocket leg")
let brokenLines = [LineView(a:[],b:[10,20],role:0),LineView(a:[0,0],b:[Double.infinity,0],role:1),LineView(a:[0,0],b:[1,1],role:8)]
check(drawableLines(brokenLines).isEmpty,"malformed or non-finite paths never reach drawing commands")
check(displaySuggestion(suggested,advanced:false,group:3)==nil,"changing group immediately hides an old wrong-group recommendation")
check(displaySuggestion(suggested,advanced:false,group:2) != nil,"matching selected group retains its recommendation")
let eightJSON="""
{"valid":true,"reason":"fixture","guideConfidence":0.9,"railConfidence":0.8,"balls":[{"p":[0,0],"r":5,"kind":1},{"p":[10,0],"r":5,"kind":4}],"shots":[{"type":"direct","score":80,"effort":1,"scratch":false,"ball":1,"pocket":0,"lines":[]}]}
"""
let eightFrame=try! JSONDecoder().decode(Frame.self,from:Data(eightJSON.utf8))
check(displaySuggestion(eightFrame,advanced:false,eightAllowed:false)==nil,"revoking eight-ball permission hides buffered eight-ball advice immediately")
check(displaySuggestion(eightFrame,advanced:false,eightAllowed:true) != nil,"explicit eight-ball permission allows its eligible candidate")
print("TOTAL: \(count) final-audit presentation checks passed")
let reboundLines = (0..<4).map { i in LineView(a: [Double(i),0], b: [Double(i+1),1], role: 1) }
check(drawableLines(reboundLines).count == 4,"viewer preserves four segments across three cushion rebounds")
let estimatedLines = (0..<12).map { i in LineView(a: [Double(i),0], b: [Double(i+1),1], role: 4) }
check(drawableLines(estimatedLines).count == 8,"estimated paths retain a bounded rendering budget")
print("TOTAL: \(count) release presentation checks passed")
let powerFrame = try JSONDecoder().decode(Frame.self, from: Data("""
{"valid":true,"reason":"estimate","balls":[{"p":[0,0],"r":5,"kind":1}],"powerFraction":0.5,"fullShotComplete":true,"fullShotPaths":[{"ball":0,"pocketed":false,"points":[[0,0],[20,0],[20,10]]}]}
""".utf8))
check(fullShotLines(powerFrame).count==2,"complete power estimate preserves successive collision path segments")
let missingPower = try JSONDecoder().decode(Frame.self, from: Data("""
{"valid":true,"reason":"unknown power","balls":[],"powerFraction":-1,"fullShotComplete":true,"fullShotPaths":[]}
""".utf8))
check(fullShotLines(missingPower).isEmpty,"unknown power cannot render a full-shot estimate")
print("TOTAL: \(count) full-shot presentation checks passed")
