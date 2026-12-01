# Recording replay — November 30, 2026

Input: private 132.2-second 512×1106 recording. No video, extracted images, message UI, or full frame tracks are published. This is development footage, not independent acceptance data.

## Reproducible analysis

- `scripts/analyze_recording.py VIDEO OUTPUT_DIRECTORY`: FFmpeg resampling to 30 Hz; white-disk cue candidates and blue power-bar observations. Manually verified table ROI is specific to this portrait recording, not a general production detector.
- `scripts/replay_recording.py VIDEO OUTPUT_JSON`: existing native C++ detector at 2 Hz and 296×640. Build `build/libseagull.so` from `core/*.cpp` with `g++ -std=c++17 -O2 -shared -fPIC` first.
- `scripts/fit_recorded_motion.py tracks.json output.json`: exploratory quadratic position fits over four short manually selected intervals. No fitted coefficients are enabled in the iOS app.

The recording contains six blue-power-bar intervals ending at approximately 12.30, 25.53, 44.67, 66.87, 99.80, and 124.07 seconds. Bright-disk tracking produced a candidate in 2,904 of 3,965 resampled frames. Missing/ambiguous frames and stripes remain limitations; candidates are not ground-truth annotations.

## Detector comparison on identical samples

| Metric | Previous development detector | Cue recovery change |
|---|---:|---:|
| Sampled frames | 264 | 264 |
| Detector valid | 214 | 246 |
| Cue ambiguous | 43 | 11 |
| Recognized contact guide | 108 | 140 |

These counts include moving balls and transitions; they are not accuracy or pocketing rates. They cannot establish whether every accepted ball or guide is correct.

A scene median radius can make the cue's classification sample include cloth. The committed recovery keeps existing classification, but when no cue is found, tests bright inner disks as candidates and requires exactly one candidate to have a connected observed contact guide. Without that independent guide it continues to reject. Merely changing all classification to per-ball radius worsened the replay and was discarded.

## Motion results and release decision

Four short interval fits returned substantially different decelerations (about 14–1,188 recording pixels/s²). Quantization, track gaps, collision histories, and possible nonconstant drag prevent treating these as one calibrated friction value. A low residual on a short fitted segment does not validate an entire shot. No pullback-to-initial-speed map, independent rebound model validation, or held-out full-shot error bound is established yet.

The recording is useful and does not need to be replaced at this stage. The next engineering step is reliable temporal ball identity through motion and held-out trajectory validation on this footage. Red skins and glowing selected pockets still need the already supplied still-image regressions.

Do not distribute this branch as a finalized aimbot. No new IPA or iPhone validation is claimed. Runtime predictions remain the previous uncalibrated geometry until a calibrated model is validated.
