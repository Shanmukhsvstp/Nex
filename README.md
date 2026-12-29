# Nex

**Neural Evolutionary eXponential Intelligence**

Nex is a Flutter client for voice calls and chat. Try the microphone level meter,
mute and end controls in Call. Compose a local draft and select or remove
attachments in Chat. Open Call in the top right, or use the sidebar for dark mode,
voice settings and session drafts. Drafts are held in memory and cleared on reload.

## Connect your Windows PC

Start the Nex server on the PC. Use Tailscale for an encrypted connection,
or a trusted home LAN. The API sends the token, text, files and audio over
plain HTTP and WebSocket inside that network. Do not forward port 8765.

1. Open the sidebar and choose **Connect PC**. Enter the PC's Wi-Fi or
   Tailscale IPv4 address, without a scheme or port. Paste the token from
   `api_token.txt` or `NEX_API_TOKEN` directly into the app.
2. Wait for **Connected**. Send a message or attach files up to 25 MiB each.
   Sending uploads each file before sending its ID with your message.
   A failed send can leave uploaded files on the PC.
3. Open **Call**. Complete or stop any local identity check before using
   **Hands free** or **Hold to talk**. Calls send 16 kHz mono PCM to your PC.
   Spoken replies play at 44.1 kHz. Use headphones if you hear feedback.
   **Interrupt Nex** stops playback. Leaving Call stops mic transmission.
4. Review requests from the PC individually. Unanswered requests expire after
   30 seconds. The API token authorizes the PC connection independently of
   the local verification badge. The server must enforce its own permissions.

Only one phone should connect at a time. Connection loss triggers a delayed
retry without restarting your microphone. Disconnecting clears the token and local transcript.
On Android, switching apps keeps your PC session, drafts and uploads active.
Allow notifications for the Mute and Disconnect controls. Hands free continues
streaming when you switch apps. Hold to talk, microphone tests and voice
enrollment stop when hidden. Android may end the session under battery or memory
pressure. Removing Nex from recents stops the service. Returning normally
prompts for biometrics. Using the attachment picker preserves verification.
On iOS, backgrounding still disconnects the PC. Clearing local chat
does not clear the server's memory. The web client requires a compatible CORS
policy and a browser context that permits local HTTP and WebSocket access.
Use the native app if your browser blocks this. No PC is needed to preview
the interface, edit drafts or test microphone input.

See [iPhone setup](IPHONE.md) for Windows installation or an Xcode build.
For a local browser preview with Flutter installed, use the following commands.

```sh
flutter pub get --enforce-lockfile
flutter build web --no-web-resources-cdn --pwa-strategy=none
python3 -m http.server 3000 --bind 127.0.0.1 --directory build/web
```

Visit `http://localhost:3000`. Remote browsers require HTTPS for microphone
access. Device authentication and offline speaker matching are mobile only.

## Development

Use Flutter 3.38.5 and run these commands from the repository root.

```sh
flutter pub get
flutter analyze
flutter test
flutter devices
```

Run `flutter run -d <device-id>` with an attached device or simulator.
For a browser on a development machine, run `flutter run -d chrome`.

## Native builds

- Android requires the Android SDK and a JDK. Run `flutter build apk --debug`.
- iOS and macOS require a Mac with Xcode. Run `flutter build ios --simulator`
  or `flutter build macos`.
- Windows requires Windows and Visual Studio with Desktop development with C++.
  Run `flutter build windows`.

Use `flutter doctor -v` to check the host tools. Replace the example application
identifiers and configure signing before distributing builds.

## Mobile identity checks

Android (API 24+) and iOS prompt for device biometrics at launch and after
backgrounding. A failed or canceled prompt leaves Nex open as Unverified.
The OS selects an available enrolled biometric. Any person enrolled in the
device's biometrics can pass this check, including for replacing the voice
profile. Chat opens by default after the identity check.

### Android first launch

The Android test APK downloads the 201 MB model directly from MCplayer on
Hugging Face when Nex first opens. It checks SHA-256 before promoting the
temporary download to private app storage. Keep Nex open for the download.
Retry failed downloads in voice setup. Later launches verify the saved file
offline. Clearing app data or uninstalling removes the model and local profile.
For a direct APK, manually run Nex Android APK on main with Publish enabled.
Each test build has a new signing key.

### Bundle the iOS model before building

Run one of the following commands from the checkout before launching or
building the app. The first downloads the requested model from Hugging Face.
The second imports an existing file without a network connection.

```sh
python3 tool/fetch_model.py
python3 tool/fetch_model.py /path/to/avg_model.onnx
```

The script verifies SHA-256 before installing the FP32 SimAM-ResNet100 model
from MCplayer/voxblink2_samresnet100_ft at `assets/voice/avg_model.onnx`.
The 201 MB asset is ignored by Git. Rebuild after adding it. Check the model
license before distributing it. The iOS app verifies the bundled model before use
and never fetches it at runtime. Without the correct asset, only device
biometrics can verify the user.

### Check on a phone

1. Authenticate, then speak normally for each of five six-second recordings.
   Skip setup or cancel a retake to keep the existing profile. Settings allows
   recalibration after another device biometric check.
2. Restart offline and cancel the biometric prompt. With a profile, Nex
   processes four-second microphone windows until a match, a manual stop,
   a biometric retry or backgrounding. Try silence and different speakers.
3. Inspect the last classification, cosine score and ONNX inference time in
   Settings. Use `flutter run --dart-define=NEX_VOICE_THRESHOLD=0.450` to
   change the inclusive owner threshold. Measure false accepts and false
   rejects on the intended devices before changing it.

Speech activity is estimated using frame energy, variation and zero crossings.
Only the normalized 256-float centroid is persisted in device secure storage.
There is no transcription, audio file, profile adaptation or replay detection.
Recordings or synthetic voices could pass. Keep sensitive actions behind
device authentication. The PC server is a separate project.
