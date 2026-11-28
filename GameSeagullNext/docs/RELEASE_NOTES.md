Version 0.1.4 (build 5): reject cushion-blocked pocket suggestions.

The reported green-ball-to-corner suggestion checked for obstructing balls but omitted a cushion-entry check. A finite-radius object ball reached the rail before the pocket mouth. Every direct, bank or combination candidate now validates its final object-ball leg against the same rail/pocket events as the trajectory tracer. The supplied development screenshot now rejects that corner candidate.

Suggested mode no longer shows a candidate simply because it ranks first. Scratch-prone and low-ranked suggestions are withheld, and experimental banks/combinations default off. The reported layout displays No clear suggestion under default settings. This is a conservative response to uncertain geometry, not proof that the real game has no playable shot. Current aim remains available.

Suggested mode marks the target ball and pocket in green and the required cue-ball center at contact with a yellow circle. When an observed aim is available, it displays the angular adjustment toward the proposed direction. Closeness is only an estimate, not a guaranteed pocket. The Rotate preview 180 degrees preference now persists between launches.

Tests include the exact reported geometry, positive straight pocket entry, cushion crossing rejection, recommendation filtering and aim comparison. Compilation and package inspection are distinct from live game verification. Pocket jaws, spin, speed and ball classification are still not calibrated; no guaranteed shot accuracy or automatic cue control is claimed.

Install through the existing AltStore setup, keeping app extensions and AltServer reachable. Stop the old broadcast first. If the preview is reversed relative to the game, turn on Rotate preview 180 degrees. No need to reinstall AltStore or change Developer Mode.
