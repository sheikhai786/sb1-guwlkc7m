Version 0.2.1 (build 7): viewer overlap and pause-state fixes.

The PiP window is captured in the broadcast. When its border covers a pocket, the old detector could alternate between accepting a false pocket and rejecting the table. The new whole-panel test rejects that overlap regardless of whether the viewer contains text or a miniature table. Detection errors are no longer overwritten by the motion check.

Narrow side viewer is ON by default. It emits 320x560 video with an actual-table overview and an enlarged contact view for landscape tables; both images and lines keep the same orientation. The wide viewer remains available before starting the receiver. iOS controls the final PiP dimensions and position: the new panel's fit beside this user's table still requires an iPhone check. Pinch it smaller and place it beside the rails, with all six pockets and balls visible.

The viewer retains a dim LAST VERIFIED IMAGE without predictions through a dropout. It no longer replaces that image with a different full-screen text card after two seconds. A fixed footer explains the cause. Three consistent fresh frames are still required before advice returns. If no candidate qualifies, Suggested shot shows current aim and says so, rather than displaying an empty suggestion view. This is not an improvement claim for shot accuracy or an automatic aimbot.

Validation: 68 local C++ regression checks; 72/72 occlusion variants from six supplied screenshots rejected consistently with no advice. Swift state/motion/layout tests and arm64 iOS compilation are required by the release workflow. The source screenshots are private and are not included. Still images do not validate live PiP sizing or pocketing success.

Update: stop the old broadcast; import this IPA through the existing AltStore setup with AltServer reachable; KEEP app extensions. Confirm 0.2.1, leave Narrow side viewer on, start receiver and broadcast, then open the floating view and Messages. No Developer Mode or Apple ID setup needs repeating.

The laptop is not used for gameplay. You can unplug and close it after installation. Your free AltStore installation still needs periodic refresh with AltServer reachable before its seven-day expiry.
