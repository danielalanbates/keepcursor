# KeepCursor checks

Offline: the Swift policy test and `wow-addon/tests/harness.lua` (see README). The built app must import no cursor
move, mouse association or event posting call: `nm -u KeepCursor.app/Contents/MacOS/KeepCursor`.

In game, during normal play (no automated input):

| Scenario | Expected |
| --- | --- |
| Turn the camera, release | Character and camera stay where you left them; pointer returns where it was |
| Command-Tab away and back | Cursor becomes visible; nothing turns |
| Option-Command-C | Cursor becomes visible; pointer does not move |
| Pointer frozen and hidden | Backup pointer and a chat hint; only `/kc` releases it |
