# CrisisNet - Resilient Mesh Alert System 🚨

![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Flutter](https://img.shields.io/badge/Flutter-3.27+-blue.svg)
![Platform](https://img.shields.io/badge/Platform-Android-green.svg)
![Status](https://img.shields.io/badge/Status-Beta-yellow.svg)

**CrisisNet** is a disaster resilience application designed to maintain communication when traditional networks fail. It creates a **self-healing, offline-first mesh network** between devices to propagate critical alerts during emergencies.

Built with **Flutter** for a beautiful, responsive UI and **Google Nearby Connections** for robust peer-to-peer data transfer.

---

## 🌟 Key Features

### 📡 Offline Mesh Network
- **Infrastructure-Less Communication:** Works without Internet, Cellular, or SIM cards.
- **Hybrid Transport:** utilizes **Bluetooth (BLE & Classic)** and **Wi-Fi Direct** for high-bandwidth, low-latency peer connectivity.
- **Multi-Hop Relay:** Messages "hop" from device to device, extending range beyond direct line-of-sight.
- **Smart Deduplication:** Unique content hashing ensures you never receive the same alert twice, preventing network congestion.

### 🗺️ Privacy-First Mapping
- **OpenStreetMap (OSM) Integration:** Replaces expensive Google Maps with a cost-effective, community-driven solution.
- **Carto Dark Matter Tiles:** sleek, battery-saving dark interface optimized for night usage and OLED screens.
- **Offline Caching:** Map tiles are cached locally for navigation in disconnected zones.

### ⚡ Real-Time Alerting
- **Geo-Targeted:** Alerts are filtered by user location to reduce noise.
- **Severity Coding:** Visual cues (Red/Orange/Yellow) instantly convey threat levels.
- **Instant Propagation:** Alerts spread virally through the mesh network to all nearby connected peers.

---

## 📱 Device Support
- **Primary Platform:** Android 8.0+ (API Level 26+)
- **Tested Environment:** Optimized and verified on **Samsung Galaxy Devices** (Stable mesh performance).
- **Permissions:** Requires `Location`, `Bluetooth`, and `Nearby WiFi Devices` permissions to function.

> **Note:** Mesh networking relies on hardware-specific radios. Performance may vary on non-Samsung devices or older hardware.

---

## 🏗️ Architecture

```
lib/
├── config/                  # Theming & Enivornment
├── models/                  # Data Models (Alerts, Users)
├── services/
│   ├── mesh_network_service.dart  # Core P2P Logic (Nearby Connections)
│   ├── alert_manager.dart         # Central Alert Hub (Deduplication, Routing)
│   ├── location_service.dart      # GPS & Geofencing
│   └── local_storage_service.dart # Hive (Offline Database)
├── screens/
│   ├── home/                # Main UI Dashboard
│   │   ├── map_widget.dart  # OSM Implementation
│   │   └── home_screen.dart # Alert Feed
│   └── settings/            # Debug & Mesh Controls
└── widgets/                 # Reusable Components
```

---

## 🚀 Getting Started

### Prerequisites
- **Flutter SDK**: 3.27 or higher
- **Android Device**: Physical device required for Mesh (Emulator cannot emulate Bluetooth/WiFi Direct radios)
- **Firebase Project**: (Optional for Mesh-only mode)

### Installation

1. **Clone the Repo**
   ```bash
   git clone https://github.com/1-basil/crisisNet.git
   cd crisisNet
   ```

2. **Install Dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Environment**
   Create a `.env` file in the root (optional for basic mesh testing):
   ```env
   MAX_MESH_HOPS=5
   ALERT_DEDUPLICATION_WINDOW_MINUTES=30
   ```

4. **Run on Device**
   Connect your Android phone and run:
   ```bash
   flutter run
   ```

### 🧪 Testing the Mesh
1. Install the app on **two physical Android devices**.
2. Grant all requested permissions (Location, Bluetooth, Nearby).
3. Go to **Settings** on both phones.
4. You should see **"Connected Peers: 1"** in the Mesh Debug Info panel.
5. Tap **"Trigger Test Alert"** on Device A.
6. Device B will receive the alert instantly!

---

## � Troubleshooting

- **"Status: Error"**: Ensure Bluetooth and Location are ON.
- **No Peers Found**: Toggle Airplane mode on/off to reset radios. Ensure devices are within 30 meters.
- **Duplicate Alerts**: The system automatically filters duplicates within a time window. Wait 1 minute or trigger a fresh test alert.
- **Map not loading**: Requires internet for first load (to cache tiles).

---

## 🤝 Contribution

We welcome contributions! Please open an issue or PR to help us build a more resilient world.

**Team CodeBlaze** - St Joseph Engineering College
*Saving lives through code.*