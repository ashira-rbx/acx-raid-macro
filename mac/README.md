# ACX Raid Macro for Mac

The Mac version of the raid macro for **Anime Champions X**, made by **Ashira RBX**.

It has the same settings and the same macro steps as the Windows app, and it opens the same `.acxmacro` files.

Works on macOS 11 or newer, on Apple silicon (M1 and later) and Intel Macs.

## Install

1. **[Download ACX-Raid-Macro-mac.zip](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/ACX-Raid-Macro-mac.zip)** and double-click it to unpack it.
2. Drag **ACX Raid Macro** into your **Applications** folder and open it from there.
3. macOS says it cannot check the app, because it is not signed with a paid Apple developer account. Click **Done**.
4. Open **System Settings > Privacy & Security**, scroll down to "ACX Raid Macro was blocked" and click **Open Anyway**.
   On older macOS versions: right-click the app, choose **Open**, then **Open** again.

## Allow it to press keys

macOS blocks key presses from an app until you allow it.

1. Open **System Settings > Privacy & Security > Accessibility**.
2. Switch on **ACX Raid Macro**. If it is not in the list, click **+** and pick it from Applications.
3. Quit the app and open it again.

After you download a newer version, remove the app from that list with the **-** button and add it again. macOS treats every new version as a different app.

## Use

1. Turn on **Auto Sprint** in the game's settings. The walking in the macro is timed for sprinting.
2. Turn on **Auto Attack** in the game. Do this once every time you join the game (new session).
3. Pick your raid in the **Raid** list at the top left of the app: Curse City, Fire Clan, Marines or Ant Hive.
4. Start the raid and wait until you can move in Stage 1.
5. Press **F8**. On a MacBook hold **fn** as well (fn + F8). The macro starts right away.
6. Press it again to stop.

Roblox has to stay the active app. If you switch to another app, the macro stops and lets go of all keys.

## If something does not work

Click **Not working?** at the top of the app. It lists the common problems, says what to check for each one, and has buttons that change the setting for you. The same window opens by itself when you stop the macro during the first two raids.

| Problem | What to change |
| --- | --- |
| Nothing happens in the game | Check the Accessibility step above, then quit and reopen the app |
| Some keys do nothing (for example the character only walks forward) | Settings > Keys > How keys are sent > **Straight to Roblox** |
| The menus do not open | Settings > Keys > Menu navigation key > Change, then press the key that opens the Roblox UI navigation on your keyboard |
| It walks on before the enemies are dead | Raise the fight time for that room |
| The card, Next Stage or Retry is not selected | Raise "Pause between menu key presses" |
| It starts walking while the stage is still loading | Raise the loading times |

The **Log** tab in the app shows what happened. If you ask for help, send a screenshot of it together with your macOS version.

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
| `Sources/HelpWindow.swift` | The "Not working?" window |
| `Sources/main.swift` | Start-up and the built-in checks |
