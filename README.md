# Zentry for Android
A native Flutter and Dart password vault connected to the existing Zentry API on Azure. Use synthetic credentials during early access.

The welcome page opens account registration or sign-in. Set up a vault and save its recovery key, or unlock an existing web vault. Home, Vault, Security and Settings provide credential editing, local search, password generation, short/reused password checks, session revocation and encrypted JSON backup or restore. Restore requires an empty vault. The master password and recovery key stay on the device. Switching apps locks the vault.

## Run
With Flutter 3.24.5, Java 17 and Android SDK installed:
```sh
flutter pub get
flutter test
dart tool/check_format.dart
flutter run
```
GitHub Actions builds a test-signed APK, uploads it to the Android workflow run and checks startup on an Android emulator. Store distribution needs a release signing key.
