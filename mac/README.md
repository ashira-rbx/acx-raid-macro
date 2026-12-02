# ACX Raid Macro for Mac (test build)

The Mac version of the raid macro for **Anime Champions X**, made by **Ashira RBX**.

This is a first test build. It has the same settings and the same macro steps as the Windows app (version 1.2), but it has not been played through a full raid on a Mac yet.

Works on macOS 11 or newer, on Apple silicon (M1 and later) and Intel Macs.

## Install

1. Download `ACX-Raid-Macro-mac.zip` and double-click it to unpack it.
2. Drag **ACX Raid Macro** into your **Applications** folder and open it from there.
3. macOS says it cannot check the app, because it is not signed with a paid Apple developer account. Click **Done**.
4. Open **System Settings > Privacy & Security**, scroll down to "ACX Raid Macro was blocked" and click **Open Anyway**.
   On older macOS versions: right-click the app, choose **Open**, then **Open** again.

## Allow it to press keys

macOS blocks key presses from an app until you allow it.

1. Open **System Settings > Privacy & Security > Accessibility**.
2. Switch on **ACX Raid Macro**. If it is not in the list, click **+** and pick it from Applications.
3. Quit the app and open it again.

After you download a newer build, remove the app from that list with the **-** button and add it again. macOS treats every new build as a different app.

## Use

1. Turn on **Auto Sprint** in the game's settings. The walking in the macro is timed for sprinting.
2. Start the raid and wait until you can move in Stage 1.
3. Press **F8**. On a MacBook hold **fn** as well (fn + F8). The macro starts right away.
4. Press it again to stop.

Roblox has to stay the active app. If you switch to another app, the macro stops and lets go of all keys.

If some keys do nothing in the game (for example the character only walks forward), go to Settings > Keys > How keys are sent and choose **Straight to Roblox**.

If the menus do not open, go to Settings > Keys > Menu navigation key > Change and press the key that opens the Roblox UI navigation on your keyboard.

## What to report after testing

- Did the app open, and did the Accessibility step work?
- Does F8 (or fn + F8) start and stop the macro while you are in Roblox?
- Does the character walk? Does it reach each room?
- Is the card picked, and is Next Stage pressed?
- Is the chest opened, does "click to continue" work, and is Retry pressed?
- Your Mac model, macOS version, and whether Roblox was full screen or in a window.

The **Log** tab in the app shows what happened. A screenshot of it helps.

## Build it yourself

On a Mac with the Xcode command line tools: `bash mac/build.sh`. The app and the zip appear in `mac/build`.

GitHub builds it automatically on its own Mac machines, see `.github/workflows/mac.yml`.

| File | What it is |
| --- | --- |
| `Sources/Core.swift` | Keys, steps and profiles (same `.acxmacro` format as Windows) |
| `Sources/DefaultProfile.swift` | The built-in macro steps |
| `Sources/Input.swift` | Sending keys and clicks, finding the game window, the hotkey |
| `Sources/Runner.swift` | Plays the steps |
| `Sources/AppUI.swift` | The window |
| `Sources/main.swift` | Start-up and the built-in checks |
