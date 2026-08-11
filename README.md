# 🛡️ Suraksha

### Real-Time Personal Safety Platform

**Suraksha** is a Flutter + Firebase personal-safety application designed to help users quickly trigger emergency alerts, share live location with trusted contacts, monitor journeys, report community safety conditions, and allow guardians to follow an emergency through a web browser.

The project demonstrates an end-to-end safety workflow rather than only a mobile UI prototype.

> **SOS → GPS → Firebase → Guardian Tracking → Guardian Response → Resolution**

---

## 📱 Android Release

### Suraksha v1.0.0

A tested Android APK is available through the GitHub Releases section of this repository.

**Download:** Open **Releases → Suraksha v1.0.0 → app-release.apk**

The release APK has been installed and tested on a physical Android device.

### Demo Mode

Suraksha includes a **Demo Mode** for portfolio demonstrations and testing.

To use it:

1. Install the APK.
2. Open Suraksha.
3. Enter your name.
4. Tap **Continue in Demo Mode**.
5. Grant the required Android permissions when requested.

Demo Mode uses Firebase Anonymous Authentication and does not require an SMS verification code.

### Phone OTP

Firebase Phone Authentication is also implemented.

The real Phone + OTP path requires appropriate Firebase production configuration and SMS/billing availability.

---

## 🌐 Live Guardian Tracker

Suraksha includes a browser-based guardian tracking interface:

**https://suraksha-4a1cc.web.app/**

During an active emergency or supported sharing workflow, a guardian can use the generated tracking session to view safety information without installing the mobile application.

---

# ✨ Core Features

## 🆘 Emergency SOS

The primary emergency workflow allows the user to trigger an SOS from the mobile application.

The SOS system can:

- start an emergency countdown
- obtain the user's GPS location
- create an emergency event
- begin location tracking
- notify configured trusted contacts
- expose guardian tracking information
- record emergency status
- remain active until the emergency is resolved

The countdown gives the user an opportunity to cancel an accidental trigger before escalation.

---

## 📳 Shake-to-SOS

Suraksha supports motion-based emergency activation.

The user can configure safety behavior such as:

- shake detection
- shake sensitivity
- number of shakes required
- SOS countdown duration
- stealth behavior

This provides an alternative emergency trigger when interacting directly with the screen may be difficult.

---

## 🕵️ Stealth Mode

Stealth Mode supports emergency activation with reduced visible interaction.

It is intended for situations where displaying an obvious emergency interface may be undesirable.

---

## 🔊 Siren & Flashlight

Emergency behavior can include:

- audible siren
- flashlight strobe

These features are designed to help attract nearby attention during an emergency.

---

# 📍 Real-Time Location Tracking

During supported safety sessions, Suraksha streams updated device location information.

```text
Android Device
      │
      ▼
Flutter Location Service
      │
      ▼
Cloud Firestore
      │
      ▼
Tracking Session
      │
      ▼
Guardian Map
```

The guardian interface can receive updated location information without requiring a manual page refresh.

---

# 👥 Trusted Contacts

Users can maintain a prioritized list of trusted contacts.

Contacts can be:

- selected from the phone
- entered manually
- removed
- reordered by priority
- persisted for future safety sessions

Trusted contacts are used by Suraksha's emergency and guardian workflows.

---

# 📡 Live Location Sharing

Suraksha supports proactive location sharing without requiring the user to declare an emergency.

Available sharing periods include time-limited sessions and manually stopped sharing.

During a live-share session:

1. Suraksha starts a location stream.
2. Updated GPS positions are stored for the active session.
3. A tracking preview displays the current position.
4. The session countdown updates in real time.
5. Sharing automatically stops when the configured duration expires.

Physical movement tracking has been tested on an Android device.

---

# 🚶 Get Me There Safely

The monitored-journey feature allows the user to specify how long a journey should take.

Example:

```text
Start journey
      │
      ▼
15-minute safety timer
      │
      ├──── User arrives
      │          │
      │          ▼
      │      Journey completed
      │
      └──── Timer expires
                 │
                 ▼
          Emergency escalation
```

The user can:

- select an expected arrival time
- view the live countdown
- extend the timer
- confirm safe arrival

If the journey reaches its deadline without successful completion, the safety workflow can automatically escalate.

---

# 🗺️ Community Safety Map

Suraksha includes a community-driven safety reporting system.

Users can report an area as:

- **Safe**
- **Caution / Unsafe**

Reports can contain:

- geographic position
- safety classification
- optional notes
- report timestamp

The Community Safety map supports:

- interactive map navigation
- safety markers
- current-location navigation
- map panning and zooming
- **Search this area**
- nearby report reloading
- submitting new reports

Community reports are designed to be displayed pseudonymously.

---

# 🌐 Guardian Web Tracking

