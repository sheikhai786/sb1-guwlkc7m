# Verification: 0.2.0

The user has installed earlier releases and supplied screenshots showing live ReplayKit/PiP processing during GamePigeon play. Those screenshots also demonstrated freezes, obscured tables, false balls, inaccurate cushion boundaries and missed recommendations. They establish basic live operation, not accuracy. This revision has not been exercised on the user's phone by the developer.

## Current evidence

| Check | Result | Limit |
|---|---|---|
| C++ geometry, vision, guides and physics regression | 59 checks passing locally | Synthetic cases and limited screenshot-derived geometry |
| Supplied game stills | Four distinct images, each rotated four ways and varied at 90%, 100%, 110% brightness; 48/48 pass | Development fixtures, not 48 independent shots or held-out games |
| Contact location | Worst 0.951 pixels at 640px analysis long side | Manually labelled game circle centers; label uncertainty is roughly a pixel |
| Object departure direction | Worst 1.936 degrees against the two visible object stubs | Small sample; long paths can amplify small angular errors |
| Ball count | Correct 7/7/7/6 for the four layouts in every tested variant | Count alone does not establish classification, per-ball center precision, or other layouts |
| Previous 0.1.4 guide replay | 19/48 met contact/direction criteria; worst object direction error 9.586 degrees | Same fixtures used in development; the old report did not gate on ball count |
| Swift state/coordinate/alignment tests | Run in the macOS build before compilation | No simulator or physical-device visual test |
| iOS compilation and package inspection | Mandatory in release workflow; inspect the linked release's successful run | Compilation is not runtime or game-outcome validation |

Exact reports: `artifacts/guide-acceptance.json`, `artifacts/guide-baseline.json`, and `artifacts/test-results.txt`. Private source screenshots are not committed. Host runtimes in those reports are not iPhone performance measurements.

## Mechanism changes

- Detect the actual hollow contact circle, verify its connection to the white cue guide, and fit visible outgoing stubs. The live path never substitutes a proposed shot for observed aim.
- Infer inner cushion seams from robust edge profiles. The raised bevel identifies gaps; finite seam segments and rounded endpoints model cushion/jaw events. Pocket geometry remains an approximation.
- Match first contact only. Stop outgoing traces at the next collision/rail/pocket event. Do not fabricate a chain of subsequent collisions. Estimated banks are gray dashed lines.
- Check pocket entry against rail and jaw events. Search off-center entries, reject less than 0.2 degrees of nominal angular margin, rank more tolerant entries higher, and separately label pixel-uncertain candidates. These values describe model geometry, not measured probabilities.
- Confirm suggested alignment only when the game-drawn outgoing guide for the correct object traces into the selected modeled pocket. Show that cyan guide next to the green candidate while the player adjusts.
- Suppress missing, moving, obstructed or stale advice; retain the prior image only briefly and dim it. Solid/stripe color flicker alone no longer blanks stationary tracking.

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

The screenshot labels and test code are included; the private screenshots are not. No one can reproduce that fixture evaluation from this public repository alone without the input images. CI runs the portable regression suite and Swift tests and compiles/inspects the IPA. It does not claim to run private screenshot tests.

## Still unverified

Actual pocketing success, rebound response, cue power, spin, touching-ball/rack behavior, arbitrary skins, reliable solids/stripes classification, extension memory, phone latency and battery use need independent device measurements. In particular, observing the first game guide does not calibrate the continuation after a cushion or guarantee the ball reaches the shown endpoint at the chosen power.

The app remains a manual PiP assistant. It does not control GamePigeon or draw table-aligned lines directly in the game. Do not describe the release as a verified automatic aimbot or as guaranteeing pots.
