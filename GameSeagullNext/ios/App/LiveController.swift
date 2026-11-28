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
    @Published var assisted = true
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
            UIColor(red: 0.06, green: 0.07, blue: 0.12, alpha: 1).setFill()
            c.fill(CGRect(x: 0, y: 0, width: 640, height: 360))
            func text(_ value: String, _ rect: CGRect, _ size: CGFloat = 18, _ color: UIColor = .white) {
                (value as NSString).draw(in: rect, withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color])
            }
            let current = presentation.map(at: now)
            let guide = config.enabled && presentation.canGuide(at: now)
            // Keep exactly the same canvas and status strip for every state.
            text("SEAGULL · " + (guide ? "LIVE" : "PAUSED"), CGRect(x: 18, y: 8, width: 240, height: 28))
            text("TOP OF PHONE →", CGRect(x: 400, y: 8, width: 225, height: 28), 16, .lightGray)
            let t = current?.table ?? [0, 0, 200, 400]
            let vertical = t[3]-t[1] > t[2]-t[0]
            let width = vertical ? t[3]-t[1] : t[2]-t[0]
            let height = vertical ? t[2]-t[0] : t[3]-t[1]
            let scale = min(560 / width, 260 / height)
            let ox = (640-width*scale)/2, oy = 42.0+(260-height*scale)/2
            func point(_ p: [Double]) -> CGPoint {
                // Clockwise rotation fits a portrait pool table above the real table.
                let x = vertical ? t[3]-p[1] : p[0]-t[0]
                let y = vertical ? p[0]-t[0] : p[1]-t[1]
                return CGPoint(x: ox+x*scale, y: oy+y*scale)
            }
            // Deliberately not green: capture must never detect its own miniature table.
            UIColor(red: 0.10, green: 0.16, blue: 0.24, alpha: 1).setFill()
            c.fill(CGRect(x: ox, y: oy, width: width*scale, height: height*scale))
            let anchors = [[t[0],t[1]],[t[2],t[1]],[t[0],t[3]],[t[2],t[3]]]
                + (vertical ? [[t[0],(t[1]+t[3])/2],[t[2],(t[1]+t[3])/2]] : [[(t[0]+t[2])/2,t[1]],[(t[0]+t[2])/2,t[3]]])
            for p in current?.pockets ?? anchors where p.count == 2 {
                let q = point(p); UIColor.black.setFill()
                c.fillEllipse(in: CGRect(x: q.x-7, y: q.y-7, width: 14, height: 14))
            }
            c.saveGState(); c.setAlpha(guide ? 1 : 0.35)
            for ball in current?.balls ?? [] where ball.p.count == 2 {
                let q = point(ball.p), r = max(3, ball.r*scale)
                let color: UIColor = ball.kind == 1 ? .white : ball.kind == 4 ? .black : ball.kind == 3 ? .systemOrange : .systemBlue
                color.setFill(); c.fillEllipse(in: CGRect(x: q.x-r, y: q.y-r, width: 2*r, height: 2*r))
                UIColor.white.setStroke(); c.setLineWidth(1)
                c.strokeEllipse(in: CGRect(x: q.x-r, y: q.y-r, width: 2*r, height: 2*r))
            }
            c.restoreGState()
            if guide, let current = current {
                // Show one mode at a time; overlaying two different shots was confusing.
                let lines = assisted ? (current.shots?.first?.lines ?? []) : (current.prediction ?? [])
                for line in lines where line.a.count == 2 && line.b.count == 2 {
                    let colors: [UIColor] = [.white, .cyan, .systemOrange, .systemGreen]
                    colors[max(0,min(3,line.role))].withAlphaComponent(brightLines ? 1 : 0.65).setStroke()
                    c.setLineWidth(brightLines ? 2.5 : 1.5)
                    c.setLineDash(phase: 0, lengths: line.role == 3 ? [6,4] : [])
                    c.move(to: point(line.a)); c.addLine(to: point(line.b)); c.strokePath()
                }
            }
            c.setLineDash(phase: 0, lengths: [])
            let message: String
            if !config.enabled { message = "Assistance off" }
            else if guide {
                if assisted { message = current?.shots?.first.map { "Suggested \($0.type) · approximate" } ?? "No clear suggested shot" }
                else { message = (current?.prediction?.isEmpty ?? true) ? "Cue direction not detected" : "Your aim · approximate trajectories" }
            } else if presentation.latest?.reason.contains("obstructed") == true {
                message = "Move this window ABOVE the table"
            } else if now-(presentation.latest?.capturedAt ?? 0) > 0.75 {
                message = "Waiting for capture · advice hidden"
            } else { message = "Tracking uncertain · advice hidden" }
            text(message, CGRect(x: 18, y: 315, width: 604, height: 30), 20, guide ? .white : .systemOrange)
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
