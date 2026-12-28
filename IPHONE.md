# Test Nex on your iPhone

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
Chat. Try dark mode in the sidebar. Drafts and file selections stay local.
Calls, AI replies and file transfers need the companion backend.
