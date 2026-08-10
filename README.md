# 🛡️ Suraksha — Real-Time Women's Safety Platform

Suraksha is a full-stack, real-time women's safety platform built with **Flutter and Firebase**.

It is designed to help a user quickly trigger an emergency SOS, share their live location with trusted contacts, receive guardian responses in real time, and automatically stop the emergency session once the user marks themselves safe.

The project combines a **Flutter mobile application**, **Firebase backend**, **Cloud Firestore**, **Cloud Functions**, and a **web-based guardian tracking interface** into one end-to-end safety system.

---

## 🌐 Live Website

Guardian tracking interface:

**https://suraksha-4a1cc.web.app/**

> A specific emergency tracking session uses a unique event ID generated when an SOS is triggered.

---

## 🚨 How Suraksha Works

```text
User triggers SOS
        │
        ▼
Flutter Mobile App
        │
        ├── Gets current GPS location
        ├── Starts live location tracking
        └── Creates SOS event
        │
        ▼
Cloud Firestore
        │
        ├── sosEvents
        ├── publicTracks
        └── acknowledgements
        │
        ▼
Guardian Tracking Website
        │
        ├── Shows live map
        ├── Updates location in real time
        └── Allows guardian response
        │
        ▼
Guardian Response
        │
        ├── I'm on my way
        ├── Calling police
        └── Can't help right now
        │
        ▼
Response synchronizes back through Firebase
        │
        ▼
User marks "I'm safe now"
        │
        ▼
Emergency resolved
```

---

# ✨ Key Features

## 🚨 Emergency SOS

Users can trigger an emergency using the large SOS button.

The SOS system:

- creates an emergency event
- captures the user's location
- starts live tracking
- notifies configured trusted contacts
- creates a guardian tracking session
- keeps the emergency active until it is resolved

---

## 📍 Real-Time Location Tracking

During an emergency, Suraksha continuously updates the user's location.

Location data is synchronized through:

```text
Flutter
   ↓
Firestore
   ↓
publicTracks
   ↓
Guardian Web Interface
```

The guardian map updates automatically without requiring the page to be refreshed.

---

## 🌐 Guardian Web Tracking

Guardians don't need the mobile app to follow an emergency.

A browser-based tracking interface displays:

- live user location
- interactive map
- SOS status
- guardian response controls
- latest response
- emergency resolution state

The map uses a public tracking projection rather than exposing the complete private SOS document.

---

## 🤝 Guardian Responses

A guardian can respond directly from the tracking page.

Available responses include:

```text
✓ I'm on my way
☎ Calling police
✕ Can't help right now
```

Responses are synchronized through Firebase so the emergency workflow can react in real time.

---

## 👥 Trusted Contacts

Users can configure trusted contacts who should receive emergency alerts.

Contacts can be:

- selected from the phone's contact list
- entered manually
- removed
- reordered by priority

Contacts are stored under the authenticated user's Firestore profile.

---

## 📳 Shake-to-Alert

Suraksha includes configurable shake detection.

Users can customize:

- shake sensitivity
- number of shakes required
- SOS countdown duration
- stealth behavior

This provides another way to trigger an emergency when interacting with the screen may be difficult.

---

## 🕵️ Stealth Mode

Stealth mode allows an emergency to be triggered with minimal visible interaction.

This is intended for situations where displaying an obvious emergency interface may be undesirable.

---

## 🗺️ Live Location Sharing

Suraksha also supports proactive location sharing without declaring an emergency.

For example:

> "Share my location until I reach home."

Available durations include:

- 15 minutes
- 1 hour
- 8 hours
- until manually stopped

---

## 🚶 Journey Monitoring

Users can start a monitored journey with an expected arrival time.

If the journey is not completed within the configured time, the system can initiate the emergency workflow.

---

## 🗺️ Community Safety Map

The application contains a community safety reporting system where users can report areas as:

- safe
- caution / unsafe

Reports are displayed geographically on the map.

---

## 🔊 Emergency Siren & Flashlight

Optional emergency behavior includes:

- audible siren
- flashlight strobe

These features can help attract attention during an emergency.

---

## 🎙️ Voice Trigger Architecture

Suraksha includes support for an opt-in voice-trigger workflow.

The feature is consent-gated and designed around on-device trigger detection.

---

## ⌚ Wearable & Quick Trigger Support

The project also contains implementations for:

- Android home-screen SOS widget
- Android Quick Settings SOS tile
- Android App Shortcut
- Wear OS companion
- iOS SOS widget
- Apple Watch companion architecture
- deep-link emergency trigger

---

# 🧰 Technology Stack

| Layer | Technology |
|---|---|
| Mobile Application | Flutter |
| Language | Dart |
| Android Native Integration | Kotlin |
| iOS Native Integration | Swift |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| Backend Automation | Firebase Cloud Functions |
| Notifications | Firebase Cloud Messaging |
| Media Storage | Firebase Storage |
| Location | Geolocator |
| Native Map | Google Maps |
| Guardian Web Map | Leaflet |
| Web Hosting | Firebase Hosting |
| Sensors | sensors_plus |
| Contacts | flutter_contacts |
| Background Processing | flutter_background_service |

---

# 🏗️ System Architecture

