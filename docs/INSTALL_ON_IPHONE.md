# Install on your own iPhone for free, from a Windows PC

This puts SkyForge on your iPhone without a Mac and without a paid Apple Developer membership. GitHub builds the app. AltServer, a free program on your PC, signs it with your Apple Account and installs it over the cable.

For the paid route, which has no weekly reinstall, see [TESTFLIGHT.md](TESTFLIGHT.md).

## Limits Apple sets for free accounts

- The app stops opening after 7 days. Install it again to carry on.
- At most 3 apps installed this way can be on one iPhone at a time.
- Online multiplayer needs Apple's Game Center permission, which this build does not have.

## What you need

- An iPhone on iOS 26 or later, and its cable.
- A Windows 10 or 11 PC.
- An Apple Account. A spare one works too, if you would rather not type your main one into AltServer.

## Set up the PC, once

1. Install **iTunes** from the Microsoft Store. Connect the iPhone, tap **Trust** on it, and sign in to iTunes.
2. Download **AltServer** for Windows from [AltStore's own guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows). Extract the zip and run `Setup.exe`. Use version 1.8.6 or later: older ones fail to sign in with some Apple Accounts.
3. Search for AltServer in the Start menu, right-click it, and choose **Run as administrator**. Allow it on private networks. Its icon appears near the clock, sometimes behind the small arrow.

## Get the app file

1. On GitHub, open **Actions**, then **iOS build (Intel Mac)**, then **Run workflow**. A finished run from the last 30 days works too.
2. When the run is green, open it and download **SkyForge-iPhone** under **Artifacts**. You need to be signed in to GitHub.
3. Extract the zip. Inside is `SkyForge.ipa`.

## Install it

1. Connect the iPhone and unlock it.
2. Hold **Shift** and click the AltServer icon. Choose **Sideload .ipa…**, then your iPhone, then `SkyForge.ipa`.
3. Sign in with your Apple Account when AltServer asks. Type the password only into AltServer.
4. On the iPhone, open **Settings > General > VPN & Device Management**, tap your account, and tap **Trust**.
5. Open **Settings > Privacy & Security > Developer Mode**, turn it on, and restart when asked. The switch appears only after an app has been installed this way.
6. Open SKYFORGE.

After 7 days, or for a newer version, repeat this section. Install over the old app instead of deleting it, so that your progress stays.
