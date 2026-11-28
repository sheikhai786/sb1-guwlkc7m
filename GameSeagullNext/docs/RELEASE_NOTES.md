Version 0.1.3 (build 4): actual-table preview, current aim, and Home Screen icon.

- Opens in Current aim mode. Suggested shot is a separate, explicitly selected mode.
- Uses a JPEG crop of the captured table rather than colored substitute balls. Image and overlays use the same coordinate mapping. Highlighted cyan ring identifies the predicted first struck ball.
- White arrows show the cue route, cyan shows the object-ball route, and a short dashed orange arrow shows initial cue motion after contact. Prediction is limited to one rail rebound per traced path. No measured power or spin is implied.
- Landscape crops are not automatically rotated. Portrait crops rotate clockwise to fit the compact viewer. A Rotate preview 180 degrees switch is available if the capture orientation differs from the physical display.
- Rejects hollow aim circles as balls and refines direction against more of the visible cue guideline. Both supplied landscape development screenshots detect seven balls; the first traces to the cushion first, and the second strikes the green ball.
- Adds an original seagull/8-ball Home Screen icon, compiled into the app and checked during package inspection.

Privacy: only a detected table crop and geometry travel over the existing same-device loopback connection. Full-screen pictures are not transmitted or stored. Loopback IPC is not authenticated against other processes on the same device. No cloud image processing or telemetry.

Verification is limited to automated tests, supplied development-image replay and cloud compilation/package inspection. The updated photo transport, rendering alignment, latency and icon appearance still need physical-device verification. This remains a prototype shot viewer; it does not control GamePigeon, draw over the original game, recognize ball numbers reliably, or guarantee correct physics.

Install the new unsigned IPA through your existing AltStore setup with AltServer reachable; retain app extensions. Stop the old broadcast first. Open Seagull Next, leave Current aim selected, start receiver and broadcast, open the floating viewer, and keep it clear of the real table. White/cyan/orange paths now refer to the recognizable balls in the actual table crop.
