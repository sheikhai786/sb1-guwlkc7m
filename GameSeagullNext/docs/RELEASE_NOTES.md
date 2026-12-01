# 0.2.4 — Detection fixes and longer geometric trajectories

Changes:
- Guide-confirmed recovery when a bright cue is misclassified as a stripe; ambiguity remains rejected unless exactly one candidate has a connected contact circle.
- Short contact-ring search with an independently checked connecting line.
- Cyan selected-pocket detection requires a localized patch distinct from cloth; obstruction checks remain enabled.
- Cue-stick fragment exclusion searches a narrow strip around its centerline, preventing the reported false target.
- More conservative black/white eight-ball classification; unknown balls are excluded from recommendations.
- Outgoing guide fit tolerates a displaced shaded-ball center using a linear pixel fit.
- Up to three geometric cushion rebounds, stopping on a pocket, jaw or another ball. A consistent contact without a visible outgoing stub can show a gray dashed calculated object path.
- Viewer no longer truncates cue-departure segments to 65 display pixels; segment budgets allow the extended paths.

Limits: these are geometric paths, not measured stopping positions. No power-to-speed calibration or full multi-ball dynamic simulation is enabled. No automatic cue control. Spin, friction and exact GamePigeon pocket behavior remain uncalibrated. Three rebounds are a bounded horizon, not a promise that the ball has enough power to travel that far. This release is not a finalized power-aware aimbot.

The supplied screenshots and recording are development fixtures; detection acceptance and test counts are not pocketing accuracy. Full device gameplay validation remains outstanding.
