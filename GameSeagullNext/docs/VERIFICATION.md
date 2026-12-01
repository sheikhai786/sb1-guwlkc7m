# Verification: 0.2.2

The user has installed earlier releases and supplied screenshots showing live ReplayKit/PiP processing during GamePigeon play. Those screenshots also demonstrated freezes, obscured tables, false balls, inaccurate cushion boundaries and missed recommendations. They establish basic live operation, not accuracy. This revision has not been exercised on the user's phone by the developer.

See `FINAL_BUG_CHECK.md` for the 0.2.2 findings, stress/sanitizer checks and limits.

## Current evidence

| Check | Result | Limit |
|---|---|---|
| C++ geometry, vision, guides and physics | 71 checks passing locally | Synthetic cases, including a navy viewer with green recursive contents at four corners |
| Supplied obstructed game stills | 72/72 correctly rejected: six images, four rotations, three brightness levels | Development fixtures; rejection of hidden geometry, not guidance accuracy |
| Existing 0.2.0 guide evaluation | Historical 48/48 guide-location checks | **Those screenshots also contain a PiP overlapping a pocket. They should not have established that the whole table was unobstructed.** The stricter full-frame test now suppresses their advice. The old `guide-acceptance.json` is retained as historical evidence only. |
| Swift state, motion, coordinate and alignment tests | Required in macOS CI before compilation | No physical-device visual test |
| iOS compilation and IPA inspection | Required in the release workflow | Compilation is not runtime or game-outcome validation |
| Narrow 320x560 viewer | Implemented with overview and contact close-up | iOS controls final PiP size/anchors; fit beside the real table remains unverified |

Exact current reports: `artifacts/occlusion-acceptance.json` and `artifacts/test-results.txt`. Private input screenshots are not committed. Host timings are not phone measurements.

## Pause and layout fixes

- Test the enclosing navy panel across the full image, including its green miniature contents; reject overlap with a pocket or the playing surface. Do not manufacture a hidden pocket from the panel border.
- Preserve detection failures in the motion gate; previously the change to an empty/partial ball list could overwrite the actual failure with a settling message.
- Hold the last verified image visibly dimmed and labelled OLD, without any prediction, until reacquisition or receiver shutdown. Keep the same image slots and footer through dropouts. Stale transport still suppresses guidance after 0.75 seconds.
- Latch the obstruction explanation across incomplete recovery; require three consecutive consistent frames to restore guidance. Do not relax freshness or ball-visibility checks to disguise the issue.
- Provide a narrow side panel by default. For landscape input, the upper image is the actual whole-table crop and the lower is a magnified contact area using the identical transform. Portrait input stays upright. Wide layout remains optional.
- Distinguish no qualifying recommendation from lost tracking: keep the observed current-aim lines with a no-candidate status, without green candidate lines.

## Mechanism changes

- Detect the actual hollow contact circle, verify its connection to the white cue guide, and fit visible outgoing stubs. The live path never substitutes a proposed shot for observed aim.
- Infer inner cushion seams from robust edge profiles. The raised bevel identifies gaps; finite seam segments and rounded endpoints model cushion/jaw events. Pocket geometry remains an approximation.
- Match first contact only. Stop outgoing traces at the next collision/rail/pocket event. Do not fabricate a chain of subsequent collisions. Estimated banks are gray dashed lines.
- Check pocket entry against rail and jaw events. Search off-center entries, reject less than 0.2 degrees of nominal angular margin, rank more tolerant entries higher, and separately label pixel-uncertain candidates. These values describe model geometry, not measured probabilities.
- Confirm suggested alignment only when the game-drawn outgoing guide for the correct object traces into the selected modeled pocket. Show that cyan guide next to the green candidate while the player adjusts.
- Suppress missing, moving, obstructed or stale advice; retain only a dim, explicitly old image without advice. Solid/stripe color flicker alone no longer blanks stationary tracking.

## Reproduce

From the project directory:

```sh
bash scripts/test.sh
# Requires Pillow and separately available private input stills:
g++ -std=c++17 -O2 -shared -fPIC core/*.cpp -o build/libseagull.so
python scripts/validate_device_guides.py /path/to/input-stills
# On the macOS CI runner:
bash scripts/test-presentation.sh
bash scripts/build-ios.sh
```

The occlusion expectations and test code are included; the private screenshots are not. No one can reproduce that fixture evaluation from this public repository alone without the input images. CI runs the portable regression suite and Swift tests and compiles/inspects the IPA. It does not claim to run private screenshot tests.

## Still unverified

Actual pocketing success, rebound response, cue power, spin, touching-ball/rack behavior, arbitrary skins, reliable solids/stripes classification, extension memory, phone latency and battery use need independent device measurements. In particular, observing the first game guide does not calibrate the continuation after a cushion or guarantee the ball reaches the shown endpoint at the chosen power.

The app remains a manual PiP assistant. It does not control GamePigeon or draw table-aligned lines directly in the game. Do not describe the release as a verified automatic aimbot or as guaranteeing pots.

## 0.2.3 color regression

107 core checks, including 18 synthetic cloth color/brightness scenes; 192 stress cases; 84 private occlusion variants including red felt. All passed locally. Real red-table shot accuracy remains unverified because the supplied frame has a hidden pocket. See release notes for scope.

## 0.2.4 verification

114 core checks and 192 stress cases passed locally. The six latest private screenshot fixtures all passed table/unique-cue validation; the two duplicated green frames now recognize an outgoing object guide and exclude the reported cue-stick false ball. All 84 occlusion variants remain rejected. The 264-frame recording replay returned 246 valid detector states, 11 cue ambiguities, and 141 recognized contact guides. Frames include motion/transitions; these counts are not accuracy. No power-based full-shot acceptance has passed.
