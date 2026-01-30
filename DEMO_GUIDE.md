# CrisisNet - Demonstration Guide

## 🚀 Quick Start

### Prerequisites
1. **Android Emulator** or physical Android device (recommended)
2. **Flutter SDK** installed
3. **Firebase project** configured (credentials in `.env`)

### Run the App
```bash
cd c:\crisisNet
flutter run
```

---

## 📱 App Features Demo

### 1. **Home Screen - Alert Feed**
When the app opens, you'll see the main dashboard with:

| Element | Description |
|---------|-------------|
| **Network Status Bar** | Shows connectivity (Internet/Mesh/Offline) - tap for details |
| **Stats Cards** | Active alerts count and critical alerts count |
| **Filter Chips** | Filter by severity (Critical, High, Medium, Low) |
| **Alert Cards** | List of disaster alerts with severity indicators |

**Demo Actions:**
- Tap the network status bar to see connection details
- Swipe on filter chips to filter alerts by severity
- Tap any alert card to see full details

---

### 2. **Interactive Map** (Bottom Nav - Map Icon)
OpenStreetMap with dark theme showing:

| Element | Description |
|---------|-------------|
| **Blue Marker** | Your current location |
| **Colored Markers** | Alert locations (color = severity) |
| **Radius Circles** | Alert affected areas |
| **Alert Carousel** | Swipeable cards at bottom |

**Demo Actions:**
- Pinch to zoom in/out
- Tap markers to identify alerts
- Swipe through alert cards at bottom

---

### 3. **Create Alert** (+ FAB Button)
Authorities can create manual alerts:

| Field | Description |
|-------|-------------|
| **Title** | Alert headline |
| **Description** | Detailed information |
| **Severity** | Critical / High / Medium / Low |
| **Alert Type** | Earthquake, Flood, Fire, etc. |
| **Location** | Latitude/Longitude |
| **Radius** | Affected area in km |

**Demo Actions:**
- Tap the red + button
- Fill in alert details
- Submit to broadcast alert

---

### 4. **Alert Details** (Tap any alert)
Full alert information with:
- Severity badge and icon
- Location coordinates
- Time received
- Safety instructions
- Share/Dismiss actions

---

### 5. **Sources Screen** (Bottom Nav - Sources Icon)
Shows verified data sources:
- GDACS (Global Disaster Alert)
- USGS (Earthquake data)
- NWS (Weather alerts)
- Manual alerts from authorities

---

### 6. **Settings Screen** (Bottom Nav - Settings Icon)
Configure:

| Setting | Description |
|---------|-------------|
| **Notifications** | Enable/disable push alerts |
| **Alert Radius** | Distance for nearby alerts |
| **Mesh Network** | P2P mesh for offline areas |
| **SMS Alerts** | Backup SMS notifications |

---

## 🧪 Testing Features

### Test Alert (Quick Demo)
The app can generate a test alert to demonstrate the system:

1. Go to **Settings** screen
2. Scroll to **Developer Options** 
3. Tap **"Trigger Test Alert"**
4. A sample earthquake alert will appear

### Manual Alert Creation
1. Tap the **red + button** (FAB)
2. Fill in:
   - Title: "Flash Flood Warning"
   - Severity: "High"
   - Type: "Flood"
   - Use current location
3. Tap **"Create Alert"**

---

## 🌐 Network Modes Demo

### 1. **Online Mode** (Internet Connected)
- Real-time alerts from Firebase
- Live map tile loading
- Push notifications

### 2. **Mesh Mode** (Enable in Settings)
- Peer-to-peer alert sharing
- Works without internet
- Shows peer count in status bar

### 3. **Offline Mode** (Airplane Mode)
- Cached alerts still visible
- Map shows last loaded tiles
- Alerts queued for later sync

---

## 📊 Key Screens Walkthrough

```
┌─────────────────────────────────────────┐
│           CrisisNet                     │
├─────────────────────────────────────────┤
│  🟢 Connected | 3 Peers                 │  ← Network Status
├─────────────────────────────────────────┤
│  ┌─────────┐ ┌─────────┐                │
│  │ 5       │ │ 2       │                │  ← Stats Cards
│  │ Active  │ │Critical │                │
│  └─────────┘ └─────────┘                │
├─────────────────────────────────────────┤
│ [All] [Critical] [High] [Medium]        │  ← Filters
├─────────────────────────────────────────┤
│                                         │
│  🔴 CRITICAL                            │
│  Earthquake M6.2 - 50km radius          │  ← Alert Cards
│  📍 28.6139, 77.2090                    │
│                                         │
│  🟠 HIGH                                │
│  Flash Flood Warning                    │
│  📍 19.0760, 72.8777                    │
│                                         │
├─────────────────────────────────────────┤
│  🏠    🗺️    📡    ⚙️                   │  ← Bottom Nav
│ Alerts  Map  Sources Settings           │
└─────────────────────────────────────────┘
```

---

## 🎯 Demo Script (5 minutes)

### Minute 1: Introduction
> "CrisisNet is a real-time disaster alert system that works even when the internet is down."

- Show the home screen with alert feed
- Point out the network status indicator

### Minute 2: Alert Feed
- Scroll through alerts
- Tap a critical alert to show details
- Show the severity color coding

### Minute 3: Interactive Map
- Navigate to Map tab
- Show user location marker
- Point out alert markers and radius circles
- Zoom to show affected areas

### Minute 4: Create Alert
- Tap the + button
- Show the alert creation form
- Explain authority-only access

### Minute 5: Resilience Features
- Go to Settings
- Show Mesh Network toggle
- Explain offline capability
- Trigger a test alert

---

## 🛠️ Troubleshooting

| Issue | Solution |
|-------|----------|
| Map not loading | Check internet connection |
| No alerts showing | Trigger a test alert in settings |
| Location not found | Grant location permissions |
| Firebase errors | Check .env configuration |

---

## 📁 Project Structure

```
crisisNet/
├── lib/
│   ├── config/          # Theme, environment
│   ├── models/          # Data models
│   ├── providers/       # State management
│   ├── screens/         # UI screens
│   ├── services/        # Backend services
│   └── widgets/         # Reusable components
├── android/             # Android config
├── ios/                 # iOS config
├── assets/              # Images, fonts
└── .env                 # API keys (not committed)
```

---

## 🏆 Highlight Features

1. **Hybrid Delivery** - Internet + Mesh + SMS
2. **Real-time Alerts** - Firebase Realtime Database
3. **Cross-platform** - Android, iOS, Windows
4. **Offline Support** - Local caching with Hive
5. **Dark Theme** - Premium UI with animations
6. **OpenStreetMap** - Free, no API key required

---

*Created for CrisisNet - Real-Time Disaster Alert System*