Guardians do not need the Suraksha Android application to view a supported emergency tracking session.

The browser interface can display:

- live map
- user location
- SOS status
- tracking state
- guardian response controls
- latest acknowledgement
- emergency resolution status

Guardian responses include options such as:

```text
I'm on my way
Calling police
Can't help right now
```

Responses synchronize through Firebase.

---

# 📜 SOS History

Suraksha keeps emergency-event information available to the user.

The history interface allows previous SOS activity and emergency status information to be reviewed from within the application.

---

# 🔐 Privacy & Data Controls

Suraksha contains a dedicated **Privacy & Data** section.

It explains:

- what information the application processes
- trusted-contact storage
- location usage
- SOS information
- live sharing
- journey monitoring
- community reports
- optional evidence
- microphone-related functionality
- data retention
- account deletion
- user controls

The application also includes an in-app full Privacy Policy.

Users can access account/data deletion controls from the application.

---

# 🔑 Authentication

Suraksha currently supports two authentication paths.

## Demo Mode

```text
Name
  │
  ▼
Continue in Demo Mode
  │
  ▼
Firebase Anonymous Authentication
  │
  ▼
Firestore User Profile
  │
  ▼
Suraksha
```

This is the recommended path for portfolio demonstrations.

## Phone Authentication

```text
Phone Number
     │
     ▼
Firebase Phone Authentication
     │
     ▼
SMS OTP
     │
     ▼
Verification
     │
     ▼
Suraksha
```

Phone Authentication is implemented in the application but requires the appropriate Firebase production/SMS configuration for real-number verification.

---

# 🧰 Technology Stack

| Layer | Technology |
|---|---|
| Mobile Application | Flutter |
| Primary Language | Dart |
| Android Integration | Kotlin |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| Notifications | Firebase Cloud Messaging |
| Backend Automation | Firebase Cloud Functions |
| Web Hosting | Firebase Hosting |
| Device Location | Geolocator |
| Guardian Web Map | Leaflet / Web Map |
| Motion Detection | sensors_plus |
| Contacts | flutter_contacts |
| Battery Monitoring | battery_plus |
| Background Services | Flutter background services |
| Version Control | Git + GitHub |

---

# 🏗️ System Architecture

```text
┌───────────────────────────────┐
│       Suraksha Android        │
│          Flutter App          │
└──────────────┬────────────────┘
               │
               │ SOS / GPS / Reports
               ▼
┌───────────────────────────────┐
│       Firebase Services       │
│                               │
│  • Authentication             │
│  • Cloud Firestore            │
│  • Cloud Messaging            │
│  • Cloud Functions            │
└──────────────┬────────────────┘
               │
               │ Tracking Data
               ▼
┌───────────────────────────────┐
│      Guardian Web Tracker     │
│                               │
│  • Live location              │
│  • Emergency status           │
│  • Guardian acknowledgement   │
└──────────────┬────────────────┘
               │
               │ Response
               ▼
┌───────────────────────────────┐
│        Cloud Firestore        │
└──────────────┬────────────────┘
               │
               ▼
┌───────────────────────────────┐
│       Suraksha Android        │
│      Updated SOS Status       │
└───────────────────────────────┘
```

---

# 🔥 Firestore Architecture

Important application data includes structures for users, trusted contacts, SOS events, tracking sessions and community safety information.

A simplified representation:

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

safetyReports/
```

## Private vs Guardian Tracking Data

The complete emergency record should remain separate from information exposed to guardian tracking.

The guardian experience uses a restricted tracking projection so that only information required for the active safety workflow needs to be exposed.

---

# 🚨 Emergency Lifecycle

```text
IDLE
  │
  ▼
SOS TRIGGERED
  │
  ▼
COUNTDOWN
  │
  ├──── Cancelled ────► IDLE
  │
  ▼
EMERGENCY ACTIVE
  │
  ▼
LIVE LOCATION
  │
  ▼
GUARDIAN TRACKING
  │
  ▼
GUARDIAN RESPONSE
  │
  ▼
USER SAFE
  │
  ▼
