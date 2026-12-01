# Full-shot development — release blocked

Implemented on this branch only:
- Portrait blue-pullback measurement with unknown-power rejection.
- Bounded full-system simulation of successive ball impacts, finite cushion segments and approximate jaws, pocketing, exponential drag and rest detection.
- Compact per-ball paths, a 256-point budget, time limit, invalid/overlapping-state rejection and escaped-table rejection.
- Optional estimated-path viewer with stopping markers, separate from geometric suggested shots. The option defaults off.
- Offline power/drag fitting and a reproducible held-out endpoint check.

## Measurement and failure

The 132-second private recording supplied 31 sampled states with a recognized power marker and 22 complete simulations at 2 Hz. Recognized contact guides remain 141/264 sampled states. This includes aiming, motion and transitions; it is not prediction accuracy.

An exploratory exponential drag fit on three selected straight intervals yielded 0.632564/s. Launch speed uses approximately 200 ball radii/s at full pullback; the blue-bar span normalization is inferred from this recording's portrait layout. Ball restitution 1 and rail restitution 0.8 are assumptions, not measured GamePigeon coefficients. These choices do not establish calibration.

The fixed test shot at 99.5 seconds predicts the cue ending at (167.006,316.421), while the detected settled cue at 104 seconds is (196,493.5). Error is **179.44 analysis pixels**, exceeding the two-radius tolerance of 11 pixels. This release gate fails. See `artifacts/fullshot-release-gate.json`; do not hide or reinterpret this failure as a pass.

119 C++ unit checks, 192 deterministic stress cases, and address/undefined-behavior checks pass. Those verify implementation properties, not game accuracy. New Swift UI integration has not been compiled or installed. No IPA is published from this branch. Main stays at 0.2.4.

## Reproduction

Build `build/libseagull.so` with `g++ -std=c++17 -O2 -shared -fPIC core/*.cpp -o build/libseagull.so`. Run `scripts/replay_recording.py PRIVATE_VIDEO OUTPUT_JSON`, then `scripts/validate_fullshot_recording.py OUTPUT_JSON REPORT_JSON`. The validation command intentionally exits nonzero for the current model.

The video and extracted frames remain private. Scripts and aggregate findings are committed, not footage or message content.

## Remaining engineering

Reliable cue/object identity and exact release state must be maintained through the pullback, then collision normals, restitution and spin response must be fitted and independently tested. The present recording has too few reliable complete release-state reconstructions to identify those parameters robustly. Fitting a single final position would overfit this shot, not solve general gameplay. Do not ship the stopping markers as accurate guidance until the held-out trajectory and endpoint gates pass.
