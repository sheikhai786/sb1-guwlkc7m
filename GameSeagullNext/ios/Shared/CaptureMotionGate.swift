import Foundation

// Shared with the portable Swift tests; never replaces a detector failure.
struct CaptureMotionGate {
    private var previous: [[Double]] = []
    mutating func apply(to state: inout [String: Any]) {
        guard state["valid"] as? Bool == true else { previous = []; state["prediction"] = []; state["shots"] = []; return }
        let balls = (state["balls"] as? [[String: Any]] ?? []).compactMap { $0["p"] as? [Double] }
        let moving = balls.count != previous.count || balls.contains { p in
            guard p.count == 2 else { return true }
            let nearest = previous.filter { $0.count == 2 }.map { hypot($0[0]-p[0], $0[1]-p[1]) }.min() ?? 999
            return nearest > 2
        }
        previous = balls
        if moving { state["prediction"] = []; state["shots"] = []; state["reason"] = "Waiting for balls to settle" }
    }
}
