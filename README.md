# CleanMyTV

**One double-clickable `.bat` file that debloats an Android TV / Google TV set from Windows and replaces its home screen — no cables, no root, nothing permanently removed.**

It is a Windows front end for [**CleanYourTV**](https://github.com/Gathin23/cleanyourtv), which does all the real work. This repo adds the part that Windows users normally have to do by hand: installing Python, a JDK, the Android SDK, cloning the project, picking the right package list for your TV, and running the steps in the right order.

![https://github.com/MrrZed0/CleanYourTV2/blob/main/20261128_150431.png?raw=true](https://github.com/MrrZed0/CleanYourTV2/blob/main/20261128_150431.png?raw=true)

![Platform](https://img.shields.io/badge/platform-Windows%2010%20%2F%2011-0078D6)
![Shell](https://img.shields.io/badge/shell-batch%20%2B%20PowerShell%205.1-5391FE)
![Root](https://img.shields.io/badge/root-not%20required-success)
![Reversible](https://img.shields.io/badge/reversible-yes-success)

---

## Contents

- [What it does](#what-it-does)
- [Requirements](#requirements)
- [Quick start](#quick-start)
- [Preparing the TV](#preparing-the-tv)
- [Menu options](#menu-options)
- [Command line](#command-line)
- [Picking your TV model](#picking-your-tv-model)
- [The Apps button: pinning apps to Home](#the-apps-button-pinning-apps-to-home)
- [What gets installed, and where](#what-gets-installed-and-where)
- [Undoing everything](#undoing-everything)
- [After a firmware update](#after-a-firmware-update)
- [Troubleshooting](#troubleshooting)
- [How it works](#how-it-works)
- [Credits](#credits)
- [Licence](#licence)
- [Disclaimer](#disclaimer)

---

## What it does

1. **Installs its own tools.** Python 3.12, the Microsoft Build of OpenJDK 17, the Android SDK command-line tools with platform 34 and build-tools 34.0.0, and a clone of the CleanYourTV project. Everything lands in one folder and nothing is added to your `PATH`.
2. **Asks for your TV's IP address and model.** The model picks one of the 500+ per-model package lists the project ships.
3. **Backs up the TV** — installed packages, which are already disabled, who owns Home, and all three settings namespaces.
4. **Disables the bloat** on that list: viewing-habit trackers, vendor telemetry and device agents, promo and "recommended content" apps, demo/shop mode, and preloads you do not want. Packages are *disabled*, never uninstalled.
5. **Builds the CleanYourTV launcher** and hands the home screen over to it, with a rollback if the handover does not take.
6. **Turns on the Apps button**, so any installed app — including phone-style APKs that normally get no TV tile — can be pinned to Home.

> [!NOTE]
> Nothing is uninstalled and nothing needs root. Every change is reversible from the menu.

---

## Requirements

| | |
|---|---|
| **PC** | Windows 10 or 11 with Windows PowerShell 5.1 (built in) |
| **Admin rights** | Not needed — everything installs per-user |
| **TV** | Android TV or Google TV, Android 8.0 (API 26) or newer, on the same network |
| **Disk** | ~2 GB for the toolchain and the first Gradle build |
| **Internet** | First run downloads roughly 500 MB |

> [!IMPORTANT]
> Samsung, LG, Roku and Vizio sets are **not supported** — they have no ADB. Fire TV can be debloated but cannot take the new launcher.

---

## Quick start

1. Download `CleanMyTV.bat`.
2. [Turn on network debugging on the TV](#preparing-the-tv).
3. Double-click `CleanMyTV.bat`.
4. Enter the TV's IP address when asked.
5. Type your TV model, or pick it from the suggested matches.
6. Choose **1 — Full clean**.

The first run takes a while: it downloads the toolchain and Gradle, then builds the launcher. Later runs skip all of that.

> [!TIP]
> Wired Ethernet is the easier path. On Wi-Fi the project deliberately refuses to disable the Google TV setup wizard, because that would delete the saved Wi-Fi network and take the TV off the network — see [Troubleshooting](#troubleshooting).

---

## Preparing the TV

```text
1. Settings > System > About > Build
   Press OK seven times  ->  "You are now a developer"

2. Settings > System > Developer options
   USB debugging ........ ON
   Network debugging .... ON        (some firmware: "ADB debugging" / "Wireless debugging")

3. Leave the TV switched on, on its home screen.

4. On the first connection the TV asks:
   "Allow debugging from this computer?"
   Choose "Always allow from this computer" with the remote.
```

The script prints these steps and waits for you, retrying the connection up to five times.

---

## Menu options

| # | Option | What it does |
|:-:|---|---|
| **1** | **Full clean** | Backup → debloat → build and install the launcher → clock screensaver → Apps button |
| **2** | Debloat only | Applies the package list and keeps the stock home screen |
| **3** | Launcher only | Builds the launcher, hands Home over, turns on the Apps button |
| **4** | Restore | Replays the recorded state, puts Home and the screensaver back, optionally removes the launcher |
| **5** | Apps button / look | Pin any installed app to Home; switch pinning modes or the grid layout |
| **6** | Check | Re-applies the list after a firmware update has undone part of it |
| **7** | Tools only | Just downloads and installs the toolchain |
| **8** | Quit | |

---

## Command line

Both prompts can be skipped, which makes the whole thing scriptable:

```bat
CleanMyTV.bat full -TvHost 192.168.2.170 -Model sony-kd-55x85j
CleanMyTV.bat debloat
CleanMyTV.bat restore
CleanMyTV.bat /?
```

| Switch | Effect |
|---|---|
| `-TvHost <ip>` | TV address; skips the prompt. Hostnames work too. |
| `-Model <folder>` | A folder name under `examples\`, or a model name it can resolve to one. |
| `-Update` | Pull the latest CleanYourTV before running (discards local edits in the working copy). |
| `-Reboot` | Reboot the TV afterwards and confirm Home stayed put. |
| `-SkipConfig` | Build the launcher exactly as shipped, with no per-TV configuration. |
| `-ForceSetupwraith` | **Wired Ethernet only.** Disable the Google TV setup wizard even if it owns the saved Wi-Fi network. |

Modes: `menu` (default) · `full` · `debloat` · `launcher` · `tune` · `restore` · `check` · `tools`

---

## Picking your TV model

Type the model the way it is printed on the set. Punctuation and spacing are ignored, so these are all the same:

```text
Sony KD-55X85J
Sony KD55X85J
sony kd 55x85j
kd-55x85j
55x85j
```

Matching runs in four passes and tells you which one hit:

| Pass | Example | Result |
|---|---|---|
| Exact | `Sony KD-55X85J` | the list for that model |
| Every word | `bravia vh2` | lists mentioning both |
| **Same series** | `Sony KD75X85J` | no such list exists, so it offers the other `X85J` sets and says so |
| Brand | `tcl` | every TCL list |

You can also press `s` to search or `a` to page through all of them.

> [!WARNING]
> A list written for other firmware can disable something your set needs. After you pick one, the script compares your TV's reported `ro.build.device` against the list and says whether it matches. Read that line before continuing.

From the chosen list's own header it also reads the **stock launcher** (needed to hand Home back on restore) and the **Live TV / tuner app**. Not every list names them; when they are missing it falls back to whatever owns Home on your TV, and otherwise leaves the launcher's defaults alone. The dock is built from the streaming apps actually installed on your TV.

---

## The Apps button: pinning apps to Home

Home only gives a tile to apps that ship a TV launcher entry, so a sideloaded phone APK — Twitch, for example — never shows up there. Installing the launcher turns on the **app library** and its round **Apps** button in the top bar:

- Press OK on an app that is not on Home to **pin it**; press OK on a pinned app to open it.
- Hold OK for Open, Add to Home, Remove from Home and App info.
- Hold OK on a Home tile to move or remove it.
- Newly installed apps come first, marked with a green dot.
- Pinned apps survive restarts and app updates.

Option **5** switches between modes without rebuilding anything:

| Mode | Behaviour |
|---|---|
| **1** | OK pins an app to Home *(default)* |
| **2** | Tick boxes — tick everything you want on Home |
| **3** | OK opens any app, hold OK to pin it |
| **4** | Reset to the built-in configuration, Apps button off |

It can also switch to a wider, darker 6-column grid closer in feel to the stock Google TV home.

> [!NOTE]
> Pushing any of these clears the column and motion choices you may have made in **Launcher settings** on the TV itself.

---

## What gets installed, and where

Everything lives in one folder, so uninstalling means deleting it:

```text
%LOCALAPPDATA%\CleanMyTV\
├─ cleanyourtv\          the CleanYourTV clone (and its Python venv)
├─ jdk\                  Microsoft Build of OpenJDK 17
├─ android-sdk\          cmdline-tools, platform 34, build-tools 34.0.0, platform-tools (adb.exe)
├─ gradle\               Gradle's cache, kept out of your user profile
├─ downloads\            the installers and archives it fetched
├─ backups\              one timestamped folder per run
├─ logs\                 a full transcript of every run
├─ theme-custom\         your launcher choices
└─ config.xml.original   the launcher config as shipped
```

Each backup holds the package lists, Home owner and claimants, all three settings namespaces, `getprop`, and a `run.txt` naming the TV and the list that was used.

---

## Undoing everything

Run the script and choose **4 — Restore**. It:

- replays the state recorded before the change, so packages that were *already* disabled stay disabled;
- hands Home back to the stock launcher and verifies that it took;
- puts the original screensaver back from the backup;
- offers to uninstall the CleanYourTV launcher.

You can also change the home screen from the TV itself: **Launcher settings → Choose default home**. The original launcher has to be enabled first, which restore does.

---

## After a firmware update

A firmware update re-enables packages and hands Home back to the stock launcher. Choose **6 — Check**: it compares the TV with the list, re-disables what came back, and puts the launcher back on Home. It runs the same safety checks as the first pass.

---

## Troubleshooting

<details>
<summary><b>The TV never answers</b></summary>

Check that it is switched on and awake, on the same network as the PC, and that **Network debugging** is still on — some firmware turns it off after an update. Look at the TV screen for the "Allow debugging" prompt; it will not appear on the PC. The IP can also change on its own unless you have reserved it on your router.
</details>

<details>
<summary><b>"Home resolves to com.google.android.tungsten.setupwraith" and the handover rolls back</b></summary>

The Google TV setup wizard is also claiming Home, so it has to be disabled before the new launcher can take over — but if the TV joined Wi-Fi during first-run setup, that network *belongs* to the wizard, and disabling it would take the TV off the network. The project refuses to do that, which is the right call.

Two ways out:

- **On Wi-Fi:** Settings → Network & Internet, forget the network and join it again, then run the script again.
- **On wired Ethernet:** run with `-ForceSetupwraith`.
</details>

<details>
<summary><b>"Warning: SDK processing. This version only understands SDK XML versions up to 3..."</b></summary>

Harmless. The bundled `sdkmanager` is slightly older than Google's repository metadata. The platform and build-tools still install correctly.
</details>

<details>
<summary><b>The build fails on a file in res\values</b></summary>

Android's resource merger rejects any file in `res\values` whose name does not end in `.xml`. If an earlier version of this script left a `config.xml.original` there, delete it — current versions keep that copy outside the resource tree and clean up the stray one automatically.
</details>

<details>
<summary><b>An HDMI input shows "No Signal" after debloating</b></summary>

A package that drives the inputs was disabled. The project guards against this, but if it happens, a full restore plus a cold boot is the fix — re-enabling pieces one at a time does not bring the picture back. Report it upstream so the list can be corrected.
</details>

<details>
<summary><b>Something broke and I want one package back</b></summary>

```bat
%LOCALAPPDATA%\CleanMyTV\cleanyourtv\tools\venv\Scripts\python.exe -I ^
  %LOCALAPPDATA%\CleanMyTV\cleanyourtv\tools\tv.py "pm enable <package>"
```

Set `TV_HOST` to your TV's address first, or just use **Restore** from the menu.
</details>

---

## How it works

`CleanMyTV.bat` is a single file with two halves. The batch half checks for PowerShell, splits the PowerShell half out of the bottom of itself into `%TEMP%`, runs it, and deletes it. `cmd.exe` never reads past its own `exit`.

The PowerShell half installs the toolchain and then drives CleanYourTV's own Windows scripts rather than reimplementing them:

| Step | Upstream script |
|---|---|
| Talking to the TV | `tools\tv.py` — a pure-Python ADB client, so no `adb.exe` is needed |
| Debloating | `tools\disable.ps1` |
| Building and installing the launcher | `launcher\build-and-install.ps1` |
| Launcher configuration | `tools\theme.ps1` |
| Restoring | `tools\restore.ps1` |
| Drift after an update | `tools\check.py` |

All of the safety logic — the Wi-Fi guard, the Home guard, the HDMI input-driver guard, the core-package block, the recovery record — lives in those scripts and is deliberately left untouched.

The launcher ships as source only, with no prebuilt APK, which is why a JDK and the Android SDK are needed at all.

---

## Credits

- **[Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv)** — the project this wraps: the launcher, the per-model package lists, the safety guards, and the Windows scripts it calls. All the hard parts are theirs.
- The per-model lists are contributed by TV owners. If you test a model that is missing, or find a package that should not be on a list, please contribute it upstream.
- Microsoft Build of OpenJDK, the Android SDK and Python are downloaded from their official sources at first run.

---

## Licence

This wrapper: _add your licence here_ (MIT is a reasonable default for a single script).

CleanYourTV, the launcher and the package lists are covered by **their own licence** — check the upstream repository before redistributing any part of them.

---

## Disclaimer

Use at your own risk. This modifies system app states on your television. The package lists are firmware-specific, and applying one written for different firmware can disable something your set needs — in rare cases leaving a TV that will not boot normally or an HDMI input that stays blank. Read the warning the script prints about your TV's device string, keep the backup it makes, and know how to run **Restore** before you start.

Not affiliated with Sony, Google, Xiaomi, TCL, or any other manufacturer.
