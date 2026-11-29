Version 0.2.0 (build 6): follow the GAME's actual aiming guides.

Current aim reads the hollow contact circle and the short outgoing object/cue guides already drawn by GamePigeon, then extends those observed directions on the real captured table. It no longer guesses the first contact or collision normal solely from noisy ball centers. When the circle or outgoing guide cannot be read, that prediction is withheld.

Cushion fitting now uses the inner seam rather than the outside green trim. Finite rail segments leave pocket mouths open and stop at approximate rounded jaw contacts. A bank continuation is gray and dashed, starts at the observed game contact, and stops at the next event; it is still an uncalibrated reflection estimate.

Suggested mode shows your actual white cue path and cyan object path alongside the green candidate. Matching cue angles alone no longer produces an alignment claim: the selected object and the extrapolated game guide must reach the selected pocket. Candidates check obstructing balls, finite cushion/jaw events, off-center pocket entries, and nominal angular tolerance. Precision-sensitive candidates are labelled; uncertainty checks are not pocketing probabilities. Some layouts legitimately produce no displayed candidate under this model; that is not proof the real game has no possible shot. Experimental banks/combinations remain off by default.

Brightness-relative contrast improves green-ball detection. An elongated warm cue-stick fragment is excluded only after matching its position behind the observed cue and its long, thin shape. Solid/stripe classification flicker no longer resets otherwise stationary tracking. The existing seagull app icon is included.

Validation: 59 portable C++ checks; the build also runs Swift presentation/coordinate/alignment checks. Four supplied screenshots were replayed in four rotations and three brightness settings: 48/48 met ball-count and visible-guide checks. Maximum observed-contact error was 0.951 analysis pixels at 640px long side; maximum error against two manually labelled object stubs was 1.936 degrees. These are development still-image checks, not independent game or successful-shot tests. The release job compiles and inspects an unsigned arm64 app and broadcast extension before publishing.

Update using the existing AltStore setup: stop the old broadcast, download this IPA, import it in AltStore with AltServer reachable, and KEEP app extensions. Confirm 0.2.0 in the app. Start receiver, start broadcast, open floating view, then Messages. Start with Current aim. Keep the viewer clear of the whole table; use Rotate preview 180 degrees if needed. No AltStore or Developer Mode setup needs repeating.

This remains a manual aiming assistant. It cannot move the cue, take a shot, or draw directly inside GamePigeon. Power, spin, actual rebound behavior, classifications and pocketing success are not calibrated on a physical device.
