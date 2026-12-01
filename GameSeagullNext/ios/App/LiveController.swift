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
    @Published var fullShotPreview = false
    @Published var flipPreview = UserDefaults.standard.bool(forKey: "flipPreview") {
        didSet { UserDefaults.standard.set(flipPreview, forKey: "flipPreview") }
    }
    @Published var narrowViewer = UserDefaults.standard.object(forKey: "narrowViewer") == nil ? true : UserDefaults.standard.bool(forKey: "narrowViewer") {
        didSet { UserDefaults.standard.set(narrowViewer, forKey: "narrowViewer") }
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
                self.presentation.invalidate(reason: "Capture connected; checking fresh frames")
                self.lastSettings = 0
                self.status = "Capture connected; waiting for frame data."
                peer.onMessage = { [weak self] data in
                    guard let self = self else { return }
                    guard let incoming = try? JSONDecoder().decode(Frame.self, from: data) else {
                        self.status = "Capture connected, but received invalid frame data."
                        self.presentation.invalidate(reason: "Capture data invalid")
                        return
                    }
                    self.receivedFrames += 1
                    self.frame = incoming
                    self.presentation.ingest(incoming)
                    self.status = incoming.reason
                }
                peer.onClose = { [weak self] in
                    self?.peer = nil;self?.frame = nil
                    self?.presentation.invalidate(reason: "Capture disconnected")
                    self?.status = "Capture disconnected"
                }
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
        let layout = ViewerLayout(narrow: narrowViewer)
        let width = Int(layout.width), height = Int(layout.height)
        let image = draw(now: now)
        var pixel: CVPixelBuffer?
        let attrs: [CFString: Any] = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]]
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pixel) == kCVReturnSuccess, let pixel = pixel else { return }
        CVPixelBufferLockBaseAddress(pixel, [])
        if let context = CGContext(data: CVPixelBufferGetBaseAddress(pixel), width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pixel), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), let cg = image.cgImage {
            // Copy the CGImage directly; the previous extra Y flip inverted the video.
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        CVPixelBufferUnlockBaseAddress(pixel, [])
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixel, formatDescriptionOut: &format) == noErr, let format = format else { return }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 8), presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        if CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixel, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample) == noErr, let sample = sample { layer.enqueue(sample) }
    }
    private func draw(now: Double) -> UIImage {
        let layout = ViewerLayout(narrow: narrowViewer)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: layout.width, height: layout.height), format: format).image { renderer in
            let c = renderer.cgContext
            UIColor(red: 0.035, green: 0.055, blue: 0.09, alpha: 1).setFill()
            c.fill(CGRect(x: 0, y: 0, width: layout.width, height: layout.height))
            func box(_ r: [Double]) -> CGRect { CGRect(x: r[0], y: r[1], width: r[2], height: r[3]) }
            func text(_ value: String, x: CGFloat = 12, y: CGFloat, size: CGFloat = 18, color: UIColor = .white, height: CGFloat = 30) {
                (value as NSString).draw(in: CGRect(x: x, y: y, width: layout.width-12-Double(x), height: height), withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color])
            }
            let held = presentation.map(at: now)
            let guide = config.enabled && presentation.canGuide(at: now)
            let portrait = (held?.photoRect?.count == 4) && held!.photoRect![3] > held!.photoRect![2]
            let overview = layout.overview(portrait: portrait)
            let showDetail = layout.narrow && !portrait
            let mode = assisted ? "SUGGESTED SHOT" : "CURRENT AIM"
            if layout.narrow {
                text(mode, y: 6, size: 20)
                text(guide ? "LIVE" : "NO LIVE GUIDANCE", y: 30, size: 12, color: guide ? .systemGreen : .systemOrange)
            } else { text(mode + (guide ? " · LIVE" : " · NO LIVE GUIDANCE"), y: 7) }
            // Keep the same two image slots and footer when tracking fails.
            // Never swap the entire viewer between a text card and the table.
            func placeholder(_ r: [Double]) {
                UIColor(white: 0.14, alpha: 1).setFill();c.fill(box(r))
                UIColor(white: 0.28, alpha: 1).setStroke();c.setLineWidth(1);c.stroke(box(r))
            }
            placeholder(overview)
            if showDetail { placeholder(layout.detail);text("CONTACT CLOSE-UP · SAME ORIENTATION", y: 221, size: 12, color: .lightGray) }
            func footer(_ message: String, note: String) {
                text(message, y: layout.statusY, size: 18, color: guide ? .white : .systemOrange, height: layout.narrow ? 62 : 28)
                text(note, y: layout.narrow ? 535 : 332, size: layout.narrow ? 12 : 14, color: .lightGray, height: 24)
            }
            guard let frame = held, let encoded = frame.tableJPEG,
                  let data = Data(base64Encoded: encoded), let photo = UIImage(data: data),
                  let rect = frame.photoRect, rect.count == 4, rect[2] > 0, rect[3] > 0 else {
                text("Waiting for table", x: 22, y: overview[1]+overview[3]/2-12, size: 20, color: .lightGray)
                footer(config.enabled ? presentation.pauseMessage(at: now) : "Assistance disabled", note: "Keep viewer beside the rails")
                return
            }
            let suggestion = displaySuggestion(frame, advanced: config.advanced, group: config.group, eightAllowed: config.eightAllowed)
            func renderTable(viewport: [Double], crop: [Double]) {
                let transform = PreviewTransform(rect: crop, flip: flipPreview, viewport: viewport, rotatePortrait: !layout.narrow)
                func point(_ p: [Double]) -> CGPoint {
                    let q = transform.point(p);return CGPoint(x: q[0], y: q[1])
                }
                c.saveGState();c.clip(to: box(viewport))
                c.saveGState();c.setAlpha(guide ? 1 : 0.35)
                c.translateBy(x: transform.center[0], y: transform.center[1]);c.rotate(by: transform.angle)
                // The original photo may be larger than the close-up crop. Both
                // image and line coordinates use the crop center and scale.
                photo.draw(in: CGRect(x: (rect[0]-crop[0]-crop[2]/2)*transform.scale,
                                      y: (rect[1]-crop[1]-crop[3]/2)*transform.scale,
                                      width: rect[2]*transform.scale, height: rect[3]*transform.scale))
                c.restoreGState()
                if guide {
                    let lines = fullShotPreview && !assisted ? fullShotLines(frame) : displayedLines(frame: frame, assisted: assisted, advanced: config.advanced, group: config.group, eightAllowed: config.eightAllowed)
                    for line in lines {
                        let a = point(line.a); let b = point(line.b)
                        let colors: [UIColor] = [.white, .cyan, .systemOrange, .systemGreen, .lightGray]
                        let color = colors[max(0,min(4,line.role))]
                        c.setLineDash(phase: 0, lengths: (fullShotPreview && !assisted || line.role == 2 || line.role == 4) ? [5,4] : [])
                        c.setLineCap(.round)
                        for (width, ink) in [(CGFloat(5),UIColor.black.withAlphaComponent(0.65)),(CGFloat(brightLines ? 2.5 : 1.8),color)] {
                            ink.setStroke(); c.setLineWidth(width)
                            c.move(to: a); c.addLine(to: b); c.strokePath()
                        }
                        c.setLineDash(phase: 0, lengths: [])
                        if !(fullShotPreview && !assisted) {
                        let angle = atan2(b.y-a.y,b.x-a.x)
                        color.setFill(); c.move(to: b)
                        c.addLine(to: CGPoint(x: b.x-8*cos(angle-0.45), y: b.y-8*sin(angle-0.45)))
                        c.addLine(to: CGPoint(x: b.x-8*cos(angle+0.45), y: b.y-8*sin(angle+0.45)))
                        c.closePath(); c.fillPath()
                        }
                    }
                    if fullShotPreview && !assisted && frame.fullShotComplete == true && !fullShotLines(frame).isEmpty {
                        for path in frame.fullShotPaths ?? [] where !path.pocketed && path.points.count>1 {
                            if let last=path.points.last,last.count==2,last.allSatisfy({$0.isFinite}) {
                                let q=point(last);UIColor.systemYellow.setStroke();c.setLineWidth(1.5)
                                c.strokeEllipse(in:CGRect(x:q.x-4,y:q.y-4,width:8,height:8))
                            }
                        }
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
    
                c.restoreGState()
            }
            renderTable(viewport: overview, crop: rect)
            if showDetail { renderTable(viewport: layout.detail, crop: detailCrop(frame: frame, shot: assisted ? suggestion : nil, photoRect: rect)) }
            if !guide { text("LAST VERIFIED IMAGE", x: 22, y: overview[1]+overview[3]/2-10, size: 17, color: .white) }
            let message: String
            if !config.enabled { message = "Assistance disabled" }
            else if !guide { message = presentation.pauseMessage(at: now) }
            else if fullShotPreview && !assisted {
                if frame.fullShotComplete == true, let power=frame.powerFraction { message=String(format:"Estimated shot · pullback %.0f%%",power*100) }
                else { message="Pull back cue in portrait · power estimate needed" }
            }
            else if assisted {
                if let shot = suggestion {
                    if guideMatchesSuggestion(frame: frame, shot: shot) { message = "Guide reaches green pocket. Power still matters." }
                    else if let angle = alignmentDegrees(frame: frame, shot: shot), abs(angle)>0.35 {
                        message = String(format: "Turn %.1f° %@. Aim at yellow circle.", abs(angle), angle>0 ? "clockwise" : "counterclockwise")
                    } else { message = "Fine-adjust cyan path toward green pocket" }
                } else { message = "No clear direct shot. Showing current aim." }
            }
            else if frame.prediction?.isEmpty ?? true { message = "Waiting for the game's aiming circle" }
            else if (frame.guideRail ?? -1) >= 0 { message = "White: game guide. Dashes: estimated bank." }
            else if frame.objectObserved != true { message = "Gray dashes: calculated path, not stopping distance" }
            else { message = "White: cue. Cyan: hit ball. Orange: cue after hit." }
            let note = !guide ? "Old image only · no predictions" : (frame.scratch == true ? "Possible scratch · approximate" : "Geometric paths · power/spin not modeled")
            footer(message, note: fullShotPreview && !assisted && guide ? "Provisional physics · endpoints not verified" : note)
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
