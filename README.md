# Nex

A Flutter app for Android, iOS, Windows, macOS and web. The home screen follows
the system theme until you switch it using the sun or moon button.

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
