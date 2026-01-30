# CrisisNet - Real-Time Disaster Alert & Communication System

A Flutter-based disaster alert application that enables **real-time, location-targeted emergency communication** to the public and authorities with hybrid communication capabilities.

![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Flutter](https://img.shields.io/badge/Flutter-3.10+-blue.svg)
![Firebase](https://img.shields.io/badge/Firebase-Enabled-orange.svg)

## 🚨 Features

### Core Functionality
- **Real-time Disaster Alerts** - Receive instant notifications about emergencies in your area
- **Location-targeted Alerts** - Only receive alerts relevant to your geographic location
- **Multiple Alert Sources** - Aggregate data from USGS, GDACS, OpenWeatherMap, and manual triggers
- **Manual Alert Creation** - Authority users can create and broadcast custom alerts

### Hybrid Communication Model
- **Internet-based SMS** - Send alerts via Twilio or Africa's Talking for connected users
- **WiFi Direct Mesh** - Peer-to-peer alert sharing without internet
- **Bluetooth LE Mesh** - Alert propagation through Bluetooth Low Energy
- **Automatic Failover** - Seamlessly switches between communication methods

### Reliability Features
- **Message Deduplication** - Content-hash based deduplication prevents duplicate alerts
- **Hop Limiting** - Configurable maximum mesh network hops (default: 5)
- **Alert Expiry** - Automatic cleanup of expired alerts
- **Offline Storage** - Hive-based local storage for offline access
- **Anti-Flooding** - Cooldown timers prevent alert flooding

## 📱 Screenshots

*Run the app to see the beautiful dark-themed UI with severity-based styling*

## 🏗️ Architecture

```
lib/
├── config/
│   ├── app_theme.dart       # Premium dark theme with gradients
│   └── env_config.dart      # Environment configuration
├── models/
│   ├── alert_model.dart     # Disaster alert data model
│   └── user_model.dart      # User profile model
├── services/
│   ├── alert_manager.dart   # Central alert coordination
│   ├── firebase_service.dart # Firebase Auth, Firestore, FCM
│   ├── disaster_source_service.dart # USGS, GDACS, Weather APIs
│   ├── mesh_network_service.dart # P2P WiFi Direct & Bluetooth
│   ├── sms_service.dart     # Twilio & Africa's Talking
│   ├── notification_service.dart # Push & local notifications
│   ├── location_service.dart # GPS tracking & geocoding
│   └── local_storage_service.dart # Hive offline storage
├── providers/
│   └── app_provider.dart    # State management
├── widgets/
│   ├── alert_card.dart      # Alert display card
│   ├── network_status_widget.dart # Connectivity indicators
│   └── common_widgets.dart  # Reusable UI components
├── screens/
│   ├── auth/
│   │   └── auth_screen.dart # Sign in/up screen
│   └── home/
│       ├── home_screen.dart # Main alert feed
│       ├── alert_detail_screen.dart # Alert details
│       ├── create_alert_screen.dart # Create new alerts
│       ├── map_screen.dart  # Map view
│       └── settings_screen.dart # App settings
└── main.dart                # App entry point
```

## ⚙️ Setup Instructions

### Prerequisites
- Flutter SDK 3.10+
- Dart SDK 3.0+
- Android Studio / VS Code
- Firebase account
- (Optional) Twilio / Africa's Talking account for SMS

### 1. Clone the Repository
```bash
git clone https://github.com/1-basil/crisisNet.git
cd crisisNet
```

### 2. Configure Environment
Copy the example environment file and fill in your credentials:
```bash
cp .env.example .env
```

Edit `.env` with your API keys:
```env
# Firebase (Required)
FIREBASE_API_KEY=your_key
FIREBASE_PROJECT_ID=your_project_id
FIREBASE_APP_ID=your_app_id
# ... other Firebase config

# SMS Gateway (Optional)
TWILIO_ACCOUNT_SID=your_sid
TWILIO_AUTH_TOKEN=your_token

# Disaster APIs (Optional)
OPENWEATHER_API_KEY=your_key
```

### 3. Firebase Setup
1. Create a Firebase project at [Firebase Console](https://console.firebase.google.com)
2. Enable Authentication (Email/Password)
3. Create Firestore database
4. Enable Realtime Database
5. Enable Cloud Messaging
6. Download config files to:
   - Android: `android/app/google-services.json`
   - iOS: `ios/Runner/GoogleService-Info.plist`

### 4. Install Dependencies
```bash
flutter pub get
```

### 5. Run the App
```bash
flutter run
```

## 🔧 Configuration

### Alert Sources
| Source | Type | API Key Required |
|--------|------|------------------|
| USGS | Earthquakes | No |
| GDACS | Global Disasters | No |
| OpenWeatherMap | Weather Alerts | Yes |
| Manual | Authority Alerts | No |
| Mesh | P2P Relay | No |

### Mesh Network Settings
Configure in `.env`:
```env
MAX_MESH_HOPS=5                    # Maximum relay hops
BLUETOOTH_SCAN_INTERVAL_SECONDS=30 # BLE scan frequency
WIFI_DIRECT_DISCOVERY_TIMEOUT_SECONDS=60
ALERT_DEDUPLICATION_WINDOW_MINUTES=30
```

## 🔒 Security

- Firebase Authentication for user management
- Role-based access control (Citizen, Responder, Authority, Admin)
- Only authorities can create manual alerts
- Content hashing prevents alert tampering

## 📄 Data Models

### DisasterAlert
```dart
- id: Unique identifier
- title: Alert headline
- description: Detailed information
- severity: critical | high | medium | low | info
- alertType: earthquake | flood | cyclone | tsunami | fire | etc.
- source: usgs | gdacs | openWeather | manual | meshRelay
- latitude, longitude: Epicenter coordinates
- radiusKm: Affected area radius
- timestamp: Alert time
- expiresAt: Optional expiry
- instructions: Safety guidance
- contentHash: Deduplication hash
- hopCount: Mesh relay count
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📜 License

This project is licensed under the MIT License.

## 👥 Team

**Team CodeBlaze** - St Joseph Engineering College

---

**CrisisNet** - *Saving lives through real-time communication* 🚨