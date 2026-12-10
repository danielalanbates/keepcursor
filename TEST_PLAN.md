# KeepCursor 2.3.0b3 verification

## Completed without GUI control

- [x] Optimized native Apple Silicon build succeeds with the Xcode command-line tools.
- [x] Input safety policy regression executable passes: right/both/other-button holds, release settling, retry interval, visible cursor, pause, focus loss, manual restore, failed final input check, and overlay suppression.
- [x] `codesign --verify --deep --strict` passes for the build and installed beta.
- [x] Installed executable matches the validated build; previous app archived before replacement.
- [x] Source review confirms no cursor warps, input posting, virtual pointer deltas, or event taps. The passive mouse monitor only collects stall evidence.
- [x] Guarded reconnect policy regression checks pass: explicit queued request, release settling, failed-attempt consumption, deferred live guard, focus/pause reset, single-use persistent stall, screen-edge and subpixel rejection.
- [x] Independent startup lifecycle review verifies the legacy game-scoped request survives first-target activation, binds to its PID, cancels on later focus loss/pause, and expires after 60 seconds without leaving a queued reconnect.
- [x] Explicit foreground-rescue policy regressions pass: non-game foreground allowed; AppKit/HID/session buttons each block repair; foreground changes and a rejected final live check restart settling; one successful or failed API call consumes the request; a deferred safety check waits a fresh 250 ms; requests expire after 60 seconds.
- [x] Independent review confirms explicit rescue is serviced before automatic game-target guards, with no focus activation, cursor warp, or synthetic button events.
- [x] Runtime diagnostic file confirms one consumed explicit rescue with association return code `0`, released AppKit/HID/session buttons, registered hotkey handler, and an active polling timer. This establishes API acceptance, not actual pointer recovery.
- [x] Independent source review covers delayed callback cancellation, live input recheck, arrow hotspot, and appearance repainting.

## Live WoW checks: pending

Use one KeepCursor instance. These are manual checks during normal play; do not automate game input or repeatedly launch the app.

| Scenario | Expected behavior | Result |
| --- | --- | --- |
| Move the mouse with no buttons held | Fallback arrow follows the actual pointer; clicks land at its hotspot | Pending |
| Hold right button and move | Camera turns normally; overlay hides; no pointer warp | Pending |
| Hold left button, then both buttons | Normal game behavior and movement; overlay stays hidden | Pending |
| Release both buttons | Normal game input returns immediately; overlay returns at actual pointer position | Pending |
| Command-Tab away and back | Hidden native cursor receives a visibility-only repair after the release grace period | Pending |
| Switch away before a delayed repair | No repair affects the other application | Pending |
| Pause KeepCursor before a delayed repair | Fallback hides and repairs stop | Pending |
| Option-Command-C | Explicit rescue for the stable current foreground app, including a non-game; all button masks released for 250 ms | Pending |
| `--rescue-cursor-now --diagnostics-output <local-path>` on one new app launch | One explicit rescue without requiring WoW focus; file shows pending gates, one attempt, and returned association error | Observed one attempt, API accepted (`0`); live pointer/click outcome pending |
| Frozen real pointer with physical movement | One reconnect after >=3 real events, >=12 points of deltas, >=250 ms unchanged native position; no repeated repair while that stall persists | Pending |
| Explicit `--recover-pointer-once` launch | Waits for first target focus (up to 60 s), repairs once after release settling, cancels if bound target loses focus | Pending |
| Reconnect API rejected by macOS | Logs return code and consumes attempt; normal pointer observation continues | Pending |
| Change style/color | Appearance repaints immediately, including when mouse buttons remain released | Pending |
| Keep a saved ring preference | Existing preference remains selected; new installations default to arrow | Pending |

A hidden cursor is different from stuck game input capture. The beta has separate visibility-only recovery and a guarded one-shot reconnect. A native API return code of success is acceptance of the request, not proof that WoW input recovered. Verify actual pointer movement and clicks. Apple's APIs may reject or ignore an accessory helper's background reconnect, and passive monitors may receive no events in some game raw-input modes. If input remains stuck, switch away and back and release both buttons normally; record the result. A separate virtual pointer must not imply that game clicks land at invented coordinates.

## Manual fallback: community-reported WoW camera reset

[Blizzard forum source](https://eu.forums.blizzard.com/en/wow/t/mac-os-mojave-wow-freezing-when-alt-tab/3249/8). The report describes an in-game mouse-look reset; its effectiveness is **unverified in this session**.

1. Focus WoW and release every mouse button.
2. Press **Enter**, paste the following into chat, and press **Enter** once:

   ```lua
   /run if not IsMouseButtonDown() then MouselookStart() C_Timer.After(0, function() MouselookStop() end) end
   ```

3. Check actual pointer movement, clicking, and normal camera controls. Record the game version and result without private account data.

Result: **Pending**. Execute this fallback manually. An optional companion addon is a future path only if this test establishes that the reset helps; keybindings and automated input are outside this change.

## Release gate and future work

Keep the installed `.app` as the local beta. Publish a notarized public release only after the live checks pass. Record macOS/WoW versions and observed results without private account data.

If visibility-only repair is insufficient, first collect read-only evidence of visibility, actual pointer movement, focus, and button state. Investigate a game-supported reset if the guarded reconnect is rejected or ineffective. Preserve the single-attempt policy; do not reintroduce periodic association changes, cursor warps, or synthetic button releases as an automatic watchdog.

## 2026-11-06: backup pointer gated on the gauntlet (2.3.2) and in-game addon

| Check | Expected | Result |
| --- | --- | --- |
| `CGCursorIsVisible` from a separate background process while WoW (Forever 1.60.1) is in front | Tracks WoW's gauntlet: false within 50 ms of a right or left drag, true again after release | **Pass**: read-only 20 ms sampler, 15 min of live play |
| Gauntlet return after a camera-turn release | Shorter than the 300 ms reveal delay | **Pass**: 18–113 ms observed |
| Backup arrow while the gauntlet is visible | Never on screen | **Pass**: 0 of ~30,000 samples (2.3.1 installed) |
| Gauntlet vanishes with buttons released | Arrow appears after 300 ms at the real pointer | Pending: no real vanish occurred during the capture |
| Frozen pointer, `/kc` | Pointer moves again; `/kc stats` counts a freed reset | Pending |
| Frozen pointer, detection | Chat hint "your mouse looks frozen. Type /kc" within ~0.6 s of moving the mouse | Pending |
| Frozen pointer, `/kc auto` on | Chat line "mouse was frozen; unlocked it." | Pending |
| Normal play with the addon (WASD, right/left drags, slow mouse moves, flight paths, cinematics, WoW in background) | No KeepCursor chat lines | Pending |

