# Test Nex on your iPhone

## Windows PC and a regular Apple Account
Requires iOS 15.1 or newer.


1. Open [Nex iPhone builds](https://github.com/Shanmukhsvstp/Nex/actions/workflows/iphone.yml).
   Choose a successful run and download the artifact while signed in to GitHub.
   If it has expired, the repository owner can select **Run workflow** on main.
   Extract the downloaded ZIP once. Keep the IPA intact.
2. Check the filename. `Nex-voice-unsigned.ipa` includes the model downloaded
   and verified during the build. `Nex-no-voice-unsigned.ipa` supports device
   biometrics only. To compare with the checksum in the run summary, use
   `Get-FileHash .\Nex-voice-unsigned.ipa -Algorithm SHA256` in PowerShell.
3. Download [Sideloadly](https://sideloadly.io/) from its official site and
   follow the Windows prerequisites on that page. This is a third-party tool
   that handles Apple authentication. Only proceed if you trust it.
4. Connect your iPhone via USB, unlock it and trust the PC. Select the iPhone
   in Sideloadly, drag in the IPA, enter your Apple Account and press Start.
   Complete Apple's verification locally. Never put Apple credentials in GitHub,
   the app, or chat.
5. If prompted, trust your developer profile in **Settings → General → VPN &
   Device Management**. On iOS 16 or later, enable **Settings → Privacy &
   Security → Developer Mode** if required, restart and confirm. Open Nex.
6. Free personal signing usually lasts seven days. Refresh with the same account
   and app identifier before expiry. Reinstalling or changing the signing team
   can affect access to a stored voice profile.

The workflow uses a hosted Mac and requires no Apple secrets. The artifact is
unsigned and will not install by tapping it in Safari. Treat this as a test build.

## Mac with Xcode

Use a Mac with Flutter 3.38.5, Xcode with iOS support, and CocoaPods. Add your
Apple ID in Xcode Settings under Accounts. A personal team works for local
device testing. No App Store upload is needed.

1. Unzip the project. Connect your iPhone, trust the Mac and enable Developer
   Mode if prompted. Use an iPhone with Face ID or Touch ID set up.
2. Open Terminal in the project folder. To include offline voice matching,
   first run `python3 tool/fetch_model.py`. With no model, you can skip voice
   setup and still test device biometrics and the interface.
3. Run `bash tool/iphone.command`. It prepares Flutter and CocoaPods and opens
   the workspace. Select the Runner target, enable automatic signing under
   Signing & Capabilities, choose your team and replace com.example.nex with a
   unique identifier.
4. Select your iPhone as the destination and press Run. For a build you can
   reopen without a debugger, run `flutter run --release -d DEVICE_ID` after
   signing. Find your device ID with `flutter devices`.

Try canceling Face ID, retrying it, and opening Call from
Chat. Try dark mode in the sidebar. Use **Connect PC** in the sidebar for calls, chat and uploads. See [PC setup](README.md#connect-your-windows-pc).
