# SunForgeX Calculator for Android

Download the latest app: **[SunForgeX-Calculator.apk](apk/SunForgeX-Calculator.apk?raw=1)** (version listed in `version.json`).

## Install
1. Open the APK on the phone. If Android asks, allow "Install unknown apps".
2. Tap **Install**. The calculator works fully offline.
3. If Play Protect warns about an unknown developer, tap **More details › Install anyway**.

**Still on version 2.2?** Versions 3.0 and later use a new signing key, so they can't install over 2.2. Export the quotes you want to keep (Client report, Word or Excel), uninstall the old app, then install the new APK. From 3.0 on, updates install straight over the app and keep your settings.

## Updates
When the phone is online, the app checks `version.json` here on start. If a newer release exists it shows
**Update available**; tap **Download update**, then open the downloaded file to install over the old app.
Saved settings are kept.

## Publishing a new version (for SunForgeX)
- Build with `notes/apk/build_apk.py` using a higher version name and code.
- Sign with the SunForgeX release key (kept privately by SunForgeX, never in this repository). A different key makes phones refuse the update.
- Replace `apk/SunForgeX-Calculator.apk`, then raise `version` and edit `notes` in `version.json` (the notes appear in the app's update prompt). Commit both together.
- This repository must be **public** so phones can read it without a login.

## PC version (Windows)
The offline PC package checks `pc/version.json` when it opens. If a newer version is listed it asks first, then downloads
the files in `pc/`, checks each SHA-256 fingerprint, keeps a backup and installs the update.
