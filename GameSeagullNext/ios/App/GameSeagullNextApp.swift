import SwiftUI
import ReplayKit

@main struct GameSeagullNextApp: App {
    @StateObject private var live = LiveController()
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Seagull Next").font(.largeTitle.bold())
                        Text("0.3.0 · Experimental full-shot estimate").font(.caption).foregroundStyle(.secondary)
                        Text("Extends the game’s visible aiming guides on your actual table. Keep the floating window clear of balls and pockets.").foregroundStyle(.secondary)
                        LivePreview(controller: live).frame(height: live.narrowViewer ? 320 : 185).background(.black).clipShape(RoundedRectangle(cornerRadius: 16))
                        Text(live.status).font(.callout).accessibilityLabel("Status: \(live.status)")
                        Button(live.running ? "Stop receiver" : "1. Start receiver") { live.running ? live.stop() : live.start() }.buttonStyle(.borderedProminent)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("2. Start screen broadcast")
                            BroadcastButton().frame(width: 64, height: 64).fixedSize()
                                .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 12))
                            Text("Tap the recording symbol above, then Start Broadcast. If Seagull Next Capture is missing, reinstall keeping app extensions.")
                                .font(.footnote).foregroundStyle(.secondary)
                            Text("Capture messages received: \(live.receivedFrames)")
                                .font(.caption.monospacedDigit())
                        }
                        Button("3. Open floating view, then Messages") { live.floatWindow() }.buttonStyle(.bordered).disabled(!live.pipPossible || !live.running)
                        Text("Screen broadcasting can capture anything visible, including messages. The cropped table image and geometry stay on this iPhone; audio is discarded. Stop broadcasting in Control Center when finished.").font(.footnote).foregroundStyle(.secondary)
                        Divider()
                        Toggle("Enable assistance", isOn: $live.config.enabled)
                        Toggle("Experimental full-shot estimate", isOn: $live.fullShotPreview)
                        if live.fullShotPreview { Text("Current aim, portrait only. Pull back the cue to show estimated paths through collisions until rest. Power mapping and drag are preliminary; rebounds and spin are not calibrated. Suggested mode continues to use geometric recommendations.").font(.footnote).foregroundStyle(.secondary) }
                        Picker("Guidance", selection: $live.assisted) {
                            Text("Current aim").tag(false)
                            Text("Suggested shot").tag(true)
                        }.pickerStyle(.segmented)
                        Text("Current aim follows the game’s aiming circle. White = cue; cyan = object-ball guide; orange = cue after contact. Gray dashes are an estimated bank, not a measured rebound.").font(.footnote).foregroundStyle(.secondary)
                        Toggle("Narrow side viewer", isOn: $live.narrowViewer).disabled(live.running)
                        Text("Default: a narrow panel with the actual table and a magnified contact view. Stop the receiver to change layout. Pinch the floating window smaller and place it beside the rails; no corner is always clear. iOS controls its final size.").font(.footnote).foregroundStyle(.secondary)
                        Toggle("Rotate preview 180°", isOn: $live.flipPreview)
                        Text("Suggested mode: green circles mark the ball and pocket. Aim the cue-ball center through the yellow circle. The app checks whether the game’s outgoing guide aligns with the selected pocket. Precision shots are labelled and need fine adjustment; paths that clip the modeled jaws are withheld. If none qualify, use Current aim.").font(.footnote).foregroundStyle(.secondary)
                        Toggle("Experimental banks and combinations", isOn: $live.config.advanced)
                        Toggle("Bright guidelines", isOn: $live.brightLines)
                        Picker("My group", selection: $live.config.group) { Text("Open / unknown").tag(0); Text("Solids").tag(2); Text("Stripes").tag(3) }
                        Toggle("I may legally target the 8 ball", isOn: $live.config.eightAllowed)
                        Picker("Analysis rate", selection: $live.config.fps) { Text("Battery · 4 fps").tag(4); Text("Balanced · 8 fps").tag(8); Text("Fast · 12 fps").tag(12) }
                        Text("Predictions use geometry without spin or measured GamePigeon physics. Classification and shot legality need your judgment. No win guarantee.").font(.footnote).foregroundStyle(.secondary)
                    }.padding(22)
                }.preferredColorScheme(.dark)
            }
        }
    }
}
struct BroadcastButton: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x:0,y:0,width:56,height:56))
        // Read the installed extension ID: personal signing may rewrite bundle IDs.
        if let plugins = Bundle.main.builtInPlugInsURL,
           let urls = try? FileManager.default.contentsOfDirectory(at: plugins, includingPropertiesForKeys: nil) {
            picker.preferredExtension = urls.compactMap { Bundle(url: $0) }.first {
                ($0.infoDictionary?["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"] as? String == "com.apple.broadcast-services-upload"
            }?.bundleIdentifier
        }
        picker.overrideUserInterfaceStyle = .light
        picker.tintColor = .black
        picker.showsMicrophoneButton = false
        return picker
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
