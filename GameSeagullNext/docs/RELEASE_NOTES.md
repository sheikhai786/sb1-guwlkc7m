Version 0.2.2 (build 8): final bug-check fixes.

Fixed recovery after capture gaps and disconnects, duplicate frame stabilization, buffered recommendations conflicting with newly selected group/eight-ball settings, a missing final combination-shot segment, and immediate-contact handling for overlapping detected balls. These fixes do not calibrate spin, power or guarantee shots.

The narrow viewer and clear obstruction messages from 0.2.1 remain. All pockets and balls must stay visible. iOS controls PiP placement and minimum size; actual fit and continuous gameplay need an iPhone check.

Validation: 71 core regressions, 192 deterministic stress cases, 72 screenshot obstruction variants, address/undefined-behavior sanitizer checks, and expanded Swift regression tests. The release workflow requires Swift tests, iOS arm64 compilation and IPA integrity checks before publishing. See docs/FINAL_BUG_CHECK.md for findings and limits.

Install this version instead of 0.2.1: stop the old broadcast, import the IPA through your existing AltStore setup with AltServer reachable, and KEEP app extensions. Confirm 0.2.2 in the app. Leave Narrow side viewer enabled, start receiver/broadcast/floating view, and keep the viewer beside the rails. You can unplug and close the laptop after installation; it is needed for future installs and free-account refresh, not gameplay.

