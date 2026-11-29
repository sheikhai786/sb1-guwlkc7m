import UIKit
import SwiftUI
import AVKit
import Network

final class LiveController: NSObject, ObservableObject, AVPictureInPictureSampleBufferPlaybackDelegate, AVPictureInPictureControllerDelegate {
    let layer = AVSampleBufferDisplayLayer()
    @Published var status = "Start the receiver, then screen broadcast"
    @Published var pipPossible = false
    @Published var running = false
    @Published var config = Configuration()
    @Published var assisted = false
    @Published var flipPreview = UserDefaults.standard.bool(forKey: "flipPreview") {
        didSet { UserDefaults.standard.set(flipPreview, forKey: "flipPreview") }
    }
    @Published var brightLines = true
    @Published var frame: Frame?
    @Published var receivedFrames = 0
    private var pip: AVPictureInPictureController?
    private var listener: NWListener?
    private var peer: FramedConnection?
    private var timer: Timer?
    private var observation: NSKeyValueObservation?
    private var paused = false
    private var lastSettings = 0.0
    private var presentation = LivePresentation()

    override init() {
        super.init()
        layer.videoGravity = .resizeAspect
        var timebase: CMTimebase?
        CMTimebaseCreateWithSourceClock(allocator: kCFAllocatorDefault, sourceClock: CMClockGetHostTimeClock(), timebaseOut: &timebase)
        if let timebase = timebase {
            CMTimebaseSetTime(timebase, time: CMClockGetTime(CMClockGetHostTimeClock()))
            CMTimebaseSetRate(timebase, rate: 1)
            layer.controlTimebase = timebase
        }
        if AVPictureInPictureController.isPictureInPictureSupported() {
            pip = AVPictureInPictureController(contentSource: .init(sampleBufferDisplayLayer: layer, playbackDelegate: self))
            pip?.delegate = self
            pip?.requiresLinearPlayback = true
            observation = pip?.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] controller, _ in
                DispatchQueue.main.async { self?.pipPossible = controller.isPictureInPicturePossible }
            }
        } else { status = "Picture in Picture unavailable on this device" }
    }
    func start() {
        guard !running else { return }
        paused = false
        receivedFrames = 0
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            let params = NWParameters.tcp
            params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: seagullPort)
            let server = try NWListener(using: params)
            server.newConnectionHandler = { [weak self] connection in
                guard let self = self else { connection.cancel(); return }
                guard self.peer == nil else { connection.cancel(); return }
                let peer = FramedConnection(connection)
                self.peer = peer
                self.status = "Capture connected; waiting for frame data."
                peer.onMessage = { [weak self] data in
                    guard let self = self else { return }
                    guard let incoming = try? JSONDecoder().decode(Frame.self, from: data) else {
                        self.status = "Capture connected, but received invalid frame data."
                        return
                    }
                    self.receivedFrames += 1
                    self.frame = incoming
                    self.presentation.ingest(incoming)
                    self.status = incoming.reason
                }
                peer.onClose = { [weak self] in self?.peer = nil; self?.frame = nil; self?.status = "Capture disconnected" }
                peer.start(queue: .main)
            }
            server.stateUpdateHandler = { [weak self] state in
                if case .failed(let error) = state { self?.stop(); self?.status = "Receiver: \(error.localizedDescription)" }
            }
            listener = server
            server.start(queue: .main)
            running = true
            status = "Receiver ready. Start screen broadcast below."
            timer = Timer.scheduledTimer(withTimeInterval: 1.0/8, repeats: true) { [weak self] _ in self?.tick() }
        } catch { stop(); status = error.localizedDescription }
    }
    func stop() {
        timer?.invalidate(); timer = nil
        peer?.cancel(); peer = nil; listener?.cancel(); listener = nil
        pip?.stopPictureInPicture(); layer.flushAndRemoveImage()
        frame = nil; running = false; presentation = LivePresentation()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        status = "Receiver stopped. Stop screen broadcast in Control Center too."
    }
    func floatWindow() {
        guard pipPossible else { status = "Wait for video to become ready"; return }
        pip?.startPictureInPicture()
    }
    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        if now-lastSettings > 0.5 {
            lastSettings = now
            if let data = try? JSONEncoder().encode(config) { peer?.send(data) }
        }
        guard !paused else { return }
        if layer.status == .failed { layer.flush() }
        guard layer.isReadyForMoreMediaData else { return }
        let image = draw(now: now)
        var pixel: CVPixelBuffer?
        let attrs: [CFString: Any] = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]]
        guard CVPixelBufferCreate(kCFAllocatorDefault, 640, 360, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pixel) == kCVReturnSuccess, let pixel = pixel else { return }
        CVPixelBufferLockBaseAddress(pixel, [])
        if let context = CGContext(data: CVPixelBufferGetBaseAddress(pixel), width: 640, height: 360, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pixel), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), let cg = image.cgImage {
            // Copy the CGImage directly; the previous extra Y flip inverted the video.
            context.draw(cg, in: CGRect(x: 0, y: 0, width: 640, height: 360))
        }
        CVPixelBufferUnlockBaseAddress(pixel, [])
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixel, formatDescriptionOut: &format) == noErr, let format = format else { return }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 8), presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        if CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixel, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample) == noErr, let sample = sample { layer.enqueue(sample) }
    }
    private func draw(now: Double) -> UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 640, height: 360), format: format).image { renderer in
            let c = renderer.cgContext
            UIColor(red: 0.035, green: 0.055, blue: 0.09, alpha: 1).setFill()
            c.fill(CGRect(x: 0, y: 0, width: 640, height: 360))
            func text(_ value: String, x: CGFloat = 14, y: CGFloat, size: CGFloat = 18, color: UIColor = .white) {
                (value as NSString).draw(in: CGRect(x: x, y: y, width: 620-x, height: 30), withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color])
            }
            let frame = presentation.map(at: now)
            let guide = config.enabled && presentation.canGuide(at: now)
            text((assisted ? "SUGGESTED SHOT" : "YOUR CURRENT AIM") + (guide ? " · LIVE" : " · PAUSED"), y: 7)
            guard let frame = frame, let encoded = frame.tableJPEG,
                  let data = Data(base64Encoded: encoded), let photo = UIImage(data: data),
                  let rect = frame.photoRect, rect.count == 4, rect[2] > 0, rect[3] > 0 else {
                let reason = presentation.latest?.reason ?? "Start screen broadcast"
                text(reason.contains("obstructed") ? "Move viewer clear of the table" : "Waiting for a clear live table", y: 145, size: 25, color: .systemOrange)
                text("Aim guidance appears on your actual table image", y: 190, size: 18, color: .lightGray)
                return
            }
            let suggestion = displaySuggestion(frame, advanced: config.advanced)
            // Photo and trajectories share the exact same transform. Landscape
            // stays as captured; portrait is rotated only to fit this compact PiP.
            let transform = PreviewTransform(rect: rect, flip: flipPreview)
            func point(_ p: [Double]) -> CGPoint {
                let q = transform.point(p); return CGPoint(x: q[0], y: q[1])
            }
            c.saveGState()
            c.setAlpha(guide ? 1 : 0.45)
            c.translateBy(x: 320, y: 164)
            c.rotate(by: CGFloat(transform.angle))
            photo.draw(in: CGRect(x: -rect[2]*transform.scale/2, y: -rect[3]*transform.scale/2,
                                  width: rect[2]*transform.scale, height: rect[3]*transform.scale))
            c.restoreGState()
            if guide {
                // Keep the observed cue and object guide visible while adjusting a
                // suggestion. Otherwise the green candidate appears unrelated
                // to what the player is actually doing with the cue.
                let observed = (frame.prediction ?? []).filter { $0.role == 0 || $0.role == 1 }
                let lines = assisted ? (suggestion == nil ? [] : (suggestion!.lines + observed)) : (frame.prediction ?? [])
                var counts: [Int:Int] = [:]
                for line in lines where line.a.count == 2 && line.b.count == 2 {
                    let count = counts[line.role, default: 0]
                    guard count < (line.role == 2 ? 1 : 2) else { continue }
                    counts[line.role] = count+1
                    let a = point(line.a); var b = point(line.b)
                    // Residual cue motion is an initial direction, not a power/distance promise.
                    if line.role == 2 {
                        let dx=b.x-a.x, dy=b.y-a.y, length=hypot(dx,dy)
                        if length > 65 { b = CGPoint(x: a.x+dx*65/length, y: a.y+dy*65/length) }
                    }
                    let colors: [UIColor] = [.white, .cyan, .systemOrange, .systemGreen, .lightGray]
                    let color = colors[max(0,min(4,line.role))]
                    c.setLineDash(phase: 0, lengths: (line.role == 2 || line.role == 4) ? [5,4] : [])
                    c.setLineCap(.round)
                    for (width, ink) in [(CGFloat(5),UIColor.black.withAlphaComponent(0.65)),(CGFloat(brightLines ? 2.5 : 1.8),color)] {
                        ink.setStroke(); c.setLineWidth(width)
                        c.move(to: a); c.addLine(to: b); c.strokePath()
                    }
                    c.setLineDash(phase: 0, lengths: [])
                    let angle = atan2(b.y-a.y,b.x-a.x)
                    color.setFill(); c.move(to: b)
                    c.addLine(to: CGPoint(x: b.x-8*cos(angle-0.45), y: b.y-8*sin(angle-0.45)))
                    c.addLine(to: CGPoint(x: b.x-8*cos(angle+0.45), y: b.y-8*sin(angle+0.45)))
                    c.closePath(); c.fillPath()
                }
                if assisted, let shot = suggestion {
                    // Make the three different points explicit: object, pocket,
                    // and where the CUE BALL CENTER must arrive (ghost circle).
                    if let index=shot.ball, let balls=frame.balls, balls.indices.contains(index), balls[index].p.count==2 {
                        let b=balls[index], q=point(b.p), r=max(8,b.r*transform.scale+4)
                        UIColor.systemGreen.setStroke();c.setLineWidth(2.5)
                        c.strokeEllipse(in:CGRect(x:q.x-r,y:q.y-r,width:2*r,height:2*r))
                    }
                    if let index=shot.pocket, let pockets=frame.pockets, pockets.indices.contains(index), pockets[index].count==2 {
                        let q=point(pockets[index]);UIColor.systemGreen.setStroke();c.setLineWidth(3)
                        c.strokeEllipse(in:CGRect(x:q.x-11,y:q.y-11,width:22,height:22))
                    }
                    if let ghost=shot.lines.first?.b, ghost.count==2 {
                        let q=point(ghost), radius=(frame.balls?.first(where:{$0.kind==1})?.r ?? 5)*transform.scale
                        UIColor.systemYellow.setStroke();c.setLineWidth(2.5)
                        c.strokeEllipse(in:CGRect(x:q.x-radius,y:q.y-radius,width:radius*2,height:radius*2))
                    }
                }
                if !assisted, let index = frame.firstBall, let balls = frame.balls, balls.indices.contains(index), balls[index].p.count == 2 {
                    let ball = balls[index], q = point(ball.p), r = max(7,ball.r*transform.scale+3)
                    UIColor.cyan.setStroke(); c.setLineWidth(2)
                    c.strokeEllipse(in: CGRect(x: q.x-r, y: q.y-r, width: r*2, height: r*2))
                }
            }
            let message: String
            if !guide { message = "Tracking paused · predictions hidden" }
            else if assisted {
                if let shot=suggestion {
                    if guideMatchesSuggestion(frame: frame, shot: shot) {
                        message = "Game guide aligns with pocket · power still matters"
                    } else if let angle=alignmentDegrees(frame:frame,shot:shot), abs(angle)>0.35 {
                        message = String(format:"Turn cue %.1f° %@ · yellow circle is the aim point",abs(angle),angle>0 ? "clockwise" : "counterclockwise")
                    } else { message = "Fine-adjust · cyan path must reach green pocket" }
                } else { message = "No clear candidate · use Current aim" }
            }
            else if frame.prediction?.isEmpty ?? true { message = "Waiting for the game's aiming circle" }
            else if (frame.guideRail ?? -1) >= 0 { message = "White: game guide   Dashed: estimated bank" }
            else if frame.objectObserved != true { message = "Contact found · outgoing guide not readable" }
            else { message = "White: cue   Cyan: hit ball   Orange: cue after hit" }
            text(message, y: 302, size: 18, color: guide ? .white : .systemOrange)
            let note: String
            if assisted, let suggestion = suggestion {
                note = suggestion.stableGeometry == true ? "White: current cue · cyan: actual object guide · green: candidate" : "Precision shot · confirm cyan path · spin and power unmeasured"
            } else { note = frame.scratch == true ? "Possible scratch · approximate, no spin" : "Approximate · spin and power are not measured" }
            text(note, y: 332, size: 14, color: .lightGray)
        }
    }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) { paused = !playing }
    func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange { CMTimeRange(start: .zero, duration: .positiveInfinity) }
    func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool { paused }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion: @escaping () -> Void) { completion() }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) { status = "PiP failed: \(error.localizedDescription)" }
    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) { status = "Floating view started. Open Messages." }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) { completionHandler(true) }
}

final class VideoView: UIView {
    var videoLayer: AVSampleBufferDisplayLayer?
    override func layoutSubviews() { super.layoutSubviews(); videoLayer?.frame = bounds }
}
struct LivePreview: UIViewRepresentable {
    let controller: LiveController
    func makeUIView(context: Context) -> VideoView {
        let view = VideoView(); view.videoLayer = controller.layer; view.layer.addSublayer(controller.layer);return view
    }
    func updateUIView(_ uiView: VideoView, context: Context) {}
}
