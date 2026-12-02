<p align="center"><img src="src/logo.png" width="120" alt="Ashira RBX logo"></p>

# ACX Raid Macro

A raid macro for **Anime Champions X** (Roblox), made by **Ashira RBX**.

It walks through the three raid stages, picks a card, fights the boss, opens the chest and presses Retry, then repeats until you stop it. Every timing and every key press can be changed in the app.

## Download

Get `ACX Raid Macro.exe` from the [Releases](../../releases) page. It is a single file, nothing to install. Windows 10 or 11.

### About the Windows warning

The app is not signed, so Windows may show a blue "Windows protected your PC" box, and some antivirus programs can flag it by mistake. Click **More info**, then **Run anyway**. The full source code is in this repository, and you can build the .exe yourself (see below).

## How to use

1. Start the raid and wait until you can move in Stage 1.
2. Press **F8**. The macro starts right away.
3. Press **F8** again to stop.

Roblox has to stay the active window. If you switch to another window, the macro stops and lets go of all keys.

## Settings

| Problem | What to change |
| --- | --- |
| It walks on before the enemies are dead | Raise the fight time for that room, or "Extra seconds added to every fight" |
| The card, Next Stage or Retry is not selected | Raise "Pause between menu key presses" |
| UI navigation does not open | Keys > Menu navigation key > Change, then press the key that opens it for you (`\` on most keyboards, `#` on some) |
| You have no key for the big chest | Chest > Small chest only |
| It starts walking while the stage is still loading | Raise the loading times |

The **Steps** tab shows every key press of the macro. You can edit, add, delete and reorder steps, test a single section, and import a TinyTask `.rec` recording.

**Save as** writes all settings and steps to a small `.acxmacro` file that other people can load with **Open**.

## Build it yourself

Double-click `src/build.bat`. It uses the C# compiler that ships with Windows, so there is nothing to install. The .exe appears next to the `src` folder.

| File | What it is |
| --- | --- |
| `src/Core.cs` | Keys, steps, profiles, sending input, the macro runner, TinyTask import |
| `src/MainForm.cs` | The window |
| `src/DefaultProfile.cs` | The built-in macro steps |
| `src/logo.ico`, `src/logo.png` | Icon and logo |

## Credits

Made by **Ashira RBX**.
