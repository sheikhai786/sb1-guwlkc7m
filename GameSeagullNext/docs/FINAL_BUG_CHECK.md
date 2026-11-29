# Final bug check: 0.2.2

Scope: the released 0.2.1 IPA, the capture/state/renderer paths, portable physics and vision, and the resulting 0.2.2 package. No physical iPhone was controlled in this check.

## Confirmed problems corrected

1. **Capture recovery could resume too soon.** Frame stabilization accumulated across a long transport gap and repeated timestamps. The renderer could also retain a live state briefly after disconnect or a decoding failure. Gaps reset stabilization, repeated/out-of-order timestamps cannot count toward recovery, and connection failures immediately invalidate guidance. Recovery requires three fresh consistent samples.
2. **Buffered advice could conflict with new targeting settings.** The UI now checks the current group and eight-ball permission before drawing a recommendation, including during the interval before the extension receives updated settings.
3. **Combination drawings omitted their last leg.** The renderer previously capped every non-residual line role at two segments, while a combination needs three proposed segments. Rendering now keeps the complete supported combination path and rejects malformed/non-finite coordinates. Experimental combinations remain off by default.
4. **An overlapping ball could be ignored.** A ray originating inside a collision disk previously returned no intersection. It now reports immediate contact, and the optimizer withholds recommendations for physically overlapping stationary detections.

## Validation performed

- Downloaded the actual 0.2.1 CI artifact and verified its checksum against the GitHub release asset. ZIP, app and broadcast-extension versions, arm64 executables, bundled icon, and privacy files passed inspection.
- 71 deterministic core regression checks pass locally.
- 96 deterministic noisy/padded image inputs and 96 randomized geometry states pass the stress checks.
- 72/72 supplied screenshot variants continue to reject the obstructing PiP consistently. This is a visibility check, not 72 successful shots.
- AddressSanitizer and UndefinedBehaviorSanitizer are run with `scripts/test-sanitized.sh`. LeakSanitizer is excluded because it cannot operate under this development host's ptrace environment. See the committed audit logs for completed results.
- Expanded Swift checks cover connection recovery, repeated/out-of-order frames, current targeting settings and complete combination drawings. The macOS release workflow requires them to pass before iOS compilation and package inspection.
- The IPA inspector now also rejects duplicate/corrupt ZIP entries, mismatched app/extension version or build numbers, and an unrelated extension bundle ID.

## Boundaries

A passing build and these tests do not establish a bug-free application. The narrow PiP's minimum on-device size, continuous ReplayKit/PiP behavior, extension memory ceiling, power use, detection across arbitrary gameplay, and actual shot success remain unverified. The existing physics approximation does not measure spin or shot power. Slow ball motion and classification noise remain practical limitations. The assistant does not control the cue or take shots.

The test screenshot files remain private and are not in this repository. The replay report contains filenames and results, not image data. Retained table previews are in memory only; after tracking loss the app displays them dimmed and without prediction lines.