```text
┌──────────────────────────┐
│     Suraksha Flutter     │
│       Mobile App         │
└────────────┬─────────────┘
             │
             │ SOS / Location
             ▼
┌──────────────────────────┐
│      Firebase Auth       │
│      Cloud Firestore     │
│      Cloud Functions     │
│      Cloud Messaging     │
│      Firebase Storage    │
└────────────┬─────────────┘
             │
             │ publicTracks
             ▼
┌──────────────────────────┐
│   Guardian Web Tracker   │
│                          │
│  Live Map + SOS Status   │
│  Guardian Responses      │
└────────────┬─────────────┘
             │
             │ Acknowledgement
             ▼
┌──────────────────────────┐
│      Cloud Firestore     │
└────────────┬─────────────┘
             │
             ▼
┌──────────────────────────┐
│    Suraksha Mobile App   │
│  Receives updated state  │
└──────────────────────────┘
```

---

# 🔥 Firestore Architecture

Important collections include:

```text
users/
    {userId}/
        contacts/

sosEvents/
    {eventId}/
        track/
        acks/
        media/

publicTracks/
    {eventId}

liveSessions/
```

### Private vs Public Tracking Data

The complete SOS event remains in the private emergency collection.

The guardian website reads a restricted projection:

```text
publicTracks/{eventId}
```

This exposes only information necessary for the live tracking experience.

---

# 🔐 Security & Privacy

Suraksha uses Firestore Security Rules to restrict access to application data.

Security considerations include:

- authenticated user data access
- ownership-based Firestore rules
- restricted public tracking documents
- expiring tracking sessions
- separate private SOS data
- Firebase Authentication
- account/data deletion support
- configurable evidence collection
- user consent for microphone-based functionality

> This project is a safety technology demonstration and should undergo additional security, privacy, reliability and emergency-services review before production deployment.

---

# 📁 Project Structure

```text
Suraksha/
│
├── android/
│   └── Android platform integration
│
├── assets/
│   └── Application assets and siren audio
│
├── functions/
│   └── Firebase Cloud Functions
│
├── ios/
│   └── iOS and Apple Watch integration
│
├── lib/
│   ├── core/
│   │   ├── models/
│   │   ├── repositories/
│   │   ├── services/
│   │   └── theme/
│   │
│   ├── features/
│   │   ├── auth/
│   │   ├── community/
│   │   ├── contacts/
│   │   ├── home/
│   │   ├── journey/
│   │   ├── live/
│   │   ├── privacy/
│   │   ├── settings/
│   │   └── sos/
│   │
│   └── main.dart
│
├── test/
│   └── Flutter tests
│
├── wear/
│   └── Wear OS companion
│
├── web_track/
│   └── Guardian live tracking website
│
├── firestore.rules
├── storage.rules
├── firebase.json
└── pubspec.yaml
```

---

# 🧪 Testing

The project contains automated tests for several components including:

```text
test/community_test.dart
test/journey_controller_test.dart
test/shake_detector_test.dart
test/widget_test.dart
```

Run:

```bash
flutter analyze
flutter test
```

The Android application has also been built as a release APK.

```bash
flutter build apk --release
```

Generated APK:

```text
build/app/outputs/flutter-apk/app-release.apk
```

---

# 📱 Run the Application

## Requirements

Install:

- Flutter SDK
- Android Studio / Android SDK
- Firebase CLI
- Node.js
- compatible Android device or emulator

Check the Flutter environment:

```bash
flutter doctor
```

Install dependencies:

```bash
flutter pub get
```

Configure Firebase for your own project:

```bash
flutterfire configure
```

Run the application:

```bash
flutter run
```

---

# 🔥 Firebase Deployment

Install Firebase CLI:

```bash
npm install -g firebase-tools
```

Login:

```bash
firebase login
```

Deploy Firestore rules:

```bash
firebase deploy --only firestore:rules
```

Deploy Cloud Functions:

```bash
firebase deploy --only functions
```

Deploy the guardian tracking website:

```bash
firebase deploy --only hosting
```

---

# 📦 Release Build

Create the Android release APK:

```bash
flutter build apk --release
```

Install it on a connected Android phone:

```bash
flutter install --release
```

---

# 🧭 Emergency Lifecycle

An SOS follows a defined lifecycle:

```text
IDLE
  ↓
SOS TRIGGERED
  ↓
COUNTDOWN
  ↓
EMERGENCY ACTIVE
  ↓
LIVE LOCATION STREAMING
  ↓
GUARDIAN RESPONSE
  ↓
USER SAFE
  ↓
RESOLVED
```

The resolved state is synchronized to the guardian tracking interface so guardians no longer see the emergency as active.

---

# 🚀 Future Improvements

Potential production improvements include:

- end-to-end encryption for sensitive location/media
- stronger abuse prevention and rate limiting
- production SMS provider configuration
- emergency service integrations where legally supported
- improved offline emergency behavior
- geohash-based community map scaling
- moderation system for community reports
- comprehensive device compatibility testing
- Play Store / App Store production release pipeline
- crash monitoring and production analytics

---

# ⚠️ Disclaimer

Suraksha is an engineering and portfolio project demonstrating mobile safety technologies.

It is **not a replacement for police, medical services, emergency numbers, or professional emergency-response systems**.

Production deployment would require additional security auditing, reliability testing, privacy review, legal compliance, and emergency-service integration.

---

# 👨‍💻 Author

**Yash Gaidhane**

Full Stack Developer

GitHub: **Yash01052002**

Project Repository: **Yash01052002/Suraksha**

---

## ⭐ Project Goal

The goal of Suraksha is to demonstrate how modern mobile, cloud, location and real-time web technologies can work together to build a practical personal-safety platform.

The project demonstrates an end-to-end workflow rather than only a UI prototype:

**SOS → GPS → Firebase → Live Guardian Map → Guardian Response → User → Resolution**