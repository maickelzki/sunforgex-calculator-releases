# SunForgeX Calculator for Android

Download the latest app: **[Releases › Latest](../../releases/latest)** → `SunForgeX-Calculator-x.y.apk`.

## Install
1. Open the APK on the phone. If Android asks, allow "Install unknown apps".
2. Tap **Install**. The calculator works fully offline.
3. If Play Protect warns about an unknown developer, tap **More details › Install anyway**.

## Updates
When the phone is online, the app checks this page on start. If a newer release exists it shows
**Update available**; tap **Download update**, then open the downloaded file to install over the old app.
Saved settings are kept.

## Publishing a new version (for SunForgeX)
- Build with `notes/apk/build_apk.py` using a higher version name and code.
- Sign with the SunForgeX release key (`notes/apk/signing/`). A different key makes phones refuse the update.
- Create a GitHub release tagged `v<version>` (for example `v2.2`), attach the `.apk`, and write short release notes: they appear in the app's update prompt.
