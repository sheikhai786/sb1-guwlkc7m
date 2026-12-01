import Foundation
struct BallView: Decodable { let p: [Double]; let r: Double; let kind: Int }
struct LineView: Decodable { let a: [Double]; let b: [Double]; let role: Int }
struct ShotView: Decodable {
    let type: String; let score: Double; let effort: Double; let scratch: Bool; let lines: [LineView]
    let ball: Int?; let pocket: Int?; let aimTolerance: Double?; let stableGeometry: Bool?
}
// A suggestion is an uncalibrated candidate, never a guaranteed pocket. Suppress
// low-ranked or scratch-prone candidates instead of always displaying something.
func displaySuggestion(_ frame: Frame, advanced: Bool, group: Int = 0, eightAllowed: Bool = false) -> ShotView? {
    guard frame.valid, (frame.guideConfidence ?? 0) >= 0.62, (frame.railConfidence ?? 0) > 0.7 else { return nil }
    return frame.shots?.first { shot in
        guard !shot.scratch, shot.score >= 40, (advanced || shot.type == "direct"),
              let index = shot.ball, let balls = frame.balls, balls.indices.contains(index) else { return false }
        let kind = balls[index].kind
        if kind == 1 { return false }
        if kind == 4 { return eightAllowed }
        return group == 0 || kind == group
    }
}
func alignmentDegrees(frame: Frame, shot: ShotView) -> Double? {
    guard let actual=frame.prediction?.first, let proposed=shot.lines.first,
          actual.a.count==2, actual.b.count==2, proposed.a.count==2, proposed.b.count==2 else { return nil }
    let a=atan2(actual.b[1]-actual.a[1],actual.b[0]-actual.a[0])
    let b=atan2(proposed.b[1]-proposed.a[1],proposed.b[0]-proposed.a[0])
    return atan2(sin(b-a),cos(b-a))*180/Double.pi
}
// Cue-angle proximity alone does not prove the intended object will go toward
// the pocket. Confirm the target identity AND the traced game-drawn departure.
func guideMatchesSuggestion(frame: Frame, shot: ShotView) -> Bool {
    guard shot.type == "direct", frame.valid, (frame.guideConfidence ?? 0) >= 0.62,
          (frame.railConfidence ?? 0) > 0.7, frame.objectObserved == true,
          let ball = shot.ball, let pocket = shot.pocket,
          ball >= 0, pocket >= 0, frame.guideBall == ball, frame.objectPocket == pocket else { return false }
    return true
}
struct FullPathView: Decodable { let ball: Int; let pocketed: Bool; let points: [[Double]] }
struct Frame: Decodable {
    let powerFraction: Double?
    let fullShotComplete: Bool?
    let fullShotSeconds: Double?
    let fullShotPaths: [FullPathView]?
    let valid: Bool
    let reason: String
    let table: [Double]?
    let pockets: [[Double]]?
    let balls: [BallView]?
    let prediction: [LineView]?
    let shots: [ShotView]?
    let capturedAt: Double?
    let analysisMS: Double?
    let aimConfidence: Double?
    let scratch: Bool?
    let firstBall: Int?
    let guideConfidence: Double?
    let railConfidence: Double?
    let guideBall: Int?
    let guideRail: Int?
    let objectObserved: Bool?
    let objectPocket: Int?
    let tableJPEG: String?
    let photoRect: [Double]?
}

// UI state is independent of frame arrival. Retain only a dim, explicitly old
// photo across dropouts, never its advice. Require three consistent frames to
// resume advice, so one lucky partial detection cannot flash recommendations.
struct LivePresentation {
    private(set) var latest: Frame?
    private(set) var lastGood: Frame?
    private var candidate: Frame?
    private var blockingReason: String?
    private(set) var stableCount = 0