RESOLVED
```

The resolved state can be synchronized with the guardian tracking interface so an emergency is no longer presented as active.

---

# 🔒 Security & Privacy Design

The project uses Firebase Authentication and Firestore Security Rules as part of its access-control design.

Security considerations include:

- authenticated user access
- ownership-oriented Firestore rules
- restricted guardian tracking information
- separate emergency data
- time-limited sharing
- account/data deletion
- configurable evidence collection
- explicit permission handling
- user consent for microphone-related functionality

> Suraksha is currently an engineering and portfolio project. A public production deployment would require additional professional security, privacy, reliability and legal review.

---

# 📂 Project Structure

```text
Suraksha/
│
├── android/
│   └── Android platform integration
│
├── assets/
│   └── Application assets
│
├── functions/
│   └── Firebase Cloud Functions
│
├── ios/
│   └── iOS platform scaffolding
│
├── lib/
│   │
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
│   └── Experimental wearable scaffolding
│
├── web_track/
│   └── Guardian tracking website
│
├── firebase.json
├── firestore.rules
├── storage.rules
├── pubspec.yaml
└── README.md
```

---

# 🧪 Testing

The project includes Flutter tests for multiple application components.

Examples include:

```text
test/community_test.dart
test/journey_controller_test.dart
test/shake_detector_test.dart
test/widget_test.dart
```

Run static analysis:

```bash
flutter analyze
```

Run tests:

```bash
flutter test
```

The final Android release was built with:

```bash
flutter build apk --release
```

Generated APK:

```text
build/app/outputs/flutter-apk/app-release.apk
```

---

# ✅ Physical Device Testing

Suraksha has been tested on a physical Android device.

Verified workflows include:

- application startup
- Demo Mode authentication
- SOS activation
- SOS countdown and cancellation
- emergency resolution
- shake-based trigger
- trusted contacts
- contact priority/reordering
- live location sharing
- live-share countdown
- guardian tracking preview
- real GPS movement updates
- journey countdown
- automatic journey escalation
- community safety reports
- community map
- Search this area
- SOS history
- Privacy & Data screen
- full in-app Privacy Policy

---

# 📱 Running the Project

## Requirements

Install:

- Flutter SDK
- Android SDK
- compatible Android device or emulator
- Firebase CLI
- Node.js

Check Flutter:

```bash
flutter doctor
```

Install dependencies:

```bash
flutter pub get
```

Run static analysis:

```bash
flutter analyze
```

Configure your own Firebase project as required by the application.

Then run:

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

Deploy Cloud Functions when configured:

```bash
firebase deploy --only functions
```

Deploy the guardian tracking website:

```bash
firebase deploy --only hosting
```

---

# 📦 Build Android APK

Create a release build:

```bash
flutter build apk --release
```

The generated APK will be available at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install through Flutter on a connected Android device:

```bash
flutter install -d <device-id>
```

---

# 🎙️ Voice Trigger Status

The project contains architecture for an opt-in wake-word/voice-trigger feature.

This functionality requires the appropriate wake-word model and provider configuration.

It should therefore be treated as an **optional/experimental integration**, rather than a guaranteed feature of the public v1.0.0 demo release.

---

# ⌚ Wearable / Platform Extensions

The repository contains experimental/scaffolded work related to additional quick-trigger and wearable concepts.

These may include Android or wearable/platform-specific integration work.

They are **not presented as fully production-tested v1.0.0 functionality**.

The tested portfolio release is focused on the Android application and guardian web workflow.

---

# ⚠️ Current Limitations

Suraksha v1.0.0 is a portfolio/demo release.

Current limitations include:

- real SMS OTP requires Firebase production/billing configuration
- voice wake-word functionality requires additional provider/model configuration
- cloud evidence/media functionality may require additional Firebase service configuration
- direct APK installation requires Android to allow installation from the selected source
- production deployment would require broader device testing
- emergency-service integrations are not provided
- the application is not a substitute for official emergency services

---

# 🚀 Future Improvements

Potential future work includes:

- Google Play release
- App Store production work
- stronger encryption for sensitive safety information
- additional abuse prevention
- community-report moderation
- advanced offline emergency handling
- production SMS configuration
- expanded device compatibility testing
- crash reporting and production analytics
- wearable integration
- improved accessibility
- emergency-service integrations where technically and legally appropriate

---

# ⚠️ Disclaimer

Suraksha is an engineering and portfolio project demonstrating mobile safety technologies.

It is **not a replacement for police, ambulance, medical services, emergency numbers, or professional emergency-response systems**.

Safety functionality can depend on:

- GPS availability
- internet connectivity
- Android permissions
- device battery
- Firebase availability
- guardian availability and response

A real-world production deployment would require additional security auditing, reliability testing, privacy review, legal compliance and operational emergency planning.

---

# 👨‍💻 Author

**Yash Gaidhane**

Full Stack Developer

GitHub: **Yash01052002**

Repository: **Yash01052002/Suraksha**

---

# ⭐ Project Goal

Suraksha demonstrates how mobile development, cloud infrastructure, real-time databases, location services, sensors and web technologies can work together in a practical safety platform.

The project was built around a complete end-to-end workflow:

```text
Emergency Trigger
        │
        ▼
GPS Location
        │
        ▼
Firebase
        │
        ▼
Live Guardian Tracking
        │
        ▼
Guardian Response
        │
        ▼
User Resolution
```

If you find the project useful or interesting, consider starring the repository.