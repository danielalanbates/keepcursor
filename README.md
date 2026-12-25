# KeepCursor

Keep the cursor visible in World of Warcraft on macOS after Command-Tab or a cursor visibility glitch.

A small menu-bar helper from [Bates LLC](https://batesai.org). Contact: [help@batesai.org](mailto:help@batesai.org).

KeepCursor never moves the pointer, never re-links the mouse and never sends a key or click. WoW keeps control of mouse capture, buttons and position.

## What the app does

- Makes the cursor visible again when WoW is in front and the cursor is hidden, once every mouse button has been up for 250 ms (at most once a second).
- Shows a click-through backup pointer at the real pointer position while WoW's own cursor is gone, and hides it as soon as the cursor returns or a button goes down.
- Keeps a larger cursor size if you want one.
- Notices a pointer that stays frozen while the mouse is moving, and treats the cursor as hidden. It only watches; Input Monitoring permission is optional.

## Controls

| Action | Control |
| --- | --- |
| Restore visibility now | **Option-Command-C**, or left-click the menu-bar icon |
| Open settings | Right-click or Control-click the menu-bar icon |
| Pause | **Pause KeepCursor** in the menu |
| Pointer appearance | **Cursor Overlay Style** and **Cursor Color** |
| Larger cursor | **Keep cursor size** and its slider |

`--rescue-cursor-now` restores visibility once at launch. `--diagnostics-output /absolute/path/file-diagnostics.json` writes a small local snapshot (no coordinates or typed text).

## In-game add-on: `wow-addon/KeepCursor`

If the pointer is frozen as well as hidden, only WoW can release it. The add-on starts mouselook and stops it on the next frame, which releases the capture **and turns your character to face the camera**. It does this only when you ask:

- `/kc`, or a key under Key Bindings > AddOns > KeepCursor.
- When it detects a frozen pointer it prints a hint in chat and does nothing else.
- `/kc stats` shows how often it was used and whether the pointer moved afterwards.

Copy `wow-addon/KeepCursor` into `<WoW>/<version>/Interface/AddOns/`, then `/reload`.

## Build and test

macOS 13+ and the Xcode command-line tools. No third-party dependencies.

```bash
git clone https://github.com/danielalanbates/keepcursor
cd keepcursor
BUILD_DIR="$HOME/Downloads/keepcursor-build" bash ./build.sh

swiftc Sources/CursorRecoveryPolicy.swift Tests/CursorRecoveryPolicyTests.swift \
  -o "$HOME/Downloads/keepcursor-policy-tests"
"$HOME/Downloads/keepcursor-policy-tests"

luajit wow-addon/tests/harness.lua wow-addon/KeepCursor/KeepCursor.lua
```

The tests do not launch the app or touch the real mouse. `release.sh` is the separate notarized release workflow.

## Download

Notarized builds are on [GitHub Releases](https://github.com/danielalanbates/keepcursor/releases/latest); a release older than 2.5.0 can move the mouse or turn your character.

## License

All rights reserved. Copyright (c) 2026 Bates LLC / Daniel Bates. See [LICENSE](LICENSE) for the existing PolyForm Noncommercial terms and the commercial revenue-sharing rider.