    mutating func ingest(_ incoming: Frame) {
        let previousTime = latest?.capturedAt
        latest = incoming
        guard let time = incoming.capturedAt, time.isFinite else {
            invalidate(reason: "Capture timestamp missing");return
        }
        if let oldTime = previousTime {
            if time <= oldTime { stableCount = 0;candidate = nil;blockingReason = "Waiting for fresh capture";return }
            if time-oldTime > 0.75 { stableCount = 0;candidate = nil }
        }
        guard incoming.valid, let table = incoming.table, table.count == 4,
              table[2] > table[0], table[3] > table[1] else {
            stableCount = 0; candidate = nil; blockingReason = incoming.reason; return
        }
        var consistent = false
        if let old = candidate, let a = old.balls, let b = incoming.balls,
           let oldTable = old.table, oldTable.count == 4, a.count == b.count,
           zip(table, oldTable).allSatisfy({ abs($0.0 - $0.1) < 2.5 }) {
            var remaining = b
            consistent = true
            for ball in a {
                guard ball.p.count == 2, let index = remaining.indices.min(by: {
                    distance(ball, remaining[$0]) < distance(ball, remaining[$1])
                }), distance(ball, remaining[index]) < max(1.5, ball.r * 0.5),
                (ball.kind == 1) == (remaining[index].kind == 1) else { consistent = false; break }
                remaining.remove(at: index)
            }
        }
        stableCount = consistent ? stableCount + 1 : 1
        candidate = incoming
        // Do not replace the retained map with an unconfirmed one-frame detection.
        if stableCount >= 3 { lastGood = incoming; blockingReason = nil }
    }
    mutating func invalidate(reason: String) {
        latest = nil;candidate = nil;stableCount = 0;blockingReason = reason
        // Retained photo is never live advice. Keep it dim until reacquisition.
    }
    private func distance(_ a: BallView, _ b: BallView) -> Double {
        guard a.p.count == 2, b.p.count == 2 else { return .infinity }
        return hypot(a.p[0]-b.p[0], a.p[1]-b.p[1])
    }
    func canGuide(at now: Double) -> Bool {
        guard let current = latest, current.valid, stableCount >= 3,
              current.reason != "Waiting for balls to settle",
              let time = current.capturedAt else { return false }
        return now >= time && now-time <= 0.75
    }
    func map(at now: Double) -> Frame? {
        // Photo-only continuity. canGuide is the separate, strict freshness gate;
        // the renderer labels this LAST VERIFIED IMAGE whenever guidance stops.
        return lastGood
    }
    func pauseMessage(at now: Double) -> String {
        guard let current = latest else { return blockingReason ?? "Start screen broadcast" }
        guard let time = current.capturedAt, now >= time, now-time <= 0.75 else {
            return "Capture stopped updating"
        }
        let reason = blockingReason ?? current.reason
        if reason.contains("Viewer covers") || reason.contains("obstructed") {
            return "Viewer covers table. Shrink it; move beside the rails."
        }
        if reason.contains("pockets") { return "A pocket is hidden or unclear. Move the viewer." }
        if reason.contains("settle") { return "Waiting for balls to stop moving" }
        if reason.contains("Cue ball") { return "Cue ball is hidden or unclear" }
        if reason == "Capture paused" || reason == "Capture stopped" || reason == "Assistance disabled" { return reason }
        if !current.valid { return "Table not clear. Keep all balls and pockets visible." }
        return "Checking a steady table"
    }

}

// The sample-buffer aspect ratio can influence PiP size; iOS still chooses
// its on-screen dimensions and anchors. The narrow layout requires device QA.
struct ViewerLayout {
    let narrow: Bool
    var width: Double { narrow ? 320 : 640 }
    var height: Double { narrow ? 560 : 360 }
    func overview(portrait: Bool) -> [Double] {
        narrow ? (portrait ? [12,50,296,394] : [12,50,296,158]) : [16,35,608,258]
    }
    var detail: [Double] { [12,246,296,196] }
    var statusY: Double { narrow ? 468 : 302 }
}

