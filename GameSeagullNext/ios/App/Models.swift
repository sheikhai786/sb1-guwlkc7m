import Foundation
struct BallView: Decodable { let p: [Double]; let r: Double; let kind: Int }
struct LineView: Decodable { let a: [Double]; let b: [Double]; let role: Int }
struct ShotView: Decodable {
    let type: String; let score: Double; let effort: Double; let scratch: Bool; let lines: [LineView]
    let ball: Int?; let pocket: Int?; let aimTolerance: Double?; let stableGeometry: Bool?
}
// A suggestion is an uncalibrated candidate, never a guaranteed pocket. Suppress
// low-ranked or scratch-prone candidates instead of always displaying something.
func displaySuggestion(_ frame: Frame, advanced: Bool) -> ShotView? {
    guard frame.valid, (frame.guideConfidence ?? 0) >= 0.62, (frame.railConfidence ?? 0) > 0.7 else { return nil }
    return frame.shots?.first { !$0.scratch && $0.score >= 40 && (advanced || $0.type == "direct") }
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
struct Frame: Decodable {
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

// UI state is independent of frame arrival. Retain a dim, explicitly paused map
// briefly across dropouts, never its advice. Require three consistent frames to
// resume advice, so one lucky partial detection cannot flash recommendations.
struct LivePresentation {
    private(set) var latest: Frame?
    private(set) var lastGood: Frame?
    private var candidate: Frame?
    private(set) var stableCount = 0

    mutating func ingest(_ incoming: Frame) {
        latest = incoming
        guard incoming.valid, let table = incoming.table, table.count == 4,
              table[2] > table[0], table[3] > table[1] else {
            stableCount = 0; candidate = nil; return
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
        if stableCount >= 3 { lastGood = incoming }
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
        guard let good = lastGood, let time = good.capturedAt,
              now >= time, now-time <= 2 else { return nil }
        return good
    }
}

// Pure coordinate mapping, shared by photo and line rendering; tested without UIKit.
struct PreviewTransform {
    let rect: [Double]
    let flip: Bool
    var vertical: Bool { rect[3] > rect[2] }
    var angle: Double { (vertical ? Double.pi/2 : 0) + (flip ? Double.pi : 0) }
    var scale: Double { min(608/(vertical ? rect[3] : rect[2]), 258/(vertical ? rect[2] : rect[3])) }
    func point(_ p: [Double]) -> [Double] {
        let x=(p[0]-rect[0]-rect[2]/2)*scale, y=(p[1]-rect[1]-rect[3]/2)*scale
        return [320+x*cos(angle)-y*sin(angle),164+x*sin(angle)+y*cos(angle)]
    }
}
