# Project Name: CrisisNet – Real-Time Disaster Alert & Communication System
**Problem Statement ID:** CS04DS  
**Team Name:** CodeBlaze  
**College Name:** St Joseph Engineering College


---

## Problem Statement

During natural or man-made disasters such as floods, earthquakes, fires, or industrial accidents, timely and reliable communication is critical to save lives. Existing alert systems heavily depend on internet connectivity and centralized infrastructure, which often fail during disasters due to power outages or network breakdowns. Additionally, repeated alerts can cause panic, while missed alerts can result in severe loss of life and property.

There is a need for a resilient, real-time disaster communication system that can disseminate verified alerts to authorities and the public, even in low or no-internet conditions, without overwhelming users with duplicate notifications.

---

## Proposed Solution

CrisisNet is a hybrid disaster alert system that enables **real-time, location-based emergency communication** using both internet-dependent and offline technologies.

The system works as follows:
- Authorities publish verified disaster alerts through a secure admin interface.
- Alerts are delivered to users via:
  - Internet-based push notifications (Firebase Cloud Messaging).
  - SMS for users with limited connectivity.
  - Wi-Fi Direct and Bluetooth Mesh for peer-to-peer propagation when internet is unavailable.
- A message de-duplication mechanism ensures each alert is received **only once per device**, preventing alert flooding.
- Users within the affected geographic radius automatically receive alerts without manual subscription.

---

## Innovation & Creativity

- **Offline Mesh Communication:** Uses Wi-Fi Direct and Bluetooth Mesh to propagate alerts device-to-device when the internet is down.
- **Smart Alert De-duplication:** Each alert carries a unique hash ID to prevent repeated message delivery.
- **Location-Aware Broadcasting:** Alerts are sent only to users within the affected region, reducing noise and panic.
- **Authority Verification Layer:** Prevents misinformation by allowing alerts only from authenticated disaster management authorities.
- **Scalable Architecture:** Supports thousands of concurrent users during emergencies.

---

## Technical Complexity & Stack

### Frontend
- Flutter (Android)
- Dart

### Backend
- Firebase Firestore
- Firebase Cloud Functions

### Communication
- Wi-Fi Direct
- Bluetooth Mesh Networking
- Firebase Cloud Messaging (FCM)
- SMS Gateway API

### Other Tools & Technologies
- OpenStreetMap(Geofencing & location filtering)
- REST APIs
- Git & GitHub
- Android SDK

---

## Usability & Impact

### Target Users
- General public in disaster-prone regions
- Disaster management authorities
- Emergency response teams

### User Interaction
- Users install the app and grant location and communication permissions.
- Alerts are received automatically without manual action.
- Offline users receive alerts via nearby devices using mesh networking.

### Real-World Impact
- Faster emergency response and evacuation.
- Reduced dependency on internet infrastructure.
- Minimized misinformation and alert fatigue.
- Potential to save lives during large-scale disasters.

---

## Setup Instructions

### Prerequisites
- Flutter SDK installed
- Android Studio / VS Code
- Firebase project configured

### Steps to Run Locally

1. Clone the repository:
   ```bash
   git clone https://github.com/your-username/crisisnet.git
   ```

2. Navigate to the project directory:
   ```bash
   cd crisisnet
   ```

3. Install dependencies:
   ```bash
   flutter pub get
   ```

4. Run the app:
   ```bash
   flutter run
   
---


## presentation(pptx)
 [presentation](https://www.canva.com/design/DAG_6UUWjXs/nRSGs6jHM9kBZit6LQMA6w/view?utm_content=DAG_6UUWjXs&utm_campaign=designshare&utm_medium=link2&utm_source=uniquelinks&utlId=h3fdf2dd26e)

## Demo Video
 [Demo Video](https://drive.google.com/file/d/1fBnm0ESRg4xifXaZTWQ7eq5YHOcjxtFs/view?usp=drive_link)

## License

This project is developed for educational and humanitarian purposes.