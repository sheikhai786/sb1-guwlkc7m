# Release blocked: real-frame failures, November 30

Do not call the present implementation a finalized aimbot. It does not control the game, measure shot power, or predict a calibrated complete shot. Passing synthetic tests did not establish real-game accuracy.

Replayed six newly supplied private images at the actual 640-pixel analysis limit. Images remain private and are not committed. `scripts/audit_reported_frames.py` reproduces detector outputs when those fixtures are supplied locally.

## Fixed in this branch

Two mostly white balls previously caused `Cue ball ambiguous`. A candidate must now have a connected observed contact guide, and exactly one candidate must qualify, before ambiguity is resolved. Otherwise guidance remains suppressed. The landscape red fixture now identifies its actual cue and contact; the portrait red fixture advances to a separate pocket failure. Added a synthetic two-white-ball regression. 108 core checks and 192 stress cases pass locally. No new iOS build or device validation claimed.

## Still blocking release

- Highlighted cyan selected pocket fails the black-mouth check. Do not simply invent missing pockets or weaken occlusion checks.
- Green frame detects a cue-stick fragment as an object and recommends it. Ball shape validation and cue-stick exclusion need representative fixtures; merely changing a color threshold did not fix it and was reverted.
- Green-ball center estimate is displaced enough that observed outgoing guide extraction fails, even though the game clearly displays the guide.
- Red landscape correctly finds contact but has no observed outgoing stub. The renderer intentionally omits the trajectory. It needs separately labeled geometric prediction with uncertainty, not a claim of observed motion.
- Short contacts are structurally excluded by minimum guide-length and contact-search-distance thresholds. No dedicated real close-contact sequence has yet validated a replacement.
- Some eight balls are classified as solids on red cloth, making legal-shot recommendations unreliable.
- No cue pullback-to-initial-speed calibration, measured friction/restitution, or independent full-shot validation exists. Static screenshots cannot establish these parameters.

## Required validation input

A continuous original screen recording showing aiming, visible power pullback, release, and all motion until rest for several low/medium/high-power shots, including a rail rebound and a close contact. Hide the assistant while recording to leave the table visible. Fit physics on part of the sequence and evaluate separate held-out shots. Calibration from one recording remains limited to its game configuration; it is not a universal accuracy guarantee.
