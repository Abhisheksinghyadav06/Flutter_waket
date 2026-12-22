# WAKET

WAKET is a Flutter-based event and workforce coordination application with separate vendor and waiter experiences.

## Core modules

- Authentication and account registration
- Vendor dashboard and event management
- Event creation, location selection, and waiter assignment
- Waiter dashboard, event details, and duty workflow
- Attendance, check-in, check-out, and live duty views
- Notifications, staff management, and transaction history
- Firebase Authentication, Cloud Firestore, and Firebase App Check integration

## Technology

- Flutter / Dart
- Provider for app state management
- Firebase Authentication and Cloud Firestore
- Firebase App Check
- Google Maps and Geolocator
- Socket.IO client and HTTP APIs

## Project setup

1. Install the Flutter SDK compatible with the Dart SDK constraint in `pubspec.yaml`.
2. Clone this repository and run:

   ```bash
   flutter pub get
   ```

3. Configure Firebase for your own Firebase project:
   - Add your Android Firebase app in the Firebase Console.
   - Download `google-services.json` and place it at `android/app/google-services.json`.
   - Regenerate `lib/firebase_options.dart` with FlutterFire CLI if you are using a different Firebase project.
   - Configure any additional platforms you intend to build for.
4. Configure API endpoints in `lib/core/network/api_config.dart` for your environment.
5. Run the app:

   ```bash
   flutter run
   ```

## Configuration and security

- Signing files, `key.properties`, environment files, and Firebase's Android configuration file are intentionally not included.
- Never commit signing credentials, service-account keys, private tokens, or production secrets.
- Firebase client API keys are application identifiers, not substitutes for backend authorization. Restrict keys in Google Cloud and secure Firestore with appropriate Security Rules and App Check.
- Use test Firebase projects and non-production endpoints for local development.

## Repository structure

```text
lib/
  core/          Shared constants, theme, networking, and widgets
  data/          Data models and repositories
  features/      Authentication, vendor, and waiter experiences
  providers/     App state providers
  main.dart      Application entry point
android/         Android platform project
ios/             iOS platform project
macos/           macOS platform project
windows/         Windows platform project
linux/           Linux platform project
web/             Web platform project
```

## Notes

This repository contains the application source. Generated build output, dependency caches, local signing material, and machine-specific Flutter/Xcode files are excluded.