// One transform for image and trajectories, including the magnified view.
struct PreviewTransform {
    let rect: [Double]
    let flip: Bool
    var viewport: [Double] = [16,35,608,258]
    var rotatePortrait = true
    var vertical: Bool { rotatePortrait && rect[3] > rect[2] }
    var angle: Double { (vertical ? Double.pi/2 : 0) + (flip ? Double.pi : 0) }
    var scale: Double { min(viewport[2]/(vertical ? rect[3] : rect[2]), viewport[3]/(vertical ? rect[2] : rect[3])) }
    var center: [Double] { [viewport[0]+viewport[2]/2, viewport[1]+viewport[3]/2] }
    func point(_ p: [Double]) -> [Double] {
        let x=(p[0]-rect[0]-rect[2]/2)*scale, y=(p[1]-rect[1]-rect[3]/2)*scale
        return [center[0]+x*cos(angle)-y*sin(angle),center[1]+x*sin(angle)+y*cos(angle)]
    }
}

func displayedLines(frame: Frame, assisted: Bool, advanced: Bool, group: Int = 0, eightAllowed: Bool = false) -> [LineView] {
    if !assisted { return drawableLines(frame.prediction ?? []) }
    let observed = (frame.prediction ?? []).filter { $0.role == 0 || $0.role == 1 }
    // No candidate is different from a capture failure. Keep showing observed
    // current aim, with an explicit no-candidate status and no green promise.
    return drawableLines((displaySuggestion(frame, advanced: advanced, group: group, eightAllowed: eightAllowed)?.lines ?? []) + observed)
}

func detailCrop(frame: Frame, shot: ShotView?, photoRect: [Double]) -> [Double] {
    let radius = frame.balls?.first(where: { $0.kind == 1 })?.r ?? 5
    let focus: [Double]
    if let index = shot?.ball, let balls = frame.balls, balls.indices.contains(index), balls[index].p.count == 2 {
        focus = balls[index].p
    } else if let end = frame.prediction?.first?.b, end.count == 2 { focus = end }
    else if let cue = frame.balls?.first(where: { $0.kind == 1 }), cue.p.count == 2 { focus = cue.p }
    else { focus = [photoRect[0]+photoRect[2]/2, photoRect[1]+photoRect[3]/2] }
    let width = min(photoRect[2], max(40, radius*14))
    let height = min(photoRect[3], width*196/296)
    let x = max(photoRect[0], min(photoRect[0]+photoRect[2]-width, focus[0]-width/2))
    let y = max(photoRect[1], min(photoRect[1]+photoRect[3]-height, focus[1]-height/2))
    return [x,y,width,height]
}

// A combination has three proposed legs. A global limit of two erased the
// final object-to-pocket leg; retain all bounded supported path segments.
func drawableLines(_ lines: [LineView]) -> [LineView] {
    var counts: [Int:Int] = [:]
    return lines.filter { line in
        guard (0...4).contains(line.role), line.a.count == 2, line.b.count == 2,
              (line.a+line.b).allSatisfy({ $0.isFinite }) else { return false }
        let limit = line.role == 3 ? 3 : (line.role == 4 ? 8 : 4)
        guard counts[line.role,default:0] < limit else { return false }
        counts[line.role,default:0] += 1;return true
    }
}

func fullShotLines(_ frame: Frame) -> [LineView] {
    guard frame.valid, frame.fullShotComplete == true, let power=frame.powerFraction,
          power.isFinite, power>0, power<=1, let paths=frame.fullShotPaths,
          paths.count<=16, paths.reduce(0,{$0+$1.points.count})<=256 else { return [] }
    var result:[LineView]=[]
    for path in paths {
        guard let balls=frame.balls, balls.indices.contains(path.ball), path.points.count>=2,
              path.points.allSatisfy({$0.count==2 && $0.allSatisfy({$0.isFinite})}) else { continue }
        for i in 1..<path.points.count {
            result.append(LineView(a:path.points[i-1],b:path.points[i],role:balls[path.ball].kind==1 ? 2 : 1))
        }
    }
    return result
}
