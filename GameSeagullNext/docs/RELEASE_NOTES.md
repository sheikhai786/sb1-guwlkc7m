# 0.2.3 — Adaptive cloth color

Replaces the green-only felt classifier with dominant circular-hue estimation and saturation matching. Ball contrast normalization and cushion seam detection use the strongest color channel rather than green. Dark viewer detection remains separate from cloth matching.

Validated 107 C++ checks (including 18 synthetic color/brightness scenes with table/balls/pockets and observed-contact assertions), 192 deterministic stress cases, and 84 private screenshot occlusion variants. The supplied red screenshot now reaches the viewer-obstruction check rather than failing table-color segmentation. Its hidden top-right pocket prevents validation of a complete red-table shot. Synthetic colors are not proof of compatibility or shot accuracy for every GamePigeon skin. Gray, very dark and patterned cloth and other geometries remain unverified.

Keep Narrow side viewer enabled; resize/place PiP clear of the playing surface and pockets. This change cannot recover hidden balls or pockets. Capture and prediction remain on-device; no automatic cue control is implemented.
