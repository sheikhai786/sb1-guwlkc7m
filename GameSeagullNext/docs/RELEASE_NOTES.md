Version 0.1.2 (build 3): compact viewer and obstruction handling.

- Changes PiP from a tall portrait panel to a 16:9 landscape panel. The table map is rotated clockwise; the top of the phone maps to the right. Keep the window above the real table; pinch smaller if needed.
- Uses one persistent table canvas with a small status strip. Uncertain or missing capture hides advice immediately. A dim map can remain for at most two seconds and is labeled PAUSED, then clears. Advice resumes only after three consistent valid detections.
- Rejects large dark obstructions inside the table instead of letting the PiP background impersonate pockets. Uses a non-green miniature so the detector cannot treat its own rendering as felt.
- Shows either a suggested shot or observed-aim trajectories, not both at once.
- Corrects the black-ball classification case with a large white number spot.
- Adds obstruction regression tests and Swift presentation sequence tests, run before iOS packaging.

Verification: host C++ tests, supplied screenshot analysis, and CI tests/build are separate from live device verification. The new presentation and continuous gameplay performance still require a device check. Classification remains approximate (a green stripe in a supplied image is still classified as solid). No ball numbers or calibrated power. This is not an aimbot and cannot move the cue or take shots.

Download GameSeagullNext-UNSIGNED.ipa and install through the existing AltStore setup, retaining the broadcast extension. Use the same account to update the existing app. Stop the old broadcast and PiP first, then start the receiver, broadcast, and compact floating view. No need to reinstall AltStore or change Developer Mode.
