# Firebase setup

This repository intentionally excludes platform-specific Firebase configuration files.

1. Create or select a Firebase project.
2. Register the Android application using the application ID from `android/app/build.gradle` (or its Kotlin DSL equivalent).
3. Download `google-services.json` into `android/app/`.
4. Run `flutterfire configure` and select the platforms used by your app.
5. Review Firebase App Check providers and Firestore Security Rules before using production data.

Do not add service-account JSON files, private keys, signing passwords, or production credentials to Git.
