<p align="center"><img src="src/logo.png" width="120" alt="Ashira RBX logo"></p>

# ACX Raid Macro

A raid macro for **Anime Champions X** (Roblox), made by **Ashira RBX**.

It walks through the three raid stages, picks a card, fights the boss, opens the chest and presses Retry, then repeats until you stop it. Four raids are built in: **Curse City**, **Fire Clan**, **Marines** and **Ant Hive**. Every timing and every key press can be changed in the app.

## Download

| | Download | Works on |
| --- | --- | --- |
| **Windows** | **[ACX.Raid.Macro.exe](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/ACX.Raid.Macro.exe)** | Windows 10 or 11. A single file, nothing to install. |
| **Mac** | **[ACX-Raid-Macro-mac.zip](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/ACX-Raid-Macro-mac.zip)** | macOS 11 or newer, Apple silicon and Intel. Follow the [Mac install steps](mac/README.md), macOS asks for two approvals before the app can open and press keys. |

Older versions are on the [Releases](../../releases) page.

### Is it safe?

- The full source code is in this repository. You can read it, and you can build the app yourself (see below). The Mac app is built by GitHub's own machines straight from this code.
- VirusTotal report for the Windows app, version 1.9: [open the report](https://www.virustotal.com/gui/file/4190949a84797662adab9d3a8c13b2cc4180cd048d35997104b1c2bdfae7da4b). On 7 December 2026, a few minutes after the file was built, 12 of 68 engines flagged it and 56 found nothing, among them Microsoft, Kaspersky, ESET, Malwarebytes, Sophos and Symantec. Seven of the twelve (BitDefender, ALYac, Arcabit, Emsisoft, eScan, GData, VIPRE) run the same BitDefender engine and show the same generic name ("IL:Trojan.MSILZilla"). Avast and AVG are one engine too and show a generic name ("MalwareX-gen"). The other three are automatic guesses: CrowdStrike ("malicious_confidence_60%"), CTX ("Exe.trojan.msilzilla") and SecureAge ("Malicious"). None of them names a specific virus. The number goes up and down as the scanners update and from one version to the next: 1.8 had 9 of 69, and 1.9 differs from it only in the Marines steps and in how saved steps of an older version are updated. Reports for earlier versions: [1.8](https://www.virustotal.com/gui/file/74b987182584aed1641f505cf6754742290c26aeb312483c906b5eab2b615ce9), [1.6](https://www.virustotal.com/gui/file/a75f51ed23653eccc2f0810ce7d190a9d4fca7733b946a570a64ac0d7be183cd), [1.4](https://www.virustotal.com/gui/file/4670483e37e5c9c144dd4bcde5fa486938cc4d3284eda04a527e6d830ddd49d3), [1.3](https://www.virustotal.com/gui/file/30a1ee413ce8db42a9bba71c3d08071af938118db7d31b737d9e0e9bbb50ec1b), [1.2](https://www.virustotal.com/gui/file/f29f4a46aaee17dc5062084c3af5a528f1fba2e94a275c60203d81b9d020b961), [1.1](https://www.virustotal.com/gui/file/94a438304745657410d7c4cb1632929ff21f29ab8d9f9ddba189277c7f4694fb). This is common for new, unsigned macro tools, because sending key presses is what a macro does.
- VirusTotal report for the Mac app, version 1.9: [open the report](https://www.virustotal.com/gui/file/333e6800a2728600e15cd8aa0c23df3bde877be27238b5e34f5b7c5618c5fad6). On 7 December 2026, none of 65 engines flagged it.
- The app does not connect to the internet. It only sends key presses and clicks to the game window.

### About the Windows warning

The app is not signed, so Windows may show a blue "Windows protected your PC" box. Click **More info**, then **Run anyway**.

On a Mac the first start is blocked for the same reason. The [Mac install steps](mac/README.md) show how to open it.

## How to use

1. Turn on **Auto Sprint** in the game's settings. The walking in the macro is timed for sprinting.
2. Turn on **Auto Attack** in the game. Do this once every time you join the game (new session).
3. Pick your raid in the **Raid** list at the top left of the app: Curse City, Fire Clan, Marines or Ant Hive.
4. Start the raid and wait until you can move in Stage 1.
5. Press **F8** (on a MacBook: fn + F8). The macro starts right away.
6. Press **F8** again to stop.

Roblox has to stay the active window. If you switch to another window, the macro stops and lets go of all keys.

Every raid keeps its own times, steps and chest choice. When you switch to the other raid and back, it is the way you left it. Your keys and your hotkey are the same for both raids.

## If something does not work

Click **Not working?** at the top of the app. It lists the common problems (cards not picked, Next Stage or Retry not pressed, walking the wrong way and more), says what to check for each one, and has buttons that change the setting for you. The same window opens by itself when you stop the macro during the first two raids, and it shows a checklist the first time you start the app.

Before the first run, check these:

- **Auto Sprint** is on in the game's settings.
- **Auto Attack** is on in the game. It has to be turned on once every time you join the game.
- **UI Navigation Toggle** is on in the Roblox settings (Esc > Settings).
- The keyboard layout is **English (US)** while the macro runs. The app warns you when it is not.
- You start the macro when you can move in Stage 1, without moving or turning the camera first.

### Start again with a clean macro

The app remembers your settings and steps. If you changed something and cannot get it back, load a clean copy of the macro:

1. Download the file for your raid: **[raid15.acxmacro](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/raid15.acxmacro)** for Curse City, **[fireclan.acxmacro](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/fireclan.acxmacro)** for Fire Clan, **[marines.acxmacro](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/marines.acxmacro)** for Marines, **[anthive.acxmacro](https://github.com/ashira-rbx/acx-raid-macro/releases/latest/download/anthive.acxmacro)** for Ant Hive.
2. In the app click **Open** at the top and pick the file. The Raid list switches to the raid of the file.

Each file is the macro exactly as it comes with version 1.9: the same steps and the same times (last room of a stage 20 seconds, boss fight 30 seconds, big chest). Marines has four rooms in a stage, so the app shows a Room 4 time for it. They work in the Windows app and in the Mac app. Loading one replaces all your own changes to settings and steps. On Windows that includes the menu navigation key, which goes back to `\`.

**Reset to default** at the top right of the app does the same for the raid that is selected, without a download. The files are also in the [macros](macros) folder.

### After a game update

When the game changes its menus, the macro needs a new version. Versions 1.6 and newer are for the game update that added the update log button (the small version number at the top left): picking a card and pressing Next Stage now need one more key press each.

The first time you open one of them after version 1.5 or older, it replaces the steps and times you had saved with the new macro, so an old save cannot keep the old steps alive. Your keys, your hotkey and your chest choice are kept. The log at the bottom of the app says where it put a copy of your old save.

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

The Mac app is in the `mac` folder, see [mac/README.md](mac/README.md).

| File | What it is |
| --- | --- |
| `src/Core.cs` | Keys, steps, profiles, sending input, the macro runner, TinyTask import |
| `src/MainForm.cs` | The window |
| `src/HelpForm.cs` | The "Not working?" window |
| `src/DefaultProfile.cs` | The built-in macro steps |
| `src/logo.ico`, `src/logo.png` | Icon and logo |

## Credits

Made by **Ashira RBX**.
